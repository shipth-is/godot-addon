extends RefCounted

## Port of the CLI's `utils/ship/glob.ts` file selection.
##
## Reads `shipthis.json`, merges the glob rules with the CLI defaults (including
## the legacy formats and their warnings), then walks the project with the same
## matching semantics as fast-glob: dot files are included, `*` never crosses a
## directory separator, `**/` matches zero or more directories, and a pattern
## ending in `/` only matches directories. Like fast-glob, a static exclude (e.g.
## `.git`) prunes the whole directory, while a dynamic one (e.g. `*.xcarchive`)
## only matches files, so `game.xcarchive/Info.plist` is still shipped.

const LEARN_MORE := 'Learn more: https://shipth.is/docs/guides/controlling-uploaded-files'
const WARN_LEGACY_DEFAULT := 'Using legacy default globs - you should upgrade to the new globs. ' + LEARN_MORE
const WARN_OLD_DEFAULT_EXCLUDE := 'The default exclude globs in shipthis.json are out of date - using the new defaults. Replace globs.base.exclude in shipthis.json to remove this warning. ' + LEARN_MORE
const WARN_MISSING_GLOBS := 'No file globs configured in shipthis.json; using defaults. ' + LEARN_MORE
const WARN_UPGRADE_GLOBS := 'Using legacy custom file selection globs - you should upgrade to the new globs. ' + LEARN_MORE

const DEFAULT_INCLUDE: PackedStringArray = ['**/*']

# Historical `ignoredFilesGlobs` / `globs.base.exclude` defaults.
const LEGACY_IGNORED: PackedStringArray = [
	'.git', '.gitignore', 'shipthis.json', 'shipthis-*.zip', '.godot/**', '.nomedia', '.import/**',
	'export.cfg', 'export_credentials.cfg', '*.translation', '.mono/**', 'data_*/**', 'mono_crash.*.json',
	'*.apk', '*.aab', '.DS_Store', 'Thumbs.db', '*.iml', '.idea/', '.vscode/', '.gradle/', '**/build/',
	'local.properties', '*.jks', '*.keystore', 'keystore.properties', '.cxx/', '.externalNativeBuild/',
	'*.log', '*.tmp', '*.temp', '*.swp', '*.swo', '*~', '.env',
]

# An earlier snapshot of the legacy ignores, still recognised as a default.
const OLD_LEGACY_IGNORED: PackedStringArray = ['.git', '.gitignore', 'shipthis.json', 'shipthis-*.zip']

# Current `globs.base.exclude` default.
const DEFAULT_EXCLUDE: PackedStringArray = [
	'.git', '.gitignore', 'shipthis.json', 'shipthis-*.zip', '.godot/**', '.nomedia', '.import/**',
	'export.cfg', 'export_credentials.cfg', '**/*.translation', '.mono/**', 'data_*/**', 'mono_crash.*.json',
	'**/*.apk', '**/*.aab', '**/.DS_Store', '**/Thumbs.db', '**/*.iml', '**/.idea/**', '**/.vscode/**',
	'**/.gradle/**', 'android/build/build/**', 'android/build/*/build/**', '**/local.properties',
	'**/*.jks', '**/*.keystore', '**/keystore.properties', '**/.cxx/**', '**/.externalNativeBuild/**',
	'**/*.log', '**/*.tmp', '**/*.temp', '**/*.swp', '**/*.swo', '**/*~', '**/.env',
]

const DEFAULT_TIERS := {
	'base': {'include': DEFAULT_INCLUDE, 'exclude': DEFAULT_EXCLUDE},
	'android': {'include': [], 'exclude': ['ios/**', '*.ipa', '*.xcarchive']},
	'ios': {'include': [], 'exclude': ['android/**', '*.apk', '*.aab', '.gradle/**']},
}


## Files the CLI would ship for `platform` ('android' or 'ios'), sorted like `LC_ALL=C sort`.
## Any warning about the globs found in `shipthis.json` is appended to `warnings`.
static func get_files_to_ship(path: String, platform: String, warnings: PackedStringArray) -> PackedStringArray:
	var rules := _ruleset(path, platform)
	var warning: String = rules['warning']
	if not warning.is_empty():
		warnings.append(warning)

	var include := _compile(rules['include'])
	var exclude := _compile(rules['exclude'])
	var exclude_dirs := _compile_dir_patterns(rules['exclude'])

	var files := PackedStringArray()
	_collect_files(path, '', include, exclude, exclude_dirs, files)
	files.sort()
	return files


static func _ruleset(path: String, platform: String) -> Dictionary:
	var config_path := path.path_join('shipthis.json')
	var config := _read_config(config_path)
	var shipped: Variant = config.get('shippedFilesGlobs')
	var ignored: Variant = config.get('ignoredFilesGlobs')
	var globs: Variant = config.get('globs')

	var has_shipped := _is_list(shipped)
	var has_ignored := _is_list(ignored)
	if not has_shipped and not has_ignored:
		var warning := ''
		if _is_old_default_exclude(globs):
			warning = WARN_OLD_DEFAULT_EXCLUDE
		elif FileAccess.file_exists(config_path) and globs == null:
			# No shipthis.json means there is no file to put globs in, so no warning.
			warning = WARN_MISSING_GLOBS
		return _with_defaults(globs, platform, warning)

	var shipped_globs := _strings(shipped)
	var ignored_globs := _strings(ignored)
	var legacy_defaults := (
		has_shipped and has_ignored
		and _strings(shipped, true) == DEFAULT_INCLUDE
		and (_strings(ignored, true) == LEGACY_IGNORED or _strings(ignored, true) == OLD_LEGACY_IGNORED)
	)

	if not legacy_defaults:
		# Custom legacy globs are honoured as-is, without platform rules.
		return {
			'include': shipped_globs if has_shipped else DEFAULT_INCLUDE,
			'exclude': ignored_globs if has_ignored else DEFAULT_EXCLUDE,
			'warning': WARN_UPGRADE_GLOBS,
		}

	return _with_defaults(globs, platform, WARN_LEGACY_DEFAULT)


static func _read_config(path: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	return parsed if parsed is Dictionary else {}


## Merge the configured tiers with the defaults, then apply the platform tier.
static func _with_defaults(globs: Variant, platform: String, warning: String) -> Dictionary:
	var tiers := {}
	for tier: String in DEFAULT_TIERS:
		var defaults: Dictionary = DEFAULT_TIERS[tier]
		var resolved := {}
		for key: String in defaults:
			var value := _tier_list(globs, tier, key, defaults[key])
			if tier == 'base' and key == 'exclude' and _strings(value, true) == LEGACY_IGNORED:
				# An unchanged old default list is replaced by the current one.
				value = DEFAULT_EXCLUDE
			resolved[key] = value
		tiers[tier] = resolved

	var platform_rules: Dictionary = tiers.get(platform, {'include': [], 'exclude': []})
	var include := PackedStringArray(tiers['base']['include'])
	include.append_array(platform_rules['include'])
	var exclude := PackedStringArray(tiers['base']['exclude'])
	exclude.append_array(platform_rules['exclude'])

	return {'include': include, 'exclude': exclude, 'warning': warning}


static func _tier_list(globs: Variant, tier: String, key: String, fallback: PackedStringArray) -> PackedStringArray:
	if globs is Dictionary:
		var rules: Variant = globs.get(tier)
		if rules is Dictionary:
			var value: Variant = rules.get(key)
			if _is_list(value):
				return _strings(value)
	return fallback


static func _is_old_default_exclude(globs: Variant) -> bool:
	var exclude := _tier_list(globs, 'base', 'exclude', PackedStringArray())
	return not exclude.is_empty() and _strings(exclude, true) == LEGACY_IGNORED


static func _is_list(value: Variant) -> bool:
	return value is Array or value is PackedStringArray


## JSON gives Array, while the defaults are PackedStringArray. `trim` mirrors the
## CLI's normalization before it compares glob lists with known defaults.
static func _strings(value: Variant, trim := false) -> PackedStringArray:
	var out := PackedStringArray()
	if not _is_list(value):
		return out
	for item in value:
		var glob: String = str(item)
		if trim:
			glob = glob.strip_edges()
		if not trim or not glob.is_empty():
			out.append(glob)
	return out


static func _compile(patterns: PackedStringArray) -> Array[RegEx]:
	var compiled: Array[RegEx] = []
	for pattern in patterns:
		# A trailing '/' matches directories only; we only ship files.
		if pattern.is_empty() or pattern.ends_with('/'):
			continue
		var regex := RegEx.new()
		if regex.compile(_regex_for(pattern)) == OK:
			compiled.append(regex)
	return compiled


static func _matches_any(path: String, patterns: Array[RegEx]) -> bool:
	for pattern in patterns:
		if pattern.search(path) != null:
			return true
	return false


## fast-glob only uses ignore patterns to prune a directory when the pattern is
## static (no glob magic in its last segment) or ends in `/**`. Dynamic patterns
## such as `*.xcarchive` are matched against files only, so a directory with
## that name is still traversed and its contents can be shipped.
static func _compile_dir_patterns(patterns: PackedStringArray) -> Array[RegEx]:
	var compiled: Array[RegEx] = []
	for pattern in patterns:
		var name := pattern.trim_suffix('/')
		if name.is_empty():
			continue
		if name.ends_with('/**'):
			# Match the directory itself, so `**/.idea/**` prunes `.idea/`.
			name = name.substr(0, name.length() - 3)
		elif _has_magic(name.get_file()):
			continue
		var regex := RegEx.new()
		if regex.compile(_regex_for(name)) == OK:
			compiled.append(regex)
	return compiled


static func _has_magic(text: String) -> bool:
	return text.contains('*') or text.contains('?') or text.contains('[') or text.contains('{')


static func _collect_files(
	root: String,
	relative_dir: String,
	include: Array[RegEx],
	exclude: Array[RegEx],
	exclude_dirs: Array[RegEx],
	files: PackedStringArray,
) -> void:
	var dir := DirAccess.open(root if relative_dir.is_empty() else root.path_join(relative_dir))
	if dir == null:
		return

	dir.set_include_hidden(true)
	dir.list_dir_begin()
	var entry := dir.get_next()
	while entry != '':
		if entry != '.' and entry != '..':
			var relative := relative_dir.path_join(entry) if not relative_dir.is_empty() else entry
			if dir.current_is_dir():
				if not _matches_any(relative, exclude_dirs):
					_collect_files(root, relative, include, exclude, exclude_dirs, files)
			elif _matches_any(relative, include) and not _matches_any(relative, exclude):
				files.append(relative)
		entry = dir.get_next()
	dir.list_dir_end()


## fast-glob to regex: `*` stays inside a path segment, `**/` spans directories.
static func _regex_for(pattern: String) -> String:
	return '^' + _regex_body(pattern) + '$'


static func _regex_body(pattern: String) -> String:
	var out := ''
	var i := 0
	while i < pattern.length():
		var c := pattern[i]
		if c == '*':
			if i + 1 < pattern.length() and pattern[i + 1] == '*':
				while i + 1 < pattern.length() and pattern[i + 1] == '*':
					i += 1
				if i + 1 < pattern.length() and pattern[i + 1] == '/':
					out += '(?:.*/)?'
					i += 2
				else:
					out += '.*'
					i += 1
			else:
				out += '[^/]*'
				i += 1
		elif c == '?':
			out += '[^/]'
			i += 1
		elif c == '[':
			var close := _class_end(pattern, i)
			if close > i + 1:
				var chars := pattern.substr(i + 1, close - i - 1)
				out += '[' + ('^' + chars.substr(1) if chars.begins_with('!') else chars) + ']'
				i = close + 1
			else:
				out += '\\['
				i += 1
		elif c == '{':
			var braces := _braces(pattern, i)
			if braces.is_empty():
				out += '\\{'
				i += 1
			else:
				var parts := PackedStringArray()
				for alternative in braces['alternatives']:
					parts.append(_regex_body(alternative))
				out += '(?:' + '|'.join(parts) + ')'
				i = braces['end'] + 1
		else:
			out += '\\' + c if c in ['.', '(', ')', '+', '^', '$', '|', '\\', '}', ']'] else c
			i += 1
	return out


static func _class_end(pattern: String, start: int) -> int:
	var i := start + 1
	if i < pattern.length() and (pattern[i] == '!' or pattern[i] == '^'):
		i += 1
	if i < pattern.length() and pattern[i] == ']':
		i += 1
	while i < pattern.length() and pattern[i] != ']':
		i += 1
	return i if i < pattern.length() else start


## Alternatives and closing index of a brace group, or {} if there is no match.
static func _braces(pattern: String, start: int) -> Dictionary:
	var alternatives := PackedStringArray()
	var part_start := start + 1
	var depth := 1
	for i in range(start + 1, pattern.length()):
		var c := pattern[i]
		if c == '{':
			depth += 1
		elif c == '}':
			depth -= 1
			if depth == 0:
				alternatives.append(pattern.substr(part_start, i - part_start))
				return {'end': i, 'alternatives': alternatives}
		elif c == ',' and depth == 1:
			alternatives.append(pattern.substr(part_start, i - part_start))
			part_start = i + 1
	return {}

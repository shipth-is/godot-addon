extends RefCounted

const STGlob = preload("res://addons/shipthis-v2/utils/glob.gd")

# Expected output is read from tests/fixtures/file_selection/<name>/expected/.
# Those files are the CLI's `shipthis game ship --dryRun` output (LC_ALL=C sort).

static func _expect_fixture(ctx: TestRunnerContext, fixture: String) -> void:
	var project:= ctx.get_fixture_project(fixture)
	var expected:= ctx.get_fixture_path(fixture).path_join('expected')

	# Some fixtures expect a `.git/.gitkeep` in their output. Git refuses to
	# track files inside a `.git/` directory, so recreate it at runtime to make
	# the fixture work on a fresh checkout (CI) as well as locally.
	var gitkeep := project.path_join('.git/.gitkeep')
	DirAccess.make_dir_recursive_absolute(gitkeep.get_base_dir())
	if not FileAccess.file_exists(gitkeep):
		var file := FileAccess.open(gitkeep, FileAccess.WRITE)
		file.close()

	for platform: String in ['android', 'ios']:
		var files:= ctx.load_file_lines(expected.path_join(platform + '.txt'))
		var expected_warnings:= ctx.load_file_lines(expected.path_join(platform + '.warnings.txt'))

		var warnings := PackedStringArray()
		ctx.expect(STGlob.get_files_to_ship(project, platform, warnings), files)
		ctx.expect(warnings, expected_warnings)


static func matches_the_cli_file_selection_for_basic(ctx: TestRunnerContext) -> void:
	_expect_fixture(ctx, 'file_selection/basic')


static func matches_the_cli_file_selection_for_new_globs(ctx: TestRunnerContext) -> void:
	_expect_fixture(ctx, 'file_selection/new_globs')


static func matches_the_cli_file_selection_for_old_default_globs(ctx: TestRunnerContext) -> void:
	_expect_fixture(ctx, 'file_selection/old_default_globs')


static func matches_the_cli_file_selection_for_custom_globs(ctx: TestRunnerContext) -> void:
	_expect_fixture(ctx, 'file_selection/custom_globs')


static func matches_the_cli_file_selection_for_legacy_default(ctx: TestRunnerContext) -> void:
	_expect_fixture(ctx, 'file_selection/legacy_default')


static func matches_the_cli_file_selection_for_legacy_custom(ctx: TestRunnerContext) -> void:
	_expect_fixture(ctx, 'file_selection/legacy_custom')


# A static exclude such as `.git` must prune the whole directory, while a normal
# file outside it is still shipped. Uses user:// so it works on a fresh clone
# (the fixture projects' `.git/` directories are not tracked by git).
static func excludes_static_directories(ctx: TestRunnerContext) -> void:
	var project := 'user://shipthis_glob_test'
	DirAccess.make_dir_recursive_absolute(project.path_join('.git/objects'))
	for path: String in ['.git/objects/keep.bin', 'keep.txt']:
		var file := FileAccess.open(project.path_join(path), FileAccess.WRITE)
		file.store_string(path)
		file.close()

	var warnings := PackedStringArray()
	var files := STGlob.get_files_to_ship(project, 'android', warnings)
	ctx.expect(files.has('keep.txt'))
	ctx.expect(not files.has('.git/objects/keep.bin'))

	for path: String in ['.git/objects/keep.bin', '.git/objects', '.git', 'keep.txt', '']:
		DirAccess.remove_absolute(project.path_join(path))

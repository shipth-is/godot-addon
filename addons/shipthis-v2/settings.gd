extends RefCounted

const ROOT = 'shipthis'
const EDITOR_ROOT = 'shipthis'
const CONFIG:= {
	'domain': {
		'editor': true,
		'default': '',
		'type': TYPE_STRING,
		'hint': PROPERTY_HINT_PLACEHOLDER_TEXT,
		'hint_string': 'shipth.is (default)',
	},
	'automatically_open_logs_in_browser': {
		'category': 'general',
		'basic': true,
		'default': false,
		'type': TYPE_BOOL,
	},
	'follow_cloud_build_logs': {
		'category': 'general',
		'basic': true,
		'default': true,
		'type': TYPE_BOOL,
	},
}


static func _get_key(name: String) -> String:
	var config:= CONFIG[name] as Dictionary
	var root := EDITOR_ROOT if config.get('editor', false) else ROOT
	if config.get('editor', false):
		return '%s/%s' % [root, name]
	return '%s/%s/%s' % [root, config.category, name]


static func _get_settings(name: String) -> Object:
	var config:= CONFIG[name] as Dictionary
	if config.get('editor', false):
		if Engine.is_editor_hint() and EditorInterface.has_method(&"get_editor_settings"):
			return EditorInterface.get_editor_settings()
		return null
	return ProjectSettings


static func setup_settings() -> void:
	const OPTIONAL_PROPERTY_INFO = [
		'hint',
		'hint_string',
	];

	for name: String in CONFIG.keys():
		var config:= CONFIG[name] as Dictionary
		var key = _get_key(name)
		var settings := _get_settings(name)
		if settings == null:
			continue

		var property_info:= {
			"name": key,
			"type": config.type,
		}
		for info: String in OPTIONAL_PROPERTY_INFO:
			if config.has(info):
				property_info.merge({ info: config.get(info) })

		settings.set_setting(key, _get_config(name))
		settings.add_property_info(property_info)

		if config.get('editor', false):
			settings.set_initial_value(key, config.default, false)
		else:
			settings.set_initial_value(key, config.default)
			settings.set_as_basic(key, config.basic)



static func _get_config(name: String) -> Variant:
	var key = _get_key(name)
	var settings := _get_settings(name)
	if settings != null and settings.has_setting(key):
		if CONFIG[name].get('editor', false):
			return settings.get_setting(key)
		return settings.get_setting_with_override(key)
	else:
		return CONFIG[name].default



static var domain: String:
	get(): return str(_get_config('domain'))


static var open_logs_in_browser: bool:
	get(): return bool(_get_config('automatically_open_logs_in_browser'))


static var follow_cloud_build_logs: bool:
	get(): return is_headless or bool(_get_config('follow_cloud_build_logs'))


static var is_headless: bool:
	get(): return DisplayServer.get_name() == "headless"

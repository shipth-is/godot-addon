extends RefCounted

const ROOT = 'shipthis'
const CONFIG:= {
	'domain': {
		'category': 'general',
		'basic': false,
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
	'show_build_logs_in_output': {
		'category': 'general',
		'basic': true,
		'default': true,
		'type': TYPE_BOOL,
	},
}


static func _get_key(name: String) -> String:
	return '%s/%s/%s' % [
		ROOT,
		CONFIG[name].category,
		name]


static func setup_settings() -> void:
	const OPTIONAL_PROPERTY_INFO = [
		'hint',
		'hint_string',
	];

	for name: String in CONFIG.keys():
		var config:= CONFIG[name] as Dictionary
		var key = _get_key(name)

		ProjectSettings.set_setting(key, _get_config(name))
		ProjectSettings.set_initial_value(key, config.default)
		ProjectSettings.set_as_basic(key, config.basic)

		var property_info:= {
			"name": key,
			"type": config.type,
		}
		for info: String in OPTIONAL_PROPERTY_INFO:
			if config.has(info):
				property_info.merge({ info: config.get(info) })
		ProjectSettings.add_property_info(property_info)



static func _get_config(name: String) -> Variant:
	var key = _get_key(name)
	if ProjectSettings.has_setting(key):
		return ProjectSettings.get_setting_with_override(key)
	else:
		return CONFIG[name].default



static var domain: String:
	get(): return _get_config('domain')


static var open_logs_in_browser: bool:
	get(): return bool(_get_config('automatically_open_logs_in_browser'))


static var show_build_logs_in_output: bool:
	get(): return is_headless or bool(_get_config('show_build_logs_in_output'))


static var is_headless: bool:
	get(): return DisplayServer.get_name() == "headless"

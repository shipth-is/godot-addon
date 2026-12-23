@tool
extends EditorExportPlatformExtension

const STSettings := preload("res://addons/shipthis-v2/settings.gd")

enum Mode { BACKGROUND, AWAIT, BLOCK }

var target := "Android"
var plugin  # the EditorPlugin in plugin.gd (untyped: it calls start_job)

var _logos: Dictionary[int, ImageTexture] = {}


func _get_name() -> String:
	return "ShipThis (%s)" % target


func _get_os_name() -> String:
	return target


func _get_logo(target_size:= 32, source_image:= preload("res://addons/shipthis-v2/assets/logo.png") as Texture2D) -> ImageTexture:
	var logo = _logos.get(target_size)

	if logo == null:
		var image := source_image.get_image()

		var size := floori(target_size * EditorInterface.get_editor_scale())
		image.resize(size, size, Image.INTERPOLATE_LANCZOS)

		logo = ImageTexture.create_from_image(image)
		_logos.set(target_size, logo)

	return logo


func _get_platform_features() -> PackedStringArray:
	return PackedStringArray(["mobile", target.to_lower()])


func _get_preset_features(_preset: EditorExportPreset) -> PackedStringArray:
	return PackedStringArray(["etc2", "astc"])


func _get_binary_extensions(_preset: EditorExportPreset) -> PackedStringArray:
	return PackedStringArray(["aab", "apk"]) if target == "Android" else PackedStringArray(["ipa"])


func _get_export_options() -> Array:
	var options := [
		{
			"name": "mock/signed_in",
			"type": TYPE_BOOL,
			"default_value": true,
		},
	]
	if target == "iOS":
		options.append({
			"name": "mock/ios_setup_done",
			"type": TYPE_BOOL,
			"default_value": false,
		})
	return options


## True when `platform_names` contains the native parent preset's platform.
## The ShipThis preset is not itself a parent: our build servers use the
## project's normal Android/iOS preset for the actual build settings.
static func has_parent_preset(platform_names: PackedStringArray, platform: String) -> bool:
	return platform_names.has(platform)


## Platform name of every export preset in res://export_presets.cfg.
## EditorExport's preset getters are not exposed to GDScript, and a preset's
## platform cannot be read from EditorExportPreset, so read the config file.
## This matches how the legacy wizard inspects presets (Step5InitialBuild.gd).
static func project_preset_platforms(config_path := "res://export_presets.cfg") -> PackedStringArray:
	var platforms := PackedStringArray()
	var config := ConfigFile.new()
	if config.load(config_path) != OK:
		return platforms
	for section in config.get_sections():
		if not String(section).begins_with("preset."):
			continue
		var platform := str(config.get_value(section, "platform", ""))
		if not platform.is_empty():
			platforms.append(platform)
	return platforms


func _has_valid_export_configuration(preset: EditorExportPreset, _debug: bool) -> bool:
	var errors := PackedStringArray()

	if not has_parent_preset(project_preset_platforms(), target):
		errors.append("No %s export preset found. Add one in Project → Export first; the %s preset supplies your project's build settings." % [target, target])

	if not preset.get_or_env("mock/signed_in", ""):
		errors.append("Not signed in. Use Project → Tools → ShipThis → Sign in.")

	if target == "iOS" and not preset.get_or_env("mock/ios_setup_done", ""):
		errors.append("iOS is not set up yet. Finish setup: https://shipth.is/games/<id>/setup/ios")

	set_config_error("\n".join(errors))

	return errors.is_empty()


func _has_valid_project_configuration(_preset: EditorExportPreset) -> bool:
	return true


func _export_project(_preset: EditorExportPreset, _debug: bool, path: String, _flags: int) -> Error:
	add_message(EXPORT_MESSAGE_INFO, "ShipThis", "Uploading your project to build it on ShipThis. You can follow the build in the Output panel. When it is finished, you can download it from the ShipThis dashboard.")
	if STSettings.is_headless:
		# --export-release tears the editor down as soon as this returns, so
		# block until the pipeline finishes (a coroutine would be cut off).
		return plugin.start_job_blocking(target, path)
	# In a real editor the job runs in the background behind the progress
	# dialog, driven by real frames, so the UI stays responsive.
	plugin.start_job(target, path)
	return OK


# One-click deploy: a "Ship" item in the run bar's deploy menu.

func _get_options_count() -> int:
	return 1


func _get_option_label(_device: int) -> String:
	return "Ship %s build" % target


func _get_option_tooltip(_device: int) -> String:
	return "Upload the project and build it in the cloud."


func _get_run_icon() -> ImageTexture:
	return _get_logo(16, preload("res://addons/shipthis-v2/assets/logo.svg") as Texture2D)


func _get_option_icon(_device: int) -> ImageTexture:
	return _get_logo(16, preload("res://addons/shipthis-v2/assets/logo.svg") as Texture2D)


func _poll_export() -> bool:
	return false


func _run(_preset: EditorExportPreset, _device: int, _debug_flags: int) -> Error:
	var ext := "aab" if target == "Android" else "ipa"
	var path := ProjectSettings.globalize_path("res://build/oneclick.%s" % ext)
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	plugin.start_job(target, path)
	return OK

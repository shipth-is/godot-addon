@tool
extends EditorExportPlatformExtension

## A fake "ShipThis (Android)" or "ShipThis (iOS)" export platform.
## The "Mode" option picks how _export_project waits for the fake cloud build:
## - Background: start the build, return at once, the file arrives later.
## - Await: `await` the build inside _export_project (does Godot wait for this?).
## - Block: loop with OS.delay_msec until the build ends (the editor freezes).

enum Mode { BACKGROUND, AWAIT, BLOCK }

var target := "Android"
var plugin  # the EditorPlugin in plugin.gd (untyped: it calls start_job)

var _logos: Dictionary[int, Texture2D] = {}


func _get_name() -> String:
	return "ShipThis (%s)" % target


func _get_os_name() -> String:
	return target


func _get_logo(target_size:= 32, source_image:= preload("res://addons/shipthis-v2/assets/logo.png") as Texture2D) -> Texture2D:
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


func _has_valid_export_configuration(preset: EditorExportPreset, _debug: bool) -> bool:
	var errors := PackedStringArray()

	## TODO: Check if there is a parent Android, and iOS preset

	if not preset.get_or_env("mock/signed_in", ""):
		errors.append("Not signed in. Use Project → Tools → ShipThis → Sign in.")

	if target == "iOS" and not preset.get_or_env("mock/ios_setup_done", ""):
		errors.append("iOS is not set up yet. Finish setup: https://shipth.is/games/<id>/setup/ios")

	set_config_error("\n".join(errors))

	return errors.is_empty()


func _has_valid_project_configuration(_preset: EditorExportPreset) -> bool:
	return true


func _export_project(_preset: EditorExportPreset, _debug: bool, path: String, _flags: int) -> Error:
	plugin.start_job(target, path)
	add_message(EXPORT_MESSAGE_INFO, "ShipThis", "Zipping your project to send it to ShipThis's servers. Follow it in the export dialog. The file will be saved to " + path)
	return OK


# One-click deploy: a "Ship" item in the run bar's deploy menu.

func _get_options_count() -> int:
	return 1


func _get_option_label(_device: int) -> String:
	return "Ship %s build" % target


func _get_option_tooltip(_device: int) -> String:
	return "Upload the project and build it in the cloud."


func _get_run_icon() -> Texture2D:
	return _get_logo(16, preload("res://addons/shipthis-v2/assets/logo.svg") as Texture2D)


func _get_option_icon(_device: int) -> Texture2D:
	return _get_logo(16, preload("res://addons/shipthis-v2/assets/logo.svg") as Texture2D)


func _poll_export() -> bool:
	return false


func _run(preset: EditorExportPreset, _device: int, _debug_flags: int) -> Error:
	var ext := "aab" if target == "Android" else "ipa"
	var path := ProjectSettings.globalize_path("res://build/oneclick.%s" % ext)
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var seconds: float = preset.get_or_env("mock/build_seconds", "")
	plugin.start_job(target, path, seconds)
	return OK

extends RefCounted

const ZipStep = preload("res://addons/shipthis-v2/ship_job/steps/zip_step.gd")
const ShipContext = preload("res://addons/shipthis-v2/ship_job/ship_context.gd")


class StubPlugin:
	const TEMP_DIR := "res://.godot/shipth-is/"


static func declares_its_own_progress_weight(ctx: TestRunnerContext) -> void:
	var step := ZipStep.new()
	ctx.expect(step.label, "Zipping project")
	ctx.expect(is_equal_approx(step.weight, 0.3), true)
	step.free()


static func zip_path_uses_the_plugin_temp_dir(ctx: TestRunnerContext) -> void:
	var expected_dir := ProjectSettings.globalize_path("res://.godot/shipth-is").trim_suffix("/")
	var with_plugin := ShipContext.new()
	with_plugin.plugin = StubPlugin.new()
	with_plugin.target = "Android"
	ctx.expect(ZipStep.get_zip_path(with_plugin),
		expected_dir.path_join("shipthis-android.zip"))

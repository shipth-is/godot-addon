extends RefCounted

const STExportPlatform = preload("res://addons/shipthis-v2/export_platform.gd")


static func _fixture(ctx: TestRunnerContext, name: String) -> String:
	return ProjectSettings.globalize_path(ctx.get_fixture_path('export_presets').path_join(name + '.cfg'))


static func has_parent_preset_finds_android(ctx: TestRunnerContext) -> void:
	var platforms := PackedStringArray(['iOS', 'Android', 'ShipThis (Android)'])
	ctx.expect(STExportPlatform.has_parent_preset(platforms, 'Android'), true)


static func has_parent_preset_finds_ios(ctx: TestRunnerContext) -> void:
	var platforms := PackedStringArray(['Android', 'iOS', 'ShipThis (iOS)'])
	ctx.expect(STExportPlatform.has_parent_preset(platforms, 'iOS'), true)


static func has_parent_preset_rejects_missing_platform(ctx: TestRunnerContext) -> void:
	var platforms := PackedStringArray(['iOS', 'ShipThis (Android)'])
	ctx.expect(STExportPlatform.has_parent_preset(platforms, 'Android'), false)


static func has_parent_preset_rejects_empty_list(ctx: TestRunnerContext) -> void:
	ctx.expect(STExportPlatform.has_parent_preset(PackedStringArray(), 'Android'), false)


static func project_preset_platforms_reads_android_fixture(ctx: TestRunnerContext) -> void:
	var platforms := STExportPlatform.project_preset_platforms(_fixture(ctx, 'android'))
	ctx.expect(platforms, PackedStringArray(['Android', 'ShipThis (Android)']))
	ctx.expect(STExportPlatform.has_parent_preset(platforms, 'Android'), true)


static func project_preset_platforms_reads_ios_fixture(ctx: TestRunnerContext) -> void:
	var platforms := STExportPlatform.project_preset_platforms(_fixture(ctx, 'ios'))
	ctx.expect(platforms, PackedStringArray(['iOS', 'ShipThis (iOS)']))
	ctx.expect(STExportPlatform.has_parent_preset(platforms, 'iOS'), true)


static func project_preset_platforms_matches_by_platform_not_name(ctx: TestRunnerContext) -> void:
	var platforms := STExportPlatform.project_preset_platforms(_fixture(ctx, 'named_android'))
	ctx.expect(platforms, PackedStringArray(['Android']))
	ctx.expect(STExportPlatform.has_parent_preset(platforms, 'Android'), true)


static func project_preset_platforms_returns_empty_for_no_presets(ctx: TestRunnerContext) -> void:
	var platforms := STExportPlatform.project_preset_platforms(_fixture(ctx, 'empty'))
	ctx.expect(platforms, PackedStringArray())
	ctx.expect(STExportPlatform.has_parent_preset(platforms, 'Android'), false)
	ctx.expect(STExportPlatform.has_parent_preset(platforms, 'iOS'), false)


static func project_preset_platforms_returns_empty_for_missing_file(ctx: TestRunnerContext) -> void:
	var platforms := STExportPlatform.project_preset_platforms(_fixture(ctx, 'does_not_exist'))
	ctx.expect(platforms, PackedStringArray())

extends RefCounted


static func builds_the_correct_list_of_files_with_a_basic_setup(ctx) -> void:
	var dir = ctx.get_fixture_project('file_selection/basic')

	ctx.expect(ShipThisGlob.get_files_to_ship(dir), [
		'export_presets.cfg',
		'icon.svg',
		'icon.svg.import',
		'project.godot',
		'scenes/main.tscn',
		'scripts/player.gd',
	] as PackedStringArray)

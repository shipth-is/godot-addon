extends RefCounted

# Expected output is read from tests/fixtures/file_selection/<name>/expected/.
# Those files are the CLI's `shipthis game ship --dryRun` output (LC_ALL=C sort).

static func _expect_fixture(ctx: TestRunnerContext, fixture: String) -> void:
	var project:= ctx.get_fixture_project(fixture)
	var expected:= ctx.get_fixture_path(fixture).path_join('expected')

	for platform: String in ['android', 'ios']:
		var files:= ctx.load_file_lines(expected.path_join(platform + '.txt'))
		var expected_warnings:= ctx.load_file_lines(expected.path_join(platform + '.warnings.txt'))

		var warnings := PackedStringArray()
		ctx.expect(ShipThisGlob.get_files_to_ship(project, platform, warnings), files)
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

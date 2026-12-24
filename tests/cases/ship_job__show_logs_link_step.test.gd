extends RefCounted

const STPlugin = preload("res://addons/shipthis-v2/plugin.gd")
const STAuth = preload("res://addons/shipthis-v2/services/auth.gd")
const STSettings = preload("res://addons/shipthis-v2/settings.gd")
const STShipContext = preload("res://addons/shipthis-v2/ship_job/ship_context.gd")
const STShowLogsLinkStep = preload("res://addons/shipthis-v2/ship_job/steps/show_logs_link_step.gd")

const PROJECT_PATH := "user://shipthis-link-step-project.json"

# Captured output of the last step run.
static var _logs: Array = []
static var _progress: Array = []


static func _reset() -> void:
	_logs = []
	_progress = []
	STAuth.web_url_override = ""
	STAuth.project_file_path_override = ""
	STSettings.setup_settings()
	EditorInterface.get_editor_settings().set_setting(STSettings._get_key('domain'), "")
	ProjectSettings.set_setting("shipthis/general/open_logs_in_browser", false)


static func _write_project(id: String) -> void:
	STAuth.project_file_path_override = ProjectSettings.globalize_path(PROJECT_PATH)
	var file := FileAccess.open(PROJECT_PATH, FileAccess.WRITE)
	file.store_string(JSON.stringify({"project": {"id": id}}))
	file.close()


static func _run_step(job_id: String = "") -> Error:
	var ctx := STShipContext.new()
	ctx.job_id = job_id
	var step := STShowLogsLinkStep.new()
	step.logged.connect(_on_log)
	step.progressed.connect(_on_progress)
	var err: Error = await step.run(ctx)
	step.free()
	return err


static func _on_log(level: STPlugin.LogLevel, line: String) -> void:
	_logs.append([level, line])


static func _on_progress(fraction: float) -> void:
	_progress.append(fraction)


static func logs_jobs_url_with_short_project_id(ctx: TestRunnerContext) -> void:
	_reset()
	_write_project("abcdef1234567890")
	var err: Error = await _run_step("job-123")
	ctx.expect(err, OK)
	ctx.expect(_logs, [[STPlugin.LogLevel.INFO, "View build logs: [url]https://shipth.is/games/abcdef12/job/job-123/full[/url]"]])
	ctx.expect(_progress, [0.0, 1.0])
	_reset()


static func logs_jobs_url_with_custom_web_url(ctx: TestRunnerContext) -> void:
	_reset()
	_write_project("short")
	STAuth.web_url_override = "https://custom.example.com/"
	await _run_step("job-456")
	ctx.expect(_logs[0][1], "View build logs: [url]https://custom.example.com/games/short/job/job-456/full[/url]")
	_reset()


static func missing_project_id_warns_and_succeeds(ctx: TestRunnerContext) -> void:
	_reset()
	STAuth.project_file_path_override = ProjectSettings.globalize_path("user://does-not-exist-xyz.json")
	var err: Error = await _run_step()
	ctx.expect(err, OK)
	ctx.expect(_logs, [[STPlugin.LogLevel.WARN, "No project id: cannot show build logs link"]])
	_reset()

extends RefCounted

const GetUploadUrlStep = preload("res://addons/shipthis-v2/ship_job/steps/get_upload_url.gd")
const STShipContext = preload("res://addons/shipthis-v2/ship_job/ship_context.gd")
const STAuth = preload("res://addons/shipthis-v2/utils/auth.gd")

const AUTH_PATH := "user://shipthis-step-auth.json"
const PROJECT_PATH := "user://shipthis-step-project.json"


class Recorder:
	var progress := []
	var logs := []

	func listen(step) -> void:
		step.progressed.connect(_on_progress)
		step.logged.connect(_on_log)

	func _on_progress(fraction: float) -> void:
		progress.append(snappedf(fraction, 0.001))

	func _on_log(_level, line: String) -> void:
		logs.append(line)


static func declares_progress_weight_and_label(ctx: TestRunnerContext) -> void:
	var step := GetUploadUrlStep.new()
	ctx.expect(step.label, "Requesting upload ticket")
	ctx.expect(step.weight, 0.1)
	step.free()


static func missing_token_fails_without_request(ctx: TestRunnerContext) -> void:
	_set_creds("", "project-1")
	var setup := _make_step()
	var result: Error = await setup[0].run(setup[1])
	setup[0].free()
	_reset()

	ctx.expect(result, ERR_INVALID_PARAMETER)
	ctx.expect((setup[2] as Recorder).logs.has("Not logged in to ShipThis: run `shipthis login` first"), true)
	ctx.expect((setup[2] as Recorder).progress, [0.0])


static func missing_project_id_fails(ctx: TestRunnerContext) -> void:
	_set_creds("a-jwt", "")
	var setup := _make_step()
	var result: Error = await setup[0].run(setup[1])
	setup[0].free()
	_reset()

	ctx.expect(result, ERR_INVALID_PARAMETER)
	ctx.expect((setup[2] as Recorder).logs.has("No project id found in shipthis.json"), true)


static func error_message_extracts_api_error(ctx: TestRunnerContext) -> void:
	ctx.expect(GetUploadUrlStep._error_message('{"error":"Nope"}'), "Nope")
	ctx.expect(GetUploadUrlStep._error_message(""), "no response body")


static func is_success_matches_2xx(ctx: TestRunnerContext) -> void:
	ctx.expect(GetUploadUrlStep.is_success(200), true)
	ctx.expect(GetUploadUrlStep.is_success(299), true)
	ctx.expect(GetUploadUrlStep.is_success(401), false)


static func _set_creds(token: String, project_id: String) -> void:
	var auth_path := ProjectSettings.globalize_path(AUTH_PATH)
	var project_path := ProjectSettings.globalize_path(PROJECT_PATH)
	_write_path(auth_path, '{"shipThisUser":{"jwt":"%s"}}' % token)
	_write_path(project_path, '{"project":{"id":"%s"}}' % project_id)
	STAuth.auth_file_path_override = auth_path
	STAuth.project_file_path_override = project_path


static func _reset() -> void:
	STAuth.auth_file_path_override = ""
	STAuth.project_file_path_override = ""


static func _write_path(path: String, text: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()


static func _make_step() -> Array:
	var step := GetUploadUrlStep.new()
	var step_ctx := STShipContext.new()
	var recorder := Recorder.new()
	recorder.listen(step)
	return [step, step_ctx, recorder]

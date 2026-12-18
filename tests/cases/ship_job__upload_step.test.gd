extends RefCounted

const UploadStep = preload("res://addons/shipthis-v2/ship_job/steps/upload_step.gd")
const STShipContext = preload("res://addons/shipthis-v2/ship_job/ship_context.gd")

const ZIP_PATH := "user://shipthis-upload-step.zip"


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
	var step := UploadStep.new()
	ctx.expect(step.label, "Uploading to server")
	ctx.expect(is_equal_approx(step.weight, 0.5), true)
	step.free()


static func missing_zip_fails_without_request(ctx: TestRunnerContext) -> void:
	_write_zip(false)
	var setup := _make_step("")
	var result: Error = await setup[0].run(setup[1])
	setup[0].free()

	ctx.expect(result, ERR_FILE_NOT_FOUND)
	ctx.expect((setup[2] as Recorder).progress, [0.0])


static func missing_upload_url_fails(ctx: TestRunnerContext) -> void:
	_write_zip(true)
	var setup := _make_step("")
	var result: Error = await setup[0].run(setup[1])
	setup[0].free()
	_erase_zip()

	ctx.expect(result, ERR_INVALID_PARAMETER)
	ctx.expect((setup[2] as Recorder).logs.has("No upload url: request an upload ticket first"), true)


static func error_message_extracts_s3_details(ctx: TestRunnerContext) -> void:
	ctx.expect(UploadStep._error_message(
		'<Error><Code>AccessDenied</Code><Message>Nope</Message></Error>'),
		"AccessDenied - Nope")
	ctx.expect(UploadStep._error_message(""), "no response body")
	ctx.expect(UploadStep._error_message("garbage response"), "garbage response")


static func is_success_matches_2xx(ctx: TestRunnerContext) -> void:
	ctx.expect(UploadStep.is_success(200), true)
	ctx.expect(UploadStep.is_success(299), true)
	ctx.expect(UploadStep.is_success(403), false)


static func _make_step(upload_url: String) -> Array:
	var step := UploadStep.new()
	var step_ctx := STShipContext.new()
	step_ctx.zip_path = ProjectSettings.globalize_path(ZIP_PATH)
	step_ctx.upload_url = upload_url
	var recorder := Recorder.new()
	recorder.listen(step)
	return [step, step_ctx, recorder]


static func _write_zip(exists: bool) -> void:
	var path := ProjectSettings.globalize_path(ZIP_PATH)
	if not exists:
		_erase_zip()
		return
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_buffer(PackedByteArray([0x50, 0x4b, 0x03, 0x04]))
	file.close()


static func _erase_zip() -> void:
	var path := ProjectSettings.globalize_path(ZIP_PATH)
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)

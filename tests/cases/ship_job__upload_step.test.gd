extends RefCounted

const UploadStep = preload("res://addons/shipthis-v2/ship_job/steps/upload_step.gd")
const STShipContext = preload("res://addons/shipthis-v2/ship_job/ship_context.gd")

const ZIP_PATH := "user://shipthis-upload-step-test.zip"
const PAYLOAD := "shipthis-upload-payload"
const OK_RESPONSE := "HTTP/1.1 200 OK\r\nContent-Length: 2\r\nConnection: close\r\n\r\nok"
const ERROR_RESPONSE := "HTTP/1.1 500 Internal Server Error\r\nContent-Length: 0\r\nConnection: close\r\n\r\n"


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


class ServerState:
	var done := false
	var request := PackedByteArray()


static func parses_urls_and_status_codes(ctx: TestRunnerContext) -> void:
	ctx.expect(UploadStep._parse_url("https://example.com/up?a=1"), {
		"host": "example.com", "port": 443, "path": "/up?a=1", "is_https": true,
	})
	ctx.expect(UploadStep._parse_url("http://127.0.0.1:8080/up"), {
		"host": "127.0.0.1", "port": 8080, "path": "/up", "is_https": false,
	})
	ctx.expect(UploadStep._parse_url("ftp://example.com/up"), {})
	ctx.expect(UploadStep.is_success(200), true)
	ctx.expect(UploadStep.is_success(404), false)


static func missing_url_fails_without_reporting_progress(ctx: TestRunnerContext) -> void:
	var setup := _make_step("")
	var step = setup[0]
	var step_ctx = setup[1]
	var recorder = setup[2]

	var result: Error = await step.run(step_ctx)

	ctx.expect(result, ERR_INVALID_PARAMETER)
	ctx.expect(recorder.progress, [])
	ctx.expect(recorder.logs.has("No upload_url configured"), true)
	step.free()


static func streams_put_to_local_server_with_progress(ctx: TestRunnerContext) -> void:
	var payload := PAYLOAD.to_utf8_buffer()
	_make_zip(payload)
	var server := TCPServer.new()
	ctx.expect(server.listen(0, "127.0.0.1"), OK)
	var port := server.get_local_port()
	var setup := _make_step("http://127.0.0.1:%d/upload?token=abc" % port)
	var step = setup[0]
	var step_ctx = setup[1]
	var recorder = setup[2]
	var state := ServerState.new()

	_serve_once(server, state, payload.size(), OK_RESPONSE)
	var result: Error = await step.run(step_ctx)
	await _wait_for_done(state)

	step.free()

	ctx.expect(result, OK)
	var request_text := state.request.get_string_from_ascii()
	ctx.expect(request_text.begins_with("PUT /upload?token=abc HTTP/1.1\r\n"), true)
	ctx.expect(request_text.contains("Host: 127.0.0.1:%d\r\n" % port), true)
	ctx.expect(request_text.contains("Content-Type: application/octet-stream\r\n"), true)
	ctx.expect(request_text.contains("Content-Length: %d\r\n" % payload.size()), true)
	var header_end := request_text.find("\r\n\r\n")
	ctx.expect(state.request.slice(header_end + 4), payload)
	ctx.expect(recorder.progress.front(), 0.0)
	ctx.expect(recorder.progress.back(), 1.0)


static func non_2xx_response_fails_the_step(ctx: TestRunnerContext) -> void:
	var payload := PAYLOAD.to_utf8_buffer()
	_make_zip(payload)
	var server := TCPServer.new()
	ctx.expect(server.listen(0, "127.0.0.1"), OK)
	var setup := _make_step("http://127.0.0.1:%d/upload" % server.get_local_port())
	var step = setup[0]
	var step_ctx = setup[1]
	var recorder = setup[2]
	var state := ServerState.new()

	_serve_once(server, state, payload.size(), ERROR_RESPONSE)
	var result: Error = await step.run(step_ctx)
	await _wait_for_done(state)

	step.free()

	ctx.expect(result, ERR_QUERY_FAILED)
	ctx.expect(recorder.progress.has(1.0), false)


static func cancelling_mid_upload_stops_the_step(ctx: TestRunnerContext) -> void:
	var payload := PackedByteArray()
	payload.resize(512 * 1024)
	payload.fill(65)
	_make_zip(payload)
	var server := TCPServer.new()
	ctx.expect(server.listen(0, "127.0.0.1"), OK)
	var setup := _make_step("http://127.0.0.1:%d/upload" % server.get_local_port())
	var step = setup[0]
	var step_ctx = setup[1]
	var recorder = setup[2]
	var state := ServerState.new()

	_serve_once(server, state, payload.size(), OK_RESPONSE)
	var cancel_on_progress := func(fraction: float) -> void:
		if fraction > 0.0:
			step.cancel()
	step.progressed.connect(cancel_on_progress)

	var result: Error = await step.run(step_ctx)
	await _wait_for_done(state)

	step.progressed.disconnect(cancel_on_progress)
	step.free()

	ctx.expect(result, FAILED)
	ctx.expect(recorder.progress.has(1.0), false)


static func _make_step(url: String) -> Array:
	var step := UploadStep.new()
	var step_ctx := STShipContext.new()
	step_ctx.upload_url = url
	step_ctx.zip_path = ZIP_PATH
	var recorder := Recorder.new()
	recorder.listen(step)
	return [step, step_ctx, recorder]


static func _make_zip(payload: PackedByteArray) -> void:
	DirAccess.make_dir_recursive_absolute(ZIP_PATH.get_base_dir())
	var file := FileAccess.open(ZIP_PATH, FileAccess.WRITE)
	file.store_buffer(payload)
	file.close()


static func _frame() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null:
		await tree.process_frame


static func _wait_for_done(state: ServerState) -> void:
	var start := Time.get_ticks_msec()
	while not state.done and Time.get_ticks_msec() - start < 5000:
		await _frame()


## Minimal one-shot HTTP endpoint: reads the request, replies with `response`.
static func _serve_once(server: TCPServer, state: ServerState, expected_body: int, response: String) -> void:
	var peer: StreamPeerTCP = null
	var start := Time.get_ticks_msec()
	while peer == null and Time.get_ticks_msec() - start < 5000:
		peer = server.take_connection()
		if peer == null:
			await _frame()
	if peer == null:
		state.done = true
		return

	var data := PackedByteArray()
	var header_end := -1
	start = Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < 5000:
		var available := peer.get_available_bytes()
		if available > 0:
			var chunk := peer.get_data(available)
			if chunk[0] == OK:
				data.append_array(chunk[1])
			if header_end == -1:
				header_end = data.get_string_from_ascii().find("\r\n\r\n")
			if header_end != -1 and data.size() >= header_end + 4 + expected_body:
				break
		elif peer.get_status() != StreamPeerTCP.STATUS_CONNECTED:
			break
		await _frame()

	state.request = data
	peer.put_data(response.to_utf8_buffer())
	await _frame()
	peer.disconnect_from_host()
	state.done = true

@tool
extends "res://addons/shipthis-v2/ship_job/ship_step.gd"

## Uploads the zip produced by ZipStep. With an injected upload_url it performs
## a real HTTP PUT; without one it simulates progress so the mock export flow
## still completes end to end.

const TIMEOUT_SECONDS := 30.0

var _request: HTTPRequest


func _init() -> void:
	self.label = "Uploading to server"
	self.weight = 0.7


func run(ctx: STShipContext) -> Error:
	var url := ctx.upload_url
	if url.is_empty():
		url = str(ctx.config.get("upload_url", ""))
	if url.is_empty():
		self.logged.emit(STPlugin.LogLevel.DEBUG, "No upload_url configured - simulating upload")
		await _mock_upload(ctx)
		return OK

	var file := FileAccess.open(ctx.zip_path, FileAccess.READ)
	if file == null:
		self.logged.emit(STPlugin.LogLevel.ERROR, "Missing zip: %s, this is probably not your fault, rather a bug on the ShipThis Addon, please open an bug report https://github.com/shipth-is/godot-addon/issues/new" % ctx.zip_path)
		return ERR_FILE_NOT_FOUND
	var content := file.get_buffer(file.get_length())
	file.close()

	_request = HTTPRequest.new()
	_request.timeout = TIMEOUT_SECONDS
	add_child(_request)

	self.progressed.emit(0.0)
	self.logged.emit(STPlugin.LogLevel.INFO, "Uploading %d bytes to %s" % [content.size(), url])
	var err := _request.request_raw(url, PackedStringArray(), HTTPClient.METHOD_PUT, content)
	if err != OK:
		self.logged.emit(STPlugin.LogLevel.INFO, "Upload request failed: %s" % error_string(err))
		_free_request()
		return err

	var response: Array = await _request.request_completed
	_free_request()
	if ctx.cancelled:
		return FAILED
	if response.size() < 2:
		self.logged.emit(STPlugin.LogLevel.INFO, "Upload failed: empty response")
		return FAILED

	var result: int = response[0]
	var code: int = response[1]
	if result != HTTPRequest.RESULT_SUCCESS or not is_success(code):
		self.logged.emit(STPlugin.LogLevel.INFO, "Upload failed (result %d, HTTP %d)" % [result, code])
		return FAILED

	self.progressed.emit(1.0)
	self.logged.emit(STPlugin.LogLevel.INFO, "Upload finished (HTTP %d)" % code)
	return OK


func cancel() -> void:
	if _request != null and is_instance_valid(_request):
		_request.cancel_request()


static func is_success(code: int) -> bool:
	return code >= 200 and code < 300


func _mock_upload(ctx: STShipContext) -> void:
	for fraction in [0.25, 0.5, 0.75, 1.0]:
		if ctx.cancelled:
			return
		self.progressed.emit(fraction)
		await self.yield_frame()


func _free_request() -> void:
	if _request != null and is_instance_valid(_request):
		_request.queue_free()
	_request = null

@tool
extends "res://addons/shipthis-v2/ship_job/ship_step.gd"

## Uploads the zip produced by ZipStep to the signed upload url from
## GetUploadUrlStep. The CLI does a single HTTP PUT with the raw zip bytes,
## `Content-Type: application/zip` and `Content-Length`; the signed url is the
## credential, so no Authorization header is sent. The build is started later
## by StartJobStep, using ctx.upload_ticket_id from the upload ticket step.

const STHttpClient = preload("res://addons/shipthis-v2/utils/http_client.gd")


func _init() -> void:
	self.label = "Uploading to server"
	self.weight = 0.5


func run(ctx: STShipContext) -> Error:
	self.progressed.emit(0.0)

	var zip_path := ctx.zip_path
	if zip_path.is_empty() or not FileAccess.file_exists(zip_path):
		self.logged.emit(STPlugin.LogLevel.ERROR, "Zip file not found: %s" % zip_path)
		return ERR_FILE_NOT_FOUND

	var upload_url := ctx.upload_url
	if upload_url.is_empty():
		self.logged.emit(STPlugin.LogLevel.ERROR, "No upload url: request an upload ticket first")
		return ERR_INVALID_PARAMETER

	var file := FileAccess.open(zip_path, FileAccess.READ)
	if file == null:
		self.logged.emit(STPlugin.LogLevel.ERROR, "Cannot open zip: %s" % zip_path)
		return ERR_FILE_CANT_OPEN
	var content := file.get_buffer(file.get_length())
	file.close()

	self.logged.emit(STPlugin.LogLevel.INFO, "Uploading %d bytes..." % content.size())
	var headers := PackedStringArray([
		"Content-Type: application/zip",
		"Content-Length: %d" % content.size(),
	])

	var client := STHttpClient.new()
	var result: Dictionary = await client.request_binary(
		upload_url, HTTPClient.METHOD_PUT, headers, content, ctx)

	if ctx.cancelled:
		return FAILED

	var err := int(result.get("error", FAILED)) as Error
	var code := int(result.get("code", 0))
	if err != OK:
		self.logged.emit(STPlugin.LogLevel.ERROR, "Upload failed: %s" % error_string(err))
		return err if err != FAILED else ERR_CANT_CONNECT
	if not is_success(code):
		var body: Variant = result.get("body", PackedByteArray())
		var text := (body as PackedByteArray).get_string_from_utf8() if body is PackedByteArray else str(body)
		self.logged.emit(STPlugin.LogLevel.ERROR,
			"Upload failed (HTTP %d): %s" % [code, _error_message(text)])
		return ERR_QUERY_FAILED

	self.progressed.emit(1.0)
	self.logged.emit(STPlugin.LogLevel.INFO, "Upload complete")
	return OK


static func is_success(code: int) -> bool:
	return code >= 200 and code < 300


## S3/Spaces send a small XML body on failure. Pull its <Code>/<Message> out
## so the log says why the upload was rejected instead of just "400".
static func _error_message(body: String) -> String:
	if body.is_empty():
		return "no response body"
	var code := _xml_tag(body, "Code")
	var message := _xml_tag(body, "Message")
	var detail := ""
	if not code.is_empty():
		detail = code
	if not message.is_empty():
		detail = "%s - %s" % [detail, message] if not detail.is_empty() else message
	return detail if not detail.is_empty() else body.substr(0, 200)


static func _xml_tag(body: String, tag: String) -> String:
	var regex := RegEx.new()
	regex.compile("<%s>([^<]+)</%s>" % [tag, tag])
	var match_result := regex.search(body)
	return match_result.get_string(1) if match_result != null else ""

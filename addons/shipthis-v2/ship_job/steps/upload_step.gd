@tool
extends "res://addons/shipthis-v2/ship_job/ship_step.gd"

## Uploads the zip produced by ZipStep to the signed upload url from
## GetUploadUrlStep. The CLI does a single HTTP PUT with the raw zip bytes,
## `Content-Type: application/zip` and `Content-Length`; the signed url is the
## credential, so no Authorization header is sent. The build is started later
## by StartJobStep, using ctx.upload_ticket_id from the upload ticket step.
## STApi owns the HTTP request and error parsing; this step reads the file and
## logs the result.

const STApi = preload("res://addons/shipthis-v2/services/api.gd")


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
	var api := STApi.new()
	var result: Dictionary = await api.upload_zip(upload_url, content, ctx)

	if not bool(result.get("ok", false)):
		self.logged.emit(STPlugin.LogLevel.ERROR, str(result.get("message", "Upload failed")))
		return int(result.get("error", FAILED)) as Error

	self.progressed.emit(1.0)
	self.logged.emit(STPlugin.LogLevel.INFO, "Upload complete")
	return OK

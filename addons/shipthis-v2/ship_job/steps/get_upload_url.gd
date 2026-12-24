@tool
extends "res://addons/shipthis-v2/ship_job/ship_step.gd"

## Requests an upload ticket from the ShipThis API, the same way the CLI does:
## POST {api_url}/upload/{project_id}/url with a Bearer token. The response
## {id, url} feeds the upload url into UploadStep and the id into future steps.
## All HTTP/auth concerns live in STApi; this step only maps the result into
## the context and logs it.

const STApi = preload("res://addons/shipthis-v2/services/api.gd")
const STAuth = preload("res://addons/shipthis-v2/services/auth.gd")


func _init() -> void:
	self.label = "Requesting upload ticket"
	self.weight = 0.1


func run(ctx: STShipContext) -> Error:
	self.progressed.emit(0.0)

	self.logged.emit(STPlugin.LogLevel.INFO, "Requesting upload ticket...")
	var api := STApi.new()
	var result: Dictionary = await api.get_upload_ticket(STAuth.get_project_id(), ctx)

	if not bool(result.get("ok", false)):
		self.logged.emit(STPlugin.LogLevel.ERROR, str(result.get("message", "Failed to get upload ticket")))
		return int(result.get("error", FAILED)) as Error

	var ticket: Variant = result.get("data", {})
	if not ticket is Dictionary:
		self.logged.emit(STPlugin.LogLevel.ERROR, "Invalid upload ticket response from server")
		return ERR_INVALID_DATA

	var upload_url := str((ticket as Dictionary).get("url", ""))
	if upload_url.is_empty():
		self.logged.emit(STPlugin.LogLevel.ERROR, "Upload ticket response has no url")
		return ERR_INVALID_DATA

	ctx.upload_url = upload_url
	ctx.upload_ticket_id = str((ticket as Dictionary).get("id", ""))
	self.progressed.emit(1.0)
	self.logged.emit(STPlugin.LogLevel.INFO, "Upload ticket ready")
	return OK

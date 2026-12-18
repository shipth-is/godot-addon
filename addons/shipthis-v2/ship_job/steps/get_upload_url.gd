@tool
extends "res://addons/shipthis-v2/ship_job/ship_step.gd"

## Requests an upload ticket from the ShipThis API, the same way the CLI does:
## POST {api_url}/upload/{project_id}/url with a Bearer token. The response
## {id, url} feeds the upload url into UploadStep and the id into future steps.

const STAuth = preload("res://addons/shipthis-v2/utils/auth.gd")
const STHttpClient = preload("res://addons/shipthis-v2/utils/http_client.gd")


func _init() -> void:
	self.label = "Requesting upload ticket"
	self.weight = 0.1


func run(ctx: STShipContext) -> Error:
	self.progressed.emit(0.0)

	var token := STAuth.get_token()
	if token.is_empty():
		self.logged.emit(STPlugin.LogLevel.ERROR, "Not logged in to ShipThis: run `shipthis login` first")
		return ERR_INVALID_PARAMETER

	var project_id := STAuth.get_project_id()
	if project_id.is_empty():
		self.logged.emit(STPlugin.LogLevel.ERROR, "No project id found in shipthis.json")
		return ERR_INVALID_PARAMETER

	var url := "%s/upload/%s/url" % [STAuth.get_api_url(), project_id]
	var headers := PackedStringArray([
		"Content-Type: application/json",
		"Authorization: Bearer %s" % token,
	])

	self.logged.emit(STPlugin.LogLevel.INFO, "Requesting upload ticket...")
	var client := STHttpClient.new()
	var result: Dictionary = await client.request(url, HTTPClient.METHOD_POST, headers, "{}", ctx)

	var err := int(result.get("error", FAILED)) as Error
	var code := int(result.get("code", 0))
	if ctx.cancelled:
		return FAILED
	if err != OK:
		self.logged.emit(STPlugin.LogLevel.ERROR, "Failed to get upload ticket: %s" % error_string(err))
		return err if err != FAILED else ERR_CANT_CONNECT
	if not is_success(code):
		var message := _error_message(str(result.get("body", "")))
		self.logged.emit(STPlugin.LogLevel.ERROR, "Failed to get upload ticket (HTTP %d): %s" % [code, message])
		return ERR_QUERY_FAILED

	var parsed: Variant = JSON.parse_string(str(result.get("body", "")))
	if not parsed is Dictionary:
		self.logged.emit(STPlugin.LogLevel.ERROR, "Invalid upload ticket response from server")
		return ERR_INVALID_DATA

	var ticket := parsed as Dictionary
	var upload_url := str(ticket.get("url", ""))
	if upload_url.is_empty():
		self.logged.emit(STPlugin.LogLevel.ERROR, "Upload ticket response has no url")
		return ERR_INVALID_DATA

	ctx.upload_url = upload_url
	ctx.upload_ticket_id = str(ticket.get("id", ""))
	self.progressed.emit(1.0)
	self.logged.emit(STPlugin.LogLevel.INFO, "Upload ticket ready")
	return OK


static func is_success(code: int) -> bool:
	return code >= 200 and code < 300


## Pull a human-readable message out of an API error body when possible.
static func _error_message(body: String) -> String:
	if body.is_empty():
		return "no response body"
	var parsed: Variant = JSON.parse_string(body)
	if parsed is Dictionary and (parsed as Dictionary).has("error"):
		return str((parsed as Dictionary).get("error"))
	return body.substr(0, 200)

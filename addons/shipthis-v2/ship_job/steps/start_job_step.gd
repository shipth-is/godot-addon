@tool
extends "res://addons/shipthis-v2/ship_job/ship_step.gd"

## Starts the cloud build by POSTing to /upload/start/<ticketId>, the same way
## the CLI does. All the details (zip hash, git info) were prepared by earlier
## steps and are read from the context. The response is an array of jobs; the
## first one is kept in the context for later steps (log, download).

const STAuth = preload("res://addons/shipthis-v2/utils/auth.gd")
const STHttpClient = preload("res://addons/shipthis-v2/utils/http_client.gd")


func _init() -> void:
	self.label = "Starting build"
	self.weight = 0.1


func run(ctx: STShipContext) -> Error:
	self.progressed.emit(0.0)

	var token := STAuth.get_token()
	if token.is_empty():
		self.logged.emit(STPlugin.LogLevel.ERROR, "Not logged in to ShipThis: run `shipthis login` first")
		return ERR_INVALID_PARAMETER

	var ticket_id := ctx.upload_ticket_id
	if ticket_id.is_empty():
		self.logged.emit(STPlugin.LogLevel.ERROR, "No upload ticket: cannot start the build")
		return ERR_INVALID_PARAMETER

	var body := build_body(ctx)
	var url := "%s/upload/start/%s" % [STAuth.get_api_url(), ticket_id]
	var headers := PackedStringArray([
		"Content-Type: application/json",
		"Authorization: Bearer %s" % token,
	])

	self.logged.emit(STPlugin.LogLevel.INFO, "Starting build for %s..." % ctx.target)
	var client := STHttpClient.new()
	var result: Dictionary = await client.request(url, HTTPClient.METHOD_POST, headers, JSON.stringify(body), ctx)

	var err := int(result.get("error", FAILED)) as Error
	var code := int(result.get("code", 0))
	if ctx.cancelled:
		return FAILED
	if err != OK:
		self.logged.emit(STPlugin.LogLevel.ERROR, "Failed to start build: %s" % error_string(err))
		return err if err != FAILED else ERR_CANT_CONNECT
	if not is_success(code):
		var message := _error_message(str(result.get("body", "")))
		self.logged.emit(STPlugin.LogLevel.ERROR, "Failed to start build (HTTP %d): %s" % [code, message])
		return ERR_QUERY_FAILED

	var parsed: Variant = JSON.parse_string(str(result.get("body", "")))
	if not parsed is Array or (parsed as Array).is_empty():
		self.logged.emit(STPlugin.LogLevel.ERROR, "No jobs were created. Check the game configuration on shipth.is")
		return ERR_INVALID_DATA

	var first: Variant = (parsed as Array)[0]
	if not first is Dictionary:
		self.logged.emit(STPlugin.LogLevel.ERROR, "Invalid job response from server")
		return ERR_INVALID_DATA

	ctx.job = first as Dictionary
	ctx.job_id = str(ctx.job.get("id", ""))
	self.progressed.emit(1.0)
	self.logged.emit(STPlugin.LogLevel.INFO, "Build started (job %s)" % ctx.job_id)
	return OK


## The start-job request body, matching the CLI's startJobsOptions.
static func build_body(ctx: STShipContext) -> Dictionary:
	var version_info := Engine.get_version_info()
	var engine_version := "%d.%d" % [int(version_info.get("major", 0)), int(version_info.get("minor", 0))]

	var body := {
		"platform": ctx.target.to_upper(),
		"skipPublish": true,
		"zipFileMd5": ctx.zip_file_md5,
		"useDemoCredentials": false,
		"verbose": false,
		"gameEngineVersion": engine_version,
	}
	if not ctx.git_branch.is_empty():
		body["gitBranch"] = ctx.git_branch
	if not ctx.git_commit_hash.is_empty():
		body["gitCommitHash"] = ctx.git_commit_hash
	# useEncryption is deliberately absent: the backend uses the game's setting,
	# as the CLI does when --useEncryption is not passed.
	return body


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

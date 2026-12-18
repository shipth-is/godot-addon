@tool
extends "res://addons/shipthis-v2/ship_job/ship_step.gd"

## Starts the cloud build by POSTing to /upload/start/<ticketId>, the same way
## the CLI does. All the details (zip hash, git info) were prepared by earlier
## steps and are read from the context. The response is an array of jobs; the
## first one is kept in the context for later steps (log, download).
## The HTTP/auth work lives in STApi; this step builds the request body from
## the context and maps the response back into it.

const STApi = preload("res://addons/shipthis-v2/services/api.gd")


func _init() -> void:
	self.label = "Starting build"
	self.weight = 0.1


func run(ctx: STShipContext) -> Error:
	self.progressed.emit(0.0)

	var ticket_id := ctx.upload_ticket_id
	if ticket_id.is_empty():
		self.logged.emit(STPlugin.LogLevel.ERROR, "No upload ticket: cannot start the build")
		return ERR_INVALID_PARAMETER

	var body := build_body(ctx)

	self.logged.emit(STPlugin.LogLevel.INFO, "Starting build for %s..." % ctx.target)
	var api := STApi.new()
	var result: Dictionary = await api.start_job(ticket_id, body, ctx)

	if not bool(result.get("ok", false)):
		self.logged.emit(STPlugin.LogLevel.ERROR, str(result.get("message", "Failed to start build")))
		return int(result.get("error", FAILED)) as Error

	var jobs: Variant = result.get("data", [])
	if not jobs is Array or (jobs as Array).is_empty():
		self.logged.emit(STPlugin.LogLevel.ERROR, "No jobs were created. Check the game configuration on shipth.is")
		return ERR_INVALID_DATA

	var first: Variant = (jobs as Array)[0]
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

@tool
extends "res://addons/shipthis-v2/ship_job/ship_step.gd"

## Follows the cloud build's logs after StartJobStep until the job reaches a
## terminal state, reprinting every line through the `logged` signal.
##
## Two sources are merged, as the CLI does:
##   * one HTTP fetch of the existing log page (lines emitted before we
##     subscribed), and
##   * live Socket.IO events on project.<projectId>:job.<jobId>:log plus
##     job status updates on project.<projectId>:job:updated.
## Entries are deduplicated by id and ordered by sequence / sentAt.
##
## In the editor the loop yields a frame so the UI can repaint. In blocking
## headless mode it uses OS.delay_msec instead (no frames are pumped there),
## and a manual poll() drives the socket in both cases.

const STApi = preload("res://addons/shipthis-v2/services/api.gd")
const STAuth = preload("res://addons/shipthis-v2/services/auth.gd")
const STJobSocket = preload("res://addons/shipthis-v2/services/job_socket.gd")
const STJobLog = preload("res://addons/shipthis-v2/utils/job_log.gd")

const POLL_INTERVAL_MSEC := 25
const CONNECT_TIMEOUT_SECONDS := 30.0
const BUILD_TIMEOUT_SECONDS := 3600.0
const STATUS_FALLBACK_INTERVAL_MS := 15000

# Run state (members, so signal callbacks can mutate it).
var _buffered: Array = []
var _printed_ids: Dictionary = {}
var _final_status := ""
var _connect_error := ""
var _ctx: STShipContext


func _init() -> void:
	self.label = "Building"
	self.weight = 0.5


func run(ctx: STShipContext) -> Error:
	self.progressed.emit(0.0)
	_ctx = ctx
	_buffered = []
	_printed_ids = {}
	_final_status = ""
	_connect_error = ""

	if ctx.job_id.is_empty():
		self.logged.emit(STPlugin.LogLevel.ERROR, "No job id: cannot follow the build log")
		return ERR_INVALID_PARAMETER

	var project_id := STAuth.get_project_id()
	if project_id.is_empty():
		self.logged.emit(STPlugin.LogLevel.ERROR, "No project id: cannot follow the build log")
		return ERR_INVALID_PARAMETER

	self.logged.emit(STPlugin.LogLevel.INFO, "Following build job %s" % ctx.job_id)

	var api := STApi.new()

	# Historical lines: fetch once, print them in order.
	var logs_result: Dictionary = await api.get_job_logs(project_id, ctx.job_id, ctx)
	if bool(logs_result.get("ok", false)):
		var page: Variant = (logs_result.get("data", {}) as Dictionary).get("data", [])
		if page is Array:
			for entry in (page as Array):
				if entry is Dictionary:
					_buffered.append(entry)
	_flush()

	if ctx.cancelled:
		return FAILED

	# Live log + status events.
	var socket := STJobSocket.new()
	socket.event_received.connect(_on_event)
	socket.connection_error.connect(_on_connection_error)

	socket.connect_socket(STAuth.get_token())

	var connected_at := Time.get_ticks_msec()
	while not socket.is_socket_connected() and _connect_error.is_empty() and not ctx.cancelled:
		socket.poll()
		if Time.get_ticks_msec() - connected_at > int(CONNECT_TIMEOUT_SECONDS * 1000.0):
			_connect_error = "Timed out connecting to the log socket"
			break
		await _yield()

	if not _connect_error.is_empty():
		self.logged.emit(STPlugin.LogLevel.ERROR, _connect_error)
		socket.close()
		return ERR_CANT_CONNECT

	self.logged.emit(STPlugin.LogLevel.INFO, "Connected to build log")

	var started_at := Time.get_ticks_msec()
	var last_status_check := started_at
	while not ctx.cancelled and _final_status.is_empty() and _connect_error.is_empty():
		socket.poll()
		_flush()

		# Fallback for a missed status event (also used when the server closes
		# the socket just as the build ends): poll the job over HTTP.
		if socket.is_closed() or \
				Time.get_ticks_msec() - last_status_check >= STATUS_FALLBACK_INTERVAL_MS:
			last_status_check = Time.get_ticks_msec()
			var job_result: Dictionary = await api.get_job(project_id, ctx.job_id, ctx)
			if bool(job_result.get("ok", false)):
				var job: Variant = job_result.get("data", {})
				if job is Dictionary:
					_on_status(str((job as Dictionary).get("status", "")))
			if socket.is_closed() and _final_status.is_empty():
				_connect_error = "Log socket closed before the build finished"
				break

		if Time.get_ticks_msec() - started_at > int(BUILD_TIMEOUT_SECONDS * 1000.0):
			_connect_error = "Timed out waiting for the build to finish"
			break
		await _yield()

	_flush()
	socket.close()

	if ctx.cancelled:
		return FAILED
	if not _connect_error.is_empty():
		self.logged.emit(STPlugin.LogLevel.ERROR, _connect_error)
		return ERR_TIMEOUT

	self.progressed.emit(1.0)
	if STJobLog.is_failure(_final_status):
		self.logged.emit(STPlugin.LogLevel.ERROR,
			"Build failed (status %s)" % _final_status)
		return FAILED
	return OK


func _flush() -> void:
	if _buffered.is_empty():
		return
	var entries := STJobLog.sort_entries(_buffered)
	_buffered = []
	for entry in entries:
		if not entry is Dictionary:
			continue
		var id := str((entry as Dictionary).get("id", ""))
		if not id.is_empty():
			if _printed_ids.has(id):
				continue
			_printed_ids[id] = true
		var level := STJobLog.log_level((entry as Dictionary).get("level", "INFO"))
		self.logged.emit(level, STJobLog.message_of(entry))
		var progress := STJobLog.progress_of(entry)
		if progress >= 0.0:
			# The server reports a 0..100 percentage; ShipStep.progressed takes
			# a 0..1 fraction. Clamping the percentage directly would turn any
			# real progress (>= 1) into 1.0 and pin the dialog at 100%.
			self.progressed.emit(progress / 100.0)


func _on_event(event: String, data: Variant) -> void:
	if event.ends_with(":log"):
		if data is Dictionary:
			_buffered.append(data)
	elif event.ends_with(":job:updated") or event.ends_with(":job:created"):
		if data is Dictionary:
			_on_status(str((data as Dictionary).get("status", "")))


func _on_connection_error(message: String) -> void:
	_connect_error = message


func _on_status(status: String) -> void:
	if STJobLog.is_terminal(status):
		_final_status = status


## Yield a frame in the editor; delay synchronously in blocking headless mode.
func _yield() -> void:
	if _ctx != null and _ctx.run_synchronously:
		OS.delay_msec(POLL_INTERVAL_MSEC)
	else:
		await yield_frame(_ctx)

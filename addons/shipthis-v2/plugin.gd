@tool
extends EditorPlugin

## Registers two export platforms and a modal progress dialog.
## The dialog is a GDScript copy of Godot's editor ProgressDialog: it covers the
## window, blocks interaction and offers a Cancel button that stops the job.

const STSettings = preload("res://addons/shipthis-v2/settings.gd")
const STExportPlatform = preload("res://addons/shipthis-v2/export_platform.gd")
const STShipJob = preload("res://addons/shipthis-v2/ship_job/ship_job.gd")
const STProgressDialog = preload("res://addons/shipthis-v2/ui/progress_dialog.gd")

const TEMP_DIR := "res://.godot/shipth-is/"
const BLOCKING_POLL_MS := 20
const BLOCKING_TIMEOUT_SECONDS := 300.0

var _platforms: Array[EditorExportPlatformExtension] = []
var _dialog: CenterContainer
var _active_job: Node

enum LogLevel {
	INFO,
	WARN,
	ERROR,
	DEBUG,
}

func _enter_tree() -> void:
	STSettings.setup_settings()

	if not STSettings.is_headless:
		_dialog = STProgressDialog.new()
		EditorInterface.get_base_control().add_child(_dialog)
		_dialog.cancelled.connect(_on_dialog_cancelled)

	for target in ["Android", "iOS"]:
		var platform := STExportPlatform.new()
		platform.target = target
		platform.plugin = self
		add_export_platform(platform)
		_platforms.append(platform)


func _exit_tree() -> void:
	for platform in _platforms:
		remove_export_platform(platform)
	_platforms.clear()
	if _active_job != null and is_instance_valid(_active_job):
		_active_job.cancel()
		_active_job.queue_free()
		_active_job = null
	if _dialog != null:
		_dialog.queue_free()
		_dialog = null


## Starts ship job in the background. Returns the job so callers can await it.
func start_job(target: String, path: String, autostart := true) -> Node:
	var job := STShipJob.new()
	job.target = target
	job.path = path
	job.progressed.connect(_on_job_progress)
	job.logged.connect(_log)
	job.finished.connect(_on_job_finished)
	job.cancelled.connect(_on_job_cancelled)
	add_child(job)
	_active_job = job

	if _dialog != null:
		_dialog.present("Exporting to ShipThis (%s)" % target, 100, true)

	_log(LogLevel.INFO, "%s build started" % target)
	if autostart:
		job.start()
	return job


## Runs a job to completion by blocking the calling thread. Godot's
## `--export-release` tears down the editor as soon as `_export_project`
## returns, so a coroutine would never get to finish. Headless exports use
## this to wait for the pipeline; the interactive editor keeps the job
## running in the background behind the progress dialog.
func start_job_blocking(target: String, path: String) -> Error:
	# No frames are pumped while this thread is blocked, so the steps'
	# cooperative yields must not wait for process_frame.
	var job := start_job(target, path, false)
	job.run_synchronously = true
	job.start()

	var finished_at := Time.get_ticks_msec() + int(BLOCKING_TIMEOUT_SECONDS * 1000.0)
	while not job.is_done and Time.get_ticks_msec() < finished_at:
		OS.delay_msec(BLOCKING_POLL_MS)

	if not job.is_done:
		_log(LogLevel.ERROR, "Timed out waiting for the %s build" % target)
		return ERR_TIMEOUT
	return OK if job.finished_successfully else FAILED


func _on_job_progress(stage: String, percent: float) -> void:
	if _dialog != null:
		_dialog.step(stage, percent)


func _log(level: LogLevel, line: String) -> void:
	# The log stays in the editor's Output panel, as in the stock export flow.
	match level:
		LogLevel.INFO:
			print_rich("INFO: [color=powderblue][b][ShipThis]:[/b] ", line, "[/color]")
		LogLevel.WARN:
			push_warning('[ShipThis]: ', line)
		LogLevel.ERROR:
			push_error('[ShipThis]: ', line)
		LogLevel.DEBUG:
			print_rich("DEBUG: [color=dimgray][b][ShipThis]:[/b] ", line, "[/color]")


func _on_job_finished(ok: bool, _path: String) -> void:
	_active_job = null
	if _dialog != null:
		_dialog.end()
	if ok:
		toast("ShipThis: build finished. Download it from the ShipThis dashboard.")
	else:
		toast("ShipThis: build failed", EditorToaster.SEVERITY_ERROR)


func _on_job_cancelled() -> void:
	_active_job = null
	if _dialog != null:
		_dialog.end()
	toast("ShipThis: build cancelled")


func _on_dialog_cancelled() -> void:
	if _active_job != null and is_instance_valid(_active_job):
		_active_job.cancel()


func toast(message: String, severity := EditorToaster.SEVERITY_INFO) -> void:
	EditorInterface.get_editor_toaster().push_toast(message, severity)

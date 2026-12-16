@tool
extends EditorPlugin

## Registers two export platforms and a modal progress dialog.
## The dialog is a GDScript copy of Godot's editor ProgressDialog: it covers the
## window, blocks interaction and offers a Cancel button that stops the job.

const STExportPlatform = preload("res://addons/shipthis-v2/export_platform.gd")
const STShipJob = preload("res://addons/shipthis-v2/ship_job/ship_job.gd")
const STProgressDialog = preload("res://addons/shipthis-v2/ui/progress_dialog.gd")

const TEMP_DIR := "res://.godot/shipth-is/"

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
	if not OS.has_feature("headless"):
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
## `config` may carry an upload_url; without one the upload step is simulated.
func start_job(target: String, path: String, config: Dictionary = {}) -> Node:
	var job := STShipJob.new(self)
	job.target = target
	job.path = path
	job.config = config
	job.progressed.connect(_on_job_progress)
	job.logged.connect(_log)
	job.finished.connect(_on_job_finished)
	job.cancelled.connect(_on_job_cancelled)
	add_child(job)
	_active_job = job

	if _dialog != null:
		_dialog.present("Exporting to ShipThis (%s)" % target, 100, true)

	_log(LogLevel.INFO, "[ShipThis] %s build started" % target)
	job.start()
	return job


func _on_job_progress(stage: String, percent: float) -> void:
	if _dialog != null:
		_dialog.step(stage, percent)


func _log(level: LogLevel, line: String) -> void:
	# The log stays in the editor's Output panel, as in the stock export flow.
	match level:
		LogLevel.INFO:
			print_rich("INFO: [b][lb]ShipThis[rb]:[/b] ", line)
		LogLevel.WARN:
			push_warning('WARN: [ShipThis]: ', line)
		LogLevel.ERROR:
			push_error('ERROR: [ShipThis]: ', line)
		LogLevel.DEBUG:
			print_rich("DEBUG: [color=dimgray][b][lb]ShipThis[rb]:[/b] ", line, "[/color]")


func _on_job_finished(ok: bool, path: String) -> void:
	_active_job = null
	if _dialog != null:
		_dialog.end()
	if ok:
		toast("ShipThis: build finished → " + path)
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

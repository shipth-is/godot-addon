@tool
extends EditorPlugin

## Registers two fake export platforms and a modal progress dialog.
## Nothing here talks to a server. A fake job "uploads" and "builds" on a timer.
## The dialog is a GDScript copy of Godot's editor ProgressDialog: it covers the
## window, blocks interaction and offers a Cancel button that stops the job.

const Platform := preload("./shipthis_platform.gd")
const FakeJob := preload("./fake_job.gd")
const ProgressDialog := preload("./progress_dialog.gd")

var _platforms: Array[EditorExportPlatformExtension] = []
var _dialog: CenterContainer
var _active_job: Node


func _enter_tree() -> void:
	if not OS.has_feature("headless"):
		_dialog = ProgressDialog.new()
		EditorInterface.get_base_control().add_child(_dialog)
		_dialog.cancelled.connect(_on_dialog_cancelled)

	for target in ["Android", "iOS"]:
		var platform := Platform.new()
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


## Starts a fake job in the background. Returns the job so callers can await it.
func start_job(target: String, path: String, seconds: float) -> Node:
	var job := FakeJob.new()
	job.target = target
	job.path = path
	job.seconds = seconds
	job.progressed.connect(_on_progress)
	job.logged.connect(_on_log)
	job.finished.connect(_on_finished)
	job.cancelled.connect(_on_job_cancelled)
	add_child(job)
	_active_job = job

	if _dialog != null:
		_dialog.present("Exporting to ShipThis (%s)" % target, 100, true)
	print("[ShipThis] %s build started" % target)
	return job


func _on_progress(stage: String, percent: float) -> void:
	if _dialog != null:
		_dialog.step(stage, percent)


func _on_log(line: String) -> void:
	# The log stays in the editor's Output panel, as in the stock export flow.
	print("[ShipThis] ", line)


func _on_finished(ok: bool, path: String) -> void:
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

@tool
extends EditorPlugin

## Registers two fake export platforms and a "ShipThis" bottom panel.
## Nothing here talks to a server. A fake job "uploads" and "builds" on a timer.

const Platform := preload("./shipthis_platform.gd")
const FakeJob := preload("./fake_job.gd")

var _platforms: Array[EditorExportPlatformExtension] = []
var _panel: VBoxContainer
var _status: Label
var _progress: ProgressBar
var _log: RichTextLabel


func _enter_tree() -> void:
	_build_panel()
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
	if _panel:
		remove_control_from_bottom_panel(_panel)
		_panel.queue_free()


func _build_panel() -> void:
	_panel = VBoxContainer.new()
	_panel.custom_minimum_size = Vector2(0, 200)
	_status = Label.new()
	_status.text = "No build yet."
	_progress = ProgressBar.new()
	_log = RichTextLabel.new()
	_log.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_log.scroll_following = true
	_log.selection_enabled = true
	_panel.add_child(_status)
	_panel.add_child(_progress)
	_panel.add_child(_log)
	add_control_to_bottom_panel(_panel, "ShipThis")


## Starts a fake job in the background. Returns the job so callers can await it.
func start_job(target: String, path: String, seconds: float) -> Node:
	var job := FakeJob.new()
	job.target = target
	job.path = path
	job.seconds = seconds
	job.progressed.connect(_on_progress)
	job.logged.connect(_on_log)
	job.finished.connect(_on_finished)
	add_child(job)
	_log.clear()
	make_bottom_panel_item_visible(_panel)
	toast("ShipThis: %s build started" % target)
	return job


func _on_progress(stage: String, percent: float) -> void:
	_status.text = stage
	_progress.value = percent


func _on_log(line: String) -> void:
	_log.append_text(line + "\n")
	print("[ShipThis] ", line)


func _on_finished(ok: bool, path: String) -> void:
	if ok:
		toast("ShipThis: build finished → " + path)
	else:
		toast("ShipThis: build failed", EditorToaster.SEVERITY_ERROR)


func toast(message: String, severity := EditorToaster.SEVERITY_INFO) -> void:
	EditorInterface.get_editor_toaster().push_toast(message, severity)

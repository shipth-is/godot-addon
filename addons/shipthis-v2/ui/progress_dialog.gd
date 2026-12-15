@tool
extends CenterContainer

## A GDScript copy of the editor's ProgressDialog (editor/gui/progress_dialog.cpp).
##
## It covers the host window with a centered panel, a progress bar and a Cancel
## button. While it is open it blocks mouse input to the windows behind it,
## swallows key shortcuts, and pauses other editor windows. There is no network
## code here: the plugin drives it from the job's signals.

signal cancelled

var _panel: PanelContainer
var _main: VBoxContainer
var _cancel_row: HBoxContainer
var _cancel_button: Button
var _header: Label
var _bar: ProgressBar
var _state: Label

var _panel_style_min_size := Vector2.ZERO
var _open := false
var _reparenting := false
var _can_cancel := false
var _disabled_windows: Array[Window] = []
var _saved_process_modes: Dictionary = {}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	z_index = RenderingServer.CANVAS_ITEM_Z_MAX
	mouse_filter = Control.MOUSE_FILTER_STOP
	hide()

	# Copy the editor theme while this node is still under the editor's base
	# control. After present() reparents it into another window, theme lookup
	# would not necessarily find the editor theme any more.
	var panel_style := get_theme_stylebox("panel", "PopupPanel")
	if panel_style != null:
		_panel_style_min_size = panel_style.get_minimum_size()

	_panel = PanelContainer.new()
	_panel.set_h_size_flags(Control.SIZE_SHRINK_BEGIN)
	_panel.set_v_size_flags(Control.SIZE_SHRINK_BEGIN)
	if panel_style != null:
		_panel.add_theme_stylebox_override("panel", panel_style)
	add_child(_panel)

	_main = VBoxContainer.new()
	_panel.add_child(_main)

	_cancel_row = HBoxContainer.new()
	_cancel_row.add_spacer(true)
	_cancel_button = Button.new()
	_cancel_button.text = "Cancel"
	_cancel_button.pressed.connect(_on_cancel_pressed)
	_cancel_row.add_child(_cancel_button)
	_cancel_row.add_spacer(false)
	_main.add_child(_cancel_row)

	var task_box := VBoxContainer.new()
	_main.add_child(task_box)

	_header = Label.new()
	_header.set_theme_type_variation(&"HeaderSmall")
	task_box.add_child(_header)

	var margin := MarginContainer.new()
	task_box.add_child(margin)

	var details := VBoxContainer.new()
	margin.add_child(details)

	_bar = ProgressBar.new()
	_bar.set_theme_type_variation(&"PopupProgressBar")
	var bar_background := get_theme_stylebox("background", "PopupProgressBar")
	var bar_fill := get_theme_stylebox("fill", "PopupProgressBar")
	if bar_background != null:
		_bar.add_theme_stylebox_override("background", bar_background)
	if bar_fill != null:
		_bar.add_theme_stylebox_override("fill", bar_fill)
	details.add_child(_bar)

	_state = Label.new()
	_state.clip_text = true
	details.add_child(_state)

	# Match ProgressDialog: the Cancel row stays above the task UI.
	_cancel_row.move_to_front()
	_cancel_row.hide()

	var editor_scale := 1.0
	if Engine.is_editor_hint() and EditorInterface.has_method(&"get_editor_scale"):
		editor_scale = EditorInterface.get_editor_scale()
	var minimum := _main.get_combined_minimum_size()
	minimum.x = maxf(500.0 * editor_scale, minimum.x)
	minimum += _panel_style_min_size
	_panel.custom_minimum_size = minimum


func present(title: String, steps: int, p_can_cancel: bool) -> void:
	if _open:
		end()
	_can_cancel = p_can_cancel

	_header.text = title
	_bar.max_value = maxf(1.0, float(steps))
	_bar.value = 0.0
	_state.text = ""
	_cancel_row.visible = p_can_cancel
	_cancel_button.disabled = false

	var host: Window = get_last_exclusive_window()
	if host == null:
		host = _base_window()
	if host == null:
		host = get_tree().root
	if get_parent() != host:
		# reparent() fires _exit_tree(); ignore it so it cannot clear _open.
		_reparenting = true
		reparent(host)
		_reparenting = false

	# Set this only after reparenting, so the exit-tree hook above cannot
	# cancel the task we are about to show.
	_open = true
	_disable_other_windows(host)
	show()
	if p_can_cancel:
		_cancel_button.grab_focus()


func step(state: String, percent: float) -> void:
	if not _open:
		return
	_state.text = state
	_bar.value = clampf(percent, 0.0, _bar.max_value)


func end() -> void:
	if not _open:
		return
	_restore_windows()
	hide()
	_open = false
	_can_cancel = false


func _on_cancel_pressed() -> void:
	if not _open or not _can_cancel:
		return
	_cancel_button.disabled = true
	cancelled.emit()


func _input(event: InputEvent) -> void:
	# EditorNode discards every key while the C++ ProgressDialog is up, so
	# editor shortcuts stay disabled. Mouse events are handled by the full-rect
	# overlay, except for the Cancel button which is a child of it.
	if _open and event is InputEventKey:
		get_viewport().set_input_as_handled()


func _disable_other_windows(host: Window) -> void:
	_disabled_windows.clear()
	_saved_process_modes.clear()

	var windows: Array[Window] = []
	_collect_windows(get_tree().root, windows)

	var base_window: Window = _base_window()
	for window in windows:
		if window == host or window == base_window or not window.is_visible():
			continue
		_saved_process_modes[window.get_instance_id()] = window.process_mode
		window.process_mode = Node.PROCESS_MODE_DISABLED
		_disabled_windows.append(window)


func _restore_windows() -> void:
	for window in _disabled_windows:
		if not is_instance_valid(window):
			continue
		var key := window.get_instance_id()
		if _saved_process_modes.has(key):
			window.process_mode = _saved_process_modes[key]
	_disabled_windows.clear()
	_saved_process_modes.clear()


func _collect_windows(node: Node, result: Array[Window]) -> void:
	for child in node.get_children():
		if child is Window:
			result.append(child)
		_collect_windows(child, result)


func _base_window() -> Window:
	if not Engine.is_editor_hint():
		return null
	var base := EditorInterface.get_base_control()
	return base.get_window() if base != null else get_tree().root


func _exit_tree() -> void:
	if _open and not _reparenting:
		_restore_windows()
		_open = false

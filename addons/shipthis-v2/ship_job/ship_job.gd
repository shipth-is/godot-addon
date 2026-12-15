@tool
extends Node

signal progressed(stage: String, percent: float)
signal logged(line: String)
signal finished(ok: bool, path: String)
signal cancelled

var target := ""
var path := ""

var _cancelled := false


func _ready() -> void:
	logged.emit("%s: zipping project" % target)


func cancel() -> void:
	_cancelled = true


func _process(delta: float) -> void:
	if _cancelled: return _handle_cancelled()


func _handle_cancelled() -> void:
	set_process(false)
	logged.emit("Build cancelled")
	cancelled.emit()
	queue_free()

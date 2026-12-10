@tool
extends Node

## A fake cloud build: upload in parts, then a build log, then a file at `path`.

signal progressed(stage: String, percent: float)
signal logged(line: String)
signal finished(ok: bool, path: String)
signal cancelled

const PARTS := 8
const BUILD_LINES := [
	"Job queued",
	"Worker assigned",
	"Downloading Godot 4.7.2 export templates",
	"Unzipping project",
	"Importing assets",
	"Exporting with preset",
	"Gradle: assembling release",
	"Signing",
	"Uploading artifact",
]

var target := ""
var path := ""
var seconds := 30.0

var _elapsed := 0.0
var _upload_seconds := 0.0
var _parts_done := 0
var _lines_done := 0
var _cancelled := false


func _ready() -> void:
	_upload_seconds = seconds * 0.25
	logged.emit("%s: zipping project" % target)


func cancel() -> void:
	_cancelled = true


func _process(delta: float) -> void:
	if _cancelled:
		set_process(false)
		logged.emit("Build cancelled")
		cancelled.emit()
		queue_free()
		return
	_elapsed += delta
	if _elapsed < _upload_seconds:
		var parts := int(_elapsed / _upload_seconds * PARTS)
		while _parts_done < parts:
			_parts_done += 1
			logged.emit("Uploaded part %d of %d" % [_parts_done, PARTS])
		progressed.emit("Uploading %d%%" % int(_parts_done * 100.0 / PARTS), _parts_done * 100.0 / PARTS)
		return
	var build_seconds := seconds - _upload_seconds
	var t := clampf((_elapsed - _upload_seconds) / build_seconds, 0.0, 1.0)
	var lines := int(t * BUILD_LINES.size())
	while _lines_done < lines:
		logged.emit(BUILD_LINES[_lines_done])
		_lines_done += 1
	progressed.emit("Building (%s)" % BUILD_LINES[mini(_lines_done, BUILD_LINES.size() - 1)], t * 100.0)
	if t >= 1.0:
		set_process(false)
		_write_result()


func _write_result() -> void:
	var ok := false
	if not path.is_empty():
		var file := FileAccess.open(path, FileAccess.WRITE)
		if file:
			file.store_string("Fake %s build from the ShipThis mock.\n" % target)
			file.close()
			ok = true
	logged.emit("Done. Saved to %s" % path if ok else "Done, but could not write %s" % path)
	progressed.emit("Finished" if ok else "Failed", 100.0)
	finished.emit(ok, path)
	queue_free()

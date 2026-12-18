@tool
extends Node

const STPlugin = preload("res://addons/shipthis-v2/plugin.gd")
const STShipContext = preload("res://addons/shipthis-v2/ship_job/ship_context.gd")

const STZipStep = preload("res://addons/shipthis-v2/ship_job/steps/zip_step.gd")
const STGetUploadUrlStep = preload("res://addons/shipthis-v2/ship_job/steps/get_upload_url.gd")
const STUploadStep = preload("res://addons/shipthis-v2/ship_job/steps/upload_step.gd")
const STDoneStep = preload("res://addons/shipthis-v2/ship_job/steps/done_step.gd")

## Orchestrates the ship pipeline. It owns step order, progress weighting,
## cancellation and cleanup; the work itself lives in ShipStep subclasses.

signal progressed(stage: String, percent: float)
signal logged(level: STPlugin.LogLevel, line: String)
signal finished(ok: bool, path: String)
signal cancelled

var target := ""
var path := ""

var _ctx: STShipContext
var _steps: Array = []
var _cancelled := false
var _started := false


## Starts the pipeline. `steps` is optional so tests can inject fake stages.
func start(steps: Array = []) -> void:
	if _started:
		return
	_started = true

	_ctx = STShipContext.new()
	_ctx.target = target
	_ctx.project_path = ProjectSettings.globalize_path("res://")
	_ctx.output_path = path

	if steps.is_empty():
		steps = [
			STZipStep.new(),
			STGetUploadUrlStep.new(),
			STUploadStep.new(),
			STDoneStep.new(),
		]

	for step in steps:
		add_child(step)
		_steps.append(step)

	_run()


func cancel() -> void:
	if _cancelled:
		return
	_cancelled = true
	if _ctx != null:
		_ctx.cancelled = true
	for step in _steps:
		step.cancel()


func _run() -> void:
	var total := 0.0
	for step in _steps:
		total += maxf(step.weight, 0.0)

	var base := 0.0
	for step in _steps:
		var share := maxf(step.weight, 0.0) / total if total > 0.0 else 0.0
		step.progressed.connect(_on_step_progress.bind(step, base, share))
		step.logged.connect(_on_step_log)

		var err: Error = await step.run(_ctx)
		if _ctx.cancelled:
			return _handle_cancelled()
		if err != OK:
			logged.emit(STPlugin.LogLevel.INFO, "%s failed: %s" % [step.label, error_string(err)])
			finished.emit(false, path)
			_cleanup()
			queue_free()
			return
		base += share * 100.0

	finished.emit(true, _ctx.output_path)
	_cleanup()
	queue_free()


func _on_step_progress(fraction: float, step: Node, base: float, share: float) -> void:
	progressed.emit(step.label, progress_value(base, share, fraction))


func _on_step_log(level: STPlugin.LogLevel, line: String) -> void:
	logged.emit(level, line)


func _handle_cancelled() -> void:
	logged.emit(STPlugin.LogLevel.INFO, "Build cancelled")
	cancelled.emit()
	_cleanup()
	queue_free()


func _cleanup() -> void:
	if _ctx != null:
		STZipStep.cleanup(_ctx.zip_path)
		pass


## Pure progress math, so it can be unit tested without a running job.
static func progress_value(base: float, share: float, fraction: float) -> float:
	return base + clampf(fraction, 0.0, 1.0) * share * 100.0

@tool
extends Node

## Orchestrates the ship pipeline. It owns step order, progress weighting,
## cancellation and cleanup; the work itself lives in ShipStep subclasses.


const STPlugin = preload("res://addons/shipthis-v2/plugin.gd")
const STSettings = preload("res://addons/shipthis-v2/settings.gd")
const STShipContext = preload("res://addons/shipthis-v2/ship_job/ship_context.gd")

const STZipStep = preload("res://addons/shipthis-v2/ship_job/steps/zip_step.gd")
const STGetUploadUrlStep = preload("res://addons/shipthis-v2/ship_job/steps/get_upload_url.gd")
const STUploadStep = preload("res://addons/shipthis-v2/ship_job/steps/upload_step.gd")
const STGitInfoStep = preload("res://addons/shipthis-v2/ship_job/steps/git_info_step.gd")
const STStartJobStep = preload("res://addons/shipthis-v2/ship_job/steps/start_job_step.gd")
const STShowLogsLinkStep = preload("res://addons/shipthis-v2/ship_job/steps/show_logs_link_step.gd")
const STTailLogsStep = preload("res://addons/shipthis-v2/ship_job/steps/tail_logs_step.gd")
const STDoneStep = preload("res://addons/shipthis-v2/ship_job/steps/done_step.gd")

## Builds the default pipeline. The tail step streams the cloud build log into
## the editor Output panel, so it is skipped when the user opted out; headless
## always keeps it so the build log remains the primary signal of a CLI export.
static func default_steps() -> Array:
	var steps: Array = [
		STZipStep.new(),
		STGetUploadUrlStep.new(),
		STUploadStep.new(),
		STGitInfoStep.new(),
		STStartJobStep.new(),
		STShowLogsLinkStep.new(),
	]
	if STSettings.follow_cloud_build_logs:
		steps.append(STTailLogsStep.new())
	steps.append(STDoneStep.new())
	return steps


signal progressed(stage: String, percent: float)
signal logged(level: STPlugin.LogLevel, line: String)
signal finished(ok: bool, path: String)
signal cancelled


var target := ""
var path := ""

## When true, steps skip frame yields (used by the blocking headless export).
var run_synchronously := false

var _ctx: STShipContext
var _steps: Array = []
var _cancelled := false
var _started := false

# Exposed for the blocking headless export loop; lambdas capture locals by
# value in GDScript, so callers poll these instead of connecting a signal.
var is_done := false
var finished_successfully := false

const LOG_FOLLOW_SUGGESTION_THRESHOLD_MSEC := 1000 * 60 * 2


## Starts the pipeline. `steps` is optional so tests can inject fake stages.
func start(steps: Array = []) -> void:
	if _started:
		return
	_started = true

	_ctx = STShipContext.new()
	_ctx.target = target
	_ctx.project_path = ProjectSettings.globalize_path("res://")
	_ctx.output_path = path
	_ctx.run_synchronously = run_synchronously

	if steps.is_empty():
		steps = default_steps()

	for step in steps:
		add_child(step)
		_steps.append(step)

	var started_at_msec = Time.get_ticks_msec()

	await _run()

	var elapsed_msec = Time.get_ticks_msec() - started_at_msec
	if elapsed_msec > LOG_FOLLOW_SUGGESTION_THRESHOLD_MSEC and not STSettings.is_headless:
		logged.emit(STPlugin.LogLevel.INFO, " ".join([
			"Build took over 2 minutes. To stop following build logs in the",
			"editor, disable Project Settings > shipthis > general > Follow",
			"Cloud Build Logs",
		]))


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
			finished_successfully = false
			is_done = true
			finished.emit(false, path)
			_cleanup()
			queue_free()
			return
		base += share * 100.0

	finished_successfully = true
	is_done = true
	finished.emit(true, _ctx.output_path)
	_cleanup()
	queue_free()


func _on_step_progress(fraction: float, step: Node, base: float, share: float) -> void:
	progressed.emit(step.label, progress_value(base, share, fraction))


func _on_step_log(level: STPlugin.LogLevel, line: String) -> void:
	logged.emit(level, line)


func _handle_cancelled() -> void:
	logged.emit(STPlugin.LogLevel.INFO, "Build cancelled")
	finished_successfully = false
	is_done = true
	cancelled.emit()
	_cleanup()
	queue_free()


func _cleanup() -> void:
	if _ctx != null: return

	for step in _steps:
		step.cleanup(_ctx)


## Pure progress math, so it can be unit tested without a running job.
static func progress_value(base: float, share: float, fraction: float) -> float:
	return base + clampf(fraction, 0.0, 1.0) * share * 100.0

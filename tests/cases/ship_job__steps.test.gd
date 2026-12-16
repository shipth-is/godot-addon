extends RefCounted

const STPlugin = preload("res://addons/shipthis-v2/plugin.gd")
const STShipStep = preload("res://addons/shipthis-v2/ship_job/ship_step.gd")
const STShipJob = preload("res://addons/shipthis-v2/ship_job/ship_job.gd")

const PATH := "res://build/game.aab"


class FakeStep extends STShipStep:
	var result: Error = OK
	var fractions: Array[float] = []
	var seen_plugin = null
	var seen_zip := ""
	var wrote_zip := ""
	var runs := 0
	var on_run: Callable = Callable()

	func _init(p_label: String, p_weight: float, p_result: Error = OK) -> void:
		label = p_label
		weight = p_weight
		result = p_result

	func run(ctx) -> Error:
		runs += 1
		seen_plugin = ctx.plugin
		seen_zip = ctx.zip_path
		if not wrote_zip.is_empty():
			ctx.zip_path = wrote_zip
		for fraction in fractions:
			progressed.emit(fraction)
		if on_run.is_valid():
			on_run.call()
		return result


class Recorder:
	var progress := []
	var logs := []
	var finished := []
	var cancellations := 0

	func listen(job) -> void:
		job.progressed.connect(_on_progress)
		job.logged.connect(_on_log)
		job.finished.connect(_on_finished)
		job.cancelled.connect(_on_cancelled)

	func _on_progress(stage: String, percent: float) -> void:
		progress.append([stage, snappedf(percent, 0.01)])

	func _on_log(level: STPlugin.LogLevel, line: String) -> void:
		logs.append([level, line])

	func _on_finished(ok: bool, p: String) -> void:
		finished.append([ok, p])

	func _on_cancelled() -> void:
		cancellations += 1


static func _start(steps: Array, recorder: Recorder, plugin = null, config := {}) -> STShipJob:
	var job := STShipJob.new(plugin)
	job.target = "Android"
	job.path = PATH
	job.config = config
	recorder.listen(job)
	job.start(steps)
	return job


static func reports_weighted_progress_with_step_labels(ctx: TestRunnerContext) -> void:
	var zip := FakeStep.new("Zipping project", 0.25)
	zip.fractions = [0.0, 0.5, 1.0]
	var upload := FakeStep.new("Uploading to server", 0.75)
	upload.fractions = [0.5, 1.0]
	var recorder := Recorder.new()
	var job := _start([zip, upload], recorder)

	ctx.expect(recorder.progress, [
		["Zipping project", 0.0],
		["Zipping project", 12.5],
		["Zipping project", 25.0],
		["Uploading to server", 62.5],
		["Uploading to server", 100.0],
	])
	ctx.expect(recorder.finished, [[true, PATH]])
	job.free()


static func normalizes_step_weights(ctx: TestRunnerContext) -> void:
	var a := FakeStep.new("A", 1.0)
	a.fractions = [1.0]
	var b := FakeStep.new("B", 3.0)
	b.fractions = [1.0]
	var recorder := Recorder.new()
	var job := _start([a, b], recorder)

	ctx.expect(recorder.progress, [["A", 25.0], ["B", 100.0]])
	job.free()


static func forwards_plugin_and_zip_path_between_steps(ctx: TestRunnerContext) -> void:
	var plugin := "the-plugin"
	var zip := FakeStep.new("Zip", 0.5)
	zip.wrote_zip = "/tmp/opencode/shipthis-handoff.zip"
	var upload := FakeStep.new("Upload", 0.5)
	var recorder := Recorder.new()
	var job := _start([zip, upload], recorder, plugin)

	ctx.expect(zip.seen_plugin, plugin)
	ctx.expect(upload.seen_plugin, plugin)
	ctx.expect(upload.seen_zip, "/tmp/opencode/shipthis-handoff.zip")
	ctx.expect(zip.runs, 1)
	ctx.expect(upload.runs, 1)
	job.free()


static func a_failed_step_stops_the_pipeline(ctx: TestRunnerContext) -> void:
	var zip := FakeStep.new("Zipping project", 0.5, FAILED)
	var upload := FakeStep.new("Uploading to server", 0.5)
	var recorder := Recorder.new()
	var job := _start([zip, upload], recorder)

	ctx.expect(upload.runs, 0)
	ctx.expect(recorder.finished, [[false, PATH]])
	ctx.expect(recorder.logs[0].begins_with("Zipping project failed"))
	job.free()


static func cancelling_inside_a_step_skips_the_rest(ctx: TestRunnerContext) -> void:
	var zip := FakeStep.new("Zipping project", 0.5)
	var upload := FakeStep.new("Uploading to server", 0.5)
	var recorder := Recorder.new()
	var job := STShipJob.new(null)
	job.target = "Android"
	job.path = PATH
	recorder.listen(job)
	zip.on_run = func() -> void: job.cancel()
	job.start([zip, upload])

	ctx.expect(upload.runs, 0)
	ctx.expect(recorder.cancellations, 1)
	ctx.expect(recorder.finished, [])
	ctx.expect(recorder.logs.has("Build cancelled"), true)
	job.free()

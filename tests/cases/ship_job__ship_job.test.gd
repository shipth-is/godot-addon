extends RefCounted

const STPlugin = preload("res://addons/shipthis-v2/plugin.gd")
const STShipContext = preload("res://addons/shipthis-v2/ship_job/ship_context.gd")
const STShipJob = preload("res://addons/shipthis-v2/ship_job/ship_job.gd")
const STZipStep = preload("res://addons/shipthis-v2/ship_job/steps/zip_step.gd")

const PATH := "res://build/game.aab"


class SpyStep extends "res://addons/shipthis-v2/ship_job/ship_step.gd":
	var result: Error = OK
	var on_run: Callable = Callable()
	var cleanup_contexts: Array = []
	var cleanups := 0

	func _init(p_label: String = "Step", p_result: Error = OK) -> void:
		label = p_label
		weight = 1.0
		result = p_result

	func run(_ctx: STShipContext) -> Error:
		if on_run.is_valid():
			on_run.call()
		return result

	func cleanup(ctx: STShipContext) -> void:
		cleanups += 1
		cleanup_contexts.append(ctx)


static func maps_fractions_into_the_overall_bar(ctx: TestRunnerContext) -> void:
	ctx.expect(is_equal_approx(STShipJob.progress_value(0.0, 0.25, 0.0), 0.0))
	ctx.expect(is_equal_approx(STShipJob.progress_value(0.0, 0.25, 0.5), 12.5))
	ctx.expect(is_equal_approx(STShipJob.progress_value(0.0, 0.25, 1.0), 25.0))
	ctx.expect(is_equal_approx(STShipJob.progress_value(25.0, 0.75, 0.0), 25.0))
	ctx.expect(is_equal_approx(STShipJob.progress_value(25.0, 0.75, 0.5), 62.5))
	ctx.expect(is_equal_approx(STShipJob.progress_value(25.0, 0.75, 1.0), 100.0))


static func clamps_out_of_range_fractions(ctx: TestRunnerContext) -> void:
	ctx.expect(is_equal_approx(STShipJob.progress_value(25.0, 0.75, -2.0), 25.0))
	ctx.expect(is_equal_approx(STShipJob.progress_value(25.0, 0.75, 3.0), 100.0))


static func cleanup_runs_for_every_step_with_the_job_context_on_success(ctx: TestRunnerContext) -> void:
	var first := SpyStep.new("First")
	var second := SpyStep.new("Second")
	var job := STShipJob.new()
	job.target = "Android"
	job.path = PATH

	job.start([first, second])

	var shared_ctx = first.cleanup_contexts[0] if not first.cleanup_contexts.is_empty() else null
	ctx.expect(first.cleanups, 1)
	ctx.expect(second.cleanups, 1)
	ctx.expect(shared_ctx is STShipContext, true)
	ctx.expect(second.cleanup_contexts, [shared_ctx])
	ctx.expect(shared_ctx.target, "Android")
	ctx.expect(shared_ctx.output_path, PATH)
	ctx.expect(shared_ctx.project_path, ProjectSettings.globalize_path("res://"))
	ctx.expect(job.is_done, true)
	ctx.expect(job.finished_successfully, true)
	job.free()


static func cleanup_runs_when_a_step_fails(ctx: TestRunnerContext) -> void:
	var failing := SpyStep.new("Failing", FAILED)
	var skipped := SpyStep.new("Skipped")
	var job := STShipJob.new()
	job.target = "Android"
	job.path = PATH

	job.start([failing, skipped])

	ctx.expect(failing.cleanups, 1)
	ctx.expect(skipped.cleanups, 1)
	ctx.expect(failing.cleanup_contexts[0] is STShipContext, true)
	ctx.expect(job.finished_successfully, false)
	job.free()


static func cleanup_runs_when_the_job_is_cancelled(ctx: TestRunnerContext) -> void:
	var cancelling := SpyStep.new("Cancelling")
	var skipped := SpyStep.new("Skipped")
	var job := STShipJob.new()
	job.target = "Android"
	job.path = PATH
	cancelling.on_run = func() -> void: job.cancel()

	job.start([cancelling, skipped])

	ctx.expect(cancelling.cleanups, 1)
	ctx.expect(skipped.cleanups, 1)
	ctx.expect(cancelling.cleanup_contexts[0] is STShipContext, true)
	ctx.expect(cancelling.cleanup_contexts[0].cancelled, true)
	ctx.expect(job.finished_successfully, false)
	job.free()


static func cleanup_does_nothing_without_a_context(ctx: TestRunnerContext) -> void:
	var step := SpyStep.new()
	var job := STShipJob.new()
	# _ctx stays null; add step directly to mirror the state after start().
	job.add_child(step)
	job._steps.append(step)

	job._cleanup()

	ctx.expect(step.cleanups, 0)
	job.free()


static func zip_cleanup_removes_the_archive_via_job_context(ctx: TestRunnerContext) -> void:
	var zip_path := ProjectSettings.globalize_path(STPlugin.TEMP_DIR).path_join("shipthis-cleanup-test.zip")
	DirAccess.make_dir_recursive_absolute(zip_path.get_base_dir())
	var file := FileAccess.open(zip_path, FileAccess.WRITE)
	file.store_string("dummy")
	file.close()

	var job := STShipJob.new()
	var job_ctx := STShipContext.new()
	job_ctx.zip_path = zip_path
	job._ctx = job_ctx
	var zip_step := STZipStep.new()
	job.add_child(zip_step)
	job._steps.append(zip_step)

	job._cleanup()

	ctx.expect(FileAccess.file_exists(zip_path), false)
	job.free()

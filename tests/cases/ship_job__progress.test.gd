extends RefCounted

const ShipJob = preload("res://addons/shipthis-v2/ship_job/ship_job.gd")


static func maps_fractions_into_the_overall_bar(ctx: TestRunnerContext) -> void:
	ctx.expect(is_equal_approx(ShipJob.progress_value(0.0, 0.25, 0.0), 0.0))
	ctx.expect(is_equal_approx(ShipJob.progress_value(0.0, 0.25, 0.5), 12.5))
	ctx.expect(is_equal_approx(ShipJob.progress_value(0.0, 0.25, 1.0), 25.0))
	ctx.expect(is_equal_approx(ShipJob.progress_value(25.0, 0.75, 0.0), 25.0))
	ctx.expect(is_equal_approx(ShipJob.progress_value(25.0, 0.75, 0.5), 62.5))
	ctx.expect(is_equal_approx(ShipJob.progress_value(25.0, 0.75, 1.0), 100.0))


static func clamps_out_of_range_fractions(ctx: TestRunnerContext) -> void:
	ctx.expect(is_equal_approx(ShipJob.progress_value(25.0, 0.75, -2.0), 25.0))
	ctx.expect(is_equal_approx(ShipJob.progress_value(25.0, 0.75, 3.0), 100.0))

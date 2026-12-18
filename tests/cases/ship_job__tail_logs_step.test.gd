extends RefCounted

const STPlugin = preload("res://addons/shipthis-v2/plugin.gd")
const STJobLog = preload("res://addons/shipthis-v2/utils/job_log.gd")
const STTailLogsStep = preload("res://addons/shipthis-v2/ship_job/steps/tail_logs_step.gd")
const STShipJob = preload("res://addons/shipthis-v2/ship_job/ship_job.gd")


class FakeStep extends STTailLogsStep:
	var result: Error = OK
	var on_run: Callable = Callable()

	func run(_ctx) -> Error:
		if on_run.is_valid():
			on_run.call()
		return result


static func declares_progress_weight_and_label(ctx: TestRunnerContext) -> void:
	var step := STTailLogsStep.new()
	ctx.expect(step.label, "Building")
	ctx.expect(step.weight > 0.0, true)
	step.free()


static func maps_server_log_levels(ctx: TestRunnerContext) -> void:
	ctx.expect(STJobLog.log_level("INFO"), STPlugin.LogLevel.INFO)
	ctx.expect(STJobLog.log_level("WARN"), STPlugin.LogLevel.WARN)
	ctx.expect(STJobLog.log_level("WARNING"), STPlugin.LogLevel.WARN)
	ctx.expect(STJobLog.log_level("ERROR"), STPlugin.LogLevel.ERROR)
	ctx.expect(STJobLog.log_level("FATAL"), STPlugin.LogLevel.ERROR)
	ctx.expect(STJobLog.log_level("something else"), STPlugin.LogLevel.INFO)


static func detects_terminal_and_failed_statuses(ctx: TestRunnerContext) -> void:
	ctx.expect(STJobLog.is_terminal("COMPLETED"), true)
	ctx.expect(STJobLog.is_terminal("failed"), true)
	ctx.expect(STJobLog.is_terminal("PROCESSING"), false)
	ctx.expect(STJobLog.is_terminal("PENDING"), false)
	ctx.expect(STJobLog.is_failure("FAILED"), true)
	ctx.expect(STJobLog.is_failure("COMPLETED"), false)


static func dedupes_entries_by_id(ctx: TestRunnerContext) -> void:
	var entries := [
		{"id": "a", "message": "first"},
		{"id": "b", "message": "second"},
		{"id": "a", "message": "duplicate"},
		{"message": "no id"},
	]
	var result := STJobLog.dedupe(entries)
	ctx.expect(result.size(), 3)
	ctx.expect((result[0] as Dictionary).get("message"), "first")
	ctx.expect((result[2] as Dictionary).get("message"), "no id")


static func sorts_by_sequence_then_sent_at(ctx: TestRunnerContext) -> void:
	var entries := [
		{"sequence": 3, "message": "third"},
		{"sequence": 1, "message": "first"},
		{"sequence": 2, "message": "second"},
	]
	var result := STJobLog.sort_entries(entries)
	ctx.expect(_messages(result), ["first", "second", "third"])

	# Entries without a sequence sort after ones with a sequence.
	var mixed := [
		{"sentAt": "2026-01-01T00:00:00Z", "message": "old"},
		{"sequence": 1, "message": "sequenced"},
		{"sentAt": "2026-01-03T00:00:00Z", "message": "new"},
	]
	ctx.expect(_messages(STJobLog.sort_entries(mixed)),
		["sequenced", "old", "new"])


static func selects_the_last_25_lines(ctx: TestRunnerContext) -> void:
	var entries := []
	for i in range(30):
		entries.append({"message": str(i)})
	var result := STJobLog.tail(entries)
	ctx.expect(result.size(), 25)
	ctx.expect((result[0] as Dictionary).get("message"), "5")
	ctx.expect((result[24] as Dictionary).get("message"), "29")

	var short := [{"message": "a"}, {"message": "b"}]
	ctx.expect(STJobLog.tail(short).size(), 2)


static func reads_message_and_progress(ctx: TestRunnerContext) -> void:
	ctx.expect(STJobLog.message_of({"message": "hello"}), "hello")
	ctx.expect(STJobLog.message_of({}), "")
	ctx.expect(STJobLog.progress_of({"progress": 42.0}), 42.0)
	ctx.expect(STJobLog.progress_of({"progress": 150.0}), 100.0)
	ctx.expect(STJobLog.progress_of({}), -1.0)
	ctx.expect(STJobLog.progress_of({"progress": null}), -1.0)


static func message_of_converts_ansi_codes_to_bbcode(ctx: TestRunnerContext) -> void:
	# Bright black (90) maps to gray, and a reset closes the color tag.
	ctx.expect(STJobLog.message_of({"message": "\u001b[90mhi\u001b[0m"}),
		"[color=gray]hi[/color]")
	# Multiple codes with text in between.
	ctx.expect(STJobLog.message_of({"message": "\u001b[32mok\u001b[0m \u001b[91mbad\u001b[0m"}),
		"[color=green]ok[/color] [color=red]bad[/color]")
	# A code left open at the end gets a balanced closing tag.
	ctx.expect(STJobLog.message_of({"message": "\u001b[33mwarn"}),
		"[color=yellow]warn[/color]")
	# Combined bold + color.
	ctx.expect(STJobLog.message_of({"message": "\u001b[1;32mok\u001b[0m"}),
		"[b][color=green]ok[/color][/b]")
	# Non-SGR escape sequences are ignored but their text is kept.
	ctx.expect(STJobLog.message_of({"message": "\u001b[2Kkept"}),
		"kept")


static func flush_reprints_lines_dedupes_and_reports_progress(ctx: TestRunnerContext) -> void:
	var step := STTailLogsStep.new()
	var lines := PackedStringArray()
	var levels := []
	var fractions := []
	step.logged.connect(func(level: STPlugin.LogLevel, line: String) -> void:
		levels.append(level)
		lines.append(line))
	step.progressed.connect(func(fraction: float) -> void: fractions.append(fraction))

	step._buffered = [
		{"id": "2", "sequence": 2, "message": "second", "level": "ERROR"},
		{"id": "1", "sequence": 1, "message": "first", "progress": 25.0},
		{"id": "1", "sequence": 1, "message": "duplicate"},
	]
	step._flush()

	ctx.expect(lines, PackedStringArray(["first", "second"]))
	ctx.expect(levels, [STPlugin.LogLevel.INFO, STPlugin.LogLevel.ERROR])
	# The server's 25% becomes a 0.25 fraction for ShipStep.progressed.
	ctx.expect(fractions, [0.25])
	step.free()


static func a_partial_percentage_log_does_not_pin_the_step_at_one(ctx: TestRunnerContext) -> void:
	var step := STTailLogsStep.new()
	var fractions := []
	step.progressed.connect(func(fraction: float) -> void: fractions.append(fraction))

	# Regression: a mid-build log entry such as 25% used to be clamped straight
	# to a 1.0 fraction, which drove the whole dialog to 100% while tailing.
	step._buffered = [{"id": "1", "message": "working", "progress": 25.0}]
	step._flush()

	ctx.expect(fractions, [0.25])
	step.free()


static func pipeline_runs_tail_after_start_and_before_done(ctx: TestRunnerContext) -> void:
	var call_order := PackedStringArray()

	var start := _fake("Start", func() -> void: call_order.append("start"))
	var tail := _fake("Tail", func() -> void: call_order.append("tail"))
	var done := _fake("Done", func() -> void: call_order.append("done"))

	var job := STShipJob.new()
	job.target = "Android"
	job.path = "res://build/game.aab"
	job.start([start, tail, done])

	ctx.expect(call_order, PackedStringArray(["start", "tail", "done"]))
	job.free()


static func a_failed_tail_stops_before_done(ctx: TestRunnerContext) -> void:
	var done_ran := false
	var start := _fake("Start", func() -> void: pass)
	var tail := _fake("Tail", func() -> void: pass)
	tail.result = FAILED
	var done := _fake("Done", func() -> void: done_ran = true)

	var job := STShipJob.new()
	job.target = "Android"
	job.path = "res://build/game.aab"
	job.start([start, tail, done])

	ctx.expect(done_ran, false)
	job.free()


static func _messages(entries: Array) -> Array:
	var result := []
	for entry in entries:
		result.append((entry as Dictionary).get("message", ""))
	return result


static func _fake(label: String, on_run: Callable) -> FakeStep:
	var step := FakeStep.new()
	step.label = label
	step.weight = 1.0
	step.on_run = on_run
	return step

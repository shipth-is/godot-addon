extends RefCounted

## Pure helpers for the build-log tail step. Kept free of network and node
## dependencies so they can be unit tested directly.

const STPlugin = preload("res://addons/shipthis-v2/plugin.gd")
const AnsiToBBCode = preload("res://addons/shipthis-v2/utils/ansi_to_bbcode.gd")

const TERMINAL_STATUSES := ["COMPLETED", "FAILED"]
const FAILURE_TAIL_LINES := 25


## Maps a server log level to the plugin's log level. Unknown levels are INFO.
static func log_level(value: Variant) -> STPlugin.LogLevel:
	var name := str(value).to_upper()
	match name:
		"WARN", "WARNING":
			return STPlugin.LogLevel.WARN
		"ERROR", "FATAL":
			return STPlugin.LogLevel.ERROR
		_:
			return STPlugin.LogLevel.INFO


## True once the job status will not change again.
static func is_terminal(status: Variant) -> bool:
	return TERMINAL_STATUSES.has(str(status).to_upper())


## Returns true when the status is a failure.
static func is_failure(status: Variant) -> bool:
	return str(status).to_upper() == "FAILED"


## Deduplicates log entries by their `id` field, keeping the first occurrence.
static func dedupe(entries: Array) -> Array:
	var seen := {}
	var result := []
	for entry in entries:
		if not entry is Dictionary:
			continue
		var id := str((entry as Dictionary).get("id", ""))
		if not id.is_empty() and seen.has(id):
			continue
		if not id.is_empty():
			seen[id] = true
		result.append(entry)
	return result


## Sorts entries by `sequence` when both have one, otherwise by `sentAt`.
## Entries with a sequence sort before entries without one.
static func sort_entries(entries: Array) -> Array:
	var result := entries.duplicate()
	result.sort_custom(_compare_entries)
	return result


static func _compare_entries(a: Variant, b: Variant) -> bool:
	if not a is Dictionary or not b is Dictionary:
		return false
	var ad := a as Dictionary
	var bd := b as Dictionary

	var a_has := ad.has("sequence") and ad["sequence"] != null
	var b_has := bd.has("sequence") and bd["sequence"] != null
	if a_has and b_has:
		return int(ad["sequence"]) < int(bd["sequence"])
	if a_has != b_has:
		return a_has

	return str(ad.get("sentAt", "")) < str(bd.get("sentAt", ""))


## Takes the last `count` entries, matching the CLI's failure tail summary.
static func tail(entries: Array, count := FAILURE_TAIL_LINES) -> Array:
	if entries.size() <= count:
		return entries.duplicate()
	return entries.slice(entries.size() - count)


## Human-readable one line for a log entry: the server's message with ANSI
## escape sequences converted to BBCode so print_rich renders the colors.
static func message_of(entry: Dictionary) -> String:
	return AnsiToBBCode.convert(str(entry.get("message", "")))


## Build progress from a log entry as a 0..100 percentage, or -1 when the
## entry carries no progress. The server sends percentages (the CLI and the
## legacy addon display this value verbatim as a percentage); ShipStep's
## `progressed` signal expects a 0..1 fraction, so callers must divide by 100
## before emitting it.
static func progress_of(entry: Dictionary) -> float:
	if not entry.has("progress") or entry["progress"] == null:
		return -1.0
	return clampf(float(entry["progress"]), 0.0, 100.0)

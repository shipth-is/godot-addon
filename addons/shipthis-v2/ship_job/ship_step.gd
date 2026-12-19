@tool
extends Node

## One stage of a ship job. The job owns ordering, progress weighting and
## cancellation; a step only reports its own 0..1 progress and does its work.

const STPlugin = preload("res://addons/shipthis-v2/plugin.gd")
const STShipContext = preload("res://addons/shipthis-v2/ship_job/ship_context.gd")

# used externally
@warning_ignore('UNUSED_SIGNAL')
signal progressed(fraction: float)

# used externally
@warning_ignore('UNUSED_SIGNAL')
signal logged(level: STPlugin.LogLevel, line: String)

var label: String = ""
var weight: float = 0.0  # relative share of the overall progress bar


func run(_ctx: STShipContext) -> Error:
	return FAILED


func cancel() -> void:
	pass


func cleanup(_ctx: STShipContext) -> void:
	pass


## Yield one frame when running inside the editor, so the UI can repaint.
## When there is no tree (unit tests), or a blocking export is in progress,
## this resolves synchronously.
func yield_frame(ctx: STShipContext) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null and not ctx.run_synchronously:
		await tree.process_frame

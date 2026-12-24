@tool
extends "res://addons/shipthis-v2/ship_job/ship_step.gd"


func _init() -> void:
	self.label = "Completed"
	self.weight = 0.0

func run(_ctx: STShipContext) -> Error:
	print("""
#
# ShipThis build finished. Download it from the ShipThis dashboard.
#
	""".strip_edges())
	return OK

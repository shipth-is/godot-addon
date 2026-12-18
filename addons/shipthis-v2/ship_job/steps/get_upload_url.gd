@tool
extends "res://addons/shipthis-v2/ship_job/ship_step.gd"


func _init() -> void:
	self.label = "Completed"
	self.weight = 0.0

func run(ctx: STShipContext) -> Error:
	ctx.upload_url = 'http://localhost:8080/upload'
	return OK

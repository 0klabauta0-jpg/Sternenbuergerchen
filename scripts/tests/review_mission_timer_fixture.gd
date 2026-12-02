extends "res://scripts/meta/meta_layer_flow.gd"

var resolution_calls := 0

func _ready() -> void:
	set_process(false)

func _get_selected_mission_definition() -> Dictionary:
	resolution_calls += 1
	return {"time_limit_seconds": 1200.0}

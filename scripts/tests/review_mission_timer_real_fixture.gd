extends "res://scripts/meta/meta_layer_flow.gd"

var timer_slot_resolutions := 0
var _inside_timer := false

func _build_meta_mission_timer_text() -> String:
	_inside_timer = true
	var result := super._build_meta_mission_timer_text()
	_inside_timer = false
	return result

func _resolve_mission_slot_count(mission_definition: Dictionary) -> int:
	if _inside_timer:
		timer_slot_resolutions += 1
	return super._resolve_mission_slot_count(mission_definition)

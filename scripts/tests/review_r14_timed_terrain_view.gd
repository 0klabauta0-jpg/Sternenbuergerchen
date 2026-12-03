extends "res://scripts/terrain/terrain_map_3d_view.gd"
## Test-only instrumentation; these scopes are CPU work, not GPU or FPS.
var input_usec := 0
var input_calls := 0
var samples: Array = []
var capture := false

func _sync_unit_proxies(force_rebuild: bool = false, delta: float = -1.0) -> void:
	input_usec = 0
	input_calls = 0
	var start := Time.get_ticks_usec()
	super._sync_unit_proxies(force_rebuild, delta)
	var elapsed := Time.get_ticks_usec() - start
	if capture:
		samples.append({"sync_usec": elapsed, "input_usec": input_usec, "input_calls": input_calls})

func _build_unit_visual_input_signature(unit: Node) -> String:
	var start := Time.get_ticks_usec()
	var result := super._build_unit_visual_input_signature(unit)
	input_usec += Time.get_ticks_usec() - start
	input_calls += 1
	return result

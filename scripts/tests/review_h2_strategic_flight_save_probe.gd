extends "res://scripts/tests/rf_p1b_anflug_probe.gd"
## Evaluate the currently unsupported save through the actual campaign flow.
const GUARD = preload("res://scripts/tests/review2_isolated_user_guard.gd")

func _run() -> void:
	if not GUARD.require_isolated_user_data(): return
	if not await _setup("h2-flight-save"):
		print("H2_FLIGHT_SAVE setup failed"); quit(1); return
	var before_fuel: float = _runtime.get("_supply").call("get_fuel", _craft_id)
	var approach: Dictionary = _flow.call("_request_star_map_operation", "space_begin_approach", {"craft_id":_craft_id,"location_id":"satellite_crash","request_id":"h2-flight-save-approach"})
	if not approach.get("ok", false):
		print("H2_FLIGHT_SAVE approach failed ", approach); quit(1); return
	var phase: String = String(_space().get("phase", ""))
	var fuel: float = _runtime.get("_supply").call("get_fuel", _craft_id)
	var result: Dictionary = _flow.call("request_campaign_save")
	var after_fuel: float = _runtime.get("_supply").call("get_fuel", _craft_id)
	var unchanged: bool = is_equal_approx(fuel, after_fuel) and String(_space().get("phase", "")) == phase
	print("H2_FLIGHT_SAVE actual_approach phase=", phase, " result=", result, " fuel_before_departure=", before_fuel, " fuel_during=", fuel, " state_unchanged=", unchanged)
	_flow.queue_free()
	await process_frame
	quit(0 if phase == "approach" and not result.get("ok", false) and unchanged else 1)

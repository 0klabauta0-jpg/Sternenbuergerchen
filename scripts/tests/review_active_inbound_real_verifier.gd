extends "res://scripts/tests/campaign_legacy_satellite_boarding_verifier.gd"
## Real campaign route; stop during inbound. This is a red probe, not a landing test.
const ISOLATION = preload("res://scripts/tests/review2_isolated_user_guard.gd")
const CAPTURE = preload("res://scripts/mission/campaign_active_mission_capture.gd")
var _observed := false
var _inbound_started_msec := 0
var _next_angle_chosen := false
var _last_wait_reason := ""
func _run() -> void:
	if not ISOLATION.verdict_from_environment().ok or OS.get_environment("POLISA_TEST_PROFILE").is_empty():
		print("ISOLATION REFUSED")
		quit(2)
		return
	_configure_entry()
	_flow = FLOW.instantiate()
	root.add_child(_flow)
	current_scene = _flow
	await process_frame
	_screen = _flow.get_node("HomebaseScreen")
	_runtime = _flow.get("_singleplayer_runtime")
	if not await _prepare_initial_base(): await _finish(); return
	var craft: Dictionary = _screen.call("get_operations_snapshot").get("selected_craft", {})
	_craft_id = String(craft.get("id", ""))
	_pilot_id = String(craft.get("pilot_id", ""))
	var payload: Array = craft.get("payload_fireteam_ids", [])
	if not _check(not _craft_id.is_empty() and not payload.is_empty(), "actual craft exists"): await _finish(); return
	_team_id = String(payload[0])
	_check(_screen.call("request_operation", "accept_job", {"job_id":"satellite_recovery", "request_id":"inbound:accept"}).get("ok", false), "actual job accepted")
	_check(_screen.call("request_operation", "select_destination", {"location_id":"satellite_crash", "job_id":"satellite_recovery", "request_id":"inbound:destination"}).get("ok", false), "actual target selected")
	await _launch_and_land("satellite_recovery", "res://maps/satellite_crash_site.json")
	_check(_observed, "actual inbound phase was observed")
	await _finish()
func _wait(predicate: Callable, milliseconds: int, label: String) -> bool:
	if label.ends_with("real landing unloads all original crew into authoritative simulation"):
		label = "actual inbound observed (landing is not asserted)"
	return await super._wait(predicate, milliseconds, label)
func _all_crew_deployed(controller: Node) -> bool:
	if String(controller.get("_drop_sequence_phase")) != "inbound": return false
	if not _next_angle_chosen:
		var current_angle := String(controller.get("_drop_sequence_approach_angle"))
		var next_angle := "SE" if current_angle != "SE" else "NW"
		controller.call("_on_mission_dropship_card_approach_pressed", _craft_id, next_angle)
		_next_angle_chosen = true
		_check(String(controller.call("_get_approach_angle_name")) == next_angle and String(controller.get("_drop_sequence_approach_angle")) == current_angle, "next approach changes without altering the current flight")
	# The drop may have queued real embark effects; wait for a stable tick.
	if _inbound_started_msec == 0: _inbound_started_msec = Time.get_ticks_msec()
	var first: Dictionary = CAPTURE.capture_components(_flow, _runtime)
	var reason := String(first.get("reason", ""))
	if reason != _last_wait_reason:
		print("INBOUND_WAIT reason=", reason)
		_last_wait_reason = reason
	if reason in ["checkpoint_pending_work", "checkpoint_clock_unsynced", "checkpoint_pending_setup", "mission_lifecycle_busy", "mission_movement_pending", "transport_transition_pending"] and Time.get_ticks_msec() - _inbound_started_msec < 3000:
		return false
	var captures := [first]
	for count in range(1, 3):
		controller.call("get_planning_state")
		captures.append(CAPTURE.capture_components(_flow, _runtime))
	if captures.all(func(value): return value.get("ok", false)):
		var transport: Dictionary = captures[0].components.transport
		_check(captures[1].components.transport == transport and captures[2].components.transport == transport, "0/1/2 additional HUD reads preserve exported transport exactly")
	var result: Dictionary = root.get_node("GlobalEscapeMenu").call("save_current_mission_slot")
	print("INBOUND_REAL phase=", controller.get("_drop_sequence_phase"), " captures=", captures.map(func(x): return {"ok":x.get("ok", false), "reason":x.get("reason", "")}), " save=", result)
	_check(result.get("ok", false), "active inbound saves from actual campaign")
	if result.get("ok", false):
		var stored: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://campaigns/introduction/active_checkpoint_v1.json"))
		var bootstrap = load("res://scripts/mission/campaign_active_bootstrap_validation.gd")
		_check(stored is Dictionary and bootstrap.validate(stored).get("ok", false), "inbound file passes bootstrap validation")
		var before_fuel: Dictionary = Dictionary(_supply().get("fuel_by_craft_id", {})).duplicate(true)
		var repeated: Dictionary = root.get_node("GlobalEscapeMenu").call("save_current_mission_slot")
		_check(repeated.get("ok", false) and Dictionary(_supply().get("fuel_by_craft_id", {})) == before_fuel, "second inbound save succeeds without another fuel debit")
		var pos: Vector2 = controller.get("_drop_sequence_position")
		var lz: Vector2 = controller.get("_drop_sequence_lz_position")
		var planning: Dictionary = controller.call("get_planning_state")
		var expected := {"craft_id":_craft_id, "pilot_id":_pilot_id, "position":[pos.x,pos.y], "lz":[lz.x,lz.y], "timer":controller.get("_drop_sequence_timer"), "angle":controller.get("_drop_sequence_approach_angle"), "next_angle":planning.get("approach_angle", ""), "fuel":Dictionary(_supply().get("fuel_by_craft_id", {})).duplicate(true), "embarked":Dictionary(controller.get("_embarked_unit_ids")).duplicate(true)}
		var evidence := FileAccess.open("user://review_inbound_expected.json", FileAccess.WRITE)
		if evidence != null:
			evidence.store_string(JSON.stringify(expected))
			evidence.close()
		else:
			_check(false, "source evidence written inside isolated profile")
	_observed = true
	return true
func _finish() -> void:
	if is_instance_valid(_flow): _flow.queue_free()
	_flow = null
	_screen = null
	_runtime = null
	for frame in 5: await process_frame
	print("REVIEW_INBOUND_REAL passed=%d failed=%d observed=%s" % [_passed, _failed, _observed])
	quit(1 if _failed else 0)

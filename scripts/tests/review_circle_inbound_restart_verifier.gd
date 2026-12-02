extends "res://scripts/tests/campaign_legacy_satellite_boarding_verifier.gd"
## Run only after the save probe has exited, in the same throwaway profile.
const ISOLATION = preload("res://scripts/tests/review2_isolated_user_guard.gd")
const CODEC = preload("res://scripts/mission/checkpoint_value_codec.gd")
const ACTIVE_STORE = preload("res://scripts/meta/campaign_active_checkpoint_store.gd")
func _run() -> void:
	if not ISOLATION.verdict_from_environment().ok or OS.get_environment("POLISA_TEST_PROFILE").is_empty():
		print("ISOLATION REFUSED")
		quit(2)
		return
	var expected: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://review_inbound_expected.json"))
	if not _check(expected is Dictionary and not expected.is_empty(), "separate source evidence exists"): await _finish(); return
	var stored: Variant = JSON.parse_string(FileAccess.get_file_as_string(ACTIVE_STORE.DEFAULT_PATH))
	if not _check(stored is Dictionary and stored.get("components") is Dictionary and stored.components.get("transport") is Dictionary, "saved active file contains transport data"): await _finish(); return
	var decoded: Dictionary = CODEC.decode_value(stored.components.transport.get("value"))
	if not _check(decoded.get("ok", false) and decoded.value is Dictionary and decoded.value.get("primary") is Dictionary, "saved transport decodes"): await _finish(); return
	var saved: Dictionary = decoded.value.primary
	_check(saved.get("position") is Vector2 and saved.position == Vector2(float(expected.position[0]), float(expected.position[1])) and saved.get("timer") == expected.timer, "saved flight position and timer exactly match source")
	_craft_id = String(expected.craft_id)
	_pilot_id = String(expected.pilot_id)
	START.request_start(self, "campaign", "continue")
	_flow = FLOW.instantiate()
	root.add_child(_flow)
	current_scene = _flow
	await process_frame
	_screen = _flow.get_node("HomebaseScreen")
	_runtime = _flow.get("_singleplayer_runtime")
	if not await _wait(func(): return bool(_flow.get_meta("campaign_active_restore_complete", false)) or _flow.has_meta("campaign_active_restore_error"), 120000, "fresh process decides active restore"): await _finish(); return
	if not _check(bool(_flow.get_meta("campaign_active_restore_complete", false)) and is_instance_valid(_flow.get("_active_mission")), "fresh process restores mission"):
		print("INBOUND_RESTORE_FAILURE ", _flow.get_meta("campaign_active_restore_error", {}))
		await _finish(); return
	var mission: Node = _flow.get("_active_mission")
	var controller: Node = mission.get_node("TacticalController")
	var saved_position := Vector2(float(expected.position[0]), float(expected.position[1]))
	var saved_lz := Vector2(float(expected.lz[0]), float(expected.lz[1]))
	var position: Vector2 = controller.get("_drop_sequence_position")
	var lz: Vector2 = controller.get("_drop_sequence_lz_position")
	print("INBOUND_RESTORED_POS saved=", saved_position, " observed=", position, " lz=", lz, " distance=", position.distance_to(saved_position), " tick=", mission.get_node("SimulationRoot").get("tick_counter"), " timer=", controller.get("_drop_sequence_timer"))
	_check(String(controller.get("_drop_sequence_phase")) == "inbound", "restored craft still inbound")
	var elapsed_ticks: int = int(mission.get_node("SimulationRoot").get("tick_counter")) - int(stored.components.lifecycle.tick)
	var max_distance: float = maxi(elapsed_ticks, 0) * float(controller.get_script().get_script_constant_map().get("DROP_SHIP_SPEED", 0.0)) / float(Engine.physics_ticks_per_second) + 0.1
	var expected_position := saved_position.move_toward(saved_lz, position.distance_to(saved_position))
	_check(elapsed_ticks >= 0 and position.distance_to(saved_position) <= max_distance and position.distance_to(expected_position) < 0.1, "restored position advances along the saved route within elapsed tick speed")
	_check(lz.is_equal_approx(saved_lz) and String(controller.get("_drop_sequence_approach_angle")) == String(expected.angle), "LZ and current flight angle survive")
	_check(float(controller.get("_drop_sequence_timer")) >= float(expected.timer) and float(controller.get("_drop_sequence_timer")) <= float(expected.timer) + 3.0, "inbound timer resumes without reset")
	_check(String(Dictionary(controller.call("get_planning_state")).get("approach_angle", "")) == String(expected.next_angle), "next flight angle survives")
	_check(Dictionary(_supply().get("fuel_by_craft_id", {})) == Dictionary(expected.fuel), "restore does not debit fuel again")
	var aboard: Dictionary = controller.get("_embarked_unit_ids")
	for id in expected.embarked:
		_check(aboard.has(id), "person remains aboard at restart: " + String(id))
	var sim: Node = mission.get_node("SimulationRoot")
	_check(String(controller.get("_drop_sequence_arrival_mode")) == "circle", "circle arrival mode survives restore")
	for id in expected.embarked:
		_check(sim.call("get_hex_unit_state", id).is_empty(), "circle crew remains absent from ground at restart: " + String(id))
	var first_sortie: Dictionary = {}
	var transitions := [0]
	var was_airborne := [false]
	if not await _wait(func():
		var flying: bool = sim.call("is_air_support_craft_airborne", _craft_id)
		if flying and not was_airborne[0]: transitions[0] += 1
		was_airborne[0] = flying
		if flying and first_sortie.is_empty(): first_sortie.merge(Dictionary(sim.get("_air_support_sorties")).get(_craft_id, {}), true)
		return String(controller.get("_drop_sequence_phase")) == "complete" and flying, 90000, "restored circle reaches airborne sortie"): await _finish(); return
	var sorties: Dictionary = sim.get("_air_support_sorties")
	if not _check(transitions[0] == 1 and not first_sortie.is_empty() and sorties.has(_craft_id), "one observed transition creates a bound air sortie"): await _finish(); return
	if not _check(first_sortie.has_all(["flight", "source", "previous_pose", "landing_position", "landing_grid", "was_inactive"]) and is_instance_valid(first_sortie.get("flight")) and Vector2(first_sortie.get("landing_position", Vector2.INF)).is_equal_approx(saved_lz), "restored sortie retains actual flight and landing binding"): await _finish(); return
	_check(controller.call("get_campaign_air_support_pilot_guard", _craft_id).get("ok", false), "restored sortie retains its actual pilot")
	var before_duplicate: Dictionary = sorties.duplicate(true)
	var flight_before: Dictionary = first_sortie.flight.get_snapshot().duplicate(true)
	var duplicate: Dictionary = sim.call("request_air_support_arrival", _craft_id, saved_lz)
	_check(not duplicate.get("ok", true) and duplicate.get("reason", "") == "already_airborne" and Dictionary(sim.get("_air_support_sorties")) == before_duplicate and first_sortie.flight.get_snapshot() == flight_before, "duplicate arrival preserves the sortie and flight state")
	for id in expected.embarked:
		_check(sim.call("get_hex_unit_state", id).is_empty() and Dictionary(controller.get("_embarked_unit_ids")).has(id), "circle keeps crew aboard and off ground: " + String(id))
	_check(Dictionary(_supply().get("fuel_by_craft_id", {})) == Dictionary(expected.fuel), "circle arrival does not debit launch fuel again")
	await _finish()
func _finish() -> void:
	if is_instance_valid(_flow): _flow.queue_free()
	await process_frame
	print("REVIEW_CIRCLE_RESTART passed=%d failed=%d" % [_passed, _failed])
	quit(1 if _failed else 0)

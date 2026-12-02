extends "res://scripts/tests/campaign_air_support_real_mission_verifier.gd"
## Fresh private campaign, normal takeoff and deployment, then walk to the station.
const GUARD = preload("res://scripts/tests/review2_isolated_user_guard.gd")
const HEX = preload("res://scripts/terrain/hex_grid.gd")
const MAP_PATH := "res://maps/satellite_crash_site.json"
const FORECOURT := Vector2i(-20, 3)
const HOME_DOOR := Vector2i(-18, 0)
const GANG := Vector2i(-5, -6)
const HALL_PORT := Vector2i(4, -6)

func _expected_crew_count() -> int:
	return 1

func _run() -> void:
	if not GUARD.require_isolated_user_data():
		return
	START.request_start(self, "campaign", "new")
	_flow = FLOW.instantiate()
	root.add_child(_flow)
	current_scene = _flow
	await process_frame
	_screen = _flow.get_node("HomebaseScreen")
	_runtime = _flow.get("_singleplayer_runtime")
	if not await _prepare_initial_base(): await _finish(); return
	var operations: Dictionary = _screen.call("get_operations_snapshot")
	var craft: Dictionary = operations.get("selected_craft", {})
	_craft_id = String(craft.get("id", ""))
	_pilot_id = String(craft.get("pilot_id", ""))
	var payload: Array = craft.get("payload_fireteam_ids", [])
	if not _check(not _craft_id.is_empty() and not payload.is_empty(), "actual ship and team are available"): await _finish(); return
	_team_id = String(payload[0])
	for team: Dictionary in Array(operations.get("fireteams", [])):
		if String(team.id) == _team_id:
			for member: Dictionary in Array(team.members):
				_crew_ids.append(String(member.id))
	if not _check(_screen.call("request_operation", "accept_job", {"job_id": "satellite_recovery"}).get("ok", false), "regular satellite job accepted"): await _finish(); return
	if not _check(_screen.call("request_operation", "select_destination", {"location_id": "satellite_crash", "job_id": "satellite_recovery"}).get("ok", false), "Aschental selected from the regular campaign"): await _finish(); return
	if not await _launch_and_land("satellite_recovery", MAP_PATH): await _finish(); return
	var mission: Node = _flow.get("_active_mission")
	var controller: Node = mission.get_node("TacticalController")
	var terrain: Node = controller.call("_get_terrain_registry")
	var leader := controller.call("_get_campaign_sortie_unit", "campaign_leader") as Node2D
	if not _check(leader != null, "original campaign leader is deployed"): await _finish(); return
	controller.call("_set_selected_fireteams", PackedStringArray([_team_id]), false)
	var passed_cells: Dictionary = {}
	var sim: Node = mission.get_node("SimulationRoot")
	for cell in [HALL_PORT, FORECOURT]:
		var target: Vector2 = terrain.call("grid_to_world", cell)
		controller.call("_create_waypoints_for_selected_fireteams", target, true)
		if not _check(controller.call("execute_selected_fireteam_orders"), "normal tactical move ordered to %s" % str(cell)): break
		if not await _wait(func() -> bool:
			var current: Vector2i = terrain.call("world_to_grid", leader.global_position)
			passed_cells[current] = true
			var state: Dictionary = sim.get_hex_unit_state("campaign_leader")
			var moving: bool = bool(state.get("movement_state", {}).get("moving", false))
			return not moving and HEX.distance(current, cell) <= 1, 90000, "campaign leader reaches the formation around %s" % str(cell)):
			print("PUMP_WALK_DIAGNOSTIC ", sim.get_hex_movement_readout("campaign_leader"))
			break
		_check(passed_cells.has(HOME_DOOR) and passed_cells.has(GANG), "actual formation crossed the Homepod door and the connecting gang")
		print("PUMPSTATION_WALK_CELLS ", passed_cells.keys())
		passed_cells.clear()
		if cell == HALL_PORT:
			var restored := await _save_and_continue(terrain, leader)
			if not restored and not is_instance_valid(leader):
				break
			mission = _flow.get("_active_mission")
			controller = mission.get_node("TacticalController")
			terrain = controller.call("_get_terrain_registry")
			sim = mission.get_node("SimulationRoot")
			leader = controller.call("_get_campaign_sortie_unit", "campaign_leader") as Node2D
			controller.call("_set_selected_fireteams", PackedStringArray([_team_id]), false)
	await _finish()


func _save_and_continue(terrain: Node, leader: Node2D) -> bool:
	var cell: Vector2i = terrain.call("world_to_grid", leader.global_position)
	var menu: Node = root.get_node("GlobalEscapeMenu")
	var result: Dictionary = menu.call("save_current_mission_slot")
	var deadline := Time.get_ticks_msec() + 12000
	while result.get("reason", "") in [
		"checkpoint_pending_work", "checkpoint_clock_unsynced", "checkpoint_pending_setup",
		"mission_lifecycle_busy", "mission_movement_pending", "transport_transition_pending",
	] and Time.get_ticks_msec() < deadline:
		await create_timer(0.25).timeout
		result = menu.call("save_current_mission_slot")
	if not _check(result.get("ok", false), "actual active mission checkpoint saved from inside the workshop"):
		print("PUMP_SAVE_RESULT ", result)
		return false
	_flow.queue_free()
	await process_frame
	START.request_start(self, "campaign", "continue")
	_flow = FLOW.instantiate()
	root.add_child(_flow)
	current_scene = _flow
	await process_frame
	if not await _wait(func() -> bool:
		return bool(_flow.get_meta("campaign_active_restore_complete", false)) or _flow.has_meta("campaign_active_restore_error"), 120000, "Continue completes the actual restore"):
		return false
	var restored: Node = _flow.get("_active_mission")
	if not _check(restored != null and bool(_flow.get_meta("campaign_active_restore_complete", false)), "actual Aschental mission restored"):
		print("PUMP_RESTORE_RESULT ", _flow.get_meta("campaign_active_restore_error", {}))
		return false
	var tactical: Node = restored.get_node("TacticalController")
	var restored_terrain: Node = tactical.call("_get_terrain_registry")
	var actor := tactical.call("_get_campaign_sortie_unit", "campaign_leader") as Node2D
	return _check(actor != null and restored_terrain.call("world_to_grid", actor.global_position) == cell, "Continue preserves the campaign leader's exact workshop hex")

func _finish() -> void:
	if is_instance_valid(_flow):
		_flow.queue_free()
	for i in 12:
		await process_frame
	print("ASCHENTAL_PUMPSTATION_CAMPAIGN passed=%d failed=%d" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)

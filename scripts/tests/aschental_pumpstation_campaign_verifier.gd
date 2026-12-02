extends "res://scripts/tests/campaign_air_support_real_mission_verifier.gd"
## Fresh private campaign, normal takeoff and deployment, then walk to the station.
const GUARD = preload("res://scripts/tests/review2_isolated_user_guard.gd")
const HEX = preload("res://scripts/terrain/hex_grid.gd")
const MAP_PATH := "res://maps/satellite_crash_site.json"
const ENTRY := [Vector2i(-20, 2), Vector2i(-19, 1), Vector2i(-18, 0), Vector2i(-18, -1), Vector2i(-17, -2)]
const POD_PORT := Vector2i(-12, -6)
const HALL_PORT := Vector2i(4, -6)

func _expected_crew_count() -> int:
	return 1

func _run() -> void:
	if not GUARD.require_isolated_user_data():
		return
	START.request_start(self, "campaign", "new")
	_flow = FLOW.instantiate()
	root.add_child(_flow)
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
	var waypoints: Array = ENTRY + [POD_PORT, HALL_PORT, POD_PORT]
	var reverse := ENTRY.duplicate()
	reverse.reverse()
	waypoints.append_array(reverse)
	for cell in waypoints:
		var target: Vector2 = terrain.call("grid_to_world", cell)
		controller.call("_create_waypoints_for_selected_fireteams", target, true)
		if not _check(controller.call("execute_selected_fireteam_orders"), "normal tactical move ordered to %s" % str(cell)): break
		if not await _wait(func() -> bool:
			var current: Vector2i = terrain.call("world_to_grid", leader.global_position)
			passed_cells[current] = true
			var state: Dictionary = sim.get_hex_unit_state("campaign_leader")
			var moving: bool = bool(state.get("movement_state", {}).get("moving", false))
			return not moving and HEX.distance(current, cell) <= 1, 90000, "campaign leader reaches the formation around %s" % str(cell)):
			break
	print("PUMPSTATION_WALK_CELLS ", passed_cells.keys())
	await _finish()

func _finish() -> void:
	if is_instance_valid(_flow):
		_flow.queue_free()
	for i in 12:
		await process_frame
	print("ASCHENTAL_PUMPSTATION_CAMPAIGN passed=%d failed=%d" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)

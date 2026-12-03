extends "res://scripts/tests/campaign_air_support_real_mission_verifier.gd"
## Fresh private campaign, normal takeoff and deployment, then walk to the station.
const GUARD = preload("res://scripts/tests/review2_isolated_user_guard.gd")
const FIELD_LANDING = preload("res://scripts/mission/field_landing_contract.gd")
const HEX = preload("res://scripts/terrain/hex_grid.gd")
const MAP_PATH := "res://maps/satellite_crash_site.json"
const FORECOURT := Vector2i(-20, 3)
const HOME_DOOR := Vector2i(-18, 0)
const GANG := Vector2i(-5, -6)
const HALL_PORT := Vector2i(4, -6)
const STANDARD_DECK := Vector2i(25, -22)
const FREE_FIELD := Vector2i(-38, 6)
const SALVAGE_LZ := Vector2i(136, -50)
const WRECK_ID := "freighter_wreck_01"


func _using_standard_deck() -> bool:
	return not (_using_free_field() or _using_wreck_site())


func _using_free_field() -> bool:
	return OS.get_cmdline_user_args().has("--free-field")


func _using_wreck_site() -> bool:
	return OS.get_cmdline_user_args().has("--wreck")


func _landing_grid() -> Vector2i:
	if _using_wreck_site():
		return SALVAGE_LZ
	if _using_free_field():
		return FREE_FIELD
	# The real map click selects the pad center from an off-center cell.
	return STANDARD_DECK + Vector2i(2, -2)


func _landing_target(map) -> Vector2:
	return map.get_tile_at_grid(_landing_grid()).world_position


func _dump(stage: String) -> void:
	if stage == "mission_creation":
		print("ASCHENTAL_PREPARATION ", _flow.call("get_surface_preparation_snapshot", _craft_id))
	if stage == "lz_pick":
		var mission: Node = _flow.get("_active_mission")
		var controller: Node = mission.get_node("TacticalController")
		var view: Node = mission.get_node("Primary3DView")
		var registry: Node = controller.call("_get_terrain_registry")
		var click: Vector2 = registry.grid_to_world(_landing_grid())
		var screen: Vector2 = view.world_to_screen_position(click)
		print("LANDING_DIAGNOSTIC ", controller.get("_last_command_text"),
			" clicked=", view.screen_to_grid_position(screen),
			" check=", controller.call("_validate_campaign_field_lz", click))
	super._dump(stage)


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
	if _using_wreck_site():
		await _check_wreck_route(mission, terrain, leader)
		await _finish()
		return
	var passed_cells: Dictionary = {}
	var sim: Node = mission.get_node("SimulationRoot")
	var use_deck := _using_standard_deck()
	var free_field := _using_free_field()
	if use_deck or free_field:
		var landed: Vector2 = controller.call("_campaign_landed_craft_position", _craft_id)
		var recorded: Dictionary = controller.get("_field_landing_by_craft").get(_craft_id, {})
		var profile: Dictionary = recorded.get("ground_body_profile", {})
		var landed_cell: Vector2i = terrain.call("world_to_grid", landed)
		print("ASCHENTAL_LANDED ", landed_cell, " model_scale=", profile.get("model_scale", 0.0))
		_check(is_equal_approx(float(profile.get("model_scale", 0.0)), 0.88),
			"normal campaign click lands the full-size ship")
		if use_deck:
			_check(landed_cell == STANDARD_DECK, "the selected deck guides the hull to its center")
		else:
			var map := TerrainMapData.load_from_file(MAP_PATH)
			_check(HEX.distance(landed_cell, FREE_FIELD) <= 3
				and FIELD_LANDING.authored_deck_center(map, terrain, landed) == null,
				"field landing stays near the requested cell off the authored decks")
	var start_outside_station := use_deck or free_field
	var walk_targets := [FORECOURT, HALL_PORT, FORECOURT] if start_outside_station else [HALL_PORT, FORECOURT]
	for index in walk_targets.size():
		var cell: Vector2i = walk_targets[index]
		var target: Vector2 = terrain.call("grid_to_world", cell)
		var timeout_ms := 240000 if start_outside_station and index == 0 else 90000
		controller.call("_create_waypoints_for_selected_fireteams", target, true)
		if not _check(controller.call("execute_selected_fireteam_orders"), "normal tactical move ordered to %s" % str(cell)): break
		if not await _wait(func() -> bool:
			var current: Vector2i = terrain.call("world_to_grid", leader.global_position)
			passed_cells[current] = true
			var state: Dictionary = sim.get_hex_unit_state("campaign_leader")
			var moving: bool = bool(state.get("movement_state", {}).get("moving", false))
			return not moving and HEX.distance(current, cell) <= 1, timeout_ms, "campaign leader reaches the formation around %s" % str(cell)):
			print("PUMP_WALK_DIAGNOSTIC ", sim.get_hex_movement_readout("campaign_leader"), " traversed=", passed_cells.keys())
			break
		if not start_outside_station or index > 0:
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
	var capture := OS.get_environment("SB_ASCHENTAL_CAMPAIGN_CAPTURE")
	if not capture.is_empty() and _failed == 0 and not _using_free_field() and DisplayServer.get_name() != "headless":
		var view: Node = mission.get_node("Primary3DView")
		if _check(view.call("frame_aschental_reference"), "campaign uses the registered reference camera"):
			for frame in 24:
				view.call("_request_viewport_redraw", true)
				await RenderingServer.frame_post_draw
			var shot := root.get_texture().get_image()
			_check(shot.get_size() == Vector2i(1920, 1080) and shot.save_png(capture) == OK,
				"1920 × 1080 in-game campaign view saved")
	await _finish()


func _check_wreck_route(mission: Node, terrain: Node, leader: Node2D) -> void:
	var controller := mission.get_node("TacticalController")
	var owner := mission.get_node("LocationResources")
	var view := mission.get_node("Primary3DView")
	var hull: Node3D = view.call("get_authored_resource_visual", WRECK_ID)
	if not _check(hull != null and hull.scene_file_path.ends_with("/cutless_wrack_01.glb"),
		"actual mission renderer owns the authored Cutlass wreck"):
		return
	var entrances: Dictionary = owner.get("_positions")
	var target: Vector2 = entrances.get(WRECK_ID, Vector2.INF)
	var expected: Vector2i = terrain.world_to_grid(target)
	if not _check(target.is_finite() and terrain.is_walkable(expected) and expected != Vector2i(111, -40),
		"resource owner uses the walkable map-specific salvage point"):
		return
	controller.call("_create_waypoints_for_selected_fireteams", target, true)
	if not _check(controller.call("execute_selected_fireteam_orders"), "normal tactical move issued to the salvage point"):
		return
	var simulation := mission.get_node("SimulationRoot")
	if not await _wait(func() -> bool:
		var state: Dictionary = simulation.get_hex_unit_state("campaign_leader")
		var moving := bool(state.get("movement_state", {}).get("moving", false))
		return not moving and HEX.distance(terrain.world_to_grid(leader.global_position), expected) <= 1,
		120000, "actual campaign actor reaches the salvage point"):
		return
	if not await _wait(func() -> bool:
		for site: Dictionary in owner.get_snapshot().sites:
			if site.get("site_id") == WRECK_ID:
				return site.world_position == target
		return false, 15000, "natural discovery publishes the wreck at its new interaction field"):
		return
	var resource_visuals: Dictionary = owner.get("_visuals")
	_check(resource_visuals.get(WRECK_ID) == hull, "discovery reuses the visible map wreck without a duplicate hull")
	print("ASCHENTAL_SALVAGE grid=", expected, " actor=", terrain.world_to_grid(leader.global_position))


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

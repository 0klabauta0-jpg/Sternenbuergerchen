extends "res://scripts/tests/review_v2_active_capture_probe.gd"
## Natural no-enemy V2 mission after the existing stable Active capture.

func _launch_and_land(scenario_id: String, map_path: String) -> bool:
	await super._launch_and_land(scenario_id, map_path)
	var mission: Node = _flow.get("_active_mission")
	if not _check(is_instance_valid(mission), "no-enemy mission remains available after stable capture"): return false
	var controller: Node = mission.get_node("TacticalController")
	var sim: Node = mission.get_node("SimulationRoot")
	var driver: Node = mission.get_node("CombatLoopDriver")
	var movement = controller.get("_fireteam_movement_controller")
	controller.call("_set_selected_fireteams", PackedStringArray([_team_id]), false)
	var target: Vector2 = MAP.load_from_file(map_path).get_marker_position("objective_point")
	if not _check(controller.call("issue_right_click_command_for_test", target, "take", false), "no-enemy normal TAKE planned"): return false
	if not _check(controller.call("execute_selected_fireteam_orders"), "no-enemy normal GO accepted"): return false
	var lifecycle = load("res://scripts/mission/stable_mission_lifecycle_checkpoint.gd").new()
	var verdict: Dictionary = {}
	var deadline := Time.get_ticks_msec() + 15000
	while Time.get_ticks_msec() < deadline:
		verdict = lifecycle.export_state(sim, driver)
		if String(verdict.get("reason", "")) in ["mission_lifecycle_busy", "mission_movement_pending"]: break
		await physics_frame
	var stages: Array = movement.get_state_snapshot()
	print("NO_ENEMY_STAGE_GUARD ", verdict, " stages=", stages)
	_check(not stages.is_empty(), "actual no-enemy fireteam stage remains active")
	_check(String(verdict.get("reason", "")) in ["mission_lifecycle_busy", "mission_movement_pending"], "active no-enemy movement refuses lifecycle capture through an applicable guard")
	return false

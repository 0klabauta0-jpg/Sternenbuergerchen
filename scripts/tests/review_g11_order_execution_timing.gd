extends "res://scripts/tests/order_execution_tick_verifier.gd"
## Real TAKE fixture; test subclass only wraps the unchanged controller method.
const GUARD = preload("res://scripts/tests/review2_isolated_user_guard.gd")
const TIMING_CONTROLLER = preload("res://scripts/tests/review_g11_timing_controller.gd")

func _open_scene() -> Node:
	var scene: Node = MISSION_TEST_SCENE.instantiate()
	scene.get_node("TacticalController").set_script(TIMING_CONTROLLER)
	root.add_child(scene)
	scene.get_node("SimulationRoot").set_physics_process(false)
	scene.get_node("TacticalController").set_process(false)
	for i in 10:
		await process_frame
	return scene

func _run_tests() -> void:
	if not bool(GUARD.verdict_from_environment().get("ok", false)):
		print("G11_TIMING refused: isolated profile required")
		quit(2)
		return
	var scene: Node = await _open_scene()
	var sim: Node = scene.get_node("SimulationRoot")
	var controller: Node = scene.get_node("TacticalController")
	var started: bool = _start_take(scene)
	var seen_active := false
	for tick in range(1, 301):
		sim._physics_process(TICK)
		seen_active = seen_active or _waypoint_active(scene, "take")
	var samples: Array = controller.get("review_g11_timings")
	var active: int = int(controller.get("review_g11_active_ticks"))
	var ok := started and seen_active and samples.size() >= 250 and active > 0
	print("G11_TIMING ", JSON.stringify({"scope":"six_order_execution_steps_inclusive", "unit":"usec", "fixture":"mission_reactivity_test TAKE; 5 own 2 enemy", "samples":samples, "active_ticks":active,"ticks":300,"result":"PASS" if ok else "FAIL"}))
	await _close_scene(scene)
	quit(0 if ok else 1)

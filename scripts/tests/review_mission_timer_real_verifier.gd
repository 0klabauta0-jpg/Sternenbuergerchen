extends "res://scripts/tests/skirmish_map_start_test.gd"

const GUARD = preload("res://scripts/tests/review2_isolated_user_guard.gd")
const TIMER_FIXTURE = preload("res://scripts/tests/review_mission_timer_real_fixture.gd")
const MAPS = ["res://maps/Ground_Mission01_32x32.json", "res://maps/satellite_crash_site.json"]

func _run() -> void:
	var guard: Dictionary = GUARD.verdict_from_environment()
	if not guard.ok:
		print("TIMER_REAL refused: ", guard.reason)
		quit(2)
		return
	await _check_menu()
	for map_path in MAPS:
		await _check_timer_map(map_path)
	print("TIMER_REAL checks=%d failures=%d" % [checks, failures])
	quit(1 if failures else 0)

func _check_timer_map(map_path: String) -> void:
	var requested: Dictionary = START.request_start(self, "skirmish", "new", "early", {}, map_path)
	check(requested.ok, "Startvertrag " + map_path)
	if not requested.ok:
		return
	var flow = load("res://scenes/meta/meta_layer_test.tscn").instantiate()
	flow.set_script(TIMER_FIXTURE)
	root.add_child(flow)
	var deadline := Time.get_ticks_msec() + 180000
	while String(flow.get_meta("skirmish_map_start_status", "")).is_empty() and Time.get_ticks_msec() < deadline:
		await process_frame
	var status: String = flow.get_meta("skirmish_map_start_status", "timeout")
	check(status == "applied", "Einsatz geladen: %s (%s)" % [map_path, status])
	if status != "applied":
		flow.queue_free()
		await process_frame
		return
	var mission: Node = flow.get("_active_mission")
	var setup: Node = mission.get_node_or_null("MissionSetup") if mission != null else null
	check(setup != null and String(setup.get("map_file_path")) == map_path, "richtige Karte " + map_path)
	check(float(flow.get("_active_mission_time_limit_seconds")) > 0.0, "aktives Limit " + map_path)
	var initial: String = flow.call("_build_meta_mission_timer_text")
	flow.timer_slot_resolutions = 0
	await _frames(120)
	check(flow.timer_slot_resolutions == 0, "120 laufende Frames ohne Uhr-Slotaufloesung " + map_path)
	var pause: Node = root.get_node("WorldPause")
	var paused_result: Dictionary = pause.call("request_set_paused", true, "timer-test")
	check(paused_result.get("ok", false), "Pause angenommen " + map_path)
	var frozen: String = flow.call("_build_meta_mission_timer_text")
	flow.timer_slot_resolutions = 0
	await _frames(120)
	check(flow.call("_build_meta_mission_timer_text") == frozen, "Uhr bleibt pausiert " + map_path)
	check(flow.timer_slot_resolutions == 0, "120 pausierte Frames ohne Uhr-Slotaufloesung " + map_path)
	pause.call("request_set_paused", false, "timer-test")
	check(not paused, "Fortsetzen " + map_path)
	await create_timer(1.2).timeout
	check(flow.call("_build_meta_mission_timer_text") != frozen, "Uhr laeuft nach Fortsetzen " + map_path)
	flow.set("_active_mission_started_at_msec", 1)
	flow.set("_active_mission_time_limit_seconds", 0.1)
	check(flow.call("_build_meta_mission_timer_text") == "00:00", "Restzeit endet bei null " + map_path)
	var driver: Node = mission.get_node_or_null("CombatLoopDriver")
	check(driver != null, "echter Missionsende-Besitzer vorhanden " + map_path)
	if driver != null:
		driver.set("mission_time_limit_seconds", 0.1)
		driver.set("_mission_started_at_msec", int(driver.call("_game_now_msec")) - 2000)
		driver.call("_update_combat_resolution")
		check(bool(driver.get("_combat_finished")) and String(driver.get("_mission_result_condition_override")) == "time_limit", "Zeitablauf beendet echten Einsatz " + map_path)
	print("TIMER_REAL map=%s initial=%s paused=%s slot_resolutions=%d" % [map_path, initial, frozen, flow.timer_slot_resolutions])
	flow.queue_free()
	await _frames(2)

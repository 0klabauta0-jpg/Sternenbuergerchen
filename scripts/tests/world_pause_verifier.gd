## Manuelle Pause, Einzelspieler-Einsatz (docs/tasks/MANUELLE_PAUSE_2026_12_01.md). Echte Missionsszene unter einem Kontext, der
## wie die Meta-Ebene Darstellung ist und einen pausierbaren MissionHost traegt. Prueft: Taste und Knopf schalten, Simulation und
## Spielzeit stehen, Planen geht, Weltuhr steht, Esc-Menue/Einstellungen pausieren nicht, Systemhalte, Ende des Kontexts.
extends SceneTree

const MISSION := preload("res://scenes/tests/mission_reactivity_test.tscn")
const WORLD_PAUSE_SCRIPT := preload("res://scripts/core/world_pause_runtime.gd")

var passed := 0
var failed := 0


func _init() -> void:
	call_deferred("_run")


func check(value: bool, label: String) -> void:
	if value:
		passed += 1
		print("PASS: ", label)
	else:
		failed += 1
		print("FAIL: ", label)


func physics_frames(count: int) -> void:
	for i in range(count):
		await physics_frame


func press_key(keycode: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = keycode
		event.keycode = keycode
		event.pressed = pressed
		root.push_input(event, true)
	await process_frame


func _run() -> void:
	root.size = Vector2i(1920, 1080)
	var pause: Node = root.get_node_or_null("WorldPause")
	check(pause != null, "WorldPause autoload exists")
	if pause == null:
		_finish()
		return
	check(InputMap.has_action(WORLD_PAUSE_SCRIPT.ACTION_TOGGLE), "input action world_pause_toggle exists")
	var key_events := InputMap.action_get_events(WORLD_PAUSE_SCRIPT.ACTION_TOGGLE)
	var has_p := false
	for event in key_events:
		has_p = has_p or (event is InputEventKey and (event as InputEventKey).physical_keycode == KEY_P)
	check(has_p, "P is bound to the pause")

	# Ohne Spielwelt (Hauptmenue/Lobby) gibt es keine Pause.
	var no_world: Dictionary = pause.call("request_set_paused", true, "test")
	check(not bool(no_world.ok) and String(no_world.reason) == WORLD_PAUSE_SCRIPT.REASON_NO_WORLD and not paused, "no pause without a world context")

	var context := Node.new()
	context.name = "FlowLikeContext"
	context.add_to_group(WORLD_PAUSE_SCRIPT.GROUP_CONTEXT)
	context.add_to_group(WORLD_PAUSE_SCRIPT.GROUP_PRESENTATION)
	root.add_child(context)
	var mission_host := Node.new()
	mission_host.name = "MissionHost"
	mission_host.add_to_group(WORLD_PAUSE_SCRIPT.GROUP_WORLD)
	context.add_child(mission_host)
	var mission: Node = MISSION.instantiate()
	mission_host.add_child(mission)
	for frame in range(16):
		await process_frame
	var sim: Node = mission.get_node("SimulationRoot")
	var controller: Node = mission.get_node("TacticalController")
	var driver: Node = mission.get_node("CombatLoopDriver")
	var tactical_ui: Node = mission.get_node("TacticalUI")
	var indicator: Node = pause.get_node("WorldPauseIndicator")

	var tick_before: int = int(sim.call("get_tick"))
	await physics_frames(5)
	check(int(sim.call("get_tick")) > tick_before, "baseline: simulation ticks without pause")
	indicator.call("_refresh")
	var idle_snapshot: Dictionary = indicator.call("get_indicator_snapshot")
	check(bool(idle_snapshot.visible) and String(idle_snapshot.button_text) == "Pause (P)" and not bool(idle_snapshot.banner_visible), "indicator offers the pause button in a world")

	# --- Pause per Taste -------------------------------------------------------------------------------------------
	await press_key(KEY_P)
	check(bool(pause.call("is_manually_paused")) and paused, "key P pauses the world (tree paused)")
	check(controller.process_mode == Node.PROCESS_MODE_ALWAYS and controller.can_process(), "tactical controller stays live for input")
	check(tactical_ui.process_mode == Node.PROCESS_MODE_ALWAYS and tactical_ui.can_process(), "tactical HUD stays live")
	check(mission_host.process_mode == Node.PROCESS_MODE_PAUSABLE, "mission host is held under the lifted context")
	check(not sim.can_process() and not driver.can_process(), "simulation and combat loop are stopped")
	var go_button: Node = mission.find_child("GoCommandMatrixButton", true, false)
	check(go_button != null and go_button.can_process(), "GO button remains operable")
	indicator.call("_refresh")
	var paused_snapshot: Dictionary = indicator.call("get_indicator_snapshot")
	check(bool(paused_snapshot.banner_visible) and String(paused_snapshot.banner_text) == "PAUSE" and String(paused_snapshot.button_text) == "Fortsetzen (P)", "indicator shows PAUSE and resume")

	var tick_paused: int = int(sim.call("get_tick"))
	var game_msec_paused: int = int(driver.call("_game_now_msec"))
	var world_msec_paused: int = int(pause.call("world_ticks_msec"))
	var wall_paused := Time.get_ticks_msec()
	var cooldown_before: float = float(controller.get("_drop_ship_cooldown_remaining"))
	controller.set("_drop_ship_cooldown_remaining", 5.0)
	await physics_frames(12)
	await create_timer(0.3, true).timeout
	check(int(sim.call("get_tick")) == tick_paused, "simulation tick stands during pause")
	check(int(driver.call("_game_now_msec")) == game_msec_paused, "mission game time stands during pause")
	check(Time.get_ticks_msec() - wall_paused >= 250 and absi(int(pause.call("world_ticks_msec")) - world_msec_paused) <= 5, "world clock stands while wall clock runs")
	check(is_equal_approx(float(controller.get("_drop_ship_cooldown_remaining")), 5.0), "controller drop cooldown stands")

	# --- Planen waehrend der Pause ---------------------------------------------------------------------------------
	var selected: PackedStringArray = controller.call("get_selected_fireteam_ids")
	var target: Vector2 = (mission.get_node("TargetMarker") as Node2D).global_position + Vector2(128, 0)
	var queue_before := str(sim.get("command_queue"))
	var planned: bool = controller.call("issue_right_click_command_for_test", target, "move", false)
	var plan_waypoints := 0
	for plan in Array(controller.call("_serialize_order_plans")):
		plan_waypoints += Array(Dictionary(plan).get("waypoints", [])).size()
	check(not selected.is_empty() and planned and plan_waypoints >= selected.size(), "waypoints can be planned during pause")
	check(int(sim.call("get_tick")) == tick_paused and str(sim.get("command_queue")) == queue_before, "planning during pause commits nothing to the simulation")

	# --- Fortsetzen per Knopf ------------------------------------------------------------------------------------
	indicator.call("press_button")
	await process_frame
	check(not bool(pause.call("is_manually_paused")) and not paused, "button resumes the world")
	check(controller.process_mode == Node.PROCESS_MODE_INHERIT and mission_host.process_mode == Node.PROCESS_MODE_INHERIT and context.process_mode == Node.PROCESS_MODE_INHERIT, "process modes are restored after resume")
	await physics_frames(5)
	check(int(sim.call("get_tick")) > tick_paused, "simulation runs again after resume")
	check(float(controller.get("_drop_ship_cooldown_remaining")) < 5.0, "controller clocks run again after resume")
	controller.set("_drop_ship_cooldown_remaining", cooldown_before)
	check(int(pause.call("get_debug_snapshot").get("halted_total_msec", 0)) >= 250, "paused span is booked into the world clock")

	# --- Knopf an, Taste aus ---------------------------------------------------------------------------------------
	indicator.call("press_button")
	await process_frame
	check(bool(pause.call("is_manually_paused")), "button pauses")
	await press_key(KEY_P)
	check(not bool(pause.call("is_manually_paused")) and not paused, "key P resumes")

	# --- Esc-Menue und Einstellungen pausieren nicht ---------------------------------------------------------------
	var escape: Node = root.get_node_or_null("GlobalEscapeMenu")
	check(escape != null, "GlobalEscapeMenu autoload exists")
	if escape != null:
		escape.call("open_menu")
		var tick_menu: int = int(sim.call("get_tick"))
		await physics_frames(5)
		check(bool(escape.call("is_menu_visible")) and not paused and int(sim.call("get_tick")) > tick_menu, "escape menu open: world keeps running")
		escape.call("open_settings")
		var tick_settings: int = int(sim.call("get_tick"))
		await physics_frames(5)
		check(bool(escape.call("is_settings_visible")) and not paused and int(sim.call("get_tick")) > tick_settings, "settings open: world keeps running")
		check(not bool(pause.call("is_manually_paused")), "menus did not set the pause")
		escape.call("close_menu")
		await process_frame

	# --- Systemhalt (Pleite/Laden): manuelle Pause gesperrt, nichts angehoben --------------------------------------
	pause.call("set_system_hold", WORLD_PAUSE_SCRIPT.HOLD_BANKRUPTCY, true)
	check(paused and not controller.can_process(), "system hold stops the whole tree as before")
	var held: Dictionary = pause.call("request_set_paused", true, "test")
	check(not bool(held.ok) and String(held.reason) == WORLD_PAUSE_SCRIPT.REASON_SYSTEM_HOLD, "manual pause is refused under a system hold")
	pause.call("set_system_hold", WORLD_PAUSE_SCRIPT.HOLD_BANKRUPTCY, false)
	check(not paused, "releasing the hold resumes the tree")
	# Ladehalt ueber eine laufende manuelle Pause: Baum bleibt bis zum Ende beider stehen.
	pause.call("request_set_paused", true, "test")
	pause.call("set_system_hold", WORLD_PAUSE_SCRIPT.HOLD_SCENE_LOADING, true)
	pause.call("set_system_hold", WORLD_PAUSE_SCRIPT.HOLD_SCENE_LOADING, false)
	check(paused and bool(pause.call("is_manually_paused")), "loading hold does not end a manual pause")

	# --- Ende des Kontexts hebt die Pause auf (Menues frieren nie ein) -------------------------------------------
	context.queue_free()
	await process_frame
	await process_frame
	check(not bool(pause.call("is_manually_paused")) and not paused, "pause ends when the world context leaves")
	indicator.call("_refresh")
	check(not bool(indicator.call("get_indicator_snapshot").visible), "indicator hides without a world")
	_finish()


func _finish() -> void:
	print("WORLD_PAUSE passed=%d failed=%d" % [passed, failed])
	quit(0 if failed == 0 else 1)

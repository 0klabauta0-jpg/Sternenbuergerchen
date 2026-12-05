extends SceneTree
## A8 (Codex-Review 05.12.): Nach dem Fortsetzen (Kampftreiber mit restore_checkpoint_elapsed_time) zeigt die
## Missionsuhr der Basisleiste (meta_layer_flow._build_meta_mission_timer_text) dieselbe Restzeit wie der
## Kampfcontroller (get_remaining_time_limit_seconds) und nicht "--:--". Ohne Kampftreiber bleibt der alte Weg.
const FLOW := preload("res://scripts/meta/meta_layer_flow.gd")
var passed := 0
var failed := 0

class Driver extends "res://scripts/tests/mission_combat_loop_driver.gd":
	func _game_now_msec() -> int: return 60000

func check(condition: bool, text: String) -> void:
	if condition: passed += 1
	else:
		failed += 1
		print("FAIL: " + text)

func _init() -> void: call_deferred("_run")

func _controller_text(seconds: float) -> String:
	return "%02d:%02d" % [int(floor(seconds / 60.0)), int(seconds) % 60]

func _run() -> void:
	var flow = FLOW.new()
	var scene := Node.new()
	var driver := Driver.new()
	driver.name = "CombatLoopDriver"
	scene.add_child(driver)
	driver.mission_time_limit_seconds = 300.0
	check(driver.restore_checkpoint_elapsed_time(120000).get("ok", false), "Kampftreiber laedt 120 s Laufzeit")
	var remaining: float = driver.get_remaining_time_limit_seconds()
	check(is_equal_approx(remaining, 180.0), "Kampftreiber meldet 180 s Rest (%.1f)" % remaining)
	# Ladeweg wie _enter_location_context: die Projektion bestimmt Start und Grenze der Basisleiste.
	var timer: Dictionary = flow._location_timer_view_projection(scene, {})
	flow._active_mission = scene
	flow._active_mission_started_at_msec = int(timer.started_at_msec)
	flow._active_mission_time_limit_seconds = float(timer.time_limit_seconds)
	var text: String = flow._build_meta_mission_timer_text()
	check(text == _controller_text(remaining), "Basisleiste zeigt dieselbe Restzeit wie der Kampfcontroller (%s, erwartet %s)" % [text, _controller_text(remaining)])
	# Ohne Kampftreiber (z. B. Einsatz ohne Gefechtsschleife) rechnet die Leiste weiter aus Start und Grenze.
	var bare := Node.new()
	flow._active_mission = bare
	flow._active_mission_started_at_msec = 0
	flow._active_mission_time_limit_seconds = 300.0
	check(flow._build_meta_mission_timer_text() == "--:--", "ohne Start und ohne Kampftreiber: --:--")
	flow._active_mission = null
	bare.free()
	scene.free()
	flow.free()
	print("=== RESULTS: %d passed, %d failed ===" % [passed, failed])
	quit(1 if failed > 0 else 0)

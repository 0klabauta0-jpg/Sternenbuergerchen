extends SceneTree
## „Alle Trupps“ hat mit Einsatz-Rahmen nur einen Stil-Besitzer (06.12.2026, Task docs/tasks/HUD_DURCHGANG_KOSTEN_2026_12_06.md).
## Kopflos, echte Einsatzszene mit nativem HUD und MissionShellHud:
## Wiederholtes Auffrischen (Controller-Knopfstile, dann Rahmen) wechselt weder die Mindestgröße noch die StyleBox-Objekte.
## Aufruf: godot --headless --path . -s res://scripts/tests/alle_trupps_stil_besitz_verifier.gd
## Abschluss: === RESULTS: N passed, M failed ===

const SCENE := preload("res://scenes/tests/mission_reactivity_test.tscn")
const ALL_BUTTON := "TacticalUI/BottomDock/BottomMargin/BottomRow/FireteamPanel/FireteamMargin/FireteamVBox/FireteamHeaderRow/AllFireteamsButton"

var passed := 0
var failed := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, label: String) -> bool:
	if ok:
		passed += 1
		print("PASS: ", label)
	else:
		failed += 1
		print("FAIL: ", label)
	return ok


func _state(button: Button) -> Array:
	var ids: Array = []
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		ids.append(button.get_theme_stylebox(state).get_instance_id() if button.has_theme_stylebox_override(state) else 0)
	return [button.custom_minimum_size, ids]


func _cycle(controller: Node, shell: Node) -> void:
	controller.call("_refresh_dynamic_button_styles")
	shell.call("_refresh_funk_switches")


func _run() -> void:
	root.size = Vector2i(1920, 1080)
	var scene := SCENE.instantiate()
	root.add_child(scene)
	for _frame in range(16):
		await process_frame
	var controller := scene.get_node("TacticalController")
	var shell := scene.get_node_or_null("TacticalUI/MissionShellHud")
	var button := scene.get_node_or_null(ALL_BUTTON) as Button
	if not _check(shell != null and button != null, "Ausgangslage: Einsatz-Rahmen und „Alle Trupps“ vorhanden"):
		print("=== RESULTS: %d passed, %d failed ===" % [passed, failed])
		quit(1)
		return
	_cycle(controller, shell)
	var first := _state(button)
	var sizes := {str(first[0]): true}
	var stable := true
	for i in range(4):
		_cycle(controller, shell)
		var now := _state(button)
		sizes[str(now[0])] = true
		stable = stable and now[1] == first[1]
	_check(sizes.size() == 1, "Mindestgröße bleibt über 5 Auffrischungen gleich (%s)" % ", ".join(sizes.keys()))
	_check(stable, "StyleBox-Objekte bleiben dieselben (kein Neuaufbau je Auffrischung)")
	controller.call("_update_ui", true, true)
	shell.call("_refresh_funk_switches")
	_check(_state(button) == first, "voller HUD-Durchgang ändert den Stil nicht mehr")
	_check(bool(controller.call("_mission_shell_hud_owns_all_fireteams_button")), "Besitz: Rahmen stylt „Alle Trupps“, Controller lässt ihn aus")

	scene.queue_free()
	await process_frame
	print("=== RESULTS: %d passed, %d failed ===" % [passed, failed])
	quit(1 if failed else 0)

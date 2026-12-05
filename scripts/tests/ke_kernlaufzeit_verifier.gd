## Review 04.12., Gruppe Kernlaufzeit (docs/tasks/KE_KERNLAUFZEIT_2026_12_05.md):
## KE5 Systemhalt waehrend der manuellen Pause stoppt auch die angehobenen Darstellungsknoten,
## KE6 die Landewiederholung bei ungleicher Bodenuhr reiht sich hoechstens einmal je Tick neu ein,
## KE8 das tote Feld _projection_entries_by_id ist aus dem Ereignisprotokoll entfernt.
extends SceneTree

const WORLD_PAUSE_SCRIPT := preload("res://scripts/core/world_pause_runtime.gd")
const EVENT_LOG_SCRIPT := preload("res://scripts/tactical/tactical_event_log.gd")

## KE6: echte SimulationRoot-Landewiederholung; nur die Landung selbst meldet immer "Bodenuhr ungleich".
class LandingProbe extends "res://scripts/core/simulation_root.gd":
	var landing_calls: int = 0

	func request_air_support_landing(_craft_id: String) -> Dictionary:
		landing_calls += 1
		if landing_calls > 50:
			return {"ok": true}
		return {"ok": false, "reason": "hex_clock_unsynced"}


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


func _run() -> void:
	await _ke5_hold_during_manual_pause()
	await _ke6_landing_retry_once_per_tick()
	_ke8_dead_projection_field()
	print("KE_KERNLAUFZEIT passed=%d failed=%d" % [passed, failed])
	quit(0 if failed == 0 else 1)


func _ke5_hold_during_manual_pause() -> void:
	var pause: Node = root.get_node_or_null("WorldPause")
	if pause == null:
		pause = WORLD_PAUSE_SCRIPT.new()
		pause.name = "WorldPause"
		root.add_child(pause)
	var context := Node.new()
	context.add_to_group(WORLD_PAUSE_SCRIPT.GROUP_CONTEXT)
	context.process_mode = Node.PROCESS_MODE_INHERIT
	root.add_child(context)
	var hud := Node.new()
	hud.add_to_group(WORLD_PAUSE_SCRIPT.GROUP_PRESENTATION)
	context.add_child(hud)
	check(bool(pause.call("request_set_paused", true, "test").get("ok", false)), "KE5: manual pause starts")
	check(hud.can_process(), "KE5: presentation node runs during the manual pause")
	pause.call("set_system_hold", WORLD_PAUSE_SCRIPT.HOLD_SCENE_LOADING, true)
	check(paused and not hud.can_process(), "KE5: a system hold stops the lifted presentation node too")
	pause.call("set_system_hold", WORLD_PAUSE_SCRIPT.HOLD_SCENE_LOADING, false)
	check(paused and hud.can_process(), "KE5: releasing the hold restores planning in the still running manual pause")
	pause.call("request_set_paused", false, "test")
	check(not paused and hud.process_mode == Node.PROCESS_MODE_INHERIT, "KE5: resume returns the original process mode")
	context.free()
	await process_frame


func _ke6_landing_retry_once_per_tick() -> void:
	var probe: Node = LandingProbe.new()
	probe.set("_air_support_sorties", {"craft_a": {}})
	probe.set("tick_counter", 7)
	probe.call("_air_try_return_landing", "craft_a")
	await process_frame
	await process_frame
	var calls: int = int(probe.get("landing_calls"))
	check(calls == 2, "KE6: an unsynced landing retries once after the tick, not endlessly (calls=%d)" % calls)
	probe.set("tick_counter", 8)
	probe.call("_air_try_return_landing", "craft_a")
	await process_frame
	await process_frame
	calls = int(probe.get("landing_calls"))
	check(calls == 4, "KE6: the next tick may retry again (calls=%d)" % calls)
	probe.free()


func _ke8_dead_projection_field() -> void:
	var names: Array = []
	for property in EVENT_LOG_SCRIPT.new().get_property_list():
		names.append(String(property.get("name", "")))
	check(not names.has("_projection_entries_by_id"), "KE8: the unread projection dictionary is gone")
	check(names.has("_projection_index"), "KE8: the projection index itself stays")

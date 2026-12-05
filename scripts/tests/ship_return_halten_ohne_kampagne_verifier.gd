extends SceneTree
## ship_return (docs/tasks/SPIELFEHLER_EINSATZ_2026_12_05.md, Befund 2; playtest_20261109_singleplayer_loop_smoke 43/1):
## Im Einsatz ohne Kampagne (Skirmish mit gelandetem Schiff) startete das Halten an ship_return nie. _hex_interaction_stop_state
## verlangte für ship_return immer den Kampagnen-Rückkehrkontext; ohne Kampagne ist er leer, „im Radius“ blieb falsch.
## Fixture-Controller (wie aufsitzen_zielschiff_verifier): Hex-Zustand und Trupp sind gestellt, die Entscheidung läuft im echten Code.
## Ausgabe: PASS:/FAIL:, Schlusszeile "=== RESULTS: N passed, M failed ===".

const UNIT_COMMAND := preload("res://scripts/npc/unit_command.gd")
const MARKER := Vector2(3267.0, -289.0)

class UnitFixture extends Node2D:
	var uid: String = ""
	var command = null
	func get_unit_id() -> String: return uid
	func get_fireteam_id() -> String: return "ft1"
	func get_health() -> int: return 100
	func get_vital_state() -> String: return "fit"
	func get_current_unit_command(): return command

class SimulationFixture extends Node:
	var positions: Dictionary = {}
	func is_hex_ground_runtime_active() -> bool: return true
	func get_hex_unit_state(id: String) -> Dictionary:
		return {"movement_state": {"moving": false}, "route_state": {"has_commitments": false}} if positions.has(id) else {}
	func get_hex_logical_unit_position(id: String) -> Variant: return positions.get(id, null)

class ControllerFixture extends "res://scripts/tests/mission_tactical_sandbox_controller.gd":
	var units: Array = []
	var return_context: Dictionary = {}
	func _hex_execution_units(_fireteam_id: String, _scope: Dictionary) -> Array: return units
	func _campaign_return_context() -> Dictionary: return return_context

var _passed := 0
var _failed := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, text: String) -> void:
	if ok:
		_passed += 1
		print("PASS: " + text)
	else:
		_failed += 1
		print("FAIL: " + text)

func _build(campaign: bool) -> Dictionary:
	var mission := Node.new()
	if campaign:
		mission.set_meta("campaign_ground_pilot_id", "pilot")
	var simulation := SimulationFixture.new()
	simulation.name = "SimulationRoot"
	mission.add_child(simulation)
	var controller := ControllerFixture.new()
	mission.add_child(controller)
	root.add_child(mission)
	var state := {"interaction_id": "ship_return", "interaction_marker_position": MARKER, "interaction_hold_radius": 96.0, "interaction_waypoint_id": "wp_0004"}
	for i in 2:
		var unit := UnitFixture.new()
		unit.uid = "u%d" % i
		unit.global_position = MARKER + Vector2(20.0 * i, 0.0)
		unit.command = UNIT_COMMAND.new()
		unit.command.command_type = UNIT_COMMAND.TYPE_HOLD_POSITION
		unit.command.command_token = "mission-use:wp_0004:" + unit.uid
		mission.add_child(unit)
		controller.units.append(unit)
		simulation.positions[unit.uid] = unit.global_position
	return {"mission": mission, "controller": controller, "state": state}

func _run() -> void:
	# Ohne Kampagne: Trupp hält am Marker -> im Radius, Halten darf starten.
	var built := _build(false)
	var stop: Dictionary = built.controller._hex_interaction_stop_state("ft1", built.state)
	_check(bool(stop.get("ready", false)), "Ohne Kampagne: Trupp steht und hält (%s)" % str(stop))
	_check(bool(stop.get("in_radius", false)), "Ohne Kampagne: Trupp am ship_return-Marker gilt als im Radius (%s)" % str(stop))
	built.mission.free()
	# Kampagne ohne Rückkehrkontext (Schiff nicht gelandet): unverändert nicht im Radius.
	built = _build(true)
	stop = built.controller._hex_interaction_stop_state("ft1", built.state)
	_check(not bool(stop.get("in_radius", true)), "Kampagne ohne Rückkehrkontext: nicht im Radius (wie bisher) (%s)" % str(stop))
	# Kampagne mit Rückkehrkontext am Marker: im Radius (wie bisher).
	built.controller.return_context = {"craft_id": "ship", "position": MARKER, "crew": built.controller.units}
	stop = built.controller._hex_interaction_stop_state("ft1", built.state)
	_check(bool(stop.get("in_radius", false)), "Kampagne mit Rückkehrkontext am Marker: im Radius (wie bisher) (%s)" % str(stop))
	# Kampagne, Zugang inzwischen verschoben: nicht im Radius (wie bisher).
	built.controller.return_context = {"craft_id": "ship", "position": MARKER + Vector2(300, 0), "crew": built.controller.units}
	stop = built.controller._hex_interaction_stop_state("ft1", built.state)
	_check(not bool(stop.get("in_radius", true)), "Kampagne, Zugang verschoben: nicht im Radius (wie bisher) (%s)" % str(stop))
	built.mission.free()
	print("=== RESULTS: %d passed, %d failed ===" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)

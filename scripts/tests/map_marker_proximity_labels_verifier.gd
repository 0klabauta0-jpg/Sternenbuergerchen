extends SceneTree
## Playtest 06.12.2026 (exe 53acf8a, Punkt 14): Beschriftungen auf der Karte.
## - Ziel- und Routenbeschriftungen ("Satellitendaten · sichern", "Mit dem Schiff zurückkehren · erledigt") erscheinen erst, wenn eine eigene
##   Einheit naeher als 10 Felder steht; der Bodenring bleibt.
## - "Mit dem Chip zum Schiff" ist gesperrt, bis die Daten gesichert sind: solange weder Ring noch Text (nicht am festen Landepad).
## - Haendler/Tankservice (trade_service) sind immer beschriftet.
## - Kein englisches Ergebnisschild ("VICTORY", "Winner team_alpha", "objective_capture") nach dem Einsatzende.
## Strukturpruefung an der echten TerrainMap3DView (headless); Bildbeleg getrennt (Notizordner).

const TERRAIN_MAP_DATA_SCRIPT: GDScript = preload("res://scripts/terrain/terrain_map_data.gd")
const TERRAIN_MAP_3D_VIEW_SCRIPT: GDScript = preload("res://scripts/terrain/terrain_map_3d_view.gd")

var _passed: int = 0
var _failed: int = 0


class FakeUnit:
	extends Node2D
	var team_id: String = "team_alpha"
	func get_team_id() -> String:
		return team_id
	func get_vital_state() -> String:
		return "alive"


func _init() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	print("=== Map Marker Proximity Labels (Playtest 06.12.2026, Punkt 14) ===")
	await _test_proximity_and_services()
	print("=== RESULTS: %d passed, %d failed ===" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _test_proximity_and_services() -> void:
	var map_data = TERRAIN_MAP_DATA_SCRIPT.call("create_empty", "p14_labels", Vector2i(64, 64), Vector2.ZERO, 64.0, 32.0, 2)
	var view: Node = TERRAIN_MAP_3D_VIEW_SCRIPT.new()
	root.add_child(view)
	view.call("configure_from_map", map_data)
	await _wait_frames(3)
	view.call("set_fog_of_war_state", {"team_id": "team_alpha", "mode": "off"})
	var near: float = float(view.call("get_player_label_near_distance")) if view.has_method("get_player_label_near_distance") else -1.0
	_assert(is_equal_approx(near, 10.0 * 128.0), "Naehe-Regel: 10 Felder (Feldbreite 128) = %s" % near)
	var satellite := Vector2(4000.0, 0.0)
	var trader := Vector2(-4000.0, 0.0)
	var unit := FakeUnit.new()
	unit.name = "P14Unit"
	unit.position = Vector2.ZERO
	root.add_child(unit)
	view.call("set_unit_nodes", [unit])
	view.call("set_mission_status_payload", {
		"mission_resolved": true,
		"result": "victory",
		"winning_team_id": "team_alpha",
		"win_condition_type": "objective_capture",
		"objective_position": satellite,
		"interaction_objectives_only": true,
		"route_callouts": [{"id": "ship_return_callout", "world_position": Vector2(0.0, 3000.0), "short_label": "Mit dem Schiff zurückkehren", "tone": "complete", "target_marker_id": "ship_return"}],
		"mission_interaction_visual_states": [
			{"id": "satellite_data", "interaction_id": "satellite_data", "marker_id": "satellite_data", "step_id": "secure_satellite", "world_position": satellite, "player_label": "Satellitendaten · sichern", "tone": "next"},
			{"id": "ship_return", "interaction_id": "ship_return", "marker_id": "ship_return", "step_id": "return_to_ship", "world_position": Vector2(0.0, 300.0), "player_label": "Mit dem Chip zum Schiff zurückkehren · Noch gesperrt", "tone": "blocked", "status": "blocked", "blocked_by_step_id": "secure_satellite"},
			{"id": "trade_service", "interaction_id": "trade_service", "marker_id": "trade_service", "step_id": "trade_service", "world_position": trader, "player_label": "Händler · Tankservice", "tone": "neutral"},
		],
	})
	await _wait_frames(2)
	var status_root: Node = view.find_child("StatusRoot3D", true, false)
	_assert(status_root != null, "StatusRoot3D vorhanden")
	if status_root == null:
		view.queue_free(); unit.queue_free()
		await _wait_frames(2)
		return
	# Kein englisches Ergebnisschild.
	_assert(status_root.find_child("MissionResultLabel3D", true, false) == null, "Kein Ergebnisschild 'VICTORY / Winner / objective_capture' auf der Karte")
	var english: PackedStringArray = []
	for label in _labels(status_root):
		var text: String = String(label.text)
		for word in ["VICTORY", "Victory", "Winner", "objective_capture", "Object Capture", "team_alpha", "RESOLVED"]:
			if text.contains(word): english.append(text)
	_assert(english.is_empty(), "Keine englischen Debugtexte in Kartenbeschriftungen (%s)" % str(english))
	# Fern: Ziel- und Routentext verborgen, Bodenring sichtbar, Dienst beschriftet.
	_assert(not _label_visible(status_root, "MissionInteractionStateLabel_satellite_data"), "Fern (>10 Felder): 'Satellitendaten' nicht beschriftet")
	_assert(not _label_visible(status_root, "RouteCalloutLabel_ship_return_callout"), "Fern: Routenhinweis 'Mit dem Schiff zurückkehren' nicht beschriftet")
	_assert(_node_visible(status_root, "MissionInteractionStateMarker_satellite_data"), "Fern: Bodenring am Satelliten bleibt sichtbar")
	_assert(_label_visible(status_root, "MissionInteractionStateLabel_trade_service"), "Händler/Tankservice immer beschriftet (fern)")
	_assert(status_root.find_child("MissionInteractionStateMarker_ship_return", true, false) == null and status_root.find_child("MissionInteractionStateLabel_ship_return", true, false) == null, "Gesperrt: 'Mit dem Chip zum Schiff' weder Ring noch Text, obwohl eine Einheit daneben steht")
	# Nah an den Satelliten (8 Felder): Beschriftung erscheint, Dienst bleibt.
	unit.position = satellite - Vector2(8.0 * 128.0, 0.0)
	await _wait_seconds(0.4)
	_assert(_label_visible(status_root, "MissionInteractionStateLabel_satellite_data"), "Nah (8 Felder): 'Satellitendaten' beschriftet")
	_assert(_label_visible(status_root, "MissionInteractionStateLabel_trade_service"), "Händler/Tankservice bleibt beschriftet (nah am Satelliten)")
	_assert(not _label_visible(status_root, "RouteCalloutLabel_ship_return_callout"), "Andere ferne Ziele bleiben unbeschriftet")
	# Wieder weg (12 Felder): Beschriftung verschwindet.
	unit.position = satellite - Vector2(12.0 * 128.0, 0.0)
	await _wait_seconds(0.4)
	_assert(not _label_visible(status_root, "MissionInteractionStateLabel_satellite_data"), "Wieder fern (12 Felder): 'Satellitendaten' verborgen")
	# Fremde Einheit nah: zaehlt nicht.
	unit.team_id = "team_bravo"
	unit.position = satellite
	await _wait_seconds(0.4)
	_assert(not _label_visible(status_root, "MissionInteractionStateLabel_satellite_data"), "Gegner am Ziel enthuellt die Beschriftung nicht")
	var snapshot: Dictionary = Dictionary(view.call("get_player_label_proximity_snapshot")) if view.has_method("get_player_label_proximity_snapshot") else {}
	_assert(Array(snapshot.get("gated", [])).size() == 2 and String(snapshot.get("own_team_id", "")) == "team_alpha", "Lesesicht: zwei Beschriftungen unter der Naehe-Regel, Dienst nicht (%s)" % str(snapshot.get("gated", [])))
	# Daten gesichert: der Rueckkehrpunkt wird freigegeben und erscheint (Ring sofort, Text in der Naehe).
	var payload: Dictionary = Dictionary(view.get("_mission_status_payload")).duplicate(true)
	for state in Array(payload.get("mission_interaction_visual_states", [])):
		if String(state.get("id", "")) == "ship_return":
			state["status"] = "usable"; state["tone"] = "next"; state["blocked_by_step_id"] = ""; state["player_label"] = "Mit dem Chip zum Schiff zurückkehren · Bereit"
	unit.team_id = "team_alpha"
	unit.position = Vector2.ZERO
	view.call("set_mission_status_payload", payload)
	await _wait_seconds(0.4)
	_assert(_node_visible(status_root, "MissionInteractionStateMarker_ship_return"), "Freigegeben: Ring am Schiff erscheint")
	_assert(_label_visible(status_root, "MissionInteractionStateLabel_ship_return"), "Freigegeben und nah: 'Mit dem Chip zum Schiff' beschriftet")
	# Eroberungsmodi: Zielschild auf Deutsch statt "OBJ team_alpha / CAP 40% CONTESTED".
	view.set("_mission_status_payload", {"objective_owner_team_id": "", "objective_capturing_team_id": "team_bravo", "objective_contested": false})
	var objective_text: String = String(view.call("_build_objective_status_label_text", 0.4))
	_assert(objective_text == "Ziel: neutral
Einnahme 40 % · geht an Team Bravo", "Zielschild deutsch (%s)" % objective_text.replace("
", " / "))
	view.set("_mission_status_payload", {"objective_owner_team_id": "team_alpha", "objective_contested": true})
	objective_text = String(view.call("_build_objective_status_label_text", 1.0))
	_assert(objective_text == "Ziel: Team Alpha
Einnahme 100 % · umkämpft" and not objective_text.contains("OBJ") and not objective_text.contains("CAP"), "Zielschild umkämpft deutsch (%s)" % objective_text.replace("
", " / "))
	view.queue_free()
	unit.queue_free()
	await _wait_frames(2)


func _labels(parent: Node) -> Array:
	var result: Array = []
	for child in parent.get_children():
		if child is Label3D:
			result.append(child)
		result.append_array(_labels(child))
	return result


func _label_visible(parent: Node, node_name: String) -> bool:
	return _node_visible(parent, node_name)


func _node_visible(parent: Node, node_name: String) -> bool:
	var node := parent.find_child(node_name, true, false) as Node3D
	return node != null and node.visible


func _wait_frames(frame_count: int) -> void:
	for _index in range(frame_count):
		await process_frame


func _wait_seconds(seconds: float) -> void:
	var until: int = Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < until:
		await process_frame


func _assert(condition: bool, message: String) -> void:
	if condition:
		_passed += 1
		print("PASS: %s" % message)
	else:
		_failed += 1
		print("FAIL: %s" % message)

extends SceneTree
## Nacharbeit zu Fall 1 (docs/tasks/PLAYTEST_BEDIENFAELLE_2026_12_04.md): Ein wartendes Schiff ohne Landezone hat genau eine
## Lage, die alle Leser sehen. Echte Einsatzszene auf satellite_crash_site, Karte "waiting" ohne LZ.
## Vergleich gegen den Kartenpfad (_get_mission_dropship_card_position -> Haltepunkt _get_mission_dropship_hold_position):
##  A) _get_air_asset_position() (Luftziel-Status, Bedrohungs- und Rueckmeldungs-Effekte)
##  B) Luftziel-Status-Schnappschuss "position"
##  C) veroeffentlichter Schiffskontext (_refresh_world_overlays -> "position")
##  D) Abflugziel _get_drop_exit_position() fuer to_fob/to_homebase ohne LZ liegt am selben Haltepunkt, nicht im Karteninneren.
##     (Der Kartenpfad zielt im Zustand to_fob weiter auf die ungekappte Staging-Lage vom Haltepunkt aus; diese
##     Abweichung der Abflugstrecke steht als Folgeauftrag in der Task-Datei und wird hier nur ausgegeben.)
##  E) Mit LZ bleibt alles wie bisher (Lage = LZ, Abflugziel = LZ + Anflugrichtung * _get_drop_offmap_distance()).
## Schreibt nichts nach user://. Schlusszeile: SCHIFF_OHNE_LZ_LAGE passed=N failed=M

const MAP_PATH := "res://maps/satellite_crash_site.json"
const SCENARIO := "res://data/mission_scenarios/satellite_recovery.json"
const MISSION := preload("res://scenes/tests/mission_reactivity_test.tscn")
const CRAFT := "lage_fixture_ship"

var _passed := 0
var _failed := 0

func _init() -> void:
	call_deferred("_run")

func _check(ok: bool, text: String) -> void:
	if ok:
		_passed += 1
		print("PASS: " + text)
	else:
		_failed += 1
		print("FAIL: " + text)

func _near(a: Vector2, b: Vector2) -> bool:
	return a.is_finite() and b.is_finite() and a.distance_to(b) <= 1.0

func _run() -> void:
	var scene: Node = MISSION.instantiate()
	scene.set_meta("singleplayer_mission_identity", {"craft_id": CRAFT, "job_id": "satellite_recovery", "scenario_id": "satellite_recovery"})
	var setup: Node = scene.get_node("MissionSetup")
	setup.set("map_file_path", MAP_PATH)
	setup.set("scenario_file_path", SCENARIO)
	setup.set("defer_friendly_runtime_activation", false)
	setup.set("selected_team_unit_ids", PackedStringArray(["unit_alpha"]))
	setup.set("selected_team_fireteam_ids", PackedStringArray(["ft1"]))
	root.add_child(scene)
	await process_frame
	await physics_frame
	var controller: Node = scene.get_node("TacticalController")
	var card := {"craft_id": CRAFT, "display_name": "Lage Fixture", "payload_source": "homebase_direct", "state": "waiting", "passenger_count": 1, "embarked_unit_ids": ["unit_alpha"], "boarded_fireteam_ids": ["ft1"], "has_lz_position": false, "approach_angle": "NW"}
	var planning: Dictionary = controller.call("get_planning_state")
	planning.merge({"mission_drop_source": "homebase_direct", "mission_drop_craft_id": CRAFT, "mission_drop_state": "waiting", "drop_ship_staged": true, "embarked_unit_ids": ["unit_alpha"], "deployed_unit_ids": [], "has_lz_position": false, "mission_drop_cards": [card]}, true)
	controller.call("set_planning_state", planning)
	controller.call("_select_mission_dropship_craft", CRAFT, false)
	controller.call("_refresh_world_overlays")
	await process_frame

	var entry: Dictionary = controller.call("_find_mission_dropship_card_entry", CRAFT)
	_check(String(entry.get("state", "")) == "waiting" and not bool(entry.get("has_lz_position", true)), "Ausgangslage: Karte wartet ohne Landezone (%s)" % str(entry.get("state", "")))
	var hold: Vector2 = controller.call("_get_mission_dropship_hold_position", 0)
	var card_position: Vector2 = controller.call("_get_mission_dropship_card_position", entry, 0, "waiting")
	var bounds: Rect2 = controller.call("_get_map_world_bounds")
	print("LAGE hold=", hold, " card=", card_position, " bounds=", bounds, " staging_alt=", controller.call("_get_drop_staging_position"))
	_check(_near(card_position, hold), "Kartenpfad: wartendes Schiff ohne LZ steht am Haltepunkt %s" % str(hold))

	var air: Vector2 = controller.call("_get_air_asset_position")
	_check(_near(air, hold), "A: Luftziel-Lage ohne LZ = Haltepunkt (%s gegen %s)" % [str(air), str(hold)])
	controller.set("_air_asset_status", null)
	controller.call("_ensure_air_asset_status")
	var status: Dictionary = controller.call("get_air_asset_status_snapshot")
	_check(_near(Vector2(status.get("position", Vector2.INF)), hold), "B: Luftziel-Status zeigt den Haltepunkt (%s)" % str(status.get("position", "")))
	var context: Dictionary = Dictionary(Dictionary(scene.get_node("SimulationRoot").get("_multiplayer_raw_snapshot_context")).get("dropship", {}))
	print("LAGE context=", context.get("position", "<fehlt>"))
	_check(_near(Vector2(context.get("position", Vector2.INF)), hold), "C: veroeffentlichter Schiffskontext zeigt den Haltepunkt (%s)" % str(context.get("position", "<fehlt>")))
	var exit_now: Vector2 = controller.call("_get_drop_exit_position")
	var card_exit: Vector2 = controller.call("_get_mission_dropship_card_target_position", entry, 0, "to_fob", hold)
	print("LAGE abflug=", exit_now, " kartenpfad_to_fob=", card_exit)
	_check(_near(exit_now, hold), "D: Abflugziel ohne LZ liegt am Haltepunkt (%s gegen %s)" % [str(exit_now), str(hold)])

	# E) mit LZ unveraendert
	var lz: Vector2 = Vector2(controller.call("_get_map_world_bounds").get_center())
	controller.get("_cards").call("set_lz", lz)
	var offset: Vector2 = Vector2(controller.get_script().get_script_constant_map()["APPROACH_OFFSETS"].get(String(controller.call("_get_approach_angle_name")), Vector2(180.0, -112.0)))
	var expected_exit: Vector2 = lz + offset.normalized() * float(controller.call("_get_drop_offmap_distance"))
	_check(_near(Vector2(controller.call("_get_air_asset_position")), lz), "E: mit LZ ist die Luftziel-Lage die LZ")
	_check(_near(Vector2(controller.call("_get_drop_exit_position")), expected_exit), "E: mit LZ bleibt das Abflugziel LZ + Richtung * Abflugdistanz")
	scene.queue_free()
	await process_frame
	print("SCHIFF_OHNE_LZ_LAGE passed=%d failed=%d" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)

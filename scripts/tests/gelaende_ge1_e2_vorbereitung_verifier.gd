extends SceneTree
## Review 04.12.2026, GE1: nur im Editor sichtbare E2-Objekte (Startpunkt der Gegnergruppe, Vorkommen-Anker, Auftragsmarker)
## duerfen in einer Ansicht ohne Editor-Merkmal nicht gezeichnet werden. Die versteckte Vorbereitungsansicht haengt direkt an
## MetaLayerFlow (kein Geschwisterknoten MissionSetup) und blendet die Editor-Markierungen aus; was sie zeichnet, uebernimmt die
## Einsatzansicht ueber den Zwischenspeicher. Kopflos, liest maps/test_mission.json nur, aendert keine Datei.
## Faelle: Vorbereitung (Eltern ohne MissionSetup, Markierungen aus), Einsatz (Geschwister MissionSetup), Editor (Markierungen an).
## Nacharbeit: echte Uebergabe Vorbereitung -> Zwischenspeicher -> Einsatzansicht (Ground_Mission02) und Heimatbasis
## (homebase_frontier_exploration): nur im Editor sichtbare Objekte entfallen, im Spiel sichtbare bleiben.
## Blut nur per Pruefschalter (blood_override), kein Zugriff auf Einstellungen unter user://.
## Ausgabe: GE1_E2_VORBEREITUNG passed=N failed=M
const GUARD = preload("res://scripts/tests/review2_isolated_user_guard.gd")
const VIEW = preload("res://scripts/terrain/terrain_map_3d_view.gd")
const RULES = preload("res://scripts/terrain/e2_object_rules.gd")
const MAP_DATA = preload("res://scripts/terrain/terrain_map_data.gd")
const MAP := "res://maps/test_mission.json"
const EDITOR_ONLY := ["e2_gegnergruppe", "e2_vorkommen", "e2_marker_rally_point"]
const GAME_VISIBLE := ["e2_kiste", "e2_bodenfund", "e2_haendler", "e2_huelsen", "e2_blut_fleck"]
const REGIONAL_MAP := "res://maps/Ground_Mission02_128x128.json"
const HOMEBASE_MAP := "res://maps/homebase_frontier_exploration.json"

var _passed := 0
var _failed := 0


func _init() -> void:
	# Die Ansicht liest die Einstellungsdatei (Landschaftsschalter): nur mit umgeleitetem APPDATA.
	if GUARD.require_isolated_user_data():
		call_deferred("_run")


func _check(ok: bool, text: String) -> void:
	if ok:
		_passed += 1
	else:
		_failed += 1
	print("%s: %s" % ["PASS" if ok else "FAIL", text])


func _make_case(label: String, with_mission_setup: bool, markers_visible: bool) -> Dictionary:
	var holder := Node.new()
	holder.name = label
	root.add_child(holder)
	if with_mission_setup:
		var setup := Node.new()
		setup.name = "MissionSetup"
		holder.add_child(setup)
	var view = VIEW.new()
	holder.add_child(view)
	view.hide()
	view.set_authoring_markers_visible(markers_visible)
	return {"holder": holder, "view": view}


func _count_assets(view: Node, type_id: String) -> int:
	return view.find_children("Asset_%s_*" % type_id, "Node3D", true, false).size()


func _run() -> void:
	var map = MAP_DATA.load_from_file(MAP)
	if map == null:
		_check(false, "Karte %s laedt" % MAP)
		_finish()
		return
	# Drei freie Felder ohne Objekt bekommen je ein nur im Editor sichtbares E2-Objekt (nur im Speicher).
	var placed: Array = []
	for tile in map.get_tiles():
		if placed.size() >= EDITOR_ONLY.size():
			break
		if bool(tile.walkable) and String(tile.object_type_id).is_empty() and int(tile.height_level) == 0:
			tile.object_type_id = EDITOR_ONLY[placed.size()]
			placed.append(tile.grid_position)
	_check(placed.size() == EDITOR_ONLY.size(), "drei freie Felder fuer E2-Objekte gefunden (%d)" % placed.size())
	var focus: Vector2 = map.get_tile_at_grid(placed[0]).world_position if not placed.is_empty() else Vector2.ZERO

	var prep := _make_case("MetaLayerFlowStandIn", false, false)
	var mission := _make_case("MissionSceneStandIn", true, false)
	var editor := _make_case("MapEditorStandIn", false, true)
	# Regel direkt: die Vorbereitung zaehlt als Einsatz, der Editor nicht.
	_check(bool(RULES.skip_visual("e2_gegnergruppe", prep.view)), "Regel: Vorbereitungsansicht (ohne MissionSetup, Markierungen aus) zeichnet den Gegner-Startpunkt nicht")
	_check(bool(RULES.skip_visual("e2_gegnergruppe", mission.view)), "Regel: Einsatzansicht (Geschwister MissionSetup) zeichnet den Gegner-Startpunkt nicht")
	_check(not bool(RULES.skip_visual("e2_gegnergruppe", editor.view)), "Regel: Editoransicht (Markierungen an) zeichnet den Gegner-Startpunkt")
	_check(not bool(RULES.skip_visual("e2_huelsen", prep.view)), "Regel: Huelsen bleiben auch in der Vorbereitung sichtbar")

	for entry in [prep, mission, editor]:
		entry.view.configure_from_map(map, focus, 14.0)
	for i in 3:
		await process_frame
	for type_id in EDITOR_ONLY:
		var in_prep := _count_assets(prep.view, type_id)
		var in_mission := _count_assets(mission.view, type_id)
		var in_editor := _count_assets(editor.view, type_id)
		_check(in_prep == 0, "Vorbereitung zeichnet %s nicht (%d Knoten)" % [type_id, in_prep])
		_check(in_mission == 0, "Einsatz zeichnet %s nicht (%d Knoten)" % [type_id, in_mission])
		_check(in_editor >= 1, "Editor zeichnet %s (%d Knoten)" % [type_id, in_editor])
	for entry in [prep, mission, editor]:
		entry.holder.queue_free()
	for i in 2:
		await process_frame
	await _handover_case()
	await _homebase_case()
	_finish()


## Platziert je Typ ein Objekt (nur im Speicher) auf freie, begehbare Felder nahe start; liefert die Felder.
func _place(map, type_ids: Array, start: Vector2i) -> Array:
	var placed: Array = []
	for radius in range(0, 40):
		for tile in map.get_tiles():
			if placed.size() >= type_ids.size():
				return placed
			var g: Vector2i = tile.grid_position
			if maxi(absi(g.x - start.x), absi(g.y - start.y)) != radius:
				continue
			if bool(tile.walkable) and String(tile.object_type_id).is_empty():
				tile.object_type_id = type_ids[placed.size()]
				placed.append(g)
	return placed


## Nacharbeit: echte Uebergabe. Vorbereitung (versteckt, Markierungen aus, Eltern ohne MissionSetup) fuellt den
## Zwischenspeicher; die Einsatzansicht (Geschwister MissionSetup) uebernimmt ihn per set_prepared_terrain_resource_cache.
## Regionalkarte Ground_Mission02 (nur gelesen, Objekte nur im Speicher).
func _handover_case() -> void:
	var map = MAP_DATA.load_from_file(REGIONAL_MAP)
	var placed := _place(map, EDITOR_ONLY, Vector2i(64, 64))
	_check(placed.size() == EDITOR_ONLY.size(), "Uebergabe: %d E2-Objekte auf Ground_Mission02 gesetzt" % placed.size())
	var focus: Vector2 = map.get_tile_at_grid(placed[0]).world_position
	var prep := _make_case("MetaLayerFlowStandIn2", false, false)
	prep.view.configure_terrain_resource_prefill(map)
	var deadline := Time.get_ticks_msec() + 300000
	while prep.view.get_terrain_resource_preparation_snapshot().status == "preparing_resources" and Time.get_ticks_msec() < deadline:
		await process_frame
	var cache: RefCounted = prep.view.get_prepared_terrain_resource_cache()
	_check(cache != null, "Uebergabe: Vorbereitung liefert den Zwischenspeicher (%s)" % String(prep.view.get_terrain_resource_preparation_snapshot().status))
	prep.holder.queue_free()
	await process_frame
	if cache == null:
		return
	var mission := _make_case("MissionSceneStandIn2", true, false)
	mission.view.set_prepared_terrain_resource_cache(cache)
	mission.view.configure_from_map(map, focus, 14.0)
	for i in 3:
		await process_frame
	var restores: int = int(mission.view.get_terrain_resource_preparation_snapshot().get("resource_restore_count", 0))
	var chunk: Vector2i = mission.view.call("_get_ground_batch_chunk_position", placed[0])
	_check(restores > 0 and Dictionary(mission.view.get("_regional_chunk_nodes")).has(chunk), "Uebergabe: Einsatzansicht holt Stuecke aus dem Zwischenspeicher (%d), auch das Stueck der Objekte" % restores)
	for type_id in EDITOR_ONLY:
		var count := _count_assets(mission.view, type_id)
		_check(count == 0, "Uebergabe: Einsatzansicht zeigt %s aus dem Zwischenspeicher nicht (%d Knoten)" % [type_id, count])
	mission.holder.queue_free()
	await process_frame


## Nacharbeit: Heimatbasis (explorable_homebase: Markierungen aus, kein MissionSetup, Heimatbasis-Optik). Nur im Editor
## sichtbare Objekte entfallen dort gewollt (Auftrags-/Gegner-Startpunkte gehoeren zum Einsatz-Entwurf); im Spiel sichtbare
## E2-Objekte (Kiste, Bodenfund, Haendler, Huelsen, Blut) zeichnet sie wie der Editor. Blut per Pruefschalter an (kein
## Lesezugriff auf Einstellungen).
func _homebase_case() -> void:
	RULES.blood_override = 1
	var map = MAP_DATA.load_from_file(HOMEBASE_MAP)
	var types: Array = EDITOR_ONLY + GAME_VISIBLE
	var start: Vector2i = map.get_grid_size() / 2
	var placed := _place(map, types, start)
	_check(placed.size() == types.size(), "Heimatbasis: %d E2-Objekte gesetzt" % placed.size())
	var focus: Vector2 = map.get_tile_at_grid(placed[0]).world_position
	var base := _make_case("HomebaseRuntimeStandIn", false, false)
	base.view.set_frontier_art_enabled(true)
	base.view.set_homebase_visuals_enabled(true)
	var editor := _make_case("MapEditorStandIn2", false, true)
	for entry in [base, editor]:
		entry.view.configure_from_map(map, focus, 22.0)
	for i in 3:
		await process_frame
	for type_id in EDITOR_ONLY:
		var count := _count_assets(base.view, type_id)
		_check(count == 0, "Heimatbasis zeichnet nur im Editor sichtbares %s nicht (%d Knoten)" % [type_id, count])
	for type_id in GAME_VISIBLE:
		var in_base := _count_assets(base.view, type_id)
		var in_editor := _count_assets(editor.view, type_id)
		_check(in_editor >= 1 and in_base == in_editor, "Heimatbasis zeichnet im Spiel sichtbares %s wie der Editor (%d / %d Knoten)" % [type_id, in_base, in_editor])
	for entry in [base, editor]:
		entry.holder.queue_free()
	await process_frame
	RULES.blood_override = -1


func _finish() -> void:
	VIEW.drain_orphan_pool_tasks(true)
	print("=== RESULTS: %d passed, %d failed ===" % [_passed, _failed])
	print("GE1_E2_VORBEREITUNG passed=%d failed=%d" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)

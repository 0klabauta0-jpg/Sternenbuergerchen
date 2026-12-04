extends SceneTree
## Review 04.12.2026, GE1: nur im Editor sichtbare E2-Objekte (Startpunkt der Gegnergruppe, Vorkommen-Anker, Auftragsmarker)
## duerfen in einer Ansicht ohne Editor-Merkmal nicht gezeichnet werden. Die versteckte Vorbereitungsansicht haengt direkt an
## MetaLayerFlow (kein Geschwisterknoten MissionSetup) und blendet die Editor-Markierungen aus; was sie zeichnet, uebernimmt die
## Einsatzansicht ueber den Zwischenspeicher. Kopflos, liest maps/test_mission.json nur, aendert keine Datei.
## Faelle: Vorbereitung (Eltern ohne MissionSetup, Markierungen aus), Einsatz (Geschwister MissionSetup), Editor (Markierungen an).
## Ausgabe: GE1_E2_VORBEREITUNG passed=N failed=M
const VIEW = preload("res://scripts/terrain/terrain_map_3d_view.gd")
const RULES = preload("res://scripts/terrain/e2_object_rules.gd")
const MAP_DATA = preload("res://scripts/terrain/terrain_map_data.gd")
const MAP := "res://maps/test_mission.json"
const EDITOR_ONLY := ["e2_gegnergruppe", "e2_vorkommen", "e2_marker_rally_point"]

var _passed := 0
var _failed := 0


func _init() -> void:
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
	_finish()


func _finish() -> void:
	VIEW.drain_orphan_pool_tasks(true)
	print("=== RESULTS: %d passed, %d failed ===" % [_passed, _failed])
	print("GE1_E2_VORBEREITUNG passed=%d failed=%d" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)

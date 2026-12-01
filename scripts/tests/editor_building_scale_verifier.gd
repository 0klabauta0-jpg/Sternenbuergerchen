extends SceneTree
## Editor S2 (EDITOR_POLISA_BAUSTEINE_2026_12_01): gesetztes Gebaeude nachtraeglich skalieren.
## Echte Editor-Szene, Weg ueber das Massstab-Feld (set_selected_object_scale) und den Gebaeudeplan.
const EDITOR = preload("res://scenes/editor/map_editor.tscn")
const MAP = preload("res://scripts/terrain/terrain_map_data.gd")
const AUTHORING = preload("res://scripts/editor/building_layout_authoring.gd")
const ASSET := "frontier_hall_exterior"
var passed := 0
var failed := 0
var editor: Node


func _init() -> void:
	call_deferred("_run")


func check(value: bool, label: String) -> void:
	if value:
		passed += 1
	else:
		failed += 1
	print("PASS: " if value else "FAIL: ", label)


func props() -> Array:
	return editor.get("_terrain_map_data").get_place_presentation().get("props", [])


func undo_depth() -> int:
	return int(editor.call("get_undo_debug_snapshot").undo_depth)


func blocked_cells(map) -> int:
	var n := 0
	for tile in map.get_tiles():
		if String(tile.object_type_id) == "frontier_scene_solid":
			n += 1
	return n


func _run() -> void:
	root.size = Vector2i(1600, 900)
	var path: String = "user://building_scale_%d/map.json" % OS.get_process_id()
	var map = MAP.create_empty("Building scale", Vector2i(40, 30), Vector2.ZERO, 64, 32, 3, "hex_axial_v1")
	for tile in map.get_tiles():
		tile.edge_type = "none"
	map.set_terrain_visual_theme_id("frontier_illustrated_v1")
	map.save_to_file(path)
	editor = EDITOR.instantiate()
	editor.set("map_file_path", path)
	root.add_child(editor)
	await process_frame
	map = editor.get("_terrain_map_data")

	# Gebaeude mit Massstab 1,0 setzen
	editor.call("set_palette_type_for_authoring", ASSET)
	editor.call("set_object_placement_scale", 1.0)
	editor.set("_placement_object_rotation_degrees", 0.0)
	editor.call("_apply_brush_at_world_position", map.get_tile_at_grid(Vector2i(12, 12)).world_position)
	check(props().size() == 1, "Gebaeude gesetzt")
	if props().is_empty():
		_finish()
		return
	var id: String = props()[0].building_id
	var cells_small: int = Array(props()[0].reserved_grids).size()
	var blocked_small: int = blocked_cells(map)
	var center_before: Array = props()[0].center
	editor.call("_select_grid_with_selection_tool", Vector2i(12, 12), false)
	await process_frame
	var tile_sel = editor.call("_get_selected_tile")
	check(bool(editor.call("_tile_has_scalable_object", tile_sel)), "Gebaeude gilt als skalierbar")
	var spin: SpinBox = editor.call("_get_object_scale_spinbox")
	editor.call("_refresh_object_scale_controls", tile_sel)
	check(spin != null and spin.editable, "Massstab-Feld ist fuer das Gebaeude bedienbar")
	check(spin != null and is_equal_approx(spin.value, 1.0), "Massstab-Feld zeigt den Gebaeudemassstab 1,0")

	# Vergroessern
	var depth := undo_depth()
	check(bool(editor.call("set_selected_object_scale", 1.6)), "Massstab 1,6 wird angenommen")
	check(is_equal_approx(float(props()[0].scale), 1.6), "Prop speichert Massstab 1,6")
	check(String(props()[0].building_id) == id, "Gebaeude behaelt seine Kennung")
	check(props()[0].center == center_before, "Mitte bleibt beim Skalieren")
	var cells_big: int = Array(props()[0].reserved_grids).size()
	check(cells_big > cells_small, "reservierte Felder wachsen (%d -> %d)" % [cells_small, cells_big])
	check(blocked_cells(map) == cells_big, "gesperrte Kacheln folgen den reservierten Feldern (%d)" % blocked_cells(map))
	check(Array(props()[0].reserved_grids) == AUTHORING.footprint(map, props()[0]), "reservierte Felder = Huelle mal Massstab")
	check(undo_depth() == depth + 1, "Skalieren ist genau ein Undo-Schritt")
	check(not bool(editor.call("set_selected_object_scale", 1.6)), "gleicher Wert erzeugt keinen weiteren Schritt")
	check(undo_depth() == depth + 1, "kein Undo-Schritt fuer gleichen Wert")

	# Verkleinern gibt Felder frei
	check(bool(editor.call("set_selected_object_scale", 0.5)), "Massstab 0,5 wird angenommen")
	check(Array(props()[0].reserved_grids).size() < cells_small and blocked_cells(map) == Array(props()[0].reserved_grids).size(), "Verkleinern gibt Felder frei")

	# Undo
	editor.call("_undo_last_change")
	check(is_equal_approx(float(props()[0].scale), 1.6) and blocked_cells(map) == cells_big, "Undo stellt Massstab 1,6 und Felder wieder her")
	editor.call("_undo_last_change")
	check(is_equal_approx(float(props()[0].scale), 1.0) and blocked_cells(map) == blocked_small, "zweites Undo stellt Ausgang wieder her")

	# Ueberschneidung wird abgelehnt
	var other := AUTHORING.plan(map, "place", {"asset_id": ASSET, "grid": Vector2i(12 + 6, 12), "scale": 1.0, "rotation_degrees": 0.0})
	check(bool(other.get("ok", false)), "zweites Gebaeude daneben planbar")
	if bool(other.get("ok", false)):
		editor.call("request_building_operation", "place", {"asset_id": ASSET, "grid": Vector2i(12 + 6, 12), "scale": 1.0, "rotation_degrees": 0.0})
	check(props().size() == 2, "zwei Gebaeude stehen")
	editor.call("_select_grid_with_selection_tool", Vector2i(12, 12), false)
	await process_frame
	depth = undo_depth()
	check(not bool(editor.call("set_selected_object_scale", 2.5)), "Skalieren in das Nachbargebaeude wird abgelehnt")
	var first: Dictionary = props().filter(func(p: Dictionary) -> bool: return String(p.building_id) == id)[0]
	check(is_equal_approx(float(first.scale), 1.0) and undo_depth() == depth, "abgelehnt: Massstab und Undo unveraendert")
	check(String(editor.get("_building_feedback_text")).contains("ueberlappt"), "Rueckmeldung nennt die Ueberschneidung")

	# Speichern und Laden
	check(bool(editor.call("set_selected_object_scale", 1.25)), "Massstab 1,25 passt neben das Nachbargebaeude")
	var saved: String = "user://building_scale_%d/saved.json" % OS.get_process_id()
	editor.call("_on_save_as_file_selected", saved)
	editor.call("_load_map", saved)
	var reloaded: Array = props().filter(func(p: Dictionary) -> bool: return String(p.building_id) == id)
	check(reloaded.size() == 1 and is_equal_approx(float(reloaded[0].scale), 1.25), "Speichern und Laden erhaelt Massstab 1,25")

	# Grenzen
	editor.call("_select_grid_with_selection_tool", Vector2i(12, 12), false)
	await process_frame
	editor.call("set_selected_object_scale", 9.0)
	reloaded = props().filter(func(p: Dictionary) -> bool: return String(p.building_id) == id)
	check(float(reloaded[0].scale) <= 2.5, "Massstab bleibt in der Grenze 0,25 bis 2,5")
	await process_frame
	var snapshot: Dictionary = editor.get_node("Primary3DView").call("get_render_snapshot")
	check(int(snapshot.get("missing_map_asset_mapping_count", -1)) == 0, "Ansicht hat keine fehlenden Modelle")
	_finish()


func _finish() -> void:
	if editor != null:
		editor.queue_free()
	await process_frame
	print("EDITOR_BUILDING_SCALE passed=%d failed=%d" % [passed, failed])
	quit(1 if failed else 0)

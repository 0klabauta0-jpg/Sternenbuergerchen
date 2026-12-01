extends SceneTree
## Editor S3 (EDITOR_POLISA_BAUSTEINE_2026_12_01): Objekte und Gebaeude in 15-Grad-Schritten drehen,
## Umschalt dreht 90 Grad, Strg dreht zurueck. Echte Editor-Szene.
const EDITOR = preload("res://scenes/editor/map_editor.tscn")
const MAP = preload("res://scripts/terrain/terrain_map_data.gd")
const AUTHORING = preload("res://scripts/editor/building_layout_authoring.gd")
const BUILDING := "frontier_hall_exterior"
const OBJECT := "station_container_wide"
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


func _run() -> void:
	root.size = Vector2i(1600, 900)
	var path: String = "user://rotation_fine_%d/map.json" % OS.get_process_id()
	var map = MAP.create_empty("Rotation fine", Vector2i(40, 30), Vector2.ZERO, 64, 32, 3, "hex_axial_v1")
	for tile in map.get_tiles():
		tile.edge_type = "none"
	map.set_terrain_visual_theme_id("frontier_illustrated_v1")
	map.save_to_file(path)
	editor = EDITOR.instantiate()
	editor.set("map_file_path", path)
	root.add_child(editor)
	await process_frame
	map = editor.get("_terrain_map_data")

	# Einfeld-Objekt setzen
	var obj_grid := Vector2i(5, 5)
	editor.call("set_palette_type_for_authoring", OBJECT)
	editor.call("set_object_placement_scale", 1.0)
	editor.set("_placement_object_rotation_degrees", 0.0)
	editor.call("_apply_brush_at_world_position", map.get_tile_at_grid(obj_grid).world_position)
	var obj_tile = map.get_tile_at_grid(obj_grid)
	check(not String(obj_tile.object_type_id).is_empty() or String(obj_tile.type_id) == OBJECT, "Objekt gesetzt")
	var world: Vector2 = obj_tile.world_position
	obj_tile.object_rotation_degrees = 0.0
	check(bool(editor.call("_rotate_at_world_position", world, false, false)), "Drehwerkzeug-Klick dreht das Objekt")
	check(is_equal_approx(float(obj_tile.object_rotation_degrees), 15.0), "Klick dreht um 15 Grad (%.1f)" % float(obj_tile.object_rotation_degrees))
	editor.call("_rotate_at_world_position", world, false, true)
	check(is_equal_approx(float(obj_tile.object_rotation_degrees), 105.0), "Umschalt-Klick dreht um 90 Grad (%.1f)" % float(obj_tile.object_rotation_degrees))
	editor.call("_rotate_at_world_position", world, true, false)
	check(is_equal_approx(float(obj_tile.object_rotation_degrees), 90.0), "Strg-Klick dreht 15 Grad zurueck (%.1f)" % float(obj_tile.object_rotation_degrees))
	editor.call("_rotate_at_world_position", world, true, true)
	check(is_equal_approx(float(obj_tile.object_rotation_degrees), 0.0), "Strg+Umschalt dreht 90 Grad zurueck (%.1f)" % float(obj_tile.object_rotation_degrees))
	editor.call("_rotate_at_world_position", world, true, false)
	check(is_equal_approx(float(obj_tile.object_rotation_degrees), 345.0), "zurueck ueber 0 ergibt 345 Grad")

	# Feine Knoepfe im Eigenschaftsbereich
	editor.call("_select_grid_with_selection_tool", obj_grid, false)
	await process_frame
	var fine_right: Button = editor.call("_get_object_rotate_fine_button", true)
	var fine_left: Button = editor.call("_get_object_rotate_fine_button", false)
	check(fine_right != null and fine_left != null, "Knoepfe -15/+15 vorhanden")
	if fine_right != null:
		editor.call("_refresh_object_rotation_controls", obj_tile)
		check(not fine_right.disabled, "+15 bedienbar bei gewaehltem Objekt")
		fine_right.emit_signal("pressed")
		check(is_equal_approx(float(obj_tile.object_rotation_degrees), 0.0), "+15-Knopf dreht 345 -> 0")
		fine_left.emit_signal("pressed")
		check(is_equal_approx(float(obj_tile.object_rotation_degrees), 345.0), "-15-Knopf dreht 0 -> 345")
		var empty_tile = map.get_tile_at_grid(Vector2i(30, 25))
		editor.call("_refresh_object_rotation_controls", empty_tile)
		check(fine_right.disabled, "+15 gesperrt ohne drehbares Objekt")

	# Gebaeude
	editor.call("set_palette_type_for_authoring", BUILDING)
	editor.call("_apply_brush_at_world_position", map.get_tile_at_grid(Vector2i(15, 12)).world_position)
	check(props().size() == 1, "Gebaeude gesetzt")
	if props().is_empty():
		_finish()
		return
	editor.call("_select_grid_with_selection_tool", Vector2i(15, 12), false)
	await process_frame
	var depth := undo_depth()
	var fine_building := editor.get_node_or_null("UI/ObjectPanel/Scroll/VBox/BuildingActions/Buttons/right_fine") as Button
	check(fine_building != null and not fine_building.disabled, "Gebaeude-Knopf +15° vorhanden und bedienbar")
	if fine_building != null:
		fine_building.emit_signal("pressed")
	check(is_equal_approx(float(props()[0].rotation_degrees), 15.0), "Gebaeude steht auf 15 Grad")
	check(Array(props()[0].reserved_grids) == AUTHORING.footprint(map, props()[0]), "reservierte Felder = gedrehte Huelle")
	check(undo_depth() == depth + 1, "Drehen ist ein Undo-Schritt")
	var cell: Array = Array(props()[0].reserved_grids)[0]
	check(is_equal_approx(float(editor.call("_get_tile_object_rotation_degrees", map.get_tile_at_grid(Vector2i(cell[0], cell[1])))), 15.0), "Eigenschaften zeigen 15 Grad")
	editor.call("_rotate_at_world_position", map.get_tile_at_grid(Vector2i(cell[0], cell[1])).world_position, false, true)
	check(is_equal_approx(float(props()[0].rotation_degrees), 105.0), "Umschalt-Klick auf Gebaeude dreht 90 Grad")
	editor.call("_undo_last_change")
	check(is_equal_approx(float(props()[0].rotation_degrees), 15.0), "Undo stellt 15 Grad wieder her")

	# Platzierungsdrehung rastet auf 15 Grad
	check(is_equal_approx(float(editor.call("_normalize_object_rotation_degrees", 37.0)), 30.0), "Platzierungsdrehung rastet auf 15-Grad-Raster (37 -> 30)")
	check(is_equal_approx(float(editor.call("_normalize_object_rotation_degrees", 270.0)), 270.0), "alte 90-Grad-Werte bleiben gueltig")

	# Speichern und Laden
	var saved: String = "user://rotation_fine_%d/saved.json" % OS.get_process_id()
	editor.call("_on_save_as_file_selected", saved)
	editor.call("_load_map", saved)
	map = editor.get("_terrain_map_data")
	check(is_equal_approx(float(map.get_tile_at_grid(obj_grid).object_rotation_degrees), 345.0), "Speichern und Laden erhaelt Objektwinkel 345")
	check(props().size() == 1 and is_equal_approx(float(props()[0].rotation_degrees), 15.0), "Speichern und Laden erhaelt Gebaeudewinkel 15")
	await process_frame
	var snapshot: Dictionary = editor.get_node("Primary3DView").call("get_render_snapshot")
	check(int(snapshot.get("missing_map_asset_mapping_count", -1)) == 0, "Ansicht hat keine fehlenden Modelle")
	_finish()


func _finish() -> void:
	if editor != null:
		editor.queue_free()
	await process_frame
	print("EDITOR_ROTATION_FINE passed=%d failed=%d" % [passed, failed])
	quit(1 if failed else 0)

extends SceneTree
## Editor S4 (EDITOR_POLISA_BAUSTEINE_2026_12_01): gesetztes Einfeld-Objekt auf ein anderes Feld verschieben.
## Echte Editor-Szene; Weg ueber Knopf/Kontextmenue-Start und Zielklick (_unhandled_input).
const EDITOR = preload("res://scenes/editor/map_editor.tscn")
const MAP = preload("res://scripts/terrain/terrain_map_data.gd")
const PROPS = preload("res://scripts/editor/editor_object_properties.gd")
const OBJECT := "station_container_wide"
const CRATE := "e2_kiste"
const BUILDING := "frontier_hall_exterior"
var passed := 0
var failed := 0
var editor: Node
var map


func _init() -> void:
	call_deferred("_run")


func check(value: bool, label: String) -> void:
	if value:
		passed += 1
	else:
		failed += 1
	print("PASS: " if value else "FAIL: ", label)


func undo_depth() -> int:
	return int(editor.call("get_undo_debug_snapshot").undo_depth)


func obj(grid: Vector2i) -> String:
	return String(map.get_tile_at_grid(grid).object_type_id)


func place(type_id: String, grid: Vector2i) -> void:
	editor.call("set_palette_type_for_authoring", type_id)
	editor.set("_last_painted_grid", Vector2i(-1, -1))
	editor.call("_apply_brush_at_world_position", map.get_tile_at_grid(grid).world_position)
	editor.call("commit_undo_transaction")


func click(grid: Vector2i) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	event.position = editor.get_node("Primary3DView").call("world_to_screen_position", map.get_tile_at_grid(grid).world_position)
	editor.call("_unhandled_input", event)


func history_key(keycode: Key) -> void:
	var event := InputEventKey.new()
	event.pressed = true
	event.ctrl_pressed = true
	event.keycode = keycode
	event.physical_keycode = keycode
	editor.call("_unhandled_input", event)


func _run() -> void:
	root.size = Vector2i(1600, 900)
	var path: String = "user://object_move_%d/map.json" % OS.get_process_id()
	map = MAP.create_empty("Object move", Vector2i(40, 30), Vector2.ZERO, 64, 32, 3, "hex_axial_v1")
	for tile in map.get_tiles():
		tile.edge_type = "none"
	map.set_terrain_visual_theme_id("frontier_illustrated_v1")
	map.save_to_file(path)
	editor = EDITOR.instantiate()
	editor.set("map_file_path", path)
	root.add_child(editor)
	await process_frame
	map = editor.get("_terrain_map_data")
	editor.call("set_object_placement_scale", 1.0)
	editor.set("_placement_object_rotation_degrees", 0.0)

	var a := Vector2i(6, 6)
	var b := Vector2i(9, 7)
	place(OBJECT, a)
	check(obj(a) == OBJECT, "Objekt gesetzt")
	var src = map.get_tile_at_grid(a)
	src.object_rotation_degrees = 30.0
	src.object_scale = 1.5
	var walk_free: bool = map.get_tile_at_grid(b).walkable
	var src_walk_before: bool = src.walkable

	# Start ueber den sichtbaren Knopf
	editor.call("_select_grid_with_selection_tool", a, false)
	await process_frame
	editor.call("_refresh_object_rotation_controls", src)
	var move_row := editor.get_node_or_null("UI/ObjectPanel/Scroll/VBox/ObjectMoveRow") as Control
	check(move_row != null and move_row.visible, "Knopf Verschieben sichtbar bei gewaehltem Objekt")
	var depth := undo_depth()
	if move_row != null:
		move_row.get_node("ObjectMoveButton").emit_signal("pressed")
	check(String(editor.get("_building_move_id")).begins_with("obj:"), "Knopf startet Objekt-Verschieben")
	click(b)
	check(String(editor.get("_building_move_id")).is_empty(), "Zielklick beendet den Modus")
	var dst = map.get_tile_at_grid(b)
	check(obj(b) == OBJECT and obj(a).is_empty(), "Objekt steht auf dem Zielfeld, Quellfeld leer")
	check(is_equal_approx(float(dst.object_rotation_degrees), 30.0) and is_equal_approx(float(dst.object_scale), 1.5), "Drehung 30 und Massstab 1,5 wandern mit")
	check(map.get_tile_at_grid(a).walkable == walk_free, "Quellfeld hat wieder Bodenwerte (begehbar wie freier Boden)")
	check(dst.walkable == src_walk_before, "Zielfeld hat die Objektwerte (begehbar wie vorher das Quellfeld)")
	check(undo_depth() == depth + 1, "Verschieben ist ein Undo-Schritt")
	check(Vector2i(editor.get("_selected_grid_position")) == b, "Auswahl folgt dem Objekt")

	editor.call("_undo_last_change")
	check(obj(a) == OBJECT and obj(b).is_empty(), "Undo stellt Quelle und Ziel wieder her")
	check(is_equal_approx(float(map.get_tile_at_grid(a).object_rotation_degrees), 30.0), "Undo erhaelt Drehung")

	# Ablehnungen
	var c := Vector2i(12, 6)
	place(OBJECT, c)
	editor.call("_select_grid_with_selection_tool", a, false)
	await process_frame
	depth = undo_depth()
	check(not bool(editor.call("move_selected_object_to_grid", c)), "belegtes Zielfeld wird abgelehnt")
	check(String(editor.get("_building_feedback_text")).contains("belegt"), "Rueckmeldung nennt den Grund")
	check(not bool(editor.call("move_selected_object_to_grid", a)), "gleiches Feld wird abgelehnt")
	check(not bool(editor.call("move_selected_object_to_grid", Vector2i(500, 500))), "Feld ausserhalb der Karte wird abgelehnt")
	editor.call("request_building_operation", "place", {"asset_id": BUILDING, "grid": Vector2i(20, 15), "scale": 1.0, "rotation_degrees": 0.0})
	editor.call("_select_grid_with_selection_tool", a, false)
	await process_frame
	check(not bool(editor.call("move_selected_object_to_grid", Vector2i(20, 15))), "Gebaeudefeld wird abgelehnt")
	check(obj(a) == OBJECT, "nach Ablehnungen steht das Objekt unveraendert")

	# Escape bricht ab
	editor.call("_select_grid_with_selection_tool", a, false)
	editor.call("_begin_building_move")
	check(String(editor.get("_building_move_id")).begins_with("obj:"), "Kontextmenue-Weg (_begin_building_move) startet Objekt-Verschieben")
	var escape := InputEventKey.new()
	escape.pressed = true
	escape.physical_keycode = KEY_ESCAPE
	editor.call("_unhandled_input", escape)
	check(String(editor.get("_building_move_id")).is_empty() and obj(a) == OBJECT, "Escape bricht ohne Aenderung ab")

	# Strg+Z / Strg+Y waehrend des Verschiebens beenden den Modus (Befund ED8, Code-Review 04.12.2026)
	var d := Vector2i(15, 10)
	place(OBJECT, d)
	editor.call("_select_grid_with_selection_tool", d, false)
	editor.call("_begin_building_move")
	check(String(editor.get("_building_move_id")).begins_with("obj:"), "ED8: Objekt-Verschieben gestartet")
	history_key(KEY_Z)
	check(obj(d).is_empty(), "ED8: Strg+Z nimmt das Platzieren zurueck")
	check(String(editor.get("_building_move_id")).is_empty(), "ED8: Strg+Z beendet das Objekt-Verschieben")
	click(Vector2i(17, 12))
	check(not String(editor.get("_building_feedback_text")).contains("kein verschiebbares"), "ED8: Klick danach meldet nicht 'kein verschiebbares Objekt' (%s)" % String(editor.get("_building_feedback_text")))
	editor.call("_select_grid_with_selection_tool", a, false)
	editor.call("_begin_building_move")
	check(String(editor.get("_building_move_id")).begins_with("obj:"), "ED8: Objekt-Verschieben erneut gestartet")
	history_key(KEY_Y)
	check(obj(d) == OBJECT and String(editor.get("_building_move_id")).is_empty(), "ED8: Strg+Y stellt das Objekt wieder her und beendet den Modus")

	# Eigene Kachelwerte wandern mit (Befund ED7, Code-Review 04.12.2026): im Kachelbereich geaenderte Deckung und
	# Sichtsperre gehoeren zum Objekt; nicht geaenderte Felder bleiben Katalogwerte.
	var m := Vector2i(20, 6)
	var m2 := Vector2i(23, 7)
	place(OBJECT, m)
	var own = map.get_tile_at_grid(m)
	var catalog_cover := int(own.cover_value)
	var catalog_los := bool(own.blocks_los)
	var catalog_walk := bool(own.walkable)
	var wanted_cover := 80 if catalog_cover != 80 else 55
	editor.call("_select_grid_with_selection_tool", m, false)
	await process_frame
	await process_frame
	var cover_box := editor.call("_get_cover_spinbox") as SpinBox
	var los_box := editor.call("_get_blocks_los_checkbox") as CheckBox
	cover_box.value = wanted_cover
	los_box.button_pressed = not catalog_los
	check(int(own.cover_value) == wanted_cover and bool(own.blocks_los) == not catalog_los and bool(own.walkable) == catalog_walk, "ED7: Deckung %d und Sichtsperre %s im Kachelbereich gesetzt (Katalog %d/%s)" % [wanted_cover, str(not catalog_los), catalog_cover, str(catalog_los)])
	editor.call("_select_grid_with_selection_tool", m, false)
	await process_frame
	depth = undo_depth()
	check(bool(editor.call("move_selected_object_to_grid", m2)), "ED7: Objekt mit eigenen Kachelwerten verschoben")
	var moved_tile = map.get_tile_at_grid(m2)
	check(int(moved_tile.cover_value) == wanted_cover, "ED7: Deckung wandert mit (%d)" % int(moved_tile.cover_value))
	check(bool(moved_tile.blocks_los) == not catalog_los, "ED7: Sichtsperre wandert mit (%s)" % str(moved_tile.blocks_los))
	check(bool(moved_tile.walkable) == catalog_walk, "ED7: unveraenderte Begehbarkeit bleibt Katalogwert (%s)" % str(moved_tile.walkable))
	check(int(map.get_tile_at_grid(m).cover_value) != wanted_cover or catalog_cover == wanted_cover, "ED7: Quellfeld hat wieder Bodenwerte (Deckung %d)" % int(map.get_tile_at_grid(m).cover_value))
	check(undo_depth() == depth + 1, "ED7: Verschieben bleibt ein Undo-Schritt")
	editor.call("_undo_last_change")
	var back = map.get_tile_at_grid(m)
	check(obj(m) == OBJECT and obj(m2).is_empty() and int(back.cover_value) == wanted_cover and bool(back.blocks_los) == not catalog_los, "ED7: Strg+Z stellt Objekt und eigene Werte am Quellfeld her")
	editor.call("_redo_last_change")
	moved_tile = map.get_tile_at_grid(m2)
	check(obj(m2) == OBJECT and int(moved_tile.cover_value) == wanted_cover and bool(moved_tile.blocks_los) == not catalog_los, "ED7: Strg+Y stellt das verschobene Objekt mit eigenen Werten her")

	# Missionsobjekt behaelt seine Eigenschaften
	var k := Vector2i(4, 14)
	var k2 := Vector2i(7, 15)
	place(CRATE, k)
	check(obj(k) == CRATE, "Kiste gesetzt")
	var crate = map.get_tile_at_grid(k)
	check(PROPS.write_value(crate, "art", "munition") and PROPS.write_value(crate, "inhalt", "ammo_rocket") and PROPS.write_value(crate, "menge", 7), "Kiste: Munition, Raketen, Menge 7 geschrieben")
	var crate_values: Dictionary = PROPS.read_values(crate)
	editor.call("_select_grid_with_selection_tool", k, false)
	await process_frame
	check(bool(editor.call("move_selected_object_to_grid", k2)), "Kiste verschoben")
	check(PROPS.read_values(map.get_tile_at_grid(k2)) == crate_values, "Kiste behaelt Art, Inhalt und Menge am neuen Ort (%s)" % str(PROPS.read_values(map.get_tile_at_grid(k2))))

	# Speichern und Laden
	var saved: String = "user://object_move_%d/saved.json" % OS.get_process_id()
	editor.call("_on_save_as_file_selected", saved)
	editor.call("_load_map", saved)
	map = editor.get("_terrain_map_data")
	check(obj(k2) == CRATE and obj(k).is_empty(), "Speichern und Laden erhaelt den neuen Ort")
	await process_frame
	var snapshot: Dictionary = editor.get_node("Primary3DView").call("get_render_snapshot")
	check(int(snapshot.get("missing_map_asset_mapping_count", -1)) == 0, "Ansicht hat keine fehlenden Modelle")
	editor.queue_free()
	await process_frame
	print("EDITOR_OBJECT_MOVE passed=%d failed=%d" % [passed, failed])
	quit(1 if failed else 0)

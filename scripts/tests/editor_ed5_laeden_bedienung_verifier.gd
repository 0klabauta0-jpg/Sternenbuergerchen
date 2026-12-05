extends SceneTree
## ED5 Einbauten, Nacharbeit Bedienung (05.12.2026), echte Editor-Szene auf einer Hexkarte:
## 1. Tuerfelder eines Ladens bleiben frei begehbar: Pinsel mit Objekt oder unbegehbarem Boden, Kachelwert "nicht begehbar",
##    Objekt-Verschieben und Hoehe auf Tuerfeldern abgelehnt; Boden (Untergrund) bleibt frei.
## 2. Zugangswarnung nach Gebaeudeaktionen prueft alle Laeden der Karte, nennt den Laden und spricht von der Stellung;
##    Pinsel, der den Innenraum von der Tuer abschneidet, wird gemeldet.
## 3. Bei gewaehltem Gebaeude aendern Eigenschaftsfelder und Gelaendeauswahl keine Kachelwerte (auch nicht am Anker).
## 4. Texte der Gebaeudeliste nennen nicht mehr "Anker".
const EDITOR = preload("res://scenes/editor/map_editor.tscn")
const MAP = preload("res://scripts/terrain/terrain_map_data.gd")
const AUTHORING = preload("res://scripts/editor/building_layout_authoring.gd")
const INNENRAUM: GDScript = preload("res://scripts/terrain/gebaeude_innenraum.gd")
const BLOCKING: GDScript = preload("res://scripts/terrain/outpost_structure_blocking.gd")
const HEX = preload("res://scripts/terrain/hex_grid.gd")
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


func map_data():
	return editor.get("_terrain_map_data")


func prop_of(id: String) -> Dictionary:
	for p in Array(map_data().get_place_presentation().get("props", [])):
		if String(p.building_id) == id:
			return p
	return {}


func obj(grid: Vector2i) -> String:
	var tile = map_data().get_tile_at_grid(grid)
	return String(tile.object_type_id) if tile != null and tile.object_type_id is String else ""


func feedback() -> String:
	return String(editor.get("_building_feedback_text"))


func brush(type_id: String, grid: Vector2i) -> void:
	editor.call("set_palette_type_for_authoring", type_id)
	editor.set("_last_painted_grid", Vector2i(-1, -1))
	editor.call("_apply_brush_at_world_position", map_data().get_tile_at_grid(grid).world_position)
	editor.call("commit_undo_transaction")


func select(grid: Vector2i) -> void:
	editor.call("_select_grid_with_selection_tool", grid, false)
	await process_frame


func runtime_cells(id: String) -> Dictionary:
	return INNENRAUM.wall_mode_cells_for_prop(prop_of(id), BLOCKING.cell_size())


func place(asset_id: String, grid: Vector2i, rot: float = 0.0, scale_value: float = 1.0) -> String:
	editor.set("_building_feedback_text", "")
	var r: Dictionary = editor.call("request_building_operation", "place", {"asset_id": asset_id, "grid": grid, "scale": scale_value, "rotation_degrees": rot})
	return String(r.get("building_id", "")) if bool(r.get("ok", false)) else ""


func _check_doors() -> void:
	var sid := place("polisa_laden_versorgung", Vector2i(30, 30))
	check(not sid.is_empty(), "1: Laden Versorgung gesetzt")
	var doors: Array = Array(runtime_cells(sid).door)
	check(doors.size() == 11, "1: Laden hat 11 Tuerfelder")
	# Messfall des Koordinators: Kisten auf alle Tuerfelder
	var crates := 0
	for grid in doors:
		editor.set("_building_feedback_text", "")
		brush("e2_kiste", grid)
		if obj(grid) == "e2_kiste":
			crates += 1
	check(crates == 0 and feedback().contains("Türfeld"), "1: Kiste auf Tuerfeldern abgelehnt (%d von %d gesetzt; %s)" % [crates, doors.size(), feedback()])
	var door: Vector2i = doors[0]
	check(String(AUTHORING.id_at_grid(map_data(), door)).is_empty(), "1: Tuerfeld gehoert weiter keinem Gebaeude (wie im Einsatz frei)")
	editor.set("_building_feedback_text", "")
	brush("wall_straight_se", door)
	check(bool(map_data().get_tile_at_grid(door).walkable) and feedback().contains("Türfeld"), "1: unbegehbarer Boden (Mauerstueck) auf Tuerfeld abgelehnt (%s)" % feedback())
	brush("ground_flat", door)
	check(String(map_data().get_tile_at_grid(door).type_id) == "ground_flat" and bool(map_data().get_tile_at_grid(door).walkable), "1: begehbarer Untergrund auf Tuerfeld frei")
	editor.set("_building_feedback_text", "")
	check(not bool(editor.call("_apply_tile_patch", map_data().get_tile_at_grid(door), {"walkable": false})) and bool(map_data().get_tile_at_grid(door).walkable), "1: Kachelwert 'nicht begehbar' auf Tuerfeld abgelehnt (%s)" % feedback())
	check(bool(editor.call("_apply_tile_patch", map_data().get_tile_at_grid(door), {"cover_value": 10})), "1: uebrige Kachelwerte auf Tuerfeld frei")
	# Tuerfeld ausserhalb der Huelle (Tuerzone reicht vor die Wand): Hoehe gesperrt
	var outer := Vector2i(-1, -1)
	for grid in doors:
		if AUTHORING.walkable_footprint_id(map_data(), grid).is_empty():
			outer = grid
	var outer_tile = map_data().get_tile_at_grid(outer) if outer != Vector2i(-1, -1) else null
	check(outer_tile != null and not bool(editor.call("_apply_tile_patch", outer_tile, {"height_level": int(outer_tile.height_level) + 1})), "1: Hoehe auf Tuerfeld vor der Wand %s abgelehnt" % str(outer))
	# Kiste von draussen auf ein Tuerfeld verschieben
	var lone := Vector2i(60, 50)
	brush("e2_kiste", lone)
	await select(lone)
	editor.set("_building_feedback_text", "")
	check(not bool(editor.call("move_selected_object_to_grid", door)) and obj(lone) == "e2_kiste" and obj(door).is_empty() and feedback().contains("Türfeld"), "1: Verschieben auf ein Tuerfeld abgelehnt (%s)" % feedback())
	# Innenraum von der Tuer abschneiden: Kistenring hinter der Tuer wird gemeldet
	var c: Dictionary = runtime_cells(sid)
	var door_set: Dictionary = {}
	for grid in Array(c.door):
		door_set[grid] = true
	var ring: Array = []
	for grid in Array(c.inner):
		for dir in HEX.DIRECTIONS:
			if door_set.has(Vector2i(grid) + dir):
				ring.append(grid)
				break
	check(ring.size() > 0, "2: Innenfelder hinter der Tuer (%d)" % ring.size())
	var depth_before := int(Dictionary(editor.call("get_undo_debug_snapshot")).undo_depth)
	for grid in ring:
		editor.set("_building_feedback_text", "")
		brush("e2_kiste", grid)
	check(AUTHORING.closed_shops(map_data()).has(sid) and feedback().contains("in dieser Stellung von außen nicht begehbar") and feedback().contains(sid), "2: Kistenring hinter der Tuer meldet geschlossenen Laden (%s)" % feedback())
	while int(Dictionary(editor.call("get_undo_debug_snapshot")).undo_depth) > depth_before:
		editor.call("_undo_last_change")
	check(not AUTHORING.closed_shops(map_data()).has(sid), "2: nach Strg+Z ist der Laden wieder offen")


func _check_neighbour_warning() -> void:
	var a := place("polisa_laden_versorgung", Vector2i(20, 50))
	check(not a.is_empty() and not feedback().contains("nicht begehbar"), "2: Versorgung frei gesetzt, keine Warnung (%s)" % feedback())
	var b := place("polisa_laden_fracht", Vector2i(37, 50))
	var text := feedback()
	check(not b.is_empty() and text.contains(a) and text.contains("in dieser Stellung von außen nicht begehbar"), "2: Fracht vor der Versorgungstuer meldet die Versorgung (%s)" % text)
	check(not text.contains("bei diesem Maßstab"), "2: Text spricht nicht mehr nur vom Massstab")
	var moved: Dictionary = editor.call("request_building_operation", "move", {"building_id": b, "grid": Vector2i(60, 20)})
	check(bool(moved.get("ok", false)) and not feedback().contains("nicht begehbar"), "2: Fracht weggeschoben, keine Warnung mehr (%s)" % feedback())


func _check_selected_building_properties() -> void:
	var sid := place("polisa_laden_technik", Vector2i(70, 20))
	editor.call("select_building_by_id", sid)
	await process_frame
	var anchor: Vector2i = editor.get("_selected_grid_position")
	var tile = map_data().get_tile_at_grid(anchor)
	check(String(editor.call("_building_id_at_selected")) == sid and String(AUTHORING.id_at_grid(map_data(), anchor)).is_empty(), "3: Laden gewaehlt, gewaehltes Feld ist der freie Anker %s" % str(anchor))
	var cover_before := int(tile.cover_value)
	var walk_before := bool(tile.walkable)
	var spin = editor.call("_get_cover_spinbox")
	spin.value = 77
	var checkbox = editor.call("_get_walkable_checkbox")
	checkbox.button_pressed = not walk_before
	editor.set("_building_feedback_text", "")
	editor.call("_apply_property_controls_to_selected_tile")
	check(int(tile.cover_value) == cover_before and bool(tile.walkable) == walk_before, "3: Eigenschaftsfelder aendern bei gewaehltem Laden den Anker nicht (Deckung %d, begehbar %s)" % [int(tile.cover_value), bool(tile.walkable)])
	check(feedback().contains("Gebäude gewählt"), "3: Meldung statt stiller Aenderung (%s)" % feedback())
	var selection: Array = editor.call("_explicit_terrain_selection")
	check(selection.is_empty(), "3: Gelaendeauswahl bei gewaehltem Gebaeude ist leer (%d)" % selection.size())
	# Gegenprobe: einzelnes Feld gewaehlt -> Eigenschaften wirken
	var free_grid := Vector2i(80, 60)
	await select(free_grid)
	spin = editor.call("_get_cover_spinbox")
	spin.value = 33
	editor.call("_apply_property_controls_to_selected_tile")
	check(int(map_data().get_tile_at_grid(free_grid).cover_value) == 33, "3: einzelnes Feld: Eigenschaften wirken weiter")


## Letzte Runde (05.12.2026): Netzwerkwerkzeug meldet, Mauer mit Tor lehnt Tuerfelder ab, Flaechenauswahl bleibt Feldauswahl,
## Kartenladen nennt geschlossene Laeden.
func status_note() -> String:
	return String(editor.get("_status_note"))


func _check_network_paths() -> void:
	var sid := place("polisa_laden_versorgung", Vector2i(30, 30))
	var anchor := Vector2i(30, 30)
	# Mauer mit Tor quer durch die Tuer (Reihe der Ladenmitte, Innenfeld x=6 bis Tuerfeld x=9)
	var gate_path: Array[Vector2i] = [anchor + Vector2i(6, 0), anchor + Vector2i(7, 0), anchor + Vector2i(8, 0), anchor + Vector2i(9, 0)]
	editor.set("_building_feedback_text", "")
	var gate_ok: bool = editor.call("_apply_network_path", "wall_gate", gate_path)
	var door_clean := true
	for grid in gate_path.slice(1):
		door_clean = door_clean and obj(grid).is_empty() and bool(map_data().get_tile_at_grid(grid).walkable)
	check(not gate_ok and door_clean and feedback().contains("Türfeld"), "N2: Mauer mit Tor ueber Tuerfelder abgelehnt, Tuer frei (%s)" % feedback())
	# Mauer ueber die Innenfelder direkt hinter der Tuer
	var c: Dictionary = runtime_cells(sid)
	var door_set: Dictionary = {}
	for grid in Array(c.door):
		door_set[grid] = true
	var ring: Array[Vector2i] = []
	for grid in Array(c.inner):
		for dir in HEX.DIRECTIONS:
			if door_set.has(Vector2i(grid) + dir):
				ring.append(grid)
				break
	ring.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y < b.y or (a.y == b.y and a.x < b.x))
	editor.set("_building_feedback_text", "")
	var wall_ok: bool = editor.call("_apply_network_path", "wall", ring)
	check(wall_ok and AUTHORING.closed_shops(map_data()).has(sid), "N1: Mauer hinter der Tuer gesetzt, Laden ist zu (%d Felder)" % ring.size())
	check(feedback().contains("in dieser Stellung von außen nicht begehbar") and status_note().contains("nicht begehbar"), "N1: Netzwerkwerkzeug meldet den geschlossenen Laden (Leiste: %s | Status: %s)" % [feedback(), status_note()])


func _check_area_selection() -> void:
	var sid := place("polisa_laden_versorgung", Vector2i(30, 30))
	var wall := Vector2i(30, 30) + Vector2i(4, -9)
	check(String(AUTHORING.id_at_grid(map_data(), wall)) == sid, "F3: Wandfeld %s gehoert dem Laden" % str(wall))
	editor.call("_select_grid_area", wall - Vector2i(3, 3), wall, false)
	await process_frame
	var selection: Array = editor.call("_explicit_terrain_selection")
	check(Vector2i(editor.get("_selected_grid_position")) == wall and String(editor.call("_building_id_at_selected")).is_empty(), "F3: Flaechenauswahl endet auf der Wand und gilt nicht als Gebaeudeauswahl")
	check(selection.size() == 16, "F3: Gelaendeauswahl behaelt alle 16 Felder (%d)" % selection.size())
	var wall_tile = map_data().get_tile_at_grid(wall)
	var cover_before := int(wall_tile.cover_value)
	editor.set("_building_feedback_text", "")
	check(not bool(editor.call("_apply_tile_patch", wall_tile, {"cover_value": 66})) and int(wall_tile.cover_value) == cover_before and not feedback().contains("Gebäude gewählt"), "F3: Wandfeld in der Flaeche lehnt der Kachelweg je Feld ab (%s)" % feedback())
	await select(wall)
	check(String(editor.call("_building_id_at_selected")) == sid, "F3: Klick auf die Wand waehlt weiter den Laden")


func _check_load_notice(path_dir: String) -> void:
	var map = MAP.create_empty("ED5 Laden zu", Vector2i(60, 50), Vector2.ZERO, 64, 32, 3, "hex_axial_v1")
	for tile in map.get_tiles():
		tile.edge_type = "none"
	var plan: Dictionary = AUTHORING.plan(map, "place", {"asset_id": "polisa_laden_versorgung", "grid": Vector2i(20, 20), "scale": 1.0, "rotation_degrees": 0.0})
	AUTHORING.apply(map, plan)
	var catalog = load("res://scripts/terrain/terrain_tile_catalog.gd").call("load_from_file")
	var prop: Dictionary = Array(map.get_place_presentation().props)[0]
	for grid in Array(INNENRAUM.wall_mode_cells_for_prop(prop, BLOCKING.cell_size()).door):
		catalog.apply_type_to_tile(map.get_tile_at_grid(grid), "e2_kiste")
	var closed_path := path_dir + "/zu.json"
	map.save_to_file(closed_path)
	editor.call("_load_map", closed_path)
	await process_frame
	check(status_note().contains("nicht begehbar") and status_note().contains(String(plan.building_id)), "L4: Laden der Karte mit Kisten auf allen Tuerfeldern wird beim Oeffnen genannt (%s)" % status_note())


func _check_texts() -> void:
	var picker := editor.get_node_or_null("UI/ObjectPanel/Scroll/VBox/BuildingList/Picker") as OptionButton
	check(picker != null and not picker.tooltip_text.contains("Anker") and not picker.tooltip_text.is_empty(), "4: Tooltip der Gebaeudeliste ohne 'Anker' (%s)" % (picker.tooltip_text if picker != null else "-"))


func _run() -> void:
	root.size = Vector2i(1600, 900)
	var path: String = "user://ed5_bedienung_%d/map.json" % OS.get_process_id()
	var map = MAP.create_empty("ED5 Bedienung", Vector2i(90, 70), Vector2.ZERO, 64, 32, 3, "hex_axial_v1")
	for tile in map.get_tiles():
		tile.edge_type = "none"
	map.save_to_file(path)
	editor = EDITOR.instantiate()
	editor.set("map_file_path", path)
	root.add_child(editor)
	await process_frame
	await _check_doors()
	await _check_neighbour_warning()
	await _check_selected_building_properties()
	_check_texts()
	editor.call("_load_map", path)
	await process_frame
	await _check_network_paths()
	editor.call("_load_map", path)
	await process_frame
	await _check_area_selection()
	await _check_load_notice(path.get_base_dir())
	editor.queue_free()
	await process_frame
	print("EDITOR_ED5_BEDIENUNG passed=%d failed=%d" % [passed, failed])
	quit(1 if failed else 0)

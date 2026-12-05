extends SceneTree
## Editor S5 (EDITOR_POLISA_BAUSTEINE_2026_12_01): Polisa-Bausteine in der Palette.
## Fuenf Laeden (aus dem Stationsmodell geschnitten, begehbar) und Verwaltung/Krankenstation (Tripo, sperren wie Gebaeude).
const EDITOR = preload("res://scenes/editor/map_editor.tscn")
const MAP = preload("res://scripts/terrain/terrain_map_data.gd")
const AUTHORING = preload("res://scripts/editor/building_layout_authoring.gd")
const HEX = preload("res://scripts/terrain/hex_grid.gd")
const CATALOG: GDScript = preload("res://scripts/terrain/terrain_tile_catalog.gd")
const INNENRAUM: GDScript = preload("res://scripts/terrain/gebaeude_innenraum.gd")
const BLOCKING: GDScript = preload("res://scripts/terrain/outpost_structure_blocking.gd")
const SHOPS: PackedStringArray = ["polisa_laden_infanterie", "polisa_laden_ruestung", "polisa_laden_technik", "polisa_laden_versorgung", "polisa_laden_fracht"]
const ROOMS: PackedStringArray = ["polisa_verwaltung", "polisa_krankenstation"]
const HULL_TOLERANCE := 0.02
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


func _bounds(node: Node3D) -> AABB:
	var box := AABB()
	var first := true
	for mesh: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		var b: AABB = mesh.global_transform * mesh.get_aabb()
		box = b if first else box.merge(b)
		first = false
	return box


func props() -> Array:
	return editor.get("_terrain_map_data").get_place_presentation().get("props", [])


func prop_of(id: String) -> Dictionary:
	for p in props():
		if String(p.building_id) == id:
			return p
	return {}


func stacks() -> Vector2i:
	var snapshot: Dictionary = editor.call("get_undo_debug_snapshot")
	return Vector2i(int(snapshot.undo_depth), int(snapshot.redo_depth))


## Gesetzte Modelle der 3D-Ansicht (Kinder von PlaceReferenceDressing ohne Schilder) als sortierte Drehwinkel.
func view_rotations() -> Array:
	var rotations: Array = []
	var dressing = editor.get_node("Primary3DView").get("_place_dressing_root")
	if not is_instance_valid(dressing):
		return rotations
	for child in dressing.get_children():
		if child is Node3D and not child is Label3D and not child.is_queued_for_deletion():
			rotations.append(snappedf(float(child.rotation_degrees.y), 0.01))
	rotations.sort()
	return rotations


func data_rotations() -> Array:
	var rotations: Array = []
	for p in props():
		rotations.append(snappedf(float(p.get("rotation_degrees", 0.0)), 0.01))
	rotations.sort()
	return rotations


func view_matches(label: String) -> void:
	await process_frame
	await process_frame
	check(view_rotations() == data_rotations(), "%s: 3D-Ansicht zeigt die Modelle der Daten (Ansicht %s, Daten %s)" % [label, str(view_rotations()), str(data_rotations())])


## Befund ED1 (Code-Review 04.12.2026): Undo/Redo begehbarer Bausteine erreicht Daten, 3D-Ansicht und beide Stapel.
func _check_walkable_history() -> void:
	await view_matches("ED1 Ausgang")
	var base: int = props().size()
	var start: Vector2i = stacks()
	var placed: Dictionary = editor.call("request_building_operation", "place", {"asset_id": "polisa_laden_technik", "grid": Vector2i(30, 55), "scale": 1.0, "rotation_degrees": 0.0})
	var id := String(placed.get("building_id", ""))
	check(bool(placed.get("ok", false)) and props().size() == base + 1, "ED1: Laden Technik gesetzt")
	await view_matches("ED1 nach Setzen")
	check(stacks() == start + Vector2i(1, 0), "ED1: Setzen ist ein Undo-Schritt (%s)" % str(stacks()))
	var selected_after_place: Vector2i = editor.get("_selected_grid_position")
	check(not bool(editor.call("_uses_explicit_hex_terrain")) and String(editor.call("_building_id_at_selected")) == id, "Nacharbeit 1: Karte ohne explizites Hexgitter, Laden nach dem Setzen gewaehlt")
	editor.call("_undo_last_change")
	check(props().size() == base and prop_of(id).is_empty(), "ED1: Strg+Z nimmt den Laden aus den Daten")
	await view_matches("ED1 nach Strg+Z Setzen")
	check(stacks() == start + Vector2i(0, 1), "ED1: nach Strg+Z ein Redo-Schritt (%s)" % str(stacks()))
	editor.call("_redo_last_change")
	check(props().size() == base + 1 and not prop_of(id).is_empty(), "ED1: Strg+Y bringt den Laden in die Daten zurueck")
	await view_matches("ED1 nach Strg+Y Setzen")
	check(stacks() == start + Vector2i(1, 0), "ED1: Strg+Y legt den Schritt wieder auf den Undo-Stapel (%s)" % str(stacks()))
	var bar := editor.get_node_or_null("UI/ObjectPanel/Scroll/VBox/BuildingActions") as Control
	check(Vector2i(editor.get("_selected_grid_position")) == selected_after_place and String(editor.call("_building_id_at_selected")) == id and bar != null and bar.visible, "Nacharbeit 1: Strg+Y waehlt den Laden wieder, Gebaeudeleiste sichtbar (Auswahl %s)" % str(editor.get("_selected_grid_position")))
	editor.call("_undo_last_change")
	check(props().size() == base, "ED1: zweites Strg+Z nimmt wieder den Laden zurueck, nicht den Schritt davor")
	editor.call("_redo_last_change")
	await view_matches("ED1 nach zweitem Strg+Y")

	# ED5 Einbauten: der Anker ist ein freies Innenfeld; der Laden wird ueber ein Wandfeld oder die Gebaeudeliste gewaehlt.
	editor.call("_select_grid_with_selection_tool", _wall_grid(id), false)
	await process_frame
	check(String(editor.call("_building_id_at_selected")) == id and bool(editor.call("_rotate_selected_object", 15.0)), "ED1: Laden um 15 Grad gedreht")
	await view_matches("ED1 nach Drehen")
	var turned: Vector2i = stacks()
	editor.call("_undo_last_change")
	check(is_equal_approx(float(prop_of(id).get("rotation_degrees", -1.0)), 0.0), "ED1: Strg+Z dreht den Laden in den Daten zurueck")
	await view_matches("ED1 nach Strg+Z Drehen")
	check(stacks() == turned + Vector2i(-1, 1), "ED1: Stapel nach Strg+Z Drehen (%s)" % str(stacks()))
	editor.call("_redo_last_change")
	check(is_equal_approx(float(prop_of(id).get("rotation_degrees", -1.0)), 15.0), "ED1: Strg+Y dreht wieder auf 15 Grad")
	await view_matches("ED1 nach Strg+Y Drehen")
	check(stacks() == turned, "ED1: Stapel nach Strg+Y Drehen (%s)" % str(stacks()))

	var removed: Dictionary = editor.call("request_building_operation", "remove", {"building_id": id})
	check(bool(removed.get("ok", false)) and prop_of(id).is_empty(), "ED1: Laden entfernt")
	await view_matches("ED1 nach Entfernen")
	var gone: Vector2i = stacks()
	editor.call("_undo_last_change")
	check(not prop_of(id).is_empty(), "ED1: Strg+Z stellt den entfernten Laden wieder her")
	await view_matches("ED1 nach Strg+Z Entfernen")
	check(stacks() == gone + Vector2i(-1, 1), "ED1: Stapel nach Strg+Z Entfernen (%s)" % str(stacks()))
	editor.call("_redo_last_change")
	check(prop_of(id).is_empty(), "ED1: Strg+Y entfernt den Laden wieder")
	await view_matches("ED1 nach Strg+Y Entfernen")
	check(stacks() == gone, "ED1: Stapel nach Strg+Y Entfernen (%s)" % str(stacks()))

	# Nacharbeit 5: ein reiner Gebaeudeplan-Schritt loest keinen E2-Abgleich ueber die Karte aus.
	# Sonde: Kistenmarker absichtlich entfernt; liefe der Abgleich, legte er ihn neu an.
	var map = editor.get("_terrain_map_data")
	check(editor.get("_mission_scenario") != null and String(editor.get("_current_scenario_path")).is_empty(), "Nacharbeit 6: geladene Karte ohne Szenariodatei hat ein Standard-Szenario")
	editor.call("set_palette_type_for_authoring", "e2_kiste")
	editor.set("_last_painted_grid", Vector2i(-1, -1))
	editor.call("_apply_brush_at_world_position", map.get_tile_at_grid(Vector2i(5, 5)).world_position)
	editor.call("commit_undo_transaction")
	var crate_marker := "e2_kiste_5_5"
	check(bool(map.has_marker(crate_marker)), "Nacharbeit 5: Kiste mit Marker gesetzt")
	map.remove_marker(crate_marker)
	var again: Dictionary = editor.call("request_building_operation", "place", {"asset_id": "polisa_laden_technik", "grid": Vector2i(30, 55), "scale": 1.0, "rotation_degrees": 0.0})
	var again_id := String(again.get("building_id", ""))
	editor.call("_undo_last_change")
	check(prop_of(again_id).is_empty() and not bool(map.has_marker(crate_marker)), "Nacharbeit 5: Strg+Z eines Gebaeudeschritts gleicht E2-Anker nicht ab, Laden ist weg")
	editor.call("_redo_last_change")
	check(not prop_of(again_id).is_empty() and not bool(map.has_marker(crate_marker)), "Nacharbeit 5: Strg+Y eines Gebaeudeschritts gleicht E2-Anker nicht ab, Laden ist wieder da")
	await view_matches("Nacharbeit 5 nach Strg+Y")
	editor.call("_sync_object_anchors")
	check(bool(map.has_marker(crate_marker)), "Nacharbeit 5: Abgleich vor dem Speichern legt den Kistenmarker wieder an")


## Befund ED5 (Entscheidung 05.12.2026, Option 3, Editor-Teil): begehbare Bausteine gehoeren nur an Anker und Rand zum Gebaeude.
## Orakel unabhaengig von der Randformel der Umsetzung (Nacharbeit 05.12.): Rand = Felder, durch die die Huellkante laeuft
## (Feld jedes Kantenpunkts); Innenraum = Felder, deren Mitte mindestens 1,5 innerhalb der Huellkante liegt.
func _boundary_distance(hull: PackedVector2Array, point: Vector2) -> float:
	var best := INF
	for i in range(hull.size()):
		best = minf(best, Geometry2D.get_closest_point_to_segment(point, hull[i], hull[(i + 1) % hull.size()]).distance_to(point))
	return best


## ED5 Einbauten: Einsatz-Felder des Ladens (gebaeude_innenraum Wandmodus) als Orakel fuer Wand, Einbau und Tuer.
func _runtime_cells(shop_id: String) -> Dictionary:
	var c: Dictionary = INNENRAUM.wall_mode_cells_for_prop(prop_of(shop_id), BLOCKING.cell_size())
	var wall: Dictionary = {}
	for grid in Array(c.get("wall", [])):
		wall[grid] = true
	return {"wall": wall, "door": Array(c.get("door", []))}


## Ein Wandfeld des Ladens auf der Karte (fuer die Auswahl per Klick), stabil nach Feldnummer.
func _wall_grid(shop_id: String) -> Vector2i:
	var walls: Array = Dictionary(_runtime_cells(shop_id).wall).keys()
	walls.sort()
	var map = editor.get("_terrain_map_data")
	for grid in walls:
		if map.get_tile_at_grid(grid) != null and String(AUTHORING.id_at_grid(map, grid)) == shop_id:
			return grid
	return Vector2i(-1, -1)


## Felder des Ladens nach Rolle; Felder, die auch ein anderes Gebaeude reserviert, bleiben aussen vor.
func _shop_cells(map, shop_id: String) -> Dictionary:
	var prop: Dictionary = prop_of(shop_id)
	var others: Dictionary = {}
	for p in props():
		if String(p.building_id) != shop_id:
			for cell in Array(p.get("reserved_grids", [])):
				others[Vector2i(int(cell[0]), int(cell[1]))] = true
	var center: Array = prop.center
	var anchor: Vector2i = HEX.round_axial(HEX.plane_to_axial(Vector2(float(center[0]), float(center[1]))))
	var hull: PackedVector2Array = AUTHORING.hull(prop)
	var on_edge: Dictionary = {}
	for i in range(hull.size()):
		var a: Vector2 = hull[i]
		var b: Vector2 = hull[(i + 1) % hull.size()]
		var steps := int(ceil(a.distance_to(b) / 0.05))
		for s in range(steps + 1):
			on_edge[HEX.round_axial(HEX.plane_to_axial(a.lerp(b, float(s) / float(steps))))] = true
	var inner: Array = []
	var edge: Array = []
	for cell in Array(prop.get("reserved_grids", [])):
		var grid := Vector2i(int(cell[0]), int(cell[1]))
		if others.has(grid) or grid == anchor:
			continue
		var point: Vector2 = AUTHORING.plane(map, grid)
		if on_edge.has(grid):
			edge.append(grid)
		elif Geometry2D.is_point_in_polygon(point, hull) and _boundary_distance(hull, point) >= 1.5:
			inner.append(grid)
	return {"anchor": anchor, "inner": inner, "edge": edge}


func _brush(type_id: String, grid: Vector2i) -> void:
	var map = editor.get("_terrain_map_data")
	editor.call("set_palette_type_for_authoring", type_id)
	editor.set("_last_painted_grid", Vector2i(-1, -1))
	editor.call("_apply_brush_at_world_position", map.get_tile_at_grid(grid).world_position)
	editor.call("commit_undo_transaction")


func _object_at(grid: Vector2i) -> String:
	return String(editor.get("_terrain_map_data").get_tile_at_grid(grid).object_type_id)


func _building_list() -> OptionButton:
	return editor.get_node_or_null("UI/ObjectPanel/Scroll/VBox/BuildingList/Picker") as OptionButton


func _check_walkable_shop_fields() -> void:
	var map = editor.get("_terrain_map_data")
	var early_grid := Vector2i(72, 17)
	_brush("e2_kiste", early_grid)
	check(_object_at(early_grid) == "e2_kiste", "ED5: Kiste vor dem Laden gesetzt")
	var shop: Dictionary = editor.call("request_building_operation", "place", {"asset_id": "polisa_laden_versorgung", "grid": Vector2i(70, 15), "scale": 1.0, "rotation_degrees": 0.0})
	var shop_id := String(shop.get("building_id", ""))
	check(bool(shop.get("ok", false)), "ED5: Laden Versorgung gesetzt (%s)" % shop_id)
	var cells: Dictionary = _shop_cells(map, shop_id)
	# ED5 Einbauten (05.12.2026): Wand mit Tuerluecke und Einbauten sperren wie im Einsatz; Orakel fuer die Einbauten und die
	# Tuer ist der Einsatzweg (gebaeude_innenraum), Huellkante und Innenabstand bleiben unabhaengig von der Umsetzung.
	var runtime: Dictionary = _runtime_cells(shop_id)
	var inner: Array = []
	var fixtures: Array = []
	for grid in Array(cells.inner):
		if Dictionary(runtime.wall).has(grid):
			fixtures.append(grid)
		else:
			inner.append(grid)
	var edge: Array = []
	var door_edge := 0
	for grid in Array(cells.edge):
		if Array(runtime.door).has(grid):
			door_edge += 1
		else:
			edge.append(grid)
	check(inner.has(early_grid) and inner.size() > 100 and edge.size() > 20 and fixtures.size() > 0 and door_edge > 0, "ED5: Laden hat Innenraum, Einbauten, Rand und Tuer (innen frei %d, Einbauten %d, Rand %d, Tuer am Rand %d, Anker %s)" % [inner.size(), fixtures.size(), edge.size(), door_edge, str(cells.anchor)])
	var anchor_blocked: bool = Dictionary(runtime.wall).has(cells.anchor)
	check((String(AUTHORING.id_at_grid(map, cells.anchor)) == shop_id) == anchor_blocked, "ED5: Anker gehoert dem Laden genau dann, wenn der Einsatz ihn sperrt (gesperrt %s)" % anchor_blocked)
	var edge_owned := 0
	for grid in edge:
		if String(AUTHORING.id_at_grid(map, grid)) == shop_id:
			edge_owned += 1
	check(edge_owned == edge.size(), "ED5: alle Randfelder ausser der Tuer gehoeren zum Laden (%d/%d)" % [edge_owned, edge.size()])
	var door_free := 0
	for grid in Array(runtime.door):
		if String(AUTHORING.id_at_grid(map, grid)).is_empty():
			door_free += 1
	check(door_free == Array(runtime.door).size(), "ED5: Tuerfelder sind frei (%d/%d)" % [door_free, Array(runtime.door).size()])
	var inner_free := 0
	for grid in inner:
		if String(AUTHORING.id_at_grid(map, grid)).is_empty():
			inner_free += 1
	check(inner_free == inner.size(), "ED5: kein freies Innenfeld gehoert zum Laden (%d/%d frei)" % [inner_free, inner.size()])
	var fixtures_owned := 0
	for grid in fixtures:
		if String(AUTHORING.id_at_grid(map, grid)) == shop_id:
			fixtures_owned += 1
	check(fixtures_owned == fixtures.size(), "ED5 Einbauten: Felder unter Theke und Regalen gehoeren zum Laden (%d/%d)" % [fixtures_owned, fixtures.size()])

	# Auswahl ueber Rand und Einbau waehlt den Laden; der freie Anker waehlt kein Gebaeude
	editor.call("_select_grid_with_selection_tool", Vector2i(edge[0]), false)
	await process_frame
	check(String(editor.call("_building_id_at_selected")) == shop_id, "ED5: Klick auf ein Randfeld waehlt den Laden")
	editor.call("_select_grid_with_selection_tool", Vector2i(fixtures[0]), false)
	await process_frame
	check(String(editor.call("_building_id_at_selected")) == shop_id, "ED5 Einbauten: Klick auf ein Einbaufeld waehlt den Laden")
	if not anchor_blocked:
		editor.call("_select_grid_with_selection_tool", cells.anchor, false)
		await process_frame
		check(String(editor.call("_building_id_at_selected")).is_empty(), "ED5 Einbauten: Klick auf den freien Anker waehlt kein Gebaeude")
	editor.set("_building_feedback_text", "")
	_brush("station_container_wide", Vector2i(fixtures[0]))
	check(_object_at(Vector2i(fixtures[0])).is_empty() and String(editor.get("_building_feedback_text")).contains("Belegtes"), "ED5 Einbauten: Pinsel auf ein Einbaufeld abgelehnt")

	# Kiste vor dem Laden: bleibt waehlbar
	editor.call("_select_grid_with_selection_tool", early_grid, false)
	await process_frame
	check(String(editor.call("_building_id_at_selected")).is_empty() and bool(editor.call("_selected_object_is_movable")), "ED5: vorher gesetzte Kiste im Laden waehlbar und verschiebbar")

	# Kiste im Innenraum setzen
	var crate: Vector2i = inner[inner.size() / 2]
	if crate == early_grid:
		crate = inner[inner.size() / 2 + 1]
	editor.set("_building_feedback_text", "")
	_brush("e2_kiste", crate)
	check(_object_at(crate) == "e2_kiste" and bool(map.has_marker("e2_kiste_%d_%d" % [crate.x, crate.y])), "ED5: Pinsel setzt Kiste mit Marker im Innenraum %s" % str(crate))
	check(not String(editor.get("_building_feedback_text")).contains("Belegtes"), "ED5: keine Meldung 'Belegtes Gebaeudefeld' (%s)" % String(editor.get("_building_feedback_text")))
	_brush("station_container_wide", Vector2i(edge[0]))
	check(_object_at(Vector2i(edge[0])).is_empty() and String(editor.get("_building_feedback_text")).contains("Belegtes"), "ED5: Pinsel auf ein Randfeld bleibt abgelehnt")

	# Kiste waehlen, drehen, verschieben
	editor.call("_select_grid_with_selection_tool", crate, false)
	await process_frame
	check(String(editor.call("_building_id_at_selected")).is_empty(), "ED5: Klick auf die Kiste waehlt kein Gebaeude")
	check(bool(editor.call("_selected_object_is_movable")), "ED5: Kiste im Laden ist verschiebbar")
	var shop_yaw := float(prop_of(shop_id).get("rotation_degrees", 0.0))
	check(bool(editor.call("_rotate_selected_object", 15.0)) and is_equal_approx(float(map.get_tile_at_grid(crate).object_rotation_degrees), 15.0) and is_equal_approx(float(prop_of(shop_id).get("rotation_degrees", 0.0)), shop_yaw), "ED5: Drehen dreht die Kiste, nicht den Laden")
	var target: Vector2i = inner[inner.size() / 2 - 2]
	if target == early_grid:
		target = inner[inner.size() / 2 - 3]
	check(bool(editor.call("move_selected_object_to_grid", target)) and _object_at(target) == "e2_kiste" and _object_at(crate).is_empty(), "ED5: Kiste im Laden auf ein anderes Innenfeld verschoben")
	editor.call("_undo_last_change")
	check(_object_at(crate) == "e2_kiste" and _object_at(target).is_empty() and not prop_of(shop_id).is_empty(), "ED5: Strg+Z stellt die Kiste zurueck, Laden bleibt")
	editor.call("_select_grid_with_selection_tool", crate, false)
	await process_frame
	check(not bool(editor.call("move_selected_object_to_grid", Vector2i(edge[0]))) and _object_at(crate) == "e2_kiste", "ED5: Verschieben auf ein Randfeld wird abgelehnt")

	# Kachelwerte
	var free_inner: Vector2i = inner[1]
	if free_inner == crate or free_inner == early_grid:
		free_inner = inner[2]
	check(bool(editor.call("_apply_tile_patch", map.get_tile_at_grid(free_inner), {"cover_value": 50})) and int(map.get_tile_at_grid(free_inner).cover_value) == 50, "ED5: Kachelwerte auf freiem Innenfeld uebernommen")
	check(not bool(editor.call("_apply_tile_patch", map.get_tile_at_grid(Vector2i(edge[1])), {"cover_value": 50})), "ED5: Kachelwerte auf einem Randfeld abgelehnt")

	# Loeschen trifft die Kiste, nicht den Laden
	editor.call("_select_grid_with_selection_tool", crate, false)
	await process_frame
	var before: Vector2i = stacks()
	check(bool(editor.call("_erase_selected_tile_object")) and _object_at(crate).is_empty() and not prop_of(shop_id).is_empty(), "ED5: Loeschen auf der Kiste entfernt die Kiste, Laden bleibt")
	editor.call("_undo_last_change")
	check(_object_at(crate) == "e2_kiste" and not prop_of(shop_id).is_empty(), "ED5: Strg+Z bringt die Kiste zurueck (Stapel vorher %s)" % str(before))
	editor.call("_redo_last_change")
	check(_object_at(crate).is_empty() and not prop_of(shop_id).is_empty(), "ED5: Strg+Y entfernt die Kiste wieder, Laden bleibt")
	editor.call("_undo_last_change")
	editor.call("_select_grid_with_selection_tool", early_grid, false)
	await process_frame
	check(bool(editor.call("_erase_selected_tile_object")) and _object_at(early_grid).is_empty() and not prop_of(shop_id).is_empty(), "ED5: Loeschen der vorher gesetzten Kiste trifft nur die Kiste")

	# Gebaeudeliste
	editor.call("_select_grid_with_selection_tool", crate, false)
	await process_frame
	var picker := _building_list()
	var index := -1
	if picker != null:
		for i in range(picker.item_count):
			if String(picker.get_item_metadata(i)) == shop_id:
				index = i
	check(picker != null and picker.is_visible_in_tree() and index >= 0, "ED5: Gebaeudeliste nennt den Laden (Eintrag %d)" % index)
	if index >= 0:
		picker.select(index)
		picker.item_selected.emit(index)
		await process_frame
		await process_frame
	var bar := editor.get_node_or_null("UI/ObjectPanel/Scroll/VBox/BuildingActions") as Control
	check(String(editor.call("_building_id_at_selected")) == shop_id and bar != null and bar.visible, "ED5: Auswahl ueber die Gebaeudeliste waehlt den Laden, Gebaeudeleiste sichtbar")
	var terrain_selection: Array = editor.call("_explicit_terrain_selection")
	var inner_in_selection := 0
	for grid in terrain_selection:
		if inner.has(grid):
			inner_in_selection += 1
	# ED5 Nacharbeit: bei gewaehltem Gebaeude keine Feldauswahl (auch nicht der Anker), Gelaendeaenderungen treffen nichts.
	check(terrain_selection.is_empty() and inner_in_selection == 0, "ED5: Gelaendeauswahl bei gewaehltem Laden leer (%d Felder, davon innen %d)" % [terrain_selection.size(), inner_in_selection])
	check(bool(editor.call("_rotate_selected_object", 15.0)) and is_equal_approx(float(prop_of(shop_id).get("rotation_degrees", 0.0)), fposmod(shop_yaw + 15.0, 360.0)), "ED5: danach dreht Drehen den Laden")
	editor.call("_undo_last_change")
	await view_matches("ED5 nach Strg+Z Drehen")

	# Speichern und Laden
	var saved: String = "user://polisa_bausteine_%d/ed5.json" % OS.get_process_id()
	editor.call("_on_save_as_file_selected", saved)
	editor.call("_load_map", saved)
	await process_frame
	map = editor.get("_terrain_map_data")
	check(not prop_of(shop_id).is_empty() and _object_at(crate) == "e2_kiste", "ED5: Speichern und Laden erhaelt Laden und Kiste im Laden")
	editor.call("_select_grid_with_selection_tool", crate, false)
	await process_frame
	check(String(editor.call("_building_id_at_selected")).is_empty() and bool(editor.call("_selected_object_is_movable")), "ED5: nach dem Laden Kiste im Laden waehlbar und verschiebbar")
	editor.call("_select_grid_with_selection_tool", Vector2i(edge[0]), false)
	await process_frame
	check(String(editor.call("_building_id_at_selected")) == shop_id, "ED5: nach dem Laden waehlt ein Randfeld weiter den Laden")

	# Regression: nicht begehbare Verwaltung besitzt weiter alle Felder
	var admin_id := ""
	for p in props():
		if String(p.asset_id) == "polisa_verwaltung":
			admin_id = String(p.building_id)
	var admin_cells: Array = Array(prop_of(admin_id).get("reserved_grids", []))
	var admin_owned := 0
	for cell in admin_cells:
		if not String(AUTHORING.id_at_grid(map, Vector2i(int(cell[0]), int(cell[1])))).is_empty():
			admin_owned += 1
	check(admin_cells.size() > 100 and admin_owned == admin_cells.size(), "ED5 Regression: Verwaltung besitzt alle Felder (%d/%d)" % [admin_owned, admin_cells.size()])
	var admin_center: Array = prop_of(admin_id).center
	var admin_inner: Vector2i = HEX.round_axial(HEX.plane_to_axial(Vector2(float(admin_center[0]), float(admin_center[1])))) + Vector2i(2, 0)
	var admin_before := _object_at(admin_inner)
	editor.set("_building_feedback_text", "")
	_brush("station_container_wide", admin_inner)
	check(_object_at(admin_inner) == admin_before and String(editor.get("_building_feedback_text")).contains("Belegtes"), "ED5 Regression: Pinsel auf Verwaltungsfeld abgelehnt")


func _run() -> void:
	root.size = Vector2i(1600, 900)
	var catalog = CATALOG.call("load_from_file")
	var buildings: Dictionary = AUTHORING.catalog()
	for id in SHOPS + ROOMS:
		var entry: Dictionary = catalog.get_type(id)
		check(not entry.is_empty() and String(entry.get("palette_group", "")) == "polisa" and bool(entry.get("palette_visible", false)), "%s: in der Palette, Gruppe Polisa" % id)
		check(ResourceLoader.exists(String(entry.get("texture_path", ""))), "%s: Vorschaubild vorhanden" % id)
		check(String(entry.get("display_name", "")).begins_with("Polisa: "), "%s: deutscher Anzeigename (%s)" % [id, entry.get("display_name", "")])
		check(AUTHORING.supported(id), "%s: im Gebaeudekatalog" % id)
		check(AUTHORING.walkable(id) == SHOPS.has(id), "%s: begehbar = %s" % [id, SHOPS.has(id)])
		var spec: Dictionary = buildings.get(id, {})
		var scene := load(String(spec.get("model_path", ""))) as PackedScene
		check(scene != null, "%s: Szene laedt" % id)
		if scene == null:
			continue
		var node: Node3D = scene.instantiate()
		root.add_child(node)
		var box := _bounds(node)
		var lo: Array = spec.min
		var hi: Array = spec.max
		var same := absf(box.position.x - float(lo[0])) <= HULL_TOLERANCE and absf(box.end.x - float(hi[0])) <= HULL_TOLERANCE \
			and absf(box.position.z - float(lo[2])) <= HULL_TOLERANCE and absf(box.end.z - float(hi[2])) <= HULL_TOLERANCE \
			and absf(box.end.y - float(hi[1])) <= HULL_TOLERANCE
		check(same, "%s: Huelle = Modellgrenzen (x %.2f..%.2f, z %.2f..%.2f, Hoehe %.2f)" % [id, box.position.x, box.end.x, box.position.z, box.end.z, box.end.y])
		node.queue_free()

	# In der echten Editor-Szene setzen
	var path: String = "user://polisa_bausteine_%d/map.json" % OS.get_process_id()
	var map = MAP.create_empty("Polisa Bausteine", Vector2i(90, 70), Vector2.ZERO, 64, 32, 3, "hex_axial_v1")
	for tile in map.get_tiles():
		tile.edge_type = "none"
	map.set_terrain_visual_theme_id("frontier_illustrated_v1")
	map.save_to_file(path)
	editor = EDITOR.instantiate()
	editor.set("map_file_path", path)
	root.add_child(editor)
	await process_frame
	map = editor.get("_terrain_map_data")
	var shop: Dictionary = editor.call("request_building_operation", "place", {"asset_id": "polisa_laden_ruestung", "grid": Vector2i(30, 30), "scale": 1.0, "rotation_degrees": 0.0})
	check(bool(shop.get("ok", false)), "Laden Ruestung gesetzt")
	var shop_id := String(shop.get("building_id", ""))
	var cells: Array = Array(prop_of(shop_id).get("reserved_grids", []))
	check(cells.size() > 100, "Laden belegt eine grosse Flaeche fuer die Auswahl (%d Felder)" % cells.size())
	var blocked := 0
	for cell in cells:
		var tile = map.get_tile_at_grid(Vector2i(cell[0], cell[1]))
		if tile != null and (not bool(tile.walkable) or String(tile.object_type_id) == "frontier_scene_solid"):
			blocked += 1
	check(blocked == 0, "Laden sperrt keine Felder (begehbar wie Polisa)")
	check(Dictionary(map.get_place_presentation().get("building_authoring", {})).get("base_tiles", {}).is_empty(), "Laden legt keine Untergrunddaten an")
	editor.call("_select_grid_with_selection_tool", _wall_grid(shop_id), false)
	await process_frame
	check(String(editor.call("_building_id_at_selected")) == shop_id, "Laden ist als Ganzes waehlbar (ueber ein Wandfeld)")
	check(bool(editor.call("_rotate_selected_object", 15.0)) and is_equal_approx(float(prop_of(shop_id).rotation_degrees), 15.0), "Laden dreht um 15 Grad")
	check(bool(editor.call("set_selected_object_scale", 0.5)) and is_equal_approx(float(prop_of(shop_id).scale), 0.5), "Laden skaliert auf 0,5")
	var moved: Dictionary = editor.call("request_building_operation", "move", {"building_id": shop_id, "grid": Vector2i(20, 20)})
	check(bool(moved.get("ok", false)), "Laden verschoben")

	var admin: Dictionary = editor.call("request_building_operation", "place", {"asset_id": "polisa_verwaltung", "grid": Vector2i(60, 35), "scale": 1.0, "rotation_degrees": 0.0})
	check(bool(admin.get("ok", false)), "Verwaltung gesetzt")
	var admin_cells: Array = Array(prop_of(String(admin.get("building_id", ""))).get("reserved_grids", []))
	var admin_blocked := 0
	for cell in admin_cells:
		var tile = map.get_tile_at_grid(Vector2i(cell[0], cell[1]))
		if tile != null and String(tile.object_type_id) == "frontier_scene_solid" and not bool(tile.walkable):
			admin_blocked += 1
	check(admin_cells.size() > 100 and admin_blocked == admin_cells.size(), "Verwaltung sperrt ihre Felder wie ein Gebaeude (%d/%d)" % [admin_blocked, admin_cells.size()])
	var over: Dictionary = editor.call("request_building_operation", "place", {"asset_id": "polisa_krankenstation", "grid": Vector2i(60, 35), "scale": 1.0, "rotation_degrees": 0.0})
	check(not bool(over.get("ok", false)), "Krankenstation auf der Verwaltung wird abgelehnt")
	var shop_on_admin: Dictionary = editor.call("request_building_operation", "place", {"asset_id": "polisa_laden_fracht", "grid": Vector2i(60, 35), "scale": 1.0, "rotation_degrees": 0.0})
	check(bool(shop_on_admin.get("ok", false)), "begehbarer Laden darf sich mit Gebaeuden ueberschneiden")

	var saved: String = "user://polisa_bausteine_%d/saved.json" % OS.get_process_id()
	editor.call("_on_save_as_file_selected", saved)
	editor.call("_load_map", saved)
	check(props().size() == 3 and is_equal_approx(float(prop_of(shop_id).scale), 0.5), "Speichern und Laden erhaelt drei Bausteine und Massstab")
	await process_frame
	var snapshot: Dictionary = editor.get_node("Primary3DView").call("get_render_snapshot")
	check(int(snapshot.get("missing_map_asset_mapping_count", -1)) == 0, "Ansicht hat keine fehlenden Modelle")
	await _check_walkable_history()
	await _check_walkable_shop_fields()
	editor.queue_free()
	await process_frame
	print("EDITOR_POLISA_BAUSTEINE passed=%d failed=%d" % [passed, failed])
	quit(1 if failed else 0)

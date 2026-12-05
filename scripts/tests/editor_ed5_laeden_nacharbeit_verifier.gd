extends SceneTree
## ED5 Nacharbeit (05.12.2026): begehbare Laeden im Editor nach unabhaengiger Pruefung.
## Teil A: Rand geschlossen und mindestens etwa ein Feld dick bei jedem Massstab und jeder Drehung (Hex und Rechteck).
##         Orakel unabhaengig von der Umsetzung: Feld jedes Punktes auf der Huellkante, Flutung von aussen, Mittenabstand.
## Teil B: Objekte unter Anker/Rand bleiben waehl-, verschieb- und loeschbar; Meldung nach Drehen/Verschieben/Skalieren.
## Teil C: Gebaeudeliste waehlt jedes Gebaeude, auch ganz in einem anderen; Auswahl verfaellt mit dem Gebaeude.
## Teil D: Hoehe, Rampe, Klippe im Ladeninneren abgelehnt; Objekte, Untergrund, Kachelwerte, Rohre frei.
## Teil E: Liste wird nur bei geaenderten Gebaeuden oder geaenderter Auswahl neu gebaut.
const EDITOR = preload("res://scenes/editor/map_editor.tscn")
const MAP = preload("res://scripts/terrain/terrain_map_data.gd")
const AUTHORING = preload("res://scripts/editor/building_layout_authoring.gd")
const HEX = preload("res://scripts/terrain/hex_grid.gd")
const INNENRAUM: GDScript = preload("res://scripts/terrain/gebaeude_innenraum.gd")
const BLOCKING: GDScript = preload("res://scripts/terrain/outpost_structure_blocking.gd")
const SQUARE_DIRS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]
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


# ---------- Teil A: Geometrie ----------

func _grid_of_point(map, point: Vector2) -> Vector2i:
	if map.get_grid_topology() == HEX.TOPOLOGY_ID:
		return HEX.round_axial(HEX.plane_to_axial(point))
	return Vector2i(roundi(point.x), roundi(point.y))


func _neighbors(map, grid: Vector2i) -> Array:
	var result: Array = []
	var dirs: Array = HEX.DIRECTIONS if map.get_grid_topology() == HEX.TOPOLOGY_ID else SQUARE_DIRS
	for d in dirs:
		result.append(grid + Vector2i(d))
	return result


func _boundary_distance(hull: PackedVector2Array, point: Vector2) -> float:
	var best := INF
	for i in range(hull.size()):
		var closest: Vector2 = Geometry2D.get_closest_point_to_segment(point, hull[i], hull[(i + 1) % hull.size()])
		best = minf(best, closest.distance_to(point))
	return best


func _geometry_case(map, center_grid: Vector2i, scale_value: float, yaw: float) -> Dictionary:
	var c: Vector2 = AUTHORING.plane(map, center_grid)
	var prop := {"building_id": "b1", "asset_id": "polisa_laden_versorgung", "center": [c.x, c.y], "scale": scale_value, "rotation_degrees": yaw}
	prop.reserved_grids = AUTHORING.footprint(map, prop)
	var presentation: Dictionary = map.get_place_presentation().duplicate(true)
	presentation.props = [prop]
	map.set_place_presentation(presentation)
	var reserved: Dictionary = {}
	var owned: Dictionary = {}
	var lo := Vector2i(1 << 20, 1 << 20)
	var hi := Vector2i(-(1 << 20), -(1 << 20))
	for cell in prop.reserved_grids:
		var g := Vector2i(int(cell[0]), int(cell[1]))
		reserved[g] = true
		lo = Vector2i(mini(lo.x, g.x), mini(lo.y, g.y))
		hi = Vector2i(maxi(hi.x, g.x), maxi(hi.y, g.y))
		if AUTHORING.id_at_grid(map, g) == "b1":
			owned[g] = true
	var hull: PackedVector2Array = AUTHORING.hull(prop)
	# 1) Jeder Punkt der Huellkante liegt in einem Feld des Ladens
	var edge_cells: Dictionary = {}
	for i in range(hull.size()):
		var a: Vector2 = hull[i]
		var b: Vector2 = hull[(i + 1) % hull.size()]
		var steps := int(ceil(a.distance_to(b) / 0.05))
		for s in range(steps + 1):
			edge_cells[_grid_of_point(map, a.lerp(b, float(s) / float(steps)))] = true
	# Ein Kantenpunkt kann in einem Feld liegen, das die Huelle nur in einer Ecke beruehrt (Flaeche ~0); solche Felder
	# reserviert footprint() nicht. Sie gehoeren nicht zum Laden und werden nur gezaehlt.
	var edge_missing := 0
	var edge_unreserved := 0
	for g in edge_cells:
		if not reserved.has(g):
			edge_unreserved += 1
		elif not owned.has(g):
			edge_missing += 1
	# 2) Flutung von aussen ueber Nachbarfelder ohne Ladenfeld
	var seen: Dictionary = {}
	var queue: Array = []
	for x in range(lo.x - 2, hi.x + 3):
		for y in range(lo.y - 2, hi.y + 3):
			var g := Vector2i(x, y)
			if x == lo.x - 2 or x == hi.x + 2 or y == lo.y - 2 or y == hi.y + 2:
				seen[g] = true
				queue.append(g)
	var leaked := 0
	while not queue.is_empty():
		var g: Vector2i = queue.pop_back()
		if reserved.has(g) and not owned.has(g):
			leaked += 1
		for n in _neighbors(map, g):
			var ng := Vector2i(n)
			if seen.has(ng) or owned.has(ng) or ng.x < lo.x - 2 or ng.x > hi.x + 2 or ng.y < lo.y - 2 or ng.y > hi.y + 2:
				continue
			seen[ng] = true
			queue.append(ng)
	# 3) Innenfelder liegen mit ihrer Mitte mindestens etwa ein Feld von der Huellkante entfernt
	var interior := 0
	var too_thin := 0
	for g in reserved:
		if owned.has(g):
			continue
		interior += 1
		if _boundary_distance(hull, AUTHORING.plane(map, g)) < 0.95:
			too_thin += 1
	var anchor := _grid_of_point(map, c)
	return {"reserved": reserved.size(), "owned": owned.size(), "interior": interior, "edge_missing": edge_missing, "edge_unreserved": edge_unreserved, "leaked": leaked, "too_thin": too_thin, "anchor_owned": owned.has(anchor)}


func _check_geometry() -> void:
	for topology in ["square8", "hex_axial_v1"]:
		var map = MAP.create_empty("ED5 Geometrie", Vector2i(160, 160), Vector2.ZERO, 64, 32, 3, topology)
		var center_grid := Vector2i(54, 81) if topology == "hex_axial_v1" else Vector2i(60, 60)
		var smallest_interior := 1 << 20
		for scale_value in [0.25, 0.5, 1.0, 1.024, 1.265, 1.506, 2.0, 2.5]:
			for yaw in [0.0, 15.0, 45.0, 90.0]:
				var r: Dictionary = _geometry_case(map, center_grid, scale_value, yaw)
				var label := "%s s=%.3f r=%d" % [topology, scale_value, int(yaw)]
				check(bool(r.anchor_owned), "A %s: Anker gehoert dem Laden" % label)
				check(int(r.edge_missing) == 0, "A %s: jedes reservierte Feld auf der Huellkante gehoert dem Laden (fehlend %d, nur Eckberuehrung %d)" % [label, int(r.edge_missing), int(r.edge_unreserved)])
				check(int(r.leaked) == 0, "A %s: Rand geschlossen, von aussen kein Innenfeld erreichbar (%d)" % [label, int(r.leaked)])
				check(int(r.too_thin) == 0, "A %s: Rand mindestens etwa ein Feld dick (innen %d, zu duenn %d, besessen %d/%d)" % [label, int(r.interior), int(r.too_thin), int(r.owned), int(r.reserved)])
				# Ab Massstab 0,5 (Huelle 8,3) muss Innenraum bleiben; beim kleinsten Massstab 0,25 nur gemeldet.
				if scale_value >= 0.5:
					check(int(r.interior) > 0, "A %s: Innenraum vorhanden (%d Felder)" % [label, int(r.interior)])
				elif int(r.interior) == 0:
					print("INFO %s: kein Innenraum, alle %d Felder Anker/Rand" % [label, int(r.reserved)])
				smallest_interior = mini(smallest_interior, int(r.interior))
		print("INFO %s: kleinster Innenraum %d Felder" % [topology, smallest_interior])


# ---------- Editor-Hilfen ----------

func map_data():
	return editor.get("_terrain_map_data")


func props() -> Array:
	return map_data().get_place_presentation().get("props", [])


func prop_of(id: String) -> Dictionary:
	for p in props():
		if String(p.building_id) == id:
			return p
	return {}


func brush(type_id: String, grid: Vector2i) -> void:
	editor.call("set_palette_type_for_authoring", type_id)
	editor.set("_last_painted_grid", Vector2i(-1, -1))
	editor.call("_apply_brush_at_world_position", map_data().get_tile_at_grid(grid).world_position)
	editor.call("commit_undo_transaction")


func obj(grid: Vector2i) -> String:
	return String(map_data().get_tile_at_grid(grid).object_type_id)


func feedback() -> String:
	return String(editor.get("_building_feedback_text"))


func select(grid: Vector2i) -> void:
	editor.call("_select_grid_with_selection_tool", grid, false)
	await process_frame


func picker() -> OptionButton:
	return editor.get_node_or_null("UI/ObjectPanel/Scroll/VBox/BuildingList/Picker") as OptionButton


func list_ids() -> Array:
	var result: Array = []
	var p := picker()
	if p == null:
		return result
	for i in range(p.item_count):
		if not String(p.get_item_metadata(i)).is_empty():
			result.append(String(p.get_item_metadata(i)))
	return result


func pick_from_list(id: String) -> void:
	var p := picker()
	if p == null:
		return
	for i in range(p.item_count):
		if String(p.get_item_metadata(i)) == id:
			p.select(i)
			p.item_selected.emit(i)
	await process_frame
	await process_frame


## Gesperrte Felder des Ladens, nur fuer die Auswahl von Pruefzellen. ED5 Einbauten (05.12.2026): Laeden im Wandmodus sperren
## wie der Einsatz (Wand mit Tuerluecke, Einbauten); Orakel ist dann gebaeude_innenraum. Sonst Huellkante und Anker.
func wall_cells(id: String) -> Dictionary:
	var prop: Dictionary = prop_of(id)
	var runtime: Dictionary = INNENRAUM.wall_mode_cells_for_prop(prop, BLOCKING.cell_size())
	if not runtime.is_empty():
		var walls: Dictionary = {}
		for grid in Array(runtime.wall):
			walls[grid] = true
		return walls
	var hull: PackedVector2Array = AUTHORING.hull(prop)
	var result: Dictionary = {}
	for i in range(hull.size()):
		var a: Vector2 = hull[i]
		var b: Vector2 = hull[(i + 1) % hull.size()]
		var steps := int(ceil(a.distance_to(b) / 0.05))
		for s in range(steps + 1):
			result[_grid_of_point(map_data(), a.lerp(b, float(s) / float(steps)))] = true
	var center: Array = prop.center
	result[_grid_of_point(map_data(), Vector2(float(center[0]), float(center[1])))] = true
	return result


func deep_inner(id: String, min_distance: float = 2.0) -> Array:
	var prop: Dictionary = prop_of(id)
	var hull: PackedVector2Array = AUTHORING.hull(prop)
	var center: Array = prop.center
	var anchor := _grid_of_point(map_data(), Vector2(float(center[0]), float(center[1])))
	var result: Array = []
	for cell in Array(prop.get("reserved_grids", [])):
		var g := Vector2i(int(cell[0]), int(cell[1]))
		var p: Vector2 = AUTHORING.plane(map_data(), g)
		if g != anchor and Geometry2D.is_point_in_polygon(p, hull) and _boundary_distance(hull, p) >= min_distance:
			result.append(g)
	return result


## Zaehler der Listen-Neuaufbauten im Editor (-1, solange es ihn nicht gibt).
func rebuilds() -> int:
	var value = editor.get("_building_list_rebuilds")
	return int(value) if value != null else -1


func press_delete() -> void:
	var event := InputEventKey.new()
	event.pressed = true
	event.physical_keycode = KEY_DELETE
	event.keycode = KEY_DELETE
	editor.call("_unhandled_input", event)
	await process_frame


# ---------- Teil B: Objekte unter Anker/Rand ----------

func _check_trapped_objects() -> void:
	var placed: Dictionary = editor.call("request_building_operation", "place", {"asset_id": "polisa_laden_versorgung", "grid": Vector2i(30, 30), "scale": 1.0, "rotation_degrees": 0.0})
	var sid := String(placed.get("building_id", ""))
	check(bool(placed.get("ok", false)), "B: Laden gesetzt (%s)" % sid)
	var inner: Array = deep_inner(sid, 1.2)
	var crates: Array = []
	for i in range(0, inner.size(), 2):
		brush("e2_kiste", inner[i])
		if obj(inner[i]) == "e2_kiste":
			crates.append(inner[i])
	check(crates.size() > 50, "B: %d Kisten im Innenraum gesetzt" % crates.size())
	await select(Vector2i(crates[0]))
	editor.call("select_building_by_id", sid)
	await process_frame
	check(String(editor.call("_building_id_at_selected")) == sid and bool(editor.call("_rotate_selected_object", 45.0)), "B: Laden um 45 Grad gedreht")
	var walls: Dictionary = wall_cells(sid)
	var trapped: Array = []
	for g in crates:
		if walls.has(g):
			trapped.append(g)
	check(trapped.size() > 1 and feedback().contains("%d Objekte" % trapped.size()), "B: nach dem Drehen liegen %d Kisten unter Wand oder Einbau, Meldung nennt dieselbe Zahl" % trapped.size())
	check(feedback().contains("Objekte liegen jetzt unter Wand oder Einbau") or feedback().contains("Objekt liegt jetzt unter Wand oder Einbau"), "B: Meldung nach dem Drehen (%s)" % feedback())
	var t: Vector2i = trapped[0]
	await select(t)
	check(String(editor.call("_building_id_at_selected")).is_empty() and bool(editor.call("_selected_object_is_movable")), "B: Klick auf eingeklemmte Kiste %s waehlt die Kiste, verschiebbar" % str(t))
	var free_target := Vector2i(-1, -1)
	for g in deep_inner(sid, 2.0):
		if obj(g).is_empty() and not walls.has(g):
			free_target = g
			break
	check(bool(editor.call("move_selected_object_to_grid", free_target)) and obj(free_target) == "e2_kiste" and obj(t).is_empty(), "B: eingeklemmte Kiste ins Innere verschoben")
	editor.call("_undo_last_change")
	check(obj(t) == "e2_kiste" and obj(free_target).is_empty(), "B: Strg+Z setzt die Kiste zurueck unter die Wand")
	editor.call("_redo_last_change")
	check(obj(free_target) == "e2_kiste" and obj(t).is_empty(), "B: Strg+Y verschiebt sie wieder")
	editor.call("_undo_last_change")
	await select(t)
	check(bool(editor.call("_erase_selected_tile_object")) and obj(t).is_empty() and not prop_of(sid).is_empty(), "B: Loeschen auf eingeklemmter Kiste entfernt die Kiste, Laden bleibt")
	editor.call("_undo_last_change")
	check(obj(t) == "e2_kiste" and not prop_of(sid).is_empty(), "B: Strg+Z bringt die Kiste zurueck")
	editor.call("_redo_last_change")
	check(obj(t).is_empty() and not prop_of(sid).is_empty(), "B: Strg+Y entfernt nur die Kiste")
	await select(t)
	check(String(editor.call("_building_id_at_selected")) == sid, "B: leeres Randfeld waehlt wieder den Laden")
	check(bool(editor.call("_erase_selected_tile_object")) and prop_of(sid).is_empty(), "B: Loeschen auf leerem Randfeld entfernt erst dann den Laden")
	editor.call("_undo_last_change")
	check(not prop_of(sid).is_empty(), "B: Strg+Z stellt den Laden wieder her")
	# Radierer
	var t2: Vector2i = trapped[1 % trapped.size()]
	if t2 == t and trapped.size() > 1:
		t2 = trapped[1]
	if obj(t2) == "e2_kiste":
		editor.set("_last_painted_grid", Vector2i(-1, -1))
		editor.call("_apply_eraser_at_world_position", map_data().get_tile_at_grid(t2).world_position)
		editor.call("commit_undo_transaction")
		check(obj(t2).is_empty() and not prop_of(sid).is_empty(), "B: Radierer auf eingeklemmter Kiste entfernt die Kiste, Laden bleibt")
	else:
		check(false, "B: zweite eingeklemmte Kiste fuer den Radierer fehlt")
	# Entf-Taste
	var t3 := Vector2i(-1, -1)
	for g in trapped:
		if obj(g) == "e2_kiste":
			t3 = g
			break
	await select(t3)
	await press_delete()
	check(t3 != Vector2i(-1, -1) and obj(t3).is_empty() and not prop_of(sid).is_empty(), "B: Entf auf eingeklemmter Kiste entfernt die Kiste, Laden bleibt")
	editor.call("_undo_last_change")
	check(obj(t3) == "e2_kiste" and not prop_of(sid).is_empty(), "B: Strg+Z nach Entf bringt die Kiste zurueck")
	# Entf auf freier Kiste (ausserhalb jedes Gebaeudes) entfernt sie ebenfalls
	var lone := Vector2i(45, 50)
	brush("e2_kiste", lone)
	await select(lone)
	await press_delete()
	check(obj(lone).is_empty(), "B: Entf auf einer Kiste auf freiem Boden entfernt sie")
	editor.call("_undo_last_change")
	check(obj(lone) == "e2_kiste", "B: Strg+Z bringt sie zurueck")
	# Laden direkt auf die Kiste verschieben: Kiste auf dem Anker. ED5 Einbauten: der Anker ist im Wandmodus ein freies
	# Innenfeld (der Einsatz sperrt ihn nicht), also keine Meldung, solange er nicht unter Wand oder Einbau liegt.
	editor.call("select_building_by_id", sid)
	await process_frame
	var moved: Dictionary = editor.call("request_building_operation", "move", {"building_id": sid, "grid": lone})
	var anchor_blocked: bool = wall_cells(sid).has(lone)
	check(bool(moved.get("ok", false)) and feedback().contains("unter Wand") == anchor_blocked, "B: Laden auf eine Kiste verschoben, Meldung nur wenn der Anker gesperrt ist (gesperrt %s; %s)" % [anchor_blocked, feedback()])
	await select(lone)
	check(String(editor.call("_building_id_at_selected")).is_empty() and bool(editor.call("_selected_object_is_movable")), "B: Kiste auf dem Anker waehlbar und verschiebbar")
	check(bool(editor.call("_erase_selected_tile_object")) and obj(lone).is_empty() and not prop_of(sid).is_empty(), "B: Loeschen auf dem Anker trifft erst die Kiste")
	editor.call("_undo_last_change")
	editor.call("_undo_last_change")
	check(obj(lone) == "e2_kiste" and not prop_of(sid).is_empty(), "B: zweimal Strg+Z: Kiste zurueck, Laden zurueck an seinen Platz")
	# Skalieren
	editor.call("select_building_by_id", sid)
	await process_frame
	var scaled: bool = editor.call("set_selected_object_scale", 1.3)
	check(scaled and feedback().contains("unter Wand oder Einbau"), "B: Skalieren mit Kisten unter der neuen Wand meldet (%s)" % feedback())
	editor.call("_undo_last_change")
	# Laden ohne betroffene Objekte meldet nichts
	var empty_shop: Dictionary = editor.call("request_building_operation", "place", {"asset_id": "polisa_laden_technik", "grid": Vector2i(30, 55), "scale": 1.0, "rotation_degrees": 0.0})
	editor.call("select_building_by_id", String(empty_shop.get("building_id", "")))
	await process_frame
	editor.call("_rotate_selected_object", 15.0)
	check(not feedback().contains("unter Wand"), "B: Drehen ohne betroffene Objekte meldet nichts (%s)" % feedback())
	editor.call("_undo_last_change")
	editor.call("_undo_last_change")


# ---------- Teil C: Gebaeudeliste ----------

func _check_building_list() -> void:
	var admin: Dictionary = editor.call("request_building_operation", "place", {"asset_id": "polisa_verwaltung", "grid": Vector2i(65, 30), "scale": 1.0, "rotation_degrees": 0.0})
	var fracht: Dictionary = editor.call("request_building_operation", "place", {"asset_id": "polisa_laden_fracht", "grid": Vector2i(65, 30), "scale": 1.0, "rotation_degrees": 0.0})
	var aid := String(admin.get("building_id", ""))
	var fid := String(fracht.get("building_id", ""))
	check(bool(admin.get("ok", false)) and bool(fracht.get("ok", false)), "C: Verwaltung und Fracht-Laden auf derselben Mitte gesetzt")
	await select(Vector2i(10, 10))
	await pick_from_list(fid)
	check(String(editor.call("_building_id_at_selected")) == fid, "C: Liste waehlt den Fracht-Laden in der Verwaltung (%s)" % String(editor.call("_building_id_at_selected")))
	var admin_yaw := float(prop_of(aid).get("rotation_degrees", 0.0))
	check(bool(editor.call("_rotate_selected_object", 15.0)) and is_equal_approx(float(prop_of(fid).rotation_degrees), 15.0) and is_equal_approx(float(prop_of(aid).get("rotation_degrees", 0.0)), admin_yaw), "C: Drehen trifft den Laden, nicht die Verwaltung")
	check(String(editor.call("_building_id_at_selected")) == fid, "C: Laden bleibt nach dem Drehen gewaehlt")
	check(bool(editor.call("set_selected_object_scale", 0.8)) and is_equal_approx(float(prop_of(fid).scale), 0.8) and is_equal_approx(float(prop_of(aid).get("scale", 1.0)), 1.0), "C: Skalieren trifft den Laden")
	editor.call("_undo_last_change")
	check(is_equal_approx(float(prop_of(fid).scale), 1.0) and String(editor.call("_building_id_at_selected")) == fid, "C: Strg+Z Skalieren, Laden bleibt gewaehlt")
	editor.call("_redo_last_change")
	check(is_equal_approx(float(prop_of(fid).scale), 0.8) and String(editor.call("_building_id_at_selected")) == fid, "C: Strg+Y Skalieren, Laden bleibt gewaehlt")
	var moved: Dictionary = editor.call("request_building_operation", "move", {"building_id": String(editor.call("_building_id_at_selected")), "grid": Vector2i(66, 30)})
	check(bool(moved.get("ok", false)) and String(moved.get("building_id", "")) == fid, "C: Verschieben trifft den Laden")
	editor.call("_undo_last_change")
	await pick_from_list(fid)
	check(bool(editor.call("_erase_selected_tile_object")) and prop_of(fid).is_empty() and not prop_of(aid).is_empty(), "C: Loeschen trifft den Laden, Verwaltung bleibt")
	await process_frame
	check(not list_ids().has(fid) and list_ids().has(aid), "C: Liste nach dem Entfernen ohne den Laden (%s)" % str(list_ids()))
	check(String(editor.call("_building_id_at_selected")) != fid, "C: Auswahl des entfernten Ladens ist verfallen")
	editor.call("_undo_last_change")
	await process_frame
	check(not prop_of(fid).is_empty() and list_ids().has(fid), "C: Strg+Z: Laden wieder da und in der Liste")
	check(String(editor.call("_building_id_at_selected")) == fid, "C: Strg+Z stellt die Auswahl des Ladens wieder her (%s)" % String(editor.call("_building_id_at_selected")))
	editor.call("_redo_last_change")
	await process_frame
	check(prop_of(fid).is_empty() and not list_ids().has(fid) and String(editor.call("_building_id_at_selected")) != fid, "C: Strg+Y entfernt ihn wieder samt Auswahl und Listeneintrag")
	editor.call("_undo_last_change")
	# Auswahl verfaellt bei anderer Auswahl
	await pick_from_list(fid)
	await select(Vector2i(10, 10))
	check(String(editor.call("_building_id_at_selected")).is_empty(), "C: Klick auf freien Boden hebt die Listenauswahl auf")
	# Scheitern meldet sichtbar
	editor.set("_building_feedback_text", "")
	check(not bool(editor.call("select_building_by_id", "building_999")) and not feedback().is_empty(), "C: unbekannte Kennung meldet sichtbar (%s)" % feedback())


# ---------- Teil D: Hoehe im Laden ----------

func _check_height_inside() -> void:
	var placed: Dictionary = editor.call("request_building_operation", "place", {"asset_id": "polisa_laden_ruestung", "grid": Vector2i(30, 30), "scale": 1.0, "rotation_degrees": 0.0})
	var sid := String(placed.get("building_id", ""))
	check(bool(placed.get("ok", false)), "D: Laden Ruestung gesetzt")
	var cells: Array = []
	for g in deep_inner(sid, 2.0):
		if obj(g).is_empty() and String(AUTHORING.id_at_grid(map_data(), g)).is_empty():
			cells.append(g)
	check(cells.size() > 10, "D: freie Innenfelder (%d)" % cells.size())
	var g: Vector2i = cells[0]
	var tile = map_data().get_tile_at_grid(g)
	var before := int(tile.height_level)
	editor.set("_building_feedback_text", "")
	check(not bool(editor.call("_apply_tile_patch", tile, {"height_level": before + 3})) and int(tile.height_level) == before, "D: Hoehe im Laden abgelehnt")
	check(feedback().contains("Höhe im Laden"), "D: Meldung zur Hoehe (%s)" % feedback())
	check(not bool(editor.call("_apply_tile_patch", tile, {"edge_type": "cliff"})) and String(tile.edge_type) != "cliff", "D: Klippenkante im Laden abgelehnt")
	check(not bool(editor.call("_apply_tile_patch", tile, {"ramp_direction": 2})) and int(tile.ramp_direction) < 0, "D: Rampe im Laden abgelehnt")
	editor.call("set_authoring_tool", "height")
	editor.set("_last_painted_grid", Vector2i(-1, -1))
	editor.call("_apply_height_tool_at_world_position", tile.world_position)
	editor.call("commit_undo_transaction")
	check(int(tile.height_level) == before, "D: Hoehenwerkzeug aendert das Innenfeld nicht")
	check(bool(editor.call("_apply_tile_patch", tile, {"cover_value": 40, "height_level": before})) and int(tile.cover_value) == 40, "D: uebrige Kachelwerte im Laden frei")
	brush("ground_flat", Vector2i(cells[1]))
	check(String(map_data().get_tile_at_grid(Vector2i(cells[1])).type_id) == "ground_flat", "D: Untergrund im Laden frei")
	var pipe := {"type_id": "spacekit_pipe_straight", "rotation_degrees": 0.0}
	check(bool(editor.call("_apply_network_piece_to_tile", map_data().get_tile_at_grid(Vector2i(cells[2])), pipe)), "D: Rohr (Netzwerk) im Laden frei")
	var cliff := {"type_id": "cliff_straight_se", "rotation_degrees": 0.0}
	check(not bool(editor.call("_apply_network_piece_to_tile", map_data().get_tile_at_grid(Vector2i(cells[3])), cliff)), "D: Klippenlinie im Laden abgelehnt")
	editor.set("_last_painted_grid", Vector2i(-1, -1))
	brush("e2_kiste", Vector2i(cells[4]))
	editor.set("_last_painted_grid", Vector2i(-1, -1))
	editor.call("_apply_eraser_at_world_position", map_data().get_tile_at_grid(Vector2i(cells[4])).world_position)
	editor.call("commit_undo_transaction")
	check(obj(Vector2i(cells[4])).is_empty() and not prop_of(sid).is_empty(), "D: Radierer im Innenraum entfernt die Kiste, Laden bleibt")
	# ausserhalb des Ladens bleibt Hoehe frei
	var outside = map_data().get_tile_at_grid(Vector2i(80, 60))
	check(bool(editor.call("_apply_tile_patch", outside, {"height_level": int(outside.height_level) + 1})), "D: Hoehe ausserhalb des Ladens weiter frei")
	editor.call("set_authoring_tool", "select")


# ---------- Teil E: Leistung der Liste ----------

func _check_list_rebuilds() -> void:
	var placed: Dictionary = editor.call("request_building_operation", "place", {"asset_id": "polisa_laden_technik", "grid": Vector2i(30, 55), "scale": 1.0, "rotation_degrees": 0.0})
	var sid := String(placed.get("building_id", ""))
	var edge_grid := Vector2i(-1, -1)
	for g in wall_cells(sid):
		if obj(g).is_empty():
			edge_grid = g
			break
	var before := rebuilds()
	editor.call("set_palette_type_for_authoring", "station_container_wide")
	for i in range(20):
		editor.set("_last_painted_grid", Vector2i(-1, -1))
		editor.call("_apply_brush_at_world_position", map_data().get_tile_at_grid(edge_grid).world_position)
	editor.call("commit_undo_transaction")
	check(before >= 0 and rebuilds() == before and feedback().contains("Belegtes"), "E: 20 abgelehnte Pinselstriche auf dem Rand bauen die Liste nicht neu (%d -> %d)" % [before, rebuilds()])
	editor.call("select_building_by_id", sid)
	await process_frame
	var selection: Array = editor.call("_explicit_terrain_selection")
	check(selection.size() <= 1, "E: Gelaendeauswahl bei gewaehltem Laden ist hoechstens ein Feld (%d)" % selection.size())


func _run() -> void:
	root.size = Vector2i(1600, 900)
	_check_geometry()
	var path: String = "user://ed5_nacharbeit_%d/map.json" % OS.get_process_id()
	var map = MAP.create_empty("ED5 Nacharbeit", Vector2i(90, 70), Vector2.ZERO, 64, 32, 3, "hex_axial_v1")
	for tile in map.get_tiles():
		tile.edge_type = "none"
	map.set_terrain_visual_theme_id("frontier_illustrated_v1")
	map.save_to_file(path)
	editor = EDITOR.instantiate()
	editor.set("map_file_path", path)
	root.add_child(editor)
	await process_frame
	await _check_trapped_objects()
	editor.call("_load_map", path)
	await process_frame
	await _check_building_list()
	editor.call("_load_map", path)
	await process_frame
	await _check_height_inside()
	editor.call("_load_map", path)
	await process_frame
	await _check_list_rebuilds()
	# Kartenwechsel: Liste und Auswahl folgen der neuen Karte
	var other: String = "user://ed5_nacharbeit_%d/other.json" % OS.get_process_id()
	MAP.create_empty("Andere", Vector2i(30, 30), Vector2.ZERO, 64, 32, 3, "hex_axial_v1").save_to_file(other)
	editor.call("_load_map", other)
	await process_frame
	check(list_ids().is_empty() and String(editor.call("_building_id_at_selected")).is_empty(), "C: nach Kartenwechsel leere Liste, keine Gebaeudeauswahl (%s)" % str(list_ids()))
	editor.queue_free()
	await process_frame
	print("EDITOR_ED5_NACHARBEIT passed=%d failed=%d" % [passed, failed])
	quit(1 if failed else 0)

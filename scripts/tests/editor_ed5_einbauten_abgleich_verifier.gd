extends SceneTree
## ED5 Folgeauftrag (05.12.2026): Editor und Einsatz sind sich bei den fuenf begehbaren Polisa-Laeden Feld fuer Feld einig.
## Einsatz = echter Ladeweg ins TerrainRegistry (outpost_structure_blocking.apply_to_registry -> gebaeude_innenraum Wandmodus)
## auf einer Probekarte ohne andere Sperren; gesperrt = nicht begehbar im Registry.
## Editor = building_layout_authoring.id_at_grid (Feld gehoert dem Laden) auf derselben Karte und demselben Gebaeudeplan.
## Laeden je Drehung 0..330 in 30-Grad-Schritten und Massstab 0,75 / 1,0 / 1,25 / 1,5.
## Dazu: Zugangswarnung des Editors, wenn der Einsatz keine freie Tuer hat (Massstab 0,5 je nach Drehung).
const AUTHORING: GDScript = preload("res://scripts/editor/building_layout_authoring.gd")
const BLOCKING: GDScript = preload("res://scripts/terrain/outpost_structure_blocking.gd")
const INNENRAUM: GDScript = preload("res://scripts/terrain/gebaeude_innenraum.gd")
const REGISTRY: GDScript = preload("res://scripts/terrain/terrain_registry.gd")
const MAP_DATA: GDScript = preload("res://scripts/terrain/terrain_map_data.gd")
const HEX: GDScript = preload("res://scripts/terrain/hex_grid.gd")
const EDITOR = preload("res://scenes/editor/map_editor.tscn")
const CATALOG: GDScript = preload("res://scripts/terrain/terrain_tile_catalog.gd")
const SHOPS: PackedStringArray = ["polisa_laden_infanterie", "polisa_laden_ruestung", "polisa_laden_technik", "polisa_laden_versorgung", "polisa_laden_fracht"]
const SCALES: Array = [0.75, 1.0, 1.25, 1.5]
var passed := 0
var failed := 0


func _init() -> void:
	call_deferred("_run")


func check(value: bool, label: String) -> void:
	if value:
		passed += 1
	else:
		failed += 1
	print("PASS: " if value else "FAIL: ", label)


func _probe_map(radius: float):
	var tiles: Array = []
	var rows: int = ceili(radius / 0.866) + 1
	for r in range(-rows, rows + 1):
		for q in range(-2 * rows, 2 * rows + 1):
			if HEX.axial_to_plane(Vector2(q, r)).length() <= radius:
				tiles.append({"grid_position": {"x": q, "y": r}, "type_id": "ground_flat", "walkable": true, "blocks_los": false, "cover_value": 0,
					"height_level": 0, "surface_type": "road", "edge_type": "none", "object_height": 0})
	return MAP_DATA.load_from_dictionary({"map_name": "einbauten_probe", "grid_topology": HEX.TOPOLOGY_ID, "grid_size": {"x": 2 * rows + 1, "y": 2 * rows + 1},
		"tile_size": {"half_width": 64.0, "half_height": 32.0}, "grid_origin": {"x": 0.0, "y": 0.0}, "tiles": tiles}, "res://einbauten_probe.json")


## Setzt den Laden ueber den Gebaeudeplan des Editors, liefert {map, id, prop} oder {} bei Ablehnung.
func _place(asset_id: String, rot: float, scale_value: float) -> Dictionary:
	var map = _probe_map(8.3 * 1.415 * scale_value + 4.0)
	var plan: Dictionary = AUTHORING.plan(map, "place", {"asset_id": asset_id, "grid": Vector2i(0, 0), "scale": scale_value, "rotation_degrees": rot})
	if not bool(plan.get("ok", false)):
		return {}
	AUTHORING.apply(map, plan)
	var prop: Dictionary = {}
	for p in Array(map.get_place_presentation().get("props", [])):
		if String(Dictionary(p).get("building_id", "")) == String(plan.building_id):
			prop = p
	return {"map": map, "id": String(plan.building_id), "prop": prop}


func _runtime_blocked(map) -> Dictionary:
	var registry = REGISTRY.new()
	registry.call("configure_iso_grid", map.get_grid_origin(), 64.0, 32.0, HEX.TOPOLOGY_ID)
	for tile in map.get_tiles():
		registry.call("register_tile", tile)
	BLOCKING.apply_to_registry(map, registry)
	var blocked: Dictionary = {}
	for tile in map.get_tiles():
		var grid: Vector2i = tile.grid_position
		if not bool(registry.call("is_walkable", grid)):
			blocked[grid] = true
	registry.free()
	return blocked


func _check_agreement() -> void:
	var worst := 0
	for asset_id in SHOPS:
		for scale_value in SCALES:
			for step in range(12):
				var rot := 30.0 * float(step)
				var label := "%s %d Grad x%.2f" % [asset_id, int(rot), scale_value]
				var placed: Dictionary = _place(asset_id, rot, scale_value)
				if placed.is_empty():
					check(false, "%s: Laden gesetzt" % label)
					continue
				var map = placed.map
				var runtime: Dictionary = _runtime_blocked(map)
				var only_editor: Array = []
				var only_runtime: Array = []
				for tile in map.get_tiles():
					var grid: Vector2i = tile.grid_position
					var editor_owned: bool = String(AUTHORING.id_at_grid(map, grid)) == String(placed.id)
					if editor_owned and not runtime.has(grid):
						only_editor.append(grid)
					elif runtime.has(grid) and not editor_owned:
						only_runtime.append(grid)
				worst = maxi(worst, only_editor.size() + only_runtime.size())
				check(only_editor.is_empty() and only_runtime.is_empty() and runtime.size() > 0, "%s: Editor = Einsatz (%d gesperrt; nur Editor %d, nur Einsatz %d%s)" % [label, runtime.size(), only_editor.size(), only_runtime.size(), "" if only_runtime.is_empty() else (" z. B. " + str(only_runtime[0]))])
	print("INFO groesste Abweichung je Stellung: %d Felder" % worst)
	# Zwischenschritte des Editors (15 Grad) bei Massstab 1,0; dazu: alle Sperrfelder liegen in reserved_grids (Hoehensperre und
	# Gebaeudeauswahl der Karte decken sie damit ab).
	for asset_id in SHOPS:
		var outside := 0
		var mismatch := 0
		for step in range(12):
			var rot := 30.0 * float(step) + 15.0
			var placed: Dictionary = _place(asset_id, rot, 1.0)
			var map = placed.map
			var runtime: Dictionary = _runtime_blocked(map)
			var reserved: Dictionary = {}
			for cell in Array(placed.prop.reserved_grids):
				reserved[Vector2i(int(cell[0]), int(cell[1]))] = true
			for tile in map.get_tiles():
				var grid: Vector2i = tile.grid_position
				if (String(AUTHORING.id_at_grid(map, grid)) == String(placed.id)) != runtime.has(grid):
					mismatch += 1
				if runtime.has(grid) and not reserved.has(grid):
					outside += 1
		check(mismatch == 0 and outside == 0, "%s 15..345 Grad x1.00: Editor = Einsatz, alle Sperrfelder in reserved_grids (Abweichungen %d, ausserhalb %d)" % [asset_id, mismatch, outside])


## Laeden ohne Wandmodus bleiben bei der bisherigen Editorregel: dasselbe Requisit ohne Modellpfad.
func _check_fallback_unchanged() -> void:
	var placed: Dictionary = _place("polisa_laden_versorgung", 30.0, 1.0)
	var map = placed.map
	var prop: Dictionary = Dictionary(placed.prop).duplicate(true)
	prop.erase("path")
	var presentation: Dictionary = map.get_place_presentation().duplicate(true)
	presentation.props = [prop]
	map.set_place_presentation(presentation)
	var owned := 0
	var expected := 0
	for cell in Array(prop.reserved_grids):
		var grid := Vector2i(int(cell[0]), int(cell[1]))
		if String(AUTHORING.id_at_grid(map, grid)) == String(placed.id):
			owned += 1
		var inner: PackedVector2Array = Geometry2D.offset_polygon(AUTHORING.hull(prop), -0.5, Geometry2D.JOIN_MITER)[0]
		var inside := true
		for corner in HEX.corners(AUTHORING.plane(map, grid)):
			if not Geometry2D.is_point_in_polygon(corner, inner):
				inside = false
		if inside == false or grid == AUTHORING.anchor_grid(map, prop):
			expected += 1
	check(owned == expected and owned > 0, "Ohne Wandmodus-Eintrag (Requisit ohne Pfad) gilt die bisherige Editorregel (%d/%d)" % [owned, expected])


## Zusatz: der Editor meldet, wenn der Einsatz keinen freien Zugang hat.
func _check_access_warning() -> void:
	var closed_case: Dictionary = {}
	for asset_id in SHOPS:
		for step in range(12):
			var placed: Dictionary = _place(asset_id, 30.0 * float(step), 0.5)
			if placed.is_empty():
				continue
			var c: Dictionary = INNENRAUM.cells({"entry": INNENRAUM.entry_for_model(String(placed.prop.path)), "center": Vector2(float(placed.prop.center[0]), float(placed.prop.center[1])), "scale": 0.5, "rotation_deg": 30.0 * float(step)}, BLOCKING.cell_size())
			if Array(c.door).is_empty():
				closed_case = {"asset_id": asset_id, "rot": 30.0 * float(step)}
				break
		if not closed_case.is_empty():
			break
	check(not closed_case.is_empty(), "Zusatz: es gibt bei Massstab 0,5 eine Stellung ohne freie Tuer (%s)" % str(closed_case))
	if closed_case.is_empty():
		return
	var path: String = "user://ed5_einbauten_%d/map.json" % OS.get_process_id()
	var map = MAP_DATA.create_empty("Einbauten", Vector2i(90, 70), Vector2.ZERO, 64, 32, 3, "hex_axial_v1")
	for tile in map.get_tiles():
		tile.edge_type = "none"
	map.save_to_file(path)
	var editor = EDITOR.instantiate()
	editor.set("map_file_path", path)
	root.add_child(editor)
	await process_frame
	var shop: Dictionary = editor.call("request_building_operation", "place", {"asset_id": closed_case.asset_id, "grid": Vector2i(40, 35), "scale": 0.5, "rotation_degrees": closed_case.rot})
	var text := String(editor.get("_building_feedback_text"))
	check(bool(shop.get("ok", false)) and text.contains("in dieser Stellung von außen nicht begehbar") and text.contains(String(shop.get("building_id", "?"))) and not text.contains("bei diesem Maßstab"), "Zusatz: Setzen ohne freie Tuer meldet fehlenden Zugang mit Ladennamen (%s)" % text)
	var scaled: bool = editor.call("set_selected_object_scale", 1.0)
	text = String(editor.get("_building_feedback_text"))
	check(scaled and not text.contains("nicht begehbar"), "Zusatz: bei Massstab 1,0 keine Zugangswarnung (%s)" % text)
	editor.queue_free()
	await process_frame


## ---------- Nacharbeit (05.12.2026): Zugang wie im Einsatz, Hand-Orakel ----------

## Einsatz-Wahrheit: Innenfelder des Ladens, die man im TerrainRegistry (echter Ladeweg, Nachbarn ueber
## get_legal_hex_neighbors) von einem Feld am Kartenrand aus erreicht.
func _runtime_reachable_inner(map, prop: Dictionary) -> int:
	var registry = REGISTRY.new()
	registry.call("configure_iso_grid", map.get_grid_origin(), 64.0, 32.0, HEX.TOPOLOGY_ID)
	var far: Vector2i = Vector2i.ZERO
	var far_distance := -1.0
	for tile in map.get_tiles():
		registry.call("register_tile", tile)
		var d: float = HEX.axial_to_plane(Vector2(tile.grid_position)).length()
		if d > far_distance and bool(tile.walkable):
			far_distance = d
			far = tile.grid_position
	BLOCKING.apply_to_registry(map, registry)
	var inner: Dictionary = {}
	for grid in Array(INNENRAUM.wall_mode_cells_for_prop(prop, BLOCKING.cell_size()).get("inner", [])):
		inner[grid] = true
	var seen: Dictionary = {far: true}
	var queue: Array[Vector2i] = [far]
	var head := 0
	var reached := 0
	while head < queue.size():
		var grid: Vector2i = queue[head]
		head += 1
		if inner.has(grid):
			reached += 1
		for next in registry.call("get_legal_hex_neighbors", grid):
			if not seen.has(next):
				seen[next] = true
				queue.append(next)
	registry.free()
	return reached


func _closed_in_editor(map, building_id: String) -> bool:
	return Array(AUTHORING.closed_shops(map)).has(building_id)


func _place_on(map, asset_id: String, grid: Vector2i, rot: float, scale_value: float) -> Dictionary:
	var plan: Dictionary = AUTHORING.plan(map, "place", {"asset_id": asset_id, "grid": grid, "scale": scale_value, "rotation_degrees": rot})
	if not bool(plan.get("ok", false)):
		return {}
	AUTHORING.apply(map, plan)
	for p in Array(map.get_place_presentation().get("props", [])):
		if String(Dictionary(p).get("building_id", "")) == String(plan.building_id):
			return p
	return {}


## Zugangsurteil des Editors = Einsatz (kein Innenfeld von aussen erreichbar), auch bei kleinen Massstaeben.
func _check_access_agreement() -> void:
	var poses := 0
	var closed := 0
	var door_no_inner := 0
	var mismatch: Array = []
	for asset_id in SHOPS:
		for scale_value in [0.3, 0.35, 0.4, 0.45, 0.5, 0.55, 0.6, 0.65, 0.7, 0.75, 1.0]:
			for step in range(24):
				var rot := 15.0 * float(step)
				var placed: Dictionary = _place(asset_id, rot, scale_value)
				if placed.is_empty():
					continue
				poses += 1
				var runtime_closed: bool = _runtime_reachable_inner(placed.map, placed.prop) == 0
				var c: Dictionary = INNENRAUM.wall_mode_cells_for_prop(placed.prop, BLOCKING.cell_size())
				if Array(c.inner).is_empty() and not Array(c.door).is_empty():
					door_no_inner += 1
				if runtime_closed:
					closed += 1
				if runtime_closed != _closed_in_editor(placed.map, String(placed.id)):
					mismatch.append("%s %d Grad x%.2f (Einsatz zu %s)" % [asset_id, int(rot), scale_value, runtime_closed])
	check(mismatch.is_empty() and closed > 0, "Zugang: Editor meldet genau die Stellungen ohne erreichbares Innenfeld (%d Stellungen, %d zu, davon Tuer ohne Innenfeld %d; Abweichungen %d %s)" % [poses, closed, door_no_inner, mismatch.size(), str(mismatch.slice(0, 3))])


func _check_access_cases() -> void:
	var catalog = CATALOG.call("load_from_file")
	# Versorgung (Tuer +x) und Fracht (Tuer -x), Mitten 17 Felder auseinander
	var map = _probe_map(32.0)
	var versorgung: Dictionary = _place_on(map, "polisa_laden_versorgung", Vector2i(0, 0), 0.0, 1.0)
	var fracht: Dictionary = _place_on(map, "polisa_laden_fracht", Vector2i(17, 0), 0.0, 1.0)
	for prop in [versorgung, fracht]:
		var reach: int = _runtime_reachable_inner(map, prop)
		check((reach == 0) == _closed_in_editor(map, String(prop.building_id)), "Zugang Versorgung/Fracht 17 Felder: %s Editor = Einsatz (erreichbar %d)" % [prop.building_id, reach])
	check(_closed_in_editor(map, String(versorgung.building_id)), "Zugang: Fracht-Wand vor der Versorgungstuer wird gemeldet")
	# Ruestung und Infanterie bei 45 Grad, Abstand (9,9)
	map = _probe_map(34.0)
	var ruestung: Dictionary = _place_on(map, "polisa_laden_ruestung", Vector2i(0, 0), 45.0, 1.0)
	var infanterie: Dictionary = _place_on(map, "polisa_laden_infanterie", Vector2i(9, 9), 45.0, 1.0)
	var any_closed := false
	for prop in [ruestung, infanterie]:
		var reach: int = _runtime_reachable_inner(map, prop)
		any_closed = any_closed or reach == 0
		check((reach == 0) == _closed_in_editor(map, String(prop.building_id)), "Zugang Ruestung/Infanterie 45 Grad (9,9): %s Editor = Einsatz (erreichbar %d)" % [prop.building_id, reach])
	check(any_closed, "Zugang: bei Ruestung/Infanterie 45 Grad (9,9) ist ein Laden zu")
	# Alle Tuerfelder mit Kisten belegt (Karte von frueher) und alle Tuerfelder unbegehbar
	for mode in ["Kisten", "unbegehbar"]:
		map = _probe_map(16.0)
		var prop: Dictionary = _place_on(map, "polisa_laden_versorgung", Vector2i(0, 0), 0.0, 1.0)
		for grid in Array(INNENRAUM.wall_mode_cells_for_prop(prop, BLOCKING.cell_size()).door):
			var tile = map.get_tile_at_grid(grid)
			if mode == "Kisten":
				catalog.apply_type_to_tile(tile, "e2_kiste")
			else:
				tile.walkable = false
		var reach: int = _runtime_reachable_inner(map, prop)
		check(reach == 0 and _closed_in_editor(map, String(prop.building_id)), "Zugang: Tuer ganz %s -> Einsatz zu (erreichbar %d), Editor meldet" % [mode, reach])
	# Gegenprobe: freier Laden ist offen
	map = _probe_map(16.0)
	var open_prop: Dictionary = _place_on(map, "polisa_laden_versorgung", Vector2i(0, 0), 0.0, 1.0)
	check(_runtime_reachable_inner(map, open_prop) > 100 and not _closed_in_editor(map, String(open_prop.building_id)), "Zugang: freier Laden ist offen und wird nicht gemeldet")


## Hand-Orakel (nicht aus cells()): Versorgung bei 0 Grad, Massstab 1,0, Mitte (0,0). Maße aus gebaeude_innenraum.json:
## Grundflaeche -8..8, Wand 0,5 dick (Band 7,75..8,25 um jede Seite), Tuer an x=+8, Breite 3,96 (Luecke |z| < 1,98),
## Tuerzone |x-8| <= 0,25 + 1 = 1,25. Sechseck spitz oben, Radius 0,577, halbe Breite 0,5; Ebene = (q + r/2, r * 0,866).
## Tuerfelder: Reihe 0: x = 7, 8, 9 -> (7,0) (8,0) (9,0); Reihe +-1 (y +-0,866, Sechseck bis 1,443 < 1,98): x = 7,5 und 8,5
## -> (7,1) (8,1) (8,-1) (9,-1); Reihe +-2 (y +-1,732, Spitze bei 2,309): x = 7 und 9 ragen nicht ins Band (6,5..7,5 bzw.
## 8,5..9,5), x = 8 schon (Spitze ueber 1,98 im Band) -> Tuer (6,2) (8,2) (8,-2) (10,-2), Wand (7,2) (9,-2). Zusammen 11.
## Innen: (0,0) und (2,0) liegen fern von allen Einbauten. Wand oben: (4,-9) = Ebene (-0,5, -7,79), im Band -8,25..-7,75.
## Einbauten: (-5,0) = Ebene (-5, 0) im Staender [-7,5..-3,4] x [-0,9..0,7], mehr als 2 von jeder Wand; (0,5) = Ebene
## (2,5, 4,33) in der Theke [0,3..5,1] x [3,5..4,9].
## Wandzahl: unabhaengig nachgerechnet aus den von Hand ausgeschriebenen Rechtecken (vier Baender mit Tuerluecke, vier
## Einbauten) gegen jedes Sechseck; Erwartung fest eingetragen.
const HAND_DOOR: Array[Vector2i] = [Vector2i(7, 0), Vector2i(8, 0), Vector2i(9, 0), Vector2i(7, 1), Vector2i(8, 1), Vector2i(8, -1), Vector2i(9, -1), Vector2i(6, 2), Vector2i(8, 2), Vector2i(8, -2), Vector2i(10, -2)]
const HAND_WALL_COUNT := 160


func _check_hand_oracle() -> void:
	var map = _probe_map(16.0)
	var prop: Dictionary = _place_on(map, "polisa_laden_versorgung", Vector2i(0, 0), 0.0, 1.0)
	var c: Dictionary = INNENRAUM.wall_mode_cells_for_prop(prop, BLOCKING.cell_size())
	var door: Array = Array(c.door)
	var same_door: bool = door.size() == HAND_DOOR.size()
	for grid in HAND_DOOR:
		same_door = same_door and door.has(grid)
	check(same_door, "Hand-Orakel Versorgung 0 Grad: genau die 11 hergeleiteten Tuerfelder (%d: %s)" % [door.size(), str(door)])
	var owned := func(grid: Vector2i) -> bool: return String(AUTHORING.id_at_grid(map, grid)) == String(prop.building_id)
	var named := {Vector2i(0, 0): false, Vector2i(2, 0): false, Vector2i(4, -9): true, Vector2i(-5, 0): true, Vector2i(0, 5): true, Vector2i(7, 2): true, Vector2i(9, -2): true}
	for grid in HAND_DOOR:
		named[grid] = false
	var wrong: Array = []
	for grid in named:
		if bool(owned.call(grid)) != bool(named[grid]):
			wrong.append(grid)
	check(wrong.is_empty(), "Hand-Orakel: Editor sperrt Wand (4,-9), Einbauten (-5,0) (0,5), Tuerkanten (7,2) (9,-2); frei sind Innen (0,0) (2,0) und alle Tuerfelder (falsch %s)" % str(wrong))
	var rects: Array = [
		Rect2(Vector2(-8.25, -8.25), Vector2(16.5, 0.5)), Rect2(Vector2(-8.25, 7.75), Vector2(16.5, 0.5)),
		Rect2(Vector2(-8.25, -8.25), Vector2(0.5, 16.5)),
		Rect2(Vector2(7.75, -8.25), Vector2(0.5, 8.25 - 1.98)), Rect2(Vector2(7.75, 1.98), Vector2(0.5, 8.25 - 1.98)),
		Rect2(Vector2(-7.5, -7.5), Vector2(4.1, 1.5)), Rect2(Vector2(-1.1, -7.2), Vector2(3.8, 0.4)),
		Rect2(Vector2(-7.5, -0.9), Vector2(4.1, 1.6)), Rect2(Vector2(0.3, 3.5), Vector2(4.8, 1.4))]
	var hand_wall: Dictionary = {}
	for tile in map.get_tiles():
		var hex: PackedVector2Array = HEX.corners(HEX.axial_to_plane(Vector2(tile.grid_position)))
		for r in rects:
			var rr: Rect2 = r
			var poly := PackedVector2Array([rr.position, Vector2(rr.end.x, rr.position.y), rr.end, Vector2(rr.position.x, rr.end.y)])
			var area := 0.0
			for piece in Geometry2D.intersect_polygons(hex, poly):
				var a := 0.0
				for i in range(piece.size()):
					a += piece[i].cross(piece[(i + 1) % piece.size()])
				area += absf(a) * 0.5
			if area > 0.000001:
				hand_wall[Vector2i(tile.grid_position)] = true
				break
	var editor_wall := 0
	var differ := 0
	for tile in map.get_tiles():
		var grid: Vector2i = tile.grid_position
		if bool(owned.call(grid)):
			editor_wall += 1
		if bool(owned.call(grid)) != hand_wall.has(grid):
			differ += 1
	check(hand_wall.size() == HAND_WALL_COUNT and editor_wall == HAND_WALL_COUNT and differ == 0, "Hand-Orakel: %d gesperrte Felder aus Hand-Rechtecken, Editor %d, Abweichungen %d (erwartet %d)" % [hand_wall.size(), editor_wall, differ, HAND_WALL_COUNT])


func _run() -> void:
	_check_agreement()
	_check_fallback_unchanged()
	_check_hand_oracle()
	_check_access_agreement()
	_check_access_cases()
	await _check_access_warning()
	print("EDITOR_ED5_EINBAUTEN passed=%d failed=%d" % [passed, failed])
	quit(1 if failed else 0)

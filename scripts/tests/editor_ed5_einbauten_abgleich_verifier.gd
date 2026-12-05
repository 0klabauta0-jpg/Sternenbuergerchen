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
	check(bool(shop.get("ok", false)) and text.contains("keinen begehbaren Zugang"), "Zusatz: Setzen ohne freie Tuer meldet fehlenden Zugang (%s)" % text)
	var scaled: bool = editor.call("set_selected_object_scale", 1.0)
	text = String(editor.get("_building_feedback_text"))
	check(scaled and not text.contains("keinen begehbaren Zugang"), "Zusatz: bei Massstab 1,0 keine Zugangswarnung (%s)" % text)
	editor.queue_free()
	await process_frame


func _run() -> void:
	_check_agreement()
	_check_fallback_unchanged()
	await _check_access_warning()
	print("EDITOR_ED5_EINBAUTEN passed=%d failed=%d" % [passed, failed])
	quit(1 if failed else 0)

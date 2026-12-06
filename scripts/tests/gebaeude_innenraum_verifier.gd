extends SceneTree
## N3 (29.11.2026): begehbare Gebaeude auf den Einsatzkarten (Lager & Werkstatt, Home-Pod; gebaeude_innenraum.gd).
## Echter Ladeweg wie outpost_blocking_verifier (MissionTestSetup, Registry, Sperre vor prepare_spatial_queries). Je Gebaeude:
##  1. Wandfelder gesperrt (Weg und Sicht), Tuer- und Innenfelder begehbar und sichtfrei, mindestens ein Innenfeld
##  2. Weg von draussen hinein: GDScript-Wegsuche und (wenn geladen) native Wegsuche kommen im Innenfeld an
##  3. Sicht: von der Seite durch die Wand geblockt, von vor der Tuer hinein frei
##  4. Alle Marken bleiben erreichbar (ab spawn_alpha), das Innere ist erreichbar
##  4b. Bunker mit door_locked: Innenraum offen, Tuer zu, Inneres nicht erreichbar (Bunker P1, 06.12.2026)
##  5. Gebaeude ohne Innenleben (Templer-Posten, Labor, Farm) haben interior=false (nur Haken)
const INNENRAUM: GDScript = preload("res://scripts/terrain/gebaeude_innenraum.gd")
const BLOCKING: GDScript = preload("res://scripts/terrain/outpost_structure_blocking.gd")
const REGISTRY: GDScript = preload("res://scripts/terrain/terrain_registry.gd")
const UNIT_REGISTRY: GDScript = preload("res://scripts/registries/unit_registry.gd")
const SIMULATION: GDScript = preload("res://scripts/core/simulation_root.gd")
const PATHFINDER: GDScript = preload("res://scripts/terrain/terrain_pathfinder.gd")
const LOS_SYSTEM: GDScript = preload("res://scripts/core/los_system.gd")
const HEX: GDScript = preload("res://scripts/terrain/hex_grid.gd")
const MAPS: PackedStringArray = ["res://maps/satellite_crash_site.json", "res://maps/windbruch_outpost.json", "res://maps/trade_outpost.json", "res://maps/fortified_outpost.json", "res://maps/Ground_Mission02_128x128.json"]
const NONE := Vector2i(2147483647, 2147483647)
## ED5 Option 3 (05.12.2026): die fuenf begehbaren Polisa-Laeden. Erwartung aus dem Modell, nicht aus dem Datensatz:
## Tuerseite und Raummass aus art/polisa_bausteine_20261201/manifest.json (Zuordnung ueber source_model im Gebaeudekatalog),
## Koerper aus den Dreiecken der geladenen Szene (Hoehenraster). Gesetzt ueber den Gebaeudeplan des Editors.
const AUTHORING: GDScript = preload("res://scripts/editor/building_layout_authoring.gd")
const MAP_DATA: GDScript = preload("res://scripts/terrain/terrain_map_data.gd")
const SHOPS: PackedStringArray = ["polisa_laden_infanterie", "polisa_laden_ruestung", "polisa_laden_technik", "polisa_laden_versorgung", "polisa_laden_fracht"]
const SHOP_MANIFEST := "res://art/polisa_bausteine_20261201/manifest.json"
## Stellungen (Editor: 15-Grad-Schritte, Massstab 0,25..2,5): alle 24 Drehungen bei 1,0; bei 0,5/0,75/1,024/1,5/2,5 je
## 30/60/120/150 Grad (Wandnormale parallel zu einer Sechseckrichtung: dort hing die alte Mitten-Regel an Rundung)
const SHOP_SCALES: Array = [0.5, 0.75, 1.024, 1.5, 2.5]
const SHOP_SCALE_ROTATIONS: Array = [30.0, 60.0, 120.0, 150.0]
## Koerper-Abgleich mit Toleranz: Raster 0,1 plus Rand der Dreiecks-Huellquader; gemessene Einbauten sind auf 0,1 gerundet
const BODY_TOLERANCE := 0.15
## Orakel 4 (gesperrt ohne Koerper) mit 0,25: das Wandband im Datensatz ist ein Rechteck ab 7,75, die Pfostenkante im
## Modell ist abgestuft (Leiste ab 7,8, Rahmen ab 7,9) plus Raster 0,1
const FREE_TOLERANCE := 0.25
const RASTER_STEP := 0.1
const RASTER_LO := -8.6
const RASTER_N := 172
const BODY_HEIGHT := 0.3


class MissionLoadProbe:
	extends "res://scripts/tests/mission_test_setup.gd"

	func _ready() -> void:
		pass

	func _build_runtime_unit_paths() -> Array:
		return []

	func _build_unit_loadout_modifiers() -> void:
		pass

	func _setup_objective_status(_simulation_root: Node, _objective_marker: Marker2D) -> void:
		pass

	func _setup_respawn_manager(_spawn_alpha: Marker2D, _spawn_bravo: Marker2D) -> void:
		pass

	func _setup_enemy_waves(_enemy_units: Array) -> void:
		pass

	func _ensure_primary_3d_view(_unit_nodes: Array) -> void:
		pass

	func _initialize_fog_of_war(_unit_nodes: Array, _registry) -> void:
		pass


var _passed := 0
var _failed := 0
var _buildings_checked := 0
var _closed := 0
var _locked := 0
## Feldgroesse einmal gelesen (BLOCKING.cell_size() liest bei jedem Aufruf die Zuordnungsdatei)
var _cell_size := 0.0


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, label: String) -> void:
	if condition:
		_passed += 1
		print("PASS: ", label)
	else:
		_failed += 1
		print("FAIL: ", label)


func _run() -> void:
	for entry_variant in Array(INNENRAUM.load_config().get("entries", [])):
		var entry: Dictionary = entry_variant
		var id: String = String(entry.get("id", ""))
		if id in ["templer_posten", "shady_lab", "muellers_farm"]:
			_check(not bool(entry.get("interior", true)), "%s: ohne Innenleben, bleibt gesperrt (Haken interior=false)" % id)
	print("INFO: native Erweiterung ", "vorhanden" if ClassDB.class_exists("NativeNavigationKernel") else "nicht geladen")
	for map_path in MAPS:
		await _check_map(map_path)
	_check(_buildings_checked >= 10, "begehbare Gebaeude auf den Einsatzkarten geprueft: %d (zu, weil der Zugang versperrt ist: %d; Tuer verschlossen: %d)" % [_buildings_checked, _closed, _locked])
	_check_shops()
	print("GEBAEUDE_INNENRAUM passed=%d failed=%d" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _control_registry(map_data) -> Node:
	var registry = REGISTRY.new()
	var tile_size: Dictionary = map_data.call("get_tile_size")
	registry.call("configure_iso_grid", map_data.call("get_grid_origin"), float(tile_size.get("half_width", 64.0)), float(tile_size.get("half_height", 32.0)), String(map_data.call("get_grid_topology")))
	for tile in map_data.call("get_tiles"):
		registry.call("register_tile", tile)
	registry.call("prepare_spatial_queries")
	return registry


func _cs() -> float:
	if _cell_size <= 0.0:
		_cell_size = BLOCKING.cell_size()
	return _cell_size


func _cell_of(plane: Vector2) -> Vector2i:
	return HEX.round_axial(HEX.plane_to_axial(plane / _cs()))


func _search(simulation, registry, from_cell: Vector2i, to_cell: Vector2i, native: bool) -> Dictionary:
	simulation.set("native_navigation_enabled", native)
	var oracle = PATHFINDER.new()
	var search = simulation.call("create_regional_navigation_search", from_cell, to_cell, registry, {})
	var guard := 0
	while not search.finished and guard < 100000:
		search.advance(oracle, registry, 64)
		guard += 1
	return {"path": Array(search.path), "backend": String(Dictionary(simulation.call("get_navigation_backend_debug_snapshot")).get("last_backend", ""))}


func _reachable(registry, start_cell: Vector2i) -> Dictionary:
	var seen: Dictionary = {start_cell: true}
	var queue: Array[Vector2i] = [start_cell]
	var head := 0
	while head < queue.size():
		var cell: Vector2i = queue[head]
		head += 1
		for next in registry.call("get_legal_hex_neighbors", cell):
			if not seen.has(next):
				seen[next] = true
				queue.append(next)
	return seen


func _check_map(map_path: String) -> void:
	var name := map_path.get_file().get_basename()
	var fixture := Node.new()
	root.add_child(fixture)
	var registry = REGISTRY.new()
	registry.name = "TerrainRegistry"
	fixture.add_child(registry)
	var units = UNIT_REGISTRY.new()
	units.name = "UnitRegistry"
	fixture.add_child(units)
	var simulation = SIMULATION.new()
	simulation.name = "SimulationRoot"
	simulation.terrain_registry_path = NodePath("../TerrainRegistry")
	simulation.unit_registry_path = NodePath("../UnitRegistry")
	fixture.add_child(simulation)
	simulation.set_physics_process(false)
	simulation.set_process(false)
	var setup := MissionLoadProbe.new()
	setup.name = "MissionSetup"
	setup.terrain_registry_path = NodePath("../TerrainRegistry")
	setup.simulation_root_path = NodePath("../SimulationRoot")
	setup.map_file_path = map_path
	setup.defer_friendly_runtime_activation = true
	fixture.add_child(setup)
	setup.set_process(false)
	var leader := Node.new()
	fixture.add_child(leader)
	var leaders := Node.new()
	fixture.add_child(leaders)
	setup.call("_finish_ready_after_scenario_loaded", leader, units, leaders, simulation)
	var map_data = setup.get("_loaded_terrain_map_data")
	if map_data == null:
		_check(false, "%s: Karte geladen" % name)
		fixture.free()
		return
	var control = _control_registry(map_data)
	fixture.add_child(control)
	var los = LOS_SYSTEM.new()
	var report: Dictionary = BLOCKING.apply_to_registry(map_data, registry)
	var interiors: Dictionary = report.get("innenraum", {})
	var changed_again := 0
	for key in interiors:
		changed_again += int(Dictionary(interiors[key]).get("changed", 0))
	_check(changed_again == 0, "%s: zweites Anwenden aendert nichts (%d)" % [name, changed_again])
	var start_cell: Vector2i = control.call("world_to_grid", map_data.call("get_marker_position", "spawn_alpha"))
	var reach_after: Dictionary = _reachable(registry, start_cell)
	var reach_before: Dictionary = _reachable(control, start_cell)
	var lost_markers: PackedStringArray = []
	for marker_id in map_data.call("get_marker_ids"):
		var cell: Vector2i = control.call("world_to_grid", map_data.call("get_marker_position", marker_id))
		if reach_before.has(cell) and not reach_after.has(cell):
			lost_markers.append(String(marker_id))
	_check(lost_markers.is_empty(), "%s: alle vorher erreichbaren Marken bleiben erreichbar (%s)" % [name, ", ".join(lost_markers)])
	print("INFO: %s erreichbare Felder ab spawn_alpha vorher %d nachher %d" % [name, reach_before.size(), reach_after.size()])
	for building_variant in INNENRAUM.buildings(map_data.call("get_place_presentation")):
		var building: Dictionary = building_variant
		if not bool(Dictionary(building.entry).get("interior", false)):
			continue
		_buildings_checked += 1
		var bid := "%s %s" % [name, String(building.id)]
		var c: Dictionary = INNENRAUM.cells(building, BLOCKING.cell_size())
		var walls_ok := 0
		var walls := 0
		var rep: Dictionary = interiors.get(String(building.id), {})
		_check(not rep.is_empty(), "%s: Gebaeude im Registry-Bericht" % bid)
		if rep.has("closed"):
			_closed += 1
			_buildings_checked -= 1
			var unchanged := true
			for grid in c.inner:
				var map_tile = map_data.call("get_tile_at_grid", grid)
				var reg_tile = registry.call("get_tile_at_grid", grid)
				if map_tile != null and reg_tile != null and bool(map_tile.walkable) != bool(reg_tile.walkable):
					unchanged = false
			print("INFO: %s bleibt zu: %s" % [bid, String(rep.closed)])
			print("INFO: %s Innenfelder wie auf der Karte: %s (Nachbargebaeude koennen ihre Wandfelder darueberlegen)" % [bid, str(unchanged)])
			continue
		var inner_cells: Array = Array(rep.get("inner", []))
		var door_cells: Array = Array(rep.get("door", []))
		for grid in Array(rep.get("wall", [])):
			var tile = registry.call("get_tile_at_grid", grid)
			if tile == null:
				continue
			walls += 1
			if not bool(tile.walkable) and bool(tile.blocks_los):
				walls_ok += 1
		_check(walls > 0 and walls_ok == walls, "%s: Wandfelder gesperrt fuer Weg und Sicht (%d von %d)" % [bid, walls_ok, walls])
		# Bunker P1 (06.12.2026): door_locked -> Innenraum offen, Tuer zu, kein Weg hinein (bunker_klippe_verifier prueft den Rest)
		if bool(rep.get("locked", false)):
			_locked += 1
			var inner_open := Array(rep.get("inner", [])).filter(func(g) -> bool: return bool(registry.call("is_walkable", g)) and not bool(registry.call("blocks_los_at_grid", g))).size()
			var door_shut := Array(rep.get("door", [])).filter(func(g) -> bool: return not bool(registry.call("is_walkable", g)) and bool(registry.call("blocks_los_at_grid", g))).size()
			_check(inner_open > 0 and inner_open == Array(rep.get("inner", [])).size() and door_shut == Array(rep.get("door", [])).size() and door_shut > 0, "%s: verschlossen, %d Innenfelder offen, %d Tuerfelder zu" % [bid, inner_open, door_shut])
			_check(not Array(rep.get("inner", [])).any(func(g) -> bool: return reach_after.has(g)), "%s: verschlossen, Inneres ab spawn_alpha nicht erreichbar" % bid)
			continue
		var open_ok := 0
		for grid in inner_cells + door_cells:
			var tile = registry.call("get_tile_at_grid", grid)
			if tile != null and bool(tile.walkable) and not bool(tile.blocks_los):
				open_ok += 1
		_check(not inner_cells.is_empty() and not door_cells.is_empty() and open_ok == inner_cells.size() + door_cells.size(), "%s: %d Innenfelder und %d Tuerfelder begehbar und sichtfrei" % [bid, inner_cells.size(), door_cells.size()])
		if inner_cells.is_empty():
			continue
		# Ziel: Innenfeld naechst der Mitte
		var target: Vector2i = inner_cells[0]
		for grid in inner_cells:
			if (HEX.axial_to_plane(Vector2(grid)) - Vector2(building.center)).length() < (HEX.axial_to_plane(Vector2(target)) - Vector2(building.center)).length():
				target = grid
		# Start draussen vor der Tuer
		var outside := NONE
		for step in range(1, 12):
			var cell: Vector2i = _cell_of(Vector2(c.door_plane) + Vector2(c.door_normal) * (0.5 * float(step)))
			if registry.call("is_walkable", cell) and not inner_cells.has(cell) and not door_cells.has(cell) and not Array(rep.get("access", [])).has(cell):
				outside = cell
				break
		_check(outside != NONE, "%s: freies Feld vor der Tuer %s" % [bid, str(outside)])
		if outside == NONE:
			continue
		if reach_after.has(outside):
			_check(reach_after.has(target), "%s: Inneres ab spawn_alpha erreichbar (%s)" % [bid, str(target)])
		var gd: Dictionary = _search(simulation, registry, outside, target, false)
		_check(gd.backend == "gdscript" and not Array(gd.path).is_empty() and Vector2i(Array(gd.path).back()) == target, "%s: GDScript-Weg von draussen ins Innere (%d Felder)" % [bid, Array(gd.path).size()])
		if ClassDB.class_exists("NativeNavigationKernel"):
			var nv: Dictionary = _search(simulation, registry, outside, target, true)
			_check(nv.backend == "native" and not Array(nv.path).is_empty() and Vector2i(Array(nv.path).back()) == target, "%s: native Wegsuche von draussen ins Innere (%d Felder)" % [bid, Array(nv.path).size()])
		# Sicht durch die Tuer frei: vom Feld vor der Tuer zum Tuerfeld und vom Tuerfeld ins Innenfeld dahinter
		var door_cell: Vector2i = door_cells[0]
		var behind_door: Vector2i = target
		for grid in inner_cells:
			if registry.call("get_legal_hex_neighbors", door_cell).has(grid):
				behind_door = grid
				break
		var front: Vector2i = outside
		for grid in registry.call("get_legal_hex_neighbors", door_cell):
			if not inner_cells.has(grid) and not door_cells.has(grid):
				front = grid
				break
		var door_view: bool = los.has_line_of_sight_with_terrain(registry.call("grid_to_world", front), registry.call("grid_to_world", door_cell), registry, -1.0) and los.has_line_of_sight_with_terrain(registry.call("grid_to_world", door_cell), registry.call("grid_to_world", behind_door), registry, -1.0)
		_check(door_view, "%s: Sicht durch die Tuer frei (%s -> %s -> %s)" % [bid, str(front), str(door_cell), str(behind_door)])
		# Sicht durch die Seitenwand geblockt (seitlich, quer zur Tuerrichtung)
		var side_dir: Vector2 = Vector2(-Vector2(c.door_normal).y, Vector2(c.door_normal).x)
		var rect: Rect2 = INNENRAUM.plane_rect(building)
		var reach_out: float = maxf(rect.size.x, rect.size.y) * 0.5 + 1.5
		var side := NONE
		for sign_ in [1.0, -1.0]:
			for step in range(0, 10):
				var cell: Vector2i = _cell_of(HEX.axial_to_plane(Vector2(target)) * BLOCKING.cell_size() + side_dir * float(sign_) * (reach_out + 0.5 * float(step)))
				if control.call("is_walkable", cell) and registry.call("is_walkable", cell) and not bool(registry.call("blocks_los_at_grid", cell)):
					side = cell
					break
			if side != NONE:
				break
		if side == NONE:
			print("INFO: %s kein freies Feld seitlich fuer die Wandsicht gefunden" % bid)
		else:
			_check(not los.has_line_of_sight_with_terrain(registry.call("grid_to_world", side), registry.call("grid_to_world", target), registry, -1.0), "%s: Sicht von der Seite %s durch die Wand ins Innere %s geblockt" % [bid, str(side), str(target)])
	control.free()
	fixture.free()
	await process_frame


## --- ED5 Option 3 (05.12.2026): Polisa-Laeden -------------------------------------------------------------------

var _raster := PackedFloat32Array()


## Hoehenraster der Ladenszene im Modellrahmen (max. y je 0,1-Zelle ueber alle Dreiecke); unabhaengig vom Datensatz.
func _build_raster(scene_path: String) -> void:
	_raster = PackedFloat32Array()
	_raster.resize(RASTER_N * RASTER_N)
	_raster.fill(-10.0)
	var inst: Node = (load(scene_path) as PackedScene).instantiate()
	_raster_node(inst, Transform3D.IDENTITY)
	inst.free()


func _raster_node(node: Node, parent_xf: Transform3D) -> void:
	var xf: Transform3D = parent_xf * (node as Node3D).transform if node is Node3D else parent_xf
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		var mesh: Mesh = (node as MeshInstance3D).mesh
		for s in range(mesh.get_surface_count()):
			var arrays: Array = mesh.surface_get_arrays(s)
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var idx: PackedInt32Array = PackedInt32Array() if arrays[Mesh.ARRAY_INDEX] == null else arrays[Mesh.ARRAY_INDEX]
			var count: int = idx.size() if idx.size() > 0 else verts.size()
			for t in range(0, count - 2, 3):
				var a: Vector3 = xf * verts[idx[t] if idx.size() > 0 else t]
				var b: Vector3 = xf * verts[idx[t + 1] if idx.size() > 0 else t + 1]
				var c: Vector3 = xf * verts[idx[t + 2] if idx.size() > 0 else t + 2]
				var top: float = maxf(a.y, maxf(b.y, c.y))
				# Teile, die ganz ueber 2,0 im Raum haengen (Schilderbalken ab 2,7, Zierband und Leuchtstreifen an der Rueckwand ab
				# 2,25, Vitrinendach), sind kein Koerper am Boden; Wandkronen reichen bis zur Wandmitte 8 und bleiben drin
				var inside_room: bool = maxf(maxf(absf(a.x), absf(a.z)), maxf(maxf(absf(b.x), absf(b.z)), maxf(absf(c.x), absf(c.z)))) < 7.76
				if inside_room and minf(a.y, minf(b.y, c.y)) >= 2.0:
					continue
				var x0: int = clampi(floori((minf(a.x, minf(b.x, c.x)) - RASTER_LO) / RASTER_STEP), 0, RASTER_N - 1)
				var x1: int = clampi(floori((maxf(a.x, maxf(b.x, c.x)) - RASTER_LO) / RASTER_STEP), 0, RASTER_N - 1)
				var z0: int = clampi(floori((minf(a.z, minf(b.z, c.z)) - RASTER_LO) / RASTER_STEP), 0, RASTER_N - 1)
				var z1: int = clampi(floori((maxf(a.z, maxf(b.z, c.z)) - RASTER_LO) / RASTER_STEP), 0, RASTER_N - 1)
				for iz in range(z0, z1 + 1):
					for ix in range(x0, x1 + 1):
						if top > _raster[iz * RASTER_N + ix]:
							_raster[iz * RASTER_N + ix] = top
	for child in node.get_children():
		_raster_node(child, xf)


## Hoechster Modellpunkt um einen lokalen Punkt (radius in Rasterzellen; 0 = nur die Zelle unter dem Punkt).
func _model_height(local: Vector2, radius: int = 1) -> float:
	var ix: int = floori((local.x - RASTER_LO) / RASTER_STEP)
	var iz: int = floori((local.y - RASTER_LO) / RASTER_STEP)
	var top := -10.0
	for dz in range(-radius, radius + 1):
		for dx in range(-radius, radius + 1):
			if ix + dx >= 0 and iz + dz >= 0 and ix + dx < RASTER_N and iz + dz < RASTER_N:
				top = maxf(top, _raster[(iz + dz) * RASTER_N + ix + dx])
	return top


## Tuer und Raummass je Laden aus dem Stationslayout (layout.json, rooms), Zuordnung ueber source_model im Gebaeudekatalog.
func _shop_rooms() -> Dictionary:
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://art/polisar_r09_20261114/layout.json"))
	var manifest: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SHOP_MANIFEST))
	var result: Dictionary = {}
	for id in SHOPS:
		var key: String = String(Dictionary(AUTHORING.catalog().get(id, {})).get("source_model", "")).get_file().get_basename().trim_prefix("laden_")
		for room_variant in Array(layout.get("rooms", [])):
			var room: Dictionary = room_variant
			if String(room.get("id", "")) != key:
				continue
			var r: Array = room.rect
			var center := Vector2((float(r[0]) + float(r[2])) * 0.5, (float(r[1]) + float(r[3])) * 0.5)
			var door_local: Vector2 = Vector2(float(room.door[0]), float(room.door[1])) - center
			var side: String = String(Dictionary(Dictionary(manifest.get("laeden", {})).get(key, {})).get("tuer_seite", ""))
			result[id] = {"key": key, "half": (float(r[2]) - float(r[0])) * 0.5, "door": door_local, "normal": door_local.normalized(),
				"door_width": float(room.door_width), "side": side}
	return result


func _local_of(b: Dictionary, grid: Vector2i) -> Vector2:
	return INNENRAUM.to_local(b, HEX.axial_to_plane(Vector2(grid)) * _cs())


func _grid_of(b: Dictionary, local: Vector2) -> Vector2i:
	return _cell_of(INNENRAUM.to_plane(b, local))


func _check_shops() -> void:
	var maps_with_shops: PackedStringArray = []
	for file in DirAccess.get_files_at("res://maps"):
		if file.ends_with(".json") and FileAccess.get_file_as_string("res://maps/" + file).contains("polisa_laden"):
			maps_with_shops.append(file)
	print("INFO: Karten mit Polisa-Laeden: %d (%s)" % [maps_with_shops.size(), ", ".join(maps_with_shops)])
	var rooms: Dictionary = _shop_rooms()
	var los = LOS_SYSTEM.new()
	var pathfinder = PATHFINDER.new()
	for id in SHOPS:
		var room: Dictionary = rooms.get(id, {})
		_check(not room.is_empty(), "%s: Raum im Stationslayout gefunden" % id)
		if room.is_empty():
			continue
		var normal: Vector2 = room.normal
		var expected_side := "front" if normal.is_equal_approx(Vector2(0, 1)) else ("right" if normal.is_equal_approx(Vector2(1, 0)) else ("left" if normal.is_equal_approx(Vector2(-1, 0)) else "?"))
		_check(expected_side == String(room.side), "%s: Tuerseite Layout %s = Manifest %s" % [id, expected_side, String(room.side)])
		_build_raster(String(Dictionary(AUTHORING.catalog()[id]).model_path))
		# Modell bestaetigt die Lage: Tueroeffnung frei, Wand gleich neben der Oeffnung und auf den anderen drei Seiten
		var t := Vector2(-normal.y, normal.x)
		var half: float = room.half
		var half_door: float = float(room.door_width) * 0.5
		var door: Vector2 = room.door
		var door_free: bool = _model_height(door) < BODY_HEIGHT and _model_height(door + t * (half_door - 0.5)) < BODY_HEIGHT and _model_height(door - t * (half_door - 0.5)) < BODY_HEIGHT
		var walls_there: bool = _model_height(normal * half + t * (half_door + 1.0)) > 0.5 and _model_height(normal * half - t * (half_door + 1.0)) > 0.5 and _model_height(-normal * half) > 0.5 and _model_height(t * half) > 0.5 and _model_height(-t * half) > 0.5
		print("INFO: %s Modellhoehen Tuer %.2f/%.2f/%.2f, Wand neben Tuer %.2f/%.2f, hinten %.2f, Seiten %.2f/%.2f" % [id, _model_height(door), _model_height(door + t * (half_door - 0.5)), _model_height(door - t * (half_door - 0.5)),
			_model_height(normal * half + t * (half_door + 1.0)), _model_height(normal * half - t * (half_door + 1.0)), _model_height(-normal * half), _model_height(t * half), _model_height(-t * half)])
		_check(door_free and walls_there, "%s: Modell hat die Oeffnung (%.1f breit) bei %s und Waende auf allen vier Seiten" % [id, float(room.door_width), str(door)])
		for pose in _shop_poses():
			_check_shop_pose(id, room, float(pose[0]), float(pose[1]), los, pathfinder, "", bool(pose[2]))
		# Regression Nacharbeit: Kisten im Laden, an der Wand und vor der Tuer behalten ihre Sperre; Ausloeser des frueheren "zu"
		for scenario in ["kisten", "rampe", "vor_tuer_zu"]:
			for rot in [0.0, 60.0]:
				_check_shop_pose(id, room, rot, 1.0, los, pathfinder, scenario, false)


## [Drehung, Massstab, Koerper-Abgleich]. Der Abgleich Feld-Sechseck gegen Modellraster laeuft bei 1,0 in 30-Grad-Schritten
## und bei allen anderen Massstaeben.
func _shop_poses() -> Array:
	var poses: Array = []
	for step in range(24):
		poses.append([15.0 * float(step), 1.0, step % 2 == 0])
	for scale_value in SHOP_SCALES:
		for rot in SHOP_SCALE_ROTATIONS:
			poses.append([rot, scale_value, true])
	return poses


## Ebene Probekarte als Sechseckscheibe um (0, 0), nur so gross wie noetig.
func _probe_map(radius: float):
	var tiles: Array = []
	var rows: int = ceili(radius / 0.866) + 1
	for r in range(-rows, rows + 1):
		for q in range(-2 * rows, 2 * rows + 1):
			if HEX.axial_to_plane(Vector2(q, r)).length() <= radius:
				tiles.append({"grid_position": {"x": q, "y": r}, "type_id": "ground_flat", "walkable": true, "blocks_los": false, "cover_value": 0,
					"height_level": 0, "surface_type": "road", "edge_type": "none", "object_height": 0})
	return MAP_DATA.load_from_dictionary({"map_name": "laden_probe", "grid_topology": HEX.TOPOLOGY_ID, "grid_size": {"x": 2 * rows + 1, "y": 2 * rows + 1},
		"tile_size": {"half_width": 64.0, "half_height": 32.0}, "grid_origin": {"x": 0.0, "y": 0.0}, "tiles": tiles}, "res://laden_probe.json")


func _hex_local(b: Dictionary, grid: Vector2i) -> PackedVector2Array:
	var result := PackedVector2Array()
	for corner in HEX.corners(HEX.axial_to_plane(Vector2(grid)) * _cs(), HEX.DEFAULT_RADIUS * _cs()):
		result.append(INNENRAUM.to_local(b, corner))
	return result


## Liegt ein Modellkoerper (Rasterzellenmitte mit Hoehe >= BODY_HEIGHT) im um offset veraenderten Sechseck (lokal)?
func _body_in_hex(hex_local: PackedVector2Array, offset: float) -> bool:
	for poly in Geometry2D.offset_polygon(hex_local, offset):
		var low := Vector2(INF, INF)
		var high := Vector2(-INF, -INF)
		for p in poly:
			low = low.min(p)
			high = high.max(p)
		for iz in range(maxi(floori((low.y - RASTER_LO) / RASTER_STEP), 0), mini(ceili((high.y - RASTER_LO) / RASTER_STEP), RASTER_N - 1) + 1):
			for ix in range(maxi(floori((low.x - RASTER_LO) / RASTER_STEP), 0), mini(ceili((high.x - RASTER_LO) / RASTER_STEP), RASTER_N - 1) + 1):
				if _raster[iz * RASTER_N + ix] < BODY_HEIGHT:
					continue
				if Geometry2D.is_point_in_polygon(Vector2(RASTER_LO + (float(ix) + 0.5) * RASTER_STEP, RASTER_LO + (float(iz) + 0.5) * RASTER_STEP), poly):
					return true
	return false


func _set_tile(map, grid: Vector2i, values: Dictionary) -> void:
	var tile = map.get_tile_at_grid(grid)
	if tile == null:
		return
	for key in values:
		tile.set(key, values[key])


## scenario "": Wand, Tuer, Innenraum, Modell; "kisten": Kisten behalten Sperre und Deckung; "rampe"/"vor_tuer_zu": Ausloeser
## des frueheren "zu" (Rampe unter einem Innenfeld, Kisten in der Tuerachse bis 3,5 Felder vor der Wand): die Wand muss trotzdem sperren.
func _check_shop_pose(id: String, room: Dictionary, rot: float, scale_value: float, los, pathfinder, scenario: String, bodies: bool) -> void:
	var label := "%s %d Grad x%.3f%s" % [id, int(rot), scale_value, "" if scenario.is_empty() else " [" + scenario + "]"]
	var half: float = room.half
	var map = _probe_map(half * 1.415 * scale_value + 6.0)
	var plan: Dictionary = AUTHORING.plan(map, "place", {"asset_id": id, "grid": Vector2i(0, 0), "scale": scale_value, "rotation_degrees": rot})
	if not bool(plan.get("ok", false)):
		_check(false, "%s: Laden ueber den Gebaeudeplan gesetzt (%s)" % [label, String(plan.get("error", ""))])
		return
	AUTHORING.apply(map, plan)
	var prop: Dictionary = {}
	for prop_variant in Array(map.get_place_presentation().get("props", [])):
		if String(Dictionary(prop_variant).get("building_id", "")) == String(plan.building_id):
			prop = prop_variant
	var entry: Dictionary = INNENRAUM.entry_for_model(String(prop.get("path", "")))
	var center: Array = prop.get("center", [0.0, 0.0])
	var b: Dictionary = {"center": Vector2(float(center[0]), float(center[1])), "scale": scale_value, "rotation_deg": float(prop.get("rotation_degrees", 0.0)), "entry": entry}
	var n: Vector2 = room.normal
	var t := Vector2(-n.y, n.x)
	var half_door: float = float(room.door_width) * 0.5
	var cell_local: float = 1.0 / scale_value  # ein Feld im Modellrahmen
	var crate := {"object_type_id": "e2_kiste", "walkable": false, "blocks_los": true, "cover_value": 2, "object_height": 1}
	var crates: Array[Vector2i] = []
	if scenario == "kisten":
		for local in [Vector2.ZERO, Vector2(3.0, -1.0), t * (half - 0.9), n * (half + 1.0)]:
			var grid: Vector2i = _grid_of(b, local)
			if not crates.has(grid):
				crates.append(grid)
				_set_tile(map, grid, crate)
	elif scenario == "rampe":
		_set_tile(map, _grid_of(b, Vector2(2.0, 2.0)), {"ramp_direction": 0})
	elif scenario == "vor_tuer_zu":
		# Kisten in der Tuerachse bis 3,5 Felder vor die Wand (so weit sucht der fruehere Zugang freien Boden)
		var step := 0.5
		while step <= 3.6:
			_set_tile(map, _grid_of(b, n * (half + step * cell_local)), crate)
			step += 0.5
	if scenario.is_empty() and rot == 0.0 and scale_value == 1.0:
		_check(not entry.is_empty() and bool(entry.get("interior", false)), "%s: Innenraum-Datensatz fuer %s" % [label, String(prop.get("path", ""))])
	var registry = REGISTRY.new()
	registry.call("configure_iso_grid", map.get_grid_origin(), 64.0, 32.0, HEX.TOPOLOGY_ID)
	for tile in map.get_tiles():
		registry.call("register_tile", tile)
	var report: Dictionary = BLOCKING.apply_to_registry(map, registry)
	registry.call("prepare_spatial_queries")
	var rep: Dictionary = {}
	for key in Dictionary(report.get("innenraum", {})):
		rep = Dictionary(report.innenraum[key])
	_check(not rep.is_empty() and not rep.has("closed"), "%s: Laden im Registry-Bericht, nicht still offen (Bericht %s)" % [label, String(rep.get("closed", "-"))])
	var near: Array[Vector2i] = []
	var inner: Array[Vector2i] = []
	for tile in map.get_tiles():
		var grid: Vector2i = tile.grid_position
		var local: Vector2 = _local_of(b, grid)
		if maxf(absf(local.x), absf(local.y)) <= half + 3.5 * cell_local:
			near.append(grid)
			if maxf(absf(local.x), absf(local.y)) < half - 0.5 * cell_local:
				inner.append(grid)
	var target: Vector2i = _grid_of(b, Vector2.ZERO)
	if not bool(registry.call("is_walkable", target)):
		var best := INF
		for grid in inner:
			if bool(registry.call("is_walkable", grid)) and _local_of(b, grid).length() < best:
				best = _local_of(b, grid).length()
				target = grid
	# Orakel 1: kein Paar begehbarer Nachbarn ueber die Wandlinie ausserhalb der Tuerluecke (unabhaengig von der Einteilung)
	var leaks: Array = []
	for grid in near:
		if not bool(registry.call("is_walkable", grid)):
			continue
		var la: Vector2 = _local_of(b, grid)
		if maxf(absf(la.x), absf(la.y)) >= half:
			continue
		for next in registry.call("get_legal_hex_neighbors", grid):
			var lb: Vector2 = _local_of(b, next)
			if maxf(absf(lb.x), absf(lb.y)) < half:
				continue
			var mid: Vector2 = (la + lb) * 0.5
			if mid.dot(n) <= 0.0 or absf(mid.dot(t)) > half_door:
				leaks.append("%s~%s lokal %s" % [str(grid), str(next), str(la.snapped(Vector2(0.01, 0.01)))])
	_check(leaks.is_empty(), "%s: kein Durchgang durch die Wand ausserhalb der Tuer (%d: %s)" % [label, leaks.size(), str(leaks.slice(0, 3))])
	# Orakel 2: Flutung von hinten bei gesperrter Tuerzone erreicht kein Innenfeld
	var start: Vector2i = _grid_of(b, -n * (half + 2.5 * cell_local))
	var seen: Dictionary = {start: true}
	var queue: Array[Vector2i] = [start]
	var head := 0
	var inside_reached := 0
	while head < queue.size():
		var grid: Vector2i = queue[head]
		head += 1
		var lg: Vector2 = _local_of(b, grid)
		if maxf(absf(lg.x), absf(lg.y)) < half - 0.5 * cell_local:
			inside_reached += 1
		for next in registry.call("get_legal_hex_neighbors", grid):
			if seen.has(next):
				continue
			var ln: Vector2 = _local_of(b, next)
			if absf(ln.dot(t)) <= half_door + cell_local and absf(ln.dot(n) - half) <= 1.5 * cell_local:
				continue
			seen[next] = true
			queue.append(next)
	_check(bool(registry.call("is_walkable", start)) and inside_reached == 0, "%s: Flutung von hinten %s bei gesperrter Tuer erreicht %d Innenfelder (%d Felder geflutet)" % [label, str(start), inside_reached, seen.size()])
	# Sicht von hinten und von beiden Seiten durch die Wand geblockt
	for dir_name in ["hinten", "links", "rechts"]:
		var dir: Vector2 = -n if dir_name == "hinten" else (t if dir_name == "links" else -t)
		var outside: Vector2i = _grid_of(b, dir * (half + 2.5 * cell_local))
		var sight: bool = los.has_line_of_sight_with_terrain(registry.call("grid_to_world", outside), registry.call("grid_to_world", target), registry, -1.0)
		_check(bool(registry.call("is_walkable", outside)) and not sight, "%s: Sicht von %s %s durch die Wand ins Innere %s geblockt" % [label, dir_name, str(outside), str(target)])
	if scenario == "kisten":
		for grid in crates:
			var tile = registry.call("get_tile_at_grid", grid)
			_check(tile != null and not bool(tile.walkable) and bool(tile.blocks_los) and int(tile.cover_value) == 2 and String(tile.object_type_id) == "e2_kiste",
				"%s: Kiste %s lokal %s bleibt gesperrt, sichtblockierend, Deckung 2" % [label, str(grid), str(_local_of(b, grid).snapped(Vector2(0.01, 0.01)))])
	if not scenario.is_empty():
		registry.free()
		return
	# Weg von vorn durch die Tuer, ohne Umweg
	var front: Vector2i = _grid_of(b, n * (half + 2.5 * cell_local))
	var front_path: Array = pathfinder.find_path(front, target, registry)
	var path_ok: bool = not front_path.is_empty() and Vector2i(front_path.back()) == target and front_path.size() <= ceili((half + 2.5 * cell_local) * scale_value) + 6
	# Eine Oeffnung unter zwei Feldern Breite (Massstab unter etwa 0,55) traegt je nach Drehung keine Feldkette, ohne die
	# Pfosten zu schneiden: dort nur melden, nicht fordern (offener Punkt in der Task-Datei)
	var narrow: bool = float(entry.get("door_width_local_m", 0.0)) * scale_value < 2.0 * _cs()
	if narrow:
		print("INFO: %s: Oeffnung %.2f Felder breit, Weg von vorn %s (%d Felder)" % [label, float(entry.get("door_width_local_m", 0.0)) * scale_value / _cs(), "offen" if path_ok else "zu", front_path.size()])
	else:
		_check(path_ok, "%s: Weg von vorn %s durch die Tuer ins Innere (%d Felder)" % [label, str(front), front_path.size()])
	# Innenraum: Anteil begehbar, alles Begehbare von der Tuer aus erreichbar (keine Nischen)
	var reach: Dictionary = _reachable(registry, front)
	var inner_open := 0
	var pockets: Array = []
	for grid in inner:
		if bool(registry.call("is_walkable", grid)):
			inner_open += 1
			if not reach.has(grid):
				pockets.append(grid)
	# Massstab ab 1: mindestens die Haelfte; kleiner: ein Viertel (ein Feld bleibt ein Feld, Koerper sperren jedes beruehrte Feld)
	var share: int = 2 if scale_value >= 1.0 else 4
	if narrow:
		print("INFO: %s: Innenraum %d von %d Feldern begehbar, Nischen %d" % [label, inner_open, inner.size(), pockets.size()])
	# bei schmaler Oeffnung kein Mindestanteil (die Tuer kann zu sein, dann ist der Raum ganz gesperrt), nur keine Nischen
	_check(inner.size() > 0 and (narrow or inner_open * share >= inner.size()) and pockets.is_empty(), "%s: Innenraum %d von %d Feldern begehbar (mind. 1/%d), alle von der Tuer erreichbar (Nischen %s)" % [label, inner_open, inner.size(), share, str(pockets)])
	if bodies:
		# Orakel 3: jedes Feld, dessen Sechseck (um die Toleranz verkleinert) einen Modellkoerper enthaelt, ist fuer Weg und Sicht gesperrt
		var open_on_body: Array = []
		var free_blocked: Dictionary = {}
		for grid in near:
			var hex: PackedVector2Array = _hex_local(b, grid)
			var walkable: bool = bool(registry.call("is_walkable", grid))
			if (walkable or not bool(registry.call("blocks_los_at_grid", grid))) and _body_in_hex(hex, -BODY_TOLERANCE):
				open_on_body.append("%s lokal %s" % [str(grid), str(_local_of(b, grid).snapped(Vector2(0.01, 0.01)))])
			elif not walkable and bool(map.get_tile_at_grid(grid).walkable) and not _body_in_hex(hex, FREE_TOLERANCE):
				free_blocked[grid] = true
		_check(open_on_body.is_empty(), "%s: jedes Feld auf einem Modellkoerper gesperrt (offen %d: %s)" % [label, open_on_body.size(), str(open_on_body.slice(0, 4))])
		# Orakel 4: ein gesperrtes Feld ohne Modellkoerper darf nur in einer abgeschlossenen Nische liegen (kein begehbarer Nachbar)
		var at_open: Array = []
		for grid in free_blocked:
			for direction in HEX.DIRECTIONS:
				if bool(registry.call("is_walkable", Vector2i(grid) + direction)):
					at_open.append("%s lokal %s" % [str(grid), str(_local_of(b, grid).snapped(Vector2(0.01, 0.01)))])
					break
		_check(at_open.is_empty(), "%s: kein gesperrtes Feld ohne Modellkoerper am begehbaren Raum (%d von %d ohne Koerper: %s)" % [label, at_open.size(), free_blocked.size(), str(at_open.slice(0, 4))])
	var again: Dictionary = INNENRAUM.apply_to_registry(map, registry, BLOCKING.cell_size())
	var changed_again := 0
	for key in again:
		changed_again += int(Dictionary(again[key]).get("changed", 0))
	_check(changed_again == 0, "%s: zweites Anwenden aendert nichts (%d)" % [label, changed_again])
	registry.free()

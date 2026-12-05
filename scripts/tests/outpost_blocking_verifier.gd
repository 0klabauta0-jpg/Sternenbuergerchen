extends SceneTree
## Editor E4b: Die drei Handelsaussenposten (Muellers Farm, Shady Lab, Templer-Posten) sperren im Einsatz ihre Grundflaeche.
## Echter Ladeweg: MissionTestSetup laedt die echte Karte (JSON, Registry, Wegesuche-Vorbereitung); Rendern, Mannschaft und Nebel sind
## abgeschaltet (Muster wie native_navigation_load_verifier). Je Aussenposten:
##  1. Felder unter der Huelle: gesperrt vorher (Kartendaten, unveraendert) und nachher (Registry); die Karte bleibt unveraendert.
##  2. Die Huelle ist die Editor-Huelle aus dem Gebaeudekatalog (frontier_building_visual_catalog.json), Hoehenklasse wie im Editor.
##  3. Wegesuche quer durch (Ost-West und Nord-Sued): Kontrolle ohne Sperre geht durch das Gebaeude, mit Sperre darum herum;
##     GDScript-Wegesuche und, wenn die native Erweiterung da ist, auch die native.
##  4. Sicht quer durch: Kontrolle frei, mit Sperre geblockt.
##  5. Alle Marken, Streifenwege-Punkte und Zusatzmodelle (Aufzug, Pad): nicht in der Huelle, vorher erreichbare bleiben erreichbar.
const MODELS: GDScript = preload("res://scripts/terrain/outpost_structure_models.gd")
const BLOCKING: GDScript = preload("res://scripts/terrain/outpost_structure_blocking.gd")
const MAP_DATA: GDScript = preload("res://scripts/terrain/terrain_map_data.gd")
const REGISTRY: GDScript = preload("res://scripts/terrain/terrain_registry.gd")
const UNIT_REGISTRY: GDScript = preload("res://scripts/registries/unit_registry.gd")
const SIMULATION: GDScript = preload("res://scripts/core/simulation_root.gd")
const PATHFINDER: GDScript = preload("res://scripts/terrain/terrain_pathfinder.gd")
const LOS_SYSTEM: GDScript = preload("res://scripts/core/los_system.gd")
const HEX: GDScript = preload("res://scripts/terrain/hex_grid.gd")
const INNENRAUM: GDScript = preload("res://scripts/terrain/gebaeude_innenraum.gd")
const CATALOG_PATH: String = "res://data/frontier_building_visual_catalog.json"
const EXPECTED_IDS: PackedStringArray = ["muellers_farm", "shady_lab", "templanon"]
const HULL_TOLERANCE: float = 0.001
const START_MARKER: String = "spawn_alpha"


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


var _passed: int = 0
var _failed: int = 0
var _catalog: Dictionary = {}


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
	var config: Dictionary = MODELS.load_config()
	_catalog = _read_json(CATALOG_PATH)
	var entries: Array = []
	var ids: PackedStringArray = []
	for entry_variant in Array(config.get("entries", [])):
		if bool(Dictionary(entry_variant).get("blocks_movement", false)):
			entries.append(entry_variant)
			ids.append(String(Dictionary(entry_variant).get("id", "")))
	_check(ids == EXPECTED_IDS, "genau die drei Aussenposten sperren (blocks_movement): %s" % ", ".join(ids))
	for entry_variant in Array(config.get("entries", [])):
		var entry: Dictionary = entry_variant
		if not bool(entry.get("blocks_movement", false)):
			_check(String(entry.get("id", "")) == "relay_ridge", "Eintrag ohne Sperre ist nur die Relaisstation: %s" % String(entry.get("id", "")))
	var setup_source: String = FileAccess.get_file_as_string("res://scripts/tests/mission_test_setup.gd")
	_check(setup_source.contains('OUTPOST_STRUCTURE_BLOCKING_SCRIPT.call("apply_to_registry", terrain_map_data, terrain_registry)'), "Einsatzlader (mission_test_setup.gd) ruft die Sperre auf")
	_check(setup_source.find('OUTPOST_STRUCTURE_BLOCKING_SCRIPT.call("apply_to_registry"') < setup_source.find('terrain_registry.call("prepare_spatial_queries")', setup_source.find('OUTPOST_STRUCTURE_BLOCKING_SCRIPT.call("apply_to_registry"')), "Aufruf liegt vor prepare_spatial_queries")
	print("INFO: native Erweiterung ", "vorhanden" if ClassDB.class_exists("NativeNavigationKernel") else "nicht geladen, nur GDScript-Wegesuche geprueft")
	for entry_variant in entries:
		await _check_outpost(Dictionary(entry_variant))
	print("RESULT: passed=%d failed=%d" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _read_json(path: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return Dictionary(parsed) if parsed is Dictionary else {}


## Registry wie im Einsatzlader, aber direkt aus den Kartenfeldern (Kontrolle ohne Sperre).
func _control_registry(map_data) -> Node:
	var registry = REGISTRY.new()
	var tile_size: Dictionary = map_data.call("get_tile_size")
	registry.call("configure_iso_grid", map_data.call("get_grid_origin"), float(tile_size.get("half_width", 64.0)), float(tile_size.get("half_height", 32.0)), String(map_data.call("get_grid_topology")))
	for tile in map_data.call("get_tiles"):
		registry.call("register_tile", tile)
	registry.call("prepare_spatial_queries")
	return registry


func _blocked(tile) -> bool:
	return tile != null and (not bool(tile.walkable) or bool(tile.blocks_los))


func _cell_of_plane(plane: Vector2) -> Vector2i:
	return HEX.round_axial(HEX.plane_to_axial(plane / BLOCKING.cell_size()))


## Naechstes begehbares Feld von start_plane aus in Richtung direction (Ebene), in Schritten von 0,5 Einheiten.
## allowed (nicht leer): nur Felder dieser Menge (Hauptkomponente der Kontrolle); excluded: Felder ausserhalb aller Huellen.
func _walkable_cell_from(registry, start_plane: Vector2, direction: Vector2, allowed: Dictionary = {}, excluded: Dictionary = {}) -> Vector2i:
	for step in range(0, 40):
		var cell: Vector2i = _cell_of_plane(start_plane + direction * (0.5 * float(step)))
		if not allowed.is_empty() and not allowed.has(cell):
			continue
		if excluded.has(cell):
			continue
		if registry.call("is_walkable", cell) and not bool(registry.call("blocks_los_at_grid", cell)):
			return cell
	return Vector2i(2147483647, 2147483647)


func _search(simulation, registry, from_cell: Vector2i, to_cell: Vector2i, native: bool) -> Dictionary:
	simulation.set("native_navigation_enabled", native)
	var oracle = PATHFINDER.new()
	var search = simulation.call("create_regional_navigation_search", from_cell, to_cell, registry, {})
	var guard: int = 0
	while not search.finished and guard < 100000:
		search.advance(oracle, registry, 64)
		guard += 1
	var backend: String = String(Dictionary(simulation.call("get_navigation_backend_debug_snapshot")).get("last_backend", ""))
	return {"path": Array(search.path), "backend": backend}


func _path_cells_in(path: Array, cells: Dictionary) -> int:
	var count: int = 0
	for cell in path:
		if cells.has(Vector2i(cell)):
			count += 1
	return count


## Erreichbare Felder ab start_cell nach den Schrittregeln der Wegesuche (get_legal_hex_neighbors).
func _reachable(registry, start_cell: Vector2i) -> Dictionary:
	var seen: Dictionary = {start_cell: true}
	var queue: Array[Vector2i] = [start_cell]
	var head: int = 0
	while head < queue.size():
		var cell: Vector2i = queue[head]
		head += 1
		for next in registry.call("get_legal_hex_neighbors", cell):
			if not seen.has(next):
				seen[next] = true
				queue.append(next)
	return seen


func _check_outpost(entry: Dictionary) -> void:
	var id: String = String(entry.get("id", ""))
	var map_path: String = String(entry.get("map_file_path", ""))
	print("--- ", id, " auf ", map_path)
	var fixture := Node.new()
	fixture.name = "OutpostBlockingFixture_" + id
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
	_check(map_data != null and registry.get_tile_count() > 0, "%s: echte Karte ueber den Einsatzlader geladen (%d Felder)" % [id, registry.get_tile_count()])
	if map_data == null:
		fixture.free()
		return
	_check(String(map_data.call("get_map_name")) == String(entry.get("map_name", "")), "%s: Kartenname %s" % [id, String(entry.get("map_name", ""))])

	# 1. Huelle und Felder
	var hulls: Array = BLOCKING.hulls(map_data)
	var hull: Dictionary = {}
	for h in hulls:
		if String(Dictionary(h).get("id", "")) == id:
			hull = Dictionary(h)
	_check(not hull.is_empty(), "%s: Huelle auf dieser Karte gefunden" % id)
	if hull.is_empty():
		fixture.free()
		return
	var effective: Dictionary = {}
	for resolved in MODELS.entries_for_map(map_data):
		if String(Dictionary(resolved).get("id", "")) == id:
			effective = Dictionary(resolved)
	var rect: Rect2 = hull.rect
	var spec: Dictionary = Dictionary(_catalog.get(String(entry.get("model", "")).get_file().get_basename(), {}))
	var lo: Array = spec.get("min", [0, 0, 0])
	var hi: Array = spec.get("max", [0, 0, 0])
	# Katalogmasse gelten fuer Scale und Drehung des Grundeintrags; die Karte ueberschreibt beides (place_presentation.outpost_field_sites).
	var base_scale: float = load("res://scripts/terrain/field_asset_scale.gd").legacy_scale(float(entry.get("metres_per_unit", 1.0)))
	var scale_ratio: float = float(effective.get("scale", base_scale)) / base_scale if base_scale > 0.0 else 1.0
	var turned: float = fposmod(float(effective.get("rotation_y_deg", 0.0)) - float(entry.get("rotation_y_deg", 0.0)), 180.0)
	var swap_axes: bool = absf(turned - 90.0) < 0.5
	var cat_x: float = (float(hi[0]) - float(lo[0])) * scale_ratio
	var cat_z: float = (float(hi[2]) - float(lo[2])) * scale_ratio
	if swap_axes:
		var tmp: float = cat_x
		cat_x = cat_z
		cat_z = tmp
	_check(absf(rect.size.x - cat_x) <= HULL_TOLERANCE and absf(rect.size.y - cat_z) <= HULL_TOLERANCE, "%s: Huelle %.3f x %.3f = Editor-Huelle im Gebaeudekatalog %.3f x %.3f (wirksame Scale %.4f, Drehung %.0f)" % [id, rect.size.x, rect.size.y, cat_x, cat_z, float(effective.get("scale", base_scale)), float(effective.get("rotation_y_deg", 0.0))])
	_check(int(hull.block_height) == mini(3, ceili(float(hi[1]) / 0.42)), "%s: Hoehenklasse %d wie im Editor (building_layout_authoring)" % [id, int(hull.block_height)])
	var view_marker := Vector2.ZERO
	var marker_3d: Vector2 = BLOCKING.marker_plane(map_data, String(entry.get("marker_id", "")))
	var offset: Array = effective.get("offset", [0.0, 0.0])
	view_marker = marker_3d + Vector2(float(offset[0]), float(offset[1]))
	_check(Vector2(hull.center).distance_to(view_marker) < 0.0001, "%s: Gebaeudemitte = Marke + offset (wie outpost_structure_models.build)" % id)

	var hull_cells: Dictionary = {}
	for cell in BLOCKING.cells_in_rect(rect):
		if map_data.call("get_tile_at_grid", cell) != null:
			hull_cells[cell] = true
	var before_blocked: int = 0
	for cell in hull_cells:
		if _blocked(map_data.call("get_tile_at_grid", cell)):
			before_blocked += 1
	var after_blocked: int = 0
	var after_walkable_free: int = 0
	for cell in hull_cells:
		var tile = registry.call("get_tile_at_grid", cell)
		if not bool(tile.walkable) and bool(tile.blocks_los) and int(tile.object_height) >= int(hull.block_height):
			after_blocked += 1
		if registry.call("is_walkable", cell):
			after_walkable_free += 1
	print("INFO: ", id, " Felder unter der Grundflaeche: ", hull_cells.size(), ", gesperrt vorher: ", before_blocked, ", nachher: ", after_blocked)
	_check(hull_cells.size() >= 20, "%s: %d Felder unter der Grundflaeche" % [id, hull_cells.size()])
	_check(before_blocked < hull_cells.size(), "%s: Karte sperrt vorher nicht alles (%d von %d)" % [id, before_blocked, hull_cells.size()])
	_check(after_blocked == hull_cells.size() and after_walkable_free == 0, "%s: nachher %d von %d Feldern gesperrt (Weg und Sicht)" % [id, after_blocked, hull_cells.size()])
	# Die Karte darf weitere Sperrflaechen setzen (Aufzug und Relaisstation per outpost_field_sites, blocks_movement): alle Huellen dieser Karte zaehlen als gesperrt.
	var blocked_cells: Dictionary = {}
	for other_hull in hulls:
		for cell in BLOCKING.cells_in_rect(Dictionary(other_hull).rect):
			if map_data.call("get_tile_at_grid", cell) != null:
				blocked_cells[cell] = true
	# Karte unveraendert, Rand unveraendert
	var outside_changed: int = 0
	# N3 29.11.: begehbare Gebaeude (gebaeude_innenraum.gd) aendern Felder in ihrer eigenen Umgebung; die prueft gebaeude_innenraum_verifier
	var interior_areas: Array = []
	var cell_size: float = BLOCKING.cell_size()  # einmal lesen (liest sonst je Feld die Zuordnungsdatei)
	for building in INNENRAUM.buildings(map_data.call("get_place_presentation")):
		if bool(Dictionary(Dictionary(building).entry).get("interior", false)):
			interior_areas.append(INNENRAUM.plane_rect(Dictionary(building), 4.0))
	for tile in map_data.call("get_tiles"):
		var reg_tile = registry.call("get_tile_at_grid", tile.grid_position)
		if reg_tile == null or blocked_cells.has(Vector2i(tile.grid_position)):
			continue
		var tile_plane: Vector2 = HEX.axial_to_plane(Vector2(tile.grid_position)) * cell_size
		var in_interior_area: bool = false
		for area in interior_areas:
			in_interior_area = in_interior_area or Rect2(area).has_point(tile_plane)
		if in_interior_area:
			continue
		if bool(tile.walkable) != bool(reg_tile.walkable) or bool(tile.blocks_los) != bool(reg_tile.blocks_los) or int(tile.object_height) != int(reg_tile.object_height):
			outside_changed += 1
	_check(outside_changed == 0, "%s: ausserhalb der Grundflaeche aendert sich kein Feld (%d)" % [id, outside_changed])
	var map_still_free: int = 0
	for cell in hull_cells:
		if not _blocked(map_data.call("get_tile_at_grid", cell)):
			map_still_free += 1
	_check(map_still_free == hull_cells.size() - before_blocked, "%s: die Kartenfelder selbst sind unveraendert (Sperre nur zur Laufzeit im Registry)" % id)
	var again: Dictionary = BLOCKING.apply_to_registry(map_data, registry)
	_check(int(Dictionary(again.get(id, {})).get("changed", -1)) == 0, "%s: zweites Anwenden aendert nichts" % id)

	# 2. Wegesuche und Sicht quer durch
	var control = _control_registry(map_data)
	fixture.add_child(control)
	var los = LOS_SYSTEM.new()
	var center: Vector2 = hull.center
	var half := rect.size * 0.5
	# Querungspunkte nur aus der Hauptkomponente der Kontrolle (erreichbar ab dem Startpunkt) und ausserhalb aller Huellen (Aufzug, Relaisstation).
	var start_cell: Vector2i = control.call("world_to_grid", map_data.call("get_marker_position", START_MARKER))
	var reach_before: Dictionary = _reachable(control, start_cell)
	var reach_after: Dictionary = _reachable(registry, start_cell)
	var reach_both: Dictionary = {}
	for reach_cell in reach_before:
		if reach_after.has(reach_cell):
			reach_both[reach_cell] = true
	var crossings: Array = [
		{"name": "Ost-West", "a_plane": center + Vector2(-half.x - 2.0, 0.0), "a_dir": Vector2(-1, 0), "b_plane": center + Vector2(half.x + 2.0, 0.0), "b_dir": Vector2(1, 0)},
		{"name": "Nord-Sued", "a_plane": center + Vector2(0.0, -half.y - 2.0), "a_dir": Vector2(0, -1), "b_plane": center + Vector2(0.0, half.y + 2.0), "b_dir": Vector2(0, 1)},
	]
	for crossing_variant in crossings:
		var crossing: Dictionary = crossing_variant
		var cname: String = String(crossing.name)
		var from_cell: Vector2i = _walkable_cell_from(control, crossing.a_plane, crossing.a_dir, reach_both, blocked_cells)
		var to_cell: Vector2i = _walkable_cell_from(control, crossing.b_plane, crossing.b_dir, reach_both, blocked_cells)
		# Das Gelaende kann die gerade Linie schon ohne Sperre umlenken oder das Gebaeude liegt auf einem eigenen Plateau (Templanon):
		# erst Hauptkomponente, dann die Komponente rund ums Gebaeude; seitlich versetzte Paare probieren, bis die Kontrolle durch die Huelle geht
		# und die Wegesuche mit Sperre das Ziel noch erreicht.
		var local_start: Vector2i = _walkable_cell_from(control, crossing.a_plane, crossing.a_dir, {}, blocked_cells)
		var local_comp: Dictionary = _reachable(control, local_start) if local_start.x != 2147483647 else {}
		var perp_shift: Vector2 = Vector2(0, 1) if cname == "Ost-West" else Vector2(1, 0)
		var perp_extent: float = half.y if cname == "Ost-West" else half.x
		var picked: bool = false
		var spare_from := Vector2i(2147483647, 2147483647)
		var spare_to := Vector2i(2147483647, 2147483647)
		for component in [reach_both, local_comp]:
			if component.is_empty():
				continue
			for lateral_try in [0.0, 1.0, -1.0, 2.0, -2.0, 3.0, -3.0, 4.0, -4.0, 5.0, -5.0, 6.0, -6.0]:
				if absf(float(lateral_try)) > perp_extent - 0.4:
					continue
				var try_shift: Vector2 = perp_shift * float(lateral_try)
				var try_from: Vector2i = _walkable_cell_from(control, crossing.a_plane + try_shift, crossing.a_dir, component, blocked_cells)
				var try_to: Vector2i = _walkable_cell_from(control, crossing.b_plane + try_shift, crossing.b_dir, component, blocked_cells)
				if try_from.x == 2147483647 or try_to.x == 2147483647:
					continue
				var try_path: Array = _search(simulation, control, try_from, try_to, false).path
				if try_path.is_empty() or Vector2i(try_path.back()) != try_to:
					continue
				var try_gd: Array = _search(simulation, registry, try_from, try_to, false).path
				if try_gd.is_empty() or Vector2i(try_gd.back()) != try_to:
					continue
				if _path_cells_in(try_path, blocked_cells) == 0:
					if spare_from.x == 2147483647 and try_from.distance_to(try_to) > 8.0:
						spare_from = try_from
						spare_to = try_to
					continue
				from_cell = try_from
				to_cell = try_to
				picked = true
				break
			if picked:
				break
		if not picked:
			# Kein Paar gefunden, dessen Kontrollweg durch die Huelle geht (Gelaende leitet schon ohne Sperre darum herum): Ersatzpaar aus der Komponente rund ums Gebaeude.
			from_cell = spare_from
			to_cell = spare_to
			print("INFO: ", id, " ", cname, ": kein Kontrollweg durch die Huelle, Ersatzpaar ", from_cell, " nach ", to_cell)
		var found: bool = from_cell.x != 2147483647 and to_cell.x != 2147483647 and not blocked_cells.has(from_cell) and not blocked_cells.has(to_cell)
		_check(found, "%s %s: Start %s und Ziel %s liegen frei ausserhalb der Grundflaeche" % [id, cname, str(from_cell), str(to_cell)])
		if not found:
			continue
		var control_result: Dictionary = _search(simulation, control, from_cell, to_cell, false)
		var control_path: Array = control_result.path
		var control_inside: int = _path_cells_in(control_path, blocked_cells)
		if picked:
			_check(not control_path.is_empty() and Vector2i(control_path.back()) == to_cell and control_inside > 0, "%s %s: Kontrolle ohne Sperre geht mitten durch das Gebaeude (%d Felder darin, Weg %d)" % [id, cname, control_inside, control_path.size()])
		else:
			_check(not control_path.is_empty() and Vector2i(control_path.back()) == to_cell, "%s %s: Kontrolle ohne Sperre erreicht das Ziel (Gelaende fuehrt schon ohne Sperre ums Gebaeude, %d Felder)" % [id, cname, control_path.size()])
		var gd_result: Dictionary = _search(simulation, registry, from_cell, to_cell, false)
		var gd_path: Array = gd_result.path
		_check(gd_result.backend == "gdscript", "%s %s: GDScript-Wegesuche benutzt (%s)" % [id, cname, gd_result.backend])
		_check(not gd_path.is_empty() and Vector2i(gd_path.back()) == to_cell, "%s %s: GDScript-Weg kommt am Ziel an (%d Felder)" % [id, cname, gd_path.size()])
		_check(_path_cells_in(gd_path, blocked_cells) == 0, "%s %s: GDScript-Weg betritt keine Grundflaeche" % [id, cname])
		if picked:
			_check(gd_path.size() > control_path.size(), "%s %s: GDScript-Weg ist ein Umweg (%d statt %d Felder)" % [id, cname, gd_path.size(), control_path.size()])
		else:
			_check(gd_path.size() >= control_path.size(), "%s %s: GDScript-Weg ist nicht kuerzer als die Kontrolle (%d statt %d Felder)" % [id, cname, gd_path.size(), control_path.size()])
		if ClassDB.class_exists("NativeNavigationKernel"):
			var native_result: Dictionary = _search(simulation, registry, from_cell, to_cell, true)
			var native_path: Array = native_result.path
			_check(native_result.backend == "native", "%s %s: native Wegesuche benutzt (%s)" % [id, cname, native_result.backend])
			_check(not native_path.is_empty() and Vector2i(native_path.back()) == to_cell and _path_cells_in(native_path, blocked_cells) == 0, "%s %s: native Wegesuche geht um das Gebaeude (%d Felder)" % [id, cname, native_path.size()])
		# Sicht: Linie quer durch, bei Bedarf seitlich verschoben, bis die Kontrolle ohne Sperre freie Sicht hat (Gelaende kann sonst schon blocken)
		var perp: Vector2 = Vector2(0, 1) if cname == "Ost-West" else Vector2(1, 0)
		var perp_half: float = half.y if cname == "Ost-West" else half.x
		var chosen: bool = false
		for lateral in [0.0, 0.6, -0.6, 1.2, -1.2, 1.8, -1.8, 2.4, -2.4]:
			if absf(float(lateral)) > perp_half - 0.4:
				continue
			var shifted: Vector2 = perp * float(lateral)
			var line_a: Vector2i = _walkable_cell_from(control, crossing.a_plane + shifted, crossing.a_dir, reach_both, blocked_cells)
			var line_b: Vector2i = _walkable_cell_from(control, crossing.b_plane + shifted, crossing.b_dir, reach_both, blocked_cells)
			if line_a.x == 2147483647 or line_b.x == 2147483647 or blocked_cells.has(line_a) or blocked_cells.has(line_b):
				continue
			var world_a: Vector2 = control.call("grid_to_world", line_a)
			var world_b: Vector2 = control.call("grid_to_world", line_b)
			if not los.has_line_of_sight_with_terrain(world_a, world_b, control, -1.0):
				continue
			chosen = true
			_check(true, "%s %s: Kontrolle ohne Sperre hat freie Sicht quer durch (seitlich %.1f, %s nach %s)" % [id, cname, float(lateral), str(line_a), str(line_b)])
			_check(not los.has_line_of_sight_with_terrain(world_a, world_b, registry, -1.0), "%s %s: Sicht quer durch ist geblockt" % [id, cname])
			_check(not los.has_line_of_sight_with_terrain(world_b, world_a, registry, -1.0), "%s %s: Sicht auch in Gegenrichtung geblockt" % [id, cname])
			var blocker: Vector2i = los.find_first_blocker_grid(line_a, line_b, registry)
			_check(blocked_cells.has(blocker), "%s %s: erstes Sichthindernis %s liegt in der Grundflaeche" % [id, cname, str(blocker)])
			break
		_check(chosen, "%s %s: eine Sichtlinie quer durch mit freier Kontrolle gefunden" % [id, cname])
	var side_a: Vector2i = _walkable_cell_from(control, center + Vector2(-half.x - 2.0, -half.y - 3.0), Vector2(-1, 0))
	var side_b: Vector2i = _walkable_cell_from(control, center + Vector2(half.x + 2.0, -half.y - 3.0), Vector2(1, 0))
	if side_a.x != 2147483647 and side_b.x != 2147483647:
		var wa: Vector2 = control.call("grid_to_world", side_a)
		var wb: Vector2 = control.call("grid_to_world", side_b)
		_check(los.has_line_of_sight_with_terrain(wa, wb, registry, -1.0) == los.has_line_of_sight_with_terrain(wa, wb, control, -1.0), "%s: Sicht an der Grundflaeche vorbei bleibt wie ohne Sperre" % id)

	# 3. Punkte: Marken, Streifenwege, Zusatzmodelle
	print("INFO: ", id, " erreichbare Felder ab ", START_MARKER, ": vorher ", reach_before.size(), ", nachher ", reach_after.size())
	var points: Array = []
	for marker_id in map_data.call("get_marker_ids"):
		points.append({"name": "Marke %s" % marker_id, "world": map_data.call("get_marker_position", marker_id)})
	var patrol: Dictionary = map_data.call("get_patrol_paths")
	for path_id in patrol:
		var index: int = 0
		for waypoint in Array(patrol[path_id]):
			points.append({"name": "Streifenweg %s[%d]" % [path_id, index], "world": Vector2(waypoint)})
			index += 1
	for extra_variant in Array(entry.get("extras", [])):
		var extra: Dictionary = extra_variant
		var extra_offset: Array = extra.get("offset", [0.0, 0.0])
		var extra_plane: Vector2 = marker_3d + Vector2(float(extra_offset[0]), float(extra_offset[1]))
		var extra_cell: Vector2i = _cell_of_plane(extra_plane)
		points.append({"name": "Zusatzmodell %s" % String(extra.get("id", "")), "world": control.call("grid_to_world", extra_cell)})
	var lost: int = 0
	var inside: int = 0
	var min_gap: float = INF
	for point_variant in points:
		var point: Dictionary = point_variant
		var cell: Vector2i = control.call("world_to_grid", point.world)
		var plane: Vector2 = HEX.axial_to_plane(Vector2(cell)) * BLOCKING.cell_size()
		var gap: float = maxf(maxf(rect.position.x - plane.x, plane.x - rect.end.x), maxf(rect.position.y - plane.y, plane.y - rect.end.y))
		var in_hull: bool = blocked_cells.has(cell)
		var was_reachable: bool = reach_before.has(cell)
		var still_reachable: bool = reach_after.has(cell)
		if in_hull:
			inside += 1
			print("PUNKT IN SPERRBEREICH: ", id, " ", point.name, " Feld ", cell, " Abstand zur Huellenkante ", snappedf(gap, 0.01))
		if was_reachable and not still_reachable:
			lost += 1
			print("PUNKT NICHT MEHR ERREICHBAR: ", id, " ", point.name, " Feld ", cell)
		if not in_hull:
			min_gap = minf(min_gap, gap)
		print("INFO: ", id, " ", point.name, " Feld ", cell, " Abstand zur Huellenkante ", snappedf(gap, 0.01), " erreichbar vorher ", was_reachable, " nachher ", still_reachable)
	_check(inside == 0, "%s: kein Marken-, Streifenweg- oder Zusatzmodell-Punkt in der Grundflaeche (%d Punkte geprueft)" % [id, points.size()])
	_check(lost == 0, "%s: jeder vorher erreichbare Punkt bleibt erreichbar" % id)
	# Verlorene Felder (ausser Huelle und begehbarem Innenraum): kleine Taschen ohne Spielpunkt sind erlaubt, ein Spielpunkt darin ist ein Fehler.
	var lost_cells: Dictionary = {}
	for cell in reach_before:
		if not reach_after.has(cell) and not blocked_cells.has(cell):
			var cell_plane: Vector2 = HEX.axial_to_plane(Vector2(cell)) * cell_size
			var in_interior_area: bool = false
			for area in interior_areas:
				in_interior_area = in_interior_area or Rect2(area).has_point(cell_plane)
			if not in_interior_area:
				lost_cells[cell] = true
	var points_in_lost: int = 0
	for point_variant in points:
		var lost_point_cell: Vector2i = control.call("world_to_grid", Dictionary(point_variant).world)
		if lost_cells.has(lost_point_cell):
			points_in_lost += 1
			print("SPIELPUNKT IN ABGESCHNITTENER TASCHE: ", id, " ", Dictionary(point_variant).name, " Feld ", lost_point_cell)
	print("INFO: ", id, " Felder ausserhalb der Huellen nicht mehr erreichbar (Taschen ohne Spielpunkt erlaubt): ", lost_cells.size())
	_check(points_in_lost == 0, "%s: kein Spielpunkt (Marke, Streifenweg, Aufzug, Pad) in einer abgeschnittenen Tasche (%d von %d verlorenen Feldern)" % [id, points_in_lost, lost_cells.size()])
	print("INFO: ", id, " kleinster Abstand eines Punktes zur Huellenkante: ", snappedf(min_gap, 0.01))
	control.free()
	fixture.free()

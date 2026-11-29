extends SceneTree
## N3 (29.11.2026): begehbare Gebaeude auf den Einsatzkarten (Lager & Werkstatt, Home-Pod; gebaeude_innenraum.gd).
## Echter Ladeweg wie outpost_blocking_verifier (MissionTestSetup, Registry, Sperre vor prepare_spatial_queries). Je Gebaeude:
##  1. Wandfelder gesperrt (Weg und Sicht), Tuer- und Innenfelder begehbar und sichtfrei, mindestens ein Innenfeld
##  2. Weg von draussen hinein: GDScript-Wegsuche und (wenn geladen) native Wegsuche kommen im Innenfeld an
##  3. Sicht: von der Seite durch die Wand geblockt, von vor der Tuer hinein frei
##  4. Alle Marken bleiben erreichbar (ab spawn_alpha), das Innere ist erreichbar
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
	_check(_buildings_checked >= 10, "begehbare Gebaeude auf den Einsatzkarten geprueft: %d (zu, weil der Zugang versperrt ist: %d)" % [_buildings_checked, _closed])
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


func _cell_of(plane: Vector2) -> Vector2i:
	return HEX.round_axial(HEX.plane_to_axial(plane / BLOCKING.cell_size()))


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

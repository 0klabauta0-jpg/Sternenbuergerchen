extends "res://scripts/tests/field_standard_pads_verifier.gd"
## Geometry, navigation and exact previous map revisions for fixed props.
const DRESSING := preload("res://scripts/terrain/place_reference_dressing.gd")
const LOS := preload("res://scripts/core/los_system.gd")
const PATHFINDER := preload("res://scripts/terrain/terrain_pathfinder.gd")
const ASCHENTAL := "res://maps/satellite_crash_site.json"
const KESTREL := "res://maps/trade_outpost.json"
const WINDBRUCH := "res://maps/windbruch_outpost.json"
const RELAISGRAT := "res://maps/Ground_Mission02_128x128.json"
const POLISA := "res://maps/polisa_station.json"
## Einrichtung der aktiven Stationsrevision. Die frühere Datei layout_field_compiled.json beschreibt
## die generierten r09-Theken und -Bänke; seit den Tripo-Originalläden und der Tripo-Zentralhalle
## entfernt author_layout.py diese Einrichtung (add_original_shops, add_tripo_production_lobby).
const POLISA_FURNISHINGS := "res://art/polisar_r09_20261114/layout_tripo_clinic_compiled.json"
const POLISA_LAYOUT_SOURCE := "res://art/polisar_r09_20261114/layout_tripo_clinic.json"
const WRECK_ID := "freighter_wreck_01"
const DIRECT_FIXTURES := {
	ASCHENTAL: {"sat_wreck": [1.4 * SCALE.UNITS_PER_METER, 80], "freighter_hull": [SCALE.UNITS_PER_METER, 80]},
	# Bunker P1 (06.12.2026): das Kulissenmodell "bunker" ist entfernt, der Klippenbunker hat eigene Felder (bunker_klippe_verifier).
	WINDBRUCH: {"freibeuter": [0.88, 65]},
	RELAISGRAT: {"hagel": [SCALE.UNITS_PER_METER, 65], "donnerkeil": [SCALE.UNITS_PER_METER, 65]},
}
const REGIONAL_STARTS := {
	ASCHENTAL: Vector2i(132, -49),
	KESTREL: Vector2i(0, 0),
}


func _run() -> void:
	var paths := OS.get_cmdline_user_args()
	if paths.is_empty():
		paths = PackedStringArray(HISTORY.FIXTURES_REFERENCES.keys())
		paths.append(POLISA)
	for path in paths:
		_verify_fixture_map(path)
		await process_frame
	print("FIELD_FIXTURES checks=", checks, " failures=", failures)
	quit(0 if failures == 0 else 1)


func _verify_fixture_map(path: String) -> void:
	var map := TerrainMapData.load_from_file(path)
	_check(map != null and not map.has_load_issue() and map.get_grid_topology() == HEX.TOPOLOGY_ID,
		path.get_file() + " loads the active Hex map")
	if map == null or map.has_load_issue():
		return
	var registry := _registry(map)
	if path == ASCHENTAL:
		_verify_plateau_history_and_access(map, registry)
		_verify_cliff_history_and_sight(map, registry)
		_verify_reference_terrain_history(registry)
	if HISTORY.FIXTURES_REFERENCES.has(path):
		_verify_history(path, registry)
	if path != "res://maps/Ground_Mission01_32x32.json":
		var view := VIEW.new()
		root.add_child(view)
		var focus: Variant = registry.grid_to_world(REGIONAL_STARTS[path]) if REGIONAL_STARTS.has(path) else null
		view.configure_from_map(map, focus)
		var dressing := view.get("_place_dressing_root") as Node3D
		_check(dressing != null, path.get_file() + " renders its actual map-owned props")
		if dressing != null:
			var props: Array = map.get_place_presentation().get("props", [])
			if path in [KESTREL, WINDBRUCH, RELAISGRAT]:
				_verify_reference_roofs(path, view, dressing)
			var expected: Dictionary = DIRECT_FIXTURES.get(path, {})
			for id: String in expected:
				_verify_solid_prop(id, expected[id], props, dressing, registry)
			match path:
				ASCHENTAL:
					_verify_wreck(props, view, dressing, registry)
					_verify_aschental_feedback(props, map, dressing)
				KESTREL:
					_verify_gates(props, dressing, registry)
				POLISA:
					_verify_polisa(map, dressing, registry)
		view.free()
	registry.free()


func _verify_reference_roofs(path: String, view: Node, dressing: Node3D) -> void:
	_check(view.get_landscape_debug_snapshot().reference_lighting, path.get_file() + " enables the reference lighting")
	var count := 0
	var rounded := 0
	for visual: Node in dressing.get_children():
		if visual.scene_file_path not in [ROOFS.HOME_MODEL, ROOFS.HALL_MODEL]:
			continue
		count += 1
		var roof := visual.find_child("Dach", true, false) as MeshInstance3D
		var asset := ROOFS.HOME if visual.scene_file_path == ROOFS.HOME_MODEL else ROOFS.HALL
		if roof != null and roof.mesh == ROOFS.source_mesh(asset) and not roof.has_node("Runddach"):
			rounded += 1
	_check(count > 0 and rounded == count,
		path.get_file() + " uses the authored roof meshes on all %d matching buildings" % count)


func _verify_plateau_history_and_access(map: TerrainMapData, registry: Node) -> void:
	const FINGERPRINT := "ec7d1ba312fdf8148b9dced2e34ffa717b246c3a461f59bec77014e2deceb72c"
	const APPROACHES := [
		[Vector2i(-71, 0), Vector2i.RIGHT, [3, 7]],
		[Vector2i(45, -17), Vector2i.UP, [2, 5, 8, 11]],
	]
	const SURFACE := preload("res://scripts/terrain/aschental_reference_surface.gd")
	var receipt := HISTORY.reference_for_checkpoint(ASCHENTAL, "satellite_crash_site", FINGERPRINT)
	var previous := HISTORY.load_previous(ASCHENTAL, receipt) if receipt.get("kind") == HISTORY.ASCHENTAL_PLATEAUS_KIND else null
	if not _check_value(previous != null, "Aschental recognizes the published 1.5 checkpoint"):
		return
	var before := _registry(previous)
	_check(before.get_checkpoint_map_fingerprint() == FINGERPRINT
		and registry.get_checkpoint_map_fingerprint() != FINGERPRINT
		and previous.get_regional_height_step() == map.get_regional_height_step()
		and previous.get_place_presentation().aschental_reference.scene.ends_with("/terrain_150.scn"),
		"Aschental restores the complete 1.5 registry and its original visual relief")
	var relief := SURFACE.new()
	if _check_value(relief.configure(map.get_place_presentation().aschental_reference),
		"Aschental loads the revised mesh and shared pick heightfield"):
		for peak: Vector2i in [Vector2i(-114, 7), Vector2i(-17, 122)]:
			var height := relief.height_at(HEX.axial_to_plane(Vector2(peak)))
			_check(height > 8.5 and before.is_walkable(peak) and not registry.is_walkable(peak)
				and registry.blocks_los_at_grid(peak),
				"Aschental plateau body %s is above the former ground and occupies movement and sight" % peak)
		var pathfinder := PATHFINDER.new()
		for approach: Array in APPROACHES:
			var start: Vector2i = approach[0]
			var direction: Vector2i = approach[1]
			var ramps: Array = approach[2]
			var last: Vector2i = start + direction * (int(ramps.back()) + 1)
			var floor_match := true
			for i in range(int(ramps.back()) + 2):
				var cell := start + direction * i
				var tile := registry.get_tile_at_grid(cell) as TerrainTileData
				var reference := relief.height_at(HEX.axial_to_plane(Vector2(cell)))
				var expected := float(tile.height_level) + (0.5 if i in ramps else 0.0)
				floor_match = floor_match and absf(reference - expected) < 0.09
			var ascent := pathfinder.find_path(start, last, registry)
			var descent := pathfinder.find_path(last, start, registry)
			var uses_steps := true
			for index: int in ramps:
				var cell := start + direction * index
				uses_steps = uses_steps and ascent.has(cell) and descent.has(cell)
			_check(not ascent.is_empty() and not descent.is_empty() and uses_steps and floor_match,
				"Aschental approach %s climbs and descends via each authored ramp at the visible walking height" % start)
	before.free()


func _verify_cliff_history_and_sight(map: TerrainMapData, registry: Node) -> void:
	const PREVIOUS := "81aca461ea3a3b04a58d7ba73cbd0e3fce47752508c5d30356369f0d7072a8ee"
	const FISSURES := [[Vector2i(-34, -54), Vector2i(-24, -54)], [Vector2i(39, -71), Vector2i(44, -66)]]
	var receipt := HISTORY.reference_for_checkpoint(ASCHENTAL, "satellite_crash_site", PREVIOUS)
	_check(receipt.get("kind") == HISTORY.ASCHENTAL_CLIFFS_KIND, "Aschental recognizes the exact checkpoint from before the cliff revision")
	var previous := HISTORY.load_previous(ASCHENTAL, receipt)
	if not _check_value(previous != null, "Aschental loads its previous cliff revision"):
		return
	var before_ref: Dictionary = previous.get_place_presentation().get("aschental_reference", {})
	var active_ref: Dictionary = map.get_place_presentation().get("aschental_reference", {})
	_check(is_equal_approx(previous.get_regional_height_step(), 0.75) and is_equal_approx(map.get_regional_height_step(), 1.0)
		and before_ref.get("scene", "").ends_with("/terrain.scn")
		and active_ref.get("scene", "").ends_with("/terrain_plateaus_3.scn"), "both cliff revisions keep their own visual and tactical height scale")
	var previous_registry := _registry(previous)
	_check(previous_registry.get_checkpoint_map_fingerprint() == PREVIOUS
		and registry.get_checkpoint_map_fingerprint() != PREVIOUS
		and HISTORY.reference_for_checkpoint(ASCHENTAL, "satellite_crash_site", "unrecognized").is_empty(),
		"exact previous cliff fingerprint is rebuilt and unknown fingerprint is rejected")
	var los := LOS.new()
	for pair: Array in FISSURES:
		var from: Vector2i = pair[0]
		var to: Vector2i = pair[1]
		var world_from: Vector2 = registry.grid_to_world(from)
		var world_to: Vector2 = registry.grid_to_world(to)
		_check(registry.get_cover_at(from) == 0 and registry.get_cover_at(to) == 0
			and previous_registry.get_cover_at(from) == 0 and previous_registry.get_cover_at(to) == 0
			and los.has_line_of_sight_with_terrain(world_from, world_to, registry, -1.0)
			and los.has_line_of_sight_with_terrain(world_from, world_to, previous_registry, -1.0),
			"sampled natural fissure retains clear sight and no cover at %s to %s" % [from, to])
	previous_registry.free()
	var first_history := HISTORY.reference_for(ASCHENTAL)
	var first_receipt := HISTORY.reference_for_checkpoint(ASCHENTAL, first_history.get("map_id"), first_history.get("fingerprint"))
	var original := HISTORY.load_previous(ASCHENTAL, first_receipt)
	if not _check_value(original != null, "Aschental loads the original pre-scale map after all terrain changes"):
		return
	var original_registry := _registry(original)
	_check(original_registry.get_checkpoint_map_fingerprint() == first_history.get("fingerprint"),
		"Aschental rebuilds the exact original pre-scale registry")
	original_registry.free()

func _verify_reference_terrain_history(current: Node) -> void:
	const PREVIOUS := "ec11f7ed039c75e4c359a83d64ff156008502f1cb15588cf21071ab4c3959901"
	var receipt := HISTORY.reference_for_checkpoint(ASCHENTAL, "satellite_crash_site", PREVIOUS)
	_check(receipt.get("kind") == HISTORY.ASCHENTAL_REFERENCE_KIND, "Aschental recognizes the exact checkpoint from before the relief")
	var previous := HISTORY.load_previous(ASCHENTAL, receipt)
	if not _check_value(previous != null and not previous.get_place_presentation().has("aschental_reference"),
		"existing Aschental checkpoint restores its original terrain and presentation"):
		return
	var previous_registry := _registry(previous)
	_check(previous_registry.get_checkpoint_map_fingerprint() == PREVIOUS
		and current.get_checkpoint_map_fingerprint() != PREVIOUS,
		"Aschental retains the complete old registry identity after the terrain replacement")
	previous_registry.free()


func _verify_history(path: String, current: Node) -> void:
	var expected: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(HISTORY.FIXTURES_REFERENCES[path]))
	var receipt := HISTORY.reference_for_checkpoint(path, expected.map_id, expected.fingerprint)
	_check(receipt.get("kind") == HISTORY.FIXTURES_KIND and receipt.get("fingerprint") == expected.fingerprint,
		path.get_file() + " selects the exact previous fixture checkpoint")
	var previous := HISTORY.load_previous(path, receipt)
	if not _check_value(previous != null, path.get_file() + " reconstructs its previous map"):
		return
	var previous_registry := _registry(previous)
	_check(previous_registry.get_checkpoint_map_fingerprint() == expected.fingerprint
		and current.get_checkpoint_map_fingerprint() != expected.fingerprint,
		path.get_file() + " distinguishes old and current fixture fingerprints")
	previous_registry.free()


func _verify_solid_prop(id: String, expected: Array, props: Array, dressing: Node3D, registry: Node) -> void:
	var spec := _prop_spec(props, id)
	var node := _prop_node(spec, dressing)
	if not _check_value(node != null, id + " instantiates its authored model"):
		return
	_check(node.scale.is_equal_approx(Vector3.ONE * float(expected[0]))
		and is_equal_approx(node.rotation_degrees.y, float(spec.rotation_degrees)),
		id + " uses its calibrated scale and authored heading")
	var cell := _hex_at_plane(_point(spec.center))
	var tile := registry.get_tile_at_grid(cell) as TerrainTileData
	_check(tile != null and not registry.is_walkable(cell) and registry.blocks_los_at_grid(cell)
		and int(tile.cover_value) >= int(expected[1]), id + " owns its saved movement, sight and cover cell")


func _verify_wreck(props: Array, view: Node, dressing: Node3D, registry: Node) -> void:
	var spec := _prop_spec(props, "freighter_hull")
	var wreck := view.call("get_authored_resource_visual", WRECK_ID) as Node3D
	var hull_count := 0
	for child: Node in dressing.get_children():
		if child.scene_file_path == spec.get("path"):
			hull_count += 1
	_check(wreck != null and wreck == _prop_node(spec, dressing) and hull_count == 1,
		"Aschental binds the single visible wreck to its resource identity")
	var access: Array = spec.get("resource_access_grid", [])
	if not _check_value(access.size() == 2, "Aschental stores a dedicated salvage approach"):
		return
	var field := Vector2i(int(access[0]), int(access[1]))
	var hull_neighbor := false
	for neighbor: Vector2i in HEX.neighbors(field):
		var tile := registry.get_tile_at_grid(neighbor) as TerrainTileData
		if tile != null and tile.get("object_type_id") == "resource_wreck_solid":
			hull_neighbor = true
			break
	_check(hull_neighbor and registry.is_walkable(field) and not registry.blocks_los_at_grid(field),
		"Aschental salvage approach is walkable and directly beside the wreck")
	var route := PATHFINDER.new().find_path(REGIONAL_STARTS[ASCHENTAL], field, registry)
	_check(not route.is_empty() and route.back() == field,
		"Aschental salvage approach is reachable from the campaign landing field")


func _verify_aschental_feedback(props: Array, map: TerrainMapData, dressing: Node3D) -> void:
	var generator := _prop_node(_prop_spec(props, "power"), dressing)
	if _check_value(generator != null, "Aschental instantiates the reference generator"):
		var limit := DRESSING.mesh_bounds(generator, generator).size * generator.scale.abs()
		for id in ["container_stack", "container_petrol", "container_orange"]:
			var cargo := _prop_node(_prop_spec(props, id), dressing)
			if not _check_value(cargo != null, "Aschental retains compact cargo " + id):
				continue
			var size := DRESSING.mesh_bounds(cargo, cargo).size * cargo.scale.abs()
			_check(size.x <= limit.x + 0.002 and size.y <= limit.y + 0.002 and size.z <= limit.z + 0.002,
				id + " remains within the generator's measured dimensions")
	_check(_prop_spec(props, "container_stack_oben").is_empty(), "Aschental no longer towers a second container above its cargo")
	var count := 0
	var revised: Array = props + map.get_place_presentation().get("structures", [])
	for item: Dictionary in revised:
		if not item.has("rounded_roof"):
			continue
		count += 1
		var node := _prop_node(item, dressing)
		var roof := node.find_child("Dach", true, false) as MeshInstance3D if node != null else null
		var asset := ROOFS.HOME if node != null and node.scene_file_path == ROOFS.HOME_MODEL else ROOFS.HALL
		_check(roof != null and roof.mesh == ROOFS.source_mesh(asset) and roof.visible,
			"Aschental standalone building %d exposes the authored roof" % count)
	_check(count == 2, "Aschental checks both standalone buildings requested in the feedback")
	var pump_station := _prop_node(_prop_spec(props, "aschental_pumpstation"), dressing)
	if not _check_value(pump_station != null, "Aschental instantiates its reviewed pump station"):
		return
	for id in ["Homepoddach", "Gangdach", "Kreuzungsdach", "Werkstattdach"]:
		var panel := pump_station.find_child(id, true, false) as MeshInstance3D
		_check(panel != null and panel.has_meta(&"reference_roof") and panel.visible,
			"Aschental " + id + " shows the authored roof in its existing cutaway hierarchy")
	_check(pump_station.find_child("Ansaugfilter", true, false) != null
		and pump_station.find_child("Ansaugsockel_im_Kies", true, false) == null,
		"Aschental intake uses the revised filter at the existing pipe")


func _verify_gates(props: Array, dressing: Node3D, registry: Node) -> void:
	var count := 0
	for spec: Dictionary in props:
		if spec.get("asset") != "fh_gate":
			continue
		count += 1
		var label := "Kestrel yard gate %d" % count
		var gate := _prop_node(spec, dressing)
		if not _check_value(gate != null, label + " instantiates its authored frame"):
			continue
		var first_contact := INF
		for px: float in [-0.95, 0.0, 0.95]:
			for pz: float in [-0.15, -0.10, 0.0, 0.10]:
				var contact_y := _mesh_clearance(gate, Vector2(px, pz))
				first_contact = minf(first_contact, contact_y)
		var clearance := first_contact / SCALE.UNITS_PER_METER
		_check(clearance >= 2.095 and clearance <= 2.22,
			label + " has 2.10 m measured clearance below the frame and lamps (%.3f m)" % clearance)
		var center := _point(spec.center)
		var across := Vector2(sin(gate.rotation.y), cos(gate.rotation.y))
		var gate_cell := _hex_at_plane(center)
		var along := Vector2(across.y, -across.x)
		var first := _hex_at_plane(center - across)
		var second := _hex_at_plane(center + across)
		var pathfinder := PATHFINDER.new()
		var forward := pathfinder.find_path(first, second, registry)
		var reverse := pathfinder.find_path(second, first, registry)
		_check(registry.is_walkable(gate_cell) and not registry.blocks_los_at_grid(gate_cell)
			and not forward.is_empty() and not reverse.is_empty()
			and _crosses_opening(forward, center, across, along)
			and _crosses_opening(reverse, center, across, along)
			and forward.back() == second and reverse.back() == first,
			label + " lets the route cross the real opening in both directions")
		for side: int in [-1, 1]:
			var plane_position := center + along * 1.4 * side
			var nearest := _hex_at_plane(plane_position)
			var footprint := HEX.neighbors(nearest)
			footprint.push_front(nearest)
			var support_blocked := false
			for cell: Vector2i in footprint:
				var tile := registry.get_tile_at_grid(cell) as TerrainTileData
				var sample := HEX.axial_to_plane(Vector2(cell))
				if sample.distance_to(plane_position) <= 0.72 and tile != null and int(tile.cover_value) >= 60:
					support_blocked = support_blocked or (not registry.is_walkable(cell) and registry.blocks_los_at_grid(cell))
			_check(support_blocked, label + " registers support %d as solid cover" % side)
	_check(count == 2, "Kestrel checks both authored yard gates")


func _crosses_opening(path: Array, center: Vector2, normal: Vector2, width_axis: Vector2) -> bool:
	for index in range(1, path.size()):
		var first := HEX.axial_to_plane(Vector2(path[index - 1])) - center
		var second := HEX.axial_to_plane(Vector2(path[index])) - center
		var a := first.dot(normal)
		var b := second.dot(normal)
		if a * b <= 0.0 and not is_equal_approx(a, b):
			var crossing := first.lerp(second, a / (a - b))
			if absf(crossing.dot(width_axis)) <= 1.0:
				return true
	return false


func _mesh_clearance(gate: Node3D, sample: Vector2) -> float:
	var lowest := INF
	var gate_space := gate.global_transform.affine_inverse()
	var from := Vector3(sample.x, 0.01, sample.y)
	var to := Vector3(sample.x, 4.0, sample.y)
	for node: MeshInstance3D in gate.find_children("*", "MeshInstance3D", true, false):
		var faces := node.mesh.get_faces()
		var local_to_gate := gate_space * node.global_transform
		for index in range(0, faces.size(), 3):
			var hit: Variant = Geometry3D.segment_intersects_triangle(from, to,
				local_to_gate * faces[index], local_to_gate * faces[index + 1], local_to_gate * faces[index + 2])
			if hit is Vector3:
				lowest = minf(lowest, float(hit.y) * gate.scale.y)
	return lowest


func _verify_polisa(map: TerrainMapData, dressing: Node3D, registry: Node) -> void:
	var facts: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(POLISA_FURNISHINGS))
	var origin := _point(facts.origin_plane)
	var station := _prop_node(map.get_place_presentation().get("props", [])[0], dressing)
	_check(station != null and station.get("field_layout") == true
		and station.find_child("PolisarModel", true, false) != null,
		"Polisa renders the physical furnishing layout")
	var map_source: Variant = JSON.parse_string(FileAccess.get_file_as_string(POLISA))
	var place_world: Dictionary = Dictionary(map_source.get("place_world", {})) if map_source is Dictionary else {}
	_check(String(facts.get("revision", "")) == String(place_world.get("layout_revision", "-")),
		"Polisa furnishing facts belong to the active layout revision " + String(place_world.get("layout_revision", "")))
	var shops: Dictionary = facts.get("shop_modules", {})
	var counts := {}
	# Generierte Einrichtung bleibt nur in Räumen ohne Tripo-Originalladen; jede verbliebene braucht Sperre und Spielmaß.
	for item: Dictionary in facts.furniture:
		_check(not shops.has(String(item.room)), "Polisa fixture " + String(item.id) + " is not hidden inside an original shop model")
		var rectangle: Array = item.rect
		var center := (Vector2(float(rectangle[0]), float(rectangle[1]))
			+ Vector2(float(rectangle[2]), float(rectangle[3]))) * 0.5
		var cell := _hex_at_plane(origin + center)
		var tile := registry.get_tile_at_grid(cell) as TerrainTileData
		_check(tile != null and not registry.is_walkable(cell), "Polisa fixture " + String(item.id) + " has a saved blocker")
		var physical_height := float(item.height) / SCALE.UNITS_PER_METER
		match String(item.kind):
			"counter":
				_check(physical_height >= 0.75 and physical_height <= 1.25, String(item.id) + " has a human-height worktop")
			"bench":
				_check(physical_height >= 0.38 and physical_height <= 0.57, String(item.id) + " has a human-height seat")
	# Eingebaute Möbel der aktiven Station (Klinik und Verwaltung aus den Tripo-Originalscans).
	for item: Dictionary in facts.get("fitout", []):
		var cell := _hex_at_plane(origin + _point(item.center))
		var tile := registry.get_tile_at_grid(cell) as TerrainTileData
		_check(tile != null and not registry.is_walkable(cell),
			"Polisa fitout %s at %s has a saved blocker (Hex %s)" % [item.kind, str(item.center), str(cell)])
		counts[item.kind] = int(counts.get(item.kind, 0)) + 1
	_verify_polisa_room_blockers(map, registry, origin, String(facts.get("revision", "")))
	_check(shops.size() == facts.rooms.size() and counts.get("bed", 0) > 0 and counts.get("terminal", 0) > 0
		and counts.get("cabinet", 0) > 0, "Polisa checks original shops plus bed, cabinet and terminal fitout")
	var entrance: Vector2i = registry.world_to_grid(map.get_marker_position("trade_service"))
	var pathfinder := PATHFINDER.new()
	for room: Dictionary in facts.rooms:
		var access := _hex_at_plane(origin + _point(room.service_anchor))
		var nearby := HEX.neighbors(access)
		nearby.push_front(access)
		var accessible := false
		for candidate: Vector2i in nearby:
			if not registry.is_walkable(candidate):
				continue
			var route := pathfinder.find_path(entrance, candidate, registry)
			if not route.is_empty() and route.back() == candidate:
				accessible = true
				break
		_check(accessible, "Polisa furnished room " + String(room.id) + " has a walkable service approach")


## Theken und Regale der Tripo-Läden sowie Wände und Möbel von Verwaltung und Klinik.
## Die Ladensperren stehen nur in der unkompilierten Layoutdatei (build_candidate.py übernimmt
## shop_modules[*].blocked_cells in die Karte und lässt sie in der kompilierten Datei weg).
## Raumblocker: jedes Hex, dessen Fläche ein Blockerrechteck schneidet, ist gesperrt (dieselbe
## Hex-gegen-Rechteck-Regel wie im Kompilierer).
func _verify_polisa_room_blockers(map: TerrainMapData, registry: Node, origin: Vector2, revision: String) -> void:
	var source: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(POLISA_LAYOUT_SOURCE))
	_check(String(source.get("revision", "")) == revision, "Polisa layout source matches the compiled revision " + revision)
	var shop_cells: Dictionary = {}
	for shop_id: String in Dictionary(source.get("shop_modules", {})):
		var cells: Array[Vector2i] = []
		for raw: Array in source.shop_modules[shop_id].get("blocked_cells", []):
			cells.append(Vector2i(int(raw[0]), int(raw[1])))
		shop_cells[shop_id] = cells
	var room_rects: Dictionary = {}
	for room_id: String in ["administration", "medical"]:
		var rects: Array[Rect2] = []
		for bounds: Array in Dictionary(source.get(room_id, {})).get("blockers", []):
			rects.append(Rect2(float(bounds[0]), float(bounds[1]), float(bounds[2]) - float(bounds[0]), float(bounds[3]) - float(bounds[1])))
		room_rects[room_id] = rects
	var tiles: Array = map.get_tiles()
	var report := _polisa_blocker_report(registry, tiles, origin, shop_cells, room_rects)
	for id: String in report.checked:
		_check(int(report.checked[id]) > 0 and Array(report.open[id]).is_empty(),
			"Polisa %s blocks all %d saved cells (open: %s)" % [id, int(report.checked[id]), str(report.open[id])])
	_check(shop_cells.size() == 5 and room_rects.administration.size() > 0 and room_rects.medical.size() > 0,
		"Polisa checks five shop modules plus administration and clinic blockers")
	# Selbsttest im Speicher: eine begehbar gemachte Ladenzelle muss die Prüfung rot machen.
	var probe_cell := Vector2i(2147483647, 2147483647)
	for cell: Vector2i in shop_cells.get("infantry", []):
		if registry.get_tile_at_grid(cell) != null:
			probe_cell = cell
			break
	var probe_tile := registry.get_tile_at_grid(probe_cell) as TerrainTileData
	if probe_tile == null:
		_check(false, "Polisa blocker self-test finds a saved infantry cell")
		return
	var saved_walkable: bool = probe_tile.walkable
	probe_tile.walkable = true
	var mutated := _polisa_blocker_report(registry, tiles, origin, shop_cells, room_rects)
	probe_tile.walkable = saved_walkable
	_check(Array(mutated.open.infantry).has(probe_cell) and not registry.is_walkable(probe_cell),
		"Polisa blocker check turns red for an in-memory walkable shop cell %s" % str(probe_cell))


func _polisa_blocker_report(registry: Node, tiles: Array, origin: Vector2, shop_cells: Dictionary, room_rects: Dictionary) -> Dictionary:
	var checked := {}
	var open := {}
	for shop_id: String in shop_cells:
		checked[shop_id] = 0
		open[shop_id] = []
		for cell: Vector2i in shop_cells[shop_id]:
			if registry.get_tile_at_grid(cell) == null:
				continue
			checked[shop_id] += 1
			if registry.is_walkable(cell):
				open[shop_id].append(cell)
	for room_id: String in room_rects:
		checked[room_id] = 0
		open[room_id] = []
	for tile: TerrainTileData in tiles:
		var cell := Vector2i(tile.grid_position)
		var local := HEX.axial_to_plane(Vector2(cell)) - origin
		for room_id: String in room_rects:
			for bounds: Rect2 in room_rects[room_id]:
				if _hex_overlaps_rect(local, bounds):
					checked[room_id] += 1
					if registry.is_walkable(cell):
						open[room_id].append(cell)
					break
	return {"checked": checked, "open": open}


## Trennachsentest wie overlaps() in art/polisar_r09_20261114/build_candidate.py.
func _hex_overlaps_rect(center: Vector2, bounds: Rect2) -> bool:
	if absf(center.x - bounds.get_center().x) > bounds.size.x * 0.5 + 0.6 or absf(center.y - bounds.get_center().y) > bounds.size.y * 0.5 + 0.6:
		return false
	var poly: Array[Vector2] = []
	for i in 6:
		var angle := deg_to_rad(30.0 + 60.0 * i)
		poly.append(center + Vector2(cos(angle), sin(angle)) / sqrt(3.0))
	var box: Array[Vector2] = [bounds.position, Vector2(bounds.end.x, bounds.position.y), bounds.end, Vector2(bounds.position.x, bounds.end.y)]
	var axes: Array[Vector2] = [Vector2(1, 0), Vector2(0, 1)]
	for i in 6:
		var a := poly[i]
		var b := poly[(i + 1) % 6]
		axes.append(Vector2(a.y - b.y, b.x - a.x))
	for axis: Vector2 in axes:
		var a_min := INF; var a_max := -INF; var b_min := INF; var b_max := -INF
		for p: Vector2 in poly:
			a_min = minf(a_min, p.dot(axis)); a_max = maxf(a_max, p.dot(axis))
		for p: Vector2 in box:
			b_min = minf(b_min, p.dot(axis)); b_max = maxf(b_max, p.dot(axis))
		if a_max <= b_min + 1e-6 or b_max <= a_min + 1e-6:
			return false
	return true


func _prop_spec(props: Array, id: String) -> Dictionary:
	for prop: Dictionary in props:
		if prop.get("asset") == id:
			return prop
	return {}


func _prop_node(spec: Dictionary, dressing: Node3D) -> Node3D:
	if spec.is_empty():
		return null
	var point := _point(spec.center)
	for child: Node3D in dressing.get_children().filter(func(node: Node) -> bool: return node is Node3D):
		if child.scene_file_path == spec.get("path", spec.get("model")) \
				and Vector2(child.position.x, child.position.z).is_equal_approx(point):
			return child
	return null


func _point(values: Array) -> Vector2:
	return Vector2(float(values[0]), float(values[1]))


func _hex_at_plane(point: Vector2) -> Vector2i:
	return HEX.round_axial(HEX.plane_to_axial(point))


func _check_value(value: bool, label: String) -> bool:
	_check(value, label)
	return value

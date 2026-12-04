extends SceneTree

const BASE_VISUAL = preload("res://scenes/terrain/polisa_station_clinic_visual.tscn")
const CANDIDATE_VISUAL = preload("res://scenes/terrain/polisa_station_original_lobby_candidate_visual.tscn")
const FIELD = preload("res://scripts/terrain/field_asset_scale.gd")
const HEX = preload("res://scripts/terrain/hex_grid.gd")
const ACCESS = preload("res://scripts/mission/polisa_globe_access.gd")
const MAP = preload("res://scripts/terrain/terrain_map_data.gd")
const REGISTRY = preload("res://scripts/terrain/terrain_registry.gd")
const PREVIOUS = preload("res://scripts/mission/field_scale_checkpoint_map.gd")
const PERSON = preload("res://Assets/curated/frontier_illustrated_20261101/citizens_pass02/operator.glb")
const BASE_MAP := "res://maps/polisa_station.json"
const CLINIC_HISTORY := "res://data/reference/field_scale_legacy/polisa_before_original_modules.json"
const CANDIDATE_MAP := "res://output/native_glut_maps/polisar_r09_20261114/polisa_original_lobby_candidate.json"
const LOBBY_ASSET := "res://Assets/curated/polisar_r09_20261114/polisar_lobby_tripo.glb"
const LOBBY_FACTS := "res://art/polisar_r09_20261114/layout_original_lobby.json"
const ORIGIN := Vector2(0, -70)
const GLOBE := Vector2i(35, -69)
const FIELD_PERSON_HEIGHT := 1.8 * FIELD.UNITS_PER_METER

var passed := 0
var failed := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var facts: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LOBBY_FACTS))
	var archive := OS.get_cmdline_user_args().has("--archived-compact")
	var compact := archive or OS.get_cmdline_user_args().has("--active")
	var active_map: TerrainMapData
	if archive:
		var reference := PREVIOUS.reference_for_checkpoint(BASE_MAP, PREVIOUS.POLISA_MAP_ID,
			PREVIOUS.POLISA_BEFORE_TRIPO_PRODUCTION_FINGERPRINT)
		active_map = PREVIOUS.load_previous(BASE_MAP, reference)
	elif compact:
		active_map = MAP.load_from_file(BASE_MAP)
	_check_map(facts, compact, active_map)
	var world := Node3D.new()
	root.add_child(world)
	var before: Node3D = BASE_VISUAL.instantiate()
	world.add_child(before)
	var old_structure := before.get_node_or_null("PolisarModel/Struktur_Innenbereich") as MeshInstance3D
	_check(old_structure != null and old_structure.visible and before.get_node_or_null("PolisarModel/PolisarOriginalLobby") == null,
		"Current clinic visuals keep the previous support and globe")
	var output := OS.get_environment("SB_POLISAR_TRIPO_LOBBY_OUTPUT")
	if not output.is_empty():
		_configure_view(world)
		await _capture(output.path_join("lobby-before.png"))
	before.free()
	var scene: PackedScene = CANDIDATE_VISUAL
	if compact:
		var props: Array = active_map.get_place_presentation().get("props", []) if active_map != null else []
		scene = load(String(props[0].path)) if not props.is_empty() else null
	_check(scene != null, "The intended lobby visual scene is available")
	if scene == null:
		world.free()
		quit(1)
		return
	var candidate: Node3D = scene.instantiate()
	world.add_child(candidate)
	var model := candidate.get_node("PolisarModel")
	var support := model.get_node_or_null("Struktur_Innenbereich") as MeshInstance3D
	var lobby := model.get_node_or_null("PolisarOriginalLobby/Tripo_Globuslobby") as MeshInstance3D
	var has_candidate_support: bool = model.has_node("PolisarLobbyCandidateSupport")
	_check(lobby != null and support != null and has_candidate_support == (not compact) and support.visible == compact,
		"The intended support is loaded together with the original lobby")
	if compact:
		_check_active_modules(candidate, model)
	if lobby != null:
		var bounds := lobby.get_aabb()
		var extent: Array = facts.extent
		_check(bounds.size.is_equal_approx(Vector3(float(extent[0]), float(extent[1]), float(extent[2]))),
			"Godot import preserves the measured uniform sizing")
		_check(absf(bounds.get_center().z - 10.0) < .02 and absf(bounds.get_center().x) < .02,
			"The imported lobby surrounds the unchanged globe anchor")
		_check(lobby.mesh.surface_get_array_index_len(0) / 3 == int(facts.triangles), "Imported triangle count matches the repaired original asset")
		_check(lobby.find_children("*", "CollisionObject3D", true, false).is_empty() and ResourceLoader.get_dependencies(LOBBY_ASSET).is_empty(),
			"The visual has no collision owner and uses its embedded original texture")
	if not output.is_empty():
		await _capture(output.path_join("lobby-after.png"))
	if compact:
		await _check_walkable_floor(candidate, active_map)
	world.free()
	await process_frame
	print("POLISA_TRIPO_LOBBY passed=", passed, " failed=", failed)
	quit(0 if failed == 0 else 1)


func _check_active_modules(station: Node3D, model: Node3D) -> void:
	var support_nodes := []
	for child: Node in model.get_children():
		if child is MeshInstance3D:
			support_nodes.append(String(child.name))
	support_nodes.sort()
	_check(support_nodes == ["Achsanbindung", "Bodenmarkierungen", "Struktur_Innenbereich", "Tripo_Behandlungsliege_2",
		"Tripo_Behandlungsliege_3", "Tripo_Datenterminal_1", "Tripo_Klinikablage_4", "Tripo_Klinikablage_5"],
		"Active map loads the Tripo connections without the old station model or dock heads")
	_check(not station.has_node("PolisarMapExtent") and not station.has_node("PolisarStars"),
		"The active space view leaves the old extent and star meshes out of the station scene")
	_check(model.find_children("administration_corridor_*", "Node3D", false, false).size() == 4
		and model.find_children("medical_corridor_*", "Node3D", false, false).size() == 4
		and station.has_node("PolisaRoom_administration") and station.has_node("PolisaRoom_medical")
		and not station.has_node("AdministrationDoorFrame") and not station.has_node("MedicalDoorFrame"),
		"Both Tripo corridors reach their service modules with a single set of doorframes")
	_check(station.find_children("PolisaOriginalShop_*", "Node3D", false, false).size() == 5
		and station.has_node("PolisaKitRing") and station.has_node("PolisaKitRingRight")
		and station.find_children("PolisaOriginalSolar_*", "Node3D", false, false).size() == 2
		and station.find_children("PolisaOriginalTankBay_*", "Node3D", false, false).size() == 2,
		"All five shops and the Tripo hardware at both sides are present")
	var pads := model.get_node_or_null("PolisarTripoPads")
	_check(pads != null and pads.has_node("Polisar_M_L_Connectors")
		and pads.find_children("Tripo_polisa_pad_*", "MeshInstance3D", false, false).size() == 4,
		"The active scene uses the same M/L and four Tripo S deck meshes")
	_check(station.find_children("*", "CollisionObject3D", true, false).is_empty(),
		"The visual scene contains no separate collision owner")


func _check_walkable_floor(station: Node3D, map: TerrainMapData) -> void:
	# Add collision only to the fixture. The product scene remains visual-only.
	for mesh: MeshInstance3D in station.find_children("*", "MeshInstance3D", true, false):
		if mesh.mesh == null or not mesh.is_visible_in_tree():
			continue
		var path := String(station.get_path_to(mesh))
		if path.begins_with("PolisaKit") or path.begins_with("PolisaOriginalSolar") or path.begins_with("PolisaOriginalTankBay"):
			continue
		mesh.create_trimesh_collision()
	await physics_frame
	await physics_frame
	var physics := station.get_world_3d().direct_space_state
	var checked := 0
	var unsupported: Array[Vector2i] = []
	for tile: TerrainTileData in map.get_tiles():
		if not tile.walkable:
			continue
		checked += 1
		var plane := HEX.axial_to_plane(Vector2(tile.grid_position)) - ORIGIN
		var query := PhysicsRayQueryParameters3D.create(Vector3(plane.x, .40, plane.y), Vector3(plane.x, -.20, plane.y))
		if physics.intersect_ray(query).is_empty():
			unsupported.append(tile.grid_position)
	_check(checked > 0 and unsupported.is_empty(),
		"All %d walkable hex centres have a visible floor (unsupported: %s)" % [checked, unsupported.slice(0, 12)])


func _check_map(facts: Dictionary, compact: bool, active_map: TerrainMapData) -> void:
	var base: TerrainMapData
	if FileAccess.file_exists(CLINIC_HISTORY):
		var reference := PREVIOUS.reference_for_checkpoint(BASE_MAP, PREVIOUS.POLISA_MAP_ID,
			PREVIOUS.POLISA_BEFORE_ORIGINAL_MODULES_FINGERPRINT)
		base = PREVIOUS.load_previous(BASE_MAP, reference)
	else:
		base = MAP.load_from_file(BASE_MAP)
	var map: TerrainMapData = active_map if compact else MAP.load_from_file(CANDIDATE_MAP)
	_check(base != null and map != null and not base.has_load_issue() and not map.has_load_issue(),
		"Historical clinic and lobby map both load")
	if base == null or map == null or base.has_load_issue() or map.has_load_issue():
		return
	var prior_world: Dictionary = base.get("_extension_metadata").get("place_world", {})
	var current_world: Dictionary = map.get("_extension_metadata").get("place_world", {})
	var expected_revision := "polisar_shops_extra" if compact else "polisar_original_lobby"
	_check(prior_world.get("layout_revision") == "polisar_clinic" and current_world.get("layout_revision") == expected_revision,
		"Original clinic and lobby layout identities are separate")
	_check(base.get_markers() == map.get_markers() and base.get_grid_origin() == map.get_grid_origin(),
		"All station markers including pads, clinic, trade and administration preserve their exact anchors")
	var terrain = REGISTRY.new()
	root.add_child(terrain)
	var size: Dictionary = map.get_tile_size()
	terrain.configure_iso_grid(map.get_grid_origin(), size.half_width, size.half_height, map.get_grid_topology())
	for tile in map.get_tiles():
		terrain.register_tile(tile)
	var requested := {"west": [Vector2(-7.3, 10), Vector2(-3.2, 10)], "east": [Vector2(7.3, 10), Vector2(3.2, 10)],
		"front": [Vector2(0, 17.4), Vector2(0, 13.7)], "rear": [Vector2(0, 2.4), Vector2(0, 6.4)]}
	var inside: Dictionary = {}
	for name: String in requested:
		var endpoints: Array = requested[name]
		var start := _grid(endpoints[0])
		var finish := _grid(endpoints[1])
		var top_left: Vector2 = endpoints[0].min(endpoints[1]) - Vector2.ONE * 1.25
		var extent: Vector2 = endpoints[0].max(endpoints[1]) + Vector2.ONE * 1.25 - top_left
		_check(_reachable(terrain, start, finish, Rect2(top_left, extent)), "Hex navigation crosses the original " + name + " door within its approach")
		var door: Dictionary = facts.doors[name]
		_check(float(door.sampled_clear_height) >= 2.10 * FIELD.UNITS_PER_METER and float(door.width) >= 2.5,
			"Original " + name + " door meets the clearance at character scale")
		inside[name] = finish
	var all_blocked := true
	for cell: Array in facts.blocked_grid_positions:
		all_blocked = all_blocked and not terrain.is_walkable(Vector2i(int(cell[0]), int(cell[1])))
	_check(all_blocked and not terrain.is_walkable(GLOBE) and not terrain.is_walkable(_grid(Vector2(5.5, 14.0))),
		"All measured wall and furniture blockers, including the actual globe plinth, block movement")
	var interior := Rect2(-4, 6, 8, 8)
	_check(_reachable(terrain, inside.front, inside.west, interior) and _reachable(terrain, inside.front, inside.east, interior)
		and _reachable(terrain, inside.rear, inside.west, interior) and _reachable(terrain, inside.rear, inside.east, interior),
		"Both sides of the original globe have a connected indoor route")
	var ground := {"units_by_id": {}, "occupant_by_grid": {}, "terrain_revision": terrain.get_revision()}
	var recruit: Dictionary = ACCESS.resolve("polisa", GLOBE, [{"unit_id": "local", "grid": inside.front, "fit": true}], terrain, ground)
	_check(recruit.get("ok", false) and _reachable(terrain, inside.front, recruit.spawn_grid, interior),
		"Existing recruitment access finds a reachable indoor recruit beside the same globe")
	var trade := _grid(Vector2(0, 17))
	_check(_reachable(terrain, trade, inside.front, Rect2(-2, 12, 4, 9)) and terrain.is_walkable(_grid(Vector2(0, -2))),
		"Trade approach and existing central shop threshold remain free")
	terrain.free()


func _grid(local: Vector2) -> Vector2i:
	return HEX.round_axial(HEX.plane_to_axial(local + ORIGIN))


func _reachable(terrain: Node, start: Vector2i, finish: Vector2i, area: Rect2) -> bool:
	if not terrain.is_walkable(start) or not terrain.is_walkable(finish):
		return false
	var queue: Array[Vector2i] = [start]
	var visited: Dictionary = {start: true}
	while not queue.is_empty():
		var grid: Vector2i = queue.pop_front()
		if grid == finish:
			return true
		for next: Vector2i in terrain.get_legal_hex_neighbors(grid):
			if not visited.has(next) and terrain.is_walkable(next) and area.has_point(HEX.axial_to_plane(Vector2(next)) - ORIGIN):
				visited[next] = true
				queue.append(next)
	return false


func _configure_view(world: Node3D) -> void:
	root.size = Vector2i(1600, 900)
	var daylight := WorldEnvironment.new()
	daylight.environment = Environment.new()
	daylight.environment.background_mode = Environment.BG_COLOR
	daylight.environment.background_color = Color("111822")
	daylight.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	daylight.environment.ambient_light_color = Color("aebac7")
	daylight.environment.ambient_light_energy = .66
	world.add_child(daylight)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-50, 30, 0)
	light.light_energy = 1.15
	world.add_child(light)
	var camera := Camera3D.new()
	world.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 23.0
	var focus := Vector3(0, 0, 10.0)
	camera.position = focus + Vector3(14, 24, 21)
	camera.look_at(focus)
	camera.current = true
	var person: Node3D = PERSON.instantiate()
	world.add_child(person)
	var bounds := AABB()
	for part: MeshInstance3D in person.find_children("*", "MeshInstance3D", true, false):
		var part_bounds: AABB = part.global_transform * part.get_aabb()
		bounds = part_bounds if not bounds.has_volume() else bounds.merge(part_bounds)
	_check(bounds.has_volume(), "A field character provides the native 1.80 m scale reference")
	if bounds.has_volume():
		var scale := FIELD_PERSON_HEIGHT / bounds.size.y
		person.scale = Vector3.ONE * scale
		person.position = Vector3(-.55, .04 - bounds.position.y * scale, 17.7)


func _capture(path: String) -> void:
	for frame in 8:
		await process_frame
	await RenderingServer.frame_post_draw
	var texture := root.get_texture().get_image()
	_check(texture != null and not texture.is_empty() and texture.save_png(path) == OK, "Native capture saved " + path.get_file())


func _check(condition: bool, label: String) -> void:
	if condition:
		passed += 1
	else:
		failed += 1
	print("PASS " if condition else "FAIL ", label)

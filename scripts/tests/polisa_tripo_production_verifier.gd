extends "res://scripts/tests/polisa_tripo_lobby_verifier.gd"
## The compiler keeps the candidate outside the regular campaign route until the
## entire assembly has passed its Godot checks. --lobby-only validates the room.

const PRODUCTION_MAP := "res://output/native_glut_maps/polisar_r09_20261114/tripo_production/polisa_station_tripo_production.json"
const PRODUCTION_FACTS := "res://art/polisar_r09_20261114/layout_tripo_production_compiled.json"
const NETWORK_FACTS := "res://art/polisar_r09_20261114/layout_tripo_network_compiled.json"
const PRODUCTION_LOBBY := "res://Assets/curated/polisar_r09_20261114/polisar_lobby_tripo_large.glb"
const DIRECTIONS := {"west": Vector2.RIGHT, "east": Vector2.LEFT, "front": Vector2.UP, "rear": Vector2.DOWN}


func _run() -> void:
	var active := MAP.load_from_file(BASE_MAP)
	var active_revision: String = active.get("_extension_metadata").get("place_world", {}).get("layout_revision", "") if active != null else ""
	var network := active_revision == "polisar_tripo_network"
	var use_active := active_revision == "polisar_tripo_production" or network
	var map := active if use_active else MAP.load_from_file(PRODUCTION_MAP)
	var maps_valid := map != null and not map.has_load_issue() and active != null and not active.has_load_issue()
	_check(maps_valid, "Regular and compiled production station maps load")
	if not maps_valid:
		quit(1)
		return
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(NETWORK_FACTS if network else PRODUCTION_FACTS))
	var facts: Dictionary = data.production_lobby
	var terrain = _registry(map)
	var old_identity := PREVIOUS.POLISA_BEFORE_TRIPO_NETWORK_FINGERPRINT if network else PREVIOUS.POLISA_BEFORE_TRIPO_PRODUCTION_FINGERPRINT
	var historical := PREVIOUS.reference_for_checkpoint(BASE_MAP, PREVIOUS.POLISA_MAP_ID, old_identity)
	var past := PREVIOUS.load_previous(BASE_MAP, historical)
	_check(past != null and map.get_markers() == past.get_markers() and map.get_grid_origin() == past.get_grid_origin()
		and map.get_grid_topology() == past.get_grid_topology() and map.get_tile_size() == past.get_tile_size(),
		"Production layout preserves the original grid and all land, trade, service and return markers")
	if past != null:
		var restored = _registry(past)
		var old_visual := "polisa_station_tripo_production" if network else "polisa_station_shops_extra"
		_check(restored.get_checkpoint_map_fingerprint() == old_identity
			and past.get_place_presentation().props[0].path == "res://scenes/terrain/" + old_visual + "_visual.tscn",
			"An already landed visit restores the old registry identity and visual scene")
		restored.free()
	var approach := _grid(Vector2(0, 13.7))
	var rear := _grid(Vector2(0, 6.4))
	var blocked: bool = not terrain.is_walkable(GLOBE)
	_check(blocked and _reachable(terrain, approach, rear, Rect2(Vector2(-4.5, 5.5), Vector2(5.25, 9.0)))
		and _reachable(terrain, approach, rear, Rect2(Vector2(-.75, 5.5), Vector2(5.25, 9.0))),
		"The globe blocks movement while both sides around it connect")
	var access := ACCESS.resolve("polisa", GLOBE, [{"unit_id": "local", "grid": approach, "fit": true}], terrain,
		{"units_by_id": {}, "occupant_by_grid": {}, "terrain_revision": terrain.get_revision()})
	_check(access.get("ok", false), "The existing service owner reaches the globe and a free recruit position")
	for name: String in DIRECTIONS:
		var door: Dictionary = facts.doors[name]
		var center := Vector2(float(door.center[0]), float(door.center[1]))
		var inward: Vector2 = DIRECTIONS[name]
		var outside := center - inward * 1.25
		var inside := center + inward * 1.25
		var rect := Rect2(outside.min(inside) - Vector2.ONE * 1.0, (outside - inside).abs() + Vector2.ONE * 2.0)
		_check(_reachable(terrain, _grid(outside), _grid(inside), rect), "Hex navigation crosses the qualified " + name + " door")
	terrain.free()
	var lobby: PackedScene = load(PRODUCTION_LOBBY)
	_check(lobby != null and FileAccess.get_sha256(PRODUCTION_LOBBY) == facts.mesh_sha256,
		"The imported lobby belongs to the exact geometry measured for this map")
	if lobby != null:
		var world := Node3D.new()
		root.add_child(world)
		var room: Node3D = lobby.instantiate()
		room.position = Vector3(float(facts.center[0]), float(facts.floor_height), float(facts.center[1]))
		world.add_child(room)
		await _check_physical_apertures(room, facts)
		world.free()
	if not OS.get_cmdline_user_args().has("--lobby-only"):
		var path: String = map.get_place_presentation().props[0].path
		var available := ResourceLoader.exists(path)
		_check(available, "Complete versioned Tripo assembly is available")
		if available:
			var assembly: PackedScene = load(path)
			var station: Node3D = assembly.instantiate()
			root.add_child(station)
			_check(station.has_node("PolisarModel/PolisarTripoProductionLobby")
				and not station.has_node("PolisaRingMounts") and not station.has_node("PolisaOriginalTankMounts"),
				"Station displays its new room and its own assembly connections")
			var ring_support := station.get_node_or_null("PolisarModel/RingLink_0_2_2") as Node3D
			var bearing := Vector3(-50, -2.2, 24)
			_check(ring_support != null and (ring_support.position - ring_support.basis.x * 6).distance_to(bearing) < .02,
				"The authored ring link runs along its long axis into the bearing")
			if network:
				var model := station.get_node("PolisarModel")
				_check(model.has_node("TripoKreuzung_Waffen") and model.has_node("TripoKreuzung_Ruestung")
					and model.has_node("TripoKreuzung_Technik"), "The three shop crossings are actual Tripo model instances")
				_check(model.find_children("Tripo_polisa_pad_*", "Node3D", false, false).size() == 7,
					"The active station instantiates exactly seven real pads")
				_check(model.has_node("TripoGang_administration_corridor") and model.has_node("TripoGang_medical_corridor")
					and model.find_children("*ServiceCorridor*", "Node3D", false, false).is_empty(),
					"The two service runs each use a single corridor module")
				await _check_network_clearance(model, data.network_modules)
			await _check_walkable_floor(station, map)
			station.free()
	await process_frame
	print("POLISA_TRIPO_PRODUCTION passed=", passed, " failed=", failed)
	quit(0 if failed == 0 else 1)


func _registry(map: TerrainMapData) -> Node:
	var terrain = REGISTRY.new()
	root.add_child(terrain)
	var size := map.get_tile_size()
	terrain.configure_iso_grid(map.get_grid_origin(), size.half_width, size.half_height, map.get_grid_topology())
	for tile: TerrainTileData in map.get_tiles():
		terrain.register_tile(tile)
	return terrain


func _check_physical_apertures(room: Node3D, facts: Dictionary) -> void:
	for mesh: MeshInstance3D in room.find_children("*", "MeshInstance3D", true, false):
		mesh.create_trimesh_collision()
	await physics_frame
	await physics_frame
	var physics := room.get_world_3d().direct_space_state
	for name: String in DIRECTIONS:
		var door: Dictionary = facts.doors[name]
		var center := Vector2(float(door.center[0]), float(door.center[1]))
		var inward: Vector2 = DIRECTIONS[name]
		var across := inward.orthogonal()
		var clear := true
		for offset: float in [-1.25, -.625, 0.0, .625, 1.25]:
			var start := center + across * offset - inward * .35
			var end := start + inward * 3.10
			for height: float in [.20, 1.25, float(door.sampled_clear_height)]:
				var y := float(facts.floor_height) + height
				var ray := PhysicsRayQueryParameters3D.create(Vector3(start.x, y, start.y), Vector3(end.x, y, end.y))
				clear = clear and physics.intersect_ray(ray).is_empty()
		_check(clear, "Imported GLB has a truly clear " + name + " doorway at field scale")


func _check_network_clearance(model: Node3D, modules: Array) -> void:
	var probes: Array[Dictionary] = []
	for element: Dictionary in modules:
		if element.kind == "crossing" and element.id not in ["Waffen", "Ruestung", "Technik"]:
			continue
		if element.kind == "corridor" and element.asset not in ["service_west", "service_east"]:
			continue
		var crossing: bool = element.kind == "crossing"
		var prefix := "TripoKreuzung_" if crossing else "TripoGang_"
		var part := model.get_node_or_null(prefix + String(element.id)) as Node3D
		if part == null:
			_check(false, "Imported connector exists: " + element.id)
			continue
		for mesh: MeshInstance3D in part.find_children("*", "MeshInstance3D", true, false):
			mesh.create_trimesh_collision()
		probes.append({"part": part, "size": element.size, "crossing": crossing})
	await physics_frame
	await physics_frame
	var world := model.get_world_3d().direct_space_state
	for probe in probes:
		var part: Node3D = probe.part
		var half := Vector2(float(probe.size[0]), float(probe.size[1])) * .5
		var clear := true
		var axes := [Vector3.BACK, Vector3.RIGHT] if probe.crossing else [Vector3.BACK]
		for along: Vector3 in axes:
			var across := along.cross(Vector3.UP)
			var reach := half.y if along == Vector3.BACK else half.x
			for offset: float in [-1.4, -.7, 0.0, .7, 1.4]:
				for height: float in [.22, 1.25, 2.35]:
					var center := part.position + across * offset + Vector3.UP * height
					var ray := PhysicsRayQueryParameters3D.create(center - along * reach, center + along * reach)
					clear = clear and world.intersect_ray(ray).is_empty()
		_check(clear, "Field-scale walking and sight are clear along " + String(part.name))

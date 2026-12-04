extends "res://scripts/tests/polisa_tripo_lobby_verifier.gd"
## The compiler keeps the candidate outside the regular campaign route until the
## entire assembly has passed its Godot checks. --lobby-only validates the room.

const PRODUCTION_MAP := "res://output/native_glut_maps/polisar_r09_20261114/tripo_production/polisa_station_tripo_production.json"
const PRODUCTION_FACTS := "res://art/polisar_r09_20261114/layout_tripo_production_compiled.json"
const NETWORK_FACTS := "res://art/polisar_r09_20261114/layout_tripo_network_compiled.json"
const CLINIC_FACTS := "res://art/polisar_r09_20261114/layout_tripo_clinic_compiled.json"
const PRODUCTION_LOBBY := "res://Assets/curated/polisar_r09_20261114/polisar_lobby_tripo_large.glb"
const DIRECTIONS := {"west": Vector2.RIGHT, "east": Vector2.LEFT, "front": Vector2.UP, "rear": Vector2.DOWN}
const RING_OCCLUSION_LAYER := 128
const CLINIC_OCCLUSION_LAYER := 256


func _run() -> void:
	var active := MAP.load_from_file(BASE_MAP)
	var active_revision: String = active.get("_extension_metadata").get("place_world", {}).get("layout_revision", "") if active != null else ""
	var clinic := active_revision == "polisar_tripo_clinic"
	var network := clinic or active_revision == "polisar_tripo_network"
	var use_active := active_revision == "polisar_tripo_production" or network
	var map := active if use_active else MAP.load_from_file(PRODUCTION_MAP)
	var maps_valid := map != null and not map.has_load_issue() and active != null and not active.has_load_issue()
	_check(maps_valid, "Regular and compiled production station maps load")
	if not maps_valid:
		quit(1)
		return
	var facts_path := CLINIC_FACTS if clinic else NETWORK_FACTS if network else PRODUCTION_FACTS
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(facts_path))
	var facts: Dictionary = data.production_lobby
	var terrain = _registry(map)
	var old_identity := PREVIOUS.POLISA_BEFORE_TRIPO_PRODUCTION_FINGERPRINT
	if network: old_identity = PREVIOUS.POLISA_BEFORE_TRIPO_NETWORK_FINGERPRINT
	if clinic: old_identity = PREVIOUS.POLISA_BEFORE_TRIPO_CLINIC_FINGERPRINT
	var historical := PREVIOUS.reference_for_checkpoint(BASE_MAP, PREVIOUS.POLISA_MAP_ID, old_identity)
	var past := PREVIOUS.load_previous(BASE_MAP, historical)
	var current_markers := map.get_markers().duplicate(true)
	var previous_markers := past.get_markers().duplicate(true) if past != null else {}
	if clinic:
		_check(past != null and map.get_marker_position("medical_treatment") != past.get_marker_position("medical_treatment"),
			"The unique treatment marker follows the relocated clinic")
		current_markers.erase("medical_treatment")
		previous_markers.erase("medical_treatment")
	_check(past != null and current_markers == previous_markers and map.get_grid_origin() == past.get_grid_origin()
		and map.get_grid_topology() == past.get_grid_topology() and map.get_tile_size() == past.get_tile_size(),
		"Production layout preserves the original grid and all land, trade, service and return markers")
	if past != null:
		var restored = _registry(past)
		var old_visual := "polisa_station_tripo_production" if network else "polisa_station_shops_extra"
		if clinic: old_visual = "polisa_station_tripo_network"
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
			if clinic:
				var furnishing := station.get_node("PolisarModel/TripoServiceFitout")
				_check(furnishing.find_children("Tripo_Behandlungsliege_*", "MeshInstance3D", true, false).size() == 5,
					"Actual station scene contains five imported Tripo treatment beds")
				_check(furnishing.find_children("Tripo_Klinikablage_*", "MeshInstance3D", true, false).size() == 3
					and furnishing.find_children("Tripo_Datenterminal_*", "MeshInstance3D", true, false).size() == 2,
					"Three clinical cabinets and a dedicated clinical workstation are visible")
				_check(station.has_node("PolisarModel/TripoKlinikMonitorwagen"),
					"The active clinic contains the imported medical monitor cart")
				await _check_clinic_view(station, data, map)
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


func _check_clinic_view(station: Node3D, data: Dictionary, map: TerrainMapData) -> void:
	var ring := station.get_node_or_null("PolisaKitRingRight") as Node3D
	var strut := station.get_node_or_null("PolisarModel/RingLink_1_2_2") as Node3D
	_check(ring != null and strut != null, "The relocated ring and its axle strut are rendered")
	if ring == null or strut == null:
		return
	var bearing := Vector3(float(data.engineering.ring_x[1]), -2.2, 24.0)
	_check(is_equal_approx(bearing.x, 56.0) and (strut.position - strut.basis.x * 6).distance_to(bearing) < .02,
		"The right ring and its struts follow the bearing at x=56")
	for mesh: MeshInstance3D in ring.find_children("*", "MeshInstance3D", true, false):
		_make_occlusion_probe(mesh, RING_OCCLUSION_LAYER)
	for link: Node3D in station.get_node("PolisarModel").find_children("RingLink_1_*", "Node3D", false, false):
		for mesh: MeshInstance3D in link.find_children("*", "MeshInstance3D", true, false):
			_make_occlusion_probe(mesh, RING_OCCLUSION_LAYER)
	for mesh: MeshInstance3D in station.get_node("PolisaRoom_medical").find_children("*", "MeshInstance3D", true, false):
		_make_occlusion_probe(mesh, CLINIC_OCCLUSION_LAYER)
	await physics_frame
	await physics_frame
	var physics := station.get_world_3d().direct_space_state
	var camera: Dictionary = map.get_place_presentation().station_initial_camera
	var yaw := deg_to_rad(float(camera.yaw_degrees))
	var height := sin(deg_to_rad(float(camera.pitch_degrees))) * 1.18
	var direction := Vector3(sin(yaw) * 1.08, height, cos(yaw) * 1.08).normalized()
	var camera_up := direction.cross(Vector3.UP).cross(direction).normalized()
	var room: Dictionary = data.medical
	var center := Vector3(float(room.center[0]), 0, float(room.center[1]))
	var old_center := Vector3(37.0, 0, -32.0)
	_check(center.distance_to(Vector3(0, 0, 10)) < old_center.distance_to(Vector3(0, 0, 10))
		and (center - old_center).dot(camera_up) > .5, "The clinic is nearer the central lobby and projects higher in the same camera")
	var room_bounds: Array = room.fitout_floor
	var clinic_floor := Rect2(room_bounds[0], room_bounds[1], room_bounds[2] - room_bounds[0], room_bounds[3] - room_bounds[1])
	var door := Vector2(float(room.door[0]), float(room.door[1]))
	var targets: Array[Vector3] = []
	for tile: TerrainTileData in map.get_tiles():
		if not tile.walkable:
			continue
		var local := HEX.axial_to_plane(Vector2(tile.grid_position)) - ORIGIN
		if clinic_floor.has_point(local):
			targets.append(Vector3(local.x, .1, local.y))
	var floor_count := targets.size()
	for strip in range(7):
		var x := door.x + (strip / 6.0 - .5) * float(room.door_width)
		for depth: float in [-.5, 0.0, 1.0, 2.0, 3.0]:
			for y: float in [.15, 1.2, 2.3]:
				targets.append(Vector3(x, y, door.y + depth))
	var obstructed := 0
	for at: Vector3 in targets:
		var ray := PhysicsRayQueryParameters3D.create(at + direction * 180.0, at, RING_OCCLUSION_LAYER)
		if not physics.intersect_ray(ray).is_empty():
			obstructed += 1
	_check(floor_count > 100 and obstructed == 0,
		"Right ring and struts leave clinic floor and entrance clear in the regular camera (%d/%d blocked)"
		% [obstructed, targets.size()])
	var bed_samples: Array[int] = []
	for furnishing: Dictionary in data.fitout:
		if furnishing.kind != "bed":
			continue
		var count := 0
		for x: float in [-.42, 0.0, .42]:
			for z: float in [-.9, -.45, 0.0, .45, .9]:
				var at := Vector3(float(furnishing.center[0]) + x, .83, float(furnishing.center[1]) + z)
				var ray := PhysicsRayQueryParameters3D.create(at + direction * 180.0, at, RING_OCCLUSION_LAYER | CLINIC_OCCLUSION_LAYER)
				if physics.intersect_ray(ray).is_empty():
					count += 1
		bed_samples.append(count)
	_check(bed_samples.size() == 5 and bed_samples.min() >= 9,
		"Each of the five beds is visible above the room parapet in the regular camera (%s/15)" % str(bed_samples))


func _make_occlusion_probe(mesh: MeshInstance3D, layer: int) -> void:
	mesh.create_trimesh_collision()
	var body := mesh.get_child(-1) as StaticBody3D
	if body != null:
		body.collision_layer = layer

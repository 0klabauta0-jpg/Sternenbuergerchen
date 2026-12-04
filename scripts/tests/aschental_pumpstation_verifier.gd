extends SceneTree
## Actual Aschental content, real units and Root movement. Optional native captures use
## SB_PUMP_MAP_CAPTURE and the normal TerrainMap3DView.
const MAP = preload("res://scripts/terrain/terrain_map_data.gd")
const VIEW = preload("res://scripts/terrain/terrain_map_3d_view.gd")
const UNIT = preload("res://scripts/npc/test_unit.gd")
const UNITS = preload("res://scripts/registries/unit_registry.gd")
const TERRAIN = preload("res://scripts/terrain/terrain_registry.gd")
const SIM = preload("res://scripts/core/simulation_root.gd")
const BLOCKING = preload("res://scripts/terrain/outpost_structure_blocking.gd")
const DRESSING = preload("res://scripts/terrain/place_reference_dressing.gd")
const ROOFS = preload("res://scripts/terrain/frontier_reference_roofs.gd")
const SCALE = preload("res://scripts/terrain/field_asset_scale.gd")
const LEGACY = preload("res://scripts/mission/aschental_checkpoint_map.gd")
const HEX = preload("res://scripts/terrain/hex_grid.gd")
const PIPE_CELLS := "res://data/reference/aschental_pipe_cells.json"
const PATH := LEGACY.PATH
const ENTRY_ROUTE := [Vector2i(-20, 2), Vector2i(-19, 1), Vector2i(-18, 0), Vector2i(-18, -1), Vector2i(-17, -2)]
const GANG_FIRST := Vector2i(-13, -6)
const HALL_INSIDE := Vector2i(4, -6)
var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
	print(("PASS " if condition else "FAIL ") + label)


func _run() -> void:
	var output := OS.get_environment("SB_PUMP_MAP_CAPTURE")
	var baseline := OS.get_environment("SB_PUMP_BASELINE_MAP")
	if not baseline.is_empty():
		var before = MAP.load_from_file(baseline)
		_check(before != null and not output.is_empty() and DisplayServer.get_name() != "headless", "baseline capture requires a map, renderer and directory")
		if failures == 0:
			var origin: Vector2 = before.get_grid_origin()
			var medium := UNIT.new()
			var light := UNIT.new()
			for i in 2:
				var actor: Node2D = [medium, light][i]
				var grid: Vector2i = ENTRY_ROUTE[0] - Vector2i(i, 0)
				var plane: Vector2 = HEX.axial_to_plane(Vector2(grid))
				actor.unit_id = "baseline_%d" % i
				actor.armor_id = ["medium", "light"][i]
				actor.team_id = "team_alpha"
				root.add_child(actor)
				actor.position = origin + Vector2(64.0 * (plane.x - plane.y), 32.0 * (plane.x + plane.y))
			await _capture(before, medium, light, output, true)
			medium.free()
			light.free()
		quit(0 if failures == 0 else 1)
		return

	if "--legacy-map" in OS.get_cmdline_user_args():
		_verify_previous_map()
		print("ASCHENTAL_PRE_PUMPSTATION failures=", failures)
		quit(0 if failures == 0 else 1)
		return

	var map = MAP.load_from_file(PATH)
	_check(map.get_grid_size() == Vector2i(512, 256) and map.get_tiles().size() == 131072, "original 512 × 256 Aschental hexes")
	var stage := Node3D.new()
	root.add_child(stage)
	var models := DRESSING.build(stage, map.get_place_presentation())
	var station := models.root.get_node("Pumpstation") as Node3D
	_verify_mesh(station)
	var fuel_footprint := _verify_fuel_station(station, models.root, map.get_place_presentation().pads[0])
	_check(models.dach.building_count() >= 4, "authored roof zones register in the normal dressing path")
	var home_door := HEX.axial_to_plane(Vector2(-18, -1))
	models.dach.refresh_from_units([{"plane": home_door, "team": "team_alpha"}], "team_alpha")
	var roof := station.find_child("Homepoddach", true, false) as MeshInstance3D
	_check(not roof.visible, "the restored Homepod roof hides for a friendly occupant")
	models.dach.refresh_from_units([{"plane": home_door, "team": "team_beta"}], "team_alpha")
	_check(roof.visible, "the restored Homepod roof reappears when the friendly occupant leaves")
	stage.free()

	var terrain = TERRAIN.new()
	var registry = UNITS.new()
	var sim = SIM.new()
	root.add_child(terrain)
	root.add_child(registry)
	root.add_child(sim)
	terrain.configure_iso_grid(map.get_grid_origin(), 64, 32, map.get_grid_topology())
	for tile in map.get_tiles():
		terrain.register_tile(tile)
	BLOCKING.apply_to_registry(map, terrain)
	var fuel_cells: Array[Vector2i] = BLOCKING.cells_in_rect(fuel_footprint)
	_check(not fuel_cells.is_empty() and fuel_cells.all(func(cell: Vector2i) -> bool:
		return not terrain.is_walkable(cell) and terrain.blocks_los_at_grid(cell)), "fuel station footprint blocks passage and sight")
	sim.terrain_registry_path = sim.get_path_to(terrain)
	sim.unit_registry_path = sim.get_path_to(registry)
	sim.set_physics_process(false)
	sim.configure_hex_ground_runtime(map, terrain)
	var medium := _actor("pump_medium", "medium", sim, registry)
	var light := _actor("pump_light", "light", sim, registry)
	var admission: Array[Dictionary] = [
		{"unit_id": medium.unit_id, "grid": ENTRY_ROUTE[0]},
		{"unit_id": light.unit_id, "grid": ENTRY_ROUTE[0] + Vector2i(-1, 0)},
	]
	sim.admit_hex_ground_units(admission)
	_check(sim.get_hex_unit_state(medium.unit_id).get("grid") == ENTRY_ROUTE[0] and sim.get_hex_unit_state(light.unit_id).get("grid") == admission[1].grid, "light and medium each occupy a different neighbouring hex")
	var wall := Vector2i(-19, 0)
	_check(not terrain.is_walkable(wall) and terrain.blocks_los_at_grid(wall), "adjacent closed wall blocks movement and sight")
	if not output.is_empty() and DisplayServer.get_name() != "headless":
		await _capture(map, medium, light, output, false, sim, terrain)
	var waypoints: Array = ENTRY_ROUTE + [GANG_FIRST, HALL_INSIDE, GANG_FIRST]
	var reverse := ENTRY_ROUTE.duplicate()
	reverse.reverse()
	waypoints.append_array(reverse)
	for i in waypoints.size():
		var target: Vector2i = waypoints[i]
		var token := "pump_walk_%d" % i
		sim.enqueue_command({"type": "move_to_position", "unit_id": medium.unit_id, "team_id": medium.team_id,
			"target_position": terrain.grid_to_world(target), "move_speed_factor": 1.0,
			"command_token": token, "requeue_until_target": true})
		var tick_limit := 1400
		while tick_limit > 0 and not sim.has_hex_destination_arrived(medium.unit_id, token):
			sim._physics_process(0.10)
			tick_limit -= 1
		_check(tick_limit > 0 and sim.get_hex_unit_state(medium.unit_id).get("grid") == target, "actual actor arrives at %s" % str(target))
		if tick_limit == 0:
			break
	_verify_pipe_route(sim, terrain, registry)
	sim.free()
	medium.free()
	light.free()
	registry.free()
	terrain.free()
	print("ASCHENTAL_PUMPSTATION failures=", failures)
	quit(0 if failures == 0 else 1)





func _verify_pipe_route(sim: Node, terrain: Node, registry: Node) -> void:
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PIPE_CELLS))
	var exposed: Array[Vector2i] = []
	var crossing: Array[Vector2i] = []
	for pair in layout.blockers:
		exposed.append(Vector2i(int(pair[0]), int(pair[1])))
	for pair in layout.crossing:
		crossing.append(Vector2i(int(pair[0]), int(pair[1])))
	_check(not exposed.is_empty() and exposed.all(func(cell: Vector2i) -> bool:
		return not terrain.is_walkable(cell)), "exposed pipe is a real movement obstacle")
	_check(not crossing.is_empty() and crossing.all(func(cell: Vector2i) -> bool:
		return terrain.is_walkable(cell)), "the buried pipe leaves the normal crossing free")
	var cover_field := false
	for cell: Vector2i in exposed:
		for neighbor: Vector2i in HEX.neighbors(cell):
			if terrain.is_walkable(neighbor) and terrain.get_cover_at_world(terrain.grid_to_world(neighbor)) == 35:
				cover_field = true
	_check(cover_field, "standable fields beside the exposed pipe grant light cover")
	var actor := _actor("pipe_crossing", "light", sim, registry)
	var admission: Array[Dictionary] = [{"unit_id": actor.unit_id, "grid": Vector2i(5, 11)}]
	sim.admit_hex_ground_units(admission)
	var goal := Vector2i(7, 7)
	var token := "cross_buried_pipe"
	sim.enqueue_command({"type": "move_to_position", "unit_id": actor.unit_id, "team_id": actor.team_id,
		"target_position": terrain.grid_to_world(goal), "move_speed_factor": 1.0,
		"command_token": token, "requeue_until_target": true})
	var crossed := false
	for i in 200:
		sim._physics_process(0.10)
		crossed = crossed or crossing.has(sim.get_hex_unit_state(actor.unit_id).get("grid"))
		if sim.has_hex_destination_arrived(actor.unit_id, token):
			break
	_check(crossed and sim.has_hex_destination_arrived(actor.unit_id, token),
		"actual unit crosses the buried pipe with a normal move order")
	actor.queue_free()

func _verify_fuel_station(station: Node3D, dressing: Node3D, pad: Dictionary) -> Rect2:
	var tanks: Array[Node] = dressing.get_children().filter(func(node: Node) -> bool:
		return node.scene_file_path == "res://art/tripo_models_20261124/basis_treibstofftank_01.glb")
	_check(tanks.size() == 1, "original three-cylinder fuel station is present once")
	if tanks.size() != 1:
		return Rect2()
	var tank_bounds := DRESSING.mesh_bounds(tanks[0], dressing)
	var right_tank := station.find_child("_Node3D_10", true, false) as Node3D
	var right_bounds := DRESSING.mesh_bounds(right_tank, dressing)
	var height := tank_bounds.size.y / SCALE.UNITS_PER_METER
	_check(absf(height - 5.0) < 0.02 and tank_bounds.size.y >= right_bounds.size.y,
		"fuel station measures %.3f m high and is taller than the right-hand tank" % height)
	var footprint := Rect2(tank_bounds.position.x, tank_bounds.position.z, tank_bounds.size.x, tank_bounds.size.z)
	var pad_center := Vector2(pad.center[0], pad.center[1])
	var pad_size := Vector2(pad.size[0], pad.size[1])
	_check(not footprint.grow(0.5).intersects(Rect2(pad_center - pad_size * 0.5, pad_size)),
		"fuel station leaves a clear margin to the original landing pad")
	var pipe := station.find_child("Leitung_zur_Ansaugung", true, false) as MeshInstance3D
	var pipe_clear := true
	for point: Vector3 in pipe.mesh.get_faces():
		var world := pipe.to_global(point)
		if footprint.has_point(Vector2(world.x, world.z)):
			pipe_clear = false
			break
	_check(pipe_clear, "full-sized fuel station clears the suction line")
	return footprint


func _verify_previous_map() -> void:
	var checkpoint := {"map_id": "satellite_crash_site", "map_fingerprint": LEGACY.PRE_PUMPSTATION}
	_check(LEGACY.matches(PATH, checkpoint), "known historical Aschental revision is selected")
	_check(not LEGACY.matches("res://maps/trade_outpost.json", checkpoint), "other locations keep their strict map binding")
	_check(not LEGACY.matches(PATH, {"map_id": "satellite_crash_site", "map_fingerprint": "0".repeat(64)}), "unknown fingerprints cannot select the previous map")
	var map := LEGACY.load_previous()
	_check(map != null and not map.has_marker("aschental_pumpstation"), "previous scene omits the station")
	if map == null:
		return
	map.activate_hex_tactical_runtime()
	var terrain = TERRAIN.new()
	terrain.configure_iso_grid(map.get_grid_origin(), 64, 32, map.get_grid_topology())
	for tile in map.get_tiles():
		terrain.register_tile(tile)
	BLOCKING.apply_to_registry(map, terrain)
	_check(terrain.get_checkpoint_map_fingerprint() == LEGACY.PRE_PUMPSTATION, "previous level builds the exact registry from the supported active saves")
	terrain.free()


func _actor(id: String, armor: String, sim: Node, registry: Node) -> Node2D:
	var actor := UNIT.new()
	actor.unit_id = id
	actor.display_name = armor
	actor.team_id = "team_alpha"
	actor.armor_id = armor
	actor.weapon_1_id = "rifle"
	root.add_child(actor)
	registry.register_unit(id, actor)
	sim.register_known_unit(id, actor)
	return actor


func _verify_mesh(station: Node3D) -> void:
	_check(is_equal_approx(station.global_basis.get_scale().y, SCALE.UNITS_PER_METER), "station is 4.00 times earlier field metres")
	var pod := station.find_child("Homepod", true, false) as Node3D
	for name: String in ["Homepoddach", "Gangdach", "Kreuzungsdach", "Werkstattdach"]:
		var roof := station.find_child(name, true, false) as MeshInstance3D
		var asset: String = roof.get_meta(&"reference_roof", "")
		_check(not asset.is_empty() and roof.mesh == ROOFS.source_mesh(asset) and not roof.has_node("Runddach"),
			name + " uses the authored lab mesh on the live roof node")
	var hall_roof := station.find_child("Werkstattdach", true, false) as MeshInstance3D
	_check(hall_roof.mesh == ROOFS.source_mesh(ROOFS.HALL_WITH_PORT)
		and hall_roof.get_active_material(0) == ROOFS.source_mesh(ROOFS.HALL).surface_get_material(0),
		"open hall retains the original lab roof and its paint atlas")
	var frame := pod.find_child("tripo_part_206", true, false) as MeshInstance3D
	var floor := pod.to_global(Vector3(0.009, 0.066, 0.367))
	var floor_mesh := station.find_child("HomepodLaufboden", true, false) as MeshInstance3D
	floor.y = (floor_mesh.global_transform * floor_mesh.get_aabb()).end.y
	var lintel_hit := _first_hit(frame, floor, floor + Vector3.UP * 4.0)
	var height := lintel_hit / SCALE.UNITS_PER_METER
	_check(absf(height - 2.10) <= 0.003, "inner floor to imported lintel is %.6f m" % height)
	var world := station.global_transform
	for crossing in [
		[Vector3(-11.50, 0, 5), Vector3(-11.50, 0, 1), Vector3.RIGHT],
		[Vector3(-8.8, 0, -2), Vector3(5.5, 0, -2), Vector3.BACK],
	]:
		var clear := true
		for offset: float in [-0.26, 0.0, 0.26]:
			for y: float in [0.20, 1.10, 1.76]:
				var delta: Vector3 = crossing[2] * offset + Vector3.UP * y
				clear = clear and not _hits(station, world * (crossing[0] + delta), world * (crossing[1] + delta))
		_check(clear, "imported passage has clear boot, shoulder and head rays from %s to %s" % [crossing[0], crossing[1]])
	_check(_hits(station, world * Vector3(1, 1.0, -3.4), world * Vector3(5.5, 1.0, -3.4)), "adjacent closed mesh wall intersects the same height")


func _first_hit(mesh_node: MeshInstance3D, a: Vector3, b: Vector3) -> float:
	var faces := mesh_node.mesh.get_faces()
	var start := mesh_node.to_local(a)
	var end := mesh_node.to_local(b)
	var distance := INF
	for i in range(0, faces.size(), 3):
		var hit: Variant = Geometry3D.segment_intersects_triangle(start, end, faces[i], faces[i + 1], faces[i + 2])
		if hit != null:
			distance = minf(distance, mesh_node.to_global(hit).distance_to(a))
	return distance


func _hits(station: Node3D, a: Vector3, b: Vector3) -> bool:
	for mesh_node: MeshInstance3D in station.find_children("*", "MeshInstance3D", true, false):
		if mesh_node.get_aabb().intersects_segment(mesh_node.to_local(a), mesh_node.to_local(b)) and _first_hit(mesh_node, a, b) < INF:
			return true
	return false


func _capture(map, medium: Node2D, light: Node2D, output: String, baseline: bool = false, sim: Node = null, terrain: Node = null) -> void:
	root.size = Vector2i(1920, 1080)
	root.content_scale_size = root.size
	var view := VIEW.new()
	root.add_child(view)
	var plane := Vector2(-4.75, -2.869753)
	var origin: Vector2 = map.get_grid_origin()
	var focus := origin + Vector2(64.0 * (plane.x - plane.y), 32.0 * (plane.x + plane.y))
	view.configure_from_map(map, focus, 27.94)
	view.set_authoring_markers_visible(false)
	view.set_unit_nodes([medium, light])
	view.set_selected_grid_positions([ENTRY_ROUTE[0], ENTRY_ROUTE[0] + Vector2i(-1, 0)])
	for frame in 720:
		await process_frame
		if frame > 25 and Array(view.get("_regional_pending_chunks")).is_empty():
			break
	var camera := view.find_children("*", "Camera3D", true, false)[0] as Camera3D
	var viewport := camera.get_viewport()
	var offset := Vector3(1., tan(deg_to_rad(35.0)) * sqrt(2.), 1.).normalized()
	var datum := float(Dictionary(map.get_place_presentation().get("aschental_reference", {})).get("elevation", 0.0))
	for size: float in ([27.94, 33.52] if baseline else [27.94, 33.52, 5.2]):
		var camera_focus := Vector3(plane.x, datum, plane.y)
		var heading := offset
		if size < 10.0:
			camera_focus = Vector3(-18.12, datum + 1.2, 0.24)
			heading = Vector3(0, .18, 1).normalized()
		camera.position = camera_focus + heading * (7.0 if size < 10.0 else 140.0)
		camera.look_at(camera_focus, Vector3.UP)
		camera.size = size
		for i in 12:
			view.call("_request_viewport_redraw", true)
			await RenderingServer.frame_post_draw
		var frame_ms: Array[float] = []
		for i in 60:
			var started := Time.get_ticks_usec()
			view.call("_request_viewport_redraw", true)
			await RenderingServer.frame_post_draw
			frame_ms.append(float(Time.get_ticks_usec() - started) / 1000.0)
		frame_ms.sort()
		print("ASCHENTAL_FRAME size=", size, " samples=", frame_ms.size(), " median_ms=", frame_ms[30], " p95_ms=", frame_ms[56])
		var draw_calls := viewport.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
		var triangles := viewport.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)
		print("ASCHENTAL_CAPTURE ", viewport.size, " size ", camera.size, " draw calls ", draw_calls, " primitives ", triangles)
		_check(viewport.get_texture().get_image().save_png(output.path_join("Aschental-%d.png" % roundi(size))) == OK, "native capture written")
	if sim != null:
		var crossing_target: Vector2 = terrain.call("grid_to_world", ENTRY_ROUTE[3])
		sim.enqueue_command({"type": "move_to_position", "unit_id": medium.unit_id, "team_id": medium.team_id,
			"target_position": crossing_target, "move_speed_factor": 1.0,
			"command_token": "native_walk_pose", "movement_posture": "tactical", "requeue_until_target": true})
		var crossing := false
		for i in 300:
			sim._physics_process(0.06)
			var position: Vector2 = medium.global_position
			var from_door: float = position.distance_to(terrain.call("grid_to_world", ENTRY_ROUTE[2]))
			var state: Dictionary = sim.get_hex_unit_state(medium.unit_id)
			if from_door < 16.0 and state.get("movement_state", {}).get("moving", false):
				crossing = true
				break
		_check(crossing, "actual equipped figure is moving through the Homepod threshold")
		if crossing:
			for i in 12:
				view.call("_sync_unit_proxies", false, 0.05)
				view.call("_request_viewport_redraw", true)
				await RenderingServer.frame_post_draw
			_check(viewport.get_texture().get_image().save_png(output.path_join("Aschental-Tuerschritt.png")) == OK, "native step capture written")
	view.set_unit_nodes([])
	view.queue_free()
	for frame in 12:
		await process_frame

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
const SCALE = preload("res://scripts/terrain/field_asset_scale.gd")
const LEGACY = preload("res://scripts/mission/aschental_checkpoint_map.gd")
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
				var plane: Vector2 = preload("res://scripts/terrain/hex_grid.gd").axial_to_plane(Vector2(grid))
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
	_check(models.dach.building_count() >= 4, "authored roof zones register in the normal dressing path")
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
	sim.free()
	medium.free()
	light.free()
	registry.free()
	terrain.free()
	print("ASCHENTAL_PUMPSTATION failures=", failures)
	quit(0 if failures == 0 else 1)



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
	for size: float in ([27.94, 33.52] if baseline else [27.94, 33.52, 5.2]):
		var camera_focus := Vector3(plane.x, 0.0, plane.y)
		var heading := offset
		if size < 10.0:
			camera_focus = Vector3(-18.12, 1.2, 0.24)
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
			"command_token": "native_walk_pose", "requeue_until_target": true})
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

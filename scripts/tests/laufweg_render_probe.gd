extends SceneTree
## Bildbeleg Laufweg glatt (06.12.2026): ein echter Tripo-Soldat laeuft auf einer Hexkarte schraeg (Hex-Treppe) und biegt einmal
## ab. Je Bild laeuft derselbe Darstellungsweg wie im Spiel (_advance_unit_proxy_motion, Clipwahl _update_unit_visual_animation).
## Startet MIT Fenster (ohne --headless), beendet sich selbst. Laeuft auf dem Vorher-Stand (main plus reine Auslagerung des
## Bewegungsblocks) und auf dem Nachher-Stand.
## Ausgabe (SB_CAPTURE_OUT): <tag>_uebersicht.png (Spur von oben: graue Punkte Regelzellen, Pfeile Blickrichtung alle 0,25 s),
## <tag>_nah_<n>.png (Figur nah, gleiche Zeitpunkte in beiden Staenden). Tag ueber SB_CAPTURE_TAG (vorher/nachher).
const SIM = preload("res://scripts/core/simulation_root.gd")
const MAP = preload("res://scripts/terrain/terrain_map_data.gd")
const REGISTRY = preload("res://scripts/terrain/terrain_registry.gd")
const UNITS = preload("res://scripts/registries/unit_registry.gd")
const TILE = preload("res://scripts/terrain/terrain_tile_data.gd")
const VIEW = preload("res://scripts/terrain/terrain_map_3d_view.gd")
const TEST_UNIT = preload("res://scripts/npc/test_unit.gd")
const FIRETEAM_MOVEMENT = preload("res://scripts/tactical/fireteam_movement_controller.gd")

const DT := 1.0 / 60.0
const SIZE := Vector2i(1280, 720)
const GRID := Vector2i(20, 20)
const START := Vector2i(3, 12)
const BEND := Vector2i(11, 8)
const GOAL := Vector2i(11, 3)
## Nahaufnahmen zu festen Zeitpunkten (Sekunden ab Losgehen), in beiden Staenden gleich.
const CLOSE_TIMES := [1.2, 1.8, 2.4, 3.0, 3.6, 4.2]

var _out := ""
var _tag := ""
var _view: Node
var _sim: Node
var _actor: Node2D
var _proxy: Node3D
var _player: AnimationPlayer
var _trail: Node3D


class Actor extends Node2D:
	var unit_id: String
	var current_command: RefCounted
	var target_position: Vector2
	var vital_state := "fit"
	func get_unit_id(): return unit_id
	func get_team_id(): return "blue"
	func get_vital_state(): return vital_state
	func get_current_unit_command(): return current_command
	func assign_unit_command(value): current_command = value
	func set_target_position(value): target_position = value
	func get_target_position(): return target_position
	func get_move_speed_factor(): return 1.0
	func get_combat_speed_multiplier(): return 1.0
	func refresh_terrain_readability(): pass
	func get_health(): return 100
	func apply_damage(_amount: int, _context: Dictionary = {}): return true


func _init() -> void:
	create_timer(170.0).timeout.connect(func() -> void:
		print("CAPTURE_TIMEOUT")
		quit(2))
	call_deferred("_run")


func _run() -> void:
	_out = OS.get_environment("SB_CAPTURE_OUT").strip_edges()
	_tag = OS.get_environment("SB_CAPTURE_TAG").strip_edges()
	if _out.is_empty() or _tag.is_empty():
		print("CAPTURE_FAIL SB_CAPTURE_OUT/SB_CAPTURE_TAG fehlt")
		quit(2)
		return
	root.size = SIZE
	var terrain = REGISTRY.new()
	root.add_child(terrain)
	terrain.configure_iso_grid(Vector2.ZERO, 64, 32, "hex_axial_v1")
	for x in GRID.x:
		for y in GRID.y:
			terrain.register_tile(TILE.new({"tile_id": "%d_%d" % [x, y], "grid_position": Vector2i(x, y)}))
	var registry = UNITS.new()
	root.add_child(registry)
	_sim = SIM.new()
	root.add_child(_sim)
	_sim.unit_registry_path = _sim.get_path_to(registry)
	_sim.terrain_registry_path = _sim.get_path_to(terrain)
	var map = MAP.create_empty("laufweg_bild", GRID, Vector2.ZERO, 64, 32, 3, "hex_axial_v1")
	map.set_tactical_grid_rules("hex_tactical_v1")
	_sim.configure_hex_ground_runtime(map, terrain)
	_view = VIEW.new()
	root.add_child(_view)
	_view.configure_from_map(map)
	for i in 10:
		await process_frame
	_actor = Actor.new()
	_actor.unit_id = "laeufer"
	root.add_child(_actor)
	_actor.global_position = terrain.grid_to_world(START)
	registry.register_unit("laeufer", _actor)
	_sim.register_known_unit("laeufer", _actor)
	var batch: Array[Dictionary] = [{"unit_id": "laeufer", "grid": START}]
	_sim.admit_hex_ground_units(batch)
	var figure_unit: Node2D = TEST_UNIT.new()
	figure_unit.unit_id = "laufweg_bild"
	figure_unit.team_id = "team_alpha"
	figure_unit.armor_id = "light"
	figure_unit.weapon_1_id = "rifle"
	figure_unit.weapon_2_id = "rifle"
	_proxy = _view.call("_create_unit_proxy", figure_unit)
	var unit_root: Node3D = _view.get("_unit_root")
	unit_root.add_child(_proxy)
	_player = _view.call("_find_unit_visual_animation_player", _proxy)
	_trail = Node3D.new()
	unit_root.add_child(_trail)
	var vp: SubViewport = _view.get("_subviewport")
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_view.set("_camera_pitch_degrees", 62.0)
	var center: Vector2 = (terrain.grid_to_world(START) + terrain.grid_to_world(GOAL) + terrain.grid_to_world(BEND)) / 3.0
	_view.set("_camera_size", 11.0)
	_view.call("focus_world_position", center)
	_advance(0.0)
	var factor: float = lerpf(FIRETEAM_MOVEMENT.MOVE_RUSH_MIN_SPEED_FACTOR, FIRETEAM_MOVEMENT.MOVE_RUSH_MAX_SPEED_FACTOR, 0.5)
	var legs := [BEND, GOAL]
	var leg := 0
	_command(terrain.grid_to_world(legs[0]), factor, 0)
	var walked := 0.0
	var next_mark := 0.0
	var close_index := 0
	var settle := 0
	var logic_cells := {}
	var frames := 0
	while frames < 60 * 40:
		frames += 1
		_sim._physics_process(DT)
		var moving: bool = _advance(DT)
		var segment: Dictionary = _actor.get_meta("hex_ground_surface_segment", {})
		if typeof(segment.get("from_axial")) == TYPE_VECTOR2:
			var cell: Vector2i = Vector2i(Vector2(segment.from_axial).round())
			if not logic_cells.has(cell):
				logic_cells[cell] = true
				_mark_cell(terrain.grid_to_world(cell))
		if moving:
			walked += DT
			settle = 0
			if walked >= next_mark:
				next_mark += 0.25
				_mark_heading()
			if close_index < CLOSE_TIMES.size() and walked >= float(CLOSE_TIMES[close_index]):
				await _capture_close(close_index)
				_view.set("_camera_size", 11.0)
				_view.set("_camera_pitch_degrees", 62.0)
				_view.call("focus_world_position", center)
				close_index += 1
		else:
			settle += 1
		if _sim.has_hex_destination_arrived("laeufer", "move_%d" % leg) and settle > 20:
			leg += 1
			if leg >= legs.size():
				break
			_command(terrain.grid_to_world(legs[leg]), factor, leg)
		await process_frame
	var goal_cell: Vector2i = GOAL
	_mark_cell(terrain.grid_to_world(goal_cell))
	print("LAUF frames=%d walked=%.1f s cells=%d" % [frames, walked, logic_cells.size()])
	await _save(_tag + "_uebersicht.png")
	quit(0)


func _command(target: Vector2, factor: float, leg: int) -> void:
	_sim.enqueue_command({"type": "move_to_position", "unit_id": "laeufer", "team_id": "blue", "target_position": target, "move_speed_factor": factor,
		"command_token": "move_%d" % leg, "requeue_until_target": true,
		"navigation_cover_aware": true, "navigation_corridor_enabled": true, "navigation_corridor_start_position": _actor.global_position,
		"navigation_corridor_end_position": target, "navigation_corridor_half_width_world": 96.0, "navigation_corridor_weight": 0.62,
		"navigation_lane_enabled": true, "navigation_lane_sample_position": target, "navigation_lane_offset_world": 0.0, "navigation_lane_weight": 0.78,
		"navigation_exposure_weight": 0.62, "navigation_cover_weight": 0.42, "navigation_blocker_clearance_weight": 0.32, "navigation_blocker_clearance_radius": 1})


## Ein Bild der Darstellung: derselbe Aufruf wie in _sync_unit_proxies, dazu die Clipwahl mit dem gemessenen Tempo.
func _advance(delta: float) -> bool:
	var motion: Dictionary = _view.call("_advance_unit_proxy_motion", _proxy, _actor, _actor.global_position, delta, delta <= 0.0, {}, Vector2.ZERO, "lowered")
	if _player != null:
		_view.call("_update_unit_visual_animation", _proxy, bool(motion.moving), false, maxf(delta, 0.0), "lowered", "travel", _player, float(_proxy.get_meta("unit_motion_speed", -1.0)))
	return bool(motion.moving)


func _flat_material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.no_depth_test = true
	material.render_priority = 10
	return material


func _mark_cell(world: Vector2) -> void:
	var dot := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.07
	mesh.bottom_radius = 0.07
	mesh.height = 0.01
	dot.mesh = mesh
	dot.material_override = _flat_material(Color(0.75, 0.75, 0.8))
	_trail.add_child(dot)
	dot.position = _view.call("_world_to_3d_position", world, 0.03)


## Blickpfeil an der gezeichneten Figur: Vertrag der Einsatzkarte, Drehung 0 blickt nach -X.
func _mark_heading() -> void:
	var color := Color(0.95, 0.35, 0.3) if _tag == "vorher" else Color(0.35, 0.9, 0.45)
	var arrow := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.42, 0.01, 0.05)
	arrow.mesh = mesh
	arrow.material_override = _flat_material(color)
	var tip := MeshInstance3D.new()
	var tip_mesh := CylinderMesh.new()
	tip_mesh.top_radius = 0.0
	tip_mesh.bottom_radius = 0.07
	tip_mesh.height = 0.14
	tip.mesh = tip_mesh
	tip.material_override = arrow.material_override
	tip.rotation_degrees.z = 90.0
	tip.position = Vector3(-0.25, 0.0, 0.0)
	arrow.add_child(tip)
	var holder := Node3D.new()
	_trail.add_child(holder)
	holder.position = Vector3(_proxy.position.x, _proxy.position.y + 0.04, _proxy.position.z)
	holder.rotation.y = _proxy.rotation.y
	arrow.position = Vector3(-0.21, 0.0, 0.0)
	holder.add_child(arrow)


func _capture_close(index: int) -> void:
	_view.set("_camera_size", 3.2)
	_view.set("_camera_pitch_degrees", 45.0)
	_view.call("focus_world_position", _actor.global_position)
	await _save("%s_nah_%d.png" % [_tag, index])


func _save(file: String) -> void:
	var vp: SubViewport = _view.get("_subviewport")
	for i in 3:
		_view.call("_request_viewport_redraw")
		await process_frame
	var image: Image = vp.get_texture().get_image()
	if image == null or image.is_empty():
		print("CAPTURE_FAIL leer ", file)
		return
	if image.get_size() != SIZE:
		image.resize(SIZE.x, SIZE.y, Image.INTERPOLATE_LANCZOS)
	print("CAPTURE ", file, " err=", image.save_png(_out + "/" + file))

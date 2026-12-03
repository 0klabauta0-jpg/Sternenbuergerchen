extends Node3D
## F6: 1 Übersicht, 2 Tür frontal, 3 Eingang aus dem Spielwinkel.
const VIEW = preload("res://scripts/terrain/terrain_map_3d_view.gd")
const FIGURE = preload("massprobe_figur.gd")
const CAT = preload("res://scripts/terrain/personnel_model_catalog.gd")
const HEX = preload("res://scripts/terrain/hex_grid.gd")
const REGISTRY = preload("res://scripts/terrain/terrain_registry.gd")
const BLOCKING = preload("res://scripts/terrain/outpost_structure_blocking.gd")
const DRESSING = preload("res://scripts/terrain/place_reference_dressing.gd")
const FIXTURE = preload("res://scripts/tests/homepod_massprobe/homepod_fixture.gd")
const MAP = "res://maps/fortified_outpost.json"
# Strahlmessung am geschlossenen GLB, im lokalen Modellrahmen.
const JAMB_WIDTH = 0.101
const TARGET_HEADROOM_M = 2.10

var camera := Camera3D.new()
var view := VIEW.new()
var registry := REGISTRY.new()
var stand: Array
var frame_origin: Vector3
var focus_building: Vector3
var uniforms_only := OS.get_cmdline_user_args().has("--proportional")
var figure_bounds: Array[AABB] = []

func _ready() -> void:
	var cell: float = BLOCKING.cell_size()
	# Ziel aus dem Maßstabsauftrag: gegenüberliegende Spitzen entsprechen einem Meter.
	var units_per_meter: float = 2.0 * HEX.DEFAULT_RADIUS * cell
	var body_factor: float = units_per_meter / float(CAT.load_config().units_per_meter)
	var map: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(MAP))
	var pod: Dictionary
	for structure: Dictionary in map.place_presentation.structures:
		if structure.id == "OutpostHabitat":
			pod = structure.duplicate(true)
	var scaled_pod: float = float(pod.model_scale) * body_factor
	if not uniforms_only:
		pod.model = FIXTURE.TALL_DOOR_MODEL
	var center := FIXTURE.center_for_scale(scaled_pod, cell)
	pod.center = [center.x, center.y]
	pod.model_scale = scaled_pod
	var layout := FIXTURE.build(registry, center, scaled_pod, 0.0, cell, pod.model)
	stand = layout.stand_cells
	assert(stand.size() == 2 and HEX.are_neighbors(stand[0], stand[1]))
	add_child(registry)
	var dressing := DRESSING.build(self, {"structures": [pod]})
	var habitat: Node3D = dressing.root.get_node(NodePath(pod.id))
	_ground(center, cell)
	_light()
	for i in stand.size():
		var p := HEX.axial_to_plane(Vector2(stand[i])) * cell
		_highlight(p, cell, Color("97d7c8") if i == 0 else Color("f5cb88"))
		figure_bounds.append(FIGURE.spawn(self, view, ["medium", "light"][i], Vector3(p.x, 0, p.y), body_factor, PI / 2.0))
	frame_origin = Vector3(center.x + 0.009 * scaled_pod, 0.0, center.y + 0.365 * scaled_pod)
	focus_building = Vector3(center.x, scaled_pod * 0.12, center.y + scaled_pod * 0.16)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	add_child(camera)
	camera.current = true
	_angle(0)
	var clear_height := _measure_lintel(habitat)
	assert(uniforms_only or absf(clear_height / units_per_meter - TARGET_HEADROOM_M) < 0.01)
	print("MASSSTAB proportional=", uniforms_only, " zellabstand=", cell, " figur_faktor=", body_factor, " gebaeude_rohskala=", scaled_pod, " stand=", stand, " freie_hoehe=", clear_height, " breite=", JAMB_WIDTH * scaled_pod)
	for box in figure_bounds:
		print("KOERPER welt=", box, " helm_bis_sturz=", clear_height - box.end.y)
	var folder := OS.get_environment("SB_HOMEPOD_CAPTURE")
	if not folder.is_empty():
		_capture(folder)

## Cast upwards through the middle of the jamb, just in front of the closed leaf.
## The registered interior floor is at world y=0.
func _measure_lintel(habitat: Node3D) -> float:
	var frame := habitat.find_child("tripo_part_206", true, false) as MeshInstance3D
	var origin := frame.to_local(habitat.to_global(Vector3(0.009, 0.066, 0.367)))
	var faces := frame.mesh.get_faces()
	var lowest := INF
	for i in range(0, faces.size(), 3):
		var hit: Variant = Geometry3D.ray_intersects_triangle(origin, Vector3.UP, faces[i], faces[i+1], faces[i+2])
		if hit != null:
			lowest = minf(lowest, frame.to_global(hit).y)
	assert(is_finite(lowest))
	return lowest

func _material(color: Color, unshaded := false) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 1.0
	if unshaded:
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat

func _ground(center: Vector2, cell: float) -> void:
	var ground := MeshInstance3D.new()
	var plane := BoxMesh.new()
	plane.size = Vector3(150, 8, 150)
	ground.mesh = plane
	ground.position = Vector3(center.x, -4.015, center.y)
	var soil := _material(Color("bf9078"))
	soil.cull_mode = BaseMaterial3D.CULL_DISABLED
	ground.material_override = soil
	add_child(ground)
	var lines := ImmediateMesh.new()
	lines.surface_begin(Mesh.PRIMITIVE_LINES, _material(Color("a7806e")))
	var origin_cell := HEX.round_axial(HEX.plane_to_axial(center / cell))
	for dq in range(-46, 47):
		for dr in range(-39, 40):
			var p := HEX.axial_to_plane(Vector2(origin_cell + Vector2i(dq, dr))) * cell
			var corners := HEX.corners(p, HEX.DEFAULT_RADIUS * cell)
			for i in 3:
				for v in [corners[i], corners[i+1]]:
					lines.surface_add_vertex(Vector3(v.x, 0.001, v.y))
	lines.surface_end()
	var grid := MeshInstance3D.new()
	grid.mesh = lines
	grid.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(grid)

func _highlight(p: Vector2, cell: float, color: Color) -> void:
	var outline := ImmediateMesh.new()
	outline.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _material(color, true))
	var outer := HEX.corners(p, HEX.DEFAULT_RADIUS * cell * 0.98)
	var inner := HEX.corners(p, HEX.DEFAULT_RADIUS * cell * 0.85)
	for i in 6:
		var j := (i + 1) % 6
		for v in [inner[i], outer[j], outer[i], inner[i], inner[j], outer[j]]:
			outline.surface_add_vertex(Vector3(v.x, 0.012, v.y))
	outline.surface_end()
	var mark := MeshInstance3D.new()
	mark.mesh = outline
	mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mark)

func _light() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("c9b0a1")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("e6e5e3")
	env.ambient_light_energy = 0.60
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, 28, 0)
	sun.light_energy = 0.94
	sun.shadow_enabled = true
	add_child(sun)

func _angle(mode: int) -> void:
	var target := focus_building + Vector3.UP
	var offset := Vector3(1.08 / sqrt(2.0), sin(deg_to_rad(VIEW.DEFAULT_CAMERA_PITCH_DEGREES)) * 1.18, 1.08 / sqrt(2.0))
	camera.size = 22.0
	if mode == 1:
		target = frame_origin + Vector3(0, 1.65, 0)
		offset = Vector3.BACK
		camera.size = 4.65
	if mode == 2:
		target = frame_origin + Vector3(0, 1.15, 1.3)
		camera.size = 7.5
	# Frontal muss auch die Vorderkante des Bodenquaders vor der Kamera liegen.
	camera.position = target + offset.normalized() * (110.0 if mode == 1 else 65.0)
	camera.look_at(target, Vector3.UP)

func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed:
		if event.keycode in [KEY_1, KEY_2, KEY_3]:
			_angle(event.keycode - KEY_1)

func _capture(folder: String) -> void:
	var prefix := "Gleichmaessig" if uniforms_only else "Homepod"
	for mode in 3:
		_angle(mode)
		for frame in 5:
			await RenderingServer.frame_post_draw
		var filename := "%s-%s.png" % [prefix, ["Spielwinkel", "Tuer", "Nachbarfelder"][mode]]
		var result := get_viewport().get_texture().get_image().save_png(folder.path_join(filename))
		if result != OK:
			push_error("Aufnahme fehlgeschlagen: " + filename)
			get_tree().quit(1)
			return
	get_tree().quit()

func _exit_tree() -> void:
	view.free()

extends Node3D
## F6 im Projekt. 1 zeigt den Startwinkel, 2 die Übersicht. Das Mausrad zoomt in Spielstufen.
const TERRAIN = preload("res://art/pumpstation_massprobe/landschaft.scn")
const EQUIPMENT = preload("res://art/pumpstation_massprobe/technik.scn")
const LIGHT = preload("res://art/pumpstation_massprobe/licht.scn")
const GRID = preload("res://art/pumpstation_massprobe/spielhex.gdshader")
const VIEW = preload("res://scripts/terrain/terrain_map_3d_view.gd")
const FIGURE = preload("res://scripts/tests/homepod_massprobe/massprobe_figur.gd")
const PEOPLE = preload("res://scripts/terrain/personnel_model_catalog.gd")
const HOME = preload("res://scripts/tests/homepod_massprobe/homepod_fixture.gd")
const DRESSING = preload("res://scripts/terrain/place_reference_dressing.gd")
const INTERIOR = preload("res://scripts/terrain/gebaeude_innenraum.gd")
const BLOCKING = preload("res://scripts/terrain/outpost_structure_blocking.gd")
const HEX = preload("res://scripts/terrain/hex_grid.gd")
const START_SIZE := 22.0
const WHEEL := 1.2

var stage := Node3D.new()
var camera := Camera3D.new()
var view := VIEW.new()
var zoom_step := 0
var meters: float
var focus := Vector3.ZERO
var start_size := START_SIZE
var facility := Node3D.new()
var pitch_direction := Vector3(1.08 / sqrt(2.0), sin(deg_to_rad(VIEW.DEFAULT_CAMERA_PITCH_DEGREES)) * 1.18, 1.08 / sqrt(2.0)).normalized()

func _ready() -> void:
	var cell := BLOCKING.cell_size()
	meters = 2.0 * HEX.DEFAULT_RADIUS * cell
	var body_factor := meters / float(PEOPLE.load_config().units_per_meter)
	stage.name = "StationInMetern"
	stage.scale = Vector3.ONE * meters
	add_child(stage)
	stage.add_child(TERRAIN.instantiate())
	stage.add_child(facility)
	var equipment := EQUIPMENT.instantiate()
	facility.add_child(equipment)
	# Der Lichtmast steht neben dem verbreiterten Wohnfundament, abseits der Eingangsstufen.
	var mast := equipment.find_child("flutlichtmast_*", true, false)
	assert(mast != null)
	(mast.get_parent() as Node3D).position = Vector3(-15.30, 0.00057, 3.27)
	_build_home(body_factor)
	var lights := LIGHT.instantiate()
	stage.add_child(lights)
	var sun := lights.get_node("Sonne") as DirectionalLight3D
	sun.directional_shadow_max_distance *= meters
	var env: Environment = lights.get_node("Umgebung").environment
	env.fog_depth_begin *= meters
	env.fog_depth_end *= meters
	for x: float in [8.77, 11.84]:
		var lamp := OmniLight3D.new()
		stage.add_child(lamp)
		lamp.position = Vector3(x, 2.06, -0.57)
		lamp.light_color = Color("#ffd5a6")
		lamp.light_energy = 1.10
		lamp.omni_range = 3.10 * meters
		lamp.omni_attenuation = 1.36
	var overlay := ShaderMaterial.new()
	overlay.shader = GRID
	overlay.set_shader_parameter("cell_size", cell)
	overlay.set_shader_parameter("ink", Color(0.34, 0.18, 0.10, 0.46))
	var surfaces := get_tree().get_nodes_in_group("pumpstation_hex_boden").filter(func(n): return stage.is_ancestor_of(n))
	assert(surfaces.size() == 3)
	for surface in surfaces:
		surface.material_overlay = overlay
	# Bodenhöhen in Metern aus dem Höhenfeld dieser Landschaft bzw. vom Ansaugfundament.
	var cells := [Vector2i(-17,6), Vector2i(-16,6), Vector2i(9,3), Vector2i(-9,23)]
	assert(HEX.are_neighbors(cells[0], cells[1]))
	overlay.set_shader_parameter("mark_a", HEX.axial_to_plane(cells[0]) * cell)
	overlay.set_shader_parameter("mark_b", HEX.axial_to_plane(cells[1]) * cell)
	var heights := [-0.04435, -0.04174, -0.05892, -1.77]
	var armors := ["medium", "light", "medium", "light"]
	var headings := [85.0, 68.0, -68.0, -78.0]
	for i in cells.size():
		var p := HEX.axial_to_plane(cells[i]) * cell
		var pos := Vector3(p.x, heights[i] * meters, p.y)
		var bounds := FIGURE.spawn(self, view, armors[i], pos, body_factor, deg_to_rad(headings[i]))
		assert(bounds.size.y / meters > 1.65 and bounds.size.y / meters < 1.85)
		print("STANDFELD ", cells[i], " ", armors[i], " Standpunkt ", pos, " Körperhöhe m ", bounds.size.y / meters)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.far = 400
	add_child(camera)
	camera.current = true
	_frame_station()
	_set_zoom(0)
	if not OS.get_environment("SB_PUMPSTATION_CAPTURE").is_empty():
		_capture(OS.get_environment("SB_PUMPSTATION_CAPTURE"))

func _build_home(factor: float) -> void:
	var map: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://maps/fortified_outpost.json"))
	var pod: Dictionary
	for spec: Dictionary in map.place_presentation.structures:
		if spec.id == "OutpostHabitat":
			pod = spec.duplicate(true)
	assert(not pod.is_empty())
	pod.model = HOME.TALL_DOOR_MODEL
	var scale_m: float = float(pod.model_scale) * factor / meters
	# Rechte Seitenwand greift 8 cm in den westlichen Gangrahmen.
	var x := -5.95 + 0.08 - 0.4895 * scale_m
	var z := -1.60
	pod.center = [x, z]
	pod.model_scale = scale_m
	pod.name = ""
	var top := 0.13
	var concrete := StandardMaterial3D.new()
	concrete.albedo_color = Color("#a49380")
	concrete.roughness = 0.97
	var back := z - 0.438 * scale_m - 0.10
	var front := z + 0.308 * scale_m + 0.13
	var step_edge := z + 0.438 * scale_m + 0.13
	_slab(Vector3(x, top - 0.17, (back+front)*0.5), Vector3(scale_m+0.25, 0.34, front-back), concrete)
	_slab(Vector3(x+0.009*scale_m, top - 0.17, (front+step_edge)*0.5), Vector3(2.40, 0.34, step_edge-front), concrete)
	var holder := Node3D.new()
	facility.add_child(holder)
	# Die bestehende Gebäude-Darstellung senkt den Innenboden auf das Standniveau.
	# Hier sitzt die unterste Stufe auf dem Fundament.
	var floor_local: float = INTERIOR.entry_for_model(pod.model).floor_local_m
	holder.position.y = top + scale_m * floor_local
	var result := DRESSING.build(holder, {"structures":[pod]})
	var building: Node3D = result.root.get_node(NodePath(pod.id))
	assert(is_equal_approx(building.global_basis.get_scale().y, 3.4 * factor))
	var frame := building.find_child("tripo_part_206", true, false) as MeshInstance3D
	var floor_world := building.to_global(Vector3(0.009, floor_local, 0.367))
	var start := frame.to_local(floor_world)
	var triangles := frame.mesh.get_faces()
	var height := INF
	for i in range(0, triangles.size(), 3):
		var hit: Variant = Geometry3D.ray_intersects_triangle(start, Vector3.UP, triangles[i], triangles[i+1], triangles[i+2])
		if hit != null:
			height = minf(height, (frame.to_global(hit).y-floor_world.y)/meters)
	assert(absf(height - 2.10) < 0.01)
	print("HOMEPOD Türhöhe m ", height, " Faktor ", factor, " Zentrum m ", pod.center)

func _slab(center: Vector3, size: Vector3, material: Material) -> void:
	var pad := MeshInstance3D.new()
	var slab := BoxMesh.new()
	slab.size = size
	pad.mesh = slab
	pad.position = center
	pad.material_override = material
	facility.add_child(pad)

func _frame_station() -> void:
	# Werkstatt, Pod, Tank und Ansaugung sollen bei beliebigem Seitenverhältnis ins Startbild passen.
	camera.position = pitch_direction * 165.0 * meters
	camera.look_at(Vector3.ZERO, Vector3.UP)
	# Begrenzende Punkte der Wohnsohle, Dachaufbauten, Werkstatt, Tankplatte und Ansaugung.
	# Ein gemeinsamer Hüllquader der geknickten Rohrleitung würde ein leeres Stück Bachbett einrahmen.
	var anchors := PackedVector3Array([
		Vector3(-17.46, 0.13, -6.84), Vector3(-17.46, 2.90, -4.8),
		Vector3(-15, 5.2, -4), Vector3(-17.46, 0.13, 2.15), Vector3(-11.6, 0.13, 3.8),
		Vector3(22.40, 0.125, 2.50), Vector3(22.40, 0.125, -2.61),
		Vector3(0.13, -1.77, 17.69), Vector3(2.65, -1.77, 17.55), Vector3(17, 3.2, -7.65)
	])
	var bounds := Rect2()
	for anchor in anchors:
		var v := stage.to_global(anchor)
		bounds = bounds.expand(Vector2(camera.basis.x.dot(v), camera.basis.y.dot(v)))
	var viewport := get_viewport().get_visible_rect().size
	start_size = maxf(START_SIZE, maxf(bounds.size.y, bounds.size.x * viewport.y / viewport.x) * 1.10)
	focus = camera.basis.x * bounds.get_center().x + camera.basis.y * bounds.get_center().y

func _set_zoom(step: int) -> void:
	zoom_step = clampi(step, 0, 2)
	camera.size = start_size * pow(WHEEL, zoom_step)
	camera.position = focus + pitch_direction * 165.0 * meters
	camera.look_at(focus, Vector3.UP)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_1: _set_zoom(0)
		if event.keycode == KEY_2: _set_zoom(1)
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_DOWN: _set_zoom(zoom_step + 1)
		if event.button_index == MOUSE_BUTTON_WHEEL_UP: _set_zoom(zoom_step - 1)

func _capture(folder: String) -> void:
	for step: int in [0,1]:
		_set_zoom(step)
		for frame in 8:
			await RenderingServer.frame_post_draw
		var filename := "Pumpstation-Start.png" if step == 0 else "Pumpstation-Uebersicht.png"
		if get_viewport().get_texture().get_image().save_png(folder.path_join(filename)) != OK:
			push_error("Aufnahme fehlgeschlagen: " + filename)
			get_tree().quit(1)
			return
		print("AUFNAHME ", filename, " Kamera ", camera.size)
	print("PUMPSTATION_MASSPROBE_OK")
	get_tree().quit()

func _exit_tree() -> void:
	view.free()

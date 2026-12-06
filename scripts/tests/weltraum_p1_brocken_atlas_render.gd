extends SceneTree
## Weltraum P1, Werkzeug (nicht im Spiel): rendert die Felsen-GLBs aus Assets/curated/felsen_20261129 von schraeg oben in einen
## Atlas mit 5 Varianten (klein, mittel, gross, gross gedreht, mittel gedreht), entsaettigt im Mondgestein-Ton.
## Ohne --headless starten: <godot> --path . --rendering-method forward_plus -s res://scripts/tests/weltraum_p1_brocken_atlas_render.gd
const OUT := "res://art/orbit_asteroids/brocken_atlas.png"
const CELL := 128
const VARIANTS := [
	["res://Assets/curated/felsen_20261129/brocken_klein_01.glb", 0.0],
	["res://Assets/curated/felsen_20261129/brocken_mittel_01.glb", 0.0],
	["res://Assets/curated/felsen_20261129/brocken_gross_01.glb", 0.0],
	["res://Assets/curated/felsen_20261129/brocken_gross_01.glb", 2.1],
	["res://Assets/curated/felsen_20261129/brocken_mittel_01.glb", 3.5],
]
## Mondgestein: Grauwert mit leichtem warmem Stich, 15 % Restfarbe.
const TONE := Color(0.66, 0.64, 0.60)
const KEEP_COLOR := 0.15

func _initialize() -> void:
	_run.call_deferred()

func _aabb(node: Node) -> AABB:
	var result := AABB()
	var first := true
	var stack: Array[Node] = [node]
	while not stack.is_empty():
		var current: Node = stack.pop_back()
		if current is MeshInstance3D and (current as MeshInstance3D).mesh != null:
			var box: AABB = (current as MeshInstance3D).global_transform * (current as MeshInstance3D).mesh.get_aabb()
			result = box if first else result.merge(box)
			first = false
		for child in current.get_children(): stack.append(child)
	return result

func _run() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("Ohne --headless starten (Bild wird gerendert)."); quit(1); return
	var atlas := Image.create(CELL * VARIANTS.size(), CELL, false, Image.FORMAT_RGBA8)
	for index in VARIANTS.size():
		var path: String = VARIANTS[index][0]
		var scene := load(path) as PackedScene
		if scene == null: push_error("fehlt: " + path); quit(1); return
		var viewport := SubViewport.new()
		viewport.size = Vector2i(CELL, CELL)
		viewport.transparent_bg = true
		viewport.own_world_3d = true
		viewport.msaa_3d = Viewport.MSAA_4X
		viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(viewport)
		var model := scene.instantiate() as Node3D
		viewport.add_child(model)
		model.rotation.y = float(VARIANTS[index][1])
		var box := _aabb(model)
		model.position -= box.get_center()
		var extent := maxf(box.size.x, box.size.z)
		var camera := Camera3D.new()
		camera.projection = Camera3D.PROJECTION_ORTHOGONAL
		camera.size = extent * 1.08
		viewport.add_child(camera)
		camera.look_at_from_position(Vector3(0, extent * 3.0, extent * 1.1), Vector3.ZERO, Vector3.UP)
		var light := DirectionalLight3D.new()
		light.light_energy = 1.4
		viewport.add_child(light)
		light.look_at_from_position(Vector3(-4, 8, 3), Vector3.ZERO, Vector3.UP)
		var environment := Environment.new()
		environment.background_mode = Environment.BG_CLEAR_COLOR
		environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		environment.ambient_light_color = Color(0.75, 0.78, 0.85)
		environment.ambient_light_energy = 0.45
		camera.environment = environment
		for i in 4: await RenderingServer.frame_post_draw
		var image := viewport.get_texture().get_image()
		image.convert(Image.FORMAT_RGBA8)
		for y in CELL:
			for x in CELL:
				var c := image.get_pixel(x, y)
				var lum := c.r * 0.299 + c.g * 0.587 + c.b * 0.114
				var gray := Color(TONE.r * lum * 1.35, TONE.g * lum * 1.35, TONE.b * lum * 1.35)
				atlas.set_pixel(index * CELL + x, y, Color(lerpf(gray.r, c.r, KEEP_COLOR), lerpf(gray.g, c.g, KEEP_COLOR), lerpf(gray.b, c.b, KEEP_COLOR), c.a))
		viewport.queue_free()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT.get_base_dir()))
	var error := atlas.save_png(ProjectSettings.globalize_path(OUT))
	print("ATLAS ", OUT, " ", error)
	quit(0 if error == OK else 1)

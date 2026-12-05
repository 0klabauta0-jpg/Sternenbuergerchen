extends SceneTree
## Restplan Modellgroessen Teil 2 (docs/tasks/MODELLGROESSEN_ZENTRAL_2026_12_05.md): Bildbelege 1920 x 1080, nicht kopflos.
## 1. GM02 Relaisgrat, Kern um die Relaisstation (Wohn-Pod, Aussenposten, Requisiten der Karte), feste Kamera.
## 2. Fussstaub GM02 nah: heute (Einsatz-Staub im Altmass 0,2908 je Meter) und umgestellt (1,1632 je Meter), gleiche
##    Kamera. Umgestellt wird NUR in dieser Probe (Shader-Parameter), nicht im Spiel: Entscheidung des Nutzers.
## 3. Heimatbasis Standardkamera.
## Schreibt PNGs nach SB_MS_CAPTURE_DIR, Endung SB_MS_CAPTURE_TAG (z. B. "_vorher"). SB_MS_ONLY=gm02|basis begrenzt.
const MAP = preload("res://scripts/terrain/terrain_map_data.gd")
const VIEW = preload("res://scripts/terrain/terrain_map_3d_view.gd")
const OUTPOSTS = preload("res://scripts/terrain/outpost_structure_models.gd")
const FIELD_SCALE = preload("res://scripts/terrain/field_asset_scale.gd")
const DUST_SHADER: Shader = preload("res://shaders/terrain/frontier_model_dust.gdshader")

const SIZE := Vector2i(1920, 1080)
const GM02 := "res://maps/Ground_Mission02_128x128.json"
const RELAY_MARKER := "spawn_enemy_patrol"

var _output := ""
var _tag := ""


func _initialize() -> void:
	create_timer(240.0).timeout.connect(func() -> void:
		printerr("CAPTURE_TIMEOUT")
		quit(3))
	call_deferred("_run")


func _frames(count: int = 8) -> void:
	for i in count:
		await process_frame


func _settle(view) -> void:
	await _frames(10)
	for i in 1500:
		if Array(view.get("_regional_pending_chunks")).is_empty():
			break
		await process_frame
	view.call("_request_viewport_redraw", true)
	await _frames(30)


func _capture(id: String, info: String) -> void:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var path := _output.path_join(id + _tag + ".png")
	var ok := image != null and image.save_png(path) == OK
	print("CAPTURE %s %s %s" % ["OK" if ok else "FAIL", path, info])


func _scales(view) -> String:
	var parts: PackedStringArray = []
	var world: Node = view.get("_world_root")
	for node: Node in world.find_children("*", "Node3D", true, false):
		if node.has_meta("outpost_structure_id"):
			parts.append("%s=%.4f" % [String(node.get_meta("outpost_structure_id")), (node as Node3D).scale.x])
	var dressing: Node = view.get("_place_dressing_root")
	var total := 0.0
	var count := 0
	if dressing != null:
		for child: Node in dressing.get_children():
			if child is Node3D and not child is Label3D:
				total += (child as Node3D).scale.x
				count += 1
	parts.append("ausstattung=%d summe=%.4f" % [count, total])
	return " ".join(parts)


func _dust_materials(node: Node, out: Array) -> void:
	for mesh: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		for i in mesh.get_surface_override_material_count():
			var material := mesh.get_surface_override_material(i) as ShaderMaterial
			if material != null and material.shader == DUST_SHADER and not out.has(material):
				out.append(material)


func _gm02() -> void:
	var map = MAP.load_from_file(GM02)
	var view = VIEW.new()
	root.add_child(view)
	view.set_authoring_markers_visible(false)
	view.set_mission_atmosphere_enabled(true)
	var focus: Vector2 = map.get_marker_position(RELAY_MARKER)
	view.configure_from_map(map, focus, 30.0)
	await _settle(view)
	var world: Node3D = view.get("_world_root")
	if world.find_child(OUTPOSTS.NODE_NAME, true, false) == null:
		OUTPOSTS.build(view, world, map)
		await _frames(10)
	print("MASS GM02 %s" % _scales(view))
	await _capture("gm02_kern", "size=%.1f" % view.get_camera_size())
	view.zoom_camera((view.get_camera_size() - 12.0) / 2.2)
	await _settle(view)
	await _capture("gm02_staub_heute", "size=%.1f" % view.get_camera_size())
	var materials: Array = []
	_dust_materials(world, materials)
	for material: ShaderMaterial in materials:
		material.set_shader_parameter("units_per_meter", FIELD_SCALE.UNITS_PER_METER)
	view.call("_request_viewport_redraw", true)
	await _frames(20)
	await _capture("gm02_staub_umgestellt", "materialien=%d units_per_meter=%.4f" % [materials.size(), FIELD_SCALE.UNITS_PER_METER])
	view.queue_free()
	await _frames(4)


func _homebase() -> void:
	var base: Control = (load("res://scenes/meta/explorable_homebase.tscn") as PackedScene).instantiate()
	root.add_child(base)
	base.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	base.call("set_active", true)
	var view = base.get("_view")
	await _settle(view)
	await _capture("basis_nah", "size=%.1f" % view.get_camera_size())
	base.call("set_active", false)
	base.queue_free()
	await _frames(4)


func _run() -> void:
	_output = OS.get_environment("SB_MS_CAPTURE_DIR")
	_tag = OS.get_environment("SB_MS_CAPTURE_TAG")
	if _output.is_empty() or DisplayServer.get_name() == "headless":
		printerr("Bildbeleg braucht SB_MS_CAPTURE_DIR und ein echtes Fenster")
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(_output)
	root.size = SIZE
	root.content_scale_size = SIZE
	var only := OS.get_environment("SB_MS_ONLY")
	if only != "basis":
		await _gm02()
	if only != "gm02":
		await _homebase()
	quit(0)

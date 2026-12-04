extends SceneTree

const CLINIC = preload("res://scenes/terrain/polisa_station_clinic_visual.tscn")
const HISTORICAL = preload("res://scenes/terrain/polisa_station_administration_visual.tscn")
const PAD_ASSET := "res://Assets/curated/polisar_r09_20261114/polisar_pads_tripo.glb"
const FACTS := "res://art/polisar_r09_20261114/layout_clinic_compiled.json"
var passed := 0
var failed := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var output := OS.get_environment("SB_POLISAR_TRIPO_PAD_OUTPUT")
	var world := Node3D.new()
	root.add_child(world)
	var baseline: Node3D = CLINIC.instantiate()
	baseline.set("tripo_small_pads", false)
	world.add_child(baseline)
	var original := baseline.get_node_or_null("PolisarModel/Pads") as MeshInstance3D
	_check(original != null and original.visible, "The before view uses the original generated Pads")
	if not output.is_empty():
		_configure_view(world)
		await _capture(output.path_join("small-pads-before.png"))
	baseline.free()

	var clinic: Node3D = CLINIC.instantiate()
	world.add_child(clinic)
	var old := clinic.get_node_or_null("PolisarModel/Pads") as MeshInstance3D
	var replacement := clinic.get_node_or_null("PolisarModel/PolisarTripoPads") as Node3D
	_check(old != null and not old.visible and replacement != null, "The active clinic swaps specifically the Pads visual")
	_check(replacement != null and replacement.get_node_or_null("Polisar_M_L_Connectors") is MeshInstance3D, "M and L decks and the bridges retain authored geometry")
	_check(replacement != null and replacement.find_children("*", "CollisionObject3D", true, false).is_empty(), "The replacement owns no physics shapes")
	_check(ResourceLoader.get_dependencies(PAD_ASSET).is_empty(), "The Tripo textures are embedded in the imported asset")
	var facts: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FACTS))
	for pad: Dictionary in facts.pads:
		if pad["class"] != "S" or replacement == null:
			continue
		var instance := replacement.get_node_or_null("Tripo_" + String(pad.id)) as MeshInstance3D
		_check(instance != null, "Original Tripo geometry is present on deck " + String(pad.number))
		if instance == null:
			continue
		var rect := instance.get_aabb()
		var center := Vector3(float(pad.center[0]), 0.0, float(pad.center[1]))
		_check(instance.position.is_equal_approx(center) and absf(rect.get_center().x) < .001 and absf(rect.get_center().z) < .001, "Deck " + String(pad.number) + " retains its existing touchdown center")
		_check(absf(rect.size.x - float(pad.size[0])) < .001 and absf(rect.size.z - float(pad.size[1])) < .001, "Deck " + String(pad.number) + " stays inside its existing 8 x 6 footprint")
		_check(instance.mesh.get_surface_count() == 22, "Deck " + String(pad.number) + " retains the original material groups")
	if not output.is_empty():
		await _capture(output.path_join("small-pads-after.png"))
	clinic.free()
	var historical: Node3D = HISTORICAL.instantiate()
	world.add_child(historical)
	var still_original := historical.get_node_or_null("PolisarModel/Pads") as MeshInstance3D
	_check(still_original != null and still_original.visible and historical.get_node_or_null("PolisarModel/PolisarTripoPads") == null, "The previous published Polisar layout uses its own original Pads")
	world.free()
	await process_frame
	print("POLISA_TRIPO_SMALL_PADS passed=", passed, " failed=", failed)
	quit(0 if failed == 0 else 1)


func _configure_view(world: Node3D) -> void:
	root.size = Vector2i(1600, 900)
	var daylight := WorldEnvironment.new()
	daylight.environment = Environment.new()
	daylight.environment.background_mode = Environment.BG_COLOR
	daylight.environment.background_color = Color("111822")
	daylight.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	daylight.environment.ambient_light_color = Color("9daec2")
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
	var focus := Vector3(19, 0, 34.6)
	camera.position = focus + Vector3(7, 24, 21)
	camera.look_at(focus)
	camera.current = true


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

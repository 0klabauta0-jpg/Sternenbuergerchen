extends SceneTree
## Task MODELLGROESSEN_ZENTRAL_2026_12_05: Bildbelege 1920 x 1080 (nicht kopflos).
## 1. Echte begehbare Heimatbasis: Standardkamera (Kommandant, Gebaeude, Landeplaetze) und weit (Plateaus).
## 2. Aschental-Einsatzkarte: zwei aktuelle Figuren vor der Homepod-Tuer und eine Cutlass auf dem Vorfeld.
## Schreibt PNGs nach SB_MS_CAPTURE_DIR; SB_MS_CAPTURE_TAG haengt z. B. "_vorher" an. Druckt MASS-Zeilen in Metern.
const MAP = preload("res://scripts/terrain/terrain_map_data.gd")
const VIEW = preload("res://scripts/terrain/terrain_map_3d_view.gd")
const BUILDER = preload("res://scripts/terrain/personnel_figure_builder.gd")
const SHIPS = preload("res://scripts/terrain/frontier_ship_visuals.gd")
const FIELD_SCALE = preload("res://scripts/terrain/field_asset_scale.gd")

const SIZE := Vector2i(1920, 1080)
const DOOR_HEX := Vector2i(-18, 0)
const FIGURE_HEXES := [Vector2i(-19, 2), Vector2i(-20, 2)]
const SHIP_HEX := Vector2i(-31, 6)

var _output := ""
var _tag := ""


func _initialize() -> void:
	create_timer(900.0).timeout.connect(func() -> void:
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


func _bounds(node: Node) -> AABB:
	var result := AABB()
	var first := true
	for mesh: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		if mesh.mesh == null or not mesh.is_visible_in_tree():
			continue
		var box: AABB = mesh.global_transform * mesh.get_aabb()
		result = box if first else result.merge(box)
		first = false
	return result


func _homebase() -> void:
	var base: Control = (load("res://scenes/meta/explorable_homebase.tscn") as PackedScene).instantiate()
	root.add_child(base)
	base.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	base.call("set_active", true)
	var view = base.get("_view")
	await _settle(view)
	var commander := base.find_child("CommanderVisual", true, false) as Node3D
	if commander != null:
		var box := _bounds(commander)
		print("MASS Kommandant %s hoehe=%.2f m quelle=%s" % [commander.scene_file_path if not commander.scene_file_path.is_empty() else String(commander.get_meta("figure_model_path", commander.name)),
			box.size.y / FIELD_SCALE.HOME_UNITS_PER_METER, "Tripo-Figurenkatalog" if commander.has_meta("figure_height") else "avatar_visual"])
	var mesas := 0
	var widest := 0.0
	for node: Node in view.find_children("FrontierProp_spacekit_rock_large_a*", "Node3D", true, false):
		mesas += 1
		var box := _bounds(node)
		widest = maxf(widest, maxf(box.size.x, box.size.z) / FIELD_SCALE.HOME_UNITS_PER_METER)
	print("MASS Plateaus anzahl=%d groesste_grundflaeche=%.1f m" % [mesas, widest])
	await _capture("basis_nah", "size=%.1f" % view.get_camera_size())
	if commander != null:
		view.call("focus_world_position", base.get("_avatar").position)
		view.zoom_camera((view.get_camera_size() - 7.0) / 2.2)
		await _settle(view)
		await _capture("basis_kommandant", "size=%.1f" % view.get_camera_size())
	view.zoom_camera((view.get_camera_size() - 120.0) / 2.2)
	await _settle(view)
	await _capture("basis_weit", "size=%.1f" % view.get_camera_size())
	base.call("set_active", false)
	base.queue_free()
	await _frames(4)


func _mission() -> void:
	var map = MAP.load_from_file("res://maps/satellite_crash_site.json")
	var view = VIEW.new()
	root.add_child(view)
	view.set_authoring_markers_visible(false)
	view.set_mission_atmosphere_enabled(true)
	var focus: Vector2 = (map.get_tile_at_grid(DOOR_HEX).world_position + map.get_tile_at_grid(SHIP_HEX).world_position) * 0.5
	view.configure_from_map(map, focus, 24.0)
	await _settle(view)
	var holder := Node3D.new()
	holder.name = "ModelScaleProbe"
	(view.get("_world_root") as Node3D).add_child(holder)
	var armors := ["light", "medium"]
	for i in FIGURE_HEXES.size():
		var figure: Node3D = BUILDER.build_figure(armors[i], true, FIELD_SCALE.UNITS_PER_METER)
		if figure == null:
			print("MASS Figur %s fehlt" % armors[i])
			continue
		holder.add_child(figure)
		figure.global_position = view.call("_world_to_surface_3d_position", map.get_tile_at_grid(FIGURE_HEXES[i]).world_position, 0.0)
		figure.rotation.y = PI * 0.75
		var player: AnimationPlayer = BUILDER.figure_player(figure)
		if player != null and not String(figure.get_meta("figure_idle_clip", "")).is_empty():
			player.play(String(figure.get_meta("figure_idle_clip", "")))
		print("MASS Figur %s hoehe=%.2f m" % [armors[i], float(figure.get_meta("figure_height", 0.0)) / FIELD_SCALE.UNITS_PER_METER])
	var ship: Dictionary = SHIPS.get_ship("cutlass_01")
	var scene := load(String(ship.get("model_path", ""))) as PackedScene
	if scene != null:
		var hull := scene.instantiate() as Node3D
		holder.add_child(hull)
		hull.scale = Vector3.ONE * SHIPS.physical_ground_scale(ship, FIELD_SCALE.UNITS_PER_METER)
		hull.global_position = view.call("_world_to_surface_3d_position", map.get_tile_at_grid(SHIP_HEX).world_position, 0.0)
		hull.rotation.y = PI * 0.5
		await _frames(2)
		var box := _bounds(hull)
		print("MASS Cutlass laenge=%.1f m hoehe=%.1f m (Katalogfaktor ohne 0,88-Projektion)" % [maxf(box.size.x, box.size.z) / FIELD_SCALE.UNITS_PER_METER, box.size.y / FIELD_SCALE.UNITS_PER_METER])
	view.call("_request_viewport_redraw", true)
	await _frames(30)
	await _capture("einsatz_tuer_dropship", "size=%.1f" % view.get_camera_size())
	view.queue_free()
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
	if OS.get_environment("SB_MS_ONLY") != "einsatz":
		await _homebase()
	await _mission()
	print("CAPTURE_ENDE")
	quit(0)

extends SceneTree
## Task BASIS_SCHLAEFER_WEGE_2026_12_06: Vorher/Nachher-Bilder der Kampagnen-Heimatbasis (nicht kopflos, 1920 x 1080).
## Feste Kameras (Fokus in Ebenenmetern, Groesse, Gier, Neigung), damit vorher und nachher dieselbe Kamera haben.
## Zwei Schlaefer liegen ueber dieselbe Liegepose wie im Spiel (homebase_sleeper_pose.gd) in den beiden Pod-Betten.
## Schreibt nur PNG-Dateien nach SB_BSW_CAPTURE_DIR (ausserhalb des Projekts); SB_BSW_CAPTURE_TAG z. B. "_vorher".

const SIZE := Vector2i(1920, 1080)
const FIGURE_BUILDER = preload("res://scripts/terrain/personnel_figure_builder.gd")
const SLEEPER_POSE = preload("res://scripts/meta/homebase_sleeper_pose.gd")
const SHOTS := [
	{"id": "a_schlafraum_nah", "focus": Vector2(11.0, 5.6), "size": 3.2, "yaw": 24.0, "pitch": 48.0},
	{"id": "b_basis_uebersicht", "focus": Vector2(25.0, 11.5), "size": 34.0, "yaw": 24.0, "pitch": -1.0},
	{"id": "c_tueren_nah", "focus": Vector2(19.5, 8.5), "size": 16.0, "yaw": 24.0, "pitch": -1.0},
]

var _output := ""
var _tag := ""


func _initialize() -> void:
	create_timer(600.0).timeout.connect(func() -> void:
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


func _plane_to_world(terrain: Node, plane: Vector2) -> Vector2:
	var row := roundi(plane.y * 4.0 / (sqrt(3.0) * 0.5))
	var column := roundi(plane.x * 4.0 - float(row) * 0.5)
	return terrain.call("grid_to_world", Vector2i(column, row))


func _run() -> void:
	_output = OS.get_environment("SB_BSW_CAPTURE_DIR")
	_tag = OS.get_environment("SB_BSW_CAPTURE_TAG")
	if _output.is_empty() or DisplayServer.get_name() == "headless":
		printerr("Bildbeleg braucht SB_BSW_CAPTURE_DIR und ein echtes Fenster")
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(_output)
	root.size = SIZE
	root.content_scale_size = SIZE
	var base: Control = (load("res://scenes/meta/explorable_homebase.tscn") as PackedScene).instantiate()
	root.add_child(base)
	base.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	base.call("set_transport_snapshot", {"mode": "campaign"})
	base.call("set_active", true)
	var view = base.get("_view")
	await _settle(view)
	var stage: Node3D = base.get("_authored_stage")
	var layout: Dictionary = base.get("_layout")
	var count := 0
	for bed: Dictionary in Array(layout.get("beds", [])):
		if String(bed.get("room_id", "")) != "habitat_cutaway_01" or count >= 2:
			continue
		var figure: Node3D = FIGURE_BUILDER.build_figure("light" if count == 0 else "medium", true)
		stage.add_child(figure)
		await _frames(4)
		# Wie im Spiel: Liegemasse aus der gestellten Figur, sobald die Animation laeuft.
		var dims: Dictionary = SLEEPER_POSE.figure_dims(figure)
		var pose: Dictionary = SLEEPER_POSE.pose(bed, dims if not dims.is_empty() else SLEEPER_POSE.DEFAULT_FIGURE_DIMS)
		figure.position = pose.position
		figure.rotation = pose.rotation
		count += 1
		print("SLEEPER %s pos=%s rot=%s" % [String(bed.id), str(figure.position), str(figure.rotation)])
	var terrain: Node = base.get("_terrain")
	var default_pitch: float = float(view.get("_camera_pitch_degrees"))
	for shot in SHOTS:
		view.set("_camera_size", float(shot.size))
		view.set("_camera_yaw_degrees", float(shot.yaw))
		view.set("_camera_pitch_degrees", float(shot.pitch) if float(shot.pitch) > 0.0 else default_pitch)
		view.call("focus_world_position", _plane_to_world(terrain, shot.focus))
		view.call("_update_camera_transform")
		await _settle(view)
		await _capture(String(shot.id), "focus=%s size=%.1f yaw=%.1f pitch=%.1f" % [str(shot.focus), view.get_camera_size(), view.get_camera_yaw_degrees(), float(view.get("_camera_pitch_degrees"))])
	print("CAPTURE_ENDE")
	quit(0)

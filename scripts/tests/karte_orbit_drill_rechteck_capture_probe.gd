extends SceneTree
## Task KARTE_ORBIT_DRILL_RECHTECK_2026_12_05: Bildbelege distress_orbit und fireteam_command_drill_24x24 (nicht kopflos, 1920 x 1080).
## Standard-Iso-Kamera, ganz herausgezoomt, ganze Karte im Bild. Schreibt nur PNG-Dateien in SB_KOD_CAPTURE_DIR.
## SB_KOD_CAPTURE_TAG haengt z. B. "_vorher" an; SB_KOD_MAP_DIR liest die Karten aus einem anderen Ordner (alte Staende).
const MAP = preload("res://scripts/terrain/terrain_map_data.gd")
const VIEW = preload("res://scripts/terrain/terrain_map_3d_view.gd")

const SIZE := Vector2i(1920, 1080)
const SHOTS := [
	{"id": "orbit", "file": "distress_orbit.json"},
	{"id": "drill", "file": "fireteam_command_drill_24x24.json"},
]
const FAR_CAMERA_SIZE := 34.0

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
	await _frames(20)


func _capture(id: String, info: String) -> void:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var path := _output.path_join(id + _tag + ".png")
	var ok := image != null and image.save_png(path) == OK
	print("CAPTURE %s %s %s" % ["OK" if ok else "FAIL", path, info])


func _run() -> void:
	_output = OS.get_environment("SB_KOD_CAPTURE_DIR")
	_tag = OS.get_environment("SB_KOD_CAPTURE_TAG")
	var map_dir := OS.get_environment("SB_KOD_MAP_DIR")
	if map_dir.is_empty():
		map_dir = "res://maps"
	if _output.is_empty() or DisplayServer.get_name() == "headless":
		printerr("Bildbeleg braucht SB_KOD_CAPTURE_DIR und ein echtes Fenster")
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(_output)
	root.size = SIZE
	root.content_scale_size = SIZE
	for shot in SHOTS:
		var map = MAP.load_from_file(map_dir.path_join(String(shot.file)))
		var rect := Rect2()
		var first := true
		for tile in map.get_tiles():
			var p: Vector2 = tile.world_position
			rect = Rect2(p, Vector2.ZERO) if first else rect.expand(p)
			first = false
		var view = VIEW.new()
		root.add_child(view)
		view.set_authoring_markers_visible(false)
		view.set_mission_atmosphere_enabled(true)
		view.configure_from_map(map, rect.get_center(), FAR_CAMERA_SIZE)
		await _settle(view)
		await _capture(String(shot.id) + "_weit", "yaw=%.1f size=%.1f tiles=%d" % [view.get_camera_yaw_degrees(), view.get_camera_size(), map.get_tiles().size()])
		view.queue_free()
		await _frames(4)
	print("CAPTURE_ENDE")
	quit(0)

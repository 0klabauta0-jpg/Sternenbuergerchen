extends SceneTree
## Task KARTEN_GRUNDFLAECHE_ISO_2026_12_05: Bildbelege der Kartengrundflaeche (nicht kopflos, 1920 x 1080).
## Standard-Iso-Kamera (Gier 45, Neigung 40) je nah und herausgezoomt fuer Heimatbasis und Aschental.
## Schreibt nur PNG-Dateien in SB_KG_CAPTURE_DIR (ausserhalb des Projekts); SB_KG_CAPTURE_TAG haengt z. B. "_vorher" an.
const MAP = preload("res://scripts/terrain/terrain_map_data.gd")
const VIEW = preload("res://scripts/terrain/terrain_map_3d_view.gd")

const SIZE := Vector2i(1920, 1080)
const SHOTS := [
	{"id": "heimatbasis", "map": "res://maps/homebase_frontier_exploration.json", "focus": Vector2i(14, 14), "near": 30.0, "far": 120.0},
	{"id": "aschental", "map": "res://maps/satellite_crash_site.json", "focus": Vector2i(-1, -1), "near": 30.0, "far": 120.0},
]

var _output := ""
var _tag := ""


func _initialize() -> void:
	create_timer(1200.0).timeout.connect(func() -> void:
		printerr("CAPTURE_TIMEOUT")
		quit(3))
	call_deferred("_run")


func _frames(count: int = 8) -> void:
	for i in count:
		await process_frame


func _settle(view) -> void:
	print("SETTLE %d ms" % Time.get_ticks_msec())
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
	print("CAPTURE %s %s %s size=%s" % ["OK" if ok else "FAIL", path, info, str(image.get_size() if image else Vector2i.ZERO)])


## Die echte begehbare Heimatbasis (Gebaeude, Landeplaetze, Randfelsen) mit ihrer Standardkamera und herausgezoomt.
func _capture_explorable_homebase() -> void:
	var base: Control = (load("res://scenes/meta/explorable_homebase.tscn") as PackedScene).instantiate()
	root.add_child(base)
	base.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	base.call("set_active", true)
	var view = base.get("_view")
	await _settle(view)
	await _frames(30)
	await _capture("basis_nah", "yaw=%.1f size=%.1f" % [view.get_camera_yaw_degrees(), view.get_camera_size()])
	view.zoom_camera((view.get_camera_size() - 120.0) / 2.2)
	await _settle(view)
	await _frames(30)
	await _capture("basis_weit", "yaw=%.1f size=%.1f" % [view.get_camera_yaw_degrees(), view.get_camera_size()])
	base.call("set_active", false)
	base.queue_free()
	await _frames(4)


func _run() -> void:
	_output = OS.get_environment("SB_KG_CAPTURE_DIR")
	_tag = OS.get_environment("SB_KG_CAPTURE_TAG")
	if _output.is_empty() or DisplayServer.get_name() == "headless":
		printerr("Bildbeleg braucht SB_KG_CAPTURE_DIR und ein echtes Fenster")
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(_output)
	root.size = SIZE
	root.content_scale_size = SIZE
	await _capture_explorable_homebase()
	for shot in SHOTS:
		if OS.get_environment("SB_KG_ONLY") == "basis":
			break
		var map = MAP.load_from_file(String(shot.map))
		var cell: Vector2i = shot.focus
		var focus: Vector2
		if cell == Vector2i(-1, -1):
			var rect := Rect2()
			var first := true
			for tile in map.get_tiles():
				var p: Vector2 = tile.world_position
				rect = Rect2(p, Vector2.ZERO) if first else rect.expand(p)
				first = false
			focus = rect.get_center()
		else:
			focus = map.get_tile_at_grid(cell).world_position
		var view = VIEW.new()
		root.add_child(view)
		view.set_authoring_markers_visible(false)
		view.set_mission_atmosphere_enabled(true)
		view.configure_from_map(map, focus, float(shot.near))
		await _settle(view)
		await _capture(String(shot.id) + "_nah", "yaw=%.1f size=%.1f tiles=%d" % [view.get_camera_yaw_degrees(), view.get_camera_size(), map.get_tiles().size()])
		view.zoom_camera((view.get_camera_size() - float(shot.far)) / 2.2)
		await _settle(view)
		await _capture(String(shot.id) + "_weit", "yaw=%.1f size=%.1f" % [view.get_camera_yaw_degrees(), view.get_camera_size()])
		view.queue_free()
		await _frames(4)
	print("CAPTURE_ENDE")
	quit(0)

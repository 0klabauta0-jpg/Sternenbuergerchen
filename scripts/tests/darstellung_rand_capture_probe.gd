extends SceneTree
## Task DARSTELLUNG_RAND_2026_12_05: Bildbelege (nicht kopflos, 1920 x 1080, Vulkan) fuer Aschental-Fugen,
## Station-192-Requisiten und den Kartenrand der Offset-Rechteck-Karten.
## SB_DR_SHOTS = "karte|ebene_x|ebene_z|groesse|id;..." (Ebene in Welteinheiten der 3D-Ansicht, "c" = Kartenmitte).
## Normales Streaming der Ansicht (keine Sonderladung), damit das Bild zeigt, was das Spiel zeigt.
## Schreibt nur PNG-Dateien nach SB_DR_CAPTURE_DIR (ausserhalb des Projekts); SB_DR_CAPTURE_TAG haengt z. B. "_vorher" an.
const MAP = preload("res://scripts/terrain/terrain_map_data.gd")
const HEX = preload("res://scripts/terrain/hex_grid.gd")
const VIEW = preload("res://scripts/terrain/terrain_map_3d_view.gd")
const SIZE := Vector2i(1920, 1080)

var _output := ""
var _tag := ""


func _initialize() -> void:
	create_timer(280.0).timeout.connect(func() -> void:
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


func _shot(path: String, plane_x: String, plane_z: String, size: float, id: String) -> void:
	var map = MAP.load_from_file(path)
	var view = VIEW.new()
	root.add_child(view)
	view.set_authoring_markers_visible(false)
	view.set_mission_atmosphere_enabled(true)
	var rect := Rect2()
	var first := true
	for tile in map.get_tiles():
		rect = Rect2(tile.world_position, Vector2.ZERO) if first else rect.expand(tile.world_position)
		first = false
	view.configure_from_map(map, rect.get_center(), 30.0)
	await _settle(view)
	if plane_x != "c":
		var cell: float = view.call("_get_3d_cell_size")
		view.set("_focus_grid_position", HEX.plane_to_axial(Vector2(float(plane_x), float(plane_z)) / cell))
	view.set("_camera_size", size)
	view.call("_update_camera_transform")
	await _settle(view)
	await _frames(40)
	await _settle(view)
	await _capture(id, "size=%.1f yaw=%.1f focus=%s" % [view.get_camera_size(), view.get_camera_yaw_degrees(), str(view.get("_focus_grid_position"))])
	view.queue_free()
	await _frames(6)


func _run() -> void:
	_output = OS.get_environment("SB_DR_CAPTURE_DIR")
	_tag = OS.get_environment("SB_DR_CAPTURE_TAG")
	if _output.is_empty() or DisplayServer.get_name() == "headless":
		printerr("Bildbeleg braucht SB_DR_CAPTURE_DIR und ein echtes Fenster")
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(_output)
	root.size = SIZE
	root.content_scale_size = SIZE
	for spec in OS.get_environment("SB_DR_SHOTS").split(";", false):
		var parts := spec.split("|")
		await _shot(parts[0], parts[1], parts[2], float(parts[3]), parts[4])
	print("CAPTURE_ENDE")
	quit(0)

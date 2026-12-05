extends SceneTree
## Task GM02_WACHSEN_512X256_2026_12_05: Bildbelege GM02 Relaisgrat 512x256 (nicht kopflos, 1920 x 1080).
## "gm02_512_weit": Standard-Iso-Kamera, Kartenmitte, ganze Karte im Bild (Kanten parallel zu den Gebaeudekanten).
## "gm02_512_kern": der alte 128er-Kern (Relaisplateau, Hagel, Landestellen) mit dem Uebergang ins neue Land.
## "gm02_512_wrack_nord": ein Wrackfeld im neuen Land an der aeusseren Patrouillenroute.
## Schreibt nur PNG-Dateien in SB_GM02_CAPTURE_DIR (ausserhalb des Projekts).
const MAP = preload("res://scripts/terrain/terrain_map_data.gd")
const HEX = preload("res://scripts/terrain/hex_grid.gd")
const PATH := "res://maps/Ground_Mission02_128x128.json"
const SIZE := Vector2i(1920, 1080)

## Nur fuer den Beleg: alle Boden-Chunks laden, sonst zeigt das Streaming nur den Kamerakreis.
class FullMapView extends "res://scripts/terrain/terrain_map_3d_view.gd":
	func _build_active_visual_chunk_lookup() -> Dictionary:
		var result: Dictionary = {}
		_visual_streaming_chunk_radius = VISUAL_STREAMING_MAX_CHUNK_RADIUS
		for tile in _terrain_map_data.get_tiles():
			result[_get_ground_batch_chunk_position(Vector2i(tile.grid_position))] = true
		return result


var _output := ""


func _initialize() -> void:
	create_timer(560.0).timeout.connect(func() -> void:
		printerr("CAPTURE_TIMEOUT")
		quit(3))
	call_deferred("_run")


func _frames(count: int = 8) -> void:
	for i in count:
		await process_frame


func _settle(view) -> void:
	await _frames(10)
	for i in 3000:
		if Array(view.get("_regional_pending_chunks")).is_empty():
			break
		await process_frame
	view.call("_request_viewport_redraw", true)
	await _frames(30)


func _capture(id: String, info: String) -> void:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var path := _output.path_join(id + ".png")
	var ok := image != null and image.save_png(path) == OK
	print("CAPTURE %s %s %s" % ["OK" if ok else "FAIL", path, info])


func _shot(map, center: Vector2, size: float, id: String) -> void:
	var view = FullMapView.new()
	root.add_child(view)
	view.set_authoring_markers_visible(false)
	view.configure_from_map(map, center, 30.0)
	# Nur fuer den Beleg: ueber die Spielgrenze hinaus herauszoomen, damit die ganze Karte samt Rand im Bild ist.
	view.set("_camera_size", size)
	view.call("_update_camera_transform")
	await _settle(view)
	await _capture(id, "yaw=%.1f size=%.1f tiles=%d grid=%s" % [view.get_camera_yaw_degrees(), view.get_camera_size(), map.get_tiles().size(), str(map.get_grid_size())])
	view.queue_free()
	await _frames(4)


func _world_of_plane(map, plane: Vector2) -> Vector2:
	var cell: Vector2i = HEX.round_axial(HEX.plane_to_axial(plane))
	for tile in map.get_tiles():
		if Vector2i(tile.grid_position) == cell:
			return tile.world_position
	return Vector2.ZERO


func _run() -> void:
	_output = OS.get_environment("SB_GM02_CAPTURE_DIR")
	if _output.is_empty() or DisplayServer.get_name() == "headless":
		printerr("Bildbeleg braucht SB_GM02_CAPTURE_DIR und ein echtes Fenster")
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(_output)
	root.size = SIZE
	root.content_scale_size = SIZE
	var map = MAP.load_from_file(PATH)
	var rect := Rect2()
	var first := true
	for tile in map.get_tiles():
		var p: Vector2 = tile.world_position
		rect = Rect2(p, Vector2.ZERO) if first else rect.expand(p)
		first = false
	await _shot(map, rect.get_center(), 560.0, "gm02_512_weit")
	# old core: plane x 40..168, rows 0..127 -> centre plane (104, 55)
	await _shot(map, _world_of_plane(map, Vector2(112.0, 62.0)), 120.0, "gm02_512_kern")
	for prop: Dictionary in map.get_place_presentation().get("props", []):
		if String(prop.get("site", "")) == "wrackfeld_nord":
			await _shot(map, _world_of_plane(map, Vector2(float(prop.center[0]), float(prop.center[1]))), 34.0, "gm02_512_wrack_nord")
			break
	print("CAPTURE_ENDE")
	quit(0)

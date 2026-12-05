extends SceneTree
## Task KARTE_STATIONEN_RECHTECK_2026_12_05: Bildbelege der Stationskarten, ganz herausgezoomt (nicht kopflos, 1920 x 1080).
## Standard-Iso-Kamera, Mitte der Karte, Kameragroesse so, dass die ganze Karte im Bild ist.
## Schreibt nur PNG-Dateien in SB_ST_CAPTURE_DIR (ausserhalb des Projekts); SB_ST_CAPTURE_TAG haengt z. B. "_vorher" an.
const MAP = preload("res://scripts/terrain/terrain_map_data.gd")
const VIEW = preload("res://scripts/terrain/terrain_map_3d_view.gd")

const SIZE := Vector2i(1920, 1080)
const SHOTS := [
	{"id": "station_64", "map": "res://maps/station_outpost_64x64.json", "size": 62.0},
	{"id": "station_192", "map": "res://maps/station_outpost_192x192.json", "size": 210.0},
]

## Nur fuer den Beleg: alle Boden-Chunks laden, sonst zeigt das Streaming bei grossen Karten nur den Kamerakreis.
class FullMapView extends "res://scripts/terrain/terrain_map_3d_view.gd":
	func _build_active_visual_chunk_lookup() -> Dictionary:
		var result: Dictionary = {}
		_visual_streaming_chunk_radius = VISUAL_STREAMING_MAX_CHUNK_RADIUS
		for tile in _terrain_map_data.get_tiles():
			result[_get_ground_batch_chunk_position(Vector2i(tile.grid_position))] = true
		return result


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


func _run() -> void:
	_output = OS.get_environment("SB_ST_CAPTURE_DIR")
	_tag = OS.get_environment("SB_ST_CAPTURE_TAG")
	if _output.is_empty() or DisplayServer.get_name() == "headless":
		printerr("Bildbeleg braucht SB_ST_CAPTURE_DIR und ein echtes Fenster")
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(_output)
	root.size = SIZE
	root.content_scale_size = SIZE
	for shot in SHOTS:
		var map = MAP.load_from_file(String(shot.map))
		var rect := Rect2()
		var first := true
		for tile in map.get_tiles():
			var p: Vector2 = tile.world_position
			rect = Rect2(p, Vector2.ZERO) if first else rect.expand(p)
			first = false
		# SB_ST_STREAMING=1: echtes Spiel-Streaming (Sichtfenster um die Kamera) bei der groessten Spielzoomstufe.
		var streaming := OS.get_environment("SB_ST_STREAMING") == "1"
		var view = VIEW.new() if streaming else FullMapView.new()
		root.add_child(view)
		view.set_authoring_markers_visible(false)
		view.configure_from_map(map, rect.get_center(), 30.0)
		# Nur fuer den Beleg: ueber die Spielgrenze hinaus herauszoomen, damit die ganze Karte samt Rand im Bild ist.
		view.set("_camera_size", view.get_camera_zoom_limit() if streaming else float(shot.size))
		view.call("_update_camera_transform")
		await _settle(view)
		await _capture(String(shot.id) + ("_spielfenster" if streaming else "_weit"), "yaw=%.1f size=%.1f tiles=%d grid=%s" % [view.get_camera_yaw_degrees(), view.get_camera_size(), map.get_tiles().size(), str(map.get_grid_size())])
		view.queue_free()
		await _frames(4)
	print("CAPTURE_ENDE")
	quit(0)

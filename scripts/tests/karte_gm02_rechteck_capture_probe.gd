extends SceneTree
## Task KARTE_GM02_RECHTECK_2026_12_05: Bildbelege GM02 Relaisgrat (nicht kopflos, 1920 x 1080).
## "weit": Standard-Iso-Kamera, Kartenmitte, ganze Karte im Bild (Kanten parallel zu den Gebaeudekanten).
## "rand_*": Nahaufnahme einer neuen Randkante (nur wenn die Karte versetzte Zeilen hat).
## Schreibt nur PNG-Dateien in SB_GM02_CAPTURE_DIR (ausserhalb des Projekts); SB_GM02_CAPTURE_TAG haengt z. B. "_vorher" an.
const MAP = preload("res://scripts/terrain/terrain_map_data.gd")
const PATH := "res://maps/Ground_Mission02_128x128.json"
const SIZE := Vector2i(1920, 1080)
## Nahaufnahmen: Zelle (Offset-Spalte, Zeile) an einer neu angesetzten Kante, Kameragroesse.
const EDGES := [
	{"id": "rand_west", "col": 3, "row": 104, "size": 34.0},
	{"id": "rand_ost", "col": 124, "row": 30, "size": 34.0},
]
const X0 := 40

## Nur fuer den Beleg: alle Boden-Chunks laden, sonst zeigt das Streaming nur den Kamerakreis.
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


func _run() -> void:
	_output = OS.get_environment("SB_GM02_CAPTURE_DIR")
	_tag = OS.get_environment("SB_GM02_CAPTURE_TAG")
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
	var by_cell: Dictionary = {}
	for tile in map.get_tiles():
		by_cell[Vector2i(tile.grid_position)] = tile
		var p: Vector2 = tile.world_position
		rect = Rect2(p, Vector2.ZERO) if first else rect.expand(p)
		first = false
	await _shot(map, rect.get_center(), 150.0, "gm02_weit")
	if by_cell.has(Vector2i(X0 - 52 + 3, 104)):
		for edge in EDGES:
			var cell := Vector2i(X0 - int(edge.row) / 2 + int(edge.col), int(edge.row))
			await _shot(map, by_cell[cell].world_position, float(edge.size), "gm02_" + String(edge.id))
	print("CAPTURE_ENDE")
	quit(0)

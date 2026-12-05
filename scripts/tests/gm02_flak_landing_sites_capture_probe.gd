extends SceneTree
## L2 (docs/tasks/LOBBY_LANDEPRUEFUNG_2026_12_05.md): Bildbeleg der zwei Flak-Landestellen auf GM02 Relaisgrat mit der
## Batterie Hagel (nicht kopflos, 1920 x 1080, Spielkamera von oben). Ueber das Bild legt die Sonde nur Belegmarken:
## Rumpfflaeche je Stelle (Ebenen-Box +-8.0 x +-7.8), Hagel-Waffenreichweite, Beschriftung.
## Schreibt nur PNG-Dateien in SB_GM02_CAPTURE_DIR (ausserhalb des Projekts).
const MAP = preload("res://scripts/terrain/terrain_map_data.gd")
const PLAN = preload("res://scripts/mission/air_defense_approach_plan.gd")
const AD = preload("res://scripts/combat/air_defense_engagement.gd")
const HEX = preload("res://scripts/terrain/hex_grid.gd")
const PATH := "res://maps/Ground_Mission02_128x128.json"
const SIZE := Vector2i(1920, 1080)
const HULL_HALF := Vector2(8.0, 7.8)


class FullMapView extends "res://scripts/terrain/terrain_map_3d_view.gd":
	func _build_active_visual_chunk_lookup() -> Dictionary:
		var result: Dictionary = {}
		_visual_streaming_chunk_radius = VISUAL_STREAMING_MAX_CHUNK_RADIUS
		for tile in _terrain_map_data.get_tiles():
			result[_get_ground_batch_chunk_position(Vector2i(tile.grid_position))] = true
		return result


class Marks extends Control:
	var shapes: Array = []
	func _draw() -> void:
		for shape in shapes:
			var points: PackedVector2Array = shape.points
			draw_polyline(points, shape.color, 4.0, true)


var _output := ""


func _initialize() -> void:
	create_timer(240.0).timeout.connect(func() -> void:
		printerr("CAPTURE_TIMEOUT")
		quit(3))
	call_deferred("_run")


func _frames(count: int = 8) -> void:
	for i in count:
		await process_frame


static func _plane_world(p: Vector2) -> Vector2:
	return Vector2((p.x - p.y) * 64.0, (p.x + p.y) * 32.0)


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
	var heights: Dictionary = {}
	for tile in map.get_tiles():
		heights[Vector2i(tile.grid_position)] = int(tile.height_level)
	var height_at := func(c: Vector2i) -> int: return int(heights.get(c, 0))
	var presentation: Dictionary = map.get_place_presentation()
	var hagel: Dictionary = {}
	for vehicle in PLAN.vehicles_from_props(Array(presentation.get("props", [])), height_at):
		if String(vehicle.unit_id) == "hagel":
			hagel = vehicle
	var sites: Array = Array(presentation.get("air_defense_landing_sites", []))
	if hagel.is_empty() or sites.size() != 2:
		printerr("Karte ohne Hagel oder ohne zwei Landestellen")
		quit(1)
		return
	var hagel_plane: Vector2 = HEX.axial_to_plane(Vector2(Vector2i(hagel.cell)))
	var center_plane := hagel_plane
	for site in sites:
		center_plane += Vector2(float(site.center[0]), float(site.center[1]))
	center_plane /= 3.0
	var view = FullMapView.new()
	root.add_child(view)
	view.set_authoring_markers_visible(false)
	view.configure_from_map(map, _plane_world(center_plane), 30.0)
	view.set("_camera_size", 44.0)
	view.call("_update_camera_transform")
	await _frames(10)
	for i in 1500:
		if Array(view.get("_regional_pending_chunks")).is_empty():
			break
		await process_frame
	view.call("_request_viewport_redraw", true)
	await _frames(30)
	await RenderingServer.frame_post_draw
	var plain := root.get_texture().get_image()
	plain.save_png(_output.path_join("gm02_flak_landestellen_ohne_marken.png"))
	# Belegmarken
	var layer := CanvasLayer.new()
	root.add_child(layer)
	var marks := Marks.new()
	marks.size = Vector2(SIZE)
	layer.add_child(marks)
	var colors := [Color(1.0, 0.55, 0.1), Color(0.2, 0.85, 1.0)]
	for index in sites.size():
		var site: Dictionary = sites[index]
		var c := Vector2(float(site.center[0]), float(site.center[1]))
		var corners: PackedVector2Array = []
		for corner in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1)]:
			corners.append(view.world_to_screen_position(_plane_world(c + corner * HULL_HALF)))
		marks.shapes.append({"points": corners, "color": colors[index]})
		_label(layer, view.world_to_screen_position(_plane_world(c)), "Stelle %d: %s" % [index + 1, String(site.name)], colors[index])
	var reach: float = float(AD.unit("hagel").get("weapon_range_hex", 16))
	var ring: PackedVector2Array = []
	for step in 73:
		var angle := TAU * float(step) / 72.0
		ring.append(view.world_to_screen_position(_plane_world(hagel_plane + Vector2(cos(angle), sin(angle)) * reach)))
	marks.shapes.append({"points": ring, "color": Color(1.0, 0.25, 0.25, 0.85)})
	_label(layer, view.world_to_screen_position(_plane_world(hagel_plane)) + Vector2(0, -40), "Hagel (Reichweite %d Felder)" % int(reach), Color(1.0, 0.35, 0.35))
	marks.queue_redraw()
	await _frames(6)
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var path := _output.path_join("gm02_flak_landestellen.png")
	print("CAPTURE %s %s hagel=%s sites=%s" % ["OK" if image.save_png(path) == OK else "FAIL", path, str(hagel.cell), str(sites.map(func(s): return s.cell))])
	print("CAPTURE_ENDE")
	quit(0)


func _label(layer: CanvasLayer, at: Vector2, text: String, color: Color) -> void:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 26)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 8)
	layer.add_child(label)
	label.position = at - Vector2(label.get_minimum_size().x * 0.5, 14.0)

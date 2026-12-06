extends Control
## Minimap im Einsatz (Kartenansicht 06.12.2026, Punkt 4). Unten rechts, zeigt die Karte, die eigenen Leute, bekannte Ziele
## und den Kameraausschnitt; ein Klick (oder Ziehen) fährt die Kamera dorthin.
## Nur Anzeige und Kamerabefehl: liest die Kartenansicht (Primary3DView) und den Controller, speichert keinen Spielzustand.
## Hotpath: Das Kartenbild entsteht einmal je Karte stufenweise (TILE_BUDGET_USEC je Bild); Punkte und Ausschnitt werden alle
## REFRESH_SECONDS gelesen und nur bei Änderung neu gezeichnet.

const REFRESH_SECONDS: float = 0.25
const TILE_BUDGET_USEC: int = 2500
const IMAGE_MAX_SIDE: int = 320
const FRAME_COLOR := Color(0.03, 0.06, 0.08, 0.86)
const EDGE_COLOR := Color(0.55, 0.66, 0.66, 0.9)
const OWN_COLOR := Color(0.25, 0.85, 0.78)
const OBJECTIVE_COLOR := Color(0.98, 0.72, 0.22)
const VIEW_COLOR := Color(0.96, 0.96, 0.9, 0.95)
const PADDING: float = 6.0
const HEX_GRID_SCRIPT: GDScript = preload("res://scripts/terrain/hex_grid.gd")

var _controller: Node = null
var _view: Node = null
var _bounds := Rect2()
var _hex := false
var _map_key := ""
var _image: Image = null
var _texture: ImageTexture = null
var _tiles: Array = []
var _tile_cursor: int = 0
var _cell_pixels := Vector2.ONE
var _cell_block := Vector2i.ONE
var _image_ready := false
var _refresh_left: float = 0.0
var _own_points: PackedVector2Array = PackedVector2Array()
var _objective_points: PackedVector2Array = PackedVector2Array()
var _footprint: PackedVector2Array = PackedVector2Array()
var _signature := ""
var _dragging := false
var _draw_count: int = 0
var _jump_count: int = 0


func _init() -> void:
	name = "Minimap"
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_NONE
	set_meta("ui_sets_gameplay_truth", false)
	tooltip_text = "Übersicht – Klick fährt die Kamera dorthin"


func setup(controller: Node) -> void:
	_controller = controller


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	if not _image_ready and not _tiles.is_empty():
		_build_image_step()
	_refresh_left -= delta
	if _refresh_left > 0.0:
		return
	_refresh_left = REFRESH_SECONDS
	refresh()


func _find_view() -> Node:
	if _controller == null or not is_instance_valid(_controller):
		return null
	var bridge = _controller.get("_primary_view_bridge")
	if bridge == null:
		return null
	return bridge.call("get_primary_view", _controller.get_parent()) as Node


## Liest Karte, Punkte und Ausschnitt; zeichnet nur bei Änderung neu. Für Prüfer öffentlich.
func refresh() -> void:
	_view = _find_view()
	if _view == null or not _view.has_method("get_minimap_frame"):
		visible_state(false)
		return
	var frame: Dictionary = _view.call("get_minimap_frame")
	if not bool(frame.get("ok", false)):
		visible_state(false)
		return
	visible_state(true)
	var bounds: Rect2 = frame.bounds
	var map_data = _view.call("get_minimap_terrain_map_data")
	var key := "%s|%s|%d" % [str(bounds), str(map_data.get_instance_id()) if map_data != null else "-", int(bool(frame.hex))]
	if key != _map_key:
		_start_image(bounds, bool(frame.hex), map_data)
		_map_key = key
	var own := PackedVector2Array()
	if _controller.has_method("_get_displayable_fireteam_ids") and _controller.has_method("_get_fireteam_units"):
		for fireteam_id in PackedStringArray(_controller.call("_get_displayable_fireteam_ids")):
			for unit in Array(_controller.call("_get_fireteam_units", String(fireteam_id), true)):
				if unit is Node2D and is_instance_valid(unit):
					own.append(Vector2(_view.call("world_to_minimap_plane", (unit as Node2D).global_position)))
	var objectives := PackedVector2Array()
	for marker in Array(_view.call("get_minimap_markers")):
		objectives.append(Vector2(Dictionary(marker).get("plane", Vector2.ZERO)))
	var footprint := PackedVector2Array(_view.call("get_camera_minimap_footprint"))
	var signature := "%s|%s|%s|%s|%s" % [_rounded(own), _rounded(objectives), _rounded(footprint), str(size), str(_image_ready)]
	_own_points = own
	_objective_points = objectives
	_footprint = footprint
	if signature != _signature:
		_signature = signature
		queue_redraw()


func visible_state(has_map: bool) -> void:
	if has_map:
		modulate.a = 1.0
	else:
		modulate.a = 0.0
	mouse_filter = Control.MOUSE_FILTER_STOP if has_map else Control.MOUSE_FILTER_IGNORE


static func _rounded(points: PackedVector2Array) -> String:
	var parts := PackedStringArray()
	for point in points:
		parts.append("%d,%d" % [roundi(point.x * 2.0), roundi(point.y * 2.0)])
	return ";".join(parts)


func _start_image(bounds: Rect2, hex: bool, map_data) -> void:
	_bounds = bounds
	_hex = hex
	var scale: float = minf(1.0, float(IMAGE_MAX_SIDE) / maxf(bounds.size.x, bounds.size.y))
	var width: int = maxi(2, ceili(bounds.size.x * scale) + 1)
	var height: int = maxi(2, ceili(bounds.size.y * scale) + 1)
	_image = Image.create(width, height, false, Image.FORMAT_RGBA8)
	_image.fill(Color(0, 0, 0, 0))
	_texture = null
	_cell_pixels = Vector2(scale, scale)
	_cell_block = Vector2i(maxi(1, ceili(scale)), maxi(1, ceili(scale)))
	_tiles = Array(map_data.call("get_tiles")) if map_data != null and map_data.has_method("get_tiles") else []
	_tile_cursor = 0
	_image_ready = _tiles.is_empty()


## Stufenweise: je Bild höchstens TILE_BUDGET_USEC Felder ins Kartenbild schreiben.
func _build_image_step() -> void:
	if _image == null or _view == null or not is_instance_valid(_view):
		return
	var until := Time.get_ticks_usec() + TILE_BUDGET_USEC
	var scale := Vector2(_image.get_width() - 1, _image.get_height() - 1) / _bounds.size
	while _tile_cursor < _tiles.size():
		var tile = _tiles[_tile_cursor]
		_tile_cursor += 1
		if tile != null:
			# Gleiche Ebene wie grid_to_minimap_plane der Ansicht, ohne dynamischen Aufruf je Feld.
			var grid := Vector2(Vector2i(tile.grid_position))
			var plane: Vector2 = HEX_GRID_SCRIPT.axial_to_plane(grid) if _hex else grid
			# Ein Feld deckt bei kleiner Karte mehr als ein Pixel: Block statt Einzelpixel, sonst bleiben Lücken.
			var pixel := Vector2i(((plane - _bounds.position) * scale - _cell_pixels * 0.5).round())
			_image.fill_rect(Rect2i(pixel, _cell_block).intersection(Rect2i(Vector2i.ZERO, _image.get_size())),
				tile_color(int(tile.height_level), bool(tile.walkable)))
		if (_tile_cursor & 63) == 0 and Time.get_ticks_usec() >= until:
			break
	if _tile_cursor >= _tiles.size():
		_image_ready = true
		_tiles = []
		_texture = ImageTexture.create_from_image(_image)
		_signature = ""
		queue_redraw()


static func tile_color(height_level: int, walkable: bool) -> Color:
	var t: float = clampf(float(height_level) / 16.0, 0.0, 1.0)
	var low := Color(0.42, 0.22, 0.15)
	var high := Color(0.86, 0.62, 0.44)
	var color := low.lerp(high, t)
	if not walkable:
		color = color.darkened(0.35)
	return color


## Rechteck, in dem die Karte (Seitenverhältnis erhalten) gezeichnet wird.
func map_draw_rect() -> Rect2:
	var inner := Rect2(Vector2(PADDING, PADDING), size - Vector2(PADDING, PADDING) * 2.0)
	if not _bounds.has_area() or inner.size.x <= 0.0 or inner.size.y <= 0.0:
		return inner
	var ratio: float = _bounds.size.x / _bounds.size.y
	var draw_size := inner.size
	if inner.size.x / inner.size.y > ratio:
		draw_size.x = inner.size.y * ratio
	else:
		draw_size.y = inner.size.x / ratio
	return Rect2(inner.position + (inner.size - draw_size) * 0.5, draw_size)


func plane_to_local(plane: Vector2) -> Vector2:
	var rect := map_draw_rect()
	return rect.position + (plane - _bounds.position) / _bounds.size * rect.size


func local_to_plane(local: Vector2) -> Vector2:
	var rect := map_draw_rect()
	return _bounds.position + (local - rect.position) / rect.size * _bounds.size


func _draw() -> void:
	_draw_count += 1
	draw_rect(Rect2(Vector2.ZERO, size), FRAME_COLOR, true)
	if not _bounds.has_area():
		return
	var rect := map_draw_rect()
	if _texture != null:
		draw_texture_rect(_texture, rect, false)
	else:
		draw_rect(rect, Color(0.42, 0.25, 0.17, 0.6), true)
	draw_rect(rect, EDGE_COLOR, false, 1.0)
	if _footprint.size() == 4:
		var poly := PackedVector2Array()
		for corner in _footprint:
			poly.append(_clamp_local(plane_to_local(corner)))
		poly.append(poly[0])
		draw_polyline(poly, VIEW_COLOR, 1.5, true)
	for point in _objective_points:
		var p := _clamp_local(plane_to_local(point))
		draw_rect(Rect2(p - Vector2(4, 4), Vector2(8, 8)), Color(0, 0, 0, 0.8), true)
		draw_rect(Rect2(p - Vector2(3, 3), Vector2(6, 6)), OBJECTIVE_COLOR, true)
	for point in _own_points:
		var p := _clamp_local(plane_to_local(point))
		draw_circle(p, 3.2, Color(0, 0, 0, 0.85))
		draw_circle(p, 2.3, OWN_COLOR)


func _clamp_local(point: Vector2) -> Vector2:
	var rect := map_draw_rect()
	return point.clamp(rect.position, rect.end)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var button := event as InputEventMouseButton
		_dragging = button.pressed
		if button.pressed:
			jump_to_local(button.position)
		accept_event()
	elif event is InputEventMouseMotion and _dragging:
		jump_to_local((event as InputEventMouseMotion).position)
		accept_event()
	elif event is InputEventMouseButton:
		# Mausrad und rechte Taste über der Minimap gehen nicht an die Karte.
		accept_event()


## Fährt die Kamera zum Kartenpunkt unter dem Minimap-Punkt (nur Kamera, kein Befehl).
func jump_to_local(local: Vector2) -> bool:
	if _view == null or not is_instance_valid(_view) or not _bounds.has_area():
		return false
	var rect := map_draw_rect()
	if not rect.grow(PADDING).has_point(local):
		return false
	var plane := local_to_plane(local.clamp(rect.position, rect.end))
	var world: Vector2 = _view.call("minimap_plane_to_world", plane)
	_view.call("focus_world_position", world)
	_jump_count += 1
	_refresh_left = 0.0
	return true


func snapshot() -> Dictionary:
	return {"rect": get_global_rect(), "map_rect": map_draw_rect(), "bounds": _bounds, "image_ready": _image_ready,
		"image_size": _image.get_size() if _image != null else Vector2i.ZERO, "own": _own_points.size(),
		"objectives": _objective_points.size(), "footprint": _footprint, "draw_count": _draw_count, "jump_count": _jump_count,
		"visible": is_visible_in_tree() and modulate.a > 0.0}

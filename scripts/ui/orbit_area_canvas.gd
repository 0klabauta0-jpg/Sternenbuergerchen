extends Control
## UNWIRED read-only projection. Requests are intents, never movement authority.
const GRID = preload("res://scripts/core/strategic_hex_grid.gd")
const HEX = preload("res://scripts/terrain/hex_grid.gd")
const AREA = preload("res://scripts/core/space_area_grid.gd")
const LAYOUT = preload("res://scripts/mission/orbit_approach_layout.gd")
const DOCK = preload("res://scripts/mission/polisa_station_dock_layout.gd")
const SPRITES = preload("res://scripts/ui/orbit_ship_sprites.gd")
const LIVERY = preload("res://scripts/mission/ship_livery_catalog.gd")
const ASTEROIDS = preload("res://scripts/mission/asteroid_field_layout.gd")
## Weltraum P1: vorgerenderte, entsaettigte Brocken (ein Atlas, ROCK_VARIANTS Bilder nebeneinander) aus Assets/curated/felsen_20261129.
const ROCK_ATLAS_PATH := "res://art/orbit_asteroids/brocken_atlas.png"
const ROCK_VARIANTS := 5
## Groesster Brockenradius in Feldern; erweitert den sichtbaren Ausschnitt, damit angeschnittene Brocken am Rand mitgezeichnet werden.
const ROCK_MAX_RADIUS := 3
const SCATTER_FILL := Color(0.78, 0.55, 0.32, 0.10)
const SCATTER_LINE := Color(0.86, 0.62, 0.36, 0.55)
const COLLISION_COLOR := Color(0.95, 0.30, 0.25)
var _field: Dictionary = {}
var _rock_atlas: Texture2D
var _rock_atlas_tried := false
## Sichtliste der Brocken (Indizes in _field.rocks): nur bei Kamera-/Zoom-/Feldwechsel neu, nie je Bild.
var _visible_rocks: PackedInt32Array = PackedInt32Array()
var _visible_rocks_dirty := true
var _visible_rebuilds := 0
var _course_collision := false
var _course_hit_plane := Vector2.ZERO
## Rueckmeldung zum Rumpf (nur Anzeige aus dem gemeldeten Rumpfwert): Aufprall, Streufeld, zerstoert.
const NOTICE_MS := 2600
const IMPACT_NOTICE_FRACTION := 0.01
var _last_hull: Dictionary = {}
var _hull_notice: Dictionary = {}
var _sprites: Node
const TILT := 0.72
const MIN_ZOOM := 0.6
const MAX_ZOOM := 48.0
const MAP_CENTER := Vector2(256.0, 110.8512516844)
signal move_requested(craft_id: String, target_hex: Vector2i)
## Klick auf ein Schiff bzw. Rahmen um Schiffe (wie auf der Systemkarte). Nur Auswahl, kein Befehl.
signal craft_selected(craft_id: String)
signal crafts_box_selected(craft_ids: Array, additive: bool)
## Ab so vielen Pixeln Bewegung bei gedrueckter linker Maustaste gilt es als Rahmen, darunter als Klick (verwackelter Klick bleibt Klick).
const BOX_THRESHOLD := 10.0
## Kurzer Bedienhinweis, unten auf der Karte eingeblendet.
## Fusszeile als Tastenkappen (Taste, Wirkung); HINT_TEXT bleibt als Wortlaut fuer Pruefer.
const HINT_KEYS: Array = [["Rechtsklick", "Kurs setzen"], ["Linksklick", "Schiff wählen"], ["Ziehen", "Rahmen"], ["Mittlere Taste", "Karte verschieben"]]
const HINT_TEXT :="Rechtsklick: Kurs setzen  |  Linksklick: Schiff wählen  |  Ziehen: Rahmen  |  Mittlere Taste: Karte verschieben"
var _press_active := false
var _box_active := false
var _press_position := Vector2.ZERO
var _box_end := Vector2.ZERO
var _press_additive := false
var _snapshot: Dictionary = {}
var _actors: Dictionary = {}
var _selected := ""
var _layout: Dictionary = {}
var _body_visual: Dictionary = {}
var _body_mask: Dictionary = {}
var _zoom := 1.0
var _pan := Vector2.ZERO
var _dragging := false
var _static_layer: Control
var _dock_cache: Dictionary = {}
var _dock_projection: Dictionary = {}
var _dock_visible := false
## Zuletzt angeklickter Zielpunkt (nur Anzeige): die Kurslinie vom Schiff dorthin wird gezeichnet, bis das Schiff ankommt.
var _course_target := Vector2i.ZERO
var _course_active := false
const COURSE_ARRIVAL_DISTANCE := 1.5
## Hintergrundbild fuer alle Orbit-Karten. Die Datei ist so gedreht abgelegt, dass der Planet des Bildes
## an der oberen Kante liegt, wie der Planetenbogen der Karte (orbit_approach_layout: Planet oben, Eintrittsband unten).
const BACKGROUND_PATH := "res://art/orbit_backgrounds/orbit_map01.jpg"
const BACKGROUND_PLANET_EDGE := "top"
## Deckwert des Bildes (1 = unverdunkelt); der Rest wird von der dunklen Grundfarbe gedeckt.
const BACKGROUND_OPACITY := 0.55
const MAP_PLANE_SIZE := Vector2(512.0, 221.7025033689)
## Anzeigenamen der Schiffe (craft_id -> Name), von der Sternkarte gesetzt; ohne Eintrag steht die Kennung an der Marke.
var ship_names: Dictionary = {}
var _background_texture: Texture2D
var _background_tried := false

func get_background_texture() -> Texture2D:
	if _background_tried: return _background_texture
	_background_tried = true
	if ResourceLoader.exists(BACKGROUND_PATH):
		_background_texture = load(BACKGROUND_PATH) as Texture2D
	elif FileAccess.file_exists(BACKGROUND_PATH):
		var image := Image.load_from_file(ProjectSettings.globalize_path(BACKGROUND_PATH))
		if image != null and not image.is_empty(): _background_texture = ImageTexture.create_from_image(image)
	return _background_texture

## Bildfuellend ueber die Kartenflaeche, Seitenverhaeltnis gehalten (beschneiden, oben verankert, damit der Planet am Planetenrand bleibt).
func _draw_background() -> void:
	var texture := get_background_texture()
	if texture == null or texture.get_width() <= 0: return
	var top_left := plane_to_screen(Vector2.ZERO)
	var bottom_right := plane_to_screen(MAP_PLANE_SIZE)
	var target := Rect2(top_left, bottom_right - top_left)
	if target.size.x < 1.0 or target.size.y < 1.0: return
	var tex_size := Vector2(texture.get_width(), texture.get_height())
	var source_size := tex_size
	if target.size.x / target.size.y > tex_size.x / tex_size.y: source_size.y = tex_size.x * target.size.y / target.size.x
	else: source_size.x = tex_size.y * target.size.x / target.size.y
	var source := Rect2(Vector2((tex_size.x - source_size.x) * 0.5, 0.0), source_size)
	_static_layer.draw_texture_rect_region(texture, target, source, Color(1, 1, 1, BACKGROUND_OPACITY))

func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size = Vector2(350,250)
	set_process(false)
	_sprites = SPRITES.new()
	add_child(_sprites)
	_sprites.sprite_ready.connect(func(_model_id: String) -> void: queue_redraw())
	_static_layer = Control.new()
	_static_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_static_layer.show_behind_parent = true
	add_child(_static_layer)
	_static_layer.draw.connect(_draw_static)
	resized.connect(_camera_changed)
	_camera_changed()

## I6: Das Schiff dreht sich in Flugrichtung. Nur Anzeige: Zielwinkel aus Geschwindigkeit bzw. gemeldeter Bewegung, gedrehte Marke
## folgt mit begrenzter Drehrate (Bewegungen reduziert: sofort). Steht das Schiff, behaelt es seinen Winkel.
const TURN_RATE := 5.0
const MOVE_EPSILON := 0.02
var _display_heading: Dictionary = {}
var _target_heading: Dictionary = {}
var _last_plane: Dictionary = {}

## Gedrehter Winkel der Schiffsmarke (Bogenmass; Pruefer).
func get_display_heading(craft_id: String) -> float:
	return float(_display_heading.get(craft_id, 0.0))

func _track_headings() -> void:
	var turning := false
	for id: String in _actors:
		var flight: Dictionary = _actors[id].flight
		var plane: Vector2 = flight.position_plane
		if not _display_heading.has(id):
			_display_heading[id] = float(flight.get("heading_rad", 0.0))
			_target_heading[id] = _display_heading[id]
		var velocity: Variant = flight.get("velocity_plane", Vector2.ZERO)
		var direction := Vector2.ZERO
		if velocity is Vector2 and (velocity as Vector2).length() > MOVE_EPSILON: direction = velocity
		elif _last_plane.has(id) and plane.distance_to(_last_plane[id]) > MOVE_EPSILON: direction = plane - Vector2(_last_plane[id])
		if direction != Vector2.ZERO: _target_heading[id] = direction.angle()
		_last_plane[id] = plane
		if UiMotion.is_reduced(): _display_heading[id] = _target_heading[id]
		elif absf(wrapf(float(_target_heading[id]) - float(_display_heading[id]), -PI, PI)) > 0.005: turning = true
	for id: String in _display_heading.keys():
		if not _actors.has(id):
			_display_heading.erase(id)
			_target_heading.erase(id)
			_last_plane.erase(id)
	if turning: set_process(true)

func _process(delta: float) -> void:
	var turning := false
	for id: String in _display_heading.keys():
		var difference := wrapf(float(_target_heading.get(id, 0.0)) - float(_display_heading[id]), -PI, PI)
		if absf(difference) <= 0.005:
			_display_heading[id] = _target_heading.get(id, 0.0)
			continue
		_display_heading[id] = wrapf(float(_display_heading[id]) + clampf(difference, -TURN_RATE * delta, TURN_RATE * delta), -PI, PI)
		turning = true
	queue_redraw()
	if not turning: set_process(false)

func set_projection(snapshot: Dictionary, selected_craft_id: String = "", body_visual: Dictionary = {}) -> void:
	if snapshot == _snapshot and selected_craft_id == _selected and body_visual == _body_visual: return
	_snapshot = snapshot.duplicate(true)
	var static_changed: bool = body_visual != _body_visual
	_body_visual = body_visual.duplicate(true)
	_actors.clear()
	_selected = ""
	var area_id: String = str(snapshot.get("space_area_id", ""))
	if snapshot.get("ok") == true and area_id.begins_with("orbit_approach:"):
		var layout: Dictionary = _layout if _layout.get("body_map_id") == area_id else LAYOUT.build(area_id.trim_prefix("orbit_approach:").uri_decode())
		if layout.get("ok",false) and layout.body_map_id == area_id:
			if _layout.get("body_map_id") != area_id:
				_layout = layout
				_body_mask.clear()
				for offset: Vector2i in layout.body_cells: _body_mask[GRID.from_offset(offset)] = true
				_set_field(ASTEROIDS.build_cached_for_area(area_id))
				static_changed = true
			if snapshot.get("actors") is Array:
				for actor in _snapshot.actors:
					if not actor is Dictionary or not actor.get("flight") is Dictionary: continue
					var id: String = str(actor.get("craft_id", ""))
					var flight: Dictionary = actor.flight
					if id.is_empty() or _actors.has(id) or flight.get("craft_id") != id or flight.get("coordinate_frame") != "local" or flight.get("space_area_id") != area_id or flight.get("motion_mode") != "tactical": continue
					if not _finite_vector(flight.get("position_plane")) or not _finite_number(flight.get("heading_rad",0.0)): continue
					_actors[id] = actor
			if _actors.has(selected_craft_id): _selected = selected_craft_id
	if snapshot.get("ok") != true or _layout.get("body_map_id") != area_id:
		static_changed = static_changed or not _layout.is_empty()
		_layout = {}
		_body_mask.clear()
		_set_field({})
	_track_hull_notices()
	static_changed = _sync_dock_projection(_snapshot) or static_changed
	if static_changed and is_instance_valid(_static_layer): _static_layer.queue_redraw()
	_track_headings()
	queue_redraw()

## Vergleicht den gemeldeten Rumpf eigener Schiffe mit der letzten Projektion. Grosser Sprung = Aufprall, kleiner Verlust = Streufeld.
func _track_hull_notices() -> void:
	var now := Time.get_ticks_msec()
	for id: String in _actors:
		var systems: Variant = _actors[id].get("systems")
		if not systems is Dictionary or not _finite_number(systems.get("hull")) or not _finite_number(systems.get("hull_capacity")): continue
		var hull := float(systems.hull)
		var capacity := maxf(1.0, float(systems.hull_capacity))
		if hull <= 0.0: _hull_notice[id] = {"text":"Schiff zerstört", "until":-1}
		elif _last_hull.has(id) and hull < float(_last_hull[id]):
			var loss := float(_last_hull[id]) - hull
			if loss >= capacity * IMPACT_NOTICE_FRACTION: _hull_notice[id] = {"text":"Aufprall! Rumpf −%d" % ceili(loss), "until":now + NOTICE_MS}
			elif not _hull_notice.has(id) or int(_hull_notice[id].until) < now + NOTICE_MS / 2: _hull_notice[id] = {"text":"Streufeld: Rumpf sinkt – langsamer fliegen", "until":now + NOTICE_MS}
		_last_hull[id] = hull
	for id: String in _last_hull.keys():
		if not _actors.has(id): _last_hull.erase(id); _hull_notice.erase(id)

## Aktuelle Rumpfmeldung des Schiffs ("" = keine). Nur Anzeige.
func get_hull_notice(craft_id: String) -> String:
	var notice: Dictionary = _hull_notice.get(craft_id, {})
	if notice.is_empty() or (int(notice.until) >= 0 and int(notice.until) < Time.get_ticks_msec()): return ""
	return String(notice.text)

## Read-only target display. Never derives a target from body/area alone.
func _sync_dock_projection(snapshot: Dictionary) -> bool:
	var was_visible := _dock_visible
	var targets: Variant = snapshot.get("dock_targets")
	var expected := {"target_id":"polisa_station_dock","revision":DOCK.REVISION}
	_dock_visible = snapshot.get("ok") == true and _layout.get("body_map_id") == DOCK.AREA_ID and snapshot.get("space_area_id") == DOCK.AREA_ID and targets is Array and targets.size() == 1 and targets[0] is Dictionary and targets[0] == expected
	if not _dock_visible:
		_dock_projection = {}
		return was_visible
	var key := DOCK.AREA_ID + ":" + DOCK.REVISION
	if not _dock_cache.has(key):
		var descriptor: Dictionary = DOCK.build()
		if not descriptor.get("ok",false):
			_dock_cache[key] = {"ok":false}
		else:
			_dock_cache[key] = _build_dock_draw_projection(descriptor)
	if not _dock_cache[key].get("ok",false):
		_dock_visible = false
		_dock_projection = {}
		return was_visible
	_dock_projection = _dock_cache[key]
	return not was_visible

func _build_dock_draw_projection(descriptor: Dictionary) -> Dictionary:
	var block: Rect2i = descriptor.station_block
	var hull_points := PackedVector2Array()
	# Offset-row parity shifts alternate rows. Use the actual perimeter,
	# not just four corner cells, so the hull encloses both row parities.
	var perimeter: Array[Vector2i] = []
	for x in range(block.position.x,block.end.x):
		perimeter.append(Vector2i(x,block.position.y))
		perimeter.append(Vector2i(x,block.end.y-1))
	for y in range(block.position.y+1,block.end.y-1):
		perimeter.append(Vector2i(block.position.x,y))
		perimeter.append(Vector2i(block.end.x-1,y))
	for offset: Vector2i in perimeter:
		# Descriptor cells are offsets. Flight/Hex geometry is axial.
		var axial := GRID.from_offset(offset)
		hull_points.append_array(HEX.corners(HEX.axial_to_plane(Vector2(axial))))
	var station_polygon := Geometry2D.convex_hull(hull_points)
	if station_polygon.size() > 1 and station_polygon[0] == station_polygon[-1]: station_polygon.resize(station_polygon.size()-1)
	var gate_axial := GRID.from_offset(descriptor.dock_gate)
	return {"ok":true,"descriptor":descriptor,"station_polygon_plane":station_polygon,
		"anchor_plane":HEX.axial_to_plane(Vector2(GRID.from_offset(descriptor.station_anchor))),
		"gate_axial":gate_axial,"gate_polygon_plane":HEX.corners(HEX.axial_to_plane(Vector2(gate_axial)))}

func get_projection() -> Dictionary:
	return _snapshot.duplicate(true)

func get_selected_craft_id() -> String:
	return _selected

func _scale() -> float:
	return maxf(0.001, minf(maxf(1.0,size.x-32.0)/512.0, maxf(1.0,size.y-48.0)/(256.0*HEX.SQRT_THREE*0.5*TILT)) * _zoom)

func plane_to_screen(point: Vector2) -> Vector2:
	return (point - MAP_CENTER) * Vector2(1,TILT) * _scale() + size * 0.5 + _pan

func screen_to_plane(point: Vector2) -> Vector2:
	return (point - size * 0.5 - _pan) / (_scale() * Vector2(1,TILT)) + MAP_CENTER

func hex_to_screen(cell: Vector2i) -> Vector2:
	return plane_to_screen(HEX.axial_to_plane(Vector2(cell)))

func screen_to_hex(point: Vector2) -> Vector2i:
	return HEX.round_axial(HEX.plane_to_axial(screen_to_plane(point)))

func zoom_at(cursor: Vector2, requested_zoom: float) -> void:
	if not _finite_vector(cursor) or not _finite_number(requested_zoom) or requested_zoom <= 0: return
	var fixed := screen_to_plane(cursor)
	_zoom = clampf(requested_zoom,MIN_ZOOM,MAX_ZOOM)
	_pan += cursor - plane_to_screen(fixed)
	_camera_changed()

func pan_by(movement: Vector2) -> void:
	if not _finite_vector(movement): return
	_pan += movement
	_camera_changed()

func reset_camera() -> void:
	_zoom = 1.0
	_pan = Vector2.ZERO
	_camera_changed()

func recenter_selected() -> bool:
	if not _actors.has(_selected): return false
	_pan = Vector2.ZERO
	_pan = size * 0.5 - plane_to_screen(_actors[_selected].flight.position_plane)
	_camera_changed()
	return true

func request_move_at(point: Vector2) -> bool:
	if _selected.is_empty() or not _actors.has(_selected) or _layout.is_empty() or not _finite_vector(point): return false
	var target := screen_to_hex(point)
	if _dock_visible and Rect2i(_dock_projection.descriptor.station_block).has_point(GRID.to_offset(target)): return false
	if not AREA.contains(target,{"coordinate_frame":"local","space_area_id":_snapshot.space_area_id}) or _body_mask.has(target): return false
	if _field.get("blocked", {}).has(target): return false
	_course_target = target
	_course_active = true
	# Kursvorschau: einmal beim Setzen pruefen, ob die gerade Linie (mit einem Feld Seitenrand fuer den Rumpf) einen Brocken schneidet.
	var hit: Dictionary = ASTEROIDS.first_rock_on_line(_field, _actors[_selected].flight.position_plane, HEX.axial_to_plane(Vector2(target)), 1)
	_course_collision = bool(hit.get("hit", false))
	_course_hit_plane = HEX.axial_to_plane(Vector2(hit.cell)) if _course_collision else Vector2.ZERO
	move_requested.emit(_selected,target)
	queue_redraw()
	return true

## Kurslinie vom gewaehlten Schiff zum letzten Klickpunkt (Bildschirmkoordinaten); leer, wenn kein Kurs offen ist.
func get_course_line() -> PackedVector2Array:
	if not _course_active or not _actors.has(_selected): return PackedVector2Array()
	var from: Vector2 = _actors[_selected].flight.position_plane
	var to := HEX.axial_to_plane(Vector2(_course_target))
	if from.distance_to(to) <= COURSE_ARRIVAL_DISTANCE: return PackedVector2Array()
	return PackedVector2Array([plane_to_screen(from), plane_to_screen(to)])

## Viewport-only offset ranges; adaptive stride caps work even when zoomed out.
func get_visible_grid_projection() -> Dictionary:
	var first := Vector2i(512,256)
	var last := Vector2i.ZERO
	for point in [Vector2.ZERO,Vector2(size.x,0),size,Vector2(0,size.y)]:
		var offset := GRID.to_offset(screen_to_hex(point))
		first = first.min(offset)
		last = last.max(offset)
	first = (first-Vector2i(2,2)).clamp(Vector2i.ZERO,Vector2i(512,256))
	last = (last+Vector2i(3,3)).clamp(Vector2i.ZERO,Vector2i(512,256))
	var stride := 1
	while _scale()*stride < 9.0 or ceili(float(maxi(0,last.x-first.x))/stride)*ceili(float(maxi(0,last.y-first.y))/stride) > 5000: stride *= 2
	return {"offset_bounds":Rect2i(first,(last-first).max(Vector2i.ZERO)),"stride":stride}

func _polygon(cell: Vector2i) -> PackedVector2Array:
	var points := PackedVector2Array()
	for corner in HEX.corners(HEX.axial_to_plane(Vector2(cell))): points.append(plane_to_screen(corner))
	return points

func _outline(points: PackedVector2Array, color: Color, target: Control = self) -> void:
	var closed := points.duplicate()
	closed.append(points[0])
	target.draw_polyline(closed,color,1.0,true)

func _camera_changed() -> void:
	_visible_rocks_dirty = true
	if is_instance_valid(_static_layer): _static_layer.queue_redraw()
	queue_redraw()

func _draw_static() -> void:
	_static_layer.draw_rect(Rect2(Vector2.ZERO,size),UiTokens.MAP_SPACE_BG)
	if _layout.is_empty(): return
	_draw_background()
	var body_color := UiTokens.MAP_PLANET_ROCK
	if _body_visual.get("color") is Color: body_color = _body_visual.color
	var upper_center := hex_to_screen(GRID.from_offset(Vector2i(256, 0)))
	var planet_radius := 90.0 * _scale()
	var has_background := get_background_texture() != null
	if not has_background: _static_layer.draw_circle(upper_center - Vector2(0, planet_radius + 3.0), planet_radius, Color(body_color, 0.45))
	_static_layer.draw_string(ThemeDB.fallback_font, upper_center + Vector2(-30, -8), "Planet", HORIZONTAL_ALIGNMENT_LEFT, -1, UiTokens.FONT_14, UiTokens.TEXT_MUTED)
	var lower_left := hex_to_screen(GRID.from_offset(Vector2i(0, 255)))
	var lower_right := hex_to_screen(GRID.from_offset(Vector2i(511, 255)))
	_static_layer.draw_line(lower_left, lower_right, UiTokens.MAP_ORBIT_LINE, 2.0, true)
	_static_layer.draw_string(ThemeDB.fallback_font, (lower_left + lower_right) * 0.5 + Vector2(-60, 17), "Weltraum / System", HORIZONTAL_ALIGNMENT_LEFT, -1, UiTokens.FONT_14, UiTokens.TEAL)
	var grid := get_visible_grid_projection()
	var bounds: Rect2i = grid.offset_bounds
	for y in range(bounds.position.y,bounds.end.y,grid.stride):
		for x in range(bounds.position.x,bounds.end.x,grid.stride):
			var cell := GRID.from_offset(Vector2i(x,y))
			if grid.stride == 1: _outline(_polygon(cell),Color(0.25,0.48,0.58,0.22),_static_layer)
			else: _static_layer.draw_circle(hex_to_screen(cell),0.7,Color(0.25,0.48,0.58,0.3))
	for cell: Vector2i in _body_mask:
		var point := hex_to_screen(cell)
		if Rect2(Vector2(-8,-8),size+Vector2(16,16)).has_point(point): _static_layer.draw_colored_polygon(_polygon(cell),Color(body_color, 0.3) if has_background else body_color)
	# Anflugzone am Planetenrand: ueber die ganze Kartenbreite, ZONE_DEPTH Felder tief (nur sichtbare Zellen werden gezeichnet).
	var screen_box := Rect2(Vector2(-12,-12),size+Vector2(24,24))
	var zone_fill := Color(0.57,0.89,0.93,0.08)
	for offset: Vector2i in _layout.gate_cells:
		var cell := GRID.from_offset(offset)
		var center := hex_to_screen(cell)
		if not screen_box.has_point(center): continue
		if _scale() >= 5:
			var corners := _polygon(cell)
			_static_layer.draw_colored_polygon(corners,zone_fill)
			_outline(corners,Color(0.57,0.89,0.93,0.35),_static_layer)
		else: _static_layer.draw_circle(center,0.8,Color(0.57,0.89,0.93,0.55))
	# O9 Korrektur 3: Beschriftung unter die Punktlinie der Zone versetzt (nicht auf ihr), mit dunkler Kontur.
	var zone_label := hex_to_screen(GRID.from_offset(Vector2i(24, LAYOUT.ZONE_DEPTH + 2))) + Vector2(0.0, 18.0)
	_static_layer.draw_string_outline(ThemeDB.fallback_font, zone_label, "Anflugzone", HORIZONTAL_ALIGNMENT_LEFT, -1, UiTokens.FONT_14, 4, UiTokens.INK)
	_static_layer.draw_string(ThemeDB.fallback_font, zone_label, "Anflugzone", HORIZONTAL_ALIGNMENT_LEFT, -1, UiTokens.FONT_14, UiTokens.TEAL)

	_draw_asteroid_field()
	_draw_station_target()

## Weltraum P1 -------------------------------------------------------------------------------------------------------------
func _set_field(field: Dictionary) -> void:
	var next: Dictionary = field if field.get("ok", false) and not field.get("empty", true) else {}
	if next == _field: return
	_field = next
	_visible_rocks_dirty = true
	_course_collision = false

## Ueberschrift der Orbitkarte: Anzeigename des Ortes (vom Aufrufer), sonst der Name des Feldes, nie die rohe Kennung, wenn ein Name bekannt ist.
func get_orbit_caption() -> String:
	var name := str(_body_visual.get("name", ""))
	if name.is_empty(): name = str(_field.get("name", ""))
	if name.is_empty(): name = str(_layout.get("body_id", ""))
	return name + " Orbit"

## Kurslinie schneidet einen Brocken (Anzeige "Kollision!"). Nur Anzeige, keine Flugregel.
func get_course_collision() -> bool:
	return _course_active and _course_collision

## Pruefer/Messung: Brocken gesamt, in der aktuellen Sichtliste, und wie oft die Sichtliste neu gebaut wurde.
func get_asteroid_draw_stats() -> Dictionary:
	_refresh_visible_rocks()
	return {"total":Array(_field.get("rocks", [])).size(), "visible":_visible_rocks.size(), "rebuilds":_visible_rebuilds}

func get_rock_atlas() -> Texture2D:
	if _rock_atlas_tried: return _rock_atlas
	_rock_atlas_tried = true
	if ResourceLoader.exists(ROCK_ATLAS_PATH): _rock_atlas = load(ROCK_ATLAS_PATH) as Texture2D
	return _rock_atlas

func _refresh_visible_rocks() -> void:
	if not _visible_rocks_dirty: return
	_visible_rocks_dirty = false
	_visible_rebuilds += 1
	_visible_rocks = PackedInt32Array()
	if _field.is_empty(): return
	var grid := get_visible_grid_projection()
	var bounds: Rect2i = Rect2i(grid.offset_bounds).grow(ROCK_MAX_RADIUS + 1)
	var rows: PackedInt32Array = _field.row_starts
	var first := clampi(bounds.position.y, 0, rows.size() - 1)
	var last := clampi(bounds.end.y, 0, rows.size() - 1)
	var rocks: Array = _field.rocks
	for index in range(rows[first], rows[last]):
		var offset: Vector2i = rocks[index].offset
		if offset.x >= bounds.position.x and offset.x < bounds.end.x: _visible_rocks.append(index)

func _draw_asteroid_field() -> void:
	if _field.is_empty(): return
	_refresh_visible_rocks()
	var zoom_scale := _scale()
	# Streufeld: getoente Zone mit Rand und Geroellpunkten, deutlich anders als die Brocken.
	for zone: Dictionary in _field.get("scatter_zones", []):
		var outline := PackedVector2Array()
		for i in 48:
			outline.append(plane_to_screen(Vector2(zone.plane) + Vector2.from_angle(TAU * i / 48.0) * float(zone.radius)))
		_static_layer.draw_colored_polygon(outline, SCATTER_FILL)
		var closed := outline.duplicate(); closed.append(outline[0])
		_static_layer.draw_polyline(closed, SCATTER_LINE, 1.5, true)
		if zoom_scale * float(zone.radius) > 40.0:
			var label_at := plane_to_screen(Vector2(zone.plane) + Vector2(-float(zone.radius) * 0.35, float(zone.radius) * 0.15))
			_static_layer.draw_string_outline(ThemeDB.fallback_font, label_at, "Streufeld", HORIZONTAL_ALIGNMENT_LEFT, -1, UiTokens.FONT_14, 4, UiTokens.INK)
			_static_layer.draw_string(ThemeDB.fallback_font, label_at, "Streufeld", HORIZONTAL_ALIGNMENT_LEFT, -1, UiTokens.FONT_14, Color(SCATTER_LINE, 1.0))
	var view := Rect2(Vector2(-16, -16), size + Vector2(32, 32))
	var dot := maxf(1.0, zoom_scale * 0.18)
	for debris: Dictionary in _field.get("debris", []):
		var p := plane_to_screen(debris.plane)
		if view.has_point(p): _static_layer.draw_circle(p, maxf(1.0, dot * float(debris.size) * 4.0), Color(0.80, 0.68, 0.52, 0.75))
	# Brocken: ein Atlas, ungedrehte Rechtecke (Abwechslung ueber 5 Varianten und Groesse) -> eine Textur, gut zu buendeln.
	var atlas := get_rock_atlas()
	var cell_w := float(atlas.get_width()) / ROCK_VARIANTS if atlas != null else 0.0
	var rocks: Array = _field.rocks
	var show_cells := zoom_scale >= 18.0
	for index in _visible_rocks:
		var rock: Dictionary = rocks[index]
		var center := plane_to_screen(rock.plane)
		var diameter := (2.0 * float(rock.radius) + 1.15) * zoom_scale * float(rock.scale)
		if diameter < 2.5:
			_static_layer.draw_rect(Rect2(center - Vector2.ONE, Vector2(2, 2)), Color(0.62, 0.60, 0.56))
			continue
		var draw_size := Vector2(diameter, diameter * maxf(TILT, 0.85))
		if atlas != null:
			var source := Rect2(cell_w * int(rock.variant), 0.0, cell_w, float(atlas.get_height()))
			_static_layer.draw_texture_rect_region(atlas, Rect2(center - draw_size * 0.5, draw_size), source)
		else:
			_static_layer.draw_circle(center, diameter * 0.5, Color(0.50, 0.49, 0.46))
		if show_cells:
			for cell: Vector2i in ASTEROIDS._disc(rock.cell, int(rock.radius)):
				_outline(_polygon(cell), Color(COLLISION_COLOR, 0.35), _static_layer)

func _screen_polygon(plane_points: PackedVector2Array) -> PackedVector2Array:
	var result := PackedVector2Array()
	for point: Vector2 in plane_points: result.append(plane_to_screen(point))
	return result

func _draw_station_target() -> void:
	if not _dock_visible: return
	var station := _screen_polygon(_dock_projection.station_polygon_plane)
	_static_layer.draw_colored_polygon(station,Color(0.12,0.25,0.30,0.92))
	_outline(station,UiTokens.TEAL,_static_layer)
	var anchor := plane_to_screen(_dock_projection.anchor_plane)
	_static_layer.draw_string(ThemeDB.fallback_font,anchor+Vector2(-18,4),"Polisa",HORIZONTAL_ALIGNMENT_LEFT,-1,UiTokens.FONT_14,UiTokens.TEXT_MUTED)
	var gate := _screen_polygon(_dock_projection.gate_polygon_plane)
	_static_layer.draw_colored_polygon(gate,Color(UiTokens.AMBER,0.2))
	_outline(gate,UiTokens.AMBER,_static_layer)
	var gate_center := hex_to_screen(_dock_projection.gate_axial)
	_static_layer.draw_circle(gate_center,maxf(2.0,_scale()*0.15),UiTokens.AMBER)
	_static_layer.draw_string(ThemeDB.fallback_font,gate_center+Vector2(8,4),"Andocktor",HORIZONTAL_ALIGNMENT_LEFT,-1,UiTokens.FONT_14,UiTokens.AMBER)

func _draw() -> void:
	if _layout.is_empty(): return
	for id: String in _actors:
		var actor: Dictionary = _actors[id]
		var selected := id == _selected
		var faction := str(Dictionary(actor.get("metadata",{})).get("faction_id",""))
		# Weltraum P2: Piratenkontakte tragen die gemeinsame Piratenfarbe (gleich wie Sternkarte und Begegnungsfenster).
		var color := UiTokens.AMBER if selected else (LIVERY.marker_color(faction, UiTokens.RED) if actor.get("radar_contact", false) else UiTokens.TEAL)
		for cell in actor.get("footprint_cells",[]):
			if cell is Vector2i:
				draw_colored_polygon(_polygon(cell),Color(color,0.2))
				_outline(_polygon(cell),Color(color,0.6))
		var point := plane_to_screen(actor.flight.position_plane)
		var heading: float = get_display_heading(id)
		var forward := (Vector2.from_angle(heading)*Vector2(1,TILT)).normalized()
		var side := forward.orthogonal()
		var radius := clampf(_scale()*1.5,10.0,18.0)
		var drawn_sprite := false
		var model_id := str(actor.get("model_id",""))
		if _sprites != null and SPRITES.fields_for(model_id) > 0:
			var sprite: Texture2D = _sprites.get_sprite(model_id, LIVERY.livery_for(faction, model_id) if actor.get("radar_contact", false) else "")
			var length_px := _scale() * SPRITES.length_units(model_id) / SPRITES.HEX_LENGTH_UNITS
			if sprite != null and length_px >= 12.0:
				# Textur: Nase nach oben, ORTHO_SIZE Modelleinheiten auf TEXTURE_SIZE Pixel.
				var factor := length_px / SPRITES.length_units(model_id) * SPRITES.ORTHO_SIZE / SPRITES.TEXTURE_SIZE
				draw_set_transform(point,forward.angle()+PI*0.5,Vector2(factor,factor))
				draw_texture(sprite,-Vector2(sprite.get_width(),sprite.get_height())*0.5)
				draw_set_transform(Vector2.ZERO,0.0,Vector2.ONE)
				draw_arc(point,maxf(length_px*0.6,8.0),0.0,TAU,24,Color(color,0.8 if selected else 0.35),2.0 if selected else 1.0,true)
				drawn_sprite = true
		if not drawn_sprite: draw_colored_polygon(PackedVector2Array([point+forward*radius,point-forward*radius*0.65+side*radius*0.65,point-forward*radius*0.3,point-forward*radius*0.65-side*radius*0.65]),color)
		# Name auf eigener Flaeche neben der Marke (O9 Korrektur 1: groesser, lesbar).
		var ship_label := String(ship_names.get(id,id))
		var label_size := ThemeDB.fallback_font.get_string_size(ship_label,HORIZONTAL_ALIGNMENT_LEFT,-1,UiTokens.FONT_16)
		# O9 Korrektur 3: Schiffsschild als Kapsel mit Teal-Rand (eigenes Schiff), kein eckiger Amber-Rahmen.
		var plate := Rect2(point+Vector2(radius+6.0,-radius-14.0),Vector2(label_size.x+24.0,26.0))
		draw_style_box(TacticalUITheme.new_box(Color(UiTokens.SURFACE_1,0.92),UiTokens.TEAL,1,Vector4.ZERO,13),plate)
		draw_string(ThemeDB.fallback_font,plate.position+Vector2(12.0,19.0),ship_label,HORIZONTAL_ALIGNMENT_LEFT,-1,UiTokens.FONT_16,UiTokens.TEXT)
		var notice := get_hull_notice(id)
		if not notice.is_empty():
			var notice_at := plate.position + Vector2(0.0, 46.0)
			draw_string_outline(ThemeDB.fallback_font,notice_at,notice,HORIZONTAL_ALIGNMENT_LEFT,-1,UiTokens.FONT_16,5,UiTokens.INK)
			draw_string(ThemeDB.fallback_font,notice_at,notice,HORIZONTAL_ALIGNMENT_LEFT,-1,UiTokens.FONT_16,COLLISION_COLOR)
	var course := get_course_line()
	if course.size() == 2:
		var course_color := COLLISION_COLOR if _course_collision else UiTokens.AMBER
		draw_dashed_line(course[0],course[1],course_color,3.0 if _course_collision else 2.0,8.0,true)
		draw_arc(course[1],9.0,0.0,TAU,24,course_color,2.0,true)
		if _course_collision:
			var hit_point := plane_to_screen(_course_hit_plane)
			draw_arc(hit_point,12.0,0.0,TAU,24,COLLISION_COLOR,2.5,true)
			var at := hit_point + Vector2(14.0, -12.0)
			draw_string_outline(ThemeDB.fallback_font,at,"Kollision!",HORIZONTAL_ALIGNMENT_LEFT,-1,UiTokens.FONT_16,5,UiTokens.INK)
			draw_string(ThemeDB.fallback_font,at,"Kollision!",HORIZONTAL_ALIGNMENT_LEFT,-1,UiTokens.FONT_16,COLLISION_COLOR)
	elif _course_active and not _actors.has(_selected):
		_course_active = false
	if _box_active:
		var frame := Rect2(_press_position,_box_end - _press_position).abs()
		draw_rect(frame,Color(UiTokens.TEAL,0.18),true)
		draw_rect(frame,UiTokens.TEAL,false,1.0)
	draw_string(ThemeDB.fallback_font,Vector2(16,22),get_orbit_caption(),HORIZONTAL_ALIGNMENT_LEFT,-1,UiTokens.FONT_16,UiTokens.TEXT_MUTED)
	if size.y > 60.0:
		# O9 Korrektur 3: Fusszeile mit Tastenkappen (Kappe: Rand LINE, Text TEXT; Erklaerung TEXT_MUTED, beides FONT_14).
		var x := 16.0
		var y := size.y - 34.0
		for pair: Array in HINT_KEYS:
			var key_text := String(pair[0])
			var key_width := ThemeDB.fallback_font.get_string_size(key_text,HORIZONTAL_ALIGNMENT_LEFT,-1,UiTokens.FONT_14).x + 16.0
			draw_style_box(TacticalUITheme.new_box(UiTokens.SURFACE_2,UiTokens.LINE,1,Vector4.ZERO,UiTokens.RADIUS_CHIP),Rect2(Vector2(x,y),Vector2(key_width,24.0)))
			draw_string(ThemeDB.fallback_font,Vector2(x+8.0,y+17.0),key_text,HORIZONTAL_ALIGNMENT_LEFT,-1,UiTokens.FONT_14,UiTokens.TEXT)
			x += key_width + 6.0
			var what := String(pair[1])
			draw_string(ThemeDB.fallback_font,Vector2(x,y+17.0),what,HORIZONTAL_ALIGNMENT_LEFT,-1,UiTokens.FONT_14,UiTokens.TEXT_MUTED)
			x += ThemeDB.fallback_font.get_string_size(what,HORIZONTAL_ALIGNMENT_LEFT,-1,UiTokens.FONT_14).x + 20.0

## Schiffe, deren Mittelpunkt im Bildschirmrechteck liegt (Rahmenauswahl). Nur Schiffe dieses Orbitbereichs.
func crafts_in_rect(box: Rect2) -> Array:
	var result: Array = []
	for id: String in _actors:
		if box.has_point(plane_to_screen(_actors[id].flight.position_plane)): result.append(id)
	result.sort()
	return result

## Schiff unter dem Mauszeiger (Bildschirmpunkt) oder "".
func craft_at(point: Vector2) -> String:
	var reach := clampf(_scale() * 1.5, 8.0, 18.0)
	var best := ""
	var best_distance := reach
	for id: String in _actors:
		var distance := point.distance_to(plane_to_screen(_actors[id].flight.position_plane))
		if distance <= best_distance:
			best_distance = distance
			best = id
	return best

func is_box_selecting() -> bool:
	return _box_active

func cancel_modal_input() -> void:
	_press_active = false
	_box_active = false
	_dragging = false
	queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_MIDDLE:
			_dragging = event.pressed
			accept_event()
		elif event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			zoom_at(event.position,_zoom*(1.15 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0/1.15))
			accept_event()
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			# Rechtsklick = Kurs setzen fuer das gewaehlte Schiff (beim Druck; ein laufender Linksdruck bleibt unberuehrt).
			if event.pressed and not _press_active: request_move_at(event.position)
			accept_event()
		elif event.button_index == MOUSE_BUTTON_LEFT:
			# Druck merkt sich nur den Punkt. Erst beim Loslassen entscheidet sich: kleine Bewegung = Klick (Schiff waehlen; ins Leere: nichts),
			# ab BOX_THRESHOLD Pixeln Bewegung = Rahmenauswahl. So verschluckt der Rahmen den einfachen Klick nicht.
			if event.pressed:
				_press_active = true
				_box_active = false
				_press_position = event.position
				_box_end = event.position
				_press_additive = event.ctrl_pressed
				accept_event()
			elif _press_active:
				_press_active = false
				var was_box := _box_active
				_box_active = false
				queue_redraw()
				if was_box:
					crafts_box_selected.emit(crafts_in_rect(Rect2(_press_position,event.position - _press_position).abs()),_press_additive)
				else:
					var hit := craft_at(event.position)
					if not hit.is_empty():
						if _press_additive: crafts_box_selected.emit([hit],true)
						else: craft_selected.emit(hit)
					# Klick ins Leere: nichts (Kurs nur per Rechtsklick, Auswahl bleibt).
				accept_event()
	elif event is InputEventMouseMotion:
		if _press_active:
			if not event.button_mask & MOUSE_BUTTON_MASK_LEFT:
				_press_active = false
				_box_active = false
				queue_redraw()
			else:
				_box_end = event.position
				if not _box_active and _press_position.distance_to(_box_end) >= BOX_THRESHOLD: _box_active = true
				if _box_active: queue_redraw()
				accept_event()
		elif _dragging:
			if not event.button_mask & MOUSE_BUTTON_MASK_MIDDLE:
				_dragging = false
				return
			pan_by(event.relative)
			accept_event()

static func _finite_vector(value: Variant) -> bool:
	return value is Vector2 and is_finite(value.x) and is_finite(value.y)

static func _finite_number(value: Variant) -> bool:
	return typeof(value) in [TYPE_INT,TYPE_FLOAT] and is_finite(float(value))

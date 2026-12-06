extends Control
## Interactive projection of the strategic hex field and authoritative routes.
const DISPLAY = preload("res://scripts/mission/campaign_display_catalog.gd")
const GRID = preload("res://scripts/core/strategic_hex_grid.gd")
const LIVERY = preload("res://scripts/mission/ship_livery_catalog.gd")
const WORLD = preload("res://scripts/ui/star_map_world_view.gd")
const SYSTEM = preload("res://scripts/core/singleplayer_space_travel_state.gd")
signal body_selected(body_id: String)
## Bleibt als Signal erhalten (Altweg); Klicks auf der Karte senden seit Stufe 1 nur noch orbit_previewed. Erst "Start" der Sternkarte fliegt los.
signal orbit_requested(orbit_id: String, marker_id: String)
## Klick (links oder rechts) auf einen Orbitmarker: das Ziel wird nur vorgemerkt, der Kurs gezeigt.
signal orbit_previewed(orbit_id: String, marker_id: String)
## Rechtsklick ohne Ziehen auf freier Flaeche: ein vorgemerktes Ziel verwerfen.
signal preview_cleared
signal location_selected(location_id: String)
## Doppelklick auf einen Ortsmarker (der erste Klick hat den Ort schon gewaehlt): Ansicht auf den Ort, Kurs setzen. Startet keinen Flug.
signal location_activated(location_id: String)
signal craft_selected(craft_id: String)
signal crafts_box_selected(craft_ids: Array, additive: bool)
var _location_buttons: Dictionary={}
var _locations: Dictionary={}
var _travel: Dictionary = {}
var _selected_ship_id := ""
var _selection_active := false
var _selection_start := Vector2.ZERO
var _selection_end := Vector2.ZERO
var _selection_additive := false
var _body_labels: Dictionary = {}
var _bodies: Dictionary = {}
var _orbits: Dictionary = {}
var _catalog_version := 2

## Polygongetreffer Hitflaeche fuer das kleine angedockte Stationshex.
class StationHexButton extends Button:
	func _has_point(point: Vector2) -> bool:
		var radius := minf(size.x, size.y) * 0.5
		if radius <= 0.0: return false
		var canvas := get_parent()
		if canvas != null and canvas.has_method("craft_at") and not String(canvas.call("craft_at", position + point)).is_empty(): return false
		var polygon := PackedVector2Array()
		for index in 6:
			polygon.append(size * 0.5 + Vector2.from_angle(TAU * float(index) / 6.0 + PI / 6.0) * radius)
		return Geometry2D.is_point_in_polygon(point, polygon)

var _orbit_by_hex: Dictionary = {}
var _snapshot_applied := false
var _world
static var _grid_mesh: ArrayMesh
var _camera_zoom := 1.0
var _camera_pan := Vector2.ZERO
const ORBIT_GEOMETRY_CACHE_LIMIT := 64
var _orbit_geometry_cache: Array = []
var _orbit_geometry_transform: Array = []
var _orbit_geometry_build_count := 0
var _initial_camera_framed := false
var _warp_arrival := Vector2.ZERO
var _warp_afterglow: float = 0.0
var _drag_button: int = 0
var _drag_position := Vector2.ZERO
var _recenter: Button
var _drag_moved := 0.0
var _right_click_orbit: Dictionary = {}
var _preview_points := PackedVector2Array()
var _preview_target := Vector2.ZERO
var _preview_cells := 0
## Zoomstufe nach Doppelklick: Orte eines Koerpers sind dann lesbar benannt.
const FOCUS_ZOOM := 6.0
## Ab dieser Zoomstufe tragen die Orte ihren Namen.
const LABEL_ZOOM := 3.0
const MIN_ZOOM := 0.55
const MAX_ZOOM := 32.0
## O9 Korrektur 1: Marker groesser (Koerper-Marker mindestens 16 px Radius bei Standardzoom).
const MIN_LOCATION_DIAMETER_PX := 32.0
## Freie Kartenflaeche im Leinwandraum (Rahmen: Karte liegt randlos HINTER Leiste und Spalten). Leer = ganze Leinwand.
var _view_rect := Rect2()
## Steht die Kamera gerade auf der Gesamtansicht (bis der Spieler zoomt oder schiebt)?
var _overview_mode := false
## Zuletzt eingepasstes Rechteck (Gesamtansicht oder Kurs); bleibt eingepasst, wenn sich die freie Flaeche aendert.
var _fit_bounds := Rect2()
## Mindestabstand zweier Ortsmarker (Mittelpunkt zu Mittelpunkt); naeher beieinander liegende Marker ruecken auseinander.
const SITE_MIN_SEPARATION_PX := 22.0
const HOME_LABEL := "Heimatbasis"
const HOME_FONT_SIZE := UiTokens.FONT_14
var _home_marker_draws := 0
## Paket O9: Strichzeichen (Gueter, Auftrag, Orbit) statt Schriftzeichen; Farben ueber modulate.
const ICONS = preload("res://scripts/ui/shell/ui_shell_icons.gd")
## Kamera gleitet beim Zoom System -> Planet (Doppelklick) und bei "Gesamtansicht" (T_300, reduziert sofort).
var _camera_tween: Tween
## Kurslinie "zeichnet sich": Anteil 0..1 der sichtbaren Vorschau-Strecke (vom Schiff zum Ziel).
var _preview_reveal := 1.0
var _reveal_tween: Tween
## Reichweitenring in Kartenkoordinaten (Mitte, Radius); Radius 0 = kein Ring. Werte liefert die Sternkarte aus fuel_reachability.
var _reach_center := Vector2.ZERO
var _reach_radius := 0.0
## Aktive Kartenfilter (Kennungen); ein Ort passt, wenn er alle Kennungen in seinen "tags" traegt.
var _filters: Array = []
## Wanderndes Schiff: angezeigte Kartenposition je Schiff, folgt der gemeldeten Position weich (kein eigenes Simulieren).
var _ship_display: Dictionary = {}
const SHIP_FOLLOW_RATE := 10.0
const SHIP_SNAP_DISTANCE := 0.06
const PLATE_HEIGHT := 32.0
const GOODS_ICON_SIZE := 24.0
const UNKNOWN_ICON_SIZE := 20.0
const STATION_HEX_COLOR := Color("e79556")
const BLANKENSTEIN_DESERT_COLOR := "bd8c57"

func _ready() -> void:
	custom_minimum_size = Vector2(maxf(custom_minimum_size.x, 350), 250)
	set_meta("image_status", "native_hex_projection")
	mouse_filter = Control.MOUSE_FILTER_STOP
	_world = WORLD.new()
	_world.project = display_point
	add_child(_world)
	set_process(false)
	_recenter = Button.new()
	_recenter.name = "RecenterMap"
	_recenter.text = "Gesamtansicht"
	_recenter.custom_minimum_size = Vector2(124, UiTokens.H_COMPACT)
	_recenter.add_theme_font_size_override("font_size", UiTokens.FONT_14)
	UiShellStyle.style_button(_recenter)
	_recenter.pressed.connect(func() -> void: show_overview())
	_recenter.gui_input.connect(_child_gui_input.bind(_recenter))
	add_child(_recenter)
	resized.connect(_layout_buttons)
	var system: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SYSTEM.DEFINITION_PATH))
	_catalog_version = int(system.get("version",2))
	_set_bodies(system.bodies)
	_set_orbits(system.orbits)
	_build_grid_mesh()
	set_travel_snapshot(_travel)


func _style_hit_target(button: Button) -> void:
	button.flat = true
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for state in ["normal", "hover", "pressed", "disabled"]:
		button.add_theme_stylebox_override(state, StyleBoxEmpty.new())

func set_travel_snapshot(travel: Dictionary) -> void:
	if _world == null:
		_travel = travel.duplicate(true)
		return
	if _snapshot_applied and travel == _travel:
		return
	if String(_travel.get("phase", "")) == "quantum" and String(travel.get("phase", "")) == "orbit":
		_warp_arrival = GRID.pair(travel.get("position", []))
		_warp_afterglow = WARP_FLASH_SECONDS
		set_process(true)
	_travel = travel.duplicate(true)
	_snapshot_applied = true
	_sync_ship_display()
	var previous_version := _catalog_version
	_catalog_version = int(travel.get("system_version",travel.get("version",_catalog_version)))
	# A different catalog can have bodies beyond the previously framed bounds.
	if _catalog_version != previous_version: _initial_camera_framed = false
	var bodies: Dictionary = travel.get("bodies", _bodies)
	if bodies != _bodies and bodies.has("sun"):
		_set_bodies(bodies)
	var orbits: Dictionary = travel.get("orbits", _orbits)
	if travel.get("draft",false) == true:
		_set_orbits({})
	elif orbits != _orbits or previous_version != _catalog_version:
		_set_orbits(orbits)
	_world.update_ships(travel)
	if _bubbles_wanted(): set_process(true)
	_layout_buttons()
	_keep_flying_ship_in_view()


const ENLARGED_BODY_SCALES := {"planet":1.35, "glut_1a":1.8, "glut_1b":1.8, "moon":1.8, "blankenstein":1.35, "dyros":1.8, "vada":1.8, "tarin":1.8}
const ENLARGED_ORBIT_HEX_MIN_PX := 30.0
const V4_BODY_SCALES := {"planet":3.0, "blankenstein":3.0, "glut_2":2.1, "glut_1a":4.2, "glut_1b":4.2, "moon":4.2, "dyros":4.2, "vada":4.2, "tarin":4.2}


func _body_display_radius(body: Dictionary) -> float:
	var id := String(body.get("id", ""))
	var scales := V4_BODY_SCALES if _catalog_version == 4 else ENLARGED_BODY_SCALES
	var scale := float(scales.get(id, 1.0))
	return float(body.get("radius", 0.0)) * scale


func _set_bodies(bodies: Dictionary) -> void:
	_bodies = bodies.duplicate(true)
	_build_spread_systems()
	var displayed := bodies.duplicate(true)
	for id in displayed:
		displayed[id]["radius"] = _body_display_radius(displayed[id])
	if _catalog_version == 4 and displayed.has("blankenstein"):
		displayed.blankenstein["color"] = BLANKENSTEIN_DESERT_COLOR
	_world.update_bodies(displayed)


func _set_orbits(orbits: Dictionary) -> void:
	# Owners validate the catalog. This rejects mismatched display records too.
	_orbits = {}
	_orbit_by_hex.clear()
	var expected := GRID.orbits_for_version(_catalog_version)
	var marker_count := 1 if _catalog_version == 3 else 3
	var valid := not expected.is_empty() and orbits.size() == expected.size()
	var projected_cells := {}
	var seen_cells := {}
	if valid:
		for id: String in expected:
			var orbit: Variant = orbits.get(id)
			var body: Variant = _bodies.get(expected[id])
			if not orbit is Dictionary or not body is Dictionary or orbit.get("body_id") != body.get("id") or body.get("kind","") == "station":
				valid = false
				break
			var markers: Variant = orbit.get("markers")
			if not markers is Array or markers.size() != marker_count:
				valid = false
				break
			for index in marker_count:
				var marker: Variant = markers[index]
				if not marker is Dictionary or marker.get("id") != "orbit_%d" % (index+1) or not _display_cell_valid(marker.get("hex")):
					valid = false
					break
				var cell := GRID.cell_from_record(marker)
				if seen_cells.has(cell):
					valid = false
					break
				seen_cells[cell] = true
				if index == 0:
					projected_cells[cell] = {"orbit_id":id,"marker_id":marker.id}
			if not valid: break
	if valid:
		_orbits = orbits.duplicate(true)
		_orbit_by_hex = projected_cells
	_build_spread_systems()
	_sync_body_labels()

static func _display_cell_valid(pair: Variant) -> bool:
	if not pair is Array or pair.size() != 2: return false
	for value in pair:
		if typeof(value) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(float(value)) or float(value) != floor(float(value)): return false
	var row := float(pair[1])
	var column: float = float(pair[0]) + floor(row*0.5)
	return row >= 0 and row < GRID.SIZE.y and column >= 0 and column < GRID.SIZE.x

func _sync_body_labels() -> void:
	for id in _body_labels.keys():
		if not _orbits.has(id):
			remove_child(_body_labels[id])
			_body_labels[id].queue_free()
			_body_labels.erase(id)
	var names := {"moon_orbit":"Moon","planet_orbit":"Planet","glut_1a_orbit":"Glut1a","glut_1b_orbit":"Glut1b","polisa_orbit":"Glut2Polisa"}
	for id: String in _orbits:
		if _body_labels.has(id): continue
		var label := Label.new()
		label.name = String(names.get(id,id.validate_node_name())) + "Caption"
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		# O9 Korrektur 3: Koerpernamen OHNE Kapsel (klar anders als Ortsschilder): Grossbuchstaben, TEXT_MUTED, FONT_14, dunkle Kontur.
		label.add_theme_font_size_override("font_size",UiTokens.FONT_14)
		label.add_theme_color_override("font_color",UiTokens.TEXT_MUTED)
		label.add_theme_color_override("font_outline_color", UiTokens.INK)
		label.add_theme_constant_override("outline_size", 4)
		label.uppercase = true
		add_child(label)
		_body_labels[id] = label

func get_orbit_definitions() -> Dictionary:
	return _orbits.duplicate(true)


func _pixels_per_unit() -> float:
	var available := (_view().size - Vector2(30, 48)).max(Vector2.ONE)
	return minf(available.x / GRID.EXTENT.x, available.y / (GRID.EXTENT.y * WORLD.TILT)) * _camera_zoom


## Freie Kartenflaeche (Leinwandraum): Mitte und Groesse der Ansicht richten sich danach.
func _view() -> Rect2:
	return _view_rect if _view_rect.has_area() else Rect2(Vector2.ZERO, size)

## Freie Flaeche setzen (Sternkarte im Rahmen); der Kartenpunkt in der Mitte bleibt in der Mitte.
func set_view_rect(rect: Rect2) -> void:
	if rect.is_equal_approx(_view_rect): return
	var center := screen_to_map(_view().get_center())
	var first := not _view_rect.has_area()
	_view_rect = rect
	_camera_pan = (Vector2(0.5, 0.5) - display_point(center)) * _screen_scale()
	# Erste freie Flaeche: Startansicht neu waehlen (Gesamtansicht in der freien Flaeche).
	if first: _initial_camera_framed = false
	elif _overview_mode and _world != null and not _bodies.is_empty():
		# Gesamtansicht bleibt Gesamtansicht, wenn sich die freie Flaeche aendert (Leiste ein/aus, Fenstergroesse).
		show_overview(false)
		return
	elif _fit_bounds.has_area() and _world != null:
		# Eingepasster Kurs bleibt eingepasst (auch bei 1280).
		fit_map_rect(_fit_bounds, false)
		return
	_layout_buttons()

func get_view_rect() -> Rect2:
	return _view()

## Mitte der freien Kartenflaeche (Leinwandraum).
func view_center() -> Vector2:
	return _view().get_center()

## Kamera so fuehren, dass das Rechteck (Kartenkoordinaten 0..1) ganz in die freie Flaeche passt (mit Rand).
func fit_map_rect(bounds: Rect2, animated: bool = true) -> void:
	if not bounds.has_area() or _world == null: return
	var base := _pixels_per_unit() / _camera_zoom
	var room := _view().size * 0.86
	# I8: eingepasst wird das Rechteck der ANZEIGE (gespreizte Monde); die Spreizung haengt am Zoom, darum einige Durchgaenge.
	var shown := bounds
	var zoom := _camera_zoom
	for pass_index in 4:
		zoom = clampf(minf(room.x / maxf(shown.size.x * GRID.EXTENT.x * base, 1.0), room.y / maxf(shown.size.y * GRID.EXTENT.y * WORLD.TILT * base, 1.0)), MIN_ZOOM, MAX_ZOOM)
		shown = _shown_bounds(bounds, base * zoom)
	_glide_camera(zoom, data_point(shown.get_center(), base * zoom), animated)
	_fit_bounds = bounds

## Anzeige-Rechteck (0..1) zu einem Kartenrechteck bei gegebenem Massstab: Ecken abgebildet, dazu waechst der Rand um die
## Verschiebung der Koerper im Rechteck (Schilder an gespreizten Monden behalten ihren Platz).
func _shown_bounds(bounds: Rect2, ppu: float) -> Rect2:
	var corners := [bounds.position, Vector2(bounds.end.x, bounds.position.y), bounds.end, Vector2(bounds.position.x, bounds.end.y)]
	var result := Rect2(display_point(corners[0], ppu), Vector2.ZERO)
	for corner: Vector2 in corners: result = result.expand(display_point(corner, ppu))
	if _catalog_version == 4: return result
	var low := Vector2.ZERO
	var high := Vector2.ZERO
	for body: Dictionary in _bodies.values():
		var point := GRID.pair(body.position)
		if not bounds.has_point(point): continue
		var shift := display_point(point, ppu) - point
		low = low.min(shift)
		high = high.max(shift)
	return result.grow_individual(-low.x, -low.y, high.x, high.y)

## Rechteck (Kartenkoordinaten) um alle Koerper und Orte (Gesamtansicht im Rahmen), mit etwas Rand fuer die Schilder.
func overview_bounds() -> Rect2:
	var bounds := Rect2()
	var first := true
	for body: Dictionary in _bodies.values():
		var point := GRID.pair(body.position)
		if first: bounds = Rect2(point, Vector2.ZERO); first = false
		else: bounds = bounds.expand(point)
	for id in _location_buttons:
		# Orte auf Koerpern: Koerpermitte (rein rechnerisch; die Oberflaechen-Sechsecke haengen an der 3D-Kamera, die hier
		# noch auf der alten Ansicht stehen kann). Uebrige Orte: ihr Kartenpunkt.
		var body := _body_for_location(String(id))
		var point := GRID.pair(body.position) if not body.is_empty() else location_map_point(String(id))
		if point != Vector2.ZERO and not first: bounds = bounds.expand(point)
	return bounds.grow_individual(bounds.size.x * 0.06, bounds.size.y * 0.08, bounds.size.x * 0.22, bounds.size.y * 0.1)

## Gesamtansicht-Knopf: im Rahmen alle Koerper und Orte, sonst die alte Grundansicht (Zoom 1).
func show_overview(animated: bool = true) -> void:
	if _catalog_version == 4 and _bodies.has("sun"):
		_fit_v4_overview(animated)
	elif _view_rect.has_area():
		fit_map_rect(overview_bounds(), animated)
	else:
		_glide_camera(1.0, Vector2(0.5, 0.5), animated)
	_overview_mode = true


func _fit_v4_overview(animated: bool) -> void:
	var scale := GRID.EXTENT * Vector2(1.0, WORLD.TILT)
	var bounds := Rect2(display_point(GRID.pair(_bodies.sun.position)) * scale, Vector2.ZERO)
	for body: Dictionary in _bodies.values():
		bounds = bounds.expand(display_point(GRID.pair(body.position)) * scale)
	# Die Bahnen duerfen ueber den Ausschnitt hinausreichen. Unter den Koerpern
	# bleibt Platz fuer die Namen, rechts etwas Luft fuer Orts- und Schiffsschilder.
	var height := _view().size.y
	var before := Vector2(58.0, clampf(height * 0.12, 32.0, 40.0))
	var after := Vector2(82.0, clampf(height * 0.18, 46.0, 68.0))
	var room := (_view().size - before - after).max(Vector2.ONE)
	var base := _pixels_per_unit() / _camera_zoom
	var zoom := clampf(minf(room.x / bounds.size.x, room.y / bounds.size.y) / base, MIN_ZOOM, MAX_ZOOM)
	var center := bounds.get_center() + (after - before) / (2.0 * base * zoom)
	_glide_camera(zoom, data_point(center / scale), animated)

## Rechteck (Kartenkoordinaten) um Kurslinie und Reichweitenring.
func course_bounds() -> Rect2:
	var bounds := Rect2()
	var first := true
	for point in _preview_points:
		if first: bounds = Rect2(point, Vector2.ZERO); first = false
		else: bounds = bounds.expand(point)
	if _reach_radius > 0.0:
		var half := Vector2.ONE * _reach_radius / GRID.EXTENT
		var ring := Rect2(_reach_center - half, half * 2.0)
		bounds = ring if first else bounds.merge(ring)
	return bounds


func _screen_scale() -> Vector2:
	return GRID.EXTENT * Vector2(1, WORLD.TILT) * _pixels_per_unit()


## Kartenpunkt (0..1, Daten) -> Leinwand. Laeuft ueber die Anzeige-Spreizung (display_point); ALLE Zeichen- und Klickwege nutzen
## diese beiden Funktionen, Klicks kehren sie exakt um (screen_to_map).
func map_to_screen(point: Vector2) -> Vector2:
	return _shown_to_screen(display_point(point))


func screen_to_map(point: Vector2) -> Vector2:
	return data_point(_screen_to_shown(point))

## Anzeigepunkt (0..1, schon gespreizt) -> Leinwand: reine Kamera (Zoom, Verschiebung, Neigung).
func _shown_to_screen(shown: Vector2) -> Vector2:
	return (shown - Vector2(0.5, 0.5)) * _screen_scale() + _view().get_center() + _camera_pan

func _screen_to_shown(point: Vector2) -> Vector2:
	return (point - _view().get_center() - _camera_pan) / _screen_scale() + Vector2(0.5, 0.5)


## I8 (Bjoern 01.12.2026): Anzeige-Spreizung der Planetensysteme. Monde stehen in der ANZEIGE weiter weg von ihrem Planeten
## (Mondbahnen groesser), damit die Pillen-Stapel direkt neben jedem Koerper Platz haben. Nur Anzeige: Reisezeit, Sprit, Zellen
## und Routen kommen weiter aus den Daten (Hexzellen), Klicks werden exakt zurueckgerechnet.
## Je Planet mit Monden eine radiale Abbildung um den Planeten (Abstand r -> g(r), Richtung bleibt):
##   r <= r0 (Planet mit seinen Markern): unveraendert;  r0..r1: Verschiebung steigt weich auf c;  r1..r2 (alle Mondbahnen mit
##   ihren Markern): r + c, Bahnen bleiben Kreise;  r2..r3 (r3 = r2 + SPREAD_FALLOFF_UNITS, ueber Sonne und Nachbarplaneten
##   hinaus): Verschiebung faellt linear auf 0, der Rest der Karte rueckt also etwas vom Planetensystem ab;  ab r3 unveraendert.
##   g ist stetig und streng steigend (c < r3 - r2), also umkehrbar.
## Danach wird alles so verschoben, dass die Sonne (Wurzel) an ihrem Platz bleibt (Gesamtansicht, Hintergrundbild): in der Anzeige
## ruecken die Planetensysteme von der Sonne ab, statt dass die Sonne wandert.
## c = SPREAD_PX Bildpunkte in Karteneinheiten: in der Uebersicht kraeftig (die Monde gewinnen gut 110 px Abstand), hineingezoomt
## fast die echte Lage.
const SPREAD_PX := 110.0
# V4-Komposition in der Anzeige. Die X-Achse ist streng monoton. Auf der
# Y-Achse wechselt die Abbildung von der linken Gruppe zur kompakten rechten
# Gruppe, bleibt aber bei jedem X streng monoton und damit umkehrbar.
const V4_LAYOUT_X := [Vector3(0.32, 0.18, 0.18), Vector3(0.43, 0.332, 0.332),
	Vector3(0.50, 0.35, 0.35), Vector3(0.576, 0.50, 0.50), Vector3(0.72, 0.723, 0.723),
	Vector3(0.826, 0.823, 0.823), Vector3(0.836, 0.897, 0.897),
	Vector3(0.906, 0.918, 0.918), Vector3(0.99, 1.0, 1.0)]
const V4_LAYOUT_Y := [Vector3(0.168, 0.035, 0.058), Vector3(0.30, 0.151, 0.170),
	Vector3(0.42, 0.370, 0.257),
	Vector3(0.50, 0.68, 0.306), Vector3(0.56, 0.72, 0.328), Vector3(0.75, 0.87, 0.549)]
const SPREAD_FALLOFF_UNITS := 160.0
const SPREAD_ROOM_USE := 0.9
var _spread_systems: Array = []
## Ebenenpunkt der Wurzel (Sonne); bleibt in der Anzeige fest.
var _spread_anchor := Vector2.INF

## Reichweite eines Koerpers in Ebenen-Einheiten: Radius bzw. weitester eigener Orbitmarker, plus eine Zelle Rand.
func _body_zone(body_id: String) -> float:
	var body: Dictionary = _bodies.get(body_id, {})
	var reach := float(body.get("radius", 0.0))
	var center := GRID.pair(body.get("position", [])) * GRID.EXTENT
	for orbit: Dictionary in _orbits.values():
		if String(orbit.get("body_id", "")) != body_id: continue
		for marker: Variant in Array(orbit.get("markers", [])):
			if marker is Dictionary: reach = maxf(reach, GRID.HEX.axial_to_plane(Vector2(GRID.cell_from_record(marker))).distance_to(center))
	return reach + GRID.HEX.DEFAULT_RADIUS + 0.5

func _descends_from(body_id: String, ancestor_id: String) -> bool:
	var current := body_id
	for step in 8:
		current = String(Dictionary(_bodies.get(current, {})).get("parent_id", ""))
		if current.is_empty(): return false
		if current == ancestor_id: return true
	return false

## Spreizungen aus den Daten ableiten (Koerper, Bahnen, Marker); neu bei jeder Aenderung von Koerpern oder Orbits.
func _build_spread_systems() -> void:
	_spread_systems = []
	_spread_anchor = Vector2.INF
	if _catalog_version == 4: return
	var ids: Array = _bodies.keys()
	ids.sort()
	for parent_id: String in ids:
		var parent: Dictionary = _bodies[parent_id]
		if String(parent.get("parent_id", "")).is_empty():
			if _spread_anchor == Vector2.INF: _spread_anchor = GRID.pair(parent.get("position", [])) * GRID.EXTENT
			continue
		var center := GRID.pair(parent.position) * GRID.EXTENT
		var inner := INF
		var outer := 0.0
		for id: String in ids:
			var body: Dictionary = _bodies[id]
			if String(body.get("parent_id", "")) != parent_id or String(body.get("kind", "")) == "station": continue
			var distance := (GRID.pair(body.position) * GRID.EXTENT).distance_to(center)
			inner = minf(inner, distance - _body_zone(id))
			outer = maxf(outer, distance + _body_zone(id))
		if outer <= 0.0: continue
		var limit := INF
		for id: String in ids:
			if id == parent_id or _descends_from(id, parent_id): continue
			limit = minf(limit, (GRID.pair(_bodies[id].position) * GRID.EXTENT).distance_to(center) - _body_zone(id) - 1.0)
		var start := _body_zone(parent_id)
		# Kein fremder Koerper darf in der Mondzone liegen (er wuerde mitgeschoben); dann keine Spreizung.
		if inner <= start + 0.5 or limit <= outer + 1.0: continue
		_spread_systems.append({"id": parent_id, "center": center, "r0": start, "r1": inner, "r2": outer, "r3": outer + SPREAD_FALLOFF_UNITS,
			"max": SPREAD_FALLOFF_UNITS * SPREAD_ROOM_USE})

## Spreizungen (Pruefer): [{id, center (Ebene), r0, r1, r2, r3, max, amount (Ebenen-Einheiten beim jetzigen Zoom)}]
func get_spread_systems() -> Array:
	var result: Array = []
	for system: Dictionary in _spread_systems:
		var entry := system.duplicate()
		entry["amount"] = _spread_amount(system, _pixels_per_unit())
		result.append(entry)
	return result

func _spread_amount(system: Dictionary, ppu: float) -> float:
	return clampf(spread_pixels() / maxf(ppu, 0.0001), 0.0, float(system.max))

## Spreizung in Bildpunkten: SPREAD_PX bei voller Kartenflaeche (ab SPREAD_FULL_VIEW_PX breit), in schmalen Flaechen weniger (sonst
## zoomt die Gesamtansicht nur weiter heraus und gewinnt nichts).
const SPREAD_FULL_VIEW_PX := 1200.0
func spread_pixels() -> float:
	if _catalog_version == 4: return 0.0
	return SPREAD_PX * clampf(_view().size.x / SPREAD_FULL_VIEW_PX, 0.4, 1.0)

static func _spread_radius(r: float, system: Dictionary, amount: float) -> float:
	var r0 := float(system.r0)
	var r1 := float(system.r1)
	var r2 := float(system.r2)
	var r3 := float(system.r3)
	if r <= r0 or r >= r3: return r
	if r < r1: return r + amount * smoothstep(r0, r1, r)
	if r <= r2: return r + amount
	return r + amount * (r3 - r) / (r3 - r2)

## Geradenstuecke am Rand extrapolieren, damit Schwenken und Zoom auch
## ausserhalb der Karte bijektiv bleiben.
static func _project_axis(value: float, points: Array, blend: float, inverse: bool) -> float:
	for i in range(1, points.size()):
		var first: Vector3 = points[i - 1]
		var second: Vector3 = points[i]
		var first_shown := lerpf(first.y, first.z, blend)
		var second_shown := lerpf(second.y, second.z, blend)
		if inverse:
			if value <= second_shown or i == points.size() - 1:
				return lerpf(first.x, second.x, inverse_lerp(first_shown, second_shown, value))
		elif value <= second.x or i == points.size() - 1:
			return lerpf(first_shown, second_shown, inverse_lerp(first.x, second.x, value))
	return value


## Flache Kartenausschnitte nutzen mehr Breite zwischen den Koerpergruppen.
func _v4_vertical_spread() -> float:
	var frame := _view().size
	return clampf(1.72 * frame.y / maxf(frame.x, 1.0), 0.59, 1.0)


## Kartenpunkt (0..1) -> Anzeigepunkt (0..1). ppu < 0: Massstab der jetzigen Kamera.
func display_point(point: Vector2, ppu: float = -1.0) -> Vector2:
	if _catalog_version == 4:
		var y := _project_axis(point.y, V4_LAYOUT_Y, smoothstep(0.59, 0.72, point.x), false)
		return Vector2(_project_axis(point.x, V4_LAYOUT_X, 0.0, false), y * _v4_vertical_spread())
	if _spread_systems.is_empty(): return point
	var units := ppu if ppu > 0.0 else _pixels_per_unit()
	return (_spread_forward(point * GRID.EXTENT, units) - _anchor_shift(units)) / GRID.EXTENT

## Verschiebung der Wurzel durch die Spreizungen (wird wieder abgezogen, damit die Sonne stehen bleibt).
func _anchor_shift(units: float) -> Vector2:
	if _spread_anchor == Vector2.INF: return Vector2.ZERO
	return _spread_forward(_spread_anchor, units) - _spread_anchor

func _spread_forward(start: Vector2, units: float) -> Vector2:
	var plane := start
	for system: Dictionary in _spread_systems:
		var amount := _spread_amount(system, units)
		var offset: Vector2 = plane - Vector2(system.center)
		var r := offset.length()
		if amount <= 0.0 or r <= float(system.r0) or r >= float(system.r3): continue
		plane = Vector2(system.center) + offset * (_spread_radius(r, system, amount) / r)
	return plane

## Umkehrung von display_point (Klicks, Hover): je Strahl die eindeutige Loesung von g(r) = Anzeigeabstand (Halbierung).
func data_point(shown: Vector2, ppu: float = -1.0) -> Vector2:
	if _catalog_version == 4:
		var x := _project_axis(shown.x, V4_LAYOUT_X, 0.0, true)
		return Vector2(x, _project_axis(shown.y / _v4_vertical_spread(), V4_LAYOUT_Y,
			smoothstep(0.59, 0.72, x), true))
	if _spread_systems.is_empty(): return shown
	var units := ppu if ppu > 0.0 else _pixels_per_unit()
	var plane := shown * GRID.EXTENT + _anchor_shift(units)
	for index in range(_spread_systems.size() - 1, -1, -1):
		var system: Dictionary = _spread_systems[index]
		var amount := _spread_amount(system, units)
		var offset: Vector2 = plane - Vector2(system.center)
		var target := offset.length()
		if amount <= 0.0 or target <= float(system.r0) or target >= float(system.r3): continue
		var low := float(system.r0)
		var high := float(system.r3)
		for step in 56:
			var middle := (low + high) * 0.5
			if _spread_radius(middle, system, amount) < target: low = middle
			else: high = middle
		plane = Vector2(system.center) + offset * (((low + high) * 0.5) / target)
	return plane / GRID.EXTENT


func screen_to_hex(point: Vector2) -> Vector2i:
	return GRID.cell_at(screen_to_map(point))


func zoom_at(cursor: Vector2, requested_zoom: float) -> void:
	if not is_finite(requested_zoom) or requested_zoom <= 0:
		return
	_stop_camera_glide()
	var fixed_point := screen_to_map(cursor)
	_camera_zoom = clampf(requested_zoom, MIN_ZOOM, MAX_ZOOM)
	_camera_pan += cursor - map_to_screen(fixed_point)
	_layout_buttons()

func pan_by(movement: Vector2) -> void:
	if is_finite(movement.x) and is_finite(movement.y):
		_stop_camera_glide()
		_camera_pan += movement
		_layout_buttons()

func focus_body(body_id: String) -> void:
	var body: Dictionary = _bodies.get(body_id, {})
	if body.is_empty(): return
	_initial_camera_framed = true
	_overview_mode = false
	_fit_bounds = Rect2()
	_camera_pan = (Vector2(0.5, 0.5) - display_point(GRID.pair(body.position))) * _screen_scale()
	_layout_buttons()

## Zoomt auf den Koerper (Doppelklick): Zoomstufe setzen, dann den Koerper in die Bildmitte. Paket O9: die Kamera gleitet dorthin
## (T_300, hinein CUBIC/EASE_OUT); mit "Bewegungen reduzieren" oder animated = false sofort.
func zoom_to_body(body_id: String, requested_zoom: float = FOCUS_ZOOM, animated: bool = true) -> void:
	if not _bodies.has(body_id): return
	var target_zoom := clampf(maxf(requested_zoom, _camera_zoom), MIN_ZOOM, MAX_ZOOM)
	_glide_camera(target_zoom, GRID.pair(_bodies[body_id].position), animated)

## Zoomt auf einen Ort: Orte auf einem Koerper zoomen auf diesen Koerper, die uebrigen auf ihren Kartenpunkt.
func zoom_to_location(location_id: String, requested_zoom: float = FOCUS_ZOOM, animated: bool = true) -> void:
	var body: Dictionary = _body_for_location(location_id)
	if not body.is_empty():
		zoom_to_body(String(body.id), requested_zoom, animated)
		return
	var point := location_map_point(location_id)
	if point == Vector2.ZERO: return
	_glide_camera(clampf(maxf(requested_zoom, _camera_zoom), MIN_ZOOM, MAX_ZOOM), point, animated)

## Kamera auf Zoom und Kartenmitte (Kartenkoordinaten 0..1) fuehren; Zoom logarithmisch, Mitte linear.
func _glide_camera(target_zoom: float, target_center: Vector2, animated: bool = true) -> void:
	_stop_camera_glide()
	_overview_mode = false
	_fit_bounds = Rect2()
	_initial_camera_framed = true
	if not animated or UiMotion.is_reduced() or not is_inside_tree() or size.x < 1.0:
		_apply_camera(target_zoom, target_center)
		return
	var from_zoom := _camera_zoom
	var from_center := screen_to_map(_view().get_center())
	_camera_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_camera_tween.tween_method(func(t: float) -> void:
		_apply_camera(exp(lerpf(log(from_zoom), log(target_zoom), t)), from_center.lerp(target_center, t)), 0.0, 1.0, UiTokens.T_300)

func _apply_camera(zoom: float, center: Vector2) -> void:
	_camera_zoom = clampf(zoom, MIN_ZOOM, MAX_ZOOM)
	# Kartenmitte (Daten) erst nach dem neuen Zoom in die Anzeige abbilden: die Spreizung haengt am Zoom.
	_camera_pan = (Vector2(0.5, 0.5) - display_point(center)) * _screen_scale()
	_layout_buttons()

func _stop_camera_glide() -> void:
	_overview_mode = false
	_fit_bounds = Rect2()
	if _camera_tween != null and _camera_tween.is_valid():
		_camera_tween.kill()
	_camera_tween = null

## Laeuft gerade ein Kameragleiten? (Pruefer)
func is_camera_gliding() -> bool:
	return _camera_tween != null and _camera_tween.is_valid() and _camera_tween.is_running()

## Kurs-Vorschau (vor dem Start): Linie vom Schiff zum vorgemerkten Ziel, beides in Kartenkoordinaten (0..1).
## Paket O9: Ein NEUES Ziel laesst die Linie vom Schiff zum Ziel wachsen (T_300, reduziert sofort ganz); dasselbe Ziel bei jedem
## Auffrischen (10 Hz) setzt die Bewegung nicht neu an.
func set_preview_course(origin: Vector2, destination: Vector2) -> void:
	var same := not _preview_points.is_empty() and _preview_target.is_equal_approx(destination) and _preview_points[0].distance_to(origin) < 0.0005
	var control := GRID.route_control(origin, destination)
	var points := PackedVector2Array()
	for index in range(65):
		points.append(GRID.route_point(origin, control, destination, float(index) / 64.0))
	_preview_points = points
	_preview_target = destination
	_preview_cells = GRID.route(origin, control, destination).size()
	if not same: _start_reveal()
	queue_redraw()

func _start_reveal() -> void:
	if _reveal_tween != null and _reveal_tween.is_valid(): _reveal_tween.kill()
	_reveal_tween = null
	if UiMotion.is_reduced() or not is_inside_tree():
		_preview_reveal = 1.0
		return
	_preview_reveal = 0.0
	_reveal_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_reveal_tween.tween_method(func(t: float) -> void:
		_preview_reveal = t
		queue_redraw(), 0.0, 1.0, UiTokens.T_300)

## Sichtbarer Anteil der Kurslinie (0..1).
func get_preview_reveal() -> float:
	return _preview_reveal

func clear_preview_course() -> void:
	if _preview_points.is_empty(): return
	_preview_points = PackedVector2Array()
	_preview_cells = 0
	queue_redraw()

## Reichweitenring: Mitte in Kartenkoordinaten, Radius in Ebenen-Einheiten (wie die Bahnen; Radius <= 0 = kein Ring). Nur Anzeige, die Sternkarte rechnet ihn aus
## fuel_reachability.
func set_reach_ring(center: Vector2, radius: float) -> void:
	if center.is_equal_approx(_reach_center) and is_equal_approx(radius, _reach_radius): return
	_reach_center = center
	_reach_radius = maxf(radius, 0.0)
	queue_redraw()

func get_reach_ring() -> Dictionary:
	return {"center": _reach_center, "radius": _reach_radius, "visible": _reach_radius > 0.0}

## Kartenfilter setzen (Kennungen wie "jobs", "trade", "reach"); Orte ohne passende tags werden gedaempft und ohne Schild gezeigt.
func set_filters(ids: Array) -> void:
	if ids == _filters: return
	_filters = ids.duplicate()
	_layout_buttons()

func get_filters() -> Array:
	return _filters.duplicate()

## (passende Orte, alle Orte) ohne die Heimatbasis.
func filter_counts() -> Vector2i:
	var total := 0
	var matching := 0
	for id in _locations:
		if String(id) == "homebase": continue
		total += 1
		if location_matches_filters(String(id)): matching += 1
	return Vector2i(matching, total)

## Passt der Ort zu allen aktiven Filtern?
func location_matches_filters(id: String) -> bool:
	if _filters.is_empty(): return true
	var tags: Array = Array(Dictionary(_locations.get(id, {})).get("tags", []))
	for filter_id in _filters:
		if not tags.has(filter_id): return false
	return true

func get_preview_course() -> PackedVector2Array:
	return _preview_points

## Anzahl Felder der Vorschau-Strecke (Start- und Zielfeld eingeschlossen).
func get_preview_cell_count() -> int:
	return _preview_cells

func body_at(point: Vector2) -> String:
	for id: String in _bodies:
		var body: Dictionary = _bodies[id]
		if point.distance_to(map_to_screen(GRID.pair(body.position))) <= maxf(12.0, _body_display_radius(body) * _pixels_per_unit()): return id
	return ""

func reset_camera() -> void:
	_stop_camera_glide()
	_initial_camera_framed = true
	_camera_zoom = 1.0
	_camera_pan = Vector2.ZERO
	_layout_buttons()

func _gui_input(event: InputEvent) -> void:
	if _handle_gui_event(event):
		accept_event()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		if event.double_click:
			# Ferner Ort (Schiff im Orbit woanders): sein Marker ist gesperrt und laesst Klicks durch; erst der Doppelklick greift ihn.
			var remote_site := course_site_at(event.position)
			if not remote_site.is_empty():
				zoom_to_location(remote_site)
				location_activated.emit(remote_site)
				accept_event()
				return
		var craft_id := craft_at(event.position)
		if not craft_id.is_empty():
			if event.ctrl_pressed: crafts_box_selected.emit([craft_id], true)
			else: craft_selected.emit(craft_id)
		else:
			# I4: Kartenschild (Welt mit Namen) anklicken waehlt die Karte, Doppelklick zoomt hinein.
			var plate_id := plate_at(event.position)
			if not plate_id.is_empty():
				if event.double_click:
					zoom_to_location(plate_id)
					location_activated.emit(plate_id)
				elif _location_buttons.has(plate_id) and not (_location_buttons[plate_id] as Button).disabled:
					location_selected.emit(plate_id)
				accept_event()
				return
			# Das grosse Koerper-Hex ist das Orbitziel und waehlt zugleich den Koerper im Baum.
			var hex_target := orbit_hex_at(event.position)
			if not hex_target.is_empty():
				var hex_body := String(Dictionary(_orbits.get(String(hex_target.orbit_id), {})).get("body_id", ""))
				if not hex_body.is_empty(): body_selected.emit(hex_body)
				if event.double_click and not hex_body.is_empty(): zoom_to_body(hex_body)
				elif GRID.can_jump_to_marker(_travel, hex_target.orbit_id, hex_target.marker_id):
					orbit_previewed.emit(hex_target.orbit_id, hex_target.marker_id)
				accept_event()
				return
			var body_id := body_at(event.position)
			if not body_id.is_empty():
				body_selected.emit(body_id)
				if event.double_click: zoom_to_body(body_id)
				accept_event()
				return
		_selection_start = event.position
		_selection_end = event.position
		_selection_additive = event.ctrl_pressed
		_selection_active = true
		accept_event()

## Ort, dessen gesperrter Marker (Flugziel in der Ferne, "course_target") an diesem Leinwandpunkt liegt; leer, wenn keiner.
const COURSE_SITE_HINT := "Doppelklick: Kurs setzen"

## Tooltip fuer ferne Orte: ihr Marker ist gesperrt und ignoriert die Maus, darum haengt der Hinweis an der Karte selbst.
func _get_tooltip(at_position: Vector2) -> String:
	var site := course_site_at(at_position)
	if site.is_empty(): return tooltip_text
	return _location_label_text(site) + "\n" + COURSE_SITE_HINT

func course_site_at(point: Vector2) -> String:
	var ids: Array = _location_buttons.keys()
	ids.sort()
	for id in ids:
		var button: Button = _location_buttons[id]
		if button is StationHexButton and not button._has_point(point - button.position): continue
		if button.disabled and bool(Dictionary(_locations.get(id, {})).get("course_target", false)) and Rect2(button.position, button.size).has_point(point):
			return String(id)
	return ""

func craft_at(point: Vector2) -> String:
	# ST2: zuerst die gezeichnete Marke (40 x 40 um ihren Mittelpunkt, je Platz versetzt), dann wie bisher die Rohposition.
	for base: Dictionary in _ship_mark_centers():
		if bool(base.at_site): continue
		if Rect2(Vector2(base.center) - Vector2.ONE * SHIP_MARK_HALF, Vector2.ONE * SHIP_MARK_HALF * 2.0).has_point(point):
			return String(base.craft_id)
	var routes: Dictionary = _travel.get("routes", {String(_travel.get("craft_id", "")): _travel})
	var closest := ""
	var distance := 144.0
	for id in routes:
		var route: Dictionary = routes[id]
		if String(id).is_empty() or String(route.get("phase", "grounded")) in ["grounded", "surface"]: continue
		var position: Variant = route.get("position", [])
		if not position is Array or position.size() != 2: continue
		var candidate := point.distance_squared_to(map_to_screen(GRID.pair(position)))
		if candidate < distance:
			distance = candidate
			closest = String(id)
	return closest

func set_selected_ship(craft_id: String) -> void:
	_selected_ship_id = craft_id
	queue_redraw()

var _ship_names: Dictionary = {}
var _ship_hidden: Array = []
## Schild und Statuszeile ohne bekannten Namen: die Rolle, nie die interne Schiffskennung.
const SHIP_FALLBACK_NAME := "Dropship"

## Anzeigenamen der Spielerschiffe (craft_id -> Name); "hidden" sind Schiffe ohne Marke (z. B. der Stationsshuttle).
func set_ship_names(names: Dictionary, hidden: Array = []) -> void:
	if names == _ship_names and hidden == _ship_hidden: return
	_ship_names = names.duplicate()
	_ship_hidden = hidden.duplicate()
	queue_redraw()

## Schiffsmarken im Leinwandraum: [{craft_id, name, point, rect, at_site}]. Unterwegs sitzt die Marke an der Schiffsposition,
## an einem Ort (gelandet/am Zielort) leicht versetzt neben dem Ortssymbol, damit dieses klickbar bleibt.
## Mittelpunkte der Schiffsmarken ohne Namensschild (haengen nicht an den Schildern; die Stapel weichen ihnen aus):
## [{craft_id, center, at_site, heading}]
func _ship_mark_centers() -> Array:
	var result: Array = []
	if _world == null: return result
	var routes: Dictionary = _travel.get("routes", {String(_travel.get("craft_id", "")): _travel})
	var ids: Array = routes.keys()
	ids.sort()
	var slots := {}
	for id in ids:
		var key := String(id)
		if key.is_empty() or key in _ship_hidden: continue
		var route: Dictionary = routes[id]
		var phase := String(route.get("phase", "grounded"))
		var point := Vector2.ZERO
		var offset := Vector2(10.0, -10.0)
		var at_site := phase in ["grounded", "surface"]
		var slot_key := "space"
		if at_site:
			slot_key = String(route.get("location_id", ""))
			if slot_key.is_empty(): slot_key = "homebase"
			if _body_for_location(slot_key).is_empty() and not _location_buttons.has(slot_key): continue
			point = _location_anchor(slot_key)
			offset = Vector2(MIN_LOCATION_DIAMETER_PX * 0.5 + 2.0, MIN_LOCATION_DIAMETER_PX * 0.5 + 4.0)
		else:
			var position: Variant = route.get("position", [])
			if not position is Array or position.size() != 2: continue
			point = map_to_screen(ship_display_point(key, GRID.pair(position)))
		var slot := int(slots.get(slot_key, 0))
		slots[slot_key] = slot + 1
		result.append({"craft_id": key, "center": point + offset + Vector2(0.0, 30.0 * slot), "at_site": at_site, "heading": float(route.get("heading", 0.0)), "forward": route_screen_direction(route)})
	return result

## Flaeche der Schiffsmarke selbst (Umriss bzw. Kreis, 40 x 40) um ihren Mittelpunkt.
const SHIP_MARK_HALF := 20.0

func get_ship_marks() -> Array:
	var marks: Array = []
	for base: Dictionary in _ship_mark_centers():
		var key := String(base.craft_id)
		var at_site := bool(base.at_site)
		var center: Vector2 = base.center
		var text := String(_ship_names.get(key, SHIP_FALLBACK_NAME))
		var text_size := ThemeDB.fallback_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, LABEL_FONT_SIZE)
		var rect := Rect2(center + Vector2(24.0, -12.0), Vector2(text_size.x + 20.0, 24.0))
		# Nicht auf das Heimatbasis-Schild oder einen Koerpernamen legen: dann nach unten ausweichen.
		var blocked: Array[Rect2] = []
		var home := get_home_marker_rect()
		if home.has_area(): blocked.append(home)
		for caption: Label in _body_labels.values():
			if caption.visible and not caption.text.is_empty(): blocked.append(Rect2(caption.position, caption.size))
		for plate_entry: Dictionary in get_location_labels().values():
			if bool(plate_entry.visible): blocked.append(Rect2(plate_entry.rect))
		for body_pill: Dictionary in _body_pills: blocked.append(Rect2(body_pill.rect))
		# Die Marke selbst bleibt an der Schiffsposition; nur das Namensschild weicht aus (rechts, links, unten, oben).
		var base_rect := rect
		var options: Array[Rect2] = [base_rect, Rect2(center + Vector2(-20.0 - base_rect.size.x, -12.0), base_rect.size),
			Rect2(center + Vector2(-base_rect.size.x * 0.5, 20.0), base_rect.size), Rect2(center + Vector2(-base_rect.size.x * 0.5, -44.0), base_rect.size)]
		for lift in [36.0, 72.0, 108.0]:
			options.append(Rect2(center + Vector2(24.0, -12.0 - lift), base_rect.size))
			options.append(Rect2(center + Vector2(-20.0 - base_rect.size.x, -12.0 - lift), base_rect.size))
			options.append(Rect2(center + Vector2(24.0, -12.0 + lift), base_rect.size))
			options.append(Rect2(center + Vector2(-20.0 - base_rect.size.x, -12.0 + lift), base_rect.size))
		for option in options:
			var hit := false
			for other in blocked:
				if option.intersects(other): hit = true; break
			rect = option
			if not hit: break
		marks.append({"craft_id": key, "name": text, "point": center, "at_site": at_site, "rect": rect, "heading": float(base.heading), "forward": base.forward,
			"mark_rect": Rect2(center - Vector2.ONE * SHIP_MARK_HALF, Vector2.ONE * SHIP_MARK_HALF * 2.0)})
	return marks

## Schiffsmarke unterwegs: gebackener Cutlass-Umriss aus O8 (Nase oben); fehlt die Datei, bleibt das Strichzeichen.
const SHIP_SPRITE_PATH := "res://Assets/curated/ui_umrisse_20261130/cutlass_01.png"
const SHIP_SPRITE_HEIGHT := 32.0
var _ship_sprite: Texture2D
var _ship_sprite_tried := false

func ship_sprite() -> Texture2D:
	if not _ship_sprite_tried:
		_ship_sprite_tried = true
		if ResourceLoader.exists(SHIP_SPRITE_PATH): _ship_sprite = load(SHIP_SPRITE_PATH) as Texture2D
	return _ship_sprite

## Schiffsmarke unterwegs als kleine Draufsicht des echten Modells (Blender-Render, tools/render_starmap_ship_topview.py), Nase oben.
## Zuordnung Schiffstyp (model_id) -> Bild; weitere Typen hier eintragen. Unbekannter oder fehlender Typ: Pallasch (cutlass).
const SHIP_TOP_SPRITES := {"cutlass": "res://art/starmap_ships_20261205/cutlass_01_draufsicht.png",
	"buccaneer": "res://art/starmap_ships_20261205/buccaneer_01_draufsicht.png"}
const SHIP_DEFAULT_MODEL := "cutlass"
## Groesste Kante der Draufsicht im 40-px-Kreis einer Marke am Ort.
const SHIP_SITE_SPRITE_SIZE := 30.0
var _ship_models: Dictionary = {}
var _ship_top_sprites: Dictionary = {}

## craft_id -> model_id der Spielerschiffe (nur Darstellung; kommt aus dem Laufzeitstand der Schiffe).
func set_ship_models(models: Dictionary) -> void:
	if models == _ship_models: return
	_ship_models = models.duplicate()
	queue_redraw()

func ship_model_id(craft_id: String) -> String:
	var model := String(_ship_models.get(craft_id, ""))
	return model if SHIP_TOP_SPRITES.has(model) else SHIP_DEFAULT_MODEL

func ship_top_sprite(model_id: String) -> Texture2D:
	if _ship_top_sprites.has(model_id): return _ship_top_sprites[model_id]
	var path := String(SHIP_TOP_SPRITES.get(model_id, ""))
	var texture: Texture2D = null
	if not path.is_empty() and ResourceLoader.exists(path):
		texture = load(path) as Texture2D
	elif not path.is_empty() and FileAccess.file_exists(path):
		var image := Image.load_from_file(ProjectSettings.globalize_path(path))
		if image != null and not image.is_empty(): texture = ImageTexture.create_from_image(image)
	_ship_top_sprites[model_id] = texture
	return texture

## Was die Marke eines Schiffs zeigt: die model_id seiner Draufsicht oder "schiff" (Strichzeichen, nur ohne Bild).
## Gilt unterwegs und am Ort gleich (Pruefer: sternkarte_flieger_sichtbar_verifier).
func ship_mark_symbol(craft_id: String) -> String:
	var model := ship_model_id(craft_id)
	return model if ship_top_sprite(model) != null else "schiff"

## Ziele der wandernden Schiffsmarken: craft_id -> gemeldete Kartenposition (nur Schiffe unterwegs).
func _route_targets() -> Dictionary:
	var targets := {}
	var routes: Dictionary = _travel.get("routes", {String(_travel.get("craft_id", "")): _travel})
	for id in routes:
		var route: Dictionary = routes[id]
		if String(id).is_empty() or String(route.get("phase", "grounded")) in ["grounded", "surface"]: continue
		var position: Variant = route.get("position", [])
		if position is Array and position.size() == 2: targets[String(id)] = GRID.pair(position)
	return targets

## Neue Meldung: Marken springen bei neuem Schiff, grossem Sprung oder reduzierter Bewegung, sonst gleiten sie in _process nach.
func _sync_ship_display() -> void:
	var targets := _route_targets()
	for id in _ship_display.keys():
		if not targets.has(id): _ship_display.erase(id)
	for id in targets:
		var target: Vector2 = targets[id]
		if not _ship_display.has(id) or Vector2(_ship_display[id]).distance_to(target) > SHIP_SNAP_DISTANCE or UiMotion.is_reduced():
			_ship_display[id] = target
		elif not Vector2(_ship_display[id]).is_equal_approx(target):
			set_process(true)

## Playtest 06.12.2026 ("Cutlass fliegt links hinter der Liste vom Boerner-System"): War die Karte z. B. auf die Heimatbasis
## gezoomt oder zur Seite gezogen, flog das eigene Schiff im Warp-Sprung unter die Systemliste und aus dem Bild. Jetzt gilt:
## Verlaesst die Marke des fliegenden Schiffs die freie Kartenflaeche (mit Rand), gleitet die Kamera mit gleichem Zoom so, dass
## das Schiff wieder in der Mitte der freien Flaeche steht. Nur Anzeige (Kamera); waehrend der Spieler zieht oder die Kamera
## schon gleitet, wird nicht nachgefuehrt. Gilt nur im Warp-Sprung: im Orbit darf der Spieler frei herumschauen.
const SHIP_FOLLOW_MARGIN := 24.0

func _followed_ship_id() -> String:
	var routes: Dictionary = _travel.get("routes", {String(_travel.get("craft_id", "")): _travel})
	if not _selected_ship_id.is_empty() and routes.has(_selected_ship_id) and String(Dictionary(routes[_selected_ship_id]).get("phase", "")) == "quantum":
		return _selected_ship_id
	return String(_travel.get("craft_id", "")) if String(_travel.get("phase", "")) == "quantum" else ""

func _keep_flying_ship_in_view() -> void:
	if _world == null or _drag_button != 0 or is_camera_gliding() or not _view().has_area(): return
	var craft_id := _followed_ship_id()
	if craft_id.is_empty(): return
	var room := _view().grow(-(SHIP_MARK_HALF + SHIP_FOLLOW_MARGIN))
	if not room.has_area(): return
	for base: Dictionary in _ship_mark_centers():
		if String(base.craft_id) != craft_id or bool(base.at_site): continue
		if room.has_point(Vector2(base.center)): return
		var targets := _route_targets()
		if not targets.has(craft_id): return
		_glide_camera(_camera_zoom, ship_display_point(craft_id, targets[craft_id]))
		return

## Angezeigte Kartenposition eines Schiffs (folgt der gemeldeten Position); ohne Eintrag die gemeldete Position selbst.
func ship_display_point(craft_id: String, reported: Vector2) -> Vector2:
	return Vector2(_ship_display.get(craft_id, reported))

## Farbe des Schiffszeichens (hell, gut sichtbar).
func ship_icon_color() -> Color:
	return UiTokens.TEXT

## Weltraum P2: fremde Schiffe (z. B. Piraten auf der Reise, P3) als Lesedaten [{id, plane: Vector2, faction_id, name}].
## Die Marke traegt dieselbe Fraktionsfarbe wie Orbitkarte und Begegnungsfenster (ship_livery_catalog).
var _hostile_marks: Array = []
func set_hostile_marks(marks: Array) -> void:
	if marks == _hostile_marks: return
	_hostile_marks = marks.duplicate(true)
	queue_redraw()

static func hostile_mark_color(faction_id: String) -> Color:
	return LIVERY.marker_color(faction_id, UiTokens.RED)

func _draw_hostile_marks() -> void:
	for mark: Dictionary in _hostile_marks:
		if typeof(mark.get("plane")) != TYPE_VECTOR2: continue
		var center := map_to_screen(display_point(mark.plane))
		var ring := hostile_mark_color(String(mark.get("faction_id", "")))
		draw_circle(center, 14.0, LIVERY.PIRATE_MARKER_FILL if String(mark.get("faction_id", "")) == LIVERY.PIRATE_FACTION else UiTokens.SURFACE_1, true, -1.0, true)
		draw_arc(center, 14.0, 0.0, TAU, 28, ring, 2.0, true)
		_draw_icon("schiff", Rect2(center - Vector2(9, 9), Vector2(18, 18)), ring)
		var label := String(mark.get("name", ""))
		if not label.is_empty(): draw_string(ThemeDB.fallback_font, center + Vector2(18, 5), label, HORIZONTAL_ALIGNMENT_LEFT, -1, UiTokens.FONT_14, ring)

func _draw_ship_marks() -> void:
	for mark: Dictionary in get_ship_marks():
		var center: Vector2 = mark.point
		var color := UiTokens.AMBER if String(mark.craft_id) == _selected_ship_id else UiTokens.TEAL
		# Schiffsmarke (O9 Korrektur 3): helles Strichzeichen "schiff" (TEXT, 32 px) auf SURFACE_1-Kreis mit Teal-Rand
		# (gewaehlt: Amber-Rand), Namensschild als Kapsel mit Teal-Rand.
		var top := ship_top_sprite(ship_model_id(String(mark.craft_id)))
		var sprite := ship_sprite()
		if top != null and not bool(mark.at_site):
			# Draufsicht des echten Modells (Nase oben), in Flugrichtung gedreht, mit duenner dunkler Kontur; Auswahl zeigt der Amber-Ring.
			var forward: Vector2 = mark.forward
			var factor := SHIP_SPRITE_HEIGHT / float(top.get_height())
			draw_set_transform(center, forward.angle() + PI * 0.5, Vector2(factor, factor))
			var corner := -Vector2(top.get_width(), top.get_height()) * 0.5
			for shift in [Vector2(-1.0, 0), Vector2(1.0, 0), Vector2(0, -1.0), Vector2(0, 1.0)]:
				draw_texture(top, corner + shift / factor, Color(0, 0, 0, 0.85))
			draw_texture(top, corner)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		elif sprite != null and not bool(mark.at_site):
			# Rueckfall: gebackener Cutlass-Umriss, eingefaerbt.
			var forward: Vector2 = mark.forward
			var factor := SHIP_SPRITE_HEIGHT / float(sprite.get_height())
			draw_set_transform(center, forward.angle() + PI * 0.5, Vector2(factor, factor))
			var corner := -Vector2(sprite.get_width(), sprite.get_height()) * 0.5
			for shift in [Vector2(-1.5, 0), Vector2(1.5, 0), Vector2(0, -1.5), Vector2(0, 1.5)]:
				draw_texture(sprite, corner + shift / factor, UiTokens.INK)
			draw_texture(sprite, corner, UiTokens.AMBER if color == UiTokens.AMBER else UiTokens.TEAL)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		else:
			draw_circle(center, 20.0, UiTokens.SURFACE_1, true, -1.0, true)
			draw_arc(center, 20.0, 0.0, TAU, 32, color, 2.0, true)
			if top != null:
				# Playtest 06.12.2026 ("Buccaneer ist so ein haessliches Dreieck"): auch am Ort die Draufsicht des eigenen
				# Schiffstyps (Nase oben) im Kreis statt des Strichzeichens; Kreis und Ring bleiben fuer Auswahl und Klickflaeche.
				var fit := minf(SHIP_SITE_SPRITE_SIZE / float(top.get_width()), SHIP_SITE_SPRITE_SIZE / float(top.get_height()))
				var size := Vector2(top.get_width(), top.get_height()) * fit
				draw_texture_rect(top, Rect2(center - size * 0.5, size), false)
			else:
				_draw_icon("schiff", Rect2(center - Vector2(14, 14), Vector2(28, 28)), ship_icon_color())
		var rect: Rect2 = mark.rect
		draw_style_box(_plate_box(UiTokens.TEAL), rect)
		draw_string(ThemeDB.fallback_font, rect.position + Vector2(10.0, 17.0), String(mark.name), HORIZONTAL_ALIGNMENT_LEFT, -1, LABEL_FONT_SIZE, UiTokens.TEXT)


func orbit_marker_at(point: Vector2) -> Dictionary:
	# Compatibility query: the body hex is the only visible orbit target.
	return orbit_hex_at(point)


func _child_gui_input(event: InputEvent, control: Control) -> void:
	if event is InputEventMouseButton and event.pressed and event.double_click and event.button_index == MOUSE_BUTTON_LEFT:
		for id in _location_buttons:
			if _location_buttons[id] == control:
				zoom_to_location(String(id))
				location_activated.emit(String(id))
				control.accept_event()
				return
	if _handle_gui_event(event):
		control.accept_event()

func _handle_gui_event(event: InputEvent) -> bool:
	if not event is InputEventMouseButton or not event.pressed:
		return false
	var cursor: Vector2 = get_global_transform_with_canvas().affine_inverse() * event.global_position
	if event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		zoom_at(cursor, _camera_zoom * (1.15 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.15))
		return true
	return false

func cancel_modal_input() -> void:
	_drag_button = 0
	_drag_position = Vector2.ZERO
	_selection_active = false
	_selection_start = Vector2.ZERO
	_selection_end = Vector2.ZERO
	_selection_additive = false
	queue_redraw()


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		_drag_button = 0
		_selection_active = false
		return
	if _selection_active:
		if event is InputEventMouseMotion:
			_selection_end = get_global_transform_with_canvas().affine_inverse() * event.global_position
			queue_redraw()
		elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
			_selection_end = get_global_transform_with_canvas().affine_inverse() * event.global_position
			_selection_active = false
			if _selection_start.distance_to(_selection_end) >= 6.0:
				var box := Rect2(_selection_start, _selection_end - _selection_start).abs()
				var selected: Array = []
				var routes: Dictionary = _travel.get("routes", {String(_travel.get("craft_id", "")): _travel})
				for id in routes:
					var route: Dictionary = routes[id]
					var pos: Variant = route.get("position", [])
					if not String(id).is_empty() and String(route.get("phase", "grounded")) not in ["grounded", "surface"] and pos is Array and pos.size() == 2 and box.has_point(map_to_screen(GRID.pair(pos))): selected.append(String(id))
				crafts_box_selected.emit(selected, _selection_additive)
			queue_redraw()
			get_viewport().set_input_as_handled()
		return
	if _drag_button == 0:
		if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_MIDDLE, MOUSE_BUTTON_RIGHT]:
			var point: Vector2 = get_global_transform_with_canvas().affine_inverse() * event.global_position
			# Nur auf der freien Kartenflaeche (im Rahmen liegen Leiste und Spalten ueber der Leinwand).
			if _view().has_point(point):
				# Decide click versus drag on release: the large body hex must not
				# steal right-drag panning when it replaces the old small marker.
				_right_click_orbit = orbit_hex_at(point) if event.button_index == MOUSE_BUTTON_RIGHT else {}
				_drag_button = event.button_index
				_drag_position = point
				_drag_moved = 0.0
				# Intercept before Button receives press and captures GUI mouse focus.
				get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton and event.button_index == _drag_button and not event.pressed:
		# A short click previews the orbit; a drag only moves the camera.
		if _drag_button == MOUSE_BUTTON_RIGHT and _drag_moved < 4.0:
			if not _right_click_orbit.is_empty() and GRID.can_jump_to_marker(_travel, _right_click_orbit.orbit_id, _right_click_orbit.marker_id):
				orbit_previewed.emit(_right_click_orbit.orbit_id, _right_click_orbit.marker_id)
			else:
				preview_cleared.emit()
		_right_click_orbit = {}
		_drag_button = 0
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion:
		var cursor: Vector2 = get_global_transform_with_canvas().affine_inverse() * event.global_position
		_drag_moved += cursor.distance_to(_drag_position)
		pan_by(cursor - _drag_position)
		_drag_position = cursor
		get_viewport().set_input_as_handled()

func _layout_buttons() -> void:
	if _world == null or _bodies.is_empty():
		return
	if not _initial_camera_framed and size.x >= 350 and size.y >= 250:
		_initial_camera_framed = true
		if _catalog_version == 4:
			show_overview(false)
		elif _view_rect.has_area():
			# Im Rahmen: Gesamtansicht, alle Koerper und Orte passen in die freie Flaeche (auch bei 1280).
			fit_map_rect(overview_bounds(), false)
			_overview_mode = true
		else:
			# Ohne Rahmen (eingebettete Karte): alle Koerper eingepasst. I8: die gespreizten Monde brauchen mehr Platz als die
			# fruehere feste Startansicht (Zoom 1,45 um 0,57/0,5); eingepasst bleibt sie naeher als die Grundansicht (Zoom 1).
			var bodies_rect := Rect2()
			var first_body := true
			for body: Dictionary in _bodies.values():
				var body_point := GRID.pair(body.position)
				if first_body: bodies_rect = Rect2(body_point, Vector2.ZERO); first_body = false
				else: bodies_rect = bodies_rect.expand(body_point)
			fit_map_rect(bodies_rect.grow_individual(bodies_rect.size.x * 0.04, bodies_rect.size.y * 0.06, bodies_rect.size.x * 0.04, bodies_rect.size.y * 0.06), false)
			_fit_bounds = Rect2()
	_world.update_camera(size, _pixels_per_unit(), _screen_to_shown(size * 0.5) * GRID.EXTENT)
	_place_station_visual()
	var label_directions := {
		"moon_orbit": Vector2.DOWN, "planet_orbit": Vector2.DOWN, "polisa_orbit": Vector2.DOWN,
		"glut_1a_orbit": Vector2.UP, "glut_1b_orbit": Vector2(0.8, -0.6),
	}
	for id in _body_labels:
		var body: Dictionary = _bodies[_orbits[id].body_id]
		var center := map_to_screen(GRID.pair(body.position))
		var radius: float = _body_display_radius(body) * _pixels_per_unit()
		var label: Label = _body_labels[id]
		label.text = DISPLAY.body_name(String(body.id), body)
		label.reset_size()
		label.position = center + Vector2(label_directions.get(id,Vector2.LEFT if String(body.id) == "sun" else Vector2.DOWN)) * (radius + 24.0) - label.size * 0.5
	_layout_location_buttons()
	if _catalog_version != 4: _dodge_body_captions()
	if _recenter != null:
		_recenter.position = Vector2(maxf(_view().end.x - 138, 0), _view().position.y + 12)
		_recenter.size = Vector2(124, UiTokens.H_COMPACT)
	queue_redraw()


func get_camera_snapshot() -> Dictionary:
	return {"zoom": _camera_zoom, "pan": _camera_pan, "orbit_marker_count": _orbit_by_hex.size(),
		"grid_size": GRID.SIZE, "cells": GRID.SIZE.x * GRID.SIZE.y, "grid_alpha": _grid_opacity(),
		"minimum_orbit_radius_px": 0.0, "minimum_location_diameter_px": _surface_location_button_extent()}


func _grid_opacity() -> float:
	# Fade subpixel/dense lines in overview; preserve the cached mesh and full
	# geometric precision when players zoom in to inspect individual cells.
	var cell_radius_px := _pixels_per_unit() * GRID.HEX.DEFAULT_RADIUS
	return lerpf(0.035, 0.20, smoothstep(2.0, 12.0, cell_radius_px))


## Hintergrundbild der Systemkarte: Die Bildmitte (Leuchten) liegt auf der Sonne und wandert und zoomt mit der Karte.
const BACKGROUND_PATH := "res://art/orbit_backgrounds/sternkarte01.jpg"
## Deckwert des Bildes (1 = unverdunkelt); der Rest wird von der dunklen Grundfarbe gedeckt.
const BACKGROUND_OPACITY := 0.65
## Gewuenschte Kantenlaenge in Kartenebenen-Einheiten; bei kleinem Zoom fuellt das Bild mindestens die Ansicht.
const BACKGROUND_SIDE_UNITS := 400.0
var _background_texture: Texture2D
var _background_tried := false


func get_background_texture() -> Texture2D:
	if _background_tried:
		return _background_texture
	_background_tried = true
	if ResourceLoader.exists(BACKGROUND_PATH):
		_background_texture = load(BACKGROUND_PATH) as Texture2D
	elif FileAccess.file_exists(BACKGROUND_PATH):
		var image := Image.load_from_file(ProjectSettings.globalize_path(BACKGROUND_PATH))
		if image != null and not image.is_empty():
			_background_texture = ImageTexture.create_from_image(image)
	return _background_texture


## Bildflaeche auf dem Bildschirm; Mitte = Bildschirmpunkt der Sonne (Kartenkoordinaten des Zentralsterns).
func get_background_rect() -> Rect2:
	if not _bodies.has("sun"):
		return Rect2()
	var center := map_to_screen(GRID.pair(_bodies.sun.position))
	var cover_half := maxf(maxf(absf(center.x), absf(size.x - center.x)), maxf(absf(center.y), absf(size.y - center.y)))
	var half := Vector2.ONE * maxf(BACKGROUND_SIDE_UNITS * 0.5 * _pixels_per_unit(), cover_half + 1.0)
	return Rect2(center - half, half * 2.0)


func _draw_background() -> void:
	var texture := get_background_texture()
	if texture == null:
		return
	var rect := get_background_rect()
	if rect.size.x >= 1.0:
		draw_texture_rect(texture, rect, false, Color(1, 1, 1, BACKGROUND_OPACITY))


func _sun_caption_baseline() -> Vector2:
	var sun_center := map_to_screen(GRID.pair(_bodies.sun.position))
	var sun_radius := float(_bodies.sun.radius) * _pixels_per_unit()
	return sun_center + Vector2(sun_radius + 8.0, 5.0)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), UiTokens.MAP_SPACE_BG)
	if _bodies.is_empty():
		return
	_draw_background()
	if _grid_mesh != null:
		var scale_2d := _screen_scale()
		draw_mesh(_grid_mesh, null, Transform2D(Vector2(scale_2d.x, 0), Vector2(0, scale_2d.y), _shown_to_screen(Vector2.ZERO)), Color(0.25, 0.48, 0.58, _grid_opacity()))
	for i in range(110):
		var point := Vector2(float((i * 149 + 37) % 997) / 997.0 * size.x, float((i * 241 + 71) % 619) / 619.0 * size.y)
		draw_circle(point, 0.55, Color(0.6, 0.72, 0.88, 0.25))
	for body: Dictionary in _bodies.values():
		var parent_id := String(body.parent_id)
		if parent_id.is_empty() or (_catalog_version == 4 and body.get("kind") == "station"): continue
		var center: Vector2 = display_point(GRID.pair(body.position))
		# Haupt- und Mondbahnen folgen derselben Perspektive und ihrem jeweiligen Mittelpunkt.
		var parent := display_point(GRID.pair(_bodies[parent_id].position))
		_draw_orbit(parent, ((center - parent) * GRID.EXTENT).length(), parent_id == "sun")
	_draw_route()
	_draw_reach_ring()
	_draw_warp_effect()
	_draw_cutlass_exhaust()
	draw_texture_rect(_world.get_texture(), Rect2(Vector2.ZERO, size), false)
	_draw_orbit_markers()
	_draw_warp_arrival_flash()
	_draw_warp_bubbles()
	# O9 Korrektur 1: eine einzige Schiffsmarke (Strichzeichen "schiff" mit Namen, _draw_ship_marks); der fruehere Dreieck-Zeiger entfaellt.
	var routes: Dictionary = _travel.get("routes", {String(_travel.get("craft_id", "")): _travel})
	if not _selected_ship_id.is_empty() and routes.has(_selected_ship_id):
		var route: Dictionary = routes[_selected_ship_id]
		if String(route.get("phase", "grounded")) not in ["grounded", "surface"] and route.get("position") is Array and route.position.size() == 2:
			draw_arc(map_to_screen(ship_display_point(_selected_ship_id, GRID.pair(route.position))), 12.0, 0.0, TAU, 24, UiTokens.AMBER, 2.0, true)
	if not _body_labels.has("sun_orbit"):
		# Sonnenname wie die Koerpernamen: nur Text (Grossbuchstaben, gedaempft), keine Kapsel.
		var sun_name := DISPLAY.body_name("sun", _bodies.sun).to_upper()
		var sun_at := _sun_caption_baseline()
		draw_string_outline(ThemeDB.fallback_font, sun_at, sun_name, HORIZONTAL_ALIGNMENT_LEFT, -1, UiTokens.FONT_14, 4, UiTokens.INK)
		draw_string(ThemeDB.fallback_font, sun_at, sun_name, HORIZONTAL_ALIGNMENT_LEFT, -1, UiTokens.FONT_14, UiTokens.TEXT_MUTED)
	for id in _location_buttons:
		var dim := location_marker_alpha(String(id))
		var mark := location_marker_color(String(id))
		var station_hex := station_hex_polygon(String(id))
		var is_station := not station_hex.is_empty()
		var point := _location_anchor(String(id))
		if is_station:
			draw_colored_polygon(station_hex, Color(STATION_HEX_COLOR, 0.22 * dim))
			_outline(station_hex, Color(STATION_HEX_COLOR, dim))
		if _catalog_version == 4 or is_station:
			draw_circle(point, 5.0, Color(UiTokens.SURFACE_1, 0.95 * dim), true, -1.0, true)
		else:
			draw_circle(point, 8.0, Color(UiTokens.SURFACE_1, 0.9 * dim), true, -1.0, true)
			draw_arc(point, 8.0, 0.0, TAU, 24, Color(mark, dim), 1.6, true)
		draw_circle(point, 3.0, Color(mark, dim), true, -1.0, true)
		if bool(_locations[id].get("accepted_job", false)):
			# Angenommener Auftrag: Strich mit Auftragszeichen (Strichzeichen "jobs") ueber dem Ort.
			draw_line(point + Vector2(0, -16), point + Vector2(0, -20), Color(UiTokens.TEXT, dim), 2.0)
			_draw_icon("jobs", Rect2(point + Vector2(-9, -38), Vector2(18, 18)), Color(UiTokens.TEXT, dim))
	# Kurslinie ueber den Ortsmarkern (O9 Korrektur 4), Schilder darueber.
	_draw_preview_course()
	_draw_location_labels()
	_draw_presence_marks()
	_draw_home_marker()
	_draw_ship_marks()
	_draw_hostile_marks()
	if _selection_active and _selection_start.distance_to(_selection_end) >= 6.0:
		var box := Rect2(_selection_start, _selection_end - _selection_start).abs()
		draw_rect(box, Color(UiTokens.TEAL, 0.18), true)
		draw_rect(box, UiTokens.TEAL, false, 1.0)


const LABEL_FONT_SIZE := UiTokens.FONT_14

## Anzeigename eines Ortes (aus dem Anzeige-Katalog, vom Aufrufer im Orts-Snapshot mitgegeben). Nie nur ein Buchstabe.
func _location_label_text(id: String) -> String:
	var shown := String(Dictionary(_locations.get(id, {})).get("name", ""))
	if shown.length() <= 1: shown = DISPLAY.location_name(id)
	if _catalog_version == 4 and id == "polisa" and shown == "Polisa": return "Polisar"
	return shown

## Mittelpunkt des Ortsmarkers auf der Leinwand: Sechseck auf der Koerperoberflaeche, sonst der Kartenpunkt des Ortes.
func _location_anchor(id: String) -> Vector2:
	var station_hex := station_hex_polygon(id)
	if not station_hex.is_empty(): return _hex_center(station_hex)
	var body: Dictionary = _body_for_location(id)
	if not body.is_empty() and _world != null:
		return _hex_center(_location_marker_polygon(body))
	if _site_centers.has(id): return _site_centers[id]
	return map_to_screen(location_map_point(id))

## O9 Korrektur 1: JEDER Ort traegt sein Schild (auch in der Uebersicht); nur Orte, die nicht zum Filter passen, haben keins.
func _label_in_overview(_id: String) -> bool:
	return true

## Gueterzeichen eines Ortes (Kennungen aus UiShellIcons, z. B. gut_erz); kommen von der Sternkarte im Orts-Snapshot ("goods").
func location_goods(id: String) -> Array:
	return Array(Dictionary(_locations.get(id, {})).get("goods", []))

## Wichtige Orte (zuerst platziert, Schild immer): gewaehlt, Auftrag, Kursziel, Handel oder Gueter. Uebrige Orte bekommen ihr Schild
## nur, wenn Platz ist (sonst ab LABEL_ZOOM bzw. Name beim Ueberfahren als Tooltip).
func _label_priority(id: String) -> int:
	var data: Dictionary = _locations.get(id, {})
	if bool(data.get("selected", false)) or bool(data.get("course_goal", false)): return 0
	if bool(data.get("accepted_job", false)) or Array(data.get("tags", [])).has("jobs"): return 1
	if not location_goods(id).is_empty() or Array(data.get("tags", [])).has("trade"): return 2
	return 3

## Strecke a-b schneidet das Rechteck (oder ein Ende liegt darin)?
static func _segment_hits_rect(a: Vector2, b: Vector2, rect: Rect2) -> bool:
	if rect.has_point(a) or rect.has_point(b): return true
	var corners := [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]
	for index in 4:
		if Geometry2D.segment_intersects_segment(a, b, corners[index], corners[(index + 1) % 4]) != null: return true
	return false

## Naechster Punkt des Rechtecks zum Punkt p (Andockstelle der Fuehrungslinie).
static func _attach_point(rect: Rect2, p: Vector2) -> Vector2:
	return Vector2(clampf(p.x, rect.position.x, rect.end.x), clampf(p.y, rect.position.y, rect.end.y))

var _labels_cache: Dictionary = {}
## Zaehlt die vollen Schild-Layouts (Pruefer ST4: im Quantumflug nicht je Bild).
var _labels_layouts := 0
const LABELS_BLOCKER_INTERVAL_MSEC := 250
var _labels_static_signature := ""
var _labels_layout_msec := -LABELS_BLOCKER_INTERVAL_MSEC
var _labels_redraw_pending := false

func _on_labels_refresh_due() -> void:
	_labels_redraw_pending = false
	queue_redraw()
var _labels_signature := ""

## I7 (Nachtrag Bjoern 30.11.): Pillen stehen sauber untereinander gestapelt, je Planet ein Stapel. Oben die Pille des Planeten, darunter
## die Pillen seiner Monde und Karten, eingerueckt wie der Systembaum (Planet > Mond > Karte). Die Stapel liegen neben ihrem Planetensystem
## und ueberschneiden sich nie (Seite und Hoehe werden gewaehlt, bis kein Stapel einen anderen schneidet). Nur Anzeige.
const STACK_ROW := 36.0
const STACK_INDENT := 18.0
const STACK_GAP := 12.0
var _body_pills: Array = []
var _stack_rects: Array = []

## Koerper, an dessen Seite der Stapel steht: der Koerper selbst; Stationen teilen den Stapel ihres Planeten (Eldaron > Polisa).
func _stack_root(body_id: String) -> String:
	var body: Dictionary = _bodies.get(body_id, {})
	if String(body.get("kind", "")) == "station" and _bodies.has(String(body.get("parent_id", ""))): return String(body.parent_id)
	return body_id

func _entry_body(id: String) -> String:
	var wanted := String(Dictionary(_locations.get(id, {})).get("body_id", ""))
	if not wanted.is_empty() and _bodies.has(wanted): return wanted
	var surface := _body_for_location(id)
	if not surface.is_empty(): return String(surface.id)
	return "planet" if _bodies.has("planet") else ""

## Zeilen eines Stapels: oben die Pille des Koerpers, darunter eingerueckt die Karten an diesem Koerper (Stationen zaehlen zu ihrem Planeten).
func _emit_stack_rows(body_id: String, _depth: int, entries_by_body: Dictionary, rows: Array) -> void:
	rows.append({"kind": "body", "id": body_id, "depth": 0})
	var here: Array = []
	for key: String in entries_by_body:
		if _stack_root(key) == body_id: here.append_array(entries_by_body[key])
	here.sort()
	for id in here:
		if String(id) != "polisa": rows.append({"kind": "map", "id": String(id), "depth": 1})

## Namensschilder der Karten (id -> {text, rect, visible, goods, anchor, attach, depth}) im Leinwandraum; dazu get_body_pills() fuer die Planeten-
## und Mondpillen und get_stack_rects() fuer die Stapel. Karten, die nicht zum Filter passen, haben keine Pille.
func get_location_labels() -> Dictionary:
	if _world == null: return {}
	var blockers := _stack_blockers()
	var static_signature := str([_camera_zoom, _camera_pan, _view(), size, _filters, _locations.hash(), _bodies.size(), _site_centers.hash()])
	var signature := static_signature + str(blockers)
	if signature == _labels_signature: return _labels_cache
	# ST4: Aendern sich nur die Hindernisse (Schiffsmarken, Sprungblasen im Flug), hoechstens alle LABELS_BLOCKER_INTERVAL_MSEC neu
	# stapeln; ein Nachzeichnen danach holt den letzten Stand nach. Kamera, Filter und Orte wirken sofort.
	var now_msec := Time.get_ticks_msec()
	if static_signature == _labels_static_signature and now_msec - _labels_layout_msec < LABELS_BLOCKER_INTERVAL_MSEC:
		if not _labels_redraw_pending and is_inside_tree():
			_labels_redraw_pending = true
			get_tree().create_timer(LABELS_BLOCKER_INTERVAL_MSEC / 1000.0, true, false, true).timeout.connect(_on_labels_refresh_due)
		return _labels_cache
	_labels_static_signature = static_signature
	_labels_layout_msec = now_msec
	_labels_layouts += 1
	var result := {}
	_body_pills = []
	_stack_rects = []
	var bounds := _view().grow(-4.0)
	if bounds.size.x < 40.0 or bounds.size.y < 40.0 or size.x < 48.0 or size.y < 48.0:
		_labels_cache = {}
		_labels_signature = signature
		return {}
	if _catalog_version == 4:
		_labels_cache = _layout_v4_labels(bounds, blockers)
		_place_remaining_presence_plates(_labels_cache, bounds, blockers)
		_labels_signature = signature
		return _labels_cache
	var entries_by_body := {}
	var groups := {}
	for id in _location_buttons.keys():
		if String(id) == "homebase": continue
		if not location_matches_filters(String(id)): continue
		var body_id := _entry_body(String(id))
		if body_id.is_empty(): continue
		if not entries_by_body.has(body_id): entries_by_body[body_id] = []
		entries_by_body[body_id].append(String(id))
		groups[_stack_root(body_id)] = true
	var group_ids: Array = groups.keys()
	group_ids.sort()
	var placed: Array[Rect2] = []
	var captioned := {}
	for root_id in group_ids:
		var rows: Array = []
		_emit_stack_rows(String(root_id), 0, entries_by_body, rows)
		var sized: Array = []
		var width := 0.0
		var group_bounds := Rect2()
		var first := true
		for row: Dictionary in rows:
			var text := ""
			var pill := Vector2.ZERO
			var body_here := ""
			if String(row.kind) == "body":
				text = DISPLAY.body_name(String(row.id), _bodies[String(row.id)])
				pill = Vector2(ThemeDB.fallback_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, LABEL_FONT_SIZE).x + 24.0, PLATE_HEIGHT)
				body_here = String(row.id)
			else:
				text = _location_label_text(String(row.id))
				var goods: Array = location_goods(String(row.id))
				var icons_width := (GOODS_ICON_SIZE + 2.0) * goods.size() + 4.0 if not goods.is_empty() else UNKNOWN_ICON_SIZE + 6.0
				pill = Vector2(ThemeDB.fallback_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, LABEL_FONT_SIZE).x + 24.0 + icons_width, PLATE_HEIGHT)
				body_here = _entry_body(String(row.id))
			width = maxf(width, float(row.depth) * STACK_INDENT + pill.x)
			sized.append({"row": row, "text": text, "pill": pill})
			if not body_here.is_empty() and _bodies.has(body_here):
				var center := map_to_screen(GRID.pair(_bodies[body_here].position))
				var reach := Rect2(center - Vector2.ONE * 14.0, Vector2.ONE * 28.0)
				group_bounds = reach if first else group_bounds.merge(reach)
				first = false
			if String(row.kind) == "map":
				var anchor_rect := Rect2(_location_anchor(String(row.id)) - Vector2.ONE * 10.0, Vector2.ONE * 20.0)
				group_bounds = anchor_rect if first else group_bounds.merge(anchor_rect)
				first = false
		var height := STACK_ROW * float(sized.size()) - (STACK_ROW - PLATE_HEIGHT)
		# Direkt neben dem Koerper (kleiner fester Abstand), Pille des Koerpers auf Hoehe seiner Mitte; bei Stoerung nur in der Hoehe verschoben.
		var root_center := map_to_screen(GRID.pair(_bodies[String(root_id)].position))
		var root_radius := maxf(12.0, _body_display_radius(_bodies[String(root_id)]) * _pixels_per_unit())
		var horizontal_radius := root_radius
		var stack_size := Vector2(width, height)
		var area := bounds
		var stack := Rect2()
		var fallback := Rect2()
		# I8: Stapel DIREKT neben dem Koerper: Abstand Koerpermitte -> Stapel hoechstens 1,5 x Radius + 16 px. Platz schafft die
		# Anzeige-Spreizung der Monde, nicht ein weites Ausweichen. Frei bleiben fremde Stapel, fremde OM-Sechsecke, Ortsmarker,
		# Schiffsmarken, Warpblasen-Text und Heimat-Schild. Erst wenn eng nichts frei ist, weiter weg (Notweg, Pruefer meldet ihn).
		var near_limit := horizontal_radius * 1.5 + 16.0
		# Durchgaenge: eng mit allen Hindernissen; eng, Ortsmarker-Punkte duerfen unter einer Pille liegen (nur sehr enge Flaechen);
		# weiter weg mit allen Hindernissen; weiter weg ohne Ortsmarker. Schiffsmarke, Warptext, Heimat-Schild bleiben immer frei.
		# I8 (Bjoern: auch 1280 loesen): eng geht auch direkt UNTER oder UEBER dem Koerper (Stapel liegt an, Koerper ueber/unter
		# dem Stapel), wenn seitlich kein Platz ist. Abstand dann der Rand des eigenen OM-Sechsecks.
		var own_hex := maxf(root_radius * ORBIT_HEX_RADIUS_FACTOR, _orbit_hex_minimum_radius(String(root_id)))
		var vertical_gap := maxf(root_radius + STACK_GAP, own_hex + 2.0)
		var near_options: Array[Rect2] = []
		for extra in [0.0, 4.0, 8.0]:
			for step in [0.0, 0.25, -0.25, 0.5, -0.5, 0.75, -0.75, 1.0, -1.0, 1.25, -1.25, 1.5, -1.5, 2.0, -2.0, 2.5, -2.5, 3.0, -3.0, 3.5, -3.5, 4.0, -4.0, 5.0, -5.0]:
				for side in [1, -1]:
					var x: float = (root_center.x + horizontal_radius + STACK_GAP + float(extra)) if side > 0 else (root_center.x - horizontal_radius - STACK_GAP - float(extra) - stack_size.x)
					near_options.append(Rect2(Vector2(x, root_center.y - PLATE_HEIGHT * 0.5 + float(step) * STACK_ROW), stack_size))
		for below in [true, false]:
			var y: float = root_center.y + vertical_gap if below else root_center.y - vertical_gap - stack_size.y
			for share in [0.15, 0.5, 0.85, 0.0, 1.0, 0.3, 0.7]:
				near_options.append(Rect2(Vector2(root_center.x - stack_size.x * float(share), y), stack_size))
		var far_options: Array[Rect2] = []
		for extra in [14.0, 28.0, 48.0, 72.0]:
			for step in [0.0, 0.5, -0.5, 1.0, -1.0, 1.5, -1.5, 2.0, -2.0, 3.0, -3.0, 4.0, -4.0, 5.0, -5.0]:
				for side in [1, -1]:
					var x: float = (root_center.x + horizontal_radius + STACK_GAP + float(extra)) if side > 0 else (root_center.x - horizontal_radius - STACK_GAP - float(extra) - stack_size.x)
					far_options.append(Rect2(Vector2(x, root_center.y - PLATE_HEIGHT * 0.5 + float(step) * STACK_ROW), stack_size))
		fallback = near_options[0]
		for pass_index in 4:
			var near_only := pass_index < 2
			var with_markers := pass_index % 2 == 0
			for option: Rect2 in (near_options if near_only else far_options):
				if near_only and _rect_gap(option, root_center) > near_limit: continue
				if not _stack_option_free(option, String(root_id), area, placed, blockers, with_markers): continue
				# Eng: erste freie Stelle (Reihenfolge = Vorrang). Weiter weg: die naechste freie Stelle ueberhaupt.
				if not stack.has_area() or (not near_only and _rect_gap(option, root_center) < _rect_gap(stack, root_center)): stack = option
				if near_only: break
			if stack.has_area(): break
		if not stack.has_area():
			stack = fallback
			stack.position.x = clampf(stack.position.x, area.position.x, maxf(area.end.x - stack_size.x, area.position.x))
			stack.position.y = clampf(stack.position.y, area.position.y, maxf(area.end.y - stack_size.y, area.position.y))
		placed.append(stack)
		_stack_rects.append(stack)
		for index in sized.size():
			var item: Dictionary = sized[index]
			var row: Dictionary = item.row
			var rect := Rect2(stack.position + Vector2(float(row.depth) * STACK_INDENT, STACK_ROW * float(index)), item.pill)
			if String(row.kind) == "body":
				captioned[String(row.id)] = true
				_body_pills.append({"id": String(row.id), "text": String(item.text), "rect": rect, "depth": int(row.depth), "anchor": map_to_screen(GRID.pair(_bodies[String(row.id)].position))})
			else:
				var id := String(row.id)
				var goods: Array = location_goods(id)
				var anchor := _location_anchor(id)
				result[id] = {"text": String(item.text), "rect": rect, "visible": true, "goods": goods, "unknown_goods": goods.is_empty(), "anchor": anchor, "attach": _attach_point(rect, anchor), "priority": _label_priority(id), "depth": int(row.depth), "stack": stack}
	_place_station_label(bounds, placed, blockers, result)
	for id in _location_buttons.keys():
		if result.has(String(id)) or String(id) == "homebase": continue
		var hidden := Rect2(_location_anchor(String(id)), Vector2(PLATE_HEIGHT, PLATE_HEIGHT))
		var hidden_goods: Array = location_goods(String(id))
		result[String(id)] = {"text": _location_label_text(String(id)), "rect": hidden, "visible": false, "goods": hidden_goods, "unknown_goods": hidden_goods.is_empty(), "anchor": _location_anchor(String(id)), "attach": _location_anchor(String(id)), "priority": _label_priority(String(id)), "depth": 0}
	# Der Koerpername steht in der Pille; die frei schwebende Beschriftung am Koerper entfaellt dort.
	for orbit_id in _body_labels:
		var caption: Label = _body_labels[orbit_id]
		caption.visible = not captioned.has(String(Dictionary(_orbits.get(orbit_id, {})).get("body_id", "")))
	_place_remaining_presence_plates(result, bounds, blockers)
	_labels_cache = result
	_labels_signature = signature
	return result

## In V4 bekommen alle Himmelskoerper dasselbe Schild. Ortsnamen werden einzeln
## beim tatsaechlichen Kartenpunkt platziert, damit mehrere Karten keine langen Stapel erzwingen.
func _layout_v4_labels(bounds: Rect2, blockers: Dictionary) -> Dictionary:
	var result := {}
	var placed: Array[Rect2] = []
	var deferred: Array[Dictionary] = []
	for orbit_id: String in _orbits:
		var caption: Label = _body_labels[orbit_id]
		caption.hide()
		var body_id := String(_orbits[orbit_id].body_id)
		var hex := orbit_hex_polygon(orbit_id)
		var anchor := _hex_center(hex)
		var text := caption.text
		var extent := _v4_pill_size(text, 0.0)
		var owner := _polygon_bounds(hex)
		var pill := {"id":body_id, "text":text, "rect":Rect2(), "depth":0, "anchor":anchor}
		for gap in [8.0, 16.0, 24.0]:
			var below := Rect2(Vector2(anchor.x - extent.x * 0.5, owner.end.y + gap), extent)
			if _stack_option_free(below, "", bounds, placed, blockers, true):
				pill.rect = below
				placed.append(below)
				_body_pills.append(pill)
				break
		if not pill.rect.has_area():
			deferred.append({"pill":pill, "extent":extent, "owner":owner})
	_place_v4_featured_labels(bounds, placed, blockers, result)
	# Erst die mittigen Positionen reservieren, damit ein Ausweichschild
	# keinem anderen Koerper den Platz unter seiner Hexspitze nimmt.
	for entry: Dictionary in deferred:
		var pill: Dictionary = entry.pill
		var rect := _v4_adjacent_rect(pill.anchor, entry.extent, entry.owner, bounds, placed, blockers, false)
		if not rect.has_area(): continue
		pill.rect = rect
		placed.append(rect)
		_body_pills.append(pill)

	var ids := _location_buttons.keys()
	ids.sort_custom(func(a, b):
		var first := _label_priority(String(a))
		var second := _label_priority(String(b))
		return String(a) < String(b) if first == second else first < second)
	for value in ids:
		var id := String(value)
		if id == "homebase" or id == "polisa" or result.has(id): continue
		result[id] = _layout_v4_site_label(id, bounds, placed, blockers)
	_stack_rects.assign(placed)
	return result


func _place_v4_featured_labels(bounds: Rect2, placed: Array[Rect2], blockers: Dictionary, result: Dictionary) -> void:
	_place_station_label(bounds, placed, blockers, result)
	for id in ["satellite_crash", "trade_outpost"]:
		if _location_buttons.has(id):
			result[id] = _layout_v4_site_label(id, bounds, placed, blockers)


## Lage-Plakette (EINSATZ_RUECKWEG_STERNKARTE_2026_12_05): hoechstens PRESENCE_PLATE_MAX breit; Text mit Truppnamen, wenn er passt,
## sonst die Zaehlzeile, notfalls gekuerzt.
const PRESENCE_PLATE_MAX := 280.0
const PRESENCE_PLATE_PAD := 34.0
func _presence_plate_text(presence: Dictionary) -> String:
	var room := PRESENCE_PLATE_MAX - PRESENCE_PLATE_PAD
	for candidate: String in [String(presence.get("plate", "")), String(presence.get("line", ""))]:
		if candidate.is_empty(): continue
		if ThemeDB.fallback_font.get_string_size(candidate, HORIZONTAL_ALIGNMENT_LEFT, -1, LABEL_FONT_SIZE).x <= room: return candidate
	var text := String(presence.get("line", ""))
	while text.length() > 1 and ThemeDB.fallback_font.get_string_size(text + "…", HORIZONTAL_ALIGNMENT_LEFT, -1, LABEL_FONT_SIZE).x > room:
		text = text.substr(0, text.length() - 1)
	return text.strip_edges() + "…" if not text.is_empty() else ""

## Platz fuer die Plakette in der Schildanordnung: unter dem Ortsschild, sonst darueber, sonst unter/neben dem Marker. Traegt sie
## in label (presence_rect, presence_text) und placed ein; findet sich kein freier Platz, bleibt nur der Ring.
func _place_presence_plate(id: String, label: Dictionary, bounds: Rect2, placed: Array[Rect2], blockers: Dictionary) -> void:
	var presence: Dictionary = Dictionary(Dictionary(_locations.get(id, {})).get("presence", {}))
	if presence.is_empty(): return
	var text := _presence_plate_text(presence)
	if text.is_empty(): return
	var extent := Vector2(ThemeDB.fallback_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, LABEL_FONT_SIZE).x + PRESENCE_PLATE_PAD, PLATE_HEIGHT)
	var anchor := _location_anchor(id)
	var candidates: Array[Rect2] = []
	var label_rect: Rect2 = label.get("rect", Rect2())
	if bool(label.get("visible", false)) and label_rect.has_area():
		for gap in [8.0, 12.0]:
			candidates.append(Rect2(Vector2(label_rect.position.x, label_rect.end.y + gap), extent))
			candidates.append(Rect2(Vector2(label_rect.position.x, label_rect.position.y - gap - extent.y), extent))
	for gap in [16.0, 24.0]:
		candidates.append(Rect2(anchor + Vector2(-extent.x * 0.5, gap), extent))
	var chosen := Rect2()
	for candidate: Rect2 in candidates:
		if _stack_option_free(candidate, "", bounds, placed, blockers, false):
			chosen = candidate
			break
	if not chosen.has_area():
		chosen = _v4_adjacent_rect(anchor, extent, Rect2(anchor - Vector2.ONE * 8.0, Vector2.ONE * 16.0), bounds, placed, blockers, false)
	if not chosen.has_area(): return
	placed.append(chosen)
	label["presence_rect"] = chosen
	label["presence_text"] = text

## Plaketten fuer Orte, deren Schild nicht ueber _layout_v4_site_label entstand (V2-Stapel, Polisa, verborgene Schilder).
func _place_remaining_presence_plates(result: Dictionary, bounds: Rect2, blockers: Dictionary) -> void:
	var placed: Array[Rect2] = []
	for rect: Rect2 in _stack_rects: placed.append(rect)
	for pill: Dictionary in _body_pills:
		if Rect2(pill.get("rect", Rect2())).has_area(): placed.append(pill.rect)
	for id: Variant in result:
		var entry: Dictionary = result[id]
		if bool(entry.get("visible", false)) and Rect2(entry.get("rect", Rect2())).has_area(): placed.append(entry.rect)
	var ids: Array = result.keys()
	ids.sort()
	for id: Variant in ids:
		var entry: Dictionary = result[id]
		if Rect2(entry.get("presence_rect", Rect2())).has_area(): continue
		var before := placed.size()
		_place_presence_plate(String(id), entry, bounds, placed, blockers)
		if placed.size() > before: _stack_rects.append(placed[placed.size() - 1])

func _layout_v4_site_label(id: String, bounds: Rect2, placed: Array[Rect2], blockers: Dictionary) -> Dictionary:
	var anchor := _location_anchor(id)
	var text := _location_label_text(id)
	var goods := location_goods(id)
	var icons_width := (GOODS_ICON_SIZE + 2.0) * goods.size() + 4.0 if not goods.is_empty() else UNKNOWN_ICON_SIZE + 6.0
	var rect := Rect2()
	if location_matches_filters(id):
		var owner_bounds := Rect2(anchor - Vector2.ONE * 8.0, Vector2.ONE * 16.0)
		var body: Dictionary = _body_for_location(id)
		if not body.is_empty():
			var hex := orbit_hex_polygon(String(body.orbit_id))
			if not hex.is_empty(): owner_bounds = _polygon_bounds(hex)
		rect = _v4_adjacent_rect(anchor, _v4_pill_size(text, icons_width), owner_bounds, bounds, placed, blockers, true)
	if rect.has_area(): placed.append(rect)
	var label := {"text":text, "rect":rect, "visible":rect.has_area(), "goods":goods, "unknown_goods":goods.is_empty(),
		"anchor":anchor, "attach":_attach_point(rect, anchor) if rect.has_area() else anchor, "priority":_label_priority(id), "depth":1}
	# Lage-Plakette direkt mit dem Schild reservieren, damit spaeter platzierte Schilder nicht darunter landen.
	if rect.has_area(): _place_presence_plate(id, label, bounds, placed, blockers)
	return label


func _v4_pill_size(text: String, icons_width: float) -> Vector2:
	var width := ThemeDB.fallback_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, LABEL_FONT_SIZE).x
	return Vector2(width + 24.0 + icons_width, 26.0 if _view().size.y < 300.0 else PLATE_HEIGHT)


func _polygon_bounds(polygon: PackedVector2Array) -> Rect2:
	var rect := Rect2(polygon[0], Vector2.ZERO)
	for point in polygon: rect = rect.expand(point)
	return rect


func _v4_adjacent_rect(anchor: Vector2, extent: Vector2, owner: Rect2, bounds: Rect2, placed: Array[Rect2], blockers: Dictionary, side_first: bool) -> Rect2:
	if not bounds.intersects(owner, true): return Rect2()
	var directions := [Vector2.RIGHT, Vector2.LEFT, Vector2.DOWN, Vector2.UP] if side_first else [Vector2.DOWN, Vector2.RIGHT, Vector2.LEFT, Vector2.UP]
	for gap in [8.0, 16.0, 28.0, 44.0, 68.0, 96.0]:
		for slide in [0.0, 8.0, -8.0, 12.0, -12.0, 16.0, -16.0, 24.0, -24.0, 32.0, -32.0, 52.0, -52.0, 76.0, -76.0]:
			for direction: Vector2 in directions:
				var pos := anchor - extent * 0.5
				if direction.x != 0.0:
					pos.x = owner.end.x + gap if direction.x > 0 else owner.position.x - gap - extent.x
					pos.y += slide
				else:
					pos.x += slide
					pos.y = owner.end.y + gap if direction.y > 0 else owner.position.y - gap - extent.y
				var candidate := Rect2(pos, extent)
				if _stack_option_free(candidate, "", bounds, placed, blockers, true):
					return candidate
	return Rect2()


func _place_station_label(bounds: Rect2, placed: Array[Rect2], blockers: Dictionary, result: Dictionary) -> void:
	# Polisa ist ein eigenes angedocktes Stationsfeld: sein Schild steht rechts
	# vom Feld und behaelt die vorhandene Verbindungslinie zum Ortsmarker.
	var polisa_hex := station_hex_polygon("polisa")
	if not polisa_hex.is_empty() and location_matches_filters("polisa"):
		var anchor := _hex_center(polisa_hex)
		var text := _location_label_text("polisa")
		var goods: Array = location_goods("polisa")
		var icons_width := (GOODS_ICON_SIZE + 2.0) * goods.size() + 4.0 if not goods.is_empty() else UNKNOWN_ICON_SIZE + 6.0
		var pill_size := _v4_pill_size(text, icons_width) if _catalog_version == 4 else Vector2(
			ThemeDB.fallback_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, LABEL_FONT_SIZE).x + 24.0 + icons_width, PLATE_HEIGHT)
		var right_edge := polisa_hex[0].x
		var position := Vector2(right_edge + STACK_GAP, anchor.y - PLATE_HEIGHT * 0.5)
		position.x = clampf(position.x, bounds.position.x, maxf(bounds.end.x - pill_size.x, bounds.position.x))
		var chosen := Rect2(position, pill_size)
		if _catalog_version == 4:
			chosen = _v4_adjacent_rect(anchor, pill_size, _polygon_bounds(polisa_hex), bounds, placed, blockers, true)
			if not chosen.has_area(): return
		else:
			for step in [0.0, 1.0, -1.0, 2.0, -2.0, 3.0, -3.0, 4.0, -4.0]:
				var candidate := Rect2(position + Vector2(0, float(step) * STACK_ROW), pill_size)
				if _stack_option_free(candidate, _stack_root(_entry_body("polisa")), bounds, placed, blockers, true):
					chosen = candidate
					break
			chosen.position.y = clampf(chosen.position.y, bounds.position.y, maxf(bounds.end.y - pill_size.y, bounds.position.y))
		placed.append(chosen)
		_stack_rects.append(chosen)
		result["polisa"] = {"text":text, "rect":chosen, "visible":true, "goods":goods, "unknown_goods":goods.is_empty(),
			"anchor":anchor, "attach":_attach_point(chosen, anchor), "priority":_label_priority("polisa"), "depth":1, "stack":chosen}


## Ist die Stelle fuer einen Stapel frei? In der freien Flaeche, kein fremdes OM-Sechseck, kein anderer Stapel (6 px Luft),
## keine Schiffsmarke/Warptext/Heimat-Schild, auf Wunsch kein Ortsmarker.
func _stack_option_free(option: Rect2, root_id: String, area: Rect2, placed: Array[Rect2], blockers: Dictionary, with_markers: bool) -> bool:
	if not area.encloses(option) or _hex_clash(option, root_id): return false
	for other in placed:
		if option.grow(6.0).intersects(other): return false
	for blocker: Rect2 in blockers.hard:
		if option.intersects(blocker): return false
	if with_markers:
		for blocker: Rect2 in blockers.markers:
			if option.intersects(blocker): return false
	return true

## Abstand Punkt -> Rechteck (0, wenn der Punkt darin liegt).
static func _rect_gap(rect: Rect2, point: Vector2) -> float:
	return Vector2(maxf(maxf(rect.position.x - point.x, point.x - rect.end.x), 0.0), maxf(maxf(rect.position.y - point.y, point.y - rect.end.y), 0.0)).length()

## Flaechen, die kein Pillen-Stapel deckt: "hard" = Schiffsmarken, Warpblasen-Text, Heimat-Schild (immer frei); "markers" = jeder
## Ortsmarker-Punkt (16 x 16), frei, solange es eng irgendwo geht.
func _stack_blockers() -> Dictionary:
	var hard: Array[Rect2] = []
	for base: Dictionary in _ship_mark_centers():
		hard.append(Rect2(Vector2(base.center) - Vector2.ONE * SHIP_MARK_HALF, Vector2.ONE * SHIP_MARK_HALF * 2.0))
	for bubble: Dictionary in get_warp_bubbles():
		hard.append(Rect2(bubble.plate))
	var home := get_home_marker_rect()
	if home.has_area(): hard.append(home)
	if _catalog_version == 4 and _bodies.has("sun"):
		if is_instance_valid(_recenter) and _recenter.visible:
			hard.append(_recenter.get_rect().grow(4.0))
		var sun_center := map_to_screen(GRID.pair(_bodies.sun.position))
		var sun_radius := float(_bodies.sun.radius) * _pixels_per_unit()
		hard.append(Rect2(sun_center - Vector2.ONE * sun_radius, Vector2.ONE * (sun_radius * 2.0)))
		var name := DISPLAY.body_name("sun", _bodies.sun).to_upper()
		var extent := ThemeDB.fallback_font.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, UiTokens.FONT_14)
		hard.append(Rect2(_sun_caption_baseline() - Vector2(0, extent.y), extent).grow(4.0))
	var markers: Array[Rect2] = []
	for id in _location_buttons:
		if String(id) == "homebase": continue
		markers.append(Rect2(_location_anchor(String(id)) - Vector2.ONE * 8.0, Vector2.ONE * 16.0))
	return {"hard": hard, "markers": markers}

## Schneidet das Rechteck das grosse OM-Sechseck eines anderen Koerpers (als Kreis genaehert)? Der eigene Koerper und seine Stationen zaehlen nicht.
func _hex_clash(rect: Rect2, own_root: String) -> bool:
	for orbit_id: String in _orbits:
		var body_id := String(Dictionary(_orbits[orbit_id]).get("body_id", ""))
		if body_id.is_empty() or _stack_root(body_id) == own_root or not _bodies.has(body_id): continue
		var polygon := orbit_hex_polygon(orbit_id)
		if polygon.is_empty(): continue
		var center := (polygon[0] + polygon[3]) * 0.5
		var radius := polygon[0].distance_to(center)
		var nearest := Vector2(clampf(center.x, rect.position.x, rect.end.x), clampf(center.y, rect.position.y, rect.end.y))
		if nearest.distance_to(center) < radius: return true
	return false

## Pillen der Planeten und Monde (Pruefer, Zeichnen): [{id, text, rect, depth, anchor}]
func get_body_pills() -> Array:
	get_location_labels()
	return _body_pills

## Rechtecke der Stapel (je Planetensystem eines); sie schneiden sich nie.
func get_stack_rects() -> Array:
	get_location_labels()
	return _stack_rects

## I4: Karte (Welt), deren sichtbares Namensschild diesen Leinwandpunkt deckt ("" sonst).
func plate_at(point: Vector2) -> String:
	var labels := get_location_labels()
	var ids: Array = labels.keys()
	ids.sort()
	for id in ids:
		var entry: Dictionary = labels[id]
		if bool(entry.visible) and Rect2(entry.rect).has_point(point): return String(id)
	return ""

## Rechtecke der Ortsmarker (34 x 34) im Leinwandraum.
func marker_rects() -> Array[Rect2]:
	var result: Array[Rect2] = []
	for id in _location_buttons:
		result.append(Rect2(_location_anchor(String(id)) - Vector2(17, 17), Vector2(34, 34)))
	return result

## O9 Korrektur 4: Koerpernamen weichen Ortsmarkern aus (unter, ueber, links, rechts vom Koerper; sonst weiter weg), damit
## kein Marker sie ueberdeckt. Ortsschilder und Fuehrungslinien behandeln die Namen danach als Hindernis.
func _dodge_body_captions() -> void:
	var markers := marker_rects()
	var taken: Array[Rect2] = []
	for id in _body_labels:
		var label: Label = _body_labels[id]
		if not _orbits.has(id): continue
		var body: Dictionary = _bodies.get(_orbits[id].body_id, {})
		if body.is_empty(): continue
		var center := map_to_screen(GRID.pair(body.position))
		var radius: float = maxf(_body_display_radius(body) * _pixels_per_unit(), 8.0)
		var current := Rect2(label.position, label.size)
		var candidates: Array[Rect2] = [current]
		for distance in [radius + 22.0, radius + 44.0, radius + 70.0]:
			for direction in [Vector2.DOWN, Vector2.UP, Vector2.LEFT, Vector2.RIGHT]:
				candidates.append(Rect2(center + direction * distance - label.size * 0.5, label.size))
		for candidate in candidates:
			var free := true
			for marker in markers:
				if candidate.grow(2.0).intersects(marker): free = false; break
			if free:
				for other in taken:
					if candidate.intersects(other): free = false; break
			if free:
				current = candidate
				break
		label.position = current.position
		taken.append(current)

## Flaechen, die kein Ortsschild ueberdecken darf: jeder Ortsmarker (34 x 34) und jeder Himmelskoerper (Kreis, mindestens 12 px Radius).
func label_obstacles() -> Array[Rect2]:
	var result: Array[Rect2] = []
	for id in _location_buttons:
		result.append(Rect2(_location_anchor(String(id)) - Vector2(17, 17), Vector2(34, 34)))
	for body: Dictionary in _bodies.values():
		var radius := maxf(12.0, _body_display_radius(body) * _pixels_per_unit())
		var center := map_to_screen(GRID.pair(body.position))
		result.append(Rect2(center - Vector2.ONE * radius, Vector2.ONE * radius * 2.0))
	return result

var _plate_boxes: Dictionary = {}

## Kapsel-Grund der Schilder: SURFACE_1 92 %, Rand 1 px, voll gerundet (halbe Hoehe).
func _plate_box(edge: Color) -> StyleBoxFlat:
	var key := edge.to_html()
	if not _plate_boxes.has(key):
		_plate_boxes[key] = TacticalUITheme.new_box(Color(UiTokens.SURFACE_1, 0.92), edge, 1, Vector4.ZERO, int(PLATE_HEIGHT * 0.5))
	return _plate_boxes[key]

## Deckkraft eines Ortsmarkers: 1, gefilterte Orte 0,25 (bleiben als Kontext sichtbar).
func location_marker_alpha(id: String) -> float:
	return 1.0 if location_matches_filters(id) else 0.25

## Markerfarbe eines Ortes: Amber nur am gewaehlten Ort und am Kursziel, sonst TEXT_MUTED.
func location_marker_color(id: String) -> Color:
	var data: Dictionary = _locations.get(id, {})
	return UiTokens.AMBER if bool(data.get("selected", false)) or bool(data.get("course_goal", false)) else UiTokens.TEXT_MUTED

## Randfarbe eines Ortsschilds: Amber nur am gewaehlten Ort und am Kursziel, sonst LINE.
func label_edge_color(id: String) -> Color:
	var data: Dictionary = _locations.get(id, {})
	return UiTokens.AMBER if bool(data.get("selected", false)) or bool(data.get("course_goal", false)) else UiTokens.LINE


func _draw_location_labels() -> void:
	var labels := get_location_labels()
	for pill: Dictionary in _body_pills:
		# Pille des Planeten/Mondes: oben im Stapel, duenne Linie zum Koerper.
		var pill_rect: Rect2 = pill.rect
		var pill_anchor: Vector2 = pill.anchor
		var attach := _attach_point(pill_rect, pill_anchor)
		if _catalog_version == 4:
			var hex := orbit_hex_polygon(String(_bodies[pill.id].orbit_id))
			for edge in hex.size():
				var intersection: Variant = Geometry2D.segment_intersects_segment(pill_anchor, attach, hex[edge], hex[(edge + 1) % hex.size()])
				if intersection != null:
					pill_anchor = intersection
					break
		draw_line(pill_anchor, attach, Color(UiTokens.TEXT_MUTED, 0.5), 1.0, true)
		draw_style_box(_plate_box(UiTokens.LINE), pill_rect)
		draw_string(ThemeDB.fallback_font, Vector2(pill_rect.position.x + 12.0, pill_rect.get_center().y + 5.0), String(pill.text), HORIZONTAL_ALIGNMENT_LEFT, -1, LABEL_FONT_SIZE, UiTokens.TEXT_MUTED)
	for id in labels:
		var entry: Dictionary = labels[id]
		if not bool(entry.visible): continue
		var rect: Rect2 = entry.rect
		var edge := label_edge_color(String(id))
		# Fuehrungslinie vom Marker zur naechsten Schildkante.
		var anchor: Vector2 = entry.anchor
		var attach: Vector2 = entry.attach
		# O9 Korrektur 3: Fuehrungslinie sichtbar (1,5 px, TEXT_MUTED 70 %) mit Ankerpunkt am Marker.
		var line_color := Color(UiTokens.TEXT_MUTED, 0.7) if edge != UiTokens.AMBER else Color(UiTokens.AMBER, 0.85)
		# Im erweiterten System bleiben Ortsnamen auch bei groesserem Abstand mit ihrem Kartenpunkt verbunden.
		if _catalog_version == 4 or String(id) == "polisa" or anchor.distance_to(attach) <= 48.0:
			draw_line(anchor, attach, line_color, 1.5, true)
			draw_circle(anchor, 3.0, line_color, true, -1.0, true)
		draw_style_box(_plate_box(edge), rect)
		var x := rect.position.x + 12.0
		for good in Array(entry.goods):
			_draw_icon(String(good), Rect2(Vector2(x, rect.position.y + (rect.size.y - GOODS_ICON_SIZE) * 0.5), Vector2.ONE * GOODS_ICON_SIZE), UiTokens.TEXT)
			x += GOODS_ICON_SIZE + 2.0
		if not Array(entry.goods).is_empty(): x += 4.0
		else:
			_draw_icon("gut_unbekannt", Rect2(Vector2(x, rect.position.y + (rect.size.y - UNKNOWN_ICON_SIZE) * 0.5), Vector2.ONE * UNKNOWN_ICON_SIZE), Color(UiTokens.TEXT_MUTED, 0.6))
			x += UNKNOWN_ICON_SIZE + 6.0
		draw_string(ThemeDB.fallback_font, Vector2(x, rect.get_center().y + 5.0), String(entry.text), HORIZONTAL_ALIGNMENT_LEFT, -1, LABEL_FONT_SIZE, UiTokens.TEXT)


## Lage eigener Kraefte (EINSATZ_RUECKWEG_STERNKARTE_2026_12_05): gruener Ring am Ortsmarker und die Plakette mit der Lage
## (z. B. "Einsatz läuft · FT1 · 1 Schiff") an ihrem Platz aus der Schildanordnung (get_location_labels: presence_rect/_text).
## Ohne freien Platz bleibt nur der Ring. Liest nur "presence" des Orts-Snapshots.
func _draw_presence_marks() -> void:
	var labels := get_location_labels()
	var font: Font = ThemeDB.fallback_font
	for id in _location_buttons:
		var presence: Dictionary = Dictionary(Dictionary(_locations.get(id, {})).get("presence", {}))
		if presence.is_empty(): continue
		var point := _location_anchor(String(id))
		draw_arc(point, 11.0, 0.0, TAU, 32, UiTokens.GREEN, 2.0, true)
		var label: Dictionary = Dictionary(labels.get(id, {}))
		var pill: Rect2 = label.get("presence_rect", Rect2())
		var text := String(label.get("presence_text", ""))
		if not pill.has_area() or text.is_empty(): continue
		draw_style_box(_plate_box(UiTokens.GREEN), pill)
		draw_circle(Vector2(pill.position.x + 14.0, pill.get_center().y), 4.0, UiTokens.GREEN, true, -1.0, true)
		draw_string(font, Vector2(pill.position.x + 24.0, pill.get_center().y + 5.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, LABEL_FONT_SIZE, UiTokens.TEXT)


## Strichzeichen aus UiShellIcons in Farbe color zeichnen (fehlt die Datei, wird nichts gezeichnet).
func _draw_icon(icon_id: String, rect: Rect2, color: Color) -> void:
	var texture: Texture2D = ICONS.get_icon(icon_id)
	if texture != null: draw_texture_rect(texture, rect, false, color)


## Kurslinie (gestrichelt, amber) vom Schiff zum Ziel; waechst mit _preview_reveal. Pfeil und Zielring erst, wenn sie ganz steht.
func _draw_preview_course() -> void:
	if _preview_points.size() < 2: return
	var line := PackedVector2Array()
	var shown := clampi(int(ceil(_preview_reveal * float(_preview_points.size() - 1))), 1, _preview_points.size() - 1)
	for index in range(shown + 1): line.append(map_to_screen(_preview_points[index]))
	var gold := UiTokens.AMBER
	var complete := shown >= _preview_points.size() - 1
	var end := line[line.size() - 1]
	if complete:
		# O9 Korrektur 4: Linie endet am Rand der Zielmarke; davor die gefuellte Pfeilspitze (14 px).
		var stop := 30.0
		while line.size() > 2 and line[line.size() - 2].distance_to(end) < stop: line.remove_at(line.size() - 1)
		var last := line[line.size() - 2]
		line[line.size() - 1] = end + (last - end).normalized() * stop
	_draw_dashed(line, gold, 3.0, 10.0, 6.0)
	if not complete: return
	# Zielmarke (O9 Korrektur 2): Amber-Sechseck 32 px mit Ring, klar erkennbar.
	var hexagon := PackedVector2Array()
	for corner in 7: hexagon.append(end + Vector2.from_angle(PI / 6.0 + float(corner) * PI / 3.0) * 16.0)
	draw_colored_polygon(hexagon.slice(0, 6), Color(UiTokens.AMBER, 0.15))
	draw_polyline(hexagon, gold, 2.0, true)
	draw_arc(end, 6.0, 0.0, TAU, 20, gold, 2.0, true)
	var tangent := (end - line[line.size() - 1]).normalized()
	var side := tangent.orthogonal()
	# Pfeilspitze 14 px, Spitze am Sechseckrand.
	var tip := end - tangent * 16.0
	draw_colored_polygon(PackedVector2Array([tip, tip - tangent * 14.0 + side * 7.0, tip - tangent * 14.0 - side * 7.0]), gold)


## Gestrichelte Linie entlang eines Polygonzugs (Strich dash, Luecke gap, in Pixeln).
func _draw_dashed(line: PackedVector2Array, color: Color, width: float, dash: float, gap: float) -> void:
	var drawing := true
	var left := dash
	for index in range(line.size() - 1):
		var a := line[index]
		var b := line[index + 1]
		var length := a.distance_to(b)
		var done := 0.0
		while done < length - 0.001:
			var step := minf(left, length - done)
			var p := a.lerp(b, done / length)
			var q := a.lerp(b, (done + step) / length)
			if drawing: draw_line(p, q, color, width, true)
			done += step
			left -= step
			if left <= 0.001:
				drawing = not drawing
				left = dash if drawing else gap


## Reichweitenring: sehr schwach gefuellte Flaeche (TEAL 6 %) mit durchgezogenem Rand (die Bahnen bleiben duenn), waechst mit der
## Kurslinie; "Reichweite" liegt bei 45 Grad oben rechts am Ring an.
func _draw_reach_ring() -> void:
	if _reach_radius <= 0.0: return
	var grow := lerpf(0.85, 1.0, _preview_reveal)
	var points := PackedVector2Array()
	for index in range(96):
		var angle := TAU * float(index) / 96.0
		points.append(map_to_screen(_reach_center + Vector2.from_angle(angle) * _reach_radius * grow / GRID.EXTENT))
	draw_colored_polygon(points, Color(UiTokens.TEAL, 0.06))
	var closed := points.duplicate()
	closed.append(points[0])
	draw_polyline(closed, Color(UiTokens.TEAL, 0.85), 1.5, true)
	# O9 Korrektur 2: "Reichweite" waagerecht, aussen am Ring oben rechts (Punkt bei -45 Grad).
	var anchor := map_to_screen(_reach_center + Vector2.from_angle(-PI * 0.25) * _reach_radius * grow / GRID.EXTENT)
	# Direkt am Ring (Abstand hoechstens 8 px).
	draw_string(ThemeDB.fallback_font, anchor + Vector2(5.0, -3.0), "Reichweite", HORIZONTAL_ALIGNMENT_LEFT, -1, UiTokens.FONT_14, UiTokens.TEAL)


## Rechteck des Auftragsmarkers ("!" mit Strich ueber dem Ort), im Leinwandraum. Leer, wenn der Ort keinen angenommenen Auftrag hat.
func get_job_marker_rect(id: String) -> Rect2:
	if not bool(Dictionary(_locations.get(id, {})).get("accepted_job", false)):
		return Rect2()
	var body: Dictionary = _body_for_location(id)
	if body.is_empty() or _world == null:
		return Rect2()
	var point := _hex_center(_location_marker_polygon(body))
	return Rect2(point + Vector2(-9, -38), Vector2(18, 22))


## Rechteck des Heimat-Markers (Haus + "Heimatbasis") im Leinwandraum. Er haengt nur am Himmelskoerper der Heimat (surface_location_id
## "homebase"), nicht an Auswahl, Zoom oder Auftrag. Platz: links vom Koerper; trifft das den Auftragsmarker eines Ortes, rechts, dann unten.
func home_marker_label() -> String:
	return "Basis" if _catalog_version == 4 else HOME_LABEL

func get_home_marker_rect() -> Rect2:
	var body: Dictionary = _body_for_location("homebase")
	if body.is_empty() or _world == null:
		return Rect2()
	var polygon := _location_marker_polygon(body)
	var center := _hex_center(polygon)
	var radius := 0.0
	for point in polygon:
		radius = maxf(radius, point.distance_to(center))
	var text_size := ThemeDB.fallback_font.get_string_size(home_marker_label(), HORIZONTAL_ALIGNMENT_LEFT, -1, HOME_FONT_SIZE)
	var plate := Vector2(30.0 + text_size.x + 14.0, PLATE_HEIGHT)
	var gap := radius + 8.0
	var candidates: Array[Rect2] = [
		Rect2(center + Vector2(-gap - plate.x, -plate.y * 0.5), plate),
		Rect2(center + Vector2(gap, -plate.y * 0.5), plate),
		Rect2(center + Vector2(-plate.x * 0.5, gap), plate),
	]
	var jobs: Array[Rect2] = []
	for id in _locations:
		var job_rect := get_job_marker_rect(String(id))
		if job_rect.has_area():
			jobs.append(job_rect)
	for candidate in candidates:
		var free := true
		for job_rect in jobs:
			if candidate.intersects(job_rect):
				free = false
		if free and Rect2(Vector2.ZERO, size).encloses(candidate):
			return candidate
	return candidates[0]


func _draw_home_marker() -> void:
	var rect := get_home_marker_rect()
	if not rect.has_area():
		return
	_home_marker_draws += 1
	if _catalog_version == 4:
		var anchor := _location_anchor("homebase")
		draw_line(anchor, _attach_point(rect, anchor), Color(UiTokens.TEXT_MUTED, 0.7), 1.0, true)
		draw_circle(anchor, 3.5, UiTokens.TEXT_MUTED)
	# O9 Korrektur 2: Heimat-Schild wie die Ortsschilder (Kapsel, Rand LINE), Haus-Zeichen gedaempft, nicht amber.
	draw_style_box(_plate_box(UiTokens.LINE), rect)
	_draw_icon("base", Rect2(rect.position + Vector2(7.0, (rect.size.y - 18.0) * 0.5), Vector2(18, 18)), UiTokens.TEXT_MUTED)
	draw_string(ThemeDB.fallback_font, rect.position + Vector2(30.0, 19.0), home_marker_label(), HORIZONTAL_ALIGNMENT_LEFT, -1, HOME_FONT_SIZE, UiTokens.TEXT)


## I3: Der OM-Marker liegt gross und halbdurchsichtig als Sechseck um den Koerper (Klick auf den Koerper = Klick auf den Marker).
const ORBIT_HEX_RADIUS_FACTOR := 1.6
const ORBIT_HEX_MIN_RADIUS_PX := 22.0

func _v4_hex_scale() -> float:
	return clampf(_view().size.x / 1100.0, 0.42, 1.0) if _catalog_version == 4 else 1.0


func _orbit_hex_minimum_radius(body_id: String) -> float:
	if ENLARGED_BODY_SCALES.has(body_id):
		return 38.0 * _v4_hex_scale() if _catalog_version == 4 else ENLARGED_ORBIT_HEX_MIN_PX
	return maxf(15.0, ORBIT_HEX_MIN_RADIUS_PX * _v4_hex_scale())


## Sechseck um den Koerper, zu dem der Orbit gehoert (Leinwandpunkte); leer ohne bekannten Orbit.
func orbit_hex_polygon(orbit_id: String) -> PackedVector2Array:
	var orbit: Dictionary = _orbits.get(orbit_id, {})
	var body: Dictionary = _bodies.get(String(orbit.get("body_id", "")), {})
	if body.is_empty(): return PackedVector2Array()
	var center := map_to_screen(GRID.pair(body.position))
	var radius_factor := 1.27 if _catalog_version == 4 else ORBIT_HEX_RADIUS_FACTOR
	var radius := maxf(_body_display_radius(body) * _pixels_per_unit() * radius_factor, _orbit_hex_minimum_radius(String(body.id)))
	var points := PackedVector2Array()
	for index in 6:
		points.append(center + Vector2.from_angle(TAU * float(index) / 6.0 + PI / 6.0) * radius)
	return points

func _place_station_visual() -> void:
	if _world == null: return
	var hex := station_hex_polygon("polisa")
	if hex.is_empty(): _world.reset_body_shown_plane("polisa")
	else:
		var center := _hex_center(hex)
		var radius := center.distance_to(hex[0])
		_world.set_body_shown_plane("polisa", _screen_to_shown(center + Vector2(0.0, radius * 0.52)) * GRID.EXTENT)

## Polisa besitzt eine eigene Space-Map: kleines Hex mit gemeinsamer Kante am Orbithex des Planeten.
func station_hex_polygon(location_id: String) -> PackedVector2Array:
	if location_id != "polisa" or not _locations.has(location_id): return PackedVector2Array()
	var station := _body_for_location(location_id)
	if station.is_empty() or String(station.get("kind", "")) != "station": return PackedVector2Array()
	var parent_id := String(station.get("parent_id", ""))
	for orbit_id: String in _orbits:
		if String(Dictionary(_orbits[orbit_id]).get("body_id", "")) != parent_id: continue
		var parent_hex := orbit_hex_polygon(orbit_id)
		if parent_hex.size() != 6: return PackedVector2Array()
		var parent_center := _hex_center(parent_hex)
		var parent_radius := parent_center.distance_to(parent_hex[0])
		var radius := maxf(12.0, parent_radius * 0.5)
		var center := parent_center + Vector2(cos(PI / 6.0) * (parent_radius + radius), 0.0)
		var polygon := PackedVector2Array()
		for index in 6:
			polygon.append(center + Vector2.from_angle(TAU * float(index) / 6.0 + PI / 6.0) * radius)
		return polygon
	return PackedVector2Array()

## Orbit-Marker, dessen grosses Sechseck diesen Leinwandpunkt deckt ({} sonst). Kleinere Sechsecke gewinnen bei Ueberlappung.
func orbit_hex_at(point: Vector2) -> Dictionary:
	var best: Dictionary = {}
	var best_distance := INF
	for cell: Vector2i in _orbit_by_hex:
		var target: Dictionary = _orbit_by_hex[cell]
		var polygon := orbit_hex_polygon(String(target.orbit_id))
		if polygon.is_empty() or not Geometry2D.is_point_in_polygon(point, polygon): continue
		var center := (polygon[0] + polygon[3]) * 0.5
		var distance := point.distance_squared_to(center)
		if distance < best_distance:
			best = target
			best_distance = distance
	return best

func _draw_orbit_markers() -> void:
	for cell: Vector2i in _orbit_by_hex:
		var target: Dictionary = _orbit_by_hex[cell]
		# Legacy marker IDs are travel aliases of the same body orbit map.
		var occupied: bool = target.orbit_id == _travel.get("orbit_id")
		var destination: bool = String(_travel.get("phase", "")) == "quantum" and target.orbit_id == _travel.get("target_orbit_id")
		# O9 Korrektur 3: eigener Standort Teal, Sprungziel Amber, sonst gedaempft. I3: grosses Sechseck um den Koerper, Flaeche TEAL 15 %.
		var color := UiTokens.AMBER if destination else (UiTokens.TEAL if occupied else UiTokens.TEXT_MUTED)
		var hex := orbit_hex_polygon(String(target.orbit_id))
		if not hex.is_empty():
			draw_colored_polygon(hex, Color(UiTokens.TEAL, 0.15))
			_outline(hex, Color(color, 0.85))


func _location_marker_polygon(body: Dictionary) -> PackedVector2Array:
	var polygon: PackedVector2Array = _world.surface_hex(body)
	# Kestrel bleibt im Vesper-OM-Feld, ohne die sichtbare Mondmitte zu verdecken.
	if String(body.get("id", "")) == "glut_1b":
		var shift := 19.0 * _v4_hex_scale()
		if _catalog_version == 4:
			shift = minf(shift, _body_display_radius(body) * _pixels_per_unit() * 0.72)
		for index in polygon.size(): polygon[index] += Vector2(shift, 0.0)
	var center := _hex_center(polygon)
	var radius := 0.0
	for point in polygon: radius = maxf(radius, point.distance_to(center))
	if radius > 0.0 and radius < MIN_LOCATION_DIAMETER_PX * 0.5:
		for index in polygon.size():
			polygon[index] = center + (polygon[index] - center) * (MIN_LOCATION_DIAMETER_PX * 0.5 / radius)
	return polygon


func _process(delta: float) -> void:
	_warp_afterglow = maxf(0.0, _warp_afterglow - delta)
	var moving := false
	var targets := _route_targets()
	var weight := 1.0 - exp(-SHIP_FOLLOW_RATE * delta)
	for id in _ship_display.keys():
		if not targets.has(id): continue
		var now: Vector2 = _ship_display[id]
		var target: Vector2 = targets[id]
		if now.distance_to(target) < 0.00002:
			_ship_display[id] = target
			continue
		_ship_display[id] = now.lerp(target, weight)
		moving = true
	if moving: _keep_flying_ship_in_view()
	queue_redraw()
	if _warp_afterglow == 0.0 and not moving and not (_bubbles_wanted() and not UiMotion.is_reduced()):
		set_process(false)


func _draw_warp_effect() -> void:
	if _warp_afterglow > 0.0:
		var fade := _warp_afterglow / WARP_FLASH_SECONDS
		_draw_warp_gate(_warp_arrival, fade, fade)
	if String(_travel.get("phase", "")) != "quantum":
		return
	var progress := float(_travel.get("progress", 0.0))
	if progress < 0.28:
		var opening := smoothstep(0.0, 0.13, progress)
		var visibility := 1.0 - smoothstep(0.12, 0.28, progress)
		_draw_warp_gate(GRID.pair(_travel.get("origin_position", [])), opening, visibility)
	elif progress > 0.77:
		var opening := smoothstep(0.77, 0.98, progress)
		_draw_warp_gate(GRID.pair(_travel.get("route_destination", [])), opening, opening)


## Ankunftsblitz ueber dem Weltbild, unter Schiffsmarken und Schildern.
func _draw_warp_arrival_flash() -> void:
	var flash := get_warp_flash()
	var glow_texture := _warp_texture("warp_glut.png")
	if not bool(flash.active) or glow_texture == null:
		return
	# Ankunft: kurzer heller Blitz (Cyan-Hof, Sandsaum, knochenweisser Kern) in den Farben des Vollbild-Warpblitzes (transition_warp.gd).
	var center: Vector2 = flash.center
	var diameter := float(flash.diameter)
	var strength := float(flash.strength)
	for layer: Array in [[1.0, Color(UiTokens.TEAL, 0.9)], [0.62, Color(UiTokens.TEAL, 1.0)], [0.42, Color(WARP_FLASH_SAND, 0.75)], [0.40, Color(WARP_FLASH_BONE, 1.0)], [0.24, Color(1.0, 1.0, 1.0, 1.0)]]:
		var extent := diameter * float(layer[0])
		var tint: Color = layer[1]
		tint.a *= strength
		draw_texture_rect(glow_texture, Rect2(center - Vector2.ONE * extent * 0.5, Vector2.ONE * extent), false, tint)
	# Druckwelle: duenner Ring, der sich mit dem Abklingen nach aussen schiebt.
	var wave := diameter * lerpf(0.42, 0.22, strength)
	draw_arc(center, wave, 0.0, TAU, 64, Color(UiTokens.TEAL, 0.9 * strength), 3.0, true)
	draw_arc(center, wave * 0.8, 0.0, TAU, 64, Color(1.0, 0.97, 0.9, 0.7 * strength), 1.5, true)


## Ankunftsblitz nach dem Quantumsprung (Pruefer und Zeichnen). Reduzierte Bewegung: kein Blitz.
func get_warp_flash() -> Dictionary:
	if _warp_afterglow <= 0.0 or UiMotion.is_reduced():
		return {"active": false}
	var fade := clampf(_warp_afterglow / WARP_FLASH_SECONDS, 0.0, 1.0)
	var diameter := clampf(_pixels_per_unit() * 7.0, 70.0, 114.0) * lerpf(4.2, 2.2, fade)
	return {"active": true, "center": map_to_screen(_warp_arrival), "strength": sqrt(fade), "diameter": diameter}


## I5: Warpblase vor dem Schiff, solange das Sprungziel geladen wird (Quantumflug) bzw. die Ortskarte vorbereitet wird. Die Blase baut sich
## auf, der Ring zeigt den Fortschritt. Bewegungen reduziert: statisch (Blase und Ring stehen, nur der Fortschritt aendert sich).
const BUBBLE_FONT_SIZE := UiTokens.FONT_14
var _load_active := false
var _load_progress := 0.0
var _load_label := ""

## Ortskarte wird vorbereitet (Anflug): Fortschritt 0..1 fuer die Blase des aktiven Schiffs. active = false loescht sie.
func set_load_progress(active: bool, progress: float, label: String = "Ortskarte wird geladen") -> void:
	var clamped := clampf(progress, 0.0, 1.0) if is_finite(progress) else 0.0
	if active == _load_active and is_equal_approx(clamped, _load_progress) and label == _load_label: return
	_load_active = active
	_load_progress = clamped
	_load_label = label
	if active: set_process(true)
	queue_redraw()

func _bubbles_wanted() -> bool:
	return not get_warp_bubbles().is_empty()

## Warpblasen (Pruefer und Zeichnen): [{craft_id, center (Leinwand), radius, progress, label, animated}]
## Flugrichtung auf dem Bildschirm entlang der gezeichneten Kurslinie: im Quantumflug aus zwei nahen Punkten der Routenkurve
## durch map_to_screen (Spreizung und Neigung eingeschlossen); sonst aus dem Kurswinkel mit Neigung.
func route_screen_direction(route: Dictionary) -> Vector2:
	var fallback := (Vector2.from_angle(float(route.get("heading", 0.0))) * Vector2(1.0, WORLD.TILT)).normalized()
	var origin: Variant = route.get("origin_position", [])
	var control: Variant = route.get("route_control", [])
	var destination: Variant = route.get("route_destination", [])
	if String(route.get("phase", "")) != "quantum" or not (origin is Array and control is Array and destination is Array) or origin.size() != 2 or control.size() != 2 or destination.size() != 2:
		return fallback
	var a_point := GRID.pair(origin)
	var c_point := GRID.pair(control)
	var d_point := GRID.pair(destination)
	var progress := clampf(float(route.get("progress", 0.0)), 0.0, 1.0)
	var before := map_to_screen(GRID.route_point(a_point, c_point, d_point, maxf(progress - 0.01, 0.0)))
	var after := map_to_screen(GRID.route_point(a_point, c_point, d_point, minf(progress + 0.01, 1.0)))
	return (after - before).normalized() if before.distance_squared_to(after) > 0.0001 else fallback

func get_warp_bubbles() -> Array:
	var result: Array = []
	var routes: Dictionary = _travel.get("routes", {String(_travel.get("craft_id", "")): _travel})
	var active_craft := String(_travel.get("craft_id", ""))
	# Der Warp sitzt am selben Punkt wie die gezeichnete Schiffsmarke (inklusive ihres Versatzes neben der Route).
	var mark_centers := {}
	for base: Dictionary in _ship_mark_centers(): mark_centers[String(base.craft_id)] = base.center
	for id in routes:
		var route: Dictionary = routes[id]
		if String(id).is_empty(): continue
		var phase := String(route.get("phase", ""))
		var progress := -1.0
		var label := ""
		if phase == "quantum":
			progress = clampf(float(route.get("progress", 0.0)), 0.0, 1.0)
			label = "Quantum vorbereiten" if progress < 0.99 else "Quantum bereit"
		elif phase == "approach" and _load_active and String(id) == active_craft:
			progress = _load_progress
			label = _load_label
		if progress < 0.0: continue
		var position: Variant = route.get("position", [])
		if not position is Array or position.size() != 2: continue
		var tangent := route_screen_direction(route)
		var radius := clampf(_pixels_per_unit() * 6.0, 44.0, 90.0)
		var build := 1.0 if UiMotion.is_reduced() else smoothstep(0.0, 0.2, progress)
		var ship_point: Vector2 = mark_centers.get(String(id), map_to_screen(ship_display_point(String(id), GRID.pair(position))))
		var center := ship_point + tangent * (radius * 1.1)
		var shown_radius := radius * lerpf(0.35, 1.0, build)
		var text := "%s · %d %%" % [label, roundi(progress * 100.0)]
		var text_size := ThemeDB.fallback_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, BUBBLE_FONT_SIZE)
		# Text auf eigener Kapsel ausserhalb des Rings, auf der dem Schiff abgewandten Seite (das Schiff deckt ihn nie ab).
		var below: bool = ship_point.y <= center.y
		var plate := Rect2(Vector2(center.x - (text_size.x + 20.0) * 0.5, center.y + (shown_radius + 12.0 if below else -shown_radius - 12.0 - 26.0)), Vector2(text_size.x + 20.0, 26.0))
		var look := warp_visual_state(phase, progress, UiMotion.is_reduced())
		result.append({"craft_id": String(id), "ship": ship_point, "center": center, "radius": shown_radius, "full_radius": radius, "progress": progress, "label": label, "animated": not UiMotion.is_reduced(), "text": text, "plate": plate,
			"forward": tangent, "length": radius * WARP_LENGTH_PER_RADIUS * WARP_SHIP_U, "stage": look.stage, "reveal": look.reveal, "flow": look.flow, "pulse": look.pulse, "intensity": look.intensity})
	return result

## Warp-Effekt nach der Zielvorlage docs/art/warp_20261202/warp_ziel.png: Huellentextur, zwei Stroemungsbaender und Funken,
## gedreht in Flugrichtung. Alles wird in diesem _draw zwischen Weltbild und Schiffsmarken gezeichnet, damit Marken, Schilder und
## Klicks oben bleiben (ein eigener Shader-Knoten laege ueber oder hinter der ganzen Leinwand). Bewegung entsteht nur durch
## UV-Verschiebung und Modulation; pro Frame werden keine Nodes gebaut. Phase, Fortschritt und Richtung kommen aus _travel.
const WARP_TEXTURE_DIR := "res://art/starmap_warp_20261205/"
const WARP_SHIP_U := 0.7674 # Schiffsmitte in warp_huelle.png (warp_anker.json)
const WARP_V_BAND := Vector2(0.1, 0.9) # genutzter Hoehenbereich der Huellentextur (Linse samt Kontur, ohne aeussere Schweiflinien)
## Groessen in Bildpunkten, an der Schiffsmarke (SHIP_SPRITE_HEIGHT) ausgerichtet: klein und eng ums Schiff.
const WARP_HULL_ASPECT := 226.0 / 1024.0 # Hoehe/Laenge der Huelle in der Vorlage
const WARP_HULL_WIDEN := 1.7 # Spielgroesse: Huelle breiter als in der Vorlage, damit sie die Schiffsmarke traegt
const WARP_LENGTH_PER_RADIUS := 3.6 # Gesamtlaenge der Blase je Blasenradius (Vorstand 78a880878: rund 5,2; Nutzer: "ein bisschen kleiner")
const WARP_NOSE_V_SHIFT := -0.13 # Linsenspitze der Vorlage (v 0,37) auf die Mitte (v 0,5) ziehen
const WARP_ENGINE_BACK_PX := SHIP_SPRITE_HEIGHT * 0.5 - 2.0
const WARP_CHARGE_END := 0.18 # Quantumfortschritt, bis zu dem sich die Huelle aufbaut
const WARP_FLASH_SECONDS := 0.5
const WARP_FLASH_BONE := Color("#DBCAAA")
const WARP_FLASH_SAND := Color("#E5B77D")
const WARP_STRIP_SEGMENTS := 14
const WARP_SPARKS := 9
var _warp_textures: Dictionary = {}

## Darstellungszustand des Warps (rein, fuer Pruefer): stage charge/jump/load, reveal 0..1 (sichtbarer Huellenanteil hinter dem
## Schiff), flow (UV-Geschwindigkeit), pulse (Amplitude), intensity. Reduzierte Bewegung: volles, stehendes Bild.
static func warp_visual_state(phase: String, progress: float, reduced: bool) -> Dictionary:
	var p := clampf(progress, 0.0, 1.0)
	var state := {"stage": "jump", "reveal": 1.0, "flow": 1.6, "pulse": 0.06, "intensity": 1.0}
	if phase == "quantum" and p < WARP_CHARGE_END:
		var build := smoothstep(0.0, WARP_CHARGE_END, p)
		state = {"stage": "charge", "reveal": lerpf(0.22, 1.0, build), "flow": lerpf(0.25, 1.1, build), "pulse": 0.28, "intensity": lerpf(0.55, 0.95, build)}
	elif phase != "quantum":
		state = {"stage": "load", "reveal": 0.55, "flow": 0.45, "pulse": 0.18, "intensity": 0.7}
	if reduced:
		state.reveal = 1.0
		state.flow = 0.0
		state.pulse = 0.0
	return state

func _warp_texture(file: String, repeat: bool = false) -> Texture2D:
	if _warp_textures.has(file): return _warp_textures[file]
	var path := WARP_TEXTURE_DIR + file
	var texture: Texture2D = null
	if ResourceLoader.exists(path):
		texture = load(path) as Texture2D
	elif FileAccess.file_exists(path):
		var image := Image.load_from_file(ProjectSettings.globalize_path(path))
		if image != null and not image.is_empty():
			texture = ImageTexture.create_from_image(image)
	if texture != null and repeat:
		var wrapped := CanvasTexture.new()
		wrapped.diffuse_texture = texture
		wrapped.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		wrapped.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		texture = wrapped
	_warp_textures[file] = texture
	return texture

## Masse der Blase aus der Schweiflaenge (Schiffsmitte bis Schweifende): Proportionen der Vorlage, das Schiff sitzt bei
## WARP_SHIP_U, also im vorderen Viertel von der Spitze aus (Spitze knapp vor dem Schiff, der Grossteil dahinter).
static func warp_front_px(tail: float) -> float:
	return tail * (1.0 - WARP_SHIP_U) / WARP_SHIP_U

static func warp_half_width_px(tail: float) -> float:
	return tail / WARP_SHIP_U * WARP_HULL_ASPECT * WARP_HULL_WIDEN * 0.5

## Huelle in drei Vierecken entlang der Flugrichtung: weich einblendendes Schweifende, Schweif bis zum Schiff, Bug.
## Laengen und Breite folgen der Vorlage (warp_front_px, warp_half_width_px); reveal kuerzt nur den Schweif. [{points, uvs, colors}] fuer draw_primitive; Reihenfolge je Viereck:
## hinten-links, vorn-links, vorn-rechts, hinten-rechts (links = v0 der Textur).
func _warp_hull_pieces(ship: Vector2, forward: Vector2, tail: float, reveal: float) -> Array:
	var direction := forward.normalized() if forward.length_squared() > 0.000001 else Vector2.RIGHT
	var side := Vector2(-direction.y, direction.x) * warp_half_width_px(tail)
	var shown := clampf(reveal, 0.0, 1.0)
	var back := ship - direction * tail * shown
	var soft := ship - direction * tail * shown * 0.85
	var front := ship + direction * warp_front_px(tail)
	var u_back := WARP_SHIP_U * (1.0 - shown)
	var u_soft := lerpf(u_back, WARP_SHIP_U, 0.15)
	var edge := Color(1, 1, 1, 0.0 if shown < 0.999 else 0.35)
	# Die Linsenspitze liegt in der Vorlage nicht auf Schiffshoehe: am Bugende wird der Ausschnitt um WARP_NOSE_V_SHIFT
	# verschoben, damit die Spitze mittig vor der Schiffsnase sitzt statt seitlich ueberzustehen.
	var spans := [[back, soft, u_back, u_soft, edge, Color.WHITE, 0.0, 0.0], [soft, ship, u_soft, WARP_SHIP_U, Color.WHITE, Color.WHITE, 0.0, 0.0],
		[ship, front, WARP_SHIP_U, 1.0, Color.WHITE, Color.WHITE, 0.0, WARP_NOSE_V_SHIFT]]
	var pieces: Array = []
	for span: Array in spans:
		var a: Vector2 = span[0]
		var b: Vector2 = span[1]
		var ua: float = span[2]
		var ub: float = span[3]
		var ca: Color = span[4]
		var cb: Color = span[5]
		var va: float = span[6]
		var vb: float = span[7]
		pieces.append({"points": PackedVector2Array([a - side, b - side, b + side, a + side]),
			"uvs": PackedVector2Array([Vector2(ua, WARP_V_BAND.x + va), Vector2(ub, WARP_V_BAND.x + vb), Vector2(ub, WARP_V_BAND.y + vb), Vector2(ua, WARP_V_BAND.y + va)]),
			"colors": PackedColorArray([ca, cb, cb, ca])})
	return pieces

## Stroemungsband hinter dem Schiff als ein Polygon: Breite folgt der Huelle, Alpha laeuft zum Schweifende aus.
## flow_offset verschiebt nur die UVs (Textur wiederholt sich), die Punkte bleiben gleich.
func _warp_strip(ship: Vector2, forward: Vector2, tail: float, reveal: float, width_scale: float, flow_offset: float) -> Dictionary:
	var direction := forward.normalized() if forward.length_squared() > 0.000001 else Vector2.RIGHT
	var side := Vector2(-direction.y, direction.x)
	var back := tail * 0.95 * clampf(reveal, 0.0, 1.0)
	var head := warp_front_px(tail) * 0.2
	var top := PackedVector2Array()
	var bottom := PackedVector2Array()
	var top_uv := PackedVector2Array()
	var bottom_uv := PackedVector2Array()
	var alphas: Array[float] = []
	var tile := maxf(tail * 0.6, 1.0)
	for index in WARP_STRIP_SEGMENTS + 1:
		var t := float(index) / float(WARP_STRIP_SEGMENTS)
		var along := lerpf(head, -back, t)
		var half := warp_half_width_px(tail) * width_scale * lerpf(0.62, 0.16, t) * (0.6 + 0.4 * smoothstep(0.0, 0.18, t))
		var center := ship + direction * along
		top.append(center + side * half)
		bottom.append(center - side * half)
		var u := along / tile + flow_offset
		top_uv.append(Vector2(u, 0.0))
		bottom_uv.append(Vector2(u, 1.0))
		alphas.append(smoothstep(0.0, 0.12, t) * (1.0 - smoothstep(0.5, 1.0, t)))
	var points := top.duplicate()
	var uvs := top_uv.duplicate()
	var colors := PackedColorArray()
	for a in alphas: colors.append(Color(1, 1, 1, a))
	for index in range(WARP_STRIP_SEGMENTS, -1, -1):
		points.append(bottom[index])
		uvs.append(bottom_uv[index])
		colors.append(Color(1, 1, 1, alphas[index]))
	return {"points": points, "uvs": uvs, "colors": colors}

## Funken treiben vom Triebwerk nach hinten; reduziert: feste Lage (time 0).
func _warp_sparks(ship: Vector2, forward: Vector2, tail: float, reveal: float, time: float, speed: float) -> PackedVector2Array:
	var direction := forward.normalized() if forward.length_squared() > 0.000001 else Vector2.RIGHT
	var side := Vector2(-direction.y, direction.x)
	var span := tail * 0.85 * clampf(reveal, 0.0, 1.0)
	var result := PackedVector2Array()
	for index in WARP_SPARKS:
		var travel := fposmod(time * speed * 0.35 + float(index) * 0.618, 1.0)
		var spread := sin(float(index) * 12.9898) * warp_half_width_px(tail) * 0.5 * (0.35 + travel)
		result.append(ship - direction * (WARP_ENGINE_BACK_PX + span * travel) + side * spread)
	return result

func _draw_warp_bubbles() -> void:
	var hull_texture := _warp_texture("warp_huelle.png")
	var cyan_texture := _warp_texture("warp_schweif_cyan.png", true)
	var gold_texture := _warp_texture("warp_schweif_gold.png", true)
	var glow_texture := _warp_texture("warp_glut.png")
	for bubble: Dictionary in get_warp_bubbles():
		var ship: Vector2 = bubble.ship
		var direction: Vector2 = bubble.forward
		var tail := float(bubble.length)
		var reveal := float(bubble.reveal)
		var animated := bool(bubble.animated)
		var time := float(Time.get_ticks_msec()) / 1000.0 if animated else 0.0
		var flow := float(bubble.flow)
		var pulse := 1.0 + float(bubble.pulse) * sin(time * TAU * (2.4 if String(bubble.stage) == "charge" else 1.1))
		var intensity := float(bubble.intensity)
		var hull_alpha := clampf(0.9 * intensity * pulse, 0.0, 1.0)
		if hull_texture != null:
			# Zweiter Durchgang verdichtet das Leuchten im Kern (normale Mischung statt additiv).
			for pass_alpha: float in [1.0, 0.5]:
				for piece: Dictionary in _warp_hull_pieces(ship, direction, tail, reveal):
					var colors: PackedColorArray = piece.colors
					for index in colors.size(): colors[index].a *= hull_alpha * pass_alpha
					draw_primitive(piece.points, colors, piece.uvs, hull_texture)
		for layer: Dictionary in [{"texture": cyan_texture, "width": 1.0, "speed": 1.0, "alpha": 0.7}, {"texture": gold_texture, "width": 0.7, "speed": 1.55, "alpha": 0.85}]:
			if layer.texture == null: continue
			var strip := _warp_strip(ship, direction, tail, reveal, float(layer.width), time * flow * float(layer.speed))
			var colors: PackedColorArray = strip.colors
			for index in colors.size(): colors[index].a *= float(layer.alpha) * intensity
			draw_polygon(strip.points, colors, strip.uvs, layer.texture)
		if glow_texture != null:
			var engine := ship - direction * WARP_ENGINE_BACK_PX
			var engine_size := clampf(warp_half_width_px(tail) * 0.7, 18.0, 40.0) * (0.85 + 0.15 * pulse) * intensity
			draw_texture_rect(glow_texture, Rect2(engine - Vector2.ONE * engine_size * 0.5, Vector2.ONE * engine_size), false, Color(UiTokens.AMBER, 0.85))
			draw_texture_rect(glow_texture, Rect2(engine - Vector2.ONE * engine_size * 0.22, Vector2.ONE * engine_size * 0.44), false, Color(1.0, 0.95, 0.82, 0.9))
			for spark in _warp_sparks(ship, direction, tail, reveal, time, flow):
				draw_texture_rect(glow_texture, Rect2(spark - Vector2.ONE * 2.0, Vector2.ONE * 4.0), false, Color(0.75, 0.97, 1.0, 0.8 * intensity))
		var text := String(bubble.text)
		var plate: Rect2 = bubble.plate
		draw_style_box(_plate_box(UiTokens.TEAL), plate)
		draw_string(ThemeDB.fallback_font, plate.position + Vector2(10.0, 19.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, BUBBLE_FONT_SIZE, UiTokens.TEXT)
		draw_line(plate.position + Vector2(9.0, plate.size.y - 3.0), plate.position + Vector2(9.0 + maxf(0.0, plate.size.x - 18.0) * float(bubble.progress), plate.size.y - 3.0), Color(UiTokens.TEAL, 0.85), 2.0, true)

func _draw_warp_gate(point: Vector2, opening: float, opacity: float) -> void:
	var center := map_to_screen(point)
	var diameter := clampf(_pixels_per_unit() * 7.0, 52.0, 114.0)
	var radius := lerpf(5.0, diameter * 0.5, opening)
	for index in range(4):
		var glow_radius := radius * (1.14 - float(index) * 0.19)
		draw_circle(center, glow_radius, Color(0.24, 0.22, 0.93, 0.045 * opacity), true, -1.0, true)
	draw_arc(center, radius * 0.86, 0.0, TAU, 72, Color(0.19, 0.80, 1.0, 0.34 * opacity), 4.0, true)
	draw_arc(center, radius * 0.86, 0.0, TAU, 72, Color(0.62, 0.96, 1.0, 0.88 * opacity), 1.5, true)
	var twist := opening * 2.7
	draw_arc(center, radius, twist, twist + PI * 1.37, 48, Color(0.88, 0.34, 1.0, 0.76 * opacity), 2.4, true)
	draw_arc(center, radius * 1.08, twist + PI, twist + PI * 1.82, 32, Color(1.0, 0.66, 0.31, 0.62 * opacity), 1.7, true)


func _draw_cutlass_exhaust() -> void:
	var routes: Dictionary = _travel.get("routes", {String(_travel.get("craft_id", "")): _travel})
	for id in routes:
		var route: Dictionary = routes[id]
		if id.is_empty() or String(route.get("phase", "")) not in ["quantum", "approach"]:
			continue
		var tangent := (Vector2.from_angle(float(route.get("heading", 0.0))) * Vector2(1.0, WORLD.TILT)).normalized()
		var center := map_to_screen(GRID.pair(route.get("position", [])))
		var emitter := center - tangent * maxf(1.5, _pixels_per_unit() * 0.32)
		var length_px := clampf(_pixels_per_unit() * 2.1, 14.0, 78.0)
		var width := clampf(_pixels_per_unit() * 0.14, 1.5, 5.0)
		var side := tangent.orthogonal() * width
		var tail := emitter - tangent * length_px
		draw_polygon(PackedVector2Array([emitter + side, tail, emitter - side]),
			PackedColorArray([Color(0.30, 0.66, 1.0, 0.77), Color(0.25, 0.45, 0.99, 0.0), Color(0.30, 0.66, 1.0, 0.77)]))
		draw_line(emitter, emitter.lerp(tail, 0.44), Color(0.75, 0.93, 1.0, 0.87), maxf(1.0, width * 0.53), true)


func _draw_route() -> void:
	if String(_travel.get("phase", "")) != "quantum":
		return
	var cells: Array = _travel.get("route_hexes", [])
	if cells.size() < 2:
		return
	var origin := GRID.pair(_travel.get("origin_position", []))
	var control := GRID.pair(_travel.get("route_control", []))
	var destination := GRID.pair(_travel.get("route_destination", []))
	var guide := PackedVector2Array()
	for index in range(65):
		guide.append(map_to_screen(GRID.route_point(origin, control, destination, float(index) / 64.0)))
	draw_polyline(guide, Color(0.47, 0.86, 0.92, 0.72), 1.3, true)
	var cell: Vector2i = _travel.get("hex", cells[0])
	_outline(_cell_polygon(cell), UiTokens.TEXT)


func _draw_orbit(center: Vector2, radius: float, stellar_orbit: bool) -> void:
	var color := Color(0.47, 0.68, 0.78, 0.30)
	var width := 1.0
	if _catalog_version == 4:
		color.a = 0.48 if stellar_orbit else 0.28
		width = 1.4 if stellar_orbit else 1.0
		for arc: PackedVector2Array in _orbit_geometry(center, radius).arcs:
			draw_polyline(arc, color, width, true)
	else:
		draw_polyline(_orbit_geometry_points(center, radius), color, width, true)


func _orbit_geometry_points(center: Vector2, radius: float) -> PackedVector2Array:
	return _orbit_geometry(center, radius).points


func _orbit_geometry(center: Vector2, radius: float) -> Dictionary:
	# Preserve exact screen coordinates; a camera or viewport change invalidates
	# all entries and a changed orbit is keyed by its unrounded geometry.
	var transform := [_screen_scale(), _view(), _camera_pan, _catalog_version]
	if transform != _orbit_geometry_transform:
		_orbit_geometry_cache.clear()
		_orbit_geometry_transform = transform
	for entry: Dictionary in _orbit_geometry_cache:
		if entry.center == center and entry.radius == radius:
			return entry
	var points := PackedVector2Array()
	for i in range(193):
		var angle := TAU * float(i) / 192.0
		points.append(_shown_to_screen(center + Vector2.from_angle(angle) * radius / GRID.EXTENT))
	_orbit_geometry_build_count += 1
	if _orbit_geometry_cache.size() >= ORBIT_GEOMETRY_CACHE_LIMIT:
		_orbit_geometry_cache.pop_front()
	var arcs: Array[PackedVector2Array] = []
	if _catalog_version == 4:
		var frame := _view()
		var crop := PackedVector2Array([frame.position, Vector2(frame.end.x, frame.position.y),
			frame.end, Vector2(frame.position.x, frame.end.y)])
		arcs = Geometry2D.intersect_polyline_with_polygon(points, crop)
	var entry := {"center": center, "radius": radius, "points": points, "arcs": arcs}
	_orbit_geometry_cache.append(entry)
	return entry


func _cell_polygon(cell: Vector2i, radius: float = GRID.HEX.DEFAULT_RADIUS) -> PackedVector2Array:
	var points := PackedVector2Array()
	for corner in GRID.HEX.corners(GRID.HEX.axial_to_plane(Vector2(cell)), radius):
		points.append(map_to_screen(corner / GRID.EXTENT))
	return points


func _outline(points: PackedVector2Array, color: Color) -> void:
	var outline := points.duplicate()
	outline.append(outline[0])
	draw_polyline(outline, color, 1.0, true)


func _build_grid_mesh() -> void:
	if _grid_mesh != null:
		return
	var vertices := PackedVector3Array()
	var corners: PackedVector2Array = GRID.HEX.corners()
	for row in GRID.SIZE.y:
		for col in GRID.SIZE.x:
			var cell: Vector2i = GRID.from_offset(Vector2i(col, row))
			var center: Vector2 = GRID.HEX.axial_to_plane(Vector2(cell))
			for edge in range(6):
				if edge >= 3 and GRID.contains(cell + GRID.HEX.DIRECTIONS[(5 - edge + 6) % 6]):
					continue
				var a: Vector2 = (center + corners[edge]) / GRID.EXTENT
				var b: Vector2 = (center + corners[(edge + 1) % 6]) / GRID.EXTENT
				vertices.append(Vector3(a.x, a.y, 0))
				vertices.append(Vector3(b.x, b.y, 0))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	_grid_mesh = ArrayMesh.new()
	_grid_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_LINES, arrays)


func set_location_snapshot(locations: Dictionary) -> void:
	if _locations == locations: return
	_locations = locations.duplicate(true)
	for id in _location_buttons.keys():
		if not locations.has(id):
			_location_buttons[id].queue_free()
			_location_buttons.erase(id)
	for id in locations:
		if not _location_buttons.has(id):
			var created: Button = StationHexButton.new() if String(id) == "polisa" else Button.new()
			created.name="PlanetSite_"+String(id)
			created.custom_minimum_size = Vector2(18,18)
			_style_hit_target(created)
			created.pressed.connect(func(): location_selected.emit(String(id)))
			created.gui_input.connect(_child_gui_input.bind(created))
			add_child(created); _location_buttons[id]=created
		var data: Dictionary=locations[id]
		var button: Button=_location_buttons[id]
		# Paket O9: keine Schriftzeichen als Marker; die Leinwand zeichnet Marker und Schild selbst.
		button.text=""
		button.disabled=not bool(data.get("available",false))
		var presence: Dictionary = Dictionary(data.get("presence", {}))
		button.tooltip_text=_location_label_text(String(id))+("\n"+String(presence.get("line",""))+("\n"+String(presence.get("details","")) if not String(presence.get("details","")).is_empty() else "") if not presence.is_empty() else "")+"\n"+(COURSE_SITE_HINT if bool(data.get("course_target",false)) else String(data.get("reason","Ort auswaehlen")))+("\nKeine Güterdaten" if Array(data.get("goods",[])).is_empty() else "")
	_layout_location_buttons()
	_place_station_visual()
	queue_redraw()

func _body_for_location(id: String) -> Dictionary:
	if id.is_empty(): return {}
	for body: Dictionary in _bodies.values():
		if String(body.surface_location_id) == id:
			return body
	return {}


func _hex_center(points: PackedVector2Array) -> Vector2:
	var center := Vector2.ZERO
	for point in points:
		center += point
	return center / points.size()


func location_map_point(id: String) -> Vector2:
	var station_hex := station_hex_polygon(id)
	if not station_hex.is_empty(): return screen_to_map(_hex_center(station_hex))
	var body := _body_for_location(id)
	if not body.is_empty() and _world != null:
		return screen_to_map(_hex_center(_world.surface_hex(body)))
	var planet: Vector2 = GRID.pair(_bodies.planet.position)
	if id == "distress_orbit":
		return planet + Vector2(7, 5) / GRID.EXTENT
	var authored: Variant = Dictionary(_locations.get(id, {})).get("region_position", [])
	if authored is Array and authored.size() == 2:
		return planet + (GRID.pair(authored) - Vector2(0.5, 0.5)) * 24.0 / GRID.EXTENT
	return Vector2.ZERO


## Mittelpunkte der Ortsmarker ohne Koerperflaeche (id -> Leinwandpunkt). Liegen zwei Marker naeher als SITE_MIN_SEPARATION_PX,
## ruecken sie auseinander (Orte auf Koerpern bleiben stehen), damit jeder Marker einzeln anklickbar ist. Reihenfolge nach id, ohne Zufall.
var _site_centers: Dictionary = {}

func _spread_site_centers() -> void:
	var ids: Array = _location_buttons.keys()
	ids.sort()
	var points: Dictionary = {}
	var movable: Dictionary = {}
	for id in ids:
		var is_surface := not _body_for_location(String(id)).is_empty()
		points[id] = map_to_screen(location_map_point(String(id)))
		movable[id] = not is_surface
	for pass_index in range(32):
		var moved := false
		for i in range(ids.size()):
			for j in range(i + 1, ids.size()):
				var a: Variant = ids[i]
				var b: Variant = ids[j]
				if not movable[a] and not movable[b]: continue
				var delta: Vector2 = points[b] - points[a]
				if delta.length() >= SITE_MIN_SEPARATION_PX - 0.01: continue
				var direction := delta.normalized() if delta.length() > 0.001 else Vector2.from_angle(float(i * 7 + j * 3))
				var missing := SITE_MIN_SEPARATION_PX - delta.length()
				if movable[a] and movable[b]:
					points[a] -= direction * missing * 0.5
					points[b] += direction * missing * 0.5
				elif movable[a]:
					points[a] -= direction * missing
				else:
					points[b] += direction * missing
				moved = true
		if not moved: break
	_site_centers.clear()
	for id in ids:
		if movable[id]: _site_centers[String(id)] = points[id]

func _surface_location_button_extent() -> float:
	return clampf(MIN_LOCATION_DIAMETER_PX * _v4_hex_scale(), 14.0, MIN_LOCATION_DIAMETER_PX)


func _layout_location_buttons() -> void:
	_spread_site_centers()
	for id in _location_buttons:
		var button: Button = _location_buttons[id]
		var is_surface := not _body_for_location(id).is_empty()
		var extent := _surface_location_button_extent() if is_surface else 18.0
		var station_hex := station_hex_polygon(String(id))
		if not station_hex.is_empty(): extent = _hex_center(station_hex).distance_to(station_hex[0]) * 2.0
		button.custom_minimum_size = Vector2.ONE * extent
		button.size = Vector2.ONE * extent
		button.position = _location_anchor(String(id)) - button.size * 0.5
		if _catalog_version == 4 and id == "trade_outpost":
			# Links vom sichtbaren Kestrel-Punkt muss die Vesper-Mitte direkt bedienbar bleiben.
			var body := _body_for_location(id)
			if String(body.get("id", "")) == "glut_1b":
				var center := map_to_screen(GRID.pair(body.position))
				button.position.x = maxf(button.position.x, center.x + 2.0)
		button.mouse_filter = Control.MOUSE_FILTER_IGNORE if button.disabled else Control.MOUSE_FILTER_STOP
		button.text = ""
	if _recenter != null:
		move_child(_recenter, get_child_count() - 1)

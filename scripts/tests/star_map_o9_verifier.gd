extends SceneTree
## Kopflos: Pakete O5c und O9 (Sternkarte). Echte Sternkarte als Vollbild (Elternknoten = Fenster) mit Stub-Befehlsweg.
## Prueft: Rahmen vorhanden (Kopfzeile, Leiste, Schublade), Leiste gleich wie in der Basis (Baustein, Masse, geteilter Zustand),
## offene Schublade verschluckt keinen Kartenklick daneben, Ortsschilder mit Gueterzeichen, Kurslinie waechst und Ring nach
## Zielwahl (reduziert sofort), Filter wirken, keine Schriftzeichen-Marker, Knoepfe so breit wie ihr Text, nichts ragt bei 1280
## heraus, wanderndes Schiff gleitet nach, Zoom gleitet, OM-Karte mit Ortsnamen oben und Schiffskarten links,
## eingebettete Karte ohne Rahmen.
const SCREEN = preload("res://scripts/ui/star_map_screen.gd")
const GRID = preload("res://scripts/core/strategic_hex_grid.gd")
const RAIL = preload("res://scripts/ui/shell/ui_shell_rail.gd")
const ICONS = preload("res://scripts/ui/shell/ui_shell_icons.gd")
const GLYPHS: Array[String] = ["◆", "◈", "⌂", "◇", "＋", "▸", "▾", "★", "●", "○", "•", "✕"]
var passed := 0
var failed := 0
var definition: Dictionary = {}
var state: Dictionary = {}
var calls: Array = []
var view: Control
var canvas: Control


func _init() -> void:
	call_deferred("_run")


func _check(value: bool, label: String) -> void:
	if value: passed += 1
	else: failed += 1
	print(("PASS " if value else "FAIL ") + label)


func _frames(count: int = 3) -> void:
	for i in count: await process_frame


func _wait(seconds: float) -> void:
	await create_timer(seconds, true, false, true).timeout
	await process_frame


func _snapshot() -> Dictionary:
	return state.duplicate(true)


func _command(operation: String, payload: Dictionary = {}) -> Dictionary:
	calls.append({"operation": operation, "payload": payload.duplicate(true)})
	return {"ok": true}


func _area(craft_id: String) -> Dictionary:
	var area_id := "orbit_approach:planet"
	return {"ok": true, "space_area_id": area_id, "actors": [{"craft_id": craft_id, "flight": {"craft_id": craft_id, "coordinate_frame": "local", "space_area_id": area_id, "motion_mode": "tactical", "position_plane": Vector2(256, 100), "heading_rad": 0.0}}]}


func _build_state(phase: String, orbit_id: String, selected: String) -> Dictionary:
	var marker: Dictionary = definition.orbits[orbit_id].markers[0]
	var position: Vector2 = GRID.normalized(GRID.cell_from_record(marker))
	var names := {"satellite_crash": "Aschental", "trade_outpost": "Kestrel", "fortified_outpost": "Bastion Silex", "relay_ridge": "Relaisgrat"}
	var locations := {}
	var availability := {}
	for id in names:
		locations[id] = {"name": names[id]}
		if id == "relay_ridge": locations[id]["region_position"] = [0.42578125, 0.1875]
		availability[id] = {"ok": true}
	var jobs := {"satellite_recovery": {"title": "Satellitendaten bergen", "location_id": "satellite_crash", "status": "accepted", "reward": {"credits": 150}}}
	return {"mode": "campaign", "crafts": [{"craft_id": "ship", "display_name": "Dropship 1"}], "space_wings": {"wings": {}},
		"supply": {"credits": 500, "fuel_by_craft_id": {"ship": 60.0}, "fuel_capacity": 100.0},
		"campaign": {"selected_location_id": selected, "selected_job_id": "satellite_recovery", "locations": locations, "location_availability": availability, "jobs": jobs,
			"job_availability": {"satellite_recovery": {"visible": true}}},
		"space_travel": {"phase": phase, "craft_id": "ship", "orbit_id": orbit_id, "orbit_marker_id": "orbit_1", "position": [position.x, position.y],
			"system_version": 2, "bodies": definition.bodies, "orbits": definition.orbits, "location_orbits": definition.location_orbits,
			"target_orbit_id": "", "origin_position": [position.x, position.y], "progress": 0.0, "duration_seconds": 3.0,
			"orbit_transit_automatic": true, "orbit_transit_available": true,
			"fuel_reachability": {"satellite_crash": {"ok": true, "route_ok": true}, "trade_outpost": {"ok": true, "route_ok": true},
				"fortified_outpost": {"ok": false, "message": "Zu wenig Treibstoff"}, "relay_ridge": {"ok": true, "route_ok": false, "needed_total": 80, "available": 60}}}}


func _mouse(point: Vector2, index: MouseButton, pressed: bool, double_click: bool = false) -> void:
	var event := InputEventMouseButton.new()
	event.position = point
	event.global_position = point
	event.button_index = index
	event.pressed = pressed
	event.double_click = double_click
	event.button_mask = (1 << (int(index) - 1)) if pressed else 0
	root.push_input(event, true)


func _move(point: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = point
	event.global_position = point
	root.push_input(event, true)


func _click(point: Vector2) -> void:
	_move(point)
	_mouse(point, MOUSE_BUTTON_LEFT, true)
	_mouse(point, MOUSE_BUTTON_LEFT, false)


func _marker_point(orbit_id: String) -> Vector2:
	var polygon: PackedVector2Array = canvas.call("orbit_hex_polygon", orbit_id)
	return canvas.get_global_rect().position + (polygon[0] + polygon[3]) * 0.5


func _pending() -> Dictionary:
	return Dictionary(Dictionary(view.call("get_course_snapshot")).get("pending", {}))


func _open(test_state: Dictionary, with_area: bool = false) -> void:
	state = test_state
	calls.clear()
	view = SCREEN.new()
	root.add_child(view)
	view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if with_area: view.configure(_snapshot, _command, _area)
	else: view.configure(_snapshot, _command)
	await _frames(4)
	canvas = view.find_child("SystemMap", true, false)
	canvas.call("reset_camera")
	await _frames(2)


func _close() -> void:
	view.queue_free()
	await process_frame


func _run() -> void:
	root.size = Vector2i(1280, 720)
	root.content_scale_size = Vector2i(1280, 720)
	definition = JSON.parse_string(FileAccess.get_file_as_string("res://data/singleplayer/star_system.json"))
	UiMotion.set_reduced(false)
	await _frame_checks()
	await _drawer_click_checks()
	await _label_checks()
	await _course_checks()
	await _filter_checks()
	await _glyph_and_width_checks()
	await _ship_and_zoom_checks()
	await _orbit_checks()
	await _i_checks()
	await _embedded_checks()
	await _layer_checks()
	await _wide_checks()
	UiMotion.set_reduced(false)
	print("STAR_MAP_O9 passed=%d failed=%d" % [passed, failed])
	quit(1 if failed else 0)


# ---------------------------------------------------------------- Rahmen und Leiste
func _frame_checks() -> void:
	await _open(_build_state("orbit", "moon_orbit", "satellite_crash"))
	var header: Control = view.find_child("ShellHeader", true, false)
	var rail: Control = view.find_child("NavigationColumn", true, false)
	var drawer: Control = view.find_child("ShellDrawer", true, false)
	_check(bool(view.call("is_framed")) and header != null and rail != null and drawer != null, "O5c: Vollbild-Sternkarte hat Kopfzeile, Leiste und Schublade")
	_check(header != null and header.is_visible_in_tree() and absf(header.size.y - 32.0) <= 1.0, "Kopfzeile sichtbar, 32 hoch (%.1f)" % (header.size.y if header != null else -1.0))
	_check(String(header.call("path_text")).ends_with("Sternkarte"), "Kopfzeile: Pfad endet auf Sternkarte (%s)" % String(header.call("path_text")))
	_check(String(header.call("stat_text", "credits")).contains("500"), "Kopfzeile zeigt die Credits (%s)" % String(header.call("stat_text", "credits")))
	_check(rail.get_script() == RAIL, "Leiste ist derselbe Baustein wie in der Basis (UiShellRail)")
	var basis_rail: Control = RAIL.new()
	root.add_child(basis_rail)
	basis_rail.call("add_entry", "base", ICONS.get_icon("base"), "Basis")
	await _frames(2)
	_check(int(rail.call("current_width")) == int(basis_rail.call("current_width")), "Leiste gleich breit wie eine Basis-Leiste (%d / %d)" % [int(rail.call("current_width")), int(basis_rail.call("current_width"))])
	var star_entry: Button = rail.call("entry_button", "base")
	var basis_entry: Button = basis_rail.call("entry_button", "base")
	_check(absf(star_entry.size.y - basis_entry.size.y) <= 1.0, "Eintraege gleich hoch (%.1f / %.1f)" % [star_entry.size.y, basis_entry.size.y])
	var was_collapsed := bool(rail.call("is_collapsed"))
	rail.call("toggle_collapsed")
	var fresh: Control = RAIL.new()
	root.add_child(fresh)
	await _frames(2)
	_check(bool(fresh.call("is_collapsed")) == (not was_collapsed) and int(rail.call("current_width")) == int(fresh.call("current_width")), "Einklappen gilt geteilt: neue Basis-Leiste uebernimmt den Zustand der Sternkarte")
	rail.call("set_collapsed", was_collapsed)
	fresh.queue_free()
	basis_rail.queue_free()
	_check(String(rail.call("active_id")) == "map", "Leiste: Sternkarte ist aktiv (%s)" % String(rail.call("active_id")))
	var mission_row: Control = (rail.call("entry_button", "mission") as Control).get_parent()
	var squad_row: Control = (rail.call("entry_button", "squad") as Control).get_parent()
	_check(not mission_row.visible and squad_row.visible, "Im Orbit: Leiste zeigt Trupp statt Flugdeck")
	(rail.call("entry_button", "squad") as Button).pressed.emit()
	await _frames(2)
	_check(calls.size() > 0 and String(calls[-1].operation) == "space_open_operations", "Leiste Trupp: alter Befehlsweg space_open_operations (%s)" % str(calls.back() if not calls.is_empty() else {}))
	(rail.call("entry_button", "base") as Button).pressed.emit()
	await _frames(2)
	_check(String(calls[-1].operation) == "open_location_view" and String(calls[-1].payload.get("location_id", "")) == "homebase", "Leiste Basis: open_location_view homebase")
	# Korrektur 1: Karte randlos HINTER Kopfzeile und Leiste (wie die Heimatbasis).
	var backdrop: Control = view.find_child("MapBackdrop", true, false)
	_check(backdrop != null and backdrop.is_ancestor_of(canvas) and backdrop.get_index() < header.get_parent().get_index(), "Karte liegt in einer Ebene hinter Kopfzeile und Leiste")
	_check(canvas.get_global_rect().position.distance_to(Vector2.ZERO) <= 1.0 and canvas.size.x >= 1279.0 and canvas.size.y >= 719.0, "Karte fuellt den ganzen Bildschirm (%s)" % str(canvas.get_global_rect()))
	var free: Rect2 = canvas.call("get_view_rect")
	_check(free.position.x >= float(rail.call("current_width")) and free.position.y >= 32.0 and free.has_area(), "Freie Kartenflaeche liegt rechts der Leiste und unter der Kopfzeile (%s)" % str(free))
	var band: Control = view.find_child("DetailsPanel", true, false)
	var band_rect := band.get_global_rect()
	_check(free.size.x >= 760.0, "Sternkarte nutzt bei 1280 die zusätzliche Breite (%s)" % str(free))
	_check(band_rect.position.y >= free.end.y and band_rect.end.y <= 720.0, "Schiff und Kurs liegen im unteren Band (%s)" % str(band_rect))
	var tree_box: StyleBox = (view.get("_navigation") as Control).get_theme_stylebox("panel")
	# UI-Baukasten (Paket 2a): Spalten als Panzerplatte mit Stahlkante; Grund weiterhin hoechstens 60 % deckend.
	if UiKit.is_active(view.get("_navigation")):
		_check(_kit_column_ok(tree_box), "Systembaum: durchscheinende Kitspalte (Grund-Alpha <= 0,6)")
	else:
		_check(tree_box is StyleBoxFlat and (tree_box as StyleBoxFlat).bg_color.a <= 0.6 and (tree_box as StyleBoxFlat).border_width_left == 0, "Systembaum: durchscheinende Spalte (Alpha <= 0,6) ohne Rand")
	var details_box: StyleBox = (view.get("_details") as Control).get_theme_stylebox("panel")
	if UiKit.is_active(view.get("_details")):
		_check(_kit_column_ok(details_box), "Zielkarte durchscheinende Kitspalte (Grund-Alpha <= 0,6)")
	else:
		_check(details_box is StyleBoxFlat and (details_box as StyleBoxFlat).bg_color.a <= 0.601,"Zielkarte rechts durchscheinend (Alpha <= 0,6)")
	_check(int((view.get("_navigation") as Tree).get_theme_constant("draw_guides")) == 0, "Systembaum: keine Linie unter jeder Zeile")
	var old_title: Node = view.find_child("CloseStarMap", true, false)
	_check(old_title != null and not (old_title as Control).is_visible_in_tree(), "Alter Kopf-Knopf CloseStarMap bleibt als Knoten, ist im Rahmen unsichtbar")
	await _close()


# ---------------------------------------------------------------- Schublade verschluckt keinen Kartenklick
func _drawer_click_checks() -> void:
	await _open(_build_state("orbit", "moon_orbit", "satellite_crash"))
	var rail: Control = view.find_child("NavigationColumn", true, false)
	var drawer: Control = view.find_child("ShellDrawer", true, false)
	(rail.call("entry_button", "fuel") as Button).pressed.emit()
	await _wait(0.3)
	_check(String(drawer.call("current_id")) == "fuel", "Leiste Reichweite oeffnet die Schublade (%s)" % String(drawer.call("current_id")))
	var fuel: Control = view.find_child("FuelReachability", true, false)
	_check(fuel != null and fuel.is_visible_in_tree() and drawer.is_ancestor_of(fuel), "Treibstoff-Tafel steht in der Schublade")
	_check(String(rail.call("active_id")) == "fuel", "Leiste markiert Reichweite als aktiv")
	var panel: Control = drawer.call("active_panel")
	var panel_rect: Rect2 = panel.get_global_rect()
	var target := ""
	var view_rect: Rect2 = canvas.call("get_view_rect")
	var free := Rect2(canvas.get_global_rect().position + view_rect.position, view_rect.size)
	for orbit_id in ["planet_orbit", "glut_1a_orbit", "glut_1b_orbit", "polisa_orbit", "moon_orbit"]:
		var point := _marker_point(orbit_id)
		if not panel_rect.has_point(point) and free.grow(-12.0).has_point(point):
			target = orbit_id
			break
	_check(not target.is_empty(), "Ein Orbitmarker liegt neben der offenen Schublade")
	if not target.is_empty():
		_click(_marker_point(target))
		await _frames(2)
		_check(String(_pending().get("orbit_id", "")) == target, "Klick neben der offenen Schublade erreicht die Karte (Ziel %s vorgemerkt: %s)" % [target, str(_pending())])
	view.call("_discard_preview")
	await _frames(1)
	var inside := panel_rect.position + Vector2(panel_rect.size.x * 0.5, panel_rect.size.y - 20.0)
	_click(inside)
	await _frames(2)
	_check(_pending().is_empty(), "Klick in die Schublade geht nicht an die Karte darunter")
	(rail.call("entry_button", "fuel") as Button).pressed.emit()
	await _wait(0.3)
	_check(String(drawer.call("current_id")).is_empty() and fuel.get_parent() != null and not drawer.is_ancestor_of(fuel), "Zweiter Klick schliesst die Schublade, Tafel ist zurueck im Zielfeld")
	await _close()


# ---------------------------------------------------------------- Ortsschilder
## Wichtige Orte haben ein Schild; kein Schild ueberlappt ein anderes; keine Fuehrungslinie kreuzt ein fremdes Schild.
func _label_geometry(tag: String) -> void:
	var labels: Dictionary = canvas.call("get_location_labels")
	var missing: Array = []
	var overlaps: Array = []
	var crossings: Array = []
	var covers: Array = []
	var obstacles: Array = canvas.call("label_obstacles")
	var ids: Array = labels.keys()
	for i in ids.size():
		var a: Dictionary = labels[ids[i]]
		if int(a.get("priority", 3)) <= 2 and not bool(a.visible): missing.append(ids[i])
		if not bool(a.visible): continue
		for obstacle: Rect2 in obstacles:
			if Rect2(a.rect).intersects(obstacle) and not obstacle.has_point(Vector2(a.anchor)): covers.append(String(ids[i]))
		for j in ids.size():
			if i == j: continue
			var b: Dictionary = labels[ids[j]]
			if not bool(b.visible): continue
			if j > i and Rect2(a.rect).intersects(Rect2(b.rect)): overlaps.append("%s/%s" % [ids[i], ids[j]])
			if canvas.call("_segment_hits_rect", Vector2(a.anchor), Vector2(a.attach), Rect2(b.rect).grow(-1.0)): crossings.append("%s>%s" % [ids[i], ids[j]])
	_check(missing.is_empty() and not labels.is_empty(), "%s: wichtige Orte (Auftrag, Handel, Gueter, Auswahl) tragen ihr Schild (fehlt: %s)" % [tag, str(missing)])
	_check(overlaps.is_empty(), "%s: Schilder ueberlappen nicht (%s)" % [tag, str(overlaps)])
	var stack_rects: Array = canvas.call("get_stack_rects")
	var stack_clash: Array = []
	for i in stack_rects.size():
		for j in range(i + 1, stack_rects.size()):
			if Rect2(stack_rects[i]).intersects(Rect2(stack_rects[j])): stack_clash.append("%d/%d" % [i, j])
	_check(stack_clash.is_empty() and not stack_rects.is_empty(), "%s: Stapel ueberdecken sich nicht, Rechtecke paarweise ohne Schnitt (%d Stapel, Treffer %s)" % [tag, stack_rects.size(), str(stack_clash)])
	# I7: Planetenpille steht ganz oben im Stapel (Rechteck-Oberkante), Kartenpillen darunter und eingerueckt; Pillen untereinander ohne Schnitt.
	var pills: Array = canvas.call("get_body_pills")
	var top_ok := not pills.is_empty()
	var indent_ok := true
	var near_bad: Array = []
	var hex_cuts: Array = []
	for pill: Dictionary in pills:
		if int(pill.depth) != 0: continue
		var own_stack := Rect2()
		for stack_rect in stack_rects:
			if Rect2(stack_rect).has_point(Rect2(pill.rect).get_center()): own_stack = stack_rect
		if not is_equal_approx(Rect2(pill.rect).position.y, own_stack.position.y): top_ok = false
		var body_center: Vector2 = pill.anchor
		var body_radius := maxf(12.0, float(definition.bodies[String(pill.id)].radius) * float(canvas.call("_pixels_per_unit")))
		var gap := Vector2(maxf(maxf(own_stack.position.x - body_center.x, body_center.x - own_stack.end.x), 0.0), maxf(maxf(own_stack.position.y - body_center.y, body_center.y - own_stack.end.y), 0.0)).length()
		# I8: eng (1,5 x Radius + 16 px statt + 90 px). Platz schafft die Anzeige-Spreizung der Monde, nicht weites Ausweichen.
		if gap > body_radius * 1.5 + 16.0: near_bad.append("%s %.0f>%.0f Koerper %s Stapel %s Flaeche %s alle %s" % [pill.id, gap, body_radius * 1.5 + 16.0, str(body_center.round()), str(own_stack), str(canvas.call("get_view_rect")), str(stack_rects)])
		if canvas.call("_hex_clash", own_stack, String(pill.id)): hex_cuts.append(String(pill.id))
		for id in labels:
			var entry: Dictionary = labels[id]
			if not bool(entry.visible) or not own_stack.has_point(Rect2(entry.rect).get_center()): continue
			if Rect2(entry.rect).position.y <= Rect2(pill.rect).position.y or Rect2(entry.rect).position.x < Rect2(pill.rect).position.x + 17.0: indent_ok = false
	_check(top_ok, "%s: Pille des Planeten steht ganz oben in seinem Stapel (%d Planetenpillen)" % [tag, pills.size()])
	_check(indent_ok, "%s: Kartenpillen stehen unter der Planetenpille und eingerueckt wie im Baum" % tag)
	_check(near_bad.is_empty(), "%s: jeder Stapel steht direkt neben seinem Koerper, Abstand <= 1,5 x Radius + 16 px (%s)" % [tag, str(near_bad)])
	if not near_bad.is_empty():
		var where := {}
		for body_id in definition.bodies: where[body_id] = Vector2(canvas.map_to_screen(GRID.pair(definition.bodies[body_id].position))).round()
		print("  Lage %s: Koerper %s Hindernisse %s Spreizung %s" % [tag, str(where), str(canvas.call("_stack_blockers")), str(canvas.call("get_spread_systems"))])
	_check(hex_cuts.is_empty(), "%s: kein Koerper-Sechseck schneidet einen fremden Stapel (%s)" % [tag, str(hex_cuts)])
	# I8: Stapel decken weder Schiffsmarken noch Warpblasen-Text; Schiffsnamen-Schilder liegen nicht auf Stapeln.
	var ship_hits: Array = []
	for mark: Dictionary in canvas.call("get_ship_marks"):
		for stack_rect in stack_rects:
			if Rect2(stack_rect).intersects(Rect2(mark.mark_rect)): ship_hits.append("%s Marke" % mark.craft_id)
			if Rect2(stack_rect).intersects(Rect2(mark.rect)): ship_hits.append("%s Name" % mark.craft_id)
	for bubble: Dictionary in canvas.call("get_warp_bubbles"):
		for stack_rect in stack_rects:
			if Rect2(stack_rect).intersects(Rect2(bubble.plate)): ship_hits.append("%s Warptext" % bubble.craft_id)
	_check(ship_hits.is_empty(), "%s: kein Stapel ueber Schiffsmarke, Schiffsname oder Warpblasen-Text (%s)" % [tag, str(ship_hits)])
	# Korrektur 4: Koerpernamen frei, Linien kreuzen sich nicht, jede Kapsel mit Gueter- oder Neutralzeichen.
	var caption_hits: Array = []
	var markers: Array = canvas.call("marker_rects")
	for caption in canvas.find_children("*Caption", "Label", false, false):
		var rect := Rect2((caption as Label).position, (caption as Label).size)
		if not (caption as Label).visible or (caption as Label).text.is_empty(): continue
		for marker: Rect2 in markers:
			if rect.intersects(marker): caption_hits.append("%s/Marker" % caption.name)
		for id in labels:
			var entry: Dictionary = labels[id]
			if not bool(entry.visible): continue
			if Rect2(entry.rect).intersects(rect): caption_hits.append("%s/%s" % [caption.name, id])
			if canvas.call("_segment_hits_rect", Vector2(entry.anchor), Vector2(entry.attach), rect.grow(-1.0)): caption_hits.append("%s/Linie %s" % [caption.name, id])
	var line_crossings: Array = []
	var no_icon: Array = []
	for i in ids.size():
		var a: Dictionary = labels[ids[i]]
		if not bool(a.visible): continue
		if Array(a.goods).is_empty() and not bool(a.get("unknown_goods", false)): no_icon.append(ids[i])
		for j in range(i + 1, ids.size()):
			var b: Dictionary = labels[ids[j]]
			if not bool(b.visible) or Vector2(a.anchor).is_equal_approx(Vector2(b.anchor)): continue
			if Geometry2D.segment_intersects_segment(Vector2(a.anchor), Vector2(a.attach), Vector2(b.anchor), Vector2(b.attach)) != null: line_crossings.append("%s/%s" % [ids[i], ids[j]])
	_check(no_icon.is_empty(), "%s: jede Kapsel mit Gueterzeichen oder Neutralzeichen (%s)" % [tag, str(no_icon)])
	_spread_checks(tag)


## I8: Anzeige-Spreizung. Umkehrbar (Rundweg), Klicks treffen dieselben Zellen wie ohne Spreizung, Monde in der Uebersicht gespreizt.
func _spread_checks(tag: String) -> void:
	var systems: Array = canvas.call("get_spread_systems")
	var planet_system: Dictionary = {}
	for system: Dictionary in systems:
		if String(system.id) == "planet": planet_system = system
	_check(not planet_system.is_empty() and float(planet_system.amount) > 1.0, "%s: Mare Nostrum hat eine Anzeige-Spreizung (%s)" % [tag, str(planet_system)])
	var free: Rect2 = canvas.call("get_view_rect")
	var worst_screen := 0.0
	for ix in 17:
		for iy in 11:
			var point := free.position + free.size * Vector2(float(ix) / 16.0, float(iy) / 10.0)
			worst_screen = maxf(worst_screen, Vector2(canvas.map_to_screen(canvas.screen_to_map(point))).distance_to(point))
	_check(worst_screen < 0.05, "%s: Rundweg Leinwand -> Karte -> Leinwand ist die Identitaet (groesster Fehler %.4f px)" % [tag, worst_screen])
	var data_points: Array = []
	for body_id in definition.bodies: data_points.append(GRID.pair(definition.bodies[body_id].position))
	for orbit_id in definition.orbits:
		for marker: Dictionary in definition.orbits[orbit_id].markers: data_points.append(GRID.normalized(GRID.cell_from_record(marker)))
	var worst_map := 0.0
	for point: Vector2 in data_points:
		worst_map = maxf(worst_map, ((Vector2(canvas.screen_to_map(canvas.map_to_screen(point))) - point) * GRID.EXTENT).length())
	_check(worst_map < 0.001, "%s: Rundweg Karte -> Leinwand -> Karte ist die Identitaet (groesster Fehler %.6f Einheiten)" % [tag, worst_map])
	# Streng steigend je Strahl (umkehrbar): Anzeigeabstand waechst mit dem Datenabstand, in jeder Richtung um den Planeten.
	var monotone := true
	if not planet_system.is_empty():
		var center: Vector2 = planet_system.center
		var shown_center: Vector2 = Vector2(canvas.call("display_point", center / GRID.EXTENT)) * GRID.EXTENT
		for angle_index in 24:
			var direction := Vector2.from_angle(TAU * float(angle_index) / 24.0)
			var last := -1.0
			for step in 160:
				var radius := float(planet_system.r3) * 1.05 * float(step) / 159.0
				var shown: Vector2 = canvas.call("display_point", (center + direction * radius) / GRID.EXTENT)
				var distance := (shown * GRID.EXTENT).distance_to(shown_center)
				if distance <= last: monotone = false
				last = distance
	_check(monotone, "%s: Spreizung streng steigend in jeder Richtung (also umkehrbar)" % tag)
	# Klick auf Koerper, Orbitmarker und Kartenpunkte trifft dieselbe Zelle wie vor der Spreizung.
	var missed: Array = []
	for body_id in definition.bodies:
		var point := GRID.pair(definition.bodies[body_id].position)
		if canvas.screen_to_hex(canvas.map_to_screen(point)) != GRID.cell_at(point): missed.append(body_id)
		if String(canvas.call("body_at", canvas.map_to_screen(point))) != String(body_id) and String(definition.bodies[body_id].get("kind", "")) != "station": missed.append("%s body_at" % body_id)
	for orbit_id in definition.orbits:
		var body_point := GRID.pair(definition.bodies[definition.orbits[orbit_id].body_id].position)
		var hex_target: Dictionary = canvas.call("orbit_hex_at", canvas.map_to_screen(body_point))
		if String(hex_target.get("orbit_id", "")) != String(orbit_id): missed.append("%s Sechseck" % orbit_id)
		for marker: Dictionary in definition.orbits[orbit_id].markers:
			var cell := GRID.cell_from_record(marker)
			if canvas.screen_to_hex(canvas.map_to_screen(GRID.normalized(cell))) != cell: missed.append("%s %s" % [orbit_id, marker.id])
	for node in canvas.find_children("PlanetSite_*", "Button", true, false):
		var id := String(node.name).trim_prefix("PlanetSite_")
		var point: Vector2 = canvas.call("location_map_point", id)
		if point == Vector2.ZERO: continue
		if canvas.screen_to_hex(canvas.map_to_screen(point)) != GRID.cell_at(point): missed.append("Karte %s" % id)
	_check(missed.is_empty(), "%s: Klick auf jeden Koerper, OM-Marker und Kartenpunkt trifft ihn (gleiche Zelle wie ohne Spreizung) (%s)" % [tag, str(missed)])
	# In der Uebersicht stehen die Monde weiter weg als ohne Spreizung; Mondbahnen bleiben Kreise (Radius + Spreizung).
	if not planet_system.is_empty():
		var planet := GRID.pair(definition.bodies.planet.position)
		var shown_planet: Vector2 = canvas.call("display_point", planet)
		var spread_ok := true
		for moon_id in ["glut_1a", "glut_1b", "moon"]:
			var moon := GRID.pair(definition.bodies[moon_id].position)
			var plane_true := ((moon - planet) * GRID.EXTENT).length()
			var plane_shown := ((Vector2(canvas.call("display_point", moon)) - shown_planet) * GRID.EXTENT).length()
			if absf(plane_shown - plane_true - float(planet_system.amount)) > 0.01: spread_ok = false
		_check(spread_ok, "%s: Monde von Mare Nostrum um genau die Spreizung (%.1f Einheiten) weiter draussen, Bahnen bleiben Kreise" % [tag, float(planet_system.amount)])
		var sun := GRID.pair(definition.bodies.sun.position)
		_check(Vector2(canvas.call("display_point", sun)).distance_to(sun) < 0.000001, "%s: die Sonne bleibt in der Anzeige an ihrem Platz" % tag)

func _label_checks() -> void:
	await _open(_build_state("grounded", "moon_orbit", "satellite_crash"))
	canvas.call("show_overview", false)
	await _frames(2)
	var view_rect: Rect2 = canvas.call("get_view_rect")
	var cut: Array = []
	for body_id in definition.bodies:
		if not view_rect.has_point(canvas.map_to_screen(GRID.pair(definition.bodies[body_id].position))): cut.append(body_id)
	_check(cut.is_empty(), "Gesamtansicht bei 1280: alle Koerper in der freien Kartenflaeche (angeschnitten: %s)" % str(cut))
	var labels: Dictionary = canvas.call("get_location_labels")
	_label_geometry("1280")
	var amber: Array = []
	for id in labels:
		if bool(labels[id].visible) and Color(canvas.call("label_edge_color", String(id))).is_equal_approx(UiTokens.AMBER) and String(id) != "satellite_crash": amber.append(id)
	_check(amber.is_empty(), "Schilder ohne Amber ausser am gewaehlten Ort (%s)" % str(amber))
	var amber_markers: Array = []
	for id in labels:
		if Color(canvas.call("location_marker_color", String(id))).is_equal_approx(UiTokens.AMBER) and String(id) != "satellite_crash": amber_markers.append(id)
	_check(amber_markers.is_empty() and Color(canvas.call("location_marker_color", "satellite_crash")).is_equal_approx(UiTokens.AMBER), "Ortsmarker gedaempft, Amber nur am gewaehlten Ort (%s)" % str(amber_markers))
	var capsules: Array = []
	for caption in canvas.find_children("*Caption", "Label", false, false):
		if (caption as Label).has_theme_stylebox_override("normal"): capsules.append(caption.name)
	_check(capsules.is_empty(), "Koerpernamen ohne Kapsel (%s)" % str(capsules))
	_check(Color(canvas.call("ship_icon_color")).is_equal_approx(UiTokens.TEXT), "Schiffsmarke hell (TEXT)")
	var tree_icon := FileAccess.get_file_as_string("res://Assets/curated/smart_mobile_icons/orbit_map.svg")
	_check(not tree_icon.contains("M14 15V7") and tree_icon.contains("ellipse"), "Systembaum: OM-Plakette ist ein Strichzeichen, keine Buchstaben")
	_check(int(canvas.get("LABEL_FONT_SIZE")) >= 14 and int(canvas.get("HOME_FONT_SIZE")) >= 14, "Gezeichnete Schriften der Karte >= 14")
	var crash: Dictionary = labels.get("satellite_crash", {})
	_check(bool(crash.get("visible", false)), "Uebersicht: gewaehlter Ort mit Auftrag traegt sein Schild")
	_check(Array(crash.get("goods", [])).has("gut_erz") and Array(crash.get("goods", [])).has("gut_bergung"), "Aschental: Gueterzeichen Erz und Bergung aus location_resources (%s)" % str(crash.get("goods", [])))
	var trade_goods: Array = Array(Dictionary(labels.get("trade_outpost", {})).get("goods", []))
	_check(trade_goods.has("gut_waren") and trade_goods.has("gut_erz"), "Kestrel: Handelsware und Erz (%s)" % str(trade_goods))
	var all_icons := true
	for id in ["gut_erz", "gut_bergung", "gut_waffen", "gut_schiffsteile", "gut_waren", "orbit", "treibstoff", "jobs", "base"]:
		if ICONS.get_icon(id) == null: all_icons = false
	_check(all_icons, "Alle Zeichen der Sternkarte laden (Strichzeichen 24x24)")
	var rect: Rect2 = crash.get("rect", Rect2())
	_check(rect.size.x >= 2.0 * 20.0 + 40.0 and rect.size.y >= 28.0, "Schild hat Platz fuer zwei Gueterzeichen (20 px) und den Namen (%s)" % str(rect.size))
	_check(SCREEN.goods_for("fortified_outpost").is_empty(), "Ort ohne Daten bekommt keine erfundenen Gueter")
	await _close()


# ---------------------------------------------------------------- Kurslinie und Reichweitenring
func _course_checks() -> void:
	await _open(_build_state("orbit", "moon_orbit", "satellite_crash"))
	_check(not bool(Dictionary(view.call("get_reach_ring")).get("visible", true)), "Ohne Ziel kein Reichweitenring")
	_click(_marker_point("planet_orbit"))
	await process_frame
	var reveal := float(canvas.call("get_preview_reveal"))
	_check(not _pending().is_empty() and reveal < 1.0, "Kurslinie beginnt zu wachsen (%.2f)" % reveal)
	await _wait(0.45)
	_check(is_equal_approx(float(canvas.call("get_preview_reveal")), 1.0), "Kurslinie steht nach T_300 ganz")
	view.call("refresh")
	await _frames(2)
	_check(is_equal_approx(float(canvas.call("get_preview_reveal")), 1.0), "Auffrischen mit demselben Ziel setzt die Linie nicht neu an")
	var ring: Dictionary = view.call("get_reach_ring")
	_check(bool(ring.get("visible", false)) and float(ring.get("radius", 0.0)) > 0.0, "Nach Zielwahl: Reichweitenring sichtbar (%s)" % str(ring))
	await _wait(0.2)
	var bounds: Rect2 = canvas.call("course_bounds")
	var free: Rect2 = canvas.call("get_view_rect")
	_check(free.grow(2.0).has_point(canvas.map_to_screen(bounds.position)) and free.grow(2.0).has_point(canvas.map_to_screen(bounds.end)), "Nach Zielwahl: Kurs und Ring passen ganz in die freie Kartenflaeche")
	view.call("_discard_preview")
	await _frames(2)
	_check(not bool(Dictionary(view.call("get_reach_ring")).get("visible", true)), "Ziel verworfen: Ring weg")
	UiMotion.set_reduced(true)
	_click(_marker_point("glut_1a_orbit"))
	await process_frame
	_check(is_equal_approx(float(canvas.call("get_preview_reveal")), 1.0), "Bewegungen reduziert: Kurslinie sofort ganz")
	UiMotion.set_reduced(false)
	await _close()


# ---------------------------------------------------------------- Filter
func _filter_checks() -> void:
	await _open(_build_state("orbit", "moon_orbit", "satellite_crash"))
	var row: Control = view.find_child("MapFilters", true, false)
	_check(row != null and row.is_visible_in_tree() and row.get_child_count() == 3, "Drei Filterknoepfe ueber der Karte")
	view.call("set_map_filter", "trade", true)
	await _frames(2)
	_check(bool(canvas.call("location_matches_filters", "trade_outpost")) and not bool(canvas.call("location_matches_filters", "satellite_crash")), "Filter Handel: Kestrel passt, Aschental nicht")
	_check(String(view.call("filter_count_text")) == "1 von 4 Karten mit Handel", "Filter-Zaehlzeile unter den Chips (%s)" % String(view.call("filter_count_text")))
	_check(is_equal_approx(float(canvas.call("location_marker_alpha", "satellite_crash")), 0.25) and is_equal_approx(float(canvas.call("location_marker_alpha", "trade_outpost")), 1.0), "Gefilterte Orte bleiben als Marker mit 0,25 sichtbar")
	var labels: Dictionary = canvas.call("get_location_labels")
	_check(bool(Dictionary(labels.get("trade_outpost", {})).get("visible", false)) and not bool(Dictionary(labels.get("satellite_crash", {})).get("visible", true)), "Filter Handel: nur passende Orte tragen ein Schild")
	view.call("set_map_filter", "trade", false)
	view.call("set_map_filter", "jobs", true)
	await _frames(2)
	_check(bool(canvas.call("location_matches_filters", "satellite_crash")) and not bool(canvas.call("location_matches_filters", "fortified_outpost")), "Filter Auftraege: Ort mit Auftrag passt")
	view.call("set_map_filter", "jobs", false)
	view.call("set_map_filter", "reach", true)
	await _frames(2)
	_check(not bool(canvas.call("location_matches_filters", "fortified_outpost")) and not bool(canvas.call("location_matches_filters", "relay_ridge")) and bool(canvas.call("location_matches_filters", "trade_outpost")), "Filter Erreichbar: nur Orte mit gedecktem Hinweg")
	_check(bool(Dictionary(view.call("get_reach_ring")).get("visible", false)), "Filter Erreichbar zeigt den Ring")
	var chip := view.find_child("MapFilter_reach", true, false) as Button
	_check(chip.button_pressed and chip.icon == ICONS.get_icon("haken"), "Filter-Chip Ein: gedrueckt mit Haken-Zeichen")
	if UiKit.is_active(chip):
		# UI-Baukasten: Ein = Umschaltplatte mit Leuchtstreifen, Aus = erhabene Metallplatte (anklickbar).
		_check(_kit_file(chip.get_theme_stylebox("pressed")) == "knopf_aktiv.svg", "Filter-Chip Ein: Kit-Umschaltplatte mit Leuchtstreifen")
		_check(_kit_file(chip.get_theme_stylebox("normal")) == "knopf_normal.svg", "Filter-Chip Aus: Kit-Metallplatte (anklickbar)")
	else:
		var on_box := chip.get_theme_stylebox("pressed") as StyleBoxFlat
		var off_box := chip.get_theme_stylebox("normal") as StyleBoxFlat
		_check(on_box != null and on_box.border_color.is_equal_approx(UiTokens.AMBER) and on_box.border_width_left >= 1 and on_box.bg_color.is_equal_approx(UiTokens.SURFACE_3), "Filter-Chip Ein: SURFACE_3 mit Amber-Rand")
		_check(off_box != null and off_box.border_width_left >= 1 and off_box.border_color.is_equal_approx(UiTokens.LINE), "Filter-Chip Aus: Rand LINE (anklickbar)")
	view.call("set_map_filter", "reach", false)
	await _frames(2)
	_check(Array(canvas.call("get_filters")).is_empty(), "Alle Filter aus")
	# Befehlsleiste Teil 3: Aus zeigt das gerenderte Icon (20 px), Ein weiter den Haken.
	var render_icons := preload("res://scripts/ui/command_icon_set.gd")
	var chip_notes: PackedStringArray = []
	for pair in [["jobs", "auftraege"], ["trade", "handel"], ["reach", "erreichbar"]]:
		var off_chip := view.find_child("MapFilter_" + String(pair[0]), true, false) as Button
		if off_chip == null or off_chip.icon == null or off_chip.icon != render_icons.get_icon(String(pair[1])) or off_chip.get_theme_constant("icon_max_width") != 20:
			chip_notes.append(String(pair[0]))
	_check(chip_notes.is_empty(), "Filter-Chips Aus: gerenderte Icons Auftraege, Handel, Erreichbar in 20 px (falsch: %s)" % ", ".join(chip_notes))
	# Bildbeleg (nur gerendert, SB_BILD_DIR gesetzt): Chipzeile Aus und mit Handel Ein.
	var bild_dir := OS.get_environment("SB_BILD_DIR")
	if not bild_dir.is_empty() and DisplayServer.get_name() != "headless":
		await _frames(3)
		root.get_texture().get_image().save_png(bild_dir.path_join("sternkarte_filter_aus.png"))
		view.call("set_map_filter", "trade", true)
		await _frames(3)
		root.get_texture().get_image().save_png(bild_dir.path_join("sternkarte_filter_handel_ein.png"))
		view.call("set_map_filter", "trade", false)
		await _frames(2)
	await _close()


# ---------------------------------------------------------------- Schriftzeichen, Knopfbreiten, 1280
func _glyph_and_width_checks() -> void:
	await _open(_build_state("orbit", "moon_orbit", "satellite_crash"))
	_click(_marker_point("planet_orbit"))
	await _wait(0.4)
	var glyph_hits: Array = []
	var small_fonts: Array = []
	var narrow: Array = []
	var outside: Array = []
	var bounds := Rect2(Vector2.ZERO, Vector2(1280, 720)).grow(1.0)
	for node in view.find_children("*", "Control", true, false):
		var control := node as Control
		if not control.is_visible_in_tree(): continue
		var text := ""
		if control is Button: text = (control as Button).text
		elif control is Label: text = (control as Label).text
		for glyph in GLYPHS:
			if text.contains(glyph): glyph_hits.append(String(control.name) + ":" + text.left(20))
		if text.strip_edges() in ["OM", "DM"]: glyph_hits.append(String(control.name) + ":" + text)
		if (control is Button or control is Label) and not text.is_empty() and control.get_theme_font_size("font_size") < 14: small_fonts.append("%s %d" % [control.name, control.get_theme_font_size("font_size")])
		if control is Button and not text.is_empty() and not (control as Button).clip_text:
			var button := control as Button
			var font: Font = button.get_theme_font("font")
			var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, button.get_theme_font_size("font_size")).x
			if button.size.x + 1.0 < width: narrow.append("%s %.0f<%.0f" % [button.name, button.size.x, width])
		if (control is Button or control is Label) and not canvas.is_ancestor_of(control) and not bounds.encloses(control.get_global_rect()):
			outside.append("%s %s" % [control.name, str(control.get_global_rect())])
	_check(glyph_hits.is_empty(), "Keine Schriftzeichen als Zeichen/Marker, kein OM/DM-Text (%s)" % str(glyph_hits))
	_check(small_fonts.is_empty(), "Alle sichtbaren Schriften >= 14 (%s)" % str(small_fonts))
	var site_texts := true
	for node in canvas.find_children("PlanetSite_*", "Button", true, false):
		if not (node as Button).text.is_empty(): site_texts = false
	_check(site_texts, "Ortsmarker-Knoepfe tragen keinen Text mehr (Marker werden gezeichnet)")
	_check(narrow.is_empty(), "Knoepfe mindestens so breit wie ihr Text (%s)" % str(narrow))
	_check(outside.is_empty(), "Bei 1280 x 720 ragt nichts aus dem Bild (%s)" % str(outside))
	await _close()


# ---------------------------------------------------------------- Wanderndes Schiff, Zoom
func _ship_and_zoom_checks() -> void:
	var travel_state := _build_state("quantum", "moon_orbit", "satellite_crash")
	await _open(travel_state)
	var start: Vector2 = GRID.pair(state.space_travel.position)
	var moved := start + Vector2(0.02, 0.0)
	state.space_travel.position = [moved.x, moved.y]
	view.call("refresh")
	await process_frame
	var shown: Vector2 = canvas.call("ship_display_point", "ship", moved)
	_check(shown.distance_to(moved) > 0.0005, "Wanderndes Schiff: Marke gleitet zur neuen Position (noch %.4f entfernt)" % shown.distance_to(moved))
	await _wait(0.8)
	shown = canvas.call("ship_display_point", "ship", moved)
	_check(shown.distance_to(moved) < 0.0005, "Wanderndes Schiff: Marke erreicht die gemeldete Position (%.5f)" % shown.distance_to(moved))
	var far := moved + Vector2(0.2, 0.0)
	state.space_travel.position = [far.x, far.y]
	view.call("refresh")
	await process_frame
	_check(Vector2(canvas.call("ship_display_point", "ship", far)).distance_to(far) < 0.0005, "Grosser Sprung: Marke springt sofort")
	await _close()
	await _open(_build_state("orbit", "moon_orbit", "satellite_crash"))
	var zoom_before := float(canvas.call("get_camera_snapshot").zoom)
	var overview_amount := 0.0
	for system: Dictionary in canvas.call("get_spread_systems"): overview_amount = maxf(overview_amount, float(system.amount))
	canvas.call("zoom_to_body", "planet")
	await process_frame
	_check(bool(canvas.call("is_camera_gliding")), "Zoom System -> Planet gleitet")
	await _wait(0.45)
	var middle: Vector2 = canvas.call("map_to_screen", GRID.pair(definition.bodies.planet.position))
	_check(float(canvas.call("get_camera_snapshot").zoom) > zoom_before * 1.5 and middle.distance_to(Vector2(canvas.call("view_center"))) <= 6.0, "Nach dem Gleiten: hineingezoomt, Planet in der Mitte der freien Flaeche")
	var close_amount := 0.0
	for system: Dictionary in canvas.call("get_spread_systems"): close_amount = maxf(close_amount, float(system.amount))
	_check(close_amount * float(canvas.call("_pixels_per_unit")) <= float(canvas.call("spread_pixels")) + 0.01 and close_amount < overview_amount, "I8: hineingezoomt weniger gespreizt als in der Uebersicht (Spreizung %.2f gegen %.2f Einheiten, hoechstens SPREAD_PX Bildpunkte)" % [close_amount, overview_amount])
	_spread_checks("Zoom Planet")
	canvas.call("reset_camera")
	UiMotion.set_reduced(true)
	canvas.call("zoom_to_body", "planet")
	_check(not bool(canvas.call("is_camera_gliding")) and float(canvas.call("get_camera_snapshot").zoom) > zoom_before * 1.5, "Reduziert: Zoom sofort am Ziel")
	UiMotion.set_reduced(false)
	await _close()


# ---------------------------------------------------------------- OM-Karte
func _orbit_checks() -> void:
	var orbit_state := _build_state("orbit", "moon_orbit", "satellite_crash")
	await _open(orbit_state, true)
	view.set("_orbit_craft_id", "ship")
	view.call("_refresh_orbit_projection")
	var rail: Control = view.find_child("NavigationColumn", true, false)
	var orbit_entry: Button = rail.call("entry_button", "orbit")
	view.call("refresh")
	await _frames(2)
	_check(not orbit_entry.disabled, "Leiste OM-Karte frei, wenn ein lokaler Orbitbereich da ist")
	var details: Control = view.find_child("DetailsPanel", true, false)
	var select_ship: Control = view.find_child("FleetCraftSelector", true, false)
	view.call("_preview_jump", "planet_orbit", "orbit_1", false)
	var pending_before := _pending().duplicate(true)
	orbit_entry.pressed.emit()
	await _wait(0.3)
	_check(bool(view.get("_orbit_visible")), "Leiste OM-Karte oeffnet die Orbit-Ansicht")
	var header: Control = view.find_child("ShellHeader", true, false)
	_check(String(header.call("path_text")).ends_with("Orbit"), "Kopfzeile: oben der Name des OM (%s)" % String(header.call("path_text")))
	_check(String(rail.call("active_id")) == "orbit", "Leiste markiert OM-Karte")
	var card: Control = view.find_child("ShipCard_ship", true, false)
	var column: Control = view.find_child("OrbitShipColumn", true, false)
	_check(column != null and column.is_visible_in_tree() and card != null and card.is_visible_in_tree() and column.is_ancestor_of(card), "OM-Karte: links Schiffe als Karten (aufgeklappt)")
	var card_name := card.find_child("Name", true, false) as Label if card != null else null
	_check(card_name != null and card_name.get_theme_font_size("font_size") == UiTokens.FONT_20 and card.find_child("Sprit", true, false) != null and card.find_child("Zustand", true, false) != null, "OM-Schiffskarte: Name FONT_20, Zustand, Spritbalken")
	var caption := view.find_child("SystemCaption", true, false) as Label
	_check(caption != null and caption.is_visible_in_tree() and caption.get_theme_font_size("font_size") == UiTokens.FONT_26 and caption.text.ends_with("Orbit"), "OM-Karte: Titel FONT_26 ueber der Karte")
	_check(not view.find_child("MapFilters", true, false).is_visible_in_tree(), "OM-Karte: Filter nur auf der Sternkarte")
	_check(details.get_parent().name == "SystemAndDetails" and details.is_ancestor_of(select_ship), "OM behält denselben Schiffswähler in der Seitenspalte")
	(rail.call("entry_button", "map") as Button).pressed.emit()
	await _frames(2)
	_check(not bool(view.get("_orbit_visible")) and String(rail.call("active_id")) == "map", "Leiste Sternkarte fuehrt zurueck zur Systemansicht")
	_check(details.get_parent().name == "Content" and details.is_ancestor_of(select_ship)
		and not pending_before.is_empty() and _pending() == pending_before, "Rückkehr hängt denselben Schiffswähler und den vorgemerkten Kurs ans untere Band")
	await _close()


# ---------------------------------------------------------------- Wie im Spiel: eigene Ebene, erst verborgen, dann Leiste zu, dann 1280
func _bodies_in_view(tag: String) -> void:
	var free: Rect2 = canvas.call("get_view_rect")
	var cut: Array = []
	for body_id in definition.bodies:
		if not free.has_point(canvas.map_to_screen(GRID.pair(definition.bodies[body_id].position))): cut.append(body_id)
	_check(cut.is_empty(), "%s: alle Koerper in der freien Kartenflaeche (angeschnitten %s, Flaeche %s)" % [tag, str(cut), str(free)])

func _layer_checks() -> void:
	root.size = Vector2i(1920, 1080)
	root.content_scale_size = Vector2i(1920, 1080)
	state = _build_state("orbit", "moon_orbit", "satellite_crash")
	var layer := CanvasLayer.new()
	root.add_child(layer)
	view = SCREEN.new()
	layer.add_child(view)
	view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	view.configure(_snapshot, _command)
	view.hide()
	canvas = view.find_child("SystemMap", true, false)
	await _frames(6)
	view.show()
	view.call("refresh")
	await _frames(6)
	_bodies_in_view("Ebene, gezeigt")
	_label_geometry("1920")
	view.call("shell_rail").call("set_collapsed", true)
	await _frames(6)
	_bodies_in_view("Leiste eingeklappt")
	root.size = Vector2i(1280, 720)
	await _frames(10)
	_bodies_in_view("Fenster 1280")
	view.call("shell_rail").call("set_collapsed", false)
	layer.queue_free()
	root.size = Vector2i(1280, 720)
	root.content_scale_size = Vector2i(1280, 720)
	await process_frame


# ---------------------------------------------------------------- I8: 1920 x 1080 (wie im Spiel: canvas_items-Streckung, Grundmass 1920 x 1080)
func _wide_checks() -> void:
	root.size = Vector2i(1920, 1080)
	root.content_scale_size = Vector2i(1920, 1080)
	await _open(_build_full_state("grounded", "moon_orbit", "satellite_crash"))
	canvas.call("show_overview", false)
	await _frames(2)
	_bodies_in_view("1920 alle Karten")
	_label_geometry("1920 alle Karten")
	await _close()
	var flying := _build_full_state("quantum", "moon_orbit", "satellite_crash")
	flying.space_travel.progress = 0.5
	flying.space_travel.target_orbit_id = "planet_orbit"
	await _open(flying)
	canvas.call("show_overview", false)
	await _frames(2)
	_check(Array(canvas.call("get_warp_bubbles")).size() == 1, "1920 Quantumflug: Warpblase da")
	_label_geometry("1920 Quantumflug")
	await _close()
	root.size = Vector2i(1280, 720)
	root.content_scale_size = Vector2i(1280, 720)
	await process_frame


# ---------------------------------------------------------------- Block I (30.11.2026): Welten statt Orte, grosser OM-Marker, Doppelklick, Warpblase, Schiffsdrehung
## Zustand mit allen zehn Orten aus locations.json (wie im Spiel), alle freigeschaltet.
func _build_full_state(phase: String, orbit_id: String, selected: String) -> Dictionary:
	var full := _build_state(phase, orbit_id, selected)
	var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/singleplayer/locations.json"))
	var locations := {}
	var availability := {}
	for id: String in raw:
		locations[id] = {"name": String(raw[id].get("name", id)), "region_position": raw[id].get("region_position", [])}
		availability[id] = {"ok": true}
	full.campaign.locations = locations
	full.campaign.location_availability = availability
	return full


func _i_checks() -> void:
	# I2: Uebersicht zeigt nur Karten (Welten) mit Namen, keine Orte; Orte stehen kaskadiert im Baum.
	await _open(_build_full_state("grounded", "moon_orbit", "satellite_crash"))
	canvas.call("show_overview", false)
	await _frames(2)
	var labels: Dictionary = canvas.call("get_location_labels")
	_label_geometry("1280 alle Karten")
	var keys: Array = labels.keys()
	keys.sort()
	_check(keys == ["distress_orbit", "fortified_outpost", "polisa", "relay_ridge", "satellite_crash", "trade_outpost"], "I2: Uebersicht hat nur sechs Kartenschilder, keine Ortsschilder (%s)" % str(keys))
	var names: Array = []
	for id in keys: names.append(String(labels[id].text))
	_check(names == ["Fernwacht", "Windbruch", "Polisa", "Relaisgrat", "Aschental", "Kestrel"], "I2: Schilder tragen Kartennamen (%s)" % str(names))
	var hidden_places: Array = []
	for place in ["templanon", "muellers_farm", "shady_lab"]:
		if canvas.find_child("PlanetSite_" + place, true, false) != null or labels.has(place): hidden_places.append(place)
	_check(hidden_places.is_empty(), "I2: Templanon, Muellers Farm, Shady Research Lab stehen nicht auf der Karte (%s)" % str(hidden_places))
	_check(canvas.find_children("PlanetSite_*", "Button", true, false).size() == 6, "I2: sechs Karten-Marker (%d)" % canvas.find_children("PlanetSite_*", "Button", true, false).size())
	var tree: Tree = view.get("_navigation")
	var items: Dictionary = tree.get("_items")
	var cascade_ok: bool = items.has("map:aschental") and items["map:aschental"].get_parent() == items["body:glut_1a"] and items["location:satellite_crash"].get_parent() == items["map:aschental"] and items["location:satellite_crash"].get_text(0) == "Satellit"
	cascade_ok = cascade_ok and items["map:kestrel"].get_parent() == items["body:glut_1b"] and items["location:trade_outpost"].get_parent() == items["map:kestrel"] and items["location:muellers_farm"].get_parent() == items["map:kestrel"]
	cascade_ok = cascade_ok and items["map:windbruch"].get_parent() == items["body:planet"] and items["location:fortified_outpost"].get_parent() == items["map:windbruch"] and items["location:templanon"].get_parent() == items["map:windbruch"]
	cascade_ok = cascade_ok and items["map:relaisgrat"].get_parent() == items["body:planet"] and items["location:shady_lab"].get_parent() == items["map:relaisgrat"] and items["location:relay_ridge"].get_parent() == items["map:relaisgrat"]
	cascade_ok = cascade_ok and items["map:heimathafen"].get_parent() == items["body:moon"] and items["location:homebase"].get_parent() == items["map:heimathafen"]
	_check(cascade_ok, "I2: Baum kaskadiert Planet > Welt > Karte > Orte (Neralis > Aschental > Satellit, Vesper > Kestrel > Muellers Farm, Mare Nostrum > Windbruch > Templanon)")
	var all_places := true
	for id in ["satellite_crash", "trade_outpost", "muellers_farm", "fortified_outpost", "templanon", "relay_ridge", "shady_lab", "distress_orbit", "polisa", "homebase"]:
		if not items.has("location:" + id): all_places = false
	_check(all_places, "I2: alle zehn bekannten Orte stehen im Baum")
	_check(items["map:fernwacht"].get_parent() == items["body:planet"] and items["body:planet"].get_text(0) == "Mare Nostrum", "Nachtrag: Relaisgrat und Fernwacht gehoeren zum Planeten Mare Nostrum, nicht zu Asterholm")
	_check(items["location:polisa"].get_parent() == items["body:glut_2"] and items["body:glut_2"].get_text(0) == "Eldaron" and not items.has("map:polisa"), "Nachtrag: Eldaron > Polisa in einer Ebene, ohne Polisa > Polisa")
	_check(SCREEN.craft_title({"display_name": "Dropship 1", "craft_type": "dropship"}) == "Dropship 1 · Pallasch" and SCREEN.craft_title({"display_name": "Falke"}) == "Falke", "Nachtrag/A7: Landefaehre heisst Dropship 1 · Pallasch (Anzeigename), andere Namen bleiben")
	var label_names: Array = []
	for pill: Dictionary in canvas.call("get_body_pills"): label_names.append(String(pill.text))
	_check(label_names.has("Mare Nostrum") and label_names.has("Eldaron") and label_names.has("Neralis"), "Nachtrag: Planeten und Monde tragen eigene Pillen (%s)" % str(label_names))
	_check(canvas.ship_sprite() != null, "Nachtrag: Cutlass-Umriss als Schiffsmarke laedt")
	# Ein Ort der Karte gewaehlt (ueber den Baum): das Kartenschild der Welt ist amber, der Ort bleibt gewaehlt.
	state.campaign.selected_location_id = "templanon"
	view.call("refresh")
	await _frames(2)
	_check(Color(canvas.call("label_edge_color", "fortified_outpost")).is_equal_approx(UiTokens.AMBER), "I2: Ort Templanon gewaehlt, Kartenschild Windbruch ist amber")
	var selected_before: String = String(state.campaign.selected_location_id)
	var plate_rect: Rect2 = Dictionary(canvas.call("get_location_labels").get("fortified_outpost", {})).get("rect", Rect2())
	calls.clear()
	_click(canvas.get_global_rect().position + plate_rect.get_center())
	await _frames(2)
	_check(calls.is_empty() and selected_before == "templanon", "I2: Klick auf das Kartenschild der Welt ersetzt einen schon gewaehlten Ort dieser Karte nicht (%s)" % str(calls))
	await _close()
	# I3: grosser, halbdurchsichtiger OM-Marker um den Koerper; Klick auf den Koerper = Klick auf den Marker.
	await _open(_build_full_state("orbit", "moon_orbit", "satellite_crash"))
	var hex: PackedVector2Array = canvas.call("orbit_hex_polygon", "polisa_orbit")
	var eidolon: Vector2 = canvas.map_to_screen(GRID.pair(definition.bodies.glut_2.position))
	var hex_center := (hex[0] + hex[3]) * 0.5 if hex.size() == 6 else Vector2.ZERO
	var hex_radius := hex[0].distance_to(hex_center) if hex.size() == 6 else 0.0
	_check(hex.size() == 6 and hex_center.distance_to(eidolon) < 1.0 and hex_radius >= 21.9, "I3: OM-Marker ist ein Sechseck um den Koerper, mindestens 22 px gross (%.1f)" % hex_radius)
	var old_point: Vector2 = canvas.map_to_screen(GRID.normalized(GRID.cell_from_record(definition.orbits.polisa_orbit.markers[0])))
	_check(Dictionary(canvas.call("orbit_marker_at", old_point)) == Dictionary(canvas.call("orbit_hex_at", old_point)), "Nutzerkorrektur: alter OM-Punkt hat nur bei Ueberlagerung mit einem Koerper-Hex ein Ziel")
	_check(String(canvas.get_script().source_code).contains("Color(UiTokens.TEAL, 0.15)"), "I3: Flaeche Color(TEAL, 0,15)")
	_click(canvas.get_global_rect().position + eidolon)
	await _frames(2)
	_check(String(_pending().get("orbit_id", "")) == "polisa_orbit", "I3: Klick auf den Planeten (Eidolon) merkt den OM-Sprung vor (%s)" % str(_pending()))
	await _close()
	# I4: Doppelklick auf Kartenschild bzw. Baumzeile zoomt zur Welt.
	await _open(_build_full_state("grounded", "moon_orbit", "satellite_crash"))
	canvas.call("show_overview", false)
	await _frames(2)
	var zoom_overview := float(canvas.call("get_camera_snapshot").zoom)
	var crash_plate: Rect2 = Dictionary(canvas.call("get_location_labels").get("satellite_crash", {})).get("rect", Rect2())
	var plate_point: Vector2 = canvas.get_global_rect().position + crash_plate.get_center()
	_move(plate_point)
	_mouse(plate_point, MOUSE_BUTTON_LEFT, true, true)
	_mouse(plate_point, MOUSE_BUTTON_LEFT, false)
	await _wait(0.5)
	_check(float(canvas.call("get_camera_snapshot").zoom) > zoom_overview * 1.5, "I4: Doppelklick auf das Kartenschild Aschental zoomt hinein (%.2f -> %.2f)" % [zoom_overview, float(canvas.call("get_camera_snapshot").zoom)])
	canvas.call("show_overview", false)
	await _frames(2)
	zoom_overview = float(canvas.call("get_camera_snapshot").zoom)
	tree = view.get("_navigation")
	items = tree.get("_items")
	tree.call("activate_by_double_click", items["map:kestrel"])
	await _wait(0.5)
	_check(float(canvas.call("get_camera_snapshot").zoom) > zoom_overview * 1.5, "I4: Doppelklick auf die Baumzeile Kestrel zoomt hinein (%.2f)" % float(canvas.call("get_camera_snapshot").zoom))
	canvas.call("show_overview", false)
	await _frames(2)
	zoom_overview = float(canvas.call("get_camera_snapshot").zoom)
	tree.call("activate_by_double_click", items["body:glut_1a"])
	await _wait(0.5)
	_check(float(canvas.call("get_camera_snapshot").zoom) > zoom_overview * 1.5, "I4: Doppelklick auf die Welt Neralis im Baum zoomt hinein")
	var inspect_calls := 0
	for call in calls:
		if String(call.operation) in ["inspect_orbit", "inspect_location"]: inspect_calls += 1
	_check(inspect_calls == 0, "I4: Doppelklick im Baum oeffnet keine Ansicht, er zoomt (%d Ansichtsbefehle)" % inspect_calls)
	await _close()
	# I5: Warpblase vor dem Schiff beim Quantumflug, Fortschritt sichtbar; reduziert: statisch.
	var flying := _build_full_state("quantum", "moon_orbit", "satellite_crash")
	flying.space_travel.progress = 0.5
	flying.space_travel.target_orbit_id = "planet_orbit"
	await _open(flying)
	canvas.call("show_overview", false)
	await _frames(2)
	_label_geometry("1280 Quantumflug")
	var bubbles: Array = canvas.call("get_warp_bubbles")
	_check(bubbles.size() == 1 and absf(float(bubbles[0].progress) - 0.5) < 0.001 and bool(bubbles[0].animated) and String(bubbles[0].label).begins_with("Quantum vorbereiten"), "I5: Quantumflug zeigt eine animierte Warpblase mit Fortschritt (%s)" % str(bubbles))
	var early := flying.duplicate(true)
	early.space_travel.progress = 0.1
	state = early
	view.call("refresh")
	var early_bubbles: Array = canvas.call("get_warp_bubbles")
	_check(early_bubbles.size() == 1 and float(early_bubbles[0].radius) < float(bubbles[0].radius), "I5: die Blase baut sich auf (Radius %.1f bei 10 %%, %.1f bei 50 %%)" % [float(early_bubbles[0].radius), float(bubbles[0].radius)])
	UiMotion.set_reduced(true)
	var calm: Array = canvas.call("get_warp_bubbles")
	_check(calm.size() == 1 and not bool(calm[0].animated) and is_equal_approx(float(calm[0].radius), float(calm[0].full_radius)), "I5: Bewegungen reduziert: Blase steht still, Fortschritt bleibt")
	UiMotion.set_reduced(false)
	canvas.call("set_load_progress", true, 0.4, "Ortskarte wird geladen")
	state = _build_full_state("orbit", "moon_orbit", "satellite_crash")
	view.call("refresh")
	await _frames(2)
	_check(Array(canvas.call("get_warp_bubbles")).is_empty(), "I5: im Orbit keine Warpblase")
	await _close()
	# I6: Im Orbitflug dreht sich das Schiff in Flugrichtung.
	var orbit_canvas: Control = load("res://scripts/ui/orbit_area_canvas.gd").new()
	root.add_child(orbit_canvas)
	orbit_canvas.size = Vector2(900, 500)
	await _frames(2)
	UiMotion.set_reduced(true)
	orbit_canvas.call("set_projection", _area_at("ship", Vector2(256, 100)), "ship", {})
	var start_heading := float(orbit_canvas.call("get_display_heading", "ship"))
	orbit_canvas.call("set_projection", _area_at("ship", Vector2(256, 140)), "ship", {})
	var down_heading := float(orbit_canvas.call("get_display_heading", "ship"))
	_check(absf(start_heading) < 0.01 and absf(down_heading - PI * 0.5) < 0.05, "I6: Schiff fliegt nach unten, Marke dreht auf 90 Grad (%.2f -> %.2f)" % [start_heading, down_heading])
	orbit_canvas.call("set_projection", _area_at("ship", Vector2(300, 140)), "ship", {})
	_check(absf(float(orbit_canvas.call("get_display_heading", "ship"))) < 0.05, "I6: Flug nach rechts, Marke dreht zurueck auf 0 Grad")
	UiMotion.set_reduced(false)
	orbit_canvas.call("set_projection", _area_at("ship", Vector2(300, 180)), "ship", {})
	var partial := float(orbit_canvas.call("get_display_heading", "ship"))
	_check(partial < PI * 0.5 - 0.05, "I6: ohne Reduktion dreht die Marke mit Drehrate, nicht sprunghaft (%.2f)" % partial)
	await _wait(0.6)
	_check(absf(float(orbit_canvas.call("get_display_heading", "ship")) - PI * 0.5) < 0.05, "I6: die Marke steht nach der Drehung in Flugrichtung")
	orbit_canvas.queue_free()
	await process_frame


func _area_at(craft_id: String, plane: Vector2) -> Dictionary:
	var area_id := "orbit_approach:planet"
	return {"ok": true, "space_area_id": area_id, "actors": [{"craft_id": craft_id, "flight": {"craft_id": craft_id, "coordinate_frame": "local", "space_area_id": area_id, "motion_mode": "tactical", "position_plane": plane, "heading_rad": 0.0}}]}


# ---------------------------------------------------------------- Eingebettet (RegionMap)
func _embedded_checks() -> void:
	state = _build_state("grounded", "moon_orbit", "satellite_crash")
	var host := PanelContainer.new()
	root.add_child(host)
	host.size = Vector2(900, 600)
	var embedded: Control = SCREEN.new()
	host.add_child(embedded)
	embedded.configure(_snapshot, _command)
	await _frames(3)
	_check(not bool(embedded.call("is_framed")) and embedded.find_child("NavigationColumn", true, false) == null, "Eingebettete Karte bleibt ohne Rahmen")
	host.queue_free()
	await process_frame


func _kit_file(box: StyleBox) -> String:
	var texture_box := box as StyleBoxTexture
	return texture_box.texture.resource_path.get_file() if texture_box != null and texture_box.texture != null else ""


## Kitspalte: spalte.svg, Grund in der Mitte hoechstens 60 % deckend (Sterne und Bahnen bleiben sichtbar, O9 Korrektur 4).
func _kit_column_ok(box: StyleBox) -> bool:
	if _kit_file(box) != "spalte.svg":
		return false
	var image: Image = (box as StyleBoxTexture).texture.get_image()
	return image != null and image.get_pixel(image.get_width() / 2, image.get_height() / 2).a <= 0.61

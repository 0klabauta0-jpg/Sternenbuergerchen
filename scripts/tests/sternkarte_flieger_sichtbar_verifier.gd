extends SceneTree
## Playtest 06.12.2026: "Ich sehe die Cutlass fliegen, aber ganz links an der Seite, quasi hinter der Liste vom Börner-System."
## Sternkarte im Rahmen (wie im Spiel unter einer CanvasLayer), eigenes Schiff im Quantensprung von der Heimatbasis
## (Mondorbit) nach Polisa. An mehreren Punkten der Strecke wird geprueft:
##  - die 2D-Schiffsmarke liegt in der freien Kartenflaeche und unter keinem Panel (Spalten, Leiste, Kopfzeile),
##  - das 3D-Schiffsmodell der Kartenwelt liegt auf der Schiffsmarke (nicht versetzt) und damit ebenfalls frei.
## SB_FLIEGER_BILD=<pfad.png> speichert (nur ohne --headless) ein Bild des ersten Prueftpunkts.
const SCREEN = preload("res://scripts/ui/star_map_screen.gd")
const GRID = preload("res://scripts/core/strategic_hex_grid.gd")
var passed := 0
var failed := 0
var state: Dictionary = {}
var view: Control
var canvas: Control


func _init() -> void:
	call_deferred("_run")


func _check(value: bool, label: String) -> void:
	if value: passed += 1
	else: failed += 1
	print(("PASS: " if value else "FAIL: ") + label)


func _frames(count: int = 3) -> void:
	for i in count: await process_frame


func _snapshot() -> Dictionary:
	return state.duplicate(true)


func _command(_operation: String, _payload: Dictionary = {}) -> Dictionary:
	return {"ok": true}


## Sichtbare, undurchsichtige Panels des Rahmens (Leinwandraum der Wurzel). Die Kartenleinwand selbst zaehlt nicht.
func _panel_rects() -> Array:
	var result: Array = []
	var stack: Array = [view]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		for child in node.get_children(): stack.append(child)
		if not node is Control or node == canvas or canvas.is_ancestor_of(node): continue
		var control := node as Control
		if not control.is_visible_in_tree() or control.get_global_rect().size.x < 40.0 or control.get_global_rect().size.y < 40.0: continue
		if not (control is PanelContainer or control is Panel): continue
		var box: StyleBox = control.get_theme_stylebox("panel")
		if box == null or box is StyleBoxEmpty: continue
		if box is StyleBoxFlat and (box as StyleBoxFlat).bg_color.a < 0.3: continue
		# Ganzflaechige Hintergruende (der Bildschirm selbst) sind kein Panel ueber der Karte.
		var screen_size: Vector2 = view.get_global_rect().size
		if control.get_global_rect().size.x >= screen_size.x - 1.0 and control.get_global_rect().size.y >= screen_size.y - 1.0: continue
		result.append({"name": String(control.name), "rect": control.get_global_rect()})
	return result


func _covered_by(point: Vector2, panels: Array) -> String:
	for entry: Dictionary in panels:
		if Rect2(entry.rect).has_point(point): return String(entry.name)
	return ""


func _travel_at(point: Vector2, heading: float) -> Dictionary:
	var travel: Dictionary = state.space_travel.duplicate(true)
	travel["phase"] = "quantum"
	travel["position"] = [point.x, point.y]
	travel["heading"] = heading
	travel["target_orbit_id"] = "polisa_orbit"
	travel["routes"] = {"dropship_1": {"phase": "quantum", "position": [point.x, point.y], "heading": heading}}
	return travel


func _run() -> void:
	# SB_FLIEGER_NATIV=1: Fenstergroesse aus --resolution und Projektstreckung (1920x1080, canvas_items, expand) wie in der exe.
	if OS.get_environment("SB_FLIEGER_NATIV") != "1":
		root.size = Vector2i(1280, 720)
		root.content_scale_size = Vector2i(1280, 720)
	var definition: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/singleplayer/star_system.json"))
	var start: Vector2 = GRID.normalized(GRID.cell_from_record(definition.orbits["moon_orbit"].markers[0]))
	var goal: Vector2 = GRID.normalized(GRID.cell_from_record(definition.orbits["polisa_orbit"].markers[0]))
	state = {"mode": "campaign", "crafts": [{"craft_id": "dropship_1", "display_name": "Dropship 1", "craft_type": "dropship", "model_id": "cutlass"}],
		"space_wings": {"wings": {}}, "supply": {"credits": 500, "fuel_by_craft_id": {}, "fuel_capacity": 100.0},
		"campaign": {"selected_location_id": "", "locations": {}, "location_availability": {}, "jobs": {}, "job_availability": {}},
		"space_travel": {"phase": "orbit", "craft_id": "dropship_1", "orbit_id": "moon_orbit", "orbit_marker_id": "orbit_1", "position": [start.x, start.y],
			"system_version": 2, "bodies": definition.bodies, "orbits": definition.orbits, "location_orbits": definition.location_orbits}}
	UiMotion.set_reduced(true)
	# Wie im Spiel (meta_layer_flow): die Sternkarte haengt unter einer CanvasLayer und ist damit "im Rahmen".
	var layer := CanvasLayer.new()
	root.add_child(layer)
	view = SCREEN.new()
	layer.add_child(view)
	view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	view.configure(_snapshot, _command)
	# Wie im Spiel (meta_layer_flow.gd): direkt nach configure versteckt, erst spaeter (Leiste "Sternkarte") gezeigt.
	view.hide()
	await _frames(6)
	view.show()
	await _frames(6)
	canvas = view.find_child("SystemMap", true, false)
	_check(canvas != null and bool(view.call("is_framed")), "Sternkarte im Rahmen mit Kartenleinwand")
	if canvas == null:
		_finish()
		return
	var free: Rect2 = Rect2(canvas.call("get_view_rect"))
	free.position += canvas.get_global_rect().position
	print("INFO freie Kartenflaeche ", free, " Leinwand ", canvas.get_global_rect())
	for entry: Dictionary in _panel_rects(): print("INFO Panel ", entry.name, " ", entry.rect)
	# Fall 1: Gesamtansicht, Sprung von der Heimatbasis nach Polisa.
	# Die Gesamtansicht passt sich selbst neu ein, wenn die Fortschrittszeile die freie Flaeche aendert; sie bleibt aber
	# Gesamtansicht (kein Nachfuehren, solange das Schiff sichtbar ist).
	await _fly("Gesamtansicht", start, goal, free, "")
	_check(bool(canvas.get("_overview_mode")), "Gesamtansicht: Schiff bleibt sichtbar, die Kamera bleibt in der Gesamtansicht (kein Nachfuehren)")
	# Fall 2 (Playtest): Karte vorher auf die Heimatbasis gezoomt (Doppelklick im Systembaum), dann Sprung nach Polisa.
	# Der Kurs fuehrt nach links oben aus dem Ausschnitt, ohne Nachfuehren unter die Systemliste.
	state["space_travel"] = _travel_at(start, 0.0)
	state.space_travel["phase"] = "orbit"
	state.space_travel["routes"] = {}
	canvas.call("set_travel_snapshot", state.space_travel)
	canvas.call("zoom_to_body", "moon", 6.0, false)
	await _frames(3)
	await _fly("Heimatbasis gezoomt", start, goal, free, OS.get_environment("SB_FLIEGER_BILD"))
	# Fall 3: Spieler hat die Karte zur Seite gezogen; das fliegende Schiff kommt wieder ins Bild.
	canvas.call("pan_by", Vector2(-700.0, 0.0))
	await _frames(2)
	await _fly("Karte weggezogen", start, goal, free, "")
	_finish()


func _fly(label: String, start: Vector2, goal: Vector2, free: Rect2, image_path: String) -> void:
	var control: Vector2 = GRID.route_control(start, goal)
	for step in [0.15, 0.3, 0.5, 0.85]:
		var tag := "%s, Schritt %.2f" % [label, step]
		# Echter Sprungkurs (gebogen wie singleplayer_space_travel_state._advance).
		var point: Vector2 = GRID.route_point(start, control, goal, step)
		state["space_travel"] = _travel_at(point, GRID.route_heading(start, control, goal, step))
		canvas.call("set_travel_snapshot", state.space_travel)
		await _frames(4)
		var panels := _panel_rects()
		var marks: Array = canvas.call("get_ship_marks")
		_check(marks.size() == 1, "%s: genau eine Schiffsmarke" % tag)
		if marks.is_empty(): continue
		var mark_point: Vector2 = Vector2(marks[0].point) + canvas.get_global_rect().position
		var mark_box := Rect2(mark_point - Vector2.ONE * 20.0, Vector2.ONE * 40.0)
		print("INFO %s Marke %s" % [tag, mark_point])
		_check(free.encloses(mark_box), "%s: Schiffsmarke %s ganz in der freien Kartenflaeche %s (nicht unter Systemliste oder Spalten)" % [tag, mark_point, free])
		var cover := _covered_by(mark_point, panels)
		_check(cover.is_empty(), "%s: Schiffsmarke unter keinem Panel (%s)" % [tag, cover])
		# 3D-Modell der Kartenwelt (SubViewport, gleich gross wie die Leinwand) auf die Leinwand projiziert.
		var world: SubViewport = canvas.get("_world")
		var ships: Dictionary = world.get("_ships")
		var camera: Camera3D = world.get("_camera")
		_check(ships.has("dropship_1"), "%s: 3D-Schiffsmodell vorhanden" % tag)
		if ships.has("dropship_1"):
			var model: Node3D = ships["dropship_1"]
			var model_point: Vector2 = camera.unproject_position(model.global_position)
			model_point = model_point * canvas.size / Vector2(world.size) + canvas.get_global_rect().position
			print("INFO %s 3D-Modell %s sichtbar=%s" % [tag, model_point, model.visible])
			_check(model_point.distance_to(mark_point) <= 24.0, "%s: 3D-Modell %s liegt auf der Schiffsmarke %s" % [tag, model_point, mark_point])
			var model_cover := _covered_by(model_point, panels)
			_check(not model.visible or (free.has_point(model_point) and model_cover.is_empty()), "%s: 3D-Modell frei (%s)" % [tag, model_cover])
		if not image_path.is_empty() and DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
			var image: Image = root.get_texture().get_image()
			var target := image_path.get_basename() + "_%d.png" % int(step * 100)
			print("INFO Bild ", target, " ", image.save_png(target))


func _finish() -> void:
	print("=== RESULTS: %d passed, %d failed ===" % [passed, failed])
	quit(0 if failed == 0 and passed > 0 else 1)

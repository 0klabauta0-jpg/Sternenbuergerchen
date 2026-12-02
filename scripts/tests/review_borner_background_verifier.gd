extends SceneTree
const CANVAS = preload("res://scripts/ui/star_map_canvas.gd")
const GRID = preload("res://scripts/core/strategic_hex_grid.gd")
var passed := 0
var failed := 0
func _init() -> void: call_deferred("run")
func check(ok: bool, label: String) -> void:
	if ok: passed += 1
	else: failed += 1
	print("PASS " if ok else "FAIL ", label)
func geometry(canvas: Control, sun_pos: Vector2, label: String) -> void:
	var rect: Rect2 = canvas.get_background_rect()
	var center: Vector2 = canvas.map_to_screen(sun_pos)
	check(rect.get_center().distance_to(center) < 0.01, label + " Sonnenmitte")
	check(rect.position.x <= 0.0 and rect.position.y <= 0.0 and rect.end.x >= canvas.size.x and rect.end.y >= canvas.size.y, label + " vollflaechig")
	check(absf(rect.size.x - rect.size.y) < 0.01, label + " ohne Bildverzerrung")
func run() -> void:
	root.size = Vector2i(1280,720); root.content_scale_size = Vector2i(1280,720)
	var definitions: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/singleplayer/star_system.json"))
	var canvas = CANVAS.new(); root.add_child(canvas); canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	canvas.set_travel_snapshot({"phase":"stopped","craft_id":"ship","position":[0.18,0.70],"orbits":definitions.orbits,"bodies":definitions.bodies})
	for frame in 4: await process_frame
	check(canvas.get_background_texture() != null, "Bild ladbar")
	check(canvas.BACKGROUND_OPACITY >= 0.5, "Hintergrund sichtbar")
	var sun_pos: Vector2 = GRID.pair(definitions.bodies.sun.position)
	geometry(canvas, sun_pos, "Uebersicht")
	canvas.zoom_at(Vector2(640,360),0.55); geometry(canvas, sun_pos, "Minimalzoom")
	canvas.pan_by(Vector2(900,-600)); geometry(canvas, sun_pos, "Verschieben")
	canvas.zoom_at(Vector2(500,300),6.0); geometry(canvas, sun_pos, "Ortszoom")
	canvas.size = Vector2(1920,1080); geometry(canvas, sun_pos, "Fenstergroesse")
	canvas.queue_free(); await process_frame
	print("BORNER_BACKGROUND %d/%d" % [passed, failed]); quit(1 if failed else 0)

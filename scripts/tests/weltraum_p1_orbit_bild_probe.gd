extends SceneTree
## Weltraum P1: Bildbelege der Orbitkarte im Truemmerguertel. Ohne --headless:
## <godot> --path . --rendering-method forward_plus --rendering-driver vulkan --resolution 1280x720 -s res://scripts/tests/weltraum_p1_orbit_bild_probe.gd -- <ausgabeordner>
## vorher = dieselbe Karte ohne Feld (so zeichnete die Orbitkarte bisher jeden Orbit), nachher = mit Feld, Streufeld und Kurswarnung.
const AREA := "orbit_approach:truemmerguertel"
const FIELD = preload("res://scripts/mission/asteroid_field_layout.gd")
const GRID = preload("res://scripts/core/strategic_hex_grid.gd")
var canvas: Control
var out_dir := ""

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 else OS.get_user_data_dir()
	_run.call_deferred()

func _shot(name: String) -> void:
	for i in 6: await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var path := out_dir.path_join("orbit_truemmerguertel_%dx%d_%s.png" % [image.get_width(), image.get_height(), name])
	image.save_png(path)
	print("BILD ", path)

func _run() -> void:
	canvas = load("res://scripts/ui/orbit_area_canvas.gd").new()
	root.add_child(canvas)
	canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	canvas.size = root.get_visible_rect().size
	var field: Dictionary = FIELD.build_cached_for_area(AREA)
	# Schiff am Rand der Suedwest-Gasse, Kurs quer durch die Brocken.
	var start := GRID.from_offset(Vector2i(150, 172))
	var start_plane := GRID.HEX.axial_to_plane(Vector2(start))
	var actor := {"craft_id":"s", "model_id":"cutlass", "flight":{"craft_id":"s", "coordinate_frame":"local", "space_area_id":AREA, "motion_mode":"tactical", "position_plane":start_plane, "heading_rad":-0.6, "velocity_plane":Vector2.ZERO}}
	canvas.ship_names = {"s":"Pallasch"}
	# Wie die Sternkarte: Anzeigename und Farbe des Ortes aus dem V4-System.
	var v4: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/singleplayer/star_system_v4.json"))
	var body: Dictionary = v4.bodies.get("truemmerguertel", {})
	var visual := {"name":load("res://scripts/mission/campaign_display_catalog.gd").body_name("truemmerguertel", body), "color":Color.from_string(String(body.get("color", "866349")), Color.GRAY)}
	canvas.set_projection({"ok":true, "space_area_id":AREA, "actors":[actor], "dock_targets":[]}, "s", visual)
	canvas.call("_set_field", {})
	canvas.reset_camera()
	await _shot("vorher_gesamt")
	canvas.zoom_at(canvas.plane_to_screen(start_plane), 5.0)
	await _shot("vorher_nah")
	canvas.call("_set_field", field)
	canvas.reset_camera()
	await _shot("nachher_gesamt")
	canvas.zoom_at(canvas.plane_to_screen(start_plane), 5.0)
	var target := GRID.from_offset(Vector2i(150, 138))
	while field.blocked.has(target): target += Vector2i(1, 0)
	canvas.request_move_at(canvas.hex_to_screen(target))
	print("KOLLISION ", canvas.get_course_collision())
	await _shot("nachher_nah_kollision")
	var free_target := GRID.from_offset(Vector2i(190, 152))
	canvas.request_move_at(canvas.hex_to_screen(free_target))
	print("FREI ", not canvas.get_course_collision())
	await _shot("nachher_nah_gasse")
	var zone: Dictionary = field.scatter_zones[0]
	canvas.reset_camera()
	canvas.zoom_at(canvas.plane_to_screen(zone.plane), 3.0)
	await _shot("nachher_streufeld")
	canvas.reset_camera()
	canvas.zoom_at(canvas.plane_to_screen(start_plane), 14.0)
	await _shot("nachher_zellen")
	quit(0)

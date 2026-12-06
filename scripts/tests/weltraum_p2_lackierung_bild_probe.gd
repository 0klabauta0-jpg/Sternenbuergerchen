extends SceneTree
## Weltraum P2: Bildbelege der Piratenlackierung (Begegnungsfenster und Orbitkarte). Ohne --headless:
## <godot> --path . --rendering-method forward_plus --rendering-driver vulkan --resolution 1280x720 -s res://scripts/tests/weltraum_p2_lackierung_bild_probe.gd -- <ausgabeordner> <vorher|nachher>
## Laeuft auch auf dem Stand vor P2 (dort ohne Stufen): Mission 5 (notruf) als gemeinsamer Vergleich, Stufe mittel nur nachher.
const AREA := "orbit_approach:truemmerguertel"
const GRID = preload("res://scripts/core/strategic_hex_grid.gd")
const ENCOUNTER = preload("res://scripts/core/campaign_space_encounter.gd")
var out_dir := ""
var label := "nachher"

class RuntimeStub extends Node:
	var snapshot: Dictionary = {}
	func get_space_encounter_snapshot() -> Dictionary: return snapshot.duplicate(true)
	func request_operation(_operation: String, _payload: Dictionary) -> Dictionary: return {"ok":true}

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 else OS.get_user_data_dir()
	if args.size() > 1: label = args[1]
	_run.call_deferred()

func _shot(name: String) -> void:
	for i in 8: await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var path := out_dir.path_join("p2_%s_%dx%d_%s.png" % [label, image.get_width(), image.get_height(), name])
	image.save_png(path)
	print("BILD ", path)

func _backdrop() -> ColorRect:
	var backdrop := ColorRect.new()
	backdrop.color = Color(0.05, 0.06, 0.08)
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.size = root.get_visible_rect().size
	root.add_child(backdrop)
	return backdrop

func _encounter_shot(name: String, options: Dictionary) -> void:
	var backdrop := _backdrop()
	var owner = ENCOUNTER.new()
	var started: Dictionary = owner.call("start_encounter", "ship") if options.is_empty() else owner.call("start_encounter", "ship", false, options)
	if not started.get("ok", false):
		print("KEINE BEGEGNUNG ", name, " ", started)
		backdrop.queue_free()
		return
	var runtime := RuntimeStub.new()
	runtime.snapshot = owner.get_snapshot()
	root.add_child(runtime)
	var panel: PanelContainer = load("res://scripts/meta/campaign_space_encounter_presenter.gd").new()
	root.add_child(panel)
	panel.configure(runtime)
	# Fenster gross genug fuer das 3D-Bild; Position wie im Spiel.
	panel.scale = Vector2.ONE * (root.get_visible_rect().size.y / 720.0)
	panel.refresh()
	await _shot(name)
	panel.queue_free(); runtime.queue_free(); backdrop.queue_free()
	await process_frame

func _actor(id: String, model: String, cell: Vector2i, heading: float, contact: bool, faction: String) -> Dictionary:
	var plane := GRID.HEX.axial_to_plane(Vector2(cell))
	var entry := {"craft_id":id, "model_id":model, "flight":{"craft_id":id, "coordinate_frame":"local", "space_area_id":AREA, "motion_mode":"tactical", "position_plane":plane, "heading_rad":heading, "velocity_plane":Vector2.ZERO}}
	if contact:
		entry["radar_contact"] = true
		entry["metadata"] = {"faction_id":faction, "control_domain":"enemy" if faction == "pirates" else "neutral"}
		entry["footprint_cells"] = [cell]
	return entry

func _orbit_shot() -> void:
	var canvas: Control = load("res://scripts/ui/orbit_area_canvas.gd").new()
	root.add_child(canvas)
	canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	canvas.size = root.get_visible_rect().size
	# Spieler in der Gasse, drei Kontakte: Piraten-Sturmvogel, Piraten-Pallasch, neutraler Sturmvogel.
	var center := GRID.from_offset(Vector2i(190, 150))
	var actors := [_actor("s", "cutlass", center, 0.0, false, "player"),
		_actor("hostile_buccaneer", "buccaneer", center + Vector2i(5, -2), PI, true, "pirates"),
		_actor("hostile_cutlass", "cutlass", center + Vector2i(4, 2), PI * 0.9, true, "pirates"),
		_actor("neutral_buccaneer", "buccaneer", center + Vector2i(-4, 3), 0.3, true, "neutral")]
	canvas.ship_names = {"s":"Pallasch", "hostile_buccaneer":"Sturmvogel", "hostile_cutlass":"Pallasch", "neutral_buccaneer":"Sturmvogel"}
	canvas.set_projection({"ok":true, "space_area_id":AREA, "actors":actors, "dock_targets":[]}, "s", {"name":"Trümmergürtel", "color":Color(0.53, 0.39, 0.29)})
	canvas.reset_camera()
	canvas.zoom_at(canvas.plane_to_screen(GRID.HEX.axial_to_plane(Vector2(center))), 22.0)
	# Sprites werden asynchron gerendert; zweimal warten.
	await _shot("orbitkarte")
	for i in 30: await process_frame
	await _shot("orbitkarte")
	canvas.queue_free()
	await process_frame

func _run() -> void:
	await _encounter_shot("begegnung_notruf", {})
	if label != "vorher": await _encounter_shot("begegnung_mittel", {"tier_id":"mittel"})
	await _orbit_shot()
	quit(0)

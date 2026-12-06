extends SceneTree
## Weltraum P1: Bildzeit der Orbitkarte mit 0 / 500 / 2000 Brocken. Ohne --headless, mit fester Aufloesung starten:
## <godot> --path . --rendering-method forward_plus --rendering-driver vulkan --resolution 1920x1080 -s res://scripts/tests/weltraum_p1_orbit_leistung_probe.gd -- <ausgabeordner> <BxH>
## Je Fall 30 Bilder Einschwingen, dann 150 Bilder. Die Kamera verschiebt sich jedes Bild um 1 px hin und her: so baut die statische
## Ebene (Brocken) jedes Bild neu auf (ungünstigster Fall: Ziehen/Zoomen). Gemessen: Bildabstand, CPU- und GPU-Renderzeit des Fensters.
const AREA := "orbit_approach:truemmerguertel"
const FIELD = preload("res://scripts/mission/asteroid_field_layout.gd")
const GRID = preload("res://scripts/core/strategic_hex_grid.gd")
const WARMUP := 30
const SAMPLES := 150
var canvas: Control
var out_dir := ""

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 else OS.get_user_data_dir()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	OS.low_processor_usage_mode = false
	if args.size() > 1:
		var parts: PackedStringArray = args[1].split("x")
		var wanted := Vector2i(int(parts[0]), int(parts[1]))
		DisplayServer.window_set_size(wanted)
		root.size = wanted
	Engine.max_fps = 0
	_run.call_deferred()

func _field(count: int) -> Dictionary:
	if count == 0: return {}
	var definition: Dictionary = FIELD.definition_for_area(AREA)
	# Dichte so, dass die Brocken ueber das ganze Feld verteilt sind (max_rocks schneidet nur die letzten Zeilen ab).
	definition.density = 0.09 if count <= 500 else 0.42
	definition.max_rocks = count
	definition.seed = 4711
	return FIELD.build(definition)

func _run() -> void:
	for i in 10: await process_frame
	var viewport_rid := root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(viewport_rid, true)
	canvas = load("res://scripts/ui/orbit_area_canvas.gd").new()
	root.add_child(canvas)
	canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	canvas.size = root.get_visible_rect().size
	var ship_plane := GRID.HEX.axial_to_plane(Vector2(GRID.from_offset(Vector2i(200, 200))))
	var actor := {"craft_id":"s", "model_id":"cutlass", "flight":{"craft_id":"s", "coordinate_frame":"local", "space_area_id":AREA, "motion_mode":"tactical", "position_plane":ship_plane, "heading_rad":-1.2, "velocity_plane":Vector2.ZERO}}
	canvas.set_projection({"ok":true, "space_area_id":AREA, "actors":[actor], "dock_targets":[]}, "s")
	# Projekt streckt canvas_items: logisch bleibt 1920x1080, gerendert wird in Fenstergroesse.
	var window := DisplayServer.window_get_size()
	var resolution := "%dx%d" % [window.x, window.y]
	var report := {}
	for view in ["ruhig", "gesamt", "zoom4"]:
		for count in [0, 500, 2000]:
			canvas.reset_camera()
			if view == "zoom4": canvas.zoom_at(canvas.size * 0.5, 4.0)
			var field := _field(count)
			canvas.call("_set_field", field)
			var frame_ms: Array = []
			var cpu_ms: Array = []
			var gpu_ms: Array = []
			var last := Time.get_ticks_usec()
			for i in WARMUP + SAMPLES:
				if view != "ruhig": canvas.pan_by(Vector2(1.0 if i % 2 == 0 else -1.0, 0.0))
				await process_frame
				var now := Time.get_ticks_usec()
				if i >= WARMUP:
					frame_ms.append((now - last) / 1000.0)
					cpu_ms.append(RenderingServer.viewport_get_measured_render_time_cpu(viewport_rid) + RenderingServer.get_frame_setup_time_cpu())
					gpu_ms.append(RenderingServer.viewport_get_measured_render_time_gpu(viewport_rid))
				last = now
			var stats: Dictionary = canvas.get_asteroid_draw_stats()
			var key := "%s_%d" % [view, count]
			var context := {"engine":Engine.get_version_info().string, "platform":OS.get_name() + " / " + OS.get_processor_name(), "gpu":RenderingServer.get_video_adapter_name(),
				"renderer":RenderingServer.get_current_rendering_method(), "resolution":resolution, "workload":"Orbitkarte Truemmerguertel, Samen 4711, %d Brocken, Ansicht %s, %s, vsync aus" % [count, view, "Kamera steht (statische Ebene bleibt)" if view == "ruhig" else "Kamera pendelt 1 px je Bild (statische Ebene neu je Bild)"],
				"visible_rocks":stats.get("visible", 0)}
			for metric in [["frame_interval", frame_ms], ["render_cpu", cpu_ms], ["render_gpu", gpu_ms]]:
				var path := out_dir.path_join("orbit_%s_%s_%s.json" % [resolution, key, metric[0]])
				var file := FileAccess.open(path, FileAccess.WRITE)
				file.store_string(JSON.stringify({"metric":"orbit_canvas_" + metric[0], "unit":"ms", "context":context, "samples":metric[1]}, "  "))
				file.close()
			var sorted: Array = frame_ms.duplicate(); sorted.sort()
			var gsorted: Array = gpu_ms.duplicate(); gsorted.sort()
			var csorted: Array = cpu_ms.duplicate(); csorted.sort()
			report[key] = {"frame_p50":sorted[sorted.size() / 2], "frame_p95":sorted[int(sorted.size() * 0.95)], "cpu_p50":csorted[csorted.size() / 2], "gpu_p50":gsorted[gsorted.size() / 2], "visible":stats.get("visible", 0)}
			print("LEISTUNG %s %s: Bild p50 %.2f ms p95 %.2f ms | CPU p50 %.2f | GPU p50 %.2f | sichtbar %d" % [resolution, key, report[key].frame_p50, report[key].frame_p95, report[key].cpu_p50, report[key].gpu_p50, report[key].visible])
	var summary := FileAccess.open(out_dir.path_join("orbit_%s_zusammenfassung.json" % resolution), FileAccess.WRITE)
	summary.store_string(JSON.stringify(report, "  "))
	summary.close()
	quit(0)

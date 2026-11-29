extends SceneTree
## Aufnahmeprobe A4 Schritt 6 (Aussehen auf der Satelliten-Karte): Bilder und Zeiten, aendert nichts am Spiel.
## Startet MIT Fenster (Wegwerf-APPDATA!):
##   godot_console.exe --path . --resolution 1280x720 -s res://scripts/tests/gelaende_a4_capture_probe.gd
## Umgebung: SB_GELAENDE_LANDSCHAFT=0|1 (Schalter), SB_L2_WOLKEN_STOP=1 (Wolken stehen), SB_MEASURE_OUT (Ordner), SB_MEASURE_TAG (Marke),
## SB_A4_MITTE="x,y" (Ebenenpunkt der Bildmitte, Vorgabe Landepad/Aussenposten), SB_A4_KARTE (Kartenpfad, Vorgabe die Karte des Baums;
## "heute" = Karte vor den Massiven, Hexmodus), SB_A4_ZOOMS="34,120", SB_A4_FIGUREN=1 (echte Figuren am Landepad).
## Ausgabe: Bilder <zoom>_<marke>.png und Zeilen "ZEIT ..." (Laden, Einschwingen, Bildzeit).
const VIEW = preload("res://scripts/terrain/terrain_map_3d_view.gd")
const HEX = preload("res://scripts/terrain/hex_grid.gd")
const SIZE := Vector2i(1280, 720)
const SETTLE_FRAMES_MAX := 1500
const MAP := "res://maps/satellite_crash_site.json"
const PAD_GRID := Vector2(7.0, 11.0)
const FRAME_SAMPLES := 120

var _tag := "probe"


func _init() -> void:
	create_timer(1500.0).timeout.connect(func() -> void:
		print("A4_CAPTURE_TIMEOUT")
		quit(2))
	call_deferred("_run")


func _settle(view: Node, zoom: float, focus: Vector2) -> Dictionary:
	var t0 := Time.get_ticks_msec()
	var stable := 0
	var last_key := ""
	var frames := 0
	var deltas: Array = []
	var last_us := Time.get_ticks_usec()
	for i in SETTLE_FRAMES_MAX:
		view.set("_camera_size", zoom)
		view.call("focus_world_position", focus)
		await process_frame
		var now_us := Time.get_ticks_usec()
		deltas.append(float(now_us - last_us) / 1000.0)
		last_us = now_us
		frames += 1
		var pending: Array = view.get("_regional_pending_chunks")
		var key: String = str(view.get("_visual_streaming_active_chunk_key"))
		var lod_queue = view.get("_landscape_lod_queue")
		var lod_busy: bool = lod_queue is Array and not (lod_queue as Array).is_empty()
		var ring_busy := false
		if view.has_method("get_kulisse_debug_snapshot"):
			var snap: Dictionary = view.call("get_kulisse_debug_snapshot")
			ring_busy = bool(snap.get("active", false)) and (int(snap.get("ring_pending", 0)) > 0 or not bool(snap.get("nodes_built", true)))
		if pending.is_empty() and key == last_key and not lod_busy and not ring_busy:
			stable += 1
		else:
			stable = 0
		last_key = key
		if stable >= 12:
			break
	var settle_ms := Time.get_ticks_msec() - t0 - 12 * 17
	# Bildzeiten waehrend des Einschwingens (ohne die 12 ruhigen Schlussbilder).
	var during: Array = deltas.slice(0, maxi(deltas.size() - 12, 1))
	during.sort()
	var during_max: float = float(during[during.size() - 1])
	var during_p95: float = float(during[mini(int(during.size() * 0.95), during.size() - 1)])
	for i in 30:
		await process_frame
	return {"ms": settle_ms, "frames": frames - 12, "p95": during_p95, "max": during_max}


## Ladezeit-Profil der Teilschritte (Summen seit dem Start, in Millisekunden).
func _print_profile(view: Node, label: String) -> void:
	var parts: Array = []
	if view.has_method("get_load_profile"):
		var prof: Dictionary = view.call("get_load_profile")
		for key in prof:
			var value := int(prof[key])
			parts.append("%s=%s" % [key, ("%.1f" % (value / 1000.0)) if String(key).ends_with("_usec") else str(value)])
	var snap: Dictionary = view.call("get_landscape_debug_snapshot")
	for key in ["chunks_built", "chunk_build_usec", "near_chunks_built", "overview_usec", "cached_meshes"]:
		if snap.has(key):
			parts.append("ls_%s=%s" % [key, ("%.1f" % (int(snap[key]) / 1000.0)) if String(key).ends_with("_usec") else str(snap[key])])
	var field = view.get("_landscape_field")
	if field != null:
		parts.append("feld_backen_ms=%.1f" % float(field.bake_msec))
		var bp = field.get("bake_parts")
		if bp is Dictionary:
			for key in bp:
				parts.append("backen_%s=%.1f" % [key, float(bp[key])])
		parts.append("regionen=%d regionen_ms=%.1f" % [int(field.region_build_count), float(field.region_build_usec) / 1000.0])
		var layout = field.massif_layout()
		if layout != null:
			parts.append("massiv_layout_ms=%.1f" % float(layout.build_msec))
	var kul: Dictionary = view.call("get_kulisse_debug_snapshot")
	for key in ["plan_usec", "nodes_usec", "entries_total"]:
		if kul.has(key):
			parts.append("kul_%s=%s" % [key, str(kul[key])])
	print("PROFIL %s %s" % [label, " ".join(PackedStringArray(parts))])


func _frame_time(view: Node) -> Dictionary:
	var vp: SubViewport = view.get("_subviewport")
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var deltas: Array = []
	var last := Time.get_ticks_usec()
	for i in FRAME_SAMPLES:
		view.call("_request_viewport_redraw")
		await process_frame
		var now := Time.get_ticks_usec()
		deltas.append(float(now - last) / 1000.0)
		last = now
	deltas.sort()
	var sum := 0.0
	for d in deltas:
		sum += float(d)
	return {"mittel": sum / deltas.size(), "median": deltas[deltas.size() / 2], "p95": deltas[int(deltas.size() * 0.95)], "max": deltas[deltas.size() - 1]}


func _run() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	root.size = SIZE
	_tag = OS.get_environment("SB_MEASURE_TAG").strip_edges()
	if _tag == "":
		_tag = "probe"
	var map_path := OS.get_environment("SB_A4_KARTE").strip_edges()
	if map_path == "":
		map_path = MAP
	var zooms: Array = []
	var zoom_text := OS.get_environment("SB_A4_ZOOMS").strip_edges()
	if zoom_text == "":
		zoom_text = "34,120"
	for z in zoom_text.split(",", false):
		zooms.append(float(z))
	print("INFO schalter_env=", OS.get_environment("SB_GELAENDE_LANDSCHAFT"), " karte=", map_path, " tag=", _tag)
	var t_load := Time.get_ticks_msec()
	var map = load("res://scripts/terrain/terrain_map_data.gd").load_from_file(map_path)
	if map == null or map.get_tiles().is_empty():
		print("A4_CAPTURE_FAIL map")
		quit(1)
		return
	var load_ms := Time.get_ticks_msec() - t_load
	var view = VIEW.new()
	root.add_child(view)
	if view.has_method("set_mission_atmosphere_enabled"):
		view.set_mission_atmosphere_enabled(true)
	var t_cfg := Time.get_ticks_msec()
	view.configure_from_map(map)
	var cfg_ms := Time.get_ticks_msec() - t_cfg
	var t_first := Time.get_ticks_msec()
	for i in 10:
		await process_frame
	var first_ms := Time.get_ticks_msec() - t_first
	print("ZEIT karte_laden_ms=%d configure_from_map_ms=%d zehn_bilder_danach_ms=%d landschaft_aktiv=%s" % [load_ms, cfg_ms, first_ms, str(view.get("_landscape_active"))])
	_print_profile(view, "nach_configure")
	var centre_plane: Vector2 = HEX.axial_to_plane(PAD_GRID) + Vector2(8.0, -6.0)
	var centre_text := OS.get_environment("SB_A4_MITTE").strip_edges()
	if centre_text != "":
		var parts := centre_text.split(",", false)
		centre_plane = Vector2(float(parts[0]), float(parts[1]))
	if OS.get_environment("SB_A4_FIGUREN") == "1":
		var figs = load("res://scripts/tests/gelaende_figuren_helper.gd")
		var holder := Node3D.new()
		(view.get("_world_root") as Node3D).add_child(holder)
		var pad := Vector2i(PAD_GRID)
		var k := 0
		for off in [Vector2i(2, 0), Vector2i(2, -1), Vector2i(3, -1), Vector2i(1, 1)]:
			var cell: Vector2i = pad + off
			var tile = map.get_tile_at_grid(cell)
			if tile == null or not bool(tile.walkable):
				continue
			figs.spawn(view, holder, view.call("_grid_float_to_world", Vector2(cell)), k, "Figur_%d" % k)
			k += 1
	var focus: Vector2 = view.call("_grid_float_to_world", HEX.plane_to_axial(centre_plane))
	var out_dir := OS.get_environment("SB_MEASURE_OUT").strip_edges()
	var first := true
	for zoom in zooms:
		var info: Dictionary = await _settle(view, zoom, focus)
		print("ZEIT einschwingen zoom=%s ms=%d bilder=%d bild_p95_ms=%.1f bild_max_ms=%.1f%s" % [str(zoom), int(info["ms"]), int(info["frames"]),
			float(info["p95"]), float(info["max"]), " (erste Aufnahme, kalt)" if first else ""])
		first = false
		_print_profile(view, "nach_zoom_%d" % int(zoom))
		var ft: Dictionary = await _frame_time(view)
		print("ZEIT bildzeit zoom=%s mittel_ms=%.2f median_ms=%.2f p95_ms=%.2f max_ms=%.2f (%d Bilder, Vorgabe vsync aus, max_fps 0)" % [str(zoom), ft["mittel"], ft["median"], ft["p95"], ft["max"], FRAME_SAMPLES])
		for i in 6:
			view.call("_request_viewport_redraw")
			await process_frame
		if out_dir != "":
			DirAccess.make_dir_recursive_absolute(out_dir)
			var vp: SubViewport = view.get("_subviewport")
			var image: Image = vp.get_texture().get_image()
			if image != null and not image.is_empty():
				if image.get_size() != SIZE:
					image.resize(SIZE.x, SIZE.y, Image.INTERPOLATE_LANCZOS)
				image.save_png("%s/z%s_%s.png" % [out_dir, str(int(zoom)), _tag])
				print("SHOT z", int(zoom), " ", _tag)
	print("INFO mitte_ebene=", centre_plane)
	view.queue_free()
	for i in 5:
		await process_frame
	print("A4_CAPTURE_DONE")
	quit(0)

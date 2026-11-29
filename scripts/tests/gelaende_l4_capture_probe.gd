extends SceneTree
## Aufnahmeprobe Paket L4 (Gelaende Stufe 4, Landmarken und Kulisse): satellite_crash_site, Bilder nach SB_MEASURE_OUT,
## Dateiname <stelle>_<zoom>_<SB_MEASURE_TAG>.png. Nur Bilder, aendert nichts am Spiel. Startet MIT Fenster (Wegwerf-APPDATA!):
##   godot_console.exe --path . --resolution 1280x720 -s res://scripts/tests/gelaende_l4_capture_probe.gd
## Marken fuer die Tafel: heute = SB_GELAENDE_LANDSCHAFT=0; l3 = SB_GELAENDE_LANDSCHAFT=1 und SB_L4_KULISSE=0; l4 = SB_GELAENDE_LANDSCHAFT=1.
## Umgebung: SB_L2_WOLKEN_STOP=1 (Wolken stehen), SB_L4_STELLEN="satellite,gebaeude,rampe,landmarken,rand,ecke" (nur diese Aufnahmen).
## Aufnahmen: satellite (5,5 / 34 / 120), gebaeude (Zoom 9, acht echte Figuren), rampe (Zoom 6, fuenf Figuren auf der Rampe),
## landmarken (dichteste Stelle der Landmarken, 34 / 120 / 12), rand (am Kartenrand, 34 / 120), ecke (Kartenecke, 120).
## Paket L4n (Nebel): SB_L4N_NEBEL=blackout|known setzt Nebel des Krieges (sichtbar Radius 14, erkundet Radius 30 um die Kartenmitte,
## nur blackout), SB_L4N_VORHER=1 nimmt den Ring vor der Aufnahme aus der Szene (Stand L4: Kulisse bei Nebel ausgeblendet).
## Figuren: echte Tripo-Figuren ueber den Weg des Spiels (gelaende_figuren_helper.gd), Kapsel nur als Rueckfall (Warnzeile).
const VIEW = preload("res://scripts/terrain/terrain_map_3d_view.gd")
const FIELD = preload("res://scripts/terrain/landscape_height_field.gd")
const KULISSE = preload("res://scripts/terrain/landscape_kulisse.gd")
const HEX = preload("res://scripts/terrain/hex_grid.gd")
const TILE = preload("res://scripts/terrain/terrain_tile_data.gd")
const FIGUREN = preload("res://scripts/tests/gelaende_figuren_helper.gd")
const SIZE := Vector2i(1280, 720)
const SETTLE_FRAMES_MAX := 1200
const MAP := "res://maps/satellite_crash_site.json"
const FOCUS_L0 := Vector2(207.1063, 1938.047)
const BUILDING_PLANE := Vector2(26.0, -6.0)

var _field = null
var _tag := "probe"
var _wanted: PackedStringArray = PackedStringArray()
var _fig_index := 0


func _init() -> void:
	create_timer(1500.0).timeout.connect(func() -> void:
		print("L4_CAPTURE_TIMEOUT")
		quit(2))
	call_deferred("_run")


func _want(shot: String) -> bool:
	return _wanted.is_empty() or _wanted.has(shot)


func _settle(view: Node, zoom: float, focus: Vector2) -> void:
	var stable := 0
	var last_key := ""
	for i in SETTLE_FRAMES_MAX:
		view.set("_camera_size", zoom)
		view.call("focus_world_position", focus)
		await process_frame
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
	for i in 30:
		await process_frame


func _shoot(view: Node, shot: String, zoom: float, plane: Vector2) -> void:
	var focus: Vector2 = view.call("_grid_float_to_world", HEX.plane_to_axial(plane))
	await _settle(view, zoom, focus)
	var camera: Camera3D = view.get("_camera")
	if _field != null and camera != null:
		var h: float = float(_field.height_at(plane.x, plane.y))
		var d: Vector3 = -camera.global_transform.basis.z
		if absf(h) > 0.05 and d.y < -0.01:
			var target := Vector3(plane.x, h, plane.y)
			var f3: Vector3 = target + d * ((0.0 - h) / d.y)
			focus = view.call("_position_3d_to_world", f3)
			await _settle(view, zoom, focus)
	if OS.get_environment("SB_L4N_VORHER") == "1":
		var kroot: Node = view.get("_kulisse_root")
		if kroot != null and kroot.get_parent() != null:
			kroot.get_parent().remove_child(kroot)
	var vp: SubViewport = view.get("_subviewport")
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	for i in 6:
		view.call("_request_viewport_redraw")
		await process_frame
	var out_dir := OS.get_environment("SB_MEASURE_OUT").strip_edges()
	if out_dir == "":
		return
	DirAccess.make_dir_recursive_absolute(out_dir)
	var image: Image = vp.get_texture().get_image()
	if image != null and not image.is_empty():
		if image.get_size() != SIZE:
			image.resize(SIZE.x, SIZE.y, Image.INTERPOLATE_LANCZOS)
		image.save_png("%s/%s_%s_%s.png" % [out_dir, shot, str(zoom).replace(".", "_"), _tag])
		print("SHOT ", shot, " ", zoom, " ", _tag)


func _add_figure(view: Node, root3: Node3D, world: Vector2, name: String) -> void:
	FIGUREN.spawn(view, root3, world, _fig_index, name)
	_fig_index += 1


func _spot_ramp(map, field) -> Dictionary:
	var best: Dictionary = {}
	var best_d := 1.0e9
	for t in map.get_tiles():
		if not TILE.is_explicit_ramp(t) or not bool(t.walkable):
			continue
		var dist: float = HEX.axial_to_plane(Vector2(t.grid_position)).distance_to(BUILDING_PLANE)
		if dist >= best_d:
			continue
		for d in range(6):
			var n: Vector2i = t.grid_position + HEX.DIRECTIONS[d]
			var nt = map.get_tile_at_grid(n)
			if nt == null or not bool(nt.walkable) or not field.edge_passable(t.grid_position, d):
				continue
			if TILE.stand_height(nt) - TILE.stand_height(t) < 0.2:
				continue
			best_d = dist
			best = {"low": t.grid_position, "high": n}
			break
	print("INFO spot_rampe ", best, " abstand=", best_d)
	return best


## Dichteste Stelle der Landmarken (meiste andere innerhalb 14 Felder); deterministisch aus dem Plan.
func _spot_landmarks(map) -> Vector2:
	var plan: Dictionary = KULISSE.plan_landmarks(map, 1.0)
	var list: Array = plan["landmarks"]
	var best := Vector2.ZERO
	var best_n := -1
	var best_cell := Vector2i.ZERO
	for a: Dictionary in list:
		var n := 0
		for b: Dictionary in list:
			if Vector2(a["plane"]).distance_to(Vector2(b["plane"])) <= 14.0:
				n += 1
		var cell: Vector2i = a["cell"]
		if n > best_n or (n == best_n and (cell.y < best_cell.y or (cell.y == best_cell.y and cell.x < best_cell.x))):
			best_n = n
			best = a["plane"]
			best_cell = cell
	print("INFO landmarken_gesamt=%d dichteste_stelle=%s darin=%d" % [list.size(), str(best), best_n])
	return best


func _run() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	root.size = SIZE
	_tag = OS.get_environment("SB_MEASURE_TAG").strip_edges()
	if _tag == "":
		_tag = "probe"
	var wanted_text := OS.get_environment("SB_L4_STELLEN").strip_edges()
	if wanted_text != "":
		_wanted = PackedStringArray(wanted_text.split(",", false))
	print("INFO schalter_env=", OS.get_environment("SB_GELAENDE_LANDSCHAFT"), " kulisse_env=", OS.get_environment("SB_L4_KULISSE"), " tag=", _tag)
	var map = load("res://scripts/terrain/terrain_map_data.gd").load_from_file(MAP)
	if map == null:
		print("L4_CAPTURE_FAIL map")
		quit(1)
		return
	var step: float = float(map.get_regional_height_step())
	var field = FIELD.new()
	field.configure(Array(map.get_tiles()), step, 1.0, {}, String(map.get_map_name()))
	_field = field
	var rect: Rect2 = field.plane_rect
	var view = VIEW.new()
	root.add_child(view)
	if view.has_method("set_mission_atmosphere_enabled"):
		view.set_mission_atmosphere_enabled(true)
	view.configure_from_map(map)
	for i in 10:
		await process_frame
	print("INFO landschaft_aktiv=", view.get("_landscape_active"), " kartenrechteck=", rect)
	var world_root: Node3D = view.get("_world_root")
	var fog_mode := OS.get_environment("SB_L4N_NEBEL").strip_edges()
	if fog_mode != "":
		var fcentre: Vector2i = HEX.round_axial(HEX.plane_to_axial(HEX.axial_to_plane(view.call("_world_to_grid_float", FOCUS_L0))))
		var vis := PackedStringArray()
		var expl := PackedStringArray()
		for tile in map.get_tiles():
			var dd: int = HEX.distance(tile.grid_position, fcentre)
			var tid := "tile_%d_%d" % [tile.grid_position.x, tile.grid_position.y]
			if dd <= 14:
				vis.append(tid)
			elif dd <= 30:
				expl.append(tid)
		view.call("set_fog_of_war_state", {"mode": "unexplored_blackout" if fog_mode == "blackout" else "known_terrain", "team_id": "l4n",
			"visible_tile_ids": vis, "explored_tile_ids": expl, "visibility_revision": 1})
		for i in 20:
			await process_frame
		print("INFO nebel=", fog_mode, " sichtbar=", vis.size(), " erkundet=", expl.size())

	if _want("satellite"):
		var centre: Vector2 = HEX.axial_to_plane(view.call("_world_to_grid_float", FOCUS_L0))
		await _shoot(view, "satellite", 34.0, centre)
		await _shoot(view, "satellite", 5.5, centre)
		await _shoot(view, "satellite", 120.0, centre)
		if view.has_method("get_kulisse_debug_snapshot"):
			var snap: Dictionary = view.call("get_kulisse_debug_snapshot")
			print("KULISSE ", JSON.stringify({"active": snap.get("active"), "landmarks": snap.get("landmarks"), "ring_rocks": snap.get("ring_rocks"),
				"placed": snap.get("placed"), "model_triangles": snap.get("model_triangles"), "dust_surfaces": snap.get("dust_surfaces"), "ring": snap.get("ring"), "missing": snap.get("missing")}))
	if _want("landmarken"):
		var spot := _spot_landmarks(map)
		await _shoot(view, "landmarken", 34.0, spot)
		await _shoot(view, "landmarken", 120.0, spot)
		await _shoot(view, "landmarken", 12.0, spot)
	if _want("rand"):
		# Randpunkt mit der hoechsten Randhoehe (Hochflaeche trifft den Rand): dort zeigt sich, ob der Rand als Wand abfaellt.
		var best_p := Vector2(rect.end.x, rect.position.y + rect.size.y * 0.5)
		var best_h := -1.0
		for i in range(200):
			var t := float(i) / 200.0
			for p in [Vector2(rect.end.x - 1.0, rect.position.y + rect.size.y * t), Vector2(rect.position.x + 1.0, rect.position.y + rect.size.y * t),
					Vector2(rect.position.x + rect.size.x * t, rect.end.y - 1.0), Vector2(rect.position.x + rect.size.x * t, rect.position.y + 1.0)]:
				var h: float = float(field.height_at(p.x, p.y))
				if h > best_h:
					best_h = h
					best_p = p
		print("INFO rand_stelle=%s hoehe=%.2f" % [str(best_p), best_h])
		await _shoot(view, "rand", 34.0, best_p)
		await _shoot(view, "rand", 120.0, best_p)
	if _want("ecke"):
		var corner := Vector2(rect.end.x - 20.0, rect.end.y - 12.0)
		await _shoot(view, "ecke", 120.0, corner)
	if _want("gebaeude"):
		var gfigs := Node3D.new()
		world_root.add_child(gfigs)
		var gcenter: Vector2i = HEX.round_axial(HEX.plane_to_axial(BUILDING_PLANE))
		var gi := 0
		for goff in [Vector2i(-3, 1), Vector2i(-2, 2), Vector2i(-1, 3), Vector2i(1, 2), Vector2i(-4, 3), Vector2i(-5, 2), Vector2i(2, 3), Vector2i(-6, 4)]:
			var gcell: Vector2i = gcenter + goff
			var gt = map.get_tile_at_grid(gcell)
			if gt == null or not bool(gt.walkable):
				continue
			_add_figure(view, gfigs, view.call("_grid_float_to_world", Vector2(gcell)), "Figur_%d" % gi)
			gi += 1
		print("INFO gebaeude_figuren=%d" % gi)
		await _shoot(view, "gebaeude", 9.0, BUILDING_PLANE)
		gfigs.queue_free()
	if _want("rampe"):
		var ramp: Dictionary = _spot_ramp(map, field)
		if not ramp.is_empty():
			var low: Vector2 = Vector2(ramp["low"])
			var high: Vector2 = Vector2(ramp["high"])
			var mid_plane: Vector2 = HEX.axial_to_plane(low.lerp(high, 0.5))
			var figures := Node3D.new()
			figures.name = "RampenFiguren"
			world_root.add_child(figures)
			for k in range(5):
				var a: Vector2 = low.lerp(high, float(k) / 4.0)
				_add_figure(view, figures, view.call("_grid_float_to_world", a), "Rampe_%d" % k)
			await _shoot(view, "rampe", 6.0, mid_plane)
			figures.queue_free()
	print("INFO figuren echt=%d rueckfall=%d" % [FIGUREN.real_count, FIGUREN.fallback_count])
	for w in FIGUREN.warnings:
		print("WARN ", w)
	view.queue_free()
	for i in 5:
		await process_frame
	print("L4_CAPTURE_DONE")
	quit(0)

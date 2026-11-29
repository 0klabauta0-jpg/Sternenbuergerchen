extends SceneTree
## Aufnahmeprobe Paket L3 (Gelaende Stufe 4, Regeln sichtbar machen): satellite_crash_site, Bilder nach SB_MEASURE_OUT,
## Dateiname <stelle>_<zoom>_<SB_MEASURE_TAG>.png. Nur Bilder, aendert nichts am Spiel. Startet MIT Fenster (Wegwerf-APPDATA!):
##   godot_console.exe --path . --resolution 1280x720 -s res://scripts/tests/gelaende_l3_capture_probe.gd
## Umgebung: SB_GELAENDE_LANDSCHAFT=1/0, SB_L2_WOLKEN_STOP=1 (Wolken stehen), SB_L3_STAUB=0 (kein Staubrand),
## SB_L3_STELLEN="gebaeude,satellite,befehl,..." (nur diese Aufnahmen), SB_L3_OHNE_EFFEKTE=1 (Gitter-/Nebel-Szenen ohne Auswahl),
## SB_N2_KARTE_DATEI=<pfad> (andere Karte laden), SB_N2_ZOOM120=1 (Stelle satellite zusaetzlich bei Zoom 120).
## Aufnahmen: gebaeude (Zoom 9), satellite (34, 5,5), befehl (gewaehlte Einheit, Gitter, 6,5), befehl_weit (Zoom 20),
## taste (Taste H, Gitter und gesperrte Kanten ueberall, Zoom 12), requisite (Requisite auf Fels, 6), rampe (Figuren auf Rampe, 6),
## wandfuss (Geroell, 5,5), nebel (Nebel des Krieges, 12), pad (Landefeld mit Staubrand, 7).
const VIEW = preload("res://scripts/terrain/terrain_map_3d_view.gd")
const FIELD = preload("res://scripts/terrain/landscape_height_field.gd")
const HEX = preload("res://scripts/terrain/hex_grid.gd")
const TILE = preload("res://scripts/terrain/terrain_tile_data.gd")
const RUBBLE = preload("res://scripts/terrain/cliff_foot_rubble.gd")
const SIZE := Vector2i(1280, 720)
const SETTLE_FRAMES_MAX := 900
const MAP := "res://maps/satellite_crash_site.json"
const FOCUS_L0 := Vector2(207.1063, 1938.047)
const BUILDING_PLANE := Vector2(26.0, -6.0)
const PAD_PLANE := Vector2(12.5, 9.6)

var _field = null
var _tag := "probe"
var _wanted: PackedStringArray = PackedStringArray()


func _init() -> void:
	create_timer(1200.0).timeout.connect(func() -> void:
		print("L3_CAPTURE_TIMEOUT")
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
		if pending.is_empty() and key == last_key and not lod_busy:
			stable += 1
		else:
			stable = 0
		last_key = key
		if stable >= 12:
			break
	# Gitter-Werte (alle 0,1 s) und Nachladen des Bildes abwarten
	for i in 30:
		await process_frame


func _shoot(view: Node, shot: String, zoom: float, plane: Vector2) -> void:
	var focus: Vector2 = view.call("_grid_float_to_world", HEX.plane_to_axial(plane))
	await _settle(view, zoom, focus)
	# Hoch liegende Stellen: die Kamera blickt schraeg, deshalb den Fokus laengs der Blickrichtung auf Hoehe 0 legen, damit die
	# Stelle in der Bildmitte steht.
	var camera: Camera3D = view.get("_camera")
	if _field != null and camera != null:
		var h: float = float(_field.height_at(plane.x, plane.y))
		var d: Vector3 = -camera.global_transform.basis.z
		if absf(h) > 0.05 and d.y < -0.01:
			var target := Vector3(plane.x, h, plane.y)
			var f3: Vector3 = target + d * ((0.0 - h) / d.y)
			focus = view.call("_position_3d_to_world", f3)
			await _settle(view, zoom, focus)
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


func _add_capsule(view: Node, root3: Node3D, world: Vector2, name: String, color: Color) -> void:
	var capsule := CapsuleMesh.new()
	capsule.radius = 0.11
	capsule.height = 0.6
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	var figure := MeshInstance3D.new()
	figure.name = name
	figure.mesh = capsule
	figure.material_override = material
	var y: float
	if bool(view.get("_landscape_active")):
		# Wie im Spiel (Paket L3): die Figur folgt der Oberflaeche an ihrem Punkt.
		var unit := Node2D.new()
		unit.set_meta("hex_ground_stand_height_logical", 0.0)
		unit.set_meta("hex_ground_moving", true)
		unit.set_meta("hex_ground_facing_angle", 0.0)
		root.add_child(unit)
		unit.global_position = world
		var motion: Dictionary = view.call("_get_hex_unit_motion_visual", unit)
		unit.queue_free()
		figure.position = Vector3(motion["position"]) + Vector3(0.0, 0.24, 0.0)
	else:
		# Heute: Standhoehe des Feldes, auf dem die Figur gerade steht (Stufe bis zum naechsten Feld).
		var cell: Vector2i = view.call("_world_to_grid_position", world)
		var p3: Vector3 = view.call("_world_to_3d_position", world, float(view.call("_get_grid_surface_y", cell)) + 0.06 + 0.3)
		figure.position = p3
	root3.add_child(figure)


func _unit_at(view: Node, plane: Vector2, with_focus: bool) -> Node2D:
	var unit := Node2D.new()
	root.add_child(unit)
	unit.global_position = view.call("_grid_float_to_world", HEX.plane_to_axial(plane))
	if with_focus:
		view.call("set_command_focus", [unit], true)
	return unit


func _walkable_near(map, plane: Vector2, radius: int) -> Vector2:
	var center: Vector2i = HEX.round_axial(HEX.plane_to_axial(plane))
	var best := Vector2i(center)
	var best_d := 9999.0
	for dq in range(-radius, radius + 1):
		for dr in range(-radius, radius + 1):
			var c: Vector2i = center + Vector2i(dq, dr)
			var t = map.get_tile_at_grid(c)
			if t == null or not bool(t.walkable) or not String(t.object_type_id).is_empty():
				continue
			var ok := true
			for d in HEX.DIRECTIONS:
				var n = map.get_tile_at_grid(c + d)
				if n == null or not bool(n.walkable) or absf(TILE.stand_height(n) - TILE.stand_height(t)) > 0.01:
					ok = false
					break
			if ok and Vector2(c).distance_to(Vector2(center)) < best_d:
				best_d = Vector2(c).distance_to(Vector2(center))
				best = c
	return HEX.axial_to_plane(Vector2(best))


func _spot_requisite(map, field, step: float) -> Vector2:
	var best := Vector2.ZERO
	var best_dev := -1.0
	for t in map.get_tiles():
		if String(t.object_type_id).is_empty() and int(t.object_height) <= 0:
			continue
		var plane: Vector2 = HEX.axial_to_plane(Vector2(t.grid_position))
		if plane.distance_to(BUILDING_PLANE) > 45.0:
			continue
		var dev := absf(float(field.height_at(plane.x, plane.y)) - float(t.height_level) * step)
		if dev > best_dev:
			best_dev = dev
			best = plane
	print("INFO spot_requisite=", best, " abweichung=", best_dev)
	return best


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


func _spot_rubble(map, field, step: float) -> Vector2:
	var best := Vector2.ZERO
	var best_d := 1.0e9
	var count := 0
	for t in map.get_tiles():
		var plane: Vector2 = HEX.axial_to_plane(Vector2(t.grid_position))
		var dist := plane.distance_to(BUILDING_PLANE)
		if dist > 60.0 or dist >= best_d:
			continue
		for d in range(6):
			var pts: Array = RUBBLE.landscape_points(field, t.grid_position, d, 1.0, step, 0.2908, 1.0)
			if pts.size() >= 3:
				best_d = dist
				best = plane + HEX.axial_to_plane(Vector2(HEX.DIRECTIONS[d])) * 0.35
				count = pts.size()
				break
	print("INFO spot_wandfuss=", best, " steine=", count)
	return best


func _fog_state(map, center: Vector2i) -> Dictionary:
	var visible := PackedStringArray()
	var explored := PackedStringArray()
	for dq in range(-12, 13):
		for dr in range(-12, 13):
			var c: Vector2i = center + Vector2i(dq, dr)
			if HEX.distance(c, center) > 12:
				continue
			var t = map.get_tile_at_grid(c)
			if t == null:
				continue
			if HEX.distance(c, center) <= 4:
				visible.append(String(t.tile_id))
			elif HEX.distance(c, center) <= 8:
				explored.append(String(t.tile_id))
	return {"mode": "unexplored_blackout", "team_id": "l3", "visible_tile_ids": visible, "explored_tile_ids": explored, "visibility_revision": 1}


func _run() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	root.size = SIZE
	_tag = OS.get_environment("SB_MEASURE_TAG").strip_edges()
	if _tag == "":
		_tag = "probe"
	var wanted_text := OS.get_environment("SB_L3_STELLEN").strip_edges()
	if wanted_text != "":
		_wanted = PackedStringArray(wanted_text.split(",", false))
	print("INFO schalter_env=", OS.get_environment("SB_GELAENDE_LANDSCHAFT"), " tag=", _tag)
	# Paket N2.1: SB_N2_KARTE_DATEI = andere Kartendatei (Kopie mit dem Entstufen-Vorschlag), die Repo-Karte bleibt unberuehrt.
	var map_path := OS.get_environment("SB_N2_KARTE_DATEI").strip_edges()
	if map_path == "":
		map_path = MAP
	var map = load("res://scripts/terrain/terrain_map_data.gd").load_from_file(map_path)
	if map == null:
		print("L3_CAPTURE_FAIL map")
		quit(1)
		return
	var step: float = float(map.get_regional_height_step())
	var field = FIELD.new()
	field.configure(Array(map.get_tiles()), step, 1.0, {}, String(map.get_map_name()))
	_field = field
	var view = VIEW.new()
	root.add_child(view)
	if view.has_method("set_mission_atmosphere_enabled"):
		view.set_mission_atmosphere_enabled(true)
	view.configure_from_map(map)
	for i in 10:
		await process_frame
	print("INFO landschaft_aktiv=", view.get("_landscape_active"))
	var world_root: Node3D = view.get("_world_root")
	var no_fx := OS.get_environment("SB_L3_OHNE_EFFEKTE").strip_edges() == "1"

	if _want("satellite"):
		await _shoot(view, "satellite", 34.0, HEX.axial_to_plane(view.call("_world_to_grid_float", FOCUS_L0)))
		await _shoot(view, "satellite", 5.5, HEX.axial_to_plane(view.call("_world_to_grid_float", FOCUS_L0)))
		if OS.get_environment("SB_N2_ZOOM120").strip_edges() == "1":
			await _shoot(view, "satellite", 120.0, HEX.axial_to_plane(view.call("_world_to_grid_float", FOCUS_L0)))
	if _want("gebaeude"):
		# Platzhalter-Figuren wie in der L1-Probe (acht Plaetze um die Gebaeudestelle), damit die Spalten vergleichbar sind.
		var gfigs := Node3D.new()
		world_root.add_child(gfigs)
		var gcenter: Vector2i = HEX.round_axial(HEX.plane_to_axial(BUILDING_PLANE))
		var gi := 0
		for goff in [Vector2i(-3, 1), Vector2i(-2, 2), Vector2i(-1, 3), Vector2i(1, 2), Vector2i(-4, 3), Vector2i(-5, 2), Vector2i(2, 3), Vector2i(-6, 4)]:
			var gcell: Vector2i = gcenter + goff
			var gt = map.get_tile_at_grid(gcell)
			if gt == null or not bool(gt.walkable):
				continue
			_add_capsule(view, gfigs, view.call("_grid_float_to_world", Vector2(gcell)), "Platzhalter_%d" % gi, Color(0.20, 0.42, 0.78))
			var gp: Vector2 = HEX.axial_to_plane(Vector2(gcell))
			var gn := gfigs.get_child(gi) as Node3D
			print("INFO figur %s y_mitte=%.3f hoehe=%.3f stand=%.3f" % [str(gcell), gn.position.y - 0.3, float(field.height_at(gp.x, gp.y)), TILE.stand_height(gt) * step])
			gi += 1
		await _shoot(view, "gebaeude", 9.0, BUILDING_PLANE)
		gfigs.queue_free()
	if _want("pad"):
		await _shoot(view, "pad", 7.0, PAD_PLANE)
	if _want("requisite"):
		var spot := _spot_requisite(map, field, step)
		await _shoot(view, "requisite", 6.0, spot)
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
				_add_capsule(view, figures, view.call("_grid_float_to_world", a), "Rampe_%d" % k, Color(0.20, 0.42, 0.78))
			await _shoot(view, "rampe", 6.0, mid_plane)
			figures.queue_free()
	if _want("wandfuss"):
		var foot := _spot_rubble(map, field, step)
		await _shoot(view, "wandfuss", 5.5, foot)
		if not no_fx:
			view.call("set_command_grid_hint", "key", true)
			await _shoot(view, "wandfuss_kanten", 5.5, foot)
			await _shoot(view, "wandfuss_kanten", 9.0, foot)
			view.call("set_command_grid_hint", "key", false)
	if _want("befehl"):
		var plane := _walkable_near(map, BUILDING_PLANE + Vector2(-5.0, 3.0), 10)
		var unit := _unit_at(view, plane, not no_fx)
		var figures := Node3D.new()
		world_root.add_child(figures)
		_add_capsule(view, figures, unit.global_position, "Gewaehlt", Color(0.95, 0.80, 0.20))
		await _shoot(view, "befehl", 6.5, plane)
		await _shoot(view, "befehl_weit", 20.0, plane)
		await _shoot(view, "befehl_mitte", 12.0, plane)
		view.call("set_command_focus", [], true)
		await _shoot(view, "befehl_ohne", 12.0, plane)
		if not no_fx:
			view.call("set_command_grid_hint", "key", true)
			await _shoot(view, "taste", 12.0, BUILDING_PLANE)
			view.call("set_command_grid_hint", "key", false)
		figures.queue_free()
		unit.queue_free()
	if _want("nebel"):
		var center: Vector2i = HEX.round_axial(HEX.plane_to_axial(BUILDING_PLANE + Vector2(-4.0, 4.0)))
		view.call("set_fog_of_war_state", _fog_state(map, center))
		for i in 60:
			await process_frame
		await _shoot(view, "nebel", 12.0, BUILDING_PLANE + Vector2(-4.0, 4.0))
		await _shoot(view, "nebel", 6.0, BUILDING_PLANE + Vector2(-4.0, 4.0))
	view.queue_free()
	for i in 5:
		await process_frame
	print("L3_CAPTURE_DONE")
	quit(0)

extends SceneTree
## Aufnahmeprobe Paket A1 (Schaukasten, 29.11.2026): laedt maps/schaukasten_gelaende.json mit dem Schalter Landschaft AN,
## Wolken still, sechs echte Tripo-Figuren (Freund/Feind, verschiedene Ruestungen, zwei auf der Hoehe), Zoom 9 / 34 / 120
## von festen Kamerapunkten. Nur Bilder, aendert nichts am Spiel. Startet MIT Fenster (Wegwerf-APPDATA!):
##   $env:APPDATA="$env:TEMP\sb_schaukasten_profil"; $env:SB_SCHAUKASTEN_RUNDE="0"
##   godot_console.exe --path . --windowed --resolution 1280x720 -s res://scripts/tests/schaukasten_capture_probe.gd
## Umgebung:
##   SB_MEASURE_OUT          Ausgabeordner (Standard C:\dev\SternenBuergerchen-builds\schaukasten-2026-11-29\runde_<N>)
##   SB_SCHAUKASTEN_RUNDE    Rundennummer <N> (Standard 0)
##   SB_GELAENDE_LANDSCHAFT  Standard hier 1 (Landschaft AN); 0 = Hexfelder (Vergleich)
##   SB_L2_WOLKEN_STOP       Standard hier 1 (Wolken still)
##   SB_SCHAUKASTEN_STELLEN  nur diese Aufnahmen, z. B. "z34,z120"; Standard: z9,z34,z120; "alle" = auch z9_mitte und z9_hoehe
## Aufnahmen (Dateiname <stelle>.png): z9 (Massiv, Zoom 9), z34 (Mitte, Zoom 34), z120 (Uebersicht, Zoom 120),
## dazu nur auf Wunsch (SB_SCHAUKASTEN_STELLEN=alle, +5 s) z9_mitte (Gebaeude, Pad, Figuren, Zoom 9) und z9_hoehe (Hoehe mit Aufgang
## und zwei Figuren, Zoom 9).
## Feste Kamerapunkte im Bildraum (u nach rechts, w nach unten, siehe tools/schaukasten_karte_bauen.py):
##   z9 (8, 25, Ziel auf halber Wandhoehe)  z34 (24, 18)  z120 (24, 18)  z9_mitte (25, 18)  z9_hoehe (38.5, 15)
## Zeilen im Protokoll: SCHAUKASTEN_ZEIT laden=.. aufnahme=.. gesamt=.. (Sekunden), SHOT <name> <zoom>, SCHAUKASTEN_DONE.
const VIEW = preload("res://scripts/terrain/terrain_map_3d_view.gd")
const FIELD = preload("res://scripts/terrain/landscape_height_field.gd")
const HEX = preload("res://scripts/terrain/hex_grid.gd")
const TILE = preload("res://scripts/terrain/terrain_tile_data.gd")
const TEST_UNIT = preload("res://scripts/npc/test_unit.gd")
const SIZE := Vector2i(1280, 720)
const SETTLE_FRAMES_MAX := 600
const MAP := "res://maps/schaukasten_gelaende.json"
const OUT_STANDARD := "C:/dev/SternenBuergerchen-builds/schaukasten-2026-11-29"
const S2 := 1.4142135623730951

## Figuren: id, Mannschaft, Ruestung, Bildraum (u, w)
const FIGUREN := [
	{"id": "f_schwer", "team": "team_alpha", "armor": "heavy", "u": 23.5, "w": 20.5},
	{"id": "f_anzug", "team": "team_alpha", "armor": "suit", "u": 25.6, "w": 19.8},
	{"id": "e_leicht", "team": "team_bravo", "armor": "light", "u": 29.5, "w": 21.0},
	{"id": "e_mittel", "team": "team_bravo", "armor": "medium", "u": 19.5, "w": 20.0},
	{"id": "f_hoehe_mittel", "team": "team_alpha", "armor": "medium", "u": 37.5, "w": 12.4, "hoehe": true},
	{"id": "e_hoehe_schwer", "team": "team_bravo", "armor": "heavy", "u": 40.8, "w": 13.4, "hoehe": true},
]

var _field = null
var _out := ""
var _t0 := 0
var _wanted: PackedStringArray = PackedStringArray()


func _init() -> void:
	_t0 = Time.get_ticks_msec()
	create_timer(240.0).timeout.connect(func() -> void:
		print("SCHAUKASTEN_TIMEOUT")
		quit(2))
	call_deferred("_run")


func _want(shot: String) -> bool:
	if _wanted.has("alle"):
		return true
	if _wanted.is_empty():
		return shot == "z9" or shot == "z34" or shot == "z120"
	return _wanted.has(shot)


func _secs() -> float:
	return float(Time.get_ticks_msec() - _t0) / 1000.0


## Bildraum (u, w) -> Ebene (x, z) der Sechsecke
func _uw_plane(u: float, w: float) -> Vector2:
	return Vector2((u + w) / S2, (w - u) / S2)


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
		if stable >= 8:
			break
	for i in 12:
		await process_frame


func _shoot(view: Node, shot: String, zoom: float, plane: Vector2, h_part: float = 1.0) -> void:
	var focus: Vector2 = view.call("_grid_float_to_world", HEX.plane_to_axial(plane))
	await _settle(view, zoom, focus)
	# Hoch liegende Stellen: Fokus laengs der Blickrichtung auf Hoehe 0 legen, damit die Stelle in der Bildmitte steht.
	# h_part = Anteil der Hoehe, auf den gezielt wird (1 = Oberseite in der Bildmitte, 0,5 = halbe Wandhoehe, damit Platte und Wand ins Bild passen).
	var camera: Camera3D = view.get("_camera")
	if _field != null and camera != null:
		var h: float = float(_field.height_at(plane.x, plane.y)) * h_part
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
	DirAccess.make_dir_recursive_absolute(_out)
	var image: Image = vp.get_texture().get_image()
	if image != null and not image.is_empty():
		if image.get_size() != SIZE:
			image.resize(SIZE.x, SIZE.y, Image.INTERPOLATE_LANCZOS)
		image.save_png("%s/%s.png" % [_out, shot])
		print("SHOT ", shot, " ", zoom, " t=%.1f" % _secs())


func _walkable_nearest(map, u: float, w: float, want_level: int) -> Vector2:
	var plane := _uw_plane(u, w)
	var center: Vector2i = HEX.round_axial(HEX.plane_to_axial(plane))
	var best := Vector2i(center)
	var best_d := 1.0e9
	for dq in range(-4, 5):
		for dr in range(-4, 5):
			var c: Vector2i = center + Vector2i(dq, dr)
			var t = map.get_tile_at_grid(c)
			if t == null or not bool(t.walkable) or not String(t.object_type_id).is_empty() or TILE.is_explicit_ramp(t):
				continue
			if want_level >= 0 and int(t.height_level) != want_level:
				continue
			var dist := HEX.axial_to_plane(Vector2(c)).distance_to(plane)
			if dist < best_d:
				best_d = dist
				best = c
	return HEX.axial_to_plane(Vector2(best))


func _make_actor(spec: Dictionary) -> Node2D:
	var actor: Node2D = TEST_UNIT.new()
	actor.unit_id = "schaukasten_%s" % String(spec["id"])
	actor.display_name = String(spec["id"])
	actor.team_id = String(spec["team"])
	actor.armor_id = String(spec["armor"])
	actor.weapon_1_id = "rifle"
	actor.weapon_2_id = "rifle"
	return actor


func _run() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	root.size = SIZE
	if OS.get_environment("SB_GELAENDE_LANDSCHAFT").strip_edges() == "":
		OS.set_environment("SB_GELAENDE_LANDSCHAFT", "1")
	if OS.get_environment("SB_L2_WOLKEN_STOP").strip_edges() == "":
		OS.set_environment("SB_L2_WOLKEN_STOP", "1")
	_out = OS.get_environment("SB_MEASURE_OUT").strip_edges()
	if _out == "":
		var runde := OS.get_environment("SB_SCHAUKASTEN_RUNDE").strip_edges()
		_out = "%s/runde_%s" % [OUT_STANDARD, runde if runde != "" else "0"]
	var wanted_text := OS.get_environment("SB_SCHAUKASTEN_STELLEN").strip_edges()
	if wanted_text != "":
		_wanted = PackedStringArray(wanted_text.split(",", false))
	print("INFO schalter=", OS.get_environment("SB_GELAENDE_LANDSCHAFT"), " wolken_stop=", OS.get_environment("SB_L2_WOLKEN_STOP"), " out=", _out)
	var map = load("res://scripts/terrain/terrain_map_data.gd").load_from_file(MAP)
	if map == null or map.has_load_issue():
		print("SCHAUKASTEN_FAIL map ", "" if map == null else map.get_load_issue_message())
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
	print("SCHAUKASTEN_ZEIT laden=%.1f s (Engine-Start bis Karte konfiguriert)" % _secs())
	print("INFO landschaft_aktiv=", view.get("_landscape_active"), " felder=", map.get_tiles().size())

	# Sechs echte Figuren (Kampf-Proxys der Einsatzansicht, wie im Spiel)
	var actors: Array = []
	for spec in FIGUREN:
		var plane := _walkable_nearest(map, float(spec["u"]), float(spec["w"]), 2 if bool(spec.get("hoehe", false)) else 0)
		var actor := _make_actor(spec)
		root.add_child(actor)
		actor.global_position = view.call("_grid_float_to_world", HEX.plane_to_axial(plane))
		actors.append(actor)
		var cell: Vector2i = HEX.round_axial(HEX.plane_to_axial(plane))
		var tile = map.get_tile_at_grid(cell)
		print("INFO figur %s %s %s feld=%s stufe=%d hoehe=%.3f" % [String(spec["id"]), String(spec["team"]), String(spec["armor"]), str(cell),
			int(tile.height_level) if tile != null else -1, float(field.height_at(plane.x, plane.y))])
	view.call("set_unit_nodes", actors)
	for i in 20:
		await process_frame
	var proxies := 0
	for actor in actors:
		var p = view.get("_unit_proxies_by_id").get(String(actor.unit_id), null)
		if p != null and p.has_meta("unit_model_family"):
			proxies += 1
	print("INFO tripo_figuren=", proxies, " von ", actors.size())

	if _want("z9"):
		await _shoot(view, "z9", 9.0, _uw_plane(8.0, 25.0), 0.5)
	if _want("z34"):
		await _shoot(view, "z34", 34.0, _uw_plane(24.0, 18.0))
	if _want("z120"):
		await _shoot(view, "z120", 120.0, _uw_plane(24.0, 18.0))
	if _want("z9_mitte"):
		await _shoot(view, "z9_mitte", 9.0, _uw_plane(25.0, 18.0))
	if _want("z9_hoehe"):
		await _shoot(view, "z9_hoehe", 9.0, _uw_plane(38.5, 15.0))
	print("SCHAUKASTEN_ZEIT gesamt=%.1f s (Engine-Start bis letzte Aufnahme)" % _secs())
	for actor in actors:
		actor.queue_free()
	view.queue_free()
	for i in 5:
		await process_frame
	print("SCHAUKASTEN_DONE")
	quit(0)

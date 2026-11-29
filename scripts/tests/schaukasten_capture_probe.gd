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
##   z9 (ab Runde 4: Kameragroesse 14, 8, 22, Boden; Runde 2/3: Zoom 9, 8, 24; bis Runde 1: Zoom 9, 8, 25, halbe Wandhoehe)  z34 (24, 18)  z120 (24, 18)  z9_mitte (25, 18)  z9_hoehe (38.5, 15)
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
const Z9_U := 1.0      # A4c: Terrassen-Massiv u -12..15, w 15,5..36 (Hauptplateau u -9..3, w 17,5..30); bis Runde 8: u 8
const Z9_W := 24.0     # A4c; Runde 7/8: 21,2
const Z9_SIZE := 30.0  # A4: ganzes Massiv samt Halde; Runde 4-8: 14 (kleineres Massiv)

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


func _sun(view: Node) -> DirectionalLight3D:
	var world = view.get("_world_root")
	if world == null:
		return null
	return (world as Node).get_node_or_null(VIEW.LIGHT_NAME) as DirectionalLight3D


## A2: Licht- und Schattenwerte zum Zeitpunkt der Aufnahme (klaert, ob Schatten im Spiel fehlen oder nur im Bild).
func _licht_zeile(view: Node, shot: String) -> void:
	var sun := _sun(view)
	if sun == null:
		print("LICHT ", shot, " keine Sonne")
		return
	var casting := 0
	var terrain := 0
	var stack: Array = [view]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n.name == "LandscapeTerrain" and n is GeometryInstance3D:
			terrain += 1
			if (n as GeometryInstance3D).cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
				casting += 1
		stack.append_array(n.get_children())
	var env: Environment = null
	var we = view.get("_environment")
	if we is WorldEnvironment:
		env = (we as WorldEnvironment).environment
	var to_sun: Vector3 = sun.global_transform.basis.z.normalized()
	var cam: Camera3D = view.get("_camera")
	if cam != null:
		var ahead: Vector3 = -cam.global_transform.basis.z
		var to_ground := -cam.global_position.y / ahead.y if ahead.y < -0.001 else -1.0
		print("KAMERA %s pos=%s groesse=%.1f nah=%.2f fern=%.1f abstand_boden=%.1f projektion=%d" % [shot, str(cam.global_position), cam.size,
			cam.near, cam.far, to_ground, int(cam.projection)])
	print("LICHT %s schatten=%s weite=%.0f deckkraft=%.2f drehung=%s zur_sonne=%s modus=%d gelaende_netze=%d davon_werfen=%d umgebung=%s" % [
		shot, str(sun.shadow_enabled), sun.directional_shadow_max_distance, sun.shadow_opacity, str(sun.rotation_degrees),
		str(to_sun), int(sun.directional_shadow_mode), terrain, casting,
		("%.2f" % env.ambient_light_energy) if env != null else "?"])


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


## Naechstes Feld der Art `kind` (massif_layout.gd K_*) zum Bildraumpunkt (u, w).
func _layout_cell(lay, kind: int, u: float, w: float, level: int = -1) -> Vector2i:
	var plane := _uw_plane(u, w)
	var best := Vector2i.ZERO
	var best_d := 1.0e9
	for cell: Vector2i in lay.cells:
		if lay.kind_at(cell) != kind:
			continue
		if level >= 0 and _field.stand_height_of(cell) != float(level) * 0.75:
			continue
		var dist := HEX.axial_to_plane(Vector2(cell)).distance_to(plane)
		if dist < best_d:
			best_d = dist
			best = cell
	return best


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
	# A2: Schuttfuss-Werte an festen Stellen (vor, links, rechts, hinter dem Massiv; Massiv u 2..14, w 21..29).
	var probe_out := PackedFloat32Array()
	probe_out.resize(8)
	var apron_line := "INFO schuttfuss"
	for spot in [[1.5, 36.4], [1.5, 37.2], [1.5, 38.3], [-10.4, 26.0], [-11.2, 26.0], [13.4, 26.0], [14.2, 26.0], [1.5, 15.6]]:
		var pl := _uw_plane(float(spot[0]), float(spot[1]))
		field.eval_in(field.region(field.chunk_of_plane(pl.x, pl.y)), pl.x, pl.y, probe_out)
		apron_line += " (%.1f,%.1f)=%.2f h=%.2f" % [float(spot[0]), float(spot[1]), probe_out[7], probe_out[0]]
	print(apron_line)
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
		# A2 Runde 2: Massiv seit Runde 1 hoeher (4,9) - Ziel von (8, 25, halbe Wandhoehe) auf (8, 24, Boden), damit Fuss
		# und Schuttfuss im Bild bleiben (Oberkante hinten wird knapp angeschnitten).
		# A2 Runde 4: ganzer Berg samt Halde und etwas Ebene wie im Zielausschnitt -> Kameragroesse 14 (kleinste, bei der
		# das 14 x 11 grosse Massiv mit Halde passt), Ziel Massivmitte quer, laengs so, dass Oberkante hinten und Haldenfuss
		# vorn im Bild sind. Dateiname bleibt z9 (Tafel und Vergleich).
		await _shoot(view, "z9", Z9_SIZE, _uw_plane(Z9_U, Z9_W), 0.0)
		_licht_zeile(view, "z9")
	if _want("z34"):
		await _shoot(view, "z34", 34.0, _uw_plane(24.0, 18.0))
		_licht_zeile(view, "z34")
	if _want("z120"):
		await _shoot(view, "z120", 120.0, _uw_plane(24.0, 18.0))
		_licht_zeile(view, "z120")
	# A2 Runde 1: Gegenprobe "Schatten aus" (nur auf Wunsch): dieselben Bilder ohne Schattenwurf; der Unterschied zeigt,
	# wo die Sonne im Bild Schatten wirft.
	if OS.get_environment("SB_SCHAUKASTEN_SCHATTENTEST").strip_edges() == "1":
		var sun := _sun(view)
		if sun != null:
			# Pruefklotz mit Standardmaterial vor dem Massiv: wirft er Schatten?
			var box := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(1.0, 4.0, 1.0)
			box.mesh = bm
			var p := _uw_plane(10.0, 31.0)
			box.position = Vector3(p.x, 2.0, p.y)
			(view.get("_world_root") as Node).add_child(box)
			# Die Ansicht setzt das Licht in jedem Bild neu (_ensure_nodes -> _apply_editor_light_settings): Schatten nur ueber
			# ihren eigenen Schalter abschalten, nicht am Licht.
			await _shoot(view, "z9_klotz", 9.0, _uw_plane(8.0, Z9_W), 0.0)
			view.call("set_editor_shadow_readability_enabled", false)
			await _shoot(view, "z9_klotz_ohne_schatten", 9.0, _uw_plane(8.0, Z9_W), 0.0)
			view.call("set_editor_shadow_readability_enabled", true)
			# Eigene Sonne mit Grundwerten statt der Ansichtssonne: liegt es am Licht oder an der Szene?
			sun.visible = false
			var own := DirectionalLight3D.new()
			own.shadow_enabled = true
			own.rotation_degrees = sun.rotation_degrees
			(view.get("_world_root") as Node).add_child(own)
			await _shoot(view, "z9_klotz_eigene_sonne", 9.0, _uw_plane(8.0, Z9_W), 0.0)
			var steps := [
				["a_weite60", "directional_shadow_max_distance", 60.0],
				["b_split2", "directional_shadow_mode", DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS],
				["c_ortho", "directional_shadow_mode", DirectionalLight3D.SHADOW_ORTHOGONAL],
				["d_ortho_pancake0", "directional_shadow_pancake_size", 0.0],
				["e_ortho_pancake200", "directional_shadow_pancake_size", 200.0],
				["f_split4_weite300", "directional_shadow_mode", DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS],
				["g_weite300", "directional_shadow_max_distance", 300.0],
			]
			for st in steps:
				own.set(String(st[1]), st[2])
				await _shoot(view, "z9_eigen_" + String(st[0]), 9.0, _uw_plane(8.0, Z9_W), 0.0)
			own.shadow_enabled = false
			await _shoot(view, "z9_klotz_eigene_sonne_ohne", 9.0, _uw_plane(8.0, Z9_W), 0.0)
			own.queue_free()
			sun.visible = true
			box.queue_free()
			view.call("set_editor_shadow_readability_enabled", false)
			await _shoot(view, "z9_ohne_schatten", 9.0, _uw_plane(8.0, Z9_W), 0.0)
			await _shoot(view, "z34_ohne_schatten", 34.0, _uw_plane(24.0, 18.0))
			await _shoot(view, "z120_ohne_schatten", 120.0, _uw_plane(24.0, 18.0))
			view.call("set_editor_shadow_readability_enabled", true)
			print("LICHT energie=%.2f sichtbar=%s maske=%d sky_mode=%d groesse_atlas=%d" % [sun.light_energy, str(sun.is_visible_in_tree()),
				sun.light_cull_mask, int(sun.sky_mode), int(ProjectSettings.get_setting("rendering/lights_and_shadows/directional_shadow/size", -1))])
			sun.visible = false
			await _shoot(view, "z9_ohne_sonne", 9.0, _uw_plane(8.0, Z9_W), 0.0)
			sun.visible = true
	if _want("z9_mitte"):
		await _shoot(view, "z9_mitte", 9.0, _uw_plane(25.0, 18.0))
	if _want("z9_hoehe"):
		await _shoot(view, "z9_hoehe", 9.0, _uw_plane(38.5, 15.0))
	# A4: Zoom 34 auf das Massiv (bei Schalter aus: Hexsaeulen der Stufe 16) und Nahbild mit drei Figuren oben (zwei auf dem Randfeld,
	# eine auf der Oberseite; Felder aus massif_layout.gd).
	if _want("z34_massiv"):
		await _shoot(view, "z34_massiv", 34.0, _uw_plane(Z9_U, 24.0))
	if _want("massiv_nah"):
		var lay = field.massif_layout()
		var edge_a := _layout_cell(lay, 5, -6.5, 29.5, 9)
		var edge_b := _layout_cell(lay, 5, -1.5, 29.5, 9)
		var top_c := _layout_cell(lay, 6, -4.0, 24.0, 9)
		var extra := [
			{"id": "oben_rand_1", "team": "team_alpha", "armor": "medium", "cell": edge_a},
			{"id": "oben_rand_2", "team": "team_bravo", "armor": "heavy", "cell": edge_b},
			{"id": "oben_mitte", "team": "team_alpha", "armor": "suit", "cell": top_c},
		]
		var extra_actors: Array = []
		for spec in extra:
			var plane2: Vector2 = HEX.axial_to_plane(Vector2(spec["cell"]))
			var actor2 := _make_actor(spec)
			root.add_child(actor2)
			actor2.global_position = view.call("_grid_float_to_world", HEX.plane_to_axial(plane2))
			extra_actors.append(actor2)
			print("INFO figur oben %s feld=%s art=%d ring=%d hoehe=%.3f" % [String(spec["id"]), str(spec["cell"]), lay.kind_at(spec["cell"]), lay.ring_at(spec["cell"]), float(field.height_at(plane2.x, plane2.y))])
		actors.append_array(extra_actors)
		view.call("set_unit_nodes", actors)
		for i in 20:
			await process_frame
		# Groesse 9 (A4: die Ansicht haelt die Kamera bei Landschaft ueber der hoechsten Karten-Hoehe, nichts wird abgeschnitten).
		await _shoot(view, "massiv_nah", 9.0, _uw_plane(-4.0, 28.0), 1.0)
		_licht_zeile(view, "massiv_nah")
	print("SCHAUKASTEN_ZEIT gesamt=%.1f s (Engine-Start bis letzte Aufnahme)" % _secs())
	for actor in actors:
		actor.queue_free()
	view.queue_free()
	for i in 5:
		await process_frame
	print("SCHAUKASTEN_DONE")
	quit(0)

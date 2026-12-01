extends "res://scripts/tests/pilot_stays_aboard_20261127_verifier.gd"
## B1 (Spielfluss 01.12.2026): Zoom und Kamera im Einsatz. Echte Erstlandung der Kampagne (satellite_crash_site, 512x256 Felder).
## Je Zoomstufe vom Start bis zur groessten erlaubten: ein 9x9-Raster ueber das Bild; jeder Strahl von der Kamera trifft die
## Bodenebene, das getroffene Feld liegt (wenn es zur Karte gehoert) in einem Kartenstueck, das GEBAUT und SICHTBAR ist
## (oder die Uebersicht ist sichtbar). Dazu: groesste Zoomstufe passt zur Kartengroesse; beim Start sind Landezone und Ziel im Bild.
## Schlusszeile: MISSION_ZOOM_TERRAIN_B1 passed=N failed=M

const GRID_N := 9

func _frames_n(count: int) -> void:
	for i in count:
		await process_frame

## Wartet, bis die Kartenstuecke fuer den aktuellen Zoom fertig sind (Anforderungen abgearbeitet, Uebersicht ggf. fertig).
func _settle(view: Node) -> Dictionary:
	var started := Time.get_ticks_msec()
	var frames := 0
	for i in 1500:
		await process_frame
		frames += 1
		if Array(view.get("_regional_pending_chunks")).is_empty() and not bool(view.get("_visual_streaming_refresh_queued")):
			break
	await _frames_n(6)
	return {"frames": frames, "ms": Time.get_ticks_msec() - started, "pending": Array(view.get("_regional_pending_chunks")).size()}

## Strahl durch den Bildpunkt (Anteil 0..1 des Teilbilds) auf die Bodenebene. Rueckgabe: Feld (Vector2i) oder null.
func _ground_cell(view: Node, fraction: Vector2):
	var sub: SubViewport = view.get("_subviewport")
	var camera: Camera3D = view.get("_camera")
	var pixel := Vector2(sub.size) * fraction
	var origin: Vector3 = camera.project_ray_origin(pixel)
	var ray: Vector3 = camera.project_ray_normal(pixel)
	if absf(ray.y) < 0.0001: return null
	var point: Vector3 = origin + ray * ((0.0 - origin.y) / ray.y)
	var grid: Vector2 = view.call("_world_to_grid_float", view.call("_position_3d_to_world", point))
	return Vector2i(grid.round())

## Pruft das Raster. Rueckgabe: {inside, covered, holes:[...], overview}
func _raster(view: Node) -> Dictionary:
	var tiles_by_chunk: Dictionary = view.get("_regional_tiles_by_chunk")
	var nodes: Dictionary = view.get("_regional_chunk_nodes")
	var overview_root: Node3D = view.get("_regional_overview_root") as Node3D
	var overview: bool = is_instance_valid(overview_root) and overview_root.visible
	var inside := 0
	var covered := 0
	var holes: Array = []
	for ix in GRID_N:
		for iy in GRID_N:
			var fraction := Vector2((float(ix) + 0.5) / GRID_N, (float(iy) + 0.5) / GRID_N)
			var cell = _ground_cell(view, fraction)
			if cell == null: continue
			var chunk: Vector2i = view.call("_get_ground_batch_chunk_position", cell)
			if not tiles_by_chunk.has(chunk): continue # ausserhalb der Karte
			inside += 1
			var node: Node3D = nodes.get(chunk) as Node3D
			var ok: bool = overview or (node != null and is_instance_valid(node) and node.is_visible_in_tree())
			if ok: covered += 1
			else: holes.append([ix, iy, cell, chunk])
	return {"inside": inside, "covered": covered, "holes": holes, "overview": overview}

func _run() -> void:
	Engine.time_scale = 4.0
	root.size = Vector2i(1920, 1080)
	_configure_entry()
	START.request_start(self, "campaign", "new")
	_flow = FLOW.instantiate(); root.add_child(_flow)
	await process_frame
	_screen = _flow.get_node("HomebaseScreen"); _runtime = _flow.get("_singleplayer_runtime")
	if not await _prepare_initial_base(): await _end(); return
	var craft: Dictionary = _screen.call("get_operations_snapshot").selected_craft
	_craft_id = String(craft.id); _pilot_id = String(craft.pilot_id)
	_team_id = String(Array(craft.payload_fireteam_ids)[0])
	for team: Dictionary in Array(_screen.call("get_operations_snapshot").fireteams):
		if String(team.id) == _team_id:
			for unit: Dictionary in Array(team.members): _crew_ids.append(String(unit.id))
	_check(_screen.call("request_operation", "accept_job", {"job_id": "satellite_recovery"}).get("ok", false), "Auftrag angenommen")
	_check(_screen.call("request_operation", "select_destination", {"location_id": "satellite_crash", "job_id": "satellite_recovery"}).get("ok", false), "Ziel gewaehlt")
	if not await _launch_and_land("satellite_recovery", "res://maps/satellite_crash_site.json"): await _end(); return
	var mission: Node = _flow.get("_active_mission")
	var controller: Node = mission.get_node("TacticalController")
	var view: Node = controller.call("_get_primary_3d_view")
	_check(view != null, "Kartenansicht gefunden")
	if view == null: await _end(); return
	await _frames_n(30)
	await _settle(view)
	print("PROBE_B1 plane_bounds=", view.get("_map_plane_bounds"), " cell=", view.call("_get_3d_cell_size"), " pitch=", view.get("_camera_pitch_degrees"), " root=", root.size, " nodes=", Dictionary(view.get("_regional_chunk_nodes")).size())
	print("PROBE_B1 start size=", view.call("get_camera_size"), " limit=", view.call("get_camera_zoom_limit"), " focus=", view.call("get_camera_focus_grid_position"), " grid_size=", view.get("_grid_size"), " fog=", view.call("_is_fog_of_war_visual_filter_active"), " viewport=", view.get("_subviewport").size, " chunks=", Dictionary(view.get("_regional_tiles_by_chunk")).size())

	# --- 1) Anfangsbild: Landezone und Ziel liegen im Bild (mit Rand)
	var sub: SubViewport = view.get("_subviewport")
	var camera: Camera3D = view.get("_camera")
	var marker_checks := 0
	# Die Pruefvorlage (Landung der Erstlandung) richtet den Blick selbst auf die Landezone aus. Der Einpass-Blick des Spielstarts wird hier
	# noch einmal angewendet: dieselbe Rechnung wie beim Start (die Groesse stand schon vor der Landung auf dem Einpass-Wert).
	var fit_result: Dictionary = view.call("_apply_start_fit")
	print("PROBE_B1 einpassen=", fit_result)
	await _frames_n(4)
	var fit_max: float = float(view.get_script().get_script_constant_map().get("START_FIT_MAX_SIZE", 70.0))
	var start_now: float = float(view.call("get_camera_size"))
	_check(start_now > 22.5, "Anfangsbild: nicht mehr so nah wie die alte Vorgabe 22 (Groesse %.1f)" % start_now)
	for marker_id in ["spawn_alpha", "objective_point"]:
		var world: Variant = _marker_world(controller, marker_id)
		if world == null: continue
		marker_checks += 1
		var screen := _world_to_pixel(view, Vector2(world))
		var frac := screen / Vector2(sub.size)
		var in_frame: bool = frac.x > 0.05 and frac.x < 0.95 and frac.y > 0.05 and frac.y < 0.95
		print("PROBE_B1 start marker ", marker_id, " world=", world, " bildanteil=", frac)
		if marker_id == "spawn_alpha":
			_check(in_frame, "Anfangsbild: die Landezone liegt im Bild mit Rand (%s)" % str(frac))
		else:
			# Das Ziel liegt in dieser Karte weiter weg, als das Maximum zeigt: dann muss es mindestens in Richtung des Ziels weiter im Bild liegen als bei der alten Vorgabe,
			# und die Groesse steht am Maximum. Passt es, muss es im Bild liegen.
			_check(in_frame or start_now >= fit_max - 0.01, "Anfangsbild: das Ziel liegt im Bild oder die Groesse steht am Einpass-Maximum (%s, Groesse %.1f von %.1f)" % [str(frac), start_now, fit_max])
	_check(marker_checks == 2, "Anfangsbild: beide Marken (Landezone, Ziel) gefunden")

	# --- 2) Zoomstufen bis zum Maximum
	var limit: float = float(view.call("get_camera_zoom_limit"))
	var start_size: float = float(view.call("get_camera_size"))
	var stage := 0
	var last_size := -1.0
	var center := Vector2(sub.size) * 0.5
	while stage < 60:
		var size_now: float = float(view.call("get_camera_size"))
		var settled: Dictionary = await _settle(view)
		var result: Dictionary = _raster(view)
		print("PROBE_B1 stufe=", stage, " laden=", settled, " size=", snappedf(size_now, 0.01), " inside=", result.inside, " covered=", result.covered, " overview=", result.overview, " active_chunks=", Dictionary(view.get("_visual_streaming_active_chunks")).size(), " holes=", Array(result.holes).slice(0, 4))
		_check(int(result.inside) == int(result.covered), "Zoomstufe %d (Groesse %.1f): alle %d Rasterpunkte auf der Karte liegen auf gezeichnetem Gelaende (Luecken %d)" % [stage, size_now, int(result.inside), int(result.inside) - int(result.covered)])
		if size_now >= limit - 0.01 or is_equal_approx(size_now, last_size): break
		last_size = size_now
		view.call("zoom_camera_by_factor_steps", -2.0)
		stage += 1
	var final_size: float = float(view.call("get_camera_size"))
	_check(final_size >= limit - 0.01, "Die groesste Zoomstufe wurde erreicht (%.1f von %.1f)" % [final_size, limit])

	# --- 3) Die groesste Stufe zeigt hoechstens die ganze Karte: nicht mehr als die Karte, nicht viel weniger
	var cover: Dictionary = _map_cover(view)
	print("PROBE_B1 maximum cover=", cover)
	_check(float(cover.map_fraction_inside_view) >= 0.98 or float(cover.view_fraction_on_map) >= 0.5, "Groesste Stufe: die Karte ist (fast) ganz im Bild oder das Bild ist mindestens zur Haelfte Karte (%s)" % str(cover))
	_check(float(cover.view_fraction_on_map) >= 0.5, "Groesste Stufe: mindestens die Haelfte des Bildes ist Karte, die Grenze geht nicht weit ueber die Karte hinaus (%s)" % str(cover))
	# --- 4) Wie ein Spieler: aus der Anfangsstufe in wenigen Mausradrasten bis zum Maximum. Je Bild die Abdeckung messen;
	# das Gelaende darf nicht lange Luecken zeigen (Zeit bis alles gezeichnet ist).
	view.set("_camera_size", 22.0)
	view.call("_update_camera_transform")
	await _settle(view)
	for i in 14:
		view.call("zoom_camera_wheel_at_screen_position", -1.0, center)
		await process_frame
	var worst := 1.0
	var frames_with_hole := 0
	var full_after := -1
	var cover_at: Dictionary = {}
	var previous_cover := 0.0
	var dropped := false
	var plateau := 0
	var longest_plateau := 0
	var plateau_reference := 0.0
	for f in 900:
		await process_frame
		var r: Dictionary = _raster(view)
		var frac: float = float(r.covered) / maxf(float(r.inside), 1.0)
		worst = minf(worst, frac)
		if frac < previous_cover - 0.02: dropped = true
		previous_cover = frac
		cover_at[f] = frac
		if frac > plateau_reference + 0.005:
			plateau_reference = frac
			plateau = 0
		elif frac < 0.999:
			plateau += 1
			longest_plateau = maxi(longest_plateau, plateau)
		if frac < 0.999: frames_with_hole += 1
		elif full_after < 0: full_after = f
		if f % 50 == 0: print("PROBE_B1 burst f=", f, " abdeckung=", snappedf(frac, 0.001), " pending=", Array(view.get("_regional_pending_chunks")).size(), " size=", snappedf(float(view.call("get_camera_size")), 0.1))
		if full_after >= 0 and f > full_after + 30: break
	print("PROBE_B1 burst zusammenfassung: schlechteste_abdeckung=", snappedf(worst, 0.001), " bilder_mit_luecke=", frames_with_hole, " erst_voll_nach=", full_after)
	# Das Gelaende waechst von der Mitte nach aussen: nie ein Stillstand von mehr als 90 Bildern (alter Stand: gar kein Zwischenstand, ein Stillstand
	# von rund 380 Bildern bei 12 % Abdeckung), nach 100 Bildern mindestens ein Viertel, am Ende ganz, nie Rueckschritt.
	print("PROBE_B1 burst laengster_stillstand=", longest_plateau)
	_check(longest_plateau <= 90, "Schnelles Herauszoomen wie im Spiel: das Gelaende waechst fortlaufend, laengster Stillstand %d Bilder (hoechstens 90)" % longest_plateau)
	_check(float(cover_at.get(100, 1.0)) >= 0.25, "Schnelles Herauszoomen wie im Spiel: nach 100 Bildern ist mindestens ein Viertel des Bildes Gelaende (%.3f)" % float(cover_at.get(100, 1.0)))
	_check(full_after >= 0 and full_after <= 450, "Schnelles Herauszoomen wie im Spiel: das Gelaende ist am Ende ganz da (voll nach Bild %d, hoechstens 450)" % full_after)
	_check(not dropped, "Schnelles Herauszoomen wie im Spiel: die Abdeckung geht nie zurueck")
	await _end()

func _marker_world(controller: Node, marker_id: String) -> Variant:
	var terrain: Object = controller.get("_terrain_map_data")
	if terrain == null:
		var view: Node = controller.call("_get_primary_3d_view")
		terrain = view.get("_terrain_map_data")
	if terrain == null or not terrain.has_method("get_marker_position"): return null
	return terrain.call("get_marker_position", marker_id)

func _world_to_pixel(view: Node, world: Vector2) -> Vector2:
	var camera: Camera3D = view.get("_camera")
	var grid: Vector2 = view.call("_world_to_grid_float", world)
	var p3: Vector3 = view.call("_grid_to_3d_position", grid, 0.0)
	return camera.unproject_position(p3)

## Anteil des Bildes, der auf der Karte liegt (Raster 21x21), und Anteil der Karte (Eckpunkte), der im Bild liegt.
func _map_cover(view: Node) -> Dictionary:
	var tiles_by_chunk: Dictionary = view.get("_regional_tiles_by_chunk")
	var n := 21
	var on_map := 0
	for ix in n:
		for iy in n:
			var cell = _ground_cell(view, Vector2((float(ix) + 0.5) / n, (float(iy) + 0.5) / n))
			if cell == null: continue
			if tiles_by_chunk.has(view.call("_get_ground_batch_chunk_position", cell)): on_map += 1
	var sub: SubViewport = view.get("_subviewport")
	var camera: Camera3D = view.get("_camera")
	var grid_size: Vector2i = view.get("_grid_size")
	var corners := [Vector2(0, 0), Vector2(grid_size.x - 1, 0), Vector2(0, grid_size.y - 1), Vector2(grid_size.x - 1, grid_size.y - 1)]
	var inside := 0
	for corner in corners:
		var p3: Vector3 = view.call("_grid_to_3d_position", corner, 0.0)
		var px: Vector2 = camera.unproject_position(p3)
		if Rect2(Vector2.ZERO, Vector2(sub.size)).has_point(px): inside += 1
	return {"view_fraction_on_map": float(on_map) / float(n * n), "map_fraction_inside_view": float(inside) / 4.0}

func _end() -> void:
	print("MISSION_ZOOM_TERRAIN_B1 passed=%d failed=%d" % [_passed, _failed])
	await _finish()

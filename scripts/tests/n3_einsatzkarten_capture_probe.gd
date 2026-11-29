extends SceneTree
## Aufnahme-Probe N3 (29.11.2026): Einsatzkarten mit den neuen Tripo-Modellen, vorher/nachher.
## Startet MIT Fenster (ohne --headless), beendet sich selbst; harte Obergrenze 420 Sekunden.
##
## Umgebungsvariablen:
##   SB_CAPTURE_OUT (Pflicht) Ausgabeordner fuer die PNG (1280 x 720)
##   SB_N3_MAP      (freiwillig) Kartendatei (res:// oder absoluter Pfad), Vorgabe res://maps/satellite_crash_site.json
##   SB_N3_SHOTS    (freiwillig) Motive "name:x:z:groesse;..." in Ebenen-Einheiten der Karte (place_presentation.center);
##                  Vorgabe: Satelliten-Karte (Gebaeudestelle, Absturzstelle, Furche bei 9, Ueberblick bei 34)
##   SB_N3_PREFIX   (freiwillig) Vorsatz der Dateinamen, z. B. "vorher_" oder "nachher_"
const VIEW = preload("res://scripts/terrain/terrain_map_3d_view.gd")
const MAP = preload("res://scripts/terrain/terrain_map_data.gd")
const SIZE := Vector2i(1280, 720)
const DEFAULT_SHOTS := "gebaeude:31:-9:9;satellit:33.5:31:9;furche:21:26:9;ueberblick:24:12:34;siedlung:28:-8:34"
var _out := ""


func _init() -> void:
	create_timer(420.0).timeout.connect(func() -> void:
		print("CAPTURE_TIMEOUT")
		quit(2))
	call_deferred("_run")


func _settle(view: Node) -> void:
	for i in 10:
		await process_frame
	for i in 900:
		if Array(view.get("_regional_pending_chunks")).is_empty():
			break
		await process_frame
	view.call("_request_viewport_redraw", true)
	for i in 4:
		await process_frame


func _run() -> void:
	_out = OS.get_environment("SB_CAPTURE_OUT").strip_edges()
	if _out.is_empty():
		print("CAPTURE_FAIL SB_CAPTURE_OUT fehlt")
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(_out)
	root.size = SIZE
	root.content_scale_size = SIZE
	var map_path := OS.get_environment("SB_N3_MAP").strip_edges()
	if map_path.is_empty():
		map_path = "res://maps/satellite_crash_site.json"
	var shots := OS.get_environment("SB_N3_SHOTS").strip_edges()
	if shots.is_empty():
		shots = DEFAULT_SHOTS
	var prefix := OS.get_environment("SB_N3_PREFIX").strip_edges()
	var map = MAP.load_from_file(map_path)
	if map == null:
		print("CAPTURE_FAIL Karte ", map_path)
		quit(2)
		return
	var view = VIEW.new()
	root.add_child(view)
	view.set_mission_atmosphere_enabled(true)
	view.configure_from_map(map)
	view.set_authoring_markers_visible(false)
	await _settle(view)
	var cell: float = float(view.call("_get_3d_cell_size"))
	# SB_N3_FIGUR="x:z": eigene Figur (Tripo-Soldat, 1,8 m) an diese Ebenen-Stelle stellen; Dach-Schaltstelle sieht sie als eigene Einheit
	var figur := OS.get_environment("SB_N3_FIGUR").strip_edges()
	if not figur.is_empty():
		var parts_f := figur.split(":")
		var plane := Vector2(float(parts_f[0]), float(parts_f[1]))
		var soldier: Node3D = (load("res://art/figuren_soldat_20261128/soldat_medium_01.glb") as PackedScene).instantiate()
		var dressing: Node3D = view.get("_place_dressing_root")
		dressing.add_child(soldier)
		# Tripo-Soldat: Rohmass 2,0 hoch, Mitte im Ursprung (y -1 bis +1) -> Figur 0,5235 Einheiten, Fuesse auf Gelaendehoehe 0
		soldier.scale = Vector3.ONE * (0.5235 / 2.0)
		soldier.position = Vector3(plane.x * cell, 1.0 * soldier.scale.y, plane.y * cell)
		var ctrl: Node = dressing.get_node_or_null("GebaeudeDach")
		if ctrl != null:
			ctrl.set_process(false)
			print("INFO Daecher aus: ", ctrl.call("refresh_from_units", [{"plane": plane, "team": "team_alpha"}], "team_alpha"))
	for shot in shots.split(";", false):
		var parts := shot.split(":")
		if parts.size() < 4:
			continue
		var focus: Vector2 = view.call("_position_3d_to_world", Vector3(float(parts[1]) * cell, 0.0, float(parts[2]) * cell))
		view.set("_camera_size", float(parts[3]))
		view.call("focus_world_position", focus)
		view.call("_update_camera_transform")
		await _settle(view)
		var vp: SubViewport = view.get("_subviewport")
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		for i in 24:
			view.call("_request_viewport_redraw")
			await process_frame
		var image: Image = vp.get_texture().get_image()
		var file := "%s%s_z%s.png" % [prefix, parts[0], str(parts[3]).replace(".", "p")]
		if image == null or image.is_empty():
			print("CAPTURE_FAIL ", file)
			continue
		if image.get_size() != SIZE:
			image.resize(SIZE.x, SIZE.y, Image.INTERPOLATE_LANCZOS)
		print("CAPTURE ", file, " err=", image.save_png(_out.path_join(file)))
	print("CAPTURE_DONE")
	quit(0)

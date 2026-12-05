extends SceneTree
## Task BASIS_KARTE_RECHTECK_2026_12_05: Vorher/Nachher-Bilder der Kampagnen-Heimatbasis (nicht kopflos, 1920 x 1080).
## Kamera wie die Basis selbst (Gier 24, Standardneigung); feste Fokusfelder und Groessen, damit vorher und
## nachher exakt dieselbe Kamera haben. Axiale Feldkoordinaten bleiben beim Umspeichern gleich.
## Schreibt nur PNG-Dateien nach SB_BR_CAPTURE_DIR (ausserhalb des Projekts); SB_BR_CAPTURE_TAG z. B. "_vorher".
## SB_BR_MAP=frontier waehlt die freie Heimatbasis statt der Kampagnenbasis.

const SIZE := Vector2i(1920, 1080)
const SHOTS := [
	{"id": "a_gesamt", "focus": Vector2i(17, 18), "size": 150.0},
	{"id": "b_mittel", "focus": Vector2i(14, 12), "size": 70.0},
	{"id": "c_plateaus", "focus": Vector2i(13, -6), "size": 26.0},
	{"id": "d_ostgruppe", "focus": Vector2i(55, 36), "size": 34.0},
	# Alte Schnittkante: q = 65 war die letzte Spalte; nachher setzt sich das Gelaende rechts davon fort.
	{"id": "e_schnittkante_ost", "focus": Vector2i(65, -10), "size": 40.0},
	# Gegenseite: hier lag frueher Gelaende links der neuen Kante (Zeile r = 50, q = -30 war Rand).
	{"id": "f_schnittkante_west", "focus": Vector2i(-25, 50), "size": 40.0},
]

var _output := ""
var _tag := ""


func _initialize() -> void:
	create_timer(900.0).timeout.connect(func() -> void:
		printerr("CAPTURE_TIMEOUT")
		quit(3))
	call_deferred("_run")


func _frames(count: int = 8) -> void:
	for i in count:
		await process_frame


func _settle(view) -> void:
	await _frames(10)
	for i in 1500:
		if Array(view.get("_regional_pending_chunks")).is_empty():
			break
		await process_frame
	view.call("_request_viewport_redraw", true)
	await _frames(30)


func _capture(id: String, info: String) -> void:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var path := _output.path_join(id + _tag + ".png")
	var ok := image != null and image.save_png(path) == OK
	print("CAPTURE %s %s %s" % ["OK" if ok else "FAIL", path, info])


## Bildkoordinaten der alten (Parallelogramm) und neuen (versetzte Zeilen) Kartenkontur sowie einer Gebaeudeachse,
## damit die Vergleichsbilder die Schnittlinie und das wandernde Dreieck markieren koennen. Gleiche Kamera vorher/nachher.
func _write_outlines(view, id: String) -> void:
	var camera: Camera3D = view.get("_camera")
	var vp_size := Vector2(camera.get_viewport().get_visible_rect().size)
	var scale_to_image := Vector2(SIZE) / vp_size
	var project := func(q: float, r: float) -> Array:
		var p: Vector3 = view.call("_grid_to_3d_position", Vector2(q, r), 0.0)
		var s: Vector2 = camera.unproject_position(p) * scale_to_image
		return [s.x, s.y]
	var old_outline: Array = [project.call(-30.5, -30.5), project.call(65.5, -30.5), project.call(65.5, 67.5), project.call(-30.5, 67.5)]
	# Rechteck: q-Start -21 - floor(r/2); Ebene x -21..74,5 → Ecken ueber q = x - r/2.
	var new_outline: Array = []
	for corner in [Vector2(-21.5, -30.5), Vector2(75.0, -30.5), Vector2(75.0, 67.5), Vector2(-21.5, 67.5)]:
		new_outline.append(project.call(corner.x - corner.y * 0.5, corner.y))
	# Gebaeudeachse: Welt-x-Linie entlang der Vorderkante von Habitat und Halle (Ebene z ≈ 7,5 → r ≈ 8,66).
	var axis_r := 7.5 / (sqrt(3.0) * 0.5)
	var axis: Array = [project.call(-30.0 - axis_r * 0.5, axis_r), project.call(80.0 - axis_r * 0.5, axis_r)]
	var data := {"id": id, "old": old_outline, "new": new_outline, "axis": axis, "viewport": [vp_size.x, vp_size.y]}
	var file := FileAccess.open(_output.path_join(id + "_kontur.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(data))


## Ganze Einsatzkarte mit Standard-Iso-Kamera der Kartenansicht (Gier 45), Fokus auf der Kartenmitte.
func _capture_whole_regional(path: String, id: String, size: float) -> void:
	var map = load("res://scripts/terrain/terrain_map_data.gd").load_from_file(path)
	var rect := Rect2()
	var first := true
	for tile in map.get_tiles():
		rect = Rect2(tile.world_position, Vector2.ZERO) if first else rect.expand(tile.world_position)
		first = false
	var view = load("res://scripts/terrain/terrain_map_3d_view.gd").new()
	root.add_child(view)
	view.set_authoring_markers_visible(false)
	view.set_mission_atmosphere_enabled(true)
	view.configure_from_map(map, rect.get_center(), 30.0)
	await _settle(view)
	view.set("_camera_size", size)
	view.call("_update_camera_transform")
	view.call("_request_viewport_redraw", true)
	await _settle(view)
	await _frames(60)
	await _settle(view)
	await _capture(id, "size=%.1f yaw=%.1f tiles=%d" % [view.get_camera_size(), view.get_camera_yaw_degrees(), map.get_tiles().size()])


func _run() -> void:
	_output = OS.get_environment("SB_BR_CAPTURE_DIR")
	_tag = OS.get_environment("SB_BR_CAPTURE_TAG")
	if _output.is_empty() or DisplayServer.get_name() == "headless":
		printerr("Bildbeleg braucht SB_BR_CAPTURE_DIR und ein echtes Fenster")
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(_output)
	root.size = SIZE
	root.content_scale_size = SIZE
	if OS.get_environment("SB_BR_MAP") == "aschental":
		await _capture_whole_regional("res://maps/satellite_crash_site.json", "aschental_gesamt", float(OS.get_environment("SB_BR_SIZE")) if OS.has_environment("SB_BR_SIZE") else 300.0)
		print("CAPTURE_ENDE")
		quit(0)
		return
	# SB_BR_WHOLE="pfad|id|groesse;pfad|id|groesse": ganze Einsatzkarten zur Formkontrolle.
	if OS.has_environment("SB_BR_WHOLE"):
		for spec in OS.get_environment("SB_BR_WHOLE").split(";"):
			var parts := spec.split("|")
			await _capture_whole_regional(parts[0], parts[1], float(parts[2]))
			for child in root.get_children():
				if child.get_script() == load("res://scripts/terrain/terrain_map_3d_view.gd"):
					child.queue_free()
			await _frames(6)
		print("CAPTURE_ENDE")
		quit(0)
		return
	var base: Control = (load("res://scenes/meta/explorable_homebase.tscn") as PackedScene).instantiate()
	root.add_child(base)
	base.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if OS.get_environment("SB_BR_MAP") != "frontier":
		base.call("set_transport_snapshot", {"mode": "campaign"})
	var started_ms := Time.get_ticks_msec()
	base.call("set_active", true)
	var view = base.get("_view")
	var map = base.get("_map_data")
	await _settle(view)
	var settle_ms := Time.get_ticks_msec() - started_ms
	await _frames(30)
	# Leistungsbeleg: mittlere und groesste Bildzeit an der Standardkamera der Basis, dazu gerenderte Felder.
	var frame_start := Time.get_ticks_usec()
	var worst := 0
	var last := frame_start
	for i in 120:
		await process_frame
		var now := Time.get_ticks_usec()
		worst = maxi(worst, now - last)
		last = now
	print("PERF settle_ms=%d frame_avg_ms=%.2f frame_max_ms=%.2f rendered_tiles=%d streaming=%s" % [settle_ms, float(last - frame_start) / 120000.0, float(worst) / 1000.0, int(view.get("_map_tile_count")), str(view.get("_visual_streaming_active"))])
	print("MAP %s tiles=%d" % [String(base.get("_map_path")), map.get_tiles().size()])
	for shot in SHOTS:
		var tile = map.get_tile_at_grid(shot.focus)
		if tile == null:
			printerr("FOKUSFELD FEHLT ", shot.focus)
			continue
		view.set("_camera_size", float(shot.size))
		view.set("_camera_yaw_degrees", 24.0)
		view.call("focus_world_position", tile.world_position)
		view.call("_update_camera_transform")
		await _settle(view)
		await _capture(String(shot.id), "focus=%s size=%.1f yaw=%.1f pitch=%.1f" % [str(shot.focus), view.get_camera_size(), view.get_camera_yaw_degrees(), float(view.get("_camera_pitch_degrees"))])
		_write_outlines(view, String(shot.id))
	print("CAPTURE_ENDE")
	quit(0)

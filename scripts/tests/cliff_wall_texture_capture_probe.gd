extends SceneTree
## Aufnahme-Probe Paket K1 (Klippenwand-Textur). Startet MIT Fenster (ohne --headless), beendet sich selbst;
## harte Obergrenze ueber einen Timer. Laeuft auch auf einem Stand ohne die Wandtextur (Vorher-Bilder).
##
## Pflicht: Umgebungsvariable SB_CAPTURE_OUT = Ausgabeordner. Optional SB_CLIFF_TEX_OVERRIDE=<zahl>
## (Staerke der Wandtextur, nur Aufnahmen; ohne Variable gilt das Profil bzw. auf altem Stand nichts).
## Motive: Windbruch und GM01, je "nah" (_camera_size 5.5) und "standard" (34), 1280 x 720 (Bild der
## 3D-Ansicht). Die Kamera zeigt auf die hoechste Klippenstufe: Nachbarfelder mit dem groessten
## Hoehenunterschied (height_level), bevorzugt so, dass das niedrigere Feld auf dem Bildschirm unten
## liegt (die Wand zeigt zur Kamera), in der Kartenmitte (Randbereich ausgenommen).
const VIEW = preload("res://scripts/terrain/terrain_map_3d_view.gd")
const SIZE := Vector2i(1280, 720)
const SHOTS := [
	{"name": "windbruch", "map": "res://maps/windbruch_outpost.json"},
	{"name": "gm01", "map": "res://maps/Ground_Mission01_32x32.json"},
]
const ZOOMS := [["nah", 5.5], ["standard", 34.0]]

var _out_dir: String = ""


func _init() -> void:
	create_timer(170.0).timeout.connect(func() -> void:
		print("CAPTURE_TIMEOUT")
		quit(2))
	call_deferred("_run")


## Sucht das Nachbarpaar mit dem groessten Hoehenunterschied. Gibt {focus, high, low, diff} zurueck.
func _find_cliff(map) -> Dictionary:
	var tiles: Array = map.get_tiles()
	var size: Vector2i = map.get_grid_size()
	if tiles.is_empty():
		return {}
	# Nachbarabstand aus dem ersten Feld mit Nachbarn: kleinster Abstand zu den 8 Gitternachbarn.
	var step := INF
	for tile in tiles:
		for dx in [-1, 0, 1]:
			for dy in [-1, 0, 1]:
				if dx == 0 and dy == 0:
					continue
				var other = map.get_tile_at_grid(tile.grid_position + Vector2i(dx, dy))
				if other != null:
					step = minf(step, tile.world_position.distance_to(other.world_position))
		if step < INF:
			break
	if step == INF:
		return {}
	var best := {}
	var best_score := -INF
	for tile in tiles:
		var gp: Vector2i = tile.grid_position
		var rel := Vector2(float(gp.x) / maxf(1.0, float(size.x)), float(gp.y) / maxf(1.0, float(size.y)))
		if rel.x < 0.2 or rel.x > 0.8 or rel.y < 0.2 or rel.y > 0.8:
			continue
		for dx in [-1, 0, 1]:
			for dy in [-1, 0, 1]:
				if dx == 0 and dy == 0:
					continue
				var other = map.get_tile_at_grid(gp + Vector2i(dx, dy))
				if other == null or tile.world_position.distance_to(other.world_position) > step * 1.15:
					continue
				var diff: int = int(tile.height_level) - int(other.height_level)
				if diff <= 0:
					continue
				# tile ist die Hochseite, other die Tiefseite.
				var score: float = float(diff) * 100.0
				if other.world_position.y > tile.world_position.y + 0.01:
					score += 50.0  # Tiefseite unten im Bild: Wand zeigt zur Kamera
				score -= absf(rel.x - 0.5) * 10.0 + absf(rel.y - 0.5) * 10.0
				if score > best_score:
					best_score = score
					best = {
						"focus": (tile.world_position + other.world_position) * 0.5,
						"high": tile.world_position, "low": other.world_position, "diff": diff,
					}
	return best


func _capture(view: Node, file: String, size: float, focus: Vector2) -> void:
	view.set("_camera_size", size)
	view.call("focus_world_position", focus)
	var vp: SubViewport = view.get("_subviewport")
	if vp == null:
		print("CAPTURE_FAIL no viewport ", file)
		return
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	for i in 24:
		view.call("_request_viewport_redraw")
		await process_frame
	var image: Image = vp.get_texture().get_image()
	if image == null or image.is_empty():
		print("CAPTURE_FAIL empty ", file)
		return
	if image.get_size() != SIZE:
		image.resize(SIZE.x, SIZE.y, Image.INTERPOLATE_LANCZOS)
	var err: int = image.save_png(_out_dir + "/" + file)
	print("CAPTURE ", file, " err=", err, " size=", image.get_size())


func _run() -> void:
	_out_dir = OS.get_environment("SB_CAPTURE_OUT").strip_edges()
	if _out_dir == "":
		push_error("SB_CAPTURE_OUT fehlt (Ausgabeordner).")
		print("CAPTURE_FAIL SB_CAPTURE_OUT fehlt")
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(_out_dir)
	root.size = SIZE
	print("INFO override=", OS.get_environment("SB_CLIFF_TEX_OVERRIDE"))
	for shot in SHOTS:
		var map = load("res://scripts/terrain/terrain_map_data.gd").load_from_file(String(shot.map))
		if map == null:
			print("CAPTURE_FAIL map ", shot.map)
			continue
		var cliff: Dictionary = _find_cliff(map)
		if cliff.is_empty():
			print("CAPTURE_FAIL keine Klippenstufe ", shot.name)
			continue
		var focus: Vector2 = cliff["focus"]
		print("INFO ", shot.name, " hoch=", cliff["high"], " tief=", cliff["low"], " stufen=", cliff["diff"], " fokus=", focus)
		var view = VIEW.new()
		root.add_child(view)
		if view.has_method("set_mission_atmosphere_enabled"):
			view.set_mission_atmosphere_enabled(true)
		view.configure_from_map(map)
		for i in 10:
			await process_frame
		for zoom in ZOOMS:
			await _capture(view, "%s_%s.png" % [shot.name, zoom[0]], float(zoom[1]), focus)
		view.queue_free()
		for i in 3:
			await process_frame
	print("CAPTURE_DONE")
	quit(0)

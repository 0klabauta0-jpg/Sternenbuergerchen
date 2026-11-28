extends SceneTree
## Aufnahme-Probe Paket K2 (Fuss der Klippe: Sandkeil und Geroell). Startet MIT Fenster (ohne --headless), beendet sich
## selbst; harte Obergrenze ueber einen Timer. Laeuft auch auf einem Stand ohne K2 (Vorher-Bilder, dann ohne Zaehler).
##
## Pflicht: Umgebungsvariable SB_CAPTURE_OUT = Ausgabeordner. Optional SB_CLIFF_FOOT_OVERRIDE=0|1
## (0 = Saum und Geroell aus, nur Aufnahmen; ohne Variable gilt das Profil).
## Motive: Windbruch und GM01, je "nah" (_camera_size 5.5) und "standard" (34), dazu GM01 bei 120 (Geroell
## muss ausgeblendet sein), 1280 x 720 (Bild der 3D-Ansicht). Kamera und Klippensuche wie in der K1-Probe:
## Nachbarfelder mit dem groessten Hoehenunterschied, bevorzugt die Wand zur Kamera hin, in der Kartenmitte.
## Zaehlerzeile je Karte: RUBBLE map=... stones=... multimesh_nodes=... (siehe cliff_rubble_stats der Ansicht).
const VIEW = preload("res://scripts/terrain/terrain_map_3d_view.gd")
const HEX_PLANE = preload("res://scripts/terrain/hex_grid.gd")
const SIZE := Vector2i(1280, 720)
const SHOTS := [
	{"name": "windbruch", "map": "res://maps/windbruch_outpost.json", "zooms": [["nah", 5.5], ["standard", 34.0]]},
	{"name": "gm01", "map": "res://maps/Ground_Mission01_32x32.json", "zooms": [["nah", 5.5], ["standard", 34.0], ["uebersicht", 120.0]]},
]

var _out_dir: String = ""


func _init() -> void:
	create_timer(170.0).timeout.connect(func() -> void:
		print("CAPTURE_TIMEOUT")
		quit(2))
	call_deferred("_run")


## Sucht das Nachbarpaar mit dem groessten Hoehenunterschied. Gibt {focus, high, low, diff} zurueck.
## strict: nur Paare mit echtem Boden auf der tiefen Seite (tiefes Feld und zwei weitere Felder weg von der Wand sind Kacheln),
## bevorzugt Stellen mit Geroell laut CLIFF_FOOT_RUBBLE.points (nur wenn die Datei existiert); Fokus 0,3 Felder vor dem Wandfuss.
func _find_cliff(map, strict: bool = true) -> Dictionary:
	var rubble = load("res://scripts/terrain/cliff_foot_rubble.gd") if ResourceLoader.exists("res://scripts/terrain/cliff_foot_rubble.gd") else null
	var surface = load("res://scripts/terrain/regional_hex_surface.gd") if ResourceLoader.exists("res://scripts/terrain/regional_hex_surface.gd") else null
	var tiles: Array = map.get_tiles()
	var size: Vector2i = map.get_grid_size()
	if tiles.is_empty():
		return {}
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
				var score: float = float(diff) * 100.0
				var stones := 0
				if strict:
					var step_dir := Vector2i(dx, dy)
					# Die Kamera steht bei +x/+z und blickt nach -x/-z: die Wand muss zur Kamera zeigen, die tiefe Seite
					# also auf der Kameraseite der hohen liegen (sonst verdeckt die Hochflaeche den Boden dahinter).
					var plane_step: Vector2 = HEX_PLANE.axial_to_plane(Vector2(step_dir))
					if plane_step.x + plane_step.y < 0.6:
						continue
					if map.get_tile_at_grid(gp + step_dir * 2) == null or map.get_tile_at_grid(gp + step_dir * 3) == null:
						continue
					if rubble != null and surface != null:
						for edge in range(6):
							if surface.neighbor_cell(gp, edge) != gp + step_dir:
								continue
							for half in range(2):
								var top := Vector3(0.0, float(diff), 0.0)
								stones += rubble.points(top + Vector3(-0.3, 0, 0), top + Vector3(0.3, 0, 0), Vector3(-0.3, 0, 0), Vector3(0.3, 0, 0),
									Vector3(0, float(diff), -1.0), gp, edge * 2 + half, 1.0, 1.0, 0.2908, 1.0).size()
						score += float(stones) * 60.0
				if other.world_position.y > tile.world_position.y + 0.01:
					score += 50.0
				score -= absf(rel.x - 0.5) * 10.0 + absf(rel.y - 0.5) * 10.0
				if score > best_score:
					best_score = score
					var middle: Vector2 = (tile.world_position + other.world_position) * 0.5
					var away: Vector2 = (other.world_position - tile.world_position).normalized()
					best = {
						"focus": middle + away * step * 0.3 if strict else middle,
						"high": tile.world_position, "low": other.world_position, "diff": diff,
						"high_grid": gp, "low_grid": gp + Vector2i(dx, dy), "stones": stones,
					}
	return best


func _rubble_line(view: Node, map_name: String, tag: String) -> void:
	if not view.has_method("cliff_rubble_stats"):
		print("RUBBLE map=", map_name, " ", tag, " stones=n/a multimesh_nodes=n/a (Stand ohne K2)")
		return
	var stats: Dictionary = view.call("cliff_rubble_stats")
	print("RUBBLE map=", map_name, " ", tag, " stones=", stats.get("stones", 0), " multimesh_nodes=", stats.get("multimesh_nodes", 0),
		" visible_nodes=", stats.get("visible_nodes", 0), " dust_nodes=", stats.get("dust_nodes", 0), " collision_nodes=", stats.get("collision_nodes", 0))


func _capture(view: Node, map_name: String, file: String, size: float, focus: Vector2) -> void:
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
	_rubble_line(view, map_name, "zoom=" + str(size))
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
	print("INFO override=", OS.get_environment("SB_CLIFF_FOOT_OVERRIDE"))
	for shot in SHOTS:
		var map = load("res://scripts/terrain/terrain_map_data.gd").load_from_file(String(shot.map))
		if map == null:
			print("CAPTURE_FAIL map ", shot.map)
			continue
		var cliff: Dictionary = _find_cliff(map)
		if cliff.is_empty():
			cliff = _find_cliff(map, false)
		if cliff.is_empty():
			print("CAPTURE_FAIL keine Klippenstufe ", shot.name)
			continue
		var focus: Vector2 = cliff["focus"]
		print("INFO ", shot.name, " hoch=", cliff["high"], " tief=", cliff["low"], " stufen=", cliff["diff"], " fokus=", focus,
			" hoch_feld=", cliff.get("high_grid"), " tief_feld=", cliff.get("low_grid"), " steine_erwartet=", cliff.get("stones", 0))
		var view = VIEW.new()
		root.add_child(view)
		if view.has_method("set_mission_atmosphere_enabled"):
			view.set_mission_atmosphere_enabled(true)
		view.configure_from_map(map)
		for i in 10:
			await process_frame
		_rubble_line(view, String(shot.name), "nach_aufbau")
		for zoom in shot.zooms:
			await _capture(view, String(shot.name), "%s_%s.png" % [shot.name, zoom[0]], float(zoom[1]), focus)
		view.queue_free()
		for i in 3:
			await process_frame
	print("CAPTURE_DONE")
	quit(0)

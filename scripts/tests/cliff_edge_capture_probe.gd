extends SceneTree
## Aufnahme-Probe Paket K3 (gebrochene Oberkante der Klippen). Startet MIT Fenster (ohne --headless), beendet sich
## selbst; harte Obergrenze ueber einen Timer. Laeuft auch auf einem Stand ohne K3 (Vorher-Bilder, Zaehler gleich).
##
## Pflicht: Umgebungsvariable SB_CAPTURE_OUT = Ausgabeordner. Optional SB_CLIFF_EDGE_OVERRIDE=0|1
## (0 = Kantenbruch aus, 1 = an, nur Aufnahmen; ohne Variable gilt das Profil).
## Motive: Windbruch und Satellite (satellite_crash_site), je "nah" (_camera_size 5.5) und "standard" (34), dazu Satellite bei 120, 1280 x 720
## (Bild der 3D-Ansicht). Kamera und Klippensuche wie in der K2-Probe: Nachbarfelder mit dem groessten Hoehenunterschied,
## bevorzugt die Wand zur Kamera hin (mit Boden davor), in der Kartenmitte; zusaetzlich Waende ab zwei Stufen, deren
## Wandstuecke Kantenbloecke tragen (Schluessel durch 2, wie in _append_cliff_face).
## Zaehlerzeile je Karte und Zoom: EDGE map=... tris_cliff=... (Dreiecke der Klippennetze).
const VIEW = preload("res://scripts/terrain/terrain_map_3d_view.gd")
const HEX_PLANE = preload("res://scripts/terrain/hex_grid.gd")
const SIZE := Vector2i(1280, 720)
const SHOTS := [
	{"name": "windbruch", "map": "res://maps/windbruch_outpost.json", "zooms": [["nah", 5.5], ["standard", 34.0]]},
	{"name": "satellite", "map": "res://maps/satellite_crash_site.json", "zooms": [["nah", 5.5], ["standard", 34.0], ["uebersicht", 120.0]]},
]

var _out_dir: String = ""


func _init() -> void:
	create_timer(170.0).timeout.connect(func() -> void:
		print("CAPTURE_TIMEOUT")
		quit(2))
	call_deferred("_run")


## Sucht das Nachbarpaar mit dem groessten Hoehenunterschied. Gibt {focus, high, low, diff} zurueck.
## strict: nur Paare mit echtem Boden auf der tiefen Seite (tiefes Feld und zwei weitere Felder weg von der Wand sind Kacheln);
## bevorzugt Waende mit Kantenbloecken; Fokus 0,3 Felder vor dem Wandfuss.
## Wie _cliff_detail_applies der Ansicht: kleine Karten (<= 20000 Felder) ueberall, grosse nur im Rechteck place_presentation.cliff_detail_bounds.
func _detail_rect(map) -> Rect2:
	var bounds: Array = Array(map.get_place_presentation().get("cliff_detail_bounds", []))
	if bounds.size() == 4:
		return Rect2(float(bounds[0]), float(bounds[1]), float(bounds[2]) - float(bounds[0]), float(bounds[3]) - float(bounds[1]))
	return Rect2()


func _detail_applies(map, rect: Rect2, cell: Vector2i) -> bool:
	if map.get_tiles().size() <= 20000:
		return true
	return rect.has_area() and rect.has_point(Vector2(float(cell.x) + float(cell.y) * 0.5, float(cell.y) * 0.8660254))


func _find_cliff(map, strict: bool = true) -> Dictionary:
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
	var detail_rect: Rect2 = _detail_rect(map)
	var best := {}
	var best_score := -INF
	for tile in tiles:
		var gp: Vector2i = tile.grid_position
		var rel := Vector2(float(gp.x) / maxf(1.0, float(size.x)), float(gp.y) / maxf(1.0, float(size.y)))
		if detail_rect.has_area() and map.get_tiles().size() > 20000:
			# Grosse Karte: nur das Detail-Rechteck zaehlt, die Mitte ist dort das Rechteck.
			var plane := Vector2(float(gp.x) + float(gp.y) * 0.5, float(gp.y) * 0.8660254)
			rel = Vector2(0.5, 0.5) + (plane - detail_rect.get_center()) / maxf(detail_rect.size.x, 1.0) * 0.1
		elif rel.x < 0.2 or rel.x > 0.8 or rel.y < 0.2 or rel.y > 0.8:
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
				var blocks := 0
				if strict:
					var step_dir := Vector2i(dx, dy)
					# Die Kamera steht bei +x/+z und blickt nach -x/-z: die Wand muss zur Kamera zeigen, die tiefe Seite
					# also auf der Kameraseite der hohen liegen (sonst verdeckt die Hochflaeche den Boden dahinter).
					var plane_step: Vector2 = HEX_PLANE.axial_to_plane(Vector2(step_dir))
					if plane_step.x + plane_step.y < 0.6:
						continue
					if not _detail_applies(map, detail_rect, gp):
						continue
					if map.get_tile_at_grid(gp + step_dir * 2) == null or map.get_tile_at_grid(gp + step_dir * 3) == null:
						continue
					if surface != null and diff >= 2:
						for edge in range(6):
							if surface.neighbor_cell(gp, edge) != gp + step_dir:
								continue
							for half in range(2):
								var edge_seed: int = gp.x * 73856093 ^ gp.y * 19349663 ^ (edge * 2 + half) * 83492791
								if absi(edge_seed) % 2 == 0:
									blocks += 1
						score += float(blocks) * 60.0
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
						"high_grid": gp, "low_grid": gp + Vector2i(dx, dy), "blocks": blocks,
					}
	return best


## Dreiecke aller Klippennetze (RegionalCliffFaces*) der Ansicht.
func _cliff_triangles(view: Node) -> int:
	var total := 0
	for node in view.find_children("RegionalCliffFaces*", "MeshInstance3D", true, false):
		var mesh: Mesh = (node as MeshInstance3D).mesh
		if mesh == null:
			continue
		for surface in range(mesh.get_surface_count()):
			var arrays: Array = mesh.surface_get_arrays(surface)
			var indices = arrays[Mesh.ARRAY_INDEX]
			if indices != null and indices.size() > 0:
				total += indices.size() / 3
			else:
				total += arrays[Mesh.ARRAY_VERTEX].size() / 3
	return total


func _edge_line(view: Node, map_name: String, tag: String) -> void:
	print("EDGE map=", map_name, " ", tag, " tris_cliff=", _cliff_triangles(view))


var _last_hash: int = 0
var _last_size: float = -1.0


## Setzt Zoom und Fokus in JEDEM Einzelbild neu (falls etwas im Hintergrund, etwa die Streaming-Aktualisierung, die
## Kameragroesse zurueckstellt: im Lauf mit Override 0 waren "standard"-Bilder Nahbilder). Danach Gegenprobe: die Kamera
## steht im erwarteten Abstand, und das Bild unterscheidet sich vom vorigen, wenn der Zoom ein anderer ist (sonst bis zu
## zweimal 60 Bilder nachwarten, danach CAPTURE_STALE).
func _capture(view: Node, map_name: String, file: String, size: float, focus: Vector2) -> void:
	var vp: SubViewport = view.get("_subviewport")
	if vp == null:
		print("CAPTURE_FAIL no viewport ", file)
		return
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var image: Image = null
	for attempt in range(3):
		var frames: int = 24 if attempt == 0 else 60
		for i in frames:
			view.set("_camera_size", size)
			view.call("focus_world_position", focus)
			view.call("_request_viewport_redraw")
			await process_frame
		var used: float = float(view.get("_camera_size"))
		var camera: Camera3D = view.get("_camera")
		print("ZOOM file=", file, " soll=", size, " ist=", used, " kamera_hoehe=", (camera.global_position.y if camera != null else -1.0), " versuch=", attempt)
		image = vp.get_texture().get_image()
		if image == null or image.is_empty():
			print("CAPTURE_FAIL empty ", file)
			return
		var h: int = hash(image.get_data())
		if _last_size < 0.0 or is_equal_approx(_last_size, size) or h != _last_hash:
			_last_hash = h
			_last_size = size
			break
		if attempt == 2:
			print("CAPTURE_STALE ", file, " Bild gleich dem vorigen trotz anderem Zoom")
			_last_hash = h
			_last_size = size
	_edge_line(view, map_name, "zoom=" + str(size))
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
	print("INFO override=", OS.get_environment("SB_CLIFF_EDGE_OVERRIDE"))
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
		var rect: Rect2 = _detail_rect(map)
		var in_rect: bool = _detail_applies(map, rect, cliff["high_grid"])
		print("INFO ", shot.name, " detail_rect=", rect, " im_rechteck=", in_rect)
		print("INFO ", shot.name, " hoch=", cliff["high"], " tief=", cliff["low"], " stufen=", cliff["diff"], " fokus=", focus,
			" hoch_feld=", cliff.get("high_grid"), " tief_feld=", cliff.get("low_grid"), " bloecke_erwartet=", cliff.get("blocks", 0))
		var view = VIEW.new()
		root.add_child(view)
		if view.has_method("set_mission_atmosphere_enabled"):
			view.set_mission_atmosphere_enabled(true)
		view.configure_from_map(map)
		for i in 10:
			await process_frame
		_edge_line(view, String(shot.name), "nach_aufbau")
		for zoom in shot.zooms:
			await _capture(view, String(shot.name), "%s_%s.png" % [shot.name, zoom[0]], float(zoom[1]), focus)
		view.queue_free()
		for i in 3:
			await process_frame
	print("CAPTURE_DONE")
	quit(0)

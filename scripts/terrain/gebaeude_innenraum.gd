extends RefCounted
## N3 (29.11.2026): begehbare Gebaeude auf den Einsatzkarten (Bjoern: "Betreten der Aussenposten auch einbauen").
## Daten: data/visual/gebaeude_innenraum.json (je Modell Grundriss, Tuer, Dach-Knoten). Die Gebaeude stehen in
## place_presentation (Requisiten "path" mit scale/rotation_degrees, Gebaeude "model" mit model_scale/model_rotation_y_deg).
## Felder je Gebaeude mit Innenleben (interior=true), gerechnet im Modellrahmen (gedrehtes Rechteck, nicht nur Huellquader):
##   Innenfelder  = Feldmitte innerhalb des Grundrisses, um wall_inset nach innen verkleinert -> begehbar, Sicht frei
##   Wandfelder   = sonst innerhalb des Grundrisses, um wall_outset nach aussen vergroessert -> gesperrt (Weg und Sicht)
##   Tuerfelder   = Wandfelder auf der Linie durch die Tuer -> begehbar, Sicht frei (Sicht von aussen nur durch die Tuer)
##   Zugang       = bis zu drei Felder vor der Tuer, die die Karte sperrt -> begehbar (bis ein freies Feld kommt)
## Optional (ED5, 05.12.2026, Polisa-Laeden): door_width_local_m = breite Oeffnung (Tuerfelder ueber die Breite statt einer
##   Linie), blockers_local_m = Einbauten (Theke, Regale) als Rechtecke im Modellrahmen -> gesperrt wie Wand (Weg und Sicht);
##   Innenfelder ohne Weg zur Tuer werden ebenfalls gesperrt. Ohne diese Felder bleibt alles wie zuvor.
## Wie E4b: nur zur Laufzeit im TerrainRegistry (Wegsuche, native Navigation und Sicht lesen von dort); die Karte bleibt.
## Gebaeude ohne Innenleben (interior=false) bleiben unveraendert (Haken fuer spaeter).
const CONFIG_PATH: String = "res://data/visual/gebaeude_innenraum.json"
const HEX_GRID_SCRIPT: GDScript = preload("res://scripts/terrain/hex_grid.gd")
const TILE_SCRIPT: GDScript = preload("res://scripts/terrain/terrain_tile_data.gd")

static var _config_cache: Dictionary = {}


static func load_config() -> Dictionary:
	if not _config_cache.is_empty():
		return _config_cache
	if FileAccess.file_exists(CONFIG_PATH):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(CONFIG_PATH))
		if parsed is Dictionary:
			_config_cache = parsed
	return _config_cache


static func entry_for_model(model_path: String) -> Dictionary:
	for entry_variant in Array(load_config().get("entries", [])):
		var entry: Dictionary = entry_variant
		if entry.get("model", "") == model_path or model_path in entry.get("variants", []):
			return entry
	return {}


## Gebaeude dieser Darstellung mit Eintrag in der Datendatei: [{"id", "entry", "center": Vector2, "scale", "rotation_deg"}].
static func buildings(presentation: Dictionary) -> Array:
	var result: Array = []
	var index: int = 0
	for spec_variant in Array(presentation.get("structures", [])):
		var spec: Dictionary = spec_variant
		var entry: Dictionary = entry_for_model(String(spec.get("model", "")))
		if not entry.is_empty():
			var center: Array = spec.get("center", [0, 0])
			result.append({"id": "%s_%d" % [String(entry.get("id", "")), index], "entry": entry, "center": Vector2(float(center[0]), float(center[1])),
				"scale": float(spec.get("model_scale", 1.0)), "rotation_deg": float(spec.get("model_rotation_y_deg", 0.0))})
		index += 1
	for spec_variant in Array(presentation.get("props", [])):
		var spec: Dictionary = spec_variant
		var entry: Dictionary = entry_for_model(String(spec.get("path", "")))
		if not entry.is_empty():
			var center: Array = spec.get("center", [0, 0])
			result.append({"id": "%s_%d" % [String(entry.get("id", "")), index], "entry": entry, "center": Vector2(float(center[0]), float(center[1])),
				"scale": float(spec.get("scale", 1.0)), "rotation_deg": float(spec.get("rotation_degrees", 0.0))})
		index += 1
	return result


## Modellrahmen -> Ebene (wie Node3D mit rotation_degrees.y und gleichmaessiger Skala).
static func to_plane(building: Dictionary, local: Vector2) -> Vector2:
	var a: float = deg_to_rad(float(building.rotation_deg))
	var p: Vector2 = local * float(building.scale)
	return Vector2(building.center) + Vector2(p.x * cos(a) + p.y * sin(a), -p.x * sin(a) + p.y * cos(a))


static func to_local(building: Dictionary, plane: Vector2) -> Vector2:
	var a: float = deg_to_rad(float(building.rotation_deg))
	var d: Vector2 = plane - Vector2(building.center)
	var r := Vector2(d.x * cos(a) - d.y * sin(a), d.x * sin(a) + d.y * cos(a))
	return r / maxf(float(building.scale), 0.000001)


static func local_rect(building: Dictionary) -> Rect2:
	var f: Array = Dictionary(building.entry).get("footprint_local_m", [0, 0, 0, 0])
	return Rect2(Vector2(float(f[0]), float(f[2])), Vector2(float(f[1]) - float(f[0]), float(f[3]) - float(f[2])))


## Achsenparalleles Rechteck der Grundflaeche in der Ebene (fuer das Dach-Umschalten und als Suchbereich).
static func plane_rect(building: Dictionary, grow: float = 0.0) -> Rect2:
	var r: Rect2 = local_rect(building)
	var low := Vector2(INF, INF)
	var high := Vector2(-INF, -INF)
	for corner in [r.position, r.end, Vector2(r.position.x, r.end.y), Vector2(r.end.x, r.position.y)]:
		var p: Vector2 = to_plane(building, corner)
		low = Vector2(minf(low.x, p.x), minf(low.y, p.y))
		high = Vector2(maxf(high.x, p.x), maxf(high.y, p.y))
	return Rect2(low, high - low).grow(grow)


## Liegt ein Ebenenpunkt in der (gedrehten) Grundflaeche?
static func contains(building: Dictionary, plane: Vector2) -> bool:
	return local_rect(building).has_point(to_local(building, plane))


static func _cell_of(plane: Vector2, cell: float) -> Vector2i:
	return HEX_GRID_SCRIPT.round_axial(HEX_GRID_SCRIPT.plane_to_axial(plane / cell))


static func _plane_of(grid: Vector2i, cell: float) -> Vector2:
	return HEX_GRID_SCRIPT.axial_to_plane(Vector2(grid)) * cell


## Felder eines Gebaeudes: {"inner": [], "wall": [], "door": [], "door_plane": Vector2, "door_normal": Vector2}.
static func cells(building: Dictionary, cell: float = 1.0) -> Dictionary:
	var config: Dictionary = load_config()
	var scale_factor: float = maxf(float(building.scale), 0.000001)
	var inset: float = float(config.get("wall_inset", 0.3)) / scale_factor
	var outset: float = float(config.get("wall_outset", 0.6)) / scale_factor
	var rect: Rect2 = local_rect(building)
	var inner_rect: Rect2 = rect.grow(-inset)
	var wall_rect: Rect2 = rect.grow(outset)
	var area: Rect2 = plane_rect(building, float(config.get("wall_outset", 0.6)) + cell)
	var inner: Array[Vector2i] = []
	var wall: Array[Vector2i] = []
	var row_low: int = floori(2.0 * (area.position.y / cell) / HEX_GRID_SCRIPT.SQRT_THREE) - 1
	var row_high: int = ceili(2.0 * (area.end.y / cell) / HEX_GRID_SCRIPT.SQRT_THREE) + 1
	for row in range(row_low, row_high + 1):
		for column in range(floori(area.position.x / cell - 0.5 * float(row)) - 1, ceili(area.end.x / cell - 0.5 * float(row)) + 2):
			var grid := Vector2i(column, row)
			var local: Vector2 = to_local(building, _plane_of(grid, cell))
			if inner_rect.has_point(local):
				inner.append(grid)
			elif wall_rect.has_point(local):
				wall.append(grid)
	if inner.is_empty() and not wall.is_empty():
		# zu klein fuer Innenfelder: das Wandfeld naechst der Mitte wird das eine Innenfeld
		var best: Vector2i = wall[0]
		for grid in wall:
			if _plane_of(grid, cell).distance_to(Vector2(building.center)) < _plane_of(best, cell).distance_to(Vector2(building.center)):
				best = grid
		wall.erase(best)
		inner.append(best)
	var entry: Dictionary = building.entry
	var door_local: Array = entry.get("door_local_m", [0.0, 0.0])
	var normal_local: Array = entry.get("door_normal_local", [0.0, 1.0])
	var door_plane: Vector2 = to_plane(building, Vector2(float(door_local[0]), float(door_local[1])))
	var normal: Vector2 = (to_plane(building, Vector2(float(door_local[0]), float(door_local[1])) + Vector2(float(normal_local[0]), float(normal_local[1])) / scale_factor) - door_plane).normalized()
	var door: Array[Vector2i] = []
	var t: float = -1.2
	while t <= 0.9:
		var grid: Vector2i = _cell_of(door_plane + normal * t, cell)
		if wall.has(grid) and not door.has(grid):
			door.append(grid)
		t += 0.1
	# ED5 (05.12.2026): breite Oeffnung. Wandfelder auf der Tuerseite innerhalb der halben Breite (minus wall_inset,
	# damit das Feld die Wandstuecke daneben nicht schneidet) werden Tuerfelder.
	var door_width: float = float(entry.get("door_width_local_m", 0.0))
	if door_width > 0.0:
		var door_point := Vector2(float(door_local[0]), float(door_local[1]))
		var n_local := Vector2(float(normal_local[0]), float(normal_local[1])).normalized()
		var t_local := Vector2(-n_local.y, n_local.x)
		for grid in wall:
			var rel: Vector2 = to_local(building, _plane_of(grid, cell)) - door_point
			if absf(rel.dot(t_local)) <= door_width * 0.5 - inset and rel.dot(n_local) >= -inset - 0.001 and not door.has(grid):
				door.append(grid)
	for grid in door:
		wall.erase(grid)
	_block_fittings(building, cell, inner, wall, door)
	return {"inner": inner, "wall": wall, "door": door, "door_plane": door_plane, "door_normal": normal}


## ED5 (05.12.2026): Einbauten (blockers_local_m, Rechtecke [x_min, x_max, z_min, z_max] im Modellrahmen) sperren jedes
## Innenfeld, dessen Sechseck sie ueberlappt (Regel der Spielkarte Polisa, build_candidate.py); danach werden Innenfelder,
## die von der Tuer aus nicht mehr erreichbar sind, ebenfalls Wand (wie shop_pockets dort). Aendert inner und wall in place.
static func _block_fittings(building: Dictionary, cell: float, inner: Array[Vector2i], wall: Array[Vector2i], door: Array[Vector2i]) -> void:
	var blockers: Array = Dictionary(building.entry).get("blockers_local_m", [])
	if blockers.is_empty():
		return
	var open: Dictionary = {}
	var blocked: Array[Vector2i] = []
	for grid in inner:
		var hex_local := PackedVector2Array()
		for corner in HEX_GRID_SCRIPT.corners(_plane_of(grid, cell), HEX_GRID_SCRIPT.DEFAULT_RADIUS * cell):
			hex_local.append(to_local(building, corner))
		var hit: bool = false
		for blocker_variant in blockers:
			var b: Array = blocker_variant
			var rect := PackedVector2Array([Vector2(float(b[0]), float(b[2])), Vector2(float(b[1]), float(b[2])), Vector2(float(b[1]), float(b[3])), Vector2(float(b[0]), float(b[3]))])
			for piece in Geometry2D.intersect_polygons(hex_local, rect):
				var area: float = 0.0
				for i in range(piece.size()):
					area += piece[i].cross(piece[(i + 1) % piece.size()])
				if absf(area) * 0.5 > 0.000001:
					hit = true
					break
			if hit:
				break
		if hit:
			blocked.append(grid)
		else:
			open[grid] = true
	if open.is_empty():
		return  # zu klein: Einbauten nehmen alles, Raum bleibt wie ohne Einbauten
	# Erreichbarkeit von den Tuerfeldern aus (gleiche sechs Nachbarn wie die Wegsuche)
	var reached: Dictionary = {}
	var queue: Array[Vector2i] = []
	for grid in door:
		for direction in HEX_GRID_SCRIPT.DIRECTIONS:
			var next: Vector2i = grid + direction
			if open.has(next) and not reached.has(next):
				reached[next] = true
				queue.append(next)
	var head: int = 0
	while head < queue.size():
		var grid: Vector2i = queue[head]
		head += 1
		for direction in HEX_GRID_SCRIPT.DIRECTIONS:
			var next: Vector2i = grid + direction
			if open.has(next) and not reached.has(next):
				reached[next] = true
				queue.append(next)
	if not door.is_empty() and not reached.is_empty():
		for grid in open.keys():
			if not reached.has(grid):
				blocked.append(grid)
	for grid in blocked:
		inner.erase(grid)
		wall.append(grid)


## Fuehrt vom Feld vor der Tuer ein Weg ins Freie (mindestens 24 Felder erreichbar, ohne das Gebaeude)?
static func _open_ground(registry, start: Vector2i, excluded: Array) -> bool:
	var seen: Dictionary = {start: true}
	var queue: Array[Vector2i] = [start]
	var head: int = 0
	while head < queue.size() and seen.size() < 24:
		var grid: Vector2i = queue[head]
		head += 1
		for next in registry.call("get_legal_hex_neighbors", grid):
			if not seen.has(next) and not excluded.has(next):
				seen[next] = true
				queue.append(next)
	return seen.size() >= 24


static func _setze(registry, grid: Vector2i, walkable: bool) -> bool:
	var tile = registry.call("get_tile_at_grid", grid)
	if tile == null:
		return false
	var height: int = 3 if not walkable else 0
	if bool(tile.walkable) == walkable and bool(tile.blocks_los) == (not walkable) and int(tile.object_height) == height:
		return false
	var data: Dictionary = tile.to_dict()
	data["walkable"] = walkable
	data["blocks_los"] = not walkable
	data["object_height"] = height
	if walkable:
		data["cover_value"] = 0
	registry.call("register_tile", TILE_SCRIPT.new(data))
	return true


## Setzt Innenraum, Wand, Tuer und Zugang ins Registry. Rueckgabe je Gebaeude {"inner","wall","door","access","changed"}
## oder {"closed": Grund} (dann bleibt das Gebaeude wie auf der Karte gesperrt). Wiederholbar.
static func apply_to_registry(map_data, registry, cell: float = 1.0) -> Dictionary:
	var report: Dictionary = {}
	if map_data == null or registry == null or not map_data.has_method("get_place_presentation"):
		return report
	for building_variant in buildings(map_data.call("get_place_presentation")):
		var building: Dictionary = building_variant
		if not bool(Dictionary(building.entry).get("interior", false)):
			continue
		var c: Dictionary = cells(building, cell)
		var changed: int = 0
		if Array(c.door).is_empty():
			# Tuerlinie trifft keine Wandfeld-Mitte (gedrehtes Gebaeude): erstes Feld nach dem Innenraum wird Tuer
			var t: float = -0.3
			while t <= 1.5:
				var grid: Vector2i = _cell_of(Vector2(c.door_plane) + Vector2(c.door_normal) * t, cell)
				t += 0.1
				if not c.inner.has(grid):
					c.door.append(grid)
					c.wall.erase(grid)
					break
		# Zugang zuerst bestimmen (Wandrand vor der Tuer und von der Karte gesperrte Felder bis zum ersten freien Feld)
		var access: Array[Vector2i] = []
		var opened = null
		var step: float = 0.5
		while step <= 3.5:
			var grid: Vector2i = _cell_of(Vector2(c.door_plane) + Vector2(c.door_normal) * step, cell)
			step += 0.5
			if c.door.has(grid) or c.inner.has(grid) or access.has(grid):
				continue
			if c.wall.has(grid):
				access.append(grid)
				continue
			var tile = registry.call("get_tile_at_grid", grid)
			if tile == null:
				break
			if bool(tile.walkable):
				opened = tile
				break
			access.append(grid)
		# Nur oeffnen, wenn vor der Tuer freier Boden kommt und alles auf derselben Stufe ohne Rampe liegt; sonst bleibt das Gebaeude zu
		var reason: String = "" if opened != null else "kein freier Boden vor der Tuer"
		# Wandfelder zaehlen dabei schon als zu (sonst entscheidet ein zweites Anwenden anders als das erste)
		if reason.is_empty() and not _open_ground(registry, opened.grid_position, c.inner + c.door + access + c.wall):
			reason = "vor der Tuer nur eine abgeschlossene Nische (Requisiten/Klippe)"
		if reason.is_empty():
			for grid in c.inner + c.door + access:
				var tile = registry.call("get_tile_at_grid", grid)
				if tile == null or int(tile.height_level) != int(opened.height_level) or int(tile.ramp_direction) >= 0:
					reason = "Innenraum/Tuer nicht auf einer Stufe mit dem Boden vor der Tuer"
					break
		if not reason.is_empty():
			report[String(building.id)] = {"closed": reason, "inner": [], "wall": [], "door": [], "access": [], "changed": 0}
			continue
		var walls: Array[Vector2i] = []
		for grid in c.wall:
			if not access.has(grid):
				walls.append(grid)
		c["wall"] = walls
		for grid in walls:
			if _setze(registry, grid, false):
				changed += 1
		for grid in c.inner + c.door + access:
			if _setze(registry, grid, true):
				changed += 1
		report[String(building.id)] = {"inner": c.inner, "wall": c.wall, "door": c.door, "access": access, "changed": changed}
	return report

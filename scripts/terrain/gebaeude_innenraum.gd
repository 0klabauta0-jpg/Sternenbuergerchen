extends RefCounted
## N3 (29.11.2026): begehbare Gebaeude auf den Einsatzkarten (Bjoern: "Betreten der Aussenposten auch einbauen").
## Daten: data/visual/gebaeude_innenraum.json (je Modell Grundriss, Tuer, Dach-Knoten). Die Gebaeude stehen in
## place_presentation (Requisiten "path" mit scale/rotation_degrees, Gebaeude "model" mit model_scale/model_rotation_y_deg).
## Felder je Gebaeude mit Innenleben (interior=true), gerechnet im Modellrahmen (gedrehtes Rechteck, nicht nur Huellquader):
##   Innenfelder  = Feldmitte innerhalb des Grundrisses, um wall_inset nach innen verkleinert -> begehbar, Sicht frei
##   Wandfelder   = sonst innerhalb des Grundrisses, um wall_outset nach aussen vergroessert -> gesperrt (Weg und Sicht)
##   Tuerfelder   = Wandfelder auf der Linie durch die Tuer -> begehbar, Sicht frei (Sicht von aussen nur durch die Tuer)
##   Zugang       = bis zu drei Felder vor der Tuer, die die Karte sperrt -> begehbar (bis ein freies Feld kommt)
## Wandmodus (ED5, 05.12.2026, begehbare Polisa-Laeden; Eintrag mit wall_thickness_local_m): die Karte sperrt den Laden
## nicht, also oeffnet der Innenraum auch nichts. Gesperrt (Weg und Sicht) wird jedes Feld, dessen Sechseck einen Koerper
## ueberlappt: die vier Waende (Band wall_thickness_local_m um den Grundriss, auf der Tuerseite mit einer Luecke von
## door_width_local_m) und die Einbauten blockers_local_m (Rechtecke im Modellrahmen, wie die Spielkarte Polisa); dazu
## Innenfelder ohne Weg zur Tuer. Innen-, Tuer- und Vorfelder behalten ihre Kartenwerte (Kisten bleiben Kisten).
## Ueberlappung statt Feldmitte: zwei Nachbarfelder koennen das Band nicht beide verfehlen, die Wand ist bei jeder Drehung
## und jedem Massstab dicht (die Mitten-Regel unten haengt bei Drehungen = 0/30 mod 60 an Rundung, siehe Task ED5).
## Wie E4b: nur zur Laufzeit im TerrainRegistry (Wegsuche, native Navigation und Sicht lesen von dort); die Karte bleibt.
## Gebaeude ohne Innenleben (interior=false) bleiben unveraendert (Haken fuer spaeter).
## Bunker P1 (06.12.2026): Eintrag mit "door_locked": true -> Innenraum wird geoeffnet, die Tuerfelder bleiben gesperrt.
const CONFIG_PATH: String = "res://data/visual/gebaeude_innenraum.json"
const HEX_GRID_SCRIPT: GDScript = preload("res://scripts/terrain/hex_grid.gd")
const TILE_SCRIPT: GDScript = preload("res://scripts/terrain/terrain_tile_data.gd")
const PLACE_SCALE: GDScript = preload("res://scripts/terrain/place_model_scale.gd")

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
				"scale": float(PLACE_SCALE.world_scale(spec, "model_scale", "model")), "rotation_deg": float(spec.get("model_rotation_y_deg", 0.0))})
		index += 1
	for spec_variant in Array(presentation.get("props", [])):
		var spec: Dictionary = spec_variant
		var entry: Dictionary = entry_for_model(String(spec.get("path", "")))
		if not entry.is_empty():
			var center: Array = spec.get("center", [0, 0])
			result.append({"id": "%s_%d" % [String(entry.get("id", "")), index], "entry": entry, "center": Vector2(float(center[0]), float(center[1])),
				"scale": float(PLACE_SCALE.world_scale(spec)), "rotation_deg": float(spec.get("rotation_degrees", 0.0))})
		index += 1
	return result


## ED5 Einbauten (05.12.2026): reine Abfrage fuer den Karteneditor, damit Editor und Einsatz dieselbe Regel nutzen.
## Felder eines Requisits (place_presentation.props: path, center, scale, rotation_degrees) im Wandmodus, genau wie
## apply_to_registry sie bestimmt (cells() desselben Gebaeudes wie in buildings()); {} ohne Wandmodus-Eintrag.
static func wall_mode_cells_for_prop(spec: Dictionary, cell: float = 1.0) -> Dictionary:
	var entry: Dictionary = entry_for_model(String(spec.get("path", "")))
	if entry.is_empty() or not bool(entry.get("interior", false)) or not entry.has("wall_thickness_local_m"):
		return {}
	var center: Array = spec.get("center", [0, 0])
	return cells({"id": String(entry.get("id", "")), "entry": entry, "center": Vector2(float(center[0]), float(center[1])),
		"scale": float(PLACE_SCALE.world_scale(spec)), "rotation_deg": float(spec.get("rotation_degrees", 0.0))}, cell)


## ED5 Nacharbeit (05.12.2026): reine Abfrage fuer den Karteneditor (die Laufzeit nutzt sie nicht). Innenfelder aus cells(),
## die man von aussen erreicht, wenn is_free(grid) -> bool sagt, welche Felder begehbar sind (Karte plus Sperren). "Aussen"
## heisst: der Weg fuehrt zu mindestens open_min freien Feldern ausserhalb von Innenraum, Tuer und Wand. Diese Schwelle ist
## eine eigene Annahme des Editors, keine Regel des Einsatzes (der Wandmodus prueft keinen Zugang und nutzt _open_ground
## nicht): ein kleiner, ringsum geschlossener Hof vor der Tuer gilt hier als "zu", obwohl man ihn im Einsatz betreten kann.
## Hoehenstufen kennt die Abfrage nicht.
## not_outside: weitere Felder, die nicht als "aussen" zaehlen (Innenraum und Tuer anderer Laeden; zwei Laeden mit
## gegenueberliegenden Tueren bilden sonst einen geschlossenen Raum, der als offen gaelte).
static func reachable_inner(c: Dictionary, is_free: Callable, open_min: int = 24, not_outside: Dictionary = {}) -> Array[Vector2i]:
	var inner: Dictionary = {}
	for grid in Array(c.get("inner", [])):
		inner[grid] = true
	var shop: Dictionary = not_outside.duplicate()
	shop.merge(inner)
	for grid in Array(c.get("door", [])):
		shop[grid] = true
	var wall: Dictionary = {}
	for grid in Array(c.get("wall", [])):
		wall[grid] = true
	var result: Array[Vector2i] = []
	var done: Dictionary = {}
	for start_variant in inner.keys():
		var start: Vector2i = start_variant
		if done.has(start) or not bool(is_free.call(start)):
			continue
		# Eine Zusammenhangskomponente ab diesem Innenfeld; ausserhalb wird nur bis open_min Felder gesucht.
		var seen: Dictionary = {start: true}
		var queue: Array[Vector2i] = [start]
		var found: Array[Vector2i] = []
		var outside: int = 0
		var head: int = 0
		while head < queue.size():
			var grid: Vector2i = queue[head]
			head += 1
			if inner.has(grid):
				found.append(grid)
				done[grid] = true
			for direction in HEX_GRID_SCRIPT.DIRECTIONS:
				var next: Vector2i = grid + direction
				if seen.has(next) or wall.has(next) or not bool(is_free.call(next)):
					continue
				if not shop.has(next):
					if outside >= open_min:
						continue
					outside += 1
				seen[next] = true
				queue.append(next)
		if outside >= open_min:
			result.append_array(found)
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
	if Dictionary(building.entry).has("wall_thickness_local_m"):
		return _cells_walls(building, cell)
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
	for grid in door:
		wall.erase(grid)
	return {"inner": inner, "wall": wall, "door": door, "door_plane": door_plane, "door_normal": normal}


static func _rect_polygon(x0: float, x1: float, z0: float, z1: float) -> PackedVector2Array:
	return PackedVector2Array([Vector2(x0, z0), Vector2(x1, z0), Vector2(x1, z1), Vector2(x0, z1)])


static func _overlaps(a: PackedVector2Array, b: PackedVector2Array) -> bool:
	for piece in Geometry2D.intersect_polygons(a, b):
		var area: float = 0.0
		for i in range(piece.size()):
			area += piece[i].cross(piece[(i + 1) % piece.size()])
		if absf(area) * 0.5 > 0.000001:
			return true
	return false


## Koerper des Wandmodus im Modellrahmen: vier Wandbaender (Tuerseite ohne Luecke) und Einbauten.
static func _bodies(building: Dictionary) -> Array:
	var entry: Dictionary = building.entry
	var rect: Rect2 = local_rect(building)
	var h: float = float(entry.get("wall_thickness_local_m", 0.5)) * 0.5
	var outer: Rect2 = rect.grow(h)
	var x0: float = outer.position.x
	var x1: float = outer.end.x
	var z0: float = outer.position.y
	var z1: float = outer.end.y
	var strips: Array = [
		_rect_polygon(x0, x1, rect.position.y - h, rect.position.y + h),
		_rect_polygon(x0, x1, rect.end.y - h, rect.end.y + h),
		_rect_polygon(rect.position.x - h, rect.position.x + h, z0, z1),
		_rect_polygon(rect.end.x - h, rect.end.x + h, z0, z1),
	]
	var door_local: Array = entry.get("door_local_m", [0.0, 0.0])
	var normal_local: Array = entry.get("door_normal_local", [0.0, 1.0])
	var d := Vector2(float(door_local[0]), float(door_local[1]))
	var n := Vector2(float(normal_local[0]), float(normal_local[1])).normalized()
	var t := Vector2(-n.y, n.x)
	var half_door: float = float(entry.get("door_width_local_m", 0.0)) * 0.5
	var bodies: Array = []
	for strip in strips:
		if half_door > 0.0 and Geometry2D.is_point_in_polygon(d, strip):
			var gap := PackedVector2Array([d - t * half_door - n * (h + 1.0), d + t * half_door - n * (h + 1.0), d + t * half_door + n * (h + 1.0), d - t * half_door + n * (h + 1.0)])
			bodies.append_array(Geometry2D.clip_polygons(strip, gap))
		else:
			bodies.append(strip)
	for blocker_variant in Array(entry.get("blockers_local_m", [])):
		var b: Array = blocker_variant
		bodies.append(_rect_polygon(float(b[0]), float(b[1]), float(b[2]), float(b[3])))
	return bodies


## Wandmodus: {"inner", "wall", "door", "door_plane", "door_normal"}. wall = Felder, die einen Koerper ueberlappen, und
## Innenfelder ohne Weg zur Tuer; door = freie Felder in der Tuerluecke; inner = freie Felder mit Mitte im Grundriss.
static func _cells_walls(building: Dictionary, cell: float) -> Dictionary:
	var entry: Dictionary = building.entry
	var scale_factor: float = maxf(float(building.scale), 0.000001)
	var h: float = float(entry.get("wall_thickness_local_m", 0.5)) * 0.5
	var rect: Rect2 = local_rect(building)
	var bodies: Array = _bodies(building)
	var door_local: Array = entry.get("door_local_m", [0.0, 0.0])
	var normal_local: Array = entry.get("door_normal_local", [0.0, 1.0])
	var d := Vector2(float(door_local[0]), float(door_local[1]))
	var n := Vector2(float(normal_local[0]), float(normal_local[1])).normalized()
	var t := Vector2(-n.y, n.x)
	var half_door: float = float(entry.get("door_width_local_m", 0.0)) * 0.5
	var reach: float = h + cell / scale_factor  # Tuerzone: Wandband plus ein Feld nach beiden Seiten
	var area: Rect2 = plane_rect(building, h * scale_factor + 2.0 * cell)
	var inner: Array[Vector2i] = []
	var wall: Array[Vector2i] = []
	var door: Array[Vector2i] = []
	var row_low: int = floori(2.0 * (area.position.y / cell) / HEX_GRID_SCRIPT.SQRT_THREE) - 1
	var row_high: int = ceili(2.0 * (area.end.y / cell) / HEX_GRID_SCRIPT.SQRT_THREE) + 1
	for row in range(row_low, row_high + 1):
		for column in range(floori(area.position.x / cell - 0.5 * float(row)) - 1, ceili(area.end.x / cell - 0.5 * float(row)) + 2):
			var grid := Vector2i(column, row)
			var center_local: Vector2 = to_local(building, _plane_of(grid, cell))
			var hex_local := PackedVector2Array()
			for corner in HEX_GRID_SCRIPT.corners(_plane_of(grid, cell), HEX_GRID_SCRIPT.DEFAULT_RADIUS * cell):
				hex_local.append(to_local(building, corner))
			var hit: bool = false
			for body in bodies:
				if _overlaps(hex_local, body):
					hit = true
					break
			if hit:
				wall.append(grid)
				continue
			var rel: Vector2 = center_local - d
			if half_door > 0.0 and absf(rel.dot(t)) <= half_door and absf(rel.dot(n)) <= reach:
				door.append(grid)
			elif rect.has_point(center_local):
				inner.append(grid)
	# Innen- und Tuerfelder ohne Weg von draussen (Nische hinter Regal oder Theke; Tuer, die bei kleinem Massstab keine
	# Feldkette traegt) werden gesperrt. Start sind die Tuerfelder mit Mitte vor der Wandmitte.
	if half_door > 0.0:
		var open: Dictionary = {}
		for grid in inner:
			open[grid] = true
		for grid in door:
			open[grid] = true
		var reached: Dictionary = {}
		var queue: Array[Vector2i] = []
		for grid in door:
			if (to_local(building, _plane_of(grid, cell)) - d).dot(n) > 0.0:
				reached[grid] = true
				queue.append(grid)
		var head: int = 0
		while head < queue.size():
			var grid: Vector2i = queue[head]
			head += 1
			for direction in HEX_GRID_SCRIPT.DIRECTIONS:
				var next: Vector2i = grid + direction
				if open.has(next) and not reached.has(next):
					reached[next] = true
					queue.append(next)
		var kept_inner: Array[Vector2i] = []
		for grid in inner:
			if reached.has(grid):
				kept_inner.append(grid)
			else:
				wall.append(grid)
		inner = kept_inner
		var kept_door: Array[Vector2i] = []
		for grid in door:
			if reached.has(grid):
				kept_door.append(grid)
			else:
				wall.append(grid)
		door = kept_door
	var door_plane: Vector2 = to_plane(building, d)
	var normal: Vector2 = (to_plane(building, d + n / scale_factor) - door_plane).normalized()
	return {"inner": inner, "wall": wall, "door": door, "door_plane": door_plane, "door_normal": normal}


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


## level >= 0 setzt zusaetzlich die Standhoehe (nur die verschlossene Bunkertuer).
static func _setze(registry, grid: Vector2i, walkable: bool, level: int = -1) -> bool:
	var tile = registry.call("get_tile_at_grid", grid)
	if tile == null:
		return false
	var height: int = 3 if not walkable else 0
	if bool(tile.walkable) == walkable and bool(tile.blocks_los) == (not walkable) and int(tile.object_height) == height and (level < 0 or int(tile.height_level) == level):
		return false
	var data: Dictionary = tile.to_dict()
	if level >= 0:
		data["height_level"] = level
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
		if Dictionary(building.entry).has("wall_thickness_local_m"):
			# Wandmodus: nur sperren, nichts oeffnen, kein "zu" (die Karte sperrt den Bau nicht, also gibt es nichts zu oeffnen)
			for grid in c.wall:
				if _setze(registry, grid, false):
					changed += 1
			report[String(building.id)] = {"inner": c.inner, "wall": c.wall, "door": c.door, "access": [], "changed": changed}
			continue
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
		var locked: bool = bool(Dictionary(building.entry).get("door_locked", false))
		if reason.is_empty():
			# Verschlossene Tuer zaehlt nicht mit: sie steht im Registry auf Wandhoehe (siehe unten), sonst entschiede ein zweites Anwenden anders
			for grid in c.inner + ([] if locked else c.door) + access:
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
		# Bunker P1 (06.12.2026): door_locked haelt die Tuerfelder fuer Weg und Sicht zu (Innenraum offen, aber nicht erreichbar);
		# geoeffnet wird spaeter ueber den Bunkerauftrag (docs/dev/bunker_entwurf.md, Abschnitt 3.1). Die verschlossene Tuer steht
		# im Registry auf der Hoehe der hoechsten Wand: das Sichtmodell kennt keinen Sturz, sonst saehe eine Figur auf dem Plateau
		# flach ueber den Vorplatz durch die Tuer in den Raum.
		for grid in walls:
			if _setze(registry, grid, false):
				changed += 1
		if locked:
			var lift: int = 0
			for grid in walls:
				var wall_tile = registry.call("get_tile_at_grid", grid)
				if wall_tile != null:
					lift = maxi(lift, int(wall_tile.height_level))
			for grid in c.door:
				if _setze(registry, grid, false, lift):
					changed += 1
		for grid in c.inner + ([] if locked else c.door) + access:
			if _setze(registry, grid, true):
				changed += 1
		report[String(building.id)] = {"inner": c.inner, "wall": c.wall, "door": c.door, "access": access, "changed": changed, "locked": locked}
	return report

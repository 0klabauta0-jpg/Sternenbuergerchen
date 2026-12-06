extends RefCounted
## Weltraum P2: Kursplanung feindlicher Flieger in einer Raumbegegnung. Zustandslos: liest Zellenkarten, liefert Plan.
## Brocken (P1-Zellenkarte) plus ein Feld Sicherheitsrand sind gesperrt; das Streufeld kostet nur dann extra, wenn der
## Verband nicht verfolgt (Entwurf 2.1: "Im Streufeld weicht sie nur aus, wenn sie nicht gerade verfolgt").
const GRID = preload("res://scripts/core/strategic_hex_grid.gd")
const AREA = preload("res://scripts/core/space_area_grid.gd")
const DIRECTIONS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(1, -1), Vector2i(0, -1), Vector2i(-1, 0), Vector2i(-1, 1), Vector2i(0, 1)]
const SCATTER_PENALTY := 6
const NODE_LIMIT := 700
const WAYPOINT_CELLS := 6
const STANDOFF_HEX := 6.0
const FORMATION_SPACING_HEX := 2.0

## ctx: blocked (axial->size), body (offset->true), scatter (axial->true), area ({coordinate_frame, space_area_id}), avoid_scatter (bool)
static func passable(cell: Vector2i, ctx: Dictionary) -> bool:
	if not AREA.contains(cell, ctx.area): return false
	if Dictionary(ctx.body).has(GRID.to_offset(cell)): return false
	var blocked: Dictionary = ctx.blocked
	if blocked.is_empty(): return true
	if blocked.has(cell): return false
	for direction in DIRECTIONS:
		if blocked.has(cell + direction): return false
	return true

static func step_cost(cell: Vector2i, ctx: Dictionary) -> int:
	return 1 + (SCATTER_PENALTY if bool(ctx.get("avoid_scatter", false)) and Dictionary(ctx.scatter).has(cell) else 0)

## Begrenzte A*-Suche mit Eimer-Warteschlange (ganzzahlige Kosten). Liefert den Weg ab start (ohne start).
## Wird das Ziel nicht erreicht, endet der Weg an der Zelle mit der kleinsten Restentfernung.
static func plan_path(start: Vector2i, goal: Vector2i, ctx: Dictionary, limit: int = NODE_LIMIT) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	if start == goal: return result
	var came := {start:start}
	var cost := {start:0}
	var buckets := {}
	var start_f := GRID.HEX.distance(start, goal)
	buckets[start_f] = [start]
	var current_f := start_f
	var max_f := start_f
	var best := start
	var best_h := start_f
	var expanded := 0
	var reached := false
	while expanded < limit and current_f <= max_f:
		var bucket: Array = buckets.get(current_f, [])
		if bucket.is_empty():
			buckets.erase(current_f)
			current_f += 1
			continue
		var cell: Vector2i = bucket.pop_back()
		var g: int = cost[cell]
		if g + GRID.HEX.distance(cell, goal) != current_f: continue
		expanded += 1
		if cell == goal: reached = true; best = cell; break
		var h := GRID.HEX.distance(cell, goal)
		if h < best_h: best_h = h; best = cell
		for direction in DIRECTIONS:
			var next: Vector2i = cell + direction
			if not passable(next, ctx): continue
			var next_g: int = g + step_cost(next, ctx)
			if cost.has(next) and int(cost[next]) <= next_g: continue
			cost[next] = next_g
			came[next] = cell
			var f: int = next_g + GRID.HEX.distance(next, goal)
			if not buckets.has(f): buckets[f] = []
			buckets[f].append(next)
			max_f = maxi(max_f, f)
			if f < current_f: current_f = f
	var end := goal if reached else best
	if end == start: return result
	var walk := end
	while walk != start:
		result.push_front(walk)
		walk = came[walk]
	return result

## Weitester Wegpunkt (hoechstens WAYPOINT_CELLS) mit freier gerader Linie ab start.
static func waypoint(start: Vector2i, path: Array[Vector2i], ctx: Dictionary) -> Vector2i:
	var chosen := start
	for index in range(mini(path.size(), WAYPOINT_CELLS)):
		var candidate: Vector2i = path[index]
		if not line_clear(start, candidate, ctx): break
		chosen = candidate
	return chosen

static func line_clear(from: Vector2i, to: Vector2i, ctx: Dictionary) -> bool:
	for cell: Vector2i in GRID.HEX.line(from, to):
		if cell == from: continue
		if not passable(cell, ctx): return false
		if bool(ctx.get("avoid_scatter", false)) and Dictionary(ctx.scatter).has(cell): return false
	return true

## Naechste befahrbare Zelle um cell (Ringe bis radius), sonst cell selbst.
static func free_cell_near(cell: Vector2i, ctx: Dictionary, radius: int = 5) -> Vector2i:
	if passable(cell, ctx): return cell
	for ring in range(1, radius + 1):
		var probe := cell + DIRECTIONS[4] * ring
		for side in range(6):
			for step in range(ring):
				if passable(probe, ctx): return probe
				probe += DIRECTIONS[side]
	return cell

## Verbandsziel: Abstand STANDOFF_HEX vor dem Spieler auf der Seite des Fliegers, Glieder quer versetzt.
static func formation_goal(player_plane: Vector2, anchor_plane: Vector2, index: int, count: int) -> Vector2:
	var hex_length: float = GRID.HEX.axial_to_plane(Vector2(1, 0)).length()
	var away := anchor_plane - player_plane
	if away.length_squared() < 0.0001: away = Vector2.RIGHT
	away = away.normalized()
	var offset := float(index) - float(count - 1) * 0.5
	return player_plane + away * STANDOFF_HEX * hex_length + away.orthogonal() * offset * FORMATION_SPACING_HEX * hex_length

static func cell_of(plane: Vector2) -> Vector2i:
	return GRID.HEX.round_axial(GRID.HEX.plane_to_axial(plane))

static func plane_of(cell: Vector2i) -> Vector2:
	return GRID.HEX.axial_to_plane(Vector2(cell))

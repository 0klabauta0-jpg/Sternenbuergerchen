extends SceneTree
## A4 Schritt 0 "Klären und messen" (nur lesen/messen, ändert keinen Spielcode, schreibt keine Karte).
## Teil B: Rumpfraster Cutlass/Buccaneer auf einer ebenen Hochfläche mit Ringen (Mindestgröße einer Landefläche).
## Teil C: Wegsuche zu einem Ziel auf einer Insel ohne Weg (Satelliten-Karte): Aufwand der Suche.
## Teil D: Landeprüfung (field_landing_contract) fragt nicht nach Erreichbarkeit zu Fuß.
## Ausgabezeilen beginnen mit "VP|". Kein Prüfer: keine Pass/Fail-Zeilen, nur Messwerte.
const REGISTRY = preload("res://scripts/terrain/terrain_registry.gd")
const TILE = preload("res://scripts/terrain/terrain_tile_data.gd")
const MAP = preload("res://scripts/terrain/terrain_map_data.gd")
const HEX = preload("res://scripts/terrain/hex_grid.gd")
const FOOT = preload("res://scripts/mission/hex_ground_ship_footprint.gd")
const PROFILE = preload("res://scripts/mission/polisa_ground_body_profile.gd")
const VISUALS = preload("res://scripts/terrain/frontier_ship_visuals.gd")
const FIELD_LANDING = preload("res://scripts/mission/field_landing_contract.gd")
const DEPLOY = preload("res://scripts/mission/hex_ground_deployment_adapter.gd")
const PATH = preload("res://scripts/terrain/terrain_pathfinder.gd")
const NATIVE_NAV = preload("res://scripts/terrain/native_navigation.gd")
const OUTPOSTS = preload("res://scripts/terrain/outpost_structure_blocking.gd")

const MAP_PATH := "res://maps/satellite_crash_site.json"
const SHIPS := ["cutlass", "buccaneer"]
const YAW_STEP_FINE := 5
const YAW_STEP_COARSE := 15
const RING_WALKABLE_FROM := 4   # Ring 4 = Randfeld (begehbar), Ring >= 5 = Oberseite (Entwurf A)
const SEARCH_CAP_MSEC := 90000


func _init() -> void:
	call_deferred("_run")


func _p(text: String) -> void:
	print("VP|", text)


func _run() -> void:
	var started := Time.get_ticks_msec()
	_part_b()
	_p("zeit_teil_b_ms=%d" % (Time.get_ticks_msec() - started))
	started = Time.get_ticks_msec()
	_part_cd()
	_p("zeit_teil_cd_ms=%d" % (Time.get_ticks_msec() - started))
	print("VP|ENDE")
	quit(0)


# ---------------------------------------------------------------- Teil B

func _craft(model: String) -> Dictionary:
	return {"craft_id": "probe-" + model, "model_id": model, "craft_type": "dropship" if model == "cutlass" else "fighter"}


func _profile(craft: Dictionary, yaw: float) -> Dictionary:
	var entry: Dictionary = VISUALS.get_ui_identity(craft)
	var size: Array = entry.get("bounds_size", [])
	var projection := {
		"ok": true, "model_id": craft.model_id, "asset_id": entry.get("asset_id", ""),
		"bounds": AABB(Vector3(-float(size[0]) * 0.5, 0.0, -float(size[2]) * 0.5), Vector3(float(size[0]), float(size[1]), float(size[2]))),
		"model_scale": float(entry.get("scale", 0.0)), "cell_size": 1.0, "yaw_degrees": yaw,
	}
	return PROFILE.from_projection(craft, projection)


## Hochfläche als Sechseck mit Radius P um (0,0); Ring d = P+1-Abstand (1 = äußerstes Feld). d<4 gesperrt, d>=4 begehbar auf Stufe 16.
## Außen: ebenes begehbares Gelände Stufe 0 (nur damit das Rumpfraster keine Karte "verlässt").
func _plateau_registry(P: int) -> Node:
	var reg: Node = REGISTRY.new()
	root.add_child(reg)
	reg.configure_iso_grid(Vector2.ZERO, 64.0, 32.0, "hex_axial_v1")
	var R := P + 14
	for q in range(-R, R + 1):
		for r in range(-R, R + 1):
			var g := Vector2i(q, r)
			var dist: int = HEX.distance(Vector2i.ZERO, g)
			if dist > R:
				continue
			var inside := dist <= P
			var ring := (P + 1 - dist) if inside else 0
			var walk := (not inside) or ring >= RING_WALKABLE_FROM
			var level := 0 if not inside else (16 if ring >= RING_WALKABLE_FROM else clampi(ring * 4, 1, 15))
			reg.register_tile(TILE.new({"tile_id": str(g), "grid_position": g, "walkable": walk, "blocks_los": inside and ring <= RING_WALKABLE_FROM,
				"height_level": level, "explicit_hex_ramps": true, "surface_type": "ground"}))
	return reg


func _hull_offsets(reg: Node, craft: Dictionary, yaw: float) -> Dictionary:
	var checked: Dictionary = _profile(craft, yaw)
	if not bool(checked.get("ok", false)):
		return {"ok": false, "reason": "profile"}
	var pos: Vector2 = reg.grid_to_world(Vector2i.ZERO)
	var raster: Dictionary = FOOT.new().cells_for_body(reg, craft, pos, checked.profile)
	if not bool(raster.get("ok", false)):
		return {"ok": false, "reason": String(raster.get("reason", "raster"))}
	var rel: Array[Vector2i] = []
	for cell: Vector2i in raster.blocked_cells:
		rel.append(cell)
	return {"ok": true, "cells": rel}


func _part_b() -> void:
	_p("B|karte=ebene Hochflaeche, Ring4+=begehbar, gleiche Stufe 16; Rumpfraster = HexGroundShipFootprint.cells_for_body (echter Code), Katalogwerte aus data/frontier_ship_visual_catalog.json")
	var big: Node = _plateau_registry(6)
	var hulls: Dictionary = {}  # model -> yaw -> Array[Vector2i]
	for model: String in SHIPS:
		var craft := _craft(model)
		var sizes: Array[int] = []
		var radii: Array[int] = []
		var union_sizes: Array[int] = []
		var union_radii: Array[int] = []
		hulls[model] = {}
		var yaw := 0
		while yaw < 360:
			var res: Dictionary = _hull_offsets(big, craft, float(yaw))
			if not bool(res.get("ok", false)):
				_p("B|%s yaw=%d FEHLER %s" % [model, yaw, String(res.get("reason", ""))])
				yaw += YAW_STEP_FINE
				continue
			var cells: Array[Vector2i] = res.cells
			hulls[model][yaw] = cells
			var union := {}
			var radius := 0
			for c: Vector2i in cells:
				union[c] = true
				radius = maxi(radius, HEX.distance(Vector2i.ZERO, c))
			var union_radius := radius
			union[Vector2i.ZERO] = true
			for n: Vector2i in HEX.neighbors(Vector2i.ZERO):
				union[n] = true
				union_radius = maxi(union_radius, 1)
			sizes.append(cells.size())
			radii.append(radius)
			union_sizes.append(union.size())
			union_radii.append(union_radius)
			yaw += YAW_STEP_FINE
		_p("B|%s Rumpffelder min=%d max=%d | Abstand Mitte->aeusserstes Rumpffeld min=%d max=%d | Rumpf+7 LZ-Felder (Vereinigung) Felder min=%d max=%d" % [
			model, _min(sizes), _max(sizes), _min(radii), _max(radii), _min(union_sizes), _max(union_sizes)])
		var diag := PackedStringArray()
		for yaw_probe in [0, 45, 90, 135, 180, 225, 270, 315]:
			if hulls[model].has(yaw_probe):
				diag.append("%d:%d" % [yaw_probe, Array(hulls[model][yaw_probe]).size()])
		_p("B|%s Rumpffelder je Blickrichtung (Grad:Felder) %s" % [model, " ".join(diag)])
	big.queue_free()
	# Mindestgröße: kleinstes Sechseck-Plateau (Radius P), auf dem es überhaupt einen Landeplatz gibt, für alle Blickrichtungen.
	for model: String in SHIPS:
		var craft := _craft(model)
		var first_p := -1
		var first_p_exit := -1
		var rows := PackedStringArray()
		for P in range(5, 17):
			var reg: Node = _plateau_registry(P)
			var yaws: Array[int] = []
			var y := 0
			while y < 360:
				yaws.append(y)
				y += YAW_STEP_COARSE
			var hull_by_yaw: Dictionary = {}
			for yv: int in yaws:
				var res: Dictionary = _hull_offsets(reg, craft, float(yv))
				if bool(res.get("ok", false)):
					hull_by_yaw[yv] = res.cells
			var valid_all := 0
			var valid_all_with_exit := 0
			var min_ring := 99
			var min_ring_exit := 99
			var worst_yaw_valid := 1 << 30
			var per_yaw_valid: Dictionary = {}
			for yv: int in yaws:
				per_yaw_valid[yv] = 0
			for q in range(-P, P + 1):
				for r in range(-P, P + 1):
					var center := Vector2i(q, r)
					var dist: int = HEX.distance(Vector2i.ZERO, center)
					if dist > P:
						continue
					var ring := P + 1 - dist
					if ring < RING_WALKABLE_FROM:
						continue
					var ok_all := true
					var ok_exit_all := true
					for yv: int in yaws:
						var rel: Array = hull_by_yaw.get(yv, [])
						if rel.is_empty():
							ok_all = false
							ok_exit_all = false
							break
						var cells: Array = []
						for off: Vector2i in rel:
							cells.append(center + off)
						for n: Vector2i in HEX.neighbors(center):
							cells.append(n)
						cells.append(center)
						var support: Dictionary = FIELD_LANDING.validate_cells(reg, cells)
						if not bool(support.get("ok", false)):
							ok_all = false
							ok_exit_all = false
							break
						per_yaw_valid[yv] = int(per_yaw_valid[yv]) + 1
						if not _has_exit_room(reg, center, rel, 8):
							ok_exit_all = false
					if ok_all:
						valid_all += 1
						min_ring = mini(min_ring, ring)
					if ok_exit_all:
						valid_all_with_exit += 1
						min_ring_exit = mini(min_ring_exit, ring)
			for yv: int in yaws:
				worst_yaw_valid = mini(worst_yaw_valid, int(per_yaw_valid[yv]))
			var plateau_total: int = 3 * P * (P + 1) + 1
			var ring8: int = (3 * (P - 7) * (P - 6) + 1) if P >= 7 else 0
			rows.append("P=%d Plateau=%d Felder, davon Ring>=8: %d | Landemitten gueltig fuer alle Blickrichtungen: %d (mit Platz zum Aussteigen >=8 freie Felder: %d), kleinster Ring dort: %d (mit Aussteigen: %d), schlechteste Blickrichtung allein: %d" % [
				P, plateau_total, ring8, valid_all, valid_all_with_exit, min_ring if valid_all > 0 else -1, min_ring_exit if valid_all_with_exit > 0 else -1, worst_yaw_valid])
			if valid_all > 0 and first_p < 0:
				first_p = P
			if valid_all_with_exit > 0 and first_p_exit < 0:
				first_p_exit = P
			reg.queue_free()
		for row: String in rows:
			_p("B|%s %s" % [model, row])
		_p("B|%s kleinstes Plateau mit Landemitte (alle Blickrichtungen): Radius %d; mit Platz zum Aussteigen: Radius %d" % [model, first_p, first_p_exit])


func _has_exit_room(reg: Node, center: Vector2i, hull_offsets: Array, needed: int) -> bool:
	var hull: Array = []
	for off: Vector2i in hull_offsets:
		hull.append(center + off)
	var hull_set := {}
	for c: Vector2i in hull:
		hull_set[c] = true
	var anchor: Dictionary = DEPLOY.new()._exit_anchor(reg, center, hull, [])
	if not bool(anchor.get("ok", false)):
		return false
	var queue: Array[Vector2i] = [anchor.grid]
	var seen := {anchor.grid: true}
	var cursor := 0
	var found := 0
	while cursor < queue.size() and cursor < 64:
		var g: Vector2i = queue[cursor]
		cursor += 1
		if hull_set.has(g) or not bool(reg.is_walkable(g)):
			continue
		found += 1
		if found >= needed:
			return true
		for n: Vector2i in reg.get_legal_hex_neighbors(g):
			if not seen.has(n):
				seen[n] = true
				queue.append(n)
	return false


func _min(values: Array[int]) -> int:
	var best := 1 << 30
	for v in values:
		best = mini(best, v)
	return best


func _max(values: Array[int]) -> int:
	var best := -(1 << 30)
	for v in values:
		best = maxi(best, v)
	return best


# ---------------------------------------------------------------- Teil C und D

func _part_cd() -> void:
	var t0 := Time.get_ticks_msec()
	var map = MAP.load_from_file(MAP_PATH)
	if map == null or map.has_load_issue():
		_p("CD|Karte nicht ladbar")
		return
	var imported: Dictionary = map.activate_hex_tactical_runtime()
	if not bool(imported.get("ok", false)):
		_p("CD|activate_hex_tactical_runtime fehlgeschlagen %s" % str(imported))
		return
	var reg: Node = REGISTRY.new()
	root.add_child(reg)
	var tile_size: Dictionary = map.get_tile_size()
	reg.configure_iso_grid(map.get_grid_origin(), float(tile_size.get("half_width", 64.0)), float(tile_size.get("half_height", 32.0)), String(map.get_grid_topology()))
	for tile in map.get_tiles():
		reg.register_tile(tile)
	OUTPOSTS.apply_to_registry(map, reg)
	reg.prepare_spatial_queries()
	_p("CD|karte geladen: %d Felder, %d ms" % [reg.get_tile_count(), Time.get_ticks_msec() - t0])

	# Zusammenhangskomponenten der begehbaren Felder (so wie die Wegsuche sie sieht: legale Sechsecknachbarn)
	t0 = Time.get_ticks_msec()
	var comp: Dictionary = {}
	var members: Array = []  # Array von Array[Vector2i]
	for tile in reg.get_all_tiles():
		var g: Vector2i = tile.grid_position
		if comp.has(g) or not reg.is_walkable(g):
			continue
		var id := members.size()
		var list: Array[Vector2i] = []
		var queue: Array[Vector2i] = [g]
		comp[g] = id
		var cursor := 0
		while cursor < queue.size():
			var cur: Vector2i = queue[cursor]
			cursor += 1
			list.append(cur)
			for n: Vector2i in reg.get_legal_hex_neighbors(cur):
				if not comp.has(n):
					comp[n] = id
					queue.append(n)
		members.append(list)
	var order: Array = range(members.size())
	order.sort_custom(func(a: int, b: int) -> bool: return members[a].size() > members[b].size())
	_p("CD|begehbare Zusammenhangskomponenten: %d (%d ms)" % [members.size(), Time.get_ticks_msec() - t0])
	var main_id: int = order[0]
	var island_total := 0
	for i in range(1, order.size()):
		island_total += members[order[i]].size()
	_p("CD|Hauptland: %d Felder; begehbar aber ohne Weg vom Hauptland (alle Inseln): %d Felder in %d Inseln" % [members[main_id].size(), island_total, order.size() - 1])
	for i in range(1, mini(order.size(), 9)):
		var list: Array = members[order[i]]
		var lo := 99
		var hi := -99
		for g: Vector2i in list:
			var lv: int = reg.get_tile_at_grid(g).height_level
			lo = mini(lo, lv)
			hi = maxi(hi, lv)
		_p("CD|Insel %d: %d Felder, Stufen %d..%d, Beispielfeld %s" % [i, list.size(), lo, hi, str(list[0])])

	# Teil D: Landeprüfung fragt keine Erreichbarkeit. Gültige Landemitten (7-Felder-Prüfung) im Hauptland und auf Inseln zählen.
	t0 = Time.get_ticks_msec()
	var valid_main := 0
	var valid_island := 0
	var island_samples: Array[Vector2i] = []
	for tile in reg.get_all_tiles():
		var g: Vector2i = tile.grid_position
		if not comp.has(g):
			continue
		if bool(FIELD_LANDING.validate(reg, g, []).get("ok", false)):
			if int(comp[g]) == main_id:
				valid_main += 1
			else:
				valid_island += 1
				if island_samples.size() < 400:
					island_samples.append(g)
	_p("CD|D Landemitten laut FIELD_LANDING.validate (7 Felder frei, eben): Hauptland %d, auf Inseln ohne Weg %d (%d ms)" % [valid_main, valid_island, Time.get_ticks_msec() - t0])
	for model: String in SHIPS:
		var craft := _craft(model)
		var checked: Dictionary = _profile(craft, 0.0)
		var pass_count := 0
		var tried := 0
		for g: Vector2i in island_samples:
			var raster: Dictionary = FOOT.new().cells_for_body(reg, craft, reg.grid_to_world(g), checked.profile)
			if not bool(raster.get("ok", false)):
				continue
			tried += 1
			if bool(FIELD_LANDING.validate_cells(reg, raster.blocked_cells).get("ok", false)):
				pass_count += 1
		_p("CD|D %s: ganzer Rumpf auf Inseln (Blick 0 Grad) von %d geprueften Landemitten tragfaehig: %d (Erreichbarkeit zu Fuss wird nirgends gefragt)" % [model, tried, pass_count])

	# Teil C: Wegsuche zum unerreichbaren Ziel.
	var kernel_available: bool = ClassDB.class_exists("NativeNavigationKernel")
	_p("CD|C native Wegsuche verfuegbar: %s" % str(kernel_available))
	var pathfinder = PATH.new()
	var native = NATIVE_NAV.new() if kernel_available else null
	var runs := 0
	for i in range(1, mini(order.size(), 4)):
		var island: Array = members[order[i]]
		if island.size() < 20:
			continue
		var centroid := Vector2.ZERO
		for g: Vector2i in island:
			centroid += Vector2(g)
		centroid /= float(island.size())
		var goal: Vector2i = island[0]
		var best := INF
		for g: Vector2i in island:
			var d := Vector2(g).distance_squared_to(centroid)
			if d < best:
				best = d
				goal = g
		var start: Vector2i = members[main_id][0]
		var best_dist := 1 << 30
		for g: Vector2i in members[main_id]:
			var d: int = HEX.distance(g, goal)
			if d < best_dist:
				best_dist = d
				start = g
		# Kontrolle: erreichbares Ziel im Hauptland in gleichem Abstand vom Start
		var control := start
		var control_dist := -1
		for g: Vector2i in members[main_id]:
			var d: int = HEX.distance(g, start)
			if d == best_dist + 20 and g != goal:
				control = g
				control_dist = d
				break
		_p("CD|C Lauf %d: Insel %d (%d Felder) Ziel %s, Start im Hauptland %s, Luftlinie %d Felder" % [i, i, island.size(), str(goal), str(start), best_dist])
		if i == 1:
			_search("gdscript", i, "unerreichbar", start, goal, reg, pathfinder, null)
		if native != null:
			_search("nativ", i, "unerreichbar", start, goal, reg, pathfinder, native)
			if control_dist > 0:
				_search("nativ", i, "Kontrolle erreichbar (Luftlinie %d)" % control_dist, start, control, reg, pathfinder, native)
		if i == 1 and control_dist > 0:
			_search("gdscript", i, "Kontrolle erreichbar (Luftlinie %d)" % control_dist, start, control, reg, pathfinder, null)
		runs += 1
	_p("CD|C Läufe: %d" % runs)
	_p("CD|C Produktionsbudget (hex_movement_command_runtime.gd): je Befehl und Tick 24 Expansionen (allowance), insgesamt <=96 Expansionen und <=4 Suchen je Tick; physics_ticks_per_second siehe Bericht")


func _search(kind: String, island_no: int, label: String, start: Vector2i, goal: Vector2i, reg: Node, pathfinder, native) -> void:
	var t0 := Time.get_ticks_msec()
	var search = null
	if kind == "nativ":
		search = native.create_regional_search(start, goal, reg, {})
	else:
		search = PATH.RegionalHexSearch.new(start, goal, int(reg.get_revision()), {}, reg)
	var create_ms := Time.get_ticks_msec() - t0
	var backend := "nativ" if not (search is PATH.RegionalHexSearch) else "gdscript"
	var slices := 0
	var total_used := 0
	t0 = Time.get_ticks_msec()
	while not search.finished and Time.get_ticks_msec() - t0 < SEARCH_CAP_MSEC:
		total_used += int(search.advance(pathfinder, reg, 4096))
		slices += 1
	var run_ms := Time.get_ticks_msec() - t0
	var path: Array = search.path
	var reached: bool = (not path.is_empty()) and path[path.size() - 1] == goal
	var end_dist: int = HEX.distance(path[path.size() - 1], goal) if not path.is_empty() else -1
	var ticks_prod: int = int(ceil(float(total_used) / 24.0))
	_p("CD|C %s (Insel %d, %s, angefragt %s): fertig=%s erreicht=%s Expansionen=%d Dauer=%d ms (Anlegen %d ms) Weg=%d Felder, Endfeld %d Felder vom Ziel; im Spiel bei 24 Expansionen je Tick = %d Ticks" % [
		label, island_no, backend, kind, str(search.finished), str(reached), total_used, run_ms, create_ms, path.size(), end_dist, ticks_prod])

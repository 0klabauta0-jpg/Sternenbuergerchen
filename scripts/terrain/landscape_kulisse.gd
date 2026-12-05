extends RefCounted
## Paket L4.2/L4.3/L4.4 (Gelaende Stufe 4): Landmarken auf gesperrten Feldern und ferne Felsen im Ring. NUR Darstellung.
##
## Plan (plan_landmarks, plan_ring_rocks): rein aus den Kartendaten und dem Kartensamen berechnet, ohne Zufall, ohne Kamera.
## Landmarken (Felsturm, Brockenfeld, Felsbogen, grosser Brocken) stehen NUR auf Feldern, die schon gesperrt sind
## (walkable = false) und die ein Sandstein-Blocker (glut_sandstone_04) tragen: das Spielfeld aendert sich nicht (Sicht, Deckung,
## Wegsuche bleiben auf den Kartendaten), nur das Bild des Blockers wird durch die Landmarke ersetzt. Geschuetzte Felder (Gebaeude,
## Pads, Strassen, Rampen, Marken, Vorkommen, Furche, Requisiten, Wracks) und ein Rand von 2 Feldern darum sind ausgenommen.
## Passt ein Modell nicht auf die Flaeche des gesperrten Feldes (Cluster), wird es verkleinert (mindestens 60 %), sonst nicht gesetzt.
## Ferne Felsen (Tafelberg, Massiv, ...) stehen im Ring (Abstand 16 bis 56 Felder vom Kartenrand), im Staubdunst.

const HEX = preload("res://scripts/terrain/hex_grid.gd")
const TILE = preload("res://scripts/terrain/terrain_tile_data.gd")
const DUST = preload("res://scripts/terrain/frontier_model_dust.gd")
const ART = preload("res://scripts/terrain/frontier_art_profile.gd")
const DIR := "res://Assets/curated/felsen_20261129/"
const FIELD_SCALE := preload("res://scripts/terrain/field_asset_scale.gd")
# Local rock envelopes are bounded by their pre-existing blocking cells.
const UPM := FIELD_SCALE.LEGACY_UNITS_PER_METER
const BLOCKER := "glut_sandstone_04"
const PROTECT_RADIUS := 2
const KEEP_PERCENT_SINGLE := 30          # von den Einzelfeldern bekommt dieser Anteil eine Landmarke
const ARCH_PERCENT := 60                 # von den Clustern mit zwei benachbarten Feldern bekommt dieser Anteil einen Felsbogen
const FIT_MIN := 0.6
const RING_GRID := 78.0                  # Raster der fernen Felsen in Feldern
const RING_MIN := 16.0
const RING_MAX := 56.0

## Schluessel -> Datei, Mass in Metern (Laenge, Tiefe, Hoehe)
const TYPES := {
	"felsturm_01": {"file": "felsturm_01.glb", "size": Vector3(4.66, 9.0, 4.26)},
	"felsturm_02": {"file": "felsturm_02.glb", "size": Vector3(3.69, 9.0, 3.33)},
	"brockenfeld_01": {"file": "brockenfeld_01.glb", "size": Vector3(3.96, 2.0, 2.99)},
	"brocken_gross_01": {"file": "brocken_gross_01.glb", "size": Vector3(1.84, 2.4, 1.55)},
	"felsbogen_01": {"file": "felsbogen_01.glb", "size": Vector3(7.93, 7.0, 3.78)},
	"tafelberg_01": {"file": "tafelberg_01.glb", "size": Vector3(14.56, 8.0, 14.34)},
	"felsmassiv_01": {"file": "felsmassiv_01.glb", "size": Vector3(14.47, 9.0, 13.46)},
}
const MAP_PICKS := ["felsturm_01", "felsturm_02", "brockenfeld_01", "felsturm_01", "felsturm_02", "brocken_gross_01", "brockenfeld_01"]
const RING_PICKS := ["tafelberg_01", "felsmassiv_01", "tafelberg_01", "felsturm_01", "felsmassiv_01", "felsbogen_01", "felsturm_02", "tafelberg_01"]

static var _scenes: Dictionary = {}
static var _pending_scene_preloads: Dictionary = {}
static var _active_scene_preload_key := ""
static var _ready_scene_preloads: Dictionary = {}
static var _preload_clients: Dictionary = {}
static var _preload_handoff_until_msec := 0
const PRELOAD_HANDOFF_GRACE_MSEC := 5000


static func is_enabled() -> bool:
	return OS.get_environment("SB_L4_KULISSE").strip_edges() != "0"


static func _hash(a: int, b: int, salt: int) -> int:
	return absi((a * 73856093) ^ (b * 19349663) ^ (salt * 83492791 + 1013904223)) % 1000003


# ---------------------------------------------------------------- Plan

## Geschuetzte Felder: alles mit Spielfunktion samt Rand. Rueckgabe: Dictionary Vector2i -> true.
static func protected_cells(map) -> Dictionary:
	var prot := {}
	var tiles: Array = map.get_tiles()
	for tile in tiles:
		var object_id := String(tile.object_type_id)
		var keep: bool = (object_id != "" and object_id != BLOCKER) or String(tile.surface_type) == "road" \
			or TILE.is_explicit_ramp(tile) or int(tile.ramp_direction) >= 0
		if keep:
			_mark_disc(prot, tile.grid_position, PROTECT_RADIUS)
	var pp: Dictionary = map.get_place_presentation()
	for pad in Array(pp.get("pads", [])):
		_mark_plane_rect(prot, Vector2(pad["center"][0], pad["center"][1]), Vector2(pad["size"][0], pad["size"][1]), PROTECT_RADIUS)
	for structure in Array(pp.get("structures", [])):
		_mark_plane_rect(prot, Vector2(structure["center"][0], structure["center"][1]), Vector2(structure["size"][0], structure["size"][2]), PROTECT_RADIUS)
	for service in Array(pp.get("ground_services", [])):
		if service is Dictionary and service.has("center"):
			_mark_plane_rect(prot, Vector2(service["center"][0], service["center"][1]), Vector2(3.0, 3.0), PROTECT_RADIUS)
	for prop in Array(pp.get("props", [])):
		_mark_plane_rect(prot, Vector2(prop["center"][0], prop["center"][1]), Vector2.ZERO, PROTECT_RADIUS + 1)
	# Furche und Absturzstelle: die Furchen-Bermen und Truemmer stehen als Requisiten in "props" (Rand 3 Felder).
	var origin: Vector2 = map.get_grid_origin()
	var tile_size: Dictionary = map.get_tile_size()
	var hw := maxf(float(tile_size.get("half_width", 64.0)), 0.001)
	var hh := maxf(float(tile_size.get("half_height", 32.0)), 0.001)
	for id in map.get_marker_ids():
		var world: Vector2 = map.get_marker_position(String(id))
		var dx := (world.x - origin.x) / hw
		var dy := (world.y - origin.y) / hh
		_mark_plane_rect(prot, Vector2((dy + dx) * 0.5, (dy - dx) * 0.5), Vector2.ZERO, PROTECT_RADIUS)
	return prot


static func _mark_disc(prot: Dictionary, centre: Vector2i, radius: int) -> void:
	for dq in range(-radius, radius + 1):
		for dr in range(-radius, radius + 1):
			var c := centre + Vector2i(dq, dr)
			if HEX.distance(c, centre) <= radius:
				prot[c] = true


## size = Ausdehnung in Feldern (Ebenen-Koordinaten); radius = Rand in Feldern.
static func _mark_plane_rect(prot: Dictionary, plane_centre: Vector2, size: Vector2, radius: int) -> void:
	var half := size * 0.5 + Vector2(float(radius), float(radius))
	var lo: Vector2 = plane_centre - half
	var hi: Vector2 = plane_centre + half
	var r_lo := floori(lo.y / 0.8660254037844386) - 1
	var r_hi := ceili(hi.y / 0.8660254037844386) + 1
	for r in range(r_lo, r_hi + 1):
		var q_lo := floori(lo.x - float(r) * 0.5) - 1
		var q_hi := ceili(hi.x - float(r) * 0.5) + 1
		for q in range(q_lo, q_hi + 1):
			var p: Vector2 = HEX.axial_to_plane(Vector2(q, r))
			if p.x >= lo.x and p.x <= hi.x and p.y >= lo.y and p.y <= hi.y:
				prot[Vector2i(q, r)] = true


## Landmarken auf gesperrten Blocker-Feldern. Rueckgabe: {"landmarks": [...], "hidden_cells": {Vector2i: true},
## "candidates": n, "clusters": n, "protected": n}. Eintrag: {type, cell, plane, scale, yaw_degrees, cells: [..], ring: false}.
static func plan_landmarks(map, cell_size: float = 1.0) -> Dictionary:
	var result := {"landmarks": [], "hidden_cells": {}, "candidates": 0, "clusters": 0, "protected": 0}
	if map == null:
		return result
	var prot := protected_cells(map)
	result["protected"] = prot.size()
	var cand := {}
	for tile in map.get_tiles():
		if bool(tile.walkable) or String(tile.object_type_id) != BLOCKER:
			continue
		if prot.has(tile.grid_position):
			continue
		cand[tile.grid_position] = true
	result["candidates"] = cand.size()
	var seen := {}
	var order: Array = cand.keys()
	order.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y < b.y or (a.y == b.y and a.x < b.x))
	for start: Vector2i in order:
		if seen.has(start):
			continue
		var cluster: Array = []
		var stack: Array = [start]
		seen[start] = true
		while not stack.is_empty():
			var c: Vector2i = stack.pop_back()
			cluster.append(c)
			for d in HEX.DIRECTIONS:
				var n: Vector2i = c + d
				if cand.has(n) and not seen.has(n):
					seen[n] = true
					stack.append(n)
		result["clusters"] = int(result["clusters"]) + 1
		cluster.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y < b.y or (a.y == b.y and a.x < b.x))
		# Mittelfeld mit dem groessten Umkreis, der ganz im Cluster liegt (0, 1 oder 2 Felder)
		var best: Vector2i = cluster[0]
		var best_r := 0
		for c: Vector2i in cluster:
			var rr := 0
			for radius in [1, 2]:
				var ok := true
				for dq in range(-radius, radius + 1):
					for dr in range(-radius, radius + 1):
						var cc := c + Vector2i(dq, dr)
						if HEX.distance(cc, c) <= radius and not cand.has(cc):
							ok = false
				if not ok:
					break
				rr = radius
			if rr > best_r:
				best_r = rr
				best = c
		# Felsbogen ueber zwei benachbarten gesperrten Feldern (zwei Pfeiler, ein Feld Spannweite): Achse = Verbindung der Felder.
		if best_r == 0 and cluster.size() >= 2 and (_hash(best.x, best.y, 5) % 100) < ARCH_PERCENT:
			var pair: Array = []
			for c: Vector2i in cluster:
				for d in HEX.DIRECTIONS:
					var n: Vector2i = c + d
					if cand.has(n) and (c.y < n.y or (c.y == n.y and c.x < n.x)):
						pair = [c, n]
						break
				if not pair.is_empty():
					break
			if not pair.is_empty():
				var pa: Vector2 = HEX.axial_to_plane(Vector2(pair[0]))
				var pb: Vector2 = HEX.axial_to_plane(Vector2(pair[1]))
				var span := (pb - pa)
				var arch_scale := minf(1.0, _fit_scale_span("felsbogen_01", (span.length() + 1.0) * cell_size))
				if arch_scale >= FIT_MIN:
					for cc: Vector2i in pair:
						result["hidden_cells"][cc] = true
					result["landmarks"].append({"type": "felsbogen_01", "cell": pair[0], "plane": (pa + pb) * 0.5, "scale": arch_scale,
						"yaw_degrees": rad_to_deg(atan2(-span.y, span.x)), "cells": pair, "ring": false, "radius_cells": 0})
					continue
		var h := _hash(best.x, best.y, 1)
		if best_r == 0 and (h % 100) >= KEEP_PERCENT_SINGLE:
			continue
		var avail := (0.5 + float(best_r)) * cell_size   # Halbmesser der freien Flaeche in Welteinheiten
		var options: Array = []
		for key in MAP_PICKS:
			if _fit_scale(String(key), avail) >= FIT_MIN:
				options.append(key)
		if best_r >= 1 and _fit_scale("felsbogen_01", avail) >= FIT_MIN:
			options.append("felsbogen_01")
			options.append("felsbogen_01")
		if options.is_empty():
			continue
		var key: String = String(options[_hash(best.x, best.y, 2) % options.size()])
		var fit := minf(1.0, _fit_scale(key, avail))
		var cells: Array = []
		for dq in range(-best_r, best_r + 1):
			for dr in range(-best_r, best_r + 1):
				var cc := best + Vector2i(dq, dr)
				if HEX.distance(cc, best) <= best_r and cand.has(cc):
					cells.append(cc)
					result["hidden_cells"][cc] = true
		result["landmarks"].append({"type": key, "cell": best, "plane": HEX.axial_to_plane(Vector2(best)), "scale": fit,
			"yaw_degrees": float(_hash(best.x, best.y, 3) % 360), "cells": cells, "ring": false, "radius_cells": best_r})
	return result


## Verkleinerung, damit das Modell in die freie Flaeche (Halbmesser avail in Welteinheiten) passt; > 1 = Platz im Ueberfluss.
static func _fit_scale(key: String, avail: float) -> float:
	var size: Vector3 = TYPES[key]["size"]
	var radius := 0.5 * maxf(size.x, size.z) * UPM
	return avail * 0.95 / maxf(radius, 0.001)


## Verkleinerung, damit die lange Achse des Modells in die Spannweite span (Welteinheiten) passt.
static func _fit_scale_span(key: String, span: float) -> float:
	var size: Vector3 = TYPES[key]["size"]
	return span * 0.95 / maxf(size.x * UPM, 0.001)


## Ferne Felsen im Ring. rect = Kartenrechteck in Ebenen-Koordinaten (Felder), seed_value = Kartensamen.
## Ring-Scale is a variation on the field metre convention.
static func plan_ring_rocks(rect: Rect2, seed_value: int) -> Array:
	var rocks: Array = []
	if rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return rocks
	var lo := rect.position - Vector2(RING_MAX, RING_MAX)
	var hi := rect.end + Vector2(RING_MAX, RING_MAX)
	var gx0 := floori(lo.x / RING_GRID)
	var gx1 := ceili(hi.x / RING_GRID)
	var gz0 := floori(lo.y / RING_GRID)
	var gz1 := ceili(hi.y / RING_GRID)
	for gz in range(gz0, gz1 + 1):
		for gx in range(gx0, gx1 + 1):
			var jx := float(_hash(gx, gz, seed_value + 11) % 1000) / 1000.0
			var jz := float(_hash(gx, gz, seed_value + 12) % 1000) / 1000.0
			var p := Vector2((float(gx) + 0.15 + 0.7 * jx) * RING_GRID, (float(gz) + 0.15 + 0.7 * jz) * RING_GRID)
			var dx := maxf(maxf(rect.position.x - p.x, p.x - rect.end.x), 0.0)
			var dz := maxf(maxf(rect.position.y - p.y, p.y - rect.end.y), 0.0)
			var d := sqrt(dx * dx + dz * dz)
			if d < RING_MIN or d > RING_MAX:
				continue
			var key: String = String(RING_PICKS[_hash(gx, gz, seed_value + 13) % RING_PICKS.size()])
			var big := key == "tafelberg_01" or key == "felsmassiv_01"
			var scale := (2.2 + 1.5 * float(_hash(gx, gz, seed_value + 14) % 1000) / 1000.0) if big else (1.6 + 1.2 * float(_hash(gx, gz, seed_value + 14) % 1000) / 1000.0)
			rocks.append({"type": key, "plane": p, "scale": scale, "yaw_degrees": float(_hash(gx, gz, seed_value + 15) % 360),
				"dist": d, "ring": true})
	return rocks


# ---------------------------------------------------------------- Knoten

static func _scene(key: String) -> PackedScene:
	if DisplayServer.get_name() == "headless" and _pending_scene_preloads.has(key) and _active_scene_preload_key != key:
		collect_preloaded_scenes(true)
	if not _scenes.has(key) and _ready_scene_preloads.has(key):
		_scenes[key] = _ready_scene_preloads[key]
		_ready_scene_preloads.erase(key)
	if not _scenes.has(key):
		var path := DIR + String(TYPES[key]["file"])
		# Ladezeit 29.11.: im Hintergrund vorgeladen (preload_scenes)? Dann von dort holen (wartet, falls noch nicht fertig).
		if ResourceLoader.load_threaded_get_status(path) in [ResourceLoader.THREAD_LOAD_IN_PROGRESS, ResourceLoader.THREAD_LOAD_LOADED]:
			_scenes[key] = ResourceLoader.load_threaded_get(path) as PackedScene
			_pending_scene_preloads.erase(key)
			if _active_scene_preload_key == key:
				_active_scene_preload_key = ""
				_start_next_preload()
		else:
			_scenes[key] = load(path) as PackedScene
	return _scenes[key]


## A view is a weak client of the shared preload. Cancellation of one view
## cannot invalidate another; unused results are released after the last cancel.
static func acquire_preload_client(client: Node) -> void:
	if client == null: return
	_preload_clients[client.get_instance_id()] = weakref(client)
	_preload_handoff_until_msec = 0
	preload_scenes()


static func release_preload_client(client: Node, cancelled: bool) -> void:
	if client == null: return
	_preload_clients.erase(client.get_instance_id())
	_prune_preload_clients()
	if _preload_clients.is_empty():
		if cancelled:
			_preload_handoff_until_msec = 0
			_ready_scene_preloads.clear()
		elif not _pending_scene_preloads.is_empty() or not _ready_scene_preloads.is_empty():
			_preload_handoff_until_msec = Time.get_ticks_msec() + PRELOAD_HANDOFF_GRACE_MSEC
	_register_preload_maintenance()


static func _prune_preload_clients() -> void:
	for id: Variant in _preload_clients.keys():
		var ref: WeakRef = _preload_clients[id]
		if ref == null or not is_instance_valid(ref.get_ref()): _preload_clients.erase(id)


static func get_preload_client_count() -> int:
	_prune_preload_clients()
	return _preload_clients.size()


static func get_ready_preload_count() -> int:
	return _ready_scene_preloads.size()


static func has_preload_maintenance_owner() -> bool:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null: return false
	var service := tree.root.get_node_or_null("SceneLoadingService")
	return service != null and service.is_inside_tree() and service.has_method("register_background_cleanup")


static func _register_preload_maintenance() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null: return
	var service := tree.root.get_node_or_null("SceneLoadingService")
	if service != null and service.is_inside_tree() and service.has_method("register_background_cleanup"):
		service.call("register_background_cleanup", Callable(load("res://scripts/terrain/landscape_kulisse.gd"), "service_preload_cleanup"))


## All models are requested once. Only requests started here are owned here.
static func preload_scenes() -> void:
	# Legacy callers without a registered view receive the same bounded
	# handoff window instead of losing already completed preloads immediately.
	_prune_preload_clients()
	if _preload_clients.is_empty():
		_preload_handoff_until_msec = Time.get_ticks_msec() + PRELOAD_HANDOFF_GRACE_MSEC
	for key in TYPES:
		if _scenes.has(key) or _ready_scene_preloads.has(key) or _pending_scene_preloads.has(key): continue
		var path := DIR + String(TYPES[key]["file"])
		if not ResourceLoader.exists(path): continue
		if DisplayServer.get_name() == "headless":
			_pending_scene_preloads[key] = path
		elif ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE and ResourceLoader.load_threaded_request(path) == OK:
			_pending_scene_preloads[key] = path
	if DisplayServer.get_name() == "headless": _start_next_preload()
	_register_preload_maintenance()


## Headless stress exposed intermittent dummy-renderer RID errors when our GLB
## requests overlap. Limit this owner's requests; other loaders remain independent.
static func _start_next_preload() -> void:
	if not _active_scene_preload_key.is_empty(): return
	for key: Variant in _pending_scene_preloads.keys():
		var path := String(_pending_scene_preloads[key])
		if ResourceLoader.load_threaded_get_status(path) != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			_pending_scene_preloads.erase(key)
			continue
		if ResourceLoader.load_threaded_request(path) == OK:
			_active_scene_preload_key = String(key)
			return
		_pending_scene_preloads.erase(key)


static func collect_preloaded_scenes(wait_all: bool = false) -> void:
	_prune_preload_clients()
	var retain := not _preload_clients.is_empty() or Time.get_ticks_msec() < _preload_handoff_until_msec
	if DisplayServer.get_name() != "headless":
		if not retain: _ready_scene_preloads.clear()
		for key: Variant in _pending_scene_preloads.keys():
			var path := String(_pending_scene_preloads[key])
			var status := ResourceLoader.load_threaded_get_status(path)
			if status == ResourceLoader.THREAD_LOAD_LOADED or (wait_all and status == ResourceLoader.THREAD_LOAD_IN_PROGRESS):
				var scene := ResourceLoader.load_threaded_get(path) as PackedScene
				_pending_scene_preloads.erase(key)
				if scene != null and retain: _ready_scene_preloads[key] = scene
			elif status in [ResourceLoader.THREAD_LOAD_FAILED, ResourceLoader.THREAD_LOAD_INVALID_RESOURCE]:
				_pending_scene_preloads.erase(key)
		return
	if not retain:
		_ready_scene_preloads.clear()
		for key: Variant in _pending_scene_preloads.keys():
			if String(key) != _active_scene_preload_key: _pending_scene_preloads.erase(key)
	while not _active_scene_preload_key.is_empty():
		var key := _active_scene_preload_key
		var path := String(_pending_scene_preloads.get(key, ""))
		var status := ResourceLoader.load_threaded_get_status(path)
		if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS and not wait_all: break
		if status == ResourceLoader.THREAD_LOAD_LOADED or (wait_all and status == ResourceLoader.THREAD_LOAD_IN_PROGRESS):
			var scene := ResourceLoader.load_threaded_get(path) as PackedScene
			if scene != null and retain: _ready_scene_preloads[key] = scene
		_pending_scene_preloads.erase(key)
		_active_scene_preload_key = ""
		_start_next_preload()
		if not wait_all: break


static func service_preload_cleanup(final: bool) -> bool:
	collect_preloaded_scenes(final)
	if final:
		_ready_scene_preloads.clear()
		return false
	return not _pending_scene_preloads.is_empty() or not _ready_scene_preloads.is_empty()


static func get_pending_preload_count() -> int:
	return _pending_scene_preloads.size()


## Ladezeit 29.11.: Modell ohne Warten verfuegbar (schon geladen oder nicht im Hintergrund unterwegs)?
static func scene_ready(key: String) -> bool:
	if _scenes.has(key) or _ready_scene_preloads.has(key) or not TYPES.has(key):
		return true
	if DisplayServer.get_name() == "headless" and _pending_scene_preloads.has(key):
		# Without the long-lived service a live view drives the same nonblocking queue.
		if not has_preload_maintenance_owner(): collect_preloaded_scenes(false)
		if _pending_scene_preloads.has(key): return false
		if _ready_scene_preloads.has(key): return true
	return ResourceLoader.load_threaded_get_status(DIR + String(TYPES[key]["file"])) != ResourceLoader.THREAD_LOAD_IN_PROGRESS


## Stellt die Modelle unter parent. height_fn(plane: Vector2) -> Hoehe in Welteinheiten (Ebenen-Koordinaten in Feldern).
## Rueckgabe: {"placed": n, "missing": [..], "dust_surfaces": n, "triangles": n}.
static func build_nodes(parent: Node3D, entries: Array, height_fn: Callable, cell_size: float, profile: Object, index_start: int = 0) -> Dictionary:
	var stats := {"placed": 0, "missing": [], "dust_surfaces": 0, "triangles": 0}
	var block: Dictionary = DUST.load_block()
	var dust_on: bool = DUST.is_enabled(block)
	var opts: Dictionary = DUST.options_for(block, "props", DUST.dust_color_for(profile)) if dust_on else {}
	var index := index_start
	for entry: Dictionary in entries:
		var key := String(entry["type"])
		var scene := _scene(key)
		if scene == null:
			stats["missing"].append(key)
			continue
		var model := scene.instantiate() as Node3D
		if model == null:
			stats["missing"].append(key)
			continue
		var plane: Vector2 = entry["plane"]
		var off_map := bool(entry["ring"])
		var units_per_meter := FIELD_SCALE.UNITS_PER_METER if off_map else UPM
		var scale := float(entry["scale"]) * units_per_meter
		var root := Node3D.new()
		root.name = "%s_%03d_%s" % ["Ring" if bool(entry["ring"]) else "Landmarke", index, key]
		index += 1
		root.position = Vector3(plane.x * cell_size, float(height_fn.call(plane)) - 0.04 * scale, plane.y * cell_size)
		root.rotation_degrees.y = float(entry["yaw_degrees"])
		root.scale = Vector3.ONE * scale
		root.add_child(model)
		parent.add_child(root)
		root.set_meta("kulisse_type", key)
		root.set_meta("kulisse_plane", plane)
		# Paket L4n: Landmarke folgt dem Nebel ihres Feldes, ferner Fels dem Rington (Abstand vom Kartenrand)
		if bool(entry["ring"]):
			root.set_meta("kulisse_dist", float(entry["dist"]))
		else:
			root.set_meta("kulisse_cell", Vector2i(entry["cell"]))
		if dust_on:
			var res: Dictionary = DUST.apply_to_model(model, opts)
			stats["dust_surfaces"] = int(stats["dust_surfaces"]) + int(res.get("replaced", 0))
		var haze := 0.0
		if bool(entry["ring"]):
			haze = ART.l4_haze_for_distance(float(entry["dist"]))
			root.set_meta("kulisse_haze", haze)
		var meshes: Array = model.find_children("*", "MeshInstance3D", true, false)
		# Review GE5: die Ansicht tont den Nebel ueber diese Liste, ohne bei jeder Nebelaenderung erneut zu suchen.
		root.set_meta("kulisse_meshes", meshes)
		for mesh_node in meshes:
			var mi := mesh_node as MeshInstance3D
			if mi.mesh != null:
				stats["triangles"] = int(stats["triangles"]) + _tri_count(mi.mesh)
			if bool(entry["ring"]):
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				if haze > 0.0:
					mi.set_instance_shader_parameter("l4_haze", haze)
		stats["placed"] = int(stats["placed"]) + 1
	return stats


static var _tri_cache: Dictionary = {}


static func _tri_count(mesh: Mesh) -> int:
	if _tri_cache.has(mesh):
		return int(_tri_cache[mesh])
	var total := 0
	if mesh is ArrayMesh:
		# Ladezeit 29.11.: Zahl aus den Laengen statt die Arrays aus dem Renderer zu holen (gleiches Ergebnis, viel billiger).
		var am := mesh as ArrayMesh
		for s in am.get_surface_count():
			var index_len := am.surface_get_array_index_len(s)
			total += (index_len / 3) if index_len > 0 else (am.surface_get_array_len(s) / 3)
		_tri_cache[mesh] = total
		return total
	for s in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(s)
		var idx = arrays[Mesh.ARRAY_INDEX]
		total += (idx.size() / 3) if idx != null and idx.size() > 0 else (arrays[Mesh.ARRAY_VERTEX].size() / 3)
	_tri_cache[mesh] = total
	return total

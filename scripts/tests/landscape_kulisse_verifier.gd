extends SceneTree
## Paket L4 (Gelaende Stufe 4, Landmarken und Kulisse): Pruefer. Kopflos, aendert nichts am Spiel.
## 1. Ring deterministisch: zwei Durchlaeufe (neues Feld, neuer Ring) liefern dieselben Hoehen, Bloecke, Landmarken, ferne Felsen.
## 2. Ringhoehe am Kartenrand stetig (keine Wand): ueber den ganzen Rand Hoehe innen/aussen im Abstand 0,3 Felder verglichen;
##    zum Vergleich dieselbe Messung mit Kulisse aus (Stand L3: Wand ins Leere).
## 3. Landmarken nur auf gesperrten Feldern (walkable = false, Blocker-Objekt), nicht auf geschuetzten Feldern (Gebaeude, Pads, Strassen,
##    Rampen, Marken, Requisiten/Vorkommen/Furche, Wracks), unabhaengig nachgerechnet; mindestens drei; Sicht/Deckung der Felder unveraendert
##    (die Kartendaten werden nicht angefasst: Pruefsumme ueber walkable/blocks_los/cover_value/height vorher = nachher).
## 4. Ferne Felsen im Ring (Abstand 16 bis 56 Felder vom Kartenrand), Staub-Shader auf allen Kulissen-Felsen.
## 5. Dreiecke ganze Karte (Uebersicht) plus Ring plus Landmarken/Felsen <= 1,5 Mio.
## 6. Schalter aus = kein Ring, keine Landmarken (Feld ohne Kulisse; Ansicht mit Landschaft aus; Ansicht mit SB_L4_KULISSE=0).
## 7. Ansicht (Ground_Mission02_128x128, Landschaft an): Kulisse da, Ring in Scheiben fertig, Dunst im Material an, Nebel des Krieges (L4n): Kulisse bleibt sichtbar, Ring und Landmarken im Nebelton.
## Ausgabe: LANDSCAPE_KULISSE passed=N failed=M
const FIELD = preload("res://scripts/terrain/landscape_height_field.gd")
const RING = preload("res://scripts/terrain/landscape_ring.gd")
const KULISSE = preload("res://scripts/terrain/landscape_kulisse.gd")
const MESH = preload("res://scripts/terrain/landscape_chunk_mesh.gd")
const HEX = preload("res://scripts/terrain/hex_grid.gd")
const TILE = preload("res://scripts/terrain/terrain_tile_data.gd")
const VIEW = preload("res://scripts/terrain/terrain_map_3d_view.gd")
const MAP := "res://maps/satellite_crash_site.json"
const SMALL_MAP := "res://maps/Ground_Mission02_128x128.json"
const ROW := 0.8660254037844386
const BUDGET := 1500000

var _passed := 0
var _failed := 0


func _init() -> void:
	create_timer(1500.0).timeout.connect(func() -> void:
		print("LANDSCAPE_KULISSE_TIMEOUT")
		quit(2))
	call_deferred("_run")


func _check(ok: bool, text: String) -> bool:
	if ok:
		_passed += 1
		print("PASS ", text)
	else:
		_failed += 1
		print("FAIL ", text)
	return ok


func _make_field(map):
	var field = FIELD.new()
	field.configure(Array(map.get_tiles()), float(map.get_regional_height_step()), 1.0, {}, String(map.get_map_name()))
	return field


func _make_ring(field):
	var ring = RING.new()
	ring.configure(field)
	return ring


func _tile_digest(map) -> String:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	for tile in map.get_tiles():
		ctx.update(("%d,%d,%s,%d,%d,%d,%s;" % [tile.grid_position.x, tile.grid_position.y, str(tile.walkable), int(tile.height_level), int(tile.cover_value), int(tile.ramp_direction), str(tile.blocks_los)]).to_utf8_buffer())
	return ctx.finish().hex_encode()


## Randpunkte (Ebenen-Koordinaten) rund um das Kartenrechteck, jeweils (innen, aussen) im Abstand dist.
func _border_pairs(rect: Rect2, count: int, dist: float) -> Array:
	var pairs: Array = []
	var peri := 2.0 * (rect.size.x + rect.size.y)
	for i in range(count):
		var t := peri * float(i) / float(count)
		var inside := Vector2.ZERO
		var outside := Vector2.ZERO
		if t < rect.size.x:
			inside = Vector2(rect.position.x + t, rect.position.y + dist)
			outside = Vector2(rect.position.x + t, rect.position.y - dist)
		elif t < rect.size.x + rect.size.y:
			var u := t - rect.size.x
			inside = Vector2(rect.end.x - dist, rect.position.y + u)
			outside = Vector2(rect.end.x + dist, rect.position.y + u)
		elif t < 2.0 * rect.size.x + rect.size.y:
			var u := t - rect.size.x - rect.size.y
			inside = Vector2(rect.end.x - u, rect.end.y - dist)
			outside = Vector2(rect.end.x - u, rect.end.y + dist)
		else:
			var u := t - 2.0 * rect.size.x - rect.size.y
			inside = Vector2(rect.position.x + dist, rect.end.y - u)
			outside = Vector2(rect.position.x - dist, rect.end.y - u)
		pairs.append([inside, outside])
	return pairs


func _run() -> void:
	OS.set_environment("SB_L4_KULISSE", "1")
	var map = load("res://scripts/terrain/terrain_map_data.gd").load_from_file(MAP)
	if not _check(map != null, "Satelliten-Karte laedt"):
		quit(1)
		return
	var digest_before := _tile_digest(map)
	var step: float = float(map.get_regional_height_step())
	var t0 := Time.get_ticks_usec()
	var field = _make_field(map)
	print("INFO feld_bake_ms=%.0f ext_on=%s rect=%s" % [float(Time.get_ticks_usec() - t0) / 1000.0, str(field.ext_on), str(field.plane_rect)])
	_check(field.ext_on, "Kulisse an: Feld laeuft ueber den Kartenrand weiter (ext_on)")
	var ring = _make_ring(field)
	_check(ring.enabled and ring.block_keys.size() > 50, "Ring hat Bloecke (%d)" % ring.block_keys.size())
	print("INFO ring_vorbereitung_ms=%.0f bloecke=%d" % [float(ring.prepare_usec) / 1000.0, ring.block_keys.size()])

	# ---- 1. deterministisch
	var field2 = _make_field(map)
	var ring2 = _make_ring(field2)
	var same_blocks: bool = ring.block_keys == ring2.block_keys
	_check(same_blocks, "Ring: Blockliste gleich bei zweitem Durchlauf")
	var rect: Rect2 = field.plane_rect
	var diffs := 0
	for i in range(400):
		var px := rect.position.x - 70.0 + float((i * 7919) % 1000) / 1000.0 * (rect.size.x + 140.0)
		var pz := rect.position.y - 70.0 + float((i * 104729) % 1000) / 1000.0 * (rect.size.y + 140.0)
		if not is_equal_approx(ring.height_at(px, pz), ring2.height_at(px, pz)):
			diffs += 1
	_check(diffs == 0, "Ring: 400 Hoehenproben gleich (Abweichungen %d)" % diffs)
	var plan_a: Dictionary = KULISSE.plan_landmarks(map, 1.0)
	var plan_b: Dictionary = KULISSE.plan_landmarks(map, 1.0)
	_check(JSON.stringify(plan_a["landmarks"]) == JSON.stringify(plan_b["landmarks"]), "Landmarken-Plan gleich bei zweitem Durchlauf")
	var rocks_a: Array = KULISSE.plan_ring_rocks(rect, int(field.map_seed))
	var rocks_b: Array = KULISSE.plan_ring_rocks(rect, int(field2.map_seed))
	_check(JSON.stringify(rocks_a) == JSON.stringify(rocks_b) and rocks_a.size() > 0, "Ferne Felsen: Plan gleich (%d Stueck)" % rocks_a.size())
	var mesh_a = ring.build_block(ring.block_keys[0], null)
	var mesh_b = ring2.build_block(ring2.block_keys[0], null)
	var va: PackedVector3Array = (mesh_a.mesh as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var vb: PackedVector3Array = (mesh_b.mesh as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	_check(va == vb and va.size() > 0, "Ring: erstes Block-Netz gleich (%d Punkte)" % va.size())

	# ---- 2. Stetigkeit am Kartenrand
	var worst_on := 0.0
	var sum_on := 0.0
	var jumps: Array = []
	var pairs := _border_pairs(rect, 600, 0.3)
	for pair in pairs:
		var inside: Vector2 = pair[0]
		var outside: Vector2 = pair[1]
		var h_in: float = field.height_at(inside.x, inside.y)
		var h_out: float = ring.height_at(outside.x, outside.y)
		var jump := absf(h_in - h_out)
		jumps.append(jump)
		worst_on = maxf(worst_on, jump)
		sum_on += jump
	jumps.sort()
	var p95: float = jumps[int(float(jumps.size()) * 0.95)]
	print("INFO rand_sprung_an max=%.3f p95=%.3f mittel=%.3f (Welteinheiten, innen/aussen 0,3 Felder)" % [worst_on, p95, sum_on / float(pairs.size())])
	# Die Hochflaechen-Kanten, die am Rand enden, laufen als Wand der Karte selbst bis an den Rand; nur dort (wenige Randpunkte
	# neben einer Stufe) weichen innen und aussen im Abstand 0,3 voneinander ab.
	_check(p95 <= 0.30 and sum_on / float(pairs.size()) <= 0.12, "Kartenrand ohne Wand: Sprung innen/aussen p95 %.3f <= 0,30, Mittel %.3f <= 0,12 (eine Stufe = %.2f)" % [p95, sum_on / float(pairs.size()), step])
	# entlang einer Linie nach aussen: keine Stufe (Hoehenunterschied je halbem Feld)
	var worst_step := 0.0
	var steps_all: Array = []
	for pair in pairs:
		var inside2: Vector2 = pair[0]
		var outside2: Vector2 = pair[1]
		var dir := (outside2 - inside2).normalized()
		var prev: float = ring.height_at(outside2.x, outside2.y)
		for k in range(1, 16):
			var p: Vector2 = outside2 + dir * (0.5 * float(k))
			var h: float = ring.height_at(p.x, p.y)
			worst_step = maxf(worst_step, absf(h - prev))
			steps_all.append(absf(h - prev))
			prev = h
	steps_all.sort()
	var step_p99: float = steps_all[int(float(steps_all.size()) * 0.99)]
	print("INFO ring_stufe_je_halbes_feld max=%.3f p99=%.3f" % [worst_step, step_p99])
	_check(step_p99 <= 0.60, "Ring: keine Wand nach aussen, Hoehenschritt je 0,5 Felder p99 %.3f <= 0,60 (Maximum %.3f)" % [step_p99, worst_step])
	# Vergleich: Kulisse aus (L3-Stand) hat die Wand
	OS.set_environment("SB_L4_KULISSE", "0")
	var field_off = _make_field(map)
	OS.set_environment("SB_L4_KULISSE", "1")
	var worst_off := 0.0
	for pair in pairs:
		var inside3: Vector2 = pair[0]
		var outside3: Vector2 = pair[1]
		worst_off = maxf(worst_off, absf(field_off.height_at(inside3.x, inside3.y) - field_off.height_at(outside3.x, outside3.y)))
	print("INFO rand_sprung_aus max=%.3f (Stand L3, Wand ins Leere)" % worst_off)
	_check(worst_off > 1.0, "Vergleich: ohne Kulisse faellt der Rand als Wand ab (Sprung %.3f > 1,0)" % worst_off)
	# Innenhoehen unveraendert (Kernkreis exakt wie ohne Kulisse) an 300 Feldmitten
	var inner_diff := 0.0
	var tiles: Array = map.get_tiles()
	for i in range(300):
		var tile = tiles[(i * 4391) % tiles.size()]
		if not bool(tile.walkable):
			continue
		var plane: Vector2 = HEX.axial_to_plane(Vector2(tile.grid_position))
		inner_diff = maxf(inner_diff, absf(field.height_at(plane.x, plane.y) - field_off.height_at(plane.x, plane.y)))
	_check(inner_diff < 0.0005, "Karteninneres unveraendert: Feldmitten mit/ohne Kulisse gleich (Abweichung %.5f)" % inner_diff)

	# ---- 3. Landmarken
	var landmarks: Array = plan_a["landmarks"]
	print("INFO landmarken=%d kandidaten=%d cluster=%d geschuetzt=%d verdeckt=%d" % [landmarks.size(), int(plan_a["candidates"]), int(plan_a["clusters"]), int(plan_a["protected"]), Dictionary(plan_a["hidden_cells"]).size()])
	_check(landmarks.size() >= 3, "mindestens drei Landmarken auf der Karte (%d)" % landmarks.size())
	var bad_locked := 0
	var bad_protect := 0
	var types := {}
	var protect: Dictionary = {}
	var protect_cells: Array = []
	var pp: Dictionary = map.get_place_presentation()
	for tile in tiles:
		var oid := String(tile.object_type_id)
		if (oid != "" and oid != KULISSE.BLOCKER) or String(tile.surface_type) == "road" or TILE.is_explicit_ramp(tile) or int(tile.ramp_direction) >= 0:
			protect_cells.append(tile.grid_position)
	for lm: Dictionary in landmarks:
		types[String(lm["type"])] = true
		for cell: Vector2i in lm["cells"]:
			var tile = map.get_tile_at_grid(cell)
			if tile == null or bool(tile.walkable) or String(tile.object_type_id) != KULISSE.BLOCKER:
				bad_locked += 1
		var centre: Vector2i = lm["cell"]
		var plane: Vector2 = lm["plane"]
		var too_close := false
		for pc: Vector2i in protect_cells:
			if absi(pc.x - centre.x) <= 3 and absi(pc.y - centre.y) <= 3 and HEX.distance(pc, centre) <= 2:
				too_close = true
				break
		for pad in Array(pp.get("pads", [])):
			var pc2 := Vector2(pad["center"][0], pad["center"][1])
			if absf(plane.x - pc2.x) <= float(pad["size"][0]) * 0.5 + 2.0 and absf(plane.y - pc2.y) <= float(pad["size"][1]) * 0.5 + 2.0:
				too_close = true
		for structure in Array(pp.get("structures", [])):
			var sc := Vector2(structure["center"][0], structure["center"][1])
			if absf(plane.x - sc.x) <= float(structure["size"][0]) * 0.5 + 2.0 and absf(plane.y - sc.y) <= float(structure["size"][2]) * 0.5 + 2.0:
				too_close = true
		for prop in Array(pp.get("props", [])):
			if plane.distance_to(Vector2(prop["center"][0], prop["center"][1])) < 2.5:
				too_close = true
		var origin: Vector2 = map.get_grid_origin()
		var ts: Dictionary = map.get_tile_size()
		for id in map.get_marker_ids():
			var world: Vector2 = map.get_marker_position(String(id))
			var dx := (world.x - origin.x) / float(ts["half_width"])
			var dy := (world.y - origin.y) / float(ts["half_height"])
			if plane.distance_to(Vector2((dy + dx) * 0.5, (dy - dx) * 0.5)) < 2.5:
				too_close = true
		if too_close:
			bad_protect += 1
	_check(bad_locked == 0, "Landmarken nur auf gesperrten Feldern mit Blocker (Verstoesse %d)" % bad_locked)
	_check(bad_protect == 0, "Landmarken nicht auf/neben Gebaeuden, Pads, Strassen, Rampen, Marken, Requisiten, Wracks (Verstoesse %d)" % bad_protect)
	_check(types.size() >= 2, "Landmarken: mehrere Arten (%s)" % str(types.keys()))
	_check(_tile_digest(map) == digest_before, "Kartendaten unveraendert (Begehbarkeit, Sicht, Deckung, Hoehe, Rampen)")
	# Sicht: die Blocker-Felder behalten blocks_los/cover; die Plan-Abfrage schreibt nichts (Pruefsumme oben). Bericht-Zahl:
	var los_cells := 0
	for lm: Dictionary in landmarks:
		for cell: Vector2i in lm["cells"]:
			var t2 = map.get_tile_at_grid(cell)
			if t2 != null and bool(t2.blocks_los):
				los_cells += 1
	print("INFO landmarkenfelder_mit_sichtsperre=%d (unveraendert, schon vorher gesperrt)" % los_cells)

	# ---- 4. ferne Felsen
	var far_bad := 0
	for rock: Dictionary in rocks_a:
		var d: float = ring.distance_to_rect(Vector2(rock["plane"]).x, Vector2(rock["plane"]).y)
		if d < KULISSE.RING_MIN - 0.01 or d > KULISSE.RING_MAX + 0.01:
			far_bad += 1
	_check(far_bad == 0, "Ferne Felsen alle im Ring (Abstand %d bis %d Felder, Verstoesse %d)" % [int(KULISSE.RING_MIN), int(KULISSE.RING_MAX), far_bad])
	var holder := Node3D.new()
	root.add_child(holder)
	var prof = load("res://scripts/terrain/frontier_art_profile.gd").new()
	var entries: Array = landmarks.duplicate()
	entries.append_array(rocks_a)
	var built: Dictionary = KULISSE.build_nodes(holder, entries, func(p: Vector2) -> float: return field.height_at(p.x, p.y), 1.0, prof)
	print("INFO modelle gesetzt=%d fehlend=%s dust_flaechen=%d dreiecke=%d" % [int(built["placed"]), str(built["missing"]), int(built["dust_surfaces"]), int(built["triangles"])])
	_check(int(built["placed"]) == entries.size() and Array(built["missing"]).is_empty(), "alle Kulissen-Modelle laden (%d von %d)" % [int(built["placed"]), entries.size()])
	var surfaces := 0
	var dust_surfaces := 0
	var haze_set := 0
	var far_meshes := 0
	var DUST = load("res://scripts/terrain/frontier_model_dust.gd")
	for mi in holder.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		for s in m.mesh.get_surface_count():
			surfaces += 1
			if DUST.is_dust_material(m.get_active_material(s)):
				dust_surfaces += 1
		if _owner_is_ring(m, holder):
			far_meshes += 1
			if float(m.get_instance_shader_parameter("l4_haze")) > 0.0:
				haze_set += 1
	_check(surfaces > 0 and dust_surfaces == surfaces, "Staub-Shader auf allen Felsmodellen der Kulisse (%d von %d Flaechen)" % [dust_surfaces, surfaces])
	_check(far_meshes > 0 and haze_set == far_meshes, "ferne Felsen im Dunst (Instanz-Dunst gesetzt: %d von %d Netzen)" % [haze_set, far_meshes])
	holder.queue_free()

	# ---- 5. Dreiecke
	var chunks := {}
	for tile in tiles:
		chunks[FIELD.chunk_of_cell(tile.grid_position)] = true
	var t1 := Time.get_ticks_usec()
	var overview: Dictionary = MESH.build_overview(field, chunks.keys(), null)
	var overview_ms := float(Time.get_ticks_usec() - t1) / 1000.0
	var ring_tri := 0
	var t2u := Time.get_ticks_usec()
	var ring3 = _make_ring(field)
	while ring3.pending() > 0:
		ring3.build_next(null)
	ring_tri = ring3.triangles
	var ring_ms := float(Time.get_ticks_usec() - t2u) / 1000.0
	var total: int = int(overview["triangles"]) + ring_tri + int(built["triangles"])
	print("INFO dreiecke uebersicht=%d (%.0f ms) ring=%d (%.0f ms, %d Bloecke) modelle=%d summe=%d grenze=%d" % [int(overview["triangles"]), overview_ms, ring_tri, ring_ms, ring3.block_keys.size(), int(built["triangles"]), total, BUDGET])
	_check(total <= BUDGET, "Dreiecke ganze Karte inkl. Ring und Kulisse %d <= %d" % [total, BUDGET])
	_check(ring_tri > 0, "Ring hat Dreiecke (%d)" % ring_tri)

	# ---- 6. Schalter aus (Feld)
	_check(not field_off.ext_on, "Kulisse aus: Feld ohne Randverlaengerung")
	OS.set_environment("SB_L4_KULISSE", "0")
	var ring_off = _make_ring(field_off)
	_check(not ring_off.enabled and ring_off.block_keys.is_empty(), "Kulisse aus: kein Ring")
	_check(not KULISSE.is_enabled(), "Kulisse aus: Landmarken-Modul meldet aus")
	OS.set_environment("SB_L4_KULISSE", "1")

	# ---- 7. Ansicht
	var small = load("res://scripts/terrain/terrain_map_data.gd").load_from_file(SMALL_MAP)
	if _check(small != null, "kleine Karte laedt"):
		await _view_checks(small)

	print("LANDSCAPE_KULISSE passed=%d failed=%d" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _owner_is_ring(node: Node, top: Node) -> bool:
	var cur: Node = node
	while cur != null and cur != top:
		if String(cur.name).begins_with("Ring_"):
			return true
		cur = cur.get_parent()
	return false


## Paket L4n: Nebelanteil (Instanz-Parameter l4n_fog) der Landmarke auf dem Feld cell; -1 = nicht gefunden.
func _lm_fog(holder: Node, cell: Vector2i) -> float:
	if holder == null:
		return -1.0
	for node in holder.get_children():
		if node.has_meta("kulisse_cell") and Vector2i(node.get_meta("kulisse_cell")) == cell:
			for mesh_node in node.find_children("*", "MeshInstance3D", true, false):
				return float((mesh_node as MeshInstance3D).get_instance_shader_parameter("l4n_fog"))
	return -1.0


## Paket L4n: kleinster und groesster Nebelanteil der fernen Felsen (x = klein, y = gross); (-1, -1) = keine.
func _rock_fog_range(holder: Node) -> Vector2:
	var lo := 2.0
	var hi := -1.0
	if holder == null:
		return Vector2(-1.0, -1.0)
	for node in holder.get_children():
		if node.has_meta("kulisse_dist"):
			for mesh_node in node.find_children("*", "MeshInstance3D", true, false):
				var f := float((mesh_node as MeshInstance3D).get_instance_shader_parameter("l4n_fog"))
				lo = minf(lo, f)
				hi = maxf(hi, f)
	return Vector2(lo, hi) if hi >= 0.0 else Vector2(-1.0, -1.0)


func _make_view(map) -> Node:
	var view = VIEW.new()
	root.add_child(view)
	if view.has_method("set_mission_atmosphere_enabled"):
		view.set_mission_atmosphere_enabled(true)
	view.configure_from_map(map)
	for i in 10:
		await process_frame
	return view


func _view_checks(map) -> void:
	# an
	OS.set_environment("SB_L4_KULISSE", "1")
	FIELD.set_enabled(true)
	var view = await _make_view(map)
	var guard := 0
	while guard < 1500:
		var snap: Dictionary = view.call("get_kulisse_debug_snapshot")
		if bool(snap.get("active", false)) and int(snap.get("ring_pending", 1)) == 0 and bool(snap.get("nodes_built", false)):
			break
		await process_frame
		guard += 1
	var snap2: Dictionary = view.call("get_kulisse_debug_snapshot")
	print("INFO ansicht_an ", JSON.stringify({"active": snap2.get("active"), "visible": snap2.get("visible"), "ring": snap2.get("ring"), "landmarks": snap2.get("landmarks"), "ring_rocks": snap2.get("ring_rocks"), "placed": snap2.get("placed")}))
	_check(bool(snap2.get("active", false)) and bool(snap2.get("visible", false)), "Ansicht (Landschaft an): Kulisse da und sichtbar")
	_check(int(snap2.get("ring_pending", 1)) == 0 and int(Dictionary(snap2.get("ring", {})).get("built", 0)) > 0, "Ansicht: Ring in Scheiben fertig (%d Bloecke)" % int(Dictionary(snap2.get("ring", {})).get("built", 0)))
	var field = view.call("get_landscape_height_field")
	_check(field != null and bool(field.ext_on), "Ansicht: Hoehenfeld mit Randverlaengerung")
	var material: ShaderMaterial = view.call("_landscape_material")
	_check(material != null and float(material.get_shader_parameter("l4_haze_strength")) > 0.0, "Ansicht: Dunst im Bodenmaterial an")
	var kulisse_node: Node = view.get("_world_root").get_node_or_null("LandscapeKulisse")
	_check(kulisse_node != null and kulisse_node.get_child_count() > 1, "Ansicht: Knoten LandscapeKulisse mit Bloecken")
	# Ringblock und Hoehe: Ringnetz nirgends hoeher als hoechste Karte + 6 Einheiten (nichts verdeckt die Karte)
	var worst_y := -1.0e9
	for block in kulisse_node.get_children():
		if block is MeshInstance3D and (block as MeshInstance3D).mesh != null:
			var aabb: AABB = (block as MeshInstance3D).mesh.get_aabb()
			worst_y = maxf(worst_y, aabb.end.y)
	_check(worst_y < float(field.max_level) * float(field.height_step) + 6.0, "Ansicht: Ring bleibt unter der hoechsten Karte + 6 (%.2f)" % worst_y)
	# Paket L4n: Nebel des Krieges laesst die Kulisse sichtbar, aber im Nebelton (Ring "nie gesehen", Landmarke wie ihr Feld)
	var snap_plan: Dictionary = view.call("get_kulisse_debug_snapshot")
	var lm_cell := Vector2i.ZERO
	var plan_lm: Array = Array(snap_plan.get("plan_landmarks", []))
	if not plan_lm.is_empty():
		lm_cell = Vector2i(Dictionary(plan_lm[0])["cell"])
	var lm_id := "tile_%d_%d" % [lm_cell.x, lm_cell.y]
	var holder: Node = kulisse_node.get_node_or_null("Modelle")
	var rev := 0
	# aus: kein Nebelton
	_check(is_zero_approx(float(material.get_shader_parameter("l4n_fog_strength"))), "Nebel L4n: ohne Nebel Staerke 0 im Bodenmaterial")
	_check(is_zero_approx(_lm_fog(holder, lm_cell)), "Nebel L4n: ohne Nebel Landmarke ohne Nebelton")
	# blackout, nichts sichtbar: Ring schwarz, Landmarke schwarz, ferne Felsen im Nebel
	rev += 1
	view.call("set_fog_of_war_state", {"mode": "unexplored_blackout", "team_id": "l4", "visible_tile_ids": PackedStringArray(), "explored_tile_ids": PackedStringArray(), "visibility_revision": rev})
	for i in 10:
		await process_frame
	var snap3: Dictionary = view.call("get_kulisse_debug_snapshot")
	_check(bool(snap3.get("visible", false)), "Nebel L4n: mit Nebel des Krieges bleibt die Kulisse sichtbar")
	_check(float(material.get_shader_parameter("l4n_fog_strength")) >= 0.99, "Nebel L4n: Unerforscht: Ring im Nebelton (Staerke %.2f)" % float(material.get_shader_parameter("l4n_fog_strength")))
	_check(absf(_lm_fog(holder, lm_cell) - 1.0) < 0.001, "Nebel L4n: Unerforscht: Landmarke schwarz wie ihr Feld")
	var rock_fog := _rock_fog_range(holder)
	_check(rock_fog.y > 0.7 and rock_fog.x > 0.7, "Nebel L4n: Unerforscht: ferne Felsen im Nebel (%.2f bis %.2f)" % [rock_fog.x, rock_fog.y])
	# blackout, Landmarken-Feld sichtbar: Landmarke normal, Ring bleibt "nie gesehen"
	rev += 1
	view.call("set_fog_of_war_state", {"mode": "unexplored_blackout", "team_id": "l4", "visible_tile_ids": PackedStringArray([lm_id]), "explored_tile_ids": PackedStringArray(), "visibility_revision": rev})
	for i in 10:
		await process_frame
	_check(is_zero_approx(_lm_fog(holder, lm_cell)), "Nebel L4n: Feld sichtbar: Landmarke aufgedeckt (normal)")
	_check(float(material.get_shader_parameter("l4n_fog_strength")) >= 0.99, "Nebel L4n: Feld sichtbar: Ring bleibt im Nebelton")
	# blackout, Feld erkundet: gedaempft wie das Feld
	rev += 1
	view.call("set_fog_of_war_state", {"mode": "unexplored_blackout", "team_id": "l4", "visible_tile_ids": PackedStringArray(), "explored_tile_ids": PackedStringArray([lm_id]), "visibility_revision": rev})
	for i in 10:
		await process_frame
	_check(absf(_lm_fog(holder, lm_cell) - 0.62) < 0.001, "Nebel L4n: Feld erkundet: Landmarke gedaempft (%.2f)" % _lm_fog(holder, lm_cell))
	# bekanntes Gelaende (Standard): leichte Daempfung wie auf der Karte
	rev += 1
	view.call("set_fog_of_war_state", {"mode": "known_terrain", "team_id": "l4", "visible_tile_ids": PackedStringArray(), "explored_tile_ids": PackedStringArray(), "visibility_revision": rev})
	for i in 10:
		await process_frame
	var known_strength := float(material.get_shader_parameter("l4n_fog_strength"))
	_check(known_strength > 0.05 and known_strength < 0.4, "Nebel L4n: Bekanntes Gelaende: Ring leicht gedaempft (%.2f)" % known_strength)
	_check(absf(_lm_fog(holder, lm_cell) - known_strength) < 0.001, "Nebel L4n: Bekanntes Gelaende: Landmarke im selben Ton wie der Ring")
	# wieder aus: alles wie vorher
	rev += 1
	view.call("set_fog_of_war_state", {"mode": "off", "team_id": "l4", "visible_tile_ids": PackedStringArray(), "explored_tile_ids": PackedStringArray(), "visibility_revision": rev})
	for i in 10:
		await process_frame
	_check(is_zero_approx(float(material.get_shader_parameter("l4n_fog_strength"))) and is_zero_approx(_lm_fog(holder, lm_cell)) and is_zero_approx(_rock_fog_range(holder).y), "Nebel L4n: Nebel wieder aus: Ring, Landmarke, ferne Felsen ohne Nebelton")
	view.queue_free()
	for i in 5:
		await process_frame
	# Landschaft aus
	FIELD.set_enabled(false)
	var view_off = await _make_view(map)
	var snap4: Dictionary = view_off.call("get_kulisse_debug_snapshot")
	_check(not bool(snap4.get("active", true)) and view_off.get("_world_root").get_node_or_null("LandscapeKulisse") == null, "Landschaft aus: keine Kulisse in der Ansicht")
	view_off.queue_free()
	for i in 5:
		await process_frame
	# Landschaft an, Kulisse aus
	FIELD.set_enabled(true)
	OS.set_environment("SB_L4_KULISSE", "0")
	var view_k0 = await _make_view(map)
	var snap5: Dictionary = view_k0.call("get_kulisse_debug_snapshot")
	_check(not bool(snap5.get("active", true)) and view_k0.get("_world_root").get_node_or_null("LandscapeKulisse") == null, "Kulisse aus (SB_L4_KULISSE=0): kein Ring, keine Landmarken in der Ansicht")
	var material0: ShaderMaterial = view_k0.call("_landscape_material")
	_check(material0 == null or float(material0.get_shader_parameter("l4_haze_strength")) == 0.0, "Kulisse aus: kein Dunst im Bodenmaterial")
	view_k0.queue_free()
	OS.set_environment("SB_L4_KULISSE", "1")
	for i in 5:
		await process_frame

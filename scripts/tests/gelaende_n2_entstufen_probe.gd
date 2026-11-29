extends SceneTree
## Paket N2.1 (Entstufen als Vorschlag): Erreichbarkeit mit der Spiel-Wegsuche vorher und nachher. Nur lesen, schreibt keine Karte.
## Kopflos: godot_console.exe --headless --path . -s res://scripts/tests/gelaende_n2_entstufen_probe.gd
## Karte vorher: res://maps/satellite_crash_site.json. Karte nachher: Umgebungsvariable SB_N2_KARTE_DATEI (Vorgabe
## C:/dev/SternenBuergerchen-builds/gelaende-2026-11-29/n2/vorschlag/satellite_crash_site_entstuft.json).
## Wegsuche: TerrainRegistry.get_legal_hex_neighbors (die Nachbarregel, die TerrainPathfinder/HPA im Spiel nutzt, beide Richtungen
## ueber TerrainTileData.allows_registry_step), Breitensuche vom Landeplatz (Marker spawn_alpha).
## Ausgabe: Zeilen "PROBE ..." und am Ende N2_ENTSTUF_DONE (Fehler: N2_ENTSTUF_FAIL). Optional SB_N2_OUT: verloren.csv.
const REGISTRY = preload("res://scripts/terrain/terrain_registry.gd")
const MAPDATA = preload("res://scripts/terrain/terrain_map_data.gd")
const TILE = preload("res://scripts/terrain/terrain_tile_data.gd")
const HEX = preload("res://scripts/terrain/hex_grid.gd")
const ORIGINAL := "res://maps/satellite_crash_site.json"
const KOPIE := "C:/dev/SternenBuergerchen-builds/gelaende-2026-11-29/n2/vorschlag/satellite_crash_site_entstuft.json"


func _init() -> void:
	create_timer(900.0).timeout.connect(func() -> void:
		print("N2_ENTSTUF_TIMEOUT")
		quit(2))
	call_deferred("_run")


func _registry(map) -> Node:
	var reg: Node = REGISTRY.new()
	var size: Dictionary = map.get_tile_size()
	reg.call("configure_iso_grid", map.get_grid_origin(), float(size.get("half_width", 64.0)), float(size.get("half_height", 32.0)), map.get_grid_topology())
	for t in map.get_tiles():
		reg.call("register_tile", t)
	return reg


func _world_to_cell(map, world: Vector2) -> Vector2i:
	var o: Vector2 = map.get_grid_origin()
	var a := (world.x - o.x) / 64.0
	var b := (world.y - o.y) / 32.0
	return HEX.round_axial(HEX.plane_to_axial(Vector2((a + b) * 0.5, (b - a) * 0.5)))


func _reach(reg: Node, start: Vector2i) -> Dictionary:
	var seen := {start: true}
	var queue: Array = [start]
	var head := 0
	while head < queue.size():
		var cur: Vector2i = queue[head]
		head += 1
		for n in reg.call("get_legal_hex_neighbors", cur):
			if not seen.has(n):
				seen[n] = true
				queue.append(n)
	return seen


func _ramp_ends(map, reg: Node) -> Dictionary:
	# Jede Rampe: beide Enden (R+d, R-d) gibt es, sind begehbar, und der Schritt Rampe <-> Ende ist in beiden Richtungen erlaubt.
	var total := 0
	var bad := 0
	for t in map.get_tiles():
		if not TILE.is_explicit_ramp(t):
			continue
		total += 1
		var ok := true
		for sgn in [1, -1]:
			var e = map.get_tile_at_grid(t.grid_position + HEX.DIRECTIONS[t.ramp_direction] * sgn)
			if e == null or not bool(e.walkable) or not TILE.allows_registry_step(t, e, true, true) or not TILE.allows_registry_step(e, t, true, true):
				ok = false
		if not ok:
			bad += 1
	return {"gesamt": total, "schlecht": bad}


func _run() -> void:
	var path_new := OS.get_environment("SB_N2_KARTE_DATEI").strip_edges()
	if path_new == "":
		path_new = KOPIE
	var m0 = MAPDATA.load_from_file(ORIGINAL)
	var m1 = MAPDATA.load_from_file(path_new)
	if m0 == null or m1 == null or m0.get_tiles().size() == 0 or m1.get_tiles().size() != m0.get_tiles().size():
		print("N2_ENTSTUF_FAIL karte ", path_new)
		quit(1)
		return
	var land: Vector2i = _world_to_cell(m0, m0.get_marker_position("spawn_alpha"))
	print("PROBE landeplatz=", land, " felder=", m0.get_tiles().size())
	var changed := {}
	var up := 0
	var down := 0
	for t in m1.get_tiles():
		var o = m0.get_tile_at_grid(t.grid_position)
		if o == null:
			print("N2_ENTSTUF_FAIL feld fehlt ", t.grid_position)
			quit(1)
			return
		if int(o.height_level) != int(t.height_level):
			changed[t.grid_position] = true
			if int(t.height_level) > int(o.height_level):
				up += 1
			else:
				down += 1
		elif bool(o.walkable) != bool(t.walkable) or int(o.ramp_direction) != int(t.ramp_direction) or String(o.object_type_id) != String(t.object_type_id) or String(o.surface_type) != String(t.surface_type):
			print("N2_ENTSTUF_FAIL anderes Merkmal geaendert ", t.grid_position)
			quit(1)
			return
	print("PROBE geaendert=%d gehoben=%d gesenkt=%d" % [changed.size(), up, down])
	var r0: Node = _registry(m0)
	var r1: Node = _registry(m1)
	var t0 := Time.get_ticks_msec()
	var s0: Dictionary = _reach(r0, land)
	var s1: Dictionary = _reach(r1, land)
	print("PROBE suche_ms=", Time.get_ticks_msec() - t0)
	var lost: Array = []
	var lost_changed := 0
	for c in s0:
		if not s1.has(c):
			if changed.has(c):
				lost_changed += 1
			else:
				lost.append(c)
	var gained := 0
	for c in s1:
		if not s0.has(c):
			gained += 1
	print("PROBE erreichbar vorher=%d nachher=%d neu=%d verloren_ungeaenderte=%d verloren_geaenderte=%d" % [s0.size(), s1.size(), gained, lost.size(), lost_changed])
	# Marken, Vorkommen: bleiben erreichbar?
	var marks_bad := 0
	for id in m0.get_marker_ids():
		var cell: Vector2i = _world_to_cell(m0, m0.get_marker_position(id))
		var a: bool = s0.has(cell)
		var b: bool = s1.has(cell)
		print("PROBE marke ", id, " zelle=", cell, " vorher=", a, " nachher=", b, " geaendert=", changed.has(cell))
		if a and not b:
			marks_bad += 1
	var ramps0: Dictionary = _ramp_ends(m0, r0)
	var ramps1: Dictionary = _ramp_ends(m1, r1)
	print("PROBE rampen vorher=", ramps0, " nachher=", ramps1)
	var out := OS.get_environment("SB_N2_OUT").strip_edges()
	if out != "":
		DirAccess.make_dir_recursive_absolute(out)
		var f := FileAccess.open("%s/verloren_probe.csv" % out, FileAccess.WRITE)
		f.store_line("q,r")
		for c in lost:
			f.store_line("%d,%d" % [c.x, c.y])
		f.close()
	var ok: bool = lost.is_empty() and marks_bad == 0 and int(ramps1["schlecht"]) == 0 and int(ramps1["gesamt"]) == int(ramps0["gesamt"])
	print("N2_ENTSTUF_ERGEBNIS ", "OK" if ok else "FEHLER")
	print("N2_ENTSTUF_DONE")
	quit(0 if ok else 1)

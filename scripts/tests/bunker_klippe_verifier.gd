extends SceneTree
## Bunker P1 (06.12.2026, docs/tasks/BUNKER_P1_WINDBRUCH_GELAENDE_2026_12_06.md): Klippenbunker auf Windbruch.
## Echte Karte, Registry wie im Einsatz (outpost_structure_blocking -> gebaeude_innenraum), Bunkerszene und Dachschalter.
##  1. Karte: Bunkerfelder = cells() des Eintrags, alle auf Vorplatzstufe, Deckrand gesperrt auf dem Plateau
##  2. Registry: Innenraum offen, Wand und (door_locked) Tuer zu fuer Weg und Sicht; kein Schritt vom Plateau hinein
##  3. Weg: verschlossen kein Weg vom Vorplatz hinein; Pruefvariante ohne door_locked fuehrt hinein, Sicht durch die Tuer
##  4. Dach: eigene Figur im Grundriss blendet "Dach" aus, Feind nicht, Verlassen blendet wieder ein; Decke deckt die Felder
const INNENRAUM: GDScript = preload("res://scripts/terrain/gebaeude_innenraum.gd")
const BLOCKING: GDScript = preload("res://scripts/terrain/outpost_structure_blocking.gd")
const REGISTRY: GDScript = preload("res://scripts/terrain/terrain_registry.gd")
const MAP_DATA: GDScript = preload("res://scripts/terrain/terrain_map_data.gd")
const LOS_SYSTEM: GDScript = preload("res://scripts/core/los_system.gd")
const HEX: GDScript = preload("res://scripts/terrain/hex_grid.gd")
const DACH: GDScript = preload("res://scripts/terrain/gebaeude_dach.gd")
const FIELD_SCALE: GDScript = preload("res://scripts/terrain/field_asset_scale.gd")
const PATH := "res://maps/windbruch_outpost.json"
const MODEL := "res://scenes/terrain/bunker/bunker_klippe_v1.tscn"
const APRON := Vector2i(60, 22)
const DOOR := Vector2i(61, 21)
const APRON_LEVEL := 0
const DECK_LEVEL := 4

var _passed := 0
var _failed := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, label: String) -> void:
	if ok:
		_passed += 1
		print("PASS: ", label)
	else:
		_failed += 1
		print("FAIL: ", label)


func _registry(map_data) -> Node:
	var registry = REGISTRY.new()
	var size: Dictionary = map_data.call("get_tile_size")
	registry.call("configure_iso_grid", map_data.call("get_grid_origin"), float(size.get("half_width", 64.0)), float(size.get("half_height", 32.0)), String(map_data.call("get_grid_topology")))
	for tile in map_data.call("get_tiles"):
		registry.call("register_tile", tile)
	return registry


func _reach(registry, start: Vector2i) -> Dictionary:
	var seen: Dictionary = {start: true}
	var queue: Array[Vector2i] = [start]
	var head := 0
	while head < queue.size():
		var cell: Vector2i = queue[head]
		head += 1
		for next in registry.call("get_legal_hex_neighbors", cell):
			if not seen.has(next):
				seen[next] = true
				queue.append(next)
	return seen


func _bunker(map_data) -> Dictionary:
	for building in INNENRAUM.buildings(map_data.call("get_place_presentation")):
		if String(Dictionary(building.entry).get("model", "")) == MODEL:
			return building
	return {}


## Huelle aller Meshes unter node im Rahmen von frame (Szene in Metern).
func _mesh_box(node: Node, frame: Node3D) -> AABB:
	var box := AABB()
	var first := true
	if node == null:
		return box
	var stack: Array = [node]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		stack.append_array(n.get_children())
		if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
			var mi := n as MeshInstance3D
			var to_frame: Transform3D = frame.global_transform.affine_inverse() * mi.global_transform
			var b: AABB = to_frame * mi.mesh.get_aabb()
			box = b if first else box.merge(b)
			first = false
	return box


## Dreiecke der Meshes unter node, die die Strecke a-b (Rahmen frame) schneiden.
func _mesh_hits(node: Node, frame: Node3D, a: Vector3, b: Vector3) -> int:
	var hits := 0
	if node == null:
		return -1
	var stack: Array = [node]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		stack.append_array(n.get_children())
		if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
			var mi := n as MeshInstance3D
			var to_frame: Transform3D = frame.global_transform.affine_inverse() * mi.global_transform
			var faces: PackedVector3Array = mi.mesh.get_faces()
			for i in range(0, faces.size(), 3):
				var hit: Variant = Geometry3D.segment_intersects_triangle(a, b, to_frame * faces[i], to_frame * faces[i + 1], to_frame * faces[i + 2])
				if hit != null:
					hits += 1
	return hits


func _run() -> void:
	var map_data = MAP_DATA.load_from_file(PATH)
	_check(map_data != null, "Windbruch geladen")
	if map_data == null:
		quit(1)
		return
	var props: Array = Array(Dictionary(map_data.call("get_place_presentation")).get("props", [])).filter(func(p: Dictionary) -> bool: return String(p.get("path", "")) == MODEL)
	_check(props.size() == 1 and String(props[0].get("bunker_site_id", "")) == "bunker_01", "genau ein Bunkerrequisit bunker_01 (%d)" % props.size())
	# Altes Kulissenmodell entfernt (zwei Bunkertueren 9 Felder auseinander verwirren); seine 18 Felder sind frei
	var old_set: Array = Array(Dictionary(map_data.call("get_place_presentation")).get("props", [])).filter(func(p: Dictionary) -> bool: return String(p.get("path", "")).ends_with("/wb_bunker_entrance.glb"))
	var freed: Array = []
	for q in range(48, 54):
		for r in range(22, 26):
			var t = map_data.call("get_tile_at_grid", Vector2i(q, r))
			if t != null and int(t.height_level) == 2 and bool(t.walkable) and String(t.object_type_id).is_empty():
				freed.append(Vector2i(q, r))
	_check(old_set.is_empty() and freed.size() >= 18, "Kulisse wb_bunker_entrance entfernt, Felder frei (%d Requisiten, %d freie Felder)" % [old_set.size(), freed.size()])
	var building: Dictionary = _bunker(map_data)
	_check(not building.is_empty() and bool(Dictionary(building.entry).get("door_locked", false)), "Eintrag bunker_klippe mit door_locked gefunden")
	if building.is_empty():
		quit(1)
		return
	var cs: float = BLOCKING.cell_size()
	var c: Dictionary = INNENRAUM.cells(building, cs)
	_check(Array(c.door) == [DOOR], "Tuer im Klippenfeld %s (%s)" % [str(DOOR), str(c.door)])

	# 1. Karte
	var solid: Dictionary = {}
	var rim: Array[Vector2i] = []
	for tile in map_data.call("get_tiles"):
		var kind := String(tile.object_type_id)
		if kind == "bunker_solid":
			solid[tile.grid_position] = tile
		elif kind == "bunker_deck_rim":
			rim.append(tile.grid_position)
	var expected: Dictionary = {}
	for grid in Array(c.inner) + Array(c.wall) + Array(c.door):
		expected[grid] = true
	_check(solid.size() == expected.size() and expected.keys().all(func(g) -> bool: return solid.has(g)), "Kartenfelder bunker_solid = cells() des Eintrags (%d / %d)" % [solid.size(), expected.size()])
	_check(solid.values().all(func(t) -> bool: return not bool(t.walkable) and bool(t.blocks_los) and int(t.object_height) == 3), "alle Bunkerfelder in der Karte gesperrt fuer Weg und Sicht")
	_check((Array(c.inner) + Array(c.door)).all(func(g) -> bool: return solid.has(g) and int(solid[g].height_level) == APRON_LEVEL), "Innen- und Tuerfelder auf Vorplatzstufe %d geschnitten" % APRON_LEVEL)
	_check(Array(c.wall).all(func(g) -> bool: return solid.has(g) and int(solid[g].height_level) == DECK_LEVEL), "Wandfelder auf Deckstufe %d (sperren die Sicht vom Plateau)" % DECK_LEVEL)
	var apron_tile = map_data.call("get_tile_at_grid", APRON)
	_check(apron_tile != null and bool(apron_tile.walkable) and int(apron_tile.height_level) == APRON_LEVEL, "Vorplatz %s frei auf Stufe %d" % [str(APRON), APRON_LEVEL])
	var rim_ok := rim.filter(func(g: Vector2i) -> bool:
		var t = map_data.call("get_tile_at_grid", g)
		return int(t.height_level) == DECK_LEVEL and not bool(t.walkable)).size()
	var touches := 0
	for g in rim:
		for d in HEX.DIRECTIONS:
			if expected.has(g + d):
				touches += 1
				break
	_check(rim.size() >= 12 and rim_ok == rim.size() and touches == rim.size(), "Deckrand: %d Plateaufelder auf Stufe %d gesperrt, alle am Bunker (%d)" % [rim.size(), DECK_LEVEL, touches])
	var plateau_ring := 0
	for g in expected.keys():
		for d in HEX.DIRECTIONS:
			var n: Vector2i = g + d
			var t = map_data.call("get_tile_at_grid", n)
			if t != null and not expected.has(n) and int(t.height_level) > APRON_LEVEL and not rim.has(n):
				plateau_ring += 1
	_check(plateau_ring == 0, "jedes Plateaufeld neben dem Bunker gehoert zum Deckrand (%d offen)" % plateau_ring)

	# 2. Registry wie im Einsatz
	var control = _registry(map_data)
	var registry = _registry(map_data)
	var report: Dictionary = BLOCKING.apply_to_registry(map_data, registry)
	registry.call("prepare_spatial_queries")
	control.call("prepare_spatial_queries")
	var rep: Dictionary = Dictionary(report.get("innenraum", {})).get(String(building.id), {})
	_check(not rep.is_empty() and not rep.has("closed") and bool(rep.get("locked", false)), "Registry: Bunker geoeffnet, Tuer verschlossen (%s)" % str(rep.get("closed", "ok")))
	var inner: Array = Array(rep.get("inner", []))
	var open_inner := inner.filter(func(g) -> bool:
		var t = registry.call("get_tile_at_grid", g)
		return t != null and bool(t.walkable) and not bool(t.blocks_los) and int(t.height_level) == APRON_LEVEL).size()
	_check(inner.size() >= 10 and open_inner == inner.size(), "Innenraum: %d Felder begehbar und sichtfrei" % open_inner)
	var closed := (Array(rep.get("wall", [])) + Array(rep.get("door", []))).filter(func(g) -> bool:
		var t = registry.call("get_tile_at_grid", g)
		return t != null and not bool(t.walkable) and bool(t.blocks_los)).size()
	_check(closed == Array(rep.get("wall", [])).size() + Array(rep.get("door", [])).size(), "Wand und verschlossene Tuer gesperrt fuer Weg und Sicht (%d)" % closed)
	_check(Array(rep.get("door", [])).all(func(g) -> bool: return int(registry.call("get_tile_at_grid", g).height_level) == DECK_LEVEL), "verschlossene Tuer gilt als Felswand (Hoehe Stufe %d im Registry)" % DECK_LEVEL)
	var again: Dictionary = Dictionary(BLOCKING.apply_to_registry(map_data, registry).get("innenraum", {})).get(String(building.id), {})
	_check(not again.has("closed") and int(again.get("changed", -1)) == 0, "zweites Anwenden aendert nichts und laesst den Bunker offen (%s)" % str(again.get("closed", again.get("changed", -1))))
	var from_plateau := 0
	for g in inner:
		for n in registry.call("get_legal_hex_neighbors", g):
			if not inner.has(n):
				from_plateau += 1
	_check(from_plateau == 0, "kein erlaubter Schritt aus dem Innenraum hinaus oder vom Plateau hinein (%d)" % from_plateau)
	var rim_walk := rim.filter(func(g: Vector2i) -> bool: return bool(registry.call("is_walkable", g))).size()
	_check(rim_walk == 0, "Deckrand im Einsatz nicht begehbar (%d begehbar)" % rim_walk)

	# 3. Weg und Sicht
	var reach: Dictionary = _reach(registry, APRON)
	_check(reach.size() > 1000, "Vorplatz haengt am Gelaende (%d Felder erreichbar)" % reach.size())
	_check(not inner.any(func(g) -> bool: return reach.has(g)), "verschlossen: kein Weg vom Vorplatz in den Bunker")
	var spawn: Vector2i = control.call("world_to_grid", map_data.call("get_marker_position", "spawn_alpha"))
	var before: Dictionary = _reach(control, spawn)
	var after: Dictionary = _reach(registry, spawn)
	var lost: PackedStringArray = []
	for marker_id in map_data.call("get_marker_ids"):
		var cell: Vector2i = control.call("world_to_grid", map_data.call("get_marker_position", marker_id))
		if before.has(cell) and not after.has(cell):
			lost.append(String(marker_id))
	_check(lost.is_empty() and after.has(APRON), "alle Marken ab spawn_alpha erreichbar, Vorplatz auch (%s)" % ", ".join(lost))
	var los = LOS_SYSTEM.new()
	var target: Vector2i = inner[0]
	for g in inner:
		if (HEX.axial_to_plane(Vector2(g)) * cs - Vector2(building.center)).length() > (HEX.axial_to_plane(Vector2(target)) * cs - Vector2(building.center)).length():
			target = g
	_check(not los.has_line_of_sight_with_terrain(registry.call("grid_to_world", APRON), registry.call("grid_to_world", target), registry, -1.0), "verschlossen: keine Sicht vom Vorplatz ins Innere %s" % str(target))
	# Sicht vom Plateau durch die Felsdecke: von jedem begehbaren Plateaufeld bis 4 Felder hinter dem Deckrand auf jedes Innenfeld
	var watchers: Dictionary = {}
	for g in rim:
		for dq in range(-4, 5):
			for dr in range(-4, 5):
				var w: Vector2i = g + Vector2i(dq, dr)
				var t = registry.call("get_tile_at_grid", w)
				if t != null and bool(t.walkable) and int(t.height_level) >= DECK_LEVEL and not expected.has(w):
					watchers[w] = true
	var seen_inside: Array = []
	for w in watchers.keys():
		for g in inner:
			if los.has_line_of_sight_with_terrain(registry.call("grid_to_world", w), registry.call("grid_to_world", g), registry, -1.0):
				seen_inside.append([w, g])
	_check(watchers.size() > 20 and seen_inside.is_empty(), "keine Sicht vom Plateau durch die Decke in den Bunker (%d Beobachterfelder, Treffer %s)" % [watchers.size(), str(seen_inside.slice(0, 3))])
	# Pruefvariante: Tuer offen
	var entry: Dictionary = building.entry
	entry["door_locked"] = false
	var opened = _registry(map_data)
	var open_report: Dictionary = Dictionary(BLOCKING.apply_to_registry(map_data, opened).get("innenraum", {})).get(String(building.id), {})
	opened.call("prepare_spatial_queries")
	entry["door_locked"] = true
	var open_reach: Dictionary = _reach(opened, APRON)
	_check(not bool(open_report.get("locked", true)) and inner.all(func(g) -> bool: return open_reach.has(g)), "Pruefvariante offen: vom Vorplatz alle %d Innenfelder erreichbar" % inner.size())
	var behind: Vector2i = target
	for n in opened.call("get_legal_hex_neighbors", DOOR):
		if inner.has(n):
			behind = n
	_check(los.has_line_of_sight_with_terrain(opened.call("grid_to_world", APRON), opened.call("grid_to_world", DOOR), opened, -1.0) and los.has_line_of_sight_with_terrain(opened.call("grid_to_world", DOOR), opened.call("grid_to_world", behind), opened, -1.0), "Pruefvariante offen: Sicht durch die Tuer (%s -> %s -> %s)" % [str(APRON), str(DOOR), str(behind)])
	var side_out := 0
	for g in inner:
		for n in opened.call("get_legal_hex_neighbors", g):
			if not inner.has(n) and n != DOOR:
				side_out += 1
	_check(side_out == 0, "Pruefvariante offen: nur die Tuer verbindet den Innenraum (%d andere)" % side_out)

	# 4. Szene und Dach
	var scene := load(MODEL) as PackedScene
	_check(scene != null, "Bunkerszene laedt")
	if scene != null:
		var model := scene.instantiate() as Node3D
		root.add_child(model)
		for part in ["Innen", "Fassade", "Dach", "Deckrand"]:
			_check(model.get_node_or_null(part) != null, "Szene hat Knoten %s" % part)
		# Szene in Metern (Requisit mit field_metres): Tripo-Portal mit offenem Durchgang, Tuerblatt als eigener Knoten
		var prop_scale: float = float(building.scale)
		_check(bool(props[0].get("field_metres", false)) and absf(prop_scale - FIELD_SCALE.world_scale(1.0)) < 0.0001, "Requisit in Metern (field_metres, Weltfaktor %.4f)" % prop_scale)
		var portal_box: AABB = _mesh_box(model.get_node_or_null("Fassade/Portal"), model)
		var leaf_box: AABB = _mesh_box(model.get_node_or_null("Fassade/Tuerblatt"), model)
		_check(leaf_box.size.y >= 2.0 and leaf_box.size.y <= 2.15 and leaf_box.size.x >= 0.8, "Tuerblatt eigener Knoten, %.2f x %.2f m (Figur 1,8 m passt)" % [leaf_box.size.x, leaf_box.size.y])
		_check(leaf_box.position.z >= portal_box.position.z and leaf_box.end.z <= portal_box.end.z, "Tuerblatt sitzt in der Portaltiefe")
		# Durchgang offen: Strahl durch die Portalmitte auf Tuerhoehe trifft nur das Tuerblatt, nicht die Portalwand
		var portal_hits: int = _mesh_hits(model.get_node_or_null("Fassade/Portal"), model, Vector3(0.0, 1.0, portal_box.end.z + 1.0), Vector3(0.0, 1.0, portal_box.position.z - 1.0))
		_check(portal_hits == 0, "Portal hat einen offenen Durchgang (Treffer der Portalflaechen %d)" % portal_hits)
		var deck := model.get_node_or_null("Dach/Deckplatte") as MeshInstance3D
		var top: float = (deck.position.y + (deck.mesh as BoxMesh).size.y * 0.5) * prop_scale if deck != null else 0.0
		var deck_world: float = float(DECK_LEVEL) * float(map_data.call("get_regional_height_step"))
		_check(absf(top - deck_world) < 0.01, "Felsdecke auf Plateauhoehe (%.2f / %.2f)" % [top, deck_world])
		_check(absf(portal_box.end.y * prop_scale - deck_world) < 0.02, "Portal endet auf Plateauhoehe (%.2f)" % (portal_box.end.y * prop_scale))
		# Jedes gesperrte Bunkerfeld liegt im Bild unter Felsdecke oder Portal (kein leer wirkendes Sperrfeld)
		var covers: Array = [portal_box]
		if deck != null and deck.mesh is BoxMesh:
			var half: Vector3 = (deck.mesh as BoxMesh).size * 0.5
			covers.append(AABB(deck.position - half, half * 2.0))
		var uncovered: Array = []
		for g in expected.keys():
			var local: Vector2 = INNENRAUM.to_local(building, HEX.axial_to_plane(Vector2(g)) * cs)
			if not covers.any(func(cv: AABB) -> bool: return local.x >= cv.position.x and local.x <= cv.end.x and local.y >= cv.position.z and local.y <= cv.end.z):
				uncovered.append(g)
		_check(portal_box.size.x > 5.0 and uncovered.is_empty(), "Felsdecke und Portal decken alle %d Bunkerfelder (frei: %s)" % [expected.size(), str(uncovered)])
		var dach = DACH.new()
		root.add_child(dach)
		_check(dach.add_building(building, model), "Dachschalter kennt den Bunker")
		var inside: Vector2 = HEX.axial_to_plane(Vector2(target)) * cs
		var outside: Vector2 = HEX.axial_to_plane(Vector2(APRON)) * cs
		dach.refresh_from_units([{"plane": outside, "team": "team_alpha"}], "team_alpha")
		_check(dach.roof_visible(0), "Figur auf dem Vorplatz: Decke sichtbar")
		dach.refresh_from_units([{"plane": inside, "team": "team_bravo"}], "team_alpha")
		_check(dach.roof_visible(0), "feindliche Figur im Bunker: Decke bleibt sichtbar")
		dach.refresh_from_units([{"plane": inside, "team": "team_alpha"}], "team_alpha")
		_check(not dach.roof_visible(0) and bool(model.get_node("Fassade").visible) and bool(model.get_node("Deckrand").visible), "eigene Figur im Bunker: Decke aus, Fassade und Deckrand bleiben")
		dach.refresh_from_units([{"plane": outside, "team": "team_alpha"}], "team_alpha")
		_check(dach.roof_visible(0), "Figur wieder draussen: Decke wieder sichtbar")
		dach.free()
		model.free()
	control.free()
	registry.free()
	opened.free()
	print("BUNKER_KLIPPE passed=%d failed=%d" % [_passed, _failed])
	print("=== RESULTS: %d passed, %d failed ===" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)

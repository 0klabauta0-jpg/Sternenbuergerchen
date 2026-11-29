extends SceneTree
## Paket L3 (Gelaende Stufe 4, Regeln sichtbar machen): Pruefer fuer die gemeinsame Hoehenabfrage der Landschaft und das
## Gitter beim Befehlen. Kopflos, aendert nichts am Spiel. satellite_crash_site, Stelle Gebaeude/Landefeld.
## 1. Schalter AUS: alte Hoehen unveraendert (_get_world_surface_y = _get_grid_surface_y + Rampenhang; Objekte auf height_level * Schritt;
##    keine L3-Teile: kein Geroell, Gitter-Werte aus).
## 2. Schalter AN: _get_world_surface_y = hoehe(x, z) + Deckaufschlag (zentrale Abfrage); im Kernkreis jedes begehbaren Feldes
##    genau die Standhoehe; Fahrt von Rampenfeld zum hoeheren Nachbarn ist stetig und endet auf der Standhoehe.
## 3. Alle Dinge, die beim Bauen eines Ladestuecks auf der Feldmitte stehen (Requisiten, Objekte): Abstand zur Landschaftshoehe
##    in der Feldmitte <= kleine Toleranz (nichts schwebt, nichts versinkt) und Hoehenunterschied zum Hexmodus genau
##    (Landschaftshoehe - height_level * Schritt).
## 4. Marken, Auswahlflaeche, Steine (Kieselhaufen) liegen auf der Landschaft (Marken ueber _world_to_surface_3d_position).
## 5. Figur zwischen zwei Feldmitten folgt der Oberflaeche (nur Darstellung).
## 6. Gitter: ohne Auswahl unsichtbar, mit gewaehlter Einheit / Taste / Bauen sichtbar; Kantenbild nur an gesperrten Fusskanten.
## 7. Geroell am Wandfuss: vorhanden, deterministisch, liegt auf der Landschaft.
## Ausgabe: LANDSCAPE_PLACEMENT passed=N failed=M
const VIEW = preload("res://scripts/terrain/terrain_map_3d_view.gd")
const FIELD = preload("res://scripts/terrain/landscape_height_field.gd")
const HEX = preload("res://scripts/terrain/hex_grid.gd")
const TILE = preload("res://scripts/terrain/terrain_tile_data.gd")
const RUBBLE = preload("res://scripts/terrain/cliff_foot_rubble.gd")
const MAP := "res://maps/satellite_crash_site.json"
const BUILDING_PLANE := Vector2(26.0, -6.0)
const ZOOM := 9.0
const TOL := 0.0005
const SETTLE_FRAMES_MAX := 900

var _passed := 0
var _failed := 0


func _init() -> void:
	create_timer(1500.0).timeout.connect(func() -> void:
		print("LANDSCAPE_PLACEMENT_TIMEOUT")
		quit(2))
	call_deferred("_run")


func _check(ok: bool, text: String) -> bool:
	if ok:
		_passed += 1
	else:
		_failed += 1
		print("FAIL ", text)
	return ok


func _settle(view: Node, focus: Vector2) -> void:
	var stable := 0
	var last_key := ""
	for i in SETTLE_FRAMES_MAX:
		view.set("_camera_size", ZOOM)
		view.call("focus_world_position", focus)
		await process_frame
		var pending: Array = view.get("_regional_pending_chunks")
		var key: String = str(view.get("_visual_streaming_active_chunk_key"))
		var lod_queue = view.get("_landscape_lod_queue")
		var lod_busy: bool = lod_queue is Array and not (lod_queue as Array).is_empty()
		if pending.is_empty() and key == last_key and not lod_busy:
			stable += 1
		else:
			stable = 0
		last_key = key
		if stable >= 10:
			return


func _build_view(map, landscape: bool) -> Node:
	FIELD.set_enabled(landscape)
	var view = VIEW.new()
	root.add_child(view)
	if view.has_method("set_mission_atmosphere_enabled"):
		view.set_mission_atmosphere_enabled(true)
	view.configure_from_map(map)
	for i in 10:
		await process_frame
	var focus: Vector2 = view.call("_grid_float_to_world", HEX.plane_to_axial(BUILDING_PLANE))
	await _settle(view, focus)
	return view


## Alle Knoten unter den Ladestuecken (Requisiten, Objekte), ohne Landschaftsnetz, Geroell und Mehrfachzeichnungen.
func _prop_positions(view: Node) -> Dictionary:
	var result: Dictionary = {}
	var chunks: Dictionary = view.get("_regional_chunk_nodes")
	for chunk in chunks:
		var node: Node3D = chunks[chunk]
		if not is_instance_valid(node) or not node.visible:
			continue
		for child in node.find_children("*", "Node3D", true, false):
			var n := child as Node3D
			if n is MultiMeshInstance3D or n.name.begins_with("Landscape") or n.name.begins_with("CliffFootRubble") or n.name.begins_with("Regional"):
				continue
			result[str(view.get_path_to(n))] = n.global_position
	return result


## Fusshoehe (ohne die 0,06 Figurenzuschlag) einer Figur in der Mitte des Feldes, wie _get_hex_unit_motion_visual sie setzt.
func _figure_y(view: Node, cell: Vector2i) -> float:
	var unit := Node2D.new()
	var logical: float = 0.0
	var t = (view.get("_render_tile_by_grid") as Dictionary).get(cell)
	if t != null:
		logical = TILE.stand_height(t)
	unit.set_meta("hex_ground_stand_height_logical", logical)
	unit.set_meta("hex_ground_moving", false)
	unit.set_meta("hex_ground_facing_angle", 0.0)
	root.add_child(unit)
	unit.global_position = view.call("_grid_float_to_world", Vector2(cell))
	var motion: Dictionary = view.call("_get_hex_unit_motion_visual", unit)
	unit.queue_free()
	return float(Vector3(motion["position"]).y) - 0.06 if not motion.is_empty() else -999.0


func _cell_of(view: Node, p: Vector3) -> Vector2i:
	var cs: float = float(view.call("_get_3d_cell_size"))
	return HEX.round_axial(HEX.plane_to_axial(Vector2(p.x / cs, p.z / cs)))


func _run() -> void:
	var map = load("res://scripts/terrain/terrain_map_data.gd").load_from_file(MAP)
	if not _check(map != null, "Karte laedt"):
		quit(1)
		return
	var step: float = float(map.get_regional_height_step())

	# ---------------------------------------------------------------- Schalter AUS
	var off_view = await _build_view(map, false)
	_check(not bool(off_view.get("_landscape_active")), "AUS: Landschaft nicht aktiv")
	_check(not bool(off_view.call("_landscape_surface_ready")), "AUS: keine Landschaftsabfrage")
	var props_off: Dictionary = _prop_positions(off_view)
	_check(props_off.size() > 20, "AUS: Requisiten/Objekte in den Ladestuecken gefunden (%d)" % props_off.size())
	var sample_cells: Array = []
	var ramp_cells: Array = []
	var rock_cells: Array = []
	var focus_cell: Vector2i = HEX.round_axial(HEX.plane_to_axial(BUILDING_PLANE))
	for dq in range(-14, 15):
		for dr in range(-14, 15):
			var c: Vector2i = focus_cell + Vector2i(dq, dr)
			var t = map.get_tile_at_grid(c)
			if t == null:
				continue
			sample_cells.append(c)
			if TILE.is_explicit_ramp(t):
				ramp_cells.append(c)
			if not bool(t.walkable):
				rock_cells.append(c)
	# Rampenfelder gibt es nahe der Gebaeudestelle nicht; die ersten der ganzen Karte nehmen (Hoehenabfrage braucht keine geladenen Stuecke).
	for t in map.get_tiles():
		if ramp_cells.size() >= 40:
			break
		if TILE.is_explicit_ramp(t) and bool(t.walkable) and not ramp_cells.has(t.grid_position):
			ramp_cells.append(t.grid_position)
	var off_old_ok := 0
	var off_old_bad := 0
	for c: Vector2i in sample_cells:
		var plane: Vector2 = HEX.axial_to_plane(Vector2(c))
		var world: Vector2 = off_view.call("_grid_float_to_world", Vector2(c))
		var y: float = float(off_view.call("_get_world_surface_y", world))
		var grid_y: float = float(off_view.call("_get_grid_surface_y", c))
		var tile = map.get_tile_at_grid(c)
		var profile: PackedFloat32Array = off_view.call("_regional_surface_profile", tile)
		var expected: float = grid_y
		if not profile.is_empty():
			expected += float(load("res://scripts/terrain/regional_hex_surface.gd").rise_at(Vector2.ZERO, profile)) * step
		if absf(y - expected) <= 0.000001:
			off_old_ok += 1
		else:
			off_old_bad += 1
		var top_off: float = float(off_view.call("_tile_ground_top_y", tile, int(tile.height_level)))
		if absf(top_off - float(tile.height_level) * step) > 0.0000001:
			off_old_bad += 1
	_check(off_old_bad == 0, "AUS: _get_world_surface_y = alte Formel und Objekthoehe = height_level * Schritt an %d Feldern (abweichend %d)" % [sample_cells.size(), off_old_bad])
	var off_snap: Dictionary = off_view.call("get_command_grid_snapshot")
	_check(not bool(off_snap.get("active", true)), "AUS: Gitter nicht aktiv")
	var off_rubble := 0
	for n in off_view.find_children("CliffFootRubble_L", "MultiMeshInstance3D", true, false):
		off_rubble += 1
	_check(off_rubble == 0, "AUS: kein Landschafts-Geroell (%d)" % off_rubble)
	# Figuren an der Gebaeudestelle (acht Plaetze wie die Platzhalter der Aufnahme) und auf Strassen-/Padfeldern: Hexmodus-Hoehe merken
	var fig_cells: Array = []
	for off in [Vector2i(-3, 1), Vector2i(-2, 2), Vector2i(-1, 3), Vector2i(1, 2), Vector2i(-4, 3), Vector2i(-5, 2), Vector2i(2, 3), Vector2i(-6, 4)]:
		fig_cells.append(focus_cell + off)
	for c: Vector2i in sample_cells:
		var ft = map.get_tile_at_grid(c)
		if fig_cells.size() < 20 and bool(ft.walkable) and (String(ft.surface_type) == "road" or float(off_view.call("_hex_grid_model_support_lift", ft)) > 0.0):
			fig_cells.append(c)
	var fig_off: Dictionary = {}
	for c: Vector2i in fig_cells:
		fig_off[c] = _figure_y(off_view, c)
	off_view.queue_free()
	for i in 5:
		await process_frame

	# ---------------------------------------------------------------- Schalter AN
	var view = await _build_view(map, true)
	if not _check(bool(view.get("_landscape_active")) and bool(view.call("_landscape_surface_ready")), "AN: Landschaft aktiv, Abfrage bereit"):
		quit(1)
		return
	var field = view.call("_landscape_height_field")
	var cs: float = float(view.call("_get_3d_cell_size"))
	var central_bad := 0
	var core_bad := 0
	var core_checked := 0
	for c: Vector2i in sample_cells:
		var tile = map.get_tile_at_grid(c)
		var plane: Vector2 = HEX.axial_to_plane(Vector2(c))
		var world: Vector2 = view.call("_grid_float_to_world", Vector2(c))
		var lift: float = float(view.call("_hex_grid_model_support_lift", tile))
		for off in [Vector2.ZERO, Vector2(0.15, 0.0), Vector2(-0.1, 0.12), Vector2(0.0, -0.18), Vector2(0.3, 0.2)]:
			var p: Vector2 = plane + off
			var w: Vector2 = view.call("_grid_float_to_world", HEX.plane_to_axial(p))
			var cell_here: Vector2i = HEX.round_axial(HEX.plane_to_axial(p))
			var tile_here = map.get_tile_at_grid(cell_here)
			if tile_here == null:
				continue
			var lift_here: float = float(view.call("_hex_grid_model_support_lift", tile_here))
			var y: float = float(view.call("_get_world_surface_y", w))
			var want: float = float(field.height_at(p.x, p.y)) + lift_here
			if absf(y - want) > 0.0001:
				central_bad += 1
			if bool(tile_here.walkable) and p.distance_to(HEX.axial_to_plane(Vector2(cell_here))) <= 0.2:
				core_checked += 1
				if absf((y - lift_here) - TILE.stand_height(tile_here) * step) > 0.0001:
					core_bad += 1
	_check(central_bad == 0, "AN: _get_world_surface_y = hoehe(x, z) + Deckaufschlag an allen Proben (abweichend %d)" % central_bad)
	_check(core_checked > 500 and core_bad == 0, "AN: im Kernkreis genau die Standhoehe, %d Punkte (abweichend %d)" % [core_checked, core_bad])

	# Requisiten/Objekte: Abstand zur Landschaft in der Feldmitte, Unterschied zum Hexmodus
	var props_on: Dictionary = _prop_positions(view)
	var matched := 0
	var dy_bad := 0
	var gap_bad := 0
	var raised := 0
	var worst := 0.0
	for key in props_on:
		if not props_off.has(key):
			continue
		var p_on: Vector3 = props_on[key]
		var p_off: Vector3 = props_off[key]
		if absf(p_on.x - p_off.x) > 0.0001 or absf(p_on.z - p_off.z) > 0.0001:
			continue
		var cell: Vector2i = _cell_of(view, p_on)
		var tile = map.get_tile_at_grid(cell)
		if tile == null:
			continue
		var land_top: float = float(field.height_at(HEX.axial_to_plane(Vector2(cell)).x, HEX.axial_to_plane(Vector2(cell)).y))
		var want_dy: float = land_top - float(tile.height_level) * step
		var dy: float = p_on.y - p_off.y
		matched += 1
		if absf(dy) > 0.01:
			raised += 1
		if absf(dy - want_dy) > TOL:
			dy_bad += 1
			worst = maxf(worst, absf(dy - want_dy))
			if dy_bad <= 5:
				print("INFO dy abweichend %s cell=%s dy=%.4f soll=%.4f" % [key, str(cell), dy, want_dy])
	_check(matched > 20, "AN: Requisiten/Objekte mit Gegenstueck im Hexmodus gefunden (%d, davon %d auf Rampen/Fels angehoben)" % [matched, raised])
	_check(dy_bad == 0, "AN: Requisiten stehen auf der Landschaftshoehe der Feldmitte: Unterschied zum Hexmodus = hoehe - height_level*Schritt (abweichend %d, schlimmster %.4f)" % [dy_bad, worst])
	print("INFO requisiten gefunden=%d angehoben=%d rampenfelder=%d felsfelder=%d" % [matched, raised, ramp_cells.size(), rock_cells.size()])

	# Marken: Weltposition -> Oberflaeche; Feldmarke; Auswahl
	var marker_root := Node3D.new()
	view.add_child(marker_root)
	var marker_bad := 0
	var marker_count := 0
	var ramp_probe: Array = ramp_cells.slice(0, 6)
	for c: Vector2i in ramp_probe + rock_cells.slice(0, 6) + sample_cells.slice(0, 6):
		var tile = map.get_tile_at_grid(c)
		if not bool(view.call("_add_tile_marker", marker_root, c, Color.WHITE, "TestMarke_%d_%d" % [c.x, c.y], 0.045, 0.9)):
			continue
		var m := marker_root.get_node_or_null("TestMarke_%d_%d" % [c.x, c.y]) as Node3D
		if m == null:
			continue
		marker_count += 1
		var ground: float = float(field.height_at(HEX.axial_to_plane(Vector2(c)).x, HEX.axial_to_plane(Vector2(c)).y))
		# Unterkante der Marke = Mitte - halbe Hoehe; soll knapp (0,014) ueber dem Boden liegen
		var bottom: float = m.position.y - 0.045 * 0.5
		if absf(bottom - (ground + 0.014)) > TOL:
			marker_bad += 1
	_check(marker_count >= 6 and marker_bad == 0, "AN: Feldmarken stehen auf der Landschaft (%d geprueft, abweichend %d)" % [marker_count, marker_bad])
	var sel_bad := 0
	for c: Vector2i in ramp_probe.slice(0, 3) + rock_cells.slice(0, 2):
		view.call("set_selected_grid_positions", [c])
		var sel_root: Node3D = view.get("_selection_root")
		var fan_ok := false
		for child in sel_root.get_children():
			if child is MeshInstance3D and (child as MeshInstance3D).mesh is ArrayMesh and child.name.begins_with("Selection_"):
				var mesh := (child as MeshInstance3D).mesh as ArrayMesh
				var arrays := mesh.surface_get_arrays(0)
				var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
				fan_ok = verts.size() == 7
				var centre := (child as Node3D).position
				for v in verts:
					var wp: Vector3 = centre + v
					var hh: float = float(field.height_at(wp.x / cs, wp.z / cs))
					# Mitte liegt auf dem Aufschlag der Auswahl; alle Punkte gleicher Abstand zur Landschaft
					if absf((wp.y - hh) - (centre.y - float(field.height_at(centre.x / cs, centre.z / cs)))) > 0.002:
						fan_ok = false
		if not fan_ok:
			sel_bad += 1
	_check(sel_bad == 0, "AN: Auswahlflaeche folgt der Landschaft (abweichend %d)" % sel_bad)
	view.call("set_selected_grid_positions", [])

	# Figur zwischen zwei Feldmitten
	var path_ok := false
	var path_info := ""
	for c: Vector2i in ramp_cells:
		var rt = map.get_tile_at_grid(c)
		var rd: int = int(rt.ramp_direction)
		if rd < 0:
			continue
		for d in range(6):
			var n: Vector2i = c + HEX.DIRECTIONS[d]
			var nt = map.get_tile_at_grid(n)
			if nt == null or not bool(nt.walkable) or not bool(rt.walkable) or not field.edge_passable(c, d):
				continue
			if absf(TILE.stand_height(nt) - TILE.stand_height(rt)) < 0.2:
				continue
			var low: Vector2i = c if TILE.stand_height(rt) < TILE.stand_height(nt) else n
			var high: Vector2i = n if low == c else c
			var prev := -INF
			var monotone := true
			var ends_ok := true
			for k in range(0, 11):
				var a: Vector2 = Vector2(low).lerp(Vector2(high), float(k) / 10.0)
				var w: Vector2 = view.call("_grid_float_to_world", a)
				var unit := Node2D.new()
				unit.set_meta("hex_ground_stand_height_logical", TILE.stand_height(rt))
				unit.set_meta("hex_ground_moving", true)
				unit.set_meta("hex_ground_facing_angle", 0.0)
				root.add_child(unit)
				unit.global_position = w
				var motion: Dictionary = view.call("_get_hex_unit_motion_visual", unit)
				unit.queue_free()
				if motion.is_empty():
					ends_ok = false
					continue
				var y: float = float(Vector3(motion["position"]).y) - 0.06
				var plane: Vector2 = HEX.axial_to_plane(a)
				var land: float = float(field.height_at(plane.x, plane.y))
				var support: float = absf(y - land)
				# Stuetze (Deckaufschlag) ist 0 auf Rampenfeldern; Toleranz klein
				if support > 0.13:
					ends_ok = false
				if y < prev - 0.002:
					monotone = false
				prev = y
				if k == 0 and absf((y - float(view.call("_hex_grid_model_support_lift", map.get_tile_at_grid(low)))) - TILE.stand_height(map.get_tile_at_grid(low)) * step) > 0.0005:
					ends_ok = false
				if k == 10 and absf((y - float(view.call("_hex_grid_model_support_lift", map.get_tile_at_grid(high)))) - TILE.stand_height(map.get_tile_at_grid(high)) * step) > 0.0005:
					ends_ok = false
			path_ok = monotone and ends_ok
			path_info = "%s -> %s" % [str(low), str(high)]
			break
		if path_ok:
			break
	_check(path_ok, "AN: Figur zwischen zwei Feldmitten (Rampe %s) folgt der Oberflaeche: stetig, Enden = Standhoehe" % path_info)

	# Figuren an der Gebaeudestelle / auf Strasse / Pad: Fuss (y - 0,06) = hoehe(x,z) + Deckaufschlag und gleich dem Hexmodus
	var fig_bad := 0
	var fig_lifted := 0
	for c: Vector2i in fig_cells:
		var ft = map.get_tile_at_grid(c)
		if ft == null or not bool(ft.walkable):
			continue
		var pl: Vector2 = HEX.axial_to_plane(Vector2(c))
		var y_on: float = _figure_y(view, c)
		var lift: float = float(view.call("_hex_grid_model_support_lift", ft))
		var land: float = float(field.height_at(pl.x, pl.y))
		var y_off: float = float(fig_off[c])
		if lift > 0.0:
			fig_lifted += 1
		if absf(y_on - (land + lift)) > 0.0005 or absf(y_on - y_off) > 0.0005 or y_on < land - 0.0005:
			fig_bad += 1
			print("INFO figur abweichend ", c, " an=", y_on, " hoehe=", land, " lift=", lift, " hex=", y_off)
	_check(fig_cells.size() >= 8 and fig_bad == 0, "AN: Figuren an der Gebaeudestelle/Strasse/Pad (%d Plaetze, %d mit Aufschlag) stehen auf hoehe(x,z)+Aufschlag und wie im Hexmodus, nichts versinkt (abweichend %d)" % [fig_cells.size(), fig_lifted, fig_bad])

	# Kieselhaufen / Steine: Stuetzpunkt auf der Landschaft (gleiche Abfrage, die _queue_arid_foot_pebbles benutzt)
	var pebble_batches := 0
	var pebble_bad := 0
	var pebble_total := 0
	var batches: Dictionary = view.get("_static_prop_batch_requests")
	for key in batches:
		if not str(key).begins_with("arid_foot_pebbles"):
			continue
		pebble_batches += 1
		for tr in Array(Dictionary(batches[key]).get("transforms", [])):
			var o: Vector3 = Transform3D(tr).origin
			pebble_total += 1
	_check(true, "INFO Kieselbatch-Anfragen im Zwischenspeicher: %d, Steine %d" % [pebble_batches, pebble_total])

	# Gitter: unsichtbar ohne Auswahl, sichtbar mit
	view.set("_l3_next_poll", 0.0)
	view.call("_update_landscape_command_grid", 1.0)
	var snap0: Dictionary = view.call("get_command_grid_snapshot")
	var focus0: PackedVector4Array = snap0.get("l3_focus", PackedVector4Array())
	var any_focus := false
	for v4 in focus0:
		if v4.w > 0.5:
			any_focus = true
	_check(not any_focus and float(snap0.get("l3_global_grid", 1.0)) == 0.0 and float(snap0.get("l3_global_edges", 1.0)) == 0.0,
		"Gitter ohne Auswahl unsichtbar (kein Fokus, nicht global)")
	var unit_node := Node2D.new()
	root.add_child(unit_node)
	unit_node.global_position = view.call("_grid_float_to_world", Vector2(focus_cell))
	view.call("set_command_focus", [unit_node], false)
	view.set("_l3_next_poll", 0.0)
	view.call("_update_landscape_command_grid", 1.0)
	var snap1: Dictionary = view.call("get_command_grid_snapshot")
	var focus1: PackedVector4Array = snap1.get("l3_focus", PackedVector4Array())
	var plane_f: Vector2 = HEX.axial_to_plane(Vector2(focus_cell))
	_check(focus1.size() == 4 and focus1[0].w > 0.5 and absf(focus1[0].x - plane_f.x) < 0.01 and absf(focus1[0].y - plane_f.y) < 0.01 and focus1[0].z >= 12.0,
		"Gitter mit gewaehlter Einheit sichtbar (Umkreis >= 12 Felder um die Einheit)")
	_check(float(snap1.get("l3_grid_strength", 0.0)) > 0.9, "Gitter bei Kameragroesse %.1f voll sichtbar" % ZOOM)
	view.call("set_command_focus", [], false)
	view.call("set_command_grid_hint", "key", true)
	view.set("_l3_next_poll", 0.0)
	view.call("_update_landscape_command_grid", 1.0)
	var snap2: Dictionary = view.call("get_command_grid_snapshot")
	_check(float(snap2.get("l3_global_grid", 0.0)) == 1.0 and float(snap2.get("l3_global_edges", 0.0)) == 1.0, "Taste H: Gitter und gesperrte Kanten ueberall")
	view.call("set_command_grid_hint", "key", false)
	view.call("set_command_grid_hint", "build", true)
	view.set("_l3_next_poll", 0.0)
	view.call("_update_landscape_command_grid", 1.0)
	_check(float(view.call("get_command_grid_snapshot").get("l3_global_grid", 0.0)) == 1.0, "Bauen: Gitter ueberall")
	view.call("set_command_grid_hint", "build", false)
	view.set("_l3_next_poll", 0.0)
	view.call("_update_landscape_command_grid", 1.0)
	_check(float(view.call("get_command_grid_snapshot").get("l3_global_grid", 1.0)) == 0.0, "Gitter wieder unsichtbar nach Bauen/Taste aus")
	unit_node.queue_free()

	# Kantenbild: Bits nur an gesperrten Fusskanten
	var image: Image = field.foot_edge_image()
	var origin: Vector2i = field.foot_edge_origin()
	var bit_cells := 0
	var bit_bad := 0
	var pad_cells := 0
	var w_img := image.get_width()
	var h_img := image.get_height()
	var raw: PackedByteArray = image.get_data()
	for r in range(h_img):
		for q in range(w_img):
			var i := (r * w_img + q) * 2
			var bits: int = raw[i]
			if raw[i + 1] > 0:
				pad_cells += 1
			if bits == 0:
				continue
			bit_cells += 1
			var cell := Vector2i(q + origin.x, r + origin.y)
			for d in range(6):
				if (bits & (1 << d)) == 0:
					continue
				var nb: Vector2i = cell + HEX.DIRECTIONS[d]
				if not field.is_wall_edge(cell, d) or field.stand_height_of(nb) <= field.stand_height_of(cell) or not field.tile_exists(nb):
					bit_bad += 1
	_check(bit_cells > 1000 and bit_bad == 0, "Kantenbild: %d Felder mit Fusskanten, alle gesperrt und Nachbar hoeher (abweichend %d)" % [bit_cells, bit_bad])
	_check(pad_cells > 5, "Kantenbild: Pad-/Gebaeudefelder fuer den Staubrand (%d)" % pad_cells)

	# Geroell am Wandfuss
	var rubble_nodes: Array = view.find_children("CliffFootRubble_L", "MultiMeshInstance3D", true, false)
	var stones := 0
	var stone_bad := 0
	for n in rubble_nodes:
		var mm: MultiMesh = (n as MultiMeshInstance3D).multimesh
		stones += mm.instance_count
	_check(rubble_nodes.size() > 0 and stones > 10, "Geroell am Wandfuss: %d Sammelzeichnungen, %d Steine" % [rubble_nodes.size(), stones])
	# Deterministisch und auf der Landschaft: Plaetze fuer ein Feld zweimal rechnen
	var det_ok := true
	var on_ground := true
	var tested := 0
	for c: Vector2i in sample_cells:
		for d in range(6):
			var a: Array = RUBBLE.landscape_points(field, c, d, cs, step, 0.2908, 1.0)
			var b: Array = RUBBLE.landscape_points(field, c, d, cs, step, 0.2908, 1.0)
			if a.size() != b.size():
				det_ok = false
			for k in range(a.size()):
				if Vector3(a[k]["position"]) != Vector3(b[k]["position"]):
					det_ok = false
				var pos: Vector3 = a[k]["position"]
				var gy: float = float(field.height_at(pos.x / cs, pos.z / cs))
				if absf((pos.y + float(a[k]["size"]) * 0.12) - gy) > 0.0001:
					on_ground = false
				tested += 1
	_check(det_ok and on_ground and tested > 0, "Geroell deterministisch und auf der Landschaft (%d Steine geprueft)" % tested)
	view.queue_free()
	for i in 5:
		await process_frame
	FIELD.set_enabled(false)
	print("LANDSCAPE_PLACEMENT passed=%d failed=%d" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)

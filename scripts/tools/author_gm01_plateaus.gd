extends SceneTree
## Offline only. Godot --headless --path . --script res://scripts/tools/author_gm01_plateaus.gd -- ORIGINAL OUTPUT HISTORY
const HEX := preload("res://scripts/terrain/hex_grid.gd")
const LAYOUT := preload("res://scripts/terrain/frontier_gm01_layout.gd")
const MAP := preload("res://scripts/terrain/terrain_map_data.gd")
const REGISTRY := preload("res://scripts/terrain/terrain_registry.gd")
const BLOCK := preload("res://scripts/terrain/outpost_structure_blocking.gd")
const STEP := 0.75
const PLACEMENTS := {"MesaCluster_9": [3.3, 5.5], "MesaCluster_8": [18.2, 3.0],
	"SouthwestRidge": [0.25, 27.0], "SouthernBrokenRidge": [18.1, 31.0], "MesaCluster_5": [11.5, 22.75], "MesaCluster_6": [37.0, 14.4]}
const OWNED_ENVELOPES := ["geology_09", "geology_08", "edge_SouthwestRidge", "edge_SouthernBrokenRidge", "geology_05", "geology_06"]
# Approaches to the existing pale earth terrace. Direction leads uphill.
const TERRACE_RAMPS := {Vector2i(9, 21): 5, Vector2i(8, 26): 2, Vector2i(9, 26): 2}
const FIELDS := ["walkable", "blocks_los", "cover_value", "object_height", "object_type_id", "height_level", "type_id", "surface_type", "edge_type", "ramp_direction"]


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 3:
		push_error("Pass input map, candidate map and legacy delta paths.")
		quit(2)
		return
	var source: Variant = JSON.parse_string(FileAccess.get_file_as_string(args[0]))
	if not source is Dictionary or source.get("map_name") != "GM01 Frontier Hex 96x98" or not source.get("place_presentation") is Dictionary:
		push_error("Source must be the current authored GM01 map.")
		quit(2)
		return
	if source.place_presentation.get("terrain_relief_scale", 1.0) != 1.5 or source.place_presentation.has(LAYOUT.PLATEAU_LAYOUT_KEY):
		push_error("Source must be the earlier 1.5x revision before the discrete plateau pass.")
		quit(2)
		return
	var authored: Dictionary = source.duplicate(true)
	var presentation: Dictionary = authored.place_presentation
	var stage := Node3D.new()
	root.add_child(stage)
	var revised_props := bool(presentation.get(LAYOUT.FIELD_PROPS_REVISED_KEY, false))
	var before: Dictionary = LAYOUT.build(stage, null, true, true, true, 1.5, revised_props)
	var after: Dictionary = LAYOUT.build(stage, null, true, true, true, 1.5, revised_props, PLACEMENTS)
	var geology: Node3D = after.root.get_node("FrontierErodedGeology")
	var revised_shapes := _mesh_projections(geology)
	var caps: Array[Dictionary] = geology.surface_specs()
	caps.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.height) > float(b.height))
	var saved_caps: Dictionary = {}
	for cell: Array in presentation.rock_surface_cells:
		saved_caps[Vector2i(cell[0], cell[1])] = cell
	var old_envelopes: Array = before.blockers.filter(func(entry: Dictionary) -> bool: return entry.id in OWNED_ENVELOPES)
	var other_envelopes: Array = before.blockers.filter(func(entry: Dictionary) -> bool: return entry.id not in OWNED_ENVELOPES)
	var new_caps: Array = []
	var body: Array = []
	var conflicts: Array = []
	var released := 0
	for tile: Dictionary in authored.tiles:
		var cell := Vector2i(tile.grid_position.x, tile.grid_position.y)
		var point := HEX.axial_to_plane(Vector2(cell))
		var old_cap: Array = saved_caps.get(cell, [])
		var own_old_cap := not old_cap.is_empty() and PLACEMENTS.has(String(old_cap[3]).get_slice("/", 0))
		if own_old_cap or (tile.get("object_type_id") == "frontier_scene_solid" and not tile.walkable
				and _occupant(old_envelopes, point).is_empty() == false and _occupant(other_envelopes, point).is_empty()):
			_clear(tile)
			released += 1
		else:
			own_old_cap = false
		var contact := _body_at(revised_shapes, point)
		# An unchanged adjacent rock can still be visually higher at a shared rim.
		# Preserve its already authored cells rather than replacing them with a lower shelf.
		var covered := not old_cap.is_empty() and not own_old_cap and float(old_cap[2]) * STEP > float(contact.get("height", 0.0))
		if contact.is_empty() or covered:
			if not own_old_cap and not old_cap.is_empty():
				new_caps.append(old_cap)
			continue
		var at_deck := _over_deck(after.pad_decks, point)
		var other := _occupant(other_envelopes, point, true)
		if at_deck or not other.is_empty():
			conflicts.append([cell.x, cell.y, "pad" if at_deck else other])
			continue
		var top := _top_cell(caps, point, float(contact.height))
		if not top.is_empty():
			var level := roundi(float(top.height) / STEP)
			if level > 16 or not is_equal_approx(level * STEP, float(top.height)):
				push_error("A mesa cap no longer lies on a valid terrain level: " + String(top.id))
				quit(1)
				return
			_clear(tile)
			tile.merge({"height_level": level, "edge_type": "cliff", "surface_type": "rock"}, true)
			new_caps.append([cell.x, cell.y, level, top.id])
		else:
			var level := clampi(ceili(float(contact.height) / STEP), 1, 16)
			_clear(tile)
			tile.merge({"height_level": level, "edge_type": "cliff", "surface_type": "rock",
				"walkable": false,"blocks_los": true, "object_type_id": "frontier_scene_solid", "cover_value": 75}, true)
			body.append([cell.x, cell.y, level, contact.owner])
	print("GM01 revised mesas caps=", new_caps.size(), " body=", body.size(), " released=", released, " overlaps=", conflicts)
	if not conflicts.is_empty() or not _add_terrace_ramps(authored.tiles):
		quit(1)
		return
	presentation[LAYOUT.PLATEAU_LAYOUT_KEY] = PLACEMENTS
	presentation["rock_surface_cells"] = new_caps
	presentation["rock_body_cells"] = body
	presentation["rock_surfaces_revision"] = "physical_mesa_caps_20261204"
	var history: Dictionary = _history(source, authored)
	if not _write(args[1], authored) or not _write(args[2], history):
		quit(2)
		return
	print("GM01_PLATEAUS_AUTHORED fingerprint=", history.fingerprint)
	quit()


func _occupant(envelopes: Array, point: Vector2, props_only := false) -> String:
	for shape: Dictionary in envelopes:
		if props_only and shape.kind in ["geology", "small_rock"]:
			continue
		if shape.rect.has_point(point):
			return shape.id
	return ""


func _over_deck(decks: Array, point: Vector2) -> bool:
	for deck: Dictionary in decks:
		var center := Vector2(deck.center[0], deck.center[1])
		var size := Vector2(deck.size[0], deck.size[1])
		if Rect2(center - size * 0.5, size).grow(0.65).has_point(point):
			return true
	return false


func _mesh_projections(geology: Node3D) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for group: Node3D in geology.get_children():
		if not PLACEMENTS.has(String(group.name)):
			continue
		var group_name := String(group.name)
		for part: MeshInstance3D in group.get_children():
			if part.get_meta("frontier_geology_kind", "") != "eroded_rock":
				continue
			var vertices := part.mesh.get_faces()
			var projected := PackedVector2Array()
			for i in vertices.size():
				vertices[i] = part.to_global(vertices[i])
				if vertices[i].y > 0.12:
					projected.append(Vector2(vertices[i].x, vertices[i].z))
			if projected.size() > 2:
				result.append({"owner": group_name, "triangles": vertices, "shape": Geometry2D.convex_hull(projected)})
	return result


func _body_at(shapes: Array[Dictionary], point: Vector2) -> Dictionary:
	var highest := 0.0
	var owner := ""
	for shape: Dictionary in shapes:
		if not Geometry2D.is_point_in_polygon(point, shape.shape):
			continue
		var triangles: PackedVector3Array = shape.triangles
		var start := Vector3(point.x, 20.0, point.y)
		for i in range(0, triangles.size(), 3):
			var hit: Variant = Geometry3D.ray_intersects_triangle(start, Vector3.DOWN, triangles[i], triangles[i + 1], triangles[i + 2])
			if hit != null and hit.y > highest:
				highest = hit.y
				owner = shape.owner
	return {"height": highest, "owner": owner} if highest >= 0.28 else {}


func _top_cell(caps: Array[Dictionary], point: Vector2, measured: float) -> Dictionary:
	var hex := PackedVector2Array()
	for corner: Vector2 in HEX.corners():
		hex.append(point + corner)
	for cap: Dictionary in caps:
		if absf(float(cap.height) - measured) > 0.02 or not Geometry2D.is_point_in_polygon(point, cap.polygon):
			continue
		var full := true
		for corner: Vector2 in hex:
			full = full and Geometry2D.is_point_in_polygon(corner, cap.polygon)
		if not full:
			continue
		# Every corner and boundary must fit, including concave erosion grooves.
		for i in hex.size():
			for j in cap.polygon.size():
				if Geometry2D.segment_intersects_segment(hex[i], hex[(i + 1) % hex.size()], cap.polygon[j], cap.polygon[(j + 1) % cap.polygon.size()]) != null:
					full = false
		if full:
			return cap
	return {}


func _add_terrace_ramps(tiles: Array) -> bool:
	var by_cell: Dictionary = {}
	for tile: Dictionary in tiles:
		by_cell[Vector2i(tile.grid_position.x, tile.grid_position.y)] = tile
	for cell: Vector2i in TERRACE_RAMPS:
		var direction: int = TERRACE_RAMPS[cell]
		var high: Dictionary = by_cell[cell + HEX.DIRECTIONS[direction]]
		var low: Dictionary = by_cell[cell - HEX.DIRECTIONS[direction]]
		var ramp: Dictionary = by_cell[cell]
		if not low.walkable or not high.walkable or not ramp.walkable or low.height_level != 0 or ramp.height_level != 0 or high.height_level != 1:
			push_error("Pale terrace ramp would lack an open, level connection: " + str(cell))
			return false
		ramp.merge({"ramp_direction": direction, "edge_type": "slope", "surface_type": "sand"}, true)
	return true


func _clear(tile: Dictionary) -> void:
	tile.merge({"height_level": 0, "type_id": "ground_flat", "walkable": true, "blocks_los": false,
		"object_height": 0, "cover_value": 0, "surface_type": "ground", "edge_type": "none"}, true)
	tile.erase("object_type_id")
	tile.erase("ramp_direction")


func _history(source: Dictionary, authored: Dictionary) -> Dictionary:
	var map := MAP.load_from_dictionary(source, "res://maps/Ground_Mission01_32x32.json")
	map.activate_hex_tactical_runtime()
	var registry := REGISTRY.new()
	var iso := map.get_tile_size()
	registry.configure_iso_grid(map.get_grid_origin(), iso.half_width, iso.half_height, map.get_grid_topology())
	for tile in map.get_tiles(): registry.register_tile(tile)
	BLOCK.apply_to_registry(map, registry)
	var fingerprint := registry.get_checkpoint_map_fingerprint()
	registry.free()
	var backwards: Array = []
	for i in source.tiles.size():
		var old: Dictionary = source.tiles[i]
		var new: Dictionary = authored.tiles[i]
		if old == new:
			continue
		var entry: Array = [old.grid_position.x, old.grid_position.y]
		for key: String in FIELDS: entry.append(old.get(key))
		backwards.append(entry)
	return {"kind": "gm01_plateaus_previous", "map_id": source.map_name, "fingerprint": fingerprint,
		"fields": FIELDS, "presentation": source.place_presentation, "tiles": backwards}


func _write(path: String, data: Dictionary) -> bool:
	var file := FileAccess.open(path, FileAccess.WRITE)
	return file != null and file.store_string(JSON.stringify(data, "\t", false) + "\n")

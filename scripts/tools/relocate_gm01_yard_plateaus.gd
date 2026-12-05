extends SceneTree
## Offline only (Task GM01_MITTE_PLATEAUS_LICHTEN_2026_12_05).
## Godot --headless --path . -s res://scripts/tools/relocate_gm01_yard_plateaus.gd -- IN OUT
## IN is the GM01 map before the yard pass. Moves the saved cells of
## LAYOUT.RELOCATED_PLATEAUS: old cells become sand unless a kept blocker or a
## kept mesa still owns them, new cells are stamped like compose_payload does.
const LAYOUT := preload("res://scripts/terrain/frontier_gm01_layout.gd")
const AUTHORING := preload("res://scripts/tools/build_gm01_frontier.gd")
const HEX := preload("res://scripts/terrain/hex_grid.gd")
# Keep this many hexes of plain ground between a moved rock and roads, ramps,
# markers, decks and the map border.
const CLEARANCE := 2


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 2:
		push_error("Pass input map and output map paths.")
		quit(2)
		return
	var source: Variant = JSON.parse_string(FileAccess.get_file_as_string(args[0]))
	if not source is Dictionary or source.get("map_name") != "GM01 Frontier Hex 96x98":
		push_error("Source must be the authored GM01 map.")
		quit(2)
		return
	var map: Dictionary = source
	var presentation: Dictionary = map.place_presentation
	var moved_names: Array = LAYOUT.RELOCATED_PLATEAUS.keys()
	# Moved rocks keep scale 1; a former 3x mesa leaves the plateau layout.
	var plateaus: Dictionary = presentation.get(LAYOUT.PLATEAU_LAYOUT_KEY, {})
	for name: String in moved_names:
		plateaus.erase(name)
	var stage := Node3D.new()
	root.add_child(stage)
	var facts: Dictionary = LAYOUT.build(stage, null, true, true, true, float(presentation.get("terrain_relief_scale", 1.0)),
		bool(presentation.get(LAYOUT.FIELD_PROPS_REVISED_KEY, false)), plateaus)
	var relocated: Array = facts.relocated_plateaus
	if relocated.size() != moved_names.size():
		push_error("Layout did not relocate every listed rock.")
		quit(1)
		return
	var moved_ids: Array = relocated.map(func(entry: Dictionary) -> String: return entry.id)
	var kept_blockers: Array = facts.blockers.filter(func(blocker: Dictionary) -> bool: return blocker.id not in moved_ids)
	var new_blockers: Array = facts.blockers.filter(func(blocker: Dictionary) -> bool: return blocker.id in moved_ids)
	var old_shapes: Array = relocated.map(func(entry: Dictionary) -> Dictionary: return {"rect": entry.old_rect})
	var kept_rock: Dictionary = {}
	var moved_rock: Dictionary = {}
	for key: String in ["rock_surface_cells", "rock_body_cells"]:
		for cell: Array in presentation.get(key, []):
			if String(cell[3]).get_slice("/", 0) in moved_names:
				moved_rock[Vector2i(cell[0], cell[1])] = true
			else:
				kept_rock[Vector2i(cell[0], cell[1])] = true
	var by_cell: Dictionary = {}
	for tile: Dictionary in map.tiles:
		by_cell[Vector2i(tile.grid_position.x, tile.grid_position.y)] = tile

	# Things a moved rock must keep clear of.
	var keep_clear: Dictionary = {}
	for cell: Vector2i in by_cell:
		var tile: Dictionary = by_cell[cell]
		if tile.surface_type == "road" or tile.has("ramp_direction") or (int(tile.height_level) != 0 and not moved_rock.has(cell)):
			keep_clear[cell] = "road/ramp/height"
	for id: String in map.markers:
		var marker: Dictionary = map.markers[id]
		keep_clear[_world_to_cell(Vector2(marker.x, marker.y))] = "marker " + id
	for deck: Dictionary in presentation.get("authored_landing_decks", []):
		var size := Vector2(deck.size[0], deck.size[1])
		var rect := Rect2(Vector2(deck.center[0], deck.center[1]) - size * 0.5, size)
		for cell: Vector2i in by_cell:
			if rect.has_point(HEX.axial_to_plane(Vector2(cell))):
				keep_clear[cell] = "deck " + String(deck.id)

	# 1. Release the old cells.
	var freed: Array[Vector2i] = []
	var resolid: Array[Vector2i] = []
	for cell: Vector2i in by_cell:
		var tile: Dictionary = by_cell[cell]
		if bool(tile.walkable) and int(tile.height_level) == 0:
			continue
		if kept_rock.has(cell) or not (moved_rock.has(cell) or _covered(old_shapes, cell)):
			continue
		# Terrace and ramp heights belong to the ground, not to a moved rock.
		if int(tile.height_level) > 0 and not moved_rock.has(cell):
			continue
		var kept: Array = kept_blockers.filter(func(blocker: Dictionary) -> bool: return AUTHORING.footprint_contains(blocker, cell))
		if not kept.is_empty() and not moved_rock.has(cell) and int(tile.height_level) == 0:
			continue
		_clear(tile)
		if kept.is_empty():
			freed.append(cell)
		else:
			_stamp(tile, kept)
			resolid.append(cell)

	# 2. Stamp the new cells, refusing any conflict.
	var placed: Array[Vector2i] = []
	var conflicts: Array = []
	for blocker: Dictionary in new_blockers:
		for cell: Vector2i in _cells_under(blocker, by_cell):
			placed.append(cell)
		for cell: Vector2i in _cells_under(blocker, by_cell, CLEARANCE):
			var tile: Dictionary = by_cell.get(cell, {})
			if tile.is_empty():
				conflicts.append([blocker.id, cell, "outside map"])
			elif keep_clear.has(cell):
				conflicts.append([blocker.id, cell, keep_clear[cell]])
			elif not bool(tile.walkable) and not _covered(new_blockers, cell) and not moved_rock.has(cell) and not _covered(old_shapes, cell):
				conflicts.append([blocker.id, cell, "occupied"])
	for cell: Vector2i in placed:
		var tile: Dictionary = by_cell[cell]
		_clear(tile)
		_stamp(tile, facts.blockers.filter(func(blocker: Dictionary) -> bool: return AUTHORING.footprint_contains(blocker, cell)))
	if not conflicts.is_empty():
		push_error("Relocated rocks conflict: " + str(conflicts.slice(0, 12)))
		print("CONFLICTS ", conflicts.size(), " ", conflicts.slice(0, 40))
		quit(1)
		return

	# 3. Generator cover rule for open ground next to every touched cell.
	var touched: Dictionary = {}
	for cell: Vector2i in freed + resolid + placed:
		touched[cell] = true
		for direction: Vector2i in HEX.neighbor_directions():
			touched[cell + direction] = true
	var recovered := 0
	for cell: Vector2i in touched:
		var tile: Dictionary = by_cell.get(cell, {})
		if tile.is_empty() or not bool(tile.walkable) or tile.has("object_type_id"):
			continue
		var cover := 0
		for direction: Vector2i in HEX.neighbor_directions():
			var adjacent: Dictionary = by_cell.get(cell + direction, {})
			if not adjacent.is_empty() and not bool(adjacent.walkable):
				cover = maxi(cover, mini(50, int(float(adjacent.get("cover_value", 0)) * 0.65)))
		if int(tile.cover_value) != cover:
			tile.cover_value = cover
			recovered += 1
	for key: String in ["rock_surface_cells", "rock_body_cells"]:
		presentation[key] = Array(presentation.get(key, [])).filter(func(cell: Array) -> bool:
			return String(cell[3]).get_slice("/", 0) not in moved_names)
	presentation[LAYOUT.PLATEAU_LAYOUT_KEY] = plateaus
	print("GM01_YARD_PLATEAUS_MOVED freed=", freed.size(), " resolid=", resolid.size(), " placed=", placed.size(), " cover_updates=", recovered)
	var file := FileAccess.open(args[1], FileAccess.WRITE)
	if file == null or not file.store_string(JSON.stringify(map, "\t", false) + "\n"):
		quit(2)
		return
	quit()


func _world_to_cell(world: Vector2) -> Vector2i:
	var s := world.x / 64.0
	var c := world.y / 32.0
	return HEX.round_axial(HEX.plane_to_axial(Vector2((s + c) * 0.5, (c - s) * 0.5)))


## Cells whose hex touches the blocker, optionally widened by `ring` hexes.
func _cells_under(blocker: Dictionary, by_cell: Dictionary, ring := 0) -> Array[Vector2i]:
	var rect: Rect2 = blocker.rect
	var result: Array[Vector2i] = []
	var low := HEX.round_axial(HEX.plane_to_axial(rect.position)) - Vector2i(ring + 4, ring + 4)
	var high := HEX.round_axial(HEX.plane_to_axial(rect.end)) + Vector2i(ring + 4, ring + 4)
	for r in range(low.y, high.y + 1):
		for q in range(low.x - 8 - ring, high.x + 8 + ring):
			var cell := Vector2i(q, r)
			if ring == 0:
				if AUTHORING.footprint_contains(blocker, cell):
					result.append(cell)
			elif HEX.axial_to_plane(Vector2(cell)).distance_to(_closest(rect, HEX.axial_to_plane(Vector2(cell)))) <= float(ring) + 0.6:
				result.append(cell)
	return result


func _closest(rect: Rect2, point: Vector2) -> Vector2:
	return Vector2(clampf(point.x, rect.position.x, rect.end.x), clampf(point.y, rect.position.y, rect.end.y))


func _clear(tile: Dictionary) -> void:
	tile.merge({"type_id": "ground_flat", "walkable": true, "blocks_los": false, "cover_value": 0,
		"height_level": 0, "object_height": 0, "surface_type": "sand", "edge_type": "none"}, true)
	tile.erase("object_type_id")
	tile.erase("ramp_direction")


## Same stamp as build_gm01_frontier.compose_payload for a solid footprint.
func _stamp(tile: Dictionary, blockers: Array) -> void:
	tile.merge({"object_type_id": AUTHORING.SOLID_TYPE, "walkable": false}, true)
	for blocker: Dictionary in blockers:
		tile.blocks_los = bool(tile.blocks_los) or bool(blocker.get("blocks_los", true))
		tile.object_height = maxi(int(tile.object_height), int(blocker.get("object_height", 1)))
		tile.cover_value = maxi(int(tile.cover_value), int(blocker.get("cover_value", 0)))


func _covered(records: Array, cell: Vector2i) -> bool:
	for record: Dictionary in records:
		if AUTHORING.footprint_contains(record, cell):
			return true
	return false

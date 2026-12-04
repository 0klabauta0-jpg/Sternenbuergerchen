class_name TerrainRegistry
extends Node

const TERRAIN_TILE_DATA_SCRIPT: GDScript = preload("res://scripts/terrain/terrain_tile_data.gd")
const HEX_GRID_SCRIPT: GDScript = preload("res://scripts/terrain/hex_grid.gd")
const HEX_CORRIDOR_CACHE_SCRIPT = preload("res://scripts/terrain/hex_corridor_topology_cache.gd")
const COVER_RADIUS_BUCKET_WORLD_SIZE: float = 256.0
const HEX_NEIGHBOR_CACHE_CAPACITY := 4096

var _tiles: Dictionary = {}
var _tile_id_lookup: Dictionary = {}
var _sorted_tiles_cache: Array = []
var _sorted_tiles_cache_dirty: bool = true
var _revision: int = 0
## Reviewfix P2: steigt NUR bei Aenderungen, die Verbindungen des begehbaren Bodens oeffnen koennen (Kacheln, Hoehen, Rampen, Raster,
## ein Feld wird begehbar). Deckung/Sicht/Objekthoehe und reines Schliessen aendern sie nicht; _revision steigt weiterhin bei allem.
var _navigation_open_revision: int = 0
var _dirty_grid_lookup: Dictionary = {}
var _runtime_tile_overrides: Dictionary = {}
var _grid_origin_world: Vector2 = Vector2.ZERO
var _half_tile_width: float = 64.0
var _half_tile_height: float = 32.0
var _grid_topology: String = "square8"
var _cover_radius_index_dirty: bool = true
var _cover_radius_index_tiles: Array = []
var _cover_radius_index_buckets: Dictionary = {}
var _cover_radius_index_has_non_finite_positions: bool = false
var _hex_neighbor_cache: Dictionary = {}
var _hex_neighbor_cache_keys: Array[Vector2i] = []
var _hex_neighbor_cache_cursor := 0
var _hex_neighbor_cache_hits := 0
var _hex_neighbor_cache_builds := 0
var _hex_corridor_topology_cache = HEX_CORRIDOR_CACHE_SCRIPT.new()
var _checkpoint_prepared:Dictionary={}
var _checkpoint_fingerprint_revision:=-1
var _checkpoint_fingerprint:=""


func configure_iso_grid(grid_origin_world: Vector2, half_tile_width: float, half_tile_height: float, grid_topology: String = "square8") -> void:
	if grid_topology != "square8" and grid_topology != HEX_GRID_SCRIPT.TOPOLOGY_ID:
		push_warning("TerrainRegistry rejects unsupported grid_topology '%s'." % grid_topology)
		return
	var topology_changed: bool = _grid_topology != grid_topology
	var metric_changed: bool = _grid_origin_world!=grid_origin_world or _half_tile_width!=maxf(half_tile_width,0.001) or _half_tile_height!=maxf(half_tile_height,0.001)
	_grid_topology = grid_topology
	_grid_origin_world = grid_origin_world
	_half_tile_width = maxf(half_tile_width, 0.001)
	_half_tile_height = maxf(half_tile_height, 0.001)
	if topology_changed or metric_changed:
		_bump_revision()
	if topology_changed:
		_navigation_open_revision += 1


func get_grid_topology() -> String:
	return _grid_topology


## Derived bidirectional foot topology only; occupancy and promises live in
## SimulationRoot. Revision tags invalidate lazily without a whole-cache clear.
func get_legal_hex_neighbors(grid: Vector2i) -> Array[Vector2i]:
	var neighbors: Array[Vector2i] = []
	if _grid_topology != HEX_GRID_SCRIPT.TOPOLOGY_ID:
		return neighbors
	var cached: Dictionary = _hex_neighbor_cache.get(grid,{})
	if not cached.is_empty() and int(cached["revision"]) == _revision:
		_hex_neighbor_cache_hits+=1
		return cached["neighbors"].duplicate()
	_hex_neighbor_cache_builds+=1
	if is_walkable(grid):
		var from_tile = get_tile_at_grid(grid)
		for direction in HEX_GRID_SCRIPT.DIRECTIONS:
			var next: Vector2i = grid+direction
			if not is_walkable(next):continue
			var to_tile = get_tile_at_grid(next)
			if TERRAIN_TILE_DATA_SCRIPT.allows_registry_step(from_tile,to_tile,true,true) and TERRAIN_TILE_DATA_SCRIPT.allows_registry_step(to_tile,from_tile,true,true):
				neighbors.append(next)
	if not _hex_neighbor_cache.has(grid):
		if _hex_neighbor_cache_keys.size()<HEX_NEIGHBOR_CACHE_CAPACITY:
			_hex_neighbor_cache_keys.append(grid)
		else:
			_hex_neighbor_cache.erase(_hex_neighbor_cache_keys[_hex_neighbor_cache_cursor])
			_hex_neighbor_cache_keys[_hex_neighbor_cache_cursor]=grid
			_hex_neighbor_cache_cursor=(_hex_neighbor_cache_cursor+1)%HEX_NEIGHBOR_CACHE_CAPACITY
	_hex_neighbor_cache[grid]={"revision":_revision,"neighbors":neighbors}
	return neighbors.duplicate()


func get_hex_neighbor_cache_audit_snapshot() -> Dictionary:
	return {"entry_count":_hex_neighbor_cache.size(),"capacity":HEX_NEIGHBOR_CACHE_CAPACITY,
		"hits":_hex_neighbor_cache_hits,"builds":_hex_neighbor_cache_builds,
		"revision":_revision,"derived_only":true}


## Complete derived components, never occupancy or corridor-group truth.
func get_hex_corridor_topology(grid_points: Array, node_budget: int = 64) -> Dictionary:
	var result: Dictionary = _hex_corridor_topology_cache.query(self,grid_points,node_budget)
	var current_complete: bool = bool(result.get("ok",false))
	for grid in grid_points:
		if result.get("pending_grid_points",[]).has(grid):current_complete=false
	result["query_complete"]=current_complete
	return result


func are_grid_neighbors(a: Vector2i, b: Vector2i) -> bool:
	if _grid_topology == HEX_GRID_SCRIPT.TOPOLOGY_ID:
		return HEX_GRID_SCRIPT.are_neighbors(a, b)
	var delta: Vector2i = b - a
	return delta != Vector2i.ZERO and absi(delta.x) <= 1 and absi(delta.y) <= 1


func get_grid_line(from_grid: Vector2i, to_grid: Vector2i) -> Array[Vector2i]:
	if _grid_topology == HEX_GRID_SCRIPT.TOPOLOGY_ID:
		return HEX_GRID_SCRIPT.line(from_grid, to_grid)
	var result: Array[Vector2i] = []
	var delta: Vector2i = to_grid - from_grid
	var steps: int = maxi(absi(delta.x), absi(delta.y))
	if steps == 0:
		result.append(from_grid)
		return result
	for index in range(steps + 1):
		var point: Vector2i = Vector2i(Vector2(from_grid).lerp(Vector2(to_grid), float(index) / float(steps)).round())
		if result.is_empty() or result[-1] != point:
			result.append(point)
	return result


func get_movement_distance(from_world: Vector2, to_world: Vector2) -> float:
	if _grid_topology != HEX_GRID_SCRIPT.TOPOLOGY_ID:
		return from_world.distance_to(to_world)
	var from_plane: Vector2 = HEX_GRID_SCRIPT.axial_to_plane(world_to_grid_float(from_world))
	var to_plane: Vector2 = HEX_GRID_SCRIPT.axial_to_plane(world_to_grid_float(to_world))
	return from_plane.distance_to(to_plane) * Vector2(_half_tile_width, _half_tile_height).length()


func clear_tiles() -> void:
	_tiles.clear()
	_tile_id_lookup.clear()
	_sorted_tiles_cache.clear()
	_sorted_tiles_cache_dirty = true
	_dirty_grid_lookup.clear()
	_runtime_tile_overrides.clear()
	_cover_radius_index_tiles.clear()
	_cover_radius_index_buckets.clear()
	_cover_radius_index_dirty = true
	_navigation_open_revision += 1
	_bump_revision()


func register_tile(tile_data) -> void:
	if tile_data == null or not tile_data.has_method("is_valid") or not bool(tile_data.call("is_valid")):
		push_warning("TerrainRegistry.register_tile expects a valid TerrainTileData.")
		return

	var grid_position: Vector2i = Vector2i(tile_data.grid_position)
	if _tiles.has(grid_position):
		_remove_tile_id_index(_tiles[grid_position])
	_tiles[grid_position] = tile_data
	_index_tile_id(tile_data)
	_cover_radius_index_dirty = true
	_sorted_tiles_cache_dirty = true
	_mark_dirty_grid(grid_position)
	_navigation_open_revision += 1
	_bump_revision()


## The home construction owner updates existing objects. Validate every
## expected binding before writing; no callbacks or yields occur in this batch.
func apply_home_construction_tiles(changes: Array) -> Dictionary:
	var seen: Dictionary = {}
	var grids: Array = []
	for change in changes:
		if not change is Dictionary or not change.get("grid") is Vector2i or not change.get("values") is Dictionary:
			return {"ok": false, "reason": "terrain_batch_invalid"}
		var grid: Vector2i = change.grid
		var tile: Variant = change.get("tile")
		var values: Dictionary = change.values
		if seen.has(grid) or typeof(tile) != TYPE_OBJECT or not is_instance_valid(tile) or _tiles.get(grid) != tile:
			return {"ok": false, "reason": "terrain_batch_conflict"}
		# Only the concrete value type is callback-free; an arbitrary registered
		# object could run setters while the transaction is partially applied.
		if tile.get_script() != TERRAIN_TILE_DATA_SCRIPT or tile.grid_position != grid:
			return {"ok": false, "reason": "terrain_batch_conflict"}
		if values.size() != 4 or not values.get("walkable") is bool or not values.get("blocks_los") is bool or typeof(values.get("cover_value")) != TYPE_INT or typeof(values.get("object_height")) != TYPE_INT:
			return {"ok": false, "reason": "terrain_batch_invalid"}
		if values.cover_value < 0 or values.cover_value > 100 or values.object_height < 0 or values.object_height > 3:
			return {"ok": false, "reason": "terrain_batch_invalid"}
		seen[grid] = true
		grids.append(grid)
	for change: Dictionary in changes:
		var tile = change.tile
		var values: Dictionary = change.values
		tile.walkable = values.walkable
		tile.blocks_los = values.blocks_los
		tile.cover_value = values.cover_value
		tile.object_height = values.object_height
	notify_tile_data_changed(grids)
	return {"ok": true}


func notify_tile_data_changed(changed_grids: Array = []) -> void:
	_rebuild_tile_id_lookup()
	_cover_radius_index_dirty = true
	_sorted_tiles_cache_dirty = true
	if changed_grids.is_empty():
		for grid_variant in _tiles.keys():
			_mark_dirty_grid(Vector2i(grid_variant))
	else:
		for grid_variant in changed_grids:
			if typeof(grid_variant) == TYPE_VECTOR2I:
				_mark_dirty_grid(Vector2i(grid_variant))
			elif typeof(grid_variant) == TYPE_VECTOR2:
				_mark_dirty_grid(Vector2i(roundi(Vector2(grid_variant).x), roundi(Vector2(grid_variant).y)))
	# Kachelwerte (begehbar, Hoehe, Rampe) koennen sich geaendert haben: konservativ wie "oeffnend".
	_navigation_open_revision += 1
	_bump_revision()


func get_revision() -> int:
	return _revision


## Revision der oeffnenden Begehbarkeitsaenderungen (siehe _navigation_open_revision). Abgeleitete Erreichbarkeitsdaten
## (terrain_connectivity.gd) sind an sie gebunden, nicht an get_revision().
func get_navigation_open_revision() -> int:
	return _navigation_open_revision


func get_dirty_grid_positions() -> Array:
	var grids: Array = _dirty_grid_lookup.keys()
	grids.sort_custom(_is_grid_before)
	return grids


func clear_dirty_grid_positions() -> void:
	_dirty_grid_lookup.clear()


func get_tile_at_grid(grid_pos: Vector2i):
	if not _tiles.has(grid_pos):
		return null

	return _tiles[grid_pos]


func set_runtime_tile_overrides(overrides: Array) -> void:
	var next_overrides: Dictionary = {}
	for override_variant in overrides:
		if typeof(override_variant) != TYPE_DICTIONARY:
			continue
		var sanitized: Dictionary = _sanitize_runtime_tile_override(Dictionary(override_variant))
		if sanitized.is_empty():
			continue
		next_overrides[Vector2i(sanitized.get("grid_position", Vector2i.ZERO))] = sanitized

	for grid_variant in _runtime_tile_overrides.keys():
		_mark_dirty_grid(Vector2i(grid_variant))
	for grid_variant in next_overrides.keys():
		_mark_dirty_grid(Vector2i(grid_variant))
	if _overrides_may_open_walkability(_runtime_tile_overrides, next_overrides):
		_navigation_open_revision += 1
	_runtime_tile_overrides = next_overrides
	_bump_revision()


func clear_runtime_tile_overrides() -> void:
	if _runtime_tile_overrides.is_empty():
		return
	for grid_variant in _runtime_tile_overrides.keys():
		_mark_dirty_grid(Vector2i(grid_variant))
	if _overrides_may_open_walkability(_runtime_tile_overrides, {}):
		_navigation_open_revision += 1
	_runtime_tile_overrides.clear()
	_bump_revision()


func has_runtime_tile_override(grid_pos: Vector2i) -> bool:
	return _runtime_tile_overrides.has(grid_pos)


func get_runtime_tile_override(grid_pos: Vector2i) -> Dictionary:
	if not _runtime_tile_overrides.has(grid_pos):
		return {}
	return Dictionary(_runtime_tile_overrides.get(grid_pos, {})).duplicate(true)


func get_checkpoint_grid_frame()->Dictionary:
	return {"topology":_grid_topology,"origin":[_grid_origin_world.x,_grid_origin_world.y],"half_width":_half_tile_width,"half_height":_half_tile_height}


func get_checkpoint_map_fingerprint()->String:
	if _checkpoint_fingerprint_revision==_revision:return _checkpoint_fingerprint
	var rows:Array=[]
	for tile in get_sorted_tiles():
		rows.append([tile.grid_position.x,tile.grid_position.y,tile.height_level,tile.ramp_direction,tile.explicit_hex_ramps,tile.walkable,tile.blocks_los,tile.cover_value,tile.object_height,tile.surface_type,tile.regional_grade])
	_checkpoint_fingerprint=JSON.stringify([get_checkpoint_grid_frame(),rows]).sha256_text()
	_checkpoint_fingerprint_revision=_revision
	return _checkpoint_fingerprint


func export_checkpoint_overrides()->Array:
	var result:Array=[]
	var grids:Array=_runtime_tile_overrides.keys()
	grids.sort_custom(func(a:Vector2i,b:Vector2i)->bool:return a.x<b.x or (a.x==b.x and a.y<b.y))
	for grid in grids:
		var value:Dictionary=_runtime_tile_overrides[grid].duplicate(true)
		value.grid_position=[grid.x,grid.y]
		result.append(value)
	return result


class PreparedCheckpointTerrain extends RefCounted:
	pass

func prepare_checkpoint_overrides(values:Array)->Dictionary:
	if values.size()>4096:return {"ok":false,"reason":"checkpoint_terrain_budget"}
	var overrides:Dictionary={}
	for value in values:
		if not value is Dictionary or not value.get("grid_position") is Array or value.grid_position.size()!=2:return {"ok":false,"reason":"checkpoint_terrain_shape"}
		for number in value.grid_position:
			if typeof(number) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(float(number)) or float(number)!=floorf(float(number)) or absf(float(number))>2147470000.0:return {"ok":false,"reason":"checkpoint_terrain_grid"}
		var grid:=Vector2i(int(value.grid_position[0]),int(value.grid_position[1]))
		if overrides.has(grid) or not _tiles.has(grid):return {"ok":false,"reason":"checkpoint_terrain_cell"}
		var parsed:Dictionary={"grid_position":grid}
		for key in value:
			match key:
				"grid_position":pass
				"walkable_override","blocks_los_override":
					if not value[key] is bool:return {"ok":false,"reason":"checkpoint_terrain_value"}
					parsed[key]=value[key]
				"object_height_override","cover_value_override":
					var maximum:int=3 if key=="object_height_override" else 100
					if typeof(value[key]) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(float(value[key])) or float(value[key])!=floorf(float(value[key])) or value[key]<0 or value[key]>maximum:return {"ok":false,"reason":"checkpoint_terrain_value"}
					parsed[key]=int(value[key])
				"source_interaction_id","source_runtime_visual_state":
					if not value[key] is String or value[key].length()>256 or value[key]!=value[key].strip_edges():return {"ok":false,"reason":"checkpoint_terrain_value"}
					parsed[key]=value[key]
				_:return {"ok":false,"reason":"checkpoint_terrain_field"}
		overrides[grid]=parsed
	for id in _checkpoint_prepared.keys():
		if _checkpoint_prepared[id].handle.get_ref()==null:discard_checkpoint_preparation_id(id)
	if _checkpoint_prepared.size()>=32:return {"ok":false,"reason":"checkpoint_terrain_capacity"}
	var target=get_script().new()
	target._tiles=_tiles.duplicate(false);target._tile_id_lookup=_tile_id_lookup.duplicate(false)
	target._grid_origin_world=_grid_origin_world;target._half_tile_width=_half_tile_width;target._half_tile_height=_half_tile_height;target._grid_topology=_grid_topology
	target._runtime_tile_overrides=overrides
	target._revision=_revision+(0 if overrides==_runtime_tile_overrides else 1)
	var handle:=PreparedCheckpointTerrain.new()
	_checkpoint_prepared[handle.get_instance_id()]={"handle":weakref(handle),"source_revision":_revision,"fingerprint":get_checkpoint_map_fingerprint(),"target":target}
	return {"ok":true,"prepared":handle}


func get_checkpoint_target_registry(prepared:RefCounted)->Node:
	if not validate_checkpoint_preparation(prepared).get("ok",false):return null
	return _checkpoint_prepared[prepared.get_instance_id()].target


func validate_checkpoint_preparation(prepared:RefCounted)->Dictionary:
	var record:Dictionary=_checkpoint_prepared.get(prepared.get_instance_id(),{}) if prepared!=null else {}
	if record.is_empty() or record.handle.get_ref()!=prepared or record.source_revision!=_revision or record.fingerprint!=get_checkpoint_map_fingerprint() or not is_instance_valid(record.target):return {"ok":false,"reason":"checkpoint_terrain_changed"}
	return {"ok":true}


func _publish_checkpoint_preparation(prepared:RefCounted)->void:
	var target=_checkpoint_prepared[prepared.get_instance_id()].target
	for grid in _runtime_tile_overrides:_dirty_grid_lookup[grid]=true
	for grid in target._runtime_tile_overrides:_dirty_grid_lookup[grid]=true
	if _overrides_may_open_walkability(_runtime_tile_overrides,target._runtime_tile_overrides):_navigation_open_revision+=1
	_runtime_tile_overrides=target._runtime_tile_overrides.duplicate(true)
	_revision=target._revision
	_hex_neighbor_cache={};_hex_neighbor_cache_keys=[];_hex_neighbor_cache_cursor=0
	_cover_radius_index_dirty=true
	_checkpoint_fingerprint_revision=-1


func discard_checkpoint_preparation_id(id:int)->void:
	if not _checkpoint_prepared.has(id):return
	var target=_checkpoint_prepared[id].target
	_checkpoint_prepared.erase(id)
	if is_instance_valid(target):target.free()


func _notification(what:int)->void:
	if what==NOTIFICATION_PREDELETE:
		for id in _checkpoint_prepared.keys():discard_checkpoint_preparation_id(id)


func get_tile_by_id(tile_id: String):
	var normalized_id: String = _normalize_tile_id(tile_id)
	if normalized_id.is_empty():
		return null

	var indexed_tile = _tile_id_lookup.get(normalized_id, null)
	if indexed_tile != null:
		if _normalize_tile_id(String(indexed_tile.tile_id)) == normalized_id:
			return indexed_tile
		_tile_id_lookup.erase(normalized_id)

	for tile_data in _tiles.values():
		if _normalize_tile_id(String(tile_data.tile_id)) == normalized_id:
			_tile_id_lookup[normalized_id] = tile_data
			return tile_data
	return null


func get_tile_id_at_grid(grid_pos: Vector2i) -> String:
	var tile_data = get_tile_at_grid(grid_pos)
	if tile_data == null:
		return ""
	return String(tile_data.tile_id)


func get_tile_at_world(world_pos: Vector2):
	var exact_grid: Vector2i = world_to_grid(world_pos)
	if _tiles.has(exact_grid):
		return _tiles[exact_grid]

	var nearest_tile = null
	var nearest_distance: float = INF
	for tile_data in _tiles.values():
		var distance_to_tile: float = world_pos.distance_squared_to(tile_data.world_position)
		if distance_to_tile >= nearest_distance:
			continue

		nearest_distance = distance_to_tile
		nearest_tile = tile_data

	return nearest_tile


func get_all_tiles() -> Array:
	return _tiles.values()


func get_tile_count() -> int:
	return _tiles.size()


func get_sorted_tiles() -> Array:
	if _sorted_tiles_cache_dirty:
		_sorted_tiles_cache = _tiles.values()
		_sorted_tiles_cache.sort_custom(func(a, b) -> bool:
			return _is_grid_before(Vector2i(a.grid_position), Vector2i(b.grid_position))
		)
		_sorted_tiles_cache_dirty = false
	return _sorted_tiles_cache.duplicate()


func is_walkable(grid_pos: Vector2i) -> bool:
	var tile_data = get_tile_at_grid(grid_pos)
	if tile_data == null:
		return false

	var override: Dictionary = _runtime_tile_overrides.get(grid_pos, {})
	if override.has("walkable_override"):
		return bool(override.get("walkable_override", false))
	return bool(tile_data.walkable)


func blocks_los_at_grid(grid_pos: Vector2i) -> bool:
	var tile_data = get_tile_at_grid(grid_pos)
	if tile_data == null:
		return false

	var override: Dictionary = _runtime_tile_overrides.get(grid_pos, {})
	if override.has("blocks_los_override"):
		return bool(override.get("blocks_los_override", false))
	return bool(tile_data.blocks_los)


func get_object_height_at_grid(grid_pos: Vector2i) -> int:
	var tile_data = get_tile_at_grid(grid_pos)
	if tile_data == null:
		return 0

	var override: Dictionary = _runtime_tile_overrides.get(grid_pos, {})
	if override.has("object_height_override"):
		return int(override.get("object_height_override", 0))
	return int(tile_data.object_height)


func get_nearest_walkable_grid(world_pos: Vector2) -> Variant:
	if _tiles.size() >= 512 * 256 and _grid_topology == HEX_GRID_SCRIPT.TOPOLOGY_ID and world_pos.is_finite():
		for radius: float in [256.0, 512.0, 1024.0]:
			var candidate: Variant = _nearest_walkable_in_tiles(world_pos, _get_cover_radius_candidates(world_pos, radius))
			if _cover_radius_index_has_non_finite_positions:
				return candidate
			if typeof(candidate) == TYPE_VECTOR2I:
				var distance_squared: float = world_pos.distance_squared_to(_tiles[candidate].world_position)
				# Any omitted bucket is outside this square, hence at least
				# radius away. Keep the original tolerance and insertion order.
				if distance_squared + 0.001 < radius * radius:
					return candidate
	return _nearest_walkable_in_tiles(world_pos, _tiles.values())


func prepare_spatial_queries() -> void:
	if _tiles.size() >= 512 * 256 and _cover_radius_index_dirty:
		_rebuild_cover_radius_index()


func _nearest_walkable_in_tiles(world_pos: Vector2, tiles: Array) -> Variant:
	var nearest_grid: Variant = null
	var nearest_distance: float = INF
	for tile_data in tiles:
		var grid_position: Vector2i = Vector2i(tile_data.grid_position)
		var distance_to_tile: float = world_pos.distance_squared_to(tile_data.world_position)
		if not _is_nearest_candidate_better(distance_to_tile, grid_position, nearest_distance, nearest_grid):
			continue
		# Read live walkability only when this candidate can replace the winner.
		if not is_walkable(grid_position):
			continue

		nearest_distance = distance_to_tile
		nearest_grid = grid_position

	return nearest_grid


func resolve_walkable_target(world_pos: Vector2) -> Dictionary:
	var target_grid: Vector2i = world_to_grid(world_pos)
	var target_tile = get_tile_at_grid(target_grid)
	if target_tile != null and is_walkable(target_grid):
		return {
			"original_position": world_pos,
			"original_grid": target_grid,
			"target_walkable": true,
			"replacement_grid": target_grid,
			"replacement_position": world_pos,
			"blocked_grid": null,
			"blocked_position": null,
			"blocker_reason": "",
		}
	var replacement_grid: Variant = get_nearest_walkable_grid(world_pos)
	if typeof(replacement_grid) != TYPE_VECTOR2I:
		return {
			"original_position": world_pos,
			"original_grid": target_grid,
			"target_walkable": false,
			"replacement_grid": null,
			"replacement_position": world_pos,
			"blocked_grid": target_grid,
			"blocked_position": target_tile.world_position if target_tile != null else world_pos,
			"blocker_reason": "no_walkable_replacement",
		}
	return {
		"original_position": world_pos,
		"original_grid": target_grid,
		"target_walkable": false,
		"replacement_grid": replacement_grid,
		"replacement_position": grid_to_world(replacement_grid),
		"blocked_grid": target_grid,
		"blocked_position": target_tile.world_position if target_tile != null else world_pos,
		"blocker_reason": "target_not_walkable" if target_tile != null else "target_tile_missing",
	}


func get_cover_at(grid_pos: Vector2i) -> int:
	var tile_data = get_tile_at_grid(grid_pos)
	if tile_data == null:
		return 0

	var override: Dictionary = _runtime_tile_overrides.get(grid_pos, {})
	if override.has("cover_value_override"):
		return int(override.get("cover_value_override", 0))
	return int(tile_data.cover_value)


func get_cover_at_world(world_pos: Vector2) -> int:
	var tile_data = get_tile_at_world(world_pos)
	if tile_data == null:
		return 0

	return get_cover_at(Vector2i(tile_data.grid_position))


func get_height_at(grid_pos: Vector2i) -> int:
	var tile_data = get_tile_at_grid(grid_pos)
	if tile_data == null:
		return 0

	return int(tile_data.height_level)


func get_height_at_world(world_pos: Vector2) -> int:
	var tile_data = get_tile_at_world(world_pos)
	if tile_data == null:
		return 0

	return int(tile_data.height_level)


func get_surface_type_at_world(world_pos: Vector2) -> String:
	var tile_data = get_tile_at_world(world_pos)
	if tile_data == null:
		return TERRAIN_TILE_DATA_SCRIPT.DEFAULT_SURFACE_TYPE

	return String(tile_data.surface_type)


func get_surface_speed_factor_at_world(world_pos: Vector2) -> float:
	return TERRAIN_TILE_DATA_SCRIPT.get_surface_speed_factor(get_surface_type_at_world(world_pos))


func get_walkable_cover_tiles_in_radius(world_center: Vector2, radius: float) -> Array:
	var radius_sq: float = radius * radius
	var result: Array = []
	for tile_data in _get_cover_radius_candidates(world_center, radius):
		if world_center.distance_squared_to(tile_data.world_position) > radius_sq:
			continue
		var grid_position: Vector2i = Vector2i(tile_data.grid_position)
		if not is_walkable(grid_position):
			continue
		if get_cover_at(grid_position) <= 0:
			continue
		result.append(tile_data)
	return result


func _get_cover_radius_candidates(world_center: Vector2, radius: float) -> Array:
	if _cover_radius_index_dirty:
		_rebuild_cover_radius_index()
	# Preserve the previous floating-point filter for non-finite authored inputs.
	if not world_center.is_finite() or not is_finite(radius) or _cover_radius_index_has_non_finite_positions:
		return _tiles.values()
	var extent: float = absf(radius)
	# Broad queries are cheaper as one ordered traversal than many empty bucket
	# lookups. This also avoids unbounded loops for extremely large radii.
	if extent > COVER_RADIUS_BUCKET_WORLD_SIZE * float(maxi(_cover_radius_index_buckets.size(), 1)):
		return _tiles.values()
	var minimum: Vector2i = _cover_radius_bucket(world_center - Vector2(extent, extent))
	var maximum: Vector2i = _cover_radius_bucket(world_center + Vector2(extent, extent))
	var bucket_count: int = (maximum.x - minimum.x + 1) * (maximum.y - minimum.y + 1)
	if bucket_count > maxi(_cover_radius_index_buckets.size() * 2, 1):
		return _tiles.values()
	var indices: Array = []
	for bucket_y in range(minimum.y, maximum.y + 1):
		for bucket_x in range(minimum.x, maximum.x + 1):
			indices.append_array(Array(_cover_radius_index_buckets.get(Vector2i(bucket_x, bucket_y), [])))
	# Bucket order must never change the old dictionary-insertion tie breaker.
	indices.sort()
	var candidates: Array = []
	for index in indices:
		candidates.append(_cover_radius_index_tiles[int(index)])
	return candidates


func _rebuild_cover_radius_index() -> void:
	_cover_radius_index_tiles = _tiles.values()
	_cover_radius_index_buckets.clear()
	_cover_radius_index_has_non_finite_positions = false
	for index in range(_cover_radius_index_tiles.size()):
		var tile_data = _cover_radius_index_tiles[index]
		var position: Vector2 = tile_data.world_position
		if not position.is_finite():
			_cover_radius_index_has_non_finite_positions = true
			continue
		var bucket: Vector2i = _cover_radius_bucket(position)
		var indices: Array = Array(_cover_radius_index_buckets.get(bucket, []))
		indices.append(index)
		_cover_radius_index_buckets[bucket] = indices
	_cover_radius_index_dirty = false


func _cover_radius_bucket(position: Vector2) -> Vector2i:
	return Vector2i(floori(position.x / COVER_RADIUS_BUCKET_WORLD_SIZE), floori(position.y / COVER_RADIUS_BUCKET_WORLD_SIZE))


func world_to_grid(world_pos: Vector2) -> Vector2i:
	var grid_position: Vector2 = world_to_grid_float(world_pos)
	if _grid_topology == HEX_GRID_SCRIPT.TOPOLOGY_ID:
		return HEX_GRID_SCRIPT.round_axial(grid_position)
	return Vector2i(roundi(grid_position.x), roundi(grid_position.y))


func world_to_grid_float(world_pos: Vector2) -> Vector2:
	var delta: Vector2 = world_pos - _grid_origin_world
	var grid_x: float = ((delta.y / _half_tile_height) + (delta.x / _half_tile_width)) * 0.5
	var grid_y: float = ((delta.y / _half_tile_height) - (delta.x / _half_tile_width)) * 0.5
	if _grid_topology == HEX_GRID_SCRIPT.TOPOLOGY_ID:
		return HEX_GRID_SCRIPT.plane_to_axial(Vector2(grid_x, grid_y))
	return Vector2(grid_x, grid_y)


func grid_to_world(grid_pos: Vector2i) -> Vector2:
	if _grid_topology == HEX_GRID_SCRIPT.TOPOLOGY_ID:
		var plane: Vector2 = HEX_GRID_SCRIPT.axial_to_plane(Vector2(grid_pos))
		return Vector2(
			_grid_origin_world.x + ((plane.x - plane.y) * _half_tile_width),
			_grid_origin_world.y + ((plane.x + plane.y) * _half_tile_height)
		)
	return Vector2(
		_grid_origin_world.x + (float(grid_pos.x - grid_pos.y) * _half_tile_width),
		_grid_origin_world.y + (float(grid_pos.x + grid_pos.y) * _half_tile_height)
	)


func _index_tile_id(tile_data) -> void:
	if tile_data == null:
		return
	var normalized_id: String = _normalize_tile_id(String(tile_data.tile_id))
	if normalized_id.is_empty():
		return
	_tile_id_lookup[normalized_id] = tile_data


func _remove_tile_id_index(tile_data) -> void:
	if tile_data == null:
		return
	var normalized_id: String = _normalize_tile_id(String(tile_data.tile_id))
	if normalized_id.is_empty():
		return
	if _tile_id_lookup.get(normalized_id, null) == tile_data:
		_tile_id_lookup.erase(normalized_id)


func _rebuild_tile_id_lookup() -> void:
	_tile_id_lookup.clear()
	for tile_data in _tiles.values():
		_index_tile_id(tile_data)


func _bump_revision() -> void:
	_revision += 1


## true, wenn der Wechsel der Overrides ein Feld begehbar macht, das es vorher nicht war (nur walkable_override zaehlt).
func _overrides_may_open_walkability(old_overrides: Dictionary, new_overrides: Dictionary) -> bool:
	for grid_variant in new_overrides.keys():
		if _override_walkable(grid_variant, new_overrides) and not _override_walkable(grid_variant, old_overrides):
			return true
	for grid_variant in old_overrides.keys():
		if not new_overrides.has(grid_variant) and _override_walkable(grid_variant, {}) and not _override_walkable(grid_variant, old_overrides):
			return true
	return false


func _override_walkable(grid_pos: Vector2i, overrides: Dictionary) -> bool:
	var tile_data = _tiles.get(grid_pos, null)
	if tile_data == null:
		return false
	var override: Dictionary = overrides.get(grid_pos, {})
	if override.has("walkable_override"):
		return bool(override.get("walkable_override", false))
	return bool(tile_data.walkable)


func _mark_dirty_grid(grid_position: Vector2i) -> void:
	_dirty_grid_lookup[grid_position] = true


func _normalize_tile_id(value: String) -> String:
	return value.strip_edges()


func _sanitize_runtime_tile_override(data: Dictionary) -> Dictionary:
	var grid_position: Variant = data.get("grid_position", null)
	if typeof(grid_position) != TYPE_VECTOR2I and typeof(grid_position) != TYPE_VECTOR2:
		return {}
	var normalized_grid: Vector2i = Vector2i(grid_position)
	if not _tiles.has(normalized_grid):
		return {}

	var sanitized: Dictionary = {
		"grid_position": normalized_grid,
	}
	if data.has("walkable_override"):
		sanitized["walkable_override"] = bool(data.get("walkable_override", false))
	if data.has("blocks_los_override"):
		sanitized["blocks_los_override"] = bool(data.get("blocks_los_override", false))
	if data.has("object_height_override"):
		sanitized["object_height_override"] = clampi(int(data.get("object_height_override", 0)), 0, 3)
	if data.has("cover_value_override"):
		sanitized["cover_value_override"] = clampi(int(data.get("cover_value_override", 0)), 0, 100)
	sanitized["source_interaction_id"] = String(data.get("source_interaction_id", "")).strip_edges()
	sanitized["source_runtime_visual_state"] = String(data.get("source_runtime_visual_state", "")).strip_edges().to_lower()
	return sanitized


func _is_grid_before(a: Vector2i, b: Vector2i) -> bool:
	if a.x == b.x:
		return a.y < b.y
	return a.x < b.x


func _is_nearest_candidate_better(distance_to_tile: float, grid_position: Vector2i, nearest_distance: float, nearest_grid: Variant) -> bool:
	if typeof(nearest_grid) != TYPE_VECTOR2I:
		return true
	if distance_to_tile < nearest_distance - 0.001:
		return true
	if absf(distance_to_tile - nearest_distance) <= 0.001:
		return _is_grid_before(grid_position, Vector2i(nearest_grid))
	return false


func get_stand_height_at(grid_pos: Vector2i) -> float:
	return TERRAIN_TILE_DATA_SCRIPT.stand_height(get_tile_at_grid(grid_pos))


func get_stand_height_at_world(world_pos: Vector2) -> float:
	return TERRAIN_TILE_DATA_SCRIPT.stand_height(get_tile_at_world(world_pos))

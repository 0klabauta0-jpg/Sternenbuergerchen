extends RefCounted

const HEX = preload("res://scripts/terrain/hex_grid.gd")
const INTERIOR = preload("res://scripts/terrain/gebaeude_innenraum.gd")
const TILE = preload("res://scripts/terrain/terrain_tile_data.gd")
const MAP_DATA = preload("res://scripts/terrain/terrain_map_data.gd")
const PATHFINDER = preload("res://scripts/terrain/terrain_pathfinder.gd")
const MODEL = "res://art/tripo_models_20261124/basis_home_pod_4k_01_geschlossen.glb"
const TALL_DOOR_MODEL = "res://art/homepod_massprobe/homepod_tuer_210.glb"


## Der Mittelpunkt der Stufen bleibt für alle Modellgrößen bei Feld (28, 24).
static func center_for_scale(model_scale: float, cell_size: float) -> Vector2:
	var fixed_step := HEX.axial_to_plane(Vector2(28, 24)) * cell_size
	return fixed_step - Vector2(0.009, 0.438) * model_scale


## Ein flaches Stück Einsatzboden um einen einzelnen Homepod. Das Gebäude wird
## über dieselbe Darstellung und denselben Grundriss wie im Einsatz registriert.
static func build(registry, homepod_center: Vector2, model_scale: float, yaw_degrees: float, cell_size: float, model: String = TALL_DOOR_MODEL) -> Dictionary:
	var map = MAP_DATA.new()
	var presentation := {"props": [{
		"path": model, "center": [homepod_center.x, homepod_center.y],
		"scale": model_scale, "rotation_degrees": yaw_degrees
	}]}
	map.set_place_presentation(presentation)
	var building: Dictionary = INTERIOR.buildings(presentation)[0]
	var footprint: Rect2 = INTERIOR.plane_rect(building, 5.0 * cell_size)
	registry.configure_iso_grid(Vector2.ZERO, 64.0, 32.0, HEX.TOPOLOGY_ID)
	var low: Vector2 = HEX.plane_to_axial(footprint.position / cell_size)
	var high: Vector2 = HEX.plane_to_axial(footprint.end / cell_size)
	for r in range(floori(low.y), ceili(high.y) + 1):
		var q_left: int = floori(footprint.position.x / cell_size - r * 0.5)
		var q_right: int = ceili(footprint.end.x / cell_size - r * 0.5)
		for q in range(q_left, q_right + 1):
			var cell := Vector2i(q, r)
			registry.register_tile(TILE.new({
				"tile_id": "%d_%d" % [q, r], "grid_position": cell,
				"world_position": registry.grid_to_world(cell), "surface_type": "sand"
			}))
	var report: Dictionary = INTERIOR.apply_to_registry(map, registry, cell_size)[building.id]
	registry.prepare_spatial_queries()
	var geometry: Dictionary = INTERIOR.cells(building, cell_size)
	var threshold: Vector2 = geometry.door_plane
	var outward: Vector2 = geometry.door_normal
	var outside := HEX.round_axial(HEX.plane_to_axial(threshold / cell_size + outward * 1.8))
	var side := Vector2(outward.y, -outward.x)
	var stands: Array[Vector2i] = [outside]
	var best_error := INF
	for neighbor in registry.get_legal_hex_neighbors(outside):
		if report.inner.has(neighbor) or report.door.has(neighbor):
			continue
		var offset: Vector2 = HEX.axial_to_plane(Vector2(neighbor - outside))
		var error: float = offset.distance_squared_to(side)
		if error < best_error:
			best_error = error
			stands.resize(2)
			stands[1] = neighbor
	var inside := HEX.round_axial(HEX.plane_to_axial(threshold / cell_size - outward * 2.0))
	report["path"] = PATHFINDER.new().find_path(outside, inside, registry)
	report["inside_target"] = inside
	report["stand_cells"] = stands
	report["door_plane"] = threshold
	report["door_normal"] = outward
	return report

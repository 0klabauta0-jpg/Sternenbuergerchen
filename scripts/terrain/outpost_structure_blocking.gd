extends RefCounted
## Sperre der Aussenposten im Einsatz (Editor E4b). Die Grundflaeche ist dieselbe wie die Editor-Huelle aus E4:
## footprint_m x scale aus data/visual/outpost_structure_models.json, um rotation_y_deg gedreht, als achsenparalleles
## Rechteck um die Gebaeudemitte (Marke + offset). Es gibt keine zweite Massquelle. Gesperrt wird nur bei
## "blocks_movement": true im Eintrag.
## Die Sperre entsteht beim Laden des Einsatzes im TerrainRegistry (Wegsuche, native Navigation und Sicht lesen von dort):
## die betroffenen Felder werden dort durch Kopien ersetzt (nicht begehbar, Sicht gesperrt, Objekthoehe block_height).
## Die Karte (TerrainMapData, Datei) bleibt unveraendert; die 3D-Ansicht zeichnet keine Zusatzbloecke.
const MODELS: GDScript = preload("res://scripts/terrain/outpost_structure_models.gd")
const HEX_GRID_SCRIPT: GDScript = preload("res://scripts/terrain/hex_grid.gd")
const TILE_SCRIPT: GDScript = preload("res://scripts/terrain/terrain_tile_data.gd")
const MAPPING_PATH: String = "res://data/terrain_3d_asset_mapping.json"
const INNENRAUM: GDScript = preload("res://scripts/terrain/gebaeude_innenraum.gd")


## Zellgroesse der 3D-Ansicht (grid.cell_size der Zuordnung); die Huelle liegt im selben Mass wie die Ansicht.
static func cell_size() -> float:
	if not FileAccess.file_exists(MAPPING_PATH):
		return 1.0
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(MAPPING_PATH))
	if not parsed is Dictionary:
		return 1.0
	return float(Dictionary(Dictionary(parsed).get("grid", {})).get("cell_size", 1.0))


## Lage einer Marke in der 3D-Ebene (x, z) wie TerrainMap3DView._world_to_3d_position (Sechseck: axial_to_plane(plane_to_axial(p)) = p).
static func marker_plane(map_data, marker_id: String) -> Vector2:
	var world: Vector2 = map_data.call("get_marker_position", marker_id)
	var origin: Vector2 = map_data.call("get_grid_origin")
	var size: Dictionary = map_data.call("get_tile_size")
	var delta: Vector2 = world - origin
	var half_w: float = float(size.get("half_width", 64.0))
	var half_h: float = float(size.get("half_height", 32.0))
	var plane := Vector2(((delta.y / half_h) + (delta.x / half_w)) * 0.5, ((delta.y / half_h) - (delta.x / half_w)) * 0.5)
	return plane * cell_size()


## Huellen dieser Karte: [{"id", "entry_id", "rect": Rect2 (x/z der 3D-Ebene), "center": Vector2, "block_height": int}].
static func hulls(map_data) -> Array:
	var result: Array = []
	var config: Dictionary = MODELS.load_config()
	if map_data == null or not bool(config.get("enabled", true)):
		return result
	var map_name: String = String(map_data.call("get_map_name"))
	var marker_ids: PackedStringArray = map_data.call("get_marker_ids")
	for entry_variant in Array(config.get("entries", [])):
		var entry: Dictionary = entry_variant
		if not bool(entry.get("blocks_movement", false)):
			continue
		if String(entry.get("map_name", "")) != map_name or not marker_ids.has(String(entry.get("marker_id", ""))):
			continue
		var offset: Array = entry.get("offset", [0.0, 0.0])
		var center: Vector2 = marker_plane(map_data, String(entry.get("marker_id", ""))) + Vector2(float(offset[0]), float(offset[1]))
		var footprint: Array = entry.get("footprint_m", [0.0, 0.0])
		var scale_factor: float = float(entry.get("scale", 1.0))
		var basis := Basis(Vector3.UP, deg_to_rad(float(entry.get("rotation_y_deg", 0.0))))
		var low := Vector2(INF, INF)
		var high := Vector2(-INF, -INF)
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				var p: Vector3 = basis * Vector3(float(footprint[0]) * 0.5 * scale_factor * sx, 0.0, float(footprint[1]) * 0.5 * scale_factor * sz)
				low = Vector2(minf(low.x, p.x), minf(low.y, p.z))
				high = Vector2(maxf(high.x, p.x), maxf(high.y, p.z))
		if not low.is_finite() or not high.is_finite() or high.x <= low.x or high.y <= low.y:
			continue
		result.append({
			"id": String(entry.get("id", "")),
			"entry_id": String(entry.get("id", "")),
			"rect": Rect2(center + low, high - low),
			"center": center,
			"block_height": clampi(int(entry.get("block_height", 3)), 0, 3),
		})
	return result


## Alle Sechseckfelder, deren Mitte in rect liegt (Rect2.has_point wie im Editor-Pruefer). Mass der 3D-Ebene.
static func cells_in_rect(rect: Rect2, cell: float = -1.0) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	var size: float = cell_size() if cell <= 0.0 else cell
	var low: Vector2 = rect.position / size
	var high: Vector2 = rect.end / size
	var row_low: int = floori(2.0 * low.y / HEX_GRID_SCRIPT.SQRT_THREE) - 1
	var row_high: int = ceili(2.0 * high.y / HEX_GRID_SCRIPT.SQRT_THREE) + 1
	for row in range(row_low, row_high + 1):
		var column_low: int = floori(low.x - 0.5 * float(row)) - 1
		var column_high: int = ceili(high.x - 0.5 * float(row)) + 1
		for column in range(column_low, column_high + 1):
			var plane: Vector2 = HEX_GRID_SCRIPT.axial_to_plane(Vector2(column, row)) * size
			if rect.has_point(plane):
				result.append(Vector2i(column, row))
	return result


## Setzt die Sperre ins Registry (nach dem Eintragen der Kartenfelder, vor prepare_spatial_queries/Wegesuche).
## Gibt je Huelle {"cells": Felder in der Huelle, die es auf der Karte gibt, "changed": davon neu gesperrt} zurueck. Wiederholbar.
static func apply_to_registry(map_data, registry) -> Dictionary:
	var report: Dictionary = {}
	if map_data == null or registry == null:
		return report
	for hull_variant in hulls(map_data):
		var hull: Dictionary = hull_variant
		var cells: int = 0
		var changed: int = 0
		for grid in cells_in_rect(Rect2(hull.rect)):
			var tile = registry.call("get_tile_at_grid", grid)
			if tile == null:
				continue
			cells += 1
			if not bool(tile.walkable) and bool(tile.blocks_los) and int(tile.object_height) >= int(hull.block_height):
				continue
			var data: Dictionary = tile.to_dict()
			data["walkable"] = false
			data["blocks_los"] = true
			data["object_height"] = maxi(int(tile.object_height), int(hull.block_height))
			registry.call("register_tile", TILE_SCRIPT.new(data))
			changed += 1
		report[String(hull.id)] = {"cells": cells, "changed": changed}
	# N3 (29.11.2026): begehbare Gebaeude mit Innenleben (Wand gesperrt, Tuer und Innenraum frei), gleicher Weg ins Registry
	var interiors: Dictionary = INNENRAUM.apply_to_registry(map_data, registry, cell_size())
	if not interiors.is_empty():
		report["innenraum"] = interiors
	return report

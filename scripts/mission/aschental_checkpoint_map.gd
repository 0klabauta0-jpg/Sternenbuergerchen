extends RefCounted
## Active missions from the previous authored Aschental revision retain that
## terrain until departure. The normal Root restore still verifies the exact
## full fingerprint and all actor, occupancy, command and transport facts.
const FIELD_SCALE_MAP = preload("res://scripts/mission/field_scale_checkpoint_map.gd")
const PATH := "res://maps/satellite_crash_site.json"
const PRE_PUMPSTATION := "e9b16a2eea07f4d8f63fe2eb35093e93e57a67f84a60ed44df685c6a9b12224b"
const DELTA := "res://data/reference/aschental_pre_pumpstation_tiles.json"
const FIELDS := ["walkable", "blocks_los", "cover_value", "object_height", "surface_type", "object_type_id", "object_rotation_degrees", "object_scale"]


static func matches(path: String, checkpoint: Dictionary) -> bool:
	return path == PATH and checkpoint.get("map_id") == "satellite_crash_site" \
		and checkpoint.get("map_fingerprint") == PRE_PUMPSTATION


static func load_previous() -> RefCounted:
	var map = FIELD_SCALE_MAP.load_previous(PATH, FIELD_SCALE_MAP.reference_for(PATH))
	if map == null or map.has_load_issue():
		return null
	var delta: Variant = JSON.parse_string(FileAccess.get_file_as_string(DELTA))
	if not delta is Dictionary or delta.get("fields") != FIELDS or not delta.get("tiles") is Array:
		return null
	for record in delta.tiles:
		if not record is Array or record.size() != FIELDS.size() + 2:
			return null
		var cell := Vector2i(int(record[0]), int(record[1]))
		var tile = map.get_tile_at_grid(cell)
		if tile == null:
			return null
		for i in FIELDS.size():
			tile.set(FIELDS[i], record[i + 2])
	var presentation: Dictionary = map.get_place_presentation()
	presentation["props"] = Array(presentation.get("props", [])).filter(
		func(prop: Dictionary) -> bool: return prop.get("asset") != "aschental_pumpstation")
	for prop: Dictionary in presentation["props"]:
		if prop.get("asset") == "fuel_unit":
			prop.merge(delta.get("fuel_placement", {}), true)
	map.set_place_presentation(presentation)
	map.remove_marker("aschental_pumpstation")
	return map

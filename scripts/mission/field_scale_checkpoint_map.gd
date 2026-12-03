extends RefCounted
## Active campaigns can finish an already landed mission on the previous map.
## The usual checkpoint validator still compares the complete rebuilt registry.
const MAP := preload("res://scripts/terrain/terrain_map_data.gd")
const FIELDS := ["walkable", "blocks_los", "cover_value", "object_height", "object_type_id"]
const REFERENCES := {
	"res://maps/satellite_crash_site.json": "res://data/reference/field_scale_legacy/satellite_crash_site.json",
	"res://maps/trade_outpost.json": "res://data/reference/field_scale_legacy/trade_outpost.json",
	"res://maps/windbruch_outpost.json": "res://data/reference/field_scale_legacy/windbruch_outpost.json",
	"res://maps/Ground_Mission02_128x128.json": "res://data/reference/field_scale_legacy/Ground_Mission02_128x128.json",
}


static func reference_for(path: String) -> Dictionary:
	if not REFERENCES.has(path):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(REFERENCES[path]))
	return parsed if parsed is Dictionary else {}


static func load_previous(path: String, reference: Dictionary) -> TerrainMapData:
	if reference.get("fields") != FIELDS or not reference.get("tiles") is Array or not reference.get("presentation") is Dictionary:
		return null
	# Rebuild the prior authored records before MapData normalizes tile layers
	# and applies ramp/object validation. Reversing typed tiles loses source facts.
	var source: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not source is Dictionary or source.get("map_name") != reference.get("map_id") or not source.get("tiles") is Array:
		return null
	var patch := {}
	for record in reference.tiles:
		if not record is Array or record.size() != FIELDS.size() + 2:
			return null
		patch[Vector2i(int(record[0]), int(record[1]))] = record
	var restored := 0
	for tile: Dictionary in source.tiles:
		var position: Dictionary = tile.grid_position
		var grid := Vector2i(int(position.x), int(position.y))
		if not patch.has(grid):
			continue
		var record: Array = patch[grid]
		for i in FIELDS.size():
			tile[FIELDS[i]] = record[i + 2]
		restored += 1
	if restored != patch.size():
		return null
	source["place_presentation"] = reference.presentation
	var map := MAP.load_from_dictionary(source, path)
	return null if map.has_load_issue() else map

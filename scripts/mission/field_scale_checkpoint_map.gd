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
const OUTPOST_FIELDS := ["walkable", "blocks_los", "cover_value", "object_height", "object_type_id", "height_level", "type_id", "surface_type"]
const OUTPOST_REFERENCES := {
	"res://maps/trade_outpost.json": "res://data/reference/field_scale_legacy/trade_before_outpost_sites.json",
	"res://maps/windbruch_outpost.json": "res://data/reference/field_scale_legacy/windbruch_before_outpost_sites.json",
	"res://maps/Ground_Mission02_128x128.json": "res://data/reference/field_scale_legacy/gm02_before_outpost_sites.json",
}
const STANDARD_PADS_KIND := "standard_landing_decks_previous"
const STANDARD_PAD_REFERENCES := {
	"res://maps/Ground_Mission01_32x32.json": "res://data/reference/field_scale_legacy/Ground_Mission01_32x32_before_standard_pads.json",
	"res://maps/satellite_crash_site.json": "res://data/reference/field_scale_legacy/satellite_crash_site_before_standard_pads.json",
	"res://maps/trade_outpost.json": "res://data/reference/field_scale_legacy/trade_outpost_before_standard_pads.json",
	"res://maps/windbruch_outpost.json": "res://data/reference/field_scale_legacy/windbruch_outpost_before_standard_pads.json",
	"res://maps/Ground_Mission02_128x128.json": "res://data/reference/field_scale_legacy/Ground_Mission02_128x128_before_standard_pads.json",
}
const GM01_MAP := "res://maps/Ground_Mission01_32x32.json"
const GM01_PLATEAUS_KIND := "gm01_plateaus_previous"
const GM01_PLATEAUS_PREVIOUS := "res://data/reference/field_scale_legacy/gm01_before_plateau_paths.json"
const GM01_PROPS_KIND := "gm01_before_revised_field_props"
const GM01_PROPS_PREVIOUS := "res://data/reference/field_scale_legacy/gm01_before_revised_field_props.json"
const GM01_INSTALLATIONS_KIND := "gm01_installations_previous"
const GM01_INSTALLATIONS_PREVIOUS := "res://data/reference/field_scale_legacy/Ground_Mission01_before_field_installations.json"
const FIXTURES_KIND := "field_fixtures_previous"
const FIXTURES_REFERENCES := {
	"res://maps/Ground_Mission01_32x32.json": "res://data/reference/field_scale_legacy/Ground_Mission01_32x32_before_field_fixtures.json",
	"res://maps/satellite_crash_site.json": "res://data/reference/field_scale_legacy/satellite_crash_site_before_field_fixtures.json",
	"res://maps/trade_outpost.json": "res://data/reference/field_scale_legacy/trade_outpost_before_field_fixtures.json",
	"res://maps/windbruch_outpost.json": "res://data/reference/field_scale_legacy/windbruch_outpost_before_field_fixtures.json",
	"res://maps/Ground_Mission02_128x128.json": "res://data/reference/field_scale_legacy/Ground_Mission02_128x128_before_field_fixtures.json",
}
const ASCHENTAL_MAP := "res://maps/satellite_crash_site.json"
const ASCHENTAL_PLATEAUS_KIND := "aschental_before_plateaus_3"
const ASCHENTAL_PLATEAUS_PREVIOUS := "res://data/reference/field_scale_legacy/satellite_crash_site_before_plateaus_3.json"
const ASCHENTAL_CLIFFS_KIND := "aschental_cliffs_before_150"
const ASCHENTAL_CLIFFS_PREVIOUS := "res://data/reference/field_scale_legacy/satellite_crash_site_before_cliffs_150.json"
const ASCHENTAL_REFERENCE_KIND := "aschental_reference_terrain_previous"
const ASCHENTAL_REFERENCE_PREVIOUS := "res://data/reference/field_scale_legacy/satellite_crash_site_before_reference_terrain.json"
const ASCHENTAL_REFERENCE_FIELDS := ["walkable", "blocks_los", "cover_value", "object_height", "object_type_id", "height_level", "type_id", "surface_type", "edge_type", "ramp_direction"]

const PLANET_CLIFFS_KIND := "planet_before_plateau_paths"
const PLANET_CLIFFS_REFERENCES := {
	"res://maps/Ground_Mission02_128x128.json": "res://data/reference/field_scale_legacy/gm02_before_plateau_paths.json",
	"res://maps/trade_outpost.json": "res://data/reference/field_scale_legacy/trade_outpost_before_plateau_paths.json",
	"res://maps/windbruch_outpost.json": "res://data/reference/field_scale_legacy/windbruch_outpost_before_plateau_paths.json",
}
const POLISA := "res://maps/polisa_station.json"
const POLISA_MAP_ID := "Polisa / Freie Raumstation"
const POLISA_PREVIOUS := "res://data/reference/field_scale_legacy/polisa_before_field_scale.json"
const POLISA_FINGERPRINT := "13265ebd4573223c8142e7324f539b60eeda9938e06e0434ba9aaae047c16be9"
const POLISA_BEFORE_ADMINISTRATION := "res://data/reference/field_scale_legacy/polisa_before_administration.json"
const POLISA_BEFORE_ADMINISTRATION_FINGERPRINT := "db490df7d38489c858b67de2ded7ad116ae208e78a6f2b95e06cde9d387b520d"
const POLISA_BEFORE_ADMINISTRATION_BYTES := 1030766
const POLISA_BEFORE_ADMINISTRATION_SHA := "415ff1ac932631a4a17d17ffd9568a3b90c7e80bdf07977b07575ba78ebcd3b9"
const POLISA_BEFORE_CLINIC := "res://data/reference/field_scale_legacy/polisa_before_clinic.json"
const POLISA_BEFORE_CLINIC_FINGERPRINT := "4d986bbdd8d4f542a4c8619951ca0a0049aa9c4afc653a4124b715236ba9b5b1"
const POLISA_BEFORE_CLINIC_BYTES := 1096763
const POLISA_BEFORE_CLINIC_SHA := "e0d6a0b08569c83dff8a55de12a88064f82f5992ea953b8f3faf24fe508bc550"
const POLISA_BEFORE_ORIGINAL_MODULES := "res://data/reference/field_scale_legacy/polisa_before_original_modules.json"
const POLISA_BEFORE_ORIGINAL_MODULES_FINGERPRINT := "792c01c636fa49dd02f49add0d228389f9657b745f937dbc72e060c2ff45fd72"
const POLISA_BEFORE_ORIGINAL_MODULES_BYTES := 1182117
const POLISA_BEFORE_ORIGINAL_MODULES_SHA := "41891903c75a95ee34c04fedd90715dc8018b46faf04b0948a78c2b916ae1c32"
const POLISA_BEFORE_REMAINING_ORIGINAL_SHOPS := "res://data/reference/field_scale_legacy/polisa_before_remaining_original_shops.json"
const POLISA_BEFORE_REMAINING_ORIGINAL_SHOPS_FINGERPRINT := "5eb20f9683e48d58db66f81378361f903f0c33190173122d3470b76a13978b0c"
const POLISA_BEFORE_REMAINING_ORIGINAL_SHOPS_BYTES := 1182266
const POLISA_BEFORE_REMAINING_ORIGINAL_SHOPS_SHA := "558c99f46077005299d7fe3165a1e449a94660dd3e25893c9032b84d3f75adf1"
const POLISA_BEFORE_TRIPO_PRODUCTION := "res://data/reference/field_scale_legacy/polisa_before_tripo_production.json"
const POLISA_BEFORE_TRIPO_PRODUCTION_FINGERPRINT := "9fd58fb92bdb0f1dc70b1132e59ec515cbced23480a74154fc16b6ab4ba1a7ff"
const POLISA_BEFORE_TRIPO_PRODUCTION_BYTES := 1182383
const POLISA_BEFORE_TRIPO_PRODUCTION_SHA := "89042b843937ab59c7849a36048eb2133264287f8da9b68511f4b20b795c076d"
const POLISA_BEFORE_TRIPO_NETWORK := "res://data/reference/field_scale_legacy/polisa_before_tripo_network.json"
const POLISA_BEFORE_TRIPO_NETWORK_FINGERPRINT := "81d9a22865da904b98b89be379e1b96fb9f6616e6891c63e9eb3dd2ed8832ed0"
const POLISA_BEFORE_TRIPO_NETWORK_BYTES := 1182436
const POLISA_BEFORE_TRIPO_NETWORK_SHA := "b808d11e14545a2f7a903b7a8a5f6c4c2a28e04428351b33e48839200e1f1e09"
const POLISA_BEFORE_TRIPO_CLINIC := "res://data/reference/field_scale_legacy/polisa_before_tripo_clinic.json"
const POLISA_BEFORE_TRIPO_CLINIC_FINGERPRINT := "a0c35d7380e47638a4b605d5ec17ff199974f2cd882c1744524c90908ad02e78"
const POLISA_BEFORE_TRIPO_CLINIC_BYTES := 1235451
const POLISA_BEFORE_TRIPO_CLINIC_SHA := "ce78cfe24de09b7c78fc8d4db7fd535a5b29340a1e04403486ceebe5c2100f68"
const WINDBRUCH_PASSAGE_PREVIOUS := "res://data/reference/field_scale_legacy/windbruch_passage_legacy.json"


static func reference_for(path: String) -> Dictionary:
	if not REFERENCES.has(path):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(REFERENCES[path]))
	return parsed if parsed is Dictionary else {}


## Select exact historical revisions by checkpoint identity and fingerprint.
static func reference_for_checkpoint(path: String, map_id: Variant, fingerprint: Variant) -> Dictionary:
	if not map_id is String or not fingerprint is String: return {}
	if path == POLISA:
		if map_id == POLISA_MAP_ID and fingerprint in [
			POLISA_FINGERPRINT, POLISA_BEFORE_ADMINISTRATION_FINGERPRINT,
			POLISA_BEFORE_CLINIC_FINGERPRINT, POLISA_BEFORE_ORIGINAL_MODULES_FINGERPRINT,
			POLISA_BEFORE_REMAINING_ORIGINAL_SHOPS_FINGERPRINT, POLISA_BEFORE_TRIPO_PRODUCTION_FINGERPRINT,
			POLISA_BEFORE_TRIPO_NETWORK_FINGERPRINT, POLISA_BEFORE_TRIPO_CLINIC_FINGERPRINT
		]:
			return {"map_id": map_id, "fingerprint": fingerprint}
		return {}
	var candidates: Array[Dictionary] = []
	var planet_cliffs := _planet_cliffs_reference(path)
	if not planet_cliffs.is_empty():
		candidates.append(planet_cliffs)
	if path == ASCHENTAL_MAP:
		var before_plateaus := _aschental_plateaus_previous()
		if not before_plateaus.is_empty():
			candidates.append(before_plateaus)
		var before_cliffs := _aschental_cliffs_previous()
		if not before_cliffs.is_empty():
			candidates.append(before_cliffs)
		var prior_reference_terrain := _aschental_reference_terrain_previous()
		if not prior_reference_terrain.is_empty():
			candidates.append(prior_reference_terrain)
	if path == GM01_MAP:
		var before_plateaus := _gm01_plateaus_reference()
		if not before_plateaus.is_empty():
			candidates.append(before_plateaus)
		var prior_props := _gm01_props_reference()
		if not prior_props.is_empty():
			candidates.append(prior_props)
	var prior_fixtures := _fixtures_reference(path)
	if not prior_fixtures.is_empty():
		candidates.append(prior_fixtures)
	if path == GM01_MAP:
		var before_installations := _gm01_installations_reference()
		if not before_installations.is_empty():
			candidates.append(before_installations)
	var prior_pads := _standard_pad_reference(path)
	if not prior_pads.is_empty():
		candidates.append(prior_pads)
	if path == "res://maps/windbruch_outpost.json":
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(WINDBRUCH_PASSAGE_PREVIOUS))
		if parsed is Dictionary: candidates.append(parsed)
	var prior_sites := _outpost_reference(path)
	if not prior_sites.is_empty():
		candidates.append(prior_sites)
	var original := reference_for(path)
	if not original.is_empty(): candidates.append(original)
	for candidate: Dictionary in candidates:
		if candidate.get("map_id") == map_id and candidate.get("fingerprint") == fingerprint:
			return candidate
	return {}


static func _aschental_plateaus_previous() -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(ASCHENTAL_PLATEAUS_PREVIOUS))
	return parsed if parsed is Dictionary else {}


static func _aschental_cliffs_previous() -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(ASCHENTAL_CLIFFS_PREVIOUS))
	return parsed if parsed is Dictionary else {}


static func _aschental_reference_terrain_previous() -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(ASCHENTAL_REFERENCE_PREVIOUS))
	return parsed if parsed is Dictionary else {}


static func _fixtures_reference(path: String) -> Dictionary:
	if not FIXTURES_REFERENCES.has(path):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(FIXTURES_REFERENCES[path]))
	return parsed if parsed is Dictionary else {}


static func _gm01_plateaus_reference() -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(GM01_PLATEAUS_PREVIOUS))
	return parsed if parsed is Dictionary else {}


static func _gm01_props_reference() -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(GM01_PROPS_PREVIOUS))
	return parsed if parsed is Dictionary else {}


static func _gm01_installations_reference() -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(GM01_INSTALLATIONS_PREVIOUS))
	return parsed if parsed is Dictionary else {}


static func _standard_pad_reference(path: String) -> Dictionary:
	if not STANDARD_PAD_REFERENCES.has(path):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(STANDARD_PAD_REFERENCES[path]))
	return parsed if parsed is Dictionary else {}


static func _outpost_reference(path: String) -> Dictionary:
	if not OUTPOST_REFERENCES.has(path):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(OUTPOST_REFERENCES[path]))
	return parsed if parsed is Dictionary else {}


static func _planet_cliffs_reference(path: String) -> Dictionary:
	if not PLANET_CLIFFS_REFERENCES.has(path):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PLANET_CLIFFS_REFERENCES[path]))
	return parsed if parsed is Dictionary else {}


static func load_previous(path: String, reference: Dictionary) -> TerrainMapData:
	if path == POLISA:
		return _load_previous_polisa(reference)
	var fields: Variant = reference.get("fields")
	if (fields != FIELDS and fields != OUTPOST_FIELDS and fields != ASCHENTAL_REFERENCE_FIELDS) or not reference.get("tiles") is Array or not reference.get("presentation") is Dictionary:
		return null
	# Apply raw records before MapData normalizes tile layers and heights.
	var source: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not source is Dictionary or source.get("map_name") != reference.get("map_id") or not source.get("tiles") is Array:
		return null
	if PLANET_CLIFFS_REFERENCES.has(path):
		if reference.get("kind") == PLANET_CLIFFS_KIND:
			return _restore(source, path, reference, fields)
		var before_plateaus := _planet_cliffs_reference(path)
		if before_plateaus.get("kind") != PLANET_CLIFFS_KIND or before_plateaus.get("fields") != ASCHENTAL_REFERENCE_FIELDS:
			return null
		if not _apply_patch(source.tiles, before_plateaus.get("tiles", []), ASCHENTAL_REFERENCE_FIELDS):
			return null
	if path == ASCHENTAL_MAP:
		var before_plateaus := _aschental_plateaus_previous()
		var plateau_step: Variant = before_plateaus.get("regional_height_step")
		if before_plateaus.get("kind") != ASCHENTAL_PLATEAUS_KIND or before_plateaus.get("fields") != ASCHENTAL_REFERENCE_FIELDS or plateau_step != 1.0:
			return null
		source["regional_height_step"] = plateau_step
		if reference.get("kind") == ASCHENTAL_PLATEAUS_KIND:
			return _restore(source, path, reference, fields)
		if not _apply_patch(source.tiles, before_plateaus.get("tiles", []), ASCHENTAL_REFERENCE_FIELDS):
			return null
		var before_cliffs := _aschental_cliffs_previous()
		var previous_step: Variant = before_cliffs.get("regional_height_step")
		if before_cliffs.get("kind") != ASCHENTAL_CLIFFS_KIND or before_cliffs.get("fields") != ASCHENTAL_REFERENCE_FIELDS or previous_step != 0.75:
			return null
		source["regional_height_step"] = previous_step
		if reference.get("kind") == ASCHENTAL_CLIFFS_KIND:
			return _restore(source, path, reference, fields)
		if not _apply_patch(source.tiles, before_cliffs.get("tiles", []), ASCHENTAL_REFERENCE_FIELDS):
			return null
		if reference.get("kind") == ASCHENTAL_REFERENCE_KIND:
			return _restore(source, path, reference, fields)
		var prior_reference_terrain := _aschental_reference_terrain_previous()
		if prior_reference_terrain.get("kind") != ASCHENTAL_REFERENCE_KIND or prior_reference_terrain.get("fields") != ASCHENTAL_REFERENCE_FIELDS:
			return null
		if not _apply_patch(source.tiles, prior_reference_terrain.get("tiles", []), ASCHENTAL_REFERENCE_FIELDS):
			return null
	if path == GM01_MAP:
		var before_plateaus := _gm01_plateaus_reference()
		if before_plateaus.get("kind") != GM01_PLATEAUS_KIND or before_plateaus.get("fields") != ASCHENTAL_REFERENCE_FIELDS:
			return null
		if reference.get("kind") == GM01_PLATEAUS_KIND:
			return _restore(source, path, reference, fields)
		if not _apply_patch(source.tiles, before_plateaus.get("tiles", []), ASCHENTAL_REFERENCE_FIELDS):
			return null
		if reference.get("kind") == GM01_PROPS_KIND:
			return _restore(source, path, reference, fields)
		var prior_props := _gm01_props_reference()
		if prior_props.get("kind") != GM01_PROPS_KIND or prior_props.get("fields") != OUTPOST_FIELDS:
			return null
		if not _apply_patch(source.tiles, prior_props.get("tiles", []), OUTPOST_FIELDS):
			return null
	if FIXTURES_REFERENCES.has(path):
		if reference.get("kind") == FIXTURES_KIND:
			return _restore(source, path, reference, fields)
		var before_fixtures := _fixtures_reference(path)
		if before_fixtures.get("kind") != FIXTURES_KIND or before_fixtures.get("fields") != OUTPOST_FIELDS:
			return null
		if not _apply_patch(source.tiles, before_fixtures.get("tiles", []), OUTPOST_FIELDS):
			return null
	if path == GM01_MAP:
		if reference.get("kind") == GM01_INSTALLATIONS_KIND:
			return _restore(source, path, reference, fields)
		var before_installations := _gm01_installations_reference()
		if before_installations.get("kind") != GM01_INSTALLATIONS_KIND or before_installations.get("fields") != OUTPOST_FIELDS:
			return null
		if not _apply_patch(source.tiles, before_installations.get("tiles", []), OUTPOST_FIELDS):
			return null
	if reference.get("kind") != STANDARD_PADS_KIND and STANDARD_PAD_REFERENCES.has(path):
		var prior_pads := _standard_pad_reference(path)
		if prior_pads.get("kind") != STANDARD_PADS_KIND or prior_pads.get("fields") != OUTPOST_FIELDS:
			return null
		if not _apply_patch(source.tiles, prior_pads.get("tiles", []), OUTPOST_FIELDS):
			return null
	# Older field-scale deltas were authored against the map before these sites.
	# Peel the current revision back first, then apply their own exact delta.
	if fields == FIELDS and OUTPOST_REFERENCES.has(path):
		var prior_sites := _outpost_reference(path)
		if prior_sites.get("fields") != OUTPOST_FIELDS or not _apply_patch(source.tiles, prior_sites.get("tiles", []), OUTPOST_FIELDS):
			return null
	return _restore(source, path, reference, fields)


static func _load_previous_polisa(reference: Dictionary) -> TerrainMapData:
	if reference.get("map_id") != POLISA_MAP_ID:
		return null
	var source: String
	match reference.get("fingerprint"):
		POLISA_FINGERPRINT:
			source = FileAccess.get_file_as_string(POLISA_PREVIOUS)
		POLISA_BEFORE_ADMINISTRATION_FINGERPRINT:
			source = _read_packed_polisa(POLISA_BEFORE_ADMINISTRATION, POLISA_BEFORE_ADMINISTRATION_BYTES, POLISA_BEFORE_ADMINISTRATION_SHA)
		POLISA_BEFORE_CLINIC_FINGERPRINT:
			source = _read_packed_polisa(POLISA_BEFORE_CLINIC, POLISA_BEFORE_CLINIC_BYTES, POLISA_BEFORE_CLINIC_SHA)
		POLISA_BEFORE_ORIGINAL_MODULES_FINGERPRINT:
			source = _read_packed_polisa(POLISA_BEFORE_ORIGINAL_MODULES, POLISA_BEFORE_ORIGINAL_MODULES_BYTES, POLISA_BEFORE_ORIGINAL_MODULES_SHA)
		POLISA_BEFORE_REMAINING_ORIGINAL_SHOPS_FINGERPRINT:
			source = _read_packed_polisa(POLISA_BEFORE_REMAINING_ORIGINAL_SHOPS, POLISA_BEFORE_REMAINING_ORIGINAL_SHOPS_BYTES, POLISA_BEFORE_REMAINING_ORIGINAL_SHOPS_SHA)
		POLISA_BEFORE_TRIPO_PRODUCTION_FINGERPRINT:
			source = _read_packed_polisa(POLISA_BEFORE_TRIPO_PRODUCTION, POLISA_BEFORE_TRIPO_PRODUCTION_BYTES, POLISA_BEFORE_TRIPO_PRODUCTION_SHA)
		POLISA_BEFORE_TRIPO_NETWORK_FINGERPRINT:
			source = _read_packed_polisa(POLISA_BEFORE_TRIPO_NETWORK, POLISA_BEFORE_TRIPO_NETWORK_BYTES, POLISA_BEFORE_TRIPO_NETWORK_SHA)
		POLISA_BEFORE_TRIPO_CLINIC_FINGERPRINT:
			source = _read_packed_polisa(POLISA_BEFORE_TRIPO_CLINIC, POLISA_BEFORE_TRIPO_CLINIC_BYTES, POLISA_BEFORE_TRIPO_CLINIC_SHA)
		_:
			return null
	if source.is_empty():
		return null
	var data: Variant = JSON.parse_string(source)
	if not data is Dictionary or data.get("map_name") != POLISA_MAP_ID:
		return null
	var map := MAP.load_from_dictionary(data, POLISA)
	return null if map.has_load_issue() else map


static func _read_packed_polisa(path: String, expected_bytes: int, expected_sha: String) -> String:
	# The gzip stores exact source bytes independently of later live map edits.
	var packed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not packed is Dictionary or not packed.get("map_gzip_base64") is String:
		return ""
	var compressed := Marshalls.base64_to_raw(packed.map_gzip_base64)
	var raw := compressed.decompress(expected_bytes, FileAccess.COMPRESSION_GZIP)
	if raw.size() != expected_bytes:
		return ""
	var source := raw.get_string_from_utf8()
	return source if source.sha256_text() == expected_sha else ""


static func _restore(source: Dictionary, path: String, reference: Dictionary, fields: Array) -> TerrainMapData:
	if not _apply_patch(source.tiles, reference.tiles, fields):
		return null
	source["place_presentation"] = reference.presentation
	var map := MAP.load_from_dictionary(source, path)
	return null if map.has_load_issue() else map


static func _apply_patch(tiles: Array, records: Array, fields: Array) -> bool:
	var patch := {}
	for record in records:
		if not record is Array or record.size() != fields.size() + 2:
			return false
		patch[Vector2i(int(record[0]), int(record[1]))] = record
	var restored := 0
	for tile: Dictionary in tiles:
		var position: Dictionary = tile.grid_position
		var grid := Vector2i(int(position.x), int(position.y))
		if not patch.has(grid):
			continue
		var record: Array = patch[grid]
		for i in fields.size():
			var value: Variant = record[i + 2]
			if value == null:
				tile.erase(fields[i])
			else:
				tile[fields[i]] = value
		restored += 1
	return restored == patch.size()

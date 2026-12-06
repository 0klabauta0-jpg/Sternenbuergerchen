extends RefCounted
## Public game choices. Test-only maps remain loadable for tests,
## but are not advertised as complete playable missions by the multiplayer UI.
const PLAYABLE: PackedStringArray = [
	"res://maps/Ground_Mission01_32x32.json",
	"res://maps/Ground_Mission02_128x128.json",
	"res://maps/fireteam_command_drill_24x24.json",
	"res://maps/frontier_workyard_24x20.json",
	"res://maps/station_outpost_64x64.json",
	"res://maps/station_outpost_192x192.json",
	"res://maps/wall_test_4x4.json",
	"res://maps/satellite_crash_site.json",
	"res://maps/trade_outpost.json",
	"res://maps/fortified_outpost.json",
	"res://maps/windbruch_outpost.json",
	"res://maps/polisa_station.json",
	"res://maps/wrackstation.json",
	"res://maps/distress_orbit.json",
	"res://maps/test_mission.json",
	"res://maps/test_mission_32x32_slots8.json",
]
## Maps that are intentionally NOT offered to the player (old graphics style,
## practice and test maps). They stay on disk and loadable (tests, editor,
## multiplayer runtime validation); the player's choice is SELECTABLE below.
const TEST_ONLY: PackedStringArray = [
	"res://maps/station_outpost_64x64.json",
	"res://maps/station_outpost_192x192.json",
	"res://maps/fireteam_command_drill_24x24.json",
	"res://maps/frontier_workyard_24x20.json",
	"res://maps/wall_test_4x4.json",
	"res://maps/test_mission.json",
	"res://maps/test_mission_32x32_slots8.json",
	"res://maps/distress_orbit.json",
	"res://maps/fortified_outpost.json",
]
## Editor studies and comparison fixtures are opened explicitly by their owners.
const ARCHIVED: PackedStringArray = [
	"res://maps/editor_e2_gm01_testkopie.json",
	"res://maps/editor_e4_testkarte.json",
	"res://maps/Ground_Mission02_128x128_legacy_theme_fixture.json",
	"res://maps/schaukasten_gelaende.json",
]
## Explicit allow-list of what the player may pick (lobby, open-location lists), in display order.
const SELECTABLE: PackedStringArray = [
	"res://maps/Ground_Mission01_32x32.json",
	"res://maps/Ground_Mission02_128x128.json",
	"res://maps/satellite_crash_site.json",
	"res://maps/trade_outpost.json",
	"res://maps/windbruch_outpost.json",
	"res://maps/polisa_station.json",
]
const BASES: PackedStringArray = [
	"res://maps/campaign_intro_base.json",
	"res://maps/homebase_frontier_exploration.json",
	"res://maps/base_interior_navigation.json",
]

## Abweichungen zwischen gespeichertem map_name (Manifest-ID) und Dateinamen.
## Nur vorgegebene lokale Produktpfade; ein Host liefert nie einen Dateipfad.
const MAP_ID_ALIASES := {
	"gm01_frontier_hex_96x98": "res://maps/Ground_Mission01_32x32.json",
	"gm02_128": "res://maps/Ground_Mission02_128x128.json",
	"polisa__freie_raumstation": "res://maps/polisa_station.json",
}
## Diagnostik fuer den Startindex: Anzahl tatsaechlich geoeffneter Zusatz-JSONs.
static var additional_map_read_count: int = 0

static func candidates_for_map_id(map_id: String) -> PackedStringArray:
	var result := PackedStringArray()
	var normalized := map_id.strip_edges().to_lower()
	for path: String in PLAYABLE:
		if path.get_file().get_basename().to_lower() == normalized or MAP_ID_ALIASES.get(normalized, "") == path:
			result.append(path)
	return result

## Bisher automatisch gefundene Zusatzkarten bleiben bei expliziter Anforderung
## verfuegbar. Nur direkte JSON-Dateien aus dem lokalen Kartenordner pruefen.
static func is_additional_playable_path(path: String) -> bool:
	if not path.begins_with("res://maps/") or path.get_base_dir() != "res://maps" or not path.ends_with(".json"):
		return false
	if PLAYABLE.has(path) or BASES.has(path) or ARCHIVED.has(path) or not FileAccess.file_exists(path):
		return false
	additional_map_read_count += 1
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return data is Dictionary and data.get("grid_topology") == "hex_axial_v1" and data.get("tiles") is Array and not data.tiles.is_empty() and data.get("grid_size") is Dictionary

## Guenstiger lokaler Hinweis: nur den passend benannten Zusatzpfad untersuchen.
## Eine fehlende Uebereinstimmung ist keine negative Identitaetspruefung.
static func additional_candidates_for_map_id(map_id: String) -> PackedStringArray:
	var result := PackedStringArray()
	var normalized := map_id.strip_edges().to_lower()
	for filename: String in DirAccess.get_files_at("res://maps"):
		if not filename.ends_with(".json") or filename.get_basename().to_lower() != normalized: continue
		var path := "res://maps/" + filename
		if is_additional_playable_path(path): result.append(path)
	return result

static func all_paths() -> PackedStringArray:
	var paths := PLAYABLE.duplicate()
	paths.append_array(BASES)
	return paths

static func playable_paths() -> PackedStringArray:
	var paths := PLAYABLE.duplicate()
	for filename: String in DirAccess.get_files_at("res://maps"):
		var path := "res://maps/" + filename
		if is_additional_playable_path(path):
			paths.append(path)
	return paths

## What the player may pick in lobby / open-location lists: the explicit SELECTABLE allow-list
## (existing files only). Fixtures auto-discovered by playable_paths() never leak in.
static func selectable_paths() -> PackedStringArray:
	var paths := PackedStringArray()
	for path: String in SELECTABLE:
		if FileAccess.file_exists(path): paths.append(path)
	return paths

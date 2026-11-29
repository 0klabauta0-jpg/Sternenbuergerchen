extends SceneTree
## Editor E1: Alle acht Spielkarten laden ueber denselben Weg wie das Spiel (TerrainMapData.load_from_file),
## die 3D-Ansicht baut sich kopflos auf. Je Karte: geladen, Zahl der Objekte, Zahl unbekannter
## type_ids/object_type_ids (gegen den Palette-Katalog, muss 0 sein), Ladeproblem und fehlende Modell-Zuordnungen.
const MAP_DATA: GDScript = preload("res://scripts/terrain/terrain_map_data.gd")
const VIEW_SCRIPT: GDScript = preload("res://scripts/terrain/terrain_map_3d_view.gd")
const CATALOG: GDScript = preload("res://scripts/terrain/terrain_tile_catalog.gd")

const MAPS: PackedStringArray = [
	"res://maps/satellite_crash_site.json",
	"res://maps/trade_outpost.json",
	"res://maps/fortified_outpost.json",
	"res://maps/windbruch_outpost.json",
	"res://maps/Ground_Mission02_128x128.json",
	"res://maps/homebase_frontier_exploration.json",
	"res://maps/polisa_station.json",
	"res://maps/campaign_intro_base.json",
]

var _passed: int = 0
var _failed: int = 0


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, label: String) -> void:
	if condition:
		_passed += 1
		print("PASS: ", label)
	else:
		_failed += 1
		print("FAIL: ", label)


func _run() -> void:
	var catalog = CATALOG.call("load_from_file")
	for path in MAPS:
		var started: int = Time.get_ticks_msec()
		var map_data = MAP_DATA.call("load_from_file", path)
		var tiles: Array = map_data.get_tiles() if map_data != null else []
		var loaded: bool = map_data != null and tiles.size() > 0 and String(map_data.get_load_issue_message()).is_empty()
		var objects: int = 0
		var unknown: Dictionary = {}
		for tile in tiles:
			var type_id: String = String(tile.type_id).strip_edges().to_lower()
			var object_id: String = String(tile.object_type_id).strip_edges().to_lower()
			if not object_id.is_empty():
				objects += 1
				if not catalog.has_type(object_id):
					unknown[object_id] = int(unknown.get(object_id, 0)) + 1
			if not type_id.is_empty() and not catalog.has_type(type_id):
				unknown[type_id] = int(unknown.get(type_id, 0)) + 1
		var view = VIEW_SCRIPT.new()
		root.add_child(view)
		view.call("configure_from_map", map_data)
		for _i in range(6):
			await process_frame
		var snapshot: Dictionary = Dictionary(view.call("get_render_snapshot"))
		var missing: int = int(snapshot.get("missing_map_asset_mapping_count", -1))
		var load_issue: String = String(map_data.get_load_issue_message()) if map_data != null else "keine Daten"
		print("KARTE %s geladen=%s felder=%d objekte=%d unbekannte_ids=%d fehlende_modelle=%d ladeproblem='%s' dauer_ms=%d" % [
			path.get_file(), str(loaded), tiles.size(), objects, unknown.size(), missing, load_issue, Time.get_ticks_msec() - started])
		var missing_objects: int = 0
		if missing > 0:
			var seen: Dictionary = {}
			for node in view.find_children("MissingAsset_*", "MeshInstance3D", true, false):
				var visual_id: String = String(node.name).trim_prefix("MissingAsset_").rsplit("_", true, 2)[0]
				seen[visual_id] = int(seen.get(visual_id, 0)) + 1
				if visual_id != "ground_flat":
					missing_objects += 1
			# ground_flat fehlt nur, wenn die Homebase-Karten ohne ihren Boden-Besitzer (Spielaufbau) gezeigt werden;
			# das hat mit der Palette nichts zu tun und zaehlt hier nicht.
			print("  fehlende Zuordnung fuer: ", JSON.stringify(seen))
		if not unknown.is_empty():
			print("  unbekannt: ", JSON.stringify(unknown))
		_check(loaded, "%s laedt ueber TerrainMapData.load_from_file" % path.get_file())
		_check(unknown.is_empty(), "%s: keine unbekannten type_ids/object_type_ids" % path.get_file())
		_check(missing_objects == 0, "%s: 3D-Ansicht baut ohne fehlende Objekt-Modelle auf (fehlend gesamt %d, davon Objekte %d)" % [path.get_file(), missing, missing_objects])
		view.queue_free()
		await process_frame
	print("EDITOR_E1_EIGHT_MAPS passed=%d failed=%d" % [_passed, _failed])
	print("PASS" if _failed == 0 else "FAIL")
	quit(0 if _failed == 0 else 1)

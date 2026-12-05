extends SceneTree
## Diagnose (aendert nichts): prueft fuer jede Karte unter res://maps mit dem Marker spawn_alpha die Feld-Landeflaeche
## nach field_landing_contract.validate (Feld + Nachbarn eben, begehbar, ohne Objekt und Rampe). Das ist der statische
## Kartenteil der Landepruefung; die Rumpfpruefung des fliegenden Schiffs (_validate_ground_ship_pose) braucht den Einsatz.
## Ausgabe je Karte: SPAWN_ALPHA_FOOTPRINT <karte> cell=... ok=... reason=...; Schluss: === RESULTS: N passed, M failed ===
## (passed = Karten mit gueltiger Flaeche, failed = Karten mit blockierter Flaeche; die Probe ist eine Bestandsaufnahme.)
const MAP_DATA = preload("res://scripts/terrain/terrain_map_data.gd")
const REG = preload("res://scripts/terrain/terrain_registry.gd")
const FIELD_LANDING = preload("res://scripts/mission/field_landing_contract.gd")

var _passed := 0
var _failed := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var dir := DirAccess.open("res://maps")
	var files: Array = []
	for f in dir.get_files():
		if f.ends_with(".json"): files.append(f)
	files.sort()
	for f: String in files:
		var path := "res://maps/" + f
		var text := FileAccess.get_file_as_string(path)
		if not text.contains("\"spawn_alpha\""): continue
		var map = MAP_DATA.load_from_file(path)
		if map == null or not map.has_marker("spawn_alpha"): continue
		var registry: Node = REG.new()
		var size: Dictionary = map.get_tile_size()
		registry.configure_iso_grid(map.get_grid_origin(), size.half_width, size.half_height, map.get_grid_topology())
		for tile in map.get_tiles(): registry.register_tile(tile)
		var cell: Vector2i = registry.world_to_grid(map.get_marker_position("spawn_alpha"))
		var res: Dictionary = FIELD_LANDING.validate(registry, cell, [])
		var tile = registry.get_tile_at_grid(cell)
		print("SPAWN_ALPHA_FOOTPRINT ", f, " topology=", map.get_grid_topology(), " cell=", cell, " height=", int(tile.height_level) if tile != null else -99,
			" field_scale=", FIELD_LANDING.uses_field_body_scale(map), " ok=", bool(res.get("ok", false)), " reason=", String(res.get("reason", "")))
		if bool(res.get("ok", false)): _passed += 1
		else: _failed += 1
		registry.free()
	print("=== RESULTS: %d passed, %d failed ===" % [_passed, _failed])
	quit(0)

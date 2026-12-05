extends SceneTree
## GM02_WACHSEN_512X256 (docs/tasks/GM02_WACHSEN_512X256_2026_12_05.md): misst einmal die Ladezeit der Karte
## (TerrainMapData.load_from_file, JSON + Felder) und den Aufbau des Terrain-Registers. Kopflos, nur Messung.
## SB_GM02_OLD_MAP (optional): absoluter Pfad einer Vergleichskarte, z. B. des 128x128-Stands.
const MAP = preload("res://scripts/terrain/terrain_map_data.gd")
const PATH := "res://maps/Ground_Mission02_128x128.json"


func _initialize() -> void:
	call_deferred("_run")


func _measure(path: String) -> void:
	var t0 := Time.get_ticks_usec()
	var map = MAP.load_from_file(path)
	var t1 := Time.get_ticks_usec()
	var ok: bool = map != null and not map.has_load_issue()
	print("LADEZEIT %s ok=%s tiles=%d grid=%s load_ms=%.0f" % [path.get_file(), str(ok), map.get_tiles().size() if map != null else 0,
		str(map.get_grid_size()) if map != null else "-", (t1 - t0) / 1000.0])


func _run() -> void:
	var old := OS.get_environment("SB_GM02_OLD_MAP")
	if not old.is_empty():
		_measure(old)
	_measure(PATH)
	quit(0)

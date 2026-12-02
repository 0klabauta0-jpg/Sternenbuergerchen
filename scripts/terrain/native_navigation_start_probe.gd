extends RefCounted

## Actual navigation query used by the packaged startup check.
const MAP = preload("res://scripts/terrain/terrain_map_data.gd")
const REGISTRY = preload("res://scripts/terrain/terrain_registry.gd")
const NAVIGATION = preload("res://scripts/terrain/native_navigation.gd")

static func run() -> bool:
	var map = MAP.create_empty("export_probe", Vector2i(4, 4), Vector2.ZERO, 64, 32, 3, "hex_axial_v1")
	map.set_tactical_grid_rules("hex_tactical_v1")
	var terrain = REGISTRY.new()
	terrain.configure_iso_grid(Vector2.ZERO, 64, 32, "hex_axial_v1")
	for tile in map.get_tiles():
		terrain.register_tile(tile)
	terrain.prepare_spatial_queries()
	var navigation = NAVIGATION.new()
	var path: Array = navigation.find_path_with_options(Vector2i(0, 0), Vector2i(2, 0), terrain)
	var backend: String = str(navigation.get_debug_snapshot().get("last_backend", "none"))
	var available := ClassDB.class_exists("NativeNavigationKernel")
	var file_io_available := OS.get_name() != "Windows" or ClassDB.class_exists("NativeFileExchange")
	var ok: bool = available and file_io_available and backend == "native" and not path.is_empty() and path.front() == Vector2i(0, 0) and path.back() == Vector2i(2, 0)
	print("REVIEW_NATIVE_START_PROBE ", JSON.stringify({"passed": 1 if ok else 0, "failed": 0 if ok else 1, "backend": backend, "extension_available": available, "file_io_available": file_io_available, "path_size": path.size()}))
	terrain.free()
	return ok

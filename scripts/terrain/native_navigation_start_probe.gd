extends RefCounted

## Actual navigation query used by the packaged startup check.
const MAP = preload("res://scripts/terrain/terrain_map_data.gd")
const REGISTRY = preload("res://scripts/terrain/terrain_registry.gd")
const NAVIGATION = preload("res://scripts/terrain/native_navigation.gd")
const ATOMIC_WRITER = preload("res://scripts/core/atomic_file_writer.gd")

static func _probe_file_exchange() -> bool:
	var temp := OS.get_environment("TEMP")
	if temp.is_empty():
		temp = OS.get_environment("TMP")
	if temp.is_empty():
		return false
	# Create an exclusive directory; never replace an existing user's file.
	var directory := temp.path_join("sb-startcheck-" + ATOMIC_WRITER.unique_suffix())
	if DirAccess.make_dir_absolute(directory) != OK:
		return false
	var target := directory.path_join("exchange.txt")
	var first := ATOMIC_WRITER.write_text(target, "before")
	var second := ATOMIC_WRITER.write_text(target, "after") if first == OK else first
	var verified := second == OK and FileAccess.get_file_as_string(target) == "after"
	var removed := not FileAccess.file_exists(target) or DirAccess.remove_absolute(target) == OK
	var directory_removed := DirAccess.remove_absolute(directory) == OK
	return verified and removed and directory_removed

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
	var file_exchange_ok := file_io_available and _probe_file_exchange()
	var ok: bool = available and file_io_available and file_exchange_ok and backend == "native" and not path.is_empty() and path.front() == Vector2i(0, 0) and path.back() == Vector2i(2, 0)
	print("REVIEW_NATIVE_START_PROBE ", JSON.stringify({"passed": 1 if ok else 0, "failed": 0 if ok else 1, "backend": backend, "extension_available": available, "file_io_available": file_io_available, "file_exchange_ok": file_exchange_ok, "path_size": path.size()}))
	terrain.free()
	return ok

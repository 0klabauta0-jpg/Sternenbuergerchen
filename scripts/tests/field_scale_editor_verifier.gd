extends SceneTree

const EDITOR := preload("res://scenes/editor/map_editor.tscn")
const MAPS := preload("res://scripts/mission/productive_ground_maps.gd")
const PATH := "user://field_scale_editor_start.json"
var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
	print("PASS: " if condition else "FAIL: ", label)


func _run() -> void:
	var editor := EDITOR.instantiate()
	root.add_child(editor)
	await process_frame
	var map: TerrainMapData = editor.get("_terrain_map_data")
	_check(map.get_grid_topology() == "hex_axial_v1", "Normal editor start has a native hex grid")
	_check(map.get_grid_size() == Vector2i(32, 32) and map.get_place_presentation().is_empty(), "Editor starts on the new blank map")
	_check(editor.get("_map_version") == "missing", "Blank editor map has not been saved over a shipped map")
	_check(map.save_to_file(PATH) == OK, "Save new hex map")
	var saved := TerrainMapData.load_from_file(PATH)
	_check(saved.get_grid_topology() == map.get_grid_topology(), "Saved editor map reloads as hex")
	DirAccess.remove_absolute(PATH)
	for path in MAPS.ARCHIVED:
		_check(not MAPS.is_additional_playable_path(path), "Historical map excluded from automatic discovery: " + path)
		_check(FileAccess.file_exists(path), "Historical map remains available for explicitly referenced tests: " + path)
	editor.queue_free()
	await process_frame
	print("FIELD_SCALE_EDITOR failures=", failures)
	quit(0 if failures == 0 else 1)

extends SceneTree

const EDITOR := preload("res://scenes/editor/map_editor.tscn")
const MAPS := preload("res://scripts/mission/productive_ground_maps.gd")
const DRESSING := preload("res://scripts/terrain/place_reference_dressing.gd")
const ASSET := "aussenposten_frachtcontainer_01"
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
	editor.call("set_palette_type_for_authoring", ASSET)
	editor.call("set_object_placement_scale", 1.15)
	editor.set("_placement_object_rotation_degrees", 30.0)
	var cell := Vector2i(12, 12)
	editor.call("_apply_brush_at_world_position", map.get_tile_at_grid(cell).world_position)
	var props: Array = map.get_place_presentation().get("props", [])
	_check(props.size() == 1, "Place a full-sized cargo container using the editor brush")
	if props.size() == 1:
		_check(props[0].get("field_metres") == true and is_equal_approx(float(props[0].scale), 1.15), "Store authored size variation separately from metres")
		_check(props[0].reserved_grids.size() > 5 and not map.get_tile_at_grid(cell).walkable, "The new footprint blocks the occupied hexes")
		editor.call("_select_grid_with_selection_tool", cell, false)
		_check(bool(editor.call("set_selected_object_scale", 0.9)), "Resize the selected container")
	_check(map.save_to_file(PATH) == OK, "Save new hex map")
	var saved := TerrainMapData.load_from_file(PATH)
	_check(saved.get_grid_topology() == map.get_grid_topology(), "Saved editor map reloads as hex")
	var saved_props: Array = saved.get_place_presentation().get("props", [])
	_check(saved_props.size() == 1 and is_equal_approx(float(saved_props[0].scale), 0.9) and is_equal_approx(float(saved_props[0].rotation_degrees), 30.0), "Reload the resized and rotated container")
	if saved_props.size() == 1:
		var stage := Node3D.new()
		root.add_child(stage)
		var rendered: Dictionary = DRESSING.build(stage, saved.get_place_presentation())
		var placed := rendered.root.get_child(0) as Node3D
		_check(is_equal_approx(placed.scale.x, 0.9 * 1.1632), "Native model uses the metre conversion once")
		_check(is_equal_approx(placed.rotation_degrees.y, 30.0), "Native model uses the saved rotation")
		stage.free()
	DirAccess.remove_absolute(PATH)
	for path in MAPS.ARCHIVED:
		_check(not MAPS.is_additional_playable_path(path), "Historical map excluded from automatic discovery: " + path)
		_check(FileAccess.file_exists(path), "Historical map remains available for explicitly referenced tests: " + path)
	editor.queue_free()
	await process_frame
	print("FIELD_SCALE_EDITOR failures=", failures)
	quit(0 if failures == 0 else 1)

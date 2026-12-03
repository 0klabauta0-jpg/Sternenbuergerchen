extends SceneTree
## Cold native measurement for the regional authoring script. By default uses
## the direct regional placements, the editor metre assets and the outpost kit.
const DRESSING := preload("res://scripts/terrain/place_reference_dressing.gd")
const REGION_MAPS := ["satellite_crash_site", "trade_outpost", "windbruch_outpost", "Ground_Mission02_128x128"]


func _initialize() -> void:
	call_deferred("_measure")


func _json(path: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(path))


func _measure() -> void:
	var paths := {}
	for name in REGION_MAPS:
		var presentation: Dictionary = _json("res://maps/%s.json" % name).place_presentation
		for entry: Dictionary in presentation.get("props", []) + presentation.get("structures", []):
			paths[String(entry.get("path", entry.get("model", "")))] = true
	var mapping := _json("res://data/terrain_3d_asset_mapping.json")
	for id: String in mapping.models:
		if id.begins_with("aussenposten_") or id.begins_with("felsen_"):
			paths[String(mapping.models[id].model_path)] = true
	var outposts := _json("res://data/visual/outpost_structure_models.json")
	for entry in outposts.entries:
		paths[String(entry.model)] = true
		for extra: Dictionary in entry.get("extras", []):
			if extra.has("model"):
				paths[String(extra.model)] = true
	var stage := Node3D.new()
	root.add_child(stage)
	var failures := 0
	for path: String in paths:
		var scene := load(path) as PackedScene
		if scene == null:
			failures += 1
			continue
		var model := scene.instantiate() as Node3D
		stage.add_child(model)
		var bounds := DRESSING.mesh_bounds(model, stage)
		print("MODEL ", JSON.stringify({"path": path, "min": [bounds.position.x, bounds.position.y, bounds.position.z], "raw": [bounds.size.x, bounds.size.y, bounds.size.z]}))
		model.free()
	stage.free()
	print("FIELD_SCALE_NATIVE_BOUNDS failures=", failures)
	quit(0 if failures == 0 else 1)

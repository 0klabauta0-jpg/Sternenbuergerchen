extends SceneTree
const DRESSING = preload("res://scripts/terrain/place_reference_dressing.gd")
const MAP = preload("res://scripts/terrain/terrain_map_data.gd")
func _initialize() -> void: call_deferred("_probe")
func _probe() -> void:
	var all := {}
	for map_name in DirAccess.get_files_at("res://maps"):
		if not map_name.ends_with(".json"):
			continue
		var map = MAP.load_from_file("res://maps/" + map_name)
		var present: Dictionary = map.get_place_presentation()
		var types := {}
		for tile in map.get_tiles():
			var type := String(tile.object_type_id)
			if not type.is_empty():
				types[type] = int(types.get(type, 0)) + 1
		print("MAP ", JSON.stringify({"map": map_name, "size": str(map.get_grid_size()), "topology": map.get_grid_topology(), "tiles": map.get_tiles().size(), "object_types": types, "props": present.get("props", []).size(), "structures": present.get("structures", []).size(), "pads": present.get("pads", []).size()}))
		for spec: Dictionary in present.get("props", []) + present.get("structures", []):
			var path := String(spec.get("path", spec.get("model", "")))
			var scale_value := float(spec.get("scale", spec.get("model_scale", 1.0)))
			if not all.has(path): all[path] = {"variants": {}, "maps": {}}
			all[path].variants[String(spec.get("asset", spec.get("id", "")))] = scale_value
			all[path].maps[map_name] = true
	var stage := Node3D.new()
	root.add_child(stage)
	for path: String in all:
		if path.is_empty(): continue
		var packed := load(path) as PackedScene
		if packed == null: continue
		var prop := packed.instantiate() as Node3D
		stage.add_child(prop)
		var bounds := DRESSING.mesh_bounds(prop, stage)
		print("MODEL ", JSON.stringify({"path": path, "raw": [bounds.size.x, bounds.size.y, bounds.size.z], "deployment": all[path]}))
		prop.free()
	stage.free()
	quit()

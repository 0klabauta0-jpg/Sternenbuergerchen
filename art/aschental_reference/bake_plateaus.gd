extends SceneTree
## After place_aschental_plateaus.py, bake with Godot 4.6.2 --headless
## --script res://art/aschental_reference/bake_plateaus.gd.
const DIRECTORY := "res://art/aschental_reference/"
const COUNT := 1641
const ORIGIN := -205.0
const SPACING := 0.25
const AREAS: Array[Rect2] = [
	Rect2(-108, 0, 38, 21), Rect2(31, 74, 38, 31),
	Rect2(-62, -3, 21, 12), Rect2(24, -23, 16, 18),
]
const MAP_CENTER := Vector2(-4.75, -2.869752422706632)
const MAP_SCALE := 1.1632
const WALKING_LINES := [
	[Vector2(-71.0, 0.0), Vector2.RIGHT, 8.0],
	[Vector2(36.5, -14.7224318643), Vector2(-0.5, -0.8660254038), 12.0],
]
var _before: PackedByteArray
var _after: PackedByteArray


func _initialize() -> void:
	call_deferred("_bake")


func _bake() -> void:
	PortableCompressedTexture2D.set_keep_all_compressed_buffers(true)
	_before = FileAccess.get_file_as_bytes(DIRECTORY + "heightmap_150.f32")
	_after = FileAccess.get_file_as_bytes(DIRECTORY + "heightmap_plateaus_3.f32")
	if _before.size() != COUNT * COUNT * 4 or _after.size() != _before.size():
		push_error("Missing or incomplete Aschental heightmap")
		quit(1)
		return
	var source := load(DIRECTORY + "terrain_150.scn") as PackedScene
	var tree := source.instantiate() as Node3D
	for child: MeshInstance3D in tree.find_children("*", "MeshInstance3D", true, false):
		child.mesh = _rebuild(child.mesh as ArrayMesh, child.name)
	var packed := PackedScene.new()
	var result := packed.pack(tree)
	if result == OK:
		result = ResourceSaver.save(packed, DIRECTORY + "terrain_plateaus_3.scn", ResourceSaver.FLAG_COMPRESS)
	print("ASCHENTAL_PLATEAUS_BAKE ", error_string(result))
	tree.free()
	quit(0 if result == OK else 1)


func _diff_sample(x: int, z: int) -> float:
	var index := (x + z * COUNT) * 4
	return _after.decode_float(index) - _before.decode_float(index)


func _lift(point: Vector2) -> float:
	var coords := (point - Vector2.ONE * ORIGIN) / SPACING
	var ix := floori(coords.x)
	var iz := floori(coords.y)
	var tx := coords.x - ix
	var tz := coords.y - iz
	return lerpf(
		lerpf(_diff_sample(ix, iz), _diff_sample(ix + 1, iz), tx),
		lerpf(_diff_sample(ix, iz + 1), _diff_sample(ix + 1, iz + 1), tx), tz)


func _height(point: Vector2) -> float:
	var coords := (point - Vector2.ONE * ORIGIN) / SPACING
	var ix := floori(coords.x)
	var iz := floori(coords.y)
	var tx := coords.x - ix
	var tz := coords.y - iz
	var index := (ix + iz * COUNT) * 4
	var next := index + COUNT * 4
	return lerpf(
		lerpf(_after.decode_float(index), _after.decode_float(index + 4), tx),
		lerpf(_after.decode_float(next), _after.decode_float(next + 4), tx), tz)


func _walk_surface_blend(point: Vector2) -> float:
	var world := MAP_CENTER + point * MAP_SCALE
	for line in WALKING_LINES:
		var offset: Vector2 = world - line[0]
		var direction: Vector2 = line[1]
		var distance := offset.dot(direction)
		var lateral := absf(offset.cross(direction))
		if lateral < 2.6 and distance > -1.5 and distance < line[2] + 1.5:
			var end: float = line[2]
			return (1.0 - smoothstep(1.0, 2.6, lateral)) * smoothstep(-1.5, -0.4, distance) * (1.0 - smoothstep(end + 0.4, end + 1.5, distance))
	return 0.0


func _rebuild(source: ArrayMesh, label: String) -> ArrayMesh:
	var result := ArrayMesh.new()
	var changed := 0
	for surface in source.get_surface_count():
		var arrays := source.surface_get_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		for index in vertices.size():
			var vertex := vertices[index]
			var point := Vector2(vertex.x, vertex.z)
			if not AREAS.any(func(area: Rect2) -> bool: return area.has_point(point)):
				continue
			var shift := _lift(point)
			if absf(shift) < 0.00001:
				continue
			vertex.y += shift
			var walking_core := _walk_surface_blend(point)
			if walking_core > 0.0:
				# Only correct a skin near or above the local surface. Keep
				# deep backing triangles below the upper exposed surface.
				var target := _height(point)
				var backing_offset := 0.045 if label == "DurchgehenderTalboden" else 0.0
				if vertex.y >= target - 0.52:
					vertex.y = lerpf(vertex.y, target - backing_offset, walking_core)
			vertices[index] = vertex
			changed += 1
			var dx := (_lift(point + Vector2(SPACING, 0.0)) - _lift(point - Vector2(SPACING, 0.0))) / (SPACING * 2.0)
			var dz := (_lift(point + Vector2(0.0, SPACING)) - _lift(point - Vector2(0.0, SPACING))) / (SPACING * 2.0)
			var normal := normals[index]
			normals[index] = Vector3(normal.x - dx * normal.y, normal.y, normal.z - dz * normal.y).normalized()
		arrays[Mesh.ARRAY_VERTEX] = vertices
		arrays[Mesh.ARRAY_NORMAL] = normals
		result.add_surface_from_arrays(source.surface_get_primitive_type(surface), arrays, [], {}, source.surface_get_format(surface))
		result.surface_set_material(surface, source.surface_get_material(surface))
	print("ASCHENTAL_PLATEAUS_MESH ", label, " changed=", changed)
	return result

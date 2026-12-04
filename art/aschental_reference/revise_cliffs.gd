extends SceneTree
## Bake a revision of the published Aschental meshes and their shared heightfield.
## godot --path . --script res://art/aschental_reference/revise_cliffs.gd -- --out=DIR
const SOURCE := "res://art/aschental_reference/"
const REFERENCE := preload("res://scripts/terrain/aschental_reference_surface.gd")
const PIVOT := 1.0
const RISE := 1.5
# Existing western notch and the longer seam between the northern plateaus.
const FISSURES := [
	[Vector2(-44.1, -44.5), Vector2(-43.2, -29.8), 4.4, 0.72],
	[Vector2(-7.3, -50.2), Vector2(17.2, -46.1), 5.2, 0.82],
]
var _source_heights := PackedByteArray()


func _initialize() -> void:
	call_deferred("_bake")


func _bake() -> void:
	var output := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			output = arg.trim_prefix("--out=")
	if output.is_empty() or DisplayServer.get_name() == "headless":
		push_error("Provide --out=DIR and a native renderer to preserve embedded textures and MultiMesh data.")
		quit(2)
		return
	PortableCompressedTexture2D.set_keep_all_compressed_buffers(true)
	if DirAccess.make_dir_recursive_absolute(output) != OK:
		quit(2)
		return
	_source_heights = FileAccess.get_file_as_bytes(SOURCE + "heightmap.f32")
	if _source_heights.size() != REFERENCE.SAMPLE_COUNT * REFERENCE.SAMPLE_COUNT * 4:
		quit(2)
		return
	var ok := _bake_scene("terrain", output, false)
	ok = _bake_scene("apron", output, false) and ok
	ok = _bake_scene("details", output, true) and ok
	ok = _bake_heightmap(output) and ok
	print("ASCHENTAL_CLIFFS_EXPORT ", ok)
	quit(0 if ok else 1)


func _lift(y: float) -> float:
	return y + maxf(0.0, y - PIVOT) * (RISE - 1.0)


func _shift(w: float, half_width: float, extension: float) -> float:
	return extension * sin(PI * w / half_width) if absf(w) < half_width else 0.0


func _warp(point: Vector2, inverse: bool = false) -> Vector2:
	for fissure in FISSURES:
		var along: Vector2 = fissure[1] - fissure[0]
		var offset: Vector2 = point - fissure[0]
		var t := offset.dot(along) / along.length_squared()
		if t <= 0.0 or t >= 1.0:
			continue
		var normal := along.orthogonal().normalized()
		var width: float = fissure[2]
		var w := offset.dot(normal)
		if absf(w) >= width:
			continue
		var strength: float = fissure[3] * smoothstep(0.0, 0.20, t) * (1.0 - smoothstep(0.77, 1.0, t))
		if not inverse:
			return point + normal * _shift(w, width, strength)
		# The transverse warp is strictly monotone: max(extension) * PI / width < 1.
		var lo := -width
		var hi := width
		for i in 16:
			var mid := (lo + hi) * 0.5
			if mid + _shift(mid, width, strength) < w:
				lo = mid
			else:
				hi = mid
		return point + normal * ((lo + hi) * 0.5 - w)
	return point


func _height(point: Vector2) -> float:
	var n := REFERENCE.SAMPLE_COUNT
	var sample := ((point - REFERENCE.SAMPLE_ORIGIN) / REFERENCE.SAMPLE_SPACING).clamp(Vector2.ZERO, Vector2.ONE * (n - 1.00001))
	var x := floori(sample.x)
	var z := floori(sample.y)
	var a := (z * n + x) * 4
	return lerpf(
		lerpf(_source_heights.decode_float(a), _source_heights.decode_float(a + 4), sample.x - x),
		lerpf(_source_heights.decode_float(a + n * 4), _source_heights.decode_float(a + n * 4 + 4), sample.x - x),
		sample.y - z)


func _bake_heightmap(output: String) -> bool:
	var n := REFERENCE.SAMPLE_COUNT
	var heights := _source_heights.duplicate()
	for i in n * n:
		heights.encode_float(i * 4, _lift(_source_heights.decode_float(i * 4)))
	# Only the two local fissure rectangles require inverse resampling.
	for fissure in FISSURES:
		var margin := Vector2.ONE * float(fissure[2])
		var a: Vector2 = (fissure[0].min(fissure[1]) - margin - REFERENCE.SAMPLE_ORIGIN) / REFERENCE.SAMPLE_SPACING
		var b: Vector2 = (fissure[0].max(fissure[1]) + margin - REFERENCE.SAMPLE_ORIGIN) / REFERENCE.SAMPLE_SPACING
		for z in range(floori(a.y), ceili(b.y) + 1):
			for x in range(floori(a.x), ceili(b.x) + 1):
				var point := REFERENCE.SAMPLE_ORIGIN + Vector2(x, z) * REFERENCE.SAMPLE_SPACING
				var source := _warp(point, true)
				if source != point:
					heights.encode_float((z * n + x) * 4, _lift(_height(source)))
	var file := FileAccess.open(output.path_join("heightmap_150.f32"), FileAccess.WRITE)
	return file != null and file.store_buffer(heights)


func _bake_scene(kind: String, output: String, recontact: bool) -> bool:
	var source := load(SOURCE + kind + ".scn") as PackedScene
	if source == null:
		return false
	var stage := source.instantiate() as Node3D
	if recontact:
		for node: MultiMeshInstance3D in stage.find_children("*", "MultiMeshInstance3D", true, false):
			var batch := node.multimesh
			for i in batch.instance_count:
				var instance := batch.get_instance_transform(i)
				var point := node.transform * instance.origin
				var plane := Vector2(point.x, point.z)
				var warped := _warp(plane)
				var y := _height(plane)
				instance.origin = node.transform.affine_inverse() * Vector3(warped.x, point.y + _lift(y) - y, warped.y)
				batch.set_instance_transform(i, instance)
	else:
		for node: MeshInstance3D in stage.find_children("*", "MeshInstance3D", true, false):
			node.mesh = _deform_mesh(node.mesh as ArrayMesh)
	var packed := PackedScene.new()
	var result := packed.pack(stage)
	if result == OK:
		result = ResourceSaver.save(packed, output.path_join(kind + "_150.scn"), ResourceSaver.FLAG_COMPRESS)
	stage.free()
	print("ASCHENTAL_CLIFFS_ASSET ", kind, " ", error_string(result))
	return result == OK


func _deform_mesh(source: ArrayMesh) -> ArrayMesh:
	var result := ArrayMesh.new()
	for surface in source.get_surface_count():
		var arrays := source.surface_get_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL] if arrays[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
		for i in vertices.size():
			var vertex := vertices[i]
			var point := Vector2(vertex.x, vertex.z)
			var warped := _warp(point)
			vertices[i] = Vector3(warped.x, _lift(vertex.y), warped.y)
			if i >= normals.size():
				continue
			var normal := normals[i]
			if vertex.y > PIVOT:
				normal.y /= RISE
			if warped != point:
				var dx := (_warp(point + Vector2(0.02, 0.0)) - warped) * 50.0
				var dz := (_warp(point + Vector2(0.0, 0.02)) - warped) * 50.0
				var determinant := dx.cross(dz)
				var nx := (dz.y * normal.x - dx.y * normal.z) / determinant
				var nz := (dx.x * normal.z - dz.x * normal.x) / determinant
				normal.x = nx
				normal.z = nz
			normals[i] = normal.normalized()
		arrays[Mesh.ARRAY_VERTEX] = vertices
		if not normals.is_empty():
			arrays[Mesh.ARRAY_NORMAL] = normals
		result.add_surface_from_arrays(source.surface_get_primitive_type(surface), arrays, [], {}, source.surface_get_format(surface))
		result.surface_set_material(surface, source.surface_get_material(surface))
	return result

extends RefCounted
## Low curved sheet-metal roof for the Frontier building family.
## Dimensions are in the reference node's frame. Parenting to the existing
## cover keeps the building's cutaway behavior and facade placement.
const CORNER_STEPS := 8
const PROFILE := [
	Vector2(1.0, -0.10), Vector2(1.0, 0.02), Vector2(0.984, 0.23),
	Vector2(0.942, 0.49), Vector2(0.871, 0.69), Vector2(0.772, 0.84),
	Vector2(0.62, 0.95), Vector2(0.40, 0.993), Vector2(0.17, 1.0),
]
const LIP := Color("#777c70")
const EDGE := Color("#aeaea0")
const PANELS := Color("#526c71")


static func add_cover(owner: Node3D, reference: Node3D, plan: Rect2, eave_y: float, rise: float) -> MeshInstance3D:
	var finish := StandardMaterial3D.new()
	finish.vertex_color_use_as_albedo = true
	finish.vertex_color_is_srgb = true
	finish.roughness = 0.78
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(finish)
	var corners := PackedVector2Array([Vector2(1.0, 1.0), Vector2(-1.0, 1.0), Vector2(-1.0, -1.0), Vector2(1.0, -1.0)])
	var rings: Array[PackedVector3Array] = []
	var radius := minf(plan.size.x, plan.size.y) * 0.13
	var rim := plan.size * 0.5
	for point: Vector2 in PROFILE:
		var ring := PackedVector3Array()
		for q in corners.size():
			var center := corners[q] * (rim - Vector2.ONE * radius)
			for k in range(CORNER_STEPS + 1):
				var angle := (float(q) + float(k) / CORNER_STEPS) * PI * 0.5
				var xz := (center + Vector2.from_angle(angle) * radius) * point.x
				ring.append(Vector3(xz.x, point.y * rise, xz.y))
		rings.append(ring)
	for i in rings.size() - 1:
		var outer := rings[i]
		var inner := rings[i + 1]
		for k in outer.size():
			var next := (k + 1) % outer.size()
			_face(surface, [outer[k], outer[next], inner[k]],
				[_finish(i), _finish(i), _finish(i + 1)])
			_face(surface, [outer[next], inner[next], inner[k]],
				[_finish(i), _finish(i + 1), _finish(i + 1)])
	var top := rings.back() as PackedVector3Array
	var base := rings.front() as PackedVector3Array
	for k in top.size():
		var next := (k + 1) % top.size()
		_face(surface, [top[k], top[next], Vector3.UP * rise],
			[PANELS, PANELS, PANELS])
		_face(surface, [base[next], base[k], Vector3.DOWN * (rise * 0.10)], [LIP, LIP, LIP])
	surface.index()
	surface.generate_normals()
	var roof := MeshInstance3D.new()
	roof.name = "Runddach"
	roof.mesh = surface.commit()
	owner.add_child(roof)
	var center := plan.get_center()
	roof.global_transform = reference.global_transform * Transform3D(Basis.IDENTITY, Vector3(center.x, eave_y, center.y))
	return roof


static func _finish(ring: int) -> Color:
	if ring <= 1:
		return LIP.lerp(EDGE, float(ring) * 0.7)
	if ring <= 4:
		return EDGE
	return PANELS


static func _face(surface: SurfaceTool, vertices: Array, colors: Array) -> void:
	for i in 3:
		surface.set_color(colors[i])
		surface.add_vertex(vertices[i])

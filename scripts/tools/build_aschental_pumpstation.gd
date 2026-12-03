extends SceneTree
## Rebuild with Godot 4.6.2 --path . --script res://scripts/tools/build_aschental_pumpstation.gd.
## Source meshes retain the accepted station, textures and local coordinates in metres.
const TECH := "res://art/pumpstation_massprobe/technik.scn"
const HOME := "res://art/homepod_massprobe/homepod_tuer_210.glb"
const TERRAIN := "res://art/pumpstation_massprobe/landschaft.scn"
const OUTPUT := "res://art/pumpstation_massprobe/aschental_station.scn"
const FIELD_SCALE = preload("res://scripts/terrain/field_asset_scale.gd")
const ROUNDED_ROOF = preload("res://scripts/terrain/frontier_rounded_roof.gd")
const HEX = preload("res://scripts/terrain/hex_grid.gd")
const PIPE_DATA := "res://data/reference/aschental_pipe_cells.json"
const SITE_PLANE := Vector2(-4.75, -2.869752422706632)
const EXPOSED_PIPE_HEIGHT := 0.30
const POD_SCALE := 13.6 / FIELD_SCALE.UNITS_PER_METER
const FLOOR := 0.13
const OPENING_HEIGHT := 2.10
const POD_FINISHED_FLOOR := 0.024

var material := StandardMaterial3D.new()


func _initialize() -> void:
	call_deferred("_build")


func _build() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("Build the packed scene with a renderer to retain embedded textures.")
		quit(2)
		return
	PortableCompressedTexture2D.set_keep_all_compressed_buffers(true)
	var station := Node3D.new()
	station.name = "Pumpstation"
	root.add_child(station)
	var tech := (load(TECH) as PackedScene).instantiate() as Node3D
	station.add_child(tech)
	tech.position.y = -FLOOR
	var hall := tech.get_node("_Node3D_9") as Node3D
	var gang := tech.get_node("_Node3D_7") as Node3D
	var hub := tech.get_node("_Node3D_8") as Node3D
	hall.name = "Werkstatt"
	gang.name = "Gang"
	hub.name = "Verteiler"
	hall.find_child("Dach", true, false).name = "Werkstattdach"
	var hall_cut := AABB(Vector3(3.2, FLOOR + 0.008, -2.94), Vector3(2.1, OPENING_HEIGHT, 1.88))
	_cut(hall, tech, hall_cut)
	var hub_cut := AABB(Vector3(2.2, FLOOR + 0.008, -2.94), Vector3(1.03, OPENING_HEIGHT, 1.88))
	_cut(hub, tech, hub_cut)
	_cut(gang, tech, AABB(Vector3(-5.96, FLOOR + 0.075, -2.72), Vector3(5.52, OPENING_HEIGHT - 0.075, 1.44)))

	var pod := (load(HOME) as PackedScene).instantiate() as Node3D
	pod.name = "Homepod"
	tech.add_child(pod)
	pod.scale = Vector3.ONE * POD_SCALE
	pod.position = Vector3(-5.95 + 0.08 - 0.4895 * POD_SCALE, FLOOR - 0.066 * POD_SCALE, -1.60)
	var pod_roof := pod.find_child("Dach", true, false) as Node3D
	pod_roof.name = "Homepoddach"
	# One opening in the east wall leading straight into the gang, one in the original front.
	_cut(pod, tech, AABB(Vector3(-10.22, FLOOR + 0.008, -2.94), Vector3(4.62, OPENING_HEIGHT, 1.88)))
	var threshold := pod.position + Vector3(0.009 * POD_SCALE, 0.0, 0.367 * POD_SCALE)
	# Keep the rounded roof edge at the approved height. Only the concealed
	# underside where it protrudes into the open entrance needs the clearance cut.
	var roof_frame := tech.global_transform.affine_inverse() * pod_roof.global_transform
	_remesh(pod_roof, roof_frame, AABB(
		Vector3(threshold.x - 0.72, FLOOR + 1.65, 1.68), Vector3(1.44, 0.49, 0.47)), false)
	_cut(pod, tech, AABB(Vector3(threshold.x - 0.86, FLOOR + 0.009, threshold.z - 2.75), Vector3(1.72, OPENING_HEIGHT - 0.007, 3.83)), &"tripo_part_206")

	var frame := pod.find_child("tripo_part_206", true, false) as Node3D
	frame.position.y += POD_FINISHED_FLOOR / POD_SCALE
	var interior_floor := StandardMaterial3D.new()
	interior_floor.albedo_color = Color("#76685a")
	interior_floor.roughness = 0.96
	_box(tech, "HomepodLaufboden", Vector3(-16.85, FLOOR - 0.025, -5.21), Vector3(10.73, 0.025 + POD_FINISHED_FLOOR, 7.72), interior_floor)

	var flashing := StandardMaterial3D.new()
	flashing.albedo_color = Color("#9c9078")
	flashing.roughness = 0.90
	_box(tech, "Werkstattvortritt", Vector3(4.0, FLOOR - 0.10, 0.14), Vector3(12.1, 0.16, 0.48), flashing)

	material.albedo_color = Color("#685b51")
	material.roughness = 0.92
	_box(tech, "Gangboden", Vector3(-5.99, FLOOR - 0.04, -2.94), Vector3(9.8, 0.048, 1.88))
	_box(tech, "GangrahmenNord", Vector3(3.11, FLOOR - 0.042, -3.08), Vector3(0.96, OPENING_HEIGHT + 0.20, 0.14))
	_box(tech, "GangrahmenSued", Vector3(3.11, FLOOR - 0.042, -1.06), Vector3(0.96, OPENING_HEIGHT + 0.20, 0.14))
	_box(tech, "GangrahmenSturz", Vector3(3.11, FLOOR + OPENING_HEIGHT + 0.008, -3.08), Vector3(0.96, 0.16, 2.16))
	tech.get_node("_Node3D_96").position = Vector3(-15.30, FLOOR, 3.27)

	# Aschental has a flat dry stream bed. Raise only the descending pipe and intake,
	# in the same profile at their junction, keeping the tank-side flange in place.
	var pipe := tech.get_node("Leitung_zur_Ansaugung") as MeshInstance3D
	_lift_stream_pipe(pipe, tech)
	_fit_stream_intake(tech)
	_add_rounded_roofs(station)
	tech.get_node("Tankfeld").position.y += 0.095
	_add_bank_rocks(station)

	_set_owners(station, station)
	var packed := PackedScene.new()
	var output_path := OUTPUT
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--output="):
			output_path = argument.trim_prefix("--output=")
	var result := _write_pipe_hexes(pipe) if output_path == OUTPUT else OK
	if result == OK:
		result = packed.pack(station)
	if result == OK:
		result = ResourceSaver.save(packed, output_path, ResourceSaver.FLAG_COMPRESS)
	station.free()
	print("ASCHENTAL_PUMPSTATION_BUILD result=", result)
	quit(0 if result == OK else 1)


func _add_rounded_roofs(station: Node3D) -> void:
	var pod := station.find_child("Homepoddach", true, false) as Node3D
	var gang := station.find_child("Gangdach", true, false) as Node3D
	var hub := station.find_child("Kreuzungsdach", true, false) as Node3D
	ROUNDED_ROOF.add_cover(pod, station, Rect2(-17.35, -4.85, 11.55, 7.64), 2.61, 0.78)
	# Carry the original rooftop service cylinder and fittings with the
	# cutaway cover, seating them on the new curved sheet.
	for part in ["tripo_part_5", "tripo_part_68", "tripo_part_69"]:
		var fitting := pod.get_parent().find_child(part, true, false) as Node3D
		fitting.reparent(pod, true)
		fitting.global_position += Vector3(-0.15, 0.63, 0.64)
	ROUNDED_ROOF.add_cover(gang, station, Rect2(-5.96, -3.20, 5.53, 2.40), 2.64, 0.39)
	ROUNDED_ROOF.add_cover(hub, station, Rect2(-1.12, -4.09, 4.24, 4.18), 3.01, 0.50)


func _fit_stream_intake(tech: Node3D) -> void:
	# The authored pipe ends at x=1.45, centered around z=16.76 and
	# y=0.59 above the dry bed. Keep that axis for the flange and strainer.
	tech.get_node("Ansaugsockel_im_Kies").free()
	var intake := Node3D.new()
	intake.name = "Ansaugfilter"
	tech.add_child(intake)
	intake.position = Vector3(1.12, FLOOR, 16.76)
	var bed := _intake_material(Color("#8d826c"))
	var shell := _intake_material(Color("#597170"))
	var rim := _intake_material(Color("#aea891"))
	var grille := _intake_material(Color("#363f3c"))
	_cylinder(intake, "Auflager", Vector3(0, 0.065, 0), 0.84, 0.74, 0.19, bed)
	_cylinder(intake, "Filtergehaeuse", Vector3(0, 0.41, 0), 0.54, 0.56, 0.50, shell)
	_cylinder(intake, "Verschlussring", Vector3(0, 0.67, 0), 0.58, 0.57, 0.09, rim)
	_cylinder(intake, "Sieb", Vector3(0, 0.72, 0), 0.47, 0.49, 0.055, grille)
	var collar := _cylinder(intake, "Rohrflansch", Vector3(0.62, 0.594, 0), 0.295, 0.295, 0.18, rim)
	collar.rotation.z = PI * 0.5
	for z: float in [-0.31, -0.21, -0.11, 0, 0.11, 0.21, 0.31]:
		var span := 2.0 * sqrt(0.442 * 0.442 - z * z)
		_box(intake, "SiebStab", Vector3(-span * 0.5, 0.75, z - 0.021), Vector3(span, 0.027, 0.042), rim)


func _intake_material(color: Color) -> StandardMaterial3D:
	var finish := StandardMaterial3D.new()
	finish.albedo_color = color
	finish.roughness = 0.86
	return finish


func _cylinder(parent: Node3D, label: String, center: Vector3, lower_radius: float, upper_radius: float,
		height: float, finish: Material) -> MeshInstance3D:
	var detail := MeshInstance3D.new()
	var shape := CylinderMesh.new()
	shape.bottom_radius = lower_radius
	shape.top_radius = upper_radius
	shape.height = height
	shape.radial_segments = 24
	shape.rings = 0
	shape.material = finish
	detail.mesh = shape
	detail.name = label
	detail.position = center
	parent.add_child(detail)
	return detail


func _add_bank_rocks(station: Node3D) -> void:
	var source := (load(TERRAIN) as PackedScene).instantiate()
	for spec in [
		["Originalstein56", Vector3(-2.20, -0.22, 16.65), 0.82],
		["Originalstein57", Vector3(3.35, -0.11, 18.18), 0.85],
		["Originalstein58", Vector3(4.60, -0.13, 17.12), 0.66],
		["Originalstein46", Vector3(-14.35, -0.03, 7.30), 0.69],
		["Originalstein52", Vector3(-15.65, -0.03, 7.60), 0.53],
	]:
		var rock := source.get_node(spec[0]) as Node3D
		rock.owner = null
		source.remove_child(rock)
		station.add_child(rock)
		rock.position = spec[1]
		rock.scale *= float(spec[2])
	source.free()


func _set_owners(parent: Node, owner_node: Node) -> void:
	for child in parent.get_children():
		child.scene_file_path = ""
		child.owner = owner_node
		_set_owners(child, owner_node)


func _box(parent: Node3D, label: String, corner: Vector3, size: Vector3, finish: Material = null) -> void:
	var node := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = finish if finish != null else material
	node.name = label
	node.mesh = mesh
	parent.add_child(node)
	node.position = corner + size * 0.5


func _cut(part: Node3D, reference: Node3D, opening: AABB, keep: StringName = &"") -> void:
	for mesh_node: MeshInstance3D in part.find_children("*", "MeshInstance3D", true, false):
		if mesh_node.name == keep or mesh_node.name == &"Homepoddach":
			continue
		var transform := reference.global_transform.affine_inverse() * mesh_node.global_transform
		if not (transform * mesh_node.get_aabb()).intersects(opening):
			continue
		_remesh(mesh_node, transform, opening, false)


func _lift_stream_pipe(mesh_node: MeshInstance3D, reference: Node3D) -> void:
	_remesh(mesh_node, reference.global_transform.affine_inverse() * mesh_node.global_transform, AABB(), true)



func _write_pipe_hexes(pipe: MeshInstance3D) -> Error:
	var pipe_cells: Dictionary = {}
	var crossing_cells: Dictionary = {}
	var faces := pipe.mesh.get_faces()
	for index in range(0, faces.size(), 3):
		var a := pipe.to_global(faces[index]) * FIELD_SCALE.UNITS_PER_METER
		var b := pipe.to_global(faces[index + 1]) * FIELD_SCALE.UNITS_PER_METER
		var c := pipe.to_global(faces[index + 2]) * FIELD_SCALE.UNITS_PER_METER
		var pitch := maxi(1, ceili(maxf(a.distance_to(b), maxf(b.distance_to(c), c.distance_to(a))) / 0.20))
		for i in range(pitch + 1):
			for j in range(pitch + 1 - i):
				var point := a + (b - a) * (float(i) / pitch) + (c - a) * (float(j) / pitch)
				var plane := Vector2(point.x, point.z) + SITE_PLANE
				var grid: Vector2i = HEX.round_axial(HEX.plane_to_axial(plane))
				if point.y >= EXPOSED_PIPE_HEIGHT:
					pipe_cells[grid] = true
				elif point.y < -0.15 and plane.x >= 9.0 and plane.x <= 12.1:
					crossing_cells[grid] = true
	for grid in pipe_cells:
		crossing_cells.erase(grid)
	var file := FileAccess.open(PIPE_DATA, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify({"blockers": _sorted_grid_pairs(pipe_cells), "crossing": _sorted_grid_pairs(crossing_cells)}, "\t") + "\n")
	var status := file.get_error()
	file.close()
	return status


func _sorted_grid_pairs(cells: Dictionary) -> Array:
	var grids := cells.keys()
	grids.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y < b.y or (a.y == b.y and a.x < b.x))
	return grids.map(func(grid: Vector2i) -> Array: return [grid.x, grid.y])

func _remesh(node: MeshInstance3D, transform: Transform3D, opening: AABB, lift: bool) -> void:
	var mesh := ArrayMesh.new()
	var inverse := transform.affine_inverse()
	for surface in node.mesh.get_surface_count():
		var arrays := node.mesh.surface_get_arrays(surface)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var uvs = arrays[Mesh.ARRAY_TEX_UV]
		var indices = arrays[Mesh.ARRAY_INDEX]
		var count: int = points.size() if indices == null or indices.is_empty() else indices.size()
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		tool.set_material(node.mesh.surface_get_material(surface))
		var emitted := 0
		for start in range(0, count, 3):
			var polygon: Array = []
			for k in range(start, start + 3):
				var i: int = k if indices == null or indices.is_empty() else indices[k]
				var p := transform * points[i]
				polygon.append([p, normals[i], uvs[i] if uvs != null and not uvs.is_empty() else Vector2.ZERO])
			if lift:
				emitted += _emit_pipe(_split_pipe_face(polygon), tool, inverse)
				continue
			# Partition by the six planes. Emit each exterior polygon once.
			for axis in 3:
				emitted += _emit(tool, _clip(polygon, axis, opening.position[axis], false), inverse)
				polygon = _clip(polygon, axis, opening.position[axis], true)
				emitted += _emit(tool, _clip(polygon, axis, opening.end[axis], true), inverse)
				polygon = _clip(polygon, axis, opening.end[axis], false)
				if polygon.size() < 3:
					break
		if emitted == 0:
			continue
		tool.index()
		if uvs != null and not uvs.is_empty():
			tool.generate_tangents()
		tool.commit(mesh)
	node.mesh = mesh



func _split_pipe_face(polygon: Array) -> Array:
	# Long original segments straddle the crossing. Split those faces before
	# lowering the pipe so the central run actually lies below the approach.
	var strips: Array = []
	for world_x: float in [6.7, 7.85, 9.0, 12.1, 13.25, 14.4]:
		var limit := (world_x - SITE_PLANE.x) / FIELD_SCALE.UNITS_PER_METER
		strips.append(_clip(polygon, 0, limit, false))
		polygon = _clip(polygon, 0, limit, true)
	strips.append(polygon)
	return strips


func _emit_pipe(strips: Array, tool: SurfaceTool, inverse: Transform3D) -> int:
	var emitted := 0
	for strip: Array in strips:
		var bent: Array = []
		for vertex: Array in strip:
			var p: Vector3 = vertex[0]
			var x := SITE_PLANE.x + p.x * FIELD_SCALE.UNITS_PER_METER
			var burial := smoothstep(6.7, 9.0, x) * (1.0 - smoothstep(12.1, 14.4, x))
			p.y += 1.97 * smoothstep(5.5, 15.0, p.z) - burial * 2.15
			bent.append([p, vertex[1], vertex[2]])
		emitted += _emit(tool, bent, inverse)
	return emitted

func _clip(polygon: Array, axis: int, limit: float, above: bool) -> Array:
	var result: Array = []
	if polygon.is_empty():
		return result
	var previous: Array = polygon.back()
	for vertex: Array in polygon:
		var a: float = previous[0][axis] - limit
		var b: float = vertex[0][axis] - limit
		var inside_a := a >= 0.0 if above else a < 0.0
		var inside_b := b >= 0.0 if above else b < 0.0
		if inside_a != inside_b:
			var t := a / (a - b)
			result.append([previous[0].lerp(vertex[0], t), previous[1].lerp(vertex[1], t).normalized(), previous[2].lerp(vertex[2], t)])
		if inside_b:
			result.append(vertex)
		previous = vertex
	return result


func _emit(tool: SurfaceTool, polygon: Array, inverse: Transform3D) -> int:
	var triangles := 0
	for i in range(1, polygon.size() - 1):
		var a: Vector3 = polygon[0][0]
		var b: Vector3 = polygon[i][0]
		var c: Vector3 = polygon[i + 1][0]
		if (b - a).cross(c - a).length_squared() < 1e-14:
			continue
		for index in [0, i, i + 1]:
			var vertex: Array = polygon[index]
			tool.set_normal(vertex[1])
			tool.set_uv(vertex[2])
			tool.add_vertex(inverse * Vector3(vertex[0]))
		triangles += 1
	return triangles

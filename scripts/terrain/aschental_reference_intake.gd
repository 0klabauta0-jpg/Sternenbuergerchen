extends RefCounted
## Fits the station's dry-bed visual to restored Aschental. The registered pipe
## cells, terrain admission, and historical pump-station scene stay untouched.

const REFERENCE_SURFACE := preload("res://scripts/terrain/aschental_reference_surface.gd")
const STATION_SCENE := "res://art/pumpstation_massprobe/aschental_station.scn"
# Native MultiMesh indices for the nine existing concrete piers and their collars.
const COLLARS := [
	Vector2i(39, 40), Vector2i(41, 50), Vector2i(51, 52),
	Vector2i(53, 62), Vector2i(63, 72), Vector2i(73, 74),
	Vector2i(75, 76), Vector2i(77, 86), Vector2i(87, 96),
]
# Station-local x and the measured correction of the exposed bank span in metres.
# The crossing and tank flange keep their bends from the published mesh.
const BANK_PROFILE := [
	Vector2(4.32, 0.0), Vector2(6.40, -1.84), Vector2(7.10, -1.64),
	Vector2(9.10, -2.13), Vector2(9.70, -2.00), Vector2(10.55, -0.91),
	Vector2(11.25, -0.21), Vector2(11.82, 0.0),
]


static func fit(station: Node3D, surface: REFERENCE_SURFACE) -> bool:
	if station == null or station.scene_file_path != STATION_SCENE:
		return false
	var tech := station.get_node_or_null("PumpstationTechnik") as Node3D
	if tech == null or tech.has_meta(&"aschental_reference_bed_fitted"):
		return false
	var intake := tech.get_node_or_null("Ansaugfilter") as Node3D
	var pipe := tech.get_node_or_null("Leitung_zur_Ansaugung") as MeshInstance3D
	var piers := tech.get_node_or_null("Station_Platten") as MultiMeshInstance3D
	var fittings := tech.get_node_or_null("Station_Rohre") as MultiMeshInstance3D
	if intake == null or pipe == null or piers == null or fittings == null:
		return false

	var old_intake := station.to_local(intake.global_position)
	var intake_bed := _bed_at(station, surface, old_intake)
	# The strainer's original footing starts 3 cm below its anchor.
	var intake_drop := intake_bed - old_intake.y + 0.025
	intake.position.y += intake_drop
	_extend_intake_footing(station, intake, surface)
	_fit_pipe(station, pipe, intake_drop)
	# The dummy renderer does not expose the original MultiMesh buffers.
	if DisplayServer.get_name() != "headless":
		_fit_piers(station, pipe, piers, fittings, surface)
	for label in [&"Originalstein56", &"Originalstein57", &"Originalstein58"]:
		var rock := station.get_node_or_null(NodePath(label)) as MeshInstance3D
		if rock != null:
			var bounds := rock.transform * rock.get_aabb()
			rock.position.y += _bed_at(station, surface, bounds.get_center()) - bounds.position.y - bounds.size.y * 0.26
	tech.set_meta(&"aschental_reference_bed_fitted", true)
	return true


static func _bed_at(station: Node3D, surface: REFERENCE_SURFACE, local: Vector3) -> float:
	var world := station.to_global(local)
	world.y = surface.height_at(Vector2(world.x, world.z))
	return station.to_local(world).y


static func _extend_intake_footing(station: Node3D, intake: Node3D, surface: REFERENCE_SURFACE) -> void:
	var footing := intake.get_node("Auflager") as MeshInstance3D
	var top := footing.mesh as CylinderMesh
	var origin := station.to_local(intake.global_position)
	var foot_level := origin.y
	for i in range(24):
		var angle := TAU * float(i) / 24.0
		var point := origin + Vector3(cos(angle), 0.0, sin(angle)) * top.bottom_radius
		foot_level = minf(foot_level, _bed_at(station, surface, point))
	var base := CylinderMesh.new()
	base.bottom_radius = top.bottom_radius
	base.top_radius = top.bottom_radius
	base.radial_segments = top.radial_segments
	base.rings = 0
	base.height = origin.y - foot_level + 0.12
	base.material = top.material
	var extension := MeshInstance3D.new()
	extension.name = "Uferfundament"
	extension.mesh = base
	extension.position.y = -0.025 - base.height * 0.5
	intake.add_child(extension)


static func _bank_correction(x: float, intake_drop: float) -> float:
	var previous := Vector2(BANK_PROFILE[0].x, intake_drop)
	for i in range(1, BANK_PROFILE.size()):
		var point: Vector2 = BANK_PROFILE[i]
		if x <= point.x:
			return lerpf(previous.y, point.y, smoothstep(previous.x, point.x, x))
		previous = point
	return 0.0


static func _fit_pipe(station: Node3D, pipe: MeshInstance3D, intake_drop: float) -> void:
	var original := pipe.mesh as ArrayMesh
	var fitted := ArrayMesh.new()
	var frame := station.global_transform.affine_inverse() * pipe.global_transform
	for surface in original.get_surface_count():
		var arrays := original.surface_get_arrays(surface)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var tangents: PackedFloat32Array = arrays[Mesh.ARRAY_TANGENT]
		for i in points.size():
			var x := (frame * points[i]).x
			var slope := (_bank_correction(x + 0.025, intake_drop) - _bank_correction(x - 0.025, intake_drop)) / 0.05
			points[i].y += _bank_correction(x, intake_drop)
			var normal := normals[i]
			normals[i] = Vector3(normal.x - slope * normal.y, normal.y, normal.z).normalized()
			if not tangents.is_empty():
				var j := i * 4
				var tangent := Vector3(tangents[j], tangents[j + 1] + slope * tangents[j], tangents[j + 2]).normalized()
				tangents[j] = tangent.x
				tangents[j + 1] = tangent.y
				tangents[j + 2] = tangent.z
		arrays[Mesh.ARRAY_VERTEX] = points
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_TANGENT] = tangents
		fitted.add_surface_from_arrays(original.surface_get_primitive_type(surface), arrays)
		fitted.surface_set_material(surface, original.surface_get_material(surface))
	pipe.mesh = fitted


static func _fit_piers(station: Node3D, pipe: MeshInstance3D, piers: MultiMeshInstance3D,
		fittings: MultiMeshInstance3D, surface: REFERENCE_SURFACE) -> void:
	if piers.multimesh.instance_count != 16 or fittings.multimesh.instance_count != 133:
		return
	piers.multimesh = piers.multimesh.duplicate()
	fittings.multimesh = fittings.multimesh.duplicate()
	var plate_frame := station.global_transform.affine_inverse() * piers.global_transform
	var ring_frame := station.global_transform.affine_inverse() * fittings.global_transform
	var pipe_frame := station.global_transform.affine_inverse() * pipe.global_transform
	var vertices := pipe.mesh.get_faces()
	for i in vertices.size():
		vertices[i] = pipe_frame * vertices[i]

	# The old flat-basin assembly survives in batch indices even though its
	# foundation node was replaced by the round strainer. Suppress that ghost.
	for i in range(0, 19):
		_hide_instance(fittings.multimesh, i)
	for i in range(112, 133):
		_hide_instance(fittings.multimesh, i)

	for i in COLLARS.size():
		var range_indices: Vector2i = COLLARS[i]
		var pier_index := i + 1
		var pier_frame := plate_frame * piers.multimesh.get_instance_transform(pier_index)
		var pipe_section := _pipe_section(vertices, pier_frame.origin.x)
		if not pipe_section.has_area():
			continue
		var axis := Vector3(pier_frame.origin.x, pipe_section.get_center().x, pipe_section.get_center().y)
		var mesh_width := pier_frame.basis.x.length()
		var mesh_depth := pier_frame.basis.z.length()
		var bed := _bed_at(station, surface, axis)
		# A buried pipe has no above-ground pier or collar.
		if axis.y < bed + 0.24:
			_hide_instance(piers.multimesh, pier_index)
			for index in range(range_indices.x, range_indices.y + 1):
				_hide_instance(fittings.multimesh, index)
			continue

		var bottom := bed
		for x_sign: float in [-0.5, 0.5]:
			for z_sign: float in [-0.5, 0.5]:
				var corner := axis + Vector3(mesh_width * x_sign, 0.0, mesh_depth * z_sign)
				bottom = minf(bottom, _bed_at(station, surface, corner))
		bottom -= 0.18
		var top := axis.y - 0.16
		pier_frame.origin = Vector3(axis.x, (bottom + top) * 0.5, axis.z)
		pier_frame.basis.y = Vector3.UP * (top - bottom)
		piers.multimesh.set_instance_transform(pier_index, plate_frame.affine_inverse() * pier_frame)

		var ring := ring_frame * fittings.multimesh.get_instance_transform(range_indices.x)
		var delta := Vector3(0.0, axis.y - ring.origin.y, axis.z - ring.origin.z)
		for index in range(range_indices.x, range_indices.y + 1):
			var fitting := ring_frame * fittings.multimesh.get_instance_transform(index)
			fitting.origin += delta
			fittings.multimesh.set_instance_transform(index, ring_frame.affine_inverse() * fitting)


static func _hide_instance(mesh: MultiMesh, index: int) -> void:
	# Bury removed pieces well below the basin without reindexing related instances.
	var frame := mesh.get_instance_transform(index)
	frame.origin.y = -5.0
	mesh.set_instance_transform(index, frame)


static func _pipe_section(points: PackedVector3Array, x: float) -> Rect2:
	var section := Rect2()
	var found := false
	for i in range(0, points.size(), 3):
		for edge in range(3):
			var a := points[i + edge]
			var b := points[i + (edge + 1) % 3]
			if (a.x < x) == (b.x < x):
				continue
			var point := a.lerp(b, inverse_lerp(a.x, b.x, x))
			var plane := Vector2(point.y, point.z)
			section = section.expand(plane) if found else Rect2(plane, Vector2.ZERO)
			found = true
	return section

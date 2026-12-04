extends "res://scripts/tools/build_aschental_pumpstation.gd"
## Offline authoring of the lab roof at the existing Aschental door heights.
## godot --headless --path . --script res://scripts/tools/build_aschental_reference_roof.gd

const STATION := "res://art/pumpstation_massprobe/aschental_station.scn"
const SOURCE_ROOF := "res://art/frontier_reference_roofs/Dach.glb"
const FITTED_ROOF := "res://art/frontier_reference_roofs/Aschental-Homepod.res"
const CLIP_BOTTOM := 1.60
const CLIP_TOP := 2.13
const DOOR_CLEARANCES := [
	Rect2(-12.28, 0.92, 1.59, 2.08),
	Rect2(-9.10, -2.94, 3.67, 1.88),
]


func _initialize() -> void:
	call_deferred("_build_fitted_roof")


func _build_fitted_roof() -> void:
	var station := (load(STATION) as PackedScene).instantiate() as Node3D
	root.add_child(station)
	var roof := station.find_child("Homepoddach", true, false) as MeshInstance3D
	var laboratory := (load(SOURCE_ROOF) as PackedScene).instantiate()
	var original := laboratory as MeshInstance3D
	if original == null:
		original = laboratory.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	roof.mesh = original.mesh
	laboratory.free()
	var frame := station.global_transform.affine_inverse() * roof.global_transform
	for bounds: Rect2 in DOOR_CLEARANCES:
		var cut := AABB(Vector3(bounds.position.x, CLIP_BOTTOM, bounds.position.y),
			Vector3(bounds.size.x, CLIP_TOP - CLIP_BOTTOM, bounds.size.y))
		_remesh(roof, frame, cut, false)
	if not _has_clear_passages(roof.mesh, frame):
		push_error("Fitted Homepod roof intrudes into a door clearance.")
		station.free()
		quit(1)
		return
	for surface in roof.mesh.get_surface_count():
		roof.mesh.surface_set_material(surface, null)
	var saved := ResourceSaver.save(roof.mesh, FITTED_ROOF, ResourceSaver.FLAG_COMPRESS)
	print("ASCHENTAL_HOME_ROOF result=", saved, " triangles=", roof.mesh.get_faces().size() / 3)
	station.free()
	quit(0 if saved == OK else 1)


func _has_clear_passages(mesh: Mesh, frame: Transform3D) -> bool:
	var faces := mesh.get_faces()
	var inverse := frame.affine_inverse()
	for portal in [
		[Vector3(-11.50, 0, 5), Vector3(-11.50, 0, 1), Vector3.RIGHT],
		[Vector3(-8.8, 0, -2), Vector3(5.5, 0, -2), Vector3.BACK],
	]:
		for shoulder: float in [-0.26, 0.0, 0.26]:
			for height: float in [1.76, 2.10]:
				var offset: Vector3 = portal[2] * shoulder + Vector3.UP * height
				var a := inverse * (Vector3(portal[0]) + offset)
				var b := inverse * (Vector3(portal[1]) + offset)
				for i in range(0, faces.size(), 3):
					if Geometry3D.segment_intersects_triangle(a, b, faces[i], faces[i + 1], faces[i + 2]) != null:
						return false
	return true

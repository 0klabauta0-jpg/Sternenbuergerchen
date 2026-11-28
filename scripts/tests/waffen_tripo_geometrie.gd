extends RefCounted
## Geometrie-Vermessung der Tripo-Waffen (nur Test/Probe, kein Spielcode). Siehe waffen_tripo_geometrie_probe.gd.

const END_SLICE := 0.06      # aeussere Laengenanteile je Ende
const LOW_BAND := 0.12       # untere Hoehenanteile = Griff/Fuss
const TUBE_RATIO := 0.15     # Enden gleich dick (Rohr), wenn Querschnitte sich um weniger unterscheiden
const GRIP_HEIGHT := 0.6     # Handflaeche: 60 % von Unterkante zur Laufachse


static func analyse(path: String) -> Dictionary:
	var scene := load(path) as PackedScene
	if scene == null:
		return {}
	var root: Node3D = scene.instantiate()
	var points := PackedVector3Array()
	var uvs := PackedVector2Array()
	var triangles := 0
	var image: Image = null
	var primary_mesh_path := ""
	var primary_to_root := Transform3D.IDENTITY
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi.mesh == null:
			continue
		var rel := Transform3D.IDENTITY
		var walk: Node = mi
		while walk != null and walk != root:
			if walk is Node3D:
				rel = (walk as Node3D).transform * rel
			walk = walk.get_parent()
		if primary_mesh_path.is_empty():
			primary_mesh_path = str(root.get_path_to(mi))
			primary_to_root = rel
		for s in mi.mesh.get_surface_count():
			var arrays: Array = mi.mesh.surface_get_arrays(s)
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var tex: Variant = arrays[Mesh.ARRAY_TEX_UV]
			var idx: Variant = arrays[Mesh.ARRAY_INDEX]
			triangles += (PackedInt32Array(idx).size() if idx != null else verts.size()) / 3
			for i in verts.size():
				points.append(rel * verts[i])
				uvs.append(PackedVector2Array(tex)[i] if tex != null and i < PackedVector2Array(tex).size() else Vector2(-1, -1))
			if image == null:
				var mat := mi.get_active_material(s) as BaseMaterial3D
				if mat != null and mat.albedo_texture != null and not mat.albedo_texture.resource_path.is_empty():
					image = Image.load_from_file(ProjectSettings.globalize_path(mat.albedo_texture.resource_path))
					if image != null:
						image.convert(Image.FORMAT_RGBA8)
	root.free()
	if points.is_empty():
		return {}
	var low := points[0]
	var high := points[0]
	for p in points:
		low = low.min(p)
		high = high.max(p)
	var size := high - low
	var slice := size.z * END_SLICE
	var ends := {}
	for sign in [-1, 1]:
		var lo := Vector3(INF, INF, INF)
		var hi := -lo
		var yellow := 0
		var count := 0
		for i in points.size():
			var p := points[i]
			var inside: bool = p.z < low.z + slice if sign < 0 else p.z > high.z - slice
			if not inside:
				continue
			count += 1
			lo = lo.min(p)
			hi = hi.max(p)
			if image != null and uvs[i].x >= 0.0:
				var c := image.get_pixel(clampi(int(fposmod(uvs[i].x, 1.0) * image.get_width()), 0, image.get_width() - 1), clampi(int(fposmod(uvs[i].y, 1.0) * image.get_height()), 0, image.get_height() - 1))
				if c.h > 0.10 and c.h < 0.19 and c.s > 0.45 and c.v > 0.45:
					yellow += 1
		ends[sign] = {"cross": maxf(hi.x - lo.x, hi.y - lo.y), "center": (lo + hi) * 0.5, "yellow": yellow, "count": count}
	var grip_sum := 0.0
	var grip_count := 0
	for p in points:
		if p.y < low.y + size.y * LOW_BAND:
			grip_sum += p.z
			grip_count += 1
	var grip_z := grip_sum / maxf(float(grip_count), 1.0)
	var cross_minus: float = ends[-1].cross
	var cross_plus: float = ends[1].cross
	var muzzle_sign := 0
	var reason := ""
	if absf(cross_minus - cross_plus) / maxf(maxf(cross_minus, cross_plus), 0.0001) < TUBE_RATIO:
		muzzle_sign = 1 if int(ends[1].yellow) > int(ends[-1].yellow) else -1
		reason = "rohr_warnband"
	else:
		muzzle_sign = 1 if cross_plus < cross_minus else -1
		reason = "schmales_ende"
	var grip_opposite := grip_z * float(muzzle_sign) < 0.0
	var muzzle_center: Vector3 = ends[muzzle_sign].center
	var muzzle_point := Vector3(muzzle_center.x, muzzle_center.y, high.z if muzzle_sign > 0 else low.z)
	var grip_point := Vector3(0.5 * (low.x + high.x), lerpf(low.y, muzzle_center.y, GRIP_HEIGHT), grip_z)
	return {
		"size": size, "low": low, "high": high, "triangles": triangles,
		"cross_minus": cross_minus, "cross_plus": cross_plus,
		"yellow_minus": int(ends[-1].yellow), "yellow_plus": int(ends[1].yellow),
		"muzzle_sign": muzzle_sign, "reason": reason, "grip_z": grip_z, "grip_opposite": grip_opposite,
		"muzzle_point": muzzle_point, "grip_point": grip_point,
		"grip_fraction": (grip_point - low) / size,
		"primary_mesh_path": primary_mesh_path,
		"muzzle_mesh_local": primary_to_root.affine_inverse() * muzzle_point,
	}

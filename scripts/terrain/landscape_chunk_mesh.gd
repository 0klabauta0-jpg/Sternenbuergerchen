extends RefCounted
## Paket L1 (Gelaende Stufe 4): Landschafts-Netz je Ladestueck (8 x 8 Felder) aus landscape_height_field.gd.
## Dreiecksgitter in Achsenrichtung: Punkt (a, b) liegt bei Achse (8*cx - 0.5 + a/res, 8*cy - 0.5 + b/res).
## Nachbarstuecke teilen damit dieselben Randkoordinaten. Stuecke mit hoeherer Aufloesung als die Grundstufe
## legen ihre Randpunkte auf die Gerade der Grundstufe (keine T-Fugen, keine Risse).
## Aufloesung: Standard 4 Punkte je Feld, 8 in Stuecken mit Wand ("nah"), Uebersicht 2 (flache Stuecke 1).

const FIELD = preload("res://scripts/terrain/landscape_height_field.gd")
const CHUNK := 8
const ROW := 0.8660254037844386
const RES_STANDARD := 4
const RES_NEAR := 8
const RES_OVERVIEW := 2
const RES_OVERVIEW_FLAT := 1


## near = Kamera nah (Ansicht entscheidet mit Rueckfallweite); nur Stuecke mit Wand bekommen dann 8 Punkte je Feld.
static func detail_resolution(field, chunk: Vector2i, near: bool = true) -> int:
	return RES_NEAR if near and field.region(chunk).has_wall else RES_STANDARD


static func overview_resolution(field, chunk: Vector2i) -> int:
	return RES_OVERVIEW_FLAT if field.chunk_is_flat(chunk) else RES_OVERVIEW


## Rechnet Hoehen und Merkmale des Stuecks. Rueckgabe: Arrays fuer add_surface_from_arrays plus Zahlen.
## base_res = Aufloesung, auf deren Gerade die Randpunkte gelegt werden.
static func build_arrays(field, chunk: Vector2i, res: int, base_res: int, micro: bool = true, overview: bool = false) -> Dictionary:
	var started := Time.get_ticks_usec()
	var rg = null if overview else field.region(chunk)
	var n := CHUNK * res
	var m := n + 3 # Ring fuer die Normalen: Index -1 .. n+1
	var q0 := float(chunk.x * CHUNK) - 0.5
	var r0 := float(chunk.y * CHUNK) - 0.5
	var step := 1.0 / float(res)
	var cs: float = field.cell_size
	var heights := PackedFloat32Array()
	heights.resize(m * m)
	var count := (n + 1) * (n + 1)
	var colors := PackedColorArray()
	colors.resize(count)
	# CUSTOM0 = (Fusshoehe, Wand 0/1, Kruemmung, 2 + Schuttfuss 0..1). Paket A2: vierter Wert; "2 +" damit Netze ohne
	# vierten Wert (Ring, Hexfelder) im Shader sicher 0 lesen.
	var custom := PackedFloat32Array()
	custom.resize(count * 4)
	var inside := PackedByteArray()
	inside.resize(count)
	var out := PackedFloat32Array()
	out.resize(8)
	for bb in m:
		var b := bb - 1
		var r := r0 + float(b) * step
		for aa in m:
			var a := aa - 1
			var q := q0 + float(a) * step
			var x := q + r * 0.5
			var z := r * ROW
			if overview:
				field.overview_sample(q, r, out)
			else:
				field.eval_in(rg, x, z, out, micro)
			heights[bb * m + aa] = out[0]
			if a >= 0 and b >= 0 and a <= n and b <= n:
				var v := b * (n + 1) + a
				colors[v] = Color(out[1], out[2], out[3], out[4])
				custom[v * 4] = out[5]
				custom[v * 4 + 1] = out[6]
				custom[v * 4 + 3] = 2.0 + out[7]
				var cell: Vector2i = FIELD.HEX.round_axial(Vector2(q, r))
				inside[v] = 1 if field.tile_exists(cell) else 0
	# Rand auf die Gerade der Grundstufe legen (auch der Ring daneben, damit die Normalen dazu passen).
	var ratio := res / maxi(base_res, 1)
	if ratio > 1:
		for t in range(n + 1):
			var rest := t % ratio
			if rest == 0:
				continue
			var lo := t - rest
			var hi := lo + ratio
			var f := float(rest) / float(ratio)
			for side in [0, n]:
				# Rand a = side (senkrecht laufend in b = t)
				var ia: int = int(side) + 1
				heights[(t + 1) * m + ia] = lerpf(heights[(lo + 1) * m + ia], heights[(hi + 1) * m + ia], f)
				# Rand b = side (laufend in a = t)
				var ib: int = int(side) + 1
				heights[ib * m + t + 1] = lerpf(heights[ib * m + lo + 1], heights[ib * m + hi + 1], f)
	var vertices := PackedVector3Array()
	vertices.resize(count)
	var normals := PackedVector3Array()
	normals.resize(count)
	var inv := 1.0 / (2.0 * step)
	for b in range(n + 1):
		var r := r0 + float(b) * step
		for a in range(n + 1):
			var q := q0 + float(a) * step
			var k := (b + 1) * m + (a + 1)
			var h := heights[k]
			var v := b * (n + 1) + a
			vertices[v] = Vector3((q + r * 0.5) * cs, h, r * ROW * cs)
			var hq := (heights[k + 1] - heights[k - 1]) * inv
			var hr := (heights[k + m] - heights[k - m]) * inv
			normals[v] = Vector3(-ROW * cs * hq, ROW * cs * cs, cs * (0.5 * hq - hr)).normalized()
			# Paket L2: Kruemmung (Laplace auf dem Dreiecksgitter, 6 Nachbarn im Abstand step * cs):
			# negativ = Kuppe/Oberkante, positiv = Mulde/Wandfuss. Als CUSTOM0.z fuer Saum und Fuss im Shader.
			var ring := heights[k + 1] + heights[k - 1] + heights[k + m] + heights[k - m] + heights[k + 1 - m] + heights[k - 1 + m]
			custom[v * 4 + 2] = (ring - 6.0 * h) * 2.0 / (3.0 * step * step * cs * cs)
	var indices := PackedInt32Array()
	var stride := n + 1
	for b in range(n):
		for a in range(n):
			var v00 := b * stride + a
			var v10 := v00 + 1
			var v01 := v00 + stride
			var v11 := v01 + 1
			if inside[v00] == 1 or inside[v10] == 1 or inside[v01] == 1:
				indices.append(v00)
				indices.append(v10)
				indices.append(v01)
			if inside[v10] == 1 or inside[v11] == 1 or inside[v01] == 1:
				indices.append(v10)
				indices.append(v11)
				indices.append(v01)
	return {"vertices": vertices, "normals": normals, "colors": colors, "custom": custom, "indices": indices,
		"res": res, "triangles": indices.size() / 3, "usec": Time.get_ticks_usec() - started, "wall": rg != null and rg.has_wall,
		"heights": heights, "stride": m}


static func arrays_to_mesh(data: Dictionary, material: Material = null) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	if PackedInt32Array(data["indices"]).is_empty():
		return mesh
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = data["vertices"]
	arrays[Mesh.ARRAY_NORMAL] = data["normals"]
	arrays[Mesh.ARRAY_COLOR] = data["colors"]
	arrays[Mesh.ARRAY_CUSTOM0] = data["custom"]
	arrays[Mesh.ARRAY_INDEX] = data["indices"]
	var flags := Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, flags)
	if material != null:
		mesh.surface_set_material(0, material)
	return mesh


## Netz eines Ladestuecks in der Detailstufe (4 oder 8).
static func build_detail(field, chunk: Vector2i, material: Material = null, res: int = 0) -> Dictionary:
	if res <= 0:
		res = detail_resolution(field, chunk)
	var data := build_arrays(field, chunk, res, RES_STANDARD, true)
	data["mesh"] = arrays_to_mesh(data, material)
	return data


## Uebersicht: alle Stuecke mit 2 (flach 1) Punkten je Feld, zu Bloecken von block x block Stuecken zusammengefasst.
## Rueckgabe {meshes: Array[ArrayMesh], triangles, usec, chunks}.
static func build_overview(field, chunks: Array, material: Material = null, block: int = 4) -> Dictionary:
	var started := Time.get_ticks_usec()
	var groups := {}
	for chunk: Vector2i in chunks:
		var key := Vector2i(floori(float(chunk.x) / float(block)), floori(float(chunk.y) / float(block)))
		if not groups.has(key):
			groups[key] = []
		groups[key].append(chunk)
	var keys: Array = groups.keys()
	keys.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y < b.y or (a.y == b.y and a.x < b.x))
	var meshes: Array = []
	var triangles := 0
	for key: Vector2i in keys:
		var vertices := PackedVector3Array()
		var normals := PackedVector3Array()
		var colors := PackedColorArray()
		var custom := PackedFloat32Array()
		var indices := PackedInt32Array()
		var list: Array = groups[key]
		list.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y < b.y or (a.y == b.y and a.x < b.x))
		for chunk: Vector2i in list:
			var res := overview_resolution(field, chunk)
			var data := build_arrays(field, chunk, res, RES_OVERVIEW_FLAT, false, true)
			var offset := vertices.size()
			vertices.append_array(data["vertices"])
			normals.append_array(data["normals"])
			colors.append_array(data["colors"])
			custom.append_array(data["custom"])
			for index in PackedInt32Array(data["indices"]):
				indices.append(index + offset)
		if indices.is_empty():
			continue
		var mesh := arrays_to_mesh({"vertices": vertices, "normals": normals, "colors": colors, "custom": custom, "indices": indices}, material)
		meshes.append(mesh)
		triangles += indices.size() / 3
	return {"meshes": meshes, "triangles": triangles, "usec": Time.get_ticks_usec() - started, "chunks": chunks.size()}

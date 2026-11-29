extends RefCounted
## Paket L1 (Gelaende Stufe 4): Landschafts-Netz je Ladestueck (8 x 8 Felder) aus landscape_height_field.gd.
## Dreiecksgitter in Achsenrichtung: Punkt (a, b) liegt bei Achse (8*cx - 0.5 + a/res, 8*cy - 0.5 + b/res).
## Nachbarstuecke teilen damit dieselben Randkoordinaten. Stuecke mit hoeherer Aufloesung als die Grundstufe
## legen ihre Randpunkte auf die Gerade der Grundstufe (keine T-Fugen, keine Risse).
## Aufloesung: Standard 4 Punkte je Feld, 8 in Stuecken mit Wand ("nah"), Uebersicht 2 (flache Stuecke 1).

const FIELD = preload("res://scripts/terrain/landscape_height_field.gd")
const RUBBLE = preload("res://scripts/terrain/cliff_foot_rubble.gd")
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


## Paket L3 Punkt 6 (aus der Ansicht hierher, Ladezeit 29.11.): Geroellpunkte am Wandfuss und auf der Halde eines Ladestuecks.
## Reine Rechnung (darf im Hintergrundfaden laufen), gleiche Reihenfolge wie vorher in der Ansicht.
static func rubble_points(field, chunk: Vector2i, cell_size: float, step: float, units_per_meter: float, density: float) -> Array:
	var points: Array = []
	if density <= 0.0 or field == null or field.chunk_is_flat(chunk):
		return points
	for dq in range(CHUNK):
		for dr in range(CHUNK):
			var cell := Vector2i(chunk.x * CHUNK + dq, chunk.y * CHUNK + dr)
			if not field.tile_exists(cell):
				continue
			for edge in range(6):
				points.append_array(RUBBLE.landscape_points(field, cell, edge, cell_size, step, units_per_meter, density))
			# Paket A2 Runde 6: Brocken auf der Halde (aeussere, gesperrte Massivringe).
			points.append_array(RUBBLE.landscape_halde_points(field, cell, cell_size, units_per_meter, density))
	return points


## Ladezeit 29.11.: Vorrechnung eines Ladestuecks im WorkerThreadPool: Aufloesung und Netz-Arrays (samt Raster/Region des Stuecks).
## Das Netz selbst (ArrayMesh) baut der Hauptfaden aus slot["data"]. Rueckgabe {"task": id, "slot": Dictionary}; slot erst nach
## Abschluss lesen. skip_res: liegt das Netz dieser Aufloesung schon vor, wird nur die Aufloesung bestimmt (Stufenwechsel ohne Wand).
static func start_prep(field, chunk: Vector2i, near: bool, high_priority: bool = false, skip_res: int = -1) -> Dictionary:
	var slot := {}
	var fn := func() -> void:
		var res := detail_resolution(field, chunk, near)
		if res == skip_res:
			slot["res"] = res
			return
		slot["data"] = build_arrays(field, chunk, res, RES_STANDARD, true)
		slot["res"] = res
	var task := WorkerThreadPool.add_task(fn, high_priority, "landscape_prep")
	return {"task": task, "slot": slot}


## Ladezeit 29.11.: nur das Raster (Region) eines Ladestuecks im Hintergrund bauen (Kartenvorbereitung: Hex-Teile fragen die Hoehe
## in der Feldmitte ab und brauchen dafuer die Region). Rueckgabe: Aufgaben-Nummer.
static func start_region(field, chunk: Vector2i) -> int:
	var fn := func() -> void:
		field.region(chunk)
	return WorkerThreadPool.add_task(fn, false, "landscape_region")


## Pruefsumme der Netz-Arrays (fuer den Gleichheitspruefer).
static func arrays_hash(data: Dictionary) -> String:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	for key in ["vertices", "normals", "colors", "custom", "indices"]:
		ctx.update(var_to_bytes(data[key]))
	return ctx.finish().hex_encode()


## Ladezeit 29.11.: Rechnen in Hintergrundfaeden an (Vorgabe). SB_GELAENDE_FAEDEN=0 = alles im Hauptfaden wie vorher (Vergleich/Notfall).
static func threads_enabled() -> bool:
	return OS.get_environment("SB_GELAENDE_FAEDEN").strip_edges() != "0"


## Ladezeit 29.11.: fn(index) fuer index 0..count-1, auf allen Kernen (WorkerThreadPool, wartet bis alle fertig) oder seriell.
## fn darf nur in eigene Plaetze schreiben (z. B. ein Dictionary je Index).
static func run_indexed(fn: Callable, count: int, threaded: bool = true) -> void:
	if count <= 0:
		return
	if not threaded or count == 1 or not threads_enabled():
		for index in count:
			fn.call(index)
		return
	var task := WorkerThreadPool.add_group_task(fn, count, -1, true, "landscape_mesh")
	WorkerThreadPool.wait_for_group_task_completion(task)


## Netz eines Ladestuecks in der Detailstufe (4 oder 8).
static func build_detail(field, chunk: Vector2i, material: Material = null, res: int = 0) -> Dictionary:
	if res <= 0:
		res = detail_resolution(field, chunk)
	var data := build_arrays(field, chunk, res, RES_STANDARD, true)
	data["mesh"] = arrays_to_mesh(data, material)
	return data


## Uebersicht: alle Stuecke mit 2 (flach 1) Punkten je Feld, zu Bloecken von block x block Stuecken zusammengefasst.
## Rueckgabe {meshes: Array[ArrayMesh], triangles, usec, chunks}.
## Ladezeit 29.11.: die Stuecke werden im WorkerThreadPool gerechnet (threaded), zusammengesetzt wird in fester Reihenfolge im
## aufrufenden Faden; das Ergebnis ist dasselbe wie seriell (landscape_mesh_determinism_verifier).
static func build_overview(field, chunks: Array, material: Material = null, block: int = 4, threaded: bool = true) -> Dictionary:
	return overview_finish(overview_begin(field, chunks, block, threaded, true), material)


## Ladezeit 29.11.: Uebersicht in zwei Teilen. overview_begin plant und startet die Rechnung (mit Faeden ohne zu warten), je Block
## eine Aufgabe, die ihre Stuecke rechnet und wie vorher zusammenhaengt (Indexversatz beim Anhaengen); overview_finish wartet und
## baut im aufrufenden Faden nur noch die Netze.
static func overview_begin(field, chunks: Array, block: int = 4, threaded: bool = true, high_priority: bool = true) -> Dictionary:
	var started := Time.get_ticks_usec()
	var groups := {}
	for chunk: Vector2i in chunks:
		var key := Vector2i(floori(float(chunk.x) / float(block)), floori(float(chunk.y) / float(block)))
		if not groups.has(key):
			groups[key] = []
		groups[key].append(chunk)
	var keys: Array = groups.keys()
	keys.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y < b.y or (a.y == b.y and a.x < b.x))
	for key: Vector2i in keys:
		var list: Array = groups[key]
		list.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y < b.y or (a.y == b.y and a.x < b.x))
	var slots: Array = []
	for key: Vector2i in keys:
		var resolutions := PackedInt32Array()
		for chunk: Vector2i in groups[key]:
			resolutions.append(overview_resolution(field, chunk))
		slots.append({"key": key, "chunks": groups[key], "res": resolutions})
	var compute := func(index: int) -> void:
		var slot: Dictionary = slots[index]
		var vertices := PackedVector3Array()
		var normals := PackedVector3Array()
		var colors := PackedColorArray()
		var custom := PackedFloat32Array()
		var indices := PackedInt32Array()
		var list: Array = slot["chunks"]
		var resolutions: PackedInt32Array = slot["res"]
		for c in list.size():
			var data := build_arrays(field, list[c], resolutions[c], RES_OVERVIEW_FLAT, false, true)
			var offset := vertices.size()
			vertices.append_array(data["vertices"])
			normals.append_array(data["normals"])
			colors.append_array(data["colors"])
			custom.append_array(data["custom"])
			for i in PackedInt32Array(data["indices"]):
				indices.append(i + offset)
		slot["data"] = {"vertices": vertices, "normals": normals, "colors": colors, "custom": custom, "indices": indices}
	field.prepare_threads()
	var job := {"groups": groups, "keys": keys, "slots": slots, "started": started, "chunks": chunks.size(), "task": -1}
	if threaded and threads_enabled() and slots.size() > 1:
		job["task"] = WorkerThreadPool.add_group_task(compute, slots.size(), -1, high_priority, "landscape_overview")
	else:
		for index in slots.size():
			compute.call(index)
	return job


## Rechnung der Uebersicht fertig (ohne zu warten)?
static func overview_ready(job: Dictionary) -> bool:
	return int(job.get("task", -1)) < 0 or WorkerThreadPool.is_group_task_completed(int(job["task"]))


## Wartet (einmal) auf die Faeden der Uebersicht.
static func overview_wait(job: Dictionary) -> void:
	if int(job.get("task", -1)) >= 0:
		WorkerThreadPool.wait_for_group_task_completion(int(job["task"]))
		job["task"] = -1


## Wartet auf die Faeden und setzt die Netze zusammen. Rueckgabe {meshes, triangles, usec, chunks}.
static func overview_finish(job: Dictionary, material: Material = null) -> Dictionary:
	overview_wait(job)
	var meshes: Array = []
	var triangles := 0
	for slot: Dictionary in job["slots"]:
		var data: Dictionary = slot["data"]
		var indices: PackedInt32Array = data["indices"]
		if indices.is_empty():
			continue
		meshes.append(arrays_to_mesh(data, material))
		triangles += indices.size() / 3
	return {"meshes": meshes, "triangles": triangles, "usec": Time.get_ticks_usec() - int(job["started"]), "chunks": int(job["chunks"])}

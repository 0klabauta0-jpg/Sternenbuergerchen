extends RefCounted
## Paket L4.1 (Gelaende Stufe 4): Gelaende hinter dem Kartenrand ("Ring"). NUR Darstellung, nicht begehbar, keine Spielregeln.
##
## Hoehe am Punkt p (Ebenen-Koordinaten in Feldern, wie landscape_height_field.gd):
##   d = Abstand zum Rechteck der Karte (0 innen); e = Mittel der Randhoehe (Stufe des naechsten Kartenfeldes, weichgezeichnet
##   mit Radius 0,2 + 0,55 d); t = freies Gelaende (Hochflaechen in zwei Stufen, Duenen, Domain-Warp), deterministisch aus
##   dem Kartensamen. hoehe = mix(e, t, smoothstep(2, 24, d)) - kleiner Absenk am Rand. Am Kartenrand gilt damit e (= die Hoehe
##   der Randfelder): keine Wand mehr, das Gelaende laeuft weiter und wird flacher.
## Netz: dasselbe Achsengitter wie die Ladestuecke (Punkt (a, b) bei Achse (8 cx - 0,5 + a, 8 cy - 0,5 + b)), ein Punkt je Feld,
## Bloecke aus 4 x 4 Ladestuecken. Ein Viereck gehoert zum Ring, wenn sein Feld nicht zur Karte gehoert (die Ladestuecke der
## Karte decken ihre Felder samt kleinem Rand; der Ring liegt am Rand 0,03 darunter, damit nichts flackert).
## Aufbau in Scheiben (build_next), damit das Laden der Karte nicht stockt.

const FIELD = preload("res://scripts/terrain/landscape_height_field.gd")
const HEX = preload("res://scripts/terrain/hex_grid.gd")
const CHUNK := 8
const BLOCK := 4                       # Ladestuecke je Blockkante
const ROW := 0.8660254037844386
const RING_CELLS := 62.0               # Breite des Rings in Feldern (um das Kartenrechteck)
const FAR_START := 2.0
const FAR_END := 20.0
const SINK := 0.03
const EXT_SAMPLES := 13
## Unterfuellung unter den Randfeldern: so weit unter der tiefsten Stufe der anliegenden Felder (Welteinheiten).
const UNDERFILL_SINK := 0.12

var field = null
var rect := Rect2()
var cell_size: float = 1.0
var height_step: float = 0.75
var max_level: float = 1.0
var seed_value: int = 0
var enabled := false
var block_keys: Array = []             # Vector2i, nah zuerst
var block_chunks: Dictionary = {}      # Vector2i (Block) -> Array[Vector2i] (Ringstuecke)
var built_blocks: Dictionary = {}      # Vector2i -> MeshInstance3D
var triangles := 0
var build_usec := 0
var prepare_usec := 0
var _next := 0
var _noise: FastNoiseLite
var _dirs := PackedVector2Array()
var _off1 := Vector2.ZERO
var _off2 := Vector2.ZERO


## Rechnet Gelaendedaten und die Liste der Ringbloecke (ohne Netze). Rueckgabe false = nichts zu tun (Kulisse aus, leere Karte).
func configure(p_field) -> bool:
	var started := Time.get_ticks_usec()
	field = p_field
	enabled = false
	block_keys.clear()
	block_chunks.clear()
	built_blocks.clear()
	triangles = 0
	_next = 0
	if field == null or not bool(field.ext_on) or field.tile_count <= 0:
		return false
	rect = field.plane_rect
	cell_size = float(field.cell_size)
	height_step = float(field.height_step)
	max_level = maxf(float(field.max_level), 1.0)
	seed_value = int(field.map_seed)
	_noise = FastNoiseLite.new()
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise.seed = seed_value + 4711
	_noise.frequency = 1.0
	_noise.fractal_type = FastNoiseLite.FRACTAL_NONE
	_off1 = Vector2(float(seed_value % 997) * 0.37, float(seed_value % 641) * 0.53)
	_off2 = Vector2(float(seed_value % 463) * 0.71, float(seed_value % 887) * 0.29)
	_dirs = PackedVector2Array()
	for k in range(6):
		var a := float(k) * TAU / 6.0
		_dirs.append(Vector2(cos(a), sin(a)))
	# Ringstuecke: alle Ladestuecke im Abstand <= RING_CELLS (+ halbe Stueckdiagonale) vom Kartenrechteck, die nicht ganz von der Karte gedeckt sind.
	var lo := rect.position - Vector2(RING_CELLS + 8.0, RING_CELLS + 8.0)
	var hi := rect.end + Vector2(RING_CELLS + 8.0, RING_CELLS + 8.0)
	var r_lo := floori(lo.y / ROW / float(CHUNK)) - 1
	var r_hi := ceili(hi.y / ROW / float(CHUNK)) + 1
	var q_lo := floori((lo.x - hi.y / ROW * 0.5) / float(CHUNK)) - 1
	var q_hi := ceili((hi.x - lo.y / ROW * 0.5) / float(CHUNK)) + 1
	var dist_of_block := {}
	var counts := {}
	for cy in range(r_lo, r_hi + 1):
		for cx in range(q_lo, q_hi + 1):
			var chunk := Vector2i(cx, cy)
			var centre_cell := Vector2(float(cx * CHUNK + CHUNK / 2), float(cy * CHUNK + CHUNK / 2))
			var plane: Vector2 = HEX.axial_to_plane(centre_cell)
			var d := distance_to_rect(plane.x, plane.y)
			if d > RING_CELLS + 6.0:
				continue
			# DARSTELLUNG_RAND_2026_12_05: ganz gedeckte Stuecke bleiben dabei, wenn sie am Kartenrand liegen (Unterfuellung).
			if _cell_count(chunk, counts) >= CHUNK * CHUNK and not _touches_partial_chunk(chunk, counts):
				continue
			var key := Vector2i(floori(float(cx) / float(BLOCK)), floori(float(cy) / float(BLOCK)))
			if not block_chunks.has(key):
				block_chunks[key] = []
				dist_of_block[key] = d
			(block_chunks[key] as Array).append(chunk)
			dist_of_block[key] = minf(float(dist_of_block[key]), d)
	block_keys = block_chunks.keys()
	block_keys.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		var da: float = dist_of_block[a]
		var db: float = dist_of_block[b]
		return da < db or (is_equal_approx(da, db) and (a.y < b.y or (a.y == b.y and a.x < b.x))))
	enabled = not block_keys.is_empty()
	prepare_usec = Time.get_ticks_usec() - started
	return enabled


func _cell_count(chunk: Vector2i, counts: Dictionary) -> int:
	if not counts.has(chunk):
		counts[chunk] = int(field.chunk_cell_count(chunk))
	return counts[chunk]


## Liegt neben dem Stueck eines, das nicht ganz von der Karte gedeckt ist? Dann kann es Randfelder tragen.
func _touches_partial_chunk(chunk: Vector2i, counts: Dictionary) -> bool:
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			if (dx != 0 or dy != 0) and _cell_count(chunk + Vector2i(dx, dy), counts) < CHUNK * CHUNK:
				return true
	return false


## DARSTELLUNG_RAND_2026_12_05: Kartenfeld am Rand (Abstand 1 oder 2 Felder zum ersten Feld ausserhalb der Karte)?
## Unter diesen Feldern und unter dem ersten Ringfeld liegt eine abgesenkte Unterfuellung, damit an der Hex-Treppe kein Himmel
## durch Spalten scheint (Luecken zwischen Sechseck- und Parallelogrammform, Hoehensprung zwischen Kartenkante und Ring).
func is_underfill_cell(cell: Vector2i) -> bool:
	if not field.tile_exists(cell):
		return false
	for dir: Vector2i in HEX.DIRECTIONS:
		var next := cell + dir
		if not field.tile_exists(next):
			return true
		for dir2: Vector2i in HEX.DIRECTIONS:
			if not field.tile_exists(next + dir2):
				return true
	return false


func _touches_map(cell: Vector2i) -> bool:
	for dir: Vector2i in HEX.DIRECTIONS:
		if field.tile_exists(cell + dir):
			return true
		for dir2: Vector2i in HEX.DIRECTIONS:
			if field.tile_exists(cell + dir + dir2):
				return true
	return false


func pending() -> int:
	return maxi(block_keys.size() - _next, 0) if enabled else 0


## Abstand eines Punktes (Ebenen-Koordinaten) zum Kartenrechteck in Feldern; 0 innen.
func distance_to_rect(x: float, z: float) -> float:
	var dx := maxf(maxf(rect.position.x - x, x - rect.end.x), 0.0)
	var dz := maxf(maxf(rect.position.y - z, z - rect.end.y), 0.0)
	return sqrt(dx * dx + dz * dz)


## Hoehe in Welteinheiten am Punkt (Ebenen-Koordinaten in Feldern).
func height_at(x: float, z: float) -> float:
	var d := distance_to_rect(x, z)
	var w := smoothstep(FAR_START, FAR_END, d)
	var e := 0.0
	if w < 1.0:
		e = _edge_height(x, z, d)
	var t := 0.0
	if w > 0.0:
		t = _free_height(x, z)
	return lerpf(e, t, w) - SINK * (1.0 - smoothstep(0.0, 3.0, d))


## Randhoehe: Stufe des naechsten Kartenfeldes, weichgezeichnet; der Radius waechst mit dem Abstand, damit keine Streifen
## aus den Stufenkanten der Randfelder nach aussen laufen.
func _edge_height(x: float, z: float, d: float) -> float:
	var radius := 0.2 + 0.55 * d
	var sum := _stand_at_clamped(x, z)
	for k in range(EXT_SAMPLES - 1):
		var ring := 1.0 if k < 6 else 0.5
		var dir: Vector2 = _dirs[k % 6]
		var rot := 0.0 if k < 6 else 0.5236
		var v := dir.rotated(rot) * (radius * ring)
		sum += _stand_at_clamped(x + v.x, z + v.y)
	return sum / float(EXT_SAMPLES) * height_step


func _stand_at_clamped(x: float, z: float) -> float:
	var cx := clampf(x, rect.position.x, rect.end.x)
	var cz := clampf(z, rect.position.y, rect.end.y)
	var cell: Vector2i = HEX.round_axial(HEX.plane_to_axial(Vector2(cx, cz)))
	return float(field.stand_ext_of(cell))


## Freies Gelaende: ein bis zwei Hochflaechen-Stufen mit steilen Kanten, kleine Duenen. Domain-Warp bricht die Kanten.
func _free_height(x: float, z: float) -> float:
	var wx := x + 3.2 * _noise.get_noise_2d(x * 0.045 + _off2.x, z * 0.045 + _off2.y)
	var wz := z + 3.2 * _noise.get_noise_2d(x * 0.045 - _off2.y, z * 0.045 + _off2.x)
	var n1 := _noise.get_noise_2d(wx * 0.017 + _off1.x, wz * 0.017 + _off1.y)
	var tier1 := smoothstep(0.09, 0.16, n1)
	var tier2 := smoothstep(0.36, 0.43, n1)
	var n2 := _noise.get_noise_2d(x * 0.06 + 41.0, z * 0.06 - 17.0)
	var h := (tier1 * 2.0 + tier2 * 2.5) * height_step
	h += (tier1 + tier2) * n2 * 0.10
	var dunes := 0.5 + 0.5 * _noise.get_noise_2d(x * 0.11 + 7.0, z * 0.11 + 13.0)
	h += (1.0 - 0.7 * tier1) * (0.035 * dunes + 0.012 * _noise.get_noise_2d(x * 0.4, z * 0.4))
	return h


## Baut den naechsten Block (nah zuerst). Rueckgabe: MeshInstance3D (noch nicht im Baum) oder null, wenn nichts mehr zu tun ist.
## material = Landschaftsmaterial.
func build_next(material: Material) -> MeshInstance3D:
	if not enabled or _next >= block_keys.size():
		return null
	var key: Vector2i = block_keys[_next]
	_next += 1
	var instance: MeshInstance3D = null
	var prep = _prep.get(key)
	if prep != null:
		# Ladezeit 29.11.: Arrays aus dem Hintergrundfaden (dieselbe Rechnung wie block_arrays hier).
		_prep.erase(key)
		WorkerThreadPool.wait_for_task_completion(int(prep["task"]))
		var started := Time.get_ticks_usec()
		instance = _block_instance(key, prep["slot"]["data"], material)
		build_usec += Time.get_ticks_usec() - started + int(prep["slot"]["data"]["usec"])
	else:
		instance = build_block(key, material)
	if instance != null:
		built_blocks[key] = instance
	return instance


## Ladezeit 29.11.: alle Bloecke im WorkerThreadPool vorrechnen (niedrige Prioritaet, nah zuerst). build_next nimmt sie der Reihe nach.
var _prep: Dictionary = {}


func start_background() -> void:
	if not enabled:
		return
	for index in range(_next, block_keys.size()):
		var key: Vector2i = block_keys[index]
		if _prep.has(key):
			continue
		var slot := {}
		var fn := func() -> void:
			slot["data"] = block_arrays(key)
		_prep[key] = {"task": WorkerThreadPool.add_task(fn, false, "landscape_ring"), "slot": slot}


## Naechster Block bereit (vorgerechnet und fertig, oder ohne Vorrechnung)? Dann baut build_next ohne zu warten.
func next_ready() -> bool:
	if not enabled or _next >= block_keys.size():
		return false
	var prep = _prep.get(block_keys[_next])
	return prep == null or WorkerThreadPool.is_task_completed(int(prep["task"]))


## Offene Vorrechnungen abgeben (die Ansicht wartet sie spaeter ab); danach rechnet build_next wieder selbst.
func take_tasks() -> Array:
	var tasks: Array = []
	for key in _prep:
		tasks.append(int(_prep[key]["task"]))
	_prep.clear()
	return tasks


func build_block(key: Vector2i, material: Material) -> MeshInstance3D:
	var started := Time.get_ticks_usec()
	var instance := _block_instance(key, block_arrays(key), material)
	build_usec += Time.get_ticks_usec() - started
	return instance


func _block_instance(key: Vector2i, data: Dictionary, material: Material) -> MeshInstance3D:
	var indices: PackedInt32Array = data["indices"]
	if indices.is_empty():
		return null
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = data["vertices"]
	arrays[Mesh.ARRAY_NORMAL] = data["normals"]
	arrays[Mesh.ARRAY_COLOR] = data["colors"]
	arrays[Mesh.ARRAY_CUSTOM0] = data["custom"]
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	var flags := Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, flags)
	if material != null:
		mesh.surface_set_material(0, material)
	var instance := MeshInstance3D.new()
	instance.name = "RingBlock_%d_%d" % [key.x, key.y]
	instance.mesh = mesh
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	triangles += indices.size() / 3
	return instance


## Reine Rechnung eines Blocks (darf im Hintergrundfaden laufen): Arrays fuer add_surface_from_arrays.
func block_arrays(key: Vector2i) -> Dictionary:
	var started := Time.get_ticks_usec()
	var n := CHUNK * BLOCK
	var m := n + 3                               # Index -1 .. n+1 (Normalen)
	var q0 := float(key.x * n) - 0.5
	var r0 := float(key.y * n) - 0.5
	var heights := PackedFloat32Array()
	heights.resize(m * m)
	for bb in m:
		var r := r0 + float(bb - 1)
		for aa in m:
			var q := q0 + float(aa - 1)
			heights[bb * m + aa] = height_at(q + r * 0.5, r * ROW)
	var want := {}
	for chunk: Vector2i in block_chunks.get(key, []):
		want[chunk] = true
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var custom := PackedFloat32Array()
	var count := (n + 1) * (n + 1)
	vertices.resize(count)
	normals.resize(count)
	colors.resize(count)
	custom.resize(count * 3)
	var cs := cell_size
	for b in range(n + 1):
		var r := r0 + float(b)
		for a in range(n + 1):
			var q := q0 + float(a)
			var k := (b + 1) * m + (a + 1)
			var h := heights[k]
			var v := b * (n + 1) + a
			vertices[v] = Vector3((q + r * 0.5) * cs, h, r * ROW * cs)
			var hq := (heights[k + 1] - heights[k - 1]) * 0.5
			var hr := (heights[k + m] - heights[k - m]) * 0.5
			normals[v] = Vector3(-ROW * cs * hq, ROW * cs * cs, cs * (0.5 * hq - hr)).normalized()
			var gx := hq / cs
			var gz := (hr - 0.5 * hq) / (ROW * cs)
			var slope := sqrt(gx * gx + gz * gz)
			var fels := smoothstep(0.42, 0.95, slope)
			colors[v] = Color(fels, 0.0, 0.0, clampf(h / (max_level * height_step), 0.0, 1.0))
			custom[v * 3] = h - 0.4 * fels
			custom[v * 3 + 1] = 0.0
			var ring_sum := heights[k + 1] + heights[k - 1] + heights[k + m] + heights[k - m] + heights[k + 1 - m] + heights[k - 1 + m]
			custom[v * 3 + 2] = (ring_sum - 6.0 * h) * 2.0 / (3.0 * cs * cs)
	var indices := PackedInt32Array()
	var stride := n + 1
	for b in range(n):
		for a in range(n):
			var cell := Vector2i(key.x * n + a, key.y * n + b)
			var chunk := Vector2i(floori(float(cell.x) / float(CHUNK)), floori(float(cell.y) / float(CHUNK)))
			if not want.has(chunk):
				continue
			if field.tile_exists(cell):
				if is_underfill_cell(cell):
					_append_underfill_quad(cell, a, b, stride, heights, m, vertices, normals, colors, custom, indices)
				continue
			var v00 := b * stride + a
			var v10 := v00 + 1
			var v01 := v00 + stride
			var v11 := v01 + 1
			indices.append_array(PackedInt32Array([v00, v10, v01, v10, v11, v01]))
			# Auch unter dem ersten Ringfeld: Liegt der Ring hoeher als die Kartenkante, sieht die Kamera sonst unter seiner Kante durch.
			if _touches_map(cell):
				_append_underfill_quad(cell, a, b, stride, heights, m, vertices, normals, colors, custom, indices)
	return {"vertices": vertices, "normals": normals, "colors": colors, "custom": custom, "indices": indices,
		"usec": Time.get_ticks_usec() - started}


## Eigenes Viereck (eigene Punkte, damit der Ring daneben unveraendert bleibt) unter einem Randfeld der Karte.
## Hoehe je Ecke: tiefste Stufe der vier anliegenden Felder bzw. die Ringhoehe, abzueglich UNDERFILL_SINK. Die Karte deckt es
## damit von oben; sichtbar wird es nur dort, wo zwischen Kartennetz und Ring eine Luecke waere.
func _append_underfill_quad(cell: Vector2i, a: int, b: int, stride: int, heights: PackedFloat32Array, m: int,
		vertices: PackedVector3Array, normals: PackedVector3Array, colors: PackedColorArray, custom: PackedFloat32Array,
		indices: PackedInt32Array) -> void:
	var base := vertices.size()
	for corner: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
		var v := (b + corner.y) * stride + (a + corner.x)
		var k := (b + corner.y + 1) * m + (a + corner.x + 1)
		var low := heights[k]
		var tip := cell + corner
		for touch: Vector2i in [Vector2i(-1, -1), Vector2i(0, -1), Vector2i(-1, 0), Vector2i(0, 0)]:
			low = minf(low, float(field.stand_ext_of(tip + touch)) * height_step)
		low -= UNDERFILL_SINK
		var point := vertices[v]
		vertices.append(Vector3(point.x, low, point.z))
		normals.append(normals[v])
		var tint := colors[v]
		colors.append(Color(tint.r, tint.g, tint.b, clampf(low / (max_level * height_step), 0.0, 1.0)))
		custom.append_array(PackedFloat32Array([low - (heights[k] - custom[v * 3]), custom[v * 3 + 1], custom[v * 3 + 2]]))
	indices.append_array(PackedInt32Array([base, base + 1, base + 2, base + 1, base + 3, base + 2]))


func get_debug_snapshot() -> Dictionary:
	return {"enabled": enabled, "blocks": block_keys.size(), "built": built_blocks.size(), "pending": pending(), "triangles": triangles,
		"build_msec": float(build_usec) / 1000.0, "prepare_msec": float(prepare_usec) / 1000.0,
		"rect": [rect.position.x, rect.position.y, rect.end.x, rect.end.y]}

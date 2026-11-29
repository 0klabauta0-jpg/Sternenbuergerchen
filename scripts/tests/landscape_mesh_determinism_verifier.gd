extends SceneTree
## Ladezeit Landschaft (29.11.2026): Netz-Gleichheit. Kopflos, aendert nichts.
## 1. Netze (Detailstufe 4 und 8, Uebersicht) und Geroellpunkte einer festen Auswahl von Ladestuecken der Satelliten-Karte ergeben
##    dieselben Pruefsummen wie vor dem Umbau (REF_*, ermittelt auf Stand bb03c22cb mit diesem Pruefer).
## Ausgabe: LANDSCAPE_MESH_DETERMINISM passed=N failed=M
const VIEW = preload("res://scripts/terrain/terrain_map_3d_view.gd")
const MESH = preload("res://scripts/terrain/landscape_chunk_mesh.gd")
const RUBBLE = preload("res://scripts/terrain/cliff_foot_rubble.gd")
const ART = preload("res://scripts/terrain/frontier_art_profile.gd")
const MAP := "res://maps/satellite_crash_site.json"
const SAMPLE_EVERY := 9
## Stand bb03c22cb (vor dem Umbau), gleiche Auswahl.
const REF_DETAIL := "1c6e71663f75b7a4b0198c3adf733ab276dcaf94ab213e722901d685752a969f"
const REF_OVERVIEW := "88301d82a66fd0ee534c65cc91db732c8e7a06cf86d7c21ba3e0885270aa0920"
const REF_RUBBLE := "fb5889af615a55b3f6229c8411fe0fa3e8a60b2739a1711e73e33ebd36ff1d7b"

var _passed := 0
var _failed := 0


func _init() -> void:
	create_timer(900.0).timeout.connect(func() -> void:
		print("LANDSCAPE_MESH_DETERMINISM_TIMEOUT")
		quit(2))
	call_deferred("_run")


func _check(ok: bool, text: String) -> bool:
	if ok:
		_passed += 1
	else:
		_failed += 1
		print("FAIL ", text)
	return ok


static func _hash_arrays(data: Dictionary) -> String:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	for key in ["vertices", "normals", "colors", "custom", "indices"]:
		ctx.update(var_to_bytes(data[key]))
	return ctx.finish().hex_encode()


static func _hash_list(items: Array) -> String:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	for item in items:
		ctx.update(var_to_bytes(item))
	return ctx.finish().hex_encode()


func _rubble_points_reference(field, chunk: Vector2i, cell_size: float, step: float, density: float) -> Array:
	var points: Array = []
	if field.chunk_is_flat(chunk):
		return points
	for dq in range(8):
		for dr in range(8):
			var cell := Vector2i(chunk.x * 8 + dq, chunk.y * 8 + dr)
			if not field.tile_exists(cell):
				continue
			for edge in range(6):
				points.append_array(RUBBLE.landscape_points(field, cell, edge, cell_size, step, ART.CLIFF_FOOT_UNITS_PER_METER, density))
			points.append_array(RUBBLE.landscape_halde_points(field, cell, cell_size, ART.CLIFF_FOOT_UNITS_PER_METER, density))
	return points


func _run() -> void:
	OS.set_environment("SB_GELAENDE_LANDSCHAFT", "1")
	var map = load("res://scripts/terrain/terrain_map_data.gd").load_from_file(MAP)
	if not _check(map != null and not map.get_tiles().is_empty(), "Karte laedt"):
		_finish()
		return
	var view = VIEW.new()
	root.add_child(view)
	view.configure_from_map(map)
	var field = view.get_landscape_height_field()
	if not _check(field != null, "Landschaft an, Hoehenfeld da"):
		_finish()
		return
	var chunks: Array = Dictionary(view.get("_regional_tiles_by_chunk")).keys()
	chunks.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y < b.y or (a.y == b.y and a.x < b.x))
	var sample: Array = []
	for index in range(0, chunks.size(), SAMPLE_EVERY):
		sample.append(chunks[index])
	print("INFO stuecke=%d auswahl=%d" % [chunks.size(), sample.size()])
	# Serielle Netze (Detail 4, mit Wand zusaetzlich 8), Regionen jeweils frisch.
	field.clear_regions()
	var t0 := Time.get_ticks_msec()
	var detail_hashes: Array = []
	var jobs: Array = []
	for chunk: Vector2i in sample:
		jobs.append(Vector3i(chunk.x, chunk.y, MESH.RES_STANDARD))
		if field.region(chunk).has_wall:
			jobs.append(Vector3i(chunk.x, chunk.y, MESH.RES_NEAR))
	field.clear_regions()
	for job: Vector3i in jobs:
		detail_hashes.append(_hash_arrays(MESH.build_arrays(field, Vector2i(job.x, job.y), job.z, MESH.RES_STANDARD, true)))
	var detail_ref := _hash_list(detail_hashes)
	print("INFO detail seriell %d Netze in %d ms" % [jobs.size(), Time.get_ticks_msec() - t0])
	# Uebersicht der ganzen Karte (Bloecke wie im Spiel).
	t0 = Time.get_ticks_msec()
	var overview_hashes: Array = []
	for chunk: Vector2i in sample:
		overview_hashes.append(_hash_arrays(MESH.build_arrays(field, chunk, MESH.overview_resolution(field, chunk), MESH.RES_OVERVIEW_FLAT, false, true)))
	var overview_ref := _hash_list(overview_hashes)
	print("INFO uebersicht seriell in %d ms" % (Time.get_ticks_msec() - t0))
	# Geroell.
	var cs: float = view.call("_get_3d_cell_size")
	var step: float = view.call("_get_3d_height_step")
	var density: float = ART.cliff_rubble_density()
	var rubble_items: Array = []
	var stones := 0
	for chunk: Vector2i in sample:
		var points := _rubble_points_reference(field, chunk, cs, step, density)
		stones += points.size()
		rubble_items.append(points)
	var rubble_ref := _hash_list(rubble_items)
	print("REF detail=%s uebersicht=%s geroell=%s steine=%d netze=%d" % [detail_ref, overview_ref, rubble_ref, stones, jobs.size()])
	_check(detail_ref == REF_DETAIL, "Detailnetze seriell gleich wie vor dem Umbau")
	_check(overview_ref == REF_OVERVIEW, "Uebersicht seriell gleich wie vor dem Umbau")
	_check(rubble_ref == REF_RUBBLE, "Geroell (Pruefer-Rechnung) gleich wie vor dem Umbau")
	# 2. Dieselben Rechnungen auf allen Kernen (Regionen frisch, also auch der Regionenbau parallel).
	field.clear_regions()
	t0 = Time.get_ticks_msec()
	var slots: Array = []
	for job: Vector3i in jobs:
		slots.append({"job": job})
	var detail_fn := func(index: int) -> void:
		var slot: Dictionary = slots[index]
		var job: Vector3i = slot["job"]
		slot["hash"] = _hash_arrays(MESH.build_arrays(field, Vector2i(job.x, job.y), job.z, MESH.RES_STANDARD, true))
	MESH.run_indexed(detail_fn, slots.size(), true)
	var threaded_hashes: Array = []
	for slot: Dictionary in slots:
		threaded_hashes.append(slot["hash"])
	print("INFO detail faeden %d Netze in %d ms" % [jobs.size(), Time.get_ticks_msec() - t0])
	_check(_hash_list(threaded_hashes) == REF_DETAIL, "Detailnetze aus Faeden gleich wie seriell/vorher")
	field.prepare_threads()
	var oslots: Array = []
	for chunk: Vector2i in sample:
		oslots.append({"chunk": chunk})
	var overview_fn := func(index: int) -> void:
		var slot: Dictionary = oslots[index]
		var chunk: Vector2i = slot["chunk"]
		slot["hash"] = _hash_arrays(MESH.build_arrays(field, chunk, MESH.overview_resolution(field, chunk), MESH.RES_OVERVIEW_FLAT, false, true))
	MESH.run_indexed(overview_fn, oslots.size(), true)
	var othreaded: Array = []
	for slot: Dictionary in oslots:
		othreaded.append(slot["hash"])
	_check(_hash_list(othreaded) == REF_OVERVIEW, "Uebersicht aus Faeden gleich wie seriell/vorher")
	# Geroell rechnet das Spiel im Hauptfaden (im Faden wich die Steingroesse in Einzelfaellen um 1 Binaerstelle ab, 29.11.).
	var rserial: Array = []
	field.clear_regions()
	for chunk: Vector2i in sample:
		rserial.append(MESH.rubble_points(field, chunk, cs, step, ART.CLIFF_FOOT_UNITS_PER_METER, density))
	_check(_hash_list(rserial) == REF_RUBBLE, "Geroell (rubble_points, verschoben) gleich wie vorher")
	# Ring hinter dem Kartenrand: Bloecke aus Faeden = seriell (Rechnung unveraendert aus build_block herausgeloest).
	var ring = load("res://scripts/terrain/landscape_ring.gd").new()
	if _check(ring.configure(field), "Ring konfiguriert (%d Bloecke)" % ring.block_keys.size()):
		var ring_serial: Array = []
		for key: Vector2i in ring.block_keys:
			ring_serial.append(_hash_arrays(ring.block_arrays(key)))
		var ring_slots: Array = []
		for key: Vector2i in ring.block_keys:
			ring_slots.append({"key": key})
		var ring_fn := func(index: int) -> void:
			ring_slots[index]["hash"] = _hash_arrays(ring.block_arrays(ring_slots[index]["key"]))
		MESH.run_indexed(ring_fn, ring_slots.size(), true)
		var ring_threaded: Array = []
		for slot: Dictionary in ring_slots:
			ring_threaded.append(slot["hash"])
		_check(_hash_list(ring_serial) == _hash_list(ring_threaded), "Ringbloecke aus Faeden gleich wie seriell")
	# Uebersicht: Bloecke aus Faeden = seriell im Hauptfaden zusammengesetzt (alte Art), erste 12 Bloecke.
	var job: Dictionary = MESH.overview_begin(field, chunks, 4, true, true)
	MESH.overview_wait(job)
	var jslots: Array = job["slots"]
	var merge_ok := true
	var merged_blocks := 0
	for gi in mini(12, jslots.size()):
		var slot: Dictionary = jslots[gi]
		var ov := PackedVector3Array()
		var on := PackedVector3Array()
		var oc := PackedColorArray()
		var ou := PackedFloat32Array()
		var oi := PackedInt32Array()
		var list: Array = slot["chunks"]
		for c in list.size():
			var d: Dictionary = MESH.build_arrays(field, list[c], int(slot["res"][c]), MESH.RES_OVERVIEW_FLAT, false, true)
			var off: int = ov.size()
			ov.append_array(d["vertices"])
			on.append_array(d["normals"])
			oc.append_array(d["colors"])
			ou.append_array(d["custom"])
			for idx in PackedInt32Array(d["indices"]):
				oi.append(idx + off)
		merged_blocks += 1
		merge_ok = merge_ok and _hash_arrays({"vertices": ov, "normals": on, "colors": oc, "custom": ou, "indices": oi}) == _hash_arrays(slot["data"])
	_check(merge_ok and merged_blocks > 0, "Uebersicht: Bloecke aus Faeden gleich wie seriell zusammengesetzt (%d Bloecke)" % merged_blocks)
	# Ganze Uebersicht seriell und mit Faeden: gleiche Zahl Netze und Dreiecke.
	var ov_serial: Dictionary = MESH.build_overview(field, chunks, null, 4, false)
	var ov_threaded: Dictionary = MESH.build_overview(field, chunks, null, 4, true)
	print("INFO uebersicht ganze karte seriell %.0f ms, faeden %.0f ms" % [int(ov_serial["usec"]) / 1000.0, int(ov_threaded["usec"]) / 1000.0])
	_check(int(ov_serial["triangles"]) == int(ov_threaded["triangles"]) and Array(ov_serial["meshes"]).size() == Array(ov_threaded["meshes"]).size(),
		"ganze Uebersicht: Faeden = seriell (Netze %d, Dreiecke %d)" % [Array(ov_threaded["meshes"]).size(), int(ov_threaded["triangles"])])
	view.queue_free()
	await process_frame
	# 3. Spielweg der Ansicht: Anfangsausschnitt, Nachladen (Zoom 34), Stufe nah (Zoom 12); jedes gebaute Netz = serielle Rechnung.
	var live = VIEW.new()
	live.set("_landscape_hash_debug", true)
	root.add_child(live)
	live.configure_from_map(map)
	var hex = load("res://scripts/terrain/hex_grid.gd")
	var focus_grid: Vector2 = hex.plane_to_axial(hex.axial_to_plane(Vector2(7.0, 11.0)) + Vector2(8.0, -6.0))
	for zoom in [34.0, 12.0]:
		for frame in 3000:
			live.set("_camera_size", zoom)
			live.call("focus_world_position", live.call("_grid_float_to_world", focus_grid))
			await process_frame
			var pending: Array = live.get("_regional_pending_chunks")
			var lod: Array = live.get("_landscape_lod_queue")
			if frame > 20 and pending.is_empty() and lod.is_empty():
				break
	var lfield = live.get_landscape_height_field()
	var hashes: Dictionary = live.get("_landscape_debug_hashes")
	var mesh_ok := 0
	var mesh_bad := 0
	var rubble_ok := 0
	var rubble_bad := 0
	lfield.clear_regions()
	var lcs: float = live.call("_get_3d_cell_size")
	var lstep: float = live.call("_get_3d_height_step")
	for key: Vector3i in hashes:
		var chunk := Vector2i(key.x, key.y)
		if key.z < 0:
			var points := _rubble_points_reference(lfield, chunk, lcs, lstep, density)
			if var_to_bytes(points).hex_encode().sha256_text() == String(hashes[key]):
				rubble_ok += 1
			else:
				rubble_bad += 1
			continue
		if _hash_arrays(MESH.build_arrays(lfield, chunk, key.z, MESH.RES_STANDARD, true)) == String(hashes[key]):
			mesh_ok += 1
		else:
			mesh_bad += 1
			print("INFO abweichend ", key)
	var prof: Dictionary = live.call("get_load_profile")
	print("INFO spielweg netze gleich=%d abweichend=%d geroell gleich=%d abweichend=%d vorrechnung benutzt=%d" % [mesh_ok, mesh_bad, rubble_ok, rubble_bad, int(prof.get("prep_used", 0))])
	_check(mesh_ok > 150 and mesh_bad == 0, "Spielweg: alle gebauten Netze gleich der seriellen Rechnung (%d)" % mesh_ok)
	_check(rubble_ok > 100 and rubble_bad == 0, "Spielweg: Geroell gleich der seriellen Rechnung (%d)" % rubble_ok)
	_check(int(prof.get("prep_used", 0)) > 150, "Spielweg: Vorrechnung im Faden wurde benutzt (%d)" % int(prof.get("prep_used", 0)))
	var near_built := 0
	for key: Vector3i in hashes:
		if key.z == MESH.RES_NEAR:
			near_built += 1
	_check(near_built > 0, "Spielweg: Stufe nah gebaut (%d Netze)" % near_built)
	live.queue_free()
	await process_frame
	_finish()


func _finish() -> void:
	print("LANDSCAPE_MESH_DETERMINISM passed=%d failed=%d" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)

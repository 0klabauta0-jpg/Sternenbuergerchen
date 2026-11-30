extends SceneTree
## Reviewfix P3 (30.11.2026): erster Wechsel auf die Gelaendeuebersicht (Zoom 120) ohne Kriegsnebel, kopflos, Satelliten-Karte.
## Misst die Hauptthread-Bilder des ersten Uebergangs (kalt: Hintergrundrechnung der Uebersicht laeuft noch) getrennt vom
## eingeschwungenen Betrieb bei Zoom 120, dazu Pruefsumme der Uebersichtsnetze. Prueft ausserdem rasches Heraus-/Zurueckzoomen,
## Kartenwechsel bei laufender Rechnung und aktiven Kriegsnebel (Uebersicht darf nie sichtbar werden).
## Umgebung: SB_GELAENDE_LANDSCHAFT=1 noetig (Uebersicht der Landschaft). Aendert nichts.
## Ausgabe: RF_P3_ZOOM ... / RF_P3_CHECK ... / RF_P3_ZOOM_RESULT passed=N failed=M
const VIEW = preload("res://scripts/terrain/terrain_map_3d_view.gd")
const HEX = preload("res://scripts/terrain/hex_grid.gd")
const MAP := "res://maps/satellite_crash_site.json"
const PAD_GRID := Vector2(7.0, 11.0)
const ZOOM_NEAR := 34.0
const ZOOM_FAR := 120.0
const STEADY_FRAMES := 120

var _passed := 0
var _failed := 0


func _init() -> void:
	create_timer(900.0).timeout.connect(func() -> void:
		print("RF_P3_ZOOM_TIMEOUT")
		quit(2))
	call_deferred("_run")


func _check(ok: bool, text: String) -> void:
	if ok:
		_passed += 1
	else:
		_failed += 1
	print("RF_P3_CHECK %s %s" % ["PASS" if ok else "FAIL", text])


static func _pct(values: Array, p: float) -> float:
	if values.is_empty():
		return 0.0
	var sorted := values.duplicate()
	sorted.sort()
	return float(sorted[clampi(int(ceil(p * float(sorted.size()))) - 1, 0, sorted.size() - 1)])


func _overview_root(view: Node) -> Node3D:
	var node = view.get("_regional_overview_root")
	return node if is_instance_valid(node) else null


func _overview_visible(view: Node) -> bool:
	var node := _overview_root(view)
	return node != null and node.visible and node.get_child_count() > 0


## Zoom 34 einschwingen lassen (Ausschnitt, Stufen, Kulisse fertig).
func _settle(view: Node, focus: Vector2) -> void:
	var stable := 0
	var last_key := ""
	for i in 3000:
		view.set("_camera_size", ZOOM_NEAR)
		view.call("focus_world_position", focus)
		await process_frame
		var pending: Array = view.get("_regional_pending_chunks")
		var key := str(view.get("_visual_streaming_active_chunk_key"))
		var lod: Array = view.get("_landscape_lod_queue")
		var kul: Dictionary = view.call("get_kulisse_debug_snapshot")
		var ring_busy: bool = bool(kul.get("active", false)) and (int(kul.get("ring_pending", 0)) > 0 or not bool(kul.get("nodes_built", true)))
		if pending.is_empty() and key == last_key and lod.is_empty() and not ring_busy:
			stable += 1
		else:
			stable = 0
		last_key = key
		if stable >= 3:
			return


func _zoom(view: Node, size: float, focus: Vector2) -> void:
	view.set("_camera_size", size)
	view.call("focus_world_position", focus)


## Bilder bis die Uebersicht sichtbar ist (hoechstens limit); Rueckgabe {frames, ms, max, p95, visible, during_detail}.
func _until_overview(view: Node, limit: int) -> Dictionary:
	var deltas: Array = []
	var t0 := Time.get_ticks_usec()
	var last := t0
	var detail_seen := true
	for i in limit:
		await process_frame
		var now := Time.get_ticks_usec()
		deltas.append(float(now - last) / 1000.0)
		last = now
		if _overview_visible(view):
			break
		# Solange die Uebersicht fehlt, muss der gueltige Ausschnitt sichtbar bleiben.
		var shown := 0
		var nodes: Dictionary = view.get("_regional_chunk_nodes")
		for chunk in nodes:
			if is_instance_valid(nodes[chunk]) and nodes[chunk].visible:
				shown += 1
		if shown == 0:
			detail_seen = false
	return {"frames": deltas.size(), "ms": float(Time.get_ticks_usec() - t0) / 1000.0, "max": _pct(deltas, 1.0), "p95": _pct(deltas, 0.95),
		"visible": _overview_visible(view), "detail_kept": detail_seen}


func _steady(view: Node) -> Dictionary:
	var deltas: Array = []
	var last := Time.get_ticks_usec()
	for i in STEADY_FRAMES:
		view.call("_request_viewport_redraw")
		await process_frame
		var now := Time.get_ticks_usec()
		deltas.append(float(now - last) / 1000.0)
		last = now
	var sum := 0.0
	for d in deltas:
		sum += float(d)
	return {"mean": sum / deltas.size(), "p95": _pct(deltas, 0.95), "max": _pct(deltas, 1.0)}


func _overview_checksum(view: Node) -> String:
	var node := _overview_root(view)
	if node == null:
		return "-"
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	var count := 0
	for child in node.get_children():
		if child is MeshInstance3D and (child as MeshInstance3D).mesh != null:
			var mesh: Mesh = (child as MeshInstance3D).mesh
			ctx.update(String(child.name).to_utf8_buffer())
			for surface in mesh.get_surface_count():
				ctx.update(var_to_bytes(mesh.surface_get_arrays(surface)))
			count += 1
	return "%s/%d" % [ctx.finish().hex_encode().substr(0, 16), count]


func _job_pending(view: Node) -> bool:
	var job: Dictionary = view.get("_landscape_overview_job")
	return not job.is_empty() and int(job.get("task", -1)) >= 0 and not WorkerThreadPool.is_group_task_completed(int(job["task"]))


func _new_view(map) -> Node:
	var view = VIEW.new()
	root.add_child(view)
	if view.has_method("set_mission_atmosphere_enabled"):
		view.set_mission_atmosphere_enabled(true)
	view.configure_from_map(map)
	return view


func _run() -> void:
	var map = load("res://scripts/terrain/terrain_map_data.gd").load_from_file(MAP)
	var view: Node = _new_view(map)
	_check(bool(view.get("_landscape_active")), "Landschaft aktiv (SB_GELAENDE_LANDSCHAFT=1)")
	var focus: Vector2 = view.call("_grid_float_to_world", HEX.plane_to_axial(HEX.axial_to_plane(PAD_GRID) + Vector2(8.0, -6.0)))
	# 1. Erster Uebergang (kalt): direkt nach dem Einschwingen; die Hintergrundrechnung laeuft dann meist noch. 3 Wiederholungen,
	# je mit neuer Ansicht (sonst ist die Uebersicht schon da).
	var first_max: Array = []
	var steady_p95: Array = []
	var checksum := ""
	for rep in 3:
		if rep > 0:
			view.queue_free()
			await process_frame
			view = _new_view(map)
		var row: Dictionary = await _first_transition(view, focus, rep + 1)
		first_max.append(float(row.first_max))
		steady_p95.append(float(row.steady_p95))
		_check(checksum == "" or checksum == String(row.checksum), "Pruefsumme der Uebersicht in Wiederholung %d gleich" % (rep + 1))
		checksum = String(row.checksum)
	print("RF_P3_ZOOM_ZUSAMMEN erster_uebergang_bild_max_ms median=%.1f max=%.1f werte=%s | eingeschwungen_p95_ms median=%.2f max=%.2f werte=%s" % [
		_pct(first_max, 0.5), _pct(first_max, 1.0), str(first_max), _pct(steady_p95, 0.5), _pct(steady_p95, 1.0), str(steady_p95)])
	await _rest(view, map, focus, checksum)


func _first_transition(view: Node, focus: Vector2, rep: int) -> Dictionary:
	await _settle(view, focus)
	var pending_at_switch := _job_pending(view)
	var job_started := not Dictionary(view.get("_landscape_overview_job")).is_empty()
	_zoom(view, ZOOM_FAR, focus)
	var first: Dictionary = await _until_overview(view, 2000)
	print("RF_P3_ZOOM wdh=%d erster_uebergang job_gestartet=%s job_lief_noch=%s bilder=%d dauer_ms=%.0f bild_max_ms=%.1f bild_p95_ms=%.2f sichtbar=%s ausschnitt_blieb=%s" % [
		rep, str(job_started), str(pending_at_switch), int(first.frames), float(first.ms), float(first.max), float(first.p95), str(first.visible), str(first.detail_kept)])
	_check(bool(first.visible), "Uebersicht wird nach dem ersten Herauszoomen sichtbar")
	var steady: Dictionary = await _steady(view)
	print("RF_P3_ZOOM eingeschwungen zoom=120 mittel_ms=%.2f p95_ms=%.2f max_ms=%.1f" % [float(steady.mean), float(steady.p95), float(steady.max)])
	var checksum := _overview_checksum(view)
	print("RF_P3_ZOOM pruefsumme_uebersicht=%s" % checksum)
	var prof: Dictionary = view.call("get_load_profile")
	print("RF_P3_ZOOM profil overview_wait_ms=%.1f overview_finish_ms=%.1f uebernahme_ms=%.1f uebernahme_bilder=%d uebernahme_max_ms=%.2f" % [float(prof.get("overview_wait_usec", 0)) / 1000.0,
		float(prof.get("overview_finish_usec", 0)) / 1000.0, float(prof.get("overview_adopt_usec", 0)) / 1000.0, int(prof.get("overview_adopt_frames", 0)), float(prof.get("overview_adopt_max_usec", 0)) / 1000.0])
	return {"first_max": first.max, "steady_p95": steady.p95, "checksum": checksum}


func _rest(view: Node, map, focus: Vector2, checksum: String) -> void:
	# 2. Rasches Heraus-/Zurueckzoomen bei laufender Rechnung (neue Ansicht, damit die Uebersicht noch fehlt).
	view.queue_free()
	await process_frame
	view = _new_view(map)
	await _settle(view, focus)
	var max_rapid := 0.0
	var last := Time.get_ticks_usec()
	for i in 6:
		_zoom(view, ZOOM_FAR if i % 2 == 0 else ZOOM_NEAR, focus)
		await process_frame
		var now := Time.get_ticks_usec()
		max_rapid = maxf(max_rapid, float(now - last) / 1000.0)
		last = now
	_zoom(view, ZOOM_NEAR, focus)
	for i in 5:
		await process_frame
	_check(not _overview_visible(view), "nach Zurueckzoomen keine Uebersicht sichtbar")
	_zoom(view, ZOOM_FAR, focus)
	var again: Dictionary = await _until_overview(view, 2000)
	print("RF_P3_ZOOM rasch bild_max_ms=%.1f danach_bilder=%d danach_max_ms=%.1f" % [max_rapid, int(again.frames), float(again.max)])
	_check(bool(again.visible) and _overview_checksum(view) == checksum, "nach raschem Zoomwechsel gleiche Uebersicht")
	# 3. Kartenwechsel bei laufender Rechnung: neue Karte (gleiche Datei neu geladen), alte Rechnung wird verworfen.
	view.queue_free()
	await process_frame
	view = _new_view(map)
	await _settle(view, focus)
	_zoom(view, ZOOM_FAR, focus)
	await process_frame
	var map2 = load("res://scripts/terrain/terrain_map_data.gd").load_from_file(MAP)
	view.configure_from_map(map2)
	await _settle(view, focus)
	_zoom(view, ZOOM_FAR, focus)
	var after_switch: Dictionary = await _until_overview(view, 2000)
	_check(bool(after_switch.visible) and _overview_checksum(view) == checksum, "Kartenwechsel bei laufender Rechnung: neue Uebersicht vollstaendig und gleich")
	# 4. Kriegsnebel aktiv: Uebersicht wird nie sichtbar, auch nicht nach vielen Bildern.
	view.queue_free()
	await process_frame
	view = _new_view(map)
	await _settle(view, focus)
	view.call("set_fog_of_war_state", {"mode": "unexplored_blackout", "team_id": "player"})
	await process_frame
	_zoom(view, ZOOM_FAR, focus)
	var fog_visible := false
	for i in 240:
		await process_frame
		if _overview_visible(view):
			fog_visible = true
	_check(not fog_visible, "mit Kriegsnebel keine Uebersicht sichtbar")
	# 4b. Uebersicht ohne Nebel fertig, dann Nebel an: beim erneuten Herauszoomen bleibt sie verborgen.
	view.call("set_fog_of_war_state", {"mode": "off", "team_id": "player"})
	_zoom(view, ZOOM_NEAR, focus)
	await _settle(view, focus)
	_zoom(view, ZOOM_FAR, focus)
	var built: Dictionary = await _until_overview(view, 2000)
	_zoom(view, ZOOM_NEAR, focus)
	await process_frame
	view.call("set_fog_of_war_state", {"mode": "unexplored_blackout", "team_id": "player"})
	await process_frame
	_zoom(view, ZOOM_FAR, focus)
	fog_visible = false
	for i in 120:
		await process_frame
		if _overview_visible(view):
			fog_visible = true
	_check(bool(built.visible) and not fog_visible, "fertige Uebersicht bleibt mit Kriegsnebel verborgen")
	view.queue_free()
	for i in 5:
		await process_frame
	print("RF_P3_ZOOM_RESULT passed=%d failed=%d" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)

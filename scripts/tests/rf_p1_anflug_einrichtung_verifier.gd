extends SceneTree
## Reviewfix P1 (30.11.2026): Einrichtung der Kartenvorbereitung beim Anflug blockiert die Bedienung nicht.
## A. Hoehenfeld im WorkerThreadPool gebacken = im Hauptfaden gebacken (alle Tabellen bitgleich, Netze ausgewaehlter Stuecke gleich).
## B. Echter Aufrufer (meta_layer_test.tscn, MetaLayerFlow): Anflug auf satellite_crash. Waehrend die versteckte Ansicht noch
##    einrichtet, wird ein Eingabeereignis ausgeloest; sein Empfaenger bricht den Anflug ueber den normalen Operationsweg ab. Pruefung:
##    das Ereignis kommt vor Ende der Einrichtung an, der Abbruch wirkt (Orbit, Vorbereiter frei), ein erneuter Anflug laeuft vollstaendig
##    durch (eigener Vorbereiter, verworfene Aufgabe des alten wird abgeholt) und die Erstsortie entsteht (aktive Mission).
## Umgebung: SB_GELAENDE_LANDSCHAFT=1 (Landschaft an, wie die Ausgangsmessung). Ausgabe: RF_P1_EINRICHTUNG passed=N failed=M
const VIEW = preload("res://scripts/terrain/terrain_map_3d_view.gd")
const FIELD = preload("res://scripts/terrain/landscape_height_field.gd")
const MESH = preload("res://scripts/terrain/landscape_chunk_mesh.gd")
const MAP_DATA = preload("res://scripts/terrain/terrain_map_data.gd")
const MAP := "res://maps/satellite_crash_site.json"
const FIELD_ARRAYS := ["_stand", "_vis", "_apr", "_stand_ext", "_flags", "_ramp", "_wall", "_hdiff", "_fhdiff", "_vwall", "_vsoft", "_halde", "_explicit"]

var _flow: Node
var _screen: Control
var _runtime: Node
var _craft_id := ""
var _passed := 0
var _failed := 0
var _input_seen := {}


class InputProbe:
	extends Node
	var on_event: Callable

	func _input(event: InputEvent) -> void:
		if event is InputEventKey and (event as InputEventKey).keycode == KEY_F13 and event.is_pressed():
			on_event.call()


func _init() -> void:
	create_timer(900.0).timeout.connect(func() -> void:
		print("RF_P1_EINRICHTUNG_TIMEOUT")
		quit(2))
	call_deferred("_run")


func _check(ok: bool, text: String) -> void:
	if ok:
		_passed += 1
	else:
		_failed += 1
	print("RF_P1_CHECK %s %s" % ["PASS" if ok else "FAIL", text])


func _run() -> void:
	await _field_equality()
	await _flow_case()
	if is_instance_valid(_flow):
		_flow.queue_free()
	for i in 5:
		await process_frame
	print("RF_P1_EINRICHTUNG passed=%d failed=%d" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


# ------------------------------------------------------------------ A

func _field_equality() -> void:
	var map = MAP_DATA.load_from_file(MAP)
	var view = VIEW.new()
	root.add_child(view)
	view.hide()
	view.configure_terrain_resource_prefill(map)
	# Bis das Hoehenfeld der Vorbereitung steht (Einrichtung fertig).
	var frames := 0
	while frames < 20000:
		await process_frame
		frames += 1
		if bool(view.get_terrain_resource_preparation_snapshot().get("setup_complete", true)):
			break
	var threaded = view.get("_landscape_field")
	var deck_lift: Dictionary = Dictionary(view.get("_visual_deck_lift_by_cell")).duplicate()
	var prof: Dictionary = view.get_load_profile()
	_check(threaded != null and prof.has("prefill_pool_wait_usec_field") and int(prof.get("field_usec", 0)) < 5000,
		"Vorbereitung backt das Hoehenfeld im Pool, nicht im Hauptfaden (Bilder bis Einrichtung fertig: %d)" % frames)
	view.cancel_terrain_resource_prefill()
	view.queue_free()
	await process_frame
	if threaded == null:
		return
	var serial = FIELD.new()
	serial.configure(Array(map.get_tiles()), float(threaded.height_step), float(threaded.cell_size), deck_lift, String(map.get_map_name()))
	var differing: Array = []
	for name: String in FIELD_ARRAYS:
		if var_to_bytes(serial.get(name)) != var_to_bytes(threaded.get(name)):
			differing.append(name)
	for name: String in ["max_level", "tile_count", "wall_edge_count", "height_edge_count", "map_seed", "ext_on", "plane_rect"]:
		if serial.get(name) != threaded.get(name):
			differing.append(name)
	_check(differing.is_empty(), "Hoehenfeld aus dem Pool bitgleich zum Hauptfaden (abweichend: %s)" % str(differing))
	var chunks: Array = []
	for tile in map.get_tiles():
		var chunk := Vector2i(floori(float(tile.grid_position.x) / 8.0), floori(float(tile.grid_position.y) / 8.0))
		if not chunks.has(chunk) and chunks.size() < 400:
			chunks.append(chunk)
	var same := 0
	var total := 0
	for index in range(0, chunks.size(), 7):
		var chunk: Vector2i = chunks[index]
		total += 1
		if MESH.arrays_hash(MESH.build_arrays(serial, chunk, MESH.RES_STANDARD, MESH.RES_STANDARD, true)) == MESH.arrays_hash(MESH.build_arrays(threaded, chunk, MESH.RES_STANDARD, MESH.RES_STANDARD, true)):
			same += 1
	_check(total > 0 and same == total, "Netze aus beiden Hoehenfeldern gleich (%d/%d Stuecke)" % [same, total])


# ------------------------------------------------------------------ B

func _request(operation: String, payload: Dictionary = {}) -> Dictionary:
	var data: Dictionary = payload.duplicate(true)
	data["craft_id"] = _craft_id
	return _screen.call("request_operation", operation, data)


func _space() -> Dictionary:
	return Dictionary(Dictionary(_runtime.call("get_snapshot")).get("space_travel", {}))


func _wait(predicate: Callable, milliseconds: int) -> bool:
	var deadline: int = Time.get_ticks_msec() + milliseconds
	while Time.get_ticks_msec() < deadline:
		if predicate.call():
			return true
		await process_frame
	return false


func _preloader() -> Node:
	var approaches: Dictionary = _flow.get("_space_approaches")
	if not approaches.has(_craft_id):
		return null
	var node = Dictionary(approaches[_craft_id]).get("preloader")
	return node if is_instance_valid(node) else null


func _flow_case() -> void:
	load("res://scripts/meta/game_start_contract.gd").request_start(self, "campaign", "new")
	_flow = load("res://scenes/meta/meta_layer_test.tscn").instantiate()
	root.add_child(_flow)
	await process_frame
	_screen = _flow.get_node("HomebaseScreen")
	_runtime = _flow.get("_singleplayer_runtime")
	_craft_id = String(Dictionary(_screen.call("get_operations_snapshot").get("selected_craft", {})).get("id", ""))
	_check(not _craft_id.is_empty(), "echter Start liefert ein Schiff")
	if _craft_id.is_empty():
		return
	_request("accept_job", {"job_id": "satellite_recovery"})
	_request("select_destination", {"location_id": "satellite_crash", "job_id": "satellite_recovery"})
	var personnel: Node = _runtime.call("get_base_personnel_runtime")
	_request("base_board", {"fireteam_id": "ft1", "whole_fireteam": true})
	var sim: Node = personnel.call("get_simulation_root")
	for tick in range(3000):
		sim.call("_physics_process", 0.05)
		_screen.call("_debug_advance_homebase_direct_boarding", 0.05)
		if personnel.call("is_pilot_aboard", _craft_id) and _screen.call("_has_homebase_direct_launch_payload_for_craft", _craft_id):
			break
	var launch: Dictionary = _request("start")
	_check(bool(launch.get("ok", false)), "Start in den Orbit")
	if not bool(launch.get("ok", false)):
		return
	_request("space_start_quantum", {"target_orbit_id": "planet_orbit", "request_id": "rfp1:jump"})
	var arrived: bool = await _wait(func(): return String(_space().get("phase", "")) == "orbit" and String(_space().get("orbit_id", "")) == "planet_orbit", 8000)
	_check(arrived, "Quantensprung zum Planetenorbit")
	if not arrived:
		return
	# --- Anflug 1: waehrend der Einrichtung Eingabe -> Abbruch.
	var begun: Dictionary = _request("space_begin_approach", {"location_id": "satellite_crash", "request_id": "rfp1:approach1"})
	_check(bool(begun.get("ok", false)), "Anflug 1 angenommen")
	var started: bool = await _wait(func(): return _preloader() != null, 60000)
	_check(started, "Vorbereiter des Anflugs 1 entsteht nach dem Parsen")
	if not started:
		return
	var first_preloader := _preloader()
	var receiver := InputProbe.new()
	root.add_child(receiver)
	receiver.on_event = func() -> void:
		var prep := _preloader()
		var snap: Dictionary = prep.call("get_terrain_resource_preparation_snapshot") if prep != null else {}
		_input_seen = {"frame": Engine.get_process_frames(), "setup_complete": bool(snap.get("setup_complete", true)),
			"phase": String(snap.get("setup_phase", "")), "status": String(snap.get("status", "")),
			"cancel": _request("space_cancel_approach", {})}
	# Einige Bilder in die Einrichtung hinein (Stand mitprotokollieren), dann die Taste.
	var max_frame_ms := 0.0
	var last := Time.get_ticks_usec()
	for i in 6:
		await process_frame
		var now := Time.get_ticks_usec()
		max_frame_ms = maxf(max_frame_ms, float(now - last) / 1000.0)
		last = now
	var key := InputEventKey.new()
	key.keycode = KEY_F13
	key.physical_keycode = KEY_F13
	key.pressed = true
	var sent_frame := Engine.get_process_frames()
	Input.parse_input_event(key)
	var delivered: bool = await _wait(func(): return not _input_seen.is_empty(), 20000)
	print("RF_P1_EINGABE gesendet_bild=%d empfang=%s bild_max_ms_vorher=%.1f" % [sent_frame, str(_input_seen), max_frame_ms])
	_check(delivered, "Eingabeereignis wird zugestellt")
	if not delivered:
		return
	_check(not bool(_input_seen.setup_complete) and String(_input_seen.status) == "preparing_resources",
		"Eingabe vor Ende der Einrichtung verarbeitet (Phase %s)" % String(_input_seen.phase))
	_check(bool(Dictionary(_input_seen.cancel).get("ok", false)), "Abbruch aus dem Eingabeereignis angenommen")
	await process_frame
	await process_frame
	_check(String(_space().get("phase", "")) == "orbit" and not is_instance_valid(first_preloader) and _flow.get("_active_mission") == null,
		"nach Abbruch: Schiff im Orbit, Vorbereiter freigegeben, keine Mission")
	var preparation: Dictionary = _flow.call("get_surface_preparation_snapshot", _craft_id)
	_check(String(preparation.get("status", "")) == "cancelled", "Vorbereitungsstand meldet Abbruch")
	# --- Anflug 2 sofort hinterher: der alte Job (verwaiste Pool-Aufgabe) darf das Ergebnis nicht beruehren.
	var again: Dictionary = _request("space_begin_approach", {"location_id": "satellite_crash", "request_id": "rfp1:approach2"})
	_check(bool(again.get("ok", false)), "erneuter Anflug angenommen")
	var second_started: bool = await _wait(func(): return _preloader() != null, 60000)
	_check(second_started and _preloader() != first_preloader, "erneuter Anflug hat einen eigenen Vorbereiter")
	var frame_times: Array = []
	last = Time.get_ticks_usec()
	var done: bool = false
	var deadline := Time.get_ticks_msec() + 240000
	while Time.get_ticks_msec() < deadline:
		await process_frame
		var now := Time.get_ticks_usec()
		frame_times.append(float(now - last) / 1000.0)
		last = now
		if _flow.get("_active_mission") != null:
			done = true
			break
	frame_times.sort()
	var p95: float = float(frame_times[int(frame_times.size() * 0.95)]) if not frame_times.is_empty() else 0.0
	var mx: float = float(frame_times[frame_times.size() - 1]) if not frame_times.is_empty() else 0.0
	print("RF_P1_ANFLUG2 bilder=%d p95_ms=%.1f max_ms=%.1f (inkl. Missionsaufbau im letzten Bild)" % [frame_times.size(), p95, mx])
	_check(done, "erneuter Anflug endet in der Erstsortie (aktive Mission)")
	if done:
		var mission: Node = _flow.get("_active_mission")
		var live: Node = mission.get_node_or_null("Primary3DView") if is_instance_valid(mission) else null
		var handoff: Dictionary = live.call("get_terrain_resource_preparation_snapshot") if live != null else {}
		_check(int(handoff.get("resource_restore_count", 0)) > 0 and String(handoff.get("reason", "")) == "",
			"Missionsansicht uebernimmt den vorbereiteten Zwischenspeicher (Wiederherstellungen %d, Grund '%s')" % [int(handoff.get("resource_restore_count", 0)), String(handoff.get("reason", ""))])
	for i in 120:
		if VIEW._orphan_pool_tasks.is_empty():
			break
		await process_frame
	var orphans: Array = VIEW._orphan_pool_tasks
	_check(orphans.is_empty(), "verworfene Pool-Aufgaben des alten Anflugs abgeholt (offen: %d)" % orphans.size())

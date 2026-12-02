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
	if OS.get_environment("RF_P1_FLOW_ONLY") == "1":
		await _flow_case()
		if is_instance_valid(_flow): _flow.queue_free()
		for i in 5: await process_frame
		VIEW.drain_orphan_pool_tasks(true)
		print("RF_P1_FLOW_ONLY passed=%d failed=%d" % [_passed, _failed])
		quit(0 if _failed == 0 else 1)
		return
	await _field_equality()
	await _stale_job_case()
	await _flow_case()
	if is_instance_valid(_flow):
		_flow.queue_free()
	for i in 5:
		await process_frame
	await _first_sortie_case()
	if is_instance_valid(_flow):
		_flow.queue_free()
	for i in 5:
		await process_frame
	VIEW.drain_orphan_pool_tasks(true)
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


func _print_flow_diagnostic(label: String) -> void:
	var space := _space()
	var service := root.get_node_or_null("SceneLoadingService")
	var diagnostic := {"phase":space.get("phase", ""), "orbit_id":space.get("orbit_id", ""),
		"orbit_transit":space.get("orbit_transit", {}), "approach_count":Dictionary(_flow.get("_space_approaches")).size(),
		"preparation":_flow.call("get_surface_preparation_snapshot", _craft_id),
		"loading":service.call("is_loading") if service != null else false,
		"loading_percent":service.call("get_progress_percent") if service != null else -1.0}
	print("RF_P1_TIMEOUT_STATUS ",label," ",JSON.stringify(diagnostic))


func _preloader() -> Node:
	var approaches: Dictionary = _flow.get("_space_approaches")
	if not approaches.has(_craft_id):
		return null
	var node = Dictionary(approaches[_craft_id]).get("preloader")
	return node if is_instance_valid(node) else null


## Echter Spielstart bis in den Zielorbit von satellite_crash. false = abgebrochen (Pruefung schon gemeldet).
func _setup_to_destination_orbit() -> bool:
	load("res://scripts/meta/game_start_contract.gd").request_start(self, "campaign", "new")
	_flow = load("res://scenes/meta/meta_layer_test.tscn").instantiate()
	root.add_child(_flow)
	await process_frame
	_screen = _flow.get_node("HomebaseScreen")
	_runtime = _flow.get("_singleplayer_runtime")
	_craft_id = String(Dictionary(_screen.call("get_operations_snapshot").get("selected_craft", {})).get("id", ""))
	_check(not _craft_id.is_empty(), "echter Start liefert ein Schiff")
	if _craft_id.is_empty():
		return false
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
		return false
	var destination_orbit := String(Dictionary(_space().get("location_orbits", {})).get("satellite_crash", ""))
	_request("space_start_quantum", {"target_orbit_id": destination_orbit, "request_id": "rfp1:jump"})
	var arrived: bool = await _wait(func(): return String(_space().get("phase", "")) == "orbit" and String(_space().get("orbit_id", "")) == destination_orbit, 20000)
	_check(arrived, "Quantensprung zum Zielorbit %s" % destination_orbit)
	if not arrived: return false
	if bool(_runtime.get("_surface_orbit_path_enabled")):
		var automatic: Dictionary = _runtime.call("request_operation", "space_set_orbit_automatic", {"craft_id": _craft_id, "enabled": true})
		var enabled := bool(automatic.get("ok", false)) and bool(_space().get("orbit_transit_automatic", false))
		_check(enabled, "Automatischer Toranflug ausdruecklich gewaehlt")
		if not enabled: return false
	return true


func _flow_case() -> void:
	if not await _setup_to_destination_orbit():
		return
	# --- Anflug 1: waehrend der Einrichtung Eingabe -> Abbruch.
	var begun: Dictionary = {}
	for attempt in 40:
		begun = _request("space_begin_approach", {"location_id": "satellite_crash", "request_id": "rfp1:approach1:%d" % attempt})
		if bool(begun.get("ok", false)):
			break
		print("RF_P1_ANFLUG1_ABGELEHNT versuch=%d %s" % [attempt, str(begun)])
		for i in 30:
			await physics_frame
	_check(bool(begun.get("ok", false)), "Anflug 1 angenommen (%s)" % str(begun.get("reason", "")))
	var started: bool = await _wait(func(): return _preloader() != null, 240000)
	_check(started, "Vorbereiter des Anflugs 1 entsteht nach dem Parsen")
	if not started:
		_print_flow_diagnostic("first_preloader")
		return
	var first_preloader := _preloader()
	var supply: RefCounted = _runtime.get("_supply")
	var fuel_after_first: float = supply.call("get_fuel", _craft_id)
	var receiver := InputProbe.new()
	root.add_child(receiver)
	receiver.on_event = func() -> void:
		var prep := _preloader()
		var snap: Dictionary = prep.call("get_terrain_resource_preparation_snapshot") if prep != null else {}
		_input_seen = {"frame": Engine.get_process_frames(), "setup_complete": bool(snap.get("setup_complete", true)),
			"phase": String(snap.get("setup_phase", "")), "status": String(snap.get("status", "")),
			# Gleicher Befehlsweg wie der Abbruch-Knopf der Sternkarte (star_map_screen._send -> MetaLayerFlow).
			"cancel": _flow.call("_request_star_map_operation", "space_cancel_approach", {"craft_id": _craft_id})}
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
	# --- Den echten Sternkartenknopf waehrend des Ausflugs und anschliessend erneut pruefen.
	var star_map: Control = _flow.get("_star_map_screen")
	if not is_instance_valid(star_map):
		_check(false, "Sternkartenknopf fuer Wiederanflug vorhanden")
		return
	star_map.call("refresh")
	var original_commands: Callable = star_map.get("_commands")
	var last_operation := {"signature":"", "result":{}}
	star_map.set("_commands", func(operation: String, payload: Dictionary) -> Variant:
		var result: Variant = original_commands.call(operation, payload)
		if operation == "space_begin_approach":
			var space := _space()
			var entry := {"craft_id":payload.get("craft_id", ""), "location_id":payload.get("location_id", ""),
				"phase":space.get("phase", ""), "transit":space.get("orbit_transit", {}), "result":result}
			last_operation.result = result
			var signature := JSON.stringify(entry)
			if signature != last_operation.signature:
				print("RF_P1_UI_OPERATION ",signature)
				last_operation.signature = signature
		return result)
	var transit: Dictionary = Dictionary(_space().get("orbit_transit", {}))
	var outbound := String(transit.get("direction", "")) == "outbound"
	star_map.call("_begin_approach")
	var feedback := String(Dictionary(star_map.call("get_ui_snapshot")).get("error", ""))
	print("RF_P1_WIEDERANFLUG_UI transit=",JSON.stringify(transit)," feedback=",feedback)
	_check(("Ausflugs" in feedback) if outbound else feedback.is_empty(), "Sternkartenknopf meldet Ausflug oder nimmt Wiederanflug an")
	var retry_deadline := Time.get_ticks_msec() + 240000
	while not feedback.is_empty() and "Ausflugs" in feedback and Time.get_ticks_msec() < retry_deadline:
		await create_timer(0.5).timeout
		star_map.call("_begin_approach")
		feedback = String(Dictionary(star_map.call("get_ui_snapshot")).get("error", ""))
	_check(feedback.is_empty() and bool(Dictionary(last_operation.result).get("ok", false)), "Sternkartenknopf nimmt Wiederanflug nach dem Ausflug an (%s)" % feedback)
	if not feedback.is_empty() or not bool(Dictionary(last_operation.result).get("ok", false)):
		_print_flow_diagnostic("reapproach_button")
		return
	var second_started: bool = await _wait(func(): return _preloader() != null, 240000)
	_check(second_started and _preloader() != first_preloader, "erneuter Anflug hat einen eigenen Vorbereiter")
	if not second_started:
		_print_flow_diagnostic("second_preloader")
		return
	_check(is_equal_approx(float(supply.call("get_fuel", _craft_id)), fuel_after_first), "Wiederanflug verbraucht keinen erneut bezahlten Treibstoff")
	var done_again: bool = await _wait(func(): return _flow.get("_active_mission") != null, 240000)
	_check(done_again, "erneuter Anflug endet in der Erstsortie")
	if not done_again: _print_flow_diagnostic("reapproach_mission")

	var orphans: Array = []
	for i in 120:
		orphans = VIEW._orphan_pool_tasks
		if orphans.is_empty():
			break
		await process_frame
	_check(orphans.is_empty(), "verworfene Pool-Aufgaben des alten Anflugs abgeholt (offen: %d)" % orphans.size())
	VIEW.drain_orphan_pool_tasks(true)


## Erstsortie im frischen Spiel: Anflug ohne Abbruch bis zur aktiven Mission, Missionsansicht uebernimmt den Zwischenspeicher.
func _first_sortie_case() -> void:
	if not await _setup_to_destination_orbit():
		return
	var begun: Dictionary = _flow.call("_request_star_map_operation", "space_begin_approach", {"craft_id": _craft_id, "location_id": "satellite_crash"})
	_check(bool(begun.get("ok", false)), "Erstsortie: Anflug angenommen (%s)" % str(begun.get("reason", "")))
	var frame_times: Array = []
	var last := Time.get_ticks_usec()
	var done := false
	var deadline := Time.get_ticks_msec() + 240000
	while Time.get_ticks_msec() < deadline:
		await process_frame
		var now := Time.get_ticks_usec()
		frame_times.append(float(now - last) / 1000.0)
		last = now
		if _flow.get("_active_mission") != null:
			done = true
			break
	var arrival_frame: float = float(frame_times[frame_times.size() - 1]) if not frame_times.is_empty() else 0.0
	var before: Array = frame_times.slice(0, maxi(frame_times.size() - 1, 0))
	before.sort()
	var p95: float = float(before[int(before.size() * 0.95)]) if not before.is_empty() else 0.0
	var mx: float = float(before[before.size() - 1]) if not before.is_empty() else 0.0
	print("RF_P1_ERSTSORTIE bilder=%d p95_ms=%.1f max_ms=%.1f (ohne Ankunftsbild) ankunftsbild_ms=%.1f (Missionsaufbau)" % [frame_times.size(), p95, mx, arrival_frame])
	_check(done, "Erstsortie: Anflug endet in der aktiven Mission")
	if not done:
		_print_flow_diagnostic("first_sortie")
		return
	var mission: Node = _flow.get("_active_mission")
	var live: Node = mission.get_node_or_null("Primary3DView") if is_instance_valid(mission) else null
	var handoff: Dictionary = live.call("get_terrain_resource_preparation_snapshot") if live != null else {}
	if live != null:
		var prof: Dictionary = live.call("get_load_profile")
		var parts: Array = []
		for key in ["render_prelude_usec", "configure_landscape_usec", "field_usec", "initial_chunks_usec", "initial_chunks", "initial_publish_usec", "render_tail_usec", "resource_context_usec"]:
			parts.append("%s=%s" % [key, ("%.0fms" % (float(prof.get(key, 0)) / 1000.0)) if String(key).ends_with("_usec") else str(prof.get(key, 0))])
		print("RF_P1_ERSTSORTIE_ANSICHT render_ms=%d %s" % [int(live.get("_map_render_duration_msec")), " ".join(parts)])
	if live != null:
		# Reviewfix P1b: die Missionsansicht uebernimmt Feld-Pruefsumme und Hoehenfeld der Vorbereitung statt neu zu rechnen;
		# das uebernommene Feld muss bitgleich zu einem frisch gebackenen sein.
		var lprof: Dictionary = live.call("get_load_profile")
		_check(int(lprof.get("handoff_accepted", 0)) == 1 and int(lprof.get("handoff_field_used", 0)) == 1 and int(lprof.get("field_usec", 0)) < 5000,
			"Erstsortie: Missionsansicht uebernimmt Pruefsumme und Hoehenfeld der Vorbereitung (angenommen %d, Feld %d, field_usec %d)" % [
			int(lprof.get("handoff_accepted", 0)), int(lprof.get("handoff_field_used", 0)), int(lprof.get("field_usec", 0))])
		var lfield = live.get("_landscape_field")
		var lmap = live.get("_terrain_map_data")
		if lfield != null and lmap != null:
			var args: Array = live.call("_landscape_field_args")
			var fresh = FIELD.new()
			# Frisch gebacken mit der vollstaendigen Decklift-Tabelle der Missionsansicht (inkl. Strassen-Decke, die die Vorbereitung
			# nicht kennt): belegt, dass diese Zellen das Feld nicht aendern.
			fresh.configure(Array(lmap.get_tiles()), float(args[0]), float(args[1]), Dictionary(live.get("_visual_deck_lift_by_cell")).duplicate(), String(args[3]))
			var result: Dictionary = _compare_fields(fresh, lfield, lmap)
			_check(Array(result.differing).is_empty() and int(result.same) == int(result.total) and int(result.total) > 0,
				"Erstsortie: uebernommenes Hoehenfeld bitgleich zu frisch gebackenem (abweichend %s, Netze %d/%d)" % [str(result.differing), int(result.same), int(result.total)])
	_check(int(handoff.get("resource_restore_count", 0)) > 0 and String(handoff.get("reason", "")) == "",
		"Erstsortie: Missionsansicht uebernimmt den vorbereiteten Zwischenspeicher (Wiederherstellungen %d, Grund %s)" % [int(handoff.get("resource_restore_count", 0)), String(handoff.get("reason", ""))])


## Alter Job endet, waehrend schon ein neuer laeuft (Owner-Ebene wie meta_layer_flow): (1) erneuter Aufruf derselben Ansicht mitten in
## der Einrichtung, (2) Ansicht freigeben (wie _retire_terrain_preparation) und sofort eine neue starten. Beide neuen Laeufe muessen
## vollstaendig fertig werden; das Freigeben darf nicht auf das backende Hoehenfeld warten.
func _stale_job_case() -> void:
	var map = MAP_DATA.load_from_file(MAP)
	var view = VIEW.new()
	root.add_child(view)
	view.configure_terrain_resource_prefill(map)
	for i in 8:
		await process_frame
	view.configure_terrain_resource_prefill(map)
	var first: Dictionary = await _run_until_ready(view)
	_check(String(first.status) == "ready" and int(first.prepared_chunks) == int(first.expected_chunks) and int(first.expected_chunks) > 0,
		"neuer Aufruf mitten in der Einrichtung: neuer Lauf vollstaendig (%s, %d/%d)" % [String(first.status), int(first.prepared_chunks), int(first.expected_chunks)])
	var ready_count := int(first.expected_chunks)
	view.queue_free()
	await process_frame
	var old_view = VIEW.new()
	root.add_child(old_view)
	old_view.configure_terrain_resource_prefill(map)
	var phase := ""
	for i in 400:
		await process_frame
		phase = String(old_view.get_terrain_resource_preparation_snapshot().get("setup_phase", ""))
		if phase == "field":
			break
	var t0 := Time.get_ticks_usec()
	old_view.set_process(false)
	old_view.queue_free()
	var fresh = VIEW.new()
	root.add_child(fresh)
	fresh.configure_terrain_resource_prefill(map)
	await process_frame
	var free_ms := float(Time.get_ticks_usec() - t0) / 1000.0
	# Das Bild enthaelt das Loeschen der alten Ansicht und den ersten Schritt der neuen; ein Warten auf das Backen (Pool-Wartezeit des
	# Hoehenfelds rund 1,1-1,5 s) waere deutlich laenger.
	_check(phase == "field" and free_ms < 500.0, "Freigabe waehrend das Hoehenfeld backt blockiert nicht (Phase %s, Bild %.1f ms)" % [phase, free_ms])
	var second: Dictionary = await _run_until_ready(fresh)
	_check(String(second.status) == "ready" and int(second.prepared_chunks) == ready_count,
		"neue Vorbereitung nach Freigabe der alten vollstaendig (%s, %d/%d)" % [String(second.status), int(second.prepared_chunks), ready_count])
	fresh.queue_free()
	for i in 600:
		await process_frame
		if VIEW._orphan_pool_tasks.is_empty():
			break
	_check(VIEW._orphan_pool_tasks.is_empty(), "verwaiste Aufgabe der freigegebenen Vorbereitung abgeholt")


func _run_until_ready(view) -> Dictionary:
	var snap: Dictionary = {}
	var deadline := Time.get_ticks_msec() + 120000
	while Time.get_ticks_msec() < deadline:
		await process_frame
		snap = view.get_terrain_resource_preparation_snapshot()
		if String(snap.get("status", "")) in ["ready", "failed", "cancelled"]:
			break
	return snap



## Tabellen, Kennzahlen und Netze ausgewaehlter Stuecke zweier Hoehenfelder vergleichen.
func _compare_fields(serial, other, map) -> Dictionary:
	var differing: Array = []
	for name: String in FIELD_ARRAYS:
		if var_to_bytes(serial.get(name)) != var_to_bytes(other.get(name)):
			differing.append(name)
	for name: String in ["max_level", "tile_count", "wall_edge_count", "height_edge_count", "map_seed", "ext_on", "plane_rect"]:
		if serial.get(name) != other.get(name):
			differing.append(name)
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
		if MESH.arrays_hash(MESH.build_arrays(serial, chunk, MESH.RES_STANDARD, MESH.RES_STANDARD, true)) == MESH.arrays_hash(MESH.build_arrays(other, chunk, MESH.RES_STANDARD, MESH.RES_STANDARD, true)):
			same += 1
	return {"differing": differing, "same": same, "total": total}

extends SceneTree
const ISOLATION = preload("res://scripts/tests/review2_isolated_user_guard.gd")
## Reviewfix P1b: Satellitenanflug ueber den echten Aufrufer (meta_layer_test.tscn). Nur Messung/Beobachtung.
## --modus=wiederanflug: Anflug, waehrend der Vorbereitung Abbruch ueber den Sternkarten-Befehlsweg,
##   danach neuer Anflug bis zur tatsaechlichen Mission. Ausgabe RF_P1B_WIEDERANFLUG ...
## --modus=ankunft (Vorgabe): frisches Spiel, Anflug ohne Abbruch bis zur Mission, --wdh=N Wiederholungen. Misst das Ankunftsbild
##   (Bild, in dem _finish_space_approach die Mission aufbaut) und zerlegt es ueber die ready-Signale aller Knoten der Missionsszene
##   (Abstand zweier ready = Kosten des Knotens; Kinder vor Eltern) plus Ladeprofil der Live-Ansicht. Ausgabe RF_P1B_ANKUNFT ...
## Umgebung: SB_GELAENDE_LANDSCHAFT=1.
const TRANSIT_TIMEOUT_MS := 150000
const ARRIVAL_TIMEOUT_MS := 240000
var _flow: Node
var _screen: Control
var _runtime: Node
var _craft_id := ""
var _ready_marks: Array = []
var _entered_usec := 0
var _exit_marks: Dictionary = {}


func _on_prep_exiting() -> void:
	_exit_marks["exiting"] = Time.get_ticks_usec()


func _on_prep_exited() -> void:
	_exit_marks["exited"] = Time.get_ticks_usec()


func _init() -> void:
	if not ISOLATION.require_isolated_user_data(): return
	create_timer(1500.0).timeout.connect(func() -> void:
		print("RF_P1B_TIMEOUT")
		quit(2))
	call_deferred("_run")


func _arg(name: String, fallback: String) -> String:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--" + name + "="):
			return argument.trim_prefix("--" + name + "=")
	return fallback


func _run() -> void:
	if _arg("modus", "ankunft") == "wiederanflug":
		if not await _reapproach():
			quit(1)
			return
	else:
		var reps := int(_arg("wdh", "3"))
		if reps < 1:
			print("RF_P1B_FEHLER keine Wiederholungen angefordert")
			quit(1)
			return
		var ab := _arg("ab", "0") == "1"
		var rows: Array = []
		var rows_old: Array = []
		for rep in reps:
			if ab:
				# A/B im selben Prozess, abwechselnd (gleiche Last): "alt" verwirft die Uebergabedaten der Vorbereitung, die
				# Missionsansicht rechnet dann wie vor P1b alles selbst.
				rows_old.append(await _arrival(rep + 1, true))
			rows.append(await _arrival(rep + 1))
		if rows.has(0.0) or rows_old.has(0.0):
			print("RF_P1B_FEHLER mindestens eine fehlende Ankunftsmessung")
			quit(1)
			return
		if ab:
			var sorted_old: Array = rows_old.duplicate()
			sorted_old.sort()
			print("RF_P1B_ANKUNFT_ZUSAMMEN_ALT ankunftsbild_ms median=%.0f max=%.0f werte=%s" % [float(sorted_old[sorted_old.size() / 2]), float(sorted_old[sorted_old.size() - 1]), str(rows_old)])
		var values: Array = []
		for row: float in rows:
			values.append(row)
		values.sort()
		print("RF_P1B_ANKUNFT_ZUSAMMEN ankunftsbild_ms median=%.0f max=%.0f werte=%s" % [float(values[values.size() / 2]) if not values.is_empty() else 0.0,
			float(values[values.size() - 1]) if not values.is_empty() else 0.0, str(rows)])
	print("RF_P1B_DONE")
	quit(0)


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


func _setup(tag: String) -> bool:
	if is_instance_valid(_flow):
		_flow.queue_free()
		for i in 10:
			await process_frame
	load("res://scripts/meta/game_start_contract.gd").request_start(self, "campaign", "new")
	_flow = load("res://scenes/meta/meta_layer_test.tscn").instantiate()
	root.add_child(_flow)
	await process_frame
	_screen = _flow.get_node("HomebaseScreen")
	_runtime = _flow.get("_singleplayer_runtime")
	_craft_id = String(Dictionary(_screen.call("get_operations_snapshot").get("selected_craft", {})).get("id", ""))
	if _craft_id.is_empty():
		print("RF_P1B_FEHLER kein Schiff")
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
	if not bool(_request("start").get("ok", false)):
		print("RF_P1B_FEHLER Start")
		return false
	var orbit := String(Dictionary(_space().get("location_orbits", {})).get("satellite_crash", ""))
	_request("space_start_quantum", {"target_orbit_id": orbit, "request_id": "rfp1b:%s:jump" % tag})
	if not await _wait(func(): return String(_space().get("phase", "")) == "orbit" and String(_space().get("orbit_id", "")) == orbit, 20000):
		print("RF_P1B_FEHLER Sprung")
		return false
	if bool(_space().get("orbit_transit_available", false)):
		var automatic := _request("space_set_orbit_automatic", {"enabled": true})
		if not bool(automatic.get("ok", false)) or not bool(_space().get("orbit_transit_automatic", false)):
			print("RF_P1B_FEHLER Flugautomatik ", automatic)
			return false
	return true


func _reapproach() -> bool:
	if not await _setup("re"):
		return false
	var first: Dictionary = _flow.call("_request_star_map_operation", "space_begin_approach", {"craft_id": _craft_id, "location_id": "satellite_crash"})
	if not bool(first.get("ok", false)):
		print("RF_P1B_FEHLER erster Anflug ", first)
		return false
	if not await _wait(func(): return _preloader() != null, TRANSIT_TIMEOUT_MS):
		print("RF_P1B_FEHLER erster Vorbereiter fehlt")
		return false
	var first_preloader_id := _preloader().get_instance_id()
	var supply: RefCounted = _runtime.get("_supply")
	var fuel_before_cancel: float = supply.get_fuel(_craft_id)
	var cancel: Dictionary = _flow.call("_request_star_map_operation", "space_cancel_approach", {"craft_id": _craft_id})
	if not bool(cancel.get("ok", false)) or _preloader() != null:
		print("RF_P1B_FEHLER Abbruch ", cancel)
		return false
	var gate_ready := await _wait(func() -> bool:
		var travel := _space()
		if travel.get("phase") != "orbit": return false
		var transit: Dictionary = travel.get("orbit_transit", {})
		return transit.get("direction") != "outbound" or transit.get("status") == "arrived"
	, TRANSIT_TIMEOUT_MS)
	if not gate_ready:
		print("RF_P1B_FEHLER Orbit nach Abbruch nicht bereit ", _space().get("orbit_transit", {}))
		return false
	var star: Dictionary = _flow.call("_request_star_map_operation", "space_begin_approach", {"craft_id": _craft_id, "location_id": "satellite_crash"})
	var screen: Dictionary = {}
	if not bool(star.get("ok", false)):
		screen = _request("space_begin_approach", {"location_id": "satellite_crash", "request_id": "rfp1b:re:approach2"})
	var resumed := bool(star.get("ok", false)) or bool(screen.get("ok", false))
	if not resumed:
		print("RF_P1B_FEHLER Wiederanflug Sternkarte=", star, " Bildschirm=", screen)
		return false
	var retry_prepared := await _wait(func() -> bool:
		var preloader := _preloader()
		return preloader != null and preloader.get_instance_id() != first_preloader_id
	, TRANSIT_TIMEOUT_MS)
	if not retry_prepared:
		print("RF_P1B_FEHLER kein neuer Vorbereiter")
		return false
	var arrived := await _wait(func() -> bool:
		var mission: Node = _flow.call("get_mission_for_craft", _craft_id)
		return is_instance_valid(mission) and mission.get_meta("location_id", "") == "satellite_crash"
	, ARRIVAL_TIMEOUT_MS)
	var unchanged_fuel := is_equal_approx(float(supply.get_fuel(_craft_id)), fuel_before_cancel)
	print("RF_P1B_WIEDERANFLUG abbruch=%s sternkarte=%s bildschirm=%s neuer_vorbereiter=%s mission=%s treibstoff_unveraendert=%s" %
		[str(cancel), str(star), str(screen), str(retry_prepared), str(arrived), str(unchanged_fuel)])
	return arrived and unchanged_fuel


func _on_child_entered(node: Node) -> void:
	if _entered_usec != 0:
		return # nur die Missionsszene (erstes eingehaengtes Kind nach dem Anflug)
	_entered_usec = Time.get_ticks_usec()
	_ready_marks.clear()
	var stack: Array = [node]
	while not stack.is_empty():
		var current: Node = stack.pop_back()
		var path := String(node.get_path_to(current))
		current.ready.connect(func() -> void: _ready_marks.append([Time.get_ticks_usec(), path]), CONNECT_ONE_SHOT)
		for child in current.get_children():
			stack.append(child)


func _arrival(rep: int, drop_handoff: bool = false) -> float:
	if not await _setup("a%d" % rep):
		return 0.0
	var host: Node = _flow.call("_get_mission_host")
	if not host.child_entered_tree.is_connected(_on_child_entered):
		host.child_entered_tree.connect(_on_child_entered)
	_ready_marks.clear()
	_entered_usec = 0
	var begun: Dictionary = _flow.call("_request_star_map_operation", "space_begin_approach", {"craft_id": _craft_id, "location_id": "satellite_crash"})
	if not bool(begun.get("ok", false)):
		print("RF_P1B_FEHLER Anflug %s" % str(begun))
		return 0.0
	var last := Time.get_ticks_usec()
	var frame_start := last
	var arrival_ms := 0.0
	var prep_max := 0.0
	var deadline := Time.get_ticks_msec() + ARRIVAL_TIMEOUT_MS
	while Time.get_ticks_msec() < deadline:
		await process_frame
		var now := Time.get_ticks_usec()
		var dt := float(now - last) / 1000.0
		if _flow.get("_active_mission") != null:
			arrival_ms = dt
			frame_start = last
			print("RF_P1B_ZEIT wdh=%d bildbeginn=%d bildende=%d vorbereiter_entfernt=%d vorbereiter_raus=%d" % [rep, last, now, int(_exit_marks.get("exiting", 0)), int(_exit_marks.get("exited", 0))])
			break
		var prep := _preloader()
		if drop_handoff and prep != null and bool(prep.call("get_terrain_resource_preparation_snapshot").get("setup_complete", false)):
			var cache = prep.get("_terrain_resource_cache")
			if cache != null and not Dictionary(cache.get("prepared_view_data")).is_empty():
				cache.set("prepared_view_data", {})
		if prep != null and not prep.tree_exiting.is_connected(_on_prep_exiting):
			_exit_marks.clear()
			prep.tree_exiting.connect(_on_prep_exiting)
			prep.tree_exited.connect(_on_prep_exited)
		prep_max = maxf(prep_max, dt)
		last = now
	var mission: Node = _flow.get("_active_mission")
	if mission == null:
		print("RF_P1B_FEHLER keine Mission")
		return 0.0
	if arrival_ms <= 0.0 or _entered_usec < frame_start or _ready_marks.is_empty():
		print("RF_P1B_FEHLER kein vollstaendiges Ankunftsbild")
		return 0.0
	# Zerlegung: vor dem Einhaengen, Einhaengen bis erstes ready, Kosten je Knoten, nach dem letzten ready bis Bildende.
	var costs: Array = []
	var previous := _entered_usec
	for mark: Array in _ready_marks:
		costs.append([float(int(mark[0]) - previous) / 1000.0, String(mark[1])])
		previous = int(mark[0])
	costs.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) > float(b[0]))
	var top: Array = []
	for index in mini(12, costs.size()):
		top.append("%s=%.0f" % [String(costs[index][1]), float(costs[index][0])])
	var before_ms := float(_entered_usec - frame_start) / 1000.0
	var after_ms := float(Time.get_ticks_usec() - previous) / 1000.0
	print("RF_P1B_ANKUNFT%s wdh=%d ankunftsbild_ms=%.0f vorbereitung_max_ms=%.0f vor_einhaengen_ms=%.0f nach_letztem_ready_ms=%.0f knoten=%d" % ["_ALT" if drop_handoff else "", rep, arrival_ms, prep_max,
		before_ms, after_ms, _ready_marks.size()])
	print("RF_P1B_ANKUNFT_KNOTEN wdh=%d %s" % [rep, " ".join(top)])
	var live: Node = mission.get_node_or_null("Primary3DView")
	if live != null:
		var prof: Dictionary = live.call("get_load_profile")
		var keys: Array = prof.keys()
		keys.sort()
		var parts: Array = []
		for key in keys:
			if (String(key).begins_with("handoff_") or String(key).begins_with("p2_")) and not String(key).ends_with("_usec"):
				parts.append("%s=%d" % [key, int(prof[key])])
			elif String(key).ends_with("_usec") and int(prof[key]) >= 5000:
				parts.append("%s=%.0f" % [key, float(prof[key]) / 1000.0])
		print("RF_P1B_ANKUNFT_ANSICHT%s wdh=%d render_ms=%d %s" % ["_ALT" if drop_handoff else "", rep, int(live.get("_map_render_duration_msec")), " ".join(parts)])
	return arrival_ms

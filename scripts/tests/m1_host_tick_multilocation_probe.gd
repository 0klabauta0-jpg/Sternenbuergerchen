extends SceneTree
## M1 (Reviewfixes 30.11.2026): Host-Tickkosten im normalen Sendepfad ueber echtes ENet (localhost).
## Kein direkter Build/Apply-Aufruf: Host-Roots ticken selbst (_physics_process), Clients wenden ueber RPC an.
## Aufruf (ein Szenario je Prozess, ueber den seriellen Godot-Runner):
##   run_godot.sh <worktree> res://scripts/tests/m1_host_tick_multilocation_probe.gd <timeout> -- scenario=A|B|C seconds=20 warmup=5 primary=res://maps/... secondary=res://maps/...
## A = 1 Ort / 1 Team (Host + 1 Client), C = 1 Ort / 2 Teams (Host + 2 Clients), B = 2 Orte / 2 Teams (Host + 2 Clients, beide Orte fuer beide Teams).
## Die Karten sind parametrierbar; mit grossen Produktkarten erst nach Integration von N1 sinnvoll (aktuell am Reviewstand im MP blockiert).
const SESSION = preload("res://scripts/multiplayer/multiplayer_session.gd")
const WORLD = preload("res://scripts/multiplayer/multiplayer_world_runtime.gd")
const MANIFEST = preload("res://scripts/multiplayer/multiplayer_map_manifest.gd")
const GUARD = preload("res://scripts/tests/review2_isolated_user_guard.gd")
var primary := "res://maps/fireteam_command_drill_24x24.json"
var secondary := "res://maps/frontier_workyard_24x20.json"
var scenario := "A"
var seconds := 20.0
var warmup := 5.0
var peers: Array = []
var applied_counts: Dictionary = {}
var errors: Array = []

func _init() -> void:
	for arg: String in OS.get_cmdline_user_args():
		var kv: PackedStringArray = arg.trim_prefix("--").split("=", true, 1)
		if kv.size() != 2: continue
		match kv[0]:
			"scenario": scenario = kv[1].to_upper()
			"seconds": seconds = float(kv[1])
			"warmup": warmup = float(kv[1])
			"primary": primary = kv[1]
			"secondary": secondary = kv[1]
	if GUARD.require_isolated_user_data(): call_deferred("_run")

func fixture(label: String, team: String) -> Dictionary:
	var scope := Node.new()
	scope.name = label
	root.add_child(scope)
	var api := SceneMultiplayer.new()
	set_multiplayer(api, scope.get_path())
	var session = SESSION.new()
	session.name = "Session"
	scope.add_child(session)
	session.set_lobby_player_setup({"player_name":label, "team_slot":team, "team_play_mode":("coop" if scenario == "A" else "coop_versus"), "map_path":primary, "max_players":8})
	var host := Node.new()
	host.name = "MissionHost"
	scope.add_child(host)
	var world = WORLD.new()
	world.name = "MultiplayerWorldRuntime"
	scope.add_child(world)
	world.configure(session, host)
	session.mission_start_requested.connect(func(assignments: Dictionary): world.start_world(assignments, primary))
	session.mission_assignments_changed.connect(world.update_assignments)
	session.mission_rejoin_peer_block_changed.connect(world.on_peer_block_changed)
	session.session_disconnected.connect(func(_reason: String): world.clear_world())
	world.world_completed.connect(session.complete_mission)
	var value: Dictionary = {"scope":scope, "api":api, "session":session, "world":world, "label":label}
	peers.append(value)
	return value

func until(predicate: Callable, seconds_limit: float = 20.0) -> bool:
	var deadline: int = Time.get_ticks_msec() + int(seconds_limit * 1000.0)
	while Time.get_ticks_msec() < deadline:
		if predicate.call(): return true
		await create_timer(0.02).timeout
	return bool(predicate.call())

func instance(peer: Dictionary, id: String) -> Node:
	return peer.world.get_location_instance(id)

func fail(text: String) -> void:
	errors.append(text)
	print("M1_FAIL ", text)

func percentile(sorted_values: Array, fraction: float) -> float:
	if sorted_values.is_empty(): return 0.0
	return float(sorted_values[clampi(int(ceil(fraction * sorted_values.size())) - 1, 0, sorted_values.size() - 1)])

func stats_ms(values: Array) -> Dictionary:
	var sorted: Array = values.duplicate()
	sorted.sort()
	return {"n":sorted.size(), "p50_ms":snappedf(percentile(sorted, 0.5) / 1000.0, 0.001), "p95_ms":snappedf(percentile(sorted, 0.95) / 1000.0, 0.001), "max_ms":snappedf(float(sorted.back() if not sorted.is_empty() else 0) / 1000.0, 0.001)}

func _run() -> void:
	print("M1_START scenario=%s seconds=%s warmup=%s primary=%s secondary=%s physics_ticks_per_second=%d" % [scenario, seconds, warmup, primary, secondary, Engine.physics_ticks_per_second])
	var two_teams: bool = scenario != "A"
	var host := fixture("Host", "team_alpha")
	var alpha := fixture("Alpha", "team_alpha")
	var bravo: Dictionary = fixture("Bravo", "team_bravo") if two_teams else {}
	if not host.session.start_host(0): await finish("host_start"); return
	var port: int = host.api.multiplayer_peer.host.get_local_port()
	var clients: Array = [alpha] + ([bravo] if two_teams else [])
	for client: Dictionary in clients:
		if not client.session.join_session("127.0.0.1", port): await finish("join"); return
	if not await until(func(): return host.session.get_session_snapshot().connected_count == 1 + clients.size()): await finish("handshake"); return
	host.session.set_host_map_manifest(MANIFEST.build_manifest_for_map(primary))
	await until(func(): return clients.all(func(c: Dictionary): return c.session.get_session_snapshot().map_transfer.get("can_start_client", false)))
	for peer: Dictionary in peers: peer.session.set_local_ready(true)
	if not await until(func(): return host.session.can_start_mission()): await finish("can_start"); return
	if not host.session.request_start_mission(): await finish("request_start"); return
	var first: String = String(host.session.get_multiplayer_runtime_context().get("runtime_token", ""))
	if not await until(func(): return clients.all(func(c: Dictionary): return instance(c, first) != null and host.world.is_peer_ready(first, c.api.get_unique_id()))): await finish("primary_ready", true); return
	var location_ids: Array = [first]
	if scenario == "B":
		var opened: Dictionary = host.world.open_location(secondary)
		if not opened.get("ok", false): await finish("open_second:" + str(opened.get("reason", ""))); return
		var second: String = opened.location_id
		if not await until(func(): return clients.all(func(c: Dictionary): return instance(c, second) != null and host.world.is_peer_ready(second, c.api.get_unique_id()))): await finish("second_ready", true); return
		location_ids.append(second)
	# Zaehler an den Client-Roots (vollstaendig angewendete Snapshots).
	var client_roots: Array = []
	for client: Dictionary in clients:
		for id: String in location_ids:
			var client_root: Node = instance(client, id).get_node("SimulationRoot")
			var key: String = "%s/%s" % [client.label, id]
			applied_counts[key] = 0
			client_root.multiplayer_snapshot_applied.connect(func(_snapshot: Dictionary): applied_counts[key] += 1)
			client_roots.append({"key":key, "root":client_root})
	var host_roots: Array = []
	var visible_units := {}
	for id: String in location_ids:
		var host_root: Node = instance(host, id).get_node("SimulationRoot")
		host_roots.append({"id":id, "root":host_root})
		visible_units[id] = Array(instance(host, id).get_node("UnitRegistry").get_all_units()).size()
	print("M1_SETUP locations=%d clients=%d teams=%d units_by_location=%s" % [location_ids.size(), clients.size(), 2 if two_teams else 1, str(visible_units)])
	# Warmup: Sichtfeld-/Terrainjobs und Erstsnapshots abklingen lassen.
	await create_timer(warmup).timeout
	for entry: Dictionary in host_roots:
		entry.root.host_tick_probe_samples.clear()
		entry.root.set("_host_tick_probe_phases", {})
		entry.root.host_tick_probe_enabled = true
	for entry: Dictionary in client_roots:
		applied_counts[entry.key] = 0
		var transport: Dictionary = entry.root.get_snapshot_transport_debug_snapshot()
		entry.base = {"reassembled":int(transport.reassembled_snapshot_count), "failures":int(transport.reassembly_failure_count), "expired":int(transport.expired_tick_count), "evicted":int(transport.evicted_tick_count), "stale":int(transport.stale_chunk_count)}
	for entry: Dictionary in client_roots:
		entry.root.host_tick_probe_client_apply_usec = 0
		entry.root.host_tick_probe_enabled = true
	var start_msec: int = Time.get_ticks_msec()
	var start_frames: int = Engine.get_physics_frames()
	var start_ticks: Dictionary = {}
	for entry: Dictionary in host_roots: start_ticks[entry.id] = int(entry.root.tick_counter)
	await create_timer(seconds).timeout
	var elapsed: float = float(Time.get_ticks_msec() - start_msec) / 1000.0
	var frames: int = Engine.get_physics_frames() - start_frames
	for entry: Dictionary in host_roots: entry.root.host_tick_probe_enabled = false
	var client_apply_usec: int = 0
	for entry: Dictionary in client_roots:
		entry.root.host_tick_probe_enabled = false
		client_apply_usec += int(entry.root.host_tick_probe_client_apply_usec)
	# Auswertung
	var per_frame: Dictionary = {}
	var phase_sum: Dictionary = {}
	var per_root: Dictionary = {}
	for entry: Dictionary in host_roots:
		var totals: Array = []
		for sample: Dictionary in entry.root.host_tick_probe_samples:
			var frame: int = int(sample.frame)
			var row: Dictionary = per_frame.get(frame, {"total_usec":0})
			row.total_usec += int(sample.total_usec)
			per_frame[frame] = row
			totals.append(int(sample.total_usec))
			for key: String in sample:
				if key in ["tick", "frame", "total_usec"]: continue
				phase_sum[key] = int(phase_sum.get(key, 0)) + int(sample[key])
		per_root[entry.id] = stats_ms(totals)
		per_root[entry.id]["ticks_per_s"] = snappedf(float(int(entry.root.tick_counter) - int(start_ticks[entry.id])) / elapsed, 0.1)
	var frame_totals: Array = []
	for frame: int in per_frame: frame_totals.append(int(per_frame[frame].total_usec))
	var tick_sum_usec: int = 0
	for value: int in frame_totals: tick_sum_usec += value
	var budget_ms: float = 1000.0 / float(Engine.physics_ticks_per_second)
	var applied_total: int = 0
	var transport_totals := {"pending_now":0, "expired":0, "evicted":0, "stale":0, "failures":0, "reassembled":0}
	for entry: Dictionary in client_roots:
		applied_total += int(applied_counts[entry.key])
		var transport: Dictionary = entry.root.get_snapshot_transport_debug_snapshot()
		transport_totals.pending_now += int(transport.pending_tick_count)
		transport_totals.expired += int(transport.expired_tick_count) - entry.base.expired
		transport_totals.evicted += int(transport.evicted_tick_count) - entry.base.evicted
		transport_totals.stale += int(transport.stale_chunk_count) - entry.base.stale
		transport_totals.failures += int(transport.reassembly_failure_count) - entry.base.failures
		transport_totals.reassembled += int(transport.reassembled_snapshot_count) - entry.base.reassembled
	var sent: int = int(phase_sum.get("snapshots_sent", 0))
	var phases_pct: Dictionary = {}
	for key: String in ["raw_build_usec", "visibility_usec", "project_state_usec", "terrain_fog_usec", "serialize_compress_usec", "chunk_send_usec", "vitals_usec"]:
		phases_pct[key] = snappedf(100.0 * float(phase_sum.get(key, 0)) / maxf(float(tick_sum_usec), 1.0), 0.1)
	phases_pct["rest_of_tick_pct"] = snappedf(100.0 - float(phases_pct.raw_build_usec + phases_pct.visibility_usec + phases_pct.project_state_usec + phases_pct.terrain_fog_usec + phases_pct.serialize_compress_usec + phases_pct.chunk_send_usec + phases_pct.vitals_usec), 0.1)
	var frame_stats: Dictionary = stats_ms(frame_totals)
	var tick_mean_ms: float = float(tick_sum_usec) / maxf(float(frame_totals.size()), 1.0) / 1000.0
	var result: Dictionary = {
		"frame_period_ms_mean": snappedf(1000.0 * elapsed / maxf(float(frames), 1.0), 0.01), "host_tick_mean_ms": snappedf(tick_mean_ms, 0.01),
		"client_apply_ms_per_frame": snappedf(float(client_apply_usec) / 1000.0 / maxf(float(frames), 1.0), 0.01),
		"scenario":scenario, "locations":location_ids.size(), "teams":2 if two_teams else 1, "recipients_per_location":clients.size(), "units_by_location":visible_units,
		"window_s":snappedf(elapsed, 0.01), "physics_frames":frames, "physics_fps":snappedf(float(frames) / elapsed, 0.1), "budget_ms":snappedf(budget_ms, 0.01),
		"host_tick_per_frame_sum": frame_stats, "host_tick_per_root": per_root, "tick_share_of_budget_p95_pct": snappedf(100.0 * float(frame_stats.p95_ms) / budget_ms, 1.0),
		"phases_pct_of_host_tick": phases_pct,
		"raw_bytes_per_tick_avg": snappedf(float(phase_sum.get("raw_bytes", 0)) / maxf(float(frame_totals.size() * host_roots.size()), 1.0) , 1.0),
		"wire_bytes_per_s": snappedf(float(phase_sum.get("wire_bytes", 0)) / elapsed, 1.0), "snapshots_sent_per_s": snappedf(float(sent) / elapsed, 0.1),
		"snapshots_applied_per_s": snappedf(float(applied_total) / elapsed, 0.1), "applied_over_sent": snappedf(float(applied_total) / maxf(float(sent), 1.0), 0.001),
		"transport_window": transport_totals, "cpu_count": OS.get_processor_count(), "build": "debug" if OS.is_debug_build() else "release",
	}
	result["projection_microbench"] = projection_microbench(host_roots[0].root, "team_alpha")
	print("M1_RESULT ", JSON.stringify(result))
	await finish("", false)

func finish(reason: String, failed_flag: bool = true) -> void:
	if not reason.is_empty(): fail(reason)
	for peer: Dictionary in peers:
		peer.world.clear_world()
		peer.session.disconnect_session()
	for _frame in range(6): await process_frame
	for peer: Dictionary in peers: peer.scope.queue_free()
	for _frame in range(4): await process_frame
	print("M1_DONE failed=%d" % (errors.size() if failed_flag or not errors.is_empty() else 0))
	quit(0 if errors.is_empty() else 1)

## Zerlegt Projektion am selben Live-Stand (erster Host-Root, 200 Wiederholungen je Teilschritt); ausserhalb des Messfensters.
func projection_microbench(host_root: Node, team: String) -> Dictionary:
	var projection = load("res://scripts/multiplayer/multiplayer_visible_snapshot_projection.gd").new()
	var contract = load("res://scripts/multiplayer/multiplayer_snapshot_contract.gd").new()
	var raw: Dictionary = host_root.call("_build_raw_multiplayer_tick_state")
	var context: Dictionary = host_root.call("_get_multiplayer_visibility_context", raw, team)
	var n := 200
	var timings := {}
	var t0 := Time.get_ticks_usec()
	for _i in n: host_root.call("_build_raw_multiplayer_tick_state")
	timings["raw_build_us"] = float(Time.get_ticks_usec() - t0) / n
	t0 = Time.get_ticks_usec()
	for _i in n: host_root.call("_get_multiplayer_visibility_context", raw, team)
	timings["visibility_context_us"] = float(Time.get_ticks_usec() - t0) / n
	t0 = Time.get_ticks_usec()
	for _i in n: projection.call("_context", raw, team, context)
	timings["projection_context_validate_us"] = float(Time.get_ticks_usec() - t0) / n
	t0 = Time.get_ticks_usec()
	for _i in n: raw.duplicate(true)
	timings["raw_deep_duplicate_us"] = float(Time.get_ticks_usec() - t0) / n
	var filtered: Dictionary = raw.duplicate(true)
	t0 = Time.get_ticks_usec()
	for _i in n: contract.build_state_snapshot(filtered)
	timings["v1_build_state_snapshot_us"] = float(Time.get_ticks_usec() - t0) / n
	t0 = Time.get_ticks_usec()
	for _i in n: projection.project_state(raw, team, context)
	timings["project_state_total_us"] = float(Time.get_ticks_usec() - t0) / n
	var projected: Dictionary = projection.project_state(raw, team, context)
	t0 = Time.get_ticks_usec()
	for _i in n: var_to_bytes(projected)
	timings["var_to_bytes_us"] = float(Time.get_ticks_usec() - t0) / n
	var bytes: PackedByteArray = var_to_bytes(projected)
	t0 = Time.get_ticks_usec()
	for _i in n: bytes.compress(FileAccess.COMPRESSION_ZSTD)
	timings["zstd_compress_us"] = float(Time.get_ticks_usec() - t0) / n
	for key: String in timings: timings[key] = snappedf(timings[key], 0.1)
	timings["raw_bytes"] = bytes.size()
	timings["raw_dict_entries"] = {"units": Array(raw.units).size(), "keys": raw.size()}
	return timings

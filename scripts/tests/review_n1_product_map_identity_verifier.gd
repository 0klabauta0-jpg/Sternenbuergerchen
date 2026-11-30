extends SceneTree
## N1: Alle angebotenen Produktkarten (SELECTABLE) muessen lokal im Multiplayer
## nutzbar sein. Identitaet installierter Produktkarten ist von der Annahme
## uebertragener Kartendaten (4-MiB-Grenze, Zustimmung, Inhaltspruefung) getrennt.
const SESSION = preload("res://scripts/multiplayer/multiplayer_session.gd")
const WORLD = preload("res://scripts/multiplayer/multiplayer_world_runtime.gd")
const MANIFEST = preload("res://scripts/multiplayer/multiplayer_map_manifest.gd")
const PRODUCT_MAPS = preload("res://scripts/mission/productive_ground_maps.gd")
const PRIMARY := "res://maps/satellite_crash_site.json"
const SECOND := "res://maps/trade_outpost.json"
const PROBE_CACHE := "user://n1_probe_cache"
const IDENTITY_CAP := 64 * 1024 * 1024
var passed := 0
var failed := 0
var peers: Array = []

func _init() -> void:
	# Isolation liefert der Aufrufer (eigenes APPDATA-Profil, siehe Task-Datei).
	call_deferred("_run")

func check(condition: bool, label: String) -> void:
	if condition: passed += 1
	else: failed += 1
	print("PASS " if condition else "FAIL ", label)

func identity_valid(manifest: Dictionary) -> bool:
	var probe: RefCounted = MANIFEST.new()
	if not probe.has_method("verify_identity"): return false
	return bool(Dictionary(probe.call("verify_identity", manifest)).get("valid", false))

func fixture(label: String, team: String) -> Dictionary:
	var scope := Node.new()
	scope.name = label
	root.add_child(scope)
	var api := SceneMultiplayer.new()
	set_multiplayer(api, scope.get_path())
	var session = SESSION.new()
	session.name = "Session"
	scope.add_child(session)
	session.set_lobby_player_setup({"player_name":label, "team_slot":team, "team_play_mode":"coop_versus", "map_path":PRIMARY, "max_players":8})
	var host := Node.new()
	host.name = "MissionHost"
	scope.add_child(host)
	var world = WORLD.new()
	world.name = "MultiplayerWorldRuntime"
	scope.add_child(world)
	world.configure(session, host)
	# Wie MultiplayerLobbyScreen._launch_mission: Host nimmt den Lobbypfad, Client den lokal bekannten Pfad.
	session.mission_start_requested.connect(func(assignments: Dictionary):
		var snap: Dictionary = session.get_session_snapshot()
		var path: String = String(Dictionary(snap.get("lobby_setup", {})).get("map_path", "")) if bool(snap.get("is_host", false)) else String(Dictionary(snap.get("map_transfer", {})).get("local_path", PRIMARY))
		check(world.start_world(assignments, path), label + " startet die Welt ueber das Session-Signal mit grosser Produktkarte"))
	session.mission_assignments_changed.connect(world.update_assignments)
	session.mission_rejoin_peer_block_changed.connect(world.on_peer_block_changed)
	session.session_disconnected.connect(func(_reason: String): world.clear_world())
	var value: Dictionary = {"scope":scope, "api":api, "session":session, "world":world}
	peers.append(value)
	return value

func until(predicate: Callable, seconds: float = 120.0) -> bool:
	var deadline: int = Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < deadline:
		if predicate.call(): return true
		await create_timer(0.05).timeout
	return bool(predicate.call())

func instance(peer: Dictionary, id: String) -> Node:
	return peer.world.get_location_instance(id)

func stop_clock(mission: Node) -> void:
	mission.get_node("SimulationRoot").set_physics_process(false)
	mission.get_node("CombatLoopDriver").set_physics_process(false)

func _run() -> void:
	var started: int = Time.get_ticks_msec()
	_identity_for_all_selectable()
	_negative_cases()
	await _enet_large_maps()
	print("REVIEW_N1_PRODUCT_MAP_IDENTITY passed=%d failed=%d dauer_ms=%d" % [passed, failed, Time.get_ticks_msec() - started])
	quit(0 if failed == 0 else 1)

func _identity_for_all_selectable() -> void:
	var selectable: PackedStringArray = PRODUCT_MAPS.selectable_paths()
	check(selectable.size() == PRODUCT_MAPS.SELECTABLE.size() and selectable.size() == 6, "alle sechs angebotenen Karten sind installiert")
	var big_seen := 0
	for path: String in selectable:
		var label: String = path.get_file()
		var manifest: Dictionary = MANIFEST.build_manifest_for_map(path, "", "Host")
		check(bool(manifest.get("valid", false)), label + ": Host-Manifest der installierten Karte ist gueltig")
		check(String(manifest.get("map_hash", "")) == FileAccess.get_sha256(path) and int(manifest.get("map_size_bytes", 0)) == FileAccess.get_size(path), label + ": Hash und Groesse entsprechen der Datei")
		if int(manifest.get("map_size_bytes", 0)) > MANIFEST.MAX_MAP_BYTES:
			big_seen += 1
			check(not bool(MANIFEST.verify_manifest(manifest).valid), label + ": strenge Transferpruefung lehnt die grosse Karte weiter ab")
		var local: Dictionary = MANIFEST.check_local_map(manifest, [path])
		check(String(local.get("state", "")) == "known" and not bool(local.get("requires_consent", true)) and String(local.get("local_path", "")) == path, label + ": Client erkennt die installierte Karte ohne Download")
		var client = SESSION.new()
		root.add_child(client)
		var evaluated: Dictionary = client.evaluate_client_map_manifest(manifest, [path])
		check(bool(evaluated.get("can_start_client", false)), label + ": Session-Client darf mit lokaler Karte starten")
		client.queue_free()
	check(big_seen == 3, "genau drei Produktkarten liegen ueber der Transfergrenze")

func _negative_cases() -> void:
	var manifest: Dictionary = MANIFEST.build_manifest_for_map(PRIMARY, "", "Host")
	var missing: Dictionary = MANIFEST.build_manifest_for_map("res://maps/gibt_es_nicht.json")
	check(not bool(missing.get("valid", true)) and PackedStringArray(missing.get("errors", [])).has("map_file_missing"), "fehlende Datei: Manifest ungueltig map_file_missing")
	var absent: Dictionary = MANIFEST.check_local_map(manifest, ["res://maps/gibt_es_nicht.json"])
	check(String(absent.get("state", "")) == "too_large_for_transfer" and not bool(absent.get("requires_consent", true)), "grosse Karte ohne lokale Datei: too_large_for_transfer ohne Zustimmungsprompt")
	var small: Dictionary = MANIFEST.build_manifest_for_map("res://maps/polisa_station.json")
	var small_absent: Dictionary = MANIFEST.check_local_map(small, [])
	check(String(small_absent.get("state", "")) == "missing" and bool(small_absent.get("requires_consent", false)), "kleine Karte ohne lokale Datei: missing mit Zustimmung (Transfer erlaubt)")
	var wrong := manifest.duplicate(true)
	wrong.map_hash = "a".repeat(64)
	var wrong_state: Dictionary = MANIFEST.check_local_map(wrong, [PRIMARY])
	check(String(wrong_state.get("state", "")) == "too_large_for_transfer" and not bool(wrong_state.get("requires_consent", true)), "grosse Karte mit abweichendem Hash: abgelehnt ohne Download")
	var wrong_small := small.duplicate(true)
	wrong_small.map_hash = "b".repeat(64)
	var wrong_small_state: Dictionary = MANIFEST.check_local_map(wrong_small, ["res://maps/polisa_station.json"])
	check(String(wrong_small_state.get("state", "")) == "hash_mismatch" and bool(wrong_small_state.get("requires_consent", false)), "kleine Karte mit abweichendem Hash: hash_mismatch mit Zustimmung")
	check(not bool(MANIFEST.build_download_prompt(manifest).get("visible", true)), "grosse Karte: kein Download-Prompt")
	var cache_dir: String = ProjectSettings.globalize_path(PROBE_CACHE)
	var payload: String = FileAccess.get_file_as_string(PRIMARY)
	var rejected: Dictionary = MANIFEST.accept_download(manifest, payload, PROBE_CACHE)
	check(not bool(rejected.get("accepted", true)) and String(rejected.get("state", "")) == "invalid_manifest", "Downloadnutzlast ueber 4 MiB wird mit echtem Manifest abgelehnt")
	var crafted: Dictionary = {"schema_version":1, "format_version":1, "map_id":"huge", "map_name":"Huge", "map_hash":payload.sha256_text(), "map_size_bytes":payload.to_utf8_buffer().size()}
	check(not bool(MANIFEST.accept_download(crafted, payload, PROBE_CACHE).get("accepted", true)), "stimmige grosse Fremdnutzlast wird nicht angenommen")
	check(not bool(MANIFEST.validate_map_json_text(payload).get("valid", true)), "validate_map_json_text bleibt bei 4 MiB begrenzt")
	check(not DirAccess.dir_exists_absolute(cache_dir) and not DirAccess.dir_exists_absolute(ProjectSettings.globalize_path("user://downloaded_maps")), "abgelehnte Downloads schreiben nichts nach user://")
	var absurd := manifest.duplicate(true)
	absurd.map_size_bytes = IDENTITY_CAP + 1
	check(not identity_valid(absurd), "Identitaetsdeckel 64 MiB bleibt bestehen")
	check(identity_valid(manifest), "Identitaetspruefung akzeptiert die grosse installierte Karte")

func _enet_large_maps() -> void:
	var host := fixture("Host", "team_alpha")
	var alpha := fixture("Alpha", "team_bravo")
	check(host.session.start_host(0), "Host startet auf localhost")
	var port: int = host.api.multiplayer_peer.host.get_local_port()
	check(alpha.session.join_session("127.0.0.1", port), "Client verbindet sich lokal")
	var joined: bool = await until(func(): return host.session.get_session_snapshot().connected_count == 2 and alpha.session.get_session_snapshot().connection_state == "joined", 15.0)
	check(joined, "ENet-Handshake abgeschlossen")
	if not joined:
		await _finish()
		return
	host.session.set_host_map_manifest(MANIFEST.build_manifest_for_map(PRIMARY, "", "Host"))
	check(String(Dictionary(host.session.get_session_snapshot().get("map_manifest", {})).get("map_hash", "")) == FileAccess.get_sha256(PRIMARY), "Host haelt das Manifest der grossen Karte (kein verworfenes Manifest)")
	# Das Manifest erreicht den Client mit dem naechsten Host-Snapshot (Bereitschaft), nicht beim Setzen.
	for peer: Dictionary in peers: peer.session.set_local_ready(true)
	check(await until(func(): return String(alpha.session.get_session_snapshot().map_transfer.get("state", "")) == "known", 120.0), "Client erkennt die 25-MB-Primaerkarte lokal ohne Download")
	check(await until(func(): return host.session.can_start_mission(), 30.0), "alle Peers bereit")
	check(host.session.request_start_mission(), "Session startet die Mission mit grosser Karte")
	var context: Dictionary = host.session.get_multiplayer_runtime_context()
	check(not context.is_empty(), "Laufzeitkontext fuer die grosse Karte entsteht")
	var first: String = String(context.get("runtime_token", ""))
	check(await until(func(): return instance(host, first) != null and instance(alpha, first) != null), "Primaer-Mission existiert bei Host und Client")
	if instance(host, first) == null or instance(alpha, first) == null:
		await _finish()
		return
	stop_clock(instance(host, first))
	stop_clock(instance(alpha, first))
	var alpha_id: int = alpha.api.get_unique_id()
	check(await until(func(): return host.world.is_peer_ready(first, alpha_id)), "Primaerort: READY des Clients")
	var assignments: Dictionary = host.session.build_session_assignments()
	check(not PackedStringArray(assignments.peer_fireteams.get(alpha_id, PackedStringArray())).is_empty() and instance(host, first).get_node_or_null("TacticalController") != null, "erster nutzbarer Zustand: Teams zugeteilt, Steuerung vorhanden")
	var opened: Dictionary = host.world.open_location(SECOND)
	check(bool(opened.get("ok", false)), "zusaetzlicher Ort mit grosser Karte wird geoeffnet")
	if not bool(opened.get("ok", false)):
		await _finish()
		return
	var second: String = opened.location_id
	check(await until(func(): return instance(alpha, second) != null and host.world.is_peer_ready(second, alpha_id)), "zusaetzlicher Ort: READY des Clients")
	if instance(host, second) != null: stop_clock(instance(host, second))
	if instance(alpha, second) != null: stop_clock(instance(alpha, second))
	check(host.world.get_location_rows().size() == 2 and instance(host, second) != null, "beide grossen Orte laufen auf dem Host")
	await _finish()

func _finish() -> void:
	for peer: Dictionary in peers:
		peer.world.clear_world()
		peer.session.disconnect_session()
	for _frame in range(6): await process_frame
	for peer: Dictionary in peers: peer.scope.queue_free()
	for _frame in range(4): await process_frame

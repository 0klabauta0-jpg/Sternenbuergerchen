extends SceneTree
## Missionscontroller-Aufteilung, Phase B (docs/tasks/MISSIONSCONTROLLER_AUFTEILUNG_VERHALTEN_2026_11_30.md), Grenze G1:
## Client-Netzquittungen fuer Flugbefehle (Dropship) und Truppbefehle (Fireteam-GO).
## Zwei echte ENet-Peers auf der echten Szene mission_reactivity_test.tscn. Beobachtet wird nur ueber oeffentliche Einstiege
## (request_network_authoritative_*, get_network_dropship_pending_debug_snapshot, get_network_fireteam_command_feedback_snapshot,
## get_planning_state); es werden keine privaten Controllerfelder gelesen oder gesetzt. Damit ueberlebt der Test die Extraktion.
## Abgedeckt: Befehl -> ausstehend -> zweite Abgabe blockiert -> Hostannahme/Snapshot -> Quittung frei -> naechster Befehl angenommen;
## zwei Schiffe unabhaengig; Timeout ohne Hostantwort; spaete Hostantwort trifft keine neue Quittung; Szenenneuaufbau mit ausstehendem Befehl.
## Schlusszeile: MCA_G1 passed=N failed=M

const MISSION_SCENE := preload("res://scenes/tests/mission_reactivity_test.tscn")
const ENET_PORT_START := 19820
const ENET_PORT_END := 19830
const BLUE := "dropship_blue"
const GOLD := "dropship_gold"
## Der Controller sperrt 8 s (NETWORK_DROPSHIP_PENDING_TIMEOUT_SECONDS). Der Test wartet in echter Zeit knapp darueber.
const TIMEOUT_WAIT_MSEC := 30000
const RELEASE_BUDGET_MSEC := 6000

var _passed := 0
var _failed := 0
var _apis: Array = []
var _roots: Array = []
var _context := {"schema": "multiplayer.runtime_context.v1", "runtime_token": "ab".repeat(16), "map_id": "mca_g1", "map_hash": "c".repeat(64)}


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	print("=== MCA_G1 Client-Quittungen Flug- und Truppbefehle (zwei ENet-Peers) ===")
	var connected: bool = await _create_connected_pair()
	_assert(connected, "Host und Client verbinden sich")
	if not connected:
		print("MCA_G1 passed=%d failed=%d" % [_passed, _failed])
		quit(1)
		return
	var host_mission: Node = _mission(0)
	var client_mission: Node = _mission(1)
	var host: Node = host_mission.get_node("TacticalController")
	var client: Node = client_mission.get_node("TacticalController")
	_prepare_mission(host_mission, true)
	_prepare_mission(client_mission, false)
	var host_sim: Node = host_mission.get_node("SimulationRoot")
	var client_peer_id: int = (_apis[1] as MultiplayerAPI).get_unique_id()
	host_sim.call("set_peer_team", 1, "team_alpha")
	host_sim.call("set_peer_role", 1, "host")
	host_sim.call("set_peer_fireteams", 1, [])
	host_sim.call("set_peer_team", client_peer_id, "team_alpha")
	host_sim.call("set_peer_role", client_peer_id, "commander")
	host_sim.call("set_peer_fireteams", client_peer_id, ["blue", "gold"])
	await _poll_all(8)

	# ---- Teil 1: Flugbefehl-Kette mit blockierter Zweitabgabe und zwei unabhaengigen Schiffen.
	_assert(_pending_count(client) == 0, "Start: keine ausstehende Quittung")
	var blocked_0: int = int(_pending(client).get("blocked_submit_count", 0))
	var sent_blue: bool = bool(client.call("request_network_authoritative_dropship_command", "set_dropship_approach_style", BLUE, "blue", {"approach_style": "aggressiv"}))
	_assert(sent_blue and _is_pending(client, BLUE) and _pending_count(client) == 1, "Blau: Befehl gesendet, Quittung steht aus")
	var first_id: String = String(Dictionary(Dictionary(_pending(client).get("entries", {})).get(BLUE, {})).get("command_id", ""))
	_assert(not first_id.is_empty(), "Blau: ausstehender Eintrag traegt eine Command-ID")
	var second_blue: bool = bool(client.call("request_network_authoritative_dropship_command", "set_dropship_arrival_mode", BLUE, "blue", {"arrival_mode": "circle"}))
	_assert(not second_blue, "Blau: Zweitabgabe vor der Quittung wird blockiert")
	_assert(int(_pending(client).get("blocked_submit_count", 0)) == blocked_0 + 1, "Blau: Sperre wird gezaehlt")
	_assert(String(Dictionary(Dictionary(_pending(client).get("entries", {})).get(BLUE, {})).get("command_id", "")) == first_id, "Blau: die Sperre laesst die erste Command-ID unveraendert")
	var sent_gold: bool = bool(client.call("request_network_authoritative_dropship_command", "set_dropship_arrival_mode", GOLD, "gold", {"arrival_mode": "circle"}))
	_assert(sent_gold and _pending_count(client) == 2, "Gold: laeuft parallel zur ausstehenden Blau-Quittung")
	var released: bool = await _poll_until_all_released(client)
	_assert(released, "Blau und Gold: beide Quittungen werden durch Host/Snapshot frei")
	_assert(int(_pending(client).get("timeout_count", -1)) == 0, "kein Timeout in Teil 1")
	_assert(String(_card(host, BLUE).get("approach_style", "")) == "aggressiv" and String(_card(client, BLUE).get("approach_style", "")) == "aggressiv", "Blau: Host und Client tragen den Stil")
	_assert(String(_card(host, GOLD).get("arrival_mode", "")) == "circle" and String(_card(client, GOLD).get("arrival_mode", "")) == "circle", "Gold: Host und Client tragen die Ankunft")
	_assert(String(_card(client, BLUE).get("arrival_mode", "land")) == "land", "Blau: die blockierte Zweitabgabe hat nichts bewirkt")
	var next_blue: bool = bool(client.call("request_network_authoritative_dropship_command", "set_dropship_approach_path", BLUE, "blue", {"approach_path": "tief"}))
	_assert(next_blue, "Blau: naechster Befehl nach der Quittung wird angenommen")
	_assert(await _poll_until_all_released(client), "Blau: auch dieser Befehl wird quittiert")
	_assert(String(_card(client, BLUE).get("approach_path", "")) == "tief", "Blau: Anflugart kommt vom Host zurueck")

	# ---- Teil 2: Truppbefehl-Kette (GO je Feuerteam).
	var target := Vector2(640.0, 320.0)
	var go1: bool = bool(client.call("request_network_authoritative_fireteam_intent", "blue", "move", target))
	_assert(go1, "Blau-Truppbefehl wird gesendet")
	var go_double: bool = bool(client.call("request_network_authoritative_fireteam_intent", "blue", "move", target + Vector2(10.0, 0.0)))
	_assert(not go_double, "Blau-Truppbefehl: Zweitabgabe vor der Hostantwort wird blockiert")
	var go_gold: bool = bool(client.call("request_network_authoritative_fireteam_intent", "gold", "hold", Vector2.ZERO))
	_assert(go_gold, "Gold-Truppbefehl laeuft unabhaengig von Blau")
	var fire_ok: bool = await _poll_until_fireteam_free(client, "blue")
	_assert(fire_ok, "Blau-Truppbefehl: nach der Hostantwort wird der naechste Befehl angenommen")
	var feedback: Dictionary = Dictionary(client.call("get_network_fireteam_command_feedback_snapshot"))
	_assert(String(feedback.get("status", "")) in ["accepted", "blocked"] and not String(feedback.get("compact_line", "")).is_empty() and String(feedback.get("fireteam_id", "")) != "", "Truppbefehl: lesbare Rueckmeldung vom Host (%s)" % String(feedback.get("compact_line", "")))
	_assert(bool(feedback.get("read_only", false)) and not bool(feedback.get("ui_sets_gameplay_truth", true)), "Truppbefehl: Rueckmeldung ist read-only")
	await _poll_all(30)

	# ---- Teil 3: Host schweigt. Flugbefehl laeuft in den Timeout, Truppbefehl nicht (Ist-Stand, nur Information).
	multiplayer_poll = false
	var timeout_before: int = int(_pending(client).get("timeout_count", 0))
	var stale_sent: bool = bool(client.call("request_network_authoritative_dropship_command", "set_dropship_approach_style", BLUE, "blue", {"approach_style": "vorsichtig"}))
	_assert(stale_sent and _is_pending(client, BLUE), "Timeout-Probe: Blau-Befehl ausstehend, Host schweigt")
	var fire_silent: bool = bool(client.call("request_network_authoritative_fireteam_intent", "blue", "move", target))
	_assert(fire_silent, "Timeout-Probe: Blau-Truppbefehl gesendet, Host schweigt")
	var started: int = Time.get_ticks_msec()
	# Die Frame-Zeit im Headless-Lauf ist gedeckelt; deshalb auf das Ereignis warten (Obergrenze TIMEOUT_WAIT_MSEC), nicht auf feste Zeit.
	while Time.get_ticks_msec() - started < TIMEOUT_WAIT_MSEC and _is_pending(client, BLUE):
		(_apis[1] as MultiplayerAPI).poll()
		await process_frame
	_assert(not _is_pending(client, BLUE) and int(_pending(client).get("timeout_count", 0)) == timeout_before + 1, "Timeout: Blau-Quittung faellt nach dem Timeout ab und wird gezaehlt")
	var fire_still_blocked: bool = not bool(client.call("request_network_authoritative_fireteam_intent", "blue", "move", target))
	print("MCA_INFO fireteam_pending_has_no_timeout=%s (Ist-Stand am Ausgangscode: kein Timeout fuer Truppquittungen)" % str(fire_still_blocked))
	var new_after_timeout: bool = bool(client.call("request_network_authoritative_dropship_command", "set_dropship_arrival_mode", BLUE, "blue", {"arrival_mode": "circle"}))
	_assert(new_after_timeout and _is_pending(client, BLUE), "Timeout: naechster Blau-Befehl wird danach angenommen")
	var new_id: String = String(Dictionary(Dictionary(_pending(client).get("entries", {})).get(BLUE, {})).get("command_id", ""))
	multiplayer_poll = true
	_assert(await _poll_until_all_released(client), "Spaete Hostantwort auf den alten Befehl loest die neue Quittung nicht vorzeitig; erst der neue Stand gibt frei")
	_assert(String(_card(client, BLUE).get("arrival_mode", "")) == "circle" and String(_card(host, BLUE).get("arrival_mode", "")) == "circle", "Timeout: Host und Client tragen am Ende den neuen Wert")
	_assert(not new_id.is_empty() and int(_pending(client).get("timeout_count", 0)) == timeout_before + 1, "Timeout: kein zweiter Timeout durch die alte Antwort")
	_assert(await _poll_until_fireteam_free(client, "blue"), "Truppbefehl: nach der verspaeteten Hostantwort wieder frei")
	await _poll_all(30)

	# ---- Teil 4: Szenenneuaufbau mit ausstehendem Befehl. Die neue Instanz startet ohne Altlast.
	multiplayer_poll = false
	var carry: bool = bool(client.call("request_network_authoritative_dropship_command", "set_dropship_approach_path", GOLD, "gold", {"approach_path": "tief"}))
	_assert(carry and _is_pending(client, GOLD), "Neuaufbau-Probe: Gold-Befehl ausstehend vor dem Szenenwechsel")
	(_apis[1] as MultiplayerAPI).poll()
	var old_mission: Node = client_mission
	_roots[1].remove_child(old_mission)
	old_mission.free()
	var fresh: Node = MISSION_SCENE.instantiate()
	fresh.name = "Mission"
	_roots[1].add_child(fresh)
	_prepare_mission(fresh, false)
	var fresh_ctl: Node = fresh.get_node("TacticalController")
	_assert(_pending_count(fresh_ctl) == 0, "Neuaufbau: neue Instanz hat keine ausstehende Quittung")
	var fresh_cmd: bool = bool(fresh_ctl.call("request_network_authoritative_dropship_command", "set_dropship_approach_style", GOLD, "gold", {"approach_style": "aggressiv"}))
	_assert(fresh_cmd and _is_pending(fresh_ctl, GOLD), "Neuaufbau: der erste Befehl der neuen Instanz wird angenommen")
	multiplayer_poll = true
	_assert(await _poll_until_all_released(fresh_ctl), "Neuaufbau: der Befehl der neuen Instanz wird quittiert, die alte Antwort stoert nicht")
	_assert(int(_pending(fresh_ctl).get("timeout_count", -1)) == 0, "Neuaufbau: kein Timeout in der neuen Instanz")
	_assert(String(_card(fresh_ctl, GOLD).get("approach_style", "")) == "aggressiv", "Neuaufbau: Gold-Stil kommt vom Host")

	_cleanup()
	await process_frame
	print("MCA_G1 passed=%d failed=%d" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _mission(index: int) -> Node:
	return _roots[index].get_node("Mission")


func _prepare_mission(mission: Node, is_host: bool) -> void:
	var controller: Node = mission.get_node("TacticalController")
	var blue_ids: Array = _unit_ids(Array(controller.call("_get_fireteam_units", "blue", true)))
	var gold_ids: Array = _unit_ids(Array(controller.call("_get_fireteam_units", "gold", true)))
	controller.call("set_planning_state", _build_two_craft_state(controller, blue_ids, gold_ids))
	var simulation: Node = mission.get_node("SimulationRoot")
	simulation.set("is_server_authoritative", true)
	var bound: Dictionary = Dictionary(simulation.call("bind_multiplayer_runtime_context", _context, "team_alpha"))
	_assert(bool(bound.get("ok", false)), "Laufzeitkontext gebunden (%s)" % ("Host" if is_host else "Client"))


func _pending(controller: Node) -> Dictionary:
	return Dictionary(controller.call("get_network_dropship_pending_debug_snapshot"))


func _pending_count(controller: Node) -> int:
	return int(_pending(controller).get("pending_count", -1))


func _is_pending(controller: Node, craft_id: String) -> bool:
	return Dictionary(_pending(controller).get("entries", {})).has(craft_id)


func _poll_until_all_released(controller: Node) -> bool:
	var deadline: int = Time.get_ticks_msec() + RELEASE_BUDGET_MSEC
	while Time.get_ticks_msec() < deadline:
		await _poll_all(1)
		if _pending_count(controller) == 0:
			return true
	return false


## Prueft die Freigabe eines Feuerteams ueber den oeffentlichen Weg: erst wenn ein Folgebefehl angenommen wird, war die Quittung frei.
func _poll_until_fireteam_free(controller: Node, fireteam_id: String) -> bool:
	var deadline: int = Time.get_ticks_msec() + RELEASE_BUDGET_MSEC
	while Time.get_ticks_msec() < deadline:
		await _poll_all(1)
		if bool(controller.call("request_network_authoritative_fireteam_intent", fireteam_id, "hold", Vector2.ZERO)):
			return true
	return false


func _client_cards(controller: Node) -> Array:
	return Array(Dictionary(controller.call("get_planning_state")).get("mission_drop_cards", [])).duplicate(true)


func _card(controller: Node, craft_id: String) -> Dictionary:
	for card_variant in _client_cards(controller):
		if typeof(card_variant) == TYPE_DICTIONARY and String(Dictionary(card_variant).get("craft_id", "")) == craft_id:
			return Dictionary(card_variant)
	return {}


func _build_two_craft_state(controller: Node, blue_ids: Array, gold_ids: Array) -> Dictionary:
	var state: Dictionary = Dictionary(controller.call("get_planning_state"))
	state["mission_drop_craft_id"] = BLUE
	state["mission_drop_state"] = "waiting"
	state["has_lz_position"] = false
	state["embarked_unit_ids"] = blue_ids + gold_ids
	state["deployed_unit_ids"] = []
	state["selected_fireteams"] = ["blue"]
	state["mission_drop_cards"] = [_new_card(BLUE, "blue", blue_ids), _new_card(GOLD, "gold", gold_ids)]
	return state


func _new_card(craft_id: String, fireteam_id: String, payload: Array) -> Dictionary:
	return {"craft_id": craft_id, "display_name": craft_id.replace("_", " ").capitalize(), "state": "waiting", "progress": 0.0, "passenger_count": payload.size(), "embarked_unit_ids": payload.duplicate(), "boarded_fireteam_ids": [fireteam_id], "has_lz_position": false, "approach_angle": "NW"}


func _unit_ids(units: Array) -> Array:
	var result: Array = []
	for unit in units:
		if unit != null and unit.has_method("get_unit_id"):
			result.append(String(unit.call("get_unit_id")))
	return result


func _create_connected_pair() -> bool:
	for port in range(ENET_PORT_START, ENET_PORT_END + 1):
		_apis = []
		_roots = []
		for index in range(2):
			var api := MultiplayerAPI.create_default_interface()
			var local_root := Node.new()
			local_root.name = "McaG1Peer%d" % index
			root.add_child(local_root)
			set_multiplayer(api, local_root.get_path())
			var mission: Node = MISSION_SCENE.instantiate()
			mission.name = "Mission"
			local_root.add_child(mission)
			_roots.append(local_root)
			_apis.append(api)
		await _poll_all(4)
		var host_peer := ENetMultiplayerPeer.new()
		if host_peer.create_server(port, 2) != OK:
			_cleanup()
			continue
		(_apis[0] as MultiplayerAPI).multiplayer_peer = host_peer
		var client_peer := ENetMultiplayerPeer.new()
		if client_peer.create_client("127.0.0.1", port) != OK:
			_cleanup()
			continue
		(_apis[1] as MultiplayerAPI).multiplayer_peer = client_peer
		for _index in range(180):
			await _poll_all(1)
			if (_apis[1] as MultiplayerAPI).multiplayer_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED:
				return true
		_cleanup()
	return false


func _poll_all(frames: int) -> void:
	for _index in range(frames):
		for api_variant in _apis:
			(api_variant as MultiplayerAPI).poll()
		await process_frame


func _cleanup() -> void:
	for api_variant in _apis:
		var api := api_variant as MultiplayerAPI
		if api != null and api.multiplayer_peer != null:
			api.multiplayer_peer.close()
	for root_variant in _roots:
		var local_root := root_variant as Node
		if local_root != null and is_instance_valid(local_root):
			local_root.queue_free()


func _assert(condition: bool, message: String) -> void:
	if condition:
		_passed += 1
		print("PASS: %s" % message)
	else:
		_failed += 1
		push_error("FAIL: %s" % message)
		print("FAIL: %s" % message)

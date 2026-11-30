extends SceneTree
## RF-N2 (docs/tasks/RF_N2_FLUGBEFEHLE_2026_11_30.md): Flugbefehle vollstaendig replizieren und quittieren.
## Zwei echte Peers ueber lokales ENet. Der Client stellt je Schiffskarte Anflugstil, Anflugart und Ankunft auf einen
## zulaessigen Nichtstandardwert. Geprueft werden der Hostzustand, der beim Client empfangene Wert, die Freigabe der
## ausstehenden Quittung innerhalb des bestehenden Timeouts und der unmittelbar folgende gueltige Schiffsbefehl.
## Gegenprobe: ein fremdes Schiff und eine veraltete Antwort loesen die Quittung nicht aus.
## Hostautoritaet: der Client schreibt keine Karte; die Werte kommen nur aus dem Snapshot des Hosts.

const MISSION_SCENE := preload("res://scenes/tests/mission_reactivity_test.tscn")
const ENET_PORT_START := 19790
const ENET_PORT_END := 19800
const BLUE := "dropship_blue"
const GOLD := "dropship_gold"
## Obergrenze fuer das Eintreffen des passenden Snapshots in echter Zeit; der Controller sperrt 8 s (NETWORK_DROPSHIP_PENDING_TIMEOUT_SECONDS).
const ACK_BUDGET_MSEC := 6000
const COMMANDS := [
	{"type": "set_dropship_approach_style", "field": "approach_style", "value": "aggressiv", "default": "normal"},
	{"type": "set_dropship_approach_path", "field": "approach_path", "value": "tief", "default": "normal"},
	{"type": "set_dropship_arrival_mode", "field": "arrival_mode", "value": "circle", "default": "land"},
]

var _passed := 0
var _failed := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	print("=== RF_N2 Flugbefehle: Replikation und Quittung (zwei ENet-Peers) ===")
	var fixture: Dictionary = await _create_connected_pair()
	_assert(bool(fixture.get("connected", false)), "Host und Client verbinden sich")
	if not bool(fixture.get("connected", false)):
		quit(1)
		return
	var apis: Array = fixture["apis"]
	var missions: Array = fixture["missions"]
	var host_controller: Node = (missions[0] as Node).get_node("TacticalController")
	var client_controller: Node = (missions[1] as Node).get_node("TacticalController")
	var host_simulation: Node = (missions[0] as Node).get_node("SimulationRoot")
	var client_simulation: Node = (missions[1] as Node).get_node("SimulationRoot")
	var client_peer_id: int = (apis[1] as MultiplayerAPI).get_unique_id()
	for mission_variant in missions:
		var controller: Node = (mission_variant as Node).get_node("TacticalController")
		var blue_ids: Array = _unit_ids(Array(controller.call("_get_fireteam_units", "blue", true)))
		var gold_ids: Array = _unit_ids(Array(controller.call("_get_fireteam_units", "gold", true)))
		controller.call("set_planning_state", _build_two_craft_state(controller, blue_ids, gold_ids))
	host_controller.call("_refresh_world_overlays")
	host_simulation.set("is_server_authoritative", true)
	client_simulation.set("is_server_authoritative", true)
	host_simulation.call("set_peer_team", 1, "team_alpha")
	host_simulation.call("set_peer_role", 1, "host")
	host_simulation.call("set_peer_fireteams", 1, [])
	host_simulation.call("set_peer_team", client_peer_id, "team_alpha")
	host_simulation.call("set_peer_role", client_peer_id, "commander")
	host_simulation.call("set_peer_fireteams", client_peer_id, ["blue", "gold"])
	# Hex-Karten verlangen auf beiden Seiten denselben Laufzeitkontext; ohne ihn sendet der Client keinen Befehl und der Host
	# projiziert keine Teamansicht. Damit laeuft der Weg ueber die echte Teamprojektion.
	var context := {"schema": "multiplayer.runtime_context.v1", "runtime_token": "ab".repeat(16), "map_id": "flight_ack", "map_hash": "c".repeat(64)}
	for simulation in [host_simulation, client_simulation]:
		var bound: Dictionary = Dictionary((simulation as Node).call("bind_multiplayer_runtime_context", context, "team_alpha"))
		_assert(bool(bound.get("ok", false)), "Laufzeitkontext gebunden")
	await _poll_all(apis, 8)

	# ---- Ausgangslage: die Blau-Karte steht auf den Standardwerten.
	for command in COMMANDS:
		_assert(String(_card(host_controller, BLUE).get(command.field, command.default)) == command.default, "Host Blau: %s steht anfangs auf %s" % [command.field, command.default])

	# ---- Teil 1: jeder der drei Befehle, nacheinander, ohne Wartepause dazwischen.
	var blocked_before: int = int(_pending_debug(client_controller).get("blocked_submit_count", 0))
	for command in COMMANDS:
		var label: String = "%s=%s" % [command.field, command.value]
		var payload: Dictionary = {command.field: command.value}
		var sent: bool = bool(client_controller.call("request_network_authoritative_dropship_command", command.type, BLUE, "blue", payload))
		_assert(sent, "Client: naechster gueltiger Schiffsbefehl %s wird angenommen (nicht gesperrt)" % label)
		var started_msec: int = Time.get_ticks_msec()
		var released: bool = await _poll_until_released(apis, client_controller, BLUE)
		var elapsed_msec: int = Time.get_ticks_msec() - started_msec
		var pending_info: Dictionary = _pending_debug(client_controller)
		_assert(released, "Client: Quittung fuer %s wird freigegeben (nach %d ms)" % [label, elapsed_msec])
		_assert(elapsed_msec < ACK_BUDGET_MSEC and int(pending_info.get("timeout_count", -1)) == 0, "Client: Freigabe vor dem Timeout, kein HOST TIMEOUT fuer %s" % label)
		_assert(String(_card(host_controller, BLUE).get(command.field, "")) == command.value, "Host: Zustand der Blau-Karte %s" % label)
		_assert(String(_card(client_controller, BLUE).get(command.field, "")) == command.value, "Client: empfangener Wert der Blau-Karte %s" % label)
		_assert(String(_card(client_controller, GOLD).get(command.field, command.default)) == command.default, "Gold-Karte bleibt bei %s unveraendert" % command.field)
		var feedback: Dictionary = Dictionary(Dictionary(client_controller.get("_network_dropship_feedback_by_craft")).get(BLUE, {}))
		_assert(String(feedback.get("compact_line", "")).contains("HOST OK"), "Client: Rueckmeldung HOST OK fuer %s (%s)" % [label, String(feedback.get("compact_line", ""))])
	_assert(int(_pending_debug(client_controller).get("blocked_submit_count", 0)) == blocked_before, "Client: waehrend der drei Befehle wurde kein Befehl gesperrt")

	# ---- Teil 2: derselbe Wert nochmals (der Host aendert nichts). Kein 8-s-Stau.
	var again: bool = bool(client_controller.call("request_network_authoritative_dropship_command", "set_dropship_approach_style", BLUE, "blue", {"approach_style": "aggressiv"}))
	_assert(again, "Client: Wiederholung desselben Werts wird gesendet")
	var again_released: bool = await _poll_until_released(apis, client_controller, BLUE)
	_assert(again_released, "Client: Quittung fuer einen unveraenderten Wert wird freigegeben")

	# ---- Teil 3: Gegenprobe fremdes Schiff und veraltete Antwort. Der Host wird nicht gepollt, bis die Probe fertig ist.
	# Der SceneTree pollt auch eigene MultiplayerAPIs; fuer die Probe schweigt der Host, bis das wieder eingeschaltet wird.
	multiplayer_poll = false
	var probe_sent: bool = bool(client_controller.call("request_network_authoritative_dropship_command", "set_dropship_approach_style", BLUE, "blue", {"approach_style": "vorsichtig"}))
	_assert(probe_sent, "Gegenprobe: Blau-Befehl vorsichtig gesendet")
	await _poll_client_only(apis[1], 6)
	var pending_entry: Dictionary = Dictionary(Dictionary(_pending_debug(client_controller).get("entries", {})).get(BLUE, {}))
	var pending_command_id: String = String(pending_entry.get("command_id", ""))
	_assert(not pending_command_id.is_empty(), "Gegenprobe: Blau haelt eine ausstehende Quittung")
	# (a) Snapshot, in dem nur das fremde Schiff den erwarteten Wert traegt.
	var foreign: Array = _client_cards(client_controller)
	_set_card_value(foreign, GOLD, "approach_style", "vorsichtig")
	client_controller.call("apply_authoritative_mission_dropship_snapshot", {"mission_drop_cards": foreign, "embarked_unit_ids": [], "deployed_unit_ids": []})
	_assert(_is_pending(client_controller, BLUE), "Fremdes Schiff mit dem erwarteten Wert loest die Blau-Quittung nicht aus")
	# (b) veralteter Snapshot: Blau traegt noch den alten Wert.
	var stale: Array = _client_cards(client_controller)
	_set_card_value(stale, BLUE, "approach_style", "aggressiv")
	client_controller.call("apply_authoritative_mission_dropship_snapshot", {"mission_drop_cards": stale, "embarked_unit_ids": [], "deployed_unit_ids": []})
	_assert(_is_pending(client_controller, BLUE), "Veralteter Snapshot (alter Wert) loest die Blau-Quittung nicht aus")
	# (c) veraltete Antwort: andere Command-ID, und eine Antwort fuer das fremde Schiff mit der Blau-ID.
	var stale_result := {"source_context": "mission_dropship_ui", "accepted": true, "command_type": "set_dropship_approach_style", "craft_id": BLUE, "command_id": "dropship:%d:0:%s:set_dropship_approach_style" % [client_peer_id, BLUE]}
	client_controller.call("_on_network_command_result_received", stale_result)
	var after_stale: Dictionary = Dictionary(Dictionary(_pending_debug(client_controller).get("entries", {})).get(BLUE, {}))
	_assert(String(after_stale.get("command_id", "")) == pending_command_id and String(after_stale.get("phase", "")) == "request_sent", "Antwort mit veralteter Command-ID aendert die ausstehende Blau-Quittung nicht")
	client_controller.call("_on_network_command_result_received", stale_result.merged({"craft_id": GOLD, "command_id": pending_command_id}, true))
	var after_foreign: Dictionary = Dictionary(Dictionary(_pending_debug(client_controller).get("entries", {})).get(BLUE, {}))
	_assert(_is_pending(client_controller, BLUE) and String(after_foreign.get("phase", "")) == "request_sent", "Antwort fuer das fremde Schiff beruehrt die Blau-Quittung nicht")
	# Die eingespielten Probewerte zuruecknehmen, dann antwortet der echte Host. Fehlt dem Host-Snapshot ein optionales Feld,
	# bleibt der lokale Wert stehen; deshalb setzt die Probe den fremden Wert selbst wieder auf den Standard.
	var restore: Array = _client_cards(client_controller)
	_set_card_value(restore, GOLD, "approach_style", "normal")
	_set_card_value(restore, BLUE, "approach_style", "aggressiv")
	client_controller.call("apply_authoritative_mission_dropship_snapshot", {"mission_drop_cards": restore, "embarked_unit_ids": [], "deployed_unit_ids": []})
	multiplayer_poll = true
	var final_released: bool = await _poll_until_released(apis, client_controller, BLUE)
	_assert(final_released, "Gegenprobe: erst die echte Hostantwort gibt Blau frei")
	_assert(String(_card(host_controller, BLUE).get("approach_style", "")) == "vorsichtig" and String(_card(client_controller, BLUE).get("approach_style", "")) == "vorsichtig", "Gegenprobe: Host und Client zeigen am Ende vorsichtig")
	_assert(String(_card(host_controller, GOLD).get("approach_style", "normal")) == "normal" and String(_card(client_controller, GOLD).get("approach_style", "normal")) == "normal", "Gegenprobe: Gold steht nach der echten Antwort wieder auf normal")

	_cleanup(fixture)
	await process_frame
	print("=== RESULTS: %d passed, %d failed ===" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _poll_until_released(apis: Array, controller: Node, craft_id: String) -> bool:
	var deadline: int = Time.get_ticks_msec() + ACK_BUDGET_MSEC
	while Time.get_ticks_msec() < deadline:
		await _poll_all(apis, 1)
		if not _is_pending(controller, craft_id):
			return true
	return false


func _poll_client_only(api: MultiplayerAPI, frames: int) -> void:
	for _index in range(frames):
		api.poll()
		await process_frame


func _is_pending(controller: Node, craft_id: String) -> bool:
	return Dictionary(_pending_debug(controller).get("entries", {})).has(craft_id)


func _pending_debug(controller: Node) -> Dictionary:
	return Dictionary(controller.call("get_network_dropship_pending_debug_snapshot"))


func _client_cards(controller: Node) -> Array:
	return Array(Dictionary(controller.call("get_planning_state")).get("mission_drop_cards", [])).duplicate(true)


func _set_card_value(cards: Array, craft_id: String, key: String, value: String) -> void:
	for index in range(cards.size()):
		if String(Dictionary(cards[index]).get("craft_id", "")) == craft_id:
			var card: Dictionary = Dictionary(cards[index])
			card[key] = value
			cards[index] = card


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


func _create_connected_pair() -> Dictionary:
	for port in range(ENET_PORT_START, ENET_PORT_END + 1):
		var roots: Array = []
		var apis: Array = []
		var missions: Array = []
		for index in range(2):
			var api := MultiplayerAPI.create_default_interface()
			var local_root := Node.new()
			local_root.name = "FlightAckPeer%d" % index
			root.add_child(local_root)
			set_multiplayer(api, local_root.get_path())
			var mission: Node = MISSION_SCENE.instantiate()
			mission.name = "Mission"
			local_root.add_child(mission)
			roots.append(local_root)
			apis.append(api)
			missions.append(mission)
		await _poll_all(apis, 4)
		var host_peer := ENetMultiplayerPeer.new()
		if host_peer.create_server(port, 2) != OK:
			_cleanup({"roots": roots, "apis": apis})
			continue
		(apis[0] as MultiplayerAPI).multiplayer_peer = host_peer
		var client_peer := ENetMultiplayerPeer.new()
		if client_peer.create_client("127.0.0.1", port) != OK:
			_cleanup({"roots": roots, "apis": apis})
			continue
		(apis[1] as MultiplayerAPI).multiplayer_peer = client_peer
		for _index in range(180):
			await _poll_all(apis, 1)
			if (apis[1] as MultiplayerAPI).multiplayer_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED:
				return {"connected": true, "roots": roots, "apis": apis, "missions": missions}
		_cleanup({"roots": roots, "apis": apis})
	return {"connected": false}


func _poll_all(apis: Array, frames: int) -> void:
	for _index in range(frames):
		for api_variant in apis:
			(api_variant as MultiplayerAPI).poll()
		await process_frame


func _cleanup(fixture: Dictionary) -> void:
	for api_variant in Array(fixture.get("apis", [])):
		var api := api_variant as MultiplayerAPI
		if api != null and api.multiplayer_peer != null:
			api.multiplayer_peer.close()
	for root_variant in Array(fixture.get("roots", [])):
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

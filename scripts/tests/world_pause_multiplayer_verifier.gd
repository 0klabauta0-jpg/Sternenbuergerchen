## Manuelle Pause im Mehrspieler (docs/tasks/MANUELLE_PAUSE_2026_12_01.md): echtes localhost-ENet in einem Prozess, je Seite ein
## eigener SceneMultiplayer-Bereich mit dem Produktionsbesitzer WorldPause. Prueft: nur der Host pausiert, Client-Anfragen werden
## vom Host abgelehnt, Clients bekommen Pause und Namen angezeigt, ein spaeter verbundener Client erhaelt die laufende Pause.
extends SceneTree

const WORLD_PAUSE_SCRIPT := preload("res://scripts/core/world_pause_runtime.gd")

var passed := 0
var failed := 0


func _init() -> void:
	call_deferred("_run")


func check(value: bool, label: String) -> void:
	if value:
		passed += 1
		print("PASS: ", label)
	else:
		failed += 1
		print("FAIL: ", label)


func fixture(label: String, api: SceneMultiplayer) -> Node:
	var scope := Node.new()
	scope.name = label
	root.add_child(scope)
	set_multiplayer(api, scope.get_path())
	var pause: Node = WORLD_PAUSE_SCRIPT.new()
	pause.name = "WorldPause"
	pause.set("drives_scene_tree", false)
	scope.add_child(pause)
	return pause


func wait_until(condition: Callable, timeout_msec: int = 3000) -> bool:
	var deadline := Time.get_ticks_msec() + timeout_msec
	while not bool(condition.call()) and Time.get_ticks_msec() < deadline:
		await create_timer(0.01).timeout
	return bool(condition.call())


func connect_client(server: ENetMultiplayerPeer, host_api: SceneMultiplayer, label: String) -> Dictionary:
	var peer := ENetMultiplayerPeer.new()
	check(peer.create_client("127.0.0.1", server.host.get_local_port()) == OK, "%s: localhost client starts" % label)
	var api := SceneMultiplayer.new()
	api.multiplayer_peer = peer
	var pause := fixture(label, api)
	var expected_peers := host_api.get_peers().size() + 1
	var connected: bool = await wait_until(func(): return peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED and host_api.get_peers().size() >= expected_peers)
	check(connected, "%s: actual ENet handshake" % label)
	return {"peer": peer, "api": api, "pause": pause}


func _run() -> void:
	var context := Node.new()
	context.name = "WorldPauseTestContext"
	context.add_to_group(WORLD_PAUSE_SCRIPT.GROUP_CONTEXT)
	root.add_child(context)
	var server := ENetMultiplayerPeer.new()
	check(server.create_server(0, 4) == OK, "localhost host starts")
	var host_api := SceneMultiplayer.new()
	host_api.multiplayer_peer = server
	var host: Node = fixture("Host", host_api)
	host.call("set_local_player_name", "Kapitaenin Host")
	var first := await connect_client(server, host_api, "ClientA")
	var client: Node = first.pause
	check(bool(host.call("can_local_toggle")), "host may toggle the pause")
	check(not bool(client.call("can_local_toggle")), "client may not toggle the pause")

	# Client fragt an: lokal sofort abgelehnt, beim Host gezaehlt abgelehnt, Antwort kommt zurueck; niemand ist pausiert.
	var rejected_reasons: Array = []
	client.connect("pause_request_rejected", func(reason: String): rejected_reasons.append(reason))
	var client_result: Dictionary = client.call("request_set_paused", true, "test")
	check(not bool(client_result.get("ok", true)) and String(client_result.get("reason", "")) == WORLD_PAUSE_SCRIPT.REASON_HOST_ONLY, "client request returns host_only")
	var host_rejected: bool = await wait_until(func(): return int(host.call("get_debug_snapshot").get("rejected_client_requests", 0)) == 1)
	check(host_rejected, "host rejects and counts the client request")
	var reply_arrived: bool = await wait_until(func(): return rejected_reasons.size() >= 2)
	check(reply_arrived and rejected_reasons.count(WORLD_PAUSE_SCRIPT.REASON_HOST_ONLY) == 2, "client receives the host rejection over the network")
	check(not bool(host.call("is_manually_paused")) and not bool(client.call("is_manually_paused")), "client request paused nobody")
	# Auch der Umweg ueber den Taster: Client-Taste fuehrt zur selben Ablehnung.
	client.call("request_toggle", "key")
	var second_reject: bool = await wait_until(func(): return int(host.call("get_debug_snapshot").get("rejected_client_requests", 0)) == 2)
	check(second_reject and not bool(host.call("is_manually_paused")), "client toggle key is rejected too")

	# Host pausiert: der Client bekommt Stand und Namen.
	var host_result: Dictionary = host.call("request_set_paused", true, "test")
	check(bool(host_result.get("ok", false)) and bool(host.call("is_manually_paused")), "host pauses")
	var client_paused: bool = await wait_until(func(): return bool(client.call("is_manually_paused")))
	check(client_paused, "client receives the pause state")
	var client_state: Dictionary = client.call("get_state")
	check(String(client_state.get("paused_by_name", "")) == "Kapitaenin Host", "client sees who paused")
	var indicator: Node = client.get_node("WorldPauseIndicator")
	indicator.call("_refresh")
	var indicator_snapshot: Dictionary = indicator.call("get_indicator_snapshot")
	check(bool(indicator_snapshot.get("banner_visible", false)) and String(indicator_snapshot.get("banner_text", "")).contains("Kapitaenin Host"), "client banner shows PAUSE and the host name")
	check(bool(indicator_snapshot.get("button_disabled", false)), "client pause button is disabled")

	# Waehrend der Pause: Client kann nicht fortsetzen.
	client.call("request_set_paused", false, "test")
	var third_reject: bool = await wait_until(func(): return int(host.call("get_debug_snapshot").get("rejected_client_requests", 0)) == 3)
	check(third_reject and bool(host.call("is_manually_paused")), "client cannot resume a host pause")

	# Spaeter verbundener Client erhaelt die laufende Pause beim Verbinden.
	var late := await connect_client(server, host_api, "ClientB")
	var late_paused: bool = await wait_until(func(): return bool(late.pause.call("is_manually_paused")))
	check(late_paused and String(late.pause.call("get_state").get("paused_by_name", "")) == "Kapitaenin Host", "late joining client receives the running pause")

	# Host setzt fort: alle Clients laufen wieder.
	host.call("request_set_paused", false, "test")
	var all_resumed: bool = await wait_until(func(): return not bool(client.call("is_manually_paused")) and not bool(late.pause.call("is_manually_paused")))
	check(all_resumed, "host resume reaches every client")
	indicator.call("_refresh")
	check(not bool(indicator.call("get_indicator_snapshot").get("banner_visible", true)), "client banner hides after resume")

	server.close()
	(first.peer as ENetMultiplayerPeer).close()
	(late.peer as ENetMultiplayerPeer).close()
	for label in ["Host", "ClientA", "ClientB"]:
		root.get_node(label).free()
	context.free()
	await process_frame
	print("WORLD_PAUSE_MULTIPLAYER passed=%d failed=%d" % [passed, failed])
	quit(0 if failed == 0 else 1)

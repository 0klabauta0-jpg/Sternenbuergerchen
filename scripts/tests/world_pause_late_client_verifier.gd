## Review KE3 / Restpunkt C2 (docs/tasks/KE_KERNLAUFZEIT_2026_12_05.md): Ein Client, der waehrend einer Host-Pause noch ohne
## Spielwelt ist (Ladebild, Szenenwechsel), behaelt den Host-Stand und haelt seinen Baum an, sobald die Spielwelt da ist.
## Echtes localhost-ENet in einem Prozess; nur der Client schaltet den Baum (der Host-Bereich ist ein Gegenueber ohne Baum).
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


func fixture(label: String, api: SceneMultiplayer, drives_tree: bool) -> Node:
	var scope := Node.new()
	scope.name = label
	root.add_child(scope)
	set_multiplayer(api, scope.get_path())
	var pause: Node = WORLD_PAUSE_SCRIPT.new()
	pause.name = "WorldPause"
	pause.set("drives_scene_tree", drives_tree)
	scope.add_child(pause)
	return pause


func wait_until(condition: Callable, timeout_msec: int = 3000) -> bool:
	var deadline := Time.get_ticks_msec() + timeout_msec
	while not bool(condition.call()) and Time.get_ticks_msec() < deadline:
		await create_timer(0.01).timeout
	return bool(condition.call())


func frames(count: int) -> void:
	for i in range(count):
		await process_frame


func _make_context() -> Node:
	var context := Node.new()
	context.name = "LateClientWorld"
	context.add_to_group(WORLD_PAUSE_SCRIPT.GROUP_CONTEXT)
	root.add_child(context)
	return context


func _run() -> void:
	var server := ENetMultiplayerPeer.new()
	check(server.create_server(0, 4) == OK, "localhost host starts")
	var host_api := SceneMultiplayer.new()
	host_api.multiplayer_peer = server
	var host: Node = fixture("Host", host_api, false)
	host.call("set_local_player_name", "Kapitaenin Host")
	var host_world := _make_context()
	check(bool(host.call("request_set_paused", true, "test").get("ok", false)), "host pauses in the mission")
	host_world.free()
	await process_frame

	# Der Client verbindet sich, waehrend er noch im Ladebild ist (keine Spielwelt im Baum).
	var peer := ENetMultiplayerPeer.new()
	check(peer.create_client("127.0.0.1", server.host.get_local_port()) == OK, "localhost client starts")
	var api := SceneMultiplayer.new()
	api.multiplayer_peer = peer
	var client: Node = fixture("LateClient", api, true)
	var received: bool = await wait_until(func(): return bool(client.call("is_manually_paused")))
	check(received, "late client receives the running host pause")
	await frames(5)
	check(bool(client.call("is_manually_paused")), "client keeps the host pause while it has no world yet")
	check(not paused, "client menus and loading screen keep running without a world")

	# Die Einsatzszene ist geladen: jetzt steht der Client wie der Host.
	var client_world := _make_context()
	await frames(3)
	check(paused, "client halts its tree as soon as the world appears")
	check(String(client.call("get_state").get("paused_by_name", "")) == "Kapitaenin Host", "client still shows who paused")

	# Szenenwechsel auf dem Client: Spielwelt kurz weg, Pause bleibt Host-Stand, Menues laufen.
	client_world.free()
	await frames(3)
	check(bool(client.call("is_manually_paused")) and not paused, "scene change on the client keeps the host pause but frees the menus")
	client_world = _make_context()
	await frames(3)
	check(paused, "the new world halts again while the host is paused")

	host.call("request_set_paused", false, "test")
	var resumed: bool = await wait_until(func(): return not bool(client.call("is_manually_paused")))
	check(resumed and not paused, "host resume lets the client run again")

	server.close()
	peer.close()
	client_world.free()
	for label in ["Host", "LateClient"]:
		root.get_node(label).free()
	await process_frame
	print("WORLD_PAUSE_LATE_CLIENT passed=%d failed=%d" % [passed, failed])
	quit(0 if failed == 0 else 1)

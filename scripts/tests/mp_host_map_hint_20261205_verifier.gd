extends SceneTree
## Mehrspieler MP3 (Host-Seite): Der Client meldet seinen Kartenzustand mit der Spieler-Einrichtung, der Host
## speichert ihn im Peer-Datensatz und die Lobby nennt beim betroffenen Spieler den Grund.
## Task: docs/tasks/MEHRSPIELER_MP_OFFENE_PUNKTE_2026_12_05.md
const SESSION_SCRIPT: GDScript = preload("res://scripts/multiplayer/multiplayer_session.gd")
const LOBBY_SCENE: PackedScene = preload("res://scenes/ui/multiplayer_lobby.tscn")
var passed := 0
var failed := 0

func _init() -> void:
	call_deferred("_run")

func _check(ok: bool, label: String) -> void:
	if ok: passed += 1
	else: failed += 1
	print("PASS " if ok else "FAIL ", label)

func _run() -> void:
	var session: Node = SESSION_SCRIPT.new()
	root.add_child(session)
	session.set("_map_transfer_state", {"state": "too_large_for_transfer", "requires_consent": false, "can_start_client": false})
	var setup: Dictionary = session.call("_build_player_setup_request")
	_check(String(setup.get("map_state", "")) == "too_large_for_transfer", "Client sendet seinen Kartenzustand mit der Einrichtung")
	if session.has_method("_peer_map_state_from_setup"):
		_check(String(session.call("_peer_map_state_from_setup", {"map_state": "invalid_manifest"})) == "invalid_manifest", "Host uebernimmt gueltigen Kartenzustand")
		_check(String(session.call("_peer_map_state_from_setup", {"map_state": "<b>boese</b>"})) == "", "Host verwirft unbekannten Kartenzustand")
		_check(String(session.call("_peer_map_state_from_setup", {})) == "", "Alte Clients ohne Feld: leer")
	else:
		_check(false, "Host-Normalisierung _peer_map_state_from_setup vorhanden")
	session.queue_free()

	var lobby: Node = LOBBY_SCENE.instantiate()
	root.add_child(lobby)
	for _f in range(3): await process_frame
	var snap: Dictionary = lobby.call("get_session_snapshot").duplicate(true)
	snap["local_peer_id"] = 1
	snap["peers"] = [
		{"peer_id": 1, "display_name": "Host", "role_id": "host", "fireteam_ids": PackedStringArray(["alpha"]), "ready": true},
		{"peer_id": 2, "display_name": "Gast", "role_id": "client", "fireteam_ids": PackedStringArray(["bravo"]), "ready": false, "map_state": "too_large_for_transfer"},
		{"peer_id": 3, "display_name": "Dritter", "role_id": "client", "fireteam_ids": PackedStringArray(["charlie"]), "ready": false, "map_state": "invalid_manifest"},
	]
	var text: String = String(Dictionary(lobby.call("_build_lobby_role_readability_snapshot", snap)).get("peer_text", ""))
	var lines: PackedStringArray = text.split("\n")
	var gast := ""
	var dritter := ""
	var host_line := ""
	for line in lines:
		if line.contains("Gast"): gast = line
		elif line.contains("Dritter"): dritter = line
		elif line.contains("Host"): host_line = line
	_check(gast.contains("KARTE ZU GROSS"), "Host sieht beim Gast: Karte zu gross (%s)" % gast)
	_check(dritter.contains("KARTENANGEBOT UNGUELTIG"), "Host sieht beim Dritten: Angebot ungueltig (%s)" % dritter)
	_check(not host_line.contains("KARTE"), "Spieler ohne Kartenproblem bleibt ohne Hinweis (%s)" % host_line)
	lobby.queue_free()
	await process_frame
	print("=== MP_HOST_MAP_HINT_20261205: %d passed, %d failed ===" % [passed, failed])
	quit(0 if failed == 0 else 1)

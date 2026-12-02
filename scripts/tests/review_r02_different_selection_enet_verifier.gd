extends "res://scripts/tests/review_n1_product_map_identity_verifier.gd"
## Echte Session/ENet/World-Pfade, je Richtung unterschiedliche lokale Kartenvorauswahl.

const GUARD = preload("res://scripts/tests/review2_isolated_user_guard.gd")
const GM := "res://maps/Ground_Mission01_32x32.json"
const SAT := "res://maps/satellite_crash_site.json"

func _run() -> void:
	if not GUARD.require_isolated_user_data(): return
	await _case(SAT, GM)
	await _case(GM, SAT)
	print("REVIEW_R02_DIFFERENT_SELECTION passed=%d failed=%d" % [passed, failed])
	quit(0 if failed == 0 else 1)

func _case(host_map: String, client_map: String) -> void:
	var host := fixture("Host", "team_alpha")
	var client := fixture("Client", "team_alpha")
	host.session.set_lobby_player_setup({"map_path":host_map, "team_play_mode":"coop"})
	client.session.set_lobby_player_setup({"map_path":client_map, "team_play_mode":"coop"})
	check(host.session.start_host(0), "Host startet " + host_map.get_file())
	var port: int = host.api.multiplayer_peer.host.get_local_port()
	check(client.session.join_session("127.0.0.1", port), "Client verbindet " + client_map.get_file())
	var joined: bool = await until(func(): return host.session.get_session_snapshot().connected_count == 2 and client.session.get_session_snapshot().connection_state == "joined", 20.0)
	check(joined, "Lobby verbunden")
	if joined:
		host.session.set_host_map_manifest(MANIFEST.build_manifest_for_map(host_map, "", "Host"))
		for peer: Dictionary in peers: peer.session.set_local_ready(true)
		var known: bool = await until(func(): return String(client.session.get_session_snapshot().map_transfer.get("state", "")) == "known", 120.0)
		check(known and String(client.session.get_session_snapshot().map_transfer.get("local_path", "")) == host_map, "Client findet installierte Hostkarte")
		var ready: bool = await until(func(): return host.session.can_start_mission(), 30.0)
		check(ready, "Lobby ist bereit")
		if known and ready and host.session.request_start_mission():
			var context: Dictionary = host.session.get_multiplayer_runtime_context()
			var id: String = String(context.get("runtime_token", ""))
			var loaded: bool = await until(func(): return instance(host, id) != null and instance(client, id) != null, 180.0)
			check(loaded, "Beide laden die Mission")
			if loaded:
				var host_mission: Node = instance(host, id)
				var client_mission: Node = instance(client, id)
				stop_clock(host_mission)
				stop_clock(client_mission)
				check(String(host_mission.get_node("MissionSetup").get("map_file_path")) == host_map and String(client_mission.get_node("MissionSetup").get("map_file_path")) == host_map, "Beide laden dieselbe angebotene Karte")
				var client_id: int = client.api.get_unique_id()
				var location_ready: bool = await until(func(): return host.world.is_peer_ready(id, client_id), 120.0)
				check(location_ready, "Client-Ort erreicht READY")
				var assignments: Dictionary = host.session.build_session_assignments()
				var fireteams := PackedStringArray(assignments.peer_fireteams.get(client_id, []))
				var own: Node = null
				for unit: Node in host_mission.get_node("UnitRegistry").get_all_units():
					if unit.call("get_team_id") == "team_alpha" and fireteams.has(String(unit.call("get_fireteam_id"))): own = unit; break
				check(own != null, "Client hat eine kommandierbare Einheit")
				if own != null and location_ready:
					var accepted: Array = []
					var host_root: Node = host_mission.get_node("SimulationRoot")
					host_root.connect("network_command_accepted", func(command: Dictionary, _peer: int): accepted.append(command))
					var cmd := {"command_type":"hold_position", "unit_id":String(own.call("get_unit_id")), "team_id":"team_alpha", "fireteam_id":String(own.call("get_fireteam_id"))}
					client_mission.get_node("SimulationRoot").call("submit_multiplayer_command", cmd)
					check(await until(func(): return not accepted.is_empty(), 30.0), "Erster Clientauftrag erreicht autoritativen Host")
		else:
			check(false, "Missionsstart angenommen")
	await _finish()
	peers.clear()

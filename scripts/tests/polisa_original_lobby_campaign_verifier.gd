extends "res://scripts/tests/polisa_verwaltung_verifier.gd"
const RECRUITER := "campaign_leader"

func _run() -> void:
	if not ISOLATION.require_isolated_user_data():
		return
	if not await _open_polisa_campaign():
		await _finish()
		return
	var landed := await _land_at_polisa("trade_service")
	if not landed.is_empty():
		await _recruit_at_lobby(landed)
	await _finish()

func _recruit_at_lobby(landed: Dictionary) -> void:
	var sim: Node = landed.simulation
	var terrain: Node = landed.terrain
	var controller: Node = landed.controller
	if not _check(await _wait(func(): return not Dictionary(sim.call("get_hex_actor_execution_binding", RECRUITER)).is_empty(), TIMEOUT_MS), "Rekrutierende Person steht vom Schiff aus auf dem Boden"):
		return
	var actor: Node = sim.call("get_unit_registry").call("get_unit", RECRUITER)
	if not _check(actor != null and controller.call("select_single_unit", RECRUITER), "Auswahl einer echten Crewperson"):
		return
	var before: Dictionary = _runtime.call("request_operation", "station_recruit_open", {"craft_id": _craft_id, "unit_id": RECRUITER})
	_check(not before.get("ok", false) and before.get("reason") == "recruiter_not_near_globe", "Rekrutierung ist vom Landedeck aus wegen Distanz gesperrt: " + str(before.get("reason")))
	var target := HEX_GRID.round_axial(HEX_GRID.plane_to_axial(STATION_ORIGIN + Vector2(0, 13.7)))
	if not _check(controller.call("_send_direct_unit_command", actor, "move", terrain.call("grid_to_world", target)), "Bodenbefehl zum begehbaren Hex innerhalb der Lobby"):
		return
	var south := Vector2(0, 16.2)
	var half_width := 1.25
	var revision: String = landed.map.get("_extension_metadata").get("place_world", {}).get("layout_revision", "")
	if revision in ["polisar_tripo_production", NETWORK_REVISION, CLINIC_FITOUT_REVISION]:
		var path := "res://art/polisar_r09_20261114/layout_tripo_production_compiled.json"
		if revision == NETWORK_REVISION: path = NETWORK_FACTS
		if revision == CLINIC_FITOUT_REVISION: path = CLINIC_FITOUT_FACTS
		var facts: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
		var threshold: Dictionary = facts.production_lobby.doors.front
		south = Vector2(float(threshold.center[0]), float(threshold.center[1]))
		half_width = float(threshold.width) * .5
	var seen := {}
	var door := false
	var arrived := false
	var deadline := Time.get_ticks_msec() + 85000
	while Time.get_ticks_msec() < deadline:
		var state: Dictionary = sim.call("get_hex_unit_state", RECRUITER)
		if not state.is_empty() and not seen.has(state.grid):
			seen[state.grid] = true
			var point := HEX_GRID.axial_to_plane(Vector2(state.grid)) - STATION_ORIGIN
			door = door or (absf(point.x - south.x) <= half_width and absf(point.y - south.y) <= .95)
			if state.grid == target:
				arrived = true
				break
		await process_frame
	if not _check(arrived and door and seen.size() > 5, "Physischer Lauf vom Landedeck durch die originale Südtür in die Lobby, %d Hexe" % seen.size()):
		print("LOBBY_TRACE ", seen.keys())
		return
	var offers: Dictionary = _runtime.call("request_operation", "station_recruit_open", {"craft_id": _craft_id, "unit_id": RECRUITER})
	if not _check(offers.get("ok", false) and not offers.get("offers", []).is_empty(), "Echter Kampagnenmarkt am Globus öffnet: " + str(offers.get("reason", ""))):
		return
	var selected: Dictionary = offers.offers[0]
	var credits: int = _runtime.call("get_polisa_recruitment_snapshot").credits
	for offer: Dictionary in offers.offers:
		if offer.price < selected.price:
			selected = offer
	var hire: Dictionary = _runtime.call("request_operation", "station_recruit_hire", {"craft_id": _craft_id, "recruiter_id": RECRUITER, "offer_id": selected.id})
	if not _check(hire.get("ok", false), "Echte Anwerbung am Globus: %s (%d Credits, Preis %d)" % [hire.get("reason", ""), credits, selected.price]):
		return
	var recruited := String(hire.unit_id)
	if not _check(await _wait(func(): return not Dictionary(sim.call("get_hex_actor_execution_binding", recruited)).is_empty(), 20000), "Neue Person wird per MissionSetup und SimulationRoot am Globus registriert"):
		return
	var spawn: Dictionary = sim.call("get_hex_unit_state", recruited)
	var local := HEX_GRID.axial_to_plane(Vector2(spawn.grid)) - STATION_ORIGIN
	_check(absf(local.x) < 6.0 and absf(local.y - 10.0) < 6.0, "Angeworbene Person steht in der Lobby")
	_check(_runtime.call("get_polisa_recruitment_snapshot").credits == credits - int(selected.price), "Eigentümer zieht reale Kosten genau einmal ab")
	if _capture_enabled():
		await _capture(landed.view, terrain.call("grid_to_world", target), "polisar_lobby_anwerbung", true)

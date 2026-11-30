extends "res://scripts/tests/pilot_stays_aboard_20261127_verifier.gd"
## Blocker 0.1 / 0.2 (30.11.2026, Spielrunde EXE r09): Schiff im Einsatz abheben, wieder landen, Truppkarte bei aufgesessenem Trupp.
## Echte Erstlandung der Kampagne (Pilot bleibt an Bord, Trupp draussen). Dann:
##  A) Trupp sitzt auf: die Truppkarte links zeigt die Leute weiter mit "An Bord" und bleibt waehlbar.
##  B) Schiff hebt ab (Start der Schiffskarte, Luftweg): Truppkarte bleibt gefuellt; Landebefehl an einer zweiten Stelle -> gelandet.
##  C) Trupp absetzen -> aufsitzen -> wieder abheben.
##  D) Knopf "Abheben" der Schiffskarte (Rueckflug) bei draussen stehendem Trupp: was passiert, ist das Schiff danach wieder erreichbar?
## Schlusszeile: MISSION_DROPSHIP_RELAND passed=N failed=M

func _mini_card_state(mission: Node) -> Dictionary:
	var mini_team: Node = mission.get_node_or_null("TacticalUI/FireteamMiniPanel/MiniMargin/MiniVBox/MiniCardsScroll/MiniCardsVBox/FireteamMiniCard_" + _team_id.to_lower().capitalize())
	var out := {"exists": mini_team != null, "visible": mini_team != null and (mini_team as Control).is_visible_in_tree(), "portraits": 0, "aboard": 0, "status": ""}
	if mini_team == null: return out
	var strip: Node = mini_team.get_node_or_null("Margin/VBox/FireteamMemberPortraitStrip")
	if strip != null:
		for portrait in strip.get_children():
			out.portraits += 1
			if bool(portrait.get_meta("mission_fireteam_member_aboard", false)): out.aboard += 1
	var status: Label = mini_team.get_node_or_null("Margin/VBox/StageLabel") as Label
	out.status = "" if status == null else status.text
	return out

func _refresh(controller: Node, frames: int = 3) -> void:
	for i in frames:
		await process_frame
		controller.call("_update_ui")

func _team_has_members_ui(mission: Node, controller: Node) -> Dictionary:
	await _refresh(controller)
	return _mini_card_state(mission)

func _board_team(mission: Node, controller: Node) -> bool:
	controller.call("_set_selected_fireteams", PackedStringArray([_team_id]), false)
	controller.call("_update_ui")
	var panel: Node = mission.get_node("TacticalUI/BottomDock/BottomMargin/BottomRow/FireteamPanel")
	var button: Button = panel.get_node("A5TeamBoard")
	if not _check(button.is_visible_in_tree() and not button.disabled, "Aufsitzen am Trupp ist anwaehlbar"): return false
	button.pressed.emit()
	return await _wait(func(): return String(controller.get_selected_team_boarding_snapshot().message) == "Trupp an Bord", 20000, "Trupp sitzt auf")

func _run() -> void:
	Engine.time_scale = 4.0
	_configure_entry()
	START.request_start(self, "campaign", "new")
	_flow = FLOW.instantiate(); root.add_child(_flow)
	await process_frame
	_screen = _flow.get_node("HomebaseScreen"); _runtime = _flow.get("_singleplayer_runtime")
	if not await _prepare_initial_base(): await _end(); return
	var craft: Dictionary = _screen.call("get_operations_snapshot").selected_craft
	_craft_id = String(craft.id); _pilot_id = String(craft.pilot_id)
	_team_id = String(Array(craft.payload_fireteam_ids)[0])
	for team: Dictionary in Array(_screen.call("get_operations_snapshot").fireteams):
		if String(team.id) == _team_id:
			for unit: Dictionary in Array(team.members): _crew_ids.append(String(unit.id))
	_check(_screen.call("request_operation", "accept_job", {"job_id": "satellite_recovery"}).get("ok", false), "Auftrag angenommen")
	_check(_screen.call("request_operation", "select_destination", {"location_id": "satellite_crash", "job_id": "satellite_recovery"}).get("ok", false), "Ziel gewaehlt")
	if not await _launch_and_land("satellite_recovery", "res://maps/satellite_crash_site.json"): await _end(); return
	var mission: Node = _flow.get("_active_mission")
	var controller: Node = mission.get_node("TacticalController")
	var simulation: Node = mission.get_node("SimulationRoot")
	await _refresh(controller)
	_check(bool(controller.call("_is_parked_campaign_dropship", _craft_id)), "Ausgangslage: Schiff steht geparkt am Boden")
	var ui0: Dictionary = _mini_card_state(mission)
	print("PROBE_A0 mini=", ui0)

	# --- A) Trupp sitzt auf (Schiff am Boden)
	if not await _board_team(mission, controller): await _end(); return
	var ui_a: Dictionary = await _team_has_members_ui(mission, controller)
	print("PROBE_A mini=", ui_a)
	_check(bool(ui_a.exists) and int(ui_a.portraits) > 0 and int(ui_a.aboard) == int(ui_a.portraits), "A: am Boden aufgesessen: Truppkarte zeigt die Leute als an Bord (%s)" % str(ui_a))

	# --- B) Abheben ueber den Start der Schiffskarte, Truppkarte pruefen
	var start_gate: Dictionary = simulation.call("get_air_support_start_refusal", _craft_id)
	print("PROBE_B start_gate=", start_gate)
	var takeoff: Dictionary = simulation.request_air_support_takeoff(_craft_id)
	_check(bool(takeoff.get("ok", false)), "B: Start im Einsatz wird angenommen (%s)" % str(takeoff))
	await _refresh(controller, 6)
	_check(bool(simulation.call("is_air_support_craft_airborne", _craft_id)), "B: Schiff ist in der Luft")
	var ui_b: Dictionary = _mini_card_state(mission)
	print("PROBE_B mini=", ui_b)
	_check(bool(ui_b.exists) and int(ui_b.portraits) > 0 and int(ui_b.aboard) == int(ui_b.portraits) and String(ui_b.status).contains("An Bord"), "B: in der Luft: Truppkarte zeigt die Leute weiter, Zustand 'An Bord' (%s)" % str(ui_b))
	var selected_ok: bool = true
	controller.call("_set_selected_fireteams", PackedStringArray([_team_id]), false)
	selected_ok = controller.get("_selected_fireteam_ids") == PackedStringArray([_team_id])
	_check(selected_ok, "B: der aufgesessene Trupp bleibt waehlbar (%s)" % str(controller.get("_selected_fireteam_ids")))

	# B1) Landen gleich am Startpunkt (Knopf "Landen" der Schiffskarte), dann wieder starten.
	# Die kleine Schiffskarte zeigt in der Luft "Landen" (statt "Abheben"/"Landezone waehlen") und der Knopf landet das Schiff.
	var card_drop: Button = mission.get_node("TacticalUI/MissionDropshipPanel/CompactCard/Contents/Actions/drop")
	var card_return: Button = mission.get_node("TacticalUI/MissionDropshipPanel/CompactCard/Contents/Actions/return")
	var card_lz: Button = mission.get_node("TacticalUI/MissionDropshipPanel/CompactCard/Contents/Actions/set_lz")
	_check(card_drop.is_visible_in_tree() and not card_drop.disabled and card_drop.text == "Landen", "B1: in der Luft zeigt die Schiffskarte den Knopf 'Landen' (sichtbar %s, gesperrt %s, Text %s)" % [str(card_drop.is_visible_in_tree()), str(card_drop.disabled), card_drop.text])
	_check(not card_return.visible and not card_lz.visible, "B1: in der Luft sind 'Abheben' (Rueckzug) und 'Landezone waehlen' ausgeblendet")
	card_drop.pressed.emit()
	var landed_here: bool = await _wait(func(): return not bool(simulation.call("is_air_support_craft_airborne", _craft_id)) and bool(controller.call("_is_parked_campaign_dropship", _craft_id)), 40000, "B1: Schiff landet am Startpunkt")
	_check(landed_here, "B1: Landen am Startpunkt: Schiff steht wieder geparkt (Meldung: %s)" % str(controller.get("_last_command_text")))
	if not landed_here: await _end(); return
	var takeoff_b: Dictionary = simulation.request_air_support_takeoff(_craft_id)
	_check(bool(takeoff_b.get("ok", false)), "B1: zweiter Start (%s)" % str(takeoff_b))
	await _refresh(controller, 4)

	# B2) Landebefehl von einer zweiten Stelle: erst woandershin fliegen (Fliegen), dann Landen ueber den Knopf der Schiffskarte.
	var sorties: Dictionary = simulation.get("_air_support_sorties")
	var home_grid: Vector2i = Vector2i(Dictionary(sorties.get(_craft_id, {})).get("landing_grid", Vector2i.ZERO))
	var move: Dictionary = simulation.request_air_support_move({"craft_id": _craft_id, "target_hex": home_grid + Vector2i(4, 0), "request_id": "reland-probe-move"})
	print("PROBE_B move=", move)
	_check(bool(move.get("ok", false)), "B: Fliegen zu einem zweiten Feld wird angenommen (%s)" % str(move))
	for i in 120:
		await process_frame
	var land_refusal: String = String(controller.call("_air_support_button_refusal", _craft_id, "land"))
	print("PROBE_B land_refusal='", land_refusal, "'")
	_check(land_refusal.is_empty(), "B: der Knopf Landen nennt keinen Sperrgrund (%s)" % land_refusal)
	controller.call("_on_air_support_card_action", _craft_id, "land")
	print("PROBE_B land_via_card last=", controller.get("_last_command_text"))
	var landed: bool = await _wait(func(): return not bool(simulation.call("is_air_support_craft_airborne", _craft_id)) and bool(controller.call("_is_parked_campaign_dropship", _craft_id)), 60000, "B2: Schiff landet wieder")
	_check(landed, "B: nach dem Landebefehl steht das Schiff wieder geparkt am Boden (Meldung: %s)" % str(controller.get("_last_command_text")))
	await _refresh(controller, 6)
	var ui_c: Dictionary = _mini_card_state(mission)
	print("PROBE_C mini=", ui_c)
	_check(bool(ui_c.exists) and int(ui_c.portraits) > 0 and int(ui_c.aboard) == int(ui_c.portraits), "C: nach dem Landen zeigt die Truppkarte die Leute weiter an Bord (%s)" % str(ui_c))
	if not landed: await _end(); return

	# --- C) Trupp absetzen, aufsitzen, wieder abheben
	var seq_pre: Dictionary = controller.call("_capture_active_drop_sequence") if bool(controller.call("_is_active_drop_sequence_for_craft", _craft_id)) else Dictionary(Dictionary(controller.get("_parallel_drop_sequences_by_craft")).get(_craft_id, {}))
	print("PROBE_C seq_vor_absetzen active=", controller.call("_is_active_drop_sequence_for_craft", _craft_id), " phase=", seq_pre.get("phase", ""), " seq_embarked=", Dictionary(seq_pre.get("embarked_unit_ids", {})).keys(), " deployed=", Dictionary(controller.get("_deployed_unit_ids")).keys(), " embarked=", Dictionary(controller.get("_embarked_unit_ids")).keys())
	var out: Dictionary = controller.call("request_campaign_crew_deployment", _craft_id)
	_check(bool(out.get("ok", false)), "C: Trupp absetzen wird angenommen (%s)" % str(out))
	_check(await _wait(func(): return _all_crew_deployed(controller) and Dictionary(controller.get("_runtime_activation_pending_fireteam_ids")).is_empty() and Dictionary(controller.get("_post_drop_security_pending_fireteam_ids")).is_empty(), 90000, "C: Trupp steht draussen"), "C: Trupp ist abgesetzt")
	if not await _board_team(mission, controller): await _end(); return
	var seq_dbg: Dictionary = controller.call("_capture_active_drop_sequence") if bool(controller.call("_is_active_drop_sequence_for_craft", _craft_id)) else Dictionary(Dictionary(controller.get("_parallel_drop_sequences_by_craft")).get(_craft_id, {}))
	print("PROBE_C seq active=", controller.call("_is_active_drop_sequence_for_craft", _craft_id), " phase=", seq_dbg.get("phase", ""), " seq_embarked=", Dictionary(seq_dbg.get("embarked_unit_ids", {})).keys(), " crew_ids=", controller.call("_campaign_craft_crew_ids", _craft_id))
	var pilot_node: Node = controller.call("_get_campaign_sortie_unit", _pilot_id)
	print("PROBE_C pilot deployed=", Dictionary(controller.get("_deployed_unit_ids")).has(_pilot_id), " embarked=", Dictionary(controller.get("_embarked_unit_ids")).has(_pilot_id), " meta_embarked=", pilot_node.get_meta("dropship_embarked", "x") if pilot_node != null else "kein Knoten", " guard=", controller.call("get_campaign_pilot_flight_guard", _craft_id, false), " kept=", controller.call("_is_pilot_kept_aboard", _craft_id, _pilot_id), " deployed_all=", Dictionary(controller.get("_deployed_unit_ids")).keys(), " embarked_all=", Dictionary(controller.get("_embarked_unit_ids")).keys())
	var takeoff2: Dictionary = simulation.request_air_support_takeoff(_craft_id)
	_check(bool(takeoff2.get("ok", false)), "C: zweiter Start nach Absetzen und Aufsitzen (%s)" % str(takeoff2))
	await _refresh(controller, 6)
	var ui_c2: Dictionary = _mini_card_state(mission)
	_check(bool(ui_c2.exists) and int(ui_c2.portraits) > 0, "C: im zweiten Flug zeigt die Truppkarte die Leute (%s)" % str(ui_c2))
	controller.call("_on_air_support_card_action", _craft_id, "land")
	_check(await _wait(func(): return not bool(simulation.call("is_air_support_craft_airborne", _craft_id)) and bool(controller.call("_is_parked_campaign_dropship", _craft_id)), 90000, "C: zweite Landung"), "C: zweite Landung klappt")

	# --- D) Knopf "Abheben" der Schiffskarte (Rueckzug) bei draussen stehendem Trupp: nur Beobachtung, was danach mit Schiff und Truppkarte ist
	var out2: Dictionary = controller.call("request_campaign_crew_deployment", _craft_id)
	_check(bool(out2.get("ok", false)), "D: Trupp absetzen (zweites Mal) wird angenommen (%s)" % str(out2))
	_check(await _wait(func(): return _all_crew_deployed(controller) and Dictionary(controller.get("_runtime_activation_pending_fireteam_ids")).is_empty() and Dictionary(controller.get("_post_drop_security_pending_fireteam_ids")).is_empty(), 90000, "D: Trupp steht draussen"), "D: Trupp ist abgesetzt")
	await _refresh(controller, 4)
	controller.call("_on_mission_dropship_return_pressed", _craft_id)
	print("PROBE_D press1 feedback=", controller.get("_last_command_text"))
	await create_timer(0.8, true, false, true).timeout # Echtzeit: die Rueckfrage verlangt 0,4 s Abstand in Echtzeit
	controller.call("_on_mission_dropship_return_pressed", _craft_id)
	print("PROBE_D press2 feedback=", controller.get("_last_command_text"))
	for i in 8:
		await create_timer(1.5, true, false, true).timeout
		if not is_instance_valid(controller):
			print("PROBE_D t=", i, " Einsatz ist beendet (Controller weg)")
			break
		await _refresh(controller, 2)
		var card_d: Dictionary = controller.call("_find_mission_dropship_card_entry", _craft_id)
		print("PROBE_D t=", i, " phase=", controller.get("_drop_sequence_phase"), " card_state=", card_d.get("state", ""), " parked=", controller.call("_is_parked_campaign_dropship", _craft_id), " mini=", _mini_card_state(mission), " mission_alive=", is_instance_valid(_flow.get("_active_mission")), " text=", controller.get("_last_command_text"))
	await _end()

# Diagnose, warum die Landung nicht klappt: spiegelt _check_ground_ship_landing_site Schritt fuer Schritt (nur Lesen).
func _diag_landing_site(controller: Node, simulation: Node) -> void:
	var sortie0: Dictionary = Dictionary(simulation.get("_air_support_sorties").get(_craft_id, {}))
	var binding0: Dictionary = simulation.call("_resolve_air_support_craft", _craft_id)
	var pose0: Dictionary = binding0.flight.get_snapshot() if bool(binding0.get("ok", false)) else {}
	print("DIAG0 returning='", sortie0.get("returning", ""), "' waypoints=", sortie0.get("waypoints", []), " blocked_reported=", sortie0.get("landing_blocked_reported", ""), " landing_grid=", sortie0.get("landing_grid", ""), " airborne=", simulation.call("is_air_support_craft_airborne", _craft_id), " pos=", pose0.get("position_plane", ""), " vel=", pose0.get("velocity_plane", ""), " goal_dist=", pose0.get("position_plane", Vector2.ZERO).distance_to(simulation.get_script().get_script_constant_map()["SPACE_GRID"].HEX.axial_to_plane(Vector2(sortie0.get("landing_grid", Vector2i.ZERO)))) if not pose0.is_empty() else -1)
	var ship_profile = controller.get_script().get_script_constant_map()["HEX_SHIP_PROFILE_SCRIPT"]
	var craft: Dictionary = controller.call("_find_mission_dropship_card_entry", _craft_id)
	var sortie: Dictionary = Dictionary(simulation.get("_air_support_sorties").get(_craft_id, {}))
	var position: Vector2 = Vector2(sortie.get("landing_position", Vector2.ZERO))
	var bound: Dictionary = ship_profile.read_bound(craft, Dictionary(controller.get("_field_landing_by_craft").get(_craft_id, {})).get("ground_body_profile"))
	print("DIAG sortie_alive=", not sortie.is_empty(), " pos=", position, " bound_ok=", bound.get("ok", false), " ", bound.get("reason", ""))
	if not bool(bound.get("ok", false)): return
	var registry: Node = simulation.call("get_hex_ground_terrain_registry")
	var raster: Dictionary = controller.call("_get_bound_ground_ship_cells", registry, craft, position, bound.profile)
	print("DIAG raster_ok=", raster.get("ok", false), " ", raster.get("reason", ""), " cells=", Array(raster.get("blocked_cells", [])).size())
	var field = load("res://scripts/mission/field_landing_contract.gd")
	var support: Dictionary = field.validate_cells(registry, raster.get("blocked_cells", []))
	print("DIAG support=", support)
	var foreign: Dictionary = controller.call("get_ground_ship_blocked_cells", _craft_id)
	var foreign_cells: Dictionary = {}
	for grid in Array(foreign.get("blocked_cells", [])): foreign_cells[grid] = true
	var overlap := 0
	for grid in Array(raster.get("blocked_cells", [])):
		if foreign_cells.has(grid): overlap += 1
	print("DIAG foreign_ok=", foreign.get("ok", false), " foreign_cells=", foreign_cells.size(), " overlap=", overlap)
	var claims: Dictionary = simulation.call("can_block_hex_ground_cells", Array(raster.get("blocked_cells", [])).slice(0, 64), registry)
	print("DIAG claims=", claims.get("ok", false), " can_block=", claims.get("can_block", false), " ", str(claims).substr(0, 300))
	var full: Dictionary = controller.call("_check_ground_ship_landing_site", craft, position, bound.profile)
	print("DIAG site_check=", full)
	var occupied: Array = []
	for cell in Array(raster.get("blocked_cells", [])):
		var occ: Variant = simulation.call("_air_ground_occupant", cell) if simulation.has_method("_air_ground_occupant") else null
		if occ is Dictionary and not String(occ.get("unit_id", "")).is_empty(): occupied.append([cell, occ.get("unit_id")])
	print("DIAG ground_occupants=", occupied)
	var again: Dictionary = simulation.request_air_support_landing(_craft_id)
	print("DIAG erneut Landen -> ", again)

func _end() -> void:
	print("MISSION_DROPSHIP_RELAND passed=%d failed=%d" % [_passed, _failed])
	await _finish()

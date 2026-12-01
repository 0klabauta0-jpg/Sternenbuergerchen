extends "res://scripts/tests/mission_ship_flight_h_probe.gd"
## Block H, Teil 2 (Spielfluss 01.12.2026): H1 Schiff im Einsatz woanders landen, Sprit je Start und je Flug; dazu Schiffsband in einer Zeile,
## Schiffskarte zeigt in der Luft den Flugzustand, entschlackte Detailkarte (H6). Echter Einsatz satellite_recovery wie mission_ship_flight_h_probe.
##  A) Band: alle sechs Schiffskacheln in einer Zeile.
##  B) Detailkarte: Noetiges sichtbar, Rest hinter "Mehr" (Feuer, Feuerstopp, Luftradar ...), Anflugrichtung als Wahlscheibe wie auf der Karte.
##  C) Start ueber das Band: Sprit sinkt sofort (Start-Buchung); Schiffskarte zeigt "In der Luft".
##  D) "Landen" + Rechtsklick auf eine ungueltige Stelle: abgelehnt mit Grund, rote Zielmarke, kein Flug, kein Sprit.
##  E) "Landen" + Rechtsklick auf eine gueltige zweite Stelle: Flug (Sprit sinkt), Landung dort, geparkt dort, Bodenmaske dort.
##  F) Trupp absetzen und wieder aufnehmen an der zweiten Stelle.
##  G) Wieder starten (Sprit sinkt), Fliegen (Sprit sinkt), an einer dritten Stelle landen.
## Schlusszeile: MISSION_SHIP_LANDING_H1 passed=N failed=M

func _fuel(simulation: Node) -> float:
	return float(simulation.call("_air_fuel_rest", _craft_id)) if simulation.has_method("_air_fuel_rest") else -1.0

func _registry(simulation: Node, controller: Node) -> Node:
	if bool(simulation.call("is_hex_ground_runtime_active")):
		return simulation.call("get_hex_ground_terrain_registry")
	return controller.call("_get_terrain_registry")

func _site_check(controller: Node, grid: Vector2i) -> Dictionary:
	if not controller.has_method("get_ship_landing_site_check"):
		return {"ok": false, "reason": "api_missing"}
	return controller.call("get_ship_landing_site_check", _craft_id, grid)

## Sucht im Ring um center (Abstand von min_d bis max_d) ein Feld, dessen Landepruefung want_ok ergibt; ein Feld in Abstand >= avoid_d zu allen avoid-Feldern.
func _find_site(controller: Node, center: Vector2i, min_d: int, max_d: int, want_ok: bool, avoid: Array, avoid_d: int) -> Vector2i:
	var dirs: Array[Vector2i] = [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 1), Vector2i(-1, 0), Vector2i(0, -1), Vector2i(1, -1)]
	for d in range(min_d, max_d + 1):
		for dir in dirs:
			for side in [0, 2, -2, 4, -4]:
				var other: Vector2i = dirs[(dirs.find(dir) + 2) % 6]
				var grid: Vector2i = center + dir * d + other * int(side) / 2
				var far := true
				for a in avoid:
					var delta: Vector2i = grid - Vector2i(a)
					if maxi(maxi(absi(delta.x), absi(delta.y)), absi(delta.x + delta.y)) < avoid_d: far = false
				if not far: continue
				var check: Dictionary = _site_check(controller, grid)
				if bool(check.get("ok", false)) == want_ok:
					if not want_ok and String(check.get("reason", "")) in ["api_missing", "outside_map", "sortie_unavailable"]: continue
					return grid
	return Vector2i(-99999, -99999)

func _hex_distance(a: Vector2i, b: Vector2i) -> int:
	var d: Vector2i = a - b
	return maxi(maxi(absi(d.x), absi(d.y)), absi(d.x + d.y))

func _right_click_grid(controller: Node, view: Node, registry: Node, grid: Vector2i) -> bool:
	var world: Vector2 = registry.call("grid_to_world", grid)
	view.call("focus_world_position", world)
	for i in 3: await process_frame
	var screen: Vector2 = view.call("world_to_screen_position", world)
	return bool(controller.call("_ship_right_click", screen))

func _card_state_text(mission: Node) -> String:
	var label: Label = mission.get_node_or_null("TacticalUI/MissionDropshipPanel/CompactCard/Contents/Header/Identity/A5TransportState") as Label
	return "" if label == null else label.text

func _details_button(mission: Node, action: String) -> Button:
	for candidate in mission.find_children("*", "Button", true, false):
		if String(candidate.get_meta("mission_dropship_card_command", "")) == action and String(candidate.get_meta("mission_dropship_craft_id", "")) == _craft_id: return candidate
	return null

func _wait_parked(controller: Node, simulation: Node, label: String) -> bool:
	return await _wait(func(): return not bool(simulation.call("is_air_support_craft_airborne", _craft_id)) and bool(controller.call("_is_parked_campaign_dropship", _craft_id)), 90000, label)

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
	var view: Node = _view(controller)
	var registry: Node = _registry(simulation, controller)
	await _refresh(controller)
	_check(bool(controller.call("_is_parked_campaign_dropship", _craft_id)), "Ausgangslage: Schiff steht geparkt am Boden")
	if not await _board_team(mission, controller): await _end(); return
	await _refresh(controller, 4)
	var home_world: Vector2 = controller.call("_campaign_landed_craft_position", _craft_id)
	var home_grid: Vector2i = registry.call("world_to_grid", home_world)

	# --- B) Detailkarte entschlackt (H6)
	controller.call("_refresh_mission_dropship_panel")
	var details: Button = mission.get_node_or_null("TacticalUI/MissionDropshipPanel/CompactCard/Contents/Header/DetailsButton")
	if details != null: details.pressed.emit()
	await _refresh(controller, 3)
	controller.call("_refresh_mission_dropship_panel")
	await process_frame
	var essentials_ok := true
	for action in ["air_pilot_board", "air_start", "air_move", "air_land", "air_circle"]:
		var b: Button = _details_button(mission, action)
		essentials_ok = essentials_ok and b != null and b.is_visible_in_tree()
	_check(essentials_ok, "B: Detailkarte zeigt die noetigen Schiffsbefehle (Pilot einsteigen, Start, Fliegen, Landen, Kreisen)")
	var extras_hidden := true
	for action in ["air_fire", "air_cease", "air_radar", "air_role_cas", "air_role_air_defense", "air_role_clear"]:
		var b: Button = _details_button(mission, action)
		extras_hidden = extras_hidden and b != null and not b.is_visible_in_tree()
	_check(extras_hidden, "B: Feuer, Feuerstopp, Luftradar, CAS, Luftschutz, Kreisen aus liegen eingeklappt im Bereich 'Mehr'")
	var more: Button = null
	for candidate in mission.find_children("DetailsMoreToggle*", "Button", true, false):
		if String(candidate.get_meta("mission_dropship_craft_id", "")) == _craft_id: more = candidate
	_check(more != null and more.is_visible_in_tree() and more.text.begins_with("Mehr"), "B: Knopf 'Mehr' in der Detailkarte (%s)" % (more.text if more != null else "fehlt"))
	if more != null:
		more.pressed.emit()
		await _refresh(controller, 2)
		controller.call("_refresh_mission_dropship_panel")
		await process_frame
		var extras_shown := true
		for action in ["air_fire", "air_cease", "air_radar", "air_role_cas", "air_role_air_defense", "air_role_clear"]:
			var b: Button = _details_button(mission, action)
			extras_shown = extras_shown and b != null and b.is_visible_in_tree()
		_check(extras_shown, "B: nach 'Mehr' sind alle weiteren Schiffsbefehle da (keine Funktion entfernt)")
		more.pressed.emit()
		await _refresh(controller, 2)
	var dial_found := false
	for candidate in mission.find_children("DetailsApproachDial*", "", true, false):
		if String(candidate.get_meta("mission_dropship_craft_id", "")) == _craft_id: dial_found = true
	_check(dial_found, "B: Anflugrichtung in der Detailkarte als Wahlscheibe wie auf der Karte")
	var popup: PopupPanel = mission.get_node_or_null("TacticalUI/A5DropshipDetailsPopup")
	if popup != null: popup.hide()
	await _refresh(controller, 2)

	# --- A) Schiff waehlen, Band in einer Zeile
	controller.call("select_ship", _craft_id)
	await _refresh(controller, 4)
	var ys := {}
	for id in ["start", "move", "land", "circle", "drop", "board"]:
		var tile: Button = _tile_button(mission, id)
		if tile != null: ys[int(round(tile.global_position.y))] = true
	_check(ys.size() == 1, "A: alle sechs Schiffskacheln stehen in einer Zeile (Zeilenhoehen %s)" % str(ys.keys()))
	var info: Control = mission.get_node_or_null("TacticalUI/BottomDock/ShipCommandBand/ShipInfo") as Control
	var last_tile: Button = _tile_button(mission, "board")
	_check(info != null and last_tile != null and last_tile.get_global_rect().end.x <= info.get_global_rect().position.x + 0.5, "A: die sechste Kachel ueberdeckt die Schiffstafel nicht")

	# --- C) Start ueber das Band: Sprit sinkt sofort
	var f0: float = _fuel(simulation)
	print("PROBE_C fuel_before_start=", f0)
	var start_tile: Button = _tile_button(mission, "start")
	if start_tile != null: start_tile.pressed.emit()
	await _refresh(controller, 6)
	if not _check(bool(simulation.call("is_air_support_craft_airborne", _craft_id)), "C: Start ueber das Band (%s)" % str(controller.get("_last_command_text"))): await _end(); return
	var f1: float = _fuel(simulation)
	print("PROBE_C fuel_after_start=", f1)
	_check(f0 > 0.0 and f1 < f0 - 0.001, "C: der Start kostet Sprit (%.2f -> %.2f)" % [f0, f1])
	controller.call("_refresh_mission_dropship_panel")
	await _refresh(controller, 2)
	var state_text: String = _card_state_text(mission)
	_check(state_text.contains("In der Luft") and not state_text.contains("Abgesetzt"), "C: Schiffskarte zeigt in der Luft den Flugzustand (%s)" % state_text)

	# Weg von der Landezone fliegen (Rechtsklick = Kurs), damit "Landen" einen Anflug beginnt.
	var away: Vector2i = home_grid + Vector2i(8, 0)
	_check(await _right_click_grid(controller, view, registry, away), "C: Rechtsklick setzt Kurs")
	var f_course: float = _fuel(simulation)
	_check(f_course < f1 - 0.001, "C: der Flug ('Fliegen' per Rechtsklick) kostet Sprit (%.2f -> %.2f)" % [f1, f_course])
	for i in 90: await process_frame

	# --- D) ungueltige Stelle
	var bad: Vector2i = _find_site(controller, home_grid, 2, 16, false, [], 0)
	print("PROBE_D bad=", bad, " check=", _site_check(controller, bad))
	var site2: Vector2i = _find_site(controller, home_grid, 6, 16, true, [home_grid], 6)
	var land_tile: Button = _tile_button(mission, "land")
	if land_tile != null: land_tile.pressed.emit()
	await _refresh(controller, 2)
	var sortie_before: Dictionary = Dictionary(Dictionary(simulation.get("_air_support_sorties")).get(_craft_id, {})).duplicate()
	var f_bad_before: float = _fuel(simulation)
	var bad_clicked: bool = bad.x > -9999 and await _right_click_grid(controller, view, registry, bad)
	await _refresh(controller, 2)
	var sortie_after: Dictionary = Dictionary(Dictionary(simulation.get("_air_support_sorties")).get(_craft_id, {}))
	var marker: Dictionary = controller.call("get_ship_landing_refusal_marker") if controller.has_method("get_ship_landing_refusal_marker") else {}
	print("PROBE_D marker=", marker, " text=", controller.get("_last_command_text"))
	_check(bad_clicked and Vector2i(sortie_after.get("landing_grid", Vector2i.ZERO)) == Vector2i(sortie_before.get("landing_grid", Vector2i(1, 1))) and Vector2i(sortie_after.get("landing_grid", Vector2i.ZERO)) != bad, "D: ungueltige Stelle: keine neue Landestelle, kein Flug dorthin")
	_check(not marker.is_empty() and not String(marker.get("text", "")).is_empty() and String(controller.get("_last_command_text")).contains(String(marker.get("text", "#"))), "D: Grund wird genannt (Zielmarke rot mit Grund: %s)" % str(marker))
	var refused_entry := false
	for entry in Array(controller.call("_build_mission_dropship_visual_entries", false, Vector2.ZERO)):
		if String(Dictionary(entry).get("craft_id", "")) == _craft_id and String(Dictionary(entry).get("air_goal_kind", "")) == "refused": refused_entry = true
	_check(refused_entry, "D: die Ansicht bekommt die rote Zielmarke (air_goal_kind refused)")
	_check(absf(_fuel(simulation) - f_bad_before) < 0.001, "D: ungueltige Stelle kostet keinen Sprit")

	# --- E) gueltige zweite Stelle
	print("PROBE_E site2=", site2, " check=", _site_check(controller, site2))
	if not _check(site2.x > -9999, "E: eine gueltige zweite Landestelle gefunden (%s)" % str(site2)): await _end(); return
	var f_before_land: float = _fuel(simulation)
	_check(await _right_click_grid(controller, view, registry, site2), "E: Rechtsklick waehrend 'Landen' waehlt die neue Landestelle")
	await _refresh(controller, 2)
	var retarget: Dictionary = Dictionary(Dictionary(simulation.get("_air_support_sorties")).get(_craft_id, {}))
	_check(Vector2i(retarget.get("landing_grid", Vector2i.ZERO)) == site2, "E: die Landestelle ist jetzt das gewaehlte Feld (%s)" % str(retarget.get("landing_grid", "-")))
	_check(_fuel(simulation) < f_before_land - 0.001, "E: der Flug zur neuen Landestelle kostet Sprit (%.2f -> %.2f)" % [f_before_land, _fuel(simulation)])
	var goal_ok := false
	var pose: Dictionary = simulation.get_air_support_world_pose(_craft_id)
	goal_ok = String(pose.get("goal_kind", "")) == "land" and Vector2(pose.get("goal_position", Vector2.INF)).distance_to(registry.call("grid_to_world", site2)) < 4.0
	_check(goal_ok, "E: Zielmarke 'Landung' steht auf der neuen Stelle (%s)" % str(pose.get("goal_position", "-")))
	if not _check(await _wait_parked(controller, simulation, "E: Landung an der zweiten Stelle"), "E: Schiff landet an der zweiten Stelle (%s)" % str(controller.get("_last_command_text"))): await _end(); return
	await _refresh(controller, 4)
	var landed2: Vector2 = controller.call("_campaign_landed_craft_position", _craft_id)
	var site2_world: Vector2 = registry.call("grid_to_world", site2)
	print("PROBE_E landed2=", landed2, " site2_world=", site2_world, " home=", home_world)
	_check(landed2.distance_to(site2_world) < 2.0, "E: geparkte Lage ist die neue Stelle (%.1f px daneben)" % landed2.distance_to(site2_world))
	var mask: Dictionary = controller.call("get_ground_ship_blocked_cells")
	var near_new := false
	var near_home := false
	for cell in Array(mask.get("blocked_cells", [])):
		if _hex_distance(Vector2i(cell), site2) <= 2: near_new = true
		if _hex_distance(Vector2i(cell), home_grid) <= 1: near_home = true
	_check(bool(mask.get("ok", false)) and near_new and not near_home, "E: Bodenmaske liegt an der neuen Stelle, nicht mehr an der alten (neu %s, alt %s)" % [str(near_new), str(near_home)])
	var access: Dictionary = controller.call("get_campaign_ground_ship_access", _craft_id)
	_check(bool(access.get("ok", false)) and Vector2(access.get("position", Vector2.INF)).distance_to(site2_world) < 400.0, "E: Zugang zum Schiff an der neuen Stelle (%s)" % str(access))
	var state_ground: String = _card_state_text(mission)
	_check(not state_ground.contains("In der Luft"), "E: am Boden zeigt die Karte nicht mehr 'In der Luft' (%s)" % state_ground)

	# --- F) Trupp absetzen und aufnehmen an der zweiten Stelle
	var out: Dictionary = controller.call("request_campaign_crew_deployment", _craft_id)
	_check(bool(out.get("ok", false)), "F: Trupp absetzen an der zweiten Stelle (%s)" % str(out))
	var deployed_ok: bool = await _wait(func(): return _all_crew_deployed(controller) and Dictionary(controller.get("_runtime_activation_pending_fireteam_ids")).is_empty() and Dictionary(controller.get("_post_drop_security_pending_fireteam_ids")).is_empty(), 90000, "F: Trupp steht draussen")
	_check(deployed_ok, "F: Trupp ist an der zweiten Stelle abgesetzt")
	var far_units := 0
	var positions: Dictionary = controller.get("_deployed_unit_positions")
	for id in positions:
		if Vector2(positions[id]).distance_to(site2_world) > 6.0 * Vector2(registry.call("grid_to_world", Vector2i(1, 0))).distance_to(registry.call("grid_to_world", Vector2i.ZERO)): far_units += 1
	_check(deployed_ok and far_units == 0, "F: alle Abgesetzten stehen bei der zweiten Stelle (%d weit weg)" % far_units)
	# --- R) Rueckzug in der Luft mit Trupp draussen (Nachtrag): darf nicht festhaengen und niemanden zuruecklassen
	var r_start: Dictionary = simulation.request_air_support_takeoff(_craft_id)
	_check(bool(r_start.get("ok", false)), "R: Start mit Trupp draussen (Pilot an Bord) (%s)" % str(r_start))
	await _refresh(controller, 4)
	var return_button: Button = mission.get_node("TacticalUI/MissionDropshipPanel/CompactCard/Contents/Actions/return")
	_check(not return_button.is_visible_in_tree(), "R: in der Luft bietet die Schiffskarte keinen Rueckzug an")
	var deployed_before: int = Dictionary(controller.get("_deployed_unit_ids")).size()
	controller.call("_on_mission_dropship_return_pressed", _craft_id)
	await create_timer(0.6, true, false, true).timeout
	controller.call("_on_mission_dropship_return_pressed", _craft_id)
	await _refresh(controller, 6)
	print("PROBE_R text=", controller.get("_last_command_text"), " airborne=", simulation.call("is_air_support_craft_airborne", _craft_id), " deployed=", Dictionary(controller.get("_deployed_unit_ids")).size())
	_check(is_instance_valid(_flow.get("_active_mission")) and bool(simulation.call("is_air_support_craft_airborne", _craft_id)) and Dictionary(controller.get("_deployed_unit_ids")).size() == deployed_before, "R: Rueckzug in der Luft (auch direkt aufgerufen) tut nichts: Schiff bleibt in der Luft, Trupp bleibt, Einsatz laeuft")
	controller.call("_on_air_support_card_action", _craft_id, "land")
	_check(await _wait_parked(controller, simulation, "R: Landung zurueck an der zweiten Stelle"), "R: danach landet das Schiff wieder an der zweiten Stelle (nicht festgehaengt)")
	_check(Vector2(controller.call("_campaign_landed_craft_position", _craft_id)).distance_to(site2_world) < 2.0, "R: geparkt weiter an der zweiten Stelle")
	controller.call("clear_ship_selection", false)
	if not await _board_team(mission, controller): await _end(); return
	_check(true, "F: Trupp sitzt an der zweiten Stelle wieder auf")

	# --- G) wieder starten, fliegen, an einer dritten Stelle landen
	controller.call("select_ship", _craft_id)
	await _refresh(controller, 3)
	var g0: float = _fuel(simulation)
	start_tile = _tile_button(mission, "start")
	if start_tile != null: start_tile.pressed.emit()
	await _refresh(controller, 6)
	if not _check(bool(simulation.call("is_air_support_craft_airborne", _craft_id)), "G: zweiter Start an der zweiten Stelle"): await _end(); return
	_check(_fuel(simulation) < g0 - 0.001, "G: der zweite Start kostet Sprit (%.2f -> %.2f)" % [g0, _fuel(simulation)])
	var g_land: Dictionary = Dictionary(Dictionary(simulation.get("_air_support_sorties")).get(_craft_id, {}))
	_check(Vector2i(g_land.get("landing_grid", Vector2i.ZERO)) == site2, "G: die Landezone dieses Flugs ist die zweite Stelle (%s)" % str(g_land.get("landing_grid", "-")))
	var site3: Vector2i = _find_site(controller, site2, 6, 16, true, [site2, home_grid], 5)
	print("PROBE_G site3=", site3)
	if not _check(site3.x > -9999, "G: eine dritte Landestelle gefunden"): await _end(); return
	var g_fly: float = _fuel(simulation)
	_check(await _right_click_grid(controller, view, registry, site3), "G: Rechtsklick setzt Kurs Richtung dritte Stelle")
	_check(_fuel(simulation) < g_fly - 0.001, "G: der Flug kostet Sprit (%.2f -> %.2f)" % [g_fly, _fuel(simulation)])
	for i in 30: await process_frame
	land_tile = _tile_button(mission, "land")
	if land_tile != null: land_tile.pressed.emit()
	await _refresh(controller, 2)
	_check(await _right_click_grid(controller, view, registry, site3), "G: 'Landen' + Rechtsklick auf die dritte Stelle")
	if not _check(await _wait_parked(controller, simulation, "G: Landung an der dritten Stelle"), "G: Schiff landet an der dritten Stelle"): await _end(); return
	var landed3: Vector2 = controller.call("_campaign_landed_craft_position", _craft_id)
	_check(landed3.distance_to(registry.call("grid_to_world", site3)) < 2.0, "G: geparkt an der dritten Stelle")
	print("PROBE_G fuel_end=", _fuel(simulation), " start=", f0)
	await _end()

func _end() -> void:
	print("MISSION_SHIP_LANDING_H1 passed=%d failed=%d" % [_passed, _failed])
	await _finish()

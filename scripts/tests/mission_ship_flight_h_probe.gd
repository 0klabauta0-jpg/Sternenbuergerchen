extends "res://scripts/tests/mission_dropship_reland_probe.gd"
## Block H, Teil 1 (Spielfluss 01.12.2026): Schiff im Einsatz fliessend fliegen (H4), schneller (H7), als eigene Auswahl mit Schiffsband (H5),
## Knopf "Rueckzug" statt "Abheben" (H3). Echter Einsatz satellite_recovery wie mission_dropship_reland_probe.
##  A) Darstellung: Anzeigeposition des Schiffs aendert sich in (fast) jedem Bild, keine Spruenge, Nase zeigt in Flugrichtung, Kurven neigen.
##  B) Geschwindigkeit: Reiseflug mindestens doppelt so schnell wie vor dem Umbau (OLD_CRUISE).
##  C) Auswahl: Schiffskarte anklicken waehlt das Schiff (Band mit Schiffskacheln, Truppkacheln weg, Eckwinkel an der Karte); Esc/Truppwahl wechselt zurueck.
##  D) Der Rueckzug-Knopf der Schiffskarte heisst "Rueckzug".
##  E) Starten und Landen ueber das Band; Abgasspur nur sparsam und bei "Bewegungen reduzieren" aus.
## Schlusszeile: MISSION_SHIP_FLIGHT_H passed=N failed=M

## Hoechste Fahrt (Felder je Sekunde, Ebene) auf einer Strecke von 14 Feldern VOR dem Umbau, gemessen mit diesem Pruefer auf Stand eae3e23d0 (Kuerzel hf03).
const OLD_CRUISE: float = 1.3446

func _view(controller: Node) -> Node:
	return controller.call("_get_primary_3d_view")

func _ship_node(controller: Node) -> Node3D:
	var view: Node = _view(controller)
	if view == null: return null
	var nodes: Variant = view.get("_dropship_visual_nodes_by_id")
	if typeof(nodes) != TYPE_DICTIONARY: return null
	var node: Variant = Dictionary(nodes).get(_craft_id, null)
	return node as Node3D if node != null and is_instance_valid(node) else null

func _sel(controller: Node) -> String:
	return String(controller.call("get_selected_ship_id")) if controller.has_method("get_selected_ship_id") else "<fehlt>"

func _angle_diff(a: float, b: float) -> float:
	return absf(wrapf(a - b, -180.0, 180.0))

## Fliegt zu target_hex und misst je Bild Anzeige und Lage. Gibt zurueck: {frames, moving_frames, still_frames, max_step, median_step, yaw_ok, yaw_total, max_roll, max_pitch, speed (hoechste Sekundenmittel in Weltfeldern/s), samples}
func _fly_and_measure(controller: Node, simulation: Node, target_hex: Vector2i, seconds: float, tag: String) -> Dictionary:
	var move: Dictionary = simulation.request_air_support_move({"craft_id": _craft_id, "target_hex": target_hex, "request_id": "h-probe-move-" + tag})
	if not bool(move.get("ok", false)):
		return {"ok": false, "move": move}
	var view: Node = _view(controller)
	var steps: Array[float] = []
	var sim_trail: Array = [] # [t, world]
	var result := {"ok": true, "frames": 0, "moving_frames": 0, "still_frames": 0, "max_step": 0.0, "median_step": 0.0, "max_sim_step": 0.0, "goal_marker": false, "yaw_ok": 0, "yaw_total": 0, "max_roll": 0.0, "max_pitch": 0.0, "speed": 0.0}
	var best_speed := 0.0
	var hex_world: float = Vector2(view.call("_grid_float_to_world", Vector2(1.0, 0.0))).distance_to(Vector2(view.call("_grid_float_to_world", Vector2.ZERO)))
	var last_sim3 := Vector3.INF
	var last_pos := Vector3.INF
	var t0: int = Time.get_ticks_usec()
	var game_t := 0.0
	var last_us: int = t0
	while game_t < seconds:
		await process_frame
		var now_us: int = Time.get_ticks_usec()
		game_t += float(now_us - last_us) / 1000000.0 * Engine.time_scale
		last_us = now_us
		var pose: Dictionary = simulation.get_air_support_world_pose(_craft_id)
		var node: Node3D = _ship_node(controller)
		if pose.is_empty() or node == null: continue
		result.frames += 1
		if int(result.frames) >= 4 and int(result.frames) <= 24 and view != null:
			for child in Array(view.get("_drop_root").get_children()):
				if String(child.name).begins_with("AirGoalRing"): result["goal_marker"] = true
		sim_trail.append([game_t, Vector2(pose.position)])
		# Fahrt der Regeln in Feldern je Sekunde (Ebene: ein Feld = eine Einheit).
		var binding: Dictionary = simulation.call("_resolve_air_support_craft", _craft_id)
		if bool(binding.get("ok", false)): best_speed = maxf(best_speed, Vector2(binding.flight.get_snapshot().velocity_plane).length())
		var pos: Vector3 = node.position
		var sim3: Vector3 = view.call("_world_to_3d_position", Vector2(pose.position), 0.0)
		if last_sim3 != Vector3.INF:
			result.max_sim_step = maxf(float(result.max_sim_step), Vector2(sim3.x, sim3.z).distance_to(Vector2(last_sim3.x, last_sim3.z)))
		last_sim3 = sim3
		if last_pos != Vector3.INF:
			var step: float = Vector2(pos.x, pos.z).distance_to(Vector2(last_pos.x, last_pos.z))
			steps.append(step)
			# Schiff gilt als fliegend, wenn die Lage der Regeln sich ueber 0,5 s um mehr als ein halbes Feld aendert.
			var window_idx: int = sim_trail.size() - 1
			while window_idx > 0 and float(sim_trail[window_idx][0]) > game_t - 0.5: window_idx -= 1
			var moved: float = Vector2(sim_trail[-1][1]).distance_to(Vector2(sim_trail[window_idx][1]))
			if moved > 0.6 * hex_world:
				if step > 0.0005: result.moving_frames += 1
				else: result.still_frames += 1
				result.max_step = maxf(float(result.max_step), step)
				# Nase in Flugrichtung: erwartete Drehung aus der Flugbahn, sobald die Fahrt eine Sekunde laeuft.
				if game_t > 1.5 and view != null:
					var from_world: Vector2 = sim_trail[window_idx][1]
					var to_world: Vector2 = sim_trail[-1][1]
					var expected: float = float(view.call("_get_dropship_model_yaw", from_world, to_world, 0.0, {}))
					# Zielwinkel stimmt, wenn das Modell dem Weg entspricht; wegen Wertebereich nur die Abweichung zaehlen.
					result.yaw_total += 1
					if _angle_diff(node.rotation_degrees.y, expected) < 35.0: result.yaw_ok += 1
		last_pos = pos
		result.max_roll = maxf(float(result.max_roll), absf(node.rotation_degrees.z))
		result.max_pitch = maxf(float(result.max_pitch), absf(node.rotation_degrees.x))
	if not steps.is_empty():
		var moving_steps: Array = steps.filter(func(s): return s > 0.0005)
		moving_steps.sort()
		result.median_step = 0.0 if moving_steps.is_empty() else moving_steps[moving_steps.size() / 2]
	result.speed = best_speed
	return result

func _tile_button(mission: Node, id: String) -> Button:
	return mission.get_node_or_null("TacticalUI/BottomDock/ShipCommandBand/ShipTile_" + id) as Button

func _troop_tile(mission: Node, name: String) -> Button:
	return mission.get_node_or_null("TacticalUI/BottomDock/BottomMargin/BottomRow/CommandPanel/CommandMargin/CommandScroll/CommandVBox/CommandGrid/" + name) as Button

func _card_click(mission: Node) -> void:
	var card: Control = mission.get_node("TacticalUI/MissionDropshipPanel/CompactCard")
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	event.position = card.size * 0.5
	event.global_position = card.get_global_rect().get_center()
	card.gui_input.emit(event)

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
	if not await _board_team(mission, controller): await _end(); return
	await _refresh(controller, 4)

	# --- D) Rueckzug-Knopf
	var return_button: Button = mission.get_node("TacticalUI/MissionDropshipPanel/CompactCard/Contents/Actions/return")
	_check(return_button.text == "Rückzug" or return_button.text == "Rückzug?", "D: der Knopf des Rueckzugs heisst Rueckzug (Text '%s')" % return_button.text)
	_check(not return_button.text.contains("Abheben"), "D: nirgends 'Abheben' am Rueckzug-Knopf")

	# --- C) Schiff waehlen (Schiffskarte anklicken)
	var team_before: PackedStringArray = controller.get("_selected_fireteam_ids")
	_check(controller.has_method("select_ship") and controller.has_method("get_selected_ship_id"), "C: Controller bietet die Schiffsauswahl (select_ship / get_selected_ship_id)")
	_check(_tile_button(mission, "start") == null or not _tile_button(mission, "start").is_visible_in_tree(), "C: ohne Schiffswahl ist das Schiffsband nicht zu sehen")
	var move_tile: Button = _troop_tile(mission, "MoveButton")
	_check(move_tile != null and move_tile.is_visible_in_tree(), "C: ohne Schiffswahl sind die Truppkacheln da")
	_card_click(mission)
	await _refresh(controller, 4)
	_check(_sel(controller) == _craft_id, "C: Klick auf die Schiffskarte waehlt das Schiff (gewaehlt: %s)" % _sel(controller))
	var tile_ids: Array = ["start", "move", "land", "circle", "drop", "board"]
	var all_tiles_visible := true
	for id in tile_ids:
		var tile: Button = _tile_button(mission, id)
		all_tiles_visible = all_tiles_visible and tile != null and tile.is_visible_in_tree()
	_check(all_tiles_visible, "C: gewaehltes Schiff: alle sechs Schiffskacheln sind im Band sichtbar")
	_check(move_tile != null and not move_tile.is_visible_in_tree(), "C: gewaehltes Schiff: die Truppkacheln (Bewegen ...) sind weg")
	_check(Array(controller.get("_selected_fireteam_ids")).is_empty(), "C: gewaehltes Schiff: kein Trupp gewaehlt (%s)" % str(controller.get("_selected_fireteam_ids")))
	var card_node: Control = mission.get_node("TacticalUI/MissionDropshipPanel/CompactCard")
	_check(card_node.get_node_or_null("SelectionCorners") != null and (card_node.get_node("SelectionCorners") as Control).visible, "C: Schiffskarte hat die Amber-Eckwinkel")
	var start_tile: Button = _tile_button(mission, "start")
	var land_tile: Button = _tile_button(mission, "land")
	_check(start_tile != null and not start_tile.disabled, "C: am Boden ist 'Starten' benutzbar")
	_check(land_tile != null and land_tile.disabled and land_tile.tooltip_text.contains("Gerade nicht möglich"), "C: am Boden ist 'Landen' gesperrt und nennt den Grund im Hover")
	var info: Control = mission.get_node_or_null("TacticalUI/BottomDock/ShipCommandBand/ShipInfo") as Control
	var info_heading: Label = info.find_child("ShipInfoHeading", true, false) as Label if info != null else null
	_check(info != null and info.is_visible_in_tree() and info_heading != null and info_heading.text == "SCHIFFSBEFEHLE", "C: das Band traegt die Ueberschrift SCHIFFSBEFEHLE")
	var cap_ok := start_tile != null and start_tile.get_node_or_null("A5KeyCap") != null and (start_tile.get_node("A5KeyCap") as Label).text == "1"
	_check(cap_ok, "C: Tastenkappe '1' an der Kachel 'Starten'")
	_check(start_tile != null and start_tile.text == "Starten", "C: Kachel heisst 'Starten' (%s)" % (start_tile.text if start_tile != null else "-"))
	# Esc geht zurueck zum Trupp
	var esc := InputEventKey.new(); esc.keycode = KEY_ESCAPE; esc.pressed = true
	controller.call("_unhandled_input", esc)
	await _refresh(controller, 3)
	_check(_sel(controller) == "" and move_tile.is_visible_in_tree() and (start_tile == null or not start_tile.is_visible_in_tree()), "C: Esc waehlt das Schiff ab, Truppkacheln kommen zurueck")
	_check(controller.get("_selected_fireteam_ids") == team_before, "C: nach Esc ist der Trupp von vorher wieder gewaehlt (%s)" % str(controller.get("_selected_fireteam_ids")))
	_check(card_node.get_node_or_null("SelectionCorners") == null, "C: nach Esc keine Eckwinkel an der Schiffskarte")
	# Truppklick waehlt das Schiff ab
	_card_click(mission)
	await _refresh(controller, 3)
	controller.call("_set_selected_fireteams", PackedStringArray([_team_id]), false)
	await _refresh(controller, 3)
	_check(_sel(controller) == "" and move_tile.is_visible_in_tree(), "C: Wahl eines Trupps waehlt das Schiff ab")
	# Rahmen ziehen ueber das Schiff waehlt das Schiff
	var view: Node = _view(controller)
	var landed_world: Vector2 = controller.call("_campaign_landed_craft_position", _craft_id)
	var screen: Vector2 = view.call("world_to_screen_position", landed_world)
	print("PROBE_C screen=", screen, " world=", landed_world)
	controller.call("_apply_lasso_selection", Rect2(screen - Vector2(70, 70), Vector2(140, 140)), false)
	await _refresh(controller, 3)
	_check(_sel(controller) == _craft_id, "C: Rahmen ueber das Schiff waehlt das Schiff (%s)" % _sel(controller))
	if controller.has_method("clear_ship_selection"): controller.call("clear_ship_selection")
	await _refresh(controller, 3)
	_check(bool(controller.call("select_landed_craft_at_screen_position", screen)) and _sel(controller) == _craft_id, "C: Klick auf das Schiff in der Welt waehlt das Schiff")
	_check(controller.has_method("get_ship_world_marker_state") and bool(Dictionary(controller.call("get_ship_world_marker_state")).get("marker", false)), "C: Schiff in der Welt traegt die Auswahlmarke")

	# --- E) Starten ueber das Band (Schiff gewaehlt)
	await _refresh(controller, 3)
	start_tile = _tile_button(mission, "start")
	_check(start_tile != null and not start_tile.disabled, "E: Kachel 'Starten' benutzbar")
	if start_tile != null: start_tile.pressed.emit()
	await _refresh(controller, 8)
	_check(bool(simulation.call("is_air_support_craft_airborne", _craft_id)), "E: Starten ueber das Band: Schiff ist in der Luft (%s)" % str(controller.get("_last_command_text")))
	if not bool(simulation.call("is_air_support_craft_airborne", _craft_id)):
		# Auf dem Stand vor dem Umbau gibt es das Band nicht: Start ueber die Regeln, damit die Messung weiterlaeuft.
		simulation.request_air_support_takeoff(_craft_id)
	await _refresh(controller, 4)
	land_tile = _tile_button(mission, "land")
	_check(land_tile != null and not land_tile.disabled and start_tile != null and start_tile.disabled, "E: in der Luft ist 'Landen' benutzbar, 'Starten' gesperrt")
	_check(_sel(controller) == _craft_id and not move_tile.is_visible_in_tree(), "E: Band bleibt beim Schiff, auch in der Luft")

	# --- A/B) Fluessig, Drehung, Tempo
	var sorties: Dictionary = simulation.get("_air_support_sorties")
	var home_grid: Vector2i = Vector2i(Dictionary(sorties.get(_craft_id, {})).get("landing_grid", Vector2i.ZERO))
	for i in 20: await process_frame
	var leg1: Dictionary = await _fly_and_measure(controller, simulation, home_grid + Vector2i(14, 0), 7.0, "leg1")
	print("PROBE_A leg1=", leg1)
	_check(bool(leg1.get("ok", false)) and int(leg1.get("frames", 0)) > 12, "A: erste Flugstrecke gemessen (%s)" % str(leg1))
	var fluid: float = float(leg1.moving_frames) / maxf(float(leg1.moving_frames + leg1.still_frames), 1.0)
	_check(fluid >= 0.9, "A: die Anzeige bewegt sich in fast jedem Bild (%.2f der Bilder, noetig 0,90)" % fluid)
	_check(float(leg1.max_step) <= 2.2 * float(leg1.max_sim_step) + 0.05 and float(leg1.median_step) > 0.0, "A: keine Spruenge: groesster Schritt der Anzeige %.3f, groesster Schritt der Regeln im selben Bild %.3f" % [float(leg1.max_step), float(leg1.max_sim_step)])
	var yaw_share: float = float(leg1.yaw_ok) / maxf(float(leg1.yaw_total), 1.0)
	_check(int(leg1.yaw_total) > 10 and yaw_share >= 0.8, "A: die Nase zeigt in Flugrichtung (%d von %d Bildern)" % [int(leg1.yaw_ok), int(leg1.yaw_total)])
	_check(bool(leg1.get("goal_marker", false)), "H3: im Flug steht die Zielmarke (Ring) des Kurses auf der Karte")
	print("PROBE_B speed_cruise=", leg1.get("speed", 0.0), " old=", OLD_CRUISE)
	_check(OLD_CRUISE > 0.0 and float(leg1.get("speed", 0.0)) >= 2.0 * OLD_CRUISE, "B: Reiseflug mindestens doppelt so schnell (%.2f gegen alt %.2f Felder/s)" % [float(leg1.get("speed", 0.0)), OLD_CRUISE])
	var leg2: Dictionary = await _fly_and_measure(controller, simulation, home_grid + Vector2i(14, -12), 6.0, "leg2")
	print("PROBE_A leg2=", leg2)
	_check(float(leg2.get("max_roll", 0.0)) >= 1.0 and float(leg2.get("max_roll", 0.0)) <= 25.0, "A: in der Kurve neigt sich das Schiff (hoechste Neigung %.1f Grad, 1 bis 25)" % float(leg2.get("max_roll", 0.0)))
	_check(float(leg2.get("max_pitch", 0.0)) <= 12.0, "A: Nickwinkel bleibt klein (%.1f Grad)" % float(leg2.get("max_pitch", 0.0)))

	# Abgasspur
	var fx: Dictionary = view.call("get_air_fx_snapshot") if view.has_method("get_air_fx_snapshot") else {}
	print("PROBE_E fx=", fx)
	_check(not fx.is_empty() and int(fx.get("emitters", 0)) >= 1 and int(fx.get("particles", 0)) > 0 and int(fx.get("particles", 0)) <= 64, "E: Abgasspur sparsam: %s" % str(fx))
	_check(int(fx.get("materials", 99)) <= 2, "E: Abgasspur nutzt hoechstens zwei gemeinsame Materialien (%s)" % str(fx.get("materials", "-")))

	# --- Fliegen ueber das Band (Kachel) und Landen ueber das Band
	var tile_ctx: Dictionary = controller.call("select_tile_from_world_position_for_test", Vector2(controller.call("_campaign_landed_craft_position", _craft_id)) + Vector2(0, 0)) if false else {}
	var move_band: Button = _tile_button(mission, "move")
	_check(move_band != null and not move_band.disabled, "E: in der Luft ist 'Fliegen' benutzbar (%s)" % (move_band.tooltip_text if move_band != null else "-"))
	land_tile = _tile_button(mission, "land")
	if land_tile != null: land_tile.pressed.emit()
	var landed_again: bool = await _wait(func(): return not bool(simulation.call("is_air_support_craft_airborne", _craft_id)) and bool(controller.call("_is_parked_campaign_dropship", _craft_id)), 90000, "E: Landen ueber das Band")
	_check(landed_again, "E: Landen ueber das Band: Schiff steht wieder am Boden (%s)" % str(controller.get("_last_command_text")))

	# --- Bewegungen reduzieren: keine Abgasspur
	var motion := load("res://scripts/ui/ui_motion.gd")
	motion.set_reduced(true)
	if controller.has_method("select_ship") and bool(controller.call("select_ship", _craft_id)) and _tile_button(mission, "start") != null:
		_tile_button(mission, "start").pressed.emit()
	await _refresh(controller, 8)
	var reduced_move: Dictionary = simulation.request_air_support_move({"craft_id": _craft_id, "target_hex": home_grid + Vector2i(10, 0), "request_id": "h-probe-reduced"})
	for i in 90: await process_frame
	var fx_reduced: Dictionary = view.call("get_air_fx_snapshot") if view.has_method("get_air_fx_snapshot") else {}
	print("PROBE_E fx_reduced=", fx_reduced, " move=", reduced_move)
	_check(not fx_reduced.is_empty() and int(fx_reduced.get("emitting", 99)) == 0, "E: mit 'Bewegungen reduzieren' keine Abgasspur (%s)" % str(fx_reduced))
	motion.set_reduced(false)
	await _end()

func _end() -> void:
	print("MISSION_SHIP_FLIGHT_H passed=%d failed=%d" % [_passed, _failed])
	await _finish()

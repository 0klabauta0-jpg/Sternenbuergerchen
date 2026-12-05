extends "res://scripts/tests/orbit_quantum_flow_verifier.gd"
## L3/A6 (docs/tasks/LANDEN_KNOPF_L3_A6_2026_12_05.md): echte Kampagnenroute Basis -> Polisa-Orbit -> Anflug.
## A6: misst, wie lange das Schiff nach dem Laden der Station im Anflug bleibt, bevor die Karte "waiting" zeigt
## (vorher sind "Landezone wählen" und "Landen" gesperrt).
## L3: ein Klick auf eine Stelle, die die sieben Zellen besteht, deren Rumpf aber nicht passt, wird sofort abgelehnt
## (keine Landezone, Meldung im HUD); ein Klick auf das Deck macht "Landen" sofort frei.
## Wegwerfprofil: POLISA_TEST_PROFILE muss user:// enthalten. Schlusszeile: === RESULTS: N passed, M failed ===

const FIELD_LANDING = preload("res://scripts/mission/field_landing_contract.gd")
const HEX = preload("res://scripts/terrain/hex_grid.gd")
const SCAN_RADIUS := 14


func _run() -> void:
	var isolated_root := OS.get_environment("POLISA_TEST_PROFILE").simplify_path().replace("\\", "/").to_lower()
	var user_dir := OS.get_user_data_dir().simplify_path().replace("\\", "/").to_lower()
	if isolated_root.is_empty() or not user_dir.begins_with(isolated_root + "/"):
		printerr("FAIL: Test requires an isolated POLISA_TEST_PROFILE")
		quit(1); return
	load("res://scripts/meta/game_start_contract.gd").request_start(self, "campaign", "new")
	_flow = load("res://scenes/meta/meta_layer_test.tscn").instantiate()
	root.add_child(_flow)
	await process_frame
	_screen = _flow.get_node("HomebaseScreen")
	_runtime = _flow.get("_singleplayer_runtime")
	_craft_id = String(Dictionary(_screen.call("get_operations_snapshot").get("selected_craft", {})).get("id", ""))
	if not _check(not _craft_id.is_empty() and _board_real_crew(_runtime.call("get_base_personnel_runtime")), "Kampagne: Schiff und Trupp an Bord"):
		await _done(); return
	if not _check(_op("select_destination", {"location_id":"polisa", "job_id":""}).get("ok", false) and _op("start").get("ok", false)
			and _op("space_start_quantum", {"target_orbit_id":"polisa_orbit"}).get("ok", false), "Start und Sprung nach Polisa"):
		await _done(); return
	if not _check(await _wait(func(): return _space().get("orbit_id", "") == "polisa_orbit", 10000)
			and _op("space_begin_approach", {"location_id":"polisa"}).get("ok", false), "Polisa-Orbit erreicht, Anflug gestartet"):
		await _done(); return
	if not _check(await _wait(func(): return is_instance_valid(_flow.get("_active_mission")), 30000), "Station geladen"):
		await _done(); return
	_flow.call("_show_mission")
	var mission: Node = _flow.get("_active_mission")
	var controller: Node = mission.get_node("TacticalController")
	var loaded_msec := Time.get_ticks_msec()
	var waited := await _wait(func(): return controller.call("_find_mission_dropship_card_entry", _craft_id).get("state", "") == "waiting", 45000)
	var waiting_msec := Time.get_ticks_msec() - loaded_msec
	print("A6 anflug_bis_waiting_ms=", waiting_msec, " time_scale=", Engine.time_scale)
	if not _check(waited, "A6: Karte erreicht 'waiting' (nach %d ms)" % waiting_msec):
		await _done(); return
	var map = controller.call("_get_active_mission_terrain_map_data_for_readability")
	var registry: Node = controller.call("_get_terrain_registry")
	var view: Node = mission.get_node("Primary3DView")
	var pad_marker: Vector2 = map.get_marker_position("polisa_pad_01")
	var pad: Variant = FIELD_LANDING.authored_deck_center(map, registry, pad_marker)
	_check(pad is Vector2, "Deck polisa_pad_01 liegt in einem Stationsdeck")
	# L3: Stelle suchen, die die sieben Zellen besteht, deren Rumpf aber nicht passt (ausserhalb jedes Decks).
	var craft: Dictionary = controller.call("_find_mission_dropship_card_entry", _craft_id)
	var center_cell: Vector2i = registry.call("world_to_grid", pad_marker)
	var bad_position := Vector2.INF
	for radius in range(1, SCAN_RADIUS + 1):
		for q in range(-radius, radius + 1):
			for r in range(-radius, radius + 1):
				var cell := center_cell + Vector2i(q, r)
				if HEX.distance(center_cell, cell) != radius: continue
				var world: Vector2 = registry.call("grid_to_world", cell)
				if FIELD_LANDING.authored_deck_center(map, registry, world) is Vector2: continue
				if not bool(FIELD_LANDING.validate(registry, cell, []).get("ok", false)): continue
				if bool(controller.call("_validate_ground_ship_pose", craft, world, false).get("ok", false)): continue
				bad_position = world
				break
			if bad_position.is_finite(): break
		if bad_position.is_finite(): break
	if _check(bad_position.is_finite(), "L3: Stelle gefunden, die sieben Zellen besteht, deren Rumpf aber nicht passt"):
		controller.call("_on_mission_dropship_card_set_lz_pressed", _craft_id)
		view.call("focus_world_position", bad_position)
		await process_frame
		var accepted: bool = controller.call("_place_lz_from_screen_position", view.call("world_to_screen_position", bad_position))
		var after: Dictionary = controller.call("_find_mission_dropship_card_entry", _craft_id)
		var message := String(controller.get("_last_command_text"))
		print("L3 stelle=", registry.call("world_to_grid", bad_position), " angenommen=", accepted, " meldung=", message)
		_check(not accepted and not bool(after.get("has_lz_position", false)), "L3: Klick auf die Stelle wird sofort abgelehnt, keine Landezone gesetzt")
		_check(not message.is_empty() and not message.contains(" SET "), "L3: HUD nennt den Grund ('%s')" % message)
	if pad is Vector2:
		controller.call("_on_mission_dropship_card_set_lz_pressed", _craft_id)
		view.call("focus_world_position", pad)
		await process_frame
		var placed: bool = controller.call("_place_lz_from_screen_position", view.call("world_to_screen_position", pad))
		var card: Dictionary = controller.call("_find_mission_dropship_card_entry", _craft_id)
		_check(placed and bool(card.get("has_lz_position", false)), "L3: Klick auf das Deck setzt die Landezone (%s)" % controller.get("_last_command_text"))
		_check(bool(controller.call("_can_request_mission_dropship_card_drop", card)), "A6: 'Landen' ist direkt nach dem Klick frei (state=%s)" % card.get("state", ""))
	await _done()


func _done() -> void:
	if is_instance_valid(_flow): _flow.queue_free()
	await process_frame
	await process_frame
	print("=== RESULTS: %d passed, %d failed ===" % [_passed, _failed])
	quit(1 if _failed else 0)

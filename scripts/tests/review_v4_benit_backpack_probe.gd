extends "res://scripts/tests/orbit_quantum_flow_verifier.gd"
## Real V4 free visit after crafting the mining tool. The ordinary Polisar
## service provides a backpack so that the tool can move to a personal container.

const GUARD := preload("res://scripts/tests/review2_isolated_user_guard.gd")
const START := preload("res://scripts/meta/game_start_contract.gd")
const SLOT := preload("res://scripts/meta/campaign_v4_solo_slot.gd")
const MAP := preload("res://scripts/terrain/terrain_map_data.gd")
const STATION := "station:polisa:lift"
const LEADER := "campaign_leader"
const BAG := "unit:campaign_leader:backpack"


func _run() -> void:
	var source := OS.get_environment("SB_BENIT_TOOL_USER")
	var original := source.path_join("campaigns/blankenstein_v4/checkpoint_v2.json")
	var initial_hash := FileAccess.get_sha256(SLOT.HOME_PATH)
	if not GUARD.verdict_from_environment().get("ok", false) or source.is_empty() or initial_hash.is_empty() or initial_hash != FileAccess.get_sha256(original):
		quit(2)
		return
	if not START.request_v4_solo_experimental(self, "continue").get("ok", false):
		quit(2)
		return
	_flow = load("res://scenes/meta/meta_layer_test.tscn").instantiate()
	root.add_child(_flow)
	current_scene = _flow
	await process_frame
	_screen = _flow.get_node_or_null("HomebaseScreen")
	_runtime = _flow.get("_singleplayer_runtime")
	if _check(is_instance_valid(_runtime) and is_instance_valid(_screen) and String(_flow.get("_campaign_start").get("error_message")).is_empty(), "actual V4 tool save restores"):
		var craft: Dictionary = _screen.call("get_operations_snapshot").get("selected_craft", {})
		_craft_id = String(craft.get("id", ""))
		if _check(_craft_id == "dropship_1" and _item_count(_hold(), "mining_tool") == 1, "the crafted mining tool starts aboard the original craft"):
			var controller := await _land_at_polisar()
			if is_instance_valid(controller) and await _load_backpack_from_station() and await _fly_home(controller):
				_equip_mining_loadout()
	_check(FileAccess.get_sha256(original) == initial_hash, "source tool checkpoint stays unchanged")
	if is_instance_valid(_flow):
		_flow.process_mode = Node.PROCESS_MODE_DISABLED
		_flow.queue_free()
	await process_frame
	await process_frame
	print("V4_BENIT_BACKPACK ", _passed, "/", _failed)
	quit(1 if _failed else 0)


func _land_at_polisar() -> Node:
	var fuel: float = _supply().fuel_by_craft_id.get(_craft_id, 0)
	if fuel < 40.0 and not _request("refuel", {"amount": 40.0 - fuel}):
		return null
	if not _request("select_destination", {"location_id": "polisa", "job_id": ""}) or not _request("start"):
		return null
	if not await _wait_here(func(): return _space().get("orbit_id") == "moon_orbit", 60000, "reach actual home orbit"):
		return null
	if not _request("space_start_quantum", {"target_orbit_id": "polisa_orbit"}):
		return null
	if not await _wait_here(func(): return _space().get("orbit_id") == "polisa_orbit", 90000, "reach actual Polisar orbit"):
		return null
	if not _request("space_begin_approach", {"location_id": "polisa"}):
		return null
	if not await _wait_here(func(): return is_instance_valid(_flow.get("_active_mission")), 90000, "load actual Polisar scene"):
		return null
	_flow.call("_show_mission")
	var mission: Node = _flow.get("_active_mission")
	var controller: Node = mission.get_node("TacticalController")
	if not await _wait_here(func(): return controller.call("_find_mission_dropship_card_entry", _craft_id).get("state") == "waiting", 90000, "station approach reaches normal pad selection"):
		return null
	var map = MAP.load_from_file("res://maps/polisa_station.json")
	var pad: Vector2 = map.get_marker_position("polisa_pad_01")
	controller.call("_on_mission_dropship_card_approach_pressed", _craft_id, "NW")
	var view: Node = mission.get_node("Primary3DView")
	view.call("focus_world_position", pad)
	controller.call("_on_mission_dropship_card_set_lz_pressed", _craft_id)
	if not _check(controller.call("_place_lz_from_screen_position", view.call("world_to_screen_position", pad)), "choose actual Polisar deck 01 from NW"):
		return null
	controller.call("_on_mission_dropship_card_drop_pressed", _craft_id)
	if not await _wait_here(func(): return controller.call("_is_parked_campaign_dropship", _craft_id), 45000, "ship physically lands at Polisar"):
		print("POLISAR_PAD_DIAGNOSTIC pad=", pad, " can_land=", controller.call("_prepare_ground_ship_landing", _craft_id, {"resolved_lz_position": pad}), " card=", controller.call("_find_mission_dropship_card_entry", _craft_id), " notice=", controller.get("_last_command_text"))
		return null
	var landing: Dictionary = Dictionary(controller.get("_field_landing_by_craft")).get(_craft_id, {})
	var card: Dictionary = controller.call("_find_mission_dropship_card_entry", _craft_id)
	var parked_projection: Dictionary = view.call("get_station_craft_body_projection", card)
	var ground_profile: Dictionary = landing.get("ground_body_profile", {})
	if not _check(Vector2(landing.get("resolved_lz_position", Vector2.INF)).is_equal_approx(pad)
		and is_equal_approx(float(ground_profile.get("yaw_degrees", NAN)), float(parked_projection.get("yaw_degrees", NAN))),
		"landed Cutlass is centered and oriented on actual deck 01"):
		return null
	var crew: PackedStringArray = controller.call("_campaign_craft_crew_ids", _craft_id)
	var pilot_id := String(card.get("pilot_unit_id", ""))
	var pilot_stays := not bool(controller.call("_is_pilot_disembark_selected", _craft_id))
	var passengers: PackedStringArray = crew.duplicate()
	if pilot_stays and passengers.has(pilot_id):
		passengers.remove_at(passengers.find(pilot_id))
	var simulation: Node = mission.get_node("SimulationRoot")
	if not await _wait_here(func():
		for id in passengers:
			if Dictionary(simulation.get_hex_unit_state(id)).is_empty():
				return false
		return not passengers.is_empty(), 60000, "actual Polisar ground owner receives the disembarking crew"):
		return null
	if pilot_stays:
		if not _check(Dictionary(simulation.get_hex_unit_state(pilot_id)).is_empty()
			and Array(card.get("embarked_unit_ids", [])).has(pilot_id), "pilot stays aboard by default"):
			return null
	var hull: Dictionary = controller.call("get_ground_ship_blocked_cells")
	for id in passengers:
		var actor_cell: Vector2i = simulation.get_hex_unit_state(id).grid
		if not _check(hull.get("ok", false) and not Array(hull.get("blocked_cells", [])).has(actor_cell),
			"disembarked person %s stands outside the hull" % id):
			return null
	return controller


func _load_backpack_from_station() -> bool:
	_flow.call("select_location_view_craft", "polisa", _craft_id)
	_flow.call("_refresh_singleplayer_services")
	var station: Node = _flow.get("_polisa_station_screen")
	if not _check(is_instance_valid(station) and _runtime.call("get_polisa_snapshot").get("service_ready", false), "landed craft has a normal Polisar service"):
		return false
	var credits: int = _supply().credits
	var before := _item_count(STATION, "backpack")
	station.call("_request", "buy", {"offer_id": "polisa_backpack", "quantity": 1})
	if not _check(_item_count(STATION, "backpack") == before + 1 and _supply().credits == credits - 40, "normal service sells the backpack into the Polisar lift for 40 Credits"):
		return false
	var transfer: Dictionary = _runtime.call("request_operation", "cargo_transfer_all", {"source_container_id": STATION, "destination_container_id": _hold(), "request_id": "real-v4-backpack-from-polisar"})
	if not _check(transfer.get("ok", false), "normal lift transfer starts: " + str(transfer)):
		return false
	return await _wait_here(func(): return _item_count(_hold(), "backpack") == 1 and _item_count(STATION, "backpack") == before, 60000, "physical lift transfer loads the purchased backpack aboard")


func _fly_home(controller: Node) -> bool:
	var board: Dictionary = controller.call("request_selected_team_boarding")
	if not _check(board.get("ok", false), "selected team receives the normal walk-to-ship order: " + str(board)):
		return false
	if not await _wait_here(func(): return controller.call("get_campaign_pilot_flight_guard", _craft_id).get("ok", false), 90000, "crew walks to the deck and boards through the ship access"):
		return false
	var return_command: Dictionary = _runtime.call("request_operation", "return_homebase", {"craft_id": _craft_id, "service_location_id": "polisa"})
	if not _check(return_command.get("ok", false), "station departure accepts: " + str(return_command)):
		return false
	if not await _wait_here(func(): return _space().get("phase") == "orbit" and _space().get("orbit_id") == "polisa_orbit", 90000, "reach Polisar departure orbit"):
		return false
	if not _request("space_start_quantum", {"target_orbit_id": "moon_orbit"}):
		return false
	if not await _wait_here(func(): return _space().get("orbit_id") == "moon_orbit", 90000, "reach original moon orbit"):
		return false
	if not _request("space_land_homebase"):
		return false
	return await _wait_here(func(): return _space().get("phase") == "grounded" and _flow.get("_active_mission") == null, 90000, "actually land home and release station scene")


func _equip_mining_loadout() -> void:
	if not _request("inventory_equip", {"unit_id": LEADER, "source_container_id": _hold(), "slot": "backpack", "item_id": "backpack"}):
		return
	if not _check(int(_supply().inventory[BAG].capacity) == 12, "purchased backpack grants normal personal capacity"):
		return
	if not _request("inventory_transfer", {"unit_id": LEADER, "source_container_id": _hold(), "destination_container_id": BAG, "item_id": "mining_tool", "amount": 1}):
		return
	if _check(_item_count(BAG, "mining_tool") == 1 and _item_count(_hold(), "mining_tool") == 0, "the exact crafting output now occupies the miner's backpack"):
		var saved: Dictionary = _flow.call("request_campaign_save")
		_check(saved.get("ok", false) and _item_count(BAG, "mining_tool") == 1, "normal save preserves the prepared mining gear: " + str(saved.get("reason", "")))


func _request(operation: String, payload: Dictionary = {}) -> bool:
	var result := _op(operation, payload)
	return _check(result.get("ok", false), operation + ": " + str(result))


func _wait_here(predicate: Callable, timeout_ms: int, label: String) -> bool:
	return _check(await _wait(predicate, timeout_ms), label)


func _supply() -> Dictionary:
	return _runtime.get("_supply").get_supply_snapshot()


func _hold() -> String:
	return "craft:" + _craft_id


func _item_count(container: String, id: String) -> int:
	return int(_supply().get("inventory", {}).get(container, {}).get("items", {}).get(id, 0))

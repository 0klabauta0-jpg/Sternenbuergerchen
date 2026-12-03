extends "res://scripts/tests/review_v4_benit_natural_delivery_probe.gd"
## Physically mine the standard A-Benit vein on a free visit from the earned
## V4 backpack checkpoint. Use only its normal campaign orders and inventory.

const SITE := "iron_ridge_01"
const LEADER := "campaign_leader"
const BAG := "unit:campaign_leader:backpack"
const ORE := "a_benit"
const SATELLITE := "satellite_crash"
const MAP_PATH := "res://maps/satellite_crash_site.json"
const SEED_HASH := "09604992115040626c65f1959bf048d228187be334d0e7631e152e7942f3d16d"


func _run() -> void:
	var source := OS.get_environment("SB_BENIT_MINING_USER")
	var original := source.path_join("campaigns/blankenstein_v4/checkpoint_v2.json")
	if not ISO.verdict_from_environment().get("ok", false) or source.is_empty() or FileAccess.get_sha256(V4SLOT.HOME_PATH) != SEED_HASH or FileAccess.get_sha256(original) != SEED_HASH:
		quit(2)
		return
	if not V4START.request_v4_solo_experimental(self, "continue").get("ok", false):
		quit(2)
		return
	_flow = FLOW.instantiate()
	root.add_child(_flow)
	current_scene = _flow
	await process_frame
	_screen = _flow.get_node_or_null("HomebaseScreen")
	_runtime = _flow.get("_singleplayer_runtime")
	if _check(is_instance_valid(_runtime) and is_instance_valid(_screen) and _screen.has_method("get_operations_snapshot") and String(_flow.get("_campaign_start").get("error_message")).is_empty(), "actual equipped V4 save restores"):
		await _mine_and_return()
	_check(FileAccess.get_sha256(original) == SEED_HASH, "the equipment source checkpoint remains untouched")
	for name: String in ["checkpoint_v1.json", "active_checkpoint_v1.json", "pending_total_loss_v1.json"]:
		var relative := "campaigns/introduction/" + name
		_check(FileAccess.get_sha256("user://" + relative) == FileAccess.get_sha256(source.path_join(relative)), "Introduction remains untouched: " + name)
	await _finish()


func _mine_and_return() -> void:
	var ops: Dictionary = _screen.call("get_operations_snapshot")
	_craft_id = String(ops.selected_craft.get("id", ""))
	_pilot_id = String(ops.selected_craft.get("pilot_id", ""))
	_team_id = "ft1"
	for team: Dictionary in ops.fireteams:
		if String(team.get("id")) == _team_id:
			for member: Dictionary in team.get("members", []):
				_crew_ids.append(String(member.id))
	var supply: RefCounted = _runtime.get("_supply")
	var stock: RefCounted = supply.get_location_resources(SATELLITE)
	var vein: Dictionary = stock.get_site_snapshot(SITE)
	var seeds: Dictionary = supply.get_supply_snapshot()
	if not _check(_base_crew_ready() and _crew_ids.size() == 2 and _pilot_id == "campaign_pilot" and _amount(BAG, "mining_tool") == 1 and _amount(BAG, ORE) == 0 and int(vein.get("remaining", 0)) == 8,
		"original crew aboard, equipped tool and original unmined eight units"):
		return
	if not _home_command("refuel", {"amount": 40.0 - float(seeds.fuel_by_craft_id[_craft_id])}):
		return
	if not _home_command("select_destination", {"location_id": SATELLITE, "job_id": ""}):
		return
	if not await _launch_and_land("satellite_crash_visit", MAP_PATH):
		return
	var mission: Node = _flow.get("_active_mission")
	var controller: Node = mission.get_node("TacticalController")
	var terrain: Node = mission.get_node("TerrainRegistry")
	var leader: Node2D = mission.get_node("UnitRegistry").call("get_unit", LEADER)
	if not _check(is_instance_valid(leader) and not mission.get_node("SimulationRoot").call("get_hex_unit_state", LEADER).is_empty(),
		"the equipped leader is physically bound to the satellite ground owner"):
		return
	controller.call("_set_selected_fireteams", PackedStringArray([_team_id]), false)
	var grid: Array = vein.grid
	var target: Vector2 = terrain.call("grid_to_world", Vector2i(grid[0], grid[1]))
	var resources: Node = mission.get_node("LocationResources")
	if not _move_team(controller, target, "move toward original A-Benit vein"):
		return
	if not await _wait(func(): return Dictionary(resources.call("_use_guard", SITE, leader)).get("ok", false),
		120000, "the tool-equipped leader physically reaches usable range and sightline"):
		print("V4_BENIT_MINE_APPROACH target=", target, " leader=", leader.global_position, " guard=", resources.call("_use_guard", SITE, leader))
		return
	var mine: Dictionary = resources.call("request_use", SITE)
	if not _check(mine.get("ok", false) and resources.call("get_snapshot").get("active_use", {}).get("unit_id") == LEADER,
		"the real resource button binds the timed work to the equipped leader: " + str(mine)):
		return
	if not await _wait(func(): return int(stock.get_site_snapshot(SITE).remaining) == 0 and _amount(BAG, ORE) == 8,
		45000, "actual mining exhausts the vein and awards eight A-Benit to the miner's backpack"):
		print("V4_BENIT_MINE_USE ", resources.call("get_snapshot"), " source=", stock.get_site_snapshot(SITE), " bag=", _supply().inventory[BAG])
		return
	_check(_amount(BAG, "mining_tool") == 1, "mining retains the physical tool")
	if not await _load_ship_cargo(controller, leader):
		return
	if not await _return_real_home(controller):
		return
	_check(int(stock.get_site_snapshot(SITE).remaining) == 0 and _amount("craft:" + _craft_id, ORE) == 8 and _amount(BAG, ORE) == 0,
		"actual home ship carries eight mined units and source remains depleted")
	var saved: Dictionary = _flow.call("request_campaign_save")
	_check(saved.get("ok", false) and FileAccess.get_sha256(V4SLOT.HOME_PATH) != SEED_HASH, "ordinary home checkpoint commits mined stock and cargo: " + str(saved.get("reason", "")))


func _load_ship_cargo(controller: Node, leader: Node2D) -> bool:
	var transfer := {"unit_id": LEADER, "source_container_id": BAG, "destination_container_id": "craft:" + _craft_id, "item_id": ORE, "amount": 8}
	var access: Dictionary = controller.call("get_campaign_ground_ship_access", _craft_id)
	var ship: Vector2 = controller.call("_campaign_landed_craft_position", _craft_id)
	if not _check(access.get("ok", false) and Vector2(access.position).distance_to(ship) > 128.0,
		"actual hex entrance is outside the old hull-center radius"):
		return false
	var refused: Dictionary = _screen.call("request_operation", "inventory_transfer", _with_craft(transfer))
	if not _check(refused.get("reason", "") == "inventory_access" and _amount(BAG, ORE) == 8,
		"field owner refuses remote unloading without consuming anything"):
		return false
	if not _move_team(controller, access.position, "real group returns to the ship access"):
		return false
	if not await _wait(func(): return controller.call("is_campaign_unit_at_ship_access", _craft_id, leader),
		120000, "miner reaches the logical boarding area"):
		return false
	if not _home_command("inventory_transfer", transfer):
		return false
	return _check(_amount(BAG, ORE) == 0 and _amount("craft:" + _craft_id, ORE) == 8,
		"normal field cargo command transfers all eight mined units")


func _return_real_home(controller: Node) -> bool:
	var extraction: Dictionary = controller.call("request_campaign_extraction", _craft_id)
	if not _check(extraction.get("ok", false), "normal extraction button accepts the live crew: " + str(extraction)):
		return false
	var expected := _crew_ids.duplicate()
	expected.append(_pilot_id)
	if not await _wait(func():
		var aboard: Dictionary = controller.get("_embarked_unit_ids")
		var simulation: Node = controller.get_node("../SimulationRoot")
		for id in expected:
			if not aboard.has(id) or not Dictionary(simulation.get_hex_unit_state(id)).is_empty():
				return false
		return true, 60000, "both ft1 members and the pilot actually board the landed ship"):
		print("V4_BENIT_BOARDING_STATUS ", controller.call("get_campaign_pilot_flight_guard", _craft_id))
		return false
	var departed: Dictionary = _runtime.call("request_operation", "return_homebase", {"craft_id": _craft_id})
	if not departed.get("ok", false) and departed.get("reason") in ["pilot_boarding_pending", "crew_boarding_pending"]:
		if not await _wait(func(): return controller.call("get_campaign_pilot_flight_guard", _craft_id).get("ok", false), 60000, "physical crew finishes boarding"):
			return false
		departed = _runtime.call("request_operation", "return_homebase", {"craft_id": _craft_id})
	if not _check(departed.get("ok", false), "normal home departure accepted: " + str(departed)):
		return false
	var orbit: String = _space().get("location_orbits", {}).get(SATELLITE, "")
	if not await _wait(func(): return _space().get("phase") == "orbit" and _space().get("orbit_id") == orbit, 90000, "ship actually reaches satellite departure orbit"):
		return false
	if not _home_command("space_start_quantum", {"target_orbit_id": "moon_orbit"}):
		return false
	if not await _wait(func(): return _space().get("phase") == "orbit" and _space().get("orbit_id") == "moon_orbit", 90000, "ship reaches original home orbit"):
		return false
	if not _home_command("space_land_homebase"):
		return false
	return await _wait(func(): return _space().get("phase") == "grounded" and _flow.get("_active_mission") == null, 90000, "ship physically lands at home and leaves the satellite scene")



func _home_command(operation: String, payload: Dictionary = {}) -> bool:
	var result: Dictionary = _screen.call("request_operation", operation, _with_craft(payload))
	return _check(result.get("ok", false), operation + ": " + str(result))


func _with_craft(payload: Dictionary) -> Dictionary:
	var data := payload.duplicate()
	data["craft_id"] = _craft_id
	return data


func _move_team(controller: Node, target: Vector2, label: String) -> bool:
	controller.call("_create_waypoints_for_selected_fireteams", target, true)
	return _check(controller.call("execute_selected_fireteam_orders"), label)


func _amount(container: String, item: String) -> int:
	return int(_supply().get("inventory", {}).get(container, {}).get("items", {}).get(item, 0))

func _wait(predicate: Callable, milliseconds: int, label: String) -> bool:
	# Leave more wall time for real loading and movement on a busy machine.
	return await super._wait(predicate, maxi(milliseconds, 120000), label)


func _finish() -> void:
	if is_instance_valid(_flow):
		_flow.process_mode = Node.PROCESS_MODE_DISABLED
		_flow.queue_free()
	await process_frame
	await process_frame
	print("V4_BENIT_STANDARD_MINING ", _passed, "/", _failed)
	quit(1 if _failed else 0)

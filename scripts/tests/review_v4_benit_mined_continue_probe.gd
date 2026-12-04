extends "res://scripts/tests/review_v4_benit_home_continue_probe.gd"
## Restore the newly mined cargo in a fresh Godot process.

const EQUIPPED_HOME_HASH := "09604992115040626c65f1959bf048d228187be334d0e7631e152e7942f3d16d"
const ORE := "a_benit"
const LEADER_BAG := "unit:campaign_leader:backpack"


func run() -> void:
	var source := OS.get_environment("SB_BENIT_MINING_USER")
	var original := source.path_join("campaigns/blankenstein_v4/checkpoint_v2.json")
	var home_hash := FileAccess.get_sha256(SLOT.HOME_PATH)
	if not GUARD.verdict_from_environment().get("ok", false) or source.is_empty() \
		or FileAccess.get_sha256(original) != EQUIPPED_HOME_HASH or home_hash.is_empty() or home_hash == EQUIPPED_HOME_HASH:
		quit(2)
		return
	if not START.request_v4_solo_experimental(self, "continue").get("ok", false):
		quit(2)
		return
	var flow := FLOW.instantiate()
	root.add_child(flow)
	current_scene = flow
	await process_frame
	var runtime: Node = flow.get("_singleplayer_runtime")
	if check_restore(flow, runtime):
		var supply: RefCounted = runtime.get("_supply")
		var inventory: Dictionary = supply.get_supply_snapshot().inventory
		var stock: RefCounted = supply.get_location_resources("satellite_crash")
		check(int(stock.get_site_snapshot("iron_ridge_01").remaining) == 0, "fresh Continue retains depletion of the original A-Benit vein")
		check(int(inventory["craft:dropship_1"].items.get(ORE, 0)) == 8, "eight mined units are still in ship cargo")
		check(not inventory[LEADER_BAG].items.has(ORE) and int(inventory[LEADER_BAG].items.get("mining_tool", 0)) == 1,
			"the miner retains the equipped tool and cargo is not duplicated")
		var fleet: Dictionary = runtime.call("get_space_travel_snapshot")
		check(int(fleet.system_version) == 4 and fleet.phase == "grounded" and fleet.location_id == "homebase",
			"the V4 ship still stands at home")
		var personnel: Node = runtime.call("get_base_personnel_runtime")
		var people: Dictionary = {}
		for person: Dictionary in personnel.call("get_snapshot").get("units", []):
			people[person.unit_id] = person.status == "aboard" and person.craft_id == "dropship_1"
		check(people == {"campaign_leader": true, "campaign_outpost_recruit": true, "campaign_pilot": true},
			"both fireteam members and the pilot are still aboard at home")
		check(flow.get("_active_mission") == null and not FileAccess.file_exists(SLOT.ACTIVE_PATH),
			"no superseded satellite mission is active")
	for name: String in OLD:
		var relative := "campaigns/introduction/" + name
		var hash := FileAccess.get_sha256("user://" + relative)
		check(not hash.is_empty() and hash == FileAccess.get_sha256(source.path_join(relative)), "Introduction remains untouched: " + name)
	check(FileAccess.get_sha256(SLOT.HOME_PATH) == home_hash and FileAccess.get_sha256(original) == EQUIPPED_HOME_HASH,
		"Continue preserves both checkpoint files byte for byte")
	flow.process_mode = Node.PROCESS_MODE_DISABLED
	flow.queue_free()
	await process_frame
	await process_frame
	print("V4_BENIT_MINED_CONTINUE %d/%d" % [passed, failed])
	quit(1 if failed else 0)


func check_restore(flow: Node, runtime: Node) -> bool:
	var start: Variant = flow.get("_campaign_start")
	var restored := is_instance_valid(runtime) and start != null and String(start.get("error_message")).is_empty()
	check(restored, "the fresh Godot process restores the actual mined home checkpoint")
	return restored

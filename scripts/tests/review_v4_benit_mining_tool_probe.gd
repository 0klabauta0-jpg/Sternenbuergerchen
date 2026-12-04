extends "res://scripts/tests/review_v4_benit_home_continue_probe.gd"
## Continue a real post-delivery save; exercise the normal workshop and cargo
## operations in one process, then check the saved result in a fresh process.

const SOURCE_HASH := "4704a9aa791a107ee4226493d4e4cb06696269835e3e64f20d14650e1efd7951"
const TOOL := "mining_tool"
const BASE := "base:homebase"
const CRAFT := "craft:dropship_1"
const BAG := "unit:campaign_leader:backpack"


func run() -> void:
	var source := OS.get_environment("SB_BENIT_SOURCE_USER")
	var mode := OS.get_environment("SB_BENIT_TOOL_PHASE")
	if not GUARD.verdict_from_environment().get("ok", false) or source.is_empty() or mode not in ["fabricate", "continue", "equipped"]:
		quit(2)
		return
	var source_home := source.path_join("campaigns/blankenstein_v4/checkpoint_v2.json")
	var initial_hash := FileAccess.get_sha256(SLOT.HOME_PATH)
	if FileAccess.get_sha256(source_home) != SOURCE_HASH or initial_hash.is_empty():
		quit(2)
		return
	if (mode == "fabricate") != (initial_hash == SOURCE_HASH):
		quit(2)
		return
	if not START.request_v4_solo_experimental(self, "continue").get("ok", false):
		quit(2)
		return
	var flow: Node = FLOW.instantiate()
	root.add_child(flow)
	current_scene = flow
	await process_frame
	var runtime: Node = flow.get("_singleplayer_runtime")
	if is_instance_valid(runtime) and String(flow.get("_campaign_start").get("error_message")).is_empty():
		_verify_outcome(flow, runtime, mode)
	else:
		check(false, "real V4 save continues with the campaign owner")
	check(FileAccess.get_sha256(source_home) == SOURCE_HASH, "the original V4 file is unchanged")
	for name: String in OLD:
		var relative := "campaigns/introduction/" + name
		var original_hash := FileAccess.get_sha256(source.path_join(relative))
		check(not original_hash.is_empty() and FileAccess.get_sha256("user://" + relative) == original_hash, "Introduction file is unchanged: " + name)
	if mode != "fabricate":
		check(FileAccess.get_sha256(SLOT.HOME_PATH) == initial_hash, "fresh Continue does not rewrite the saved workshop result")
	flow.process_mode = Node.PROCESS_MODE_DISABLED
	flow.queue_free()
	await process_frame
	await process_frame
	print("V4_BENIT_MINING_TOOL ", mode, " ", passed, "/", failed)
	quit(1 if failed else 0)


func _verify_outcome(flow: Node, runtime: Node, mode: String) -> void:
	var state: Dictionary = flow.call("get_singleplayer_snapshot")
	var status: String = state.get("campaign", {}).get("jobs", {}).get("benit_delivery", {}).get("status", "")
	check(status == "completed" and state.get("space_travel", {}).get("phase") == "grounded", "previous delivery stays complete at the grounded V4 base")
	var supply: RefCounted = runtime.get("_supply")
	var before: Dictionary = supply.get_supply_snapshot()
	check(Array(before.blueprints).has(TOOL), "the earned mining blueprint is available")
	if mode == "equipped":
		check(before.credits == 652 and before.fuel_by_craft_id.get("dropship_1") == 20.0, "fresh Continue retains the paid refuel, station purchase and actual trip consumption")
		check(int(before.inventory[BAG].capacity) == 12 and _count(before, BAG) == 1 and _count(before, CRAFT) == 0,
			"fresh process restores the purchased backpack with the crafted tool inside")
		return
	if mode == "continue":
		check(before.credits == 740 and _count(before, BASE) == 0 and _count(before, CRAFT) == 1, "fresh process restores the paid tool in the real ship hold")
		return
	check(before.credits == 770 and _count(before, BASE) == 0 and _count(before, CRAFT) == 0, "source starts with 770 Credits and no mining tool")
	var screen: Node = flow.get_node("HomebaseScreen")
	var fabricated: Dictionary = screen.call("request_operation", "campaign_fabricate", {"blueprint_id": TOOL})
	var after: Dictionary = supply.get_supply_snapshot()
	check(fabricated.get("ok", false) and fabricated.get("item_id") == TOOL and after.credits == 740 and _count(after, BASE) == 1,
		"the normal workshop command fabricates one mining tool for 30 Credits: " + str(fabricated))
	if failed > 0:
		return
	check(int(after.inventory[BAG].capacity) == 0, "the genuine post-delivery leader has no backpack capacity")
	var transfer := {"unit_id": "campaign_leader", "craft_id": "dropship_1", "source_container_id": BASE,
		"destination_container_id": BAG, "item_id": TOOL, "amount": 1}
	var denied: Dictionary = screen.call("request_operation", "inventory_transfer", transfer)
	var after_denial: Dictionary = supply.get_supply_snapshot()
	check(denied.get("reason") == "container_full" and _count(after_denial, BASE) == 1 and _count(after_denial, BAG) == 0,
		"packing without a backpack is rejected without consuming the tool: " + str(denied))
	transfer.destination_container_id = CRAFT
	var loaded: Dictionary = screen.call("request_operation", "inventory_transfer", transfer)
	var cargo: Dictionary = supply.get_supply_snapshot()
	check(loaded.get("ok", false) and _count(cargo, BASE) == 0 and _count(cargo, CRAFT) == 1,
		"normal cargo transfer loads the crafted tool aboard: " + str(loaded))
	if failed == 0:
		var saved: Dictionary = flow.call("request_campaign_save")
		check(saved.get("ok", false) and FileAccess.get_sha256(SLOT.HOME_PATH) != SOURCE_HASH,
			"ordinary campaign save commits the workshop and cargo result: " + str(saved.get("reason", "")))


func _count(snapshot: Dictionary, container: String) -> int:
	return int(snapshot.get("inventory", {}).get(container, {}).get("items", {}).get(TOOL, 0))

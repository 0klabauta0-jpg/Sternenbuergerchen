extends "res://scripts/tests/game_review_multicraft_20261112.gd"
## H2 two-process fixture. A purchased dropship and the original ship have
## real pilots, payload and pads; configuration is prepared as a checkpoint.
const GUARD = preload("res://scripts/tests/review2_isolated_user_guard.gd")
const LOSS_FIXTURE = preload("res://scripts/tests/campaign_craft_loss_fixture.gd")
const A := "dropship_1"
const RECEIPT_ID := "h2-second-cutlass"
var second_id := "polisa_cutlass_" + RECEIPT_ID.sha256_text().substr(0, 12)

func _run() -> void:
	var guard: Dictionary = GUARD.verdict_from_environment()
	if not guard.ok:
		printerr("H2_LAUNCH refused: ", guard.reason)
		quit(2)
		return
	OS.set_environment("CAMPAIGN_ACTIVE_TEST_ONLY", "1")
	OS.set_environment("CAMPAIGN_ACTIVE_TEST_ORBIT", "1")
	var phase := OS.get_environment("H2_LAUNCH_PHASE")
	if phase == "write":
		var flow := _open("new")
		await process_frame
		flow.set_process(false)
		var checkpoint := _fixture(flow)
		var supply = load("res://scripts/core/singleplayer_supply_state.gd").new()
		_check(supply.configure().ok and supply.restore_state(checkpoint.supply).ok, "fixture supply restores")
		supply.retire_lost_craft("campaign_buccaneer_01")
		supply.register_craft(second_id)
		supply.configure_inventory(["campaign_leader", "campaign_pilot", "campaign_outpost_recruit", "campaign_rescue_pilot"], [A, second_id], true)
		var price := int(Dictionary(supply.get("_definitions").offers.polisa_ship_cutlass).unit_price)
		supply.get("_requests")[RECEIPT_ID] = LOSS_FIXTURE.new().receipt(RECEIPT_ID, "homebase_pad_02", price)
		var lost_definition: Dictionary = checkpoint.fleet[1].definition.duplicate(true)
		checkpoint["lost_craft"] = [{"craft_id":"campaign_buccaneer_01", "definition":lost_definition, "ship_name":"Buccaneer", "outcome":"crash", "equipment_kept":false}]
		var second: Dictionary = checkpoint.fleet[0].definition.duplicate(true)
		second.merge({"craft_id":second_id, "craft_type":"dropship", "model_id":"cutlass", "display_name":"Cutlass"}, true)
		checkpoint.fleet[1] = {"definition":second, "pilot_id":"campaign_rescue_pilot", "location":"homebase"}
		checkpoint.supply = supply.export_state()
		flow.queue_free(); await process_frame
		_save_presence(checkpoint, {"campaign_leader":A, "campaign_pilot":A, "campaign_outpost_recruit":second_id, "campaign_rescue_pilot":second_id})
		flow = _open("continue_home"); await process_frame
		var adapter: Node = flow.get("_singleplayer_runtime")
		if not _check_ready(adapter): flow.queue_free(); await process_frame; quit(1); return
		flow.call("_show_star_map")
		await process_frame
		var view: Node = flow.get("_star_map_screen")
		_set_ui_mode(view, A, true)
		_set_ui_mode(view, second_id, true)
		_set_ui_mode(view, second_id, false)
		var saved: Dictionary = flow.call("request_campaign_save")
		_check(saved.get("ok", false), "actual home save after UI choice: " + str(saved.get("reason", "")))
		flow.queue_free(); await process_frame
	elif phase == "read":
		var flow := _open("continue_home")
		await process_frame
		var adapter: Node = flow.get("_singleplayer_runtime")
		if not _check_ready(adapter): flow.queue_free(); await process_frame; quit(1); return
		for spec in [[A, true], [second_id, false]]:
			var id: String = spec[0]
			_check(bool(adapter.call("get_space_travel_snapshot", id).get("orbit_transit_automatic", not spec[1])) == spec[1], "restored preference " + id)
			var valid: Dictionary = adapter.call("validate_space_launch", id, false)
			_check(valid.get("ok", false), "actual launch gate " + id + " " + str(valid.get("reason", "")))
			if not valid.get("ok", false): continue
			var result: Dictionary = adapter.call("launch_to_moon_orbit", id)
			_check(result.get("ok", false), "actual launch " + id + " " + str(result.get("reason", "")))
			var travel: Dictionary = adapter.call("get_space_travel_snapshot", id)
			_check(travel.get("phase") == "orbit" and travel.get("orbit_transit_automatic") == spec[1], "orbit uses restored preference " + id)
		flow.queue_free(); await process_frame
	else:
		printerr("H2_LAUNCH_PHASE must be write or read")
		quit(2); return
	print("H2_LAUNCH phase=%s checks=%d failed=%d" % [phase, checks, failed])
	quit(1 if failed else 0)

func _check_ready(adapter: Node) -> bool:
	var ready: bool = is_instance_valid(adapter) and not Dictionary(adapter.call("get_space_travel_snapshot", A)).is_empty() and not Dictionary(adapter.call("get_space_travel_snapshot", second_id)).is_empty()
	_check(ready, "both actual craft routes restored")
	return ready

func _set_ui_mode(view: Node, craft_id: String, automatic: bool) -> void:
	view.call("refresh")
	var selector: OptionButton = view.find_child("FleetCraftSelector", true, false)
	var index := -1
	if selector != null:
		for i in selector.item_count:
			if String(selector.get_item_metadata(i)) == craft_id: index = i; break
	_check(index >= 0 and selector.is_visible_in_tree() and not selector.disabled, "actual ship selector accessible " + craft_id)
	if index < 0: return
	selector.select(index)
	selector.item_selected.emit(index)
	var button: Button = view.find_child("OrbitModeAutomatic" if automatic else "OrbitModeManual", true, false)
	_check(button != null and button.is_visible_in_tree() and not button.disabled, "actual mode button accessible " + craft_id)
	if button == null: return
	button.pressed.emit()
	var state: Dictionary = view.get("_runtime")
	_check(Dictionary(state.get("space_travel", {})).get("craft_id") == craft_id and bool(state.space_travel.get("orbit_transit_automatic")) == automatic, "actual UI changes chosen craft " + craft_id)

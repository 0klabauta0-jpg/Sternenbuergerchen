extends "res://scripts/tests/rf_p1b_anflug_probe.gd"
const GUARD = preload("res://scripts/tests/review2_isolated_user_guard.gd")
const RECEIPTS = preload("res://scripts/mission/root_receipt_checkpoint.gd")
const CODEC = preload("res://scripts/mission/checkpoint_value_codec.gd")
var passed := 0
var failed := 0
func check(ok: bool, label: String) -> void:
	if ok: passed += 1
	else: failed += 1
	print("PASS " if ok else "FAIL ", label)
func verify_fresh_receipt_restore(captured: Dictionary, bindings: Dictionary) -> void:
	var wire: Dictionary = JSON.parse_string(JSON.stringify(captured, "", true, true))
	var fleet_state: Dictionary = bindings.fleet.export_checkpoint_state()
	var restored_fleet: Dictionary = bindings.fleet.prepare_checkpoint_restore(fleet_state, fleet_state.get("crafts", {}).keys())
	if not bool(restored_fleet.get("ok", false)):
		check(false, "Fleet-Checkpoint fuer frischen Restore vorbereiten")
		return
	var sim: Node = load("res://scripts/core/simulation_root.gd").new()
	root.add_child(sim)
	sim.set_physics_process(false)
	var supply = load("res://scripts/core/singleplayer_supply_state.gd").new()
	var campaign = load("res://scripts/core/singleplayer_campaign_state.gd").new()
	var equipment = load("res://scripts/core/singleplayer_ship_equipment_state.gd").new()
	var supply_data: Dictionary = bindings.supply.export_state()
	var restored: bool = bool(supply.restore_state(supply_data).get("ok", false)) and bool(campaign.restore_state(bindings.campaign.export_state()).get("ok", false)) and bool(equipment.restore_state(bindings.equipment.export_state(), Array(_flow.get("_homebase_aircraft_definitions")), supply_data.requests, supply_data.inventory).get("ok", false))
	check(restored, "frische Versorgungs-, Kampagnen- und Ausruestungsowner wiederhergestellt")
	if not restored: sim.free(); return
	var target := {"fleet":restored_fleet.candidate, "supply":supply, "campaign":campaign, "equipment":equipment, "adapter":_runtime}
	target.fleet.configure_space_area_transition_authority(sim)
	supply.bind_route_fuel_preparation_authority(sim)
	campaign.configure_departure_preparation_authority(sim)
	var before: float = supply.get_fuel(_craft_id)
	var prepared: Dictionary = RECEIPTS.prepare(sim, wire, target)
	check(bool(prepared.get("ok", false)), "Wiederanflug-Receipts gegen frische Owner aus JSON vorbereitet")
	if prepared.get("ok", false):
		sim.configure_singleplayer_owners(campaign, supply, null, target.fleet)
		sim.configure_ship_equipment(equipment)
		sim.configure_departure_adapter(_runtime)
		var valid: Dictionary = RECEIPTS.validate(sim, prepared.candidate, target)
		check(bool(valid.get("ok", false)), "frisch gebundene Owner bestaetigen den Receipt-Restore")
		if valid.get("ok", false):
			RECEIPTS.publish(sim, prepared.candidate)
			check(is_equal_approx(supply.get_fuel(_craft_id), before) and not Dictionary(sim.get("_departure_group_receipts")).is_empty(), "Restore stellt Belege ohne erneute Treibstoffbuchung her")
	sim.free()
func _run() -> void:
	if not GUARD.require_isolated_user_data(): return
	if not await _setup("strategic-reapproach"):
		check(false, "echter Kampagnenstart")
		print("REVIEW_P2_REAPPROACH passed=%d failed=%d" % [passed, failed]); quit(1); return
	var supply: RefCounted = _runtime.get("_supply")
	var first_payload := {"craft_id":_craft_id, "location_id":"satellite_crash", "request_id":"r2-first"}
	var first: Dictionary = _flow.call("_request_star_map_operation", "space_begin_approach", first_payload)
	check(bool(first.get("ok", false)), "erster echter Anflug angenommen")
	var started := await _wait(func(): return _preloader() != null, 60000)
	check(started, "Vorbereitung des ersten Anflugs begonnen")
	var fuel_after_first: float = supply.call("get_fuel", _craft_id)
	var cancel: Dictionary = _flow.call("_request_star_map_operation", "space_cancel_approach", {"craft_id":_craft_id})
	check(bool(cancel.get("ok", false)) and String(_space().get("phase", "")) == "orbit", "Abbruch fuehrt in denselben Orbit")
	check(is_equal_approx(float(supply.call("get_fuel", _craft_id)), fuel_after_first), "Abbruch veraendert Treibstoff nicht")
	await process_frame
	var sim: Node = _runtime.get("_simulation")
	var bindings := {"fleet":_runtime.get("_travel"), "supply":supply, "campaign":_runtime.get("_campaign"), "equipment":_runtime.get("_ship_equipment"), "adapter":_runtime}
	var cancelled_capture: Dictionary = RECEIPTS.capture(sim, bindings)
	check(cancelled_capture.get("schema") == "root_receipt_checkpoint.v1", "Abbruchbeleg bleibt checkpointfaehig")
	var token: String = String(Dictionary(_runtime.get("_departure_token_by_craft")).get(_craft_id, ""))
	check(sim.has_confirmed_cancelled_departure(_runtime, _craft_id, token), "passender Abbruchbeleg wird vom Owner bestaetigt")
	check(not sim.has_confirmed_cancelled_departure(_runtime, _craft_id, token + "-foreign") and not sim.has_confirmed_cancelled_departure(_runtime, "other-craft", token), "fremdes Schiff und fremder Abflugbeleg abgewiesen")
	var foreign_adapter := Node.new()
	root.add_child(foreign_adapter)
	check(not sim.has_confirmed_cancelled_departure(foreign_adapter, _craft_id, token), "fremder Adapter kann Beleg nicht verwenden")
	foreign_adapter.free()
	var latest: Dictionary = sim.get("_local_return_latest_by_craft")
	var cancel_id := String(latest.get(_craft_id, ""))
	var records: Dictionary = sim.get("_local_return_receipts")
	if records.has(cancel_id):
		var original: Dictionary = Dictionary(records[cancel_id]).duplicate(true)
		records[cancel_id].supply_epoch = int(original.supply_epoch) + 1
		check(not sim.has_confirmed_cancelled_departure(_runtime, _craft_id, token), "veraltete Versorgungsepoche wird abgewiesen")
		records[cancel_id] = original
		check(sim.has_confirmed_cancelled_departure(_runtime, _craft_id, token), "unveraenderter Beleg bleibt gueltig")
	var other: Dictionary = _flow.call("_request_star_map_operation", "space_begin_approach", {"craft_id":_craft_id, "location_id":"trade_outpost", "request_id":"r2-wrong-location"})
	check(not bool(other.get("ok", false)), "abweichender konkurrierender Zielort abgewiesen")
	var retry_payload := {"craft_id":_craft_id, "location_id":"satellite_crash", "request_id":"r2-retry"}
	var retry: Dictionary = _flow.call("_request_star_map_operation", "space_begin_approach", retry_payload)
	check(bool(retry.get("ok", false)), "neuer Wiederanflug angenommen")
	check(is_equal_approx(float(supply.call("get_fuel", _craft_id)), fuel_after_first), "Wiederanflug bucht keinen Treibstoff erneut")
	if bool(retry.get("ok", false)):
		var replay: Dictionary = _flow.call("_request_star_map_operation", "space_begin_approach", retry_payload)
		check(bool(replay.get("ok", false)) and bool(replay.get("replayed", false)), "gleiche Anfrage wird idempotent bestaetigt")
		check(is_equal_approx(float(supply.call("get_fuel", _craft_id)), fuel_after_first), "Replay bucht ebenfalls nichts erneut")
		check(not sim.has_confirmed_cancelled_departure(_runtime, _craft_id, token), "verbrauchter Abbruchbeleg kann waehrend erneutem Anflug nicht konkurrieren")
		await process_frame
		var retry_capture: Dictionary = RECEIPTS.capture(sim, bindings)
		check(not retry_capture.has("schema"), "aktiver Anflug bleibt entsprechend bestehendem Vertrag nicht speicherbar")
		if retry_capture.has("schema"): print("UNEXPECTED_APPROACH_CHECKPOINT ", retry_capture)
		if OS.get_cmdline_user_args().has("--checkpoint-only"):
			print("REVIEW_P2_REAPPROACH passed=%d failed=%d" % [passed, failed])
			_flow.queue_free()
			await process_frame
			quit(1 if failed else 0)
			return
		var arrived := await _wait(func(): return _flow.get("_active_mission") != null, 240000)
		check(arrived, "Wiederanflug erreicht die echte Mission")
		if arrived:
			await process_frame
			var arrived_capture: Dictionary = RECEIPTS.capture(sim, bindings)
			check(arrived_capture.get("schema") == "root_receipt_checkpoint.v1", "Beleg nach abgeschlossener Ankunft checkpointfaehig")
			if not arrived_capture.has("schema"): print("ARRIVED_CHECKPOINT_ERROR ", arrived_capture)
			else:
				verify_fresh_receipt_restore(arrived_capture, bindings)
				var prepared: Dictionary = RECEIPTS.prepare_prebinding(sim, arrived_capture, bindings)
				check(bool(prepared.get("ok", false)), "unveraenderter Wiederanflugbeleg wird fuer Restore vorbereitet")
				if prepared.get("ok", false):
					check(bool(RECEIPTS.validate_prebinding(sim, prepared.candidate, bindings).get("ok", false)), "vorbereiteter Wiederanflugbeleg bleibt unveraendert gueltig")
					prepared.clear()
				var decoded: Dictionary = CODEC.decode_value(arrived_capture.value)
				if decoded.get("ok", false):
					var tampered: Dictionary = decoded.value
					tampered.local_return.erase(cancel_id)
					tampered.return_latest.erase(_craft_id)
					var forged := {"schema":"root_receipt_checkpoint.v1", "value":CODEC.encode_value(tampered).value}
					var rejection: Dictionary = RECEIPTS.prepare_prebinding(sim, forged, bindings)
					check(not rejection.get("ok", false), "Checkpoint ohne zugehoerigen Abbruchbeleg abgewiesen")
	if is_instance_valid(_flow): _flow.queue_free()
	for index in 5: await process_frame
	print("REVIEW_P2_REAPPROACH passed=%d failed=%d" % [passed, failed]); quit(1 if failed else 0)

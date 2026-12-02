extends SceneTree
## Domain transaction/restore test; runtime-gate evidence is a deliberate fixture.
const C = preload("res://scripts/mission/singleplayer_campaign_command_contract.gd")
const S = preload("res://scripts/mission/singleplayer_supply_command_contract.gd")
var checks := 0
var failures := 0
var sequence := 0
func check(value: bool, label: String) -> void:
	checks += 1
	if not value: failures += 1; printerr("FAIL: ",label)
func call_c(owner: RefCounted, operation: String, payload: Dictionary, context: Dictionary = {}) -> Dictionary:
	sequence += 1
	return owner.apply_command(C.build_command(operation,payload,"chain:%d" % sequence),context)
func _initialize() -> void:
	var owner = load("res://scripts/core/singleplayer_campaign_state.gd").new()
	var supply = load("res://scripts/core/singleplayer_supply_state.gd").new()
	var tutorial = load("res://scripts/core/campaign_onboarding_state.gd").new()
	check(owner.configure().ok,"five job definitions normalize")
	check(supply.configure(["dropship_1"]).ok,"supply configure")
	supply.configure_inventory(["campaign_leader"],["dropship_1"])
	supply.configure_start_inventory("campaign")
	tutorial.configure()
	var observe := {"contract_category":"campaign_onboarding","operation":"observe","payload":{}}
	tutorial.apply_command(observe,{"runtime_evidence":{"base_ready":true}})
	for id in ["satellite_recovery","outpost_recovery","benit_delivery","outpost_chip_recovery","buccaneer_rescue"]:
		var job: Dictionary = owner.get_campaign_snapshot().jobs[id]
		check(call_c(owner,"accept_job",{"job_id":id}).ok,"accept "+id)
		var dep := {"craft_id":"dropship_1","origin_location_id":"homebase","destination_location_id":job.location_id,"landing_pad_id":"homebase_pad_01","job_id":id}
		check(call_c(owner,"bind_departure",dep,{"departure_authorized":true}).ok,"bind "+id)
		check(call_c(owner,"activate_job",{"job_id":id,"craft_id":"dropship_1"},{"departure_authorized":true}).ok,"activate "+id)
		if id == "benit_delivery":
			check(call_c(owner,"deliver_crate",{},{"runtime_authorized":true}).ok,"deliver real loaded crate")
			var early := call_c(owner,"complete_job",{"job_id":id,"craft_id":"dropship_1"},{"runtime_evidence":{"scenario_id":job.scenario_id,"result":"victory","mission_scenario_runtime_gates":{"all_gates_complete":true,"completed_step_ids":["deliver_benit"]}}})
			check(not early.ok,"delivery alone cannot skip physical ship return")
			check(String(owner.get_campaign_snapshot().jobs[id].status) == "active","early delivery earns no completed mission")
		var done := call_c(owner,"complete_job",{"job_id":id,"craft_id":"dropship_1"},{"runtime_evidence":{"scenario_id":job.scenario_id,"result":"victory","mission_scenario_runtime_gates":{"all_gates_complete":true,"completed_step_ids":job.required_step_ids}}})
		check(done.ok,"verified gates "+id)
		if bool(job.home_upload):
			check(not done.has("completion_receipt"),"chip cannot pay in field")
			done = call_c(owner,"upload_job",{"job_id":id},{"at_home":true})
			check(done.ok,"home upload "+id)
		var receipt: Dictionary = done.get("completion_receipt",{})
		check(supply.apply_command(S.build_command("apply_reward",{"completion_id":receipt.completion_id},"reward:"+id),{"completion_receipt":receipt}).ok,"reward "+id)
		if id == "outpost_recovery":
			check(call_c(owner,"claim_recruit",{"kind":"outpost"},{"runtime_authorized":true}).ok,"third person")
			check(call_c(owner,"load_crate",{},{"runtime_authorized":true}).ok,"crate loaded")
		if id == "buccaneer_rescue":
			check(call_c(owner,"claim_recruit",{"kind":"pilot"},{"runtime_authorized":true}).ok,"fourth person")
			check(call_c(owner,"build_pad",{},{"runtime_authorized":true,"at_home":true}).ok,"second pad")
		var evidence := {"satellite_uploaded":true,"outpost_completed":true,"outpost_recruited":true,"crate_loaded":true,"delivery_completed":true,"outpost_chip_uploaded":true,"rescue_completed":true,"pilot_recruited":true,"second_pad_built":true}
		tutorial.apply_command(observe,{"runtime_evidence":evidence})
		var fresh = load("res://scripts/core/singleplayer_campaign_state.gd").new()
		var roundtrip: Dictionary = fresh.restore_state(JSON.parse_string(JSON.stringify(owner.export_state())))
		check(bool(roundtrip.get("ok",false)),"roundtrip "+id)
	tutorial.apply_command(observe,{"runtime_evidence":{"second_pad_built":true}})
	check(tutorial.get_snapshot().completed,"seven progress stages completed")
	check(Array(supply.get_supply_snapshot().blueprints).has("mining_tool"),"mining blueprint earned")
	check(Array(supply.get_supply_snapshot().blueprints).has("assault_rifle"),"rifle blueprint earned")
	var fabricate:=S.build_command("campaign_fabricate",{"blueprint_id":"mining_tool"},"make:mining")
	check(not supply.apply_command(fabricate,{"at_home":false}).ok,"crafting requires actual base presence")
	check(supply.apply_command(fabricate,{"at_home":true}).ok,"earned mining blueprint manufactures real tool")
	check(supply.apply_command(fabricate,{"at_home":true}).get("replayed",false),"replayed manufacture does not duplicate tool")
	check(int(supply.get_supply_snapshot().inventory["base:homebase"].items.get("mining_tool",0))==1,"one manufactured tool in actual base inventory")

	var roster: Array = load("res://scripts/meta/campaign_start_configuration.gd").new()._initial_roster()
	var recruit: Dictionary = Dictionary(roster[0]).duplicate(true)
	recruit.unit_id = "campaign_outpost_recruit"
	roster.append(recruit)
	recruit = Dictionary(roster[1]).duplicate(true)
	recruit.unit_id = "campaign_rescue_pilot"
	roster.append(recruit)
	supply.register_craft("campaign_buccaneer_01")
	var saved: Dictionary = owner.export_state()
	saved.departures_by_craft_id = {}
	saved.selected_location_id = "homebase"
	saved.selected_job_id = ""
	var craft := {"definition":{"craft_id":"dropship_1","craft_type":"dropship"},"pilot_id":"campaign_pilot"}
	var checkpoint := {"schema_version":1,"roster":roster,"craft":craft,"fleet":[{"definition":craft.definition,"pilot_id":"campaign_pilot","location":"homebase"},{"definition":{"craft_id":"campaign_buccaneer_01","craft_type":"fighter"},"pilot_id":"campaign_rescue_pilot","location":"homebase"}],"campaign":saved,"supply":supply.export_state(),"onboarding":tutorial.export_state()}
	var store = load("res://scripts/meta/campaign_checkpoint_store.gd")
	var validated: Dictionary = store.validate_payload(JSON.parse_string(JSON.stringify(checkpoint)))
	if not validated.ok: printerr("CHECKPOINT: ",validated)
	check(validated.ok,"four-person two-ship final checkpoint")
	var dynamic_supply = load("res://scripts/core/singleplayer_supply_state.gd").new()
	check(dynamic_supply.restore_state(checkpoint.supply).get("ok",false),"dynamic supply from real checkpoint")
	if dynamic_supply.has_method("register_editor_resource_sites"):
		var id := "e2_vorkommen_5_15"
		var defs := {id:{"id":id,"name":"Rot-Benit abbauen","item_id":"b_benit","quantity":5,"required_tool":"mining_tool","duration_seconds":4.0,"radius_world":96.0,"discovery_radius_world":384.0,"grid":[5,15],"kind":"ore","visual_type_id":"e2_benit_rot_01","visual_rotation_degrees":0.0,"visual_scale":1.0}}
		check(dynamic_supply.register_editor_resource_sites("satellite_crash",defs).get("ok",false),"register dynamic location")
		dynamic_supply.get_location_resources("satellite_crash").discover(id)
		dynamic_supply.get_location_resources("satellite_crash").consume(id)
		var dynamic_checkpoint := checkpoint.duplicate(true);dynamic_checkpoint.supply=dynamic_supply.export_state()
		var site_data:Dictionary=dynamic_supply.get_location_resources("satellite_crash").export_state()
		dynamic_checkpoint.location_resources={"satellite_crash":{"version":1,"location_id":"satellite_crash","sites":site_data}}
		var checked:Dictionary=store.validate_payload(JSON.parse_string(JSON.stringify(dynamic_checkpoint)))
		check(checked.get("ok",false),"real campaign checkpoint accepts and preserves editor sites: "+str(checked))
		var corrupted := dynamic_checkpoint.duplicate(true)
		corrupted.location_resources.satellite_crash.sites[id].remaining = 5
		check(not store.validate_payload(corrupted).get("ok",true),"checkpoint rejects conflicting supply and world state")
		var bad_definition := dynamic_checkpoint.duplicate(true)
		bad_definition.supply.editor_location_resources.satellite_crash[id].item_id = "a_benit"
		check(not store.validate_payload(bad_definition).get("ok",true),"checkpoint rejects ore/visual mismatch")

	var expanded := checkpoint.duplicate(true)
	var hired: Dictionary = Dictionary(roster[0]).duplicate(true)
	hired.unit_id = "polisa_recruit_test"
	expanded.roster.append(hired)
	expanded["base_personnel"] = {"version":1,"units":{}}
	for person: Dictionary in expanded.roster:
		expanded.base_personnel.units[person.unit_id] = {"position":[0,0],"status":"outside","craft_id":"","bed_id":""}
	check(not store.validate_payload(expanded).ok,"checkpoint rejects recruited person without receipt")
	var reserve_sig := JSON.stringify({"operation":"station_recruit_reserve","payload":{"offer_id":"offer-test"}}, "", true)
	expanded.supply.requests["reserve-test"] = {"signature":reserve_sig,"result":{"ok":true,"operation":"station_recruit_reserve","request_id":"reserve-test","offer_id":"offer-test","unit_id":"polisa_recruit_test","cost":300,"location_id":"polisa","state":"pending","profile":{"unit_id":"polisa_recruit_test"}}}
	check(not store.validate_payload(expanded).ok,"checkpoint rejects incomplete reservation")
	var final_sig := JSON.stringify({"operation":"station_recruit_finalize","payload":{"reservation_id":"reserve-test"}}, "", true)
	expanded.supply.requests["final-test"] = {"signature":final_sig,"result":{"ok":true,"operation":"station_recruit_finalize","request_id":"final-test","reservation_id":"reserve-test","offer_id":"offer-test","unit_id":"polisa_recruit_test","cost":300,"location_id":"polisa"}}
	check(store.validate_payload(expanded).ok,"checkpoint accepts final verified recruitment")
	var missing_presence := expanded.duplicate(true)
	missing_presence.erase("base_personnel")
	check(not store.validate_payload(missing_presence).ok,"recruited roster requires persistent personnel presence")
	var remote := expanded.duplicate(true)
	remote["base_personnel"] = {"version":1,"units":{}}
	for person: Dictionary in remote.roster:
		remote.base_personnel.units[person.unit_id] = {"position":[0,0],"status":"outside","craft_id":"","bed_id":""}
	remote.base_personnel.units.polisa_recruit_test = {"position":[0,0],"status":"station","location_id":"polisa","craft_id":"","bed_id":""}
	check(store.validate_payload(JSON.parse_string(JSON.stringify(remote))).ok,"checkpoint preserves recruited person at Polisa")
	remote.base_personnel.units.polisa_recruit_test.location_id="unknown"
	check(not store.validate_payload(remote).ok,"checkpoint rejects invalid remote location")
	var market = load("res://scripts/meta/polisa_recruitment_market.gd").new()
	market.open("campaign:5",roster[0],{})
	expanded["polisa_recruitment_market"] = market.export_state()
	check(store.validate_payload(expanded).ok,"checkpoint accepts stable recruit market")
	var market_roundtrip: Dictionary = store.validate_payload(JSON.parse_string(JSON.stringify(expanded)))
	if not market_roundtrip.ok: printerr("MARKET_CHECKPOINT: ",market_roundtrip)
	check(market_roundtrip.ok,"market and recruit survive JSON checkpoint roundtrip")
	var corrupted_market := expanded.duplicate(true)
	corrupted_market.polisa_recruitment_market.offers[0].price = 1
	check(not store.validate_payload(corrupted_market).ok,"checkpoint rejects altered recruit market")
	expanded.erase("polisa_recruitment_market")
	expanded.supply.requests.erase("reserve-test")
	expanded.supply.requests.erase("final-test")
	expanded.roster[4].unit_id = "unverified_person"
	check(not store.validate_payload(expanded).ok,"checkpoint rejects unverified fifth person")
	checkpoint["location_resources"] = {"fortified_outpost":{"version":1,"location_id":"fortified_outpost","sites":{}}}
	check(store.validate_payload(checkpoint).ok,"known fortified location may retain an empty resource owner")
	var unknown_resource := checkpoint.duplicate(true)
	unknown_resource.location_resources = {"unknown_planet":{"version":1,"location_id":"unknown_planet","sites":{}}}
	check(not store.validate_payload(unknown_resource).ok,"unknown resource location remains invalid even when empty")
	var bad := checkpoint.duplicate(true)
	bad.fleet[1].pilot_id = "missing"
	check(not store.validate_payload(bad).ok,"invalid fleet pilot rejected")
	print("CAMPAIGN_FIVE_CHAIN: ",checks,"/",failures)
	quit(1 if failures else 0)

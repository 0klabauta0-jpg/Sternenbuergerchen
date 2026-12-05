extends "res://scripts/tests/campaign_wreck_crater_sortie_verifier.gd"
## Befund 3 (docs/tasks/SPIELFEHLER_EINSATZ_2026_12_05.md): campaign_five_actual_sorties endet im Windbruch-Einsatz bei
## „actual combat defeats outpost guards“ (Zeitlimit). Nachstellung ohne die ersten drei Einsätze: Speicherpunkt mit
## satellite_recovery, outpost_recovery, benit_delivery über die echten Besitzer abgeschlossen (Muster _fixture der Basis),
## dann „Fortsetzen“ und derselbe Windbruch-Ablauf wie in campaign_five_actual_sorties (_remaining_missions).
## Endet nach dem Windbruch-Einsatz (Meilenstein outpost_chip_recovery). Abschlusszeile: === RESULTS: N passed, M failed ===
const DONE_BEFORE := ["satellite_recovery", "outpost_recovery", "benit_delivery"]

func _windbruch_fixture(flow: Node) -> Dictionary:
	var campaign = load("res://scripts/core/singleplayer_campaign_state.gd").new()
	var supply = load("res://scripts/core/singleplayer_supply_state.gd").new()
	var onboarding = load("res://scripts/core/campaign_onboarding_state.gd").new()
	campaign.configure(); supply.configure([SHIP1])
	supply.configure_inventory(["campaign_leader", "campaign_pilot", "campaign_outpost_recruit"], [SHIP1])
	supply.configure_start_inventory("campaign")
	onboarding.configure()
	for id in DONE_BEFORE:
		var job: Dictionary = campaign.get_campaign_snapshot().jobs[id]
		_command(campaign, "accept_job", {"job_id": id})
		_command(campaign, "bind_departure", {"craft_id": SHIP1, "origin_location_id": "homebase", "destination_location_id": job.location_id, "landing_pad_id": "homebase_pad_01", "job_id": id}, {"departure_authorized": true})
		_command(campaign, "activate_job", {"job_id": id, "craft_id": SHIP1}, {"departure_authorized": true})
		if id == "benit_delivery": _command(campaign, "deliver_crate", {}, {"runtime_authorized": true})
		var done := _command(campaign, "complete_job", {"job_id": id, "craft_id": SHIP1}, {"runtime_evidence": {"scenario_id": job.scenario_id, "result": "victory", "mission_scenario_runtime_gates": {"all_gates_complete": true, "completed_step_ids": job.required_step_ids}}})
		if bool(job.home_upload): done = _command(campaign, "upload_job", {"job_id": id}, {"at_home": true})
		var receipt: Dictionary = done.get("completion_receipt", {})
		supply.apply_command(SUPPLY_CONTRACT.build_command("apply_reward", {"completion_id": receipt.completion_id}, "reward:" + id), {"completion_receipt": receipt})
		if id == "outpost_recovery":
			_command(campaign, "claim_recruit", {"kind": "outpost"}, {"runtime_authorized": true})
			_command(campaign, "load_crate", {}, {"runtime_authorized": true})
	onboarding.apply_command({"contract_category": "campaign_onboarding", "operation": "observe", "payload": {}}, {"runtime_evidence": {"base_ready": true, "satellite_uploaded": true, "outpost_completed": true, "outpost_recruited": true, "crate_loaded": true, "delivery_completed": true}})
	var roster: Array = flow.get("_all_team_units").duplicate(true)
	var recruit: Dictionary = roster[0].duplicate(true)
	recruit.unit_id = "campaign_outpost_recruit"
	recruit.fireteam_id = "ft1"
	roster.append(recruit)
	var first: Dictionary = flow.call("_build_homebase_aircraft_definition", "dropship", 1)
	var state: Dictionary = campaign.export_state()
	state.departures_by_craft_id = {}; state.selected_location_id = "homebase"; state.selected_job_id = ""
	var definitions := [{"id": "ft1", "lead_unit_id": "campaign_leader", "member_unit_ids": ["campaign_leader", "campaign_outpost_recruit"]}]
	var craft := {"definition": first, "pilot_id": "campaign_pilot", "staged_unit_ids": ["campaign_leader", "campaign_outpost_recruit"], "staged_fireteam_ids": ["ft1", "ft1"], "fireteam_definitions": definitions}
	var payload := {"schema_version": 1, "roster": roster, "craft": craft, "fleet": [{"definition": first, "pilot_id": "campaign_pilot", "location": "homebase"}], "campaign": state, "supply": supply.export_state(), "onboarding": onboarding.export_state()}
	payload.base_personnel = {"version": 1, "units": {}}
	var aboard := {"campaign_leader": SHIP1, "campaign_pilot": SHIP1, "campaign_outpost_recruit": SHIP1}
	for person: Dictionary in roster:
		var craft_id := String(aboard.get(person.unit_id, ""))
		payload.base_personnel.units[person.unit_id] = {"position": [0, 0], "status": "outside" if craft_id.is_empty() else "aboard", "craft_id": craft_id, "bed_id": ""}
	return payload

func _save_verified_milestone(label: String) -> bool:
	if label == "outpost_chip_recovery":
		print("WINDBRUCH_PROBE Einsatz abgeschlossen")
		await _finish()
		return false
	return await super(label)

func _dump(label: String) -> void:
	if label == "outpost_combat":
		var mission: Node = _flow.get("_active_mission")
		if is_instance_valid(mission):
			var sim: Node = mission.get_node("SimulationRoot")
			var enemy_target: Vector2 = MAP.load_from_file("res://maps/windbruch_outpost.json").get_marker_position("spawn_enemy_defense")
			var goals := {"spawn_enemy_defense": enemy_target}
			var registry: Node = mission.get_node("UnitRegistry")
			for gid in ["outpost_chip_recovery_guard_01", "outpost_chip_recovery_guard_02"]:
				if registry.has_unit(gid): goals[gid] = (registry.get_unit(gid) as Node2D).global_position
			for goal in goals:
				for r in [96.0, 128.0]:
					var plan: Dictionary = sim.plan_hex_ground_actor_approach(PackedStringArray(["campaign_leader"]), goals[goal], r)
					print("WINDBRUCH_REACH goal=%s at=%s radius=%d ok=%s reason=%s" % [goal, str(goals[goal]), int(r), str(plan.get("ok", false)), str(plan.get("reason", ""))])
	super(label)

func _finish() -> void:
	if is_instance_valid(_flow):
		_flow.queue_free()
	await process_frame
	print("=== RESULTS: %d passed, %d failed ===" % [_passed, _failed])
	quit(1 if _failed else 0)

func _run() -> void:
	Engine.time_scale = 4.0
	_configure_entry()
	_flow = FLOW.instantiate()
	root.add_child(_flow)
	await process_frame
	_flow.set_process(false)
	var payload: Dictionary = _windbruch_fixture(_flow)
	_flow.queue_free()
	await process_frame
	var saved: Dictionary = STORE.save_checkpoint(payload)
	if not _check(bool(saved.get("ok", false)), "Fixture: Speicherpunkt nach drei Aufträgen gespeichert"):
		print("FIXTURE_SAVE ", saved); await _finish(); return
	START.request_start(self, "campaign", "continue")
	await _open_flow()
	_read_identities()
	print("WINDBRUCH_SQUAD crew_ids=%s pilot=%s team=%s" % [str(_crew_ids), _pilot_id, _team_id])
	for person_id in _crew_ids:
		if person_id == _pilot_id: continue
		var gear: Dictionary = _screen.call("_get_member_loadout", person_id)
		if String(gear.get("weapon_1", "none")) == "none":
			var equip: Dictionary = _screen.call("request_operation", "inventory_equip", {"unit_id": person_id, "craft_id": _craft_id, "source_container_id": "base:homebase", "item_id": "pistol", "slot": "weapon_1"})
			_check(bool(equip.get("ok", false)), "%s zieht eine Pistole aus dem Basislager" % person_id)
	if not await _board_actual_base_crew():
		await _finish(); return
	await _remaining_missions()
	await _finish()

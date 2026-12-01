extends "res://scripts/tests/polisa_shuttle_real_ground_verifier.gd"
## Missionscontroller-Aufteilung, Phase B (docs/tasks/MISSIONSCONTROLLER_AUFTEILUNG_VERHALTEN_2026_11_30.md), Grenze G3:
## Stationsshuttle-Belege (_station_shuttle_*), Anfrage-Wiederholung (_station_craft_requests / _station_handoff_requests).
## Der Aufbau (echte MissionSetup-/Hex-Rig, ServiceController als Unterklasse des echten Controllers, echte Aufnahme, Boarding,
## Abflug-Endpunkt, Rueckgabe an die Heimat, Aufraeumen) ist der von polisa_shuttle_real_ground_verifier. Neu sind NUR Pruefungen
## ueber die oeffentlichen Beleg-Einstiege des Controllers: get_/verify_polisa_service_departure, verify_polisa_service_home_cleanup,
## retire_polisa_service_after_home (Wiederholung), admit_station_craft (Anfragekennung) und der Beleg einer zweiten Controllerinstanz
## (Continue/Szenenneuaufbau = neue Instanz). Keine privaten Belegfelder werden gelesen oder gesetzt; die privaten Aufrufe im Aufbau
## (_apply_selected_mission_dropship_return, _update_drop_sequence, _parallel_drop_sequences_by_craft usw.) sind Fixture-Eingaben
## ausserhalb von G3.
## Schlusszeile: MCA_G3 passed=N failed=M

func _run() -> void:
	var rig: Dictionary = _selection_rig(PackedStringArray(["a"]))
	rig.scene.set_meta("location_id", "polisa")
	rig.scene.set_meta("campaign_ground_pilot_id", "a")
	rig.scene.set_meta("singleplayer_visit_identities", {"source":{"craft_id":"source","unit_ids":["a"],"fireteam_ids":["ft1"]}})
	rig.sim.name = "SimulationRoot"
	rig.setup.name = "MissionSetup"
	rig.setup.simulation_root_path = rig.setup.get_path_to(rig.sim)
	var extra := SelectionActor.new()
	extra.unit_id = "__unused_friendly_slot_2"; extra.team_id = "team_unused"
	rig.scene.add_child(extra); extra.set_process(false); extra.set_physics_process(false); extra.visible=false
	rig.setup.unit_paths.append(rig.setup.get_path_to(extra))
	rig.setup._friendly_unit_slot_paths.append(rig.setup.get_path_to(extra))
	var recruit := "polisa_recruit_real"
	var recruit_result: Dictionary = rig.setup.request_polisa_recruit_admission({"unit_id":recruit,"display_name":"Recruit"}, Vector2i(1,0))
	if not recruit_result.get("ok", false): print("RECRUIT_FIXTURE: ", recruit_result)
	_check(recruit_result.get("ok", false) and rig.setup.get_polisa_recruit_admission(recruit).get("ok", false), "real MissionSetup/Hex recruit admission")
	var pilot := "station_shuttle_pilot_real"
	var pilot_result: Dictionary = rig.setup.request_polisa_recruit_admission({"unit_id":pilot,"display_name":"Pilot"}, Vector2i(3,0))
	if not pilot_result.get("ok", false): print("PILOT_FIXTURE: ", pilot_result)
	_check(pilot_result.get("ok", false) and rig.setup.get_polisa_recruit_admission(pilot).get("ok", false), "real MissionSetup/Hex station pilot admission")
	var pilot_actor: Node = rig.units.get_unit(pilot)
	_check(is_instance_valid(pilot_actor) and String(pilot_actor.call("get_fireteam_id")).is_empty(), "station pilot has no player-command fireteam")
	_check(not rig.leader.get_assigned_units().has(pilot_actor), "foreign station pilot is not a player RuntimeLeader member")
	var controller := ServiceController.new(); controller.name="TacticalController"; controller.fixture_lz=rig.terrain.grid_to_world(Vector2i(1,0)); rig.scene.add_child(controller)
	pilot_actor.call("set_fireteam_id", "ft1")
	controller._apply_unit_click_selection(pilot_actor, false)
	_check(controller._selected_fireteam_ids.is_empty(), "foreign pilot cannot be selected even if a fireteam is assigned")
	pilot_actor.call("set_fireteam_id", "")
	controller._parallel_drop_sequences_by_craft["source"] = {"craft_id":"source","phase":"complete","position":controller.fixture_lz,"lz_position":controller.fixture_lz,"units":[rig.actors.a],"embarked_unit_ids":{}}
	controller._update_mission_dropship_card_fields("source", {"craft_id":"source","pilot_unit_id":"a"})
	var registration: Dictionary = controller.register_polisa_recruit_person(recruit,"source")
	_check(registration.get("ok", false), "real controller registers admitted recruit")
	var lifecycle = load("res://scripts/mission/polisa_shuttle_station_lifecycle.gd").new()
	var admitted: Dictionary = lifecycle.admit(rig.scene,"shuttle-real",pilot,recruit,"source")
	_check(admitted.get("ok", false), "real controller admits shuttle and transfers visit")
	var walk: Dictionary = lifecycle.request_boarding_walk(rig.scene,"shuttle-real")
	if walk.get("ok", false): print("WALK_FIXTURE: ", rig.sim.command_queue)
	_check(walk.get("ok", false), "real root receives planned crew walking commands")
	if walk.get("ok", false):
		for _i in range(80): rig.sim._physics_process(0.1)
		var boarding: Dictionary = lifecycle.request_boarding(rig.scene,"shuttle-real")
		if not boarding.get("ok", false): print("BOARDING_FIXTURE: ", boarding, " recruit=",rig.sim.get_hex_unit_state(recruit)," pilot=",rig.sim.get_hex_unit_state(pilot))
		for _i in range(10): rig.sim._physics_process(0.1)
		_check(boarding.get("ok", false) or boarding.get("reason") == "pilot_boarding_pending", "real controller initiates boarding")
		_check(lifecycle.verify_boarded(rig.scene,recruit,"shuttle-real"), "real actor/hex boarding proof")
		if lifecycle.verify_boarded(rig.scene,recruit,"shuttle-real"):
			var outbound: bool = controller._apply_selected_mission_dropship_return("shuttle-real")
			_check(outbound, "real controller begins visible outbound")
			var receipt := {}
			if outbound:
				for _i in range(600):
					controller._update_drop_sequence(0.1)
					receipt = controller.get_polisa_service_departure("shuttle-real")
					if not receipt.is_empty(): break
			_check(not receipt.is_empty() and controller.verify_polisa_service_departure(recruit,"shuttle-real",receipt), "real outbound endpoint yields actor-bound proof")
			if not receipt.is_empty():
				_check(controller.get_polisa_service_departure("shuttle-real") == receipt, "MCA: gespeicherter Abflugbeleg ist ueber den Getter lesbar und gleich")
				_check(not controller.verify_polisa_service_departure(pilot,"shuttle-real",receipt), "MCA: Beleg gilt nicht fuer eine fremde Person")
				_check(not controller.verify_polisa_service_departure(recruit,"other-craft",receipt), "MCA: Beleg gilt nicht fuer ein fremdes Schiff")
				var forged: Dictionary = receipt.duplicate(true); forged["person_id"] = pilot
				_check(not controller.verify_polisa_service_departure(pilot,"shuttle-real",forged), "MCA: veraenderter Beleg wird abgelehnt")
				_check(controller.get_polisa_service_departure("unknown-craft").is_empty(), "MCA: fuer ein unbekanntes Schiff gibt es keinen Beleg")
				var second := ServiceController.new(); second.name = "TacticalControllerSecond"
				_check(not second.verify_polisa_service_departure(recruit,"shuttle-real",receipt) and second.get_polisa_service_departure("shuttle-real").is_empty(), "MCA: eine zweite Controllerinstanz (Continue/Neuaufbau) kennt den Beleg nicht und erkennt ihn nicht an")
				second.free()
			# Anfragekennung der Aufnahme: fehlende Kennung, Wiederholung mit anderem Inhalt.
			var no_id: Dictionary = controller.admit_station_craft({"craft_id":"x"}, "fixture-pad", "")
			_check(not no_id.get("ok", false) and String(no_id.get("reason", "")) == "request_id_required", "MCA: Aufnahme ohne Anfragekennung wird abgelehnt (%s)" % str(no_id))
			var conflict: Dictionary = controller.admit_station_craft({"craft_id":"another","model_id":"cutlass"}, "fixture-pad", "service-admit:shuttle-real")
			_check(not conflict.get("ok", false) and String(conflict.get("reason", "")) == "request_id_conflict", "MCA: bekannte Anfragekennung mit anderem Inhalt wird als Konflikt abgelehnt (%s)" % str(conflict))
			var handoff_no_id: Dictionary = controller.commit_station_crew_handoff("source", "shuttle-real", PackedStringArray(["a"]), "a", {}, "")
			_check(not handoff_no_id.get("ok", false) and String(handoff_no_id.get("reason", "")) == "request_id_required", "MCA: Besatzungsuebergabe ohne Anfragekennung wird abgelehnt (%s)" % str(handoff_no_id))
			var handoff_bad: Dictionary = controller.commit_station_crew_handoff("source", "nowhere", PackedStringArray(["a"]), "a", {"source":["a"]}, "mca-handoff-1")
			var handoff_again: Dictionary = controller.commit_station_crew_handoff("source", "nowhere", PackedStringArray(["a"]), "a", {"source":["a"]}, "mca-handoff-1")
			_check(not handoff_bad.get("ok", false) and not handoff_again.get("ok", false) and not handoff_again.has("replayed"), "MCA: eine abgelehnte Besatzungsuebergabe wird nicht als Anfrage gemerkt (kein Replay) (%s)" % str(handoff_again))
			if not receipt.is_empty():
				evidence_controller = controller
				var service = load("res://scripts/core/polisa_shuttle_service.gd").new()
				service.configure(Callable(self,"_verify_evidence"), Callable(self,"_home_status"))
				_check(service.begin(recruit,"shuttle-real",receipt).get("ok", false) and service.get_snapshot().phase == "to_home", "real outbound receipt starts separate FleetTravel owner")
	var flow := Flow.new(); root.add_child(flow)
	flow._location_registry.register_location("polisa", rig.scene)
	flow._active_mission = rig.scene
	var saved_instance: int = rig.scene.get_instance_id()
	flow._release_active_mission()
	_check(is_instance_valid(flow._location_registry.get_location("polisa")) and flow._location_registry.get_location("polisa").get_instance_id() == saved_instance and rig.units.get_unit(recruit) != null, "persistent station and actor survive view release")
	var base := HomeBase.new(); root.add_child(base)
	var cleanup: Dictionary = controller.retire_polisa_service_after_home("shuttle-real",recruit,CompletedHomeOwner.new(),base)
	var cleanup_replay: Dictionary = controller.retire_polisa_service_after_home("shuttle-real",recruit,CompletedHomeOwner.new(),base)
	_check(cleanup.get("ok", false) and cleanup_replay.get("ok", false) and cleanup_replay == cleanup, "MCA: zweiter Aufruf des Heimat-Aufraeumens liefert denselben Beleg (Wiederholung statt Doppelabbau) (%s)" % str(cleanup_replay))
	_check(controller.verify_polisa_service_home_cleanup(recruit,"shuttle-real",cleanup), "MCA: Aufraeum-Beleg ist pruefbar")
	_check(not controller.verify_polisa_service_home_cleanup(pilot,"shuttle-real",cleanup) and not controller.verify_polisa_service_home_cleanup(recruit,"other-craft",cleanup), "MCA: Aufraeum-Beleg gilt nur fuer die eigene Person und das eigene Schiff")
	_check(not controller.verify_polisa_service_departure(recruit,"shuttle-real",controller.get_polisa_service_departure("shuttle-real")), "MCA: nach dem Abbau der Aktoren wird der alte Abflugbeleg nicht mehr als gueltig verifiziert")
	print("MCA_INFO departure_receipt_kept_after_cleanup=%s (Ist-Stand am Ausgangscode: Belege werden nie geloescht, nur ungueltig)" % str(not controller.get_polisa_service_departure("shuttle-real").is_empty()))
	_check(cleanup.get("ok", false), "real selection owner retires remote pilot and recruit after home handoff")
	_check(rig.units.get_unit(recruit) == null and rig.units.get_unit(pilot) == null and rig.units.get_unit("a") == rig.actors.a, "cleanup frees both slots and preserves other player")
	base.free()
	flow.free(); rig.scene.free()
	print("MCA_G3 passed=%d failed=%d" % [passed,failed])
	quit(0 if failed == 0 else 1)

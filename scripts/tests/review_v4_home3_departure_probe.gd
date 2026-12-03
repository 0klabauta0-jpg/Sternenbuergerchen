extends "res://scripts/tests/orbit_quantum_flow_verifier.gd"
## Natural continuation of a copy of the real 1/100 Home3 rescue save.
const ISO=preload("res://scripts/tests/review2_isolated_user_guard.gd")
const SLOT=preload("res://scripts/meta/campaign_v4_solo_slot.gd")
func _run()->void:
 if not ISO.verdict_from_environment().get("ok",false) or OS.get_environment("SB_RESCUE_REAL_COPY")!="1":quit(2);return
 if not _check(load("res://scripts/meta/game_start_contract.gd").request_v4_solo_experimental(self,"continue").get("ok",false),"real saved rescue continue requested"):await _finish();return
 _flow=load("res://scenes/meta/meta_layer_test.tscn").instantiate();root.add_child(_flow);current_scene=_flow;await process_frame
 _screen=_flow.get_node("HomebaseScreen");_runtime=_flow.get("_singleplayer_runtime")
 var start:Variant=_flow.get("_campaign_start")
 if not _check(is_instance_valid(_runtime) and String(start.get("error_message")).is_empty(),"actual Home3 restores"):await _finish();return
 _craft_id=String(_screen.call("get_operations_snapshot").get("selected_craft",{}).get("id",""))
 var simulation:Node=_runtime.get("_simulation")
 var combat:RefCounted=simulation.get("_space_combat_state")
 if not _check(combat.get_ground_ship_systems(_craft_id).get("state",{}).get("hull")==1.0,"grounded ship retains 1/100 before departure"):await _finish();return
 if not _check(_op("select_destination",{"location_id":"polisa","job_id":""}).get("ok",false),"ordinary Polisar destination selected"):await _finish();return
 var launch:Dictionary=_op("start")
 if not _check(launch.get("ok",false),"normal damaged ship departure accepted (%s)"%str(launch)):await _finish();return
 if not _check(await _wait(func():return _space().get("orbit_id","")=="moon_orbit",60000),"actual ship reaches home orbit"):await _finish();return
 _check(combat.get_ground_ship_systems(_craft_id).get("state",{}).get("hull")==1.0,"home-orbit owner retains natural 1/100 damage")
 var saved:Dictionary=SLOT.load_candidate()
 _check(saved.get("ok",false) and saved.candidate.ship_systems.ships[_craft_id].state.hull==1.0,"last home save retains 1/100 during ordinary departure")
 if not _check(_op("space_start_quantum",{"target_orbit_id":"polisa_orbit"}).get("ok",false),"ordinary Polisar quantum accepted"):await _finish();return
 if not _check(await _wait(func():return _space().get("orbit_id","")=="polisa_orbit",90000),"actual ship reaches Polisar orbit"):await _finish();return
 print("HOME3_ORBIT_TRACE actor=",combat.get_actor(_craft_id)," inactive=",combat.get_inactive_actor(_craft_id)," systems=",combat.get_ship_systems(_craft_id)," grounded=",combat.get_ground_ship_systems(_craft_id))
 _check(combat.get_ground_ship_systems(_craft_id).get("state",{}).get("hull")==1.0,"destination-orbit owner retains natural 1/100 damage")
 await _finish()

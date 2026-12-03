extends "res://scripts/tests/orbit_quantum_flow_verifier.gd"
## Physically returned V4 chip home -> regular Polisar flight and admin upload.
## Uses a disposable copy, no forged job progress, actor positions or clock.
const ISOLATED=preload("res://scripts/tests/review2_isolated_user_guard.gd")
const V4=preload("res://scripts/meta/campaign_v4_solo_slot.gd")
const OLD=["user://campaigns/introduction/checkpoint_v1.json","user://campaigns/introduction/active_checkpoint_v1.json","user://campaigns/introduction/pending_total_loss_v1.json"]
func _run()->void:
 if not ISOLATED.verdict_from_environment().get("ok",false) or OS.get_environment("SB_CHIP_HOME_COPY")!="1":quit(2);return
 var hashes:Array=[]
 for p in OLD:hashes.append(FileAccess.get_sha256(p))
 if not _check(load("res://scripts/meta/game_start_contract.gd").request_v4_solo_experimental(self,"continue").get("ok",false),"V4 real returned home requested"):await _finish();return
 _flow=load("res://scenes/meta/meta_layer_test.tscn").instantiate();root.add_child(_flow);current_scene=_flow;await process_frame
 _screen=_flow.get_node("HomebaseScreen");_runtime=_flow.get("_singleplayer_runtime")
 var start:Variant=_flow.get("_campaign_start")
 if not _check(is_instance_valid(_runtime) and start!=null and String(start.get("error_message")).is_empty(),"V4 real home restored"):await _finish();return
 var craft:Dictionary=_screen.call("get_operations_snapshot").get("selected_craft",{});_craft_id=String(craft.get("id",""))
 var jobs:Dictionary=_runtime.get("_campaign").get_campaign_snapshot().jobs
 if not _check(String(Dictionary(jobs.get("outpost_chip_recovery",{})).get("status",""))=="pending_upload","physically recovered data awaits upload"):await _finish();return
 var crew:Node=_runtime.call("get_base_personnel_runtime")
 if not _check(crew.call("is_pilot_aboard",_craft_id) and _screen.call("_has_homebase_direct_launch_payload_for_craft",_craft_id),"actual surviving pilot and launch payload aboard after return"):await _finish();return
 var denied:Dictionary=_op("campaign_upload",{"job_id":"outpost_chip_recovery"})
 _check(not denied.get("ok",false) and denied.get("reason","")=="upload_requires_station","home correctly refuses station-only upload")
 if not _check(_op("select_destination",{"location_id":"polisa","job_id":""}).get("ok",false),"Polisar selected through normal command"):await _finish();return
 var launch:Dictionary=_op("start")
 if not _check(launch.get("ok",false),"ship starts normally from home %s"%str(launch)):await _finish();return
 if not _check(await _wait(func():return _space().get("orbit_id","")=="moon_orbit",60000),"ship reaches real home orbit"):await _finish();return
 var jump:Dictionary=_op("space_start_quantum",{"target_orbit_id":"polisa_orbit"})
 if not _check(jump.get("ok",false),"normal quantum command accepted %s"%str(jump)):await _finish();return
 if not _check(await _wait(func():return _space().get("orbit_id","")=="polisa_orbit",90000),"ship arrives at Polisar orbit"):await _finish();return
 var approach:Dictionary=_op("space_begin_approach",{"location_id":"polisa"})
 if not _check(approach.get("ok",false),"station approach accepted %s"%str(approach)):await _finish();return
 if not _check(await _wait(func():return is_instance_valid(_flow.get("_active_mission")),90000),"actual station scene loads"):await _finish();return
 _flow.call("_show_mission")
 var mission:Node=_flow.get("_active_mission");var controller:Node=mission.get_node("TacticalController")
 if not _check(await _wait(func():return controller.call("_find_mission_dropship_card_entry",_craft_id).get("state","")=="waiting",90000),"ship awaits normal station pad selection"):await _finish();return
 var map=load("res://scripts/terrain/terrain_map_data.gd").load_from_file("res://maps/polisa_station.json")
 var view:Node=mission.get_node("Primary3DView");var pad:Vector2=map.get_marker_position("polisa_pad_01")
 view.call("focus_world_position",pad);controller.call("_on_mission_dropship_card_set_lz_pressed",_craft_id)
 if not _check(controller.call("_place_lz_from_screen_position",view.call("world_to_screen_position",pad)),"normal station landing pad selected"):await _finish();return
 controller.call("_on_mission_dropship_card_drop_pressed",_craft_id)
 if not _check(await _wait(func():return controller.call("_is_parked_campaign_dropship",_craft_id),90000),"ship lands physically at station"):await _finish();return
 _flow.call("select_location_view_craft","polisa",_craft_id);_flow.call("_refresh_singleplayer_services")
 var station:Node=_flow.get("_polisa_station_screen")
 if not _check(is_instance_valid(station),"station screen available"):await _finish();return
 station.call("_select_page","administration");station.call("refresh",_runtime.call("get_polisa_snapshot"))
 var button:Button=station.find_child("AdminUpload_outpost_chip_recovery",true,false) as Button
 if not _check(button!=null and not button.disabled,"real recovered data can be uploaded"):await _finish();return
 station.call("_request","campaign_upload",{"job_id":"outpost_chip_recovery"})
 jobs=_runtime.get("_campaign").get_campaign_snapshot().jobs
 _check(String(Dictionary(jobs.get("outpost_chip_recovery",{})).get("status",""))=="completed","normal station upload completes real job")
 var current:Array=[]
 for p in OLD:current.append(FileAccess.get_sha256(p))
 _check(current==hashes,"introduction files remain unchanged")
 var pilot_guard:Dictionary=controller.call("get_campaign_pilot_flight_guard",_craft_id)
 print("POLISA_RETURN_PILOT_GUARD ",pilot_guard)
 var departure:Dictionary=_runtime.call("request_operation","return_homebase",{"craft_id":_craft_id,"service_location_id":"polisa"})
 if not _check(departure.get("ok",false),"normal station departure accepted %s"%str(departure)):await _finish();return
 if not _check(await _wait(func():return String(_space().get("phase",""))=="orbit" and String(_space().get("orbit_id",""))=="polisa_orbit",90000),"physical station departure reaches Polisar orbit"):await _finish();return
 var home_jump:Dictionary=_op("space_start_quantum",{"target_orbit_id":"moon_orbit"})
 if not _check(home_jump.get("ok",false),"normal home jump accepts %s"%str(home_jump)):await _finish();return
 if not _check(await _wait(func():return String(_space().get("orbit_id",""))=="moon_orbit",90000),"ship reaches original home orbit"):await _finish();return
 var landing:Dictionary=_op("space_land_homebase")
 if not _check(landing.get("ok",false),"normal home landing accepts %s"%str(landing)):await _finish();return
 if not _check(await _wait(func():
  for entry:Dictionary in Array(_runtime.call("get_snapshot").get("crafts",[])):
   if String(entry.get("craft_id",""))==_craft_id:return String(entry.get("location_id",""))=="homebase" and not bool(entry.get("busy",true))
  return false,90000),"ship actually lands at home"):await _finish();return
 if not _check(await _wait(func():return _flow.get("_active_mission")==null,60000),"station scene released after departure"):await _finish();return
 _flow.call("_show_homebase")
 var saved:Dictionary=start.save_home_checkpoint(_flow,_runtime,true)
 if not _check(saved.get("ok",false),"uploaded campaign saved at home (%s)"%String(saved.get("reason","ok"))):await _finish();return
 var home:Dictionary=load("res://scripts/meta/campaign_checkpoint_store.gd").load_checkpoint_bound(V4.HOME_PATH)
 _check(home.get("ok",false) and String(home.get("payload",{}).get("campaign",{}).get("jobs",{}).get("outpost_chip_recovery",{}).get("status",""))=="completed","saved V4 home includes completed actual upload")
 _check(not FileAccess.file_exists(V4.ACTIVE_PATH),"no obsolete active mission remains")
 current=[]
 for p in OLD:current.append(FileAccess.get_sha256(p))
 _check(current==hashes,"introduction files stay unchanged after return and save")
 await _finish()

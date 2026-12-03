extends "res://scripts/tests/campaign_active_mission_continue_verifier.gd"
## Real follow-up from the physically earned outpost home; no state shortcuts.
const ISO=preload("res://scripts/tests/review2_isolated_user_guard.gd")
const V4START=preload("res://scripts/meta/game_start_contract.gd")
const V4SLOT=preload("res://scripts/meta/campaign_v4_solo_slot.gd")
func _base_crew_ready()->bool:
 var personnel:Node=_runtime.call("get_base_personnel_runtime")
 if personnel==null or not personnel.call("is_pilot_aboard",_craft_id):return false
 var people:Array=personnel.call("get_snapshot").get("units",[])
 var expected:=["campaign_leader","campaign_outpost_recruit","campaign_pilot"]
 var present:Array=[]
 for person:Dictionary in people:
  if String(person.get("status",""))!="aboard" or String(person.get("craft_id",""))!=_craft_id:return false
  present.append(String(person.get("unit_id","")))
 present.sort()
 return present==expected and bool(_screen.call("_has_homebase_direct_launch_payload_for_craft",_craft_id))
func _run()->void:
 if not ISO.verdict_from_environment().get("ok",false) or OS.get_environment("SB_BENIT_REAL_COPY")!="1":quit(2);return
 if not _check(V4START.request_v4_solo_experimental(self,"continue").get("ok",false),"physically earned outpost home continue requested"):await _finish();return
 _flow=FLOW.instantiate();root.add_child(_flow);current_scene=_flow;await process_frame
 _screen=_flow.get_node("HomebaseScreen");_runtime=_flow.get("_singleplayer_runtime")
 var craft:Dictionary=_screen.call("get_operations_snapshot").get("selected_craft",{})
 _craft_id=String(craft.get("id",""));_pilot_id=String(craft.get("pilot_id",""));_team_id="ft1"
 for team:Dictionary in Array(_screen.call("get_operations_snapshot").get("fireteams",[])):
  if String(team.get("id",""))==_team_id:
   for member:Dictionary in Array(team.get("members",[])):_crew_ids.append(String(member.id))
 var supply:Dictionary=_runtime.get("_supply").export_state()
 var crate:int=int(supply.get("inventory",{}).get("craft:"+_craft_id,{}).get("items",{}).get("c_benit_crate",0))
 var available:Dictionary=_runtime.get("_campaign").get_job_availability()
 if not _check(crate==1 and Dictionary(available.get("benit_delivery",{})).get("can_accept",false),"real recovered crate is aboard and delivery is available"):await _finish();return
 var fuel:float=float(supply.get("fuel_by_craft_id",{}).get(_craft_id,0.0))
 if fuel<40.0:
  var refuel:Dictionary=_screen.call("request_operation","refuel",{"craft_id":_craft_id,"amount":40.0-fuel})
  if not _check(refuel.get("ok",false),"normal home refuel purchased before departure (%s)"%String(refuel.get("reason","ok"))):await _finish();return
 var accepted:Dictionary=_screen.call("request_operation","accept_job",{"job_id":"benit_delivery"})
 if not _check(accepted.get("ok",false),"normal Benit delivery job accepted %s"%String(accepted.get("reason","ok"))):await _finish();return
 var selected:Dictionary=_screen.call("request_operation","select_destination",{"location_id":"satellite_crash","job_id":"benit_delivery"})
 if not _check(selected.get("ok",false),"normal satellite destination selected %s"%String(selected.get("reason","ok"))):await _finish();return
 if not await _launch_and_land("benit_delivery","res://maps/satellite_crash_site.json"):await _finish();return
 var mission:Node=_flow.get("_active_mission")
 var controller:Node=mission.get_node("TacticalController")
 controller.call("_set_selected_fireteams",PackedStringArray([_team_id]),false)
 if not await _move_and_use(mission,"trade_service","deliver_benit","res://maps/satellite_crash_site.json"):await _finish();return
 if not await _move_and_use(mission,"ship_return","return_to_ship","res://maps/satellite_crash_site.json"):await _finish();return
 var orbit:String=String(Dictionary(_space().get("location_orbits",{})).get("satellite_crash",""))
 if not await _wait(func():return String(_space().get("phase",""))=="orbit" and String(_space().get("orbit_id",""))==orbit,90000,"actual Benit crew reaches departure orbit"):await _finish();return
 var jump:Dictionary=_screen.call("request_operation","space_start_quantum",{"craft_id":_craft_id,"target_orbit_id":"moon_orbit"})
 if not _check(jump.get("ok",false),"normal home jump accepts (%s)"%String(jump.get("reason","ok"))):await _finish();return
 if not await _wait(func():return String(_space().get("phase",""))=="orbit" and String(_space().get("orbit_id",""))=="moon_orbit",180000,"Benit ship reaches original home orbit"):await _finish();return
 var land:Dictionary=_screen.call("request_operation","space_land_homebase",{"craft_id":_craft_id})
 if not _check(land.get("ok",false),"normal home landing accepted"):await _finish();return
 if not await _wait(func():return String(_craft(_flow.call("get_singleplayer_snapshot")).get("location_id",""))=="homebase" and not bool(_craft(_flow.call("get_singleplayer_snapshot")).get("busy",true)),90000,"actual Benit crew lands home"):await _finish();return
 if not await _wait(func():return _flow.get("_active_mission")==null,60000,"Benit mission released"):await _finish();return
 _flow.call("_show_homebase")
 var state:Dictionary=_flow.call("get_singleplayer_snapshot")
 _check(String(state.get("campaign",{}).get("jobs",{}).get("benit_delivery",{}).get("status",""))=="completed","real Benit delivery completed")
 var home:Dictionary=_flow.get("_campaign_start").save_home_checkpoint(_flow,_runtime,true)
 _check(home.get("ok",false),"actual Benit progress saved at home (%s)"%String(home.get("reason","ok")))
 await _finish()

extends "res://scripts/tests/orbit_quantum_flow_verifier.gd"
## Actual post-chip home -> ordinary rescue encounter -> real home, isolated profile.
const ISO=preload("res://scripts/tests/review2_isolated_user_guard.gd")
const V4=preload("res://scripts/meta/campaign_v4_solo_slot.gd")
const OLD=["user://campaigns/introduction/checkpoint_v1.json","user://campaigns/introduction/active_checkpoint_v1.json","user://campaigns/introduction/pending_total_loss_v1.json"]
func _damage_audit(tag:String)->void:
 var root_owner:Node=_runtime.get("_simulation")
 var combat=root_owner.get("_space_combat_state")
 print("RESCUE_DAMAGE_OWNER ",tag," systems=",combat.call("get_ship_systems",_craft_id)," air_status=",root_owner.call("get_air_asset_status_snapshot",_craft_id)," repair_context=",_runtime.call("get_ground_repair_context",_craft_id)," home_recovery=",_flow.get("_air_asset_recovery_by_craft"))
func _run()->void:
 if not ISO.verdict_from_environment().get("ok",false) or OS.get_environment("SB_RESCUE_REAL_COPY")!="1":quit(2);return
 var old:Array=[]
 for p in OLD:old.append(FileAccess.get_sha256(p))
 if not _check(load("res://scripts/meta/game_start_contract.gd").request_v4_solo_experimental(self,"continue").get("ok",false),"real post-chip V4 home continue requested"):await _finish();return
 _flow=load("res://scenes/meta/meta_layer_test.tscn").instantiate();root.add_child(_flow);current_scene=_flow;await process_frame
 _screen=_flow.get_node("HomebaseScreen");_runtime=_flow.get("_singleplayer_runtime")
 var craft:Dictionary=_screen.call("get_operations_snapshot").get("selected_craft",{})
 _craft_id=String(craft.get("id",""))
 var availability:Dictionary=_runtime.get("_campaign").get_job_availability()
 if not _check(Dictionary(availability.get("buccaneer_rescue",{})).get("can_accept",false),"real Buccaneer rescue is available"):await _finish();return
 var personnel:Node=_runtime.call("get_base_personnel_runtime")
 if not _check(personnel.call("is_pilot_aboard",_craft_id) and _screen.call("_has_homebase_direct_launch_payload_for_craft",_craft_id),"actual replacement pilot and payload are aboard"):await _finish();return
 var supply:Dictionary=_runtime.get("_supply").export_state()
 var fuel:float=float(supply.get("fuel_by_craft_id",{}).get(_craft_id,0.0))
 if fuel<40.0:
  var fill:Dictionary=_op("refuel",{"amount":40.0-fuel})
  if not _check(fill.get("ok",false),"normal home fuel purchased (%s)"%String(fill.get("reason","ok"))):await _finish();return
 if not _check(_op("accept_job",{"job_id":"buccaneer_rescue"}).get("ok",false),"actual rescue job accepted"):await _finish();return
 if not _check(_op("select_destination",{"location_id":"distress_orbit","job_id":"buccaneer_rescue"}).get("ok",false),"actual distress destination selected"):await _finish();return
 if not _check(_op("start").get("ok",false),"actual rescue craft starts from home"):await _finish();return
 if not _check(await _wait(func():return String(_space().get("orbit_id",""))=="moon_orbit",60000),"actual craft reaches home orbit"):await _finish();return
 var orbit:String=String(Dictionary(_space().get("location_orbits",{})).get("distress_orbit",""))
 if not _check(not orbit.is_empty() and _op("space_start_quantum",{"target_orbit_id":orbit}).get("ok",false),"normal distress quantum accepted"):await _finish();return
 if not _check(await _wait(func():return String(_space().get("phase",""))=="orbit" and String(_space().get("orbit_id",""))==orbit,90000),"actual craft reaches distress orbit"):await _finish();return
 var approach:Dictionary=_op("space_begin_approach",{"location_id":"distress_orbit"})
 if not _check(approach.get("ok",false),"normal encounter approach accepted %s"%str(approach)):await _finish();return
 if not _check(await _wait(func():return String(_runtime.call("get_space_encounter_snapshot").get("phase",""))=="combat",90000),"actual encounter enters combat"):await _finish();return
 var engage:Dictionary=_runtime.call("request_operation","campaign_space_engage",{})
 if not _check(engage.get("ok",false),"normal attack against hostile Cutlass accepted %s"%str(engage)):await _finish();return
 var deadline:=Time.get_ticks_msec()+120000
 var next_sample:=0
 var encounter:Dictionary={}
 while Time.get_ticks_msec()<deadline:
  encounter=_runtime.call("get_space_encounter_snapshot")
  var phase:=String(encounter.get("phase",""))
  if Time.get_ticks_msec()>=next_sample:
   print("BUCCANEER_REAL_TRACE ",JSON.stringify(encounter))
   next_sample=Time.get_ticks_msec()+1000
  if phase in ["rescue_ready","victory","defeat","aborted"]:break
  await process_frame
 print("BUCCANEER_REAL_DECISION ",encounter)
 if not _check(String(encounter.get("phase",""))=="rescue_ready","actual combat permits rescue"):await _finish();return
 _damage_audit("combat_decision")
 var rescue:Dictionary=_runtime.call("request_operation","campaign_space_rescue",{})
 if not _check(rescue.get("ok",false),"normal Buccaneer rescue accepted %s"%str(rescue)):await _finish();return
 if not _check(await _wait(func():return String(_space().get("phase",""))=="orbit" and String(_space().get("orbit_id",""))==orbit,90000),"actual rescued encounter returns to distress orbit"):await _finish();return
 _damage_audit("after_encounter")
 var home_jump:Dictionary=_op("space_start_quantum",{"target_orbit_id":"moon_orbit"})
 if not _check(home_jump.get("ok",false),"normal home jump accepts %s"%str(home_jump)):await _finish();return
 if not _check(await _wait(func():return String(_space().get("phase",""))=="orbit" and String(_space().get("orbit_id",""))=="moon_orbit",90000),"actual rescue craft reaches home orbit"):await _finish();return
 var land:Dictionary=_op("space_land_homebase")
 if not _check(land.get("ok",false),"normal home landing accepted %s"%str(land)):await _finish();return
 if not _check(await _wait(func():
  for item:Dictionary in Array(_runtime.call("get_snapshot").get("crafts",[])):
   if String(item.get("craft_id",""))==_craft_id:return String(item.get("location_id",""))=="homebase" and not item.get("busy",true)
  return false,90000),"actual rescue craft lands at home"):await _finish();return
 _flow.call("_show_homebase")
 _damage_audit("home_before_save")
 var presentation:Dictionary=_flow.get("_campaign_start").get_save_projection(_flow,_runtime)
 _check(not presentation.get("can_save",true) and String(presentation.get("save_blocked_reason",""))=="home_ship_damage_unpersisted" and String(presentation.get("save_blocked_text","")).contains("Rumpfschaden"),"actual V4 exit projection shows the unsaved hull damage")
 var v4_saved:Dictionary=load("res://scripts/meta/campaign_save_projection.gd").inspect_v4_saved()
 var disk_home:Dictionary=load("res://scripts/meta/campaign_checkpoint_store.gd").load_checkpoint_bound(V4.HOME_PATH)
 _check(v4_saved.get("home",{}).get("ok",false) and v4_saved.get("home",{}).get("payload",{})==disk_home.get("payload",{}) and String(presentation.get("kind",""))=="home","V4 overview reads its own actual Home, not Introduction")
 var state:Dictionary=_runtime.call("get_snapshot")
 _check(String(state.get("campaign",{}).get("jobs",{}).get("buccaneer_rescue",{}).get("status",""))=="completed","real Buccaneer rescue is completed")
 var before_hash:=FileAccess.get_sha256(V4.HOME_PATH)
 var saved:Dictionary=_flow.get("_campaign_start").save_home_checkpoint(_flow,_runtime,true)
 _check(not saved.get("ok",false) and String(saved.get("reason",""))=="home_ship_damage_unpersisted","known actual 1/100 hull blocks unsafe V4 Home save")
 _check(not before_hash.is_empty() and FileAccess.get_sha256(V4.HOME_PATH)==before_hash,"refused damaged Home save leaves previous bytes unchanged")
 _damage_audit("home_after_refusal")
 var after:Array=[]
 for p in OLD:after.append(FileAccess.get_sha256(p))
 _check(after==old,"introduction files remain byte-identical")
 await _finish()

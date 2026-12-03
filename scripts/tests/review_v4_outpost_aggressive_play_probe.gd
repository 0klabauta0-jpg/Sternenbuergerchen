extends "res://scripts/tests/campaign_active_mission_continue_verifier.gd"
## Diagnostic: normal outpost battle after physically completed V4 Polisar home.
## A natural timeout or defeat stays a nonzero result and never fabricates progress.
## No forced clock, position, damage, job progression or manufactured results.
const ISO=preload("res://scripts/tests/review2_isolated_user_guard.gd")
const V4START=preload("res://scripts/meta/game_start_contract.gd")
const V4SLOT=preload("res://scripts/meta/campaign_v4_solo_slot.gd")
func _run()->void:
 if not ISO.verdict_from_environment().get("ok",false) or OS.get_environment("SB_V4_HOME_COPY")!="1":quit(2);return
 if not _check(V4START.request_v4_solo_experimental(self,"continue").get("ok",false),"physically earned V4 home continue requested"):await _finish();return
 _flow=FLOW.instantiate();root.add_child(_flow);current_scene=_flow;await process_frame
 _screen=_flow.get_node("HomebaseScreen");_runtime=_flow.get("_singleplayer_runtime")
 var craft:Dictionary=_screen.call("get_operations_snapshot").get("selected_craft",{})
 _craft_id=String(craft.get("id",""));_pilot_id=String(craft.get("pilot_id",""));_team_id="ft1"
 if not _check(not _craft_id.is_empty() and not _pilot_id.is_empty(),"real original ship and pilot exist"):await _finish();return
 for team:Dictionary in Array(_screen.call("get_operations_snapshot").get("fireteams",[])):
  if String(team.get("id",""))==_team_id:
   for member:Dictionary in Array(team.get("members",[])):_crew_ids.append(String(member.id))
 var available:Dictionary=_runtime.get("_campaign").get_job_availability()
 if not _check(Dictionary(available.get("outpost_recovery",{})).get("can_accept",false),"normal earned next mission is available"):await _finish();return
 var gear:Dictionary=_screen.call("request_operation","inventory_equip",{"unit_id":"campaign_leader","craft_id":_craft_id,"source_container_id":"base:homebase","item_id":"pistol","slot":"weapon_1"})
 if not _check(gear.get("ok",false),"pistol drawn through normal base inventory %s"%String(gear.get("reason","ok"))):await _finish();return
 var home_saved:Dictionary=_flow.get("_campaign_start").save_home_checkpoint(_flow,_runtime,true)
 if not _check(home_saved.get("ok",false),"real equipped home saved before departure (%s)"%String(home_saved.get("reason","ok"))):await _finish();return
 var accepted:Dictionary=_screen.call("request_operation","accept_job",{"job_id":"outpost_recovery"})
 if not _check(accepted.get("ok",false),"normal outpost job accepted %s"%String(accepted.get("reason","ok"))):await _finish();return
 var selected:Dictionary=_screen.call("request_operation","select_destination",{"location_id":"trade_outpost","job_id":"outpost_recovery"})
 if not _check(selected.get("ok",false),"normal outpost destination selected %s"%String(selected.get("reason","ok"))):await _finish();return
 if not await _launch_and_land("outpost_recovery","res://maps/trade_outpost.json"):await _finish();return
 var mission:Node=_flow.get("_active_mission")
 _check(is_instance_valid(mission) and mission.get_node("MissionSetup").get("scenario_file_path")=="res://data/mission_scenarios/outpost_recovery.json","actual next combat mission is active")
 var result:Dictionary=_flow.get("_campaign_start").save_active_checkpoint(_flow,_runtime,true)
 var deadline:=Time.get_ticks_msec()+30000
 while not result.get("ok",false) and Time.get_ticks_msec()<deadline and String(result.get("reason","")) in ["checkpoint_pending_work","checkpoint_clock_unsynced","checkpoint_pending_setup","mission_lifecycle_busy","mission_movement_pending","transport_transition_pending"]:
  await create_timer(0.1).timeout
  result=_flow.get("_campaign_start").save_active_checkpoint(_flow,_runtime,true)
 var controller:Node=mission.get_node("TacticalController")
 var registry:Node=mission.get_node("SimulationRoot").get_unit_registry()
 var registry_units:Array=[]
 for actor in registry.get_all_units():
  if is_instance_valid(actor):registry_units.append({"id":String(actor.get("unit_id")),"team":String(actor.call("get_team_id")) if actor.has_method("get_team_id") else ""})
 print("V4_OUTPOST_CREW_DIAGNOSTIC deployed=",controller.get("_deployed_unit_ids")," embarked=",controller.get("_embarked_unit_ids")," registry=",registry_units," result=",result)
 var hostiles:=registry_units.filter(func(unit):return unit.get("team","")!="team_alpha")
 _check(not hostiles.is_empty(),"actual enemy exists in authoritative unit registry")
 _check(not result.get("ok",false) and String(result.get("reason",""))=="mission_enemy_unsupported","narrow no-enemy checkpoint safely rejects actual combat mission")
 _check(not FileAccess.file_exists(V4SLOT.ACTIVE_PATH),"unsupported mission publishes no active save")
 controller.call("_set_selected_fireteams",PackedStringArray([_team_id]),false)
 _check(controller.call("set_selected_fireteams_fire_rule","free"),"normal squad weapons-free order accepted")
 _check(controller.call("set_selected_fireteams_tactical_stance","aggressive"),"normal aggressive tactical stance accepted before TAKE")
 var enemy_target:Vector2=MAP.load_from_file("res://maps/trade_outpost.json").get_marker_position("spawn_enemy_defense")
 if not _check(controller.call("issue_right_click_command_for_test",enemy_target,"take",false),"normal outpost approach planned"):await _finish();return
 if not _check(controller.call("execute_selected_fireteam_orders"),"normal outpost approach GO accepted"):await _finish();return
 var driver:Node=mission.get_node("CombatLoopDriver")
 var combat_done:=false
 var combat_deadline:=Time.get_ticks_msec()+600000
 var last_progress:=Time.get_ticks_msec()
 var prior_actor_state:=""
 var next_sample:=0
 while is_instance_valid(mission) and Time.get_ticks_msec()<combat_deadline:
  var state:Dictionary=driver.call("get_mission_scenario_runtime_gate_snapshot")
  if PackedStringArray(state.get("completed_step_ids",[])).has("clear_outpost") or bool(_flow.get_meta("campaign_total_loss",false)):
   combat_done=true;break
  if Time.get_ticks_msec()>=next_sample:
   var samples:Array=[]
   var sim:Node=mission.get_node("SimulationRoot")
   for actor in registry.get_all_units():
    if not is_instance_valid(actor):continue
    var id:=String(actor.get("unit_id"))
    var command:Variant=actor.call("get_current_unit_command") if actor.has_method("get_current_unit_command") else null
    samples.append({"id":id,"team":String(actor.call("get_team_id")),"position":str(actor.global_position),"health":actor.call("get_health"),"vital":actor.call("get_vital_state"),"ground":str(sim.call("get_hex_unit_state",id)),"movement":str(sim.call("get_hex_movement_readout",id)),"command":str(command.to_dict()) if command!=null and command.has_method("to_dict") else str(command)})
   var actor_state:=str(samples.map(func(a):return [a.id,a.position,a.health,a.vital]))
   if prior_actor_state != actor_state:last_progress=Time.get_ticks_msec();prior_actor_state=actor_state
   if Time.get_ticks_msec()-last_progress>90000:
    print("V4_OUTPOST_NATURAL_STALLED no actor position, health or vital state changed for 90 s")
    break
   print("V4_OUTPOST_NATURAL_TRACE ",JSON.stringify({"tick":sim.call("get_tick"),"gates":state,"actors":samples,"last_command":controller.get("_last_command_text")}))
   next_sample=Time.get_ticks_msec()+10000
  await physics_frame
 if not combat_done:_check(false,"TIMEOUT actual outpost combat reaches a decision")

 if not combat_done or not is_instance_valid(mission):
  print("V4_OUTPOST_NATURAL_COMBAT_INCOMPLETE ",_flow.get("_last_mission_result"));await _finish();return
 var gates:Dictionary=driver.call("get_mission_scenario_runtime_gate_snapshot")
 print("V4_OUTPOST_REAL_COMBAT_GATES ",gates," result=",_flow.get("_last_mission_result"))
 if not _check(PackedStringArray(gates.get("completed_step_ids",[])).has("clear_outpost"),"actual opponents defeated via normal combat"):await _finish();return
 if not await _move_and_use(mission,"recover_crate","recover_crate","res://maps/trade_outpost.json"):await _finish();return
 if not await _move_and_use(mission,"trade_service","trade_service","res://maps/trade_outpost.json"):await _finish();return
 var recruit:Dictionary=_runtime.call("request_operation","campaign_recruit",{"craft_id":_craft_id})
 if not _check(recruit.get("ok",false),"normal trader recruitment accepted (%s)"%String(recruit.get("reason","ok"))):await _finish();return
 if not await _move_and_use(mission,"ship_return","return_to_ship","res://maps/trade_outpost.json"):await _finish();return
 var orbit:String=String(Dictionary(_space().get("location_orbits",{})).get("trade_outpost",""))
 if not await _wait(func():return String(_space().get("phase",""))=="orbit" and String(_space().get("orbit_id",""))==orbit,90000,"actual outpost crew reaches departure orbit"):await _finish();return
 var jump:Dictionary=_screen.call("request_operation","space_start_quantum",{"craft_id":_craft_id,"target_orbit_id":"moon_orbit"})
 if not _check(jump.get("ok",false),"normal home jump accepts (%s)"%String(jump.get("reason","ok"))):await _finish();return
 if not await _wait(func():return String(_space().get("phase",""))=="orbit" and String(_space().get("orbit_id",""))=="moon_orbit",180000,"ship reaches original home orbit"):await _finish();return
 var land:Dictionary=_screen.call("request_operation","space_land_homebase",{"craft_id":_craft_id})
 if not _check(land.get("ok",false),"normal home landing accepted"):await _finish();return
 if not await _wait(func():return String(_craft(_flow.call("get_singleplayer_snapshot")).get("location_id",""))=="homebase" and not bool(_craft(_flow.call("get_singleplayer_snapshot")).get("busy",true)),90000,"real outpost crew lands home"):await _finish();return
 if not await _wait(func():return _flow.get("_active_mission")==null,60000,"outpost mission released"):await _finish();return
 _flow.call("_show_homebase")
 var home:Dictionary=_flow.get("_campaign_start").save_home_checkpoint(_flow,_runtime,true)
 _check(home.get("ok",false),"actual outpost progress saved at home (%s)"%String(home.get("reason","ok")))
 await _finish()

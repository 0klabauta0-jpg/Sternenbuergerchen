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
 if not ISO.verdict_from_environment().get("ok",false) or OS.get_environment("SB_CHIP_REAL_COPY")!="1":quit(2);return
 if not _check(V4START.request_v4_solo_experimental(self,"continue").get("ok",false),"physically earned Benit home continue requested"):await _finish();return
 _flow=FLOW.instantiate();root.add_child(_flow);current_scene=_flow;await process_frame
 _screen=_flow.get_node("HomebaseScreen");_runtime=_flow.get("_singleplayer_runtime")
 var craft:Dictionary=_screen.call("get_operations_snapshot").get("selected_craft",{})
 _craft_id=String(craft.get("id",""));_pilot_id=String(craft.get("pilot_id",""));_team_id="ft1"
 for team:Dictionary in Array(_screen.call("get_operations_snapshot").get("fireteams",[])):
  if String(team.get("id",""))==_team_id:
   for member:Dictionary in Array(team.get("members",[])):_crew_ids.append(String(member.id))
 var available:Dictionary=_runtime.get("_campaign").get_job_availability()
 if not _check(Dictionary(available.get("outpost_chip_recovery",{})).get("can_accept",false),"real post-Benit chip mission is available"):await _finish();return
 var supply:Dictionary=_runtime.get("_supply").export_state()
 var fuel:float=float(supply.get("fuel_by_craft_id",{}).get(_craft_id,0.0))
 if fuel<40.0:
  var refuel:Dictionary=_screen.call("request_operation","refuel",{"craft_id":_craft_id,"amount":40.0-fuel})
  if not _check(refuel.get("ok",false),"normal home refuel purchased before departure (%s)"%String(refuel.get("reason","ok"))):await _finish();return
 var accepted:Dictionary=_screen.call("request_operation","accept_job",{"job_id":"outpost_chip_recovery"})
 if not _check(accepted.get("ok",false),"normal outpost-chip job accepted %s"%String(accepted.get("reason","ok"))):await _finish();return
 var selected:Dictionary=_screen.call("request_operation","select_destination",{"location_id":"fortified_outpost","job_id":"outpost_chip_recovery"})
 if not _check(selected.get("ok",false),"normal fortified-outpost destination selected %s"%String(selected.get("reason","ok"))):await _finish();return
 if not await _launch_and_land("outpost_chip_recovery","res://maps/windbruch_outpost.json"):await _finish();return
 var mission:Node=_flow.get("_active_mission")
 var controller:Node=mission.get_node("TacticalController")
 var sim:Node=mission.get_node("SimulationRoot")
 var driver:Node=mission.get_node("CombatLoopDriver")
 var registry:Node=sim.get_unit_registry()
 controller.call("_set_selected_fireteams",PackedStringArray([_team_id]),false)
 _check(controller.call("set_selected_fireteams_fire_rule","free"),"normal weapons-free order accepted")
 _check(controller.call("set_selected_fireteams_tactical_stance","aggressive"),"normal aggressive stance accepted")
 var target:Vector2=MAP.load_from_file("res://maps/windbruch_outpost.json").get_marker_position("spawn_enemy_defense")
 if not _check(controller.call("issue_right_click_command_for_test",target,"take",false),"normal fortified-outpost TAKE planned"):await _finish();return
 if not _check(controller.call("execute_selected_fireteam_orders"),"normal fortified-outpost GO accepted"):await _finish();return
 var deadline:=Time.get_ticks_msec()+600000
 var next_sample:=0
 var last_progress:=Time.get_ticks_msec()
 var prior_actor_state:=""
 var clear:=false
 while is_instance_valid(mission) and Time.get_ticks_msec()<deadline:
  var gates:Dictionary=driver.call("get_mission_scenario_runtime_gate_snapshot")
  if PackedStringArray(gates.get("completed_step_ids",[])).has("clear_outpost"):
   clear=true;break
  if bool(_flow.get_meta("campaign_total_loss",false)):
   print("CHIP_ACTUAL_TOTAL_LOSS ",_flow.get("_last_mission_result"));break
  if Time.get_ticks_msec()>=next_sample:
   var samples:Array=[]
   for actor in registry.get_all_units():
    if not is_instance_valid(actor):continue
    var id:=String(actor.get("unit_id"))
    var command:Variant=actor.call("get_current_unit_command") if actor.has_method("get_current_unit_command") else null
    samples.append({"id":id,"team":String(actor.call("get_team_id")),"position":str(actor.global_position),"health":actor.call("get_health"),"vital":actor.call("get_vital_state"),"ground":str(sim.call("get_hex_unit_state",id)),"movement":str(sim.call("get_hex_movement_readout",id)),"command":str(command.to_dict()) if command!=null and command.has_method("to_dict") else str(command)})
   var actor_state:=str(samples.map(func(a):return [a.id,a.position,a.health,a.vital]))
   if prior_actor_state!=actor_state:last_progress=Time.get_ticks_msec();prior_actor_state=actor_state
   print("V4_CHIP_NATURAL_TRACE ",JSON.stringify({"tick":sim.call("get_tick"),"gates":gates,"actors":samples,"crash_sites":sim.call("get_air_crash_sites"),"last_command":controller.get("_last_command_text")}))
   if Time.get_ticks_msec()-last_progress>90000:
    print("V4_CHIP_NATURAL_STALLED no actor position, health or vital state changed for 90 s");break
   next_sample=Time.get_ticks_msec()+10000
  await physics_frame
 if not _check(clear,"actual outpost-chip combat reaches a clear gate"):await _finish();return
 if not await _move_and_use(mission,"outpost_chip","secure_outpost_chip","res://maps/windbruch_outpost.json"):await _finish();return
 if not await _move_and_use(mission,"ship_return","return_to_ship","res://maps/windbruch_outpost.json"):await _finish();return
 var pilot=registry.get_unit(_pilot_id)
 var pilot_guard:Dictionary=controller.call("get_campaign_pilot_flight_guard",_craft_id)
 print("CHIP_DEPARTURE_BEFORE ",{"guard":pilot_guard,"pilot_health":pilot.call("get_health") if is_instance_valid(pilot) else null,"pilot_vital":pilot.call("get_vital_state") if is_instance_valid(pilot) else "missing","card":controller.call("_find_mission_dropship_card_entry",_craft_id),"last_command":controller.get("_last_command_text"),"space":_space()})
 if String(pilot_guard.get("reason",""))=="pilot_unavailable":
  # The normal pilot selector accepts an actual fit crew member; it does not
  # heal or move the casualty. The regular extraction command reports its own outcome.
  var reassigned:Dictionary=controller.call("assign_campaign_pilot",_craft_id,"campaign_leader")
  print("CHIP_REPLACEMENT_PILOT ",reassigned)
  if reassigned.get("ok",false):
   var extraction:Dictionary=controller.call("request_campaign_extraction",_craft_id)
   print("CHIP_REPLACEMENT_EXTRACTION ",extraction)
 var orbit:String=String(Dictionary(_space().get("location_orbits",{})).get("fortified_outpost",""))
 if not await _wait(func():return String(_space().get("phase",""))=="orbit" and String(_space().get("orbit_id",""))==orbit,90000,"actual chip crew reaches departure orbit"):await _finish();return
 var jump:Dictionary=_screen.call("request_operation","space_start_quantum",{"craft_id":_craft_id,"target_orbit_id":"moon_orbit"})
 if not _check(jump.get("ok",false),"normal home jump accepts (%s)"%String(jump.get("reason","ok"))):await _finish();return
 if not await _wait(func():return String(_space().get("phase",""))=="orbit" and String(_space().get("orbit_id",""))=="moon_orbit",180000,"chip ship reaches original home orbit"):await _finish();return
 var land:Dictionary=_screen.call("request_operation","space_land_homebase",{"craft_id":_craft_id})
 if not _check(land.get("ok",false),"normal home landing accepted"):await _finish();return
 if not await _wait(func():return String(_craft(_flow.call("get_singleplayer_snapshot")).get("location_id",""))=="homebase" and not bool(_craft(_flow.call("get_singleplayer_snapshot")).get("busy",true)),90000,"actual chip crew lands home"):await _finish();return
 if not await _wait(func():return _flow.get("_active_mission")==null,60000,"chip mission released"):await _finish();return
 _flow.call("_show_homebase")
 var pending:Dictionary=_flow.get("_campaign_start").save_home_checkpoint(_flow,_runtime,true)
 if not _check(pending.get("ok",false),"real chip and casualty state saved at home before station upload (%s)"%String(pending.get("reason","ok"))):await _finish();return
 var upload:Dictionary=_runtime.call("request_operation","campaign_upload",{"job_id":"outpost_chip_recovery"})
 if String(upload.get("reason",""))=="upload_requires_station":
  _check(true,"home correctly requires station for actual chip upload")
  print("CHIP_PENDING_STATION_UPLOAD ",upload)
  await _finish();return
 if not _check(upload.get("ok",false),"actual chip upload accepted (%s)"%String(upload.get("reason","ok"))):await _finish();return
 var home:Dictionary=_flow.get("_campaign_start").save_home_checkpoint(_flow,_runtime,true)
 _check(home.get("ok",false),"actual chip progress saved at home (%s)"%String(home.get("reason","ok")))
 await _finish()

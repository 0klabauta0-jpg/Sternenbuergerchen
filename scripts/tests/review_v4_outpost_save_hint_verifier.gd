extends "res://scripts/tests/campaign_legacy_satellite_boarding_verifier.gd"
## Continue the physically completed V4 Polisar home and fly the next real job.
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
 _check(not result.get("ok",false) and String(result.get("reason",""))=="mission_enemy_unsupported","authored enemy receives explicit safe-save restriction")
 _check(not FileAccess.file_exists(V4SLOT.ACTIVE_PATH),"unsupported mission publishes no active save")
 var message: String=load("res://scripts/meta/campaign_save_projection.gd").blocked_text(String(result.get("reason","")))
 _check(message.contains("Phase") and message.contains("letzte Spielstand") and not message.to_lower().contains("gegner"),"blocked-save message explains the unavailable checkpoint and last save")
 await _finish()
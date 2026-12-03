extends "res://scripts/tests/campaign_active_mission_continue_verifier.gd"
## Diagnostic: normal outpost battle after physically completed V4 Polisar home.
## A natural timeout or defeat stays a nonzero result and never fabricates progress.
## No forced clock, position, damage, job progression or manufactured results.
const ISO=preload("res://scripts/tests/review2_isolated_user_guard.gd")
const V4START=preload("res://scripts/meta/game_start_contract.gd")
const V4SLOT=preload("res://scripts/meta/campaign_v4_solo_slot.gd")
func _run()->void:
 if not ISO.verdict_from_environment().get("ok",false) or OS.get_environment("SB_V2_REAL_COPY")!="1":quit(2);return
 if not _check(V4START.request_start(self,"campaign","continue").get("ok",false),"physically earned V2 home continue requested"):await _finish();return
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
 var original_active_hash:=FileAccess.get_sha256("user://campaigns/introduction/active_checkpoint_v1.json")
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
 _check(FileAccess.get_sha256("user://campaigns/introduction/active_checkpoint_v1.json")==original_active_hash,"unsupported mission preserves previous active bytes")
 controller.call("_set_selected_fireteams",PackedStringArray([_team_id]),false)
 _check(controller.call("set_selected_fireteams_fire_rule","free"),"normal squad weapons-free order accepted")
 var enemy_target:Vector2=MAP.load_from_file("res://maps/trade_outpost.json").get_marker_position("spawn_enemy_defense")
 if not _check(controller.call("issue_right_click_command_for_test",enemy_target,"take",false),"normal outpost approach planned"):await _finish();return
 if not _check(controller.call("execute_selected_fireteam_orders"),"normal outpost approach GO accepted"):await _finish();return
 var sim:Node=mission.get_node("SimulationRoot")
 var pilot:Node2D=registry.get_unit(_pilot_id)
 var initial:=pilot.global_position
 var observed:Dictionary={}
 var mask:Dictionary=controller.call("get_ground_ship_blocked_cells")
 var deadline2:=Time.get_ticks_msec()+15000
 while Time.get_ticks_msec()<deadline2:
  observed=sim.call("get_hex_movement_readout",_pilot_id)
  if observed.get("status","")=="waiting_reservation" and observed.get("reason","")=="target_occupied":break
  if pilot.global_position.distance_to(initial)>30.0:break
  await physics_frame
 var target:Variant=observed.get("goal_grid")
 var under_hull:bool=target is Vector2i and Array(mask.get("blocked_cells",[])).has(target)
 print("KESTREL_PROGRESS_OBSERVATION ",str({"initial":initial,"current":pilot.global_position,"movement":observed,"ship_goal":under_hull,"team":controller.call("get_fireteam_movement_snapshot")}))
 if not _check(not under_hull,"running TAKE never reissues the pilot onto its own landed ship"):await _finish();return
 var progress_deadline:=Time.get_ticks_msec()+60000
 while Time.get_ticks_msec()<progress_deadline and pilot.global_position.distance_to(initial)<=30.0:await physics_frame
 _check(pilot.global_position.distance_to(initial)>30.0,"original pilot physically advances through normal TAKE")
 await _finish()

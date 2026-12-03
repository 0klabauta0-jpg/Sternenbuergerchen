extends "res://scripts/tests/review_v4_real_outpost_probe.gd"
## Real copied V4 home, normal job, flight and deployment; candidate remains read-only.
const GROUND_MANIFEST=preload("res://scripts/mission/campaign_ground_crew_manifest.gd")
func _pilot_disembarks_in_fixture()->bool:return false
## Only the actual committed non-pilot Ground receipt is relevant here; the
## inherited helper additionally waits for combat insertion security.
func _all_crew_deployed(controller:Node)->bool:
 var mission:Node=controller.get_parent()
 var sim:Node=mission.get_node_or_null("SimulationRoot")
 if not is_instance_valid(sim):return false
 var count:=0
 for id:String in _crew_ids:
  if id==_pilot_id:continue
  var state:Dictionary=sim.call("get_hex_unit_state",id)
  if not Dictionary(controller.get("_deployed_unit_ids")).has(id) or not sim.call("get_hex_ground_deployment_receipt",String(state.get("admission_id","")),id).get("ok",false):return false
  count+=1
 return count>0
func _run()->void:
 if not ISO.verdict_from_environment().get("ok",false) or OS.get_environment("SB_V4_HOME_COPY")!="1":quit(2);return
 if not _check(V4START.request_v4_solo_experimental(self,"continue").get("ok",false),"real copied V4 home continue requested"):await _finish();return
 _flow=FLOW.instantiate();root.add_child(_flow);current_scene=_flow;await process_frame
 _screen=_flow.get_node("HomebaseScreen");_runtime=_flow.get("_singleplayer_runtime")
 var craft:Dictionary=_screen.call("get_operations_snapshot").get("selected_craft",{})
 _craft_id=String(craft.get("id",""));_pilot_id=String(craft.get("pilot_id",""));_team_id="ft1"
 if not _check(not _craft_id.is_empty() and not _pilot_id.is_empty(),"original craft and pilot are available"):await _finish();return
 for team:Dictionary in Array(_screen.call("get_operations_snapshot").get("fireteams",[])):
  if String(team.get("id",""))==_team_id:
   for member:Dictionary in Array(team.get("members",[])):_crew_ids.append(String(member.id))
 var available:Dictionary=_runtime.get("_campaign").get_job_availability()
 if not _check(Dictionary(available.get("outpost_recovery",{})).get("can_accept",false),"earned outpost job is available"):await _finish();return
 var gear:Dictionary=_screen.call("request_operation","inventory_equip",{"unit_id":"campaign_leader","craft_id":_craft_id,"source_container_id":"base:homebase","item_id":"pistol","slot":"weapon_1"})
 if not _check(gear.get("ok",false),"normal inventory equips the operator"):await _finish();return
 var saved:Dictionary=_flow.get("_campaign_start").save_home_checkpoint(_flow,_runtime,true)
 if not _check(saved.get("ok",false),"copied profile saves normally before the sortie"):await _finish();return
 var accepted:Dictionary=_screen.call("request_operation","accept_job",{"job_id":"outpost_recovery"})
 if not _check(accepted.get("ok",false),"outpost job accepted through normal operation"):await _finish();return
 var selected:Dictionary=_screen.call("request_operation","select_destination",{"location_id":"trade_outpost","job_id":"outpost_recovery"})
 if not _check(selected.get("ok",false),"normal outpost destination selected"):await _finish();return
 if not await _launch_and_land("outpost_recovery","res://maps/trade_outpost.json"):await _finish();return
 var mission:Node=_flow.get("_active_mission")
 var identity:Dictionary=mission.get_meta("singleplayer_mission_identity",{})
 var chosen:Dictionary={}
 for key:String in ["craft_id","location_id","scenario_id","job_id","departure_token"]:chosen[key]=identity.get(key)
 var roster:=PackedStringArray()
 for person:Dictionary in Array(_flow.get("_all_team_units")):roster.append(String(person.get("unit_id","")))
 var ids:Array=[]
 var controller:Node=mission.get_node("TacticalController")
 var sim:Node=mission.get_node("SimulationRoot")
 var registry:Node=sim.call("get_unit_registry")
 var receipts:Dictionary={}
 for id:String in _crew_ids:
  if id==_pilot_id:continue
  var state:Dictionary=sim.call("get_hex_unit_state",id)
  var receipt:Dictionary=sim.call("get_hex_ground_deployment_receipt",String(state.get("admission_id","")),id)
  if Dictionary(controller.get("_deployed_unit_ids")).has(id) and is_instance_valid(registry.call("get_unit",id)) and receipt.get("ok",false):
   ids.append(id);receipts[id]=receipt
 ids.sort()
 print("GROUND_MANIFEST_REAL identity=",chosen," roster=",roster," pilot=",_pilot_id," grounded=",ids," receipts=",receipts)
 if not _check(not ids.is_empty() and not ids.has(_pilot_id),"real committed mission ground contains non-pilot crew"):await _finish();return
 var value:Dictionary={"schema":GROUND_MANIFEST.SCHEMA,"identity":chosen,"unit_ids":ids}
 var checked:Dictionary=GROUND_MANIFEST.validate(value,identity,roster,_pilot_id)
 _check(checked.get("ok",false),"detached candidate accepts actual job identity and committed ground members: "+str(checked))
 var foreign:=identity.duplicate(true);foreign.departure_token="foreign"
 _check(not GROUND_MANIFEST.validate(value,foreign,roster,_pilot_id).get("ok",false),"foreign departure identity is rejected")
 var live_proof:GDScript=load("res://scripts/mission/mission_crew_ground_handoff.gd")
 var live_result:Dictionary=live_proof.validate(_flow,mission,_craft_id,String(ids[0]),String(Dictionary(receipts[String(ids[0])]).get("admission_id","")))
 print("GROUND_MANIFEST_LIVE_BINDING ",live_result)
 _check(live_result.get("ok",false),"live handoff proof also binds the real campaign ground receipt")
 var first_id:=String(ids[0])
 var admission_id:=String(receipts[first_id].admission_id)
 var ground_binding:Dictionary=sim.call("get_hex_actor_execution_binding",first_id)
 var has_transfer_reader:=controller.has_method("get_confirmed_craft_ground_transfer")
 if _check(has_transfer_reader,"mission transport exposes confirmed ship-to-ground evidence"):
  var confirmed:Dictionary=controller.call("get_confirmed_craft_ground_transfer",_craft_id,first_id)
  _check(confirmed.get("admission_id")==admission_id,"the real drop binds the exact craft and current Root admission")
  _check(Dictionary(controller.call("get_confirmed_craft_ground_transfer","foreign-craft",first_id)).is_empty(),"a different craft cannot claim the same admitted operator")
  _check(Dictionary(controller.call("get_confirmed_craft_ground_transfer",_craft_id,_pilot_id)).is_empty(),"a pilot who stayed aboard has no ground transfer")
  confirmed["admission_id"]="foreign"
  _check(Dictionary(controller.call("get_confirmed_craft_ground_transfer",_craft_id,first_id)).get("admission_id")==admission_id,"the reader does not expose mutable owner evidence")
 var actor:Node2D=registry.call("get_unit",String(ids[0]))
 var access:Dictionary=controller.call("get_campaign_ground_ship_access",_craft_id)
 if not _check(access.get("ok",false) and is_instance_valid(actor),"real landed ship supplies crew access"):await _finish();return
 var access_position:Vector2=access.position
 if actor.global_position.distance_to(access_position)>128.0:
  controller.call("_set_selected_fireteams",PackedStringArray([_team_id]),false)
  controller.call("_create_waypoints_for_selected_fireteams",access_position,true)
  if not _check(bool(controller.call("execute_selected_fireteam_orders")),"normal GO orders the operator toward the ship"):await _finish();return
  if not await _wait(func():return is_instance_valid(actor) and actor.global_position.distance_to(access_position)<=128.0,180000,"operator actually walks to the landed ship"):await _finish();return
 var board:Dictionary=controller.call("request_campaign_crew_boarding",_craft_id,_team_id)
 print("GROUND_MANIFEST_REAL_REBOARD_REQUEST ",board)
 if not _check(board.get("ok",false),"real mission crew boarding request is accepted"):await _finish();return
 var embarked:=await _wait(func():return is_instance_valid(actor) and bool(actor.get_meta("dropship_embarked",false)) and Dictionary(sim.call("get_hex_unit_state",String(ids[0]))).is_empty() and Dictionary(controller.get("_embarked_unit_ids")).has(String(ids[0])),30000,"real Ground owner confirms boarding and removes ground presence")
 if not embarked:await _finish();return
 var after_proof:Dictionary=live_proof.validate(_flow,mission,_craft_id,String(ids[0]),String(Dictionary(receipts[String(ids[0])]).get("admission_id","")))
 print("GROUND_MANIFEST_REAL_REBOARD_GROUND_PROOF ",after_proof)
 _check(not after_proof.get("ok",false),"old ground proof is rejected after actual reboarding")
 if has_transfer_reader:
  _check(Dictionary(controller.call("get_confirmed_craft_ground_transfer",_craft_id,first_id)).is_empty(),"real reboarding invalidates the transport-owned ground evidence")
 var has_reboard_reader:=controller.has_method("get_confirmed_craft_reboard")
 if _check(has_reboard_reader,"mission transport exposes confirmed ground-to-ship evidence"):
  var confirmed_reboard:Dictionary=controller.call("get_confirmed_craft_reboard",_craft_id,first_id)
  var reboard_binding:Dictionary=confirmed_reboard.get("actor_binding",{})
  _check(confirmed_reboard.get("admission_id")==admission_id and reboard_binding.get("actor")==actor.get_instance_id(),"real reboard binds the same actor and original ground admission")
  _check(confirmed_reboard.get("root_id")==sim.get_instance_id() and reboard_binding.get("context")==ground_binding.get("context") and int(reboard_binding.get("lifecycle",-1))==int(ground_binding.get("lifecycle",-1))+1,"real reboard advances the actor lifecycle in the same Ground Root")
  _check(Dictionary(controller.call("get_confirmed_craft_reboard","foreign-craft",first_id)).is_empty(),"a different craft cannot claim the genuine reboard")
  _check(Dictionary(controller.call("get_confirmed_craft_reboard",_craft_id,_pilot_id)).is_empty(),"pilot who never left cannot acquire a reboarding receipt")
  var renewed:Dictionary=controller.call("request_campaign_crew_deployment",_craft_id)
  if not _check(renewed.get("ok",false),"regular ship control requests a new disembark"):await _finish();return
  if not await _wait(func():return not Dictionary(sim.call("get_hex_unit_state",first_id)).is_empty() and not actor.get_meta("dropship_embarked",true),30000,"the same operator actually returns to the ground"):await _finish();return
  _check(Dictionary(controller.call("get_confirmed_craft_reboard",_craft_id,first_id)).is_empty(),"new deployment retires the previous reboarding receipt")
 print("GROUND_MANIFEST_REAL_BOUNDARY live transport only; no persisted manifest, home transfer, save/restore or second sortie claim")
 await _finish()

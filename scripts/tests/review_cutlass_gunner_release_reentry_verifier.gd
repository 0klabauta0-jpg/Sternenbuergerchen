extends SceneTree
## R14 exploration: real menu and normal points-purchase operations.
## This does not claim that purchased people reached the battlefield.
const GUARD=preload("res://scripts/tests/review2_isolated_user_guard.gd")
const MAP="res://maps/Ground_Mission02_128x128.json"
var passed:=0
var failed:=0
func check(ok:bool,label:String)->bool:
 if ok: passed+=1
 else: failed+=1
 print("PASS " if ok else "FAIL ",label)
 return ok
func _initialize()->void: call_deferred("run")
func wait_for(predicate:Callable,seconds:float)->bool:
 var deadline:=Time.get_ticks_msec()+int(seconds*1000.0)
 while Time.get_ticks_msec()<deadline:
  if predicate.call(): return true
  await process_frame
 return false
func finish()->void:
 if current_scene!=null: current_scene.queue_free();current_scene=null
 await process_frame
 print("CUTLASS_GUNNER_RELEASE %d/%d" % [passed,failed]);quit(1 if failed else 0)
func run()->void:
 if not GUARD.verdict_from_environment().get("ok",false): quit(2);return
 var menu:Node=load("res://scenes/ui/main_menu.tscn").instantiate()
 root.add_child(menu);current_scene=menu
 for i in 5: await process_frame
 var begin:Button=menu.get_node_or_null("MenuRail/MenuMargin/MenuVBox/MenuButtons/SingleplayerButton")
 if not check(is_instance_valid(begin) and not begin.disabled,"normal skirmish menu is available"): await finish();return
 begin.pressed.emit()
 var map_button:Button=null
 for button in menu.find_children("GefechtMap_*","Button",true,false):
  if String(button.get_meta("map_path",""))==MAP:map_button=button;break
 if not check(is_instance_valid(map_button) and not map_button.disabled,"GM02 is selectable"):await finish();return
 map_button.button_pressed=true
 var points:Button=menu.find_child("SkirmishPointsStart",true,false)
 if not check(is_instance_valid(points) and not points.disabled,"normal points-base option is available"):await finish();return
 points.pressed.emit()
 var budget:Button=menu.find_child("StartBudget1500",true,false)
 if not check(is_instance_valid(budget) and not budget.disabled,"1500-point base is selectable"):await finish();return
 budget.pressed.emit()
 if not check(await wait_for(func():return current_scene!=null and current_scene.scene_file_path=="res://scenes/meta/meta_layer_test.tscn",90.0),"normal menu starts real points flow"):await finish();return
 var flow:Node=current_scene
 if not check(await wait_for(func():return is_instance_valid(flow.get("_singleplayer_runtime")) and flow.has_meta("skirmish_map_start_status"),90.0),"normal map start reaches a reported state"):await finish();return
 var runtime:Node=flow.get("_singleplayer_runtime")
 print("R14_POINTS_INITIAL ",flow.get_meta("skirmish_map_start_status")," active_mission=",is_instance_valid(flow.get("_active_mission")))
 if not check(not is_instance_valid(flow.get("_active_mission")),"empty points start remains at base before purchases"):await finish();return
 var pad:Dictionary=runtime.call("request_operation","skirmish_build",{"item_id":"pad"})
 if not check(pad.get("ok",false),"buy one real pad: "+str(pad)):await finish();return
 var ship:Dictionary=runtime.call("request_operation","skirmish_ship",{"item_id":"cutlass"})
 if not check(ship.get("ok",false),"buy real Cutlass: "+str(ship)):await finish();return
 var pilot:Dictionary=runtime.call("request_operation","skirmish_person",{"role":"pilot","experience":"junior","armor":"suit","weapon":"pistol","candidate_index":0})
 if not check(pilot.get("ok",false),"recruit real pilot: "+str(pilot)):await finish();return
 var bought:=0
 for i in 12:
  var recruited:Dictionary=runtime.call("request_operation","skirmish_person",{"role":"operator","experience":"junior","armor":"suit","weapon":"pistol","candidate_index":0})
  if not recruited.get("ok",false):
   print("R14_POINTS_RECRUIT_STOP index=",i," result=",recruited)
   break
  bought+=1
 check(bought==12,"12 operators acquired through normal points transactions, count="+str(bought))
 var roster:Array=flow.get("_all_team_units")
 print("R14_POINTS_ROSTER count=",roster.size()," aircraft=",flow.get("_homebase_aircraft_definitions")," pilot=",pilot)
 check(roster.size()==13,"real base owns the pilot and 12 operators")
 var screen:Node=flow.get_node_or_null("HomebaseScreen")
 if not check(is_instance_valid(screen),"real homebase screen exists"):await finish();return
 var teams:Array=screen.call("_get_fireteam_definitions_snapshot")
 while teams.size()<3:
  var old_size:=teams.size()
  var added:Dictionary=screen.call("request_operation","add_fireteam",{})
  teams=screen.call("_get_fireteam_definitions_snapshot")
  if teams.size()<=old_size:
   print("R14_POINTS_TEAM_STOP ",added)
   break
 if not check(teams.size()>=3,"three real fireteams available"):await finish();return
 var assigned:=0
 for person:Dictionary in roster:
  if String(person.get("roster_role_category",""))=="pilot":continue
  var team_id:=String(teams[assigned / 4].get("id",""))
  var result:Dictionary=screen.call("request_operation","assign",{"unit_id":person.unit_id,"fireteam_id":team_id})
  if not result.get("ok",false):
   print("R14_POINTS_ASSIGN_STOP unit=",person.unit_id," team=",team_id," result=",result)
   break
  assigned+=1
 check(assigned==12,"12 operators assigned via normal commands, count="+str(assigned))
 var craft_id:=String(ship.get("craft_id",""))
 var pilot_id:=String(pilot.get("unit_id",""))
 var pilot_assignment:Dictionary=screen.call("request_operation","pilot",{"unit_id":pilot_id,"craft_id":craft_id})
 if not check(pilot_assignment.get("ok",false),"normal pilot assignment: "+str(pilot_assignment)):await finish();return
 var first_team:=String(teams[0].get("id",""))
 var reentry:Dictionary={"called":false,"result":{}}
 var base:Node=runtime.call("get_base_personnel_runtime")
 var nested:=func()->void:
  if reentry.called:return
  reentry.called=true
  reentry.result=screen.call("request_operation","board",{"craft_id":craft_id,"fireteam_id":String(teams[1].id)})
 base.state_changed.connect(nested)
 var boarded:Dictionary=screen.call("request_operation","board",{"craft_id":craft_id,"fireteam_id":first_team})
 base.state_changed.disconnect(nested)
 if not check(boarded.get("ok",false),"normal first-team boarding request: "+str(boarded)):await finish();return
 check(reentry.called and reentry.result.get("reason")=="boarding_in_progress","synchronous second team is rejected while first boarding is being committed")
 var first_ids:Array=Array(screen.call("_get_member_unit_ids_for_fireteam",first_team))
 first_ids.append(pilot_id)
 var aboard:=await wait_for(func():
  var got:Dictionary={}
  for person:Dictionary in Array(base.call("get_snapshot").get("units",[])):
   if person.get("status")=="aboard" and person.get("craft_id")==craft_id:got[String(person.get("unit_id",""))]=true
  for id in first_ids:
   if not got.has(String(id)):return false
  return true
 ,120.0)
 if not check(aboard,"first team and pilot physically reach and board Cutlass"):await finish();return
 var gunner_id:=String(first_ids[0])
 var set_gunner:Dictionary=screen.call("request_operation","board_person",{"craft_id":craft_id,"unit_id":gunner_id,"seat":"gunner"})
 if not check(set_gunner.get("ok",false) and String(base.call("get_gunner_id",craft_id))==gunner_id,"existing passenger becomes actual gunner"):await finish();return
 var next_ids:=PackedStringArray(screen.call("_get_member_unit_ids_for_fireteam",String(teams[1].id)))
 if not check(next_ids.size()>0,"another real passenger is available"):await finish();return
 var release_probe:Dictionary={"called":false,"reserved":false,"result":{},"gunner_after":""}
 var on_change:=func()->void:
  if release_probe.called:return
  release_probe.called=true
  release_probe.reserved=Dictionary(base.get("_boarding_reservations")).has(craft_id)
  release_probe.result=screen.call("request_operation","board_person",{"craft_id":craft_id,"unit_id":gunner_id,"seat":"passenger"})
  release_probe.gunner_after=String(base.call("get_gunner_id",craft_id))
 base.state_changed.connect(on_change)
 var outer:Dictionary=screen.call("request_operation","board_person",{"craft_id":craft_id,"unit_id":String(next_ids[0]),"seat":"passenger"})
 base.state_changed.disconnect(on_change)
 print("CUTLASS_GUNNER_RELEASE_REENTRY ",release_probe," outer=",outer)
 check(outer.get("ok",false),"outer passenger boarding remains accepted")
 check(release_probe.called and release_probe.reserved,"release_probe command runs synchronously inside actual walk reservation")
 check(not release_probe.result.get("ok",false) and release_probe.gunner_after==gunner_id,"blocked gunner release reports failure and keeps the actual seat")
 var passenger_id:=String(next_ids[0])
 var landed:=await wait_for(func():
  for person:Dictionary in Array(base.call("get_snapshot").get("units",[])):
   if person.get("unit_id")==passenger_id and person.get("status")=="aboard" and person.get("craft_id")==craft_id:return not base.call("is_boarding_in_progress",craft_id)
  return false
 ,120.0)
 if not check(landed,"outer passenger physically boards and reservation ends"):await finish();return
 var later:Dictionary=screen.call("request_operation","board_person",{"craft_id":craft_id,"unit_id":gunner_id,"seat":"passenger"})
 check(later.get("ok",false) and String(base.call("get_gunner_id",craft_id)).is_empty(),"normal subsequent seat change succeeds and actually frees the gunner seat")
 await finish()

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
 print("R14_POINTS_DEPLOY %d/%d" % [passed,failed]);quit(1 if failed else 0)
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
 var craft_view:Dictionary=Array(screen.call("get_operations_snapshot",false).get("crafts",[]))[0]
 var seat:Dictionary=load("res://scripts/ui/components/ship_detail_panel.gd").seat_layout(craft_view)
 check(int(seat.get("passengers",-1))==6,"existing Cutlass seat layout supplies six passenger places")
 var second_team:=String(teams[1].get("id",""))
 var navigation:Dictionary=screen.call("request_operation","navigate",{"mode":"mission"})
 check(navigation.get("ok",false),"normal operations navigation opens the flight deck")
 var focused:Dictionary=screen.call("request_operation","focus_fireteam",{"fireteam_id":second_team})
 check(focused.get("ok",false),"second team can be selected normally")
 var presenter:Node=screen.get("_operations_presenter")
 if presenter!=null:
  presenter.call("refresh")
  var board_button:Button=presenter.get("_board")
  var ui_before:Dictionary=base.call("get_snapshot").duplicate(true)
  print("CUTLASS_CAPACITY_UI button_visible=",board_button.is_visible_in_tree() if board_button!=null else false," disabled=",board_button.disabled if board_button!=null else true)
  if board_button!=null and board_button.is_visible_in_tree() and not board_button.disabled:
   board_button.pressed.emit()
   check(base.call("get_snapshot")==ui_before,"visible boarding button cannot start an over-capacity walk")
   var feedback:Label=presenter.get("_feedback")
   check(feedback!=null and feedback.text.contains("Nicht genug Plätze"),"boarding button explains the existing seat limit")
  else:
   check(false,"normal boarding button is visible and enabled for the second team")
 else:check(false,"normal homebase presenter exists")
 var before_payload:Array=Array(screen.call("_get_homebase_direct_payload_fireteam_ids_for_craft_raw",craft_id)).duplicate()
 var before_state:Dictionary=base.call("get_snapshot").duplicate(true)
 var next:Dictionary=screen.call("request_operation","board",{"craft_id":craft_id,"fireteam_id":second_team})
 print("CUTLASS_CAPACITY_SECOND ",next)
 check(not next.get("ok",false) and String(next.get("reason",""))=="seats_full","second four-person team is rejected before overfilling")
 check(Array(screen.call("_get_homebase_direct_payload_fireteam_ids_for_craft_raw",craft_id))==before_payload,"rejected team does not enter transport payload")
 check(base.call("get_snapshot")==before_state,"rejected team does not change personnel or walking state")
 var candidates:=PackedStringArray(screen.call("_get_member_unit_ids_for_fireteam",second_team))
 if not check(candidates.size()>=4,"second team supplies distinct single-person candidates"):await finish();return
 for i in 3:
  var person_id:=String(candidates[i])
  var requested_seat:="gunner" if i==2 else "passenger"
  var single_reentry:Dictionary={"called":false,"result":{}}
  var nested_person:=func(_units:Variant,_teams:Variant)->void:
   if single_reentry.called:return
   single_reentry.called=true
   single_reentry.result=screen.call("request_operation","board_person",{"craft_id":craft_id,"unit_id":String(candidates[3]),"seat":"passenger"})
  var nested_team_before:String=String(screen.call("_get_fireteam_id_for_unit",String(candidates[3])))
  if i==1:screen.fireteam_context_changed.connect(nested_person)
  var single:Dictionary=screen.call("request_operation","board_person",{"craft_id":craft_id,"unit_id":person_id,"seat":requested_seat})
  if i==1:
   screen.fireteam_context_changed.disconnect(nested_person)
   print("CUTLASS_SINGLE_REENTRY ",single_reentry," outer=",single)
   check(single_reentry.called and not single_reentry.result.get("ok",false) and single_reentry.result.get("reason")=="seats_full","nested seventh passenger is rejected during fireteam signal")
   check(String(screen.call("_get_fireteam_id_for_unit",String(candidates[3])))==nested_team_before,"nested refusal preserves the other person's fireteam")
  if not check(single.get("ok",false),"normal individual "+requested_seat+" request accepted: "+str(single)):await finish();return
  var landed:=await wait_for(func():
   for person:Dictionary in Array(base.call("get_snapshot").get("units",[])):
    if person.get("unit_id")==person_id and person.get("status")=="aboard" and person.get("craft_id")==craft_id:return not base.call("is_boarding_in_progress",craft_id)
   return false
  ,120.0)
  if not check(landed,"individual "+requested_seat+" physically boards"):await finish();return
 check(String(base.call("get_gunner_id",craft_id))==String(candidates[2]),"six passengers and the individually boarded gunner retain separate seats")
 var team_before:String=String(screen.call("_get_fireteam_id_for_unit",String(candidates[3])))
 var before_single:Dictionary=base.call("get_snapshot").duplicate(true)
 var over:Dictionary=screen.call("request_operation","board_person",{"craft_id":craft_id,"unit_id":String(candidates[3]),"seat":"passenger"})
 check(not over.get("ok",false) and over.get("reason")=="seats_full","seventh passenger is refused")
 check(base.call("get_snapshot")==before_single and String(screen.call("_get_fireteam_id_for_unit",String(candidates[3])))==team_before,"seventh passenger refusal preserves personnel and fireteam membership")
 var start_ready:=bool(screen.call("can_request_mission_start"))
 print("R14_POINTS_READY ",start_ready," selected=",flow.get("_selected_mission_id")," map=",flow.get("_selected_mission_map_path"))
 if not check(start_ready,"normal mission start is ready after completed boarding"):await finish();return
 screen.call("request_mission_start")
 if not check(await wait_for(func():return is_instance_valid(flow.call("get_active_mission")),90.0),"normal mission start opens a real mission"):await finish();return
 var mission:Node=flow.call("get_active_mission")
 print("R14_POINTS_MISSION_CLASS path=",mission.scene_file_path," children=",mission.get_children())
 var nodes_ready:=await wait_for(func():return is_instance_valid(mission) and mission.get_node_or_null("MissionSetup")!=null and mission.get_node_or_null("TacticalController")!=null and mission.get_node_or_null("Primary3DView")!=null and mission.get_node_or_null("SimulationRoot")!=null and mission.get_node_or_null("UnitRegistry")!=null,45.0)
 print("R14_POINTS_MISSION_NODES ready=",nodes_ready," children=",mission.get_children() if is_instance_valid(mission) else [])
 var setup:Node=mission.get_node_or_null("MissionSetup")
 var controller:Node=mission.get_node_or_null("TacticalController")
 var view:Node=mission.get_node_or_null("Primary3DView")
 var sim:Node=mission.get_node_or_null("SimulationRoot")
 var registry:Node=mission.get_node_or_null("UnitRegistry")
 if not check(is_instance_valid(setup) and is_instance_valid(controller) and is_instance_valid(view) and is_instance_valid(sim) and is_instance_valid(registry),"real mission owns map, transport and actor state"):await finish();return
 check(String(setup.get("map_file_path"))==MAP,"normal mission retained the menu-selected GM02 map")
 var handoff:Dictionary=flow.call("get_homebase_to_mission_handoff_snapshot")
 print("R14_POINTS_HANDOFF ",handoff)
 var mission_craft:=String(Dictionary(handoff.get("planning",{})).get("mission_drop_craft_id",""))
 if not check(mission_craft==craft_id,"real mission handoff retains the purchased Cutlass identity"):await finish();return
 var ready:=await wait_for(func():
  var state:Dictionary=controller.call("get_planning_state")
  return String(state.get("mission_drop_state",""))=="waiting"
 ,80.0)
 print("R14_POINTS_MISSION_READY ",ready)
 check(ready,"actual transport reaches its mission waiting state")
 if not ready:await finish();return
 var data:Variant=JSON.parse_string(FileAccess.get_file_as_string(MAP))
 var alpha:Dictionary=Dictionary(Dictionary(data).get("markers",{})).get("spawn_alpha",{})
 if not check(alpha.has("x") and alpha.has("y"),"GM02 supplies its authored landing marker"):await finish();return
 var lz:=Vector2(float(alpha.x),float(alpha.y))
 var terrain:Node=mission.get_node("TerrainRegistry")
 var center:Vector2i=terrain.call("world_to_grid",lz)
 var found:=false
 var reasons:Dictionary={}
 await physics_frame
 for radius in range(0,19):
  if found:break
  for dx in range(-radius,radius+1):
   if found:break
   for dy in range(-radius,radius+1):
    if maxi(absi(dx),absi(dy))!=radius:continue
    var candidate:Vector2=terrain.call("grid_to_world",center+Vector2i(dx,dy))
    var simple:Dictionary=controller.call("_validate_campaign_field_lz",candidate)
    if not simple.get("ok",false):
     var why:String="simple:"+String(simple.get("reason","unknown"));reasons[why]=int(reasons.get(why,0))+1;continue
    var full:Dictionary=controller.call("_prepare_ground_ship_landing",craft_id,{"resolved_lz_position":candidate})
    if full.get("ok",false):lz=candidate;found=true;break
    var why:String="full:"+String(full.get("reason","unknown"));reasons[why]=int(reasons.get(why,0))+1
 print("R14_POINTS_LZ_REJECTIONS ",reasons)
 if not check(found,"existing landing owner finds a legal unchanged-map footprint"):await finish();return
 view.call("focus_world_position",lz)
 controller.call("_on_mission_dropship_card_set_lz_pressed",craft_id)
 for i in 3:await process_frame
 if not check(bool(controller.call("_place_lz_from_screen_position",view.call("world_to_screen_position",lz))),"normal LZ control accepts the selected legal position"):await finish();return
 controller.call("_on_mission_dropship_card_drop_pressed",craft_id)
 if not check(await wait_for(func():return bool(Dictionary(controller.call("get_planning_state")).get("drop_ship_requested",false)),12.0),"normal drop button requests the real transport"):await finish();return
 var payload:Array=Array(Dictionary(controller.call("get_planning_state")).get("embarked_unit_ids",[])).duplicate()
 var handoff_trial := OS.get_environment("SB_GM02_CREW_HANDOFF_EXPERIMENT") == "1"
 var publication: Dictionary = {"called":false,"coherent":false}
 var observe_handoff := func() -> void:
  if publication.called or not base.has_method("has_mission_ground_personnel") or not base.call("has_mission_ground_personnel"): return
  publication.called = true
  var absent := 0
  for id in payload:
   if not base.call("_unit_is_home", String(id)): absent += 1
  publication.coherent = absent == payload.size() and base.call("get_payload_presence", craft_id).member_count == 0 and base.call("is_pilot_aboard", craft_id)
 if handoff_trial:
  flow.set_meta("experimental_direct_crew_handoff", true)
  base.state_changed.connect(observe_handoff)
 print("R14_POINTS_DROP_PAYLOAD ",payload)
 if not check(payload.size()==7,"transport contains the seven boarded operators"):await finish();return
 var deployed:=await wait_for(func():
  var state:Dictionary=controller.call("get_planning_state")
  for id in payload:
   if not Array(state.get("deployed_unit_ids",[])).has(id):return false
  return Array(state.get("embarked_unit_ids",[])).is_empty()
 ,100.0)
 if not check(deployed,"all seven operators deploy through the timed real transport"):await finish();return
 var active:Dictionary={}
 for actor in Array(registry.call("get_all_units")):
  if not is_instance_valid(actor) or not actor.has_method("get_unit_id") or not actor.has_method("get_team_id"):continue
  var id:=String(actor.call("get_unit_id"))
  if not Dictionary(sim.call("get_hex_unit_state",id)).is_empty():active[id]=String(actor.call("get_team_id"))
 print("R14_POINTS_DEPLOYED_ACTORS ",JSON.stringify(active))
 var all_present:=true
 for id in payload:
  if not active.has(String(id)):all_present=false
 check(all_present,"all deployed payload IDs have actual registered ground state")
 var receipts:Dictionary={}
 for id in payload:
  var state:Dictionary=sim.call("get_hex_unit_state",String(id))
  var admission:=String(state.get("admission_id",""))
  receipts[String(id)]={"admission_id":admission,"receipt":sim.call("get_hex_ground_deployment_receipt",admission,String(id)),"actor_bound":is_instance_valid(registry.call("get_unit",String(id)))}
 print("R14_REAL_DROP_RECEIPTS ",JSON.stringify(receipts))
 var all_receipts:=true
 for id in payload:
  if not Dictionary(receipts[String(id)].receipt).get("ok",false) or not receipts[String(id)].actor_bound:all_receipts=false
 check(all_receipts,"every dropped person has a real root admission receipt and registry actor")
 var card:Dictionary=controller.call("_find_mission_dropship_card_entry",craft_id)
 print("R14_POINTS_POST_DROP_CARD ",card)
 var returning:=await wait_for(func():
  var entry:Dictionary=controller.call("_find_mission_dropship_card_entry",craft_id)
  return String(entry.get("state",""))=="to_homebase" or String(Dictionary(flow.get("_aircraft_location_by_craft")).get(craft_id,""))=="homebase"
 ,80.0)
 print("R14_POINTS_AUTOMATIC_RETURN ",returning," card=",controller.call("_find_mission_dropship_card_entry",craft_id)," locations=",flow.get("_aircraft_location_by_craft"))
 if not check(returning,"real empty ship automatically begins returning home after drop"):await finish();return
 var home:=await wait_for(func():return String(Dictionary(flow.get("_aircraft_location_by_craft")).get(craft_id,""))=="homebase",100.0)
 print("R14_POINTS_RETURN_HOME ",home," mission_alive=",is_instance_valid(flow.call("get_active_mission"))," locations=",flow.get("_aircraft_location_by_craft")," card=",controller.call("_find_mission_dropship_card_entry",craft_id))
 check(home,"automatic return carries the purchased craft back to its homebase")
 if home:
  var still_ground:=0
  if is_instance_valid(flow.call("get_active_mission")):
   for id in payload:
    if is_instance_valid(registry.call("get_unit",String(id))) and not Dictionary(sim.call("get_hex_unit_state",String(id))).is_empty():still_ground+=1
  print("R14_POINTS_RETURN_GROUND ",still_ground,"/",payload.size())
  check(still_ground==payload.size(),"all seven original operators remain on mission ground after craft return")
 if not home:await finish();return
 if handoff_trial:
  base.state_changed.disconnect(observe_handoff)
  var handoff_result: Dictionary = flow.get_meta("experimental_direct_crew_handoff_result", {})
  print("R14_SECOND_HOME_HANDOFF ",handoff_result," publication=",publication)
  if not check(handoff_result.get("ok",false) and PackedStringArray(handoff_result.get("unit_ids",[])).size() == payload.size(),"the actual return commits exactly the full dropped crew at its owner boundary"):await finish();return
  check(publication.called and publication.coherent, "synchronous listener sees absent crew and unstaged seats together, with pilot still aboard")
  var checkpoint: Dictionary = base.call("export_checkpoint_state")
  check(checkpoint.get("reason") == "base_checkpoint_mission_ground_unsupported", "unsupported mission-ground state rejects checkpoint export")
  var historical: Dictionary = base.call("export_state")
  check(historical.get("reason") == "base_checkpoint_mission_ground_unsupported", "the older export cannot represent ground personnel as at home")
 var opened:Dictionary=flow.call("open_location_view","homebase",craft_id)
 print("R14_SECOND_HOME_OPEN ",opened)
 if not check(opened.get("ok",false),"normal location control opens the returned craft's base"):await finish();return
 var available:=await wait_for(func():return not bool(screen.call("_operations_craft_busy",craft_id)),60.0)
 print("R14_SECOND_HOME_CRAFT available=",available," base_presence=",base.call("get_payload_presence",craft_id)," craft=",screen.call("_snapshot_craft_entry",craft_id))
 if not check(available,"returned Cutlass becomes available for boarding"):await finish();return
 var remaining_team:=String(teams[2].id)
 var remaining_ids:=PackedStringArray(screen.call("_get_member_unit_ids_for_fireteam",remaining_team))
 print("R14_SECOND_TEAM members=",remaining_ids," pilot=",pilot_id," last_single=",candidates[3])
 if not check(remaining_ids.size()==4,"third original fireteam still has four home members"):await finish();return
 var second_board:Dictionary=screen.call("request_operation","board",{"craft_id":craft_id,"fireteam_id":remaining_team})
 print("R14_SECOND_BOARD ",second_board)
 if not check(second_board.get("ok",false),"normal second-sortie fireteam boarding is accepted"):await finish();return
 var second_arrived := await wait_for(func(): return not base.call("is_boarding_in_progress",craft_id), 120.0)
 var second_people: Dictionary = {}
 var home_sim: Node = base.get("_sim")
 var people: Dictionary = base.get("_states")
 for id in remaining_ids:
  var person: Dictionary = people.get(id,{})
  var ground: Dictionary = home_sim.call("get_hex_unit_state",id)
  second_people[id] = {"status":person.get("status"),"craft_id":person.get("craft_id"),"action":person.get("action"),"result":person.get("last_result"),"grid":ground.get("grid"),"movement":home_sim.call("get_hex_movement_readout",id)}
  second_arrived = second_arrived and person.get("status")=="aboard" and person.get("craft_id")==craft_id
 print("R14_SECOND_BOARD_COMPLETION people=",second_people," group=",Dictionary(base.get("_board_groups")).get(craft_id,{})," staged=",screen.call("_get_homebase_direct_payload_fireteam_ids_for_craft_raw",craft_id)," boarding_clock=",screen.call("_get_homebase_boarding_elapsed_seconds",remaining_team)," home_tick=",home_sim.get("tick_counter"))
 if not check(second_arrived,"four further personnel physically board the returned ship"):await finish();return
 var last_id:=String(candidates[3])
 var last_board:Dictionary=screen.call("request_operation","board_person",{"craft_id":craft_id,"unit_id":last_id,"seat":"passenger"})
 print("R14_SECOND_LAST_BOARD ",last_board)
 if not check(last_board.get("ok",false),"last remaining operator is accepted on board"):await finish();return
 var last_arrived:=await wait_for(func():
  for person:Dictionary in Array(base.call("get_snapshot").get("units",[])):
   if person.get("unit_id")==last_id and person.get("status")=="aboard" and person.get("craft_id")==craft_id:return not base.call("is_boarding_in_progress",craft_id)
  return false
 ,120.0)
 if not check(last_arrived,"last operator physically boards without forced movement"):await finish();return
 var first_ground:=0
 for id in payload:
  if is_instance_valid(registry.call("get_unit",String(id))) and not Dictionary(sim.call("get_hex_unit_state",String(id))).is_empty():first_ground+=1
 print("R14_SECOND_READY first_ground=",first_ground," launch_ready=",screen.call("can_request_mission_start")," base_presence=",base.call("get_payload_presence",craft_id))
 check(first_ground==payload.size(),"first seven remain on mission ground while five replacements board")
 if handoff_trial:
  var same_admissions := true
  var states: Dictionary = base.get("_states")
  for raw_id in payload:
   var id := String(raw_id)
   var actor: Node = registry.call("get_unit", id)
   var prior_ground: Dictionary = states[id].get("mission_ground_receipt", {})
   same_admissions = same_admissions and is_instance_valid(actor) and actor.get_instance_id() == prior_ground.get("actor_instance_id") and sim.call("get_hex_ground_deployment_receipt", receipts[id].admission_id, id).get("ok",false)
  check(same_admissions and base.call("is_pilot_aboard", craft_id), "the same actor instances and admissions remain on the field while the pilot boards neither new team")
  if check(screen.call("can_request_mission_start", craft_id), "the normal second departure request is available after physical boarding"):
   var pending: Array = flow.get("_pending_mission_craft_transfers").duplicate(true)
   screen.call("request_mission_start", craft_id)
   var refusal: Dictionary = screen.get_meta("singleplayer_departure_error", {})
   check(refusal.get("reason") == "reinforcement_slots_unavailable" and flow.get("_pending_mission_craft_transfers") == pending and flow.call("get_active_mission") == mission, "second launch is refused before replacing the seven resident actors or creating a transfer")
 print("R14_POINTS_BOUNDARY second crew boarded; no second drop, 24-actor or performance claim")
 await finish()

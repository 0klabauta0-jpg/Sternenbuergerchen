extends SceneTree
## Actual current skirmish menu, normal timed drop and normal TAKE/GO.
## No forced transport, movement, contact, damage or simulation time.
const GUARD=preload("res://scripts/tests/review2_isolated_user_guard.gd")
const MENU="res://scenes/ui/main_menu.tscn"
const META="res://scenes/meta/meta_layer_test.tscn"
const MAP="res://maps/Ground_Mission01_32x32.json"
const SCENARIO="res://data/mission_scenarios/ground_mission01_default.json"
var checks:=0
var failed:=0
var contacts:Array=[]
var hits:Array=[]
var observed_fire:Dictionary={}
var samples:Array=[]
var _seen_actors:Dictionary={}
var _seen_actor_instances:Dictionary={}
func check(ok:bool,label:String)->bool:
 checks+=1
 if not ok: failed+=1
 print("PASS: " if ok else "FAIL: ",label)
 return ok
func _initialize()->void: call_deferred("_run")
func _contact(attacker:Variant,target:Variant)->void:
 contacts.append({"physics_frame":Engine.get_physics_frames(),"attacker":str(attacker),"target":str(target)})
func _damage(amount:Variant,health:Variant,context:Variant,id:String)->void:
 hits.append({"physics_frame":Engine.get_physics_frames(),"process_frame":Engine.get_process_frames(),"id":id,"amount":amount,"health":health,"context":context.duplicate(true) if context is Dictionary else {}})
func _wait(label:String,predicate:Callable,seconds:float)->bool:
 var deadline:=Time.get_ticks_msec()+int(seconds*1000.0)
 while Time.get_ticks_msec()<deadline:
  if bool(predicate.call()): return true
  await process_frame
 return check(false,"timeout: "+label)
func _planning(controller:Node)->Dictionary:
 return Dictionary(controller.call("get_planning_state"))
func _positions(registry:Node,ids:Array)->Dictionary:
 var result:Dictionary={}
 for id in ids:
  var actor:Node=registry.call("get_unit",String(id))
  if actor is Node2D: result[String(id)]=actor.position
 return result
func _capture_fire(driver:Node)->void:
 for item in Array(driver.call("get_fire_event_snapshot")):
  var event:Dictionary=item
  var key:=String(event.get("event_id",""))
  if not key.is_empty(): observed_fire[key]=event.duplicate(true)
func _observe_actors(registry:Node)->void:
 for actor in Array(registry.call("get_all_units")):
  if not is_instance_valid(actor) or not actor.has_method("get_unit_id"): continue
  var id:=String(actor.call("get_unit_id"))
  if _seen_actor_instances.has(actor.get_instance_id()): continue
  _seen_actor_instances[actor.get_instance_id()]=true
  _seen_actors[id]={"team":String(actor.call("get_team_id")),"health":actor.call("get_health")}
  if actor.has_signal("damage_applied"): actor.damage_applied.connect(_damage.bind(id))
func _has_correlated_hit(min_frame:int=-1,max_frame:int=9223372036854775807)->bool:
 for hit in hits:
  if int(hit.get("process_frame",-1))<min_frame or int(hit.get("process_frame",-1))>max_frame: continue
  var context:Dictionary=hit.context
  var event_id:=String(context.get("fire_event_id",""))
  if event_id.is_empty() or not observed_fire.has(event_id): continue
  var event:Dictionary=observed_fire[event_id]
  if bool(event.get("combat_hit",false)) and String(event.get("target_unit_id",""))==String(hit.id) and float(hit.amount)>0.0: return true
 return false
func _sample_window_complete(min_frame:int,max_frame:int)->bool:
 if max_frame-min_frame!=119:return false
 var expected:=min_frame
 for sample:Dictionary in samples:
  var frame:=int(sample.get("frame",-1))
  if frame<min_frame:continue
  if frame>max_frame:break
  if frame!=expected:return false
  expected+=1
 return expected==max_frame+1
func _actor_state(registry:Node,sim:Node)->Dictionary:
 var result:Dictionary={}
 for actor in Array(registry.call("get_all_units")):
  if not is_instance_valid(actor) or not actor.has_method("get_unit_id"): continue
  var id:=String(actor.call("get_unit_id"))
  var command:Variant=actor.call("get_current_unit_command") if actor.has_method("get_current_unit_command") else null
  result[id]={"team":String(actor.call("get_team_id")),"health":actor.call("get_health"),"position":str(actor.position) if actor is Node2D else "","ground":str(sim.call("get_hex_unit_state",id)),"command":str(command.to_dict()) if command!=null and command.has_method("to_dict") else str(command)}
 return result
func _run()->void:
 if not GUARD.verdict_from_environment().ok: print("R14 ISOLATION REFUSED"); quit(2); return
 root.size=Vector2i(1280,720)
 var profile:=OS.get_cmdline_user_args().has("--r14-profile")
 var menu:Node=load(MENU).instantiate()
 root.add_child(menu); current_scene=menu
 for i in 5: await process_frame
 var button:Button=menu.get_node_or_null("MenuRail/MenuMargin/MenuVBox/MenuButtons/SingleplayerButton")
 if not check(is_instance_valid(button) and not button.disabled,"normal skirmish menu button is available"): await finish(); return
 button.pressed.emit()
 var preset:Button=menu.find_child("SkirmishPreset_early",true,false)
 if not check(is_instance_valid(preset) and not preset.disabled and String(menu.call("get_gefecht_map_path"))==MAP,"normal menu selects authored GM01 and early preset"): await finish(); return
 preset.pressed.emit()
 if not await _wait("normal skirmish flow",func():return current_scene!=null and current_scene.scene_file_path==META,35.0): await finish(); return
 var flow:Node=current_scene
 if not await _wait("real selected mission",func():return is_instance_valid(flow) and is_instance_valid(flow.call("get_active_mission")),90.0): await finish(); return
 var mission:Node=flow.call("get_active_mission")
 var controller:Node=mission.get_node_or_null("TacticalController")
 var view:Node=mission.get_node_or_null("Primary3DView")
 var sim:Node=mission.get_node_or_null("SimulationRoot")
 var driver:Node=mission.get_node_or_null("CombatLoopDriver")
 var registry:Node=mission.get_node_or_null("UnitRegistry")
 if not check(is_instance_valid(controller) and is_instance_valid(view) and is_instance_valid(sim) and is_instance_valid(driver) and is_instance_valid(registry),"real mission owns simulation, combat and view"): await finish(); return
 check(String(mission.get_node("MissionSetup").get("map_file_path"))==MAP and String(mission.get_node("MissionSetup").get("scenario_file_path"))==SCENARIO,"mission uses the menu's authored map and enemy scenario")
 if driver.has_signal("contact_established"): driver.contact_established.connect(_contact)
 _observe_actors(registry)
 var handoff:Dictionary=flow.call("get_homebase_to_mission_handoff_snapshot")
 var craft_id:=String(Dictionary(handoff.get("planning",{})).get("mission_drop_craft_id",""))
 if not check(not craft_id.is_empty(),"normal handoff supplies its transport identity"): await finish(); return
 if not await _wait("normal ship arrival",func():return String(_planning(controller).get("mission_drop_state",""))=="waiting",65.0): await finish(); return
 var map:Variant=JSON.parse_string(FileAccess.get_file_as_string(MAP))
 var markers:Dictionary=Dictionary(map).get("markers",{})
 var alpha:Dictionary=markers.get("spawn_alpha",{})
 var target_marker := "spawn_enemy_patrol" if OS.get_cmdline_user_args().has("--r14-patrol") else ("spawn_alpha" if OS.get_cmdline_user_args().has("--r14-origin") else ("objective_point" if OS.get_cmdline_user_args().has("--r14-flank") else "spawn_enemy_defense"))
 var objective:Dictionary=markers.get(target_marker,{})
 if not check(alpha.has("x") and alpha.has("y") and objective.has("x") and objective.has("y"),"authored landing and objective markers exist"): await finish(); return
 var lz:=Vector2(float(alpha.x),float(alpha.y))
 var target:=Vector2(float(objective.x),float(objective.y))
 if OS.get_cmdline_user_args().has("--r14-flank"): target += Vector2(-128.0,40.0)
 # Search the unchanged map through the same candidate-only footprint guard
 # used by Drop. The authored marker itself can lack enough clearance.
 var terrain:Node=mission.get_node("TerrainRegistry")
 var center:Vector2i=terrain.call("world_to_grid",lz)
 var found_lz:=false
 await physics_frame
 for radius in range(0,19):
  if found_lz: break
  for dx in range(-radius,radius+1):
   if found_lz: break
   for dy in range(-radius,radius+1):
    if maxi(absi(dx),absi(dy))!=radius: continue
    var candidate:Vector2=terrain.call("grid_to_world",center+Vector2i(dx,dy))
    var simple:Dictionary=controller.call("_validate_campaign_field_lz",candidate)
    if not simple.get("ok",false): continue
    var full:Dictionary=controller.call("_prepare_ground_ship_landing",craft_id,{"resolved_lz_position":candidate})
    if full.get("ok",false): lz=candidate; found_lz=true; break
 if not check(found_lz,"unchanged terrain has an owner-validated full ship footprint near the marker"): await finish(); return
 view.call("focus_world_position",lz)
 controller.call("_on_mission_dropship_card_set_lz_pressed",craft_id)
 for i in 3: await process_frame
 if not check(bool(controller.call("_place_lz_from_screen_position",view.call("world_to_screen_position",lz))),"normal LZ handler accepts authored location"): await finish(); return
 print("R14_DROP_BEFORE craft=",craft_id," card=",controller.call("_find_mission_dropship_card_entry",craft_id))
 controller.call("_on_mission_dropship_card_drop_pressed",craft_id)
 print("R14_DROP_AFTER card=",controller.call("_find_mission_dropship_card_entry",craft_id)," feedback=",controller.get("_last_command_text"))
 if not await _wait("normal drop request",func():return bool(_planning(controller).get("drop_ship_requested",false)),12.0): await finish(); return
 var payload:Array=_planning(controller).get("embarked_unit_ids",[]).duplicate()
 if not check(not payload.is_empty(),"real transport has embarked people"): await finish(); return
 if not await _wait("actual timed deployment",func():
  var state:=_planning(controller)
  for id in payload:
   if not Array(state.get("deployed_unit_ids",[])).has(id): return false
  return Array(state.get("embarked_unit_ids",[])).is_empty()
 ,75.0): await finish(); return
 _observe_actors(registry)
 if profile:
  sim.call("set_runtime_tick_budget_debug_enabled",true)
  view.call("set_runtime_frame_timing_debug_enabled",true)
  driver.call("set_combat_tick_budget_debug_enabled",true)
  controller.call("set_mission_visible_frame_timing_debug_enabled",true)
 var before:=_positions(registry,payload)
 var tick_start:=int(sim.call("get_tick"))
 var rng_start:Dictionary=load("res://scripts/core/gameplay_rng_state.gd").capture(sim)
 var actors_start:=_actor_state(registry,sim)
 var camera:Camera3D=view.get_node_or_null("ViewportContainer/SubViewport/WorldRoot/Camera3D")
 var camera_state:Dictionary={"transform":str(camera.global_transform),"size":camera.size,"projection":camera.projection} if is_instance_valid(camera) else {}
 var camera_observer = load("res://scripts/tests/review_r14_camera_observer.gd").new() if profile else null
 var hit_camera_observer = load("res://scripts/tests/review_r14_camera_observer.gd").new() if profile else null
 var candidate_camera_observer = load("res://scripts/tests/review_r14_camera_observer.gd").new() if profile else null
 var combat_seed:int=int(sim.get("combat_rng_seed"))
 var fire_rule:=bool(controller.call("set_selected_fireteams_fire_rule","free"))
 var planned:=bool(controller.call("issue_right_click_command_for_test",target,"take",false))
 var go:=bool(controller.call("execute_selected_fireteam_orders")) if planned else false
 if not check(fire_rule and planned and go,"existing fire-rule, TAKE and GO handlers accept authored objective"): await finish(); return
 var input_receipt:Dictionary=controller.call("get_command_commit_timing_debug_snapshot") if profile else {}
 var deadline:=Time.get_ticks_msec()+180000
 var frames:=0
 var after:Dictionary=before.duplicate(true)
 var tick_end:=tick_start
 var actors_end:Dictionary=actors_start.duplicate(true)
 var hit_frame:=-1
 var hit_process_frame:=-1
 var camera_restarts:=0
 var profile_window_complete:=false
 var measurement_min_frame:=-1
 var measurement_max_frame:=-1
 while Time.get_ticks_msec()<deadline and is_instance_valid(mission) and is_instance_valid(registry) and is_instance_valid(sim) and is_instance_valid(driver) and is_instance_valid(controller) and is_instance_valid(view):
  _observe_actors(registry); _capture_fire(driver)
  after=_positions(registry,payload)
  tick_end=int(sim.call("get_tick"))
  if frames%60==0: actors_end=_actor_state(registry,sim)
  if profile:
   var current_camera:Camera3D=view.get_node_or_null("ViewportContainer/SubViewport/WorldRoot/Camera3D")
   camera_observer.observe(current_camera,Engine.get_process_frames())
   if samples.size()>=600: samples.pop_front()
   var frame:=Engine.get_process_frames()-1
   samples.append({"frame":frame,"tick":tick_end,"simulation":sim.call("get_runtime_frame_budget_debug_snapshot",frame),"combat":driver.call("get_combat_tick_budget_debug_snapshot"),"controller":controller.call("get_mission_visible_frame_timing_debug_snapshot"),"view":view.call("get_runtime_frame_work_debug_snapshot",frame)})
  frames+=1
  if not contacts.is_empty() and _has_correlated_hit():
   if hit_frame<0:
    hit_frame=frames
    hit_process_frame=Engine.get_process_frames()
   if profile:
    var hit_camera:Camera3D=view.get_node_or_null("ViewportContainer/SubViewport/WorldRoot/Camera3D")
    hit_camera_observer.observe(hit_camera,Engine.get_process_frames())
    candidate_camera_observer.observe(hit_camera,Engine.get_process_frames())
    if not candidate_camera_observer.stable():
     candidate_camera_observer=load("res://scripts/tests/review_r14_camera_observer.gd").new()
     candidate_camera_observer.observe(hit_camera,Engine.get_process_frames())
     camera_restarts+=1
    var window_max:=Engine.get_process_frames()-1
    var window_min:=window_max-119
    if candidate_camera_observer.stable() and candidate_camera_observer.samples>=121 and _sample_window_complete(window_min,window_max) and _has_correlated_hit(window_min,window_max):
     profile_window_complete=true
     measurement_min_frame=window_min
     measurement_max_frame=window_max
     break
   if not profile: break
  await process_frame
 var moved:=false
 for id in before:
  if after.has(id) and Vector2(after[id]).distance_to(Vector2(before[id]))>0.05: moved=true
 check(tick_end>tick_start and moved,"actual simulation advances and payload moves")
 check(not contacts.is_empty(),"combat owner emits an actual contact")
 check(not observed_fire.is_empty(),"combat owner publishes an actual fire event")
 check(not hits.is_empty(),"an actor emits an actual damage-applied signal")
 check(_has_correlated_hit(),"damage matches an actual hit event and target")
 var after_hit:=frames-hit_frame if hit_frame>=0 else 0
 var termination:="hit_observed" if not profile and hit_frame>=0 else ("profile_window_complete" if profile_window_complete else ("mission_unavailable" if not is_instance_valid(mission) else "timeout"))
 var camera_end:Dictionary={"transform":str(camera.global_transform),"size":camera.size,"projection":camera.projection} if is_instance_valid(camera) else {}
 var profile_complete:bool=profile and profile_window_complete
 var camera_endpoints_equal:bool=not camera_state.is_empty() and camera_state==camera_end
 if profile:
  check(profile_complete,"profile has 120 stable frames containing a correlated hit")
  check(profile_window_complete and candidate_camera_observer.stable() and candidate_camera_observer.samples>=121,"camera stayed stable across the selected observed window")
 var source_hashes:Dictionary={}
 for path in ["res://scripts/tests/review_r14_real_combat_probe.gd","res://scripts/tests/review_r14_camera_observer.gd","res://scripts/tests/mission_combat_loop_driver.gd","res://scripts/tests/mission_tactical_sandbox_controller.gd","res://scripts/core/simulation_root.gd","res://scripts/terrain/terrain_map_3d_view.gd"]: source_hashes[path]=FileAccess.get_sha256(path)
 var report:Dictionary={"schema":"sternenbuergerchen.r14_real_combat_probe.v1","source_commit":OS.get_cmdline_user_args(),"source_sha256":source_hashes,"profile_enabled":profile,"profile_post_hit_frames":after_hit,"profile_complete":profile_complete,"camera_endpoints_equal":camera_endpoints_equal,"termination":termination,"metrics_validity":"unverified requires isolated run" if profile else "functional only no performance samples","engine":Engine.get_version_info(),"cpu":OS.get_processor_name(),"gpu":RenderingServer.get_video_adapter_name(),"time_scale":Engine.time_scale,"combat_seed":combat_seed,"rng_at_command":rng_start,"camera":camera_state,"camera_end":camera_end,"map_path":MAP,"map_sha256":FileAccess.get_sha256(MAP),"scenario_path":SCENARIO,"scenario_sha256":FileAccess.get_sha256(SCENARIO),"target_marker":"spawn_enemy_defense","target":str(target),"actors":_seen_actors,"actors_start":actors_start,"actors_last_sample":actors_end,"before":str(before),"after":str(after),"tick_start":tick_start,"tick_end":tick_end,"contacts":contacts,"fire_events":observed_fire.values(),"damage_signals":hits,"frames":frames,"samples":samples,"input_receipt":input_receipt,"display":DisplayServer.get_name(),"renderer":RenderingServer.get_current_rendering_method(),"driver":RenderingServer.get_current_rendering_driver_name(),"viewport":str(root.size),"gpu_timing":"unavailable","scope":"actual normal skirmish path; no forced actors, HP, movement, contact or damage"}
 if profile:
  report["camera_sampled_stable"] = camera_observer.stable()
  report["camera_sample_count"] = camera_observer.samples
  report["camera_first_change_frame"] = camera_observer.first_change_frame
  report["camera_first_change_reason"] = camera_observer.first_change_reason
  report["camera_first_changed_fields"] = camera_observer.first_changed_fields
  report["camera_sampling_scope"] = "one observation per process frame; no guarantee between observations"
  report["first_hit_process_frame"] = hit_process_frame
  report["hit_window_camera_stable"] = hit_camera_observer.stable()
  report["hit_window_camera_samples"] = hit_camera_observer.samples
  report["hit_window_first_camera_change_frame"] = hit_camera_observer.first_change_frame
  report["hit_window_first_camera_change_reason"] = hit_camera_observer.first_change_reason
  report["hit_window_first_camera_changed_fields"] = hit_camera_observer.first_changed_fields
  report["camera_candidate_restarts"] = camera_restarts
  report["measurement_sample_min_frame"] = measurement_min_frame
  report["measurement_sample_max_frame"] = measurement_max_frame
  report["measurement_window"] = "last 120 completed process-frame samples with stable camera and a correlated hit; discard earlier samples"
 report["target_marker"] = target_marker
 report["last_mission_result"] = Dictionary(flow.get("_last_mission_result")).duplicate(true) if is_instance_valid(flow) else {}
 var file:=FileAccess.open("user://r14_real_combat_probe.json",FileAccess.WRITE)
 if check(file!=null,"structured evidence file can be written"): file.store_string(JSON.stringify(report,"\t")); file.close()
 print("R14_REAL_COMBAT ",JSON.stringify({"contacts":contacts.size(),"fire_events":observed_fire.size(),"hits":hits.size(),"moved":moved,"frames":frames,"profile":profile}))
 await finish()
func finish()->void:
 if current_scene!=null: current_scene.queue_free(); current_scene=null
 await process_frame
 await process_frame
 print("R14_REAL_RESULT checks=",checks," failed=",failed)
 quit(0 if failed==0 else 1)

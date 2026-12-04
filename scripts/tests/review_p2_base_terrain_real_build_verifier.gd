extends SceneTree
## Real main-menu points start and SimulationRoot purchase, no fabricated terrain.
const GUARD=preload("res://scripts/tests/review2_isolated_user_guard.gd")
const MENU="res://scenes/ui/main_menu.tscn"
const META="res://scenes/meta/meta_layer_test.tscn"
const TILE=preload("res://scripts/terrain/terrain_tile_data.gd")
var passed:=0
var failed:=0
func check(ok:bool,label:String)->bool:
 if ok: passed+=1
 else: failed+=1
 print("PASS: " if ok else "FAIL: ",label)
 return ok
func _initialize()->void:call_deferred("run")
func wait_for(predicate:Callable,seconds:float)->bool:
 var deadline:=Time.get_ticks_msec()+int(seconds*1000.0)
 while Time.get_ticks_msec()<deadline:
  if bool(predicate.call()):return true
  await process_frame
 return false
func finish()->void:
 if is_instance_valid(current_scene):current_scene.queue_free()
 for i in 12:await process_frame
 print("P2_REAL_HOME_BUILD passed=",passed," failed=",failed)
 quit(0 if failed==0 else 1)
func run()->void:
 if not GUARD.verdict_from_environment().ok:print("ISOLATION REFUSED");quit(2);return
 var menu:Node=load(MENU).instantiate();root.add_child(menu);current_scene=menu
 for i in 5:await process_frame
 var button:Button=menu.get_node_or_null("MenuRail/MenuMargin/MenuVBox/MenuButtons/SingleplayerButton")
 if not check(is_instance_valid(button),"real main-menu skirmish control exists"):await finish();return
 button.pressed.emit()
 var points:Button=menu.find_child("SkirmishPointsStart",true,false)
 if not check(is_instance_valid(points) and not points.disabled,"normal points-start control exists"):await finish();return
 points.pressed.emit()
 var budget:Button=menu.find_child("StartBudget1500",true,false)
 if not check(is_instance_valid(budget) and not budget.disabled,"normal 1500-points base start is offered"):await finish();return
 budget.pressed.emit()
 if not check(await wait_for(func():return current_scene!=null and current_scene.scene_file_path==META,75.0),"normal menu starts real meta flow"):await finish();return
 var flow:Node=current_scene
 if not check(await wait_for(func():return is_instance_valid(flow.get("_singleplayer_runtime")) and is_instance_valid(flow.get("_singleplayer_runtime").call("get_base_personnel_runtime")),120.0),"actual runtime owns home personnel"):await finish();return
 var adapter:Node=flow.get("_singleplayer_runtime")
 var base:Node=adapter.call("get_base_personnel_runtime")
 var sim:Node=adapter.get("_simulation")
 var registry:Node=base.get("_terrain")
 if not check(is_instance_valid(sim) and is_instance_valid(registry) and base.get("_building_blockers").has("habitat"),"real paid-home registry and habitat blockers are available"):await finish();return
 var blockers:Array=base.get("_building_blockers").habitat
 if not check(not blockers.is_empty(),"real home contains actual authored habitat blockers"):await finish();return
 var expected:Array=[]
 for b:Dictionary in blockers:expected.append({"tile":b.tile,"grid":b.grid,"blocks_los":b.blocks_los,"cover_value":b.cover_value,"object_height":b.object_height})
 if OS.get_cmdline_user_args().has("--p2-real-conflict"):
  var stale:Dictionary=expected.back()
  registry.register_tile(TILE.new(stale.tile.to_dict()))
  var before_revision:int=registry.get_revision()
  var before_economy:Dictionary=sim.get("_skirmish_economy_owner").get_snapshot().duplicate(true)
  var before_flow:Dictionary=flow.get_meta("skirmish_infrastructure").duplicate(true)
  var conflict_events:Array=[]
  base.state_changed.connect(func():conflict_events.append(true))
  var rejected:Dictionary=sim.call("request_skirmish_command",{"operation":"build","payload":{"item_id":"habitat"},"request_id":"p2-real-reject"})
  var unchanged:bool=true
  for e:Dictionary in expected:
   if not e.tile.walkable:unchanged=false;break
  check(not rejected.get("ok",false) and String(rejected.get("reason",""))=="construction_terrain_changed" and unchanged,"real economy refuses stale authored habitat binding without tile mutations")
  check(registry.get_revision()==before_revision and sim.get("_skirmish_economy_owner").get_snapshot()==before_economy and flow.get_meta("skirmish_infrastructure")==before_flow and conflict_events.is_empty(),"refusal preserves actual wallet, infrastructure, terrain revision and signals")
  await finish();return
 var rev:int=registry.get_revision();var open:int=registry.get_navigation_open_revision()
 var event:Array=[]
 base.state_changed.connect(func():event.append({"revision":registry.get_revision(),"habitat":flow.get_meta("skirmish_infrastructure").get("habitat",-1)}))
 var cmd:Dictionary={"operation":"build","payload":{"item_id":"habitat"},"request_id":"p2-real-home-habitat"}
 var result:Dictionary=sim.call("request_skirmish_command",cmd)
 var same:=true
 for e:Dictionary in expected:
  var t=e.tile
  if registry.get_tile_at_grid(e.grid)!=t or t.walkable or t.blocks_los!=e.blocks_los or t.cover_value!=e.cover_value or t.object_height!=e.object_height:same=false;break
 check(result.get("ok",false) and same,"real purchase applies authored blockers in place")
 check(registry.get_revision()==rev+1 and registry.get_navigation_open_revision()==open+1,"real purchase emits the previous single terrain notification")
 check(not event.is_empty() and event[0].revision==rev+1 and event[0].habitat==1,"real state observer sees complete terrain and infrastructure")
 var after:int=registry.get_revision()
 var replay:Dictionary=sim.call("request_skirmish_command",cmd)
 check(replay.get("ok",false) and replay.get("replayed",false) and registry.get_revision()==after,"actual request receipt prevents duplicate purchase")
 await finish()

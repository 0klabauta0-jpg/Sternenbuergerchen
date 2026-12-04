extends SceneTree
const GUARD=preload("res://scripts/tests/review2_isolated_user_guard.gd")
const REGISTRY=preload("res://scripts/terrain/terrain_registry.gd")
const TILE=preload("res://scripts/terrain/terrain_tile_data.gd")
class Base extends "res://scripts/core/base_personnel_runtime.gd":
 var refresh_count:=0
 func _refresh_capacity()->void:refresh_count+=1
class CallbackTile extends RefCounted:
 var tile_id:String="evil"
 var grid_position:=Vector2i(1,0)
 var writes:=0
 var walkable:bool=true:
  set(value):
   writes+=1
   walkable=value
 func is_valid()->bool:return true
class TestUnitLookup extends Node:
 var actor:Node2D
 func get_unit(_id:String)->Node2D:return actor
class Simulation extends Node:
 var command_queue:Array=[]
var passed:=0
var failed:=0
func check(ok:bool,label:String)->void:
 if ok: passed+=1
 else: failed+=1
 print("PASS: " if ok else "FAIL: ",label)
func _initialize()->void:call_deferred("run")
func run()->void:
 if not GUARD.verdict_from_environment().ok:print("ISOLATION REFUSED");quit(2);return
 test_success()
 test_conflict("stale")
 test_conflict("foreign")
 test_conflict("duplicate")
 test_conflict("missing")
 test_conflict("malformed")
 test_registry_rejection()
 test_callback_tile()
 test_repeated_and_empty()
 test_path_guard()
 test_person_guard()
 test_reentrant_observer()
 print("P2_BASE_TERRAIN passed=",passed," failed=",failed)
 quit(0 if failed==0 else 1)
func rig()->Dictionary:
 var terrain=REGISTRY.new()
 var a=TILE.new({"tile_id":"a","grid_position":Vector2i(0,0),"walkable":true,"blocks_los":false,"cover_value":0,"object_height":0})
 var b=TILE.new({"tile_id":"b","grid_position":Vector2i(1,0),"walkable":true,"blocks_los":false,"cover_value":0,"object_height":0})
 terrain.register_tile(a);terrain.register_tile(b)
 terrain.clear_dirty_grid_positions()
 var flow=Node.new();flow.set_meta("skirmish_infrastructure",{"habitat":0})
 var sim=Simulation.new()
 var base=Base.new();base._flow=flow;base._sim=sim;base._terrain=terrain
 base._building_blockers={"habitat":[{"tile":a,"grid":Vector2i(0,0),"blocks_los":true,"cover_value":42,"object_height":2},{"tile":b,"grid":Vector2i(1,0),"blocks_los":true,"cover_value":31,"object_height":1}]}
 return {"terrain":terrain,"a":a,"b":b,"flow":flow,"sim":sim,"base":base}
func dispose(r:Dictionary)->void:
 r.base.free();r.sim.free();r.flow.free();r.terrain.free()
func test_success()->void:
 var r=rig()
 var events:Array=[]
 r.base.state_changed.connect(func():events.append({"a":r.a.walkable,"b":r.b.walkable,"meta":r.flow.get_meta("skirmish_infrastructure"),"refresh":r.base.refresh_count}))
 var rev:int=r.terrain.get_revision();var open:int=r.terrain.get_navigation_open_revision()
 var result:Dictionary=r.base.build_infrastructure("habitat",{"habitat":1})
 check(result.ok and not r.a.walkable and not r.b.walkable and r.a.blocks_los and r.a.cover_value==42 and r.b.cover_value==31 and r.a.object_height==2 and r.b.object_height==1,"actual build applies all blocker values")
 check(r.terrain.get_tile_at_grid(Vector2i.ZERO)==r.a and r.terrain.get_tile_at_grid(Vector2i(1,0))==r.b,"actual build preserves original object identities")
 check(r.terrain.get_revision()==rev+1 and r.terrain.get_navigation_open_revision()==open+1 and r.terrain.get_dirty_grid_positions().size()==2,"actual build notifies both cells exactly once")
 check(r.base.refresh_count==1 and events.size()==1 and not events[0].a and not events[0].b and events[0].meta.habitat==1 and events[0].refresh==1,"observer sees completed terrain, flow and capacity")
 dispose(r)
func test_conflict(kind:String)->void:
 var r=rig()
 if kind=="stale":r.terrain.register_tile(TILE.new(r.b.to_dict()))
 if kind=="foreign":r.base._building_blockers.habitat[1].tile=TILE.new(r.b.to_dict())
 if kind=="duplicate":r.base._building_blockers.habitat.append(r.base._building_blockers.habitat[0].duplicate())
 if kind=="missing":r.base._building_blockers.habitat[1].grid=Vector2i(99,99)
 if kind=="malformed":r.base._building_blockers.habitat[1].cover_value="bad"
 r.terrain.clear_dirty_grid_positions()
 var rev:int=r.terrain.get_revision();var open:int=r.terrain.get_navigation_open_revision()
 var events:Array=[];r.base.state_changed.connect(func():events.append(true))
 var result:Dictionary=r.base.build_infrastructure("habitat",{"habitat":1})
 check(not result.get("ok",false) and r.a.walkable and r.b.walkable and r.flow.get_meta("skirmish_infrastructure").habitat==0 and r.terrain.get_revision()==rev and r.terrain.get_navigation_open_revision()==open and r.terrain.get_dirty_grid_positions().is_empty() and r.base.refresh_count==0 and events.is_empty(),"actual build rejects "+kind+" without partial terrain, flow or signal")
 dispose(r)

func test_registry_rejection()->void:
 var r=rig()
 var rev:int=r.terrain.get_revision()
 var valid={"tile":r.a,"grid":Vector2i.ZERO,"values":{"walkable":false,"blocks_los":true,"cover_value":42,"object_height":2}}
 var invalid={"tile":r.b,"grid":Vector2i(1,0),"values":{"walkable":false,"blocks_los":true,"cover_value":101,"object_height":2}}
 var result:Dictionary=r.terrain.apply_home_construction_tiles([valid,invalid])
 check(not result.ok and r.a.walkable and r.b.walkable and r.terrain.get_revision()==rev,"registry rejects invalid final value without changing earlier tile")
 dispose(r)
func test_repeated_and_empty()->void:
 var r=rig()
 var first:Dictionary=r.base.build_infrastructure("habitat",{"habitat":1})
 var rev:int=r.terrain.get_revision()
 var second:Dictionary=r.base.build_infrastructure("habitat",{"habitat":1})
 check(first.ok and second.ok and r.terrain.get_revision()==rev+1 and not r.a.walkable and not r.b.walkable,"repeat preserves existing notify and tile behaviour")
 r.base._building_blockers.habitat=[]
 rev=r.terrain.get_revision()
 var empty:Dictionary=r.base.build_infrastructure("habitat",{"habitat":1})
 check(empty.ok and r.terrain.get_revision()==rev+1,"empty blocker list retains the prior notify behaviour")
 dispose(r)

func test_path_guard()->void:
 var r=rig()
 r.sim.command_queue=[{"path":[r.terrain.grid_to_world(Vector2i(28,12))]}]
 var rev:int=r.terrain.get_revision()
 var result:Dictionary=r.base.build_infrastructure("habitat",{"habitat":1})
 check(not result.ok and result.reason=="construction_path_occupied" and r.terrain.get_revision()==rev and r.a.walkable and r.b.walkable and r.flow.get_meta("skirmish_infrastructure").habitat==0,"existing active path guard rejects before any terrain or flow change")
 dispose(r)
func test_reentrant_observer()->void:
 var r=rig()
 var events:Array=[]
 var before:int=r.terrain.get_revision()
 r.base.state_changed.connect(func():
  events.append([r.a.walkable,r.b.walkable,r.terrain.get_revision(),r.flow.get_meta("skirmish_infrastructure").habitat])
  if events.size()==1:r.base.build_infrastructure("habitat",{"habitat":1})
 )
 var result:Dictionary=r.base.build_infrastructure("habitat",{"habitat":1})
 check(result.ok and events.size()==2 and events[0]==[false,false,before+1,1] and events[1]==[false,false,before+2,1],"reentrant observer sees complete published state in both synchronous builds")
 dispose(r)

func test_person_guard()->void:
 var r=rig()
 var units=TestUnitLookup.new()
 var actor=Node2D.new()
 actor.position=r.terrain.grid_to_world(Vector2i(28,12))
 units.actor=actor
 r.base._registry=units
 r.base._states={"crew":{"status":"outside","craft_id":""}}
 var rev:int=r.terrain.get_revision()
 var result:Dictionary=r.base.build_infrastructure("habitat",{"habitat":1})
 check(not result.ok and result.reason=="construction_occupied" and r.terrain.get_revision()==rev and r.a.walkable and r.b.walkable and r.flow.get_meta("skirmish_infrastructure").habitat==0,"existing person guard rejects before any terrain or flow change")
 units.free();actor.free();dispose(r)

func test_callback_tile()->void:
 var r=rig()
 var proxy=CallbackTile.new()
 r.terrain.register_tile(proxy)
 var rev:int=r.terrain.get_revision()
 var values={"walkable":false,"blocks_los":true,"cover_value":0,"object_height":0}
 var result:Dictionary=r.terrain.apply_home_construction_tiles([{ "tile":r.a,"grid":Vector2i.ZERO,"values":values},{"tile":proxy,"grid":Vector2i(1,0),"values":values}])
 check(not result.ok and r.a.walkable and proxy.writes==0 and r.terrain.get_revision()==rev,"unknown tile implementation is rejected before any setter callback")
 dispose(r)

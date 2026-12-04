extends SceneTree
const GUARD=preload("res://scripts/tests/review2_isolated_user_guard.gd")
const ROAD=preload("res://scripts/terrain/frontier_road_deck.gd")
const HEX=preload("res://scripts/terrain/hex_grid.gd")
class Ground:
 extends RefCounted
 var calls:=0
 var base:=0.0
 func sample(point:Vector2)->float:
  calls+=1
  return base + (0.25 if point.x>8.0 else 0.0)
var passed:=0
var failed:=0
func check(ok:bool,label:String)->void:
 if ok: passed+=1
 else: failed+=1
 print("PASS: " if ok else "FAIL: ",label)
func _initialize()->void: call_deferred("_run")
func _run()->void:
 if not GUARD.verdict_from_environment().ok: print("ISOLATION REFUSED"); quit(2); return
 var parent:=Node3D.new(); root.add_child(parent)
 var cells:Dictionary={}
 for q in range(12):
  var plane:=HEX.axial_to_plane(Vector2(q,0))*2.0
  cells[Vector2i(q,0)]=Vector3(plane.x,0.0,plane.y)
 var original:=Ground.new()
 var reference:MeshInstance3D=ROAD.build(parent,cells,2.0,Callable(original,"sample"))
 check(reference!=null and original.calls>0,"baseline road generated using real sampler")
 var road:Variant=load("res://scripts/terrain/frontier_road_deck.gd")
 if not road.has_method("memoized_height_sampler"):
  check(false,"bounded per-build sampler exists")
  parent.free(); print("ROAD_SAMPLE_REUSE passed=",passed," failed=",failed); quit(1); return
 var cached:=Ground.new()
 var sampler:Callable=road.call("memoized_height_sampler",Callable(cached,"sample"))
 var actual:MeshInstance3D=ROAD.build(parent,cells,2.0,sampler)
 check(actual!=null and cached.calls<original.calls,"duplicate ground samples are eliminated")
 check(actual.mesh.surface_get_arrays(0)==reference.mesh.surface_get_arrays(0),"road mesh arrays match the uncached original exactly")
 check(actual.get_meta("road_surface_lift_by_cell")==reference.get_meta("road_surface_lift_by_cell"),"per-cell supports match exactly")
 var reference_lights:Node=reference.get_node_or_null("BuiltRoadLights")
 var actual_lights:Node=actual.get_node_or_null("BuiltRoadLights")
 check((reference_lights==null and actual_lights==null) or (reference_lights!=null and actual_lights!=null and reference_lights.mesh.surface_get_arrays(0)==actual_lights.mesh.surface_get_arrays(0)),"marker light geometry matches")
 var first_calls:=cached.calls
 cached.base=3.0
 var other:MeshInstance3D=ROAD.build(parent,cells,2.0,road.call("memoized_height_sampler",Callable(cached,"sample")))
 check(cached.calls>first_calls and other.mesh.surface_get_arrays(0)!=actual.mesh.surface_get_arrays(0),"new build samples changed ground instead of stale cache")
 var limited:=Ground.new()
 var limited_sampler:Callable=road.call("memoized_height_sampler",Callable(limited,"sample"))
 for i in range(8193): limited_sampler.call(Vector2(i,101.0))
 limited_sampler.call(Vector2(0,101.0))
 limited_sampler.call(Vector2(8192,101.0))
 check(limited.calls==8194,"bounded sampler retains earlier values and falls back beyond capacity")
 print("ROAD_SAMPLE_COUNTS uncached=",original.calls," cached=",first_calls)
 sampler=Callable(); parent.free()
 print("ROAD_SAMPLE_REUSE passed=",passed," failed=",failed)
 quit(0 if failed==0 else 1)

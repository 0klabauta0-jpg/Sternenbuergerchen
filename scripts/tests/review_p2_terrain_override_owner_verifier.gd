extends SceneTree
## Inventory proof only. One complete authored map, no published restore or save.
const GUARD=preload("res://scripts/tests/review2_isolated_user_guard.gd")
const SETUP=preload("res://scripts/tests/mission_test_setup.gd")
const REGISTRY=preload("res://scripts/terrain/terrain_registry.gd")
const PATH="res://maps/station_outpost_64x64.json"
var passed:=0
var failed:=0
func check(ok:bool,label:String)->void:
 if ok: passed+=1
 else: failed+=1
 print("PASS: " if ok else "FAIL: ",label)
func _initialize()->void: call_deferred("run")
func run()->void:
 if not GUARD.verdict_from_environment().ok: print("ISOLATION REFUSED"); quit(2); return
 var registry=REGISTRY.new()
 var setup=SETUP.new()
 setup.map_file_path=PATH
 setup.use_2_5d_primary_view=true
 var loaded:bool=setup._try_load_terrain_from_json(registry)
 var cell:=Vector2i.ZERO
 var tile=registry.get_tile_at_grid(cell)
 check(loaded and tile!=null,"authored map was fully loaded into the registry")
 if not loaded or tile==null: setup.free(); registry.free(); quit(1); return
 var original:=bool(tile.walkable)
 var entry:Dictionary={"grid_position":cell,"walkable_override":not original,"source_interaction_id":"probe"}
 var input:Array=[entry]
 var initial:int=registry.get_revision()
 registry.set_runtime_tile_overrides(input)
 var set_revision:int=registry.get_revision()
 var observed:Dictionary=registry.get_runtime_tile_override(cell)
 entry.walkable_override=original
 input.clear()
 observed.walkable_override=original
 check(set_revision>initial and bool(registry.get_runtime_tile_override(cell).walkable_override)==not original,"override owns sanitized copy; input and returned dictionaries cannot mutate it")
 registry.clear_runtime_tile_overrides()
 var cleared_revision:int=registry.get_revision()
 check(cleared_revision>set_revision and not registry.has_runtime_tile_override(cell),"clear invalidates the effective override state")
 var checkpoint:Dictionary=registry.prepare_checkpoint_overrides([])
 check(bool(checkpoint.get("ok",false)),"checkpoint target prepares without publishing")
 if not checkpoint.get("ok",false): setup.free(); registry.free(); quit(1); return
 var handle:RefCounted=checkpoint.prepared
 var target:Node=registry.get_checkpoint_target_registry(handle)
 check(is_instance_valid(target) and target.get_tile_at_grid(cell)==tile,"prepared checkpoint target shares source TileData identity")
 var before:int=registry.get_revision()
 tile.walkable=not original
 var direct_unnoticed:bool=registry.get_revision()==before and registry.validate_checkpoint_preparation(handle).get("ok",false)
 check(direct_unnoticed,"controlled unreported tile mutation does not invalidate prepared target")
 tile.walkable=original
 registry.notify_tile_data_changed([cell])
 check(not registry.validate_checkpoint_preparation(handle).get("ok",false),"reported tile mutation invalidates prepared target")
 registry.discard_checkpoint_preparation_id(handle.get_instance_id())
 setup.free(); registry.free()
 print("P2_OVERRIDE_OWNER passed=",passed," failed=",failed)
 quit(0 if failed==0 else 1)

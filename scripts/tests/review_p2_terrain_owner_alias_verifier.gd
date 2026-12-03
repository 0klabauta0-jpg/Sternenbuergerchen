extends SceneTree
## Diagnostic only: a fully initialized real map; no mission or save is published.
const GUARD = preload("res://scripts/tests/review2_isolated_user_guard.gd")
const SETUP = preload("res://scripts/tests/mission_test_setup.gd")
const REGISTRY = preload("res://scripts/terrain/terrain_registry.gd")
const NATIVE = preload("res://scripts/terrain/native_navigation.gd")
const PATH := "res://maps/station_outpost_64x64.json"
var passed := 0
var failed := 0
func check(ok: bool, label: String) -> void:
 if ok: passed += 1
 else: failed += 1
 print("PASS: " if ok else "FAIL: ", label)
func _initialize() -> void: call_deferred("run")
func run() -> void:
 if not GUARD.verdict_from_environment().ok: print("ISOLATION REFUSED"); quit(2); return
 var registry = REGISTRY.new()
 var setup = SETUP.new()
 setup.map_file_path=PATH
 setup.use_2_5d_primary_view=true
 if not check_setup(setup,registry): setup.free(); registry.free(); quit(1); return
 var map=setup._loaded_terrain_map_data
 var grid:=Vector2i.ZERO
 var map_tile=map.get_tile_at_grid(grid)
 var registry_tile=registry.get_tile_at_grid(grid)
 check(map_tile!=null and registry_tile==map_tile,"real map and completed registry share the same TileData object")
 if map_tile==null or registry_tile!=map_tile: setup.free(); registry.free(); quit(1); return
 var snapshot:Array=registry.get_all_tiles()
 var array_tile = null
 for entry in snapshot:
  if entry.grid_position==grid: array_tile=entry; break
 check(array_tile==map_tile,"registry array copy retains the same mutable tile")
 var nav=NATIVE.new()
 var available:bool=ClassDB.class_exists("NativeNavigationKernel")
 check(available and nav.prepare(registry),"actual native terrain snapshot prepares on the completed registry")
 if not available or failed>0: setup.free(); registry.free(); quit(1); return
 var revision:int=registry.get_revision()
 var original:bool=bool(map_tile.walkable)
 map_tile.walkable=not original
 check(registry.get_tile_at_grid(grid).walkable==not original and registry.get_revision()==revision,"direct alias mutation changes registry facts without a revision change")
 var reused:bool=nav.prepare(registry)
 check(reused and bool(nav.get_debug_snapshot().get("snapshot_reused",false)),"native owner reuses snapshot when unreported mutation keeps revision")
 map_tile.walkable=original
 registry.notify_tile_data_changed([grid])
 var rebuilt:bool=nav.prepare(registry)
 check(registry.get_revision()>revision and rebuilt and not bool(nav.get_debug_snapshot().get("snapshot_reused",true)),"reported change invalidates native snapshot")
 nav.clear_prepared_data()
 setup.free(); registry.free()
 print("P2_TERRAIN_OWNER passed=",passed," failed=",failed)
 quit(0 if failed==0 else 1)
func check_setup(setup:Node,registry:Node)->bool:
 var ok:bool=setup._try_load_terrain_from_json(registry)
 check(ok and registry.get_tile_count()>0,"actual mission setup fully populates authored terrain before the diagnostic")
 return ok

extends SceneTree

const GUARD = preload("res://scripts/tests/review2_isolated_user_guard.gd")
const MAP_DATA = preload("res://scripts/terrain/terrain_map_data.gd")
const REGISTRY = preload("res://scripts/terrain/terrain_registry.gd")
const SETUP = preload("res://scripts/tests/mission_test_setup.gd")
const BLOCKING = preload("res://scripts/terrain/outpost_structure_blocking.gd")
const FIELDS = ["_map_name", "_terrain_visual_theme_id", "_authored_visual_layout_id", "_place_presentation", "_extension_metadata", "_grid_topology", "_mission_slot_count", "_grid_size", "_tile_half_width", "_tile_half_height", "_grid_origin", "_markers", "_patrol_paths", "_enemy_team_configs", "_tiles", "_tiles_by_grid", "_load_issue_message"]
class CountedMap extends "res://scripts/terrain/terrain_map_data.gd":
 var calls := 0
 func get_tiles() -> Array:
  calls += 1
  return super.get_tiles()
 func uncounted_tiles() -> Array:
  return super.get_tiles()
var passed := 0
var failed := 0
func check(ok: bool, label: String) -> void:
 if ok: passed += 1
 else: failed += 1
 print("PASS: " if ok else "FAIL: ", label)
func _initialize() -> void: call_deferred("run")
func run() -> void:
 if not GUARD.verdict_from_environment().ok: print("ISOLATION REFUSED"); quit(2); return
 for path in ["res://maps/Ground_Mission01_32x32.json", "res://maps/station_outpost_64x64.json"]:
  test_map(path)
 if OS.get_cmdline_user_args().has("--p2-large"): test_map("res://maps/satellite_crash_site.json")
 test_empty()
 print("P2_TERRAIN_SNAPSHOT passed=",passed," failed=",failed)
 quit(0 if failed == 0 else 1)
func test_map(path: String) -> void:
 var source = MAP_DATA.load_from_file(path)
 var map = CountedMap.new()
 for field in FIELDS: map.set(field,source.get(field))
 var parent := Node.new()
 var registry = REGISTRY.new()
 var setup = SETUP.new()
 parent.add_child(registry); parent.add_child(setup)
 setup.map_file_path=path
 setup.use_2_5d_primary_view=true
 setup._loaded_terrain_map_data=map
 setup._loaded_terrain_map_path=path
 var ok: bool=setup._try_load_terrain_from_json(registry)
 var call_count: int=map.calls
 var tiles: Array=map.uncounted_tiles()
 var expected = REGISTRY.new()
 var size:Dictionary=map.get_tile_size()
 expected.clear_tiles()
 expected.configure_iso_grid(map.get_grid_origin(),float(size.get("half_width",64.0)),float(size.get("half_height",32.0)),map.get_grid_topology())
 for tile in tiles: expected.register_tile(tile)
 BLOCKING.apply_to_registry(map,expected)
 expected.prepare_spatial_queries()
 var actual_tiles:Array=registry.get_all_tiles()
 var expected_tiles:Array=expected.get_all_tiles()
 var identical: bool=actual_tiles.size()==expected_tiles.size() and registry.get_revision()==expected.get_revision() and registry.get_navigation_open_revision()==expected.get_navigation_open_revision() and registry.get_grid_topology()==expected.get_grid_topology() and registry.get_dirty_grid_positions()==expected.get_dirty_grid_positions()
 for i in range(mini(expected_tiles.size(),actual_tiles.size())):
  var tile=expected_tiles[i]
  var actual_grid=registry.get_tile_at_grid(tile.grid_position)
  var expected_id=expected.get_tile_by_id(String(tile.tile_id))
  var actual_id=registry.get_tile_by_id(String(tile.tile_id))
  if actual_tiles[i].to_dict()!=tile.to_dict() or actual_grid==null or actual_grid.to_dict()!=tile.to_dict() or ((actual_id==null)!=(expected_id==null)) or (actual_id!=null and actual_id.to_dict()!=expected_id.to_dict()):
   print("P2_REGISTRY_FIRST_DIFFERENCE path=",path," index=",i," tile=",tile.tile_id)
   identical=false
   break
 check(ok and identical,"authored map registry values, order, revisions and dirty state: "+path)
 check(call_count==1,"one tile snapshot for actual setup: "+path+" calls="+str(call_count))
 parent.free()
 expected.free()

func test_empty() -> void:
 var path := "res://maps/Ground_Mission01_32x32.json"
 var source = MAP_DATA.load_from_file(path)
 var map = CountedMap.new()
 for field in FIELDS: map.set(field,source.get(field))
 var keep = map.uncounted_tiles()[0]
 map._tiles=[]
 map._tiles_by_grid={}
 var registry = REGISTRY.new()
 registry.register_tile(keep)
 var rev: int=registry.get_revision()
 var setup = SETUP.new()
 setup.map_file_path=path
 setup._loaded_terrain_map_data=map
 setup._loaded_terrain_map_path=path
 var ok: bool=setup._try_load_terrain_from_json(registry)
 check(not ok and setup._terrain_setup_error.get("reason","")=="map_load_issue" and registry.get_revision()==rev and registry.get_tile_at_grid(keep.grid_position)==keep,"empty map is rejected before existing registry mutation")
 setup.free()
 registry.free()

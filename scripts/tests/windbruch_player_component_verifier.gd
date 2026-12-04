extends SceneTree
## Classifies cells observed in the real follow-up trace against the exact old registry.
const MAP=preload("res://scripts/terrain/terrain_map_data.gd")
const TILE=preload("res://scripts/terrain/terrain_tile_data.gd")
const HEX=preload("res://scripts/terrain/hex_grid.gd")
const REGISTRY=preload("res://scripts/terrain/terrain_registry.gd")
const OUTPOST=preload("res://scripts/terrain/outpost_structure_blocking.gd")
const LEGACY=preload("res://scripts/mission/field_scale_checkpoint_map.gd")
const PATH="res://maps/windbruch_outpost.json"
const HASH="f8308d3b5f14785e7209a8502167de90c7f3e13a466d897cebe4a2e6228fdfb7"
func _initialize()->void:call_deferred("run")
func run()->void:
 var map=LEGACY.load_previous(PATH,LEGACY.reference_for_checkpoint(PATH,"windbruch_outpost",HASH))
 if map==null:push_error("old map unavailable");quit(1);return
 var registry=REGISTRY.new()
 var size:Dictionary=map.get_tile_size()
 registry.configure_iso_grid(map.get_grid_origin(),size.half_width,size.half_height,map.get_grid_topology())
 for tile in map.get_tiles():registry.register_tile(tile)
 OUTPOST.apply_to_registry(map,registry)
 if registry.get_checkpoint_map_fingerprint()!=HASH:push_error("old registry fingerprint mismatch");registry.free();quit(1);return
 var cells:Dictionary={}
 for tile in registry.get_all_tiles():cells[tile.grid_position]=tile
 var enemy:Vector2i=registry.world_to_grid(map.get_marker_position("spawn_enemy_defense"))
 var start:Vector2i=registry.world_to_grid(map.get_marker_position("spawn_alpha"))
 var seen:Dictionary={enemy:true}
 var queue:Array=[cells.get(enemy)]
 while not queue.is_empty():
  var current=queue.pop_back()
  for direction:Vector2i in HEX.DIRECTIONS:
   var next=cells.get(current.grid_position+direction)
   if next!=null and next.walkable and not seen.has(next.grid_position) and TILE.allows_step(current,next):
    seen[next.grid_position]=true;queue.append(next)
 var ok:=not seen.has(start) and seen.has(Vector2i(34,34)) and seen.has(Vector2i(34,35))
 print("OLD_TARGET_COMPONENT size=",seen.size()," spawn=",start," spawn_in=",seen.has(start)," enemy=",enemy," observed_recruit_34_34=",seen.has(Vector2i(34,34))," observed_pilot_34_35=",seen.has(Vector2i(34,35))," ok=",ok)
 registry.free();quit(0 if ok else 1)

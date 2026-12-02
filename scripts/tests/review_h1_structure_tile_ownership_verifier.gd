extends SceneTree
const MAP=preload("res://scripts/terrain/terrain_map_data.gd")
const BLOCK=preload("res://scripts/meta/structure_model_blocking.gd")
const GUARD=preload("res://scripts/tests/review2_isolated_user_guard.gd")
const META="base_structure_originally_blocked"
var checks:=0
var failures:=0
func _init()->void: call_deferred("run")
func check(ok:bool,label:String)->void:
 checks+=1
 if not ok: failures+=1
 print("PASS " if ok else "FAIL ",label)
func make_map(): return MAP.create_empty("independent",Vector2i(64,64),Vector2.ZERO,64,32,3,"hex_axial_v1")
func run()->void:
 if not GUARD.verdict_from_environment().get("ok",false): quit(2); return
 var cell:=Vector2i(37,24)
 var a=make_map(); var b=make_map(); var c=make_map(); var d=make_map()
 var ta=a.get_tile_at_grid(cell);var tb=b.get_tile_at_grid(cell);var tc=c.get_tile_at_grid(cell);var td=d.get_tile_at_grid(cell)
 if ta==null or tb==null or tc==null or td==null: print("bad fixture");quit(2);return
 ta.walkable=false;td.walkable=false
 BLOCK.apply_to_map(a);BLOCK.apply_to_map(b)
 BLOCK.apply_to_map(c);BLOCK.apply_to_map(d)
 check(ta.walkable and tb.walkable and tc.walkable and td.walkable,"real model walk area opens both original tile states")
 check(bool(ta.get_meta(META,false)) and not bool(tb.get_meta(META,false)),"blocked then open maps preserve individual provenance")
 check(not bool(tc.get_meta(META,false)) and bool(td.get_meta(META,false)),"open then blocked maps preserve individual provenance")
 check(BLOCK.was_made_walkable(ta) and not BLOCK.was_made_walkable(tb) and not BLOCK.was_made_walkable(tc) and BLOCK.was_made_walkable(td),"navigation reads provenance from its own actual tile")
 BLOCK.apply_to_map(a);BLOCK.apply_to_map(b)
 check(bool(ta.get_meta(META,false)) and not bool(tb.get_meta(META,false)),"reapplying model rules is idempotent per tile")
 check(not ta.to_dict().has(META) and not tb.to_dict().has(META),"provenance does not change persisted tile schema")
 print("H1_TILE_PROVENANCE %d/%d"%[checks,failures]);quit(1 if failures else 0)

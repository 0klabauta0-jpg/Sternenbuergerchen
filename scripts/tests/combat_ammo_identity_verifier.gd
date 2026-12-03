extends SceneTree
const AMMO = preload("res://scripts/combat/combat_ammo.gd")
var passed := 0
var failed := 0
func _init() -> void: call_deferred("_run")
func check(ok: bool, label: String) -> void:
 if ok: passed += 1
 else: failed += 1
 print("PASS: " if ok else "FAIL: ",label)
func _run() -> void:
 var tracker=AMMO.new()
 tracker.weapon_lookup = func(_weapon_id: String) -> Dictionary: return {"ammo_class":"ammo_light","magazine_size":2,"reload_ticks":2}
 # Two distinct string pairs collide when joined with a bare delimiter.
 for i in range(4): tracker.note_shot("team|blue","pistol",0,true)
 check(tracker.shots_fired("team|blue","pistol")==4,"first pair records four shots")
 check(tracker.shots_fired("team","blue|pistol")==0,"distinct pair has its own shot counter")
 var other_can_fire: bool = tracker.can_fire("team","blue|pistol",0,true)
 check(other_can_fire,"distinct pair retains a full magazine")
 if other_can_fire: tracker.note_shot("team","blue|pistol",0,true)
 check(tracker.shots_fired("team","blue|pistol")==1 and tracker.shots_fired("team|blue","pistol")==4,"both counters remain independent")
 tracker.reset_unit("team")
 check(tracker.shots_fired("team","blue|pistol")==0,"unit reset removes its own shots")
 check(tracker.shots_fired("team|blue","pistol")==4 and not tracker.can_fire("team|blue","pistol",0,true),"unit reset preserves other unit magazine and shots")
 tracker.reset_unit("team|blue")
 check(tracker.shots_fired("team|blue","pistol")==0 and tracker.can_fire("team|blue","pistol",0,true),"exact unit reset restores its own fresh state")
 tracker.note_shot("x","pistol",0,true)
 tracker.note_shot("x","rifle",0,true)
 tracker.note_shot("y","pistol",0,true)
 check(tracker.shots_fired("x","pistol")==1 and tracker.shots_fired("x","rifle")==1 and tracker.shots_fired("y","pistol")==1,"normal people and weapon combinations stay independent")
 tracker.reset()
 check(tracker.shots_fired("x","rifle")==0 and tracker.shots_fired("y","pistol")==0,"full reset clears all owners")
 var reentrant=AMMO.new()
 reentrant.weapon_lookup = func(_weapon_id: String) -> Dictionary: return {"ammo_class":"ammo_light","magazine_size":2,"reload_ticks":2}
 reentrant.take_reserve = func(_unit_id: String, _ammo_class: String) -> bool: return false
 reentrant.note_shot("same","rifle",0,false)
 for i in range(4): reentrant.note_shot("same","pistol",0,false)
 reentrant.take_reserve = func(unit_id: String, _ammo_class: String) -> bool:
  reentrant.reset_unit(unit_id)
  return false
 reentrant.can_fire("same","pistol",0,false)
 reentrant.take_reserve = Callable()
 var shots_after_reset := 0
 for i in range(4):
  if reentrant.can_fire("same","rifle",0,false):
   reentrant.note_shot("same","rifle",0,false)
   shots_after_reset += 1
 check(shots_after_reset==4,"reentrant reserve callback does not resurrect another weapon after reset")
 print("COMBAT_AMMO_IDENTITY passed=%d failed=%d" % [passed,failed])
 quit(1 if failed else 0)

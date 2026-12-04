extends SceneTree
## Isolated diagnostic of a pre-existing, unsupported reentrant Callable case.
## Two SCRIPT ERROR lines are expected; never use as a clean runtime smoke test.
const AMMO = preload("res://scripts/combat/combat_ammo.gd")
var passed := 0
var failed := 0
func _init()->void: call_deferred("_run")
func check(ok:bool,label:String)->void:
 if ok: passed += 1
 else: failed += 1
 print("PASS: " if ok else "FAIL: ",label)
func _tracker():
 var tracker=AMMO.new()
 tracker.weapon_lookup=func(_weapon:String)->Dictionary: return {"ammo_class":"ammo_light","magazine_size":1,"reload_ticks":2}
 tracker.take_reserve=func(_id:String,_ammo:String)->bool: return false
 return tracker
func _run()->void:
 for full_reset in [false,true]:
  var tracker=_tracker()
  tracker.note_shot("pilot","pistol",0,false)
  var weak:WeakRef=weakref(tracker)
  tracker.take_reserve=func(id:String,_ammo:String)->bool:
   var owner=weak.get_ref()
   if full_reset: owner.reset()
   else: owner.reset_unit(id)
   return false
  var outcome:Variant=tracker.note_shot("pilot","pistol",0,false)
  print("EXPECTED_AFTER_SHOT_ERROR outcome=",outcome," full_reset=",full_reset)
  check(tracker._entries.is_empty() and tracker._shots.is_empty(),"reset clears entry during after-shot callback")
  tracker.take_reserve=Callable()
 for full_reset in [false,true]:
  var tracker=_tracker()
  tracker.note_shot("pilot","pistol",0,false)
  tracker.note_shot("pilot","pistol",0,false)
  var weak:WeakRef=weakref(tracker)
  tracker.take_reserve=func(id:String,_ammo:String)->bool:
   var owner=weak.get_ref()
   if full_reset: owner.reset()
   else: owner.reset_unit(id)
   return false
  tracker.can_fire("pilot","pistol",0,false)
  check(not tracker._entries.is_empty(),"pre-shot callback writes entry after reset")
  tracker.take_reserve=Callable()
 print("COMBAT_AMMO_KNOWN_RESET_LIMIT passed=%d failed=%d (two script errors expected)" % [passed,failed])
 quit(1 if failed else 0)

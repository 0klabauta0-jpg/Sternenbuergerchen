extends SceneTree
## The caller supplies the pinned previous CombatAmmo source in an isolated file.
## No live game or save profile is loaded or modified.
var passed := 0
var failed := 0
func _init() -> void: call_deferred("_run")
func check(ok: bool, label: String) -> void:
 if ok: passed += 1
 else: failed += 1
 print("PASS: " if ok else "FAIL: ",label)
func _run() -> void:
 var previous_path := OS.get_environment("SB_OLD_AMMO_SOURCE")
 if previous_path.is_empty() or not FileAccess.file_exists(previous_path):
  print("FAIL: missing pinned previous CombatAmmo source")
  quit(2)
  return
 var code := GDScript.new()
 code.source_code = FileAccess.get_file_as_string(previous_path)
 if code.reload()!=OK: print("FAIL: previous source does not compile"); quit(2); return
 var tracker = code.new()
 tracker.note_shot("team|blue","pistol",0,true)
 var before_entries: Dictionary = tracker._entries.duplicate(true)
 var before_shots: Dictionary = tracker._shots.duplicate(true)
 var reserve_queries := [0]
 tracker.reserve_count = func(_unit_id: String, _ammo_class: String) -> int:
  reserve_queries[0] += 1
  return 3
 var next_path := OS.get_environment("SB_NEXT_AMMO_SOURCE")
 if next_path.is_empty(): next_path = "res://scripts/combat/combat_ammo.gd"
 code.source_code = FileAccess.get_file_as_string(next_path)
 if code.reload(true)!=OK: print("FAIL: candidate source does not hot reload"); quit(2); return
 check(not tracker.can_fire("team|blue","pistol",0,true),"legacy in-memory state cannot silently fire after keep-state reload")
 check(tracker.note_shot("team|blue","pistol",0,true)=="not_firing","legacy owner refuses to debit a shot")
 check(tracker.shots_fired("team|blue","pistol")==-1,"legacy counter reports unavailable")
 check(tracker.status_text("team|blue","pistol",0,false)=="Munition nicht verfügbar" and reserve_queries[0]==0,"legacy status reports unavailable without calling reserve owner")
 tracker.reset_unit("team")
 check(tracker._entries==before_entries and tracker._shots==before_shots,"refused operations preserve old ambiguous data unchanged")
 tracker.reset()
 check(tracker.can_fire("team|blue","pistol",0,true) and tracker.shots_fired("team|blue","pistol")==0,"explicit whole-mission reset starts clean new schema")
 print("COMBAT_AMMO_HOT_RELOAD passed=%d failed=%d" % [passed,failed])
 quit(1 if failed else 0)

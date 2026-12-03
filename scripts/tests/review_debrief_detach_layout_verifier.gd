extends SceneTree
const GUARD=preload("res://scripts/tests/review2_isolated_user_guard.gd")
const SCENE=preload("res://scenes/meta/debrief_test_screen.tscn")
var passed:=0
var failed:=0
func check(ok:bool,label:String)->void:
 if ok: passed+=1
 else: failed+=1
 print("PASS: " if ok else "FAIL: ",label)
func _initialize()->void: call_deferred("_run")
func _run()->void:
 if not GUARD.verdict_from_environment().ok: print("ISOLATION REFUSED"); quit(2); return
 var screen:Control=SCENE.instantiate()
 root.add_child(screen)
 screen.call("_queue_native_review_layout")
 check(bool(screen.get("_native_review_pending")),"real debrief has deferred layout pending")
 var initial:int=int(screen.get_meta("native_debrief_layout_passes",0))
 root.remove_child(screen)
 await process_frame
 await process_frame
 check(not bool(screen.get("_native_review_pending")),"detached callback clears its pending flag")
 check(int(screen.get_meta("native_debrief_layout_passes",0))==initial,"detached callback does not apply geometry")
 root.add_child(screen)
 screen.call("_queue_native_review_layout")
 await process_frame
 await process_frame
 check(int(screen.get_meta("native_debrief_layout_passes",0))>initial,"reattached debrief applies a fresh layout")
 check(not bool(screen.get("_native_review_pending")),"reattached layout settles")
 screen.queue_free()
 await process_frame
 print("DEBRIEF_DETACH passed=",passed," failed=",failed)
 quit(0 if failed==0 else 1)

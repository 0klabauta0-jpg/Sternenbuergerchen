extends SceneTree
const WINDOW=preload("res://scripts/tests/review_r14_frame_window.gd")
var passed:=0
var failed:=0
func check(ok:bool,label:String)->void:
 if ok:passed+=1
 else:failed+=1
 print("PASS " if ok else "FAIL ",label)
func _init()->void:call_deferred("run")
func run()->void:
 var samples:=[]
 for frame in range(99,221):samples.append({"frame":frame})
 check(WINDOW.samples_complete(samples,100,219),"exact 120-frame window is accepted")
 var missing:=samples.duplicate(true);missing.remove_at(50)
 check(not WINDOW.samples_complete(missing,100,219),"missing frame is rejected")
 var duplicate:=samples.duplicate(true);duplicate.insert(50,duplicate[49])
 check(not WINDOW.samples_complete(duplicate,100,219),"duplicate frame is rejected")
 check(not WINDOW.samples_complete(samples,100,218),"short window is rejected")
 var fire:Dictionary={"event": {"combat_hit":true,"target_unit_id":"enemy"}}
 var hit:Dictionary={"process_frame":140,"id":"enemy","amount":1.0,"context":{"fire_event_id":"event"}}
 check(WINDOW.has_hit([hit],fire,100,219),"matching in-window damage is accepted")
 check(not WINDOW.has_hit([hit],fire,141,260),"earlier damage cannot qualify window")
 hit.id="other"
 check(not WINDOW.has_hit([hit],fire,100,219),"wrong target cannot qualify window")
 print("R14_FRAME_WINDOW %d/%d" % [passed,failed]);quit(1 if failed else 0)

extends SceneTree
const TRAVEL=preload("res://scripts/core/singleplayer_space_travel_state.gd")
var passed:=0
var failed:=0
func check(ok:bool,label:String)->void:
 if ok:passed+=1
 else:failed+=1
 print("PASS " if ok else "FAIL ",label)
func command(owner,operation:String,payload:Dictionary,id:String,trusted:bool=false)->Dictionary:
 return owner.apply_command({"contract_category":"singleplayer_space_travel","operation":operation,"payload":payload,"request_id":id},{"runtime_authorized":trusted})
func _init()->void:call_deferred("run")
func run()->void:
 var v4=TRAVEL.new()
 if v4.get_method_list().filter(func(x):return x.name=="configure")[0].args.size()<2:
  check(false,"explicit V4 owner configuration exists");print("V4_OWNER %d/%d"%[passed,failed]);quit(1);return
 check(v4.call("configure","ship",4).get("ok",false) and v4.get_snapshot().system_version==4,"explicit V4 owner initializes")
 var saved:Dictionary=v4.export_checkpoint_state()
 check(saved.get("schema")=="space_travel_checkpoint.v2" and saved.get("system_version")==4,"V4 checkpoint binds explicit version")
 var resumed=TRAVEL.new();check(resumed.call("configure","ship",4).get("ok",false),"V4 receiver configures")
 var prepared:Dictionary=resumed.prepare_checkpoint_restore(saved)
 if not prepared.get("ok",false):print("PREPARE_FAIL ",prepared," HEADER ",load("res://scripts/core/strategic_system_version_selection.gd").select_for_checkpoint_header(saved))
 check(prepared.get("ok",false),"V4 checkpoint prepares")
 if prepared.get("ok",false):check(resumed.commit_checkpoint_restore(prepared.prepared).get("ok",false) and resumed.get_snapshot()==v4.get_snapshot(),"V4 checkpoint restores")
 check(command(v4,"launch_to_orbit",{"craft_id":"ship"},"launch",true).get("ok",false),"V4 launch succeeds")
 check(command(v4,"start_quantum",{"craft_id":"ship","target_orbit_id":"dyros_orbit"},"jump").get("ok",false),"V4 quantum to Dyros starts")
 check(command(v4,"advance",{"delta_seconds":1.0},"advance",true).get("ok",false),"V4 quantum advances")
 var inflight:Dictionary=JSON.parse_string(JSON.stringify(v4.export_checkpoint_state()))
 var incoming=TRAVEL.new();incoming.call("configure","ship",4)
 var flight_restore:Dictionary=incoming.prepare_checkpoint_restore(inflight)
 check(flight_restore.get("ok",false),"V4 quantum serialized checkpoint prepares")
 if flight_restore.get("ok",false):
  var committed:Dictionary=incoming.commit_checkpoint_restore(flight_restore.prepared)
  var left:Dictionary=incoming.get_snapshot();var right:Dictionary=v4.get_snapshot()
  var same:=true
  for key in left:
   if typeof(left[key])==TYPE_FLOAT and typeof(right[key])==TYPE_FLOAT:
    if not is_equal_approx(left[key],right[key]):same=false
   elif left[key]!=right[key]:same=false
  check(committed.get("ok",false) and same,"V4 quantum pose and route restored")
 check(command(v4,"abort_quantum",{"craft_id":"ship"},"abort").get("ok",false),"V4 quantum abort succeeds")
 var stopped:Dictionary=JSON.parse_string(JSON.stringify(v4.export_checkpoint_state()))
 var stopped_owner=TRAVEL.new();stopped_owner.call("configure","ship",4)
 var stopped_restore:Dictionary=stopped_owner.prepare_checkpoint_restore(stopped)
 check(stopped_restore.get("ok",false),"aborted V4 quantum checkpoint prepares")
 if stopped_restore.get("ok",false):check(stopped_owner.commit_checkpoint_restore(stopped_restore.prepared).get("ok",false) and stopped_owner.get_snapshot().phase=="stopped","aborted V4 quantum checkpoint restores")
 var legacy=TRAVEL.new();check(legacy.configure("ship").get("ok",false) and legacy.get_snapshot().system_version==2,"default remains V2")
 check(not legacy.prepare_checkpoint_restore(saved).get("ok",false),"V2 receiver rejects V4")
 var old:Dictionary=legacy.export_checkpoint_state();check(old.schema=="space_travel_checkpoint.v1","V2 emits legacy schema")
 check(not resumed.prepare_checkpoint_restore(old).get("ok",false),"V4 receiver rejects V2")
 var bad:=saved.duplicate(true);bad["system_fingerprint"]="foreign"
 check(not resumed.prepare_checkpoint_restore(bad).get("ok",false),"foreign fingerprint rejected")
 bad=saved.duplicate(true);bad.erase("system_version")
 check(not resumed.prepare_checkpoint_restore(bad).get("ok",false),"missing version rejected")
 bad=saved.duplicate(true);bad["system_version"]=99
 check(not resumed.prepare_checkpoint_restore(bad).get("ok",false),"unknown version rejected")
 bad=saved.duplicate(true);bad["system_version"]=2
 check(not resumed.prepare_checkpoint_restore(bad).get("ok",false),"wrong version rejected")
 bad=saved.duplicate(true);bad["system_version"]=4.5
 check(not resumed.prepare_checkpoint_restore(bad).get("ok",false),"fractional version rejected")
 var unknown=TRAVEL.new();check(not unknown.call("configure","ship",5).get("ok",false),"unknown catalog rejected")
 print("V4_OWNER %d/%d"%[passed,failed]);quit(1 if failed else 0)

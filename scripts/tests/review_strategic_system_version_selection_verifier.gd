extends SceneTree
const TRAVEL=preload("res://scripts/core/singleplayer_space_travel_state.gd")
var passed:=0
var failed:=0
func check(ok:bool,label:String)->void:
 if ok:passed+=1
 else:failed+=1
 print("PASS " if ok else "FAIL ",label)
func _init()->void:call_deferred("run")
func run()->void:
 var path:="res://scripts/core/strategic_system_version_selection.gd"
 if not ResourceLoader.exists(path):check(false,"versioned system selection exists");print("SYSTEM_SELECTION %d/%d"%[passed,failed]);quit(1);return
 var selector=load(path)
 var a:Dictionary=selector.resolve(2);var b:Dictionary=selector.resolve(4)
 check(a.get("ok",false) and int(a.definition.version)==2,"explicit V2 resolves")
 check(b.get("ok",false) and int(b.definition.version)==4,"explicit V4 resolves")
 check(not selector.resolve(3).get("ok",false) and not selector.resolve(99).get("ok",false),"unsupported version rejects")
 check(a.fingerprint!=b.fingerprint,"versions have distinct fingerprints")
 var owner=TRAVEL.new();check(owner.configure("ship").ok,"legacy travel owner configures")
 var old:Dictionary=owner.export_checkpoint_state()
 var old_header:Dictionary=selector.select_for_checkpoint_header(old)
 check(old_header.get("ok",false) and old_header.get("version")==2 and old_header.get("requires_owner_validation",false),"real legacy checkpoint selects V2 and requires full owner validation")
 var old_broken:=old.duplicate(true);old_broken["system_fingerprint"]="bad"
 check(selector.select_for_checkpoint_header(old_broken).get("requires_owner_validation",false),"legacy fingerprint is never claimed validated by selection")
 var new_header:Dictionary={"schema":"space_travel_checkpoint.v2","system_version":4,"system_fingerprint":b.fingerprint}
 check(selector.select_for_checkpoint_header(new_header).get("version")==4,"new header explicitly selects V4")
 var broken:=new_header.duplicate(true);broken["system_fingerprint"]=a.fingerprint
 check(not selector.select_for_checkpoint_header(broken).get("ok",false),"cross-version fingerprint rejects")
 broken=new_header.duplicate(true);broken["system_version"]=2
 check(not selector.select_for_checkpoint_header(broken).get("ok",false),"V2 cannot masquerade as V4 format")
 broken=new_header.duplicate(true);broken["system_version"]=4.5
 check(not selector.select_for_checkpoint_header(broken).get("ok",false),"fractional version rejects")
 broken=new_header.duplicate(true);broken["schema"]="space_travel_checkpoint.v9"
 check(not selector.select_for_checkpoint_header(broken).get("ok",false),"unknown schema rejects")
 check(not owner.prepare_checkpoint_restore(new_header).get("ok",false),"old owner rejects V4 checkpoint header")
 check(owner.prepare_checkpoint_restore(old).get("ok",false),"old owner continues real V2 checkpoint")
 print("SYSTEM_SELECTION %d/%d"%[passed,failed]);quit(1 if failed else 0)

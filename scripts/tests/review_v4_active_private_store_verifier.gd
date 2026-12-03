extends SceneTree
## Uses the unmodified snapshot captured during the real V4 flight in this isolated profile.
const GUARD=preload("res://scripts/tests/review2_isolated_user_guard.gd")
const SLOT=preload("res://scripts/meta/campaign_v4_solo_slot.gd")
const HOME=preload("res://scripts/meta/campaign_checkpoint_store.gd")
const LOCK=preload("res://scripts/meta/campaign_checkpoint_lock.gd")
const ATOMIC=preload("res://scripts/core/atomic_file_writer.gd")
const BOOT=preload("res://scripts/mission/campaign_active_bootstrap_validation.gd")
const OLD=["user://campaigns/introduction/checkpoint_v1.json","user://campaigns/introduction/active_checkpoint_v1.json","user://campaigns/introduction/pending_total_loss_v1.json"]
var passed:=0
var failed:=0
func check(ok:bool,label:String)->void:
 if ok:passed+=1
 else:failed+=1
 print("PASS " if ok else "FAIL ",label)
func _init()->void:call_deferred("run")
func run()->void:
 if not GUARD.verdict_from_environment().get("ok",false):quit(2);return
 var source:Variant=JSON.parse_string(FileAccess.get_file_as_string("user://v4_active_capture_fixture.json"))
 var home:Dictionary=HOME.load_checkpoint_bound(SLOT.HOME_PATH)
 if not source is Dictionary or not home.get("ok",false) or FileAccess.file_exists(SLOT.ACTIVE_PATH) or FileAccess.file_exists(SLOT.LOSS_PATH):printerr("fresh real V4 capture and solo slot required");quit(2);return
 var store:Variant=load("res://scripts/meta/campaign_active_checkpoint_store.gd")
 var payload:Dictionary={"schema":"campaign_active_checkpoint.v4","system_binding":home.payload.system_binding.duplicate(true),"components":source}
 var invalid_craft:=payload.duplicate(true)
 invalid_craft.components.identity.craft_id=12.0
 check(BOOT.validate_v4(invalid_craft).get("reason","")=="invalid_active_identity","V4 parser rejects a non-string craft identity")
 var invalid_crew:=payload.duplicate(true)
 invalid_crew.components.active_ids.append(19.0)
 check(BOOT.validate_v4(invalid_crew).get("reason","")=="active_roster_changed","V4 parser rejects a non-string crew identity")
 var before:Array=[]
 for p in OLD:before.append(FileAccess.get_sha256(p))
 var home_version:=ATOMIC.file_version(SLOT.HOME_PATH)
 if not store.has_method("_save_v4_solo_prelocked") or not store.has_method("_load_v4_solo_prelocked"):
  check(false,"fixed V4 guarded active store exists")
 else:
  var valid:=Callable(BOOT,"validate_v4")
  check(not store.call("_save_v4_solo_prelocked",payload,valid,valid,"missing",home_version,null).get("ok",false),"fake lease rejected")
  var lease:Dictionary=LOCK.acquire_guarded([SLOT.HOME_PATH,SLOT.ACTIVE_PATH,SLOT.LOSS_PATH])
  check(lease.get("ok",false),"exact V4 lease acquired")
  if lease.get("ok",false):
   var child_output:Array=[]
   var child_code:=OS.execute(OS.get_executable_path(),["--headless","--path",ProjectSettings.globalize_path("res://"),"--script","res://scripts/tests/review_v4_solo_slot_contender.gd"],child_output,true)
   check(child_code==0 and str(child_output).contains("checkpoint_write_locked"),"second process cannot enter V4 scope while lease is held")
   var foreign:=payload.duplicate(true);foreign.system_binding.fingerprint="0".repeat(64)
   check(not store.call("_save_v4_solo_prelocked",foreign,valid,valid,"missing",home_version,lease.handle).get("ok",false) and not FileAccess.file_exists(SLOT.ACTIVE_PATH),"foreign catalog cannot create an active file")
   check(not store.call("_save_v4_solo_prelocked",payload,valid,valid,"missing","sha256:"+"0".repeat(64),lease.handle).get("ok",false) and not FileAccess.file_exists(SLOT.ACTIVE_PATH),"stale home version cannot create an active file")
   var fault_path:=ATOMIC.lock_path_for(SLOT.LOSS_PATH)
   var inject:=func(value:Dictionary)->Dictionary:
    if not DirAccess.dir_exists_absolute(fault_path):DirAccess.make_dir_absolute(fault_path)
    return BOOT.validate_v4(value)
   var blocked:Dictionary=store.call("_save_v4_solo_prelocked",payload,inject,valid,"missing",home_version,lease.handle)
   check(not blocked.get("ok",false) and blocked.get("retain_lock",false) and not FileAccess.file_exists(SLOT.ACTIVE_PATH),"late companion lock blocks write and retains lease")
   check(DirAccess.remove_absolute(fault_path)==OK,"test-created fault lock removed")
   var saved:Dictionary=store.call("_save_v4_solo_prelocked",payload,valid,valid,"missing",home_version,lease.handle)
   check(saved.get("ok",false),"genuine captured V4 active atomically saved (%s)"%String(saved.get("reason","")))
   var after:=ATOMIC.file_version(SLOT.ACTIVE_PATH)
   var loaded:Dictionary=store.call("_load_v4_solo_prelocked",valid,lease.handle)
   check(loaded.get("ok",false) and loaded.get("payload",{}).get("system_binding")==payload.system_binding,"same guarded scope loads bound active")
   check(not store.call("_save_v4_solo_prelocked",payload,valid,valid,"missing",home_version,lease.handle).get("ok",false) and ATOMIC.file_version(SLOT.ACTIVE_PATH)==after,"stale active version cannot overwrite")
   check(LOCK.release_guarded(lease.handle),"V4 lease released")
   if saved.get("ok",false):
    var receipt:=FileAccess.open("user://v4_active_store_expected.json",FileAccess.WRITE)
    receipt.store_string(JSON.stringify({"active":after,"home":home_version,"old":before}));receipt.close()
 var old_after:Array=[]
 for p in OLD:old_after.append(FileAccess.get_sha256(p))
 check(old_after==before and ATOMIC.file_version(SLOT.HOME_PATH)==home_version,"introduction and V4 home remain unchanged")
 print("V4_ACTIVE_PRIVATE_STORE %d/%d"%[passed,failed]);quit(1 if failed else 0)

extends SceneTree
## Read-only process restart against a genuine live V4 mission save.
const GUARD=preload("res://scripts/tests/review2_isolated_user_guard.gd")
const SLOT=preload("res://scripts/meta/campaign_v4_solo_slot.gd")
const ACTIVE=preload("res://scripts/meta/campaign_active_checkpoint_store.gd")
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
 if not source is Dictionary:quit(2);return
 var before:=ATOMIC.file_version(SLOT.ACTIVE_PATH)
 var lease:Dictionary=LOCK.acquire_guarded([SLOT.HOME_PATH,SLOT.ACTIVE_PATH,SLOT.LOSS_PATH])
 check(lease.get("ok",false),"V4 lease acquired after process restart")
 if lease.get("ok",false):
  var loaded:Dictionary=ACTIVE._load_v4_solo_prelocked(Callable(BOOT,"validate_v4"),lease.handle)
  check(loaded.get("ok",false),"genuine live active file validates after restart")
  if loaded.get("ok",false):
   var data:Dictionary=loaded.payload.components
   check(data.get("home_sha256")==FileAccess.get_sha256(SLOT.HOME_PATH) and data.get("campaign_run_id")==source.campaign_run_id,"home hash and campaign identity survive restart")
   check(data.get("identity",{}).get("craft_id")==source.identity.craft_id and data.get("fleet",{}).get("system_version")==4,"same craft and V4 fleet survive restart")
  check(LOCK.release_guarded(lease.handle),"V4 lease released")
 check(ATOMIC.file_version(SLOT.ACTIVE_PATH)==before,"active file remains byte-identical on read")
 var old_ok:=true
 for i in range(OLD.size()):old_ok=old_ok and FileAccess.get_sha256(OLD[i])==("isolated-old-sentinel-"+str(i)).sha256_text()
 check(old_ok,"all introduction sentinels remain byte-identical")
 var entry:Dictionary=SLOT.load_candidate()
 check(entry.get("ok",false) and entry.has("active_payload"),"internal V4 entry selects the validated active artifact")
 print("V4_ACTIVE_LIVE_RESTART %d/%d"%[passed,failed]);quit(1 if failed else 0)

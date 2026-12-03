extends SceneTree
const GUARD=preload("res://scripts/tests/review2_isolated_user_guard.gd")
const SLOT=preload("res://scripts/meta/campaign_v4_solo_slot.gd")
const ACTIVE=preload("res://scripts/meta/campaign_active_checkpoint_store.gd")
const LOCK=preload("res://scripts/meta/campaign_checkpoint_lock.gd")
const ATOMIC=preload("res://scripts/core/atomic_file_writer.gd")
const BOOT=preload("res://scripts/mission/campaign_active_bootstrap_validation.gd")
const OLD=["user://campaigns/introduction/checkpoint_v1.json","user://campaigns/introduction/active_checkpoint_v1.json","user://campaigns/introduction/pending_total_loss_v1.json"]
func _init()->void:call_deferred("run")
func run()->void:
 if not GUARD.verdict_from_environment().get("ok",false):quit(2);return
 var expected:Variant=JSON.parse_string(FileAccess.get_file_as_string("user://v4_active_store_expected.json"))
 if not expected is Dictionary:quit(2);return
 var lease:Dictionary=LOCK.acquire_guarded([SLOT.HOME_PATH,SLOT.ACTIVE_PATH,SLOT.LOSS_PATH])
 if not lease.get("ok",false):quit(1);return
 var loaded:Dictionary=ACTIVE._load_v4_solo_prelocked(Callable(BOOT,"validate_v4"),lease.handle)
 var good:bool=loaded.get("ok",false) and ATOMIC.file_version(SLOT.ACTIVE_PATH)==expected.active and ATOMIC.file_version(SLOT.HOME_PATH)==expected.home
 for i in range(OLD.size()):good=good and FileAccess.get_sha256(OLD[i])==expected.old[i]
 good=LOCK.release_guarded(lease.handle) and good
 print("V4_ACTIVE_PRIVATE_RESTART ","PASS" if good else "FAIL")
 quit(0 if good else 1)

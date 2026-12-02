extends SceneTree
const GUARD=preload("res://scripts/tests/review2_isolated_user_guard.gd")
const START=preload("res://scripts/meta/campaign_start_configuration.gd")
const HOME=preload("res://scripts/meta/campaign_checkpoint_store.gd")
const ACTIVE=preload("res://scripts/meta/campaign_active_checkpoint_store.gd")
const ATOMIC=preload("res://scripts/core/atomic_file_writer.gd")
const LOCK=preload("res://scripts/meta/campaign_checkpoint_lock.gd")
class ProbeFlow extends Node:
	var _campaign_start: Variant
class ProbeAdapter extends Node:
	var _flow: Node
	var child_code: int = -1
	var child_output: Array = []
	func _get(property: StringName) -> Variant:
		if property == "_simulation":
			child_code=OS.execute(OS.get_executable_path(),["--headless","--path",ProjectSettings.globalize_path("res://"),"--script","res://scripts/tests/review_v1_capture_lock_child.gd"],child_output,true)
		return null
var failures:=0
func _initialize()->void: call_deferred("_run")
func _run()->void:
	if not GUARD.verdict_from_environment().get("ok",false): quit(2); return
	var transaction=load("res://scripts/mission/campaign_active_world_transaction.gd")
	if not transaction.has_method("_validate_restore_guard"):
		check(false,"restore commit guard exists")
		quit(1); return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(HOME.DEFAULT_PATH).get_base_dir())
	var data:={"identity":{"craft_id":"fixture"}}
	var home_bytes:="home fixture".to_utf8_buffer()
	var active_bytes:=JSON.stringify({"schema":"campaign_active_checkpoint.v1","components":data}).to_utf8_buffer()
	_write(HOME.DEFAULT_PATH,home_bytes); _write(ACTIVE.DEFAULT_PATH,active_bytes)
	var start=START.new(); start.active_restore_in_progress=true; start.active_pending=data.duplicate(true)
	start.set("_home_checkpoint_version",ATOMIC.file_version(HOME.DEFAULT_PATH))
	start.set("_active_checkpoint_version",ATOMIC.file_version(ACTIVE.DEFAULT_PATH))
	start.set("_pending_total_loss_version",ATOMIC.file_version(HOME.PENDING_TOTAL_LOSS_PATH))
	var lease:Dictionary=LOCK.acquire_guarded([HOME.DEFAULT_PATH,ACTIVE.DEFAULT_PATH,HOME.PENDING_TOTAL_LOSS_PATH])
	check(lease.get("ok",false),"guard fixture acquires all campaign scopes")
	if not lease.get("ok",false): quit(1); return
	check(transaction._validate_restore_guard(start,data,lease.handle).get("ok",false),"unchanged observed files and active data validate")
	var file_lock:=ATOMIC.lock_path_for(HOME.PENDING_TOTAL_LOSS_PATH)
	var file_lock_created:=DirAccess.make_dir_absolute(file_lock)==OK
	check(file_lock_created and not transaction._validate_restore_guard(start,data,lease.handle).get("ok",true),"unresolved pending write lock is rejected")
	if file_lock_created: DirAccess.remove_absolute(file_lock)
	var child_output:=[]
	var code:=OS.execute(OS.get_executable_path(),["--headless","--path",ProjectSettings.globalize_path("res://"),"--script","res://scripts/tests/review_v1_capture_lock_child.gd"],child_output,true)
	check(code==0 and not str(child_output).contains("ERROR:"),"second process home writer is excluded during guarded validation")
	print("RESTORE_GUARD_CHILD ",child_output)
	var changed:Dictionary=data.duplicate(true); changed.identity.craft_id="other"
	check(not transaction._validate_restore_guard(start,changed,lease.handle).get("ok",true),"changed in-memory active data is rejected")
	start.active_pending=changed.duplicate(true)
	check(not transaction._validate_restore_guard(start,changed,lease.handle).get("ok",true),"changed owner and matching argument still disagree with saved bytes")
	start.active_pending=data.duplicate(true)
	start.active_restore_in_progress=false
	check(not transaction._validate_restore_guard(start,data,lease.handle).get("ok",true),"finished or revoked restore owner is rejected")
	start.active_restore_in_progress=true
	_write(HOME.DEFAULT_PATH,"different home".to_utf8_buffer())
	check(not transaction._validate_restore_guard(start,data,lease.handle).get("ok",true),"changed home bytes rejected")
	_write(HOME.DEFAULT_PATH,home_bytes)
	_write(ACTIVE.DEFAULT_PATH,"different active".to_utf8_buffer())
	check(not transaction._validate_restore_guard(start,data,lease.handle).get("ok",true),"changed active bytes rejected")
	_write(ACTIVE.DEFAULT_PATH,active_bytes)
	_write(HOME.PENDING_TOTAL_LOSS_PATH,"new pending".to_utf8_buffer())
	check(not transaction._validate_restore_guard(start,data,lease.handle).get("ok",true),"new pending loss bytes rejected")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(HOME.PENDING_TOTAL_LOSS_PATH))
	check(transaction._validate_restore_guard(start,data,lease.handle).get("ok",false),"restored exact files revalidate")
	check(LOCK.release_guarded(lease.handle),"guard fixture releases its lock")
	check(not transaction._validate_restore_guard(start,data,lease.handle).get("ok",true),"released handle is rejected")
	check(not transaction._validate_restore_guard(start,data,RefCounted.new()).get("ok",true),"fabricated handle is rejected")
	var flow:=ProbeFlow.new(); flow._campaign_start=start
	var adapter:=ProbeAdapter.new(); adapter._flow=flow
	var root_owner:=Node.new()
	var mismatched:Dictionary=transaction.commit({"adapter":adapter,"root":root_owner,"data_sha256":"foreign"},data)
	check(mismatched.get("reason","")=="active_candidate_data_changed" and adapter.child_code == -1,"candidate prepared from different data is rejected before owner validation")
	var refused:Dictionary=transaction.commit({"adapter":adapter,"root":root_owner,"data_sha256":JSON.stringify(data,"",true,true).sha256_text()},data)
	print("REAL_COMMIT_VALIDATION_CHILD ",adapter.child_output)
	check(adapter.child_code==0 and not str(adapter.child_output).contains("ERROR:") and not refused.get("ok",true),"actual commit excludes second process during owner validation")
	var retry:Dictionary=LOCK.acquire_guarded([HOME.DEFAULT_PATH,ACTIVE.DEFAULT_PATH,HOME.PENDING_TOTAL_LOSS_PATH])
	check(retry.get("ok",false),"failed actual commit releases its lease")
	if retry.get("ok",false): LOCK.release_guarded(retry.handle)
	flow.free(); adapter.free(); root_owner.free()
	print("V1_RESTORE_GUARD failures=",failures)
	quit(0 if failures==0 else 1)
func _write(path:String,bytes:PackedByteArray)->void:
	var file:=FileAccess.open(path,FileAccess.WRITE)
	if file!=null: file.store_buffer(bytes); file.close()
func check(ok:bool,label:String)->void:
	print("PASS " if ok else "FAIL ",label)
	if not ok: failures+=1

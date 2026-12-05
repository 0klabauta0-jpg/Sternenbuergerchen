extends SceneTree
const GUARD=preload("res://scripts/tests/review2_isolated_user_guard.gd")
const START=preload("res://scripts/meta/campaign_start_configuration.gd")
const HOME=preload("res://scripts/meta/campaign_checkpoint_store.gd")
const ACTIVE=preload("res://scripts/meta/campaign_active_checkpoint_store.gd")
const LOCK=preload("res://scripts/meta/campaign_checkpoint_lock.gd")
const ATOMIC=preload("res://scripts/core/atomic_file_writer.gd")
const SAVE_LOCK=preload("res://scripts/core/save_lock.gd")
const PROJECTION=preload("res://scripts/meta/campaign_save_projection.gd")
class ProbeFlow extends Node:
	var child_code: int = -1
	var child_output: Array = []
	func is_campaign_start()->bool:
		child_code=OS.execute(OS.get_executable_path(),["--headless","--path",ProjectSettings.globalize_path("res://"),"--script","res://scripts/tests/review_v1_capture_lock_child.gd"],child_output,true)
		return false
var failures:=0
func _initialize()->void: call_deferred("_run")
func _run()->void:
	if not GUARD.verdict_from_environment().get("ok",false): quit(2); return
	var start=START.new()
	var guarded_lock=load("res://scripts/meta/campaign_checkpoint_lock.gd")
	var active_store=load("res://scripts/meta/campaign_active_checkpoint_store.gd")
	if not guarded_lock.has_method("acquire_guarded") or not active_store.has_method("_save_checkpoint_prelocked"):
		check(false,"guarded campaign lease and prelocked store exist")
	else:
		var validator:=func(_payload:Dictionary)->Dictionary: return {"ok":true}
		var fake:=RefCounted.new()
		check(not active_store._save_checkpoint_prelocked({"schema":"test"},validator,ACTIVE.DEFAULT_PATH,Callable(),"missing",fake).get("ok",true),"fabricated handle cannot write")
		check(not guarded_lock.release_guarded(fake),"fabricated handle cannot release a campaign lock")
		var other:Dictionary=guarded_lock.acquire_guarded(["user://campaigns/foreign_scope/active.json"])
		check(other.get("ok",false) and not active_store._save_checkpoint_prelocked({"schema":"test"},validator,ACTIVE.DEFAULT_PATH,Callable(),"missing",other.get("handle")).get("ok",true),"foreign scope cannot write")
		if other.get("ok",false): check(guarded_lock.release_guarded(other.handle),"foreign lease released")
		var stale:Dictionary=guarded_lock.acquire_guarded([HOME.DEFAULT_PATH,ACTIVE.DEFAULT_PATH])
		check(stale.get("ok",false) and guarded_lock.release_guarded(stale.handle),"owned lease released")
		check(not active_store._save_checkpoint_prelocked({"schema":"test"},validator,ACTIVE.DEFAULT_PATH,Callable(),"missing",stale.get("handle")).get("ok",true),"released handle cannot write")
		var during:Dictionary=guarded_lock.acquire_guarded([HOME.DEFAULT_PATH,ACTIVE.DEFAULT_PATH])
		if during.get("ok",false):
			var handle:Variant=during.handle
			var revoke:=func(_payload:Dictionary)->Dictionary:
				guarded_lock.release_guarded(handle)
				return {"ok":true}
			var revoked:Dictionary=active_store._save_checkpoint_prelocked({"schema":"test"},revoke,ACTIVE.DEFAULT_PATH,Callable(),"missing",handle)
			check(revoked.get("reason","")=="checkpoint_lock_scope_invalid" and not FileAccess.file_exists(ACTIVE.DEFAULT_PATH),"lease revoked by validation cannot write")
		else: check(false,"validation revocation fixture acquired")
		var third:Dictionary=guarded_lock.acquire_guarded([HOME.DEFAULT_PATH,ACTIVE.DEFAULT_PATH])
		if third.get("ok",false):
			var handle:Variant=third.handle; var calls:=[0]
			var revoke_third:=func(_payload:Dictionary)->Dictionary:
				calls[0]+=1
				if calls[0]==3: guarded_lock.release_guarded(handle)
				return {"ok":true}
			var stopped:Dictionary=active_store._save_checkpoint_prelocked({"schema":"test"},revoke_third,ACTIVE.DEFAULT_PATH,Callable(),"missing",handle)
			check(calls[0]==3 and stopped.get("reason","")=="checkpoint_lock_scope_invalid" and not FileAccess.file_exists(ACTIVE.DEFAULT_PATH),"lease revoked on final validation cannot write")
		else: check(false,"final-validation revocation fixture acquired")
		var prior:Dictionary=guarded_lock.acquire_guarded([HOME.DEFAULT_PATH,ACTIVE.DEFAULT_PATH])
		if prior.get("ok",false):
			var file:=FileAccess.open(ACTIVE.DEFAULT_PATH,FileAccess.WRITE)
			if file!=null: file.store_string('{"schema":"test"}'); file.close()
			var prior_hash:=FileAccess.get_sha256(ACTIVE.DEFAULT_PATH)
			var handle:Variant=prior.handle
			var revoke_prior:=func(_payload:Dictionary)->Dictionary:
				guarded_lock.release_guarded(handle)
				return {"ok":true}
			var stopped:Dictionary=active_store._save_checkpoint_prelocked({"schema":"test"},validator,ACTIVE.DEFAULT_PATH,revoke_prior,"sha256:"+prior_hash,handle)
			check(file!=null and stopped.get("reason","")=="checkpoint_lock_scope_invalid" and FileAccess.get_sha256(ACTIVE.DEFAULT_PATH)==prior_hash,"lease revoked by prior validator preserves active bytes")
			if file!=null: DirAccess.remove_absolute(ProjectSettings.globalize_path(ACTIVE.DEFAULT_PATH))
		else: check(false,"prior-validation revocation fixture acquired")
		var replaced:Dictionary=guarded_lock.acquire_guarded([HOME.DEFAULT_PATH,ACTIVE.DEFAULT_PATH])
		if replaced.get("ok",false):
			var directory:=ProjectSettings.globalize_path(HOME.DEFAULT_PATH).simplify_path().get_base_dir().path_join(".campaign-checkpoint.lock")
			var marker_removed:=DirAccess.remove_absolute(directory.path_join(".lease"))==OK
			# Seit SP2/KE2 haelt der Besitzer eine offene Besitzerdatei; solange laesst Windows den Ordner nicht
			# entfernen. Nachgestellt wird darum, dass der Halt verloren ging (Griff zu), bevor jemand ersetzt.
			SAVE_LOCK.abandon_for_test(directory)
			for owner_name in DirAccess.get_files_at(directory):
				if owner_name.begins_with("owner-"): DirAccess.remove_absolute(directory.path_join(owner_name))
			var directory_removed:=DirAccess.remove_absolute(directory)==OK
			var foreign:Dictionary=LOCK.acquire([HOME.DEFAULT_PATH])
			var denied:Dictionary=active_store._save_checkpoint_prelocked({"schema":"test"},validator,ACTIVE.DEFAULT_PATH,Callable(),"missing",replaced.handle)
			check(marker_removed and directory_removed and foreign.get("ok",false) and denied.get("reason","")=="checkpoint_lock_scope_invalid", "replaced directory cannot impersonate original lease")
			check(not guarded_lock.release_guarded(replaced.handle) and DirAccess.dir_exists_absolute(directory),"stale handle cannot release foreign lock")
			if foreign.get("ok",false): LOCK.release(foreign)
		else: check(false,"lock replacement fixture acquired")
		var retained:Dictionary=guarded_lock.acquire_guarded([HOME.DEFAULT_PATH,ACTIVE.DEFAULT_PATH])
		if retained.get("ok",false):
			var file_lock:String=ATOMIC.lock_path_for(ACTIVE.DEFAULT_PATH)
			var file_lock_created:=DirAccess.make_dir_absolute(file_lock)==OK
			var failed_write:Dictionary=active_store._save_checkpoint_prelocked({"schema":"test"},validator,ACTIVE.DEFAULT_PATH,Callable(),"missing",retained.handle)
			check(file_lock_created and failed_write.get("retain_lock",false) and guarded_lock.guarded_covers(retained.handle,[HOME.DEFAULT_PATH,ACTIVE.DEFAULT_PATH]),"uncertain file failure retains guarded campaign lock")
			if file_lock_created: DirAccess.remove_absolute(file_lock)
			check(guarded_lock.release_guarded(retained.handle),"controlled retained-lock fixture releases after resolving file lock")
		else: check(false,"retained-lock fixture acquired")
	var held:Dictionary=LOCK.acquire([HOME.DEFAULT_PATH,ACTIVE.DEFAULT_PATH])
	check(held.get("ok",false),"fixture holds campaign lock")
	var blocked:Dictionary=start.save_active_checkpoint(null,null)
	check(blocked.get("reason","")=="checkpoint_write_locked","busy lock rejects before capture")
	check(PROJECTION.blocked_text(blocked.get("reason","")).contains("gesperrt"),"blocked save gives an understandable player message")
	if held.get("ok",false): check(LOCK.release(held),"fixture releases lock")
	var before_home:=FileAccess.get_sha256(HOME.DEFAULT_PATH) if FileAccess.file_exists(HOME.DEFAULT_PATH) else "missing"
	var before_active:=FileAccess.get_sha256(ACTIVE.DEFAULT_PATH) if FileAccess.file_exists(ACTIVE.DEFAULT_PATH) else "missing"
	var flow:=ProbeFlow.new(); var runtime:=Node.new()
	var result:Dictionary=start.save_active_checkpoint(flow,runtime)
	print("CAPTURE_CHILD ",flow.child_output)
	check(flow.child_code==0 and not str(flow.child_output).contains("ERROR:"),"real home store in second process is excluded during capture")
	check(result.get("reason","")=="campaign_unavailable","capture failure remains visible")
	check((FileAccess.get_sha256(HOME.DEFAULT_PATH) if FileAccess.file_exists(HOME.DEFAULT_PATH) else "missing")==before_home and (FileAccess.get_sha256(ACTIVE.DEFAULT_PATH) if FileAccess.file_exists(ACTIVE.DEFAULT_PATH) else "missing")==before_active,"failed capture preserves home and active bytes")
	var retry:Dictionary=LOCK.acquire([HOME.DEFAULT_PATH,ACTIVE.DEFAULT_PATH])
	check(retry.get("ok",false),"failed capture releases lock for retry")
	if retry.get("ok",false): LOCK.release(retry)
	flow.free(); runtime.free()
	print("V1_CAPTURE_LOCK failures=",failures)
	quit(0 if failures==0 else 1)
func check(ok:bool,label:String)->void:
	print("PASS " if ok else "FAIL ",label)
	if not ok: failures+=1

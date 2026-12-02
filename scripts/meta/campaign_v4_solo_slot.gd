extends RefCounted
## Inert, fixed single-player experiment. No menu or restore consumer invokes it.
## Team and introduction slots remain separately guarded by their existing owners.
const HOME_PATH := "user://campaigns/blankenstein_v4/checkpoint_v2.json"
const ACTIVE_PATH := "user://campaigns/blankenstein_v4/active_checkpoint_v2.json"
const LOSS_PATH := "user://campaigns/blankenstein_v4/pending_total_loss_v2.json"
const STORE=preload("res://scripts/meta/campaign_checkpoint_store.gd")
const LOCK=preload("res://scripts/meta/campaign_checkpoint_lock.gd")
const ATOMIC=preload("res://scripts/core/atomic_file_writer.gd")

static func file_version()->String:
 return ATOMIC.file_version(HOME_PATH)

static func _companion_guard()->Dictionary:
 for path:String in [HOME_PATH,ACTIVE_PATH,LOSS_PATH]:
  if DirAccess.dir_exists_absolute(ATOMIC.lock_path_for(path)):return {"ok":false,"reason":"checkpoint_write_locked","retain_lock":true}
 for path:String in [ACTIVE_PATH,LOSS_PATH]:
  if FileAccess.file_exists(path):return {"ok":false,"reason":"v4_companion_unsupported"}
 return {"ok":true}

static func prepare_new()->Dictionary:
 var paths:=[HOME_PATH,ACTIVE_PATH,LOSS_PATH]
 var lease:Dictionary=LOCK.acquire_guarded(paths)
 if not lease.get("ok",false):return lease
 var result:Dictionary=_companion_guard()
 if result.get("ok",false):
  var version:=ATOMIC.file_version(HOME_PATH)
  if version!="missing":result={"ok":false,"reason":"v4_slot_not_empty"}
  else:result={"ok":true,"written_version":"missing"}
 if result.get("retain_lock",false):return result
 if not LOCK.release_guarded(lease.handle):return {"ok":false,"reason":"checkpoint_lock_release_failed"}
 return result

static func save_from_live(flow:Node,runtime:Node,expected_version:String)->Dictionary:
 if not is_instance_valid(flow) or not is_instance_valid(runtime):return {"ok":false,"reason":"home_owner_mismatch"}
 var start:Variant=flow.get("_campaign_start")
 if not is_instance_valid(start) or not start.has_method("capture_bound_home_candidate") or not start.get("entry") is Dictionary or start.entry.get("mode")!="campaign":return {"ok":false,"reason":"home_owner_mismatch"}
 # Future team flows have a distinct authority and may not use this solo slot.
 for property:Dictionary in flow.get_property_list():
  if String(property.name)=="_team_home_context" and flow.get("_team_home_context")!=null:return {"ok":false,"reason":"team_scope_required"}
 var paths:=[HOME_PATH,ACTIVE_PATH,LOSS_PATH]
 var lease:Dictionary=LOCK.acquire_guarded(paths)
 if not lease.get("ok",false):return lease
 var result:Dictionary=_save_held(flow,runtime,start,expected_version,lease.handle)
 if result.get("retain_lock",false):return result
 if not LOCK.release_guarded(lease.handle):return {"ok":false,"reason":"checkpoint_lock_release_failed"}
 return result

static func _save_held(flow:Node,runtime:Node,start:Variant,expected_version:String,handle:Variant)->Dictionary:
 var paths:=[HOME_PATH,ACTIVE_PATH,LOSS_PATH]
 if not LOCK.guarded_covers(handle,paths):return {"ok":false,"reason":"checkpoint_lock_scope_invalid"}
 var guard:=_companion_guard()
 if not guard.get("ok",false):return guard
 if expected_version.is_empty() or expected_version=="unreadable" or ATOMIC.file_version(HOME_PATH)!=expected_version:return {"ok":false,"reason":"checkpoint_changed"}
 var captured:Dictionary=start.capture_bound_home_candidate(flow,runtime)
 if not captured.get("ok",false):return captured
 if not LOCK.guarded_covers(handle,paths):return {"ok":false,"reason":"checkpoint_lock_scope_invalid"}
 guard=_companion_guard()
 if not guard.get("ok",false):return guard
 if ATOMIC.file_version(HOME_PATH)!=expected_version:return {"ok":false,"reason":"checkpoint_changed"}
 var fleet:Variant=runtime.get("_travel")
 if fleet==null:return {"ok":false,"reason":"home_owner_mismatch"}
 return STORE._save_solo_v4_prelocked(captured.payload,fleet.export_checkpoint_state(),expected_version,handle)

static func load_candidate()->Dictionary:
 var paths:=[HOME_PATH,ACTIVE_PATH,LOSS_PATH]
 var lease:Dictionary=LOCK.acquire_guarded(paths)
 if not lease.get("ok",false):return lease
 var result:Dictionary=_load_held(lease.handle)
 if result.get("retain_lock",false):return result
 if not LOCK.release_guarded(lease.handle):return {"ok":false,"reason":"checkpoint_lock_release_failed"}
 return result

static func _load_held(handle:Variant)->Dictionary:
 var paths:=[HOME_PATH,ACTIVE_PATH,LOSS_PATH]
 if not LOCK.guarded_covers(handle,paths):return {"ok":false,"reason":"checkpoint_lock_scope_invalid"}
 var guard:=_companion_guard()
 if not guard.get("ok",false):return guard
 var observed:=ATOMIC.file_version(HOME_PATH)
 if not observed.begins_with("sha256:"):return {"ok":false,"reason":"checkpoint_missing"}
 var result:Dictionary=STORE.load_checkpoint_bound(HOME_PATH)
 if not result.get("ok",false):return result
 if not result.get("candidate") is Dictionary or result.candidate.get("version")!=4:return {"ok":false,"reason":"v4_home_required"}
 if not LOCK.guarded_covers(handle,paths) or ATOMIC.file_version(HOME_PATH)!=observed:return {"ok":false,"reason":"checkpoint_changed"}
 guard=_companion_guard()
 if not guard.get("ok",false):return guard
 result["written_version"]=observed
 result["requires_outer_restore"]=true
 return result

extends RefCounted
## Fixed experimental single-player scope; internal solo start and restore use it.
## No product menu entry enables this experiment.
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
 var transaction=load("res://scripts/meta/campaign_v4_home3_transaction.gd")
 var prepared:Dictionary=transaction.prepare_held(flow,runtime,expected_version,handle)
 if not prepared.get("ok",false):return prepared
 var result:Dictionary=_save_home3_prepared(flow,runtime,start,expected_version,handle,prepared.prepared)
 if not transaction.release(prepared.prepared):
  return {"ok":false,"reason":"home_candidate_release_failed","home_saved":bool(result.get("ok",false)) or bool(result.get("home_saved",false)),"retain_lock":bool(result.get("retain_lock",false))}
 return result

static func _save_home3_prepared(flow:Node,runtime:Node,start:Variant,expected_version:String,handle:Variant,prepared:RefCounted)->Dictionary:
 var paths:=[HOME_PATH,ACTIVE_PATH,LOSS_PATH]
 var transaction=load("res://scripts/meta/campaign_v4_home3_transaction.gd")
 var captured:Dictionary=transaction.validate_held(prepared,handle)
 if not captured.get("ok",false):return captured
 var guard:Dictionary=captured.guard
 var fleet:Variant=runtime.get("_travel")
 if fleet==null:return {"ok":false,"reason":"home_owner_mismatch"}
 var retired_sha:String=String(guard.get("retired_loss_sha",""))
 if not retired_sha.is_empty():captured.payload["retired_loss_checkpoint_sha256"]=retired_sha
 var active_sha:String=String(guard.get("retired_active_sha",""))
 if not active_sha.is_empty():captured.payload["retired_active_checkpoint_sha256"]=active_sha
 var saved:Dictionary=STORE._save_solo_v4_prelocked(captured.payload,fleet.export_checkpoint_state(),expected_version,handle,retired_sha,active_sha,prepared)
 if saved.get("ok",false) and not active_sha.is_empty():
  var home_version:=ATOMIC.file_version(HOME_PATH)
  var committed:Dictionary=STORE.load_checkpoint_bound(HOME_PATH)
  if not home_version.begins_with("sha256:") or not committed.get("ok",false) or committed.payload.get("retired_active_checkpoint_sha256")!=active_sha or not LOCK.guarded_covers(handle,paths) or ATOMIC.file_version(HOME_PATH)!=home_version or ATOMIC.file_version(ACTIVE_PATH)!="sha256:"+active_sha or FileAccess.file_exists(LOSS_PATH):return {"ok":false,"reason":"checkpoint_changed","home_saved":true}
  var archive:Dictionary=load("res://scripts/meta/campaign_active_checkpoint_store.gd")._archive_checkpoint_locked(active_sha,ACTIVE_PATH)
  if not archive.get("ok",false):
   archive["home_saved"]=true
   return archive
  start.set("_v4_active_version","missing")
  saved["active_archive"]=archive
 if saved.get("ok",false) and not retired_sha.is_empty():
  var cleared:Dictionary=STORE._clear_pending_total_loss_locked(LOSS_PATH,retired_sha,"")
  if cleared.get("retain_lock",false):return {"ok":false,"reason":"checkpoint_write_locked","retain_lock":true,"home_saved":true}
  if not cleared.get("ok",false):saved["pending_cleanup"]=cleared
  else:start.set("_v4_pending_version","missing")
 return saved

static func _loss_save_guard(flow:Node,start:Variant,expected_version:String,handle:Variant)->Dictionary:
 var paths:=[HOME_PATH,ACTIVE_PATH,LOSS_PATH]
 for path:String in paths:
  if DirAccess.dir_exists_absolute(ATOMIC.lock_path_for(path)):return {"ok":false,"reason":"checkpoint_write_locked","retain_lock":true}
 if not LOCK.guarded_covers(handle,paths):return {"ok":false,"reason":"checkpoint_lock_scope_invalid"}
 if expected_version.is_empty() or expected_version=="unreadable" or ATOMIC.file_version(HOME_PATH)!=expected_version:return {"ok":false,"reason":"checkpoint_changed"}
 var expected_pending:=String(start.get("_v4_pending_version"))
 if expected_pending!="missing" and ATOMIC.file_version(LOSS_PATH)!=expected_pending:return {"ok":false,"reason":"pending_changed"}
 var active_version:=ATOMIC.file_version(ACTIVE_PATH)
 if active_version!=String(start.get("_v4_active_version")) or (active_version!="missing" and not active_version.begins_with("sha256:")):return {"ok":false,"reason":"active_checkpoint_changed"}
 if active_version.begins_with("sha256:"):
  if flow.get("_total_loss_penalty_unsaved")==true or FileAccess.file_exists(LOSS_PATH):return {"ok":false,"reason":"active_loss_conflict"}
  var active_store=load("res://scripts/meta/campaign_active_checkpoint_store.gd")
  var bootstrap=load("res://scripts/mission/campaign_active_bootstrap_validation.gd")
  var active:Dictionary=active_store._load_v4_solo_prelocked(Callable(bootstrap,"validate_v4"),handle)
  if not active.get("ok",false) or active.get("written_version")!=active_version:return {"ok":false,"reason":"active_checkpoint_changed"}
  return {"ok":true,"retired_active_sha":active_version.substr(7)}
 if flow.get("_total_loss_penalty_unsaved")!=true:
  if FileAccess.file_exists(LOSS_PATH):return {"ok":false,"reason":"pending_total_loss_unapplied"}
  return {"ok":true}
 var applied_sha:String=String(flow.get("_pending_total_loss_applied_sha256"))
 if applied_sha.is_empty() or not FileAccess.file_exists(LOSS_PATH) or FileAccess.get_sha256(LOSS_PATH)!=applied_sha:return {"ok":false,"reason":"pending_changed"}
 var pending:Dictionary=STORE.load_pending_total_loss(LOSS_PATH,HOME_PATH)
 if not pending.get("ok",false) or not pending.get("matches_checkpoint",false):return {"ok":false,"reason":"pending_changed"}
 return {"ok":true,"retired_loss_sha":applied_sha}

static func validate_loss_owner(flow:Node,runtime:Node)->Dictionary:
 if not is_instance_valid(flow) or not is_instance_valid(runtime):return {"ok":false,"reason":"home_owner_mismatch"}
 var start:Variant=flow.get("_campaign_start")
 if not is_instance_valid(start) or not start.has_method("is_experimental_v4_solo") or not start.is_experimental_v4_solo() or flow.get("_singleplayer_runtime")!=runtime or runtime.get("_flow")!=flow:return {"ok":false,"reason":"home_owner_mismatch"}
 for property:Dictionary in flow.get_property_list():
  if String(property.name)=="_team_home_context" and flow.get("_team_home_context")!=null:return {"ok":false,"reason":"team_scope_required"}
 var sim:Variant=runtime.get("_simulation")
 var fleet:Variant=runtime.get("_travel")
 if runtime.get_script()==null or runtime.get_script().resource_path!="res://scripts/meta/singleplayer_runtime_adapter.gd" or not is_instance_valid(sim) or sim.get_parent()!=runtime or not is_instance_valid(fleet) or not fleet.has_method("get_system_version") or fleet.get_system_version()!=4:return {"ok":false,"reason":"home_owner_mismatch"}
 for pair:Array in [["_singleplayer_space_travel_owner","_travel"],["_singleplayer_campaign_owner","_campaign"],["_singleplayer_supply_owner","_supply"],["_campaign_onboarding_owner","_onboarding"],["_ship_equipment_owner","_ship_equipment"],["_base_personnel_owner","_base_personnel"]]:
  if sim.get(pair[0])!=runtime.get(pair[1]):return {"ok":false,"reason":"home_owner_mismatch"}
 return {"ok":true}

## Schema-3 Home restore remains confined to the fixed solo scope. No Active
## or pending Loss may be present until their owner join is implemented.
static func restore_home3_systems(flow:Node,runtime:Node)->Dictionary:
 var owner:=validate_loss_owner(flow,runtime)
 if not owner.get("ok",false):return owner
 var lease:Dictionary=LOCK.acquire_guarded([HOME_PATH,ACTIVE_PATH,LOSS_PATH])
 if not lease.get("ok",false):return lease
 var result:=_restore_home3_systems_held(flow,runtime,lease.handle)
 if result.get("retain_lock",false):return result
 if not LOCK.release_guarded(lease.handle):return {"ok":false,"reason":"checkpoint_lock_release_failed","publication_may_have_occurred":bool(result.get("ok",false))}
 return result

static func _restore_home3_systems_held(flow:Node,runtime:Node,handle:Variant)->Dictionary:
 var paths:=[HOME_PATH,ACTIVE_PATH,LOSS_PATH]
 if not LOCK.guarded_covers(handle,paths):return {"ok":false,"reason":"checkpoint_lock_scope_invalid"}
 var owner:=validate_loss_owner(flow,runtime)
 if not owner.get("ok",false):return owner
 var start:Variant=flow.get("_campaign_start")
 var simulation:Node=runtime.get("_simulation")
 var combat:RefCounted=simulation.get("_space_combat_state")
 var fleet:RefCounted=runtime.get("_travel")
 var equipment:RefCounted=runtime.get("_ship_equipment")
 var expected:=[String(start.get("_v4_home_version")),String(start.get("_v4_active_version")),String(start.get("_v4_pending_version"))]
 if not expected[0].begins_with("sha256:") or expected[1]!="missing" or expected[2]!="missing":return {"ok":false,"reason":"home3_companion_unsupported"}
 for i in paths.size():
  if DirAccess.dir_exists_absolute(ATOMIC.lock_path_for(paths[i])):return {"ok":false,"reason":"checkpoint_write_locked","retain_lock":true}
  if ATOMIC.file_version(paths[i])!=expected[i]:return {"ok":false,"reason":"checkpoint_changed"}
 var home:Dictionary=STORE.load_checkpoint_bound(HOME_PATH)
 if not home.get("ok",false) or home.payload.get("schema_version")!=3 or not home.candidate.get("ship_systems") is Dictionary:return {"ok":false,"reason":"invalid_home_binding"}
 if not load("res://scripts/mission/checkpoint_value_codec.gd").equal_json_values(home.candidate.ship_systems,start.get("_v4_home_systems_candidate")):return {"ok":false,"reason":"home_candidate_changed"}
 var api=load("res://scripts/core/campaign_grounded_systems_candidate.gd")
 var prepared:Dictionary=api.prepare(combat,fleet,equipment,home.candidate.ship_systems)
 if not prepared.get("ok",false):return prepared
 owner=validate_loss_owner(flow,runtime)
 if not owner.get("ok",false) or flow.get("_campaign_start")!=start or runtime.get("_simulation")!=simulation or simulation.get("_space_combat_state")!=combat or runtime.get("_travel")!=fleet or runtime.get("_ship_equipment")!=equipment or not LOCK.guarded_covers(handle,paths):
  api.release(prepared.prepared);return {"ok":false,"reason":"home_owner_changed"}
 for i in paths.size():
  if DirAccess.dir_exists_absolute(ATOMIC.lock_path_for(paths[i])):
   api.release(prepared.prepared);return {"ok":false,"reason":"checkpoint_write_locked","retain_lock":true}
  if ATOMIC.file_version(paths[i])!=expected[i]:
   api.release(prepared.prepared);return {"ok":false,"reason":"checkpoint_changed"}
 var installed:Dictionary=combat._install_grounded_systems_candidate(prepared.prepared,fleet,equipment)
 if not api.release(prepared.prepared):return {"ok":false,"reason":"home_candidate_release_failed","publication_may_have_occurred":bool(installed.get("ok",false))}
 return installed

## Only the real current solo campaign owner may stage an experimental V4
## pending loss. A future team owner requires a separate scoped transaction.
static func stage_loss(flow:Node,runtime:Node,record:Dictionary,expected_home_version:String)->Dictionary:
 var owner:=validate_loss_owner(flow,runtime)
 if not owner.get("ok",false):return owner
 var start:Variant=flow.get("_campaign_start")
 var paths:=[HOME_PATH,ACTIVE_PATH,LOSS_PATH]
 var lease:Dictionary=LOCK.acquire_guarded(paths)
 if not lease.get("ok",false):return lease
 var result:Dictionary=_stage_loss_held(flow,start,record,expected_home_version,lease.handle)
 if result.get("retain_lock",false):return result
 if not LOCK.release_guarded(lease.handle):return {"ok":false,"reason":"checkpoint_lock_release_failed"}
 return result

static func _stage_loss_held(flow:Node,start:Variant,record:Dictionary,expected_home_version:String,handle:Variant)->Dictionary:
 var paths:=[HOME_PATH,ACTIVE_PATH,LOSS_PATH]
 if not LOCK.guarded_covers(handle,paths):return {"ok":false,"reason":"checkpoint_lock_scope_invalid"}
 for path:String in paths:
  if DirAccess.dir_exists_absolute(ATOMIC.lock_path_for(path)):return {"ok":false,"reason":"checkpoint_write_locked","retain_lock":true}
 if FileAccess.file_exists(LOSS_PATH):return {"ok":false,"reason":"pending_changed"}
 if not expected_home_version.begins_with("sha256:") or ATOMIC.file_version(HOME_PATH)!=expected_home_version:return {"ok":false,"reason":"checkpoint_changed"}
 var active_version:=ATOMIC.file_version(ACTIVE_PATH)
 if active_version!=String(start.get("_v4_active_version")) or (active_version!="missing" and not active_version.begins_with("sha256:")):return {"ok":false,"reason":"active_checkpoint_changed"}
 var loaded:Dictionary=STORE.load_checkpoint_bound(HOME_PATH)
 if not loaded.get("ok",false) or loaded.get("candidate",{}).get("version")!=4:return {"ok":false,"reason":"invalid_home_binding"}
 if loaded.payload.get("schema_version")==3:return {"ok":false,"reason":"home3_pending_loss_unsupported"}
 if String(loaded.payload.get("campaign_run_id",""))!=String(start.get("campaign_run_id")):return {"ok":false,"reason":"campaign_run_mismatch"}
 var staged:=record.duplicate(true)
 var active_store=load("res://scripts/meta/campaign_active_checkpoint_store.gd")
 if active_version.begins_with("sha256:"):
  var bootstrap=load("res://scripts/mission/campaign_active_bootstrap_validation.gd")
  var active:Dictionary=active_store._load_v4_solo_prelocked(Callable(bootstrap,"validate_v4"),handle)
  if not active.get("ok",false):return active
  var identity:Dictionary=active.payload.components.identity
  var actual:Dictionary=flow.get("_active_singleplayer_identity")
  for key:String in ["craft_id","job_id","location_id"]:
   if String(identity.get(key,""))!=String(actual.get(key,"")) or String(identity.get(key,"")).is_empty():return {"ok":false,"reason":"active_identity_mismatch"}
  if String(staged.get("job_id",""))!=String(identity.job_id):return {"ok":false,"reason":"active_identity_mismatch"}
  staged["retired_active_sha256"]=active_version.substr(7)
  staged["retired_active_craft_id"]=String(identity.craft_id)
 if not LOCK.guarded_covers(handle,paths) or ATOMIC.file_version(HOME_PATH)!=expected_home_version or ATOMIC.file_version(ACTIVE_PATH)!=active_version or FileAccess.file_exists(LOSS_PATH):return {"ok":false,"reason":"checkpoint_changed"}
 var saved:Dictionary=STORE._save_pending_total_loss_locked(staged,LOSS_PATH,HOME_PATH,expected_home_version.substr(7))
 if not saved.get("ok",false):return saved
 if active_version.begins_with("sha256:"):
  var loss_version:=ATOMIC.file_version(LOSS_PATH)
  if not loss_version.begins_with("sha256:") or not LOCK.guarded_covers(handle,paths) or ATOMIC.file_version(HOME_PATH)!=expected_home_version or ATOMIC.file_version(ACTIVE_PATH)!=active_version:return {"ok":false,"reason":"checkpoint_changed","pending_staged":true}
  var confirmed:Dictionary=STORE.load_pending_total_loss(LOSS_PATH,HOME_PATH)
  var saved_record:Dictionary=confirmed.get("record",{})
  if not confirmed.get("ok",false) or not confirmed.get("matches_checkpoint",false) or saved_record.get("loss_id")!=staged.get("loss_id") or saved_record.get("job_id")!=staged.get("job_id") or saved_record.get("retired_active_sha256")!=staged.get("retired_active_sha256") or saved_record.get("retired_active_craft_id")!=staged.get("retired_active_craft_id") or ATOMIC.file_version(LOSS_PATH)!=loss_version:return {"ok":false,"reason":"pending_changed","pending_staged":true}
  for path:String in paths:
   if DirAccess.dir_exists_absolute(ATOMIC.lock_path_for(path)):return {"ok":false,"reason":"checkpoint_write_locked","retain_lock":true,"pending_staged":true}
  var archived:Dictionary=active_store._archive_checkpoint_locked(active_version.substr(7),ACTIVE_PATH)
  if not archived.get("ok",false):
   archived["pending_staged"]=true
   return archived
  start.set("_v4_active_version","missing")
  saved["active_archive"]=archived
 return saved

## Internal experiment: capture and commit one live surface mission under the
## same registered solo lease. This does not enable a menu or Continue path.
static func save_active_from_live(flow:Node,runtime:Node,expected_home_version:String,expected_active_version:String)->Dictionary:
 var owner:=validate_loss_owner(flow,runtime)
 if not owner.get("ok",false):return owner
 var paths:=[HOME_PATH,ACTIVE_PATH,LOSS_PATH]
 var lease:Dictionary=LOCK.acquire_guarded(paths)
 if not lease.get("ok",false):return lease
 var result:Dictionary=_save_active_held(flow,runtime,expected_home_version,expected_active_version,lease.handle)
 if result.get("retain_lock",false):return result
 if not LOCK.release_guarded(lease.handle):return {"ok":false,"reason":"checkpoint_lock_release_failed"}
 return result

static func _save_active_held(flow:Node,runtime:Node,home_version:String,active_version:String,handle:Variant)->Dictionary:
 var paths:=[HOME_PATH,ACTIVE_PATH,LOSS_PATH]
 if not LOCK.guarded_covers(handle,paths):return {"ok":false,"reason":"checkpoint_lock_scope_invalid"}
 if not home_version.begins_with("sha256:") or ATOMIC.file_version(HOME_PATH)!=home_version:return {"ok":false,"reason":"checkpoint_changed"}
 if FileAccess.file_exists(LOSS_PATH):return {"ok":false,"reason":"pending_total_loss_unapplied"}
 var home:Dictionary=STORE.load_checkpoint_bound(HOME_PATH)
 if not home.get("ok",false) or home.get("candidate",{}).get("version")!=4:return {"ok":false,"reason":"invalid_home_binding"}
 if home.payload.get("schema_version")==3:return {"ok":false,"reason":"home3_active_unsupported"}
 var capture=load("res://scripts/mission/campaign_active_mission_capture.gd")
 var collected:Dictionary=capture.capture_components(flow,runtime)
 if not collected.get("ok",false):return collected
 var normalizer=load("res://scripts/mission/campaign_active_json_normalizer.gd")
 var normalized:Dictionary=normalizer.normalize(collected.components)
 if not normalized.get("ok",false):return normalized
 var payload:Dictionary={"schema":"campaign_active_checkpoint.v4","system_binding":home.payload.system_binding.duplicate(true),"components":normalized.value}
 var wire:Variant=JSON.parse_string(JSON.stringify(payload,"",true,true))
 if not wire is Dictionary:return {"ok":false,"reason":"active_json_roundtrip_failed"}
 var bootstrap=load("res://scripts/mission/campaign_active_bootstrap_validation.gd")
 var domain=load("res://scripts/mission/campaign_active_checkpoint_validation.gd")
 var validate_live:=func(value:Dictionary)->Dictionary:
  if not LOCK.guarded_covers(handle,paths) or ATOMIC.file_version(HOME_PATH)!=home_version or FileAccess.file_exists(LOSS_PATH):return {"ok":false,"reason":"checkpoint_changed"}
  var valid:Dictionary=validate_loss_owner(flow,runtime)
  if not valid.get("ok",false):return valid
  valid=bootstrap.validate_v4(value)
  if not valid.get("ok",false):return valid
  return domain.validate_live({"schema":"campaign_active_checkpoint.v1","components":value.components},flow,runtime)
 return load("res://scripts/meta/campaign_active_checkpoint_store.gd")._save_v4_solo_prelocked(wire,validate_live,Callable(bootstrap,"validate_v4"),active_version,home_version,handle)

static func _valid_loss_record(record:Dictionary,home:Dictionary)->bool:
 if record.has("retired_active_sha256") or record.has("retired_active_craft_id"):
  var digest:Variant=record.get("retired_active_sha256")
  if not digest is String or digest.length()!=64 or not record.get("retired_active_craft_id") is String or String(record.retired_active_craft_id).is_empty():return false
  for letter in digest:
   if not String(letter) in "0123456789abcdef":return false
 var penalty:Variant=record.get("penalty")
 if not penalty is Dictionary:return false
 var fee:Variant=penalty.get("rescue_fee")
 if typeof(fee) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(float(fee)) or float(fee)<0 or float(fee)!=floor(float(fee)):return false
 var delta:Variant=penalty.get("morale_delta")
 if typeof(delta) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(float(delta)) or float(delta)<-1.0 or float(delta)>1.0:return false
 if not penalty.get("wounded") is Array or not penalty.get("morale_unit_ids") is Array:return false
 var ids:Array=[]
 for unit in home.get("roster",[]):ids.append(String(unit.get("unit_id","")))
 var seen:Array=[]
 for wound in penalty.wounded:
  if not wound is Dictionary or not wound.get("unit_id") is String or not ids.has(wound.unit_id) or seen.has(wound.unit_id) or not String(wound.get("severity","")) in ["light","medium","severe"]:return false
  seen.append(wound.unit_id)
 seen.clear()
 for id in penalty.morale_unit_ids:
  if not id is String or not ids.has(id) or seen.has(id):return false
  seen.append(id)
 return true

static func load_candidate()->Dictionary:
 var paths:=[HOME_PATH,ACTIVE_PATH,LOSS_PATH]
 var lease:Dictionary=LOCK.acquire_guarded(paths)
 if not lease.get("ok",false):return lease
 var result:Dictionary=_load_held(lease.handle)
 if result.get("retain_lock",false):return result
 if not LOCK.release_guarded(lease.handle):return {"ok":false,"reason":"checkpoint_lock_release_failed"}
 return result

## Explicit experimental continue must read both original files intact. It
## never runs cleanup or retirement for a companion it cannot interpret.
static func load_home3_active_candidate() -> Dictionary:
 var paths := [HOME_PATH, ACTIVE_PATH, LOSS_PATH]
 var lease := LOCK.acquire_guarded(paths)
 if not lease.get("ok", false): return lease
 var result := _load_home3_active_candidate_held(lease.handle)
 if result.get("retain_lock", false): return result
 if not LOCK.release_guarded(lease.handle): return {"ok":false,"reason":"checkpoint_lock_release_failed"}
 return result

static func _load_home3_active_candidate_held(handle: RefCounted) -> Dictionary:
 var paths := [HOME_PATH, ACTIVE_PATH, LOSS_PATH]
 if not LOCK.guarded_covers(handle, paths): return {"ok":false,"reason":"checkpoint_lock_scope_invalid"}
 var home_version := ATOMIC.file_version(HOME_PATH)
 var active_store: Script = load("res://scripts/meta/campaign_active_checkpoint_store.gd")
 var active: Dictionary = active_store._load_v4_home3_solo_prelocked(handle)
 if not active.get("ok", false): return active
 var home := STORE.load_checkpoint_bound(HOME_PATH)
 if not home.get("ok", false): return home
 if home.payload.get("schema_version") != 3 or home.payload.get("retired_active_checkpoint_sha256") == String(active.written_version).trim_prefix("sha256:"):
  return {"ok":false,"reason":"active_checkpoint_changed"}
 if not LOCK.guarded_covers(handle, paths) or ATOMIC.file_version(HOME_PATH) != home_version or ATOMIC.file_version(ACTIVE_PATH) != active.written_version or ATOMIC.file_version(LOSS_PATH) != "missing":
  return {"ok":false,"reason":"checkpoint_changed"}
 for path: String in paths:
  if DirAccess.dir_exists_absolute(ATOMIC.lock_path_for(path)): return {"ok":false,"reason":"checkpoint_write_locked","retain_lock":true}
 home["active_payload"] = active.payload
 home["active_version"] = active.written_version
 home["written_version"] = home_version
 home["pending_version"] = "missing"
 home["requires_outer_restore"] = true
 return home

static func _load_held(handle:Variant)->Dictionary:
 var paths:=[HOME_PATH,ACTIVE_PATH,LOSS_PATH]
 if not LOCK.guarded_covers(handle,paths):return {"ok":false,"reason":"checkpoint_lock_scope_invalid"}
 for path:String in [HOME_PATH,ACTIVE_PATH,LOSS_PATH]:
  if DirAccess.dir_exists_absolute(ATOMIC.lock_path_for(path)):return {"ok":false,"reason":"checkpoint_write_locked","retain_lock":true}
 var active_version:=ATOMIC.file_version(ACTIVE_PATH)
 if active_version=="unreadable":return {"ok":false,"reason":"active_invalid"}
 var observed:=ATOMIC.file_version(HOME_PATH)
 if not observed.begins_with("sha256:"):return {"ok":false,"reason":"checkpoint_missing"}
 var result:Dictionary=STORE.load_checkpoint_bound(HOME_PATH)
 if not result.get("ok",false):return result
 if not result.get("candidate") is Dictionary or result.candidate.get("version")!=4:return {"ok":false,"reason":"v4_home_required"}
 var loss_version:=ATOMIC.file_version(LOSS_PATH)
 var pending_record:Dictionary={}
 if loss_version=="unreadable":return {"ok":false,"reason":"pending_invalid"}
 if loss_version.begins_with("sha256:"):
  var loss_sha:=loss_version.substr(7)
  if result.payload.get("retired_loss_checkpoint_sha256","")==loss_sha:
   if not LOCK.guarded_covers(handle,paths) or ATOMIC.file_version(HOME_PATH)!=observed or ATOMIC.file_version(LOSS_PATH)!=loss_version:return {"ok":false,"reason":"checkpoint_changed"}
   var cleanup:Dictionary=STORE._clear_pending_total_loss_locked(LOSS_PATH,loss_sha,"")
   if not cleanup.get("ok",false):return cleanup
   loss_version="missing"
  else:
   if result.payload.get("schema_version")==3:return {"ok":false,"reason":"home3_pending_loss_unsupported"}
   var pending:Dictionary=STORE.load_pending_total_loss(LOSS_PATH,HOME_PATH)
   if not pending.get("ok",false) or not pending.get("matches_checkpoint",false) or not _valid_loss_record(pending.get("record",{}),result.payload):return {"ok":false,"reason":"pending_invalid"}
   pending_record=pending.record
 if active_version.begins_with("sha256:") and result.payload.get("retired_active_checkpoint_sha256","")==active_version.substr(7):
  if loss_version!="missing":return {"ok":false,"reason":"active_loss_conflict"}
  if not LOCK.guarded_covers(handle,paths) or ATOMIC.file_version(HOME_PATH)!=observed or ATOMIC.file_version(ACTIVE_PATH)!=active_version or ATOMIC.file_version(LOSS_PATH)!=loss_version:return {"ok":false,"reason":"checkpoint_changed"}
  var retired_store=load("res://scripts/meta/campaign_active_checkpoint_store.gd")
  var retired:Dictionary=retired_store._archive_checkpoint_locked(active_version.substr(7),ACTIVE_PATH)
  if not retired.get("ok",false):return retired
  active_version="missing"
 if active_version.begins_with("sha256:"):
  if result.payload.get("schema_version")==3:return {"ok":false,"reason":"home3_active_unsupported"}
  var active_store=load("res://scripts/meta/campaign_active_checkpoint_store.gd")
  var bootstrap=load("res://scripts/mission/campaign_active_bootstrap_validation.gd")
  if loss_version!="missing" and pending_record.get("retired_active_sha256","")!=active_version.substr(7):return {"ok":false,"reason":"active_loss_conflict"}
  var active:Dictionary=active_store._load_v4_solo_prelocked(Callable(bootstrap,"validate_v4"),handle,loss_version)
  if not active.get("ok",false):return active
  if active.get("written_version")!=active_version:return {"ok":false,"reason":"checkpoint_changed"}
  if loss_version!="missing":
   var identity:Dictionary=active.payload.components.identity
   if pending_record.get("job_id","")!=identity.get("job_id","") or pending_record.get("retired_active_craft_id","")!=identity.get("craft_id",""):return {"ok":false,"reason":"active_loss_conflict"}
   if not LOCK.guarded_covers(handle,paths) or ATOMIC.file_version(HOME_PATH)!=observed or ATOMIC.file_version(ACTIVE_PATH)!=active_version or ATOMIC.file_version(LOSS_PATH)!=loss_version:return {"ok":false,"reason":"checkpoint_changed"}
   var archived:Dictionary=active_store._archive_checkpoint_locked(active_version.substr(7),ACTIVE_PATH)
   if not archived.get("ok",false):return archived
   active_version="missing"
  else:
   result["active_payload"]=active.payload.duplicate(true)
 if not LOCK.guarded_covers(handle,paths) or ATOMIC.file_version(HOME_PATH)!=observed or ATOMIC.file_version(ACTIVE_PATH)!=active_version or ATOMIC.file_version(LOSS_PATH)!=loss_version:return {"ok":false,"reason":"checkpoint_changed"}
 result["active_version"]=active_version
 result["written_version"]=observed
 result["pending_version"]=loss_version
 result["requires_outer_restore"]=true
 return result

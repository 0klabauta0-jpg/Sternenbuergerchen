extends RefCounted
## Candidate/lease binding only. This module never writes or retires files.
## The eventual writer must validate under the same lease immediately before
## atomic publication and keep the lease through companion retirement.
const SLOT=preload("res://scripts/meta/campaign_v4_solo_slot.gd")
const LOCK=preload("res://scripts/meta/campaign_checkpoint_lock.gd")
const PATHS=[SLOT.HOME_PATH,SLOT.ACTIVE_PATH,SLOT.LOSS_PATH]
const START_PATH:="res://scripts/meta/campaign_start_configuration.gd"
const LIMIT:=16
class Prepared extends RefCounted:
	pass
static var _prepared:Dictionary={}

static func prepare_held(flow:Node,runtime:Node,home_version:String,lease:RefCounted)->Dictionary:
	if not LOCK.guarded_covers(lease,PATHS):return {"ok":false,"reason":"checkpoint_lock_scope_invalid"}
	var owner:Dictionary=SLOT.validate_loss_owner(flow,runtime)
	if not owner.get("ok",false):return owner
	var start:RefCounted=flow.get("_campaign_start")
	if start.get_script()==null or start.get_script().resource_path!=START_PATH:return {"ok":false,"reason":"home_owner_mismatch"}
	if String(start.get("_v4_home_version"))!=home_version:return {"ok":false,"reason":"checkpoint_changed"}
	var guard:Dictionary=SLOT._loss_save_guard(flow,start,home_version,lease)
	if not guard.get("ok",false):return _guard_failure(guard,"before")
	var captured:Dictionary=start.prepare_bound_home_systems_write(flow,runtime)
	if not captured.get("ok",false):return captured
	if not is_instance_valid(flow) or not is_instance_valid(runtime) or flow.get("_campaign_start")!=start:
		start.release_bound_home_systems_write(captured.prepared)
		return {"ok":false,"reason":"home_owner_changed"}
	var checked:Dictionary=start.validate_bound_home_systems_write(captured.prepared,flow,runtime)
	if not is_instance_valid(flow) or not is_instance_valid(runtime) or flow.get("_campaign_start")!=start:
		start.release_bound_home_systems_write(captured.prepared)
		return {"ok":false,"reason":"home_owner_changed"}
	var final_guard:Dictionary=SLOT._loss_save_guard(flow,start,home_version,lease)
	if not final_guard.get("ok",false):
		start.release_bound_home_systems_write(captured.prepared)
		return _guard_failure(final_guard,"after")
	if not checked.get("ok",false):
		start.release_bound_home_systems_write(captured.prepared)
		return checked
	if final_guard!=guard or not LOCK.guarded_covers(lease,PATHS) or flow.get("_campaign_start")!=start or String(start.get("_v4_home_version"))!=home_version:
		start.release_bound_home_systems_write(captured.prepared)
		return {"ok":false,"reason":"checkpoint_changed"}
	for key in _prepared.keys():
		var stale:Dictionary=_prepared[key]
		if stale.handle.get_ref()==null:
			var stale_start:Variant=stale.start.get_ref()
			if is_instance_valid(stale_start):stale_start.release_bound_home_systems_write(stale.child)
			_prepared.erase(key)
	if _prepared.size()>=LIMIT:
		start.release_bound_home_systems_write(captured.prepared)
		return {"ok":false,"reason":"home_candidate_capacity"}
	var handle:=Prepared.new()
	_prepared[handle.get_instance_id()]={"handle":weakref(handle),"flow":weakref(flow),"runtime":weakref(runtime),"start":weakref(start),"lease":weakref(lease),"home_version":home_version,"guard":guard.duplicate(true),"child":captured.prepared}
	return {"ok":true,"prepared":handle}

static func validate_held(handle:RefCounted,lease:RefCounted)->Dictionary:
	if handle==null or not _prepared.has(handle.get_instance_id()):return {"ok":false,"reason":"home_candidate_unknown"}
	var saved:Dictionary=_prepared[handle.get_instance_id()]
	if saved.handle.get_ref()!=handle or saved.lease.get_ref()!=lease or not LOCK.guarded_covers(lease,PATHS):return {"ok":false,"reason":"checkpoint_lock_scope_invalid"}
	var flow:Variant=saved.flow.get_ref()
	var runtime:Variant=saved.runtime.get_ref()
	var start:Variant=saved.start.get_ref()
	if not is_instance_valid(flow) or not is_instance_valid(runtime) or not is_instance_valid(start) or start.get_script()==null or start.get_script().resource_path!=START_PATH or flow.get("_campaign_start")!=start or String(start.get("_v4_home_version"))!=saved.home_version:return {"ok":false,"reason":"home_owner_changed"}
	var owner:Dictionary=SLOT.validate_loss_owner(flow,runtime)
	if not owner.get("ok",false):return owner
	var guard:Dictionary=SLOT._loss_save_guard(flow,start,saved.home_version,lease)
	if not guard.get("ok",false):return _guard_failure(guard,"before")
	if guard!=saved.guard:return {"ok":false,"reason":"checkpoint_changed"}
	var checked:Dictionary=start.validate_bound_home_systems_write(saved.child,flow,runtime)
	if not checked.get("ok",false):return checked
	if not is_instance_valid(flow) or not is_instance_valid(runtime) or not is_instance_valid(start) or flow.get("_campaign_start")!=start:return {"ok":false,"reason":"home_owner_changed"}
	var final_guard:Dictionary=SLOT._loss_save_guard(flow,start,saved.home_version,lease)
	if not final_guard.get("ok",false):return _guard_failure(final_guard,"after")
	if final_guard!=saved.guard or not LOCK.guarded_covers(lease,PATHS) or flow.get("_campaign_start")!=start or String(start.get("_v4_home_version"))!=saved.home_version:return {"ok":false,"reason":"checkpoint_changed"}
	return {"ok":true,"payload":checked.payload.duplicate(true),"guard":saved.guard.duplicate(true)}

static func _guard_failure(guard:Dictionary,stage:String)->Dictionary:
	var result:=guard.duplicate(true)
	result["guard_stage"]=stage
	return result

static func release(handle:RefCounted)->bool:
	if handle==null or not _prepared.has(handle.get_instance_id()):return false
	var saved:Dictionary=_prepared[handle.get_instance_id()]
	if saved.handle.get_ref()!=handle:return false
	var start:Variant=saved.start.get_ref()
	if is_instance_valid(start) and not start.release_bound_home_systems_write(saved.child):return false
	_prepared.erase(handle.get_instance_id())
	return true

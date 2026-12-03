extends RefCounted
## Detached preparation only. A future outer transaction must verify that the
## Root still owns these exact owners, bind the file lease and publish atomically.
const CHECK = preload("res://scripts/core/campaign_ship_systems_checkpoint.gd")
const COMBAT_PATH := "res://scripts/core/space_combat_state.gd"
const FLEET_PATH := "res://scripts/core/singleplayer_fleet_travel_state.gd"
const EQUIPMENT_PATH := "res://scripts/core/singleplayer_ship_equipment_state.gd"
const LIMIT := 32

class Prepared extends RefCounted:
	pass

static var _prepared:Dictionary={}

static func _has_script(owner:Variant,path:String)->bool:
	return is_instance_valid(owner) and owner.get_script()!=null and owner.get_script().resource_path==path

static func prepare(combat:RefCounted,fleet:RefCounted,equipment:RefCounted,block:Variant)->Dictionary:
	if not _has_script(combat,COMBAT_PATH) or not _has_script(fleet,FLEET_PATH) or not _has_script(equipment,EQUIPMENT_PATH):return {"ok":false,"reason":"grounded_owner_unavailable"}
	if not fleet.all_grounded():return {"ok":false,"reason":"home_fleet_not_grounded"}
	var fleet_state:Dictionary=fleet.export_checkpoint_state()
	var combat_state:Dictionary=combat.export_bound_systems_stamp()
	var grounded_state:Dictionary=combat.export_grounded_systems_stamp()
	var navigation_state:Dictionary=combat.export_navigation_checkpoint()
	var equipment_state:Dictionary=equipment.export_state()
	if not fleet_state.get("crafts") is Dictionary or not combat_state.get("systems") is Dictionary or not combat_state.get("receipts") is Dictionary or navigation_state.get("schema")!="space_navigation_checkpoint.v1":return {"ok":false,"reason":"grounded_owner_unavailable"}
	var checked:Dictionary=CHECK.validate(block,equipment,fleet_state.crafts.keys())
	if not checked.get("ok",false):return checked
	# No callback or source mutation may have changed an owner during preparation.
	if not fleet.all_grounded() or fleet.export_checkpoint_state()!=fleet_state or combat.export_bound_systems_stamp()!=combat_state or combat.export_grounded_systems_stamp()!=grounded_state or combat.export_navigation_checkpoint()!=navigation_state or equipment.export_state()!=equipment_state:return {"ok":false,"reason":"grounded_candidate_stale"}
	for key in _prepared.keys():
		if _prepared[key].handle.get_ref()==null:_prepared.erase(key)
	if _prepared.size()>=LIMIT:return {"ok":false,"reason":"grounded_candidate_capacity"}
	var handle:=Prepared.new()
	_prepared[handle.get_instance_id()]={"handle":weakref(handle),"combat":weakref(combat),"fleet":weakref(fleet),"equipment":weakref(equipment),"combat_state":combat_state,"grounded_state":grounded_state,"navigation_state":navigation_state,"fleet_state":fleet_state,"equipment_state":equipment_state,"block":block.duplicate(true)}
	return {"ok":true,"prepared":handle}

static func validate(handle:RefCounted)->Dictionary:
	if handle==null or not _prepared.has(handle.get_instance_id()):return {"ok":false,"reason":"grounded_candidate_unknown"}
	var saved:Dictionary=_prepared[handle.get_instance_id()]
	if saved.handle.get_ref()!=handle:return {"ok":false,"reason":"grounded_candidate_unknown"}
	var combat:Variant=saved.combat.get_ref()
	var fleet:Variant=saved.fleet.get_ref()
	var equipment:Variant=saved.equipment.get_ref()
	if not _has_script(combat,COMBAT_PATH) or not _has_script(fleet,FLEET_PATH) or not _has_script(equipment,EQUIPMENT_PATH):return {"ok":false,"reason":"grounded_owner_unavailable"}
	if not fleet.all_grounded() or fleet.export_checkpoint_state()!=saved.fleet_state or combat.export_bound_systems_stamp()!=saved.combat_state or combat.export_grounded_systems_stamp()!=saved.grounded_state or combat.export_navigation_checkpoint()!=saved.navigation_state or equipment.export_state()!=saved.equipment_state:return {"ok":false,"reason":"grounded_candidate_stale"}
	return {"ok":true}

static func read(handle:RefCounted)->Dictionary:
	var checked:=validate(handle)
	if not checked.get("ok",false):return checked
	return {"ok":true,"block":_prepared[handle.get_instance_id()].block.duplicate(true)}

## Verify the identities again at the prospective publication boundary.
## The outer transaction must still prove that Root owns these exact objects.
static func read_for(handle:RefCounted,combat:RefCounted,fleet:RefCounted,equipment:RefCounted)->Dictionary:
	var checked:=validate(handle)
	if not checked.get("ok",false):return checked
	var saved:Dictionary=_prepared[handle.get_instance_id()]
	if saved.combat.get_ref()!=combat or saved.fleet.get_ref()!=fleet or saved.equipment.get_ref()!=equipment:return {"ok":false,"reason":"grounded_owner_changed"}
	return {"ok":true,"block":saved.block.duplicate(true)}

## The outer transaction must call this on success and all abort paths.
static func release(handle:RefCounted)->bool:
	if handle==null or not _prepared.has(handle.get_instance_id()):return false
	if _prepared[handle.get_instance_id()].handle.get_ref()!=handle:return false
	_prepared.erase(handle.get_instance_id())
	return true

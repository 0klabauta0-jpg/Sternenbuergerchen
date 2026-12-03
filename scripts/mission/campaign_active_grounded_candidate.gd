extends RefCounted
## Candidate-only preparation; no save or restore consumes this handle.
## The outer transaction must bind the live Root, file lease and versions,
## independently validate the Active checkpoint, and publish atomically.
const PARTITION = preload("res://scripts/mission/campaign_active_systems_partition.gd")
const CODEC = preload("res://scripts/mission/checkpoint_value_codec.gd")
const COMBAT_PATH := "res://scripts/core/space_combat_state.gd"
const FLEET_PATH := "res://scripts/core/singleplayer_fleet_travel_state.gd"
const EQUIPMENT_PATH := "res://scripts/core/singleplayer_ship_equipment_state.gd"
class Prepared extends RefCounted:
	pass
static var _prepared: Dictionary = {}

static func _has_script(owner: Variant, path: String) -> bool:
	return is_instance_valid(owner) and owner.get_script() != null and owner.get_script().resource_path == path

static func prepare(combat: RefCounted, fleet: RefCounted, equipment: RefCounted, active_id: String, previous_known: Array) -> Dictionary:
	if not _has_script(combat,COMBAT_PATH) or not _has_script(fleet,FLEET_PATH) or not _has_script(equipment,EQUIPMENT_PATH) or fleet.get_system_version()!=4:
		return {"ok":false,"reason":"active_systems_owner_unavailable"}
	var fleet_state: Dictionary = fleet.export_checkpoint_state()
	var bound: Dictionary = combat.export_bound_systems_stamp()
	var grounded: Dictionary = combat.export_grounded_systems_stamp()
	var navigation: Dictionary = combat.export_navigation_checkpoint()
	var equipment_state: Dictionary = equipment.export_state()
	if not fleet_state.get("crafts") is Dictionary or not bound.get("systems") is Dictionary or navigation.get("schema")!="space_navigation_checkpoint.v1":
		return {"ok":false,"reason":"active_systems_owner_unavailable"}
	var ids: Array = fleet_state.crafts.keys()
	if not grounded.is_empty():
		if grounded.size()!=3 or grounded.get("version")!=1 or not grounded.get("ships") is Dictionary or not grounded.get("unknown_craft_ids") is Array:
			return {"ok":false,"reason":"active_systems_partition_invalid"}
		var dormant_seen := {}
		for id in Array(grounded.ships.keys()) + grounded.unknown_craft_ids:
			if not id is String or not ids.has(id) or dormant_seen.has(id) or bound.systems.has(id):
				return {"ok":false,"reason":"active_systems_partition_invalid"}
			dormant_seen[id] = true
	for id in ids:
		if not id is String or id.is_empty(): return {"ok":false,"reason":"active_systems_partition_invalid"}
		var phase := String(fleet.get_craft_snapshot(id).get("phase",""))
		if (id == active_id and phase != "surface") or (id != active_id and phase != "grounded"):
			return {"ok":false,"reason":"active_systems_fleet_phase_mismatch"}
	var exported: Dictionary = combat.export_systems_for_candidate(ids)
	if not exported.get("ok",false): return exported
	var block: Dictionary = exported.block
	for id in bound.systems:
		block.ships.erase(id)
		block.unknown_craft_ids.erase(id)
	var checked: Dictionary = PARTITION.validate(block,bound.systems,equipment,ids,active_id)
	if not checked.get("ok",false): return checked
	checked = PARTITION.validate_known_continuity(previous_known,block,bound.systems)
	if not checked.get("ok",false): return checked
	if fleet.export_checkpoint_state()!=fleet_state or combat.export_bound_systems_stamp()!=bound or combat.export_grounded_systems_stamp()!=grounded or combat.export_navigation_checkpoint()!=navigation or equipment.export_state()!=equipment_state:
		return {"ok":false,"reason":"active_systems_candidate_stale"}
	for key in _prepared.keys():
		if _prepared[key].handle.get_ref()==null: _prepared.erase(key)
	if _prepared.size()>=32: return {"ok":false,"reason":"active_systems_candidate_capacity"}
	var handle := Prepared.new()
	_prepared[handle.get_instance_id()] = {"handle":weakref(handle),"combat":weakref(combat),"fleet":weakref(fleet),"equipment":weakref(equipment),"fleet_state":fleet_state,"bound":bound,"grounded":grounded,"navigation":navigation,"equipment_state":equipment_state,"block":block.duplicate(true)}
	return {"ok":true,"prepared":handle}

static func read_for(handle: RefCounted, combat: RefCounted, fleet: RefCounted, equipment: RefCounted) -> Dictionary:
	if handle==null or not _prepared.has(handle.get_instance_id()): return {"ok":false,"reason":"active_systems_candidate_unknown"}
	var saved: Dictionary = _prepared[handle.get_instance_id()]
	if saved.handle.get_ref()!=handle or saved.combat.get_ref()!=combat or saved.fleet.get_ref()!=fleet or saved.equipment.get_ref()!=equipment:
		return {"ok":false,"reason":"active_systems_owner_changed"}
	if not _has_script(combat,COMBAT_PATH) or not _has_script(fleet,FLEET_PATH) or not _has_script(equipment,EQUIPMENT_PATH) or fleet.export_checkpoint_state()!=saved.fleet_state or combat.export_bound_systems_stamp()!=saved.bound or combat.export_grounded_systems_stamp()!=saved.grounded or combat.export_navigation_checkpoint()!=saved.navigation or equipment.export_state()!=saved.equipment_state:
		return {"ok":false,"reason":"active_systems_candidate_stale"}
	return {"ok":true,"block":saved.block.duplicate(true)}

## The legacy v1 systems block stores only actor-bound values. Return it and
## the separately validated dormant block together, without relaxing the old
## export guard. Caller must still validate active actor/receipt semantics,
## Root and lease, and provide an explicit versioned enclosing format.
static func read_split_for(handle: RefCounted, combat: RefCounted, fleet: RefCounted, equipment: RefCounted) -> Dictionary:
	var dormant := read_for(handle,combat,fleet,equipment)
	if not dormant.get("ok",false): return dormant
	var bound: Dictionary = combat.export_bound_systems_stamp()
	var encoded: Dictionary = CODEC.encode_value(bound)
	if not encoded.get("ok",false): return encoded
	var checked := read_for(handle,combat,fleet,equipment)
	if not checked.get("ok",false): return checked
	return {"ok":true,"dormant":dormant.block,"systems":{"schema":"space_systems_checkpoint.v1","payload":encoded.value}}

static func release(handle: RefCounted) -> bool:
	if handle==null or not _prepared.has(handle.get_instance_id()) or _prepared[handle.get_instance_id()].handle.get_ref()!=handle: return false
	_prepared.erase(handle.get_instance_id())
	return true

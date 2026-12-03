extends RefCounted
## Internal Home3 Active preparation and file publication. Product entry
## remains gated until the same lease can enclose an atomic world restore.
const SLOT = preload("res://scripts/meta/campaign_v4_solo_slot.gd")
const LOCK = preload("res://scripts/meta/campaign_checkpoint_lock.gd")
const ATOMIC = preload("res://scripts/core/atomic_file_writer.gd")
const STORE = preload("res://scripts/meta/campaign_checkpoint_store.gd")
const ACTIVE_STORE = preload("res://scripts/meta/campaign_active_checkpoint_store.gd")
const CHILD = preload("res://scripts/mission/campaign_active_grounded_candidate.gd")
const CODEC = preload("res://scripts/mission/checkpoint_value_codec.gd")
const NORMALIZER = preload("res://scripts/mission/campaign_active_json_normalizer.gd")
const BOOTSTRAP = preload("res://scripts/mission/campaign_active_bootstrap_validation.gd")
const PREFLIGHT = preload("res://scripts/mission/campaign_active_checkpoint_validation.gd")
const PATHS = [SLOT.HOME_PATH,SLOT.ACTIVE_PATH,SLOT.LOSS_PATH]
const START_PATH := "res://scripts/meta/campaign_start_configuration.gd"
class Prepared extends RefCounted:
	pass
static var _prepared: Dictionary = {}

static func _mission_tree_bound(host: Variant, mission: Variant) -> bool:
	if not is_instance_valid(host) or not host is Node or not is_instance_valid(mission) or not mission is Node or not host.is_inside_tree() or not mission.is_inside_tree() or mission.get_parent()!=host or mission.is_queued_for_deletion(): return false
	var ancestor: Node = host
	while ancestor != null:
		if ancestor.is_queued_for_deletion(): return false
		ancestor=ancestor.get_parent()
	return true

static func _guard(flow: Node, runtime: Node, start: RefCounted, lease: RefCounted, versions: Array, identity: Dictionary, mission: Node, host: Node, run_id: String) -> Dictionary:
	if not LOCK.guarded_covers(lease,PATHS): return {"ok":false,"reason":"checkpoint_lock_scope_invalid"}
	if not is_instance_valid(flow) or not is_instance_valid(runtime) or not is_instance_valid(start) or start.get_script()==null or start.get_script().resource_path!=START_PATH or flow.get("_campaign_start")!=start:
		return {"ok":false,"reason":"active_systems_owner_changed"}
	var owner: Dictionary = SLOT.validate_loss_owner(flow,runtime)
	if not owner.get("ok",false): return owner
	if versions.size()!=3 or versions[0]!=String(start.get("_v4_home_version")) or versions[1]!=String(start.get("_v4_active_version")) or versions[2]!=String(start.get("_v4_pending_version")) or not String(versions[0]).begins_with("sha256:") or versions[2]!="missing" or flow.get("_total_loss_penalty_unsaved")==true:
		return {"ok":false,"reason":"checkpoint_changed"}
	if not (versions[1]=="missing" or String(versions[1]).begins_with("sha256:")): return {"ok":false,"reason":"active_checkpoint_changed"}
	if flow.get("_active_singleplayer_identity")!=identity or not identity.get("craft_id") is String or String(identity.craft_id).is_empty() or not identity.get("location_id") is String or String(identity.location_id).is_empty() or run_id.is_empty() or String(start.get("campaign_run_id"))!=run_id: return {"ok":false,"reason":"active_identity_mismatch"}
	if not is_instance_valid(mission) or mission.is_queued_for_deletion() or flow.get("_active_mission")!=mission or mission.get_meta("singleplayer_mission_identity",{})!=identity or not flow.has_method("get_mission_for_craft") or flow.call("get_mission_for_craft",identity.craft_id)!=mission: return {"ok":false,"reason":"active_mission_changed"}
	if not flow.has_method("_get_mission_host"): return {"ok":false,"reason":"active_mission_changed"}
	var actual_host: Variant = flow.call("_get_mission_host")
	if actual_host!=host or not _mission_tree_bound(host,mission): return {"ok":false,"reason":"active_mission_changed"}
	var locations: Array = flow.call("get_location_runtime_snapshot")
	var travel: Variant = runtime.get("_travel")
	if locations.size()!=1 or locations[0].get("location_id")!=identity.location_id or Array(locations[0].get("craft_ids",[]))!=[identity.craft_id] or Dictionary(flow.get("_aircraft_location_by_craft")).get(identity.craft_id)!="mission" or not is_instance_valid(travel): return {"ok":false,"reason":"active_location_changed"}
	var travel_state: Dictionary = travel.get_craft_snapshot(identity.craft_id)
	if travel_state.get("phase")!="surface" or travel_state.get("location_id")!=identity.location_id: return {"ok":false,"reason":"active_location_changed"}
	for i in PATHS.size():
		if DirAccess.dir_exists_absolute(ATOMIC.lock_path_for(PATHS[i])): return {"ok":false,"reason":"checkpoint_write_locked","retain_lock":true}
		if ATOMIC.file_version(PATHS[i])!=versions[i]: return {"ok":false,"reason":"checkpoint_changed"}
	return {"ok":true}

static func prepare_held(flow: Node, runtime: Node, lease: RefCounted) -> Dictionary:
	if not is_instance_valid(flow) or not is_instance_valid(runtime): return {"ok":false,"reason":"active_systems_owner_changed"}
	var start: Variant = flow.get("_campaign_start")
	if not is_instance_valid(start) or not start is RefCounted: return {"ok":false,"reason":"active_systems_owner_changed"}
	var identity: Variant = flow.get("_active_singleplayer_identity")
	if not identity is Dictionary: return {"ok":false,"reason":"active_identity_mismatch"}
	identity = identity.duplicate(true)
	var versions: Array = [String(start.get("_v4_home_version")),String(start.get("_v4_active_version")),String(start.get("_v4_pending_version"))]
	var mission: Variant = flow.get("_active_mission")
	if not mission is Node: return {"ok":false,"reason":"active_mission_changed"}
	if not flow.has_method("_get_mission_host"): return {"ok":false,"reason":"active_mission_changed"}
	var host: Variant = flow.call("_get_mission_host")
	if not host is Node: return {"ok":false,"reason":"active_mission_changed"}
	var run_id: String = String(start.get("campaign_run_id"))
	var checked := _guard(flow,runtime,start,lease,versions,identity,mission,host,run_id)
	if not checked.get("ok",false): return checked
	var home: Dictionary = STORE.load_checkpoint_bound(SLOT.HOME_PATH)
	if not home.get("ok",false) or home.payload.get("schema_version")!=3 or not home.candidate.get("ship_systems") is Dictionary or not home.candidate.ship_systems.get("ships") is Dictionary or String(home.payload.get("campaign_run_id",""))!=String(start.get("campaign_run_id")):
		return {"ok":false,"reason":"invalid_home_binding"}
	checked = _guard(flow,runtime,start,lease,versions,identity,mission,host,run_id)
	if not checked.get("ok",false): return checked
	var root: Node = runtime.get("_simulation")
	var combat: RefCounted = root.get("_space_combat_state")
	var fleet: RefCounted = runtime.get("_travel")
	var equipment: RefCounted = runtime.get("_ship_equipment")
	var child: Dictionary = CHILD.prepare(combat,fleet,equipment,String(identity.craft_id),home.candidate.ship_systems.ships.keys())
	if not child.get("ok",false): return child
	checked = _guard(flow,runtime,start,lease,versions,identity,mission,host,run_id)
	if checked.get("ok",false) and (runtime.get("_simulation")!=root or root.get("_space_combat_state")!=combat or runtime.get("_travel")!=fleet or runtime.get("_ship_equipment")!=equipment): checked={"ok":false,"reason":"active_systems_owner_changed"}
	if checked.get("ok",false): checked=CHILD.read_for(child.prepared,combat,fleet,equipment)
	if checked.get("ok",false): checked=_guard(flow,runtime,start,lease,versions,identity,mission,host,run_id)
	if checked.get("ok",false) and (runtime.get("_simulation")!=root or root.get("_space_combat_state")!=combat or runtime.get("_travel")!=fleet or runtime.get("_ship_equipment")!=equipment): checked={"ok":false,"reason":"active_systems_owner_changed"}
	if not checked.get("ok",false): CHILD.release(child.prepared); return checked
	for key in _prepared.keys():
		if _prepared[key].handle.get_ref()==null: CHILD.release(_prepared[key].child); _prepared.erase(key)
	if _prepared.size()>=16: CHILD.release(child.prepared); return {"ok":false,"reason":"active_systems_candidate_capacity"}
	var handle := Prepared.new()
	_prepared[handle.get_instance_id()]={"handle":weakref(handle),"flow":weakref(flow),"runtime":weakref(runtime),"start":weakref(start),"root":weakref(root),"combat":weakref(combat),"fleet":weakref(fleet),"equipment":weakref(equipment),"lease":weakref(lease),"versions":versions,"identity":identity,"mission":weakref(mission),"host":weakref(host),"run_id":run_id,"child":child.prepared}
	return {"ok":true,"prepared":handle}

static func read_held(handle: RefCounted, lease: RefCounted) -> Dictionary:
	if handle==null or not _prepared.has(handle.get_instance_id()): return {"ok":false,"reason":"active_systems_candidate_unknown"}
	var saved: Dictionary = _prepared[handle.get_instance_id()]
	if saved.handle.get_ref()!=handle or saved.lease.get_ref()!=lease: return {"ok":false,"reason":"checkpoint_lock_scope_invalid"}
	var flow: Variant=saved.flow.get_ref(); var runtime: Variant=saved.runtime.get_ref(); var start: Variant=saved.start.get_ref()
	var mission: Variant=saved.mission.get_ref(); var host: Variant=saved.host.get_ref(); var root: Variant=saved.root.get_ref(); var combat: Variant=saved.combat.get_ref(); var fleet: Variant=saved.fleet.get_ref(); var equipment: Variant=saved.equipment.get_ref()
	if not is_instance_valid(flow) or not is_instance_valid(runtime) or not is_instance_valid(start) or not is_instance_valid(root) or not is_instance_valid(combat) or not is_instance_valid(fleet) or not is_instance_valid(equipment) or not is_instance_valid(mission) or not is_instance_valid(host): return {"ok":false,"reason":"active_systems_owner_changed"}
	var checked := _guard(flow,runtime,start,lease,saved.versions,saved.identity,mission,host,saved.run_id)
	if not checked.get("ok",false): return checked
	if runtime.get("_simulation")!=root or root.get("_space_combat_state")!=combat or runtime.get("_travel")!=fleet or runtime.get("_ship_equipment")!=equipment: return {"ok":false,"reason":"active_systems_owner_changed"}
	checked=CHILD.read_for(saved.child,combat,fleet,equipment)
	if not checked.get("ok",false): return checked
	var final_guard := _guard(flow,runtime,start,lease,saved.versions,saved.identity,mission,host,saved.run_id)
	if not final_guard.get("ok",false): return final_guard
	if runtime.get("_simulation")!=root or root.get("_space_combat_state")!=combat or runtime.get("_travel")!=fleet or runtime.get("_ship_equipment")!=equipment: return {"ok":false,"reason":"active_systems_owner_changed"}
	return checked

## Still preparation only: the caller must validate the Active actor and
## receipts and keep this lease through versioned file publication.
static func read_split_held(handle: RefCounted, lease: RefCounted, expected_flow: Node, expected_runtime: Node) -> Dictionary:
	var before := read_held(handle,lease)
	if not before.get("ok",false): return before
	if handle==null or not _prepared.has(handle.get_instance_id()): return {"ok":false,"reason":"active_systems_candidate_unknown"}
	var saved: Dictionary = _prepared[handle.get_instance_id()]
	if saved.flow.get_ref()!=expected_flow or saved.runtime.get_ref()!=expected_runtime: return {"ok":false,"reason":"active_systems_owner_changed"}
	var combat: Variant=saved.combat.get_ref();var fleet: Variant=saved.fleet.get_ref();var equipment: Variant=saved.equipment.get_ref()
	if not is_instance_valid(combat) or not is_instance_valid(fleet) or not is_instance_valid(equipment): return {"ok":false,"reason":"active_systems_owner_changed"}
	var split: Dictionary = CHILD.read_split_for(saved.child,combat,fleet,equipment)
	if not split.get("ok",false): return split
	var after := read_held(handle,lease)
	if not after.get("ok",false): return after
	if not _prepared.has(handle.get_instance_id()) or saved.flow.get_ref()!=expected_flow or saved.runtime.get_ref()!=expected_runtime: return {"ok":false,"reason":"active_systems_owner_changed"}
	if before.block!=split.dormant or after.block!=split.dormant: return {"ok":false,"reason":"active_systems_candidate_stale"}
	return split

## Build and validate the on-disk representation while the owning mission
## and file versions are pinned. The returned data grants no write permission.
static func prepare_envelope_held(handle: RefCounted, lease: RefCounted, flow: Node, runtime: Node) -> Dictionary:
	var before := read_split_held(handle, lease, flow, runtime)
	if not before.get("ok", false): return before
	var captured: Dictionary = load("res://scripts/mission/campaign_active_mission_capture.gd").capture_components(flow, runtime, handle, lease)
	if not captured.get("ok", false): return captured
	var home: Dictionary = STORE.load_checkpoint_bound(SLOT.HOME_PATH)
	if not home.get("ok", false): return home
	var normalized := NORMALIZER.normalize(captured.components)
	if not normalized.get("ok", false): return normalized
	var components: Dictionary = normalized.value
	var grounded: Dictionary = components.grounded_systems
	components.erase("grounded_systems")
	var payload := {
		"schema": BOOTSTRAP.HOME3_SCHEMA,
		"system_binding": home.payload.system_binding,
		"components": components,
		"grounded_systems": grounded,
	}
	var content := JSON.stringify(payload, "\t", true, true)
	if content.to_utf8_buffer().size() > ACTIVE_STORE.MAX_BYTES:
		return {"ok": false, "reason": "checkpoint_too_large"}
	var wire: Variant = JSON.parse_string(content)
	if not wire is Dictionary or not ACTIVE_STORE._json_payload(wire):
		return {"ok": false, "reason": "active_json_roundtrip_failed"}
	var checked := PREFLIGHT.validate_v4_home3_live(wire, flow, runtime)
	if not checked.get("ok", false): return checked
	var after := read_split_held(handle, lease, flow, runtime)
	if not after.get("ok", false): return after
	var decoded := CODEC.decode_value(wire.grounded_systems.get("payload"))
	if not decoded.get("ok", false) or decoded.value != after.dormant or before.dormant != after.dormant or before.systems != after.systems:
		return {"ok": false, "reason": "active_systems_candidate_stale"}
	if not CODEC.equal_json_values(wire.components.systems, after.systems):
		return {"ok": false, "reason": "active_systems_candidate_stale"}
	return {"ok": true, "payload": wire, "content": content}

## Revalidate any prior save before collecting fresh data. The caller cannot
## supply replacement bytes or a validator that bypasses the owning mission.
static func save_envelope_held(handle: RefCounted, lease: RefCounted, flow: Node, runtime: Node) -> Dictionary:
	var current := read_split_held(handle, lease, flow, runtime)
	if not current.get("ok", false): return current
	var versions: Array = _prepared[handle.get_instance_id()].versions
	var home_version: String = versions[0]
	var expected_version: String = versions[1]
	if expected_version != "missing":
		var prior := ACTIVE_STORE._load_v4_home3_solo_prelocked(lease)
		if not prior.get("ok", false):
			if prior.get("retain_lock", false): return prior
			return {"ok": false, "reason": "previous_checkpoint_invalid"}
		if prior.written_version != expected_version:
			return {"ok": false, "reason": "active_checkpoint_changed"}
		var validated := PREFLIGHT.validate_v4_home3_live(prior.payload, flow, runtime)
		if not validated.get("ok", false):
			return {"ok": false, "reason": "previous_checkpoint_invalid"}
	var prepared := prepare_envelope_held(handle, lease, flow, runtime)
	if not prepared.get("ok", false): return prepared
	var validator := Callable(BOOTSTRAP, "validate_v4_home3")
	var written_version := ATOMIC.bytes_version(String(prepared.content).to_utf8_buffer())
	var saved := ACTIVE_STORE._write_checkpoint_locked(prepared.content, SLOT.ACTIVE_PATH, validator, expected_version, lease, home_version, false)
	var observed_version := ATOMIC.file_version(SLOT.ACTIVE_PATH)
	if not saved.get("ok", false):
		# A failed lock cleanup can follow a successful native replacement.
		if saved.get("reason") == "checkpoint_replace_failed" and observed_version == written_version and expected_version != written_version:
			saved["active_saved"] = true
		return saved
	if not LOCK.guarded_covers(lease, PATHS) or ATOMIC.file_version(SLOT.HOME_PATH) != home_version or observed_version != written_version or ATOMIC.file_version(SLOT.LOSS_PATH) != "missing":
		return {"ok": false, "reason": "checkpoint_changed", "active_saved": true}
	return {"ok": true, "written_version": written_version}

static func release(handle: RefCounted) -> bool:
	if handle==null or not _prepared.has(handle.get_instance_id()) or _prepared[handle.get_instance_id()].handle.get_ref()!=handle: return false
	var saved: Dictionary=_prepared[handle.get_instance_id()]
	if not CHILD.release(saved.child): return false
	_prepared.erase(handle.get_instance_id())
	return true

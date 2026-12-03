extends "res://scripts/tests/review_v4_real_route_probe.gd"
## Regular new campaign, actual Home3 save, ordinary flight and landing.
## Lease checks are read-only; the existing Active/Loss product gates remain.
const ACTIVE_TX=preload("res://scripts/mission/campaign_v4_active_grounded_transaction.gd")
const ACTIVE_SLOT=preload("res://scripts/meta/campaign_v4_solo_slot.gd")
const ACTIVE_LOCK=preload("res://scripts/meta/campaign_checkpoint_lock.gd")
const ACTIVE_ATOMIC=preload("res://scripts/core/atomic_file_writer.gd")
const ACTIVE_PATHS=[ACTIVE_SLOT.HOME_PATH,ACTIVE_SLOT.ACTIVE_PATH,ACTIVE_SLOT.LOSS_PATH]
const INTRO_PATHS=["user://campaigns/introduction/checkpoint_v1.json","user://campaigns/introduction/active_checkpoint_v1.json","user://campaigns/introduction/pending_total_loss_v1.json"]
var intro_before: Array = []

func _prepare_initial_base() -> bool:
	if not await super._prepare_initial_base(): return false
	for path: String in INTRO_PATHS: intro_before.append(ACTIVE_ATOMIC.file_version(path))
	var result: Dictionary = _flow.get("_campaign_start").save_home_checkpoint(_flow,_runtime,true)
	return _check(result.get("ok",false) and int(ACTIVE_SLOT.load_candidate().get("payload",{}).get("schema_version",0))==3,"ordinary V4 home save writes Home3 before mission (%s)"%String(result.get("reason","")))

func _launch_and_land(scenario_id:String,map_path:String)->bool:
	if not await super._launch_and_land(scenario_id,map_path): return false
	var before: Array=[]
	for path: String in ACTIVE_PATHS: before.append(ACTIVE_ATOMIC.file_version(path))
	var lease:Dictionary=ACTIVE_LOCK.acquire_guarded(ACTIVE_PATHS)
	if not _check(lease.get("ok",false),"actual V4 three-file lease acquired"): return false
	var result:Dictionary=ACTIVE_TX.prepare_held(_flow,_runtime,lease.handle)
	var capture=load("res://scripts/mission/campaign_active_mission_capture.gd")
	var components:Dictionary={}
	var deadline:=Time.get_ticks_msec()+30000
	while result.get("ok",false):
		components=capture.capture_components(_flow,_runtime,result.prepared,lease.handle)
		if components.get("ok",false) or String(components.get("reason","")) not in ["checkpoint_pending_work","checkpoint_clock_unsynced","checkpoint_pending_setup","mission_lifecycle_busy","mission_movement_pending","transport_transition_pending"] or Time.get_ticks_msec()>=deadline: break
		var child_released:=ACTIVE_TX.release(result.prepared)
		var lease_released:=ACTIVE_LOCK.release_guarded(lease.handle)
		if not child_released or not lease_released:
			_check(false,"temporary capture retry releases owner handle and lease");return false
		await create_timer(0.15).timeout
		lease=ACTIVE_LOCK.acquire_guarded(ACTIVE_PATHS)
		if not lease.get("ok",false):_check(false,"capture retry reacquires lease");return false
		result=ACTIVE_TX.prepare_held(_flow,_runtime,lease.handle)
	_check(result.get("ok",false),"real surface mission prepares Home3 systems under lease (%s)"%str(result))
	if result.get("ok",false):
		var handle:RefCounted=result.prepared
		var checked:Dictionary=ACTIVE_TX.read_held(handle,lease.handle)
		_check(checked.get("ok",false),"real active owner candidate and lease revalidate (%s)"%str(checked))
		var split:Dictionary=ACTIVE_TX.read_split_held(handle,lease.handle,_flow,_runtime)
		_check(split.get("ok",false) and split.get("systems",{}).get("schema")=="space_systems_checkpoint.v1" and split.get("dormant",{}).get("unknown_craft_ids",[]).has(_craft_id),"real active lease provides separate bound and dormant blocks")
		var foreign_flow:Node=load("res://scripts/meta/meta_layer_flow.gd").new()
		var foreign_runtime:Node=load("res://scripts/meta/singleplayer_runtime_adapter.gd").new()
		_check(not ACTIVE_TX.read_split_held(handle,lease.handle,foreign_flow,_runtime).get("ok",false) and not ACTIVE_TX.read_split_held(handle,lease.handle,_flow,foreign_runtime).get("ok",false),"split handle rejects foreign capture flow and runtime")
		foreign_flow.free();foreign_runtime.free()
		var encoded:Dictionary=components.get("components",{}).get("grounded_systems",{})
		var decoded:Dictionary=preload("res://scripts/mission/checkpoint_value_codec.gd").decode_value(encoded.get("payload"))
		_check(components.get("ok",false) and encoded.get("schema")=="campaign_active_grounded_systems.v1" and decoded.get("ok",false) and decoded.value==split.dormant,"real mission captures split Home3 components under lease (%s)"%String(components.get("reason","")))
		_check_active_envelope(handle,lease.handle,split)
		_check(not capture.capture_components(_flow,_runtime,handle,RefCounted.new()).get("ok",false),"foreign lease cannot authorize mission capture")
		_check(not ACTIVE_TX.read_held(handle,RefCounted.new()).get("ok",false),"foreign lease cannot read candidate")
		# Synchronous owner-tampering fixtures after the real landing; the
		# original objects and identifiers are restored before gameplay resumes.
		var original_mission:Node=_flow.get("_active_mission")
		var impostor:=Node.new();impostor.set_meta("singleplayer_mission_identity",original_mission.get_meta("singleplayer_mission_identity"))
		_flow.set("_active_mission",impostor)
		_check(not ACTIVE_TX.read_held(handle,lease.handle).get("ok",false),"same-identity foreign mission instance rejected")
		_flow.set("_active_mission",original_mission);impostor.free()
		var mission_host:Node=original_mission.get_parent()
		var detached:=Node.new()
		_check(ACTIVE_TX._mission_tree_bound(mission_host,original_mission) and not ACTIVE_TX._mission_tree_bound(mission_host,detached) and not ACTIVE_TX._mission_tree_bound(_flow,original_mission),"tree guard rejects detached mission and wrong host fixtures")
		detached.free()
		var disposable_host:=Node.new();var disposable_mission:=Node.new()
		root.add_child(disposable_host);disposable_host.add_child(disposable_mission)
		_check(ACTIVE_TX._mission_tree_bound(disposable_host,disposable_mission),"temporary host fixture starts live")
		disposable_host.queue_free()
		_check(not ACTIVE_TX._mission_tree_bound(disposable_host,disposable_mission),"queued host rejects its still-live mission")
		var disposable_parent:=Node.new();var nested_host:=Node.new();var nested_mission:=Node.new()
		root.add_child(disposable_parent);disposable_parent.add_child(nested_host);nested_host.add_child(nested_mission)
		disposable_parent.queue_free()
		_check(not ACTIVE_TX._mission_tree_bound(nested_host,nested_mission),"queued host ancestor rejects its still-live mission")
		var owner:RefCounted=_flow.get("_campaign_start")
		var saved_run:String=owner.get("campaign_run_id")
		owner.set("campaign_run_id",saved_run+"-foreign")
		_check(not ACTIVE_TX.read_held(handle,lease.handle).get("ok",false),"changed campaign run identity rejected")
		owner.set("campaign_run_id",saved_run)
		var simulation:Node=_runtime.get("_simulation")
		var original_combat:RefCounted=simulation.get("_space_combat_state")
		simulation.set("_space_combat_state",load("res://scripts/core/space_combat_state.gd").new())
		_check(not ACTIVE_TX.read_held(handle,lease.handle).get("ok",false),"foreign combat owner rejected under actual lease")
		simulation.set("_space_combat_state",original_combat)
		# Controlled foreign-file and lock fixtures, only in this fresh profile.
		_check(before[1]=="missing","fresh profile has no previous active checkpoint")
		if before[1]=="missing":
			var foreign:=FileAccess.open(ACTIVE_SLOT.ACTIVE_PATH,FileAccess.WRITE)
			_check(foreign!=null,"foreign active fixture created")
			if foreign!=null:
				foreign.store_string("foreign-active-test");foreign.close()
				_check(not ACTIVE_TX.read_held(handle,lease.handle).get("ok",false),"unexpected active file invalidates candidate")
				_check(DirAccess.remove_absolute(ProjectSettings.globalize_path(ACTIVE_SLOT.ACTIVE_PATH))==OK,"own foreign-file fixture removed")
		var lock_path:=ACTIVE_ATOMIC.lock_path_for(ACTIVE_SLOT.ACTIVE_PATH)
		if not DirAccess.dir_exists_absolute(lock_path):
			var made:=DirAccess.make_dir_absolute(lock_path)
			_check(made==OK,"atomic-lock fixture created")
			if made==OK:
				var locked:Dictionary=ACTIVE_TX.read_held(handle,lease.handle)
				_check(locked.get("reason","")=="checkpoint_write_locked" and locked.get("retain_lock",false),"new atomic lock preserves retain-lock failure")
				_check(DirAccess.remove_absolute(lock_path)==OK,"own atomic-lock fixture removed")
		else: _check(false,"atomic-lock fixture path starts clear")
		_check(ACTIVE_TX.read_held(handle,lease.handle).get("ok",false),"candidate remains valid after controlled fixtures are removed")
		_check(ACTIVE_TX.release(handle) and not ACTIVE_TX.read_held(handle,lease.handle).get("ok",false),"candidate release invalidates later reads")
	var stale:Dictionary=ACTIVE_TX.prepare_held(_flow,_runtime,lease.handle)
	_check(stale.get("ok",false),"second candidate prepares before lease release")
	_check(ACTIVE_LOCK.release_guarded(lease.handle),"real V4 three-file lease released")
	if stale.get("ok",false):
		_check(not ACTIVE_TX.read_held(stale.prepared,lease.handle).get("ok",false),"released lease cannot authorize prepared candidate")
		_check(ACTIVE_TX.release(stale.prepared),"candidate releases after lease expiry")
	var after:Array=[]
	for path:String in ACTIVE_PATHS: after.append(ACTIVE_ATOMIC.file_version(path))
	_check(after==before,"read-only preparation leaves Home Active and Loss unchanged")
	var intro_after:Array=[]
	for path:String in INTRO_PATHS: intro_after.append(ACTIVE_ATOMIC.file_version(path))
	_check(intro_after==intro_before,"Introduction files remain unchanged")
	return false

func _check_active_envelope(handle: RefCounted, lease: RefCounted, split: Dictionary) -> void:
	var tx: Script = ACTIVE_TX
	var methods := tx.get_script_method_list()
	if not _check(methods.any(func(method): return method.name == "prepare_envelope_held"), "versioned Active candidate is available"):
		return
	var candidate: Dictionary = tx.call("prepare_envelope_held",handle,lease,_flow,_runtime)
	if not _check(candidate.get("ok",false),"real Home3 capture passes envelope, world, receipt and scene preflight (%s)"%String(candidate.get("reason",""))):
		return
	var payload: Dictionary = candidate.payload
	var bootstrap: Script = load("res://scripts/mission/campaign_active_bootstrap_validation.gd")
	var validation: Script = load("res://scripts/mission/campaign_active_checkpoint_validation.gd")
	_check(payload.get("schema")=="campaign_active_checkpoint.v4_home3.v1" and payload.size()==4 and not payload.components.has("grounded_systems"),"new envelope separates grounded systems from the legacy component schema")
	var parsed: Variant = JSON.parse_string(JSON.stringify(payload,"",true,true))
	if not _check(parsed is Dictionary,"Home3 Active payload survives JSON round trip"):
		return
	var checked: Dictionary = bootstrap.call("validate_v4_home3",parsed)
	_check(checked.get("ok",false) and checked.get("grounded_systems")==split.dormant,"Home3 bootstrap restores the unchanged typed system block")
	_check(not bootstrap.validate(parsed).get("ok",false) and not bootstrap.validate_v4(parsed).get("ok",false),"legacy and V4 readers reject the Home3 Active envelope")
	var store: Script = load("res://scripts/meta/campaign_active_checkpoint_store.gd")
	var legacy_validator := Callable(bootstrap,"validate_v4")
	var rejected: Dictionary = store._save_v4_solo_prelocked(parsed,legacy_validator,legacy_validator,"missing",ACTIVE_ATOMIC.file_version(ACTIVE_SLOT.HOME_PATH),lease)
	_check(rejected.get("reason","")=="invalid_active_checkpoint" and not FileAccess.file_exists(ACTIVE_SLOT.ACTIVE_PATH),"legacy V4 writer cannot write the new envelope even under a valid lease")
	_check(not tx.call("prepare_envelope_held",handle,RefCounted.new(),_flow,_runtime).get("ok",false),"foreign lease cannot prepare the Home3 Active envelope")
	var invalid: Dictionary = parsed.duplicate(true)
	invalid.erase("grounded_systems")
	_check(not bootstrap.call("validate_v4_home3",invalid).get("ok",false),"Home3 Active envelope requires a grounded systems block")
	invalid = parsed.duplicate(true)
	invalid.components.home_sha256 = String("0").repeat(64)
	_check(not bootstrap.call("validate_v4_home3",invalid).get("ok",false),"Home3 Active envelope rejects a foreign Home hash")
	invalid = parsed.duplicate(true)
	invalid.components.identity.craft_id = 12.0
	_check(bootstrap.call("validate_v4_home3",invalid).get("reason","")=="invalid_active_identity","Home3 Active envelope rejects a non-string craft identity")
	invalid = parsed.duplicate(true)
	invalid.components.active_ids.append(19.0)
	_check(bootstrap.call("validate_v4_home3",invalid).get("reason","")=="active_roster_changed","Home3 Active envelope rejects a non-string crew identity")
	invalid = parsed.duplicate(true)
	invalid.erase("grounded_systems")
	invalid.schema = "campaign_active_checkpoint.v4"
	_check(bootstrap.validate_v4(invalid).get("reason","")=="active_home_schema_mismatch","legacy envelope cannot omit the systems block for Home3")
	invalid = parsed.duplicate(true)
	invalid.grounded_systems.payload[1]["unknown_craft_ids"] = ["array", [["string", "foreign_craft"]]]
	_check(not validation.call("validate_v4_home3_live",invalid,_flow,_runtime).get("ok",false),"prepared world rejects a grounded systems block for a foreign craft")

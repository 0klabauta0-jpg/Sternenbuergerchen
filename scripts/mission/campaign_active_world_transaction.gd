extends RefCounted
## Prepared cross-owner world and mission transaction. All owners validate
## immediately before the synchronous publication tail.
const WORLD = preload("res://scripts/mission/campaign_active_restore_preflight.gd")
const SCENE = preload("res://scripts/mission/campaign_active_scene_preflight.gd")
const RECEIPTS = preload("res://scripts/mission/root_receipt_checkpoint.gd")
const ORBIT = preload("res://scripts/mission/orbit_intent_checkpoint.gd")
const HOME = preload("res://scripts/meta/campaign_checkpoint_store.gd")
const ACTIVE = preload("res://scripts/meta/campaign_active_checkpoint_store.gd")
const ATOMIC = preload("res://scripts/core/atomic_file_writer.gd")
const LOCK = preload("res://scripts/meta/campaign_checkpoint_lock.gd")
const DORMANT = preload("res://scripts/mission/campaign_active_dormant_restore.gd")
const CAMPAIGN_START_PATH := "res://scripts/meta/campaign_start_configuration.gd"
const ROUTE_BOUND_OWNERS := ["fleet","campaign","supply","onboarding","equipment","market","space","wing","receipt_candidate","orbit_candidate"]
class PreparedRouteSeal extends RefCounted:
	pass
static var _route_seals:Dictionary={}

static func prepare(data: Dictionary, adapter: Node, scene: Node) -> Dictionary:
	return _prepare(data, adapter, scene)

static func _prepare(data: Dictionary, adapter: Node, scene: Node, home3: Dictionary = {}) -> Dictionary:
	for id in _route_seals.keys():
		if _route_seals[id].handle.get_ref()==null: _route_seals.erase(id)
	if _route_seals.size()>=32: return _bad("active_route_seal_capacity")
	if not is_instance_valid(adapter): return _bad("campaign_unavailable")
	var root: Node = adapter.get("_simulation")
	if not is_instance_valid(root): return _bad("campaign_unavailable")
	var adapter_stamp := _stamp_adapter(adapter)
	if adapter_stamp.is_empty(): return _bad("campaign_unavailable")
	var home3_seal: Dictionary = {}
	if not home3.is_empty():
		var live_combat: RefCounted = root.get("_space_combat_state")
		if not is_instance_valid(live_combat): return _bad("active_systems_owner_changed")
		home3_seal = {"live_combat":weakref(live_combat),"live_bound":live_combat.export_bound_systems_stamp(),"live_grounded":live_combat.export_grounded_systems_stamp()}
	var world: Dictionary = WORLD.prepare(data,adapter,root)
	if not world.get("ok",false): return world
	if not home3.is_empty():
		var result := DORMANT.prepare(world.space, world.fleet, world.equipment, data.identity.craft_id, home3.previous_known_craft_ids, home3.grounded_systems)
		if not result.get("ok", false): return result
		var installed: Dictionary = world.space._install_active_dormant_candidate(result.prepared, world.fleet, world.equipment)
		if not DORMANT.release(result.prepared): return _bad("active_systems_candidate_stale")
		if not installed.get("ok", false): return installed
		home3_seal["bound"] = world.space.export_bound_systems_stamp()
		home3_seal["grounded"] = world.space.export_grounded_systems_stamp()
	var mission: Dictionary = SCENE.prepare(scene,data,adapter)
	if not mission.get("ok",false): return mission
	var prepared := {"ok":true,"adapter":adapter,"root":root,"adapter_stamp":adapter_stamp,"data_sha256":JSON.stringify(data,"",true,true).sha256_text(),"world":world,"scene":mission,"campaign":world.campaign.export_state(),"supply":world.supply.export_state(),"onboarding":world.onboarding.export_state(),"equipment":world.equipment.export_state(),"market":world.market.export_state(),"wings":world.wing.export_checkpoint_state(),"systems":world.space.export_systems_checkpoint()}
	var seal:=PreparedRouteSeal.new()
	var refs:Dictionary={}
	for key in ROUTE_BOUND_OWNERS: refs[key]=weakref(world[key])
	var flow:Node=adapter.get("_flow")
	var start:Variant=flow.get("_campaign_start") if is_instance_valid(flow) else null
	_route_seals[seal.get_instance_id()]={"handle":weakref(seal),"adapter":weakref(adapter),"root":weakref(root),"scene":weakref(scene),"flow":weakref(flow) if is_instance_valid(flow) else null,"start":weakref(start) if is_instance_valid(start) else null,"owners":refs,"identity":data.identity.duplicate(true),"route":world.route_bindings.duplicate(true),"data_sha256":prepared.data_sha256}
	_route_seals[seal.get_instance_id()]["home3"] = home3_seal
	prepared["route_seal"]=seal
	var checked := validate(prepared)
	if not checked.get("ok",false): _route_seals.erase(seal.get_instance_id())
	return prepared if checked.get("ok",false) else checked

static func _route_seal_valid(candidate:Dictionary)->bool:
	var seal:Variant=candidate.get("route_seal")
	if not seal is PreparedRouteSeal or not _route_seals.has(seal.get_instance_id()): return false
	var record:Dictionary=_route_seals[seal.get_instance_id()]
	if record.handle.get_ref()!=seal: return false
	var adapter:Variant=candidate.get("adapter")
	var root:Variant=candidate.get("root")
	var scene_data:Variant=candidate.get("scene")
	var world:Variant=candidate.get("world")
	if not is_instance_valid(adapter) or not is_instance_valid(root) or not scene_data is Dictionary or not world is Dictionary: return false
	var scene:Variant=scene_data.get("scene")
	if not is_instance_valid(scene) or record.adapter.get_ref()!=adapter or record.root.get_ref()!=root or record.scene.get_ref()!=scene or candidate.get("data_sha256")!=record.data_sha256: return false
	if record.flow==null or not is_instance_valid(record.flow.get_ref()) or adapter.get("_flow")!=record.flow.get_ref(): return false
	if record.start==null or not is_instance_valid(record.start.get_ref()) or record.start.get_ref()!=record.flow.get_ref().get("_campaign_start"): return false
	if scene.get_meta("singleplayer_mission_identity",{})!=record.identity or world.get("route_bindings")!=record.route: return false
	for key in ROUTE_BOUND_OWNERS:
		if not world.has(key) or not is_instance_valid(world[key]) or record.owners[key].get_ref()!=world[key]: return false
	return true

static func validate(candidate: Dictionary) -> Dictionary:
	var adapter: Node = candidate.get("adapter")
	var root: Node = candidate.get("root")
	if not is_instance_valid(adapter) or not is_instance_valid(root) or adapter.get("_simulation") != root or candidate.get("adapter_stamp") != _stamp_adapter(adapter): return _bad("campaign_candidate_stale")
	if not _route_seal_valid(candidate): return _bad("active_route_binding_changed")
	var world: Dictionary = candidate.get("world",{})
	if world.is_empty() or world.campaign.export_state()!=candidate.campaign or world.supply.export_state()!=candidate.supply or world.onboarding.export_state()!=candidate.onboarding or world.equipment.export_state()!=candidate.equipment or world.market.export_state()!=candidate.market or world.wing.export_checkpoint_state()!=candidate.wings or world.space.export_systems_checkpoint()!=candidate.systems: return _bad("campaign_candidate_stale")
	var checked := _validate_home3_systems(candidate)
	if not checked.get("ok", false): return checked
	checked = ORBIT.validate(adapter,world.orbit_candidate,world.orbit_bindings)
	if not checked.get("ok",false): return checked
	checked = RECEIPTS.validate_prebinding(root,world.receipt_candidate,world.bindings)
	if not checked.get("ok",false): return checked
	checked = world.space.validate_navigation_checkpoint_candidate(world.navigation,world.control_bindings)
	if not checked.get("ok",false): return checked
	return SCENE.validate(candidate.scene)

static func _validate_home3_systems(candidate: Dictionary) -> Dictionary:
	var home3: Dictionary = _route_seals[candidate.route_seal.get_instance_id()].home3
	if home3.is_empty(): return {"ok": true}
	var live_combat: RefCounted = candidate.root.get("_space_combat_state")
	if not is_instance_valid(live_combat) or live_combat != home3.live_combat.get_ref() or live_combat.export_bound_systems_stamp() != home3.live_bound or live_combat.export_grounded_systems_stamp() != home3.live_grounded:
		return _bad("active_systems_owner_changed")
	var prepared_combat: RefCounted = candidate.world.space
	if prepared_combat.export_bound_systems_stamp() != home3.bound or prepared_combat.export_grounded_systems_stamp() != home3.grounded:
		return _bad("active_systems_candidate_stale")
	return {"ok": true}

## The explicit Home3 path prepares and publishes under one synchronous
## file lease after the existing hidden scene has finished initializing.
static func restore_home3(data: Dictionary, adapter: Node, scene: Node) -> Dictionary:
	if not is_instance_valid(adapter): return _bad("campaign_unavailable")
	var flow: Node = adapter.get("_flow")
	var start: Variant = flow.get("_campaign_start") if is_instance_valid(flow) else null
	if not is_instance_valid(start) or not start.has_method("is_home3_active_restore") or not start.is_home3_active_restore(): return _bad("active_restore_owner_changed")
	var slot = load("res://scripts/meta/campaign_v4_solo_slot.gd")
	var paths := [slot.HOME_PATH, slot.ACTIVE_PATH, slot.LOSS_PATH]
	var lease := LOCK.acquire_guarded(paths)
	if not lease.get("ok", false): return lease
	var checked := _validate_restore_guard(start, data, lease.handle, adapter)
	if checked.get("ok", false):
		var prepared := _prepare(data, adapter, scene, checked)
		checked = _commit_while_locked(prepared, data, start, lease.handle) if prepared.get("ok", false) else prepared
	return _release_restore(checked, lease.handle, paths)

# The caller holds the scene frozen and has installed it under the hidden
# mission host. The caller must have completed all bootstrap checks.
static func commit(candidate: Dictionary, data: Dictionary) -> Dictionary:
	var adapter: Variant = candidate.get("adapter")
	if not is_instance_valid(adapter): return _bad("campaign_unavailable")
	var flow: Variant = adapter.get("_flow")
	if not is_instance_valid(flow): return _bad("campaign_unavailable")
	var start: Variant = flow.get("_campaign_start")
	var v4: bool = is_instance_valid(start) and start.get_script()!=null and start.get_script().resource_path==CAMPAIGN_START_PATH and start.has_method("is_experimental_v4_solo") and start.is_experimental_v4_solo()
	var slot = load("res://scripts/meta/campaign_v4_solo_slot.gd") if v4 else null
	var paths: Array = [slot.HOME_PATH,slot.ACTIVE_PATH,slot.LOSS_PATH] if v4 else [HOME.DEFAULT_PATH,ACTIVE.DEFAULT_PATH,HOME.PENDING_TOTAL_LOSS_PATH]
	var lease: Dictionary = LOCK.acquire_guarded(paths)
	if not lease.get("ok",false): return lease
	var checked := _validate_restore_guard(start,data,lease.handle,adapter)
	var result := _commit_while_locked(candidate,data,start,lease.handle) if checked.get("ok",false) else checked
	return _release_restore(result, lease.handle, paths if v4 else [])

static func _release_restore(result: Dictionary, handle: RefCounted, paths: Array) -> Dictionary:
	for path: String in paths:
		if DirAccess.dir_exists_absolute(ATOMIC.lock_path_for(path)):
			return {"ok":false,"reason":"checkpoint_write_locked","retain_lock":true,"publication_may_have_occurred":bool(result.get("ok",false)) or bool(result.get("publication_may_have_occurred",false))}
	if result.get("retain_lock", false): return result
	if not LOCK.release_guarded(handle):
		return {"ok":false,"reason":"checkpoint_lock_release_failed","publication_may_have_occurred":true}
	return result

## The start owner recorded these versions while loading the actual checkpoint.
## This check does not authorize a team or perform V2 validation.
static func _validate_restore_guard(start: Variant, data: Dictionary, handle: Variant, adapter: Variant = null) -> Dictionary:
	var v4: bool = is_instance_valid(start) and start.get_script()!=null and start.get_script().resource_path==CAMPAIGN_START_PATH and start.has_method("is_experimental_v4_solo") and start.is_experimental_v4_solo()
	var slot = load("res://scripts/meta/campaign_v4_solo_slot.gd") if v4 else null
	var paths: Array = [slot.HOME_PATH,slot.ACTIVE_PATH,slot.LOSS_PATH] if v4 else [HOME.DEFAULT_PATH,ACTIVE.DEFAULT_PATH,HOME.PENDING_TOTAL_LOSS_PATH]
	if not LOCK.guarded_covers(handle,paths): return _bad("checkpoint_lock_scope_invalid")
	if not is_instance_valid(start) or start.get_script()==null or start.get_script().resource_path!=CAMPAIGN_START_PATH or not start.get("active_restore_in_progress") or start.get("active_pending")!=data: return _bad("active_restore_owner_changed")
	if v4:
		if not is_instance_valid(adapter): return _bad("active_restore_owner_changed")
		var flow: Variant = adapter.get("_flow")
		if not is_instance_valid(flow) or flow.get("_campaign_start")!=start or not slot.validate_loss_owner(flow,adapter).get("ok",false): return _bad("active_restore_owner_changed")
	var observed: Array = [start.get("_v4_home_version"),start.get("_v4_active_version"),start.get("_v4_pending_version")] if v4 else [start.get("_home_checkpoint_version"),start.get("_active_checkpoint_version"),start.get("_pending_total_loss_version")]
	for i in paths.size():
		if not observed[i] is String or observed[i]=="unreadable" or (i<2 and not String(observed[i]).begins_with("sha256:")) or ATOMIC.file_version(paths[i])!=observed[i] or DirAccess.dir_exists_absolute(ATOMIC.lock_path_for(paths[i])): return _bad("active_restore_checkpoint_changed")
	if v4 and observed[2]!="missing": return _bad("active_restore_checkpoint_changed")
	if v4 and start.is_home3_active_restore():
		var loaded: Dictionary = slot._load_home3_active_candidate_held(handle)
		if not loaded.get("ok", false): return loaded
		if loaded.written_version != observed[0] or loaded.active_version != observed[1] or loaded.active_payload.components != data or loaded.active_payload.system_binding != start.get("_v4_active_binding"):
			return _bad("active_restore_checkpoint_changed")
		if loaded.active_payload.components.get("campaign_run_id") != start.get("campaign_run_id"):
			return _bad("active_restore_owner_changed")
		return load("res://scripts/mission/campaign_active_bootstrap_validation.gd").validate_v4_home3(loaded.active_payload)
	var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string(paths[1]))
	if not saved is Dictionary or saved.get("components")!=data: return _bad("active_restore_checkpoint_changed")
	if v4:
		if saved.get("schema")!="campaign_active_checkpoint.v4" or saved.get("system_binding")!=start.get("_v4_active_binding") or not load("res://scripts/mission/campaign_active_bootstrap_validation.gd").validate_v4(saved).get("ok",false): return _bad("active_restore_checkpoint_changed")
	elif saved.get("schema")!="campaign_active_checkpoint.v1": return _bad("active_restore_checkpoint_changed")
	return {"ok":true}

static func _commit_while_locked(candidate: Dictionary, data: Dictionary, start: Variant, handle: Variant) -> Dictionary:
	if candidate.get("data_sha256","")!=JSON.stringify(data,"",true,true).sha256_text(): return _bad("active_candidate_data_changed")
	var checked := validate(candidate)
	if not checked.get("ok",false): return checked
	var adapter: Node = candidate.adapter
	var root: Node = candidate.root
	var flow: Node = adapter.get("_flow")
	var scene: Node = candidate.scene.scene
	var base: Node = adapter.get("_base_personnel")
	var identity: Dictionary = data.identity
	var craft: String = identity.craft_id
	var location: String = identity.location_id
	if scene.get_parent()!=flow.call("_get_mission_host") or flow.get("_active_mission")!=null or not flow.get("_location_registry").location_ids().is_empty(): return _bad("active_flow_changed")
	if data.has("home_hex_tactical"):
		# Aboard people have no base Ground pose. Their hidden projection's old
		# world position is not a second authoritative transport/position truth.
		var actual_base: Dictionary = base.export_checkpoint_state(handle if start.is_home3_active_restore() else null)
		if not preload("res://scripts/mission/checkpoint_value_codec.gd").equal_json_values(actual_base,data.home_hex_tactical.base_personnel):
			var changed_fields: Array = []
			for field in data.home_hex_tactical.base_personnel:
				if actual_base.get(field) != data.home_hex_tactical.base_personnel[field]: changed_fields.append(field)
			return {"ok":false,"reason":"active_base_personnel_changed","base_reason":actual_base.get("reason",""),"changed_fields":changed_fields}
	elif not _base_state_matches(base.export_state(),data.base_personnel): return _bad("active_base_personnel_changed")
	if flow.get("_campaign_start")!=start: return _bad("active_restore_owner_changed")
	checked = _validate_restore_guard(start,data,handle,adapter)
	if not checked.get("ok",false): return checked
	# Recheck the sealed route under the same lease immediately before any
	# cross-owner publication; it must still be the route in the saved bytes.
	if not _route_seal_valid(candidate) or candidate.world.route_bindings!=data.get("route_bindings"): return _bad("active_route_binding_changed")
	var home3: Dictionary = _route_seals[candidate.route_seal.get_instance_id()].home3
	if home3.get("grounded") != checked.get("grounded_systems"):
		return _bad("active_systems_candidate_stale")
	checked = _validate_home3_systems(candidate)
	if not checked.get("ok", false): return checked
	var world: Dictionary = candidate.world
	# No awaits, callbacks, or emitted signals in this publication tail.
	# M4d (P1): diese frische Versorgung wird die lebende der Kampagne; der nicht gespeicherte Magazin-Schalter gehoert dann an.
	world.supply.set_campaign_magazine_mode(true)
	root.configure_singleplayer_owners(world.campaign,world.supply,world.onboarding,world.fleet)
	root.configure_ship_equipment(world.equipment)
	root.configure_departure_adapter(adapter)
	if data.has("home_hex_tactical"):
		var rng = preload("res://scripts/core/gameplay_rng_state.gd")
		rng.publish(root, data.home_hex_tactical.get("rng_streams", rng.from_legacy(data.home_hex_tactical.rng_state)))
	root.set("_space_combat_state",world.space)
	root.set("_space_wing_state",world.wing)
	adapter.set("_campaign",world.campaign)
	adapter.set("_supply",world.supply)
	adapter.set("_onboarding",world.onboarding)
	adapter.set("_travel",world.fleet)
	adapter.set("_ship_equipment",world.equipment)
	adapter.set("_polisa_market",world.market)
	adapter.set("_space_operation_requests",world.space_requests.duplicate(true))
	adapter.set("_pad_by_craft",{craft:world.route_bindings.pad})
	adapter.set("_departure_token_by_craft",{craft:world.route_bindings.departure_token})
	RECEIPTS.publish(root,world.receipt_candidate)
	ORBIT.publish(adapter,world.orbit_candidate)
	SCENE.publish(candidate.scene)
	flow.set("_active_singleplayer_identity",identity.duplicate(true))
	flow.set("_craft_location_runtime",{craft:location})
	flow.set("_aircraft_location_by_craft",{craft:"mission"})
	flow.set("_active_mission",scene)
	var setup: Node = scene.get_node("MissionSetup")
	flow.set("_selected_unit_ids",setup.get("selected_team_unit_ids").duplicate())
	flow.set("_selected_fireteam_ids",setup.get("selected_team_fireteam_ids").duplicate())
	flow.set("_selected_mission_id",identity.scenario_id)
	flow.set("_selected_mission_map_path",String(setup.get("map_file_path")))
	flow.set("_mission_planning_state",scene.get_node("TacticalController").get_planning_state())
	var registry: RefCounted = flow.get("_location_registry")
	registry.register_location(location,scene)
	# Post-publication hooks may emit signals only after all owners agree.
	var finalized: Dictionary = SCENE.finalize(candidate.scene)
	if not finalized.get("ok",false) or finalized.get("context_changed",false): return {"ok":false,"reason":"active_finalize_changed","publication_may_have_occurred":true}
	flow.call("_remember_location",scene)
	adapter.call("bind_mission_air_support",scene)
	adapter.call("register_location_resources",scene,location)
	flow.call("_connect_planning_state_bridge",scene)
	flow.call("_connect_mission_end",scene)
	scene.process_mode = Node.PROCESS_MODE_INHERIT
	scene.get_node("SimulationRoot").process_mode = Node.PROCESS_MODE_INHERIT
	scene.get_node("CombatLoopDriver").process_mode = Node.PROCESS_MODE_INHERIT
	scene.show()
	root.set_physics_process(true)
	flow.call("_show_mission")
	flow.set_meta("campaign_active_restore_complete",true)
	return {"ok":true}

static func _base_state_matches(actual: Dictionary, saved: Dictionary) -> bool:
	if int(actual.get("version",0))!=1 or int(saved.get("version",0))!=1 or not actual.get("units") is Dictionary or not saved.get("units") is Dictionary or actual.units.size()!=saved.units.size(): return false
	for id in actual.units:
		var left: Variant = actual.units[id]
		var right: Variant = saved.units.get(id)
		if not left is Dictionary or not right is Dictionary or left.size()!=right.size() or not left.get("position") is Array or not right.get("position") is Array or left.position.size()!=2 or right.position.size()!=2: return false
		for field in ["status","craft_id","bed_id","auto_rest_enabled","rest_automatic"]:
			if not left.has(field) or not right.has(field) or left[field]!=right[field]: return false
		if float(left.position[0])!=float(right.position[0]) or float(left.position[1])!=float(right.position[1]): return false
	return true

static func _stamp_adapter(adapter: Node) -> Dictionary:
	var flow: Node = adapter.get("_flow")
	var base: Node = adapter.get("_base_personnel")
	var onboarding: RefCounted = adapter.get("_onboarding")
	var market: RefCounted = adapter.get("_polisa_market")
	if not is_instance_valid(flow) or not is_instance_valid(base) or onboarding==null or market==null: return {}
	return {"flow":flow,"screen":adapter.get("_screen"),"simulation":adapter.get("_simulation"),"base":base,"base_state":base.export_state(),"campaign":adapter.get("_campaign"),"supply":adapter.get("_supply"),"onboarding":onboarding,"onboarding_state":onboarding.export_state(),"fleet":adapter.get("_travel"),"equipment":adapter.get("_ship_equipment"),"market":market,"market_state":market.export_state(),"pad":Dictionary(adapter.get("_pad_by_craft")).duplicate(true),"tokens":Dictionary(adapter.get("_departure_token_by_craft")).duplicate(true),"requests":Dictionary(adapter.get("_space_operation_requests")).duplicate(true),"locations":Dictionary(flow.get("_aircraft_location_by_craft")).duplicate(true),"active_identity":Dictionary(flow.get("_active_singleplayer_identity")).duplicate(true)}

static func _bad(reason: String) -> Dictionary:
	return {"ok":false,"reason":reason}

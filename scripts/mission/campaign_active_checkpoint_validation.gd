extends RefCounted
## Domain checks for the private active checkpoint store. This helper does not
## enable saving: full scene reconstruction and one atomic global publish are
## still mandatory before the store may be exposed to a campaign.
const WORLD = preload("res://scripts/mission/campaign_active_restore_preflight.gd")
const SCENE = preload("res://scripts/mission/campaign_active_scene_preflight.gd")
const BOOTSTRAP = preload("res://scripts/mission/campaign_active_bootstrap_validation.gd")
const DORMANT = preload("res://scripts/mission/campaign_active_dormant_restore.gd")

static func validate_live(payload: Dictionary, flow: Node, adapter: Node) -> Dictionary:
	if payload.size()!=2 or payload.get("schema")!="campaign_active_checkpoint.v1" or not payload.get("components") is Dictionary: return {"ok":false,"reason":"invalid_active_checkpoint"}
	return _validate_live_components(payload.components, flow, adapter)

## Uses detached world owners for the fleet partition and the existing
## validators for both Root receipts and the live mission's actor bindings.
static func validate_v4_home3_live(payload: Dictionary, flow: Node, adapter: Node) -> Dictionary:
	var checked := BOOTSTRAP.validate_v4_home3(payload)
	if not checked.get("ok", false): return checked
	return _validate_live_components(payload.components, flow, adapter, checked)

static func _validate_live_components(components: Dictionary, flow: Node, adapter: Node, home3: Dictionary = {}) -> Dictionary:
	if not is_instance_valid(flow) or not is_instance_valid(adapter): return {"ok":false,"reason":"campaign_unavailable"}
	if adapter.get("_flow") != flow: return {"ok":false,"reason":"campaign_unavailable"}
	var world: Dictionary = WORLD.prepare(components,adapter)
	if not world.get("ok",false): return world
	var checked := {"ok": true}
	if not home3.is_empty():
		checked = DORMANT.prepare(world.space, world.fleet, world.equipment, components.identity.craft_id, home3.previous_known_craft_ids, home3.grounded_systems)
		if checked.get("ok", false) and not DORMANT.release(checked.prepared):
			checked = {"ok": false, "reason": "active_systems_candidate_stale"}
	var scene := SCENE.prepare(flow.get("_active_mission"), components, adapter) if checked.get("ok", false) else checked
	world.root.free()
	return SCENE.validate(scene) if scene.get("ok", false) else scene

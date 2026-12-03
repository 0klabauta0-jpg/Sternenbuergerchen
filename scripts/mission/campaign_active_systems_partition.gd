extends RefCounted
## Detached structural validation only. The caller must bind the live fleet,
## equipment and combat owners, verify travel/actor phases and validate the
## active systems checkpoint and file lease before publication. No caller is
## currently authorized to save or restore this partition.
const GROUNDED = preload("res://scripts/core/campaign_ship_systems_checkpoint.gd")

static func validate(dormant: Variant, bound_systems: Variant, equipment: RefCounted, fleet_ids: Array, active_id: String) -> Dictionary:
	if active_id.is_empty() or not bound_systems is Dictionary or bound_systems.size() > 1:
		return {"ok":false,"reason":"active_systems_partition_invalid"}
	var seen := {}
	for id in fleet_ids:
		if not id is String or id.is_empty() or seen.has(id):
			return {"ok":false,"reason":"active_systems_partition_invalid"}
		seen[id] = true
	if not seen.has(active_id): return {"ok":false,"reason":"active_systems_partition_invalid"}
	for id in bound_systems:
		if id != active_id or not bound_systems[id] is Dictionary:
			return {"ok":false,"reason":"active_systems_partition_invalid"}
		seen.erase(id)
	var dormant_ids: Array = seen.keys()
	var checked: Dictionary = GROUNDED.validate(dormant, equipment, dormant_ids)
	if not checked.get("ok",false): return checked
	return {"ok":true}

## The caller supplies IDs from a previously validated, lease-bound Home.
## This preserves known/unknown continuity, not the numerical values; the
## current checkpoint and the rules permitting any state changes are separate.
static func validate_known_continuity(previous_known: Array, dormant: Variant, bound_systems: Variant) -> Dictionary:
	if not dormant is Dictionary or not dormant.get("ships") is Dictionary or not bound_systems is Dictionary:
		return {"ok":false,"reason":"active_systems_partition_invalid"}
	var seen := {}
	for id in previous_known:
		if not id is String or id.is_empty() or seen.has(id): return {"ok":false,"reason":"active_systems_partition_invalid"}
		seen[id] = true
		if not dormant.ships.has(id) and not bound_systems.has(id): return {"ok":false,"reason":"active_systems_known_lost"}
	return {"ok":true}

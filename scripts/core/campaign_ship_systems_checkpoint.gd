extends RefCounted
## Detached candidate validation only; no live owner, save or restore invokes it.
## A caller must separately bind fleet/equipment identity, distinguish legacy
## unknowns from removed known values, and protect the cross-owner transaction.
const SYSTEMS=preload("res://scripts/tactical/space_component_systems.gd")

static func validate(block:Variant,equipment:RefCounted,fleet_ids:Array)->Dictionary:
	if equipment==null or equipment.get_script()==null or equipment.get_script().resource_path!="res://scripts/core/singleplayer_ship_equipment_state.gd":
		return {"ok":false,"reason":"home_ship_equipment_unavailable"}
	if not block is Dictionary or block.size()!=3 or block.get("version")!=1 or not block.get("ships") is Dictionary or not block.get("unknown_craft_ids") is Array or block.ships.size()+block.unknown_craft_ids.size()!=fleet_ids.size():
		return {"ok":false,"reason":"invalid_home_ship_systems"}
	var seen:Dictionary={}
	for id in fleet_ids:
		if not id is String or id.is_empty() or seen.has(id):return {"ok":false,"reason":"invalid_home_ship_systems"}
		seen[id]=true
	for id in block.unknown_craft_ids:
		if not id is String or not seen.has(id) or block.ships.has(id):return {"ok":false,"reason":"invalid_home_ship_systems"}
		seen.erase(id)
	for id in block.ships:
		if not id is String or not seen.has(id) or not block.ships[id] is Dictionary:
			return {"ok":false,"reason":"invalid_home_ship_systems"}
		seen.erase(id)
		var entry:Dictionary=block.ships[id]
		if entry.size()!=3 or not entry.has_all(["stats","state","cooldowns"]) or not entry.stats is Dictionary or not entry.state is Dictionary or not entry.cooldowns is Dictionary:
			return {"ok":false,"reason":"invalid_home_ship_systems"}
		var revision:Variant=entry.stats.get("equipment_revision")
		if typeof(revision) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(float(revision)) or float(revision)<0.0 or float(revision)>9007199254740991.0 or floorf(float(revision))!=float(revision):
			return {"ok":false,"reason":"invalid_home_ship_systems"}
		var expected:Dictionary=equipment.get_space_combat_stats(id)
		if not expected.get("ok",false):return {"ok":false,"reason":"home_ship_equipment_mismatch"}
		var actual:Dictionary=entry.stats.duplicate(true)
		var current:Dictionary=expected.duplicate(true)
		actual.erase("equipment_revision");current.erase("equipment_revision")
		if JSON.stringify(actual,"",true)!=JSON.stringify(current,"",true):return {"ok":false,"reason":"home_ship_equipment_mismatch"}
		if entry.state.size()!=5 or not entry.state.has_all(["hull","hull_capacity","shield","weapon_energy","shield_delay"]) or not SYSTEMS.advance(expected,entry.state,0.0).get("ok",false) or float(entry.state.hull_capacity)!=float(expected.hull_capacity) or float(entry.state.hull)<=0.0:
			return {"ok":false,"reason":"invalid_home_ship_systems"}
		var slots:Dictionary={}
		for weapon in expected.get("weapons",[]):
			if weapon is Dictionary and weapon.get("slot_id") is String:slots[weapon.slot_id]=true
		for slot in entry.cooldowns:
			var value:Variant=entry.cooldowns[slot]
			if not slot is String or not slots.has(slot) or typeof(value) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(float(value)) or float(value)<0.0:
				return {"ok":false,"reason":"invalid_home_ship_systems"}
	return {"ok":true} if seen.is_empty() else {"ok":false,"reason":"invalid_home_ship_systems"}

extends RefCounted
## Narrow checks available before runtime owners exist. The full world and
## mission validators must still succeed before any active state is published.
const HOME = preload("res://scripts/meta/campaign_checkpoint_store.gd")
const START = preload("res://scripts/meta/campaign_start_configuration.gd")
const CODEC = preload("res://scripts/mission/checkpoint_value_codec.gd")
const V4_SCHEMA := "campaign_active_checkpoint.v4"
const HOME3_SCHEMA := "campaign_active_checkpoint.v4_home3.v1"

static func validate(payload: Dictionary) -> Dictionary:
	return _validate(payload,false)

## Fixed V4 solo envelope; it is not accepted by the legacy entry point.
static func validate_v4(payload: Dictionary) -> Dictionary:
	return _validate(payload,true)

## Separate wire version so a V4 reader cannot accept it and drop systems.
static func validate_v4_home3(payload: Dictionary) -> Dictionary:
	return _validate(payload, true, true)

static func _validate(payload: Dictionary, is_v4: bool, home3: bool = false) -> Dictionary:
	var slot=load("res://scripts/meta/campaign_v4_solo_slot.gd") if is_v4 else null
	if is_v4:
		var keys := ["schema", "system_binding", "components"]
		if home3: keys.append("grounded_systems")
		var schema := HOME3_SCHEMA if home3 else V4_SCHEMA
		if payload.size() != keys.size() or not payload.has_all(keys) or payload.get("schema") != schema or not payload.system_binding is Dictionary or not payload.components is Dictionary:
			return _bad("active_checkpoint_invalid")
	else:
		if payload.size()!=2 or payload.get("schema")!="campaign_active_checkpoint.v1" or not payload.get("components") is Dictionary:return _bad("active_checkpoint_invalid")
	var data:Dictionary=payload.components
	var path:String=slot.HOME_PATH if is_v4 else HOME.DEFAULT_PATH
	if typeof(data.get("home_sha256"))!=TYPE_STRING or data.home_sha256.length()!=64 or data.home_sha256!=FileAccess.get_sha256(path):return _bad("active_home_mismatch")
	if not data.get("ground") is Dictionary or data.ground.get("schema")!="hex_mission_ground.v1":return _bad("unsupported_ground_schema")
	var loaded:Dictionary=HOME.load_checkpoint_bound(path) if is_v4 else HOME.load_checkpoint()
	if not loaded.get("ok",false):return loaded
	if is_v4 and (loaded.get("candidate",{}).get("version")!=4 or payload.system_binding!=loaded.payload.get("system_binding")):return _bad("active_home_mismatch")
	if is_v4 and loaded.payload.get("schema_version") != (3 if home3 else 2):
		return _bad("active_home_schema_mismatch")
	if FileAccess.get_sha256(path)!=data.home_sha256:return _bad("active_home_mismatch")
	var home: Dictionary = loaded.payload.duplicate(true)
	START._migrate_known_main_starter(home)
	if home.has("hex_tactical") and not data.has("home_hex_tactical"): return _bad("active_home_hex_missing")
	var run: Dictionary = START.resolve_checkpoint_run_id(home,false)
	if not run.get("ok",false) or data.get("campaign_run_id")!=run.id or not data.get("identity") is Dictionary or not data.get("roster") is Array or not data.get("active_ids") is Array: return _bad("active_home_mismatch")
	if JSON.stringify(data.roster,"",true)!=JSON.stringify(home.roster,"",true): return _bad("active_roster_changed")
	var craft: Variant = data.identity.get("craft_id")
	if typeof(craft) != TYPE_STRING or craft.is_empty(): return _bad("invalid_active_identity")
	var home_craft: Variant = home.get("craft")
	var base: Variant = data.get("base_personnel")
	if data.has("home_hex_tactical"):
		var home_hex: Dictionary = preload("res://scripts/mission/campaign_hex_home_checkpoint.gd").validate(data.home_hex_tactical, base, craft)
		if not home_hex.get("ok",false): return home_hex
	if not home_craft is Dictionary or not home_craft.get("definition") is Dictionary or home_craft.definition.get("craft_id")!=craft or not base is Dictionary or base.size()!=2 or base.get("version")!=1 or not base.get("units") is Dictionary: return _bad("active_base_personnel_invalid")
	var ids: Array = []
	for person in data.roster:
		if not person is Dictionary or typeof(person.get("unit_id"))!=TYPE_STRING or ids.has(person.unit_id): return _bad("active_roster_changed")
		ids.append(person.unit_id)
	ids.sort()
	var active: Array = data.active_ids.duplicate()
	for id in active:
		if typeof(id) != TYPE_STRING: return _bad("active_roster_changed")
	active.sort()
	if active!=ids or not active.has(data.get("pilot_id")) or base.units.size()!=ids.size(): return _bad("active_roster_changed")
	for id in ids:
		var person: Variant = base.units.get(id)
		if not person is Dictionary or person.size()!=6 or person.get("status")!="aboard" or person.get("craft_id")!=craft or person.get("bed_id")!="" or not person.get("position") is Array or person.position.size()!=2 or typeof(person.get("auto_rest_enabled"))!=TYPE_BOOL or typeof(person.get("rest_automatic"))!=TYPE_BOOL: return _bad("active_base_personnel_invalid")
		for axis in person.position:
			if typeof(axis) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(float(axis)): return _bad("active_base_personnel_invalid")
	if home3:
		var grounded: Variant = payload.grounded_systems
		if not grounded is Dictionary or grounded.size() != 2 or grounded.get("schema") != "campaign_active_grounded_systems.v1":
			return _bad("active_systems_partition_invalid")
		var decoded := CODEC.decode_value(grounded.get("payload"))
		if not decoded.get("ok", false) or not decoded.value is Dictionary:
			return _bad("active_systems_partition_invalid")
		return {
			"ok": true,
			"grounded_systems": decoded.value,
			"previous_known_craft_ids": loaded.candidate.ship_systems.ships.keys(),
		}
	return {"ok":true}

static func _bad(reason: String) -> Dictionary:
	return {"ok":false,"reason":reason}

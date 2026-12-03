extends RefCounted
## Detached schema-3 candidate only. No disk writer or Continue consumes it.
## The outer transaction must pin owners/lease and validate stored equipment.
const BINDING=preload("res://scripts/meta/campaign_system_binding.gd")
const SYSTEMS=preload("res://scripts/core/campaign_ship_systems_checkpoint.gd")
const CODEC=preload("res://scripts/mission/checkpoint_value_codec.gd")

static func prepare(home_v2:Dictionary,fleet_state:Dictionary,equipment:RefCounted,block:Variant)->Dictionary:
	if home_v2.get("schema_version")!=2 or home_v2.has("campaign_ship_systems"):return {"ok":false,"reason":"invalid_home_binding"}
	var checked:Dictionary=BINDING.validate_home(home_v2,fleet_state)
	if not checked.get("ok",false):return checked
	if equipment==null or equipment.get_script()==null or equipment.get_script().resource_path!="res://scripts/core/singleplayer_ship_equipment_state.gd" or not home_v2.get("ship_equipment") is Dictionary or not CODEC.equal_json_values(equipment.export_state(),home_v2.ship_equipment):return {"ok":false,"reason":"home_ship_equipment_mismatch"}
	var ships:Variant=home_v2.get("fleet",[{"definition":home_v2.craft.definition}])
	if not ships is Array:return {"ok":false,"reason":"invalid_home_fleet"}
	var ids:Array=[]
	for ship in ships:
		if not ship is Dictionary or not ship.get("definition") is Dictionary:return {"ok":false,"reason":"invalid_home_fleet"}
		ids.append(ship.definition.get("craft_id"))
	checked=SYSTEMS.validate(block,equipment,ids)
	if not checked.get("ok",false):return checked
	var candidate:=home_v2.duplicate(true)
	candidate.schema_version=3
	candidate["campaign_ship_systems"]=block.duplicate(true)
	return {"ok":true,"payload":candidate}

static func validate(home_v3:Dictionary,fleet_state:Dictionary,equipment:RefCounted)->Dictionary:
	if home_v3.get("schema_version")!=3 or not home_v3.has("campaign_ship_systems"):return {"ok":false,"reason":"invalid_home_binding"}
	var original:=home_v3.duplicate(true)
	var block:Variant=original.campaign_ship_systems
	original.erase("campaign_ship_systems")
	original.schema_version=2
	var candidate:=prepare(original,fleet_state,equipment,block)
	if not candidate.get("ok",false):return candidate
	return {"ok":true}

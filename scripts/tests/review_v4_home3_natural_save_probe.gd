extends "res://scripts/tests/review_v4_buccaneer_natural_rescue_probe.gd"
## Natural rescue and real Home Save in a disposable copied V4 profile.
## No combat, position, damage, timer, progress or result is altered.
func _damage_audit(tag:String)->void:
 super._damage_audit(tag)
 var root_owner:Node=_runtime.get("_simulation")
 var combat:RefCounted=root_owner.get("_space_combat_state")
 if tag=="home_before_save":
  _check(combat.get_ship_systems(_craft_id).get("state",{}).get("hull")==1.0,"natural combat damage is 1/100 before actual save")
 if tag=="home_after_save":
  var home:Dictionary=V4.load_candidate()
  _check(home.get("ok",false) and home.get("payload",{}).get("schema_version")==3,"actual saved home uses schema 3")
  if home.get("ok",false):
   var block:Dictionary=home.candidate.get("ship_systems",{})
   _check(block.get("ships",{}).get(_craft_id,{}).get("state",{}).get("hull")==1.0,"saved home retains actual 1/100 hull")
   _check(block.get("unknown_craft_ids",[])==["campaign_buccaneer_01"],"saved home accounts for second ship as unknown")

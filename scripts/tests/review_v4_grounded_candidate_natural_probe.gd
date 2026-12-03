extends "res://scripts/tests/review_v4_ship_damage_save_guard_probe.gd"
## The parent plays the genuine rescue from a copied home and verifies that
## the incomplete home save remains blocked. Only inspect the live owner here.
const GROUNDED=preload("res://scripts/core/campaign_grounded_systems_candidate.gd")

func _damage_audit(tag:String)->void:
 super._damage_audit(tag)
 if tag!="home_before_save":return
 var simulation:Node=_runtime.get("_simulation")
 var combat:RefCounted=simulation.get("_space_combat_state")
 var fleet:RefCounted=_runtime.get("_travel")
 var equipment:RefCounted=_runtime.get("_ship_equipment")
 var actual:Dictionary=combat.get_ship_systems(_craft_id)
 var fleet_state:Dictionary=fleet.export_checkpoint_state()
 if not _check(actual.get("state",{}).get("hull",-1.0)==1.0 and fleet_state.get("crafts") is Dictionary,"actual live owner has the naturally damaged hull"):return
 var unknown:Array=fleet_state.crafts.keys()
 unknown.erase(_craft_id)
 _check(unknown==["campaign_buccaneer_01"],"actual rescued second ship is retained as an explicit unknown")
 var block:Dictionary={"version":1,"ships":{_craft_id:actual},"unknown_craft_ids":unknown}
 var prepared:Dictionary=GROUNDED.prepare(combat,fleet,equipment,block)
 if not _check(prepared.get("ok",false),"actual grounded fleet and equipment prepare the detached systems candidate (%s)"%String(prepared.get("reason","ok"))):return
 var candidate:Dictionary=GROUNDED.read(prepared.prepared)
 _check(candidate.get("ok",false) and candidate.block.ships.get(_craft_id,{})==actual,"candidate retains actual owner hull, shields and cooldowns without log rounding")
 _check(GROUNDED.release(prepared.prepared),"temporary candidate snapshots released")

extends "res://scripts/tests/review_v4_ship_damage_save_guard_probe.gd"
## The parent plays the genuine rescue from a copied home and verifies that
## the incomplete home save remains blocked. Only inspect the live owner here.
const GROUNDED=preload("res://scripts/core/campaign_grounded_systems_candidate.gd")
const SYSTEM_BINDING=preload("res://scripts/meta/campaign_system_binding.gd")
const HOME3=preload("res://scripts/meta/campaign_home_systems_binding.gd")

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
 var exported:Dictionary=combat.export_systems_for_candidate(fleet_state.crafts.keys())
 if not _check(exported.get("ok",false),"actual combat owner exports the bounded fleet candidate"):return
 var block:Dictionary=exported.block
 _check(block.unknown_craft_ids==["campaign_buccaneer_01"],"actual rescued second ship is retained as an explicit unknown")
 var prepared:Dictionary=GROUNDED.prepare(combat,fleet,equipment,block)
 if not _check(prepared.get("ok",false),"actual grounded fleet and equipment prepare the detached systems candidate (%s)"%String(prepared.get("reason","ok"))):return
 var candidate:Dictionary=GROUNDED.read_for(prepared.prepared,combat,fleet,equipment)
 _check(candidate.get("ok",false) and candidate.block.ships.get(_craft_id,{})==actual,"candidate retains actual owner hull, shields and cooldowns without log rounding")
 if candidate.get("ok",false):
  var start:RefCounted=_flow.get("_campaign_start")
  var components:Dictionary=_runtime.call("_export_grounded_campaign_checkpoint_components")
  var assembled:Dictionary=start.call("_assemble_home_checkpoint",_flow,_runtime,components) if not components.is_empty() else {}
  var bound:Dictionary=SYSTEM_BINDING.prepare_home(assembled.payload,fleet_state) if assembled.get("ok",false) else {}
  var home3:Dictionary=HOME3.prepare(bound.payload,fleet_state,equipment,candidate.block) if bound.get("ok",false) else {}
  _check(home3.get("ok",false),"actual live home and systems form a detached schema-3 candidate")
  if home3.get("ok",false):
   var wire:Variant=JSON.parse_string(JSON.stringify(home3.payload,"",true,true))
   var restored:Dictionary=HOME3.prepare_persisted(wire) if wire is Dictionary else {}
   _check(restored.get("ok",false) and restored.ship_systems.ships[_craft_id].state==actual.state,"fresh detached owners validate the unmodified live state after JSON roundtrip")
   if OS.get_environment("SB_GROUNDED_EVIDENCE")=="1":
    var file:=FileAccess.open("user://grounded_candidate_evidence.json",FileAccess.WRITE)
    if file!=null:file.store_string(JSON.stringify(home3.payload,"\t",true,true));file.close()
    _check(file!=null,"isolated non-game evidence file written")
 _check(GROUNDED.release(prepared.prepared),"temporary candidate snapshots released")

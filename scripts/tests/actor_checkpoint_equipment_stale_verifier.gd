extends "res://scripts/tests/hex_runtime_selection_verifier.gd"
## Real actor/root owner; equipment changes here are controlled fixtures.
func _run()->void:
 for field in ["armor", "primary", "secondary", "slot", "secondary_explicit"]:
  var rig:Dictionary=_selection_rig(PackedStringArray(["a"]))
  var actor=rig.actors.a
  var prepared:Dictionary=actor.prepare_runtime_identity_change(rig.sim,{"unit_id":"a","armor_id":"heavy"},true)
  _check(prepared.get("ok",false),"real actor identity prepare succeeds for %s" % field)
  if prepared.get("ok",false):
   match field:
    "armor": actor.apply_identity_config({"armor_id":"light" if actor.armor_id!="light" else "heavy"},false)
    "primary": actor.apply_identity_config({"weapon_1_id":"pistol" if actor.weapon_1_id!="pistol" else "rifle"},false)
    "secondary": actor.apply_identity_config({"weapon_2_id":"pistol" if actor.weapon_2_id!="pistol" else "rifle"},false)
    "slot": actor.set_combat_weapon_slot(2 if actor.get_combat_weapon_slot()==1 else 1)
    "secondary_explicit":
     _check(not actor._weapon_2_explicit,"fixture initially has implicit secondary weapon")
     actor.apply_identity_config({"weapon_2_id":actor.weapon_2_id},false)
   var checked:Dictionary=actor.validate_runtime_identity_change(prepared.prepared)
   _check(not checked.get("ok",false),"identity prepare rejects stale %s change" % field)
  rig.scene.free()
 var rig:Dictionary=_selection_rig(PackedStringArray(["a"]))
 var actor=rig.actors.a
 var batch=load("res://scripts/mission/mission_actor_checkpoint_batch.gd").new()
 var captured:Dictionary=batch.export_actors(rig.sim)
 var candidate:Dictionary=batch.prepare_restore(rig.sim,captured,{"a":actor.global_position})
 _check(candidate.get("ok",false),"real actor batch prepares before loadout change")
 if candidate.get("ok",false):
  var next_weapon:String="pistol" if actor.weapon_1_id!="pistol" else "rifle"
  actor.apply_identity_config({"weapon_1_id":next_weapon},false)
  var prior_vital:Dictionary=actor._vital_status.to_dict().duplicate(true)
  var result:Dictionary=batch.commit_restore(candidate.prepared)
  _check(not result.get("ok",false) and actor.weapon_1_id==next_weapon and actor._vital_status.to_dict()==prior_vital,"batch rejects stale loadout without publishing actor models")
 rig.scene.free()
 print("ACTOR_EQUIPMENT_STALE passed=%d failed=%d" % [passed,failed])
 quit(1 if failed else 0)

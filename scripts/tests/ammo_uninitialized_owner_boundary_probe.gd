extends "res://scripts/tests/ammo_combat_verifier.gd"
## Uses actual Root/MissionAmmoStore/Supply and controlled actors. No played run.
func _run()->void:
 var f:Dictionary=_ammo_rig(_duel("pistol","pistol"),{"own":{"ammo_light":1}})
 var start_tick:int=f.sim.tick_counter
 var identity:Dictionary=f.sim._hex_payload_identity("enemy")
 var revision:int=f.sup.get_revision()
 var before:Dictionary=f.sim.get_mission_ammo_snapshot()
 _check(before.units.is_empty() and not f.sim.person_has_magazine_store("enemy"),"enemy reserve is genuinely uninitialized")
 f.sim.ensure_mission_ammo("enemy","medium","")
 var empty:Dictionary=f.sim.get_mission_ammo_snapshot()
 _check(empty.units.has("enemy") and empty.units.enemy.is_empty() and f.sim.person_has_magazine_store("enemy"),"initialized empty reserve differs from absent reserve")
 f.sim.forget_mission_ammo("enemy")
 _check(f.sim.get_mission_ammo_snapshot()==before,"forget returns mission snapshot to the same absent value")
 _check(f.sim.tick_counter==start_tick and f.sim._hex_payload_identity("enemy")==identity and f.sup.get_revision()==revision,"same tick actor identity and supply revision do not reveal mission reserve ABA")
 _check(f.sim.get_person_magazine_source("own")=="campaign","campaign reserve initially wins")
 f.sup.set_campaign_magazine_mode(false)
 _check(f.sim.get_person_magazine_source("own")=="","disabled campaign mode changes the actual reserve source")
 f.sup.set_campaign_magazine_mode(true)
 _check(f.sim.get_person_magazine_source("own")=="campaign" and f.sup.get_revision()==revision and f.sim.tick_counter==start_tick,"supply mode ABA preserves public revision and tick")
 var initial_weapon:String=f.units.enemy.get_weapon_1_id()
 f.units.enemy.weapon_1_id="rifle"
 f.units.enemy.weapon_1_id=initial_weapon
 _check(f.sim._hex_payload_identity("enemy")==identity and f.sim.tick_counter==start_tick,"fixture actor identity and tick do not record weapon A-B-A")
 f.scope.free()
 print("AMMO_UNINITIALIZED_OWNER_BOUNDARY passed=%d failed=%d" % [passed,failed])
 quit(1 if failed else 0)

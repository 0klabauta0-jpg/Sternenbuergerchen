extends "res://scripts/tests/ammo_combat_verifier.gd"
## Captures existing status behavior with real Root/Driver/Ammo/Supply owners.
## Controlled actor fixtures and direct ammo calls are NOT a played campaign.
func _run() -> void:
 var shown: Dictionary=_ammo_rig(_duel("none","pistol"),{})
 var before: Dictionary=shown.sim.get_mission_ammo_snapshot()
 var supply_revision:int=shown.sup.get_revision()
 var status: Dictionary=shown.driver.get_unit_ammo_status("enemy")
 var after: Dictionary=shown.sim.get_mission_ammo_snapshot()
 print("AMMO_STATUS_DIAGNOSTIC status=",status," before=",before," after=",after," supply_revision_before=",supply_revision," supply_revision_after=",shown.sup.get_revision())
 _check(before.get("units",{}).is_empty() and after.get("units",{}).get("enemy",{}).get("ammo_light",0)==5,"status initializes missing enemy reserve through Root")
 _check(status.get("reserve",-1)==5 and shown.sup.get_revision()==supply_revision,"status displays initialized reserve without changing campaign revision")
 # Change the fixture actor's loadout AFTER the real status call. This is a
 # targeted owner-semantic probe, not proof the player can do this in combat.
 shown.units.enemy.weapon_1_id="rifle"
 var tracker=shown.driver._ammo_tracker()
 for i in range(40): tracker.note_shot("enemy","rifle",0,false)
 var frozen: Dictionary=shown.sim.get_mission_ammo_snapshot()
 _check(frozen.get("units",{}).get("enemy",{}).get("ammo_light",0)==5 and not frozen.units.enemy.has("ammo_rifle"),"existing initialized supply remains bound to earlier primary ammo")
 shown.scope.free()
 var unseen: Dictionary=_ammo_rig(_duel("none","pistol"),{})
 _check(unseen.sim.get_mission_ammo_snapshot().units.is_empty(),"without prior display the mission reserve remains uninitialized")
 unseen.units.enemy.weapon_1_id="rifle"
 var tracker2=unseen.driver._ammo_tracker()
 for i in range(40): tracker2.note_shot("enemy","rifle",0,false)
 var later: Dictionary=unseen.sim.get_mission_ammo_snapshot()
 _check(later.get("units",{}).get("enemy",{}).get("ammo_rifle",-1)==4 and not later.units.enemy.has("ammo_light"),"without prior status first reload seeds and consumes later primary ammo")
 unseen.scope.free()
 var campaign: Dictionary=_ammo_rig(_duel("pistol","none"),{"own":{"ammo_light":1}})
 var campaign_before: Dictionary=campaign.sim.get_mission_ammo_snapshot()
 var campaign_revision:int=campaign.sup.get_revision()
 var campaign_status: Dictionary=campaign.driver.get_unit_ammo_status("own")
 _check(campaign.sim.get_person_magazine_source("own")=="campaign" and campaign_status.get("reserve",-1)==1,"campaign-owned reserve takes precedence")
 _check(campaign.sim.get_mission_ammo_snapshot()==campaign_before and campaign.sup.get_revision()==campaign_revision,"campaign status creates no mission reserve or supply revision")
 campaign.scope.free()
 print("COMBAT_AMMO_STATUS_OWNER_DIAGNOSTIC passed=%d failed=%d" % [passed,failed])
 quit(1 if failed else 0)

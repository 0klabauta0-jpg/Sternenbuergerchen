extends SceneTree
## Focused classification only: synthetic identities are not a campaign acceptance.
const CAPTURE=preload("res://scripts/mission/campaign_active_mission_capture.gd")
const REGISTRY=preload("res://scripts/registries/unit_registry.gd")
const PROJECTION=preload("res://scripts/meta/campaign_save_projection.gd")
class Actor extends Node:
 var unit_id: String
 var team: Variant
 func get_team_id() -> Variant: return team
class Waves extends Node:
 var _enemy_units: Array=[]
class Driver extends Node:
 var friendly_team_id: Variant="team_alpha"
 var waves: Node
 func _get_enemy_wave_controller() -> Node: return waves
class Setup extends Node:
 var team_id: Variant="team_alpha"
var passed:=0
var failed:=0
func check(ok:bool,label:String)->void:
 if ok:passed+=1
 else:failed+=1
 print("PASS: " if ok else "FAIL: ",label)
func _init()->void:call_deferred("run")
func run()->void:
 var host:=Node.new();root.add_child(host)
 var registry=REGISTRY.new();host.add_child(registry)
 var waves:=Waves.new();host.add_child(waves)
 var driver:=Driver.new();host.add_child(driver);driver.waves=waves
 var setup:=Setup.new();host.add_child(setup)
 var friend:=Actor.new();friend.unit_id="friend";friend.team="team_alpha";host.add_child(friend);registry.register_unit(friend.unit_id,friend)
 var members:Dictionary={"friend":true}
 check(CAPTURE._unsupported_registry_reason(registry,members,driver,setup)=="","only declared crew preserves previous capture")
 var extra:=Actor.new();extra.unit_id="extra";extra.team="team_bravo";host.add_child(extra);registry.register_unit(extra.unit_id,extra)
 check(CAPTURE._unsupported_registry_reason(registry,members,driver,setup)=="mission_crew_unsupported","unowned different-team actor retains crew rejection")
 waves._enemy_units=[extra]
 check(CAPTURE._unsupported_registry_reason(registry,members,driver,setup)=="mission_enemy_unsupported","authored different-team actor gets safe mission restriction")
 for team in ["team_alpha", "", " team_bravo", null, 2]:
  extra.team=team
  check(CAPTURE._unsupported_registry_reason(registry,members,driver,setup)=="mission_crew_unsupported","same or ambiguous actor team remains fail-closed: "+str(team))
 extra.team="team_bravo"
 for owner_team in ["", " team_alpha", null, 2, "team_other"]:
  driver.friendly_team_id=owner_team
  check(CAPTURE._unsupported_registry_reason(registry,members,driver,setup)=="mission_crew_unsupported","ambiguous or conflicting owner team remains fail-closed: "+str(owner_team))
 driver.friendly_team_id="team_alpha"
 var unknown:=Actor.new();unknown.unit_id="unknown";unknown.team="team_bravo";host.add_child(unknown);registry.register_unit(unknown.unit_id,unknown)
 check(CAPTURE._unsupported_registry_reason(registry,members,driver,setup)=="mission_crew_unsupported","mixed authored and unknown actors keep generic crew rejection")
 registry.unregister_unit("unknown")
 extra.queue_free()
 check(CAPTURE._unsupported_registry_reason(registry,members,driver,setup)=="mission_crew_unsupported","queued actor cannot be classified as a valid enemy")
 var msg:String=PROJECTION.blocked_text("mission_enemy_unsupported")
 check(msg.contains("Einsatzabschnitt") and msg.contains("letzte Spielstand") and not msg.to_lower().contains("gegner"),"message explains the safe save without revealing hidden actors")
 host.free();print("ENEMY_HINT_CLASSIFICATION ",passed,"/",failed);quit(1 if failed else 0)

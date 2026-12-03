extends SceneTree
## Reads only the non-game evidence file produced by the real rescue probe.
## This is not a game Continue and does not change any campaign checkpoint.
const ISO=preload("res://scripts/tests/review2_isolated_user_guard.gd")
const HOME3=preload("res://scripts/meta/campaign_home_systems_binding.gd")
const PREPARED=preload("res://scripts/core/campaign_grounded_systems_candidate.gd")
const COMBAT=preload("res://scripts/core/space_combat_state.gd")
const V4=preload("res://scripts/meta/campaign_v4_solo_slot.gd")
const OLD=["user://campaigns/introduction/checkpoint_v1.json","user://campaigns/introduction/active_checkpoint_v1.json","user://campaigns/introduction/pending_total_loss_v1.json"]
var passed:=0
var failed:=0
func _init()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
 if ok:passed+=1
 else:failed+=1
 print("PASS " if ok else "FAIL ",label)
func run()->void:
 if not ISO.verdict_from_environment().get("ok",false) or OS.get_environment("SB_GROUNDED_EVIDENCE")!="1":quit(2);return
 var home_hash:=FileAccess.get_sha256(V4.HOME_PATH)
 var intro:Array=[]
 for path in OLD:intro.append(FileAccess.get_sha256(path))
 var path:="user://grounded_candidate_evidence.json"
 var evidence_hash:=FileAccess.get_sha256(path)
 if home_hash.is_empty() or evidence_hash.is_empty():quit(2);return
 var data:Variant=JSON.parse_string(FileAccess.get_file_as_string(path))
 var restored:Dictionary=HOME3.prepare_persisted(data) if data is Dictionary else {}
 check(restored.get("ok",false),"fresh process validates live evidence and rebuilds detached owners")
 if restored.get("ok",false):
  check(restored.ship_systems.ships.get("dropship_1",{}).get("state",{}).get("hull")==1.0,"natural hull remains 1/100")
  check(restored.ship_systems.unknown_craft_ids==["campaign_buccaneer_01"],"second ship remains explicitly unknown")
  var combat=COMBAT.new()
  var candidate:Dictionary=PREPARED.prepare(combat,restored.fleet,restored.equipment,restored.ship_systems)
  check(candidate.get("ok",false) and combat._install_grounded_systems_candidate(candidate.prepared,restored.fleet,restored.equipment).get("ok",false),"fresh detached combat owner accepts validated block")
  if candidate.get("ok",false):PREPARED.release(candidate.prepared)
  check(combat.get_ground_ship_systems("dropship_1").get("state",{}).get("hull")==1.0,"fresh combat owner retains natural hull")
 var after:Array=[]
 for old_path in OLD:after.append(FileAccess.get_sha256(old_path))
 check(FileAccess.get_sha256(V4.HOME_PATH)==home_hash and after==intro and FileAccess.get_sha256(path)==evidence_hash,"campaign and evidence files remain byte-identical")
 print("GROUNDED_EVIDENCE_FRESH %d/%d"%[passed,failed]);quit(1 if failed else 0)

extends SceneTree
const GUARD=preload("res://scripts/tests/review2_isolated_user_guard.gd")
const SLOT=preload("res://scripts/meta/campaign_v4_solo_slot.gd")
const STORE=preload("res://scripts/meta/campaign_checkpoint_store.gd")
func _init()->void:call_deferred("run")
func run()->void:
 if not GUARD.verdict_from_environment().get("ok",false):quit(2);return
 var expected:Variant=JSON.parse_string(FileAccess.get_file_as_string("user://v4_solo_expected.json"))
 if not expected is Dictionary:print("V4_SOLO_RESTART missing fixture");quit(2);return
 var home_hash:=FileAccess.get_sha256(SLOT.HOME_PATH)
 var candidate:Dictionary=SLOT.load_candidate()
 var ok:bool=candidate.get("ok",false) and candidate.get("requires_outer_restore",false) and candidate.get("candidate",{}).get("version")==4 and home_hash==expected.get("hash","")
 if ok:
  var fleet:Variant=candidate.candidate.fleet
  ok=fleet.get_craft_snapshot(String(expected.ship)).get("system_version")==4 and candidate.payload.system_binding.fingerprint==expected.fingerprint
 var old:Dictionary=STORE.load_checkpoint(SLOT.HOME_PATH)
 ok=ok and not old.get("ok",false) and FileAccess.get_sha256(SLOT.HOME_PATH)==home_hash
 print("V4_SOLO_RESTART ","PASS" if ok else "FAIL")
 quit(0 if ok else 1)

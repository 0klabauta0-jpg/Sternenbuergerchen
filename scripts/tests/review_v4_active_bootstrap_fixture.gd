extends SceneTree
## Consumes only a fixture captured from the real V4 flight in the same isolated profile.
const GUARD=preload("res://scripts/tests/review2_isolated_user_guard.gd")
const SLOT=preload("res://scripts/meta/campaign_v4_solo_slot.gd")
const HOME=preload("res://scripts/meta/campaign_checkpoint_store.gd")
var passed:=0
var failed:=0
func check(ok:bool,label:String)->void:
 if ok:passed+=1
 else:failed+=1
 print("PASS " if ok else "FAIL ",label)
func _init()->void:call_deferred("run")
func run()->void:
 if not GUARD.verdict_from_environment().get("ok",false):quit(2);return
 var source:Variant=JSON.parse_string(FileAccess.get_file_as_string("user://v4_active_capture_fixture.json"))
 var home:Dictionary=HOME.load_checkpoint_bound(SLOT.HOME_PATH)
 if not source is Dictionary or not home.get("ok",false):printerr("genuine V4 capture and home required");quit(2);return
 var payload:Dictionary={"schema":"campaign_active_checkpoint.v4","system_binding":home.payload.system_binding.duplicate(true),"components":source}
 var boot:Variant=load("res://scripts/mission/campaign_active_bootstrap_validation.gd")
 if not boot.has_method("validate_v4"):
  check(false,"explicit V4 bootstrap exists")
 else:
  check(boot.call("validate_v4",payload).get("ok",false),"real captured V4 mission passes bound bootstrap")
  check(not boot.call("validate",payload).get("ok",false),"legacy bootstrap refuses V4 envelope")
  var altered:=payload.duplicate(true);altered.system_binding.fingerprint="0".repeat(64)
  check(not boot.call("validate_v4",altered).get("ok",false),"foreign catalog fingerprint rejected")
  altered=payload.duplicate(true);altered.components.home_sha256="0".repeat(64)
  check(not boot.call("validate_v4",altered).get("ok",false),"foreign home hash rejected")
 print("V4_ACTIVE_BOOTSTRAP %d/%d"%[passed,failed]);quit(1 if failed else 0)

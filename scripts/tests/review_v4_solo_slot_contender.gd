extends SceneTree
const GUARD=preload("res://scripts/tests/review2_isolated_user_guard.gd")
const SLOT=preload("res://scripts/meta/campaign_v4_solo_slot.gd")
func _init()->void:call_deferred("run")
func run()->void:
 if not GUARD.verdict_from_environment().get("ok",false):quit(2);return
 var result:Dictionary=SLOT.load_candidate()
 var reason:=String(result.get("reason",""))
 print("V4_SOLO_CONTENDER ",reason)
 quit(0 if reason=="checkpoint_write_locked" else 1)

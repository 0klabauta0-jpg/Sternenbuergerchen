extends "res://scripts/tests/campaign_legacy_satellite_boarding_verifier.gd"
## Real V4 route probe in an explicitly isolated profile; no runtime-state shortcuts.
const ISOLATED=preload("res://scripts/tests/review2_isolated_user_guard.gd")
func _configure_entry()->void:
 if not ISOLATED.verdict_from_environment().get("ok",false):
  printerr("isolated user profile required")
  quit(2)
  return
 var result:Dictionary=START.request_v4_solo_experimental(self,"new")
 _check(result.get("ok",false),"V4 experimental real route requested")

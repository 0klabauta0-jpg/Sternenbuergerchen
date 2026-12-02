extends SceneTree
const GUARD = preload("res://scripts/tests/review2_isolated_user_guard.gd")
const STORE = preload("res://scripts/meta/player_roster_store.gd")
func _init() -> void:
	if not GUARD.verdict_from_environment().ok:
		quit(2)
		return
	var path := "user://review_exclusive_profile/roster_v1.json"
	var result: Dictionary = STORE.ensure_roster("new_seed", 6, "exclusive", path)
	var ok: bool = not result.ok and result.get("reason", "") == "existing_profile_invalid"
	print("REVIEW_EXCLUSIVE_PROFILE %s" % ["PASS" if ok else "FAIL"])
	quit(0 if ok else 1)

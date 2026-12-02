extends SceneTree

const GUARD = preload("res://scripts/tests/review2_isolated_user_guard.gd")
const STORE = preload("res://scripts/meta/player_roster_store.gd")
const ROOT = "user://review_ensure_safety"
const PATH = ROOT + "/roster_v1.json"
var checks := 0
var failures := 0

func _init() -> void:
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL: ", label)

func _run() -> void:
	var isolated: Dictionary = GUARD.verdict_from_environment()
	if not isolated.ok:
		print("ISOLATION REFUSED: ", isolated.reason)
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(ROOT))
	var file := FileAccess.open(PATH, FileAccess.WRITE)
	file.store_string("[]")
	file.close()
	var before := FileAccess.get_sha256(PATH)
	var result: Dictionary = STORE.ensure_roster("new_seed", 6, "review_ensure", PATH)
	check(not result.ok and FileAccess.get_sha256(PATH) == before, "invalid existing profile is never replaced")
	var existing := STORE.reset_roster("existing_seed", 6, "review_ensure", PATH, false)
	check(existing.ok, "valid profile fixture")
	before = FileAccess.get_sha256(PATH)
	var lock := ProjectSettings.globalize_path(ROOT.path_join(".roster-write-lock"))
	check(DirAccess.make_dir_absolute(lock) == OK, "controlled first owner acquires lock")
	result = STORE.ensure_roster("another_seed", 6, "review_ensure", PATH)
	check(not result.ok and FileAccess.get_sha256(PATH) == before, "ensure rejects concurrent owner even when file exists")
	check(DirAccess.remove_absolute(lock) == OK, "test owner releases its lock")
	result = STORE.ensure_roster("another_seed", 6, "review_ensure", PATH)
	check(result.ok and result.roster.seed == "existing_seed", "retry observes previously saved profile")
	print("REVIEW_ENSURE_SAFETY checks=%d failures=%d" % [checks, failures])
	quit(0 if failures == 0 else 1)

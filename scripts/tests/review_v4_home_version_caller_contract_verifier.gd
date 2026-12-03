extends SceneTree
## Source contract complements the interleave test, which models the
## assignment because the static slot does not expose a pause hook.
const START_PATH := "res://scripts/meta/campaign_start_configuration.gd"
const EXPECTED := "var result: Dictionary = slot.save_from_live(flow, runtime, _v4_home_version)\n\t\tif result.get(\"ok\",false):\n\t\t\t_v4_home_version = String(result.get(\"written_version\", \"unreadable\"))"
const OLD_ASSIGNMENT := "_v4_home_version = slot.file_version()"
const NEW_ASSIGNMENT := "_v4_home_version = String(result.get(\"written_version\", \"unreadable\"))"

func _init() -> void:
	var source := FileAccess.get_file_as_string(START_PATH)
	var start := source.find("func save_home_checkpoint(")
	var end := source.find("\nfunc ", start + 1)
	var body := source.substr(start, end - start) if start >= 0 and end > start else ""
	var contract_ok := body.count(EXPECTED) == 1 and not body.contains(OLD_ASSIGNMENT)
	var reverted := body.replace(NEW_ASSIGNMENT, OLD_ASSIGNMENT)
	var regression_detected := reverted != body and (reverted.count(EXPECTED) != 1 or reverted.contains(OLD_ASSIGNMENT))
	print("PASS production caller consumes the returned version" if contract_ok else "FAIL production caller version contract")
	print("PASS old post-lease reread is rejected" if regression_detected else "FAIL old assignment was not detected")
	print("V4_HOME_VERSION_CALLER_CONTRACT %d/%d" % [int(contract_ok) + int(regression_detected), int(not contract_ok) + int(not regression_detected)])
	quit(0 if contract_ok and regression_detected else 1)

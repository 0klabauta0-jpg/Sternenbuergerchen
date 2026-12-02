extends SceneTree
## Second process for review_h2_active_continue_verifier, same throwaway profile.
const GUARD = preload("res://scripts/tests/review2_isolated_user_guard.gd")
const START = preload("res://scripts/meta/game_start_contract.gd")
const HOME = preload("res://scripts/meta/campaign_checkpoint_store.gd")
const ACTIVE = preload("res://scripts/meta/campaign_active_checkpoint_store.gd")
const FLOW = preload("res://scenes/meta/meta_layer_test.tscn")
var passed := 0
var failed := 0
func _init() -> void: call_deferred("run")
func check(ok: bool, label: String) -> bool:
	if ok: passed += 1
	else: failed += 1
	print("PASS: " if ok else "FAIL: ", label)
	return ok
func run() -> void:
	var guard: Dictionary = GUARD.verdict_from_environment()
	if not guard.ok: print("H2_ACTIVE_PROCESS refused: ", guard.reason); quit(2); return
	if not check(FileAccess.file_exists(ACTIVE.DEFAULT_PATH), "active checkpoint from previous process exists"):
		quit(1); return
	var home: Dictionary = HOME.load_checkpoint().get("payload", {})
	if not check(not home.is_empty() and not Dictionary(home.get("orbit_auto_disabled", {})).has("dropship_1"), "previous home checkpoint uses manual default"):
		quit(1); return
	OS.set_environment("CAMPAIGN_ACTIVE_TEST_ONLY", "1")
	OS.set_environment("CAMPAIGN_ACTIVE_TEST_ORBIT", "1")
	START.request_start(self, "campaign", "continue")
	var flow: Node = FLOW.instantiate()
	root.add_child(flow)
	current_scene = flow
	var deadline := Time.get_ticks_msec() + 180000
	while not flow.has_meta("campaign_active_restore_complete") and not flow.has_meta("campaign_active_restore_error") and Time.get_ticks_msec() < deadline:
		await process_frame
	var restored: bool = bool(flow.get_meta("campaign_active_restore_complete", false)) and is_instance_valid(flow.get("_active_mission"))
	check(restored, "actual active mission restored after process restart " + str(flow.get_meta("campaign_active_restore_error", {})))
	if restored:
		var adapter: Node = flow.get("_singleplayer_runtime")
		check(bool(adapter.call("get_space_travel_snapshot", "dropship_1").get("orbit_transit_automatic", false)), "active automatic choice overrides manual home after process restart")
	flow.queue_free(); await process_frame
	print("H2_ACTIVE_PROCESS passed=%d failed=%d" % [passed, failed])
	quit(1 if failed else 0)

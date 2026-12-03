extends SceneTree
## Fresh process on an isolated copy of the Home3 Active writer's real slot.
const GUARD = preload("res://scripts/tests/review2_isolated_user_guard.gd")
const START = preload("res://scripts/meta/game_start_contract.gd")
const SLOT = preload("res://scripts/meta/campaign_v4_solo_slot.gd")
const ATOMIC = preload("res://scripts/core/atomic_file_writer.gd")
const ACTIVE = preload("res://scripts/meta/campaign_active_checkpoint_store.gd")
const HOME = preload("res://scripts/meta/campaign_checkpoint_store.gd")
const LOCK = preload("res://scripts/meta/campaign_checkpoint_lock.gd")
const CODEC = preload("res://scripts/mission/checkpoint_value_codec.gd")
const FLOW = preload("res://scenes/meta/meta_layer_test.tscn")
const ACTION := "continue_home3_active"

var _passed := 0
var _failed := 0
var _flow: Node

func _init() -> void:
	call_deferred("_run")

func _check(ok: bool, label: String) -> bool:
	if ok: _passed += 1
	else: _failed += 1
	print("PASS " if ok else "FAIL ", label)
	return ok

func _run() -> void:
	if not GUARD.require_isolated_user_data(): return
	var before := _versions()
	if not before[1].begins_with("sha256:") or before[1] != OS.get_environment("SB_HOME3_ACTIVE_WRITTEN_VERSION") or before[2] != "missing":
		printerr("isolated natural Active file and expected written version required")
		quit(2)
		return
	_check(SLOT.load_candidate().get("reason") == "home3_active_unsupported", "previous V4 Continue still declines the new active format")
	_check(not START.request_start(self, "campaign", ACTION).get("ok", false), "the public campaign action cannot select the experimental restore")
	if not _check(START.request_v4_solo_experimental(self, ACTION).get("ok", false), "explicit experimental entry accepts a real Home3 active slot"):
		await _finish()
		return
	_flow = FLOW.instantiate()
	root.add_child(_flow)
	current_scene = _flow
	var start: Variant = _flow.get("_campaign_start")
	if not _check(is_instance_valid(start) and String(start.get("error_message")).is_empty(), "the detached startup owners validate: " + String(start.get("error_message") if is_instance_valid(start) else "missing owner")):
		await _finish()
		return
	var runtime: Node = _flow.get("_singleplayer_runtime")
	var simulation: Node = runtime.get("_simulation")
	var prior_combat: RefCounted = simulation.get("_space_combat_state")
	var saved: Dictionary = start.get("active_pending")
	var stale := OS.get_cmdline_user_args().has("--stale")
	var held := OS.get_cmdline_user_args().has("--held")
	var blocking: Dictionary = {}
	if stale:
		# Synthetic stale expectation after the actual startup read. No file or
		# gameplay value changes. Publication must not run with these versions.
		start.set("_v4_active_version", "sha256:" + "0".repeat(64))
	if held:
		blocking = LOCK.acquire_guarded([SLOT.HOME_PATH, SLOT.ACTIVE_PATH, SLOT.LOSS_PATH])
		_check(blocking.get("ok", false), "a separate caller claims the same lease after startup")
	var deadline := Time.get_ticks_msec() + 90000
	while Time.get_ticks_msec() < deadline and is_instance_valid(_flow) and not _flow.has_meta("campaign_active_restore_complete") and not _flow.has_meta("campaign_active_restore_error"):
		await process_frame
	var error: Variant = _flow.get_meta("campaign_active_restore_error", {}) if is_instance_valid(_flow) else {"reason":"flow_released"}
	if blocking.get("ok", false):
		_check(LOCK.release_guarded(blocking.handle), "the contender can release its own lease")
	if stale or held:
		var reason := "active_restore_checkpoint_changed" if stale else "checkpoint_write_locked"
		_check(error.get("reason") == reason and not error.get("publication_may_have_occurred", false), "the pending world is rejected before publication: " + str(error))
		_check(is_instance_valid(_flow) and _flow.get("_active_mission") == null and simulation.get("_space_combat_state") == prior_combat, "the failure leaves the actual world owners in place")
		_check(_versions() == before, "the rejected restore preserves the V4 and Introduction checkpoint bytes")
		await _finish()
		return
	if _check(is_instance_valid(_flow) and _flow.has_meta("campaign_active_restore_complete"), "fresh process publishes the restored mission and world: " + str(error)):
		var combat: RefCounted = simulation.get("_space_combat_state")
		var mission: Node = _flow.get("_active_mission")
		var fleet: RefCounted = runtime.get("_travel")
		_check(fleet.get_craft_snapshot("dropship_1").get("phase") == "surface" and _flow.call("get_mission_for_craft", "dropship_1") == mission, "the restored fleet and mission registry agree on the landed ship")
		_check(simulation.get("_singleplayer_space_travel_owner") == fleet, "the runtime and strategic Root now share the restored fleet")
		_check(combat != prior_combat, "the strategic Root publishes the prepared combat owner")
		var actor_registry: Node = mission.get_node("UnitRegistry")
		for id in saved.actors.actors:
			var expected := CODEC.decode_value(saved.actors.actors[id].payload)
			var actor := actor_registry.get_unit(id) as Node2D
			_check(expected.get("ok", false) and is_instance_valid(actor) and actor.call("get_health") == expected.value.vital.health_points and actor.call("get_vital_state") == expected.value.vital.state and actor.global_position.distance_to(Vector2(expected.value.position)) < 0.5,
				"the same person, health and position load for " + String(id))
		_check(combat.export_grounded_systems_stamp().get("unknown_craft_ids", []) == ["dropship_1"] and combat.get_ground_ship_systems("dropship_1").is_empty(), "the installed dormant partition preserves explicitly unknown systems")
		_check(combat.get_actor("dropship_1") == null and combat.get_inactive_actor("dropship_1") == null, "the surface restore does not invent a space actor")
		_check(not start.get("active_restore_in_progress"), "successful publication closes the restore gate")
	_check(_versions() == before, "Continue leaves the V4 and Introduction checkpoint bytes untouched")
	await _finish()

func _versions() -> Array:
	var values: Array = []
	for path: String in [SLOT.HOME_PATH, SLOT.ACTIVE_PATH, SLOT.LOSS_PATH, HOME.DEFAULT_PATH, ACTIVE.DEFAULT_PATH, HOME.PENDING_TOTAL_LOSS_PATH]:
		values.append(ATOMIC.file_version(path))
	return values

func _finish() -> void:
	if is_instance_valid(_flow): _flow.queue_free()
	await process_frame
	await process_frame
	print("V4_HOME3_ACTIVE_CONTINUE %d/%d" % [_passed, _failed])
	quit(1 if _failed else 0)

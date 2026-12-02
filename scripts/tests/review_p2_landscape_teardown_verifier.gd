extends SceneTree
const GUARD = preload("res://scripts/tests/review2_isolated_user_guard.gd")
const VIEW = preload("res://scripts/terrain/terrain_map_3d_view.gd")
class RingProbe:
	extends RefCounted
	var built_blocks: Dictionary = {}
	func take_tasks() -> Array: return []

var passed := 0
var failed := 0
func _init() -> void:
	if GUARD.require_isolated_user_data(): call_deferred("run")
func check(value: bool, label: String) -> void:
	if value: passed += 1
	else: failed += 1
	print("PASS " if value else "FAIL ", label)
func run() -> void:
	var script: Variant = load("res://scripts/terrain/terrain_map_3d_view.gd")
	if not script.get("_orphan_group_tasks") is Array:
		check(false, "owner accepts orphaned terrain group tasks")
		print("REVIEW_P2_TEARDOWN passed=%d failed=%d" % [passed, failed]); quit(1); return
	var view = VIEW.new()
	root.add_child(view)
	var ring := RingProbe.new()
	var child := Node3D.new()
	view.add_child(child)
	ring.built_blocks[Vector2i.ZERO] = child
	view.set("_kulisse_ring", ring)
	var task := WorkerThreadPool.add_task(func() -> void: OS.delay_msec(2000), false, "p2_teardown_single")
	var group := WorkerThreadPool.add_group_task(func(_index: int) -> void: OS.delay_msec(2000), 2, -1, false, "p2_teardown_group")
	view.set("_landscape_prep_stale", [task])
	view.set("_landscape_overview_stale", [{"task":group}])
	view.free()
	check(ring.built_blocks.is_empty(), "orphaned ring retains no scene-node references")
	check(VIEW._orphan_pool_tasks.has(task) and not WorkerThreadPool.is_task_completed(task), "view teardown hands off a still-running single job")
	var found_group := false
	for item: Dictionary in script.get("_orphan_group_tasks"):
		if int(item.get("task", -1)) == group: found_group = true
	check(found_group and not WorkerThreadPool.is_group_task_completed(group), "view teardown hands off a still-running group job")
	var deadline := Time.get_ticks_msec() + 15000
	while (not VIEW._orphan_pool_tasks.is_empty() or not script.get("_orphan_group_tasks").is_empty()) and Time.get_ticks_msec() < deadline:
		VIEW.drain_orphan_pool_tasks(false)
		await process_frame
	check(VIEW._orphan_pool_tasks.is_empty() and script.get("_orphan_group_tasks").is_empty(), "all orphaned jobs are eventually collected")
	var final_task := WorkerThreadPool.add_task(func() -> void: OS.delay_msec(200), false, "p2_final_single")
	var final_group := WorkerThreadPool.add_group_task(func(_index: int) -> void: OS.delay_msec(200), 2, -1, false, "p2_final_group")
	VIEW._orphan_pool_tasks.append(final_task)
	script.get("_orphan_group_tasks").append({"task":final_group})
	VIEW.drain_orphan_pool_tasks(true)
	check(VIEW._orphan_pool_tasks.is_empty() and script.get("_orphan_group_tasks").is_empty(), "final wait_all collects both job types")
	print("REVIEW_P2_TEARDOWN passed=%d failed=%d" % [passed, failed]); quit(1 if failed else 0)

extends SceneTree
const GUARD = preload("res://scripts/tests/review2_isolated_user_guard.gd")
const KULISSE: GDScript = preload("res://scripts/terrain/landscape_kulisse.gd")
const MAP = preload("res://scripts/terrain/terrain_map_data.gd")
const VIEW = preload("res://scripts/terrain/terrain_map_3d_view.gd")
var passed := 0
var failed := 0
func _init() -> void:
	if GUARD.require_isolated_user_data(): call_deferred("run")
func check(value: bool, label: String) -> void:
	if value: passed += 1
	else: failed += 1
	print("PASS " if value else "FAIL ", label)
func run() -> void:
	var map = MAP.load_from_file("res://maps/satellite_crash_site.json")
	if map == null: check(false, "satellite map loaded"); quit(1); return
	var view = VIEW.new()
	root.add_child(view)
	view.hide()
	view.set_authoring_markers_visible(false)
	await process_frame
	view.configure_terrain_resource_prefill(map)
	var deadline := Time.get_ticks_msec() + 120000
	while not bool(view.get("_p2_landscape_started")) and Time.get_ticks_msec() < deadline:
		await process_frame
	check(bool(view.get("_p2_landscape_started")), "optional worker preparation actually started")
	var cache: RefCounted = view.get("_terrain_resource_cache")
	view.cancel_terrain_resource_prefill()
	check(view.get_terrain_resource_preparation_snapshot().status == "cancelled", "cancel immediately blocks handoff")
	check(Dictionary(view.get("_p2_landscape_jobs")).is_empty(), "cancel detaches all optional jobs")
	check(cache != null and int(cache.get_debug_snapshot().get("landscape_prepared_chunks", -1)) == 0, "cancel discards every prepared array")
	view.queue_free()
	await process_frame
	var tasks: Array = VIEW._orphan_pool_tasks
	deadline = Time.get_ticks_msec() + 30000
	while not tasks.is_empty() and Time.get_ticks_msec() < deadline:
		VIEW.drain_orphan_pool_tasks(false)
		await process_frame
	check(tasks.is_empty(), "all orphaned pool jobs finish and are collected")
	if KULISSE.has_method("get_pending_preload_count"):
		var resource_deadline := Time.get_ticks_msec() + 30000
		while int(KULISSE.call("get_pending_preload_count")) > 0 and Time.get_ticks_msec() < resource_deadline:
			VIEW.drain_orphan_pool_tasks(false)
			await process_frame
		check(int(KULISSE.call("get_pending_preload_count")) == 0, "abgebrochene Kulissen-Vorladungen werden ohne Frame-Blockade abgeholt")
	else:
		check(false, "Kulissen-Vorladungen besitzen einen nachverfolgbaren nichtblockierenden Abholpfad")
	print("REVIEW_P2_CANCEL passed=%d failed=%d" % [passed, failed])
	quit(1 if failed else 0)

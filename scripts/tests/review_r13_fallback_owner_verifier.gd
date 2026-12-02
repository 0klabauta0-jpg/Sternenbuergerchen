extends SceneTree
const SCENE = preload("res://scenes/tests/mission_reactivity_test.tscn")
const LOG = preload("res://scripts/tactical/tactical_event_log.gd")
const PANEL = preload("res://scripts/ui/tactical_event_log_panel.gd")
var passed := 0
var failed := 0
func _init() -> void: call_deferred("run")
func check(ok: bool, label: String) -> void:
	if ok: passed += 1
	else: failed += 1
	print("PASS " if ok else "FAIL ", label)
func run() -> void:
	var scene = SCENE.instantiate(); root.add_child(scene)
	for frame in 5: await process_frame
	var controller: Node = scene.get_node("TacticalController")
	var owner = LOG.new()
	var densities := [
		{"active":true,"compact_line":"CONTACT"},
		{"active":true,"compact_line":"CONTACT","visibility_persistence_active":true,"visibility_persistence":{"event_log_short_text":"CONTACT FIRE: Test","event_log_map_label":"CONTACT FIRE"}},
	]
	var cases := [[], [{"event_id":"a","event_type":"needs_orders","created_msec":100,"short_text":"routine"}], [{"event_id":"b","event_type":"needs_orders","created_msec":200,"short_text":"CONTACT FIRE: existing"}]]
	for case_index in cases.size():
		owner.reset(); owner.ingest_events(cases[case_index])
		for density_index in densities.size():
			var density: Dictionary = densities[density_index]
			var projected: Dictionary = controller.call("_build_panel_projection_model", owner, density, {})
			var legacy: Dictionary = controller.call("_build_release_firefight_event_log_display_snapshot", owner.get_snapshot(), {}, density)
			var actual = PANEL.new(); root.add_child(actual)
			actual.call("set_projection_source", owner, PackedStringArray(), false, null, projected.model)
			var expected = PANEL.new(); root.add_child(expected)
			expected.set_event_entries(legacy.entries, PackedStringArray(), false)
			check(actual.get_rendered_event_entries()==expected.get_rendered_event_entries(), "Fallbackfall %d/%d entspricht Referenz" % [case_index,density_index])
			actual.queue_free(); expected.queue_free()
	scene.queue_free(); for frame in 3: await process_frame
	print("REVIEW_R13_FALLBACK_OWNER passed=%d failed=%d" % [passed, failed]); quit(1 if failed else 0)

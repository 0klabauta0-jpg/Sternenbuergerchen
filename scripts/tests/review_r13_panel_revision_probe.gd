extends SceneTree

const GUARD = preload("res://scripts/tests/review2_isolated_user_guard.gd")
const SCENE = preload("res://scenes/tests/mission_reactivity_test.tscn")

class CountingLog:
	extends "res://scripts/tactical/tactical_event_log.gd"
	var snapshot_reads := 0
	func get_snapshot(options: Dictionary = {}) -> Array:
		snapshot_reads += 1
		return super.get_snapshot(options)

var passed := 0
var failed := 0

func _init() -> void:
	if GUARD.require_isolated_user_data(): call_deferred("run")

func check(ok: bool, label: String) -> void:
	if ok: passed += 1
	else: failed += 1
	print("PASS " if ok else "FAIL ", label)

func run() -> void:
	var scene = SCENE.instantiate()
	root.add_child(scene)
	for index in 12: await process_frame
	var controller = scene.get_node_or_null("TacticalController")
	var panel = scene.get_node_or_null("TacticalUI/TacticalEventLogPanel")
	check(controller != null and panel != null, "echter Controller und Eventpanel vorhanden")
	if controller == null or panel == null:
		quit(1); return
	var log := CountingLog.new()
	controller.set("_tactical_event_log", log)
	log.ingest_events([{"event_id":"r13_panel_1", "event_type":"contact_report", "fireteam_id":"blue", "created_msec":1000, "short_text":"R13 contact", "detail_text":"R13", "map_label":"CONTACT"}])
	controller.call("_refresh_tactical_event_log_panel")
	var first_reads: int = log.snapshot_reads
	controller.call("_refresh_tactical_event_log_panel")
	check(first_reads > 0 and log.snapshot_reads == first_reads, "stilles Panel liest keine weitere vollstaendige Besitzerkopie")
	log.ingest_events([{"event_id":"r13_panel_2", "event_type":"contact_report", "fireteam_id":"blue", "created_msec":50000, "short_text":"R13 second", "detail_text":"R13 second", "map_label":"CONTACT"}])
	controller.call("_refresh_tactical_event_log_panel")
	var found := false
	for entry: Dictionary in panel.call("get_rendered_event_entries"):
		if String(entry.get("event_id", "")) == "r13_panel_2": found = true
	check(found, "neues Ereignis wird im echten Panel angezeigt")
	var snapshot: Dictionary = controller.call("get_live_tactical_event_log_feedback_snapshot")
	var entries: Array = snapshot.get("tactical_event_log", [])
	if not entries.is_empty(): entries[0]["short_text"] = "verfaelscht"
	var fresh: Dictionary = controller.call("get_live_tactical_event_log_feedback_snapshot")
	var fresh_entries: Array = fresh.get("tactical_event_log", [])
	check(not fresh_entries.is_empty() and String(fresh_entries[0].get("short_text", "")) != "verfaelscht", "externe Mutation aendert den Cache und Besitzer nicht")
	var replacement_log := CountingLog.new()
	replacement_log.ingest_events([{"event_id":"r13_replacement", "event_type":"objective_complete", "created_msec":70000, "short_text":"replacement"}])
	controller.set("_tactical_event_log", replacement_log)
	controller.call("_refresh_tactical_event_log_panel")
	var replacement_found := false
	for entry: Dictionary in panel.call("get_rendered_event_entries"):
		if String(entry.get("event_id", "")) == "r13_replacement": replacement_found = true
	check(replacement_found and replacement_log.snapshot_reads > 0, "ausgetauschter Besitzer invalidiert den Cache")
	scene.queue_free()
	for index in 3: await process_frame
	print("REVIEW_R13_PANEL passed=%d failed=%d" % [passed, failed])
	quit(1 if failed else 0)

extends SceneTree
const MISSION = preload("res://scenes/tests/mission_reactivity_test.tscn")
const LOG = preload("res://scripts/tactical/tactical_event_log.gd")
var passed := 0
var failed := 0
func _init() -> void: call_deferred("run")
func check(ok: bool, label: String) -> void:
	if ok: passed += 1
	else: failed += 1
	print("PASS " if ok else "FAIL ", label)
func run() -> void:
	var mission: Node = MISSION.instantiate()
	root.add_child(mission)
	await process_frame
	var controller: Node = mission.get_node("TacticalController")
	var log = LOG.new()
	if not log.has_method("build_projection_groups"):
		check(false, "Index gruppiert Kontakte vor Fensterauswahl")
		mission.queue_free(); await process_frame
		print("REVIEW_R13_GROUP_INDEX passed=%d failed=%d" % [passed, failed]); quit(1); return
	var input := []
	for i in 12:
		input.append({"event_id":"e%02d" % i, "event_type":"contact_report" if i < 10 else "status", "created_msec":1000 + i * 1200, "fireteam_id":"team" if i % 4 else "other", "unit_id":"unit", "short_text":"Kontakt"})
	log.ingest_events(input)
	var reference: Dictionary = controller.call("_dedupe_release_first_contact_display_entries", log.get_snapshot())
	var grouped: Dictionary = log.call("build_projection_groups", log.get_projection_index(), 5000)
	var expected := []
	for entry: Dictionary in reference.entries:
		expected.append({"event_id":entry.event_id, "repeat_count":entry.get("repeat_count", 0), "collapsed_event_ids":entry.get("collapsed_event_ids", [])})
	var actual := []
	for entry: Dictionary in grouped.entries:
		actual.append({"event_id":entry.event_id, "repeat_count":entry.get("repeat_count", 0), "collapsed_event_ids":entry.get("collapsed_event_ids", [])})
	check(expected == actual, "Kontaktketten und Zeitfenster entsprechen Originalprojektion")
	check(grouped.contact_group_count == reference.contact_group_count and grouped.collapsed_repeat_count == reference.collapsed_repeat_count, "Gruppen- und Wiederholungszahlen stimmen")
	var complete: Array = log.get_projection_window(grouped.entries, 0, grouped.entries.size(), log.get_revision())
	check(complete == reference.entries, "alle materialisierten Gruppen entsprechen den Originalmeldungen")
	var subset: Array = log.get_projection_window(grouped.entries, 1, 2, log.get_revision())
	check(subset == reference.entries.slice(1, 3), "begrenztes Fenster stimmt auch ueber Gruppenraender")
	mission.queue_free(); await process_frame
	print("REVIEW_R13_GROUP_INDEX passed=%d failed=%d" % [passed, failed]); quit(1 if failed else 0)

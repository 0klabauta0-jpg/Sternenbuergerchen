extends SceneTree
const LOG = preload("res://scripts/tactical/tactical_event_log.gd")
var passed := 0
var failed := 0
func _init() -> void: call_deferred("run")
func check(ok: bool, label: String) -> void:
	if ok: passed += 1
	else: failed += 1
	print("PASS " if ok else "FAIL ", label)
func run() -> void:
	var log = LOG.new()
	var events := []
	for i in 12:
		events.append({"event_id":"e%02d" % i, "event_type":"contact_report", "created_msec":1000, "fireteam_id":"team", "unit_id":"unit", "short_text":"CONTACT FIRE %s" % i})
	log.ingest_events(events)
	if not log.has_method("get_projection_index") or not log.has_method("get_entries_by_ids"):
		check(false, "Besitzer stellt Metadatenindex und gezielten Lesezugriff bereit")
		print("REVIEW_R13_OWNER_INDEX passed=%d failed=%d" % [passed, failed]); quit(1); return
	var index: Array = log.get_projection_index()
	check(index.size() == 12 and index[0].event_id == "e00" and index[11].event_id == "e11", "Zeitgleichstand behaelt aufsteigende ID-Reihenfolge")
	var selected: Array = log.get_entries_by_ids(["e09", "e01", "missing"])
	check(selected.size() == 2 and selected[0].event_id == "e09" and selected[1].event_id == "e01", "nur angeforderte bekannte IDs in gewuenschter Reihenfolge")
	selected[0].short_text = "MUTATED"
	index[1].short_text = "MUTATED"
	check(log.get_entries_by_ids(["e09"])[0].short_text != "MUTATED" and log.get_entries_by_ids(["e01"])[0].short_text != "MUTATED", "Index und Treffer koennen Besitzer nicht veraendern")
	if log.has_method("get_projection_window"):
		var groups: Dictionary = log.build_projection_groups(log.get_projection_index(), 5000)
		var window: Array = log.call("get_projection_window", groups.entries, 0, 1, log.get_revision())
		check(window.size() == 1 and int(window[0].repeat_count) == 12 and window[0].collapsed_event_ids.size() == 12, "Fenster kopiert nur angeforderte Meldung samt Gruppierung")
		window[0].collapsed_event_ids.clear()
		check(groups.entries[0].collapsed_event_ids.size() == 12, "Fensterdaten koennen Gruppenindex nicht veraendern")
	else:
		check(false, "Besitzer stellt gekapselten Fensterabruf bereit")
	var old_revision: int = log.get_revision()
	var old_groups: Array = log.build_projection_groups(log.get_projection_index(), 5000).entries
	log.configure({"max_entries": 3})
	check(log.call("get_projection_window", old_groups, 0, 1, old_revision).is_empty(), "veralteter Gruppenindex kann keine neuen Meldungen abrufen")
	check(log.get_projection_index().size() == 3 and log.get_entries_by_ids(["e00"]).is_empty(), "Kuerzen invalidiert den Index und alte IDs")
	log.reset()
	check(log.get_projection_index().is_empty() and log.get_entries_by_ids(["e11"]).is_empty(), "Reset leert Index und ID-Lookup")
	print("REVIEW_R13_OWNER_INDEX passed=%d failed=%d" % [passed, failed]); quit(1 if failed else 0)

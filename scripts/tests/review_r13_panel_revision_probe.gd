extends SceneTree

const GUARD = preload("res://scripts/tests/review2_isolated_user_guard.gd")
const SCENE = preload("res://scenes/tests/mission_reactivity_test.tscn")
const PANEL = preload("res://scripts/ui/tactical_event_log_panel.gd")

class CountingLog:
	extends "res://scripts/tactical/tactical_event_log.gd"
	var snapshot_reads := 0
	var max_window_request := 0
	var index_reads := 0
	var full_index_builds := 0
	var delta_reads := 0
	func _ensure_projection_index() -> void:
		full_index_builds += 1
		super._ensure_projection_index()
	func get_projection_id_delta(previous_revision: int) -> Dictionary:
		delta_reads += 1
		return super.get_projection_id_delta(previous_revision)
	func get_projection_index() -> Array:
		index_reads += 1
		return super.get_projection_index()
	func get_projection_window(groups: Array, offset: int, limit: int, expected_revision: int) -> Array:
		max_window_request = maxi(max_window_request, limit)
		return super.get_projection_window(groups, offset, limit, expected_revision)
	func get_snapshot(options: Dictionary = {}) -> Array:
		if int(options.get("limit", 0)) <= 0: snapshot_reads += 1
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
	var first_builds: int = int(controller.get("_panel_feedback_build_count"))
	controller.call("_refresh_tactical_event_log_panel")
	check(first_reads == 0 and log.snapshot_reads == 0 and log.full_index_builds == 0 and panel.get("_window_owner") == log, "stilles Panel verwendet ID-Index ohne vollstaendige Besitzer- oder Metadatenkopie")
	check(first_builds > 0 and int(controller.get("_panel_feedback_build_count")) == first_builds, "stilles Panel baut keine komplette Kontaktprojektion erneut")
	panel.call("set_event_entries", [], PackedStringArray(), false)
	controller.call("_refresh_tactical_event_log_panel")
	var restored := false
	for entry: Dictionary in panel.call("get_rendered_event_entries"):
		if String(entry.get("event_id", "")) == "r13_panel_1": restored = true
	check(restored, "externe Panelaktualisierung invalidiert den stillen Guard")
	var report: Dictionary = controller.call("get_release_firefight_real_window_findings_polish_snapshot")
	check(not Dictionary(report.get("event_log_display", {})).is_empty(), "expliziter Diagnosebericht behaelt den vollstaendigen Feedbackpfad")
	var index_before_add := log.index_reads
	var delta_before_add := log.delta_reads
	log.ingest_events([{"event_id":"r13_panel_2", "event_type":"contact_report", "fireteam_id":"blue", "created_msec":50000, "short_text":"R13 second", "detail_text":"R13 second", "map_label":"CONTACT"}])
	controller.call("_refresh_tactical_event_log_panel")
	check(log.index_reads == index_before_add and log.full_index_builds == 0 and log.delta_reads == delta_before_add + 1, "neue Revision uebernimmt nur geaenderte IDs ohne Metadatenvollkopie")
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
	check(replacement_found and replacement_log.snapshot_reads == 0 and panel.get("_window_owner") == replacement_log, "ausgetauschter Besitzer invalidiert den Cache")
	var history: Array = []
	for index in 24:
		history.append({"event_id":"history_%02d" % index, "event_type":"objective_complete", "fireteam_id":"blue" if index % 2 == 0 else "red", "created_msec":100000 + index * 1000, "short_text":"History %02d" % index})
	history.append({"event_id":"group_1", "event_type":"contact_report", "fireteam_id":"blue", "unit_id":"unit1", "created_msec":200000, "short_text":"contact"})
	history.append({"event_id":"group_2", "event_type":"contact_report", "fireteam_id":"blue", "unit_id":"unit1", "created_msec":201000, "short_text":"contact"})
	replacement_log.ingest_events(history)
	controller.set("_selected_fireteam_ids", PackedStringArray(["blue"]))
	panel.call("set_selected_only", true)
	controller.call("_refresh_tactical_event_log_panel")
	var filtered: Array = panel.call("get_rendered_event_entries")
	var wrong_team := false
	var old_blue := false
	var grouped := false
	for entry: Dictionary in filtered:
		if String(entry.get("fireteam_id", "")) == "red": wrong_team = true
		if String(entry.get("event_id", "")) == "history_00": old_blue = true
		if int(entry.get("repeat_count", 0)) == 2: grouped = true
	check(not wrong_team and old_blue, "Auswahlfilter behaelt alte passende Historie")
	check(grouped, "benachbarte Kontaktmeldungen bleiben gruppiert")
	var unchanged_revision: int = replacement_log.get_revision()
	controller.set("_selected_fireteam_ids", PackedStringArray(["red"]))
	controller.call("_refresh_tactical_event_log_panel")
	var red_entries: Array = panel.call("get_rendered_event_entries")
	var old_red := false
	var wrong_blue := false
	for entry: Dictionary in red_entries:
		if String(entry.get("event_id", "")) == "history_01": old_red = true
		if String(entry.get("fireteam_id", "")) == "blue": wrong_blue = true
	check(replacement_log.get_revision() == unchanged_revision and old_red and not wrong_blue, "Filterwechsel ohne Ereignisrevision aktualisiert die Historie")
	panel.call("set_selected_only", false)
	controller.call("_refresh_tactical_event_log_panel")
	for index in 3: await process_frame
	var scroll: ScrollContainer = panel.find_child("EventLogScroll", true, false)
	if scroll != null: scroll.scroll_vertical = 100000
	await process_frame
	check(scroll != null and scroll.get_v_scroll_bar().max_value > scroll.size.y and scroll.scroll_vertical > 0, "vollstaendige Historie bleibt scrollbar")
	replacement_log.ingest_events([{"event_id":"task_883_real_window_contact_fire_source_sync", "event_type":"needs_orders", "created_msec":9000000, "short_text":"reservierte Fremd-ID"}])
	controller.set("_release_first_exchange_visible_status_source_evidence", {"task_id":"TASK_876", "expires_msec":Time.get_ticks_msec() + 10000, "created_msec":Time.get_ticks_msec(), "compact_line":"FIRE LOS RANGE", "event_log_short_text":"CONTACT FIRE: Test", "event_log_map_label":"CONTACT FIRE"})
	var builds_before_active: int = int(controller.get("_panel_feedback_build_count"))
	var reads_before_active := replacement_log.snapshot_reads
	var index_before_active := replacement_log.index_reads
	replacement_log.max_window_request = 0
	controller.call("_refresh_tactical_event_log_panel")
	var active_applies: int = int(panel.get("_feedback_snapshot_apply_count"))
	for index in 5: await process_frame
	controller.call("_refresh_tactical_event_log_panel")
	check(int(controller.get("_panel_feedback_build_count")) == builds_before_active + 1 and replacement_log.index_reads == index_before_active, "unveraenderter aktiver Kontakt kopiert den Index nicht erneut")
	check(int(panel.get("_feedback_snapshot_apply_count")) == active_applies, "unveraenderter Kontakt baut das sichtbare Fenster nicht erneut")
	check(replacement_log.snapshot_reads == reads_before_active and panel.get("_window_owner") == replacement_log, "aktiver Kontaktpfad kopiert keine vollstaendige Besitzerhistorie")
	for index in 5: await process_frame
	check(replacement_log.max_window_request <= 5, "aktiver Kontakt materialisiert nur die sichtbaren Kontaktzeilen")
	var actual: Array = panel.call("get_rendered_event_entries")
	var full: Dictionary = controller.call("get_live_tactical_event_log_feedback_snapshot")
	var active_full: Dictionary = full.duplicate(true)
	var reference = PANEL.new()
	root.add_child(reference)
	reference.set_fireteam_display_labels(panel.get("_fireteam_display_labels"))
	reference.set_selected_only(panel.selected_only)
	reference.set_feedback_snapshot(full)
	check(actual == reference.get_rendered_event_entries(), "aktiver Kontakt und Fallback entsprechen vollstaendiger Referenzprojektion")
	reference.queue_free()
	var changed_source: Dictionary = Dictionary(controller.get("_release_first_exchange_visible_status_source_evidence")).duplicate(true)
	changed_source["event_log_short_text"] = "CONTACT FIRE: Geaendert"
	controller.set("_release_first_exchange_visible_status_source_evidence", changed_source)
	var reads_before_change: int = replacement_log.index_reads
	var builds_before_change: int = int(controller.get("_panel_feedback_build_count"))
	controller.call("_refresh_tactical_event_log_panel")
	check(replacement_log.index_reads == reads_before_change and int(controller.get("_panel_feedback_build_count")) == builds_before_change + 1, "inhaltlich geaenderter Kontakt invalidiert die Projektion ohne Ownerkopie")
	var changed_actual: Array = panel.call("get_rendered_event_entries")
	active_full = controller.call("get_live_tactical_event_log_feedback_snapshot")
	var changed_reference = PANEL.new()
	root.add_child(changed_reference)
	changed_reference.set_fireteam_display_labels(panel.get("_fireteam_display_labels"))
	changed_reference.set_selected_only(panel.selected_only)
	changed_reference.set_feedback_snapshot(active_full)
	check(changed_actual == changed_reference.get_rendered_event_entries(), "geaenderter Kontakt entspricht der vollstaendigen Referenz")
	changed_reference.queue_free()
	controller.set("_release_first_exchange_visible_status_source_evidence", {"task_id":"TASK_876", "expires_msec":1, "compact_line":"FIRE LOS RANGE"})
	controller.call("_refresh_tactical_event_log_panel")
	check(Dictionary(controller.get("_release_first_exchange_visible_status_source_evidence")).is_empty(), "abgelaufene Statusquelle wird ohne neue Ereignisrevision entfernt")
	actual = panel.call("get_rendered_event_entries")
	full = controller.call("get_live_tactical_event_log_feedback_snapshot")
	var expired_reference = PANEL.new()
	root.add_child(expired_reference)
	expired_reference.set_fireteam_display_labels(panel.get("_fireteam_display_labels"))
	expired_reference.set_selected_only(panel.selected_only)
	expired_reference.set_feedback_snapshot(active_full)
	expired_reference.set_feedback_snapshot(full)
	check(actual == expired_reference.get_rendered_event_entries(), "abgelaufener Kontakt entspricht ebenfalls der vollstaendigen Referenz")
	expired_reference.queue_free()
	var gap_log := CountingLog.new()
	gap_log.configure({"max_entries":5})
	gap_log.ingest_events([{"event_id":"seed","event_type":"needs_orders","created_msec":1,"short_text":"seed"}])
	controller.set("_tactical_event_log", gap_log)
	controller.call("_refresh_tactical_event_log_panel")
	for index in 70:
		gap_log.ingest_events([{"event_id":"gap_%02d" % index,"event_type":"needs_orders","created_msec":1000+index,"short_text":"gap"}])
	controller.call("_refresh_tactical_event_log_panel")
	var gap_entries: Array = panel.call("get_rendered_event_entries")
	check(gap_entries.size()==5 and gap_entries[0].event_id=="gap_69" and gap_log.index_reads==0 and gap_log.full_index_builds==0, "Revisionsluecke und Kuerzung rekonstruieren nur den ID-Index")
	gap_log.reset()
	gap_log.ingest_events([{"event_id":"gap_69","event_type":"needs_orders","created_msec":9000,"short_text":"neuer Inhalt"}])
	controller.call("_refresh_tactical_event_log_panel")
	gap_entries = panel.call("get_rendered_event_entries")
	check(gap_entries.size()==1 and gap_entries[0].short_text=="neuer Inhalt", "Reset und wiederverwendete ID aktualisieren das echte Panel")
	scene.queue_free()
	for index in 3: await process_frame
	print("REVIEW_R13_PANEL passed=%d failed=%d" % [passed, failed])
	quit(1 if failed else 0)

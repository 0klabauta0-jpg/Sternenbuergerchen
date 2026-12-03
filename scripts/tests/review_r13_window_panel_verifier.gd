extends SceneTree
const LOG = preload("res://scripts/tactical/tactical_event_log.gd")
const PANEL = preload("res://scripts/ui/tactical_event_log_panel.gd")
const MODEL = preload("res://scripts/tactical/tactical_event_projection.gd")
class CountingLog:
	extends "res://scripts/tactical/tactical_event_log.gd"
	var max_window_request := 0
	var window_reads := 0
	var full_snapshot_reads := 0
	func get_snapshot(options: Dictionary = {}) -> Array:
		full_snapshot_reads += 1
		return super.get_snapshot(options)
	func get_projection_window(groups: Array, offset: int, limit: int, expected_revision: int) -> Array:
		window_reads += 1
		max_window_request = maxi(max_window_request, limit)
		return super.get_projection_window(groups, offset, limit, expected_revision)
var passed := 0
var failed := 0
func _init() -> void: call_deferred("run")
func check(ok: bool, label: String) -> void:
	if ok: passed += 1
	else: failed += 1
	print("PASS " if ok else "FAIL ", label)
func visible_anchor(panel: Control) -> Dictionary:
	var groups: Array = panel.get("_window_groups")
	var ids: Array = panel.get("_window_group_ids") if panel.get("_window_group_ids") != null else []
	var heights: Array = panel.get("_window_heights")
	var scroll: ScrollContainer = panel.get("_scroll")
	var cursor := 0.0
	for idx in groups.size():
		var span := float(heights[idx]) + 3.0
		if cursor + span > scroll.scroll_vertical: return {"id":ids[idx] if ids.size() == groups.size() else groups[idx].event_id, "offset":float(scroll.scroll_vertical) - cursor}
		cursor += span
	return {}
func run() -> void:
	var owner = CountingLog.new()
	owner.configure({"max_entries": 150})
	var events := []
	for i in 100:
		events.append({"event_id":"e%03d" % i, "event_type":"needs_orders", "created_msec":1000 + i * 1000, "fireteam_id":"blue" if i % 2 == 0 else "red", "short_text":"Eine lange umgebrochene Meldung fuer die gemessene Fensterhoehe und den Scrollpfad" if i % 3 == 0 else "Kurze Meldung"})
	owner.ingest_events(events)
	var panel = PANEL.new()
	panel.size = Vector2(360,220)
	root.add_child(panel)
	await process_frame
	if not panel.has_method("set_projection_source"):
		check(false, "Panel kann einen gruppierten Ownerindex fenstern")
		panel.queue_free(); await process_frame
		print("REVIEW_R13_WINDOW_PANEL passed=%d failed=%d" % [passed, failed]); quit(1); return
	panel.call("set_projection_source", owner, PackedStringArray())
	for i in 5: await process_frame
	var list: VBoxContainer = panel.get("_entry_list")
	var scroll: ScrollContainer = panel.get("_scroll")
	check(list.get_child_count() < 30, "nur sichtbare Zeilen und Puffer als Controls")
	check(owner.max_window_request < 30 and owner.full_snapshot_reads == 0, "regulaerer Panelpfad kopiert nur sichtbare Meldungen und Puffer")
	print("REVIEW_R13_WINDOW_COUNTS history=", events.size(), " controls=", list.get_child_count(),
		" window_request=", owner.max_window_request, " full_snapshots=", owner.full_snapshot_reads)
	var geometry_matches := true
	var groups: Array = panel.get("_window_groups")
	var heights: Array = panel.get("_window_heights")
	for row in list.get_children():
		if not row.has_node("EventTextLabel"): continue
		var id: String = String(row.name).trim_prefix("EventLogRow_")
		for idx in groups.size():
			if groups[idx].event_id == id and absf(row.size.y - float(heights[idx])) > 0.1: geometry_matches = false
	check(geometry_matches, "Fensterhoehen stimmen mit tatsaechlicher Control-Geometrie")
	var reads_before_small_scroll: int = owner.window_reads
	scroll.scroll_vertical = 1
	for i in 3: await process_frame
	check(owner.window_reads == reads_before_small_scroll, "kleine Scrollaenderung ohne neuen Sichtbereich kopiert keine Meldungen")
	scroll.scroll_vertical = 0
	for i in 3: await process_frame
	var top: Dictionary = panel.get_panel_snapshot()
	check(top.first_event_id == "e099" and top.rendered_entry_count == 100, "Debugsnapshot behaelt vollstaendige Historie und neueste Meldung")
	scroll.scroll_vertical = int(scroll.get_v_scroll_bar().max_value)
	for i in 5: await process_frame
	var bottom: Dictionary = panel.get_panel_snapshot()
	check(bottom.window_first_event_id != top.window_first_event_id, "Scrollen erreicht aeltere Eintraege")
	check(list.get_child_count() < 30, "Scrollende behaelt begrenzte Controls")
	scroll.scroll_vertical = int(scroll.get_v_scroll_bar().max_value / 2.0)
	for i in 5: await process_frame
	var anchor_before := visible_anchor(panel)
	owner.ingest_events([{"event_id":"new", "event_type":"needs_orders", "created_msec":200000, "fireteam_id":"blue", "short_text":"Neu"}])
	panel.call("set_projection_source", owner, PackedStringArray())
	for i in 5: await process_frame
	var anchor_after := visible_anchor(panel)
	check(not anchor_before.is_empty() and anchor_after.get("id") == anchor_before.get("id") and absf(float(anchor_after.get("offset", 0)) - float(anchor_before.get("offset", 0))) <= 1.0, "neue Ereignisse erhalten sichtbare Zeile und relative Scrollposition")
	var resize_anchor := visible_anchor(panel)
	panel.size = Vector2(280, 220)
	for i in 5: await process_frame
	check(visible_anchor(panel).get("id") == resize_anchor.get("id"), "Groessenaenderung behaelt die sichtbare Zeile")
	geometry_matches = true
	groups = panel.get("_window_groups")
	heights = panel.get("_window_heights")
	for row in list.get_children():
		if not row.has_node("EventTextLabel"): continue
		var id: String = String(row.name).trim_prefix("EventLogRow_")
		for idx in groups.size():
			if groups[idx].event_id == id and absf(row.size.y - float(heights[idx])) > 0.1: geometry_matches = false
	check(geometry_matches, "Fenstergroesse invalidiert die echten Zeilenhoehen")
	panel.call("set_projection_source", owner, PackedStringArray(["blue"]), true)
	for i in 5: await process_frame
	check(Array(panel.get("_window_groups")).size() == 51, "Teamfilter behaelt auch aeltere passende Meldungen")
	check(not String(panel.get("_window_first")).is_empty(), "Filterwechsel zeigt trotz Scrollposition eine gueltige Zeile")
	panel.set_selected_only(false)
	for i in 5: await process_frame
	check(Array(panel.get("_window_groups")).size() == 101, "Filterumschaltung stellt gesamte Historie wieder her")
	check(panel.get_rendered_event_entries().size() == 101, "Debugzugriff bleibt vollstaendig und explizit")
	var metadata := {}
	for entry: Dictionary in owner.get_projection_index(): metadata[entry.event_id] = entry
	var model = MODEL.new()
	model.configure(owner, owner.get_revision(), metadata)
	panel.call("set_projection_source", owner, PackedStringArray(), false, null, model)
	for i in 5: await process_frame
	check(panel.has_method("get_projection_model") and panel.call("get_projection_model") == model and panel.get_rendered_event_entries().size() == 101 and list.get_child_count() < 30, "gekapselter Gruppenbesitzer liefert vollstaendigen Debugvertrag bei begrenztem Fenster")
	scroll.scroll_vertical = int(scroll.get_v_scroll_bar().max_value / 2.0)
	for i in 5: await process_frame
	var model_anchor := visible_anchor(panel)
	var measures_before: int = int(panel.get("_window_measure_build_count"))
	owner.ingest_events([{"event_id":"newer","event_type":"needs_orders","created_msec":300000,"short_text":"Neuer"}])
	metadata["newer"] = true
	model.configure(owner,owner.get_revision(),metadata)
	panel.call("set_projection_source", owner, PackedStringArray(), false, null, model)
	panel.call("set_projection_source", owner, PackedStringArray(["blue"]), false, null, model)
	for i in 5: await process_frame
	var coalesced_anchor := visible_anchor(panel)
	print("REVIEW_R13_COALESCED before=", model_anchor, " after=", coalesced_anchor)
	check(coalesced_anchor == model_anchor, "zwei Aktualisierungen vor dem Layout erhalten Zeile und Scrolloffset")
	check(int(panel.get("_window_measure_build_count")) <= measures_before + 1, "neue Revision misst nur die neue Zeile erneut")
	panel.apply_release_first_exchange_hud_density_fire_visual_polish({"active":true,"style_id":panel.RELEASE_FIRST_EXCHANGE_HUD_DENSITY_FIRE_VISUAL_POLISH_STYLE_ID,"event_log_max_visible_events":5})
	for i in 5: await process_frame
	check(panel.get_rendered_event_entries().size()==5, "Kontaktdichte begrenzt die bisherigen sichtbaren Eintraege")
	panel.apply_release_first_exchange_hud_density_fire_visual_polish({"active":false})
	for i in 5: await process_frame
	check(panel.get_rendered_event_entries().size()==102, "Deaktivierte Kontaktdichte gibt gesamte Historie wieder frei")
	var small = LOG.new()
	small.ingest_events([
		{"event_id":"a", "event_type":"needs_orders", "created_msec":2, "short_text":"Eine Zeile mit grenzwertiger Laenge fuer den letzten sichtbaren Teil"},
		{"event_id":"b", "event_type":"needs_orders", "created_msec":1, "short_text":"MMMMMMMMMMMMMMMMMMMMMMMMMMMMMMMMMMMMMMMMMMMM"},
	])
	panel.call("set_projection_source", small, PackedStringArray())
	scroll.scroll_vertical = 0
	for i in 5: await process_frame
	geometry_matches = true
	groups = panel.get("_window_groups")
	heights = panel.get("_window_heights")
	for row in list.get_children():
		if not row.has_node("EventTextLabel"): continue
		var id: String = String(row.name).trim_prefix("EventLogRow_")
		for idx in groups.size():
			if groups[idx].event_id == id and absf(row.size.y - float(heights[idx])) > 0.1: geometry_matches = false
	check(geometry_matches and not scroll.get_v_scroll_bar().visible, "Hoehen ohne Scrollbalken entsprechen echten Controls")
	var varied = LOG.new()
	var varied_events := []
	for i in 30:
		var words := ("Breite Worte Welle abcdef " if i % 2 == 0 else "LangUnunterbrochenerWortbestandteil")
		var message := words.repeat(1 + i % 5)
		if i % 7 == 0: message += "\nZweite Zeile"
		varied_events.append({"event_id":"v%02d" % i, "event_type":"needs_orders", "created_msec":i + 1, "short_text":message})
	varied.ingest_events(varied_events)
	panel.call("set_projection_source", varied, PackedStringArray())
	scroll.scroll_vertical = 0
	for i in 5: await process_frame
	geometry_matches = true
	for step in 6:
		scroll.scroll_vertical = roundi((scroll.get_v_scroll_bar().max_value - scroll.size.y) * float(step) / 5.0)
		for i in 3: await process_frame
		groups = panel.get("_window_groups")
		heights = panel.get("_window_heights")
		for row in list.get_children():
			if not row.has_node("EventTextLabel"): continue
			var id: String = String(row.name).trim_prefix("EventLogRow_")
			for idx in groups.size():
				if groups[idx].event_id == id and absf(row.size.y - float(heights[idx])) > 0.1: geometry_matches = false
	check(geometry_matches, "Textumbruch und harte Zeilenenden entsprechen ueber die ganze Historie den Controls")
	panel.size = Vector2(360, 220)
	for i in 5: await process_frame
	var wrapped_index := Array(panel.get("_window_group_ids")).find("v22")
	heights = panel.get("_window_heights")
	var wrapped_height := float(heights[wrapped_index])
	var wrapped_top := 0.0
	for index in wrapped_index:
		wrapped_top += float(heights[index]) + 3.0
	scroll.scroll_vertical = roundi(wrapped_top + wrapped_height - 1.0)
	for i in 5: await process_frame
	var wrapped_anchor := visible_anchor(panel)
	panel.size = Vector2(760, 220)
	for i in 5: await process_frame
	var unwrapped_height := float(Array(panel.get("_window_heights"))[wrapped_index])
	var unwrapped_anchor := visible_anchor(panel)
	print("REVIEW_R13_UNWRAP before=", wrapped_anchor, " height=", wrapped_height,
		" after=", unwrapped_anchor, " height=", unwrapped_height)
	check(wrapped_anchor.get("id") == "v22" and float(wrapped_anchor.get("offset", 0.0)) >= unwrapped_height + 3.0,
		"Breitentest setzt den alten Offset hinter das Ende der einzeiligen Meldung")
	check(unwrapped_anchor.get("id") == "v22" and float(unwrapped_anchor.get("offset", 0.0)) < unwrapped_height,
		"breiteres Fenster behaelt die beim Umbruch kuerzer gewordene Meldung")
	var empty = LOG.new()
	panel.collapse_when_empty = false
	panel.call("set_projection_source", empty, PackedStringArray())
	for i in 5: await process_frame
	check(panel.visible and list.has_node("EventLogEmptyLabel"), "leeres nicht eingeklapptes Panel behaelt seinen Hinweis")
	var feedback := {"tactical_event_log": [{"event_id": "snapshot", "short_text": "Meldung aus Feedback", "created_msec": 1}]}
	panel.set_feedback_snapshot(feedback)
	for i in 3: await process_frame
	check(list.has_node("EventLogRow_snapshot"), "Feedback-Snapshot zeigt die bisherige Meldung")
	panel.call("set_projection_source", varied, PackedStringArray())
	for i in 5: await process_frame
	check(not list.has_node("EventLogRow_snapshot"), "Index ersetzt die bisherige Feedback-Meldung")
	panel.set_feedback_snapshot(feedback)
	for i in 3: await process_frame
	var restored: Dictionary = panel.get_panel_snapshot()
	check(list.has_node("EventLogRow_snapshot") and restored.first_event_id == "snapshot"
		and restored.rendered_entry_count == 1, "identischer Feedback-Snapshot ersetzt den Index samt sichtbaren Zeilen")
	panel.queue_free(); await process_frame
	print("REVIEW_R13_WINDOW_PANEL passed=%d failed=%d" % [passed, failed]); quit(1 if failed else 0)

extends SceneTree
## Usability Mission 1, Paket A und B3–B6 (docs/tasks/USABILITY_M1_PAKET_A_2026_12_05.md). Kurzer Prüfer ohne Spielstart:
## Führungskette mit erfundenen Fakten (nur Lesen), Versorgungsterminal, Polisa-Auswahl, Sternkarten-Regeln, Ortsliste.
## Abschlusszeile: === RESULTS: N passed, M failed ===

const HINTS: GDScript = preload("res://scripts/meta/campaign_hint_arrows.gd")
const SERVICES: GDScript = preload("res://scripts/meta/singleplayer_services_presenter.gd")
const POLISA: GDScript = preload("res://scripts/ui/polisa_station_screen.gd")
const STAR_MAP: GDScript = preload("res://scripts/ui/star_map_screen.gd")
const NAVIGATION: GDScript = preload("res://scripts/ui/star_map_navigation_tree.gd")
const SUPPLY: GDScript = preload("res://scripts/core/singleplayer_supply_state.gd")
const ARROW: GDScript = preload("res://scripts/ui/campaign_hint_arrow.gd")
const PRESENTER: GDScript = preload("res://scripts/meta/campaign_tutorial_presenter.gd")
const HINT_PATH := "res://data/campaign_hint_arrows.json"
const CRAFT := "craft_1"

var _passed := 0
var _failed := 0


## Pfeil-Ersatz: merkt sich Text und Ziel (keine Darstellung).
class ArrowStub extends Control:
	var shown_text := ""
	var target := Rect2()
	var showing := false
	func set_card(_overline: String, _explain: String, _dismissable: bool) -> void: pass
	func show_at(rect: Rect2, text: String) -> void:
		target = rect; shown_text = text; showing = true
	func show_card(text: String) -> void:
		target = Rect2(); shown_text = text; showing = true
	func is_showing() -> bool: return showing
	func has_content() -> bool: return showing
	func hide_arrow() -> void:
		showing = false; shown_text = ""


## Befehlsweg-Ersatz fuer Versorgung und Polisa: merkt sich Befehle.
class AdapterStub extends Node:
	var requests: Array = []
	func request_operation(operation: String, payload: Dictionary = {}) -> Dictionary:
		requests.append([operation, payload])
		return {"ok": true}
	func get_snapshot() -> Dictionary:
		return {"crafts": [{"craft_id": CRAFT, "display_name": "Dropship 1", "craft_type": "dropship"}]}
	func get_polisa_snapshot() -> Dictionary:
		return {}


func _init() -> void:
	call_deferred("_run")


func _check(ok: bool, label: String) -> bool:
	if ok:
		_passed += 1
		print("PASS: ", label)
	else:
		_failed += 1
		print("FAIL: ", label)
	return ok


func _run() -> void:
	root.size = Vector2i(1920, 1080)
	await process_frame
	var all_hints: Array = Array(Dictionary(JSON.parse_string(FileAccess.get_file_as_string(HINT_PATH))).get("hints", []))
	await _hint_texts(all_hints)
	await _hint_chain(all_hints)
	await _services()
	await _polisa()
	_star_map_rules()
	_supply_texts()
	_polisa_status_line()
	await _card_slots()
	print("=== RESULTS: %d passed, %d failed ===" % [_passed, _failed])
	quit(1 if _failed else 0)


# --- Fuehrungskette ------------------------------------------------------------------------------------------------------

func _hint(all_hints: Array, id: String) -> Dictionary:
	for hint: Variant in all_hints:
		if hint is Dictionary and String((hint as Dictionary).get("id", "")) == id:
			return hint
	return {}


func _facts(job_status: Dictionary, busy: bool, space: Dictionary = {}, extra: Dictionary = {}) -> Dictionary:
	var jobs := {}
	for id: String in job_status:
		jobs[id] = {"status": job_status[id]}
	var facts := {
		"stage": 1,
		"runtime": {"campaign": {"jobs": jobs}, "supply": {"fuel_by_craft_id": {CRAFT: 70.0}, "fuel_capacity": 100.0}, "space_travel": space},
		"operations": {"selected_craft": {"id": CRAFT, "busy": busy, "pilot_id": "p", "has_payload": true, "pilot_aboard": true, "passenger_count": 1, "aboard_count": 1, "can_start": true},
			"fireteams": [{"members": [{"id": "u"}]}], "roster": [{"loadout": {"weapon_1": "pistol"}}]},
	}
	facts.merge(extra, true)
	return facts


func _engine(list: Array, arrow: ArrowStub) -> RefCounted:
	var engine: RefCounted = HINTS.new()
	engine.set("settings_path", "user://usability_m1_missing_settings.cfg")
	engine.set("poll_interval_msec", 0)
	engine.set("target_research_msec", 0)
	engine.call("attach_arrow", arrow)
	engine.call("configure", list)
	return engine


func _hint_texts(all_hints: Array) -> void:
	HINTS.reset_session_memory()
	var arrow := ArrowStub.new()
	root.add_child(arrow)
	var ui := Control.new()
	root.add_child(ui)
	# A1: Tankschritt nennt die Restmenge bis zum vollen Tank.
	var engine := _engine([_hint(all_hints, "refuel_ship")], arrow)
	engine.call("refresh", ui, _facts({"satellite_recovery": "accepted"}, false))
	_check(String(engine.call("get_active_text")).contains("noch 30") and String(engine.call("get_active_text")).to_lower().contains("voll"), "A1: Tankschritt nennt 'noch 30' bis voll ('%s')" % engine.call("get_active_text"))
	# B3: Landung ohne sichtbaren Knopf zeigt den Wartetext, mit Knopf dessen Satz.
	var panel := Control.new(); panel.name = "MissionDropshipPanel"; ui.add_child(panel)
	var set_lz := Button.new(); set_lz.name = "set_lz"; set_lz.size = Vector2(80, 30); set_lz.disabled = true; panel.add_child(set_lz)
	var drop := Button.new(); drop.name = "drop"; drop.size = Vector2(80, 30); drop.position.x = 100; drop.disabled = true; panel.add_child(drop)
	engine = _engine([_hint(all_hints, "m1_land")], arrow)
	var land_facts := _facts({"satellite_recovery": "accepted"}, true, {"phase": "surface"}, {"in_mission": true, "m_landed": false})
	engine.call("refresh", ui, land_facts)
	_check(String(engine.call("get_active_text")).contains("Bitte warten"), "B3: waehrend der Landung (Knoepfe gesperrt) 'Bitte warten' ('%s')" % engine.call("get_active_text"))
	set_lz.disabled = false
	engine.call("refresh", ui, land_facts)
	_check(engine.call("get_active_target") == set_lz and not String(engine.call("get_active_text")).contains("Bitte warten"), "B3: mit freiem 'Landezone wählen' zeigt der Pfeil dorthin")
	ui.queue_free(); arrow.queue_free()
	await process_frame
	# A5/A4: ferne Orte brauchen Doppelklick oder die Ortsliste; B5/B6: ein Weg, ein Wort.
	var polisa_jump: Dictionary = _hint(all_hints, "m1_polisa_jump")
	_check(String(polisa_jump.get("text", "")).contains("Doppelklick") and String(polisa_jump.get("text", "")).contains("Ortsliste"), "A5: Polisa-Sprung nennt Doppelklick und Ortsliste")
	_check(String(Dictionary(Array(polisa_jump.target)[1]).get("text", "")).contains("Eldaron"), "A5: Ziel 'Polisa' nennt den Orbit von Eldaron")
	# Playtest 06.12.2026 (Punkt 13): nach dem Einsatz direkt nach Polisa; kein Heimflug-Schritt, der Polisa-Teil braucht keinen Basisbesuch.
	_check(_hint(all_hints, "m1_fly_home").is_empty(), "P13: kein Schritt 'Rückflug zur Heimatbasis' vor Polisa")
	_check(not Array(polisa_jump.get("show_when", [])).has("chip_home_seen") and String(polisa_jump.get("text", "")).contains("Start"), "P13: Polisa-Sprung gilt direkt nach dem Einsatz und nennt Start")
	var secure: Dictionary = _hint(all_hints, "m1_secure_satellite")
	_check(not String(secure.get("text", "")).contains("Nehmen") and String(secure.get("text", "")).contains("Linksklick auf den Marker"), "B5: Datenaufnahme wie die Auftragskarte (Linksklick auf den Marker)")
	var lift: Dictionary = _hint(all_hints, "m1_lift")
	_check(String(lift.get("text", "")).contains("„Abheben“") and not String(lift.get("text", "")).contains("Rückzug"), "B6/P13: Abheben-Schritt nennt den Knopf 'Abheben'")


func _hint_chain(all_hints: Array) -> void:
	HINTS.reset_session_memory()
	var arrow := ArrowStub.new()
	root.add_child(arrow)
	var ui := Control.new()
	root.add_child(ui)
	var engine := _engine(all_hints, arrow)
	var orbits := {"satellite_crash": "neralis_orbit", "polisa": "polisa_orbit", "homebase": "moon_orbit"}
	# B3: Anflug laeuft ("Ortskarte wird geladen"): Warteschritt statt des erledigten Anflugschritts.
	engine.call("refresh", ui, _facts({"satellite_recovery": "accepted"}, true, {"phase": "approach", "orbit_id": "neralis_orbit", "location_orbits": orbits}))
	_check(String(engine.call("get_active_hint_id")) == "m1_loading", "B3: im Anflug gilt 'm1_loading' (aktiv '%s')" % engine.call("get_active_hint_id"))
	# Merker "Daten an der Basis" (chip_home_seen): einmal mit dem Schiff zuhause.
	engine.call("refresh", ui, _facts({"satellite_recovery": "pending_upload"}, false))
	var polisa_space := {"phase": "surface", "orbit_id": "polisa_orbit", "location_orbits": orbits}
	var pending := {"satellite_recovery": "pending_upload"}
	engine.call("refresh", ui, _facts(pending, true, {"phase": "approach", "orbit_id": "polisa_orbit", "location_orbits": orbits}))
	_check(String(engine.call("get_active_hint_id")) == "m1_polisa_loading", "B3: Anflug auf Polisa zeigt 'm1_polisa_loading' (aktiv '%s')" % engine.call("get_active_hint_id"))
	# A6/A8: ein Schritt je Handlung auf der Station.
	var steps: Array = [
		[{"m_landed": false}, "m1_polisa_land", "A6: vor der Landung 'Landeplatz wählen, dann Landen'"],
		[{"m_landed": true}, "m1_polisa_drop", "A8: gelandet, niemand draußen: 'Person absetzen'"],
		[{"m_landed": true, "m_terminal_walkable": true}, "m1_polisa_admin", "A8: Person draußen: 'Verwaltung öffnen'"],
		[{"m_landed": true, "m_terminal_walkable": true, "m_admin_open": true}, "m1_polisa_walk", "A8: Verwaltung offen: 'zum Datenterminal schicken'"],
		[{"m_landed": true, "m_terminal_ready": true, "m_admin_open": true}, "m1_upload", "A8: Person am Terminal: 'Hochladen'"],
	]
	var seen_texts: Array = []
	for step: Array in steps:
		var extra: Dictionary = {"in_mission": true}
		extra.merge(step[0], true)
		engine.call("refresh", ui, _facts(pending, true, polisa_space, extra))
		_check(String(engine.call("get_active_hint_id")) == String(step[1]), "%s (aktiv '%s')" % [step[2], engine.call("get_active_hint_id")])
		seen_texts.append(String(engine.call("get_active_text")))
	var upload_text: String = seen_texts[seen_texts.size() - 1]
	_check(not upload_text.contains("Verwaltung öffnen") and not upload_text.contains("Datenterminal"), "A8: der Hochlade-Schritt nennt nur das Hochladen ('%s')" % upload_text)
	# A9: Nach dem Hochladen (Schiff noch auf der Station) zuerst zurueck zur Basis, erst dort Mission 2.
	var done := {"satellite_recovery": "completed", "outpost_recovery": "offered"}
	engine.call("refresh", ui, _facts(done, true, polisa_space, {"in_mission": true, "m_landed": true}))
	_check(String(engine.call("get_active_hint_id")) == "m2_return_home", "A9: auf der Station gilt 'Zurück zur Heimatbasis' (aktiv '%s')" % engine.call("get_active_hint_id"))
	engine.call("refresh", ui, _facts(done, false, {"phase": "grounded"}))
	_check(String(engine.call("get_active_hint_id")) == "m2_accept", "A9: an der Basis folgt 'm2_accept' (aktiv '%s')" % engine.call("get_active_hint_id"))
	ui.queue_free(); arrow.queue_free()
	await process_frame


# --- Versorgungsterminal (A2, A7) ----------------------------------------------------------------------------------------

func _services_snapshot(selected: String, fuel: float) -> Dictionary:
	return {"singleplayer": {
		"mode": "campaign",
		"location_view": {"location_id": "homebase", "craft_id": selected},
		"crafts": [{"craft_id": CRAFT, "display_name": "Dropship 1", "craft_type": "dropship", "location_id": "homebase", "busy": false}],
		"supply": {"credits": 500, "fuel_by_craft_id": {CRAFT: fuel}, "fuel_capacity": 100.0, "fuel_price_per_unit": 1.0, "revision": 1},
		"service_contexts_by_craft_id": {CRAFT: {"location_id": "homebase", "craft_busy": false, "services": ["refuel", "trade"]}},
	}}


func _services() -> void:
	var adapter := AdapterStub.new()
	root.add_child(adapter)
	var state := {"selected": "", "fuel": 100.0}
	var provider := func() -> Dictionary: return _services_snapshot(String(state.selected), float(state.fuel))
	var handler := func(operation: String, payload: Dictionary = {}) -> Dictionary:
		adapter.requests.append([operation, payload])
		if operation == "select_location_view_craft":
			state.selected = String(payload.get("craft_id", ""))
		return {"ok": true}
	var services: Control = SERVICES.new()
	services.size = Vector2(900, 700)
	root.add_child(services)
	await process_frame
	services.call("configure", provider, handler)
	services.call("refresh")
	for i in 4:
		await process_frame
	services.call("refresh")
	# A7: genau ein Schiff am Ort: vorgewaehlt ueber den Auswahlbefehl.
	var selects: Array = adapter.requests.filter(func(entry: Array) -> bool: return String(entry[0]) == "select_location_view_craft" and String(Dictionary(entry[1]).get("craft_id", "")) == CRAFT)
	_check(selects.size() == 1, "A7: Versorgung wählt das einzige Schiff einmal vor (%d Befehle)" % selects.size())
	var selector: OptionButton = services.find_child("ServiceCraftSelector", true, false)
	_check(selector != null and selector.selected == 1 and selector.get_item_text(1) == "Dropship 1 · Pallasch", "A7: Auswahlfeld zeigt 'Dropship 1 · Pallasch' gewählt ('%s')" % (selector.get_item_text(selector.selected) if selector != null else "-"))
	# A2: Statuszeilen mit fester Hoehe; voller Tank sagt "Tank ist voll."
	var lock_note: Label = services.find_child("TerminalLockNote", true, false)
	var feedback: Label = services.find_child("ServiceFeedback", true, false)
	_check(lock_note != null and lock_note.autowrap_mode == TextServer.AUTOWRAP_OFF and lock_note.clip_text, "A2: Sperrgrund-Zeile bricht nicht um (feste Höhe)")
	_check(feedback != null and feedback.autowrap_mode == TextServer.AUTOWRAP_OFF and feedback.clip_text, "A2: Meldezeile bricht nicht um (feste Höhe)")
	_check(String(services.get("_fuel_lock_reason")) == "Tank ist voll.", "A2: voller Tank: 'Tank ist voll.' ('%s')" % services.get("_fuel_lock_reason"))
	state.fuel = 95.0
	services.call("refresh")
	_check(not String(services.get("_fuel_lock_reason")).contains("0.0") and not String(services.get("_fuel_lock_reason")).contains("Nur "), "A2: Sperrgrund ohne '0.0' ('%s')" % services.get("_fuel_lock_reason"))
	services.queue_free(); adapter.queue_free()
	await process_frame


# --- Polisa (A7) ---------------------------------------------------------------------------------------------------------

func _polisa() -> void:
	var adapter := AdapterStub.new()
	root.add_child(adapter)
	var station: Control = POLISA.new()
	station.set("_adapter", adapter)
	station.set("_snapshot", {"local_crafts": [{"craft_id": CRAFT, "name": "Dropship 1"}]})
	_check(String(station.call("craft_display_name", CRAFT, "Dropship 1")) == "Dropship 1 · Pallasch", "A7: Polisa nennt das Schiff wie die Basis ('%s')" % station.call("craft_display_name", CRAFT, "Dropship 1"))
	station.call("_auto_select_single_craft", {"local_crafts": [{"craft_id": CRAFT, "name": "Dropship 1"}], "craft_id": ""})
	await process_frame
	await process_frame
	var selects: Array = adapter.requests.filter(func(entry: Array) -> bool: return String(entry[0]) == "select_location_view_craft")
	_check(selects.size() == 1 and String(Dictionary(selects[0][1]).get("craft_id", "")) == CRAFT, "A7: Polisa wählt das einzige Schiff vor")
	station.call("_auto_select_single_craft", {"local_crafts": [{"craft_id": CRAFT, "name": "Dropship 1"}], "craft_id": ""})
	await process_frame
	_check(adapter.requests.size() == 1, "A7: Vorwahl nur einmal je Schiff (Spielerwahl bleibt)")
	station.free(); adapter.queue_free()
	await process_frame


# --- Sternkarte und Ortsliste (A4, A5) -----------------------------------------------------------------------------------

func _star_map_rules() -> void:
	var travel := {"orbit_id": "neralis_orbit", "location_orbits": {"satellite_crash": "neralis_orbit", "homebase": "moon_orbit"}}
	var done_job := {"selected_location_id": "satellite_crash", "jobs": {"satellite_recovery": {"location_id": "satellite_crash", "status": "pending_upload"}}}
	var open_job := {"selected_location_id": "satellite_crash", "jobs": {"satellite_recovery": {"location_id": "satellite_crash", "status": "active"}}}
	_check(bool(STAR_MAP.home_course_wanted("surface", "orbit", travel, done_job, true)), "A4: nach dem Abheben ohne offenen Auftrag steht der Heimkurs")
	_check(not bool(STAR_MAP.home_course_wanted("surface", "orbit", travel, open_job, true)), "A4: mit offenem Auftrag kein Heimkurs")
	_check(not bool(STAR_MAP.home_course_wanted("orbit", "orbit", travel, done_job, true)), "A4: nur beim Abheben (nicht bei jedem Takt im Orbit)")
	_check(not bool(STAR_MAP.home_course_wanted("surface", "orbit", travel, done_job, false)), "A4: ein vorgemerkter Kurs des Spielers bleibt")
	var polisa_travel := {"orbit_id": "neralis_orbit", "location_orbits": {"satellite_crash": "neralis_orbit", "homebase": "moon_orbit", "polisa": "eldaron_orbit"}}
	_check(String(STAR_MAP.auto_course_location("surface", "orbit", polisa_travel, done_job, true)) == "polisa", "P13: Daten an Bord (pending_upload): Kurs nach Polisa vorgemerkt")
	var done_closed := {"selected_location_id": "satellite_crash", "jobs": {"satellite_recovery": {"location_id": "satellite_crash", "status": "completed"}}}
	_check(String(STAR_MAP.auto_course_location("surface", "orbit", polisa_travel, done_closed, true)) == "homebase", "P13: ohne hochzuladende Daten bleibt der Heimkurs")
	_check(bool(NAVIGATION.course_allowed({"ok": true}, "orbit", "moon_orbit", "polisa_orbit")), "A5: ferner Ort in der Ortsliste setzt den Kurs")
	_check(not bool(NAVIGATION.course_allowed({"ok": true}, "orbit", "polisa_orbit", "polisa_orbit")), "A5: im eigenen Orbit gilt die normale Zielwahl")
	_check(not bool(NAVIGATION.course_allowed({"ok": false}, "orbit", "moon_orbit", "polisa_orbit")), "A5: gesperrter Ort setzt keinen Kurs")
	var tree: Tree = NAVIGATION.new()
	_check(tree.has_signal("course_requested"), "A5: Ortsliste meldet den Kurswunsch (Signal course_requested)")
	tree.free()


# --- Meldungen mit Umlauten (C6, Tanken/Ausruesten) ----------------------------------------------------------------------

func _supply_texts() -> void:
	var source: String = FileAccess.get_file_as_string("res://scripts/core/singleplayer_supply_state.gd")
	for bad: String in ["Betankung bestaetigt", "Ausruestung angelegt", "Kauf bestaetigt", "Tankkapazitaet"]:
		_check(not source.contains("\"" + bad), "C6: kein '%s' in den Versorgungsmeldungen" % bad)


# --- D9: Statuszeile der Polisa-Verwaltung ------------------------------------------------------------------------------

func _polisa_status_line() -> void:
	var station: Control = POLISA.new()
	var status := Label.new()
	station.set("_status", status)
	var walking := {"administration_terminal": {"ready": false, "can_walk": false, "message": "Anja Voss ist unterwegs zum Datenterminal."}}
	var arrived := {"administration_terminal": {"ready": true, "can_walk": false, "message": "Besatzung am Datenterminal."}}
	station.call("_clear_status_on_terminal_change", walking)
	status.text = "Anja Voss geht zum Datenterminal"
	station.call("_clear_status_on_terminal_change", walking)
	_check(status.text == "Anja Voss geht zum Datenterminal", "D9: gleicher Terminalzustand laesst die Vorgangsmeldung stehen")
	station.call("_clear_status_on_terminal_change", arrived)
	_check(status.text.is_empty(), "D9: neuer Terminalzustand raeumt die alte Meldung weg ('%s')" % status.text)
	status.free(); station.free()


# --- B1/B2: feste Ankerplaetze der Hinweiskarte -------------------------------------------------------------------------

func _card_slots() -> void:
	var slots: Array[String] = PRESENTER.CARD_SLOTS
	var none: Array[Rect2] = []
	var content := Vector2(260.0, 120.0)
	for view: Vector2 in [Vector2(1920.0, 1080.0), Vector2(1280.0, 720.0)]:
		var start := Rect2(view.x * 0.35, view.y - 90.0, view.x * 0.2, 34.0)
		var plate := Rect2(view.x * 0.6, view.y * 0.4, 120.0, 30.0)
		var a: Dictionary = ARROW.slot_layout(start, view, content, none, none, slots)
		var b: Dictionary = ARROW.slot_layout(plate, view, content, none, none, slots, String(a.get("slot", "")))
		var box_a := Rect2(a["box"])
		_check(bool(a.get("has_pointer", false)) and not box_a.intersects(start) and not box_a.intersects(Rect2(a["bounds"])), "B2 %dx%d: Pfeil am Ziel, Karte frei davon (Platz %s)" % [view.x, view.y, a.get("slot", "")])
		_check(Rect2(Vector2.ZERO, view).encloses(box_a), "B2 %dx%d: Karte liegt im Fenster" % [view.x, view.y])
		_check(String(a.get("slot", "")) == String(b.get("slot", "")), "B2 %dx%d: zwei Schritte, gleicher Platz (%s / %s)" % [view.x, view.y, a.get("slot", ""), b.get("slot", "")])
		# B1: ein Infofeld (z. B. Ziel/Etappe/Sprit oder ein Kartenschild) auf dem ersten Platz schiebt die Karte weiter.
		var info: Array[Rect2] = [Rect2(ARROW.slot_position("top_center", view, Vector2(content.x + 24.0, content.y + 20.0)) + Vector2(40.0, 30.0), Vector2(80.0, 20.0))]
		var c: Dictionary = ARROW.slot_layout(start, view, content, none, info, slots)
		_check(String(c.get("slot", "")) != "top_center" and not Rect2(c["box"]).intersects(info[0]), "B1 %dx%d: Karte weicht dem Infofeld aus (Platz %s)" % [view.x, view.y, c.get("slot", "")])
		# Bleibt der bisherige Platz frei, wechselt die Karte nicht zurueck.
		var d: Dictionary = ARROW.slot_layout(start, view, content, none, none, slots, String(c.get("slot", "")))
		_check(String(d.get("slot", "")) == String(c.get("slot", "")), "B2 %dx%d: freier bisheriger Platz bleibt (%s)" % [view.x, view.y, d.get("slot", "")])
	# Ueber einem offenen Fenster: Pfeil aus, Karte bleibt.
	var arrow: Control = ARROW.new()
	root.add_child(arrow)
	arrow.set("view_size_override", Vector2(1920.0, 1080.0))
	arrow.set("card_slots", slots)
	arrow.call("show_at", Rect2(40.0, 300.0, 160.0, 36.0), "Leute & Material öffnen")
	await process_frame
	_check(bool(arrow.call("is_showing")) and String(arrow.call("get_card_slot")) != "", "B2: Ankermodus zeigt Pfeil und Karte")
	arrow.set("suppress_pointer", true)
	arrow.call("refresh_layout")
	_check(not bool(arrow.call("is_showing")) and bool(arrow.call("has_content")) and Rect2(arrow.call("get_card_rect")).has_area(), "B2: Pfeil unterdrueckt (Fenster offen), Karte bleibt sichtbar")
	_check(Rect2(arrow.call("get_target_rect")).has_area(), "B2: Ziel bleibt bekannt (Eckwinkel am Leisteneintrag)")
	arrow.queue_free()
	await process_frame

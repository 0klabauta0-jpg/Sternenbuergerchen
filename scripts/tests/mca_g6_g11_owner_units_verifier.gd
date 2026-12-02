extends SceneTree
## MCA G6-G11 (01.12.2026): Owner-Test ohne Szene fuer die fuenf vorbereiteten Owner der Missionscontroller-Aufteilung.
## Prueft Laden, Instanziieren und die Kernablaeufe der Commands. Der Controller benutzt die Owner zum Zeitpunkt der
## Uebergabe noch NICHT (siehe docs/tasks/MISSIONSCONTROLLER_AUFTEILUNG_G6_G11_2026_12_01.md).
## Start: godot_console.exe --headless --path . -s scripts/tests/mca_g6_g11_owner_units_verifier.gd
const DEPARTURE := "res://scripts/mission/mission_departure_state.gd"
const DIRECT := "res://scripts/mission/mission_direct_unit_orders.gd"
const CARDS := "res://scripts/mission/mission_dropship_cards_state.gd"
const PLANS := "res://scripts/tactical/mission_order_plan_store.gd"
const EXEC := "res://scripts/tactical/fireteam_execution_state.gd"
var passed := 0
var failed := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, label: String) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
		print("FAIL " + label)


func _new(path: String) -> RefCounted:
	var script: GDScript = load(path)
	_check(script != null and script.can_instantiate(), "laedt: " + path)
	return script.new() if script != null and script.can_instantiate() else null


func _run() -> void:
	_departure(_new(DEPARTURE))
	_direct(_new(DIRECT))
	_cards(_new(CARDS))
	_plans(_new(PLANS))
	_exec(_new(EXEC))
	print("MCA_G6_G11_OWNER passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 else 0)


func _departure(d: RefCounted) -> void:
	if d == null:
		return
	_check(not d.get_campaign_departure_gate().is_valid(), "G8: ohne gesetzte Pruefung ungueltiges Callable")
	d.set_campaign_departure_gate(Callable(self, "_check"))
	_check(d.get_campaign_departure_gate().is_valid(), "G8: gesetzte Abflug-Pruefung lesbar")
	_check(d.press_retreat("a", "s1", "Text 1", 1000) == d.PRESS_ARMED, "G8: erster Druck stellt die Rueckfrage")
	_check(d.is_retreat_armed("a", 1100) and d.get_retreat_text("a") == "Text 1", "G8: Rueckfrage laeuft mit eigenem Text")
	_check(d.press_retreat("a", "s1", "Text 1", 1200) == d.PRESS_TOO_SOON, "G8: zweiter Druck vor 0,4 s zaehlt nicht")
	_check(d.press_retreat("a", "s2", "Text 2", 1300) == d.PRESS_ARMED and d.get_retreat_text("a") == "Text 2", "G8: geaenderte Schrittliste ist eine neue Rueckfrage")
	_check(d.press_retreat("a", "s2", "Text 2", 1300 + 500) == d.PRESS_CONFIRMED, "G8: zweiter Druck nach der Mindestpause bestaetigt")
	_check(not d.is_retreat_armed("a", 1900), "G8: nach Bestaetigung nicht mehr scharf")
	d.press_retreat("b", "s", "Text b", 0)
	_check(d.expire_retreat("b", 100) == "", "G8: vor Ablauf liefert expire nichts")
	_check(d.expire_retreat("b", 4000) == "Text b" and not d.is_retreat_armed("b", 4000), "G8: Ablauf liefert den eigenen Text und verwirft")
	_check(d.get_retreat_text("zzz") == d.RETREAT_DEFAULT_TEXT, "G8: Standardtext ohne Rueckfrage")
	d.set_return_step_refusal("nein")
	_check(d.has_return_step_refusal() and d.get_return_step_refusal() == "nein", "G8: Ablehnung gesetzt")
	d.clear_return_step_refusal()
	_check(not d.has_return_step_refusal(), "G8: Ablehnung geloescht")


func _direct(o: RefCounted) -> void:
	if o == null:
		return
	_check(o.is_idle() and not o.has_detached(), "G9: leer am Anfang")
	var t1: String = o.next_token("u1")
	var t2: String = o.next_token("u1")
	_check(t1 == "direct_control:u1:1" and t2 == "direct_control:u1:2", "G9: Token zaehlt die Befehlsfolge")
	o.begin_order("u1", "alpha", t2, Vector2(3, 4), true)
	_check(o.is_detached("u1") and o.detached_fireteam_id("u1") == "alpha" and o.has_pending_move("u1"), "G9: Bewegungsbefehl loest heraus und wird verfolgt")
	o.begin_order("u1", "alpha", "t3", Vector2(5, 6), false)
	_check(o.is_detached("u1") and not o.has_pending_move("u1"), "G9: Angriffsbefehl ersetzt den Einzelweg ohne Verfolgung")
	o.begin_order("u2", "bravo", "t4", Vector2(7, 8), true)
	var pending: Dictionary = o.take_pending_move("u2")
	_check(pending.get("token") == "t4" and pending.get("target") == Vector2(7, 8) and o.take_pending_move("u2").is_empty(), "G9: Einzelweg wird genau einmal entnommen")
	o.rejoin("u1")
	o.rejoin("u2")
	_check(o.is_idle(), "G9: nach Rueckkehr leer")
	_check(o.poll_due(0.1, 0.2) and not o.poll_due(0.1, 0.2) and o.poll_due(0.1, 0.2), "G9: Abfragetakt")
	o.record_action("u1", "move", true, {"target": Vector2.ONE})
	_check(o.action_events_copy().size() == 1 and o.action_events_copy()[0].action == "move", "G9: Aktionsprotokoll")


func _cards(c: RefCounted) -> void:
	if c == null:
		return
	_check(c.approach_style == "normal" and c.approach_path == "normal" and c.arrival_mode == "land" and not c.has_lz, "G6/G7: Standardwerte")
	c.replace_cards([{"craft_id": "a", "state": "ready"}, {"craft_id": "b", "approach_style": "aggressiv"}])
	_check(c.find_stored_card("b").get("approach_style") == "aggressiv" and c.find_stored_card("x").is_empty(), "G6: gespeicherte Karte finden")
	c.load_identity_and_status_from_card({"craft_id": " a ", "display_name": "Falke", "state": "READY", "progress": 250.0, "eta_seconds": -3, "passenger_count": 4, "pilot_unit_id": "p1"})
	_check(c.craft_id == "a" and c.display_name == "Falke" and c.title_text == "Falke" and c.state == "ready" and is_equal_approx(c.progress, 100.0) and c.eta_seconds == 0 and c.passenger_count == 4 and c.pilot_unit_id == "p1", "G6: Identitaet und Flugstand aus Karte")
	c.set_lz(Vector2(10, 20))
	c.set_approach_index(3)
	c.load_next_flight_from_card({"craft_id": "a"}, false, -1, 0, Vector2.ZERO)
	_check(c.has_lz and c.lz_position == Vector2(10, 20) and c.approach_index == 3, "G7: ein Schiff ohne Kartenwerte behaelt die Wahl")
	c.load_next_flight_from_card({"craft_id": "b"}, true, -1, 0, Vector2.ZERO)
	_check(not c.has_lz and c.lz_position == Vector2.ZERO and c.approach_index == 0 and c.approach_style == "normal" and not c.requested and not c.staged, "G7: mehrere Schiffe ohne Kartenwerte ergeben den Standard")
	c.load_next_flight_from_card({"has_lz_position": true, "approach_angle": "SE", "arrival_mode": "circle", "drop_ship_requested": true, "drop_ship_staged": true}, true, 3, 0, Vector2(1, 2))
	_check(c.has_lz and c.lz_position == Vector2(1, 2) and c.approach_index == 3 and c.arrival_mode == "circle" and c.requested and c.staged, "G7: Kartenwerte werden geladen")
	c.load_approach_choice_from_stored_card({}, -1)
	_check(c.approach_index == 0 and c.arrival_mode == "land", "G7: Altstand ohne Werte ergibt den Standard")
	c.apply_planning_next_flight({"approach_angle": "??", "has_lz_position": true, "lz_position": Vector2(5, 5), "drop_ship_staged": true}, -1)
	_check(c.approach_index == 0 and c.has_lz and c.lz_position == Vector2(5, 5) and c.staged, "G7: Planung uebernimmt nur vorhandene, gueltige Werte")
	c.apply_planning_identity_and_status({"mission_drop_state": " Waiting ", "mission_drop_progress": -5.0, "mission_drop_source": "Homebase_Direct"})
	_check(c.state == "waiting" and is_equal_approx(c.progress, 0.0) and c.source == "homebase_direct" and c.display_name == "Falke", "G6: Planung laesst fehlende Schluessel unberuehrt")
	c.set_requested(true)
	c.begin_return("to_homebase")
	_check(not c.requested and not c.staged and c.state == "to_homebase" and c.return_requested and is_equal_approx(c.progress, 0.0), "G6: Rueckflug beginnt")
	c.begin_outbound("to_homebase", 2, 40.0)
	_check(c.passenger_count == 2 and not c.return_requested and is_equal_approx(c.progress, 40.0), "G6: Abflugphase")
	c.finish_return("to_homebase", 100.0)
	_check(not c.requested and not c.staged and is_equal_approx(c.progress, 100.0), "G6: Rueckflug beendet")
	c.set_pilot("p2", "Mira", "res://x.png", "Pilot: Mira")
	_check(c.pilot_unit_id == "p2" and c.pilot_text == "Pilot: Mira", "G6: Pilot")
	c.clear_lz()
	c.move_lz(Vector2(9, 9))
	_check(not c.has_lz and c.lz_position == Vector2(9, 9), "G7: Position nachfuehren setzt die LZ nicht")
	var first_card: Dictionary = {"craft_id": "same", "state": "landed", "has_lz_position": true, "drop_ship_requested": true, "embarked_unit_ids": ["u"], "boarded_fireteam_ids": ["t"], "queued_fireteam_ids": ["q"]}
	var other_card: Dictionary = {"craft_id": "other", "state": "landed"}
	var duplicate_card: Dictionary = first_card.duplicate(true)
	var card_list: Array = [first_card, other_card, duplicate_card]
	c.replace_cards(card_list)
	c.retire_location_card("same")
	_check(is_same(c.cards, card_list) and is_same(c.cards[0], first_card) and first_card.state == "ready" and not first_card.has_lz_position and not first_card.drop_ship_requested and first_card.embarked_unit_ids.is_empty() and first_card.boarded_fireteam_ids.is_empty() and first_card.queued_fireteam_ids.is_empty(), "G6: Ortsbesuch aendert vorhandene Listen- und Kartenreferenzen")
	_check(duplicate_card.state == "ready" and other_card.state == "landed", "G6: alle passenden Karten und keine fremde Karte aendern")
	c.replace_cards([{"craft_id": "a", "state": "ready"}, {"craft_id": "b", "approach_style": "aggressiv"}])
	c.remove_card("a")
	c.clear_selection_after_retire()
	_check(c.cards.size() == 1 and c.craft_id == "" and c.state == "ready", "G6: ausgemustertes Schiff")
	c.start_cooldown(1.0)
	c.advance_cooldown(0.4)
	_check(c.is_cooling_down() and is_equal_approx(c.cooldown_remaining, 0.6), "G6: Abklingzeit laeuft")
	c.advance_cooldown(5.0)
	_check(not c.is_cooling_down() and is_equal_approx(c.cooldown_remaining, 0.0), "G6: Abklingzeit endet bei 0")


func _plans(p: RefCounted) -> void:
	if p == null:
		return
	_check(p.next_waypoint_number() == 1 and p.next_waypoint_number() == 2 and p.next_area_order_number() == 1 and p.next_multi_fireteam_plan_number() == 1, "G10: Zaehler")
	p.set_waypoint_sequence(7)
	_check(p.next_waypoint_number() == 8, "G10: Zaehler nach dem Laden")
	p.put_order_plan("alpha|0", {"x": 1})
	p.put_area_order("area_0001", {"y": 2})
	p.put_multi_fireteam_plan("m1", {"z": 3})
	_check(p.order_plans_by_key.has("alpha|0") and p.area_orders_by_id.has("area_0001") and p.multi_fireteam_plans_by_id.has("m1"), "G10: Eintragen")
	p.remove_order_plan("alpha|0")
	p.remove_area_order("area_0001")
	p.remove_multi_fireteam_plan("m1")
	_check(p.order_plans_by_key.is_empty() and p.area_orders_by_id.is_empty() and p.multi_fireteam_plans_by_id.is_empty(), "G10: Entfernen")
	var table := {"k": 1}
	p.replace_order_plans(table)
	_check(is_same(p.order_plans_by_key, table), "G10: Ersetzen ohne Kopie")
	p.clear_order_plans()
	_check(table.is_empty(), "G10: Leeren")


func _exec(e: RefCounted) -> void:
	if e == null:
		return
	_check(e.has_no_plan_or_ad_hoc(), "G11: leer am Anfang")
	for ft in ["alpha", "bravo"]:
		e.set_phase(ft, {"a": 1})
		e.set_ad_hoc(ft, {"b": 1})
		e.set_ad_hoc_resume(ft, {"c": 1})
		e.set_area_defense(ft, {"d": 1})
		e.set_area_attack(ft, {"e": 1})
		e.set_suppression(ft, {"level": 2})
		e.set_suppression_interrupt_pending(ft, true)
	e.interrupt_plan("alpha")
	_check(not e.phase_by_fireteam.has("alpha") and not e.area_defense_by_fireteam.has("alpha") and not e.area_attack_by_fireteam.has("alpha") and e.ad_hoc_by_fireteam.has("alpha") and e.phase_by_fireteam.has("bravo"), "G11: Plan unterbrechen trifft nur Plan und Gebietsbefehle des Trupps")
	e.end_ad_hoc("alpha")
	_check(not e.ad_hoc_by_fireteam.has("alpha") and not e.ad_hoc_resume_by_fireteam.has("alpha"), "G11: Sofortbefehl beendet")
	e.clear_fireteam("bravo")
	_check(not e.phase_by_fireteam.has("bravo") and not e.suppression_interrupt_pending_by_fireteam.has("bravo") and e.suppression_by_fireteam.has("bravo"), "G11: Trupp verwerfen laesst die Unterdrueckungsstufe stehen")
	e.set_phase("alpha", {"a": 2})
	e.clear_orders()
	_check(e.has_no_plan_or_ad_hoc() and e.suppression_interrupt_pending_by_fireteam.has("alpha"), "G11: Befehle verwerfen laesst die Vormerkung stehen")
	e.clear_orders_for_phase_start()
	_check(e.suppression_interrupt_pending_by_fireteam.is_empty() and e.suppression_by_fireteam.size() == 2, "G11: Phasenstart verwirft die Vormerkung, nicht die Stufe")
	e.clear_suppression()
	_check(e.suppression_by_fireteam.is_empty(), "G11: Unterdrueckung verwerfen")
	var table := {"alpha": {"a": 3}}
	e.replace_table("phase", table)
	_check(is_same(e.phase_by_fireteam, table), "G11: Tabelle ersetzen ohne Kopie")

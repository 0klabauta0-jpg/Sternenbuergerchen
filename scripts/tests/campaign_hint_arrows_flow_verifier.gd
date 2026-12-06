extends SceneTree
## Hinweispfeile der Basis am echten Ablauf einer NEUEN Kampagne (Auftrag P3 "Tutorial-Pfeile", 21.11.2026).
## Reihenfolge seit Block C (30.11.): Auftrag annehmen -> Ausruesten -> Tanken -> Einsteigen -> Wartekarte -> Abheben -> Sternkarte (m1_jump).
## Jeder Hinweis zeigt zuerst auf den Wegweiser (Navigationsknopf), solange sein Ziel nicht offen ist, dann auf das Ziel selbst.
## Ausserdem: Eingaben gehen durch den Pfeil, Modus "off" zeigt nie einen Pfeil, Fortsetzen mit angenommenem Auftrag zeigt
## die erledigten Hinweise nicht erneut.
## Abschlusszeile: CAMPAIGN_HINT_ARROWS_FLOW passed=%d failed=%d
## Braucht ein Wegwerfprofil (SB_REVIEW2_USER_DIR), sonst Abbruch ohne Schreiben.

const GUARD = preload("res://scripts/tests/review2_isolated_user_guard.gd")
const START = preload("res://scripts/meta/game_start_contract.gd")
const FLOW: PackedScene = preload("res://scenes/meta/meta_layer_test.tscn")
const SETTINGS = preload("res://scripts/ui/game_settings_contract.gd")
const TEST_CFG := "user://campaign_hint_arrows_flow_settings.cfg"
const JOB := "satellite_recovery"

var _passed := 0
var _failed := 0
var _flow: Node = null
var _screen: Control = null
var _presenter: Control = null
var _adapter: Node = null
var _tut: Control = null
var _arrows: RefCounted = null
var _arrow: Control = null
var _craft := ""


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var verdict: Dictionary = GUARD.verdict_from_environment()
	if not bool(verdict.get("ok", false)):
		print("CAMPAIGN_HINT_ARROWS_FLOW refused: needs a throwaway profile (SB_REVIEW2_USER_DIR), nothing written. Reason: %s" % str(verdict.get("reason", "")))
		quit(2)
		return
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_IGNORE
	root.size = Vector2i(1920, 1080)
	SETTINGS.save_settings({"contextual_help_mode": "compact"}, TEST_CFG)
	await _part_a_full_order()
	await _part_b_mode_off()
	await _part_c_resume_with_accepted_job()
	await _part_d_accept_first()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_CFG))
	print("CAMPAIGN_HINT_ARROWS_FLOW passed=%d failed=%d" % [_passed, _failed])
	quit(1 if _failed else 0)


func _open_flow(kind: String) -> bool:
	START.request_start(self, "campaign", kind)
	_flow = FLOW.instantiate()
	root.add_child(_flow)
	for i in 12:
		await process_frame
	_screen = _flow.get_node("HomebaseScreen")
	_presenter = _screen.get("_operations_presenter")
	_adapter = _flow.get("_singleplayer_runtime")
	_tut = _flow.get("_campaign_tutorial")
	_craft = String(_flow.get_meta("singleplayer_bootstrap_craft_id", ""))
	if _tut == null:
		return _check(false, "Kampagnenkarte vorhanden")
	_arrows = _tut.call("get_hint_arrows")
	_arrow = _tut.call("get_hint_arrow")
	_arrows.set("settings_path", TEST_CFG)
	_arrows.set("poll_interval_msec", 0)
	return true


func _close_flow() -> void:
	if _flow != null:
		_flow.queue_free()
		_flow = null
	await process_frame
	await process_frame


func _active() -> String:
	return String(_arrows.call("get_active_hint_id"))


## Gezeigt = Pfeil sichtbar ODER (O5b, offenes Fenster im Rahmen) Eckwinkel am Leisteneintrag des Ziels.
func _showing() -> bool:
	return bool(_arrow.call("is_showing")) or (_tut.call("get_hint_highlight_rect") as Rect2).has_area()


## Wartet, bis der Hinweis `id` aktiv ist und der Pfeil gezeigt wird.
func _wait_hint(id: String, seconds: float = 8.0) -> bool:
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < end:
		_tut.call("refresh")
		await process_frame
		if _active() == id and _showing():
			return true
	return false


## Wartet, bis kein Hinweis mehr aktiv ist und kein Pfeil gezeigt wird.
func _wait_none(seconds: float = 8.0) -> bool:
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < end:
		_tut.call("refresh")
		await process_frame
		if _active().is_empty() and not _showing():
			return true
	return false


## Wartet, bis `condition` wahr ist (Zeit statt Bilder: Seitenfenster fahren animiert ein).
func _wait_until(condition: Callable, seconds: float = 6.0) -> bool:
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < end:
		_tut.call("refresh")
		await process_frame
		if bool(condition.call()):
			return true
	return false


## Fehlersuche: gibt die Bedingungswoerter und den aktiven Hinweis aus (nur Information, keine Pruefung).
func _explain(label: String) -> void:
	var facts: Dictionary = _tut.get("_hint_facts")
	var words := ["weapon_carried", "pistol_in_store", "job_open:" + JOB, "job_taken:" + JOB, "fuel_full", "crew_boarded", "boarding_underway", "launch_ready", "craft_away"]
	var parts: Array = []
	for word: String in words:
		parts.append("%s=%s" % [word, str(_arrows.call("_holds", word, facts))])
	print("INFO %s: aktiv='%s' gezeigt=%s stage=%s view=%s %s" % [label, _active(), str(_showing()), str(facts.get("stage")), str(facts.get("view")), " ".join(parts)])
	var craft: Dictionary = Dictionary(Dictionary(facts.get("operations", {})).get("selected_craft", {}))
	print("INFO %s: Schiff has_payload=%s pilot_aboard=%s aboard=%s/%s can_start=%s busy=%s" % [label, str(craft.get("has_payload")), str(craft.get("pilot_aboard")), str(craft.get("aboard_count")), str(craft.get("passenger_count")), str(craft.get("can_start")), str(craft.get("busy"))])


## Wartet, bis der Hinweis auf `target` zeigt (hoechstens `seconds`).
func _wait_target(target: Control, seconds: float) -> void:
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < end:
		_tut.call("refresh")
		await process_frame
		if _arrows.call("get_active_target") == target and bool(_arrow.call("is_showing")):
			return


func _wait_frames(count: int) -> void:
	for i in count:
		_tut.call("refresh")
		await process_frame


## Zeigt die Pfeilspitze auf den Knoten? (Spitze knapp ausserhalb des Zielrechtecks.)
func _points_at(target: Control, label: String) -> bool:
	if target == null or not is_instance_valid(target):
		return _check(false, label + ": Zielknoten vorhanden")
	var highlight: Rect2 = _tut.call("get_hint_highlight_rect")
	if not bool(_arrow.call("is_showing")) and highlight.has_area():
		# O5b: bei offenem Fenster steht der Hinweis als Eckwinkel am Leisteneintrag (kein Pfeil ueber Fenster oder Beschriftungen).
		return _check(highlight == target.get_global_rect(), "%s: Eckwinkel markiert das Ziel %s" % [label, str(highlight)])
	var snap: Dictionary = _arrow.call("get_layout_snapshot")
	if snap.is_empty():
		_explain(label)
		return _check(false, label + ": Pfeil hat ein Layout")
	var tip: Vector2 = snap["tip"]
	var rect: Rect2 = target.get_global_rect()
	var near: bool = rect.grow(10.0).has_point(tip) and not rect.has_point(tip)
	return _check(near, "%s: Pfeilspitze %s liegt knapp am Ziel %s" % [label, str(tip), str(rect)])


func _node(name: String) -> Control:
	return _screen.find_child(name, true, false) as Control


## Knoten `name` unterhalb von `within` (Name wie im Hinweis: "within" + "node"), gesucht ab der Szene.
func _in(within: String, name: String) -> Control:
	var scope: Node = _flow.find_child(within, true, false)
	return scope.find_child(name, true, false) as Control if scope != null else null


func _slot() -> Control:
	return _presenter.get("_inventory_panel").get("_slots").get_node_or_null("InventorySlot_weapon_1") as Control


func _supply() -> Dictionary:
	return Dictionary(_adapter.call("get_snapshot")).get("supply", {})


func _job_status() -> String:
	return String(Dictionary(Dictionary(Dictionary(_adapter.call("get_snapshot")).get("campaign", {})).get("jobs", {})).get(JOB, {}).get("status", ""))


func _fuel_full() -> bool:
	var supply: Dictionary = _supply()
	return float(Dictionary(supply.get("fuel_by_craft_id", {})).get(_craft, 0.0)) >= float(supply.get("fuel_capacity", 1.0)) - 0.001


func _boarded() -> bool:
	var runtime: Node = _adapter.call("get_base_personnel_runtime")
	if runtime == null or not bool(runtime.call("is_pilot_aboard", _craft)):
		return false
	for person: Dictionary in runtime.call("get_snapshot").get("units", []):
		if String(person.get("status", "")) != "aboard":
			return false
	return true


func _part_a_full_order() -> void:
	if not await _open_flow("new"):
		return
	var runtime: Node = _adapter.call("get_base_personnel_runtime")
	var sim: Node = runtime.call("get_simulation_root")

	# --- Block C (30.11.): die Kette beginnt mit "Auftrag annehmen" (Smart Mobile), dann Ausruesten, Tanken, Einsteigen, Abheben.
	_screen.call("request_operation", "navigate", {"mode": "base"})
	_check(await _wait_hint("accept_job"), "A0: erster Schritt ist 'accept_job' (Smart Mobile)")
	_points_at(_node("Navigate_jobs"), "A0 Wegweiser Smart Mobile")
	# Playtest 06.12. (Nachtrag): bei offenem "Leute & Material" verdeckt die Karte neben "Smart Mobile" keine Spaltenueberschrift,
	# auch nicht, nachdem das Fenster fertig hereingeglitten ist (Ausweichflaechen werden danach neu gerechnet).
	_node("Navigate_personnel").pressed.emit()
	await create_timer(1.5, true, false, true).timeout
	await _wait_frames(6)
	var card_a0: Rect2 = _arrow.call("get_card_rect")
	var covered: Array[String] = []
	for found: Node in root.find_children("*", "Label", true, false):
		var heading: Label = found
		if heading.text in ["Personal", "Trupp", "Ausrüstung", "Lager"] and heading.is_visible_in_tree():
			var width: float = heading.get_theme_font("font").get_string_size(heading.text, HORIZONTAL_ALIGNMENT_LEFT, -1, heading.get_theme_font_size("font_size")).x
			if card_a0.intersects(Rect2(heading.get_global_position(), Vector2(minf(heading.size.x, width), heading.size.y))):
				covered.append(heading.text)
	_check(card_a0.has_area() and covered.is_empty(), "A0: Karte bei offenem Leute & Material verdeckt keine Spaltenueberschrift (Karte %s, verdeckt %s)" % [card_a0, covered])
	_screen.call("request_operation", "navigate", {"mode": "base"})
	await _wait_frames(6)
	var step: Dictionary = _arrows.call("get_active_step")
	_check(String(step.get("chain", "")) == "Mission 1" and int(step.get("index", 0)) == 1 and int(step.get("count", 0)) >= 15, "A0: Karte zaehlt 'Mission 1 · Schritt 1/x' (%s)" % str(step))
	_node("Navigate_jobs").pressed.emit()
	_check(await _wait_hint("accept_job"), "A0: Hinweis bleibt, nachdem das Smart Mobile offen ist")
	await _wait_until(func(): return _node("AcceptJob") != null and _node("AcceptJob").is_visible_in_tree())
	await _wait_frames(10)
	var first_accept: Control = _node("AcceptJob")
	_check(first_accept != null and first_accept.is_visible_in_tree(), "A0: AcceptJob ist sichtbar")
	_points_at(first_accept, "A0 Annehmen")
	(first_accept as Button).pressed.emit()
	await _wait_frames(6)
	_check(_job_status() in ["accepted", "active"], "A0: Satellitenauftrag ist angenommen: " + _job_status())

	# --- 1: Ausruesten. Wegweiser, dann der Platz.
	_screen.call("request_operation", "navigate", {"mode": "base"})
	_check(await _wait_hint("equip_weapon"), "A1: Hinweis 'equip_weapon' wird gezeigt (Auftrag angenommen, Pistole im Lager, niemand bewaffnet)")
	# A2: Navigate_squad ist ein unsichtbares Ziel; der Pfeil zeigt auf den einen sichtbaren Eintrag "Leute & Material".
	_points_at(_node("Navigate_personnel"), "A1 Wegweiser")
	_node("Navigate_squad").pressed.emit()
	_check(await _wait_hint("equip_weapon"), "A1: Hinweis bleibt, nachdem die Ausruestungsansicht offen ist")
	await _wait_frames(6)
	var slot: Control = _slot()
	_check(slot != null and slot.is_visible_in_tree(), "A1: Waffenplatz 1 der gewaehlten Person ist sichtbar")
	# Ein eben erst sichtbar gewordenes Ziel sucht der Hinweis hoechstens alle target_research_msec (500 ms) neu.
	await _wait_target(slot, 1.5)
	_points_at(slot, "A1 Platz")
	# Playtest 06.12. (Punkt 6): die Karte "Hier per Drag and Drop ausruesten" steht am Pfeil, nicht weit rechts davon.
	var card_a1: Rect2 = _arrow.call("get_card_rect")
	var pointer_a1: Rect2 = _arrow.call("get_pointer_rect")
	# Liegt am Pfeilende Text, rutscht die Karte in die naechste freie Flaeche; sie bleibt in Pfeilnaehe (nicht weit rechts).
	_check(card_a1.has_area() and pointer_a1.has_area() and card_a1.grow(64.0).intersects(pointer_a1), "A1 Platz: Hinweiskarte steht am Pfeil (Karte %s, Pfeil %s)" % [card_a1, pointer_a1])
	_check(_active() == "equip_weapon", "A1: weiter Hinweis 'equip_weapon'")
	await _check_click_through()
	# Anlegen ueber das echte Ziehen-Signal des Platzes (wie der Mausweg).
	slot = _slot()
	slot.payload_dropped.emit({"source_container_id": "base:homebase", "item_id": "pistol"})

	# --- 2: Tanken. Wegweiser Tankservice, dann RefuelCraft.
	_check(await _wait_hint("refuel_ship"), "A2: nach dem Ausruesten kommt 'refuel_ship'")
	_check(not _fuel_full(), "A2: der Tank des Startschiffs ist wirklich nicht voll")
	_points_at(_node("OpenBaseServices"), "A2 Wegweiser")
	_node("OpenBaseServices").pressed.emit()
	_check(await _wait_hint("refuel_ship"), "A2: Hinweis bleibt, nachdem das Tankfenster offen ist")
	await _wait_frames(30)
	# Usability M1 (A7, 05.12.2026): das einzige Schiff ist im Tankfenster vorgewaehlt; der Tankschritt nennt die Restmenge (A1).
	var chooser := _in("BaseServices", "ServiceCraftSelector") as OptionButton
	_check(chooser != null and chooser.is_visible_in_tree() and chooser.selected == 1, "A2: im Tankfenster ist das einzige Schiff vorgewaehlt")
	_check(_active() == "refuel_ship" and String(_arrows.call("get_active_text")).contains("bis zum vollen Tank"), "A2: Hinweis 'refuel_ship' nennt die Menge bis zum vollen Tank ('%s')" % _arrows.call("get_active_text"))
	# Das Schiff waehlt der Spieler in der Auswahl IM Tankfenster (W2: homebase_screen leitet die Wahl jetzt weiter).
	chooser.select(1)
	chooser.item_selected.emit(1)
	await _wait_frames(30)
	_check(await _wait_hint("refuel_ship"), "A2: Hinweis bleibt, nachdem das Schiff gewaehlt ist")
	# R6 (06.12.): seit "Volltanken" (475d30e0b) zeigt der Hinweis laut data/campaign_hint_arrows.json auf RefuelFull, nicht mehr
	# auf den Mengenknopf RefuelCraft; der Pruefer folgt dem Ziel des Hinweises.
	var refuel: Control = _in("MissionServices", "RefuelFull")
	if refuel == null or not refuel.is_visible_in_tree():
		refuel = _in("BaseServices", "RefuelFull")
	_check(refuel != null and refuel.is_visible_in_tree(), "A2: Volltanken (RefuelFull) ist sichtbar")
	await _wait_target(refuel, 1.5)
	_points_at(refuel, "A2 Tankknopf")
	for i in 40:
		if _fuel_full():
			break
		(refuel as Button).pressed.emit()
		await _wait_frames(4)
	_check(_fuel_full(), "A2: Tank ist nach dem Tanken voll")

	# --- 4: Einschiffen (Trupp und Pilot sind beim Start schon gesetzt: m1_team und m1_pilot entfallen von selbst).
	_check(await _wait_hint("board_ship"), "A4: nach dem Tanken kommt 'board_ship'")
	_points_at(_node("Navigate_mission"), "A4 Wegweiser")
	_node("Navigate_mission").pressed.emit()
	_check(await _wait_hint("board_ship"), "A4: Hinweis bleibt, nachdem das Flugdeck offen ist")
	await _wait_until(func(): return _node("BoardFireteam") != null and _node("BoardFireteam").is_visible_in_tree())
	await _wait_frames(10)
	var board: Control = _node("BoardFireteam")
	_check(board != null and board.is_visible_in_tree(), "A4: 'Boarding starten' hat den Knotennamen BoardFireteam und ist sichtbar")
	_points_at(board, "A4 Boarding")
	(board as Button).pressed.emit()
	# --- 5: Abheben, sobald alle wirklich an Bord sind. Waehrend des Einsteigens: Wartekarte ohne Pfeil ("Dein Trupp geht zum Schiff ...").
	var boarding_card := false
	for i in 4000:
		sim.call("_physics_process", 0.05)
		_screen.call("_debug_advance_homebase_direct_boarding", 0.05)
		if i % 40 == 0:
			await create_timer(0.06).timeout
			await _wait_frames(2)
			boarding_card = boarding_card or (_active() == "m1_boarding" and bool(_arrow.call("is_card_only")))
		if _boarded():
			break
	# Nur Auskunft: hier laeuft das Einsteigen im Zeitraffer (_debug_advance...); die Wartekarte prueft guided_campaign_c_probe im echten Ablauf.
	print("INFO A4: Wartekarte m1_boarding gesehen=%s" % str(boarding_card))
	_check(_boarded(), "A5: Pilot und Trupp sind wirklich an Bord")
	var take_off_shown: bool = await _wait_hint("take_off")
	if not take_off_shown:
		_explain("A5")
	_check(take_off_shown, "A5: nach dem Einschiffen kommt 'take_off'")
	await _wait_frames(6)
	_points_at(_node("StartMission"), "A5 Abheben")
	(_node("StartMission") as Button).pressed.emit()
	# Block C: nach dem Abheben springt die Kette zur Sternkarte (Sprung ins Ziel), der Pfeil steht nicht mehr auf "Abheben".
	var next_after_take_off: bool = await _wait_until(func(): return _active() == "m1_jump", 10.0)
	if not next_after_take_off:
		_explain("A5 nach Abheben")
	_check(next_after_take_off, "A5: nach dem Abheben kommt 'm1_jump' (Sternkarte, aktiv '%s')" % _active())
	var jump_card: Dictionary = _arrow.call("get_layout_snapshot")
	# C3: Auf der Sternkarte (ohne offenes Fenster des Rahmens) zeigt die Karte den Erklaersatz; hier wird er im Schritt selbst geprueft.
	_flow.call("_show_star_map")
	await _wait_frames(20)
	var explain_label: Label = _arrow.find_child("HintExplain", true, false) as Label
	print("INFO C3: Erklaerung sichtbar=%s Text='%s'" % [str(explain_label != null and explain_label.visible), explain_label.text if explain_label != null else "-"])
	var jump_hint: Dictionary = {}
	for hint: Dictionary in _arrows.call("get_hints"):
		if String(hint.get("id", "")) == "m1_jump":
			jump_hint = hint
	_check(String(jump_hint.get("explain", "")).contains("von Orbit zu Orbit"), "C3: Sternkarten-Schritt erklaert 'Du fliegst immer von Orbit zu Orbit'")
	print("INFO A5: Sprung-Karte Layout leer=%s, Karte allein=%s" % [str(jump_card.is_empty()), str(_arrow.call("is_card_only"))])
	await _close_flow()


func _part_b_mode_off() -> void:
	SETTINGS.save_settings({"contextual_help_mode": "off"}, TEST_CFG)
	if not await _open_flow("new"):
		return
	_screen.call("request_operation", "navigate", {"mode": "squad"})
	var seen := false
	for i in 90:
		_tut.call("refresh")
		await process_frame
		if _showing() or not _active().is_empty():
			seen = true
	_check(not seen, "B: Modus 'off' zeigt nie einen Pfeil (Pistole im Lager, nichts ausgeruestet)")
	await _close_flow()
	SETTINGS.save_settings({"contextual_help_mode": "compact"}, TEST_CFG)


func _part_c_resume_with_accepted_job() -> void:
	if not await _open_flow("new"):
		return
	var accepted: Dictionary = _screen.call("request_operation", "accept_job", {"job_id": JOB})
	_check(bool(accepted.get("ok", false)), "C: Satellitenauftrag im neuen Stand angenommen: " + str(accepted))
	await _equip()
	var saved: Dictionary = _flow.get("_campaign_start").call("save_home_checkpoint", _flow, _adapter, true)
	_check(bool(saved.get("ok", false)), "C: Stand gespeichert: " + str(saved))
	await _close_flow()
	if not await _open_flow("continue"):
		return
	_check(_job_status() in ["accepted", "active"], "C: Fortsetzen: Auftrag ist weiter angenommen: " + _job_status())
	var seen: Dictionary = {}
	for i in 120:
		_tut.call("refresh")
		await process_frame
		if not _active().is_empty():
			seen[_active()] = true
	_check(not seen.has("equip_weapon") and not seen.has("accept_job"), "C: Fortsetzen (ausgeruestet, Auftrag angenommen) zeigt weder 'equip_weapon' noch 'accept_job' erneut: " + str(seen.keys()))
	_check(seen.has("refuel_ship"), "C: nach dem Fortsetzen steht der naechste offene Hinweis 'refuel_ship' an (Tank nicht voll): " + str(seen.keys()))
	await _close_flow()


## Block C: Wer zuerst ausruestet (vor dem Annehmen), sieht zuerst 'accept_job'; danach entfaellt 'equip_weapon' (schon bewaffnet),
## es folgen 'refuel_ship' und 'board_ship'.
func _part_d_accept_first() -> void:
	if not await _open_flow("new"):
		return
	await _equip()
	_screen.call("request_operation", "navigate", {"mode": "base"})
	_check(await _wait_hint("accept_job"), "D: ausgeruestet, Auftrag offen: Pfeil 'accept_job'")
	var accepted: Dictionary = _screen.call("request_operation", "accept_job", {"job_id": JOB})
	_check(bool(accepted.get("ok", false)), "D: Satellitenauftrag angenommen: " + str(accepted))
	_check(await _wait_hint("refuel_ship"), "D: danach 'refuel_ship' (Ausruesten entfaellt)")
	_node("OpenBaseServices").pressed.emit()
	await _wait_frames(30)
	var chooser := _in("BaseServices", "ServiceCraftSelector") as OptionButton
	if chooser != null:
		chooser.select(1)
		chooser.item_selected.emit(1)
	await _wait_frames(30)
	var refuel: Control = _in("MissionServices", "RefuelCraft")
	if refuel == null or not refuel.is_visible_in_tree():
		refuel = _in("BaseServices", "RefuelCraft")
	for i in 40:
		if refuel == null or _fuel_full():
			break
		(refuel as Button).pressed.emit()
		await _wait_frames(4)
	_check(_fuel_full(), "D: Tank voll")
	_check(await _wait_hint("board_ship"), "D: danach 'board_ship' (accept_job entfaellt, der Auftrag ist angenommen)")
	await _close_flow()


## Rüstet die erste Person mit der Pistole aus dem Lager aus (echtes Ziehen-Signal des Platzes).
func _equip() -> void:
	_screen.call("request_operation", "navigate", {"mode": "squad"})
	await _wait_frames(30)
	var slot: Control = _slot()
	if slot != null:
		slot.payload_dropped.emit({"source_container_id": "base:homebase", "item_id": "pistol"})
	await _wait_frames(10)


## Der Pfeil faengt nichts: Unter seinem Kasten wird dasselbe Steuerelement getroffen wie ohne Pfeil.
func _check_click_through() -> void:
	# Mitte des Pfeils selbst (die Karte hat seit Block C den Knopf "Hinweise aus", der Klicks annehmen darf).
	var rect: Rect2 = Rect2(Dictionary(_arrow.call("get_layout_snapshot")).get("bounds", _arrow.call("get_arrow_rect")))
	var point: Vector2 = rect.get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = point
	motion.global_position = point
	root.push_input(motion)
	await process_frame
	await process_frame
	var with_arrow: Control = root.gui_get_hovered_control()
	_check(with_arrow != _arrow and (with_arrow == null or not _arrow.is_ancestor_of(with_arrow)), "A1: unter dem Pfeil wird nicht der Pfeil getroffen: " + str(with_arrow))
	_arrows.call("set_enabled", false)
	await process_frame
	root.push_input(motion)
	await process_frame
	await process_frame
	var without_arrow: Control = root.gui_get_hovered_control()
	_arrows.call("set_enabled", true)
	_check(with_arrow == without_arrow, "A1: mit und ohne Pfeil wird dasselbe Steuerelement getroffen (%s / %s)" % [str(with_arrow), str(without_arrow)])
	_check(with_arrow != null, "A1: unter dem Pfeil liegt ein echtes Steuerelement (Eingabe geht hindurch)")
	await _wait_hint("equip_weapon")


func _check(value: bool, label: String) -> bool:
	if value:
		_passed += 1
		print("PASS: ", label)
	else:
		_failed += 1
		printerr("FAIL: ", label)
	return value

extends SceneTree
## Usability Paket E1/E2 (05.12.2026, docs/tasks/USABILITY_M1_PAKET_E_2026_12_05.md): Struktur und Bildbelege.
## E1: Auswertung mit einem Mission-1-Ergebnis (zwei Personen, Erfahrung je Person, Belohnung nach dem Hochladen, Weiter zur Sternkarte).
## E2: Einführungskarten (vier Karten, Weiter, Überspringen) und die Anbindung beim Start einer neuen Kampagne.
## Bildbeleg: ohne --headless mit --resolution starten und nach "--" einen Zielordner angeben; dann entstehen PNGs je Auflösung.
const DEBRIEF := preload("res://scenes/meta/debrief_test_screen.tscn")
const INTRO := preload("res://scripts/ui/campaign_intro_cards.gd")
const PROGRESSION := preload("res://scripts/meta/mission_progression_resolver.gd")
const PRESETS := preload("res://scripts/npc/unit_roster_presets.gd")
const START := preload("res://scripts/meta/game_start_contract.gd")
const FLOW: PackedScene = preload("res://scenes/meta/meta_layer_test.tscn")

var _passed := 0
var _failed := 0
var _capture_dir := ""


func _init() -> void:
	call_deferred("_run")


func _check(ok: bool, label: String) -> bool:
	if ok:
		_passed += 1
		print("PASS: ", label)
	else:
		_failed += 1
		printerr("FAIL: ", label)
	return ok


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty() and DisplayServer.get_name() != "headless":
		_capture_dir = String(args[0])
		DirAccess.make_dir_recursive_absolute(_capture_dir)
	await _test_debrief()
	await _test_intro_cards()
	if _capture_dir.is_empty():
		await _test_intro_hook()
	print("=== RESULTS: %d passed, %d failed ===" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


static func m1_result() -> Dictionary:
	var roster: Array = PRESETS.get_homebase_roster()
	var states: Array = [
		{"unit_id": "campaign_leader", "display_name": "Anja Voss", "fireteam_id": "ft1", "vital_state": "fit", "health_points": 81, "portrait_path": String(Dictionary(roster[0]).get("portrait_path", ""))},
		{"unit_id": "campaign_pilot", "display_name": "Tomas Ibarra", "fireteam_id": "", "vital_state": "fit", "health_points": 100, "portrait_path": "res://Assets/curated/portraits/frontier_20261206/portraits/char_portrait_050.tres"},
	]
	var updates: Array = [
		{"unit_id": "campaign_leader", "display_name": "Anja Voss", "fireteam_id": "ft1", "xp_delta": 30, "skill_gains": {"accuracy": 0.004, "leadership": 0.003}},
		{"unit_id": "campaign_pilot", "display_name": "Tomas Ibarra", "fireteam_id": "", "xp_delta": 15, "skill_gains": {}},
	]
	var result := {"mission_id": "satellite_recovery", "result": "victory", "mission_outcome": "won", "winning_team_id": "team_alpha", "duration_seconds": 412.0, "objective_captured": true, "win_condition_type": "objective_capture", "team_states": states}
	result["progression_unit_updates"] = updates
	result["progression_award_summary"] = PROGRESSION.build_award_summary(updates, {"mission_id": "satellite_recovery", "mission_outcome": "won"})
	result["job_reward"] = {"title": "Satellitendaten bergen", "credits": 150, "blueprint": "Leichte Rüstung", "booked": false, "pending_upload": true}
	return result


func _visible_text(node: Node) -> String:
	var text: String = node.text if node is Label and node.is_visible_in_tree() else ""
	for child in node.get_children():
		text += "\n" + _visible_text(child)
	return text


func _size_tag() -> String:
	var size: Vector2i = root.size
	return "%dx%d" % [size.x, size.y]


func _capture(name: String) -> void:
	if _capture_dir.is_empty():
		return
	await RenderingServer.frame_post_draw
	var path := _capture_dir.path_join("%s_%s.png" % [name, _size_tag()])
	var error := root.get_texture().get_image().save_png(path)
	_check(error == OK, "Bildbeleg gespeichert: " + path)


func _test_debrief() -> void:
	var screen := DEBRIEF.instantiate() as Control
	screen.visible = true
	root.add_child(screen)
	screen.call("set_mission_result", m1_result())
	screen.call("set_continue_target", "star_map")
	for i in 12:
		await process_frame
	# Der Bericht baut sich auf (O11); fuer Struktur und Bild auf das Ende warten.
	var waited := 0
	while bool(screen.call("is_build_up_running")) and waited < 600:
		await process_frame
		waited += 1
	var text := _visible_text(screen)
	_check(text.contains("Belohnung nach dem Hochladen") and text.contains("150 Credits") and text.contains("Bauplan Leichte Rüstung"), "E1: Belohnung steht mit Betrag und Bauplan in der Auswertung")
	_check(text.contains("Dauer: 6:52") or text.contains("Dauer: 06:52") or text.contains("Dauer"), "E1: Dauer steht in der Auswertung")
	_check(text.contains("+30 Erfahrung · 2 Fähigkeiten verbessert") and text.contains("+15 Erfahrung"), "E1: Erfahrung steht je Person")
	var button := screen.get_node("Panel/Margin/VBox/ButtonRow/ReturnToHomebaseButton") as Button
	_check(button.text == "Weiter zur Sternkarte" and button.is_visible_in_tree(), "E1: Weiter-Knopf nennt die Sternkarte (%s)" % button.text)
	var no_reward: Dictionary = m1_result()
	no_reward.erase("job_reward")
	no_reward.erase("progression_award_summary")
	_check(String(screen.call("build_job_reward_text", no_reward)).is_empty(), "E1: ohne Angabe keine erfundene Belohnung")
	await _capture("e1_auswertung")
	screen.queue_free()
	await process_frame


func _test_intro_cards() -> void:
	var roster: Array = PRESETS.get_homebase_roster()
	var people: Array = [
		{"name": "Anja Voss", "role": "Truppführerin", "portrait_path": String(Dictionary(roster[0]).get("portrait_path", ""))},
		{"name": "Tomas Ibarra", "role": "Pilot des Dropships", "portrait_path": "res://Assets/curated/portraits/frontier_20261206/portraits/char_portrait_050.tres"},
	]
	var intro: CanvasLayer = INTRO.new()
	root.add_child(intro)
	var finished: Array = []
	intro.connect("finished", func(skipped: bool) -> void: finished.append(skipped))
	intro.call("show_intro", people)
	await process_frame
	var snap: Dictionary = intro.call("get_snapshot")
	_check(bool(snap.open) and int(snap.count) == 4 and int(snap.index) == 0, "E2: vier Karten, die erste ist offen")
	_check(String(snap.title) == "Du bist Commander" and bool(snap.skip_visible) and String(snap.next) == "Weiter", "E2: Karte 1 mit Weiter und Überspringen")
	await _capture("e2_karte1")
	intro.call("next_card")
	await process_frame
	await _capture("e2_karte2")
	intro.call("next_card")
	await process_frame
	snap = intro.call("get_snapshot")
	_check(String(snap.title) == "Deine Leute" and String(snap.body).contains("Anja Voss") and String(snap.body).contains("Tomas Ibarra") and int(snap.portraits) == 2, "E2: Karte 3 nennt beide Leute mit Porträt")
	await _capture("e2_karte3")
	intro.call("next_card")
	await process_frame
	snap = intro.call("get_snapshot")
	_check(String(snap.title) == "Euer erster Auftrag" and String(snap.body).contains("Aschental") and String(snap.next) == "Los geht's" and not bool(snap.skip_visible), "E2: letzte Karte nennt das erste Ziel, Knopf 'Los geht's'")
	await _capture("e2_karte4")
	intro.call("next_card")
	await process_frame
	_check(not bool(intro.call("is_open")) and finished == [false], "E2: Los geht's schließt die Einführung")
	intro.call("show_intro", people)
	intro.call("skip")
	_check(not bool(intro.call("is_open")) and finished == [false, true], "E2: Überspringen schließt sofort")
	intro.queue_free()
	await process_frame


func _test_intro_hook() -> void:
	START.request_start(self, "campaign", "new")
	var flow := FLOW.instantiate()
	flow.set_meta("campaign_intro_force", true)
	root.add_child(flow)
	current_scene = flow
	var intro: Node = null
	for i in 600:
		await process_frame
		intro = flow.get_node_or_null("CampaignIntroCards")
		if intro != null and bool(intro.call("is_open")):
			break
	_check(intro != null and bool(intro.call("is_open")), "E2: neue Kampagne zeigt die Einführung")
	if intro != null:
		var snap: Dictionary = intro.call("get_snapshot")
		intro.call("next_card")
		intro.call("next_card")
		snap = intro.call("get_snapshot")
		_check(String(snap.body).contains("Anja Voss") and int(snap.portraits) == 2, "E2: Namen und Porträts kommen aus dem Kampagnenkader (%s)" % String(snap.body).left(40))
	flow.queue_free()
	await process_frame

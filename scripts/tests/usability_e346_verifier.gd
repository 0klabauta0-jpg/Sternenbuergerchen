extends SceneTree
## Usability Paket E3/E4/E6 (05.12.2026, docs/tasks/USABILITY_M1_PAKET_E_2026_12_05.md), kurz und ohne Einsatzstart:
## E3: Auftragsdetails erklären die Einsatzzeit aus dem Szenario; Polisa-Besuch ohne Zeitlimit; Kopfzeile ohne "Einsatzzeit --:--".
## E4: Stationsbesuch zeigt "Stationsbesuch" statt "Einsatzziel sichern" und blendet Feuerregel und Kampfbefehle aus.
## E6: Munition wird beim ersten Auftrag erklärt; die Abflugzeile steht oben statt über den Landeknöpfen.
const HUD := preload("res://scripts/ui/mission_a5_hud_layout.gd")
const JOB_BOARD := preload("res://scripts/meta/singleplayer_job_board_presenter.gd")
const TOAST := preload("res://scripts/ui/campaign_save_toast.gd")
const HEADER := preload("res://scripts/ui/shell/ui_shell_header.gd")

var _passed := 0
var _failed := 0


func _init() -> void:
	call_deferred("_run")


func _check(ok: bool, label: String) -> void:
	if ok:
		_passed += 1
		print("PASS: ", label)
	else:
		_failed += 1
		printerr("FAIL: ", label)


func _run() -> void:
	_e3()
	_e4_readout()
	_e4_controls()
	await _e6_toast()
	print("=== RESULTS: %d passed, %d failed ===" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _e3() -> void:
	var note: String = JOB_BOARD.mission_time_note("satellite_recovery")
	_check(note.contains("40 Minuten") and note.contains("Ab der Landung") and note.contains("scheitert"), "E3: Auftrag erklärt die Einsatzzeit (%s)" % note.left(60))
	_check(JOB_BOARD.mission_time_note("polisa_visit").is_empty(), "E3: Polisa-Besuch nennt keine Einsatzzeit")
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/mission_scenarios/polisa_visit.json"))
	_check(parsed is Dictionary and float(Dictionary(parsed).get("time_limit_seconds", -1.0)) == 0.0, "E3: Polisa-Besuch hat kein Zeitlimit")
	var header: Node = HEADER.new()
	_check(header.has_method("set_saved_time_tooltip"), "E3: Kopfzeile kann die Einsatzzeit erklären")
	header.free()
	_check(String(load("res://scripts/ui/mission_shell_hud.gd").get("MISSION_TIME_TOOLTIP")).contains("Ab der Landung") or String(load("res://scripts/ui/mission_shell_hud.gd").MISSION_TIME_TOOLTIP).contains("ab der Landung"), "E3: Kurztext zur Einsatzzeit vorhanden")
	_check(String(JOB_BOARD.AMMO_NOTE).contains("Magazin") and String(JOB_BOARD.AMMO_NOTE).contains("Fächer"), "E6: Munition wird erklärt")


func _e4_readout() -> void:
	var station: Dictionary = HUD.build_player_readout({"singleplayer_scenario_id": "polisa_visit", "objective": {"available": true}})
	_check(String(station.mission_heading) == "STATIONSBESUCH" and String(station.mission_text) == "Verwaltung aufsuchen", "E4: Station zeigt Stationsbesuch (%s / %s)" % [station.mission_heading, station.mission_text])
	var done: Dictionary = HUD.build_player_readout({"singleplayer_scenario_id": "polisa_visit", "objective": {"available": true}, "confirmed_interactions": {"trade_service": {"complete": true}}})
	_check(String(done.mission_text).contains("zurück zum Schiff"), "E4: nach der Verwaltung zurück zum Schiff")
	var combat: Dictionary = HUD.build_player_readout({"singleplayer_scenario_id": "", "objective": {"available": true}})
	_check(String(combat.mission_heading) == "EINSATZZIEL" and String(combat.mission_text) == "Einsatzziel sichern", "E4: Kampfeinsatz bleibt unverändert")


## Nachbau der vom HUD gelesenen Knotenpfade (nur die Knöpfe und die Feuerregel).
func _e4_controls() -> void:
	var host := Node.new()
	root.add_child(host)
	var controller := Node.new()
	controller.name = "TacticalController"
	host.add_child(controller)
	var grid: Node = _make_path(host, "TacticalUI/BottomDock/BottomMargin/BottomRow/CommandPanel/CommandMargin/CommandScroll/CommandVBox/CommandGrid")
	for name in ["MoveButton", "HoldButton", "FlankButton", "TakeButton", "GoCommandMatrixButton", "TargetButton", "ClearTargetButton", "DeleteOrderButton"]:
		var button := Button.new()
		button.name = name
		grid.add_child(button)
	# Befehlsleiste Teil 2 (06.12.2026): Feuerregel als Knopfreihe aus den Originalknöpfen.
	var rule_buttons: Array[Button] = []
	for name in ["FireRuleHoldButton", "FireRuleReturnButton", "FireRuleFreeButton", "FireRuleSuppressButton"]:
		var rule_button := Button.new()
		rule_button.name = name
		rule_buttons.append(rule_button)
	var team: Node = _make_path(host, "TacticalUI/BottomDock/BottomMargin/BottomRow/FireteamPanel")
	for name in ["A5FireRuleSelector", "A5FireRuleHeading"]:
		var control: Control = OptionButton.new() if name == "A5FireRuleSelector" else Label.new()
		control.name = name
		team.add_child(control)
	var rule_host := Node.new()
	host.add_child(rule_host)
	for rule_button in rule_buttons:
		grid.add_child(rule_button)
	HUD._apply_station_mode(controller, true)
	for rule_button in rule_buttons:
		grid.remove_child(rule_button)
		rule_host.add_child(rule_button)
	var hidden := PackedStringArray()
	var shown := PackedStringArray()
	for child in grid.get_children():
		(hidden if not (child as Control).visible else shown).append(String(child.name))
	_check(Array(hidden) == ["HoldButton", "FlankButton", "TakeButton", "TargetButton", "ClearTargetButton"], "E4: Kampfbefehle sind auf der Station ausgeblendet (%s)" % ", ".join(hidden))
	_check(Array(shown) == ["MoveButton", "GoCommandMatrixButton", "DeleteOrderButton"], "E4: Bewegen, Ausführen, Löschen bleiben (%s)" % ", ".join(shown))
	_check(not (team.get_node("A5FireRuleSelector") as Control).visible and not (team.get_node("A5FireRuleHeading") as Control).visible and rule_buttons.all(func(b: Button) -> bool: return not b.visible), "E4: Feuerregel (Kopfwort und Knopfreihe) ist auf der Station ausgeblendet")
	var take := grid.get_node("TakeButton") as Button
	HUD._present_primary_action(take, {})
	_check(not take.visible, "E4: die Auffrischung zeigt den ausgeblendeten Befehl nicht wieder")
	for rule_button in rule_buttons:
		rule_host.remove_child(rule_button)
		grid.add_child(rule_button)
	HUD._apply_station_mode(controller, false)
	_check(take.visible and (team.get_node("A5FireRuleHeading") as Control).visible and rule_buttons.all(func(b: Button) -> bool: return b.visible), "E4: im Kampfeinsatz ist alles wieder da")
	host.queue_free()


func _make_path(parent: Node, path: String) -> Node:
	var node := parent
	for part in path.split("/"):
		var next := node.get_node_or_null(part)
		if next == null:
			next = Control.new()
			next.name = part
			node.add_child(next)
		node = next
	return node


func _e6_toast() -> void:
	var viewport := root
	var toast: CanvasLayer = TOAST.new()
	root.add_child(toast)
	await process_frame
	var height: float = float(viewport.get_visible_rect().size.y)
	toast.call("show_text", "Gespeichert. Munition knapp: 1 Fach leer.", 9.0, true)
	await process_frame
	await process_frame
	var panel := toast.get_node("ToastPanel") as Control
	var rect := panel.get_global_rect()
	_check(rect.position.y < height * 0.33, "E6: Abflugzeile steht oben (y=%.0f von %.0f)" % [rect.position.y, height])
	toast.call("show_text", "Kampagne gespeichert.")
	await process_frame
	await process_frame
	rect = panel.get_global_rect()
	_check(rect.end.y > height * 0.66, "E6: andere Speicherzeilen bleiben unten (y=%.0f)" % rect.end.y)
	toast.queue_free()

extends SceneTree
## Befehlsleiste Teil 1 (06.12.2026): Hover-Hilfen nennen Name (+ Taste) und erklären den Befehl ohne Gruppenpräfix.

const CONTRACT := preload("res://scripts/ui/mission_command_hierarchy_contract.gd")
const BASE := "TacticalUI/BottomDock/BottomMargin/BottomRow/"
const GRID := BASE + "CommandPanel/CommandMargin/CommandScroll/CommandVBox/CommandGrid/"
const STANCE := BASE + "FireteamPanel/FireteamMargin/FireteamVBox/FireteamBodyRow/FireteamInfoScroll/FireteamInfoVBox/TacticalStancePanel/MarginContainer/VBoxContainer/HBoxContainer/"
## Knopf -> erwartete erste Zeile und ein Stichwort der Erklärung.
const EXPECT: Array = [
	["MoveButton", "Bewegen  ·  Taste 1", "Rundumverteidigung"],
	["HoldButton", "Halten  ·  Taste 2", "Rechteck"],
	["FlankButton", "Flanke  ·  Taste 3", "gedeckten Weg"],
	["TakeButton", "Nehmen  ·  Taste 4", "besetzt"],
	["GoCommandMatrixButton", "GO  ·  Taste G", "Wegpunkt"],
	["TargetButton", "Ziel", "Feld auf der Karte anklicken"],
	["ClearTargetButton", "Leeren", "Einsatzziel"],
	["DeleteOrderButton", "Löschen  ·  Taste Entf", "Wegpunkt oder Gebietsbefehl"],
	["SortCommandMatrixButton", "Ordnen  ·  Taste T", "Kamera"],
	["FireRuleHoldButton", "Feuer halten", "nicht von sich aus"],
	["FireRuleReturnButton", "Antwortfeuer", "beschossen"],
	["FireRuleFreeButton", "Feuer frei", "selbstständig"],
	["FireRuleSuppressButton", "Unterdrücken", "wie Feuer frei"],
]

var _passed := 0
var _failed := 0


func _check(ok: bool, text: String) -> void:
	if ok:
		_passed += 1
		print("PASS: ", text)
	else:
		_failed += 1
		print("FAIL: ", text)


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	# Vertrag allein.
	var tip: String = CONTRACT.build_player_tooltip("move", "", "Erst einen Trupp auswählen")
	_check(tip.begins_with("Bewegen  ·  Taste 1\n"), "Vertrag: erste Zeile Name und Taste (%s)" % tip.replace("\n", " ⏎ "))
	_check(tip.ends_with("Gerade nicht möglich: Erst einen Trupp auswählen"), "Vertrag: Sperrgrund als eigene letzte Zeile")
	_check(CONTRACT.build_player_tooltip("unbekannt").is_empty(), "Vertrag: unbekannte Aktion liefert leeren Text (alter Weg bleibt Rückfall)")
	for action_id in CONTRACT.PLAYER_HELP.keys():
		var text: String = CONTRACT.build_player_tooltip(String(action_id))
		_check(not text.contains(" | ") and text.split("\n").size() >= 2, "Vertrag: %s ohne „|“, mit Erklärungszeile" % action_id)
		var longest := 0
		for line in CONTRACT.build_player_tooltip(String(action_id), "Stand: Trupp läuft zum Schiff und wartet auf die übrigen Leute am Zugang", "Erst einen Trupp auswählen, der noch nicht an Bord ist").split("\n"):
			longest = maxi(longest, line.length())
		_check(longest <= CONTRACT.TOOLTIP_LINE_LIMIT, "Vertrag: %s bricht um, längste Zeile %d ≤ %d Zeichen" % [action_id, longest, CONTRACT.TOOLTIP_LINE_LIMIT])
	var board_contract: String = CONTRACT.build_player_tooltip("board").replace("\n", " ")
	_check(board_contract.contains("3 Minuten") and board_contract.contains("von seinem Standort"),"Vertrag: Aufsitzen nennt Weg aus jeder Entfernung und Abbruch nach 3 Minuten")

	# Laufende Einsatzszene.
	if DisplayServer.get_name() == "headless":
		root.size = Vector2i(1920, 1080)
	var mission: Node = load("res://scenes/tests/mission_reactivity_test.tscn").instantiate()
	var setup: Node = mission.get_node("MissionSetup")
	setup.set("defer_friendly_runtime_activation", false)
	setup.set("selected_team_unit_ids", PackedStringArray(["unit_alpha", "unit_bravo", "unit_charlie", "unit_delta"]))
	setup.set("selected_team_fireteam_ids", PackedStringArray(["ft1", "ft1", "ft2", "ft3"]))
	root.add_child(mission)
	for _i in range(24):
		await process_frame
	var controller: Node = mission.get_node("TacticalController")
	controller.call("_set_selected_fireteams", PackedStringArray(["ft1"]), false)
	controller.call("_update_ui")
	for _i in range(12):
		await process_frame
	for spec in EXPECT:
		var button := mission.get_node_or_null(GRID + String(spec[0])) as Button
		if button == null:
			_check(false, "%s vorhanden" % spec[0])
			continue
		var text := button.tooltip_text
		var first := text.get_slice("\n", 0)
		_check(first == String(spec[1]), "%s: erste Zeile „%s“ (ist „%s“)" % [spec[0], spec[1], first])
		_check(text.replace("\n", " ").contains(String(spec[2])),"%s: Erklärung enthält „%s“" % [spec[0], spec[2]])
		_check(not text.begins_with("Ziel | ") and not text.contains("Regeln | ") and not text.contains("Plan | "), "%s: kein Gruppenpräfix" % spec[0])
	for spec in [["CautiousButton", "Vorsichtig"], ["NormalButton", "Normal"], ["AggressiveButton", "Aggressiv"]]:
		var stance := mission.get_node_or_null(STANCE + String(spec[0])) as Button
		_check(stance != null and stance.tooltip_text.begins_with(String(spec[1]) + "\n") and stance.tooltip_text.replace("\n", " ").contains("Beim Nehmen"),"Haltung %s: Name und Wirkung (%s)" % [spec[1], stance.tooltip_text.replace("\n", " ⏎ ") if stance != null else "fehlt"])
	var aggressive := mission.get_node_or_null(STANCE + "AggressiveButton") as Button
	_check(aggressive != null and String(aggressive.get_meta("mission_selected_fireteam_stance_player_label", "")) == "Aggressiv", "Haltung heißt „Aggressiv“ (seit Teil 3 Zeichen ohne Wort, Name als Metadatum)")
	var board := mission.get_node_or_null(BASE + "FireteamPanel/A5TeamBoard") as Button
	_check(board != null and board.tooltip_text.begins_with("Aufsitzen\n") and board.tooltip_text.contains("Stand: "), "Aufsitzen: Erklärung plus aktueller Stand (%s)" % (board.tooltip_text.replace("\n", " ⏎ ") if board != null else "fehlt"))

	# Bildrand: Das echte Tooltip-Fenster muss ganz im Bild liegen (Aufsitzen sitzt am rechten Rand).
	# Position prüft nur ein gerenderter Lauf (--resolution 1920x1080 und 1280x720); headless setzt Godot
	# das Tooltip-Fenster nicht in den Bildschirm, dort zählt nur, dass es kleiner als das Bild ist.
	var edge_targets := [BASE + "FireteamPanel/A5TeamBoard", GRID + "FireRuleSuppressButton", GRID + "GoCommandMatrixButton"]
	for path in edge_targets:
		await _check_tooltip_on_screen(mission.get_node_or_null(path) as Control)
	print("=== RESULTS: %d passed, %d failed ===" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


## Fährt mit der Maus über den Knopf, wartet auf das echte Tooltip-Fenster und prüft, dass es ganz im Bild liegt.
func _check_tooltip_on_screen(control: Control) -> void:
	var headless := DisplayServer.get_name() == "headless"
	var screen := root.get_visible_rect()
	var tag := "%dx%d%s" % [DisplayServer.window_get_size().x, DisplayServer.window_get_size().y, " headless" if headless else ""]
	if control == null or not control.is_visible_in_tree():
		_check(false, "%s: Knopf für Bildrand-Prüfung sichtbar" % tag)
		return
	var center := control.get_global_rect().get_center()
	for step in range(3):
		var motion := InputEventMouseMotion.new()
		motion.position = center + Vector2(step, 0)
		motion.global_position = motion.position
		root.push_input(motion, true)
		await process_frame
	await create_timer(1.2).timeout
	await process_frame
	var tip := Rect2()
	# Godot hängt das Tooltip-Fenster als internes Kind an den Knopf, nicht an das Hauptfenster.
	for child in control.get_children(true) + root.get_children(true):
		var popup := child as PopupPanel
		if popup != null and popup.visible:
			tip = Rect2(Vector2(popup.position), Vector2(popup.size))
	var inside := screen.encloses(tip) if not headless else (tip.size.x <= screen.size.x and tip.size.y <= screen.size.y)
	_check(tip.has_area() and inside, "%s: Tooltip von %s liegt ganz im Bild (%s in %s)" % [tag, control.name, str(tip), str(screen)])
	var away := InputEventMouseMotion.new()
	away.position = screen.size * Vector2(0.5, 0.2)
	away.global_position = away.position
	root.push_input(away, true)
	for _i in range(6):
		await process_frame

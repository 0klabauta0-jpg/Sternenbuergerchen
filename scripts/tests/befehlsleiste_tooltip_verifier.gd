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
	_check(CONTRACT.build_player_tooltip("board").contains("3 Minuten") and CONTRACT.build_player_tooltip("board").contains("von seinem Standort"), "Vertrag: Aufsitzen nennt Weg aus jeder Entfernung und Abbruch nach 3 Minuten")

	# Laufende Einsatzszene.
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
		_check(text.contains(String(spec[2])), "%s: Erklärung enthält „%s“" % [spec[0], spec[2]])
		_check(not text.begins_with("Ziel | ") and not text.contains("Regeln | ") and not text.contains("Plan | "), "%s: kein Gruppenpräfix" % spec[0])
	for spec in [["CautiousButton", "Vorsichtig"], ["NormalButton", "Normal"], ["AggressiveButton", "Aggressiv"]]:
		var stance := mission.get_node_or_null(STANCE + String(spec[0])) as Button
		_check(stance != null and stance.tooltip_text.begins_with(String(spec[1]) + "\n") and stance.tooltip_text.contains("Beim Nehmen"), "Haltung %s: Name und Wirkung (%s)" % [spec[1], stance.tooltip_text.replace("\n", " ⏎ ") if stance != null else "fehlt"])
	var aggressive := mission.get_node_or_null(STANCE + "AggressiveButton") as Button
	_check(aggressive != null and aggressive.text == "Aggressiv", "Haltung heißt „Aggressiv“")
	var board := mission.get_node_or_null(BASE + "FireteamPanel/A5TeamBoard") as Button
	_check(board != null and board.tooltip_text.begins_with("Aufsitzen\n") and board.tooltip_text.contains("Stand: "), "Aufsitzen: Erklärung plus aktueller Stand (%s)" % (board.tooltip_text.replace("\n", " ⏎ ") if board != null else "fehlt"))
	print("=== RESULTS: %d passed, %d failed ===" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)

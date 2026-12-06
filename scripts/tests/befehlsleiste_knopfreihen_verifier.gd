extends SceneTree
## Befehlsleiste Teil 2 (06.12.2026): Haltung und Feuerregel als zwei gleich gebaute Knopfreihen.
## Die aktive Wahl folgt dem bestätigten Zustand des Controllers; die UI hält keinen eigenen Wert.

const BASE := "TacticalUI/BottomDock/BottomMargin/BottomRow/"
const GRID := BASE + "CommandPanel/CommandMargin/CommandScroll/CommandVBox/CommandGrid/"
const STANCE := BASE + "FireteamPanel/FireteamMargin/FireteamVBox/FireteamBodyRow/FireteamInfoScroll/FireteamInfoVBox/TacticalStancePanel/MarginContainer/VBoxContainer/HBoxContainer/"
const FIRE := ["FireRuleHoldButton", "FireRuleReturnButton", "FireRuleFreeButton", "FireRuleSuppressButton"]
const STANCES := ["CautiousButton", "NormalButton", "AggressiveButton"]

var _passed := 0
var _failed := 0
var _mission: Node
var _controller: Node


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
	for size in [Vector2i(1920, 1080), Vector2i(1280, 720)]:
		await _run_size(size)
	print("=== RESULTS: %d passed, %d failed ===" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _buttons(prefix: String, names: Array) -> Array[Button]:
	var result: Array[Button] = []
	for name in names:
		var button := _mission.get_node_or_null(prefix + String(name)) as Button
		if button != null:
			result.append(button)
	return result


func _selected(buttons: Array[Button]) -> Array[String]:
	var result: Array[String] = []
	for button in buttons:
		if bool(button.get_meta("a5_parameter_selected", false)):
			result.append(String(button.name))
	return result


func _refresh() -> void:
	_controller.call("_update_ui")
	for _i in range(6):
		await process_frame


func _run_size(size: Vector2i) -> void:
	var tag := "%dx%d" % [size.x, size.y]
	root.size = size
	_mission = load("res://scenes/tests/mission_reactivity_test.tscn").instantiate()
	var setup: Node = _mission.get_node("MissionSetup")
	setup.set("defer_friendly_runtime_activation", false)
	setup.set("selected_team_unit_ids", PackedStringArray(["unit_alpha", "unit_bravo", "unit_charlie", "unit_delta"]))
	setup.set("selected_team_fireteam_ids", PackedStringArray(["ft1", "ft1", "ft2", "ft3"]))
	root.add_child(_mission)
	for _i in range(24):
		await process_frame
	_controller = _mission.get_node("TacticalController")
	_controller.call("_set_selected_fireteams", PackedStringArray(["ft1"]), false)
	await _refresh()

	var fire := _buttons(GRID, FIRE)
	var stances := _buttons(STANCE, STANCES)
	_check(fire.size() == 4 and stances.size() == 3, "%s: vier Feuer- und drei Haltungsknöpfe vorhanden" % tag)
	var selector := _mission.get_node_or_null(BASE + "FireteamPanel/A5FireRuleSelector") as Control
	_check(selector == null or not selector.is_visible_in_tree(), "%s: keine Auswahlliste mehr sichtbar" % tag)

	# Geometrie: zwei Reihen, gleiche Höhe, gleicher linker Rand und gleiche Gesamtbreite, ohne Überlappung.
	var fire_ok := true
	var fire_rects: Array[Rect2] = []
	for button in fire:
		var r := button.get_global_rect()
		fire_rects.append(r)
		fire_ok = fire_ok and button.is_visible_in_tree() and absf(r.size.y - 28.0) < 0.6 and r.size.x >= 56.0
	for i in range(1, fire_rects.size()):
		fire_ok = fire_ok and fire_rects[i].position.x >= fire_rects[i - 1].end.x - 0.5 and absf(fire_rects[i].position.y - fire_rects[0].position.y) < 0.6
	_check(fire_ok, "%s: Feuerregel als sichtbare Knopfreihe 28 px hoch, nebeneinander ohne Überlappung (%s)" % [tag, str(fire_rects)])
	var stance_ok := true
	var stance_rects: Array[Rect2] = []
	for button in stances:
		var r := button.get_global_rect()
		stance_rects.append(r)
		stance_ok = stance_ok and button.is_visible_in_tree() and absf(r.size.y - 28.0) < 0.6 and r.size.x >= 88.0
	for i in range(1, stance_rects.size()):
		stance_ok = stance_ok and stance_rects[i].position.x >= stance_rects[i - 1].end.x - 0.5 and absf(stance_rects[i].position.y - stance_rects[0].position.y) < 0.6
	_check(stance_ok, "%s: Haltung als Knopfreihe 28 px hoch, je mindestens 88 px breit (%s)" % [tag, str(stance_rects)])
	if fire_rects.size() == 4 and stance_rects.size() == 3:
		_check(absf(fire_rects[0].position.x - stance_rects[0].position.x) < 1.0 and absf(fire_rects[3].end.x - stance_rects[2].end.x) < 1.0, "%s: beide Reihen fluchten links und rechts" % tag)
		_check(stance_rects[0].end.y <= fire_rects[0].position.y, "%s: Haltung steht über Feuer, keine Überdeckung" % tag)
	var fits := true
	var fit_notes: PackedStringArray = []
	for button in fire + stances:
		var font := button.get_theme_font("font")
		var text_width := font.get_string_size(button.text, HORIZONTAL_ALIGNMENT_LEFT, -1, button.get_theme_font_size("font_size")).x
		var icon_width := 0.0
		if button.icon != null:
			icon_width = float(button.get_theme_constant("icon_max_width")) + float(button.get_theme_constant("h_separation"))
		var box := button.get_theme_stylebox("normal")
		var inner := button.size.x - (box.get_margin(SIDE_LEFT) + box.get_margin(SIDE_RIGHT) if box != null else 0.0)
		if text_width + icon_width > inner + 0.5:
			fits = false
			fit_notes.append("%s %.0f+%.0f>%.0f" % [button.text, text_width, icon_width, inner])
	_check(fits, "%s: alle Beschriftungen passen ungekürzt (%s)" % [tag, ", ".join(fit_notes)])
	var stance_heading := _mission.get_node_or_null(BASE + "FireteamPanel/A5StanceHeading") as Label
	var fire_heading := _mission.get_node_or_null(BASE + "FireteamPanel/A5FireRuleHeading") as Label
	_check(stance_heading != null and stance_heading.text == "Haltung" and fire_heading != null and fire_heading.text == "Feuer", "%s: Kopfwörter Haltung und Feuer" % tag)

	var free := _mission.get_node_or_null(GRID + "FireRuleFreeButton") as Button
	_check(free != null and not free.disabled and free.tooltip_text.begins_with("Feuer frei\n") and not free.tooltip_text.contains("Gerade nicht möglich"), "%s: bedienbarer Feuerknopf meldet keinen Sperrgrund (%s)" % [tag, free.tooltip_text.replace("\n", " ⏎ ") if free != null else "fehlt"])

	# Auswahl folgt dem bestätigten Zustand.
	_check(_selected(fire).size() == 1, "%s: genau eine Feuerregel ist hervorgehoben (%s)" % [tag, str(_selected(fire))])
	_check(_selected(stances).size() == 1, "%s: genau eine Haltung ist hervorgehoben (%s)" % [tag, str(_selected(stances))])
	var hold := _mission.get_node_or_null(GRID + "FireRuleHoldButton") as Button
	if hold != null and not hold.disabled:
		hold.pressed.emit()
		await _refresh()
		_check(_selected(fire) == ["FireRuleHoldButton"], "%s: Klick auf Feuer halten geht über den Befehlsweg und hebt danach genau diesen Knopf hervor (%s)" % [tag, str(_selected(fire))])
	else:
		_check(false, "%s: Feuer halten ist bedienbar" % tag)
	var aggressive := _mission.get_node_or_null(STANCE + "AggressiveButton") as Button
	if aggressive != null and not aggressive.disabled:
		aggressive.pressed.emit()
		await _refresh()
		_check(_selected(stances) == ["AggressiveButton"], "%s: Klick auf Aggressiv hebt nach dem Befehl genau diesen Knopf hervor (%s)" % [tag, str(_selected(stances))])
	else:
		_check(false, "%s: Aggressiv ist bedienbar" % tag)
	var normal_style := (fire[1] as Button).get_theme_stylebox("normal")
	var selected_style := hold.get_theme_stylebox("normal") if hold != null else null
	_check(normal_style != null and selected_style != null and normal_style != selected_style, "%s: aktive Wahl hat ein eigenes Aussehen" % tag)
	_mission.queue_free()
	for _i in range(4):
		await process_frame

extends SceneTree
## Task ANFLUG_HALTUNG_FLIEGERKARTE_2026_12_06: Anflugart und Haltung direkt auf der Schiffskarte rechts.
## Prueft: Zeichenknoepfe vorhanden, Namen im Hinweis, aktive Wahl sichtbar, Klick laeuft ueber den Controllerbefehl
## (gleiche Methode wie das Detailfenster), und die Karte bleibt exakt so gross wie vorher (gemessen auf main 248b8cfcc).

const PANEL: String = "TacticalUI/MissionDropshipPanel"
const CARD: String = PANEL + "/CompactCard"
const ROW: String = CARD + "/Contents/ApproachRow"
const PICKER: String = ROW + "/ApproachProfilePicker"
## Vorher-Messung (main 248b8cfcc, mission_a5_dichte_verifier, zwei Schiffe, Landezone gesetzt): Panelgroesse je Viewport.
const BASELINE_PANEL := {
	Vector2i(1280, 720): Vector2(304, 206),
	Vector2i(1920, 1080): Vector2(320, 219),
	Vector2i(3440, 1440): Vector2(376, 239),
}
## Zeilenhoehe der Richtungsscheibe (vorher Ueberschrift + Scheibe 96x56).
const ROW_HEIGHT := 56.0

var _passed: int = 0
var _failed: int = 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	for vp in BASELINE_PANEL.keys():
		await _check(vp)
	print("=== RESULTS: %d passed, %d failed ===" % [_passed, _failed])
	quit(0 if _failed == 0 and _passed > 0 else 1)


func _check(vp: Vector2i) -> void:
	root.content_scale_size = Vector2i.ZERO
	root.size = vp
	var tag: String = str(vp)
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
	var planning: Dictionary = Dictionary(controller.call("get_planning_state"))
	planning["mission_drop_craft_id"] = "a5_ui_lz_1"
	planning["mission_drop_state"] = "waiting"
	planning["mission_drop_cards"] = [
		{"craft_id": "a5_ui_lz_1", "craft_type": "dropship", "display_name": "Entermesser", "state": "waiting", "eta_seconds": 0, "progress": 0, "passenger_count": 2, "embarked_unit_ids": ["unit_alpha"], "has_lz_position": true, "has_embarked_payload": true, "approach_angle": "NW"},
		{"craft_id": "a5_ui_lz_2", "craft_type": "dropship", "display_name": "Zweites Schiff", "state": "to_mission", "eta_seconds": 30, "progress": 0, "passenger_count": 0, "embarked_unit_ids": [], "has_lz_position": false}]
	controller.call("set_planning_state", planning)
	for _i in range(16):
		await process_frame
	var panel := mission.get_node(PANEL) as Control
	var row := mission.get_node(ROW) as Control
	var picker := mission.get_node_or_null(PICKER) as Control
	var dial := mission.get_node(ROW + "/ApproachDial") as Control
	var base: Vector2 = BASELINE_PANEL[vp]
	var before: Vector2 = panel.get_global_rect().size
	print("MESSUNG %s Karte %s (vorher %s), Zeile %s" % [tag, str(before), str(base), str(row.size)])
	_expect(before.is_equal_approx(base), "%s: Kartengroesse %s == vorher %s" % [tag, str(before), str(base)])
	_expect(absf(row.size.y - ROW_HEIGHT) <= 0.5, "%s: Zeile Richtung/Anflug hoch %s == %s" % [tag, str(row.size.y), str(ROW_HEIGHT)])
	_expect(picker != null and picker.is_visible_in_tree(), "%s: Anflug-/Haltungsknoepfe sichtbar bei Landepunktwahl" % tag)
	if picker == null:
		mission.queue_free()
		return
	var buttons: Dictionary = {}
	for kind_id in ["path_tief", "path_normal", "path_steil", "style_vorsichtig", "style_normal", "style_aggressiv"]:
		var b := picker.find_child(kind_id, true, false) as Button
		buttons[kind_id] = b
		_expect(b != null and b.is_visible_in_tree() and not b.disabled, "%s: Knopf %s sichtbar und bedienbar" % [tag, kind_id])
		if b == null:
			continue
		_expect(b.text.is_empty(), "%s: %s nur Zeichen, kein Text" % [tag, kind_id])
		var r: Rect2 = b.get_global_rect()
		_expect(panel.get_global_rect().grow(0.5).encloses(r), "%s: %s liegt in der Karte" % [tag, kind_id])
		_expect(not r.intersects(dial.get_global_rect()), "%s: %s ueberdeckt die Richtungsscheibe nicht" % [tag, kind_id])
	var names := {"path_tief": "Tiefflug", "path_normal": "Anflug: Normal", "path_steil": "Steil", "style_vorsichtig": "Vorsichtig", "style_normal": "Haltung: Normal", "style_aggressiv": "Aggressiv"}
	for kind_id in names:
		var b: Button = buttons[kind_id]
		_expect(b != null and b.tooltip_text.contains(String(names[kind_id])), "%s: Hinweis %s nennt %s" % [tag, kind_id, names[kind_id]])
	# Ausgangswahl: je Zeile genau ein aktiver Knopf, und er folgt dem Controller (Plan des Schiffs).
	_expect_active(picker, controller, tag, "Ausgang")
	# Klick Tiefflug und Aggressiv: derselbe Controllerbefehl wie im Detailfenster, danach zeigt die Karte die neue Wahl.
	(buttons["path_tief"] as Button).pressed.emit()
	(buttons["style_aggressiv"] as Button).pressed.emit()
	for _i in range(8):
		await process_frame
	controller.call("_update_ui")
	for _i in range(4):
		await process_frame
	_expect(String(controller.get("_current_approach_path")) == "tief", "%s: Klick Tiefflug setzt Anflugart im Controller (ist %s)" % [tag, String(controller.get("_current_approach_path"))])
	_expect(String(controller.get("_current_approach_style")) == "aggressiv", "%s: Klick Aggressiv setzt Haltung im Controller (ist %s)" % [tag, String(controller.get("_current_approach_style"))])
	_expect_active(picker, controller, tag, "nach Klick")
	_expect(String(picker.call("get_active_path")) == "tief" and String(picker.call("get_active_style")) == "aggressiv", "%s: Karte zeigt Tiefflug + Aggressiv aktiv" % tag)
	var active := buttons["path_tief"] as Button
	_expect(active.get_theme_stylebox("pressed") is StyleBoxFlat and (active.get_theme_stylebox("pressed") as StyleBoxFlat).bg_color == UiTokens.AMBER, "%s: aktive Wahl deutlich (Fuellung AMBER)" % tag)
	(buttons["path_steil"] as Button).pressed.emit()
	(buttons["style_vorsichtig"] as Button).pressed.emit()
	for _i in range(8):
		await process_frame
	_expect(String(controller.get("_current_approach_path")) == "steil" and String(controller.get("_current_approach_style")) == "vorsichtig", "%s: Klick Steil + Vorsichtig im Controller" % tag)
	_expect_active(picker, controller, tag, "nach zweitem Klick")
	var after: Vector2 = panel.get_global_rect().size
	_expect(after.is_equal_approx(base), "%s: Kartengroesse nach Wahl %s == vorher %s" % [tag, str(after), str(base)])
	# Die UI haelt keinen eigenen Zustand: wird der Plan im Controller geaendert, folgt die Karte.
	controller.call("_select_approach_path", "normal")
	controller.call("_select_approach_style", "normal")
	for _i in range(6):
		await process_frame
	_expect(String(picker.call("get_active_path")) == "normal" and String(picker.call("get_active_style")) == "normal", "%s: Karte folgt dem Controllerplan (normal/normal)" % tag)
	mission.queue_free()
	for _i in range(4):
		await process_frame


func _expect_active(picker: Control, controller: Node, tag: String, phase: String) -> void:
	for row_name in ["PathRow", "StyleRow"]:
		var count: int = 0
		for child in picker.get_node(row_name).get_children():
			if (child as Button).button_pressed:
				count += 1
		_expect(count == 1, "%s %s: %s genau ein aktiver Knopf (%d)" % [tag, phase, row_name, count])
	_expect(String(picker.call("get_active_path")) == String(controller.get("_current_approach_path")), "%s %s: aktive Anflugart == Controller (%s)" % [tag, phase, String(controller.get("_current_approach_path"))])
	_expect(String(picker.call("get_active_style")) == String(controller.get("_current_approach_style")), "%s %s: aktive Haltung == Controller (%s)" % [tag, phase, String(controller.get("_current_approach_style"))])


func _expect(value: bool, label: String) -> void:
	if value:
		_passed += 1
		print("PASS: " + label)
	else:
		_failed += 1
		print("FAIL: " + label)

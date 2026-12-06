extends SceneTree
## Task ANFLUG_HALTUNG_FLIEGERKARTE_2026_12_06: Anflugart und Haltung direkt auf der Schiffskarte rechts.
## Prueft: Zeichenknoepfe vorhanden, Namen im Hinweis, aktive Wahl sichtbar, Klick laeuft ueber den Controllerbefehl
## (gleiche Methode wie das Detailfenster), und die Karte bleibt exakt so gross wie vorher (gemessen auf main 1bd49a69f).
## Icons (Nachtrag 06.12.): Zeichen aus UiShellIcons (anflug_* / haltung_*), Ersatzzeichen wenn eine Datei fehlt.

const PANEL: String = "TacticalUI/MissionDropshipPanel"
const CARD: String = PANEL + "/CompactCard"
const ROW: String = CARD + "/Contents/ApproachRow"
const PICKER: String = ROW + "/ApproachProfilePicker"
## Vorher-Messung: Presenter von main 1bd49a69f (ohne Anflug-/Haltungsknoepfe), zwei Schiffe, Landezone gesetzt.
## (Auf main 248b8cfcc waren es 304x206 / 320x219 / 376x239; die Karte ist durch spaetere main-Aenderungen niedriger
## geworden, mit und ohne diese Knoepfe gleich.)
const BASELINE_PANEL := {
	Vector2i(1280, 720): Vector2(304, 200),
	Vector2i(1920, 1080): Vector2(320, 211),
	Vector2i(3440, 1440): Vector2(376, 231),
}
const ICON_IDS := {
	"path_tief": "anflug_tief", "path_normal": "anflug_normal", "path_steil": "anflug_steil",
	"style_vorsichtig": "haltung_vorsichtig", "style_normal": "haltung_normal", "style_aggressiv": "haltung_aggressiv",
}
## Zeilenhoehe der Richtungsscheibe (vorher Ueberschrift + Scheibe 96x56).
const ROW_HEIGHT := 56.0

var _passed: int = 0
var _failed: int = 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_icons_vorladen()
	await _check_fallback()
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
		var icon_id: String = ICON_IDS[kind_id]
		_expect(b.icon != null and b.icon == UiShellIcons.get_icon(icon_id), "%s: %s zeigt Icon %s aus UiShellIcons" % [tag, kind_id, icon_id])
		_expect(b.get_theme_constant("icon_max_width") <= int(b.size.y), "%s: %s Icon passt in den Knopf (%d <= %d)" % [tag, kind_id, b.get_theme_constant("icon_max_width"), int(b.size.y)])
	# Platzregel unabhaengig von main: der Waehler ist nie hoeher als die Scheibe und nie breiter als der Platz daneben.
	var sep: float = float((row as HBoxContainer).get_theme_constant("separation")) if row is HBoxContainer else 0.0
	_expect(picker.get_combined_minimum_size().y <= dial.get_combined_minimum_size().y + 0.5, "%s: Waehler-Mindesthoehe %s <= Scheibe %s" % [tag, str(picker.get_combined_minimum_size().y), str(dial.get_combined_minimum_size().y)])
	_expect(picker.get_combined_minimum_size().x + sep + dial.size.x <= row.size.x + 0.5, "%s: Waehler-Mindestbreite %s passt neben die Scheibe (Zeile %s)" % [tag, str(picker.get_combined_minimum_size().x), str(row.size.x)])
	var names := {"path_tief": "Tiefflug", "path_normal": "Anflug: Normal", "path_steil": "Steil", "style_vorsichtig": "Vorsichtig", "style_normal": "Haltung: Normal", "style_aggressiv": "Aggressiv"}
	for kind_id in names:
		var b: Button = buttons[kind_id]
		_expect(b != null and b.tooltip_text.contains(String(names[kind_id])), "%s: Hinweis %s nennt %s" % [tag, kind_id, names[kind_id]])
	var probe: Button = buttons["path_normal"]
	_expect(probe.get_theme_color("icon_normal_color") == UiTokens.TEXT and probe.get_theme_color("icon_pressed_color") == UiTokens.INK and probe.get_theme_color("icon_hover_pressed_color") == UiTokens.INK and probe.get_theme_color("icon_disabled_color") == UiTokens.TEXT_DISABLED, "%s: Icon-Farben Ruhe TEXT, gewaehlt INK auf AMBER, gesperrt TEXT_DISABLED" % tag)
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


## Wie im Spiel nach dem Import: die echten SVG-Dateien als Textur in den Zwischenspeicher von UiShellIcons legen.
## Der gemeinsame Importcache der Pruefumgebung ist nur lesend eingebunden und kennt die neuen Dateien eventuell nicht;
## ist eine Datei schon importiert, bleibt die importierte Textur.
func _icons_vorladen() -> void:
	for id in ICON_IDS.values():
		var path: String = UiShellIcons.DIR + String(id) + ".svg"
		_expect(FileAccess.file_exists(path), "Icon-Datei %s vorhanden" % path)
		if UiShellIcons._cache.has(id):
			continue
		var image := Image.new()
		if image.load_svg_from_string(FileAccess.get_file_as_string(path), 1.0) == OK:
			UiShellIcons._cache[id] = ImageTexture.create_from_image(image)
		_expect(UiShellIcons._cache.has(id), "Icon %s ladbar" % id)


## Fehlt eine Icon-Datei, bleibt der Knopf bedienbar und zeichnet sein Ersatzzeichen (gleiche Groesse).
func _check_fallback() -> void:
	var picker_script: GDScript = load("res://scripts/ui/components/approach_profile_picker.gd")
	var picker: Control = picker_script.new()
	# Ersatzfall nachstellen: get_icon haette null geliefert (Datei fehlt oder nicht importiert).
	var steil := picker.find_child("path_steil", true, false) as Button
	steil.icon = null
	root.add_child(picker)
	await process_frame
	_expect(steil.icon == null and String(steil.get("glyph")) == "path_steil", "Ersatz: ohne Icon behaelt path_steil sein Strichzeichen")
	_expect(steil.get_combined_minimum_size().is_equal_approx(picker_script.BUTTON_SIZE), "Ersatz: Knopfgroesse ohne Icon %s == %s" % [str(steil.get_combined_minimum_size()), str(picker_script.BUTTON_SIZE)])
	var tief := picker.find_child("path_tief", true, false) as Button
	_expect(tief.get_combined_minimum_size().is_equal_approx(picker_script.BUTTON_SIZE), "Knopfgroesse mit Icon %s == %s" % [str(tief.get_combined_minimum_size()), str(picker_script.BUTTON_SIZE)])
	picker.queue_free()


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

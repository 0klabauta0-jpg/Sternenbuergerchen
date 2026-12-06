extends SceneTree
## Prüfer Tastenbelegung (docs/tasks/TASTENBELEGUNG_2026_12_06.md).
## Katalog: Ändern, Speichern, neu Laden, InputMap; Vorlage Pfeiltasten; Reset je Zeile und alle; Konflikt (tauschen/abbrechen);
## feste Tasten; andere Einstellungen bleiben erhalten. Tabelle: Aufnahme per Tastendruck, Esc bricht ab, Konfliktleiste,
## Vorlage im Aufklappfeld. Hauptmenü und Spielmenü (F1) zeigen dieselbe Tabelle. Tastenkappen und Gedanken-Hinweis lesen den Katalog.
## Aufruf: godot --headless --path . -s res://scripts/tests/tastenbelegung_verifier.gd

const CATALOG := preload("res://scripts/ui/input_binding_catalog.gd")
const TABLE_SCRIPT := preload("res://scripts/ui/input_binding_table.gd")
const SETTINGS := preload("res://scripts/ui/game_settings_contract.gd")
const A5 := preload("res://scripts/ui/mission_a5_hud_layout.gd")
const COMIC := preload("res://scripts/ui/comic_bubble_settings.gd")
const MAIN_MENU_SCENE_PATH := "res://scenes/ui/main_menu.tscn"

var _passed: int = 0
var _failed: int = 0
var _cfg: String = ""


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, label: String, detail: String = "") -> void:
	if condition:
		_passed += 1
		print("PASS: ", label)
	else:
		_failed += 1
		print("FAIL: ", label, ("  [" + detail + "]") if not detail.is_empty() else "")


func _frames(count: int) -> void:
	for _i in count:
		await process_frame


func _key_specs(action: String) -> PackedStringArray:
	var result := PackedStringArray()
	for event: InputEvent in InputMap.action_get_events(StringName(action)):
		if event is InputEventKey:
			result.append(CATALOG.spec_from_event(event as InputEventKey))
	return result


func _key(physical: Key, shift: bool = false) -> InputEventKey:
	var event := InputEventKey.new()
	event.physical_keycode = physical
	event.keycode = physical
	event.shift_pressed = shift
	event.pressed = true
	return event


func _run() -> void:
	await _frames(2)
	_cfg = "user://tastenbelegung_verifier_%d.cfg" % Time.get_ticks_usec()
	_test_catalog()
	_test_change_save_reload()
	_test_other_settings_kept()
	_test_arrows_preset()
	_test_reset()
	_test_conflict()
	_test_reserved_and_normalize()
	_test_key_text_consumers()
	await _test_table()
	await _test_main_menu_and_escape_menu()
	CATALOG.apply_bindings(CATALOG.get_default_bindings())
	DirAccess.remove_absolute(ProjectSettings.globalize_path(_cfg))
	print("=== RESULTS: %d passed, %d failed ===" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _test_catalog() -> void:
	var defaults: Dictionary = CATALOG.get_default_bindings()
	_check(defaults.size() >= 20, "Katalog: mindestens 20 belegbare Aktionen", str(defaults.size()))
	_check(CATALOG.find_conflicts(defaults).is_empty(), "Standard ohne Doppelbelegung", str(CATALOG.find_conflicts(defaults)))
	_check(CATALOG.find_conflicts(CATALOG.get_preset_bindings(CATALOG.PRESET_ARROWS)).is_empty(), "Vorlage Pfeiltasten ohne Doppelbelegung")
	var groups := {}
	for entry: Dictionary in CATALOG.get_actions():
		groups[String(entry.group)] = true
	_check(groups.size() == CATALOG.get_groups().size(), "Jede Gruppe hat Aktionen", str(groups.keys()))
	var reserved_in_defaults := PackedStringArray()
	for action: String in defaults:
		for spec: String in Array(defaults[action]):
			if CATALOG.is_reserved_spec(spec):
				reserved_in_defaults.append(action)
	_check(reserved_in_defaults.is_empty(), "Standard nutzt keine feste Taste", ", ".join(reserved_in_defaults))
	# Standard entspricht der project.godot-Belegung (Tastaturteil) für die dort definierten Aktionen.
	var mismatch := PackedStringArray()
	for action: String in ["tactical_camera_pan_up", "tactical_camera_rotate_left", "tactical_cycle_fireteam_previous", "tactical_execute_orders", "world_pause_toggle"]:
		var project_events: Array = ProjectSettings.get_setting("input/" + action, {}).get("events", [])
		var project_specs := PackedStringArray()
		for event: InputEvent in project_events:
			if event is InputEventKey:
				project_specs.append(CATALOG.spec_from_event(event as InputEventKey))
		var wanted := PackedStringArray()
		for spec: String in Array(defaults[action]):
			if not spec.is_empty():
				wanted.append(spec)
		if project_specs != wanted:
			mismatch.append("%s %s!=%s" % [action, project_specs, wanted])
	_check(mismatch.is_empty(), "Standard gleich project.godot", "; ".join(mismatch))
	var descriptors: Array = SETTINGS.get_input_action_descriptors()
	var empty_prompts := PackedStringArray()
	for d: Dictionary in descriptors:
		if String(d.prompt).is_empty():
			empty_prompts.append(String(d.action))
	_check(descriptors.size() == CATALOG.get_actions().size() and empty_prompts.is_empty(), "Einstellungs-Beschreibung kommt aus dem Katalog, jede Zeile mit Taste", ", ".join(empty_prompts))


func _test_change_save_reload() -> void:
	var result: Dictionary = CATALOG.assign(CATALOG.get_default_bindings(), "tactical_camera_pan_up", 0, "k:%d" % KEY_I)
	_check(String(result.status) == "assigned", "Ändern: Taste I auf Kamera hoch", String(result.status))
	var bindings: Dictionary = result.bindings
	_check(CATALOG.save_bindings(bindings, _cfg) == OK, "Speichern in Einstellungsdatei")
	var config := ConfigFile.new()
	_check(config.load(_cfg) == OK and config.has_section_key(CATALOG.CONFIG_SECTION, CATALOG.CONFIG_KEY_BINDINGS), "Belegung steht unter [input]")
	var loaded: Dictionary = CATALOG.load_bindings(_cfg)
	_check(loaded == CATALOG.normalize_bindings(bindings), "Neu laden ergibt dieselbe Belegung")
	CATALOG.apply_bindings(CATALOG.get_default_bindings())
	CATALOG.apply_saved(_cfg)
	var specs := _key_specs("tactical_camera_pan_up")
	_check(specs.has("k:%d" % KEY_I) and not specs.has("k:%d" % KEY_W), "InputMap nach Laden: Kamera hoch = I (nicht W)", str(specs))
	_check(specs.has("k:%d" % KEY_UP), "Taste 2 (Pfeil hoch) bleibt", str(specs))
	var mouse_kept := false
	for event: InputEvent in InputMap.action_get_events(&"tactical_select"):
		mouse_kept = mouse_kept or event is InputEventMouseButton
	_check(mouse_kept, "Mausaktionen bleiben unberührt")
	_check(CATALOG.read_input_map() == loaded, "InputMap und gespeicherte Belegung stimmen überein")


func _test_other_settings_kept() -> void:
	var settings: Dictionary = SETTINGS.load_settings(_cfg)
	settings[SETTINGS.KEY_MASTER_VOLUME] = 33.0
	_check(SETTINGS.save_settings(settings, _cfg) == OK, "Allgemeine Einstellungen speichern")
	_check(CATALOG.load_bindings(_cfg)["tactical_camera_pan_up"][0] == "k:%d" % KEY_I, "Allgemeines Speichern lässt Tastenbelegung stehen")
	var bindings: Dictionary = CATALOG.load_bindings(_cfg)
	bindings = CATALOG.assign(bindings, "tactical_issue_breach", 1, "k:%d" % KEY_N).bindings
	CATALOG.save_bindings(bindings, _cfg)
	_check(is_equal_approx(float(SETTINGS.load_settings(_cfg)[SETTINGS.KEY_MASTER_VOLUME]), 33.0), "Tasten speichern lässt Lautstärke stehen")


func _test_arrows_preset() -> void:
	var arrows: Dictionary = CATALOG.get_preset_bindings(CATALOG.PRESET_ARROWS)
	CATALOG.save_bindings(arrows, _cfg)
	CATALOG.apply_saved(_cfg)
	_check(_key_specs("tactical_camera_pan_up") == PackedStringArray(["k:%d" % KEY_UP]), "Pfeiltasten: Kamera hoch nur Pfeil hoch", str(_key_specs("tactical_camera_pan_up")))
	_check(_key_specs("tactical_camera_pan_left") == PackedStringArray(["k:%d" % KEY_LEFT]), "Pfeiltasten: Kamera links nur Pfeil links")
	_check(CATALOG.find_binding(arrows, "k:%d" % KEY_W).is_empty() and CATALOG.find_binding(arrows, "k:%d" % KEY_A).is_empty(), "Pfeiltasten: W und A sind frei")
	_check(_key_specs("tactical_camera_rotate_left").has("k:%d" % KEY_END), "Pfeiltasten: Drehen links auf Ende")
	_check(CATALOG.match_preset(CATALOG.load_bindings(_cfg)) == CATALOG.PRESET_ARROWS, "Gespeicherte Belegung wird als Vorlage Pfeiltasten erkannt")
	# Nach der Vorlage ist W frei und lässt sich ohne Konflikt anders belegen.
	var result: Dictionary = CATALOG.assign(arrows, "tactical_execute_orders", 1, "k:%d" % KEY_W)
	_check(String(result.status) == "assigned", "Freie Taste W lässt sich danach belegen", String(result.status))


func _test_reset() -> void:
	var bindings: Dictionary = CATALOG.get_preset_bindings(CATALOG.PRESET_ARROWS)
	bindings = CATALOG.assign(bindings, "tactical_issue_move", 0, "k:%d" % KEY_W).bindings
	var row_reset: Dictionary = CATALOG.reset_action(bindings, "tactical_camera_pan_up")
	_check(Array(row_reset["tactical_camera_pan_up"]) == Array(CATALOG.get_default_bindings()["tactical_camera_pan_up"]), "Reset Zeile: Kamera hoch wieder W / Pfeil hoch")
	_check(String(Array(row_reset["tactical_issue_move"])[0]) == "", "Reset Zeile macht W bei der anderen Aktion frei (kein stilles Doppel)")
	_check(CATALOG.find_conflicts(row_reset).is_empty(), "Reset Zeile ohne Doppelbelegung")
	_check(Array(row_reset["tactical_camera_pan_left"]) == Array(bindings["tactical_camera_pan_left"]), "Reset Zeile ändert andere Zeilen nicht")
	CATALOG.save_bindings(CATALOG.get_default_bindings(), _cfg)
	CATALOG.apply_saved(_cfg)
	_check(CATALOG.match_preset(CATALOG.read_input_map()) == CATALOG.PRESET_STANDARD, "Reset alle: InputMap wieder Standard")


func _test_conflict() -> void:
	var defaults: Dictionary = CATALOG.get_default_bindings()
	var result: Dictionary = CATALOG.assign(defaults, "tactical_camera_pan_up", 0, "k:%d" % KEY_S)
	_check(String(result.status) == "conflict" and String(result.other_action) == "tactical_camera_pan_down" and int(result.other_slot) == 0, "Konflikt: S gehört Kamera runter", str(result.get("other_action", "")))
	_check(Dictionary(result.bindings) == defaults, "Konflikt ohne Bestätigung ändert nichts")
	var swapped: Dictionary = CATALOG.assign(defaults, "tactical_camera_pan_up", 0, "k:%d" % KEY_S, true)
	_check(String(swapped.status) == "assigned", "Tauschen bestätigt")
	_check(String(Array(swapped.bindings["tactical_camera_pan_up"])[0]) == "k:%d" % KEY_S and String(Array(swapped.bindings["tactical_camera_pan_down"])[0]) == "k:%d" % KEY_W, "Tauschen: hoch=S, runter=W")
	_check(CATALOG.find_conflicts(swapped.bindings).is_empty(), "Nach dem Tauschen keine Doppelbelegung")
	var same_row: Dictionary = CATALOG.assign(defaults, "tactical_camera_pan_up", 1, "k:%d" % KEY_W, true)
	_check(Array(same_row.bindings["tactical_camera_pan_up"]) == ["k:%d" % KEY_UP, "k:%d" % KEY_W], "Tauschen in derselben Zeile tauscht die Spalten", str(same_row.bindings["tactical_camera_pan_up"]))
	var modifier: Dictionary = CATALOG.assign(defaults, "tactical_issue_move", 0, "shift+k:%d" % KEY_TAB)
	_check(String(modifier.status) == "conflict" and String(modifier.other_action) == "tactical_cycle_fireteam_previous", "Konflikt erkennt Umschalt + Tab")
	var plain: Dictionary = CATALOG.assign(defaults, "tactical_issue_move", 0, "ctrl+k:%d" % KEY_TAB)
	_check(String(plain.status) == "assigned", "Strg + Tab ist eine andere Taste als Tab")
	var doubled: Dictionary = defaults.duplicate(true)
	doubled["tactical_issue_take"] = ["k:%d" % KEY_G, ""]
	_check(CATALOG.find_conflicts(doubled).has("k:%d" % KEY_G), "Doppelbelegung aus Datei wird sichtbar gemeldet")


func _test_reserved_and_normalize() -> void:
	var defaults: Dictionary = CATALOG.get_default_bindings()
	for code: Key in [KEY_ESCAPE, KEY_F1, KEY_F9]:
		var result: Dictionary = CATALOG.assign(defaults, "tactical_issue_move", 0, "k:%d" % code)
		_check(String(result.status) == "reserved", "Feste Taste %s nicht belegbar" % OS.get_keycode_string(code), String(result.status))
	var raw := {"tactical_issue_move": ["k:%d" % KEY_F1, "unsinn"], "gibt_es_nicht": ["k:65", ""], "tactical_issue_take": "kaputt"}
	var normalized: Dictionary = CATALOG.normalize_bindings(raw)
	_check(Array(normalized["tactical_issue_move"]) == ["", ""], "Datei mit fester Taste/Unsinn wird bereinigt")
	_check(not normalized.has("gibt_es_nicht"), "Unbekannte Aktion fällt weg")
	_check(Array(normalized["tactical_issue_take"]) == Array(defaults["tactical_issue_take"]), "Kaputte Zeile bekommt Standard")
	_check(not CATALOG.is_rebindable("ui_cancel") and not CATALOG.is_rebindable("tactical_select"), "Esc und Maus sind feste Zeilen")
	_check(CATALOG.is_rebindable("toggle_performance_overlay") and Array(defaults["toggle_performance_overlay"])[0] == "k:%d" % KEY_F3, "F3 (Bildrate und Spieldaten) ist belegbar, Standard F3")


func _test_key_text_consumers() -> void:
	CATALOG.apply_bindings(CATALOG.get_default_bindings())
	_check(A5.key_text("tactical_delete_order") == "Entf", "Tastenkappe Standard: Entf", A5.key_text("tactical_delete_order"))
	_check(COMIC.get_input_prompt_label() == "V", "Gedanken-Hinweis Standard: V", COMIC.get_input_prompt_label())
	var bindings: Dictionary = CATALOG.assign(CATALOG.get_default_bindings(), "tactical_execute_orders", 0, "k:%d" % KEY_J).bindings
	bindings = CATALOG.assign(bindings, "show_npc_thoughts", 0, "k:%d" % KEY_X).bindings
	CATALOG.apply_bindings(bindings)
	_check(A5.key_text("tactical_execute_orders") == "J", "Tastenkappe folgt der Belegung (G -> J)", A5.key_text("tactical_execute_orders"))
	_check(COMIC.get_input_prompt_label() == "X", "Gedanken-Hinweis folgt der Belegung (V -> X)", COMIC.get_input_prompt_label())
	_check(CATALOG.key_text("tactical_camera_pan_up") == "W / Pfeil hoch", "Text mit zwei Tasten", CATALOG.key_text("tactical_camera_pan_up"))
	_check(CATALOG.key_text("tactical_cycle_fireteam_previous") == "Umschalt + Tab", "Text mit Umschalt", CATALOG.key_text("tactical_cycle_fireteam_previous"))
	CATALOG.apply_bindings(CATALOG.get_default_bindings())


func _test_table() -> void:
	CATALOG.save_bindings(CATALOG.get_default_bindings(), _cfg)
	var table: Control = TABLE_SCRIPT.new()
	table.set("config_path", _cfg)
	root.add_child(table)
	await _frames(2)
	var cell := table.call("get_cell_button", "tactical_camera_pan_up", 0) as Button
	_check(cell != null and cell.text == "W", "Tabelle zeigt W bei Kamera hoch", cell.text if cell != null else "null")
	for group: Dictionary in CATALOG.get_groups():
		_check(table.find_child("InputBindingGroup_%s" % String(group.id), true, false) != null, "Tabelle: Gruppe %s" % String(group.label))
	_check(table.find_child("Fixed_ui_cancel", true, false) != null and table.call("get_cell_button", "ui_cancel", 0) == null, "Esc steht als feste Zeile ohne Knopf")
	# Aufnahme: Klick auf Feld, Taste I drücken.
	cell.pressed.emit()
	_check(bool(table.call("is_capturing")) and cell.text.contains("Taste"), "Klick startet Aufnahme")
	table.call("_input", _key(KEY_SHIFT))
	_check(bool(table.call("is_capturing")), "Nur Umschalt: Aufnahme wartet weiter")
	table.call("_input", _key(KEY_I))
	_check(not bool(table.call("is_capturing")) and cell.text == "I", "Taste I übernommen", cell.text)
	_check(_key_specs("tactical_camera_pan_up").has("k:%d" % KEY_I), "Tabelle setzt InputMap sofort")
	_check(String(CATALOG.load_bindings(_cfg)["tactical_camera_pan_up"][0]) == "k:%d" % KEY_I, "Tabelle speichert sofort")
	_check(String((table.call("get_preset_option") as OptionButton).get_item_metadata((table.call("get_preset_option") as OptionButton).selected)) == "", "Aufklappfeld zeigt „Eigene Belegung“")
	# Esc bricht ab.
	cell.pressed.emit()
	table.call("_input", _key(KEY_ESCAPE))
	_check(not bool(table.call("is_capturing")) and cell.text == "I", "Esc bricht Aufnahme ab, nichts geändert")
	# Feste Taste wird abgelehnt, Aufnahme läuft weiter.
	cell.pressed.emit()
	table.call("_input", _key(KEY_F1))
	_check(bool(table.call("is_capturing")) and String(table.call("get_status_text")).contains("fest"), "F1 abgelehnt mit Hinweis", String(table.call("get_status_text")))
	# Konflikt: S liegt bei Kamera runter.
	table.call("_input", _key(KEY_S))
	var bar := table.find_child("InputBindingConflictBar", true, false) as Control
	_check(bool(table.call("is_conflict_pending")) and bar.visible, "Konfliktleiste erscheint bei S")
	var conflict_text := (table.find_child("InputBindingConflictLabel", true, false) as Label).text
	_check(conflict_text.contains("Kamera runter"), "Konfliktleiste nennt die andere Aktion", conflict_text)
	(table.find_child("InputBindingCancelButton", true, false) as Button).pressed.emit()
	_check(not bar.visible and cell.text == "I", "Abbrechen: nichts geändert")
	cell.pressed.emit()
	table.call("_input", _key(KEY_S))
	(table.find_child("InputBindingSwapButton", true, false) as Button).pressed.emit()
	var down := table.call("get_cell_button", "tactical_camera_pan_down", 0) as Button
	_check(cell.text == "S" and down.text == "I", "Tauschen: hoch=S, runter=I", "%s/%s" % [cell.text, down.text])
	# Rechtsklick leert.
	var second := table.call("get_cell_button", "tactical_camera_pan_up", 1) as Button
	var right := InputEventMouseButton.new()
	right.button_index = MOUSE_BUTTON_RIGHT
	right.pressed = true
	second.gui_input.emit(right)
	_check(second.text == "–", "Rechtsklick leert Taste 2", second.text)
	# Zeile auf Standard.
	var reset_row := table.call("get_row_reset_button", "tactical_camera_pan_up") as Button
	_check(not reset_row.disabled, "Standard-Knopf der geänderten Zeile ist aktiv")
	reset_row.pressed.emit()
	_check(cell.text == "W" and second.text == "Pfeil hoch" and reset_row.disabled, "Zeile wieder Standard", "%s/%s" % [cell.text, second.text])
	# Vorlage über das Aufklappfeld.
	var option := table.call("get_preset_option") as OptionButton
	var arrows_index := -1
	for index in option.item_count:
		if String(option.get_item_metadata(index)) == CATALOG.PRESET_ARROWS:
			arrows_index = index
	option.select(arrows_index)
	option.item_selected.emit(arrows_index)
	_check(cell.text == "Pfeil hoch" and second.text == "–", "Vorlage Pfeiltasten in der Tabelle", "%s/%s" % [cell.text, second.text])
	_check(_key_specs("tactical_camera_pan_up") == PackedStringArray(["k:%d" % KEY_UP]), "Vorlage setzt InputMap")
	(table.find_child("InputBindingResetAllButton", true, false) as Button).pressed.emit()
	_check(cell.text == "W" and CATALOG.match_preset(CATALOG.load_bindings(_cfg)) == CATALOG.PRESET_STANDARD, "Alle auf Standard")
	_check((table.find_child("InputBindingResetAllButton", true, false) as Button).disabled, "„Alle auf Standard“ ist bei Standard gesperrt")
	var small := PackedStringArray()
	for node: Node in table.find_children("*", "Control", true, false):
		if (node is Label or node is Button) and (node as Control).get_theme_font_size("font_size") < 13:
			small.append(String(node.name))
	_check(small.is_empty(), "Tabelle: Schrift mindestens 13 px", ", ".join(small))
	table.queue_free()
	await _frames(1)


func _test_main_menu_and_escape_menu() -> void:
	var bindings: Dictionary = CATALOG.assign(CATALOG.get_default_bindings(), "tactical_issue_breach", 0, "k:%d" % KEY_K).bindings
	CATALOG.save_bindings(bindings, _cfg)
	var packed := load(MAIN_MENU_SCENE_PATH) as PackedScene
	var menu := packed.instantiate()
	root.add_child(menu)
	await _frames(3)
	menu.call("set_settings_path_for_tests", _cfg)
	menu.call("open_settings_panel")
	await _frames(3)
	var panel := menu.get("_settings_panel") as Control
	var table := panel.find_child("InputBindingTable", true, false) as Control
	_check(table != null and table.is_visible_in_tree(), "Hauptmenü: Tabelle im Einstellungsfenster")
	var section := panel.find_child("InputSectionLabel", true, false) as Label
	_check(section != null and section.text == "Tastenbelegung", "Hauptmenü: Überschrift ohne „nur Anzeige“", section.text if section != null else "")
	if table != null:
		var cell := table.call("get_cell_button", "tactical_issue_breach", 0) as Button
		_check(cell != null and cell.text == "K", "Hauptmenü: Tabelle liest die gespeicherte Belegung", cell.text if cell != null else "")
		var table_rect := table.get_global_rect()
		var panel_rect := panel.get_global_rect()
		_check(table_rect.size.x <= panel_rect.size.x and table_rect.position.x >= panel_rect.position.x - 1.0, "Hauptmenü: Tabelle passt in die Fensterbreite", "%s in %s" % [table_rect, panel_rect])
	menu.queue_free()
	await _frames(2)
	var escape_menu := root.get_node_or_null("GlobalEscapeMenu")
	_check(escape_menu != null, "Spielmenü-Autoload vorhanden")
	if escape_menu == null:
		return
	escape_menu.call("set_settings_path_for_tests", _cfg)
	escape_menu.call("open_controls", true)
	await _frames(3)
	var controls := escape_menu.get("_controls_panel") as Control
	var escape_table := controls.find_child("InputBindingTable", true, false) as Control if controls != null else null
	_check(escape_table != null and escape_table.is_visible_in_tree(), "Spielmenü F1: dieselbe Tabelle")
	if escape_table != null:
		var cell := escape_table.call("get_cell_button", "tactical_issue_breach", 0) as Button
		_check(cell != null and cell.text == "K", "Spielmenü F1: Tabelle liest die gespeicherte Belegung", cell.text if cell != null else "")
		cell.pressed.emit()
		# Echter Eingabeweg über den Viewport: die Tabelle muss Esc vor dem Spielmenü bekommen.
		root.push_input(_key(KEY_ESCAPE))
		await _frames(1)
		_check(not bool(escape_table.call("is_capturing")) and bool(escape_menu.call("is_controls_visible")), "Spielmenü: Esc beendet nur die Aufnahme, Feld bleibt offen")
	escape_menu.call("close_menu")
	await _frames(1)

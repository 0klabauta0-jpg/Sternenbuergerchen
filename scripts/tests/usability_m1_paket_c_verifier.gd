extends SceneTree
## USABILITY_M1_PAKET_C_2026_12_05: je Befund (C1–C4, C6, C7, D1–D3, B7) eine kurze Prüfung am echten Besitzer.
## Nur im Wegwerfprofil (review2_isolated_user_guard).
## Optional SB_PAKET_C_SHOT_DIR (nur ohne --headless): Bildbelege von Hauptmenü, Ersetzen-Dialog und Einstellungen.

const GUARD = preload("res://scripts/tests/review2_isolated_user_guard.gd")
const STORE = preload("res://scripts/meta/campaign_checkpoint_store.gd")
const MENU_PATH := "res://scenes/ui/main_menu.tscn"
const SETTINGS_PATH := "user://usability_m1_paket_c.cfg"
const TEAM_CHIPS := "res://scripts/mission/mission_team_chip_presenter.gd"
const LANGUAGE := preload("res://scripts/ui/tactical_hud_language_presenter.gd")
const PROJECTION := preload("res://scripts/tactical/tactical_event_projection.gd")
const COMMANDS := preload("res://scripts/ui/mission_command_hierarchy_contract.gd")
const SAVE_PROJECTION := preload("res://scripts/meta/campaign_save_projection.gd")
const SETTINGS_CONTRACT := preload("res://scripts/ui/game_settings_contract.gd")
const SHIP_PANEL := "res://scripts/ui/components/ship_detail_panel.gd"
const HELP_CATALOG := "res://data/contextual_help_catalog.json"

var _passed := 0
var _failed := 0
var _shot_dir := ""
var _size := Vector2i(1280, 720)


func _init() -> void:
	var verdict: Dictionary = GUARD.verdict_from_environment()
	if not bool(verdict.get("ok", false)):
		print("PAKET_C refused: needs a throwaway profile, nothing written. Reason: %s" % str(verdict.get("reason", "")))
		GUARD.require_isolated_user_data()
		return
	if DisplayServer.get_name() != "headless":
		_shot_dir = OS.get_environment("SB_PAKET_C_SHOT_DIR")
	call_deferred("_run")


func _run() -> void:
	await process_frame
	_size = root.size if DisplayServer.get_name() != "headless" else Vector2i(1280, 720)
	root.size = _size
	_c1_team_tooltip()
	_c2_command_texts()
	_c3_help_texts()
	_c4_contact_pressure()
	_c6_local_time()
	await _b7_ship_headline()
	await _chip_checks()
	await _menu_checks()
	await _e7_pause()
	print("=== RESULTS: %d passed, %d failed ===" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _c1_team_tooltip() -> void:
	var presenter: RefCounted = load(TEAM_CHIPS).new()
	var text := String(presenter.call("_build_tooltip_text", [{"short_label": "Alpha", "ownership_label": "Host Peer 1", "spawn_marker_id": "spawn_alpha"}]))
	_check(not _has_any(text, ["Ownership", "spawn_", "Peer 1 @", "Mission Team"]) and text.contains("Landepunkt Alpha"), "C1 Auftragsdetails ohne Rohtext", text)
	var cue := String(LANGUAGE.identity_snapshot("CUE WAIT: FT1 naeher ran").get("display_text", ""))
	_check(cue == "NÄCHSTER SCHRITT: FT1 näher ran", "C1 nächster Schritt mit Umlauten", cue)


func _c2_command_texts() -> void:
	var english := ["Execute", "context gated", "Select ", "Requires", "Currently", "unavailable", "Choose ", "Issue ", "Toggle ", " the "]
	var found := PackedStringArray()
	for action: Dictionary in COMMANDS.get_action_catalog():
		var hint := String(action.get("tooltip_hint", ""))
		if _has_any(hint, english):
			found.append(hint)
		var reason := String(COMMANDS.resolve_disabled_reason(action, {}, {"exists": true, "visible": true, "disabled": true}, true))
		if String(action.get("future_task", "")).is_empty() and _has_any(reason, english):
			found.append(reason)
	_check(found.is_empty(), "C2 Befehls-Tooltips deutsch", ", ".join(found.slice(0, 4)))
	var language: Variant = load("res://scripts/ui/tactical_hud_language_presenter.gd")
	var stance := String(language.call("stance_tooltip", "NORMAL | zuegig | reduzierte Sicht")) if _has_static(language, "stance_tooltip") else "fehlt"
	_check(stance == "NORMAL\nzügig\nreduzierte Sicht", "C2 Haltungs-Tooltip zeilenweise", stance)


func _c3_help_texts() -> void:
	var raw := FileAccess.get_file_as_string(HELP_CATALOG)
	var data: Variant = JSON.parse_string(raw)
	var entries: Array = []
	_collect_help(data, entries)
	var bad := PackedStringArray()
	var seen := 0
	for entry: Dictionary in entries:
		var id := String(entry.get("help_id", entry.get("id", "")))
		if not (id.begins_with("settings.") or id == "shell.global_help_button"):
			continue
		seen += 1
		var text := "%s %s %s" % [entry.get("title", ""), " ".join(PackedStringArray(Array(entry.get("compact_lines", [])))), entry.get("detail", entry.get("detail_text", ""))]
		if _has_any(text, ["Collects", "runtime", "UI-facing", " the ", " and ", "gameplay options", "truth"]):
			bad.append(id)
	_check(seen >= 5 and bad.is_empty(), "C3 Einstellungshilfe deutsch", "%d geprüft, englisch: %s" % [seen, ", ".join(bad)])


func _collect_help(value: Variant, out: Array) -> void:
	if value is Array:
		for item: Variant in value:
			_collect_help(item, out)
	elif value is Dictionary:
		var dict: Dictionary = value
		if dict.has("compact_lines"):
			out.append(dict)
			return
		for key: Variant in dict:
			var child: Variant = dict[key]
			if child is Dictionary and Dictionary(child).has("compact_lines"):
				var copy: Dictionary = Dictionary(child).duplicate()
				if not copy.has("help_id"):
					copy["help_id"] = String(key)
				out.append(copy)
			else:
				_collect_help(child, out)


func _c4_contact_pressure() -> void:
	var projection: RefCounted = PROJECTION.new()
	var idle := {"event_id": "x1", "source": "release_firefight_event_log_fallback", "short_text": "CONTACT PRESSURE: Position korrigieren", "detail_text": "Kampf NO FIRE OUT_OF_RANGE | F2/E0 | Range schliessen"}
	projection.call("add_synthetic", idle)
	_check(int(projection.call("row_count")) == 0, "C4 kein Kontaktdruck ohne Gegnerkontakt", "Zeilen %d" % int(projection.call("row_count")))
	var real := idle.duplicate()
	real["event_id"] = "x2"
	real["detail_text"] = "Kampf FIRE | F2/E3"
	projection.call("add_synthetic", real)
	_check(int(projection.call("row_count")) == 1, "C4 Meldung bei echtem Kontakt bleibt", "Zeilen %d" % int(projection.call("row_count")))


func _c6_local_time() -> void:
	var stamp := 1795000000
	var bias := int(Dictionary(Time.get_time_zone_from_system()).get("bias", 0))
	var local := Time.get_datetime_dict_from_unix_time(stamp + bias * 60)
	var expected := "%02d.%02d.%04d %02d:%02d" % [local.day, local.month, local.year, local.hour, local.minute]
	var got := String(SAVE_PROJECTION.time_text(stamp))
	_check(got == expected and not got.contains("UTC"), "C6 Zeitstempel in Ortszeit", got)
	var menu_source := FileAccess.get_file_as_string("res://scripts/ui/global_escape_menu.gd")
	_check(not menu_source.contains("\"Hauptmenue"), "C6 Spielmenü mit Umlaut", "")


func _b7_ship_headline() -> void:
	var panel: Node = load(SHIP_PANEL).new()
	root.add_child(panel)
	await process_frame
	var overall: Dictionary = panel.call("_update_lamps", [
		{"id": "fuel", "state": "missing", "reason": "Tank nicht voll"},
		{"id": "launch", "state": "ready", "reason": ""},
	])
	_check(String(overall.get("text", "")) == "Bereit", "B7 Überschrift folgt dem Abflugzustand", str(overall))
	var blocked: Dictionary = panel.call("_update_lamps", [
		{"id": "fuel", "state": "missing", "reason": "leer"},
		{"id": "launch", "state": "missing", "reason": "kein Treibstoff"},
	])
	_check(String(blocked.get("text", "")) == "Nicht bereit", "B7 gesperrter Abflug bleibt Nicht bereit", str(blocked))
	panel.call("update_craft", {"name": "Dropship 1", "lamps": [{"id": "launch", "state": "ready"}], "ammo_empty_compartments": 2}, {})
	var ammo := panel.find_child("AmmoNotice", true, false) as Label
	_check(ammo != null and ammo.visible and ammo.text == "Munition: 2 Fächer leer", "E6 Flugdeck nennt leere Fächer vor dem Abheben", ammo.text if ammo != null else "keine Zeile")
	_check((panel.find_child("CraftStatus", true, false) as Label).text == "Bereit", "E6 leere Fächer sperren die Überschrift nicht", "")
	panel.call("update_craft", {"name": "Dropship 1", "ammo_empty_compartments": 0}, {})
	_check(ammo != null and not ammo.visible, "E6 ohne leeres Fach keine Zeile", "")
	panel.queue_free()


func _chip_checks() -> void:
	var side: Control = (load("res://scripts/ui/shell/ui_shell_side.gd") as GDScript).new()
	root.add_child(side)
	await process_frame
	for compact: bool in [true, false]:
		side.call("set_ships", [{"id": "d1", "name": "Dropship 1 · Entermesser", "state": "am Boden", "seats_compact": "3 / 8"}], compact)
		for i in 4: await process_frame
		var label := (side.call("ship_card", "d1") as Control).find_child("Name", true, false) as Label
		var needed: float = label.get_theme_font("font").get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size("font_size")).x
		_check(label.size.x + 1.0 >= needed, "C5 Schiffskarte zeigt den Namen ungekürzt (%s)" % ("kompakt" if compact else "groß"), "%s: %.0f von %.0f" % [label.text, label.size.x, needed])
		if compact:
			var tip: String = (side.call("ship_button", "d1") as Button).tooltip_text
			_check(label.text == "Dropship 1" and tip == "Dropship 1 · Entermesser", "C5 enger Chip nennt den Typ im Tooltip", tip)
	side.queue_free()


func _menu_checks() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(STORE.DEFAULT_PATH.get_base_dir()))
	var file := FileAccess.open(STORE.DEFAULT_PATH, FileAccess.WRITE)
	file.store_string("{}")
	file.close()
	var menu: Control = load(MENU_PATH).instantiate()
	root.add_child(menu)
	current_scene = menu
	await _frames(3)
	menu.call("set_settings_path_for_tests", SETTINGS_PATH)
	await _frames(10)
	await _shot("hauptmenue")

	var campaign := menu.find_child("CampaignButton", true, false) as Button
	var free_play := menu.find_child("FreePlayButton", true, false) as Button
	var before_y := campaign.global_position.y
	var help: Variant = menu.get("_help_service")
	menu.call("_show_menu_inline_hint", campaign)
	await _frames(20)
	var has_field := menu.has_method("menu_hint_field_rect")
	var field: Rect2 = menu.call("menu_hint_field_rect", "Probe") if has_field else Rect2()
	var rail := menu.get_node("MenuRail") as Control
	_check(has_field and field.position.x >= rail.global_position.x + rail.size.x and not field.intersects(free_play.get_global_rect()), "D1 Beschreibung im festen Feld neben dem Menü", str(field))
	await _shot("hauptmenue_hilfefeld")
	menu.call("_toggle_section", "campaign")
	await _frames(10)
	_check(absf(campaign.global_position.y - before_y) < 1.0, "D1 Untermenü verschiebt das Menü nicht", "%.1f -> %.1f" % [before_y, campaign.global_position.y])
	await _shot("hauptmenue_kampagne_offen")
	var moved := PackedStringArray()
	for section in ["campaign", "free_play", "gefecht", "save_load"]:
		menu.call("_toggle_section", section)
		await _frames(10)
		moved.append("%s %.1f" % [section, campaign.global_position.y])
		if absf(campaign.global_position.y - before_y) >= 1.0:
			moved.append("verschoben")
	_check(not moved.has("verschoben"), "D1 kein Untermenü verschiebt das Menü", ", ".join(moved))
	menu.call("_on_global_help_pressed")
	var help_button := menu.get("_global_help_button") as Button
	menu.call("_on_help_target_exited", help_button)
	await create_timer(0.8).timeout
	var popup: Control = menu.get("_contextual_help_popup")
	_check(popup != null and popup.visible and help != null, "D1 ? zeigt stehende Hilfe", str(popup.visible if popup != null else null))
	await _shot("hauptmenue_fragezeichen")
	menu.call("_on_global_help_pressed")

	var visible_texts := PackedStringArray()
	for node: Node in menu.find_children("*", "Button", true, false):
		visible_texts.append("%s | %s" % [(node as Button).text, (node as Button).tooltip_text])
	var joined := "\n".join(visible_texts)
	_check(not _has_any(joined, ["Basisstand", "Kommt noch", "vorgemerkt", "Defaults", "Host/Join"]), "C7 keine unfertigen Texte im Hauptmenü", _first_line_with(visible_texts, ["Basisstand", "Kommt noch", "vorgemerkt", "Defaults", "Host/Join"]))
	_check((menu.find_child("FreePlayVsComputerButton", true, false) as Button).text.contains("später"), "C7 Computergegner ehrlich als später", "")

	menu.call("_on_campaign_new_pressed")
	await _frames(15)
	var dialog: ConfirmationDialog = menu.get("_campaign_replace_dialog")
	var heading := dialog.find_child("ReplaceHeading", true, false) as Label
	var consequence := dialog.find_child("ReplaceConsequence", true, false) as Label
	_check(dialog.visible and dialog.borderless and heading != null and heading.text == "Kampagne ersetzen?", "D2 Titel im Feld", "")
	_check(consequence != null and consequence.text.contains("geht verloren"), "D2 Folge im Klartext", consequence.text if consequence != null else dialog.dialog_text)
	_check(dialog.gui_get_focus_owner() == dialog.get_cancel_button(), "D2 Fokus auf Abbrechen", str(dialog.gui_get_focus_owner()))
	await _shot("ersetzen_dialog")
	dialog.hide()
	await _frames(3)

	menu.call("open_settings_panel")
	await _frames(15)
	var panel: Control = menu.get("_settings_panel")
	var unlabeled := PackedStringArray()
	for node: Node in panel.find_children("*", "OptionButton", true, false):
		if not (node as Control).is_visible_in_tree():
			continue
		var index := node.get_index()
		var previous: Node = node.get_parent().get_child(index - 1) if index > 0 else null
		if not (previous is Label and not (previous as Label).text.strip_edges().is_empty() and (previous as Label).visible):
			unlabeled.append(String(node.name))
	_check(unlabeled.is_empty(), "D3 jedes Aufklappfeld beschriftet", ", ".join(unlabeled))
	var fullscreen := panel.find_child("FullscreenCheckButton", true, false) as Control
	_check(not fullscreen.visible, "D3 Vollbild nur einmal", "")
	var sizes := PackedStringArray()
	var widths: Array = []
	for button_name in ["SettingsApplyButton", "SettingsResetButton", "SettingsBackButton"]:
		var button := panel.find_child(button_name, true, false) as Button
		widths.append(button.size)
		sizes.append(str(button.size))
	_check(absf(widths[0].x - widths[1].x) <= 2.0 and absf(widths[0].x - widths[2].x) <= 2.0 and widths[0].y == widths[1].y and widths[0].y == widths[2].y, "D3 Fußknöpfe gleich groß", ", ".join(sizes))
	var resolution: OptionButton = menu.get("_resolution_option")
	_check(resolution.item_count > 0, "D3 Auflösungsfeld gefüllt", str(resolution.item_count))
	var empty := PackedStringArray()
	for node: Node in panel.find_children("*", "OptionButton", true, false):
		if (node as Control).is_visible_in_tree() and (node as OptionButton).item_count == 0:
			empty.append(String(node.name))
	_check(empty.is_empty(), "D3 kein leeres Aufklappfeld", ", ".join(empty))
	var keys := String((panel.find_child("InputActionsLabel", true, false) as Label).text)
	_check(not _has_any(keys, ["MMB", "Ctrl", "Shift", "Orders", "LOS", "Naechstes", "anhaengen", "Fire Arc"]), "D3 Tastenliste ohne Kürzel", keys.replace("\n", "; "))
	var small := PackedStringArray()
	for node: Node in panel.find_children("*", "Control", true, false):
		if (node is Label or node is Button) and (node as Control).is_visible_in_tree() and (node as Control).get_theme_font_size("font_size") < 13:
			small.append(String(node.name))
	_check(small.is_empty(), "D3 Schrift mindestens 13 px", ", ".join(small))
	var detail := popup.find_child("*Detail*", true, false) as Control if popup != null else null
	var detail_label: Label = popup.get("_detail_label") if popup != null else null
	_check(detail_label != null and detail_label.get_theme_font_size("font_size") >= 13, "D3 Hilfetext mindestens 13 px", str(detail_label.get_theme_font_size("font_size") if detail_label != null else detail))
	await _shot("einstellungen")
	var scroll := panel.find_child("SettingsBodyScroll", true, false) as ScrollContainer
	if scroll != null:
		scroll.scroll_vertical = 100000
		await _frames(5)
		await _shot("einstellungen_unten")


func _e7_pause() -> void:
	var shell := root.get_node("GlobalEscapeMenu")
	var pause := root.get_node("WorldPause")
	if current_scene != null:
		current_scene.free()
	var world := Node.new()
	world.add_to_group("world_pause_context")
	root.add_child(world)
	shell.call("open_menu")
	await _frames(5)
	var status: Label = shell.get("_status_label")
	_check(status.text.contains("Einsätze laufen weiter") and not paused, "E7 Esc-Menü pausiert nicht und sagt das", status.text)
	pause.call("request_set_paused", true)
	await _frames(5)
	_check(paused and status.text.contains("Welt steht") and not status.text.contains("laufen weiter"), "E7 Menütext folgt der Pause", status.text)
	shell.call("close_menu")
	await _frames(30)
	var indicator: Node = pause.get("_indicator")
	var frame := indicator.find_child("WorldPauseFrame", true, false) as Control
	var banner := indicator.find_child("WorldPauseBannerLabel", true, false) as Label
	_check(frame != null and frame.visible and banner.get_theme_font_size("font_size") >= 30, "E7 Pause deutlich sichtbar", "")
	await _shot("pause")
	pause.call("request_set_paused", false)
	var event := InputEventKey.new()
	event.keycode = KEY_F1
	event.pressed = true
	root.push_input(event)
	await _frames(5)
	_check(bool(shell.call("is_controls_visible")), "E7 F1 öffnet die Kartensteuerung ohne Esc", "")
	await _shot("kartensteuerung_f1")
	root.push_input(event.duplicate())
	await _frames(5)
	_check(not bool(shell.call("is_overlay_open")), "E7 zweites F1 führt zurück ins Spiel", "")
	var help_button := indicator.find_child("WorldPauseControlsHelpButton", true, false) as Button
	_check(help_button != null and help_button.is_visible_in_tree(), "E7 Knopf Steuerung im Spiel sichtbar", "")
	world.free()


func _has_static(script: GDScript, method: String) -> bool:
	for entry: Dictionary in script.get_script_method_list():
		if String(entry.get("name", "")) == method:
			return true
	return false


func _has_any(text: String, needles: Array) -> bool:
	for needle: String in needles:
		if text.contains(needle):
			return true
	return false


func _first_line_with(lines: PackedStringArray, needles: Array) -> String:
	for line in lines:
		if _has_any(line, needles):
			return line
	return ""


func _frames(count: int) -> void:
	for index in range(count):
		await process_frame


func _shot(shot_name: String) -> void:
	if _shot_dir.is_empty():
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s_%dx%d.png" % [_shot_dir, shot_name, _size.x, _size.y])


func _check(condition: bool, label: String, detail: String) -> void:
	if condition:
		_passed += 1
		print("PASS: ", label)
	else:
		_failed += 1
		print("FAIL: ", label, " | ", detail)

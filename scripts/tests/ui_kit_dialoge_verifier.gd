extends SceneTree
## UI_BAUKASTEN_2026_12_06, Paket 2b: Die Dialoge des Hauptmenues (Beenden, Kampagne ersetzen, Stand an der Basis,
## Startfehler, Skirmish-Startbudget) tragen die Panzerplatte: Inhaltsflaeche und eingebetteter Rahmen als Tafel, OK als
## Hauptknopf, Abbrechen und Zusatzknoepfe als Metallplatte, Titel in Titelfarbe. Fenstergroesse und Knopfgroessen sind mit
## und ohne Kit gleich; ohne Kit kehrt der Bestandsstil zurueck. Kopflos, APPDATA auf einen Wegwerf-Ordner.
const MAIN_MENU_SCENE_PATH := "res://scenes/ui/main_menu.tscn"
var passed := 0
var failed := 0


func _init() -> void:
	call_deferred("_run")


func _check(value: bool, label: String) -> void:
	if value:
		passed += 1
	else:
		failed += 1
	print(("PASS: " if value else "FAIL: ") + label)


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _file(box: StyleBox) -> String:
	var texture_box := box as StyleBoxTexture
	if texture_box == null or texture_box.texture == null:
		return ""
	return texture_box.texture.resource_path.get_file()


func _buttons(dialog: AcceptDialog) -> Array:
	var result: Array = []
	for node: Node in dialog.get_ok_button().get_parent().get_children():
		if node is Button and (node as Button).visible:
			result.append(node)
	return result


func _sizes(dialog: AcceptDialog) -> Array:
	var result: Array = [dialog.size, dialog.get_contents_minimum_size()]
	for button: Button in _buttons(dialog):
		result.append(button.get_combined_minimum_size())
	return result


func _check_dialog(dialog: AcceptDialog, label: String, popup: Callable) -> void:
	_check(dialog != null, "%s: Dialog vorhanden" % label)
	if dialog == null:
		return
	popup.call()
	await _frames(3)
	_check(_file(dialog.get_theme_stylebox("panel")) == "tafel.svg", "%s: Inhaltsflaeche ist Tafel (%s)" % [label, _file(dialog.get_theme_stylebox("panel"))])
	_check(_file(dialog.get_theme_stylebox("embedded_border")) == "tafel.svg", "%s: eingebetteter Rahmen ist Tafel" % label)
	_check(dialog.get_theme_color("title_color") == UiKit.TITLE, "%s: Titel in Titelfarbe" % label)
	var ok: Button = dialog.get_ok_button()
	_check(_file(ok.get_theme_stylebox("normal")) == "knopf_haupt.svg", "%s: OK als Hauptknopf (%s)" % [label, _file(ok.get_theme_stylebox("normal"))])
	var others: Array = []
	for button: Button in _buttons(dialog):
		if button != ok and _file(button.get_theme_stylebox("normal")) != "knopf_normal.svg":
			others.append(button.text)
	_check(others.is_empty(), "%s: weitere Knoepfe als Metallplatte (ohne: %s)" % [label, others])
	var with_kit: Array = _sizes(dialog)
	UiKit.apply_dialog(dialog, false)
	await _frames(2)
	var without_kit: Array = _sizes(dialog)
	_check(with_kit == without_kit, "%s: Fenster- und Knopfgroessen gleich mit und ohne Kit (%s / %s)" % [label, with_kit, without_kit])
	_check(_file(dialog.get_theme_stylebox("panel")) != "tafel.svg" and _file(ok.get_theme_stylebox("normal")) == "", "%s: ohne Kit Bestandsstil" % label)
	UiKit.apply_dialog(dialog, true)
	_check(_file(dialog.get_theme_stylebox("panel")) == "tafel.svg", "%s: Kit wieder angelegt" % label)
	dialog.hide()
	await _frames(2)


func _run() -> void:
	var menu: Control = load(MAIN_MENU_SCENE_PATH).instantiate()
	var scope := "ui_kit_dialoge_verifier"
	menu.set("_start_roster_profile_id", scope)
	menu.set("_start_roster_save_path", "user://%s_roster.cfg" % scope)
	menu.set("_settings_config_path", "user://%s_settings.cfg" % scope)
	root.add_child(menu)
	await _frames(6)
	await _check_dialog(menu.get("_quit_dialog"), "Beenden", func() -> void: menu.call("_on_quit_pressed"))
	var replace: AcceptDialog = menu.get("_campaign_replace_dialog")
	await _check_dialog(replace, "Kampagne ersetzen", func() -> void: replace.popup_centered(Vector2i(600, 260)))
	var home: AcceptDialog = menu.get("_campaign_home_dialog")
	await _check_dialog(home, "Stand an der Basis", func() -> void: home.popup_centered(Vector2i(600, 220)))
	await _check_dialog(menu.get("_campaign_error_dialog"), "Startfehler", func() -> void: menu.call("_show_campaign_error", "Pruefung"))
	menu.call("_open_skirmish_points")
	await _frames(2)
	var skirmish: AcceptDialog = menu.get("_skirmish_points_dialog")
	await _check_dialog(skirmish, "Skirmish-Startbudget", func() -> void: skirmish.popup_centered(Vector2i(740, 500)))
	var budget := skirmish.find_child("StartBudget1000", true, false) as Button
	_check(budget != null and _file(budget.get_theme_stylebox("normal")) == "knopf_normal.svg", "Skirmish: Budgetknoepfe im Inhalt als Metallplatte")
	_finish()


func _finish() -> void:
	print("=== RESULTS: %d passed, %d failed ===" % [passed, failed])
	quit(0 if failed == 0 else 1)

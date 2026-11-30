extends SceneTree
## RF-M2b (30.11.2026): Einstellung "Automatisch speichern (im Einsatz)" - Schalter und Abstand.
## Prueft Vertrag (Standard, Normalisierung, Speichern/Laden, Schnappschuss) und das Einstellungsmenue der laufenden Anwendung
## (Bedienelemente vorhanden, schreiben den Wert in die Einstellungsdatei). Die Wirkung auf den Takt prueft m2b_autosave_flow_verifier.
## Schreibt unter user://: laeuft nur im isolierten Profil. Schlusszeile: M2B_AUTOSAVE_SETTING passed=N failed=M
const GUARD = preload("res://scripts/tests/review2_isolated_user_guard.gd")
const CONTRACT = preload("res://scripts/ui/game_settings_contract.gd")
const CONTRACT_PATH := "user://sb_m2b_autosave_contract.cfg"
const MENU_PATH := "user://sb_m2b_autosave_menu.cfg"
const MAIN_MENU_PATH := "user://sb_m2b_autosave_main_menu.cfg"
const MAIN_MENU_SCENE_PATH := "res://scenes/ui/main_menu.tscn"
var passed := 0
var failed := 0

func _init() -> void:
	call_deferred("_run")

func check(ok: bool, label: String) -> void:
	if ok: passed += 1
	else: failed += 1
	print("PASS: " if ok else "FAIL: ", label)

func _remove(path: String) -> void:
	if FileAccess.file_exists(path): DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

func _run() -> void:
	if OS.get_environment("POLISA_TEST_PROFILE").is_empty() and not bool(GUARD.verdict_from_environment().get("ok", false)):
		print("M2B_AUTOSAVE_SETTING refused: needs a throwaway profile, nothing written")
		quit(2)
		return
	_remove(CONTRACT_PATH); _remove(MENU_PATH); _remove(MAIN_MENU_PATH)
	_contract()
	await _menu()
	await _main_menu()
	_remove(CONTRACT_PATH); _remove(MENU_PATH); _remove(MAIN_MENU_PATH)
	print("M2B_AUTOSAVE_SETTING passed=%d failed=%d" % [passed, failed])
	quit(1 if failed else 0)

func _contract() -> void:
	var defaults: Dictionary = CONTRACT.get_default_settings()
	check(defaults.get("autosave_enabled") == true and defaults.get("autosave_interval_minutes") == 5, "Standard: an, 5 Minuten (heutiges Verhalten)")
	check(CONTRACT.AUTOSAVE_INTERVAL_CHOICES == [2, 5, 10, 15, 30], "erlaubte Abstaende 2/5/10/15/30")
	var enabled_cases: Array = [[true, true], [false, false], ["false", true], [0, true], [null, true], [[], true], [{}, true]]
	for c in enabled_cases:
		check(CONTRACT.normalize_settings({"autosave_enabled": c[0]}).get("autosave_enabled") == c[1], "Schalter %s -> %s" % [str(c[0]), str(c[1])])
	var interval_cases: Array = [[2, 2], [5, 5], [10, 10], [15, 15], [30, 30], [0, 2], [-7, 2], [1, 2], [3, 2], [4, 5], [7, 5], [8, 10], [12, 10], [13, 15], [100, 30], [9.6, 10], [2.4, 2], ["abc", 5], ["10", 5], [null, 5], [true, 5], [[10], 5], [{}, 5], [INF, 5], [NAN, 5]]
	for c in interval_cases:
		var n: Variant = CONTRACT.normalize_settings({"autosave_interval_minutes": c[0]}).get("autosave_interval_minutes")
		check(typeof(n) == TYPE_INT and n == c[1], "Abstand %s -> %s (erhalten %s)" % [str(c[0]), str(c[1]), str(n)])
		check(CONTRACT.get_autosave_interval_minutes({"autosave_interval_minutes": c[0]}) == c[1], "get_autosave_interval_minutes %s -> %s" % [str(c[0]), str(c[1])])
	check(CONTRACT.get_autosave_enabled({}) == true and CONTRACT.get_autosave_interval_minutes({}) == 5, "ohne Schluessel: Standard")
	var missing: Dictionary = CONTRACT.normalize_settings({"music_volume": 10.0})
	check(missing.autosave_enabled == true and missing.autosave_interval_minutes == 5, "normalize_settings ohne die Schluessel -> Standard")
	# Speichern und Laden
	check(CONTRACT.save_settings({"autosave_enabled": false, "autosave_interval_minutes": 15}, CONTRACT_PATH) == OK, "Speichern klappt")
	var loaded: Dictionary = CONTRACT.load_settings(CONTRACT_PATH)
	check(loaded.autosave_enabled == false and loaded.autosave_interval_minutes == 15, "Laden gibt aus / 15 zurueck")
	var cfg := ConfigFile.new(); cfg.load(CONTRACT_PATH)
	check(cfg.get_value("gameplay", "autosave_enabled", null) == false and cfg.get_value("gameplay", "autosave_interval_minutes", null) == 15, "beide Schluessel stehen im Abschnitt gameplay der Einstellungsdatei")
	cfg.set_value("gameplay", "autosave_interval_minutes", "kaputt"); cfg.set_value("gameplay", "autosave_enabled", "kaputt"); cfg.save(CONTRACT_PATH)
	loaded = CONTRACT.load_settings(CONTRACT_PATH)
	check(loaded.autosave_enabled == true and loaded.autosave_interval_minutes == 5, "kaputte Werte in der Datei -> Standard")
	check(CONTRACT.load_settings("user://sb_m2b_gibt_es_nicht.cfg").autosave_interval_minutes == 5, "fehlende Datei -> Standard")
	var snap: Dictionary = CONTRACT.build_snapshot({"autosave_enabled": false, "autosave_interval_minutes": 30})
	check(snap.autosave_enabled == false and snap.autosave_interval_minutes == 30 and Dictionary(snap.gameplay).autosave_interval_minutes == 30, "Schnappschuss traegt beide Werte")

func _menu() -> void:
	var menu: Node = root.get_node_or_null("GlobalEscapeMenu")
	if not check_node(menu, "GlobalEscapeMenu vorhanden"): return
	menu.set_test_mode(true)
	menu.set_settings_path_for_tests(MENU_PATH)
	menu.open_settings()
	await process_frame
	var box := menu.find_child("AutosaveEnabledCheckBox", true, false) as CheckBox
	var option := menu.find_child("AutosaveIntervalOption", true, false) as OptionButton
	check(box != null and option != null, "Menue hat Schalter und Abstandsauswahl")
	if box == null or option == null:
		return
	check(box.button_pressed and option.item_count == 5 and int(option.get_item_metadata(option.selected)) == 5, "Menue zeigt Standard: an, 5 Minuten, fuenf Auswahlpunkte")
	var minutes: Array = []
	for i in option.item_count: minutes.append(int(option.get_item_metadata(i)))
	check(minutes == [2, 5, 10, 15, 30], "Auswahlpunkte 2/5/10/15/30")
	box.button_pressed = false
	check(option.disabled, "Abstandsauswahl ist bei ausgeschaltetem Autosave gesperrt")
	option.select(4); option.item_selected.emit(4)
	var applied: Dictionary = menu.apply_settings_from_overlay()
	check(applied.get("ok", false), "Anwenden speichert")
	var saved: Dictionary = CONTRACT.load_settings(MENU_PATH)
	check(saved.autosave_enabled == false and saved.autosave_interval_minutes == 30, "Menue schrieb aus / 30 in die Datei")
	menu.open_settings()
	await process_frame
	check(not box.button_pressed and int(option.get_item_metadata(option.selected)) == 30 and option.disabled, "Wiederoeffnen zeigt die gespeicherten Werte")
	box.button_pressed = true
	check(not option.disabled, "Einschalten gibt die Abstandsauswahl frei")
	option.select(0); option.item_selected.emit(0)
	menu.apply_settings_from_overlay()
	saved = CONTRACT.load_settings(MENU_PATH)
	check(saved.autosave_enabled == true and saved.autosave_interval_minutes == 2, "zweites Anwenden: an / 2")
	menu.set_settings_path_for_tests(CONTRACT.CONFIG_PATH)

func check_node(node: Object, label: String) -> bool:
	check(node != null, label)
	return node != null

func _main_menu() -> void:
	var packed := ResourceLoader.load(MAIN_MENU_SCENE_PATH) as PackedScene
	if not check_node(packed, "Hauptmenue-Szene laedt"): return
	var menu := packed.instantiate()
	root.add_child(menu)
	await process_frame
	menu.call("set_settings_path_for_tests", MAIN_MENU_PATH)
	await process_frame
	menu.call("open_settings_panel")
	await process_frame
	var box := menu.find_child("AutosaveEnabledCheckButton", true, false) as CheckButton
	var option := menu.find_child("AutosaveIntervalOptionButton", true, false) as OptionButton
	check(box != null and option != null, "Hauptmenue (Gameplay): Schalter und Abstandsauswahl vorhanden")
	if box == null or option == null:
		menu.queue_free(); await process_frame
		return
	var minutes: Array = []
	for i in option.item_count: minutes.append(int(String(option.get_item_metadata(i))))
	check(box.button_pressed and minutes == [2, 5, 10, 15, 30] and int(String(option.get_item_metadata(option.selected))) == 5, "Hauptmenue zeigt Standard: an, 5 Minuten, Auswahl 2/5/10/15/30")
	box.button_pressed = false
	check(option.disabled, "Hauptmenue: Abstandsauswahl bei Aus gesperrt")
	option.select(4); option.item_selected.emit(4)
	check(int(menu.call("apply_settings")) == OK, "Hauptmenue: Anwenden speichert")
	var saved: Dictionary = CONTRACT.load_settings(MAIN_MENU_PATH)
	check(saved.autosave_enabled == false and saved.autosave_interval_minutes == 30, "Hauptmenue schrieb aus / 30 in die Datei")
	menu.call("reset_settings_defaults")
	await process_frame
	check(box.button_pressed and int(String(option.get_item_metadata(option.selected))) == 5 and not option.disabled, "Auf Standard zuruecksetzen: an / 5 Minuten in den Bedienelementen")
	menu.call("apply_settings")
	saved = CONTRACT.load_settings(MAIN_MENU_PATH)
	check(saved.autosave_enabled == true and saved.autosave_interval_minutes == 5, "nach Zuruecksetzen und Anwenden steht an / 5 in der Datei")
	menu.queue_free()
	await process_frame

extends SceneTree
## Kopflos: Code-Review 04.12., ST3 und ST6 (Einstellungsdatei).
## ST3: Anwenden im Hauptmenue ueberschreibt den Landschaftsschalter nicht, den das Esc-Menue inzwischen in die Datei geschrieben hat.
## ST6: Eine kaputte Einstellungsdatei blockiert das Speichern nicht; die alte Datei wird daneben gesichert.
const MAIN_MENU_SCENE_PATH: String = "res://scenes/ui/main_menu.tscn"
const CONTRACT: GDScript = preload("res://scripts/ui/game_settings_contract.gd")
const BUBBLES: GDScript = preload("res://scripts/ui/comic_bubble_settings.gd")
const PATH_ST3: String = "user://einstellungen_st3_20261205.cfg"
const PATH_ST6: String = "user://einstellungen_st6_20261205.cfg"
var passed := 0
var failed := 0


func _init() -> void:
	call_deferred("_run")


func _check(value: bool, label: String) -> void:
	if value: passed += 1
	else: failed += 1
	print(("PASS " if value else "FAIL ") + label)


func _remove(path: String) -> void:
	for suffix in ["", ".defekt"]:
		var absolute := ProjectSettings.globalize_path(path + suffix)
		if FileAccess.file_exists(absolute): DirAccess.remove_absolute(absolute)


func _run() -> void:
	await _st3()
	_st6()
	_remove(PATH_ST3)
	_remove(PATH_ST6)
	print("EINSTELLUNGEN_ST3_ST6 passed=%d failed=%d" % [passed, failed])
	quit(1 if failed else 0)


func _st3() -> void:
	_remove(PATH_ST3)
	var start: Dictionary = CONTRACT.get_default_settings()
	start[CONTRACT.KEY_TERRAIN_LANDSCAPE] = true
	_check(CONTRACT.save_settings(start, PATH_ST3) == OK, "ST3: Ausgangsdatei mit Landschaft an")
	var menu: Node = (ResourceLoader.load(MAIN_MENU_SCENE_PATH) as PackedScene).instantiate()
	root.add_child(menu)
	await process_frame
	menu.call("set_settings_path_for_tests", PATH_ST3)
	await process_frame
	menu.call("open_settings_panel")
	# Das Esc-Menue schaltet die Landschaft aus und schreibt die Datei, waehrend das Hauptmenue lebt.
	var esc_side: Dictionary = CONTRACT.load_settings(PATH_ST3)
	esc_side[CONTRACT.KEY_TERRAIN_LANDSCAPE] = false
	CONTRACT.save_settings(esc_side, PATH_ST3)
	menu.call("set_draft_audio_settings", 40.0, 30.0, 20.0)
	_check(int(menu.call("apply_settings")) == OK, "ST3: Hauptmenue wendet die Lautstaerke an")
	var after: Dictionary = CONTRACT.load_settings(PATH_ST3)
	_check(is_equal_approx(float(after.get("master_volume", 0.0)), 40.0), "ST3: Lautstaerke aus dem Hauptmenue steht in der Datei")
	_check(not bool(after.get(CONTRACT.KEY_TERRAIN_LANDSCAPE, true)), "ST3: Landschaft bleibt aus (Hauptmenue schreibt den fremden Schalter nicht zurueck)")
	menu.call("set_fog_of_war_mode", "off")
	after = CONTRACT.load_settings(PATH_ST3)
	_check(not bool(after.get(CONTRACT.KEY_TERRAIN_LANDSCAPE, true)) and String(after.get("fog_of_war_mode", "")) == "off", "ST3: Sofortschalter (Sichtnebel) laesst die Landschaft ebenfalls aus")
	menu.queue_free()
	await process_frame


func _st6() -> void:
	_remove(PATH_ST6)
	var file := FileAccess.open(PATH_ST6, FileAccess.WRITE)
	file.store_string("[display\nresolution_preset = = =\n\u0001kaputt")
	file.close()
	var broken := ConfigFile.new()
	_check(broken.load(PATH_ST6) != OK, "ST6: Testdatei ist fuer ConfigFile wirklich kaputt")
	var settings: Dictionary = CONTRACT.load_settings(PATH_ST6)
	settings["master_volume"] = 33.0
	var error: int = CONTRACT.save_settings(settings, PATH_ST6)
	_check(error == OK, "ST6: Speichern ueber eine kaputte Datei gelingt (Fehler %d)" % error)
	_check(is_equal_approx(float(CONTRACT.load_settings(PATH_ST6).get("master_volume", 0.0)), 33.0), "ST6: der neue Wert ist danach lesbar")
	_check(FileAccess.file_exists(PATH_ST6 + ".defekt"), "ST6: die kaputte Datei liegt als .defekt daneben")
	_remove(PATH_ST6)
	file = FileAccess.open(PATH_ST6, FileAccess.WRITE)
	file.store_string("[comic\nmode = = =")
	file.close()
	var bubble_error: int = BUBBLES.save_settings({"mode": "minimal"}, PATH_ST6)
	_check(bubble_error == OK, "ST6: Sprechblasen-Speichern ueber eine kaputte Datei gelingt (Fehler %d)" % bubble_error)

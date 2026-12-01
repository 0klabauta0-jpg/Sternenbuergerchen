extends SceneTree
## Landschaft ist Standard (01.12.2026) und bleibt in den Einstellungen abschaltbar.
## Prueft Vertrag (Standard, einmalige Umstellung alter Dateien, Abschalten bleibt) und den Schalter im Einstellungsmenue.
const CONTRACT = preload("res://scripts/ui/game_settings_contract.gd")
const FIELD = preload("res://scripts/terrain/landscape_height_field.gd")
var passed := 0
var failed := 0


func _init() -> void:
	call_deferred("_run")


func check(value: bool, label: String) -> void:
	if value:
		passed += 1
	else:
		failed += 1
	print("PASS: " if value else "FAIL: ", label)


func _run() -> void:
	var dir := "user://landschaft_standard_%d" % OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(dir)
	# 1. Neue Installation: keine Datei -> Landschaft an
	var fresh := dir + "/fresh.cfg"
	check(bool(CONTRACT.get_default_settings()[CONTRACT.KEY_TERRAIN_LANDSCAPE]), "Standardwert Landschaft = an")
	check(bool(CONTRACT.load_settings(fresh)[CONTRACT.KEY_TERRAIN_LANDSCAPE]), "ohne Einstellungsdatei ist Landschaft an")
	check(bool(CONTRACT.normalize_settings({})[CONTRACT.KEY_TERRAIN_LANDSCAPE]), "Normierung ohne Wert ergibt an")

	# 2. Alte Datei (vor 01.12.2026) mit gespeichertem false, ohne Revision -> einmalig an
	var old := dir + "/old.cfg"
	var cfg := ConfigFile.new()
	cfg.set_value(CONTRACT.DISPLAY_SECTION, CONTRACT.KEY_TERRAIN_LANDSCAPE, false)
	cfg.set_value(CONTRACT.DISPLAY_SECTION, CONTRACT.KEY_TERRAIN_GRID_ALWAYS, true)
	cfg.set_value(CONTRACT.AUDIO_SECTION, CONTRACT.KEY_MASTER_VOLUME, 42.0)
	cfg.save(old)
	var loaded := CONTRACT.load_settings(old)
	check(bool(loaded[CONTRACT.KEY_TERRAIN_LANDSCAPE]), "alte Datei mit false ohne Revision: Landschaft an")
	check(bool(loaded[CONTRACT.KEY_TERRAIN_GRID_ALWAYS]) and is_equal_approx(float(loaded[CONTRACT.KEY_MASTER_VOLUME]), 42.0), "andere alte Werte bleiben erhalten")

	# 3. Spieler schaltet ab und speichert -> bleibt aus
	loaded[CONTRACT.KEY_TERRAIN_LANDSCAPE] = false
	check(CONTRACT.save_settings(loaded, old) == OK, "Speichern ok")
	var after := ConfigFile.new()
	after.load(old)
	check(int(after.get_value(CONTRACT.DISPLAY_SECTION, CONTRACT.KEY_TERRAIN_LANDSCAPE_REVISION, 0)) == CONTRACT.TERRAIN_LANDSCAPE_REVISION, "Speichern schreibt die Revision")
	check(not bool(CONTRACT.load_settings(old)[CONTRACT.KEY_TERRAIN_LANDSCAPE]), "abgeschaltet und gespeichert: bleibt aus")
	# wieder an
	var on := CONTRACT.load_settings(old)
	on[CONTRACT.KEY_TERRAIN_LANDSCAPE] = true
	CONTRACT.save_settings(on, old)
	check(bool(CONTRACT.load_settings(old)[CONTRACT.KEY_TERRAIN_LANDSCAPE]), "wieder angeschaltet: bleibt an")
	check(bool(CONTRACT.build_snapshot(on)["display"][CONTRACT.KEY_TERRAIN_LANDSCAPE]), "Anzeige-Snapshot zeigt an")

	# 4. Schalter im Einstellungsmenue
	var menu_script: GDScript = load("res://scripts/ui/global_escape_menu.gd")
	var menu_source := menu_script.source_code
	check(menu_source.contains("TerrainLandscapeCheckButton") and menu_source.contains("KEY_TERRAIN_LANDSCAPE, GAME_SETTINGS_CONTRACT_SCRIPT.DEFAULT_TERRAIN_LANDSCAPE"), "Einstellungsmenue hat den Schalter und nutzt den neuen Standard")

	# 5. Laufzeitschalter liest den Standard (ohne Umgebungsvariable)
	if OS.get_environment(FIELD.ENV_SWITCH).strip_edges().is_empty():
		check(FIELD.is_enabled() == bool(CONTRACT.load_settings()[CONTRACT.KEY_TERRAIN_LANDSCAPE]), "LandscapeHeightField folgt der Einstellung")
	print("LANDSCHAFT_STANDARD passed=%d failed=%d" % [passed, failed])
	quit(1 if failed else 0)

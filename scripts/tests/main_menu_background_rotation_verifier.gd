extends SceneTree
## Rechnerischer Prüfer (ohne Fenster) für den Bildwechsel im Hauptmenü:
## zwei Starts hintereinander zeigen zwei verschiedene Bilder, der dritte wieder das erste; kaputte Zählerdatei gibt Index 0;
## jedes Katalogbild lädt mit den eingetragenen Maßen. Die Zählerdatei liegt im Wegwerf-user:// (APPDATA umbiegen).
const MENU_SCRIPT: GDScript = preload("res://scripts/ui/main_menu_screen.gd")
const CATALOG: GDScript = preload("res://scripts/assets/background_image_catalog.gd")
const BACKGROUND_ID: String = "main_menu_shell"
const CONFIG_PATH: String = "user://main_menu_rotation_verifier.cfg"

var passed: int = 0
var failed: int = 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_delete_config()
	var rotation: Array = Array(CATALOG.call("get_rotation", BACKGROUND_ID))
	check(rotation.size() >= 2, "Katalog hat mindestens zwei Hauptmenübilder in der Rotation")
	for item_variant in rotation:
		var item: Dictionary = item_variant
		var path: String = String(item.get("res_path", ""))
		check(path.begins_with("res://") and FileAccess.file_exists(path), "Rotationsbild existiert: %s" % path)
		var texture: Texture2D = ResourceLoader.load(path) as Texture2D
		check(texture != null, "Rotationsbild lädt als Textur: %s" % path)
		if texture != null:
			check(texture.get_width() == int(item.get("width", -1)) and texture.get_height() == int(item.get("height", -1)), "Rotationsbild hat die eingetragenen Maße: %s" % path)
		check(FileAccess.get_sha256(path) == String(item.get("sha256", "")), "Rotationsbild hat die eingetragene Prüfsumme: %s" % path)
	var first_entry_path: String = String(Dictionary(rotation[0]).get("res_path", ""))
	check(first_entry_path == String(Dictionary(CATALOG.call("get_entry", BACKGROUND_ID)).get("res_path", "")), "erstes Rotationsbild ist der res_path-Rückfall")

	# Zähler rechnerisch.
	check(int(MENU_SCRIPT.call("next_background_index", 2, CONFIG_PATH)) == 0, "ohne Datei: Index 0")
	check(int(MENU_SCRIPT.call("next_background_index", 2, CONFIG_PATH)) == 1, "zweiter Start: Index 1")
	check(int(MENU_SCRIPT.call("next_background_index", 2, CONFIG_PATH)) == 0, "dritter Start: wieder Index 0")
	check(int(MENU_SCRIPT.call("next_background_index", 3, CONFIG_PATH)) == 1, "Liste wächst: Zähler läuft weiter")

	# Echte Wahl je Programmstart (Sitzungszwischenspeicher wird zurückgesetzt).
	_delete_config()
	MENU_SCRIPT.call("reset_session_background_for_tests")
	var start_1: String = String(MENU_SCRIPT.call("resolve_session_background", CONFIG_PATH))
	var start_1_again: String = String(MENU_SCRIPT.call("resolve_session_background", CONFIG_PATH))
	MENU_SCRIPT.call("reset_session_background_for_tests")
	var start_2: String = String(MENU_SCRIPT.call("resolve_session_background", CONFIG_PATH))
	MENU_SCRIPT.call("reset_session_background_for_tests")
	var start_3: String = String(MENU_SCRIPT.call("resolve_session_background", CONFIG_PATH))
	check(start_1 == first_entry_path, "erster Start zeigt das erste Bild der Liste")
	check(start_1 == start_1_again, "innerhalb einer Sitzung bleibt das Bild gleich")
	check(start_2 != start_1, "zweiter Start zeigt ein anderes Bild")
	if rotation.size() == 2:
		check(start_3 == start_1, "dritter Start zeigt wieder das erste Bild")

	# Kaputte Zählerdatei: Index 0.
	for broken in ["das ist keine Konfigurationsdatei [[[", "[background]\nlast_index=\"abc\"\n", "[background]\nlast_index=-7\n", ""]:
		var file := FileAccess.open(CONFIG_PATH, FileAccess.WRITE)
		file.store_string(broken)
		file.close()
		check(int(MENU_SCRIPT.call("next_background_index", 2, CONFIG_PATH)) == 0, "kaputte Zählerdatei gibt Index 0")

	# Fehlendes Bild: nächstes nehmen (nur rechnerisch über den Zähler; ein echtes Bild löschen wir nicht).
	_delete_config()
	MENU_SCRIPT.call("reset_session_background_for_tests")
	check(ResourceLoader.exists(String(MENU_SCRIPT.call("resolve_session_background", CONFIG_PATH))), "gewähltes Bild lässt sich laden")
	_delete_config()
	MENU_SCRIPT.call("reset_session_background_for_tests")
	print("MAIN_MENU_BACKGROUND_ROTATION %d passed, %d failed" % [passed, failed])
	if failed == 0:
		print("MAIN_MENU_BACKGROUND_ROTATION_ALL_PASS")
	quit(0 if failed == 0 else 1)


func _delete_config() -> void:
	if FileAccess.file_exists(CONFIG_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(CONFIG_PATH))


func check(ok: bool, message: String) -> void:
	if ok:
		passed += 1
		print("PASS: ", message)
	else:
		failed += 1
		push_error("FAIL: " + message)

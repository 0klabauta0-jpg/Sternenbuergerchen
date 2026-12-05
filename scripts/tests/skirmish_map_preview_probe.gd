extends SceneTree
## Gefecht-Feld im Hauptmenue: Vorschau je Karte, Angaben aus den Daten, Startknopf mit Sperre ohne Karte.
## Task: docs/tasks/GEFECHT_KARTENVORSCHAU_STARTKNOPF_2026_12_05.md
const START = preload("res://scripts/meta/game_start_contract.gd")
const CONFIG = preload("res://scripts/meta/skirmish_start_configuration.gd")
const MAX_WAIT_FRAMES := 2400

class MenuProbe:
	extends "res://scripts/ui/main_menu_screen.gd"
	var routed: String = ""
	func _change_scene(path: String) -> void:
		routed = path

var passed := 0
var failed := 0


func _init() -> void:
	call_deferred("_run")


func check(ok: bool, label: String) -> void:
	if ok:
		passed += 1
		print("PASS: " + label)
	else:
		failed += 1
		print("FAIL: " + label)


func _run() -> void:
	var started_msec := Time.get_ticks_msec()
	var menu = load("res://scenes/ui/main_menu.tscn").instantiate()
	menu.set_script(MenuProbe)
	root.add_child(menu)
	await process_frame
	menu.get_node("MenuRail/MenuMargin/MenuVBox/MenuButtons/SingleplayerButton").pressed.emit()
	await process_frame
	var panel: Control = menu.find_child("GefechtPreviewPanel", true, false)
	var start_button: Button = menu.find_child("GefechtStartButton", true, false)
	check(panel != null and panel.is_visible_in_tree(), "Gefecht oeffnet das Feld mit Vorschau")
	check(start_button != null and start_button.text == "Gefecht starten", "Startknopf heisst „Gefecht starten“")
	if panel == null or start_button == null:
		_finish(menu)
		return
	for entry: Dictionary in CONFIG.playable_maps():
		await _check_map(menu, panel, start_button, entry)
	await _check_cache(menu, panel)
	_check_fonts(panel)
	await _check_start(menu, start_button)
	menu.call("_set_section_open", "")
	await process_frame
	check(not panel.is_visible_in_tree(), "Feld schliesst mit dem Gefecht-Bereich")
	print("Laufzeit: %d ms" % (Time.get_ticks_msec() - started_msec))
	_finish(menu)


func _select_map(menu: Node, map_path: String) -> Button:
	for button: Button in menu.find_children("GefechtMap_*", "Button", true, false):
		if String(button.get_meta("map_path", "")) == map_path:
			button.button_pressed = true
			return button
	return null


func _wait_ready(panel: Node, map_path: String) -> bool:
	for _i in range(MAX_WAIT_FRAMES):
		if String(panel.call("get_preview_state", map_path)) == "ready":
			return true
		await process_frame
	return false


func _check_map(menu: Node, panel: Node, start_button: Button, entry: Dictionary) -> void:
	var map_path := String(entry.path)
	var name := String(entry.title)
	check(_select_map(menu, map_path) != null, "Karte waehlbar: " + name)
	check(not start_button.disabled, "Startknopf mit Karte frei: " + name)
	check(await _wait_ready(panel, map_path), "Vorschau fertig: " + name)
	var texture_rect: TextureRect = panel.find_child("GefechtPreviewImage", true, false)
	var texture: Texture2D = texture_rect.texture if texture_rect != null else null
	check(texture != null and texture.get_width() >= 200 and texture.get_height() >= 100, "Vorschaubild sichtbar: " + name)
	if texture != null:
		var image: Image = texture.get_image()
		check(_has_colour_variety(image), "Vorschau zeigt Gelaende, nicht eine Flaeche: " + name)
		check(_corner_empty(image) and _centre_filled(image), "Vorschau ist ein Parallelogramm in Spielausrichtung: " + name)
	var expected_size := _expected_size(map_path)
	var size_text := String((panel.find_child("GefechtSizeLabel", true, false) as Label).text)
	check(expected_size != "" and size_text.contains(expected_size), "Groesse %s stimmt: %s (%s)" % [expected_size, name, size_text])
	var enemy_text := String((panel.find_child("GefechtEnemyLabel", true, false) as Label).text)
	var enemies := _expected_enemies(String(entry.scenario))
	var enemy_ok := enemy_text.contains("keine Gegner") if enemies.x == 0 else enemy_text.contains("Gegner: %d in %d Trupp" % [enemies.x, enemies.y])
	check(enemy_ok, "Gegnerangabe stimmt (%d in %d): %s (%s)" % [enemies.x, enemies.y, name, enemy_text])
	var time_text := String((panel.find_child("GefechtTimeLabel", true, false) as Label).text)
	check(time_text.contains("%d min" % int(round(float(entry.time_limit) / 60.0))), "Zeitlimit stimmt: %s (%s)" % [name, time_text])
	var title_text := String((panel.find_child("GefechtPreviewTitle", true, false) as Label).text)
	check(title_text.contains(name), "Titel nennt die Karte: " + name)


func _check_cache(menu: Node, panel: Node) -> void:
	var maps: Array = CONFIG.playable_maps()
	_select_map(menu, String(maps[1].path))
	await process_frame
	_select_map(menu, String(maps[0].path))
	await process_frame
	check(String(panel.call("get_preview_state", String(maps[0].path))) == "ready"
		and String(panel.call("get_preview_source", String(maps[0].path))) == "memory", "Zweiter Aufruf nutzt den Speicher-Cache ohne neuen Lauf")
	check(not panel.is_processing(), "Feld laeuft ohne offene Vorschau nicht pro Frame")


func _check_fonts(panel: Node) -> void:
	var smallest := 999
	for control in panel.find_children("*", "Control", true, false):
		if control is Label or control is Button:
			smallest = mini(smallest, (control as Control).get_theme_font_size("font_size"))
	check(smallest >= 13, "Schrift im Feld mindestens 13 px (kleinste %d)" % smallest)


func _check_start(menu: Node, start_button: Button) -> void:
	var maps: Array = CONFIG.playable_maps()
	var map_path := String(maps[0].path)
	_select_map(menu, map_path)
	START.clear_start(self)
	menu.find_child("SkirmishPreset_mid", true, false).pressed.emit()
	await process_frame
	check(menu.routed == "", "Truppenwahl startet nicht von selbst")
	var troop_text := String((menu.find_child("GefechtTroopSummaryLabel", true, false) as Label).text)
	check(troop_text.contains("Mittel"), "Feld nennt die gewaehlte Truppe (%s)" % troop_text)
	start_button.pressed.emit()
	await process_frame
	await process_frame
	check(menu.routed.ends_with("meta_layer_test.tscn"), "Gefecht starten wechselt in den Einsatz")
	var consumed: Dictionary = START.consume_start(self)
	check(consumed.get("preset_id") == "mid" and consumed.get("map_path") == map_path, "Start uebergibt Karte und Truppe (%s)" % str(consumed))
	menu.call("_cancel_launch")
	menu.routed = ""
	menu.call("_set_gefecht_map", "")
	await process_frame
	check(start_button.disabled, "Ohne Karte ist der Startknopf gesperrt")
	start_button.pressed.emit()
	await process_frame
	check(menu.routed == "" and not root.has_meta(START.META_KEY), "Gesperrter Start tut nichts")


func _has_colour_variety(image: Image) -> bool:
	var colours := {}
	for y in range(0, image.get_height(), 4):
		for x in range(0, image.get_width(), 4):
			var colour := image.get_pixel(x, y)
			if colour.a > 0.5:
				colours[colour.to_html(false)] = true
				if colours.size() > 3:
					return true
	return false


func _corner_empty(image: Image) -> bool:
	var w := image.get_width() - 1
	var h := image.get_height() - 1
	var empty := 0
	for corner in [Vector2i(1, 1), Vector2i(w - 1, 1), Vector2i(1, h - 1), Vector2i(w - 1, h - 1)]:
		if image.get_pixelv(corner).a < 0.1:
			empty += 1
	return empty >= 2


func _centre_filled(image: Image) -> bool:
	return image.get_pixel(image.get_width() / 2, image.get_height() / 2).a > 0.9


## Groesse unabhaengig aus der Datei: Spalten x Zeilen in versetzten Zeilen (odd-r).
func _expected_size(map_path: String) -> String:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(map_path))
	if not data is Dictionary:
		return ""
	var min_c := 1 << 30
	var max_c := -(1 << 30)
	var min_r := 1 << 30
	var max_r := -(1 << 30)
	for tile: Dictionary in Array(Dictionary(data).get("tiles", [])):
		var grid: Dictionary = tile.get("grid_position", {})
		var r := int(grid.get("y", 0))
		var c := int(grid.get("x", 0)) + (r >> 1)
		min_c = mini(min_c, c)
		max_c = maxi(max_c, c)
		min_r = mini(min_r, r)
		max_r = maxi(max_r, r)
	return "%d × %d" % [max_c - min_c + 1, max_r - min_r + 1]


func _expected_enemies(scenario_path: String) -> Vector2i:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(scenario_path))
	var count := 0
	var groups := 0
	for group: Dictionary in Array(Dictionary(data).get("enemy_groups", [])) if data is Dictionary else []:
		var ids: int = Array(group.get("enemy_ids", [])).size()
		if ids > 0:
			count += ids
			groups += 1
	return Vector2i(count, groups)


func _finish(menu: Node) -> void:
	START.clear_start(self)
	if is_instance_valid(menu):
		menu.free()
	print("=== RESULTS: %d passed, %d failed ===" % [passed, failed])
	quit(1 if failed > 0 or passed == 0 else 0)

extends SceneTree
## Bildsonde Tastenbelegung (docs/tasks/TASTENBELEGUNG_2026_12_06.md): Hauptmenü öffnen, Einstellungen öffnen,
## zum Abschnitt Tastenbelegung scrollen und ein Bild speichern. Optional das Spielmenü-Feld „Kartensteuerung“ (F1).
## Aufruf (nicht headless): godot --path . --resolution 1920x1080 -s res://scripts/tests/tastenbelegung_capture_probe.gd -- <ordner> <name>
## Isoliertes Nutzerverzeichnis empfohlen (--user-data-dir nicht vorhanden): Sonde schreibt keine Einstellungen.

const MAIN_MENU_SCENE_PATH := "res://scenes/ui/main_menu.tscn"


func _initialize() -> void:
	call_deferred("_run")


func _frames(count: int) -> void:
	for _i in count:
		await process_frame


func _shot(folder: String, name: String) -> void:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(folder)
	var path := folder.path_join(name + ".png")
	image.save_png(path)
	print("SHOT: ", path, " ", image.get_size())


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var folder: String = args[0] if args.size() > 0 else OS.get_user_data_dir().path_join("tastenbelegung_shots")
	var name: String = args[1] if args.size() > 1 else "einstellungen"
	var mode: String = args[2] if args.size() > 2 else "settings"
	root.size = Vector2i(1920, 1080)
	await _frames(3)
	var packed := load(MAIN_MENU_SCENE_PATH) as PackedScene
	var menu := packed.instantiate()
	root.add_child(menu)
	await _frames(10)
	if mode == "controls":
		var escape_menu := root.get_node_or_null("GlobalEscapeMenu")
		if escape_menu != null:
			escape_menu.call("open_controls", true)
		await _frames(10)
		await _shot(folder, name)
		quit(0)
		return
	menu.call("open_settings_panel")
	await _frames(10)
	var panel := menu.get("_settings_panel") as Control
	var scroll := panel.find_child("SettingsBodyScroll", true, false) as ScrollContainer
	var target := panel.find_child("InputSectionLabel", true, false) as Control
	if scroll != null and target != null:
		await _frames(3)
		scroll.scroll_vertical = int(target.position.y) - 8
	await _frames(10)
	if mode == "conflict":
		var table := panel.find_child("InputBindingTable", true, false)
		if table != null:
			table.call("debug_show_conflict", "tactical_camera_pan_up", 0, "k:83")
		await _frames(6)
	await _shot(folder, name)
	quit(0)

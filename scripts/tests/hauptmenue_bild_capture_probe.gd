extends SceneTree
## Aufnahmeprobe Hauptmenue (nur Beobachtung): laedt das Hauptmenue je Hintergrundbild der Rotation und speichert
## Fensteraufnahmen in 1920x1080 und 1280x720 nach OUT_DIR. Zustaende: ruhig, Kampagne ueberfahren (Hilfetext sichtbar),
## anderer Knopf ueberfahren, Gefecht aufgeklappt, Einstellungen offen. Start mit Fenster (nicht kopflos),
## APPDATA auf einen Wegwerf-Ordner (die Probe schreibt den Bildzaehler dorthin):
##   godot_console.exe --path . -s res://scripts/tests/hauptmenue_bild_capture_probe.gd

const SIZES: Array[Vector2i] = [Vector2i(1920, 1080), Vector2i(1280, 720)]
const OUT_DIR := "C:/dev/SternenBuergerchen-builds/oberflaeche-2026-11-29/menuebild2"
const MAIN_MENU_SCENE_PATH := "res://scenes/ui/main_menu.tscn"
const MENU_SCRIPT: GDScript = preload("res://scripts/ui/main_menu_screen.gd")
const CATALOG: GDScript = preload("res://scripts/assets/background_image_catalog.gd")
const BUTTONS := "MenuRail/MenuMargin/MenuVBox/MenuButtons/"

var _bad := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	root.mode = Window.MODE_WINDOWED
	root.borderless = true
	root.position = Vector2i(0, 0)
	var rotation: Array = Array(CATALOG.call("get_rotation", "main_menu_shell"))
	for index in rotation.size():
		var path: String = String(Dictionary(rotation[index]).get("res_path", ""))
		var tag: String = path.get_file().get_basename().replace("hauptmenue_", "").replace("_20261129", "")
		# Bildzaehler so setzen, dass genau dieses Bild gewaehlt wird (wie ein Programmstart).
		var counter := ConfigFile.new()
		counter.set_value("background", "last_index", index - 1)
		counter.save(MENU_SCRIPT.BACKGROUND_CONFIG_PATH)
		MENU_SCRIPT.call("reset_session_background_for_tests")
		var menu: Control = load(MAIN_MENU_SCENE_PATH).instantiate()
		var scope := "hauptmenue_bild_capture"
		menu.set("_start_roster_profile_id", scope)
		menu.set("_start_roster_save_path", "user://%s_roster.cfg" % scope)
		menu.set("_settings_config_path", "user://%s_settings.cfg" % scope)
		root.add_child(menu)
		menu.show()
		for i in 12:
			await process_frame
		print("MENUBILD_BACKGROUND index=%d path=%s" % [index, menu.call("get_background_path")])
		for size: Vector2i in SIZES:
			root.size = size
			for i in 10:
				await process_frame
			await _move_mouse(Vector2(size.x - 40, size.y - 40))
			await _settle(0.5)
			await _shot(size, tag, "ruhig")
			var campaign := menu.get_node_or_null(BUTTONS + "CampaignButton") as Control
			if campaign != null:
				await _move_mouse(campaign.get_global_rect().get_center())
				await _settle(1.1)
				await _shot(size, tag, "kampagne_ueberfahren")
			var other := menu.get_node_or_null(BUTTONS + "EditorButton") as Control
			if other != null:
				await _move_mouse(other.get_global_rect().get_center())
				await _settle(1.1)
				print("MENUBILD_HILFE ", Dictionary(menu.call("get_contextual_help_snapshot")).get("popup", {}))
				await _shot(size, tag, "editor_ueberfahren")
			await _move_mouse(Vector2(size.x - 40, size.y - 40))
			await _settle(0.4)
		# Gefecht aufgeklappt und Einstellungen je Groesse.
		for size: Vector2i in SIZES:
			root.size = size
			for i in 6:
				await process_frame
			var gefecht := menu.get_node_or_null(BUTTONS + "SingleplayerButton") as Button
			if gefecht != null:
				gefecht.pressed.emit()
				await _move_mouse(Vector2(size.x - 40, size.y - 40))
				await _settle(0.5)
				await _shot(size, tag, "gefecht_offen")
				gefecht.pressed.emit()
			menu.call("open_settings_panel")
			await _settle(0.5)
			await _shot(size, tag, "einstellungen")
			menu.call("close_settings_panel")
			await _settle(0.3)
		root.size = SIZES[0]
		menu.queue_free()
		for i in 4:
			await process_frame
	var cleanup := DirAccess.open("user://")
	if cleanup != null:
		cleanup.remove(MENU_SCRIPT.BACKGROUND_CONFIG_PATH.get_file())
	print("MENUBILD_DONE bad=%d" % _bad)
	quit(1 if _bad > 0 else 0)


## `canvas_position` liegt im Zeichenflaeche-Mass (1920x1080-Layout); das Fenster skaliert (Stretch), also umrechnen.
func _move_mouse(canvas_position: Vector2) -> void:
	var window_position: Vector2 = root.get_final_transform() * canvas_position
	var event := InputEventMouseMotion.new()
	event.position = window_position
	event.global_position = window_position
	root.push_input(event)
	await process_frame
	await process_frame


func _settle(seconds: float) -> void:
	await create_timer(seconds, true, false, true).timeout


func _shot(size: Vector2i, tag: String, state: String) -> void:
	await RenderingServer.frame_post_draw
	var image: Image = root.get_texture().get_image()
	var ok := image != null and not image.is_empty() and image.get_width() == size.x and image.get_height() == size.y
	var file := "%s/menue_%s_%s_%d.png" % [OUT_DIR, tag, state, size.x]
	if ok:
		image.save_png(file)
	else:
		_bad += 1
	print("MENUBILD_SHOT ok=%s path=%s" % [str(ok), file])

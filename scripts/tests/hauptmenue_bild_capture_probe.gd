extends SceneTree
## Aufnahmeprobe Hauptmenue (nur Beobachtung): laedt das Hauptmenue, wartet ein paar Bilder und speichert
## Fensteraufnahmen in 1920x1080 und 1280x720 nach OUT_DIR. Start mit Fenster (nicht kopflos), APPDATA auf einen Wegwerf-Ordner:
##   godot_console.exe --path . -s res://scripts/tests/hauptmenue_bild_capture_probe.gd

const SIZES: Array[Vector2i] = [Vector2i(1920, 1080), Vector2i(1280, 720)]
const OUT_DIR := "C:/dev/SternenBuergerchen-builds/oberflaeche-2026-11-29/menuebild"
const MAIN_MENU_SCENE_PATH := "res://scenes/ui/main_menu.tscn"

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	root.mode = Window.MODE_WINDOWED
	root.borderless = true
	root.position = Vector2i(0, 0)
	var menu: Node = load(MAIN_MENU_SCENE_PATH).instantiate()
	var scope := "hauptmenue_bild_capture"
	menu.set("_start_roster_profile_id", scope)
	menu.set("_start_roster_save_path", "user://%s_roster.cfg" % scope)
	menu.set("_settings_config_path", "user://%s_settings.cfg" % scope)
	root.add_child(menu)
	if menu is Control:
		(menu as Control).show()
	for i in 12:
		await process_frame
	var bad := 0
	for size: Vector2i in SIZES:
		root.size = size
		for i in 10:
			await process_frame
		await create_timer(0.35, true, false, true).timeout
		await RenderingServer.frame_post_draw
		var image: Image = root.get_texture().get_image()
		var ok := image != null and not image.is_empty() and image.get_width() == size.x and image.get_height() == size.y
		if ok:
			image.save_png("%s/hauptmenue_%d.png" % [OUT_DIR, size.x])
		else:
			bad += 1
		print("MENUBILD_SHOT size=%dx%d ok=%s path=%s/hauptmenue_%d.png" % [size.x, size.y, str(ok), OUT_DIR, size.x])
	root.size = SIZES[0]
	menu.queue_free()
	for i in 4:
		await process_frame
	print("MENUBILD_DONE bad=%d" % bad)
	quit(1 if bad > 0 else 0)

extends SceneTree
## Bildbeleg UI_BAUKASTEN_2026_12_06, Paket 2b: die fuenf Dialoge des Hauptmenues (Beenden, Kampagne ersetzen, Stand an der
## Basis, Startfehler, Skirmish-Startbudget) mit Kit (nachher) und gleich danach ohne Kit (vorher), je ueber dem echten
## Hauptmenue. Ohne --headless, APPDATA auf einen Wegwerf-Ordner: --resolution 1920x1080 -- <ausgabeordner>
## Dateien: paket2b_dialog_<name>_{vorher,nachher}.png; Zeile GROESSE je Dialog (mit/ohne Kit).
const MAIN_MENU_SCENE_PATH := "res://scenes/ui/main_menu.tscn"


func _init() -> void:
	call_deferred("_run")


func _wait(seconds: float) -> void:
	var until: int = Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < until:
		await process_frame
	await RenderingServer.frame_post_draw


func _save(path: String) -> void:
	var image: Image = root.get_viewport().get_texture().get_image()
	image.save_png(path)
	print("CAPTURED ", path, " ", image.get_size())


func _pair(dialog: AcceptDialog, out_dir: String, label: String) -> void:
	await _wait(0.6)
	_save(out_dir.path_join("paket2b_dialog_%s_nachher.png" % label))
	var with_kit: Vector2i = dialog.size
	UiKit.apply_dialog(dialog, false)
	await _wait(0.4)
	_save(out_dir.path_join("paket2b_dialog_%s_vorher.png" % label))
	print("GROESSE %s: mit Kit %s, ohne Kit %s" % [label, with_kit, dialog.size])
	UiKit.apply_dialog(dialog, true)
	dialog.hide()
	await _wait(0.2)


func _run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var out_dir: String = args[0] if args.size() > 0 else OS.get_user_data_dir()
	DirAccess.make_dir_recursive_absolute(out_dir)
	UiMotion.set_reduced(true)
	var menu: Control = load(MAIN_MENU_SCENE_PATH).instantiate()
	var scope := "ui_kit_dialoge_capture"
	menu.set("_start_roster_profile_id", scope)
	menu.set("_start_roster_save_path", "user://%s_roster.cfg" % scope)
	menu.set("_settings_config_path", "user://%s_settings.cfg" % scope)
	root.add_child(menu)
	menu.show()
	await _wait(1.5)
	menu.call("_on_quit_pressed")
	await _pair(menu.get("_quit_dialog"), out_dir, "beenden")
	var replace: AcceptDialog = menu.get("_campaign_replace_dialog")
	replace.popup_centered(Vector2i(600, 260))
	await _pair(replace, out_dir, "ersetzen")
	var home: AcceptDialog = menu.get("_campaign_home_dialog")
	home.popup_centered(Vector2i(600, 220))
	await _pair(home, out_dir, "basis")
	menu.call("_show_campaign_error", "Der Kampagnenstand konnte nicht gelesen werden (Beispieltext der Bildprobe).")
	await _pair(menu.get("_campaign_error_dialog"), out_dir, "fehler")
	menu.call("_open_skirmish_points")
	await _pair(menu.get("_skirmish_points_dialog"), out_dir, "skirmish")
	quit(0)

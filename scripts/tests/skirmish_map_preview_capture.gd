extends SceneTree
## Bildbeleg fuer das Gefecht-Feld im Hauptmenue (nicht kopflos starten, Aufloesung per --resolution).
## Aufruf: <godot> --path . --resolution 1280x720 -s res://scripts/tests/skirmish_map_preview_capture.gd -- <karten-index> <png-name> [res://ziel-ordner] [hintergrund-index]
## Task: docs/tasks/GEFECHT_KARTENVORSCHAU_STARTKNOPF_2026_12_05.md
const CONFIG = preload("res://scripts/meta/skirmish_start_configuration.gd")
const OUT_DIR := "res://docs/qa/gefecht_kartenvorschau_20261205"
const BACKGROUND_CONFIG := "user://main_menu_background.cfg"


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var map_index := int(args[0]) if args.size() > 0 else 0
	var file_name := String(args[1]) if args.size() > 1 else "gefecht_feld.png"
	var out_dir := String(args[2]) if args.size() > 2 else OUT_DIR
	# Optional festes Hauptmenuebild (Index der Rotationsliste); der Rotationszaehler wird danach zurueckgesetzt.
	var background_index := int(args[3]) if args.size() > 3 else -1
	var saved_rotation := ConfigFile.new()
	var had_rotation := saved_rotation.load(BACKGROUND_CONFIG) == OK
	if background_index >= 0:
		var forced := ConfigFile.new()
		forced.set_value("background", "last_index", background_index - 1)
		forced.save(BACKGROUND_CONFIG)
	var menu: Control = load("res://scenes/ui/main_menu.tscn").instantiate()
	root.add_child(menu)
	current_scene = menu
	for _i in range(10):
		await process_frame
	menu.get_node("MenuRail/MenuMargin/MenuVBox/MenuButtons/SingleplayerButton").pressed.emit()
	var map_path := String(CONFIG.playable_maps()[map_index].path)
	for button: Button in menu.find_children("GefechtMap_*", "Button", true, false):
		if String(button.get_meta("map_path", "")) == map_path:
			button.button_pressed = true
	var panel: Node = menu.find_child("GefechtPreviewPanel", true, false)
	var waited_msec := Time.get_ticks_msec()
	while Time.get_ticks_msec() - waited_msec < 30000:
		if String(panel.call("get_preview_state", map_path)) == "ready":
			break
		await process_frame
	for _i in range(20):
		await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir))
	var out := ProjectSettings.globalize_path("%s/%s" % [out_dir, file_name])
	var error := image.save_png(out)
	print("CAPTURE %s %dx%d wait=%dms state=%s error=%d" % [out, image.get_width(), image.get_height(), Time.get_ticks_msec() - waited_msec,
		String(panel.call("get_preview_state", map_path)), error])
	if background_index >= 0 and had_rotation:
		saved_rotation.save(BACKGROUND_CONFIG)
	quit(0 if error == OK else 1)

extends SceneTree

## Bildbeleg: Zoomgrenze im Einsatz in den Einstellungen (Hauptmenü und Spielmenü).
## Ohne --headless mit fester Auflösung starten; Ausgabeordner über SB_CAPTURE_DIR.
## Liest die Einstellungen nur, schreibt nichts in user://.

var _out_dir := ""


func _initialize() -> void:
	_out_dir = OS.get_environment("SB_CAPTURE_DIR")
	if _out_dir.is_empty():
		_out_dir = OS.get_user_data_dir().path_join("zoomgrenze_bilder")
	DirAccess.make_dir_recursive_absolute(_out_dir)
	_run.call_deferred()


func _frames(count: int) -> void:
	for _i in count:
		await process_frame


func _scroll_to(host: Node, node_name: String) -> Control:
	var target := host.find_child(node_name, true, false) as Control
	if target == null:
		return null
	var parent := target.get_parent()
	while parent != null and not (parent is ScrollContainer):
		parent = parent.get_parent()
	if parent is ScrollContainer:
		(parent as ScrollContainer).ensure_control_visible(target)
	return target


func _capture(shot_name: String) -> void:
	await _frames(4)
	await RenderingServer.frame_post_draw
	var image := root.get_viewport().get_texture().get_image()
	var path := _out_dir.path_join(shot_name + ".png")
	image.save_png(path)
	print("CAPTURE ", path)


func _run() -> void:
	await _frames(2)
	var packed := load("res://scenes/ui/main_menu.tscn") as PackedScene
	if packed == null:
		print("FEHLER: Hauptmenü nicht geladen")
		quit(1)
		return
	var menu := packed.instantiate()
	root.add_child(menu)
	await _frames(10)
	menu.call("open_settings_panel")
	await _frames(4)
	var option := _scroll_to(menu, "MissionZoomLimitOptionButton")
	print("HAUPTMENUE Option ", option != null, " Text ", option.get("text") if option != null else "")
	await _capture("zoomgrenze_hauptmenue")
	menu.call("close_settings_panel")
	menu.queue_free()
	await _frames(3)

	var escape := root.get_node_or_null("GlobalEscapeMenu")
	if escape == null:
		print("FEHLER: GlobalEscapeMenu fehlt")
		quit(1)
		return
	escape.set("_settings_config_path", OS.get_user_data_dir().path_join("zoomgrenze_probe.cfg.fehlt"))
	escape.call("open_settings")
	await _frames(4)
	var escape_option := _scroll_to(escape, "MissionZoomLimitOption")
	print("SPIELMENUE Option ", escape_option != null, " Text ", escape_option.get("text") if escape_option != null else "")
	await _capture("zoomgrenze_spielmenue")
	if escape_option is OptionButton:
		(escape_option as OptionButton).show_popup()
		await _capture("zoomgrenze_spielmenue_auswahl")
	quit(0)

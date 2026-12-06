extends SceneTree
## Bildbeleg UI_BAUKASTEN_2026_12_06, 2c: Kopfzeile der Sternkarte mit offenem Fenster Kasse bzw. Kommendes, farbige Icons
## (nachher) und gleich danach dieselbe Stelle mit den Strichzeichen (vorher, Zustand vor 2c von Hand gesetzt).
## Ohne --headless: --resolution 1920x1080 -- <ausgabeordner>. Dateien: paket2c_{kasse,kommendes}_{vorher,nachher}.png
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


func _pair(header: Control, out_dir: String, kind: String, label: String) -> void:
	var icons: GDScript = load("res://scripts/ui/shell/ui_shell_icons.gd")
	header.call("_open", kind)
	await _wait(0.6)
	_save(out_dir.path_join("paket2c_%s_nachher.png" % label))
	var time_icon := (header.get("_time_chip") as Control).find_child("Zeichen", true, false) as TextureRect
	var popover_icon: TextureRect = header.get("_popover_icon")
	var saved: Array = [time_icon.texture, time_icon.modulate, popover_icon.texture, popover_icon.modulate]
	time_icon.texture = icons.call("get_icon", "termine")
	time_icon.modulate = UiTokens.TEXT
	popover_icon.texture = icons.call("get_icon", "kasse" if kind == "cash" else "termine")
	popover_icon.modulate = UiTokens.TEAL
	await _wait(0.3)
	_save(out_dir.path_join("paket2c_%s_vorher.png" % label))
	time_icon.texture = saved[0]
	time_icon.modulate = saved[1]
	popover_icon.texture = saved[2]
	popover_icon.modulate = saved[3]


func _run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var out_dir: String = args[0] if args.size() > 0 else OS.get_user_data_dir()
	DirAccess.make_dir_recursive_absolute(out_dir)
	load("res://scripts/meta/game_start_contract.gd").request_start(self, "campaign", "new")
	var flow: Node = load("res://scenes/meta/meta_layer_test.tscn").instantiate()
	root.add_child(flow)
	await _wait(1.0)
	flow.set("_current_meta_view", "homebase")
	flow.get_node("HomebaseScreen").call("request_operation", "navigate", {"mode": "base"})
	await _wait(1.5)
	var skip: Button = root.find_child("SkipButton", true, false) as Button
	if skip != null and skip.is_visible_in_tree():
		skip.pressed.emit()
	await _wait(1.0)
	flow.call("_show_star_map")
	await _wait(2.5)
	var header: Control = (flow.get("_star_map_screen") as Control).get("_shell_header")
	await _pair(header, out_dir, "cash", "kasse")
	await _pair(header, out_dir, "calendar", "kommendes")
	quit(0)

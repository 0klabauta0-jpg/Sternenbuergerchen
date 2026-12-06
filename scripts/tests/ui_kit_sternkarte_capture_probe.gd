extends SceneTree
## Bildbeleg UI_BAUKASTEN_2026_12_06, Paket 2a: Sternkarte (Spalten, Baum, Filterknoepfe, Streifen „Treibstoff & Reichweite“)
## mit Kit (nachher) und gleich danach ohne Kit (vorher), gleicher Spielstand. Sternkarte direkt aus der Basis geoeffnet.
## Ohne --headless: --resolution 1920x1080 -- <ausgabeordner>
## Dateien: paket2a_sternkarte_vorher/nachher.png, paket2a_treibstoff_vorher/nachher.png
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


## Vorher/Nachher fuer den aktuellen Zustand: erst mit Kit, dann Kit ablegen, aufnehmen, Kit wieder anlegen.
func _pair(screen: Control, out_dir: String, label: String) -> void:
	_save(out_dir.path_join("paket2a_%s_nachher.png" % label))
	UiKit.apply(screen, false)
	var drawer: Control = screen.get("_shell_drawer")
	if drawer != null:
		UiKit.remove_lamps((drawer.get("_close_button") as Control).get_parent())
	await _wait(0.5)
	_save(out_dir.path_join("paket2a_%s_vorher.png" % label))
	screen.call("_apply_kit") if screen.has_method("_apply_kit") else UiKit.apply(screen, true)
	if drawer != null and drawer.has_method("_apply_kit"):
		drawer.call("_apply_kit")
	await _wait(0.3)


func _run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var out_dir: String = args[0] if args.size() > 0 else OS.get_user_data_dir()
	DirAccess.make_dir_recursive_absolute(out_dir)
	load("res://scripts/meta/game_start_contract.gd").request_start(self, "campaign", "new")
	var flow: Node = load("res://scenes/meta/meta_layer_test.tscn").instantiate()
	root.add_child(flow)
	await _wait(1.0)
	flow.set("_current_meta_view", "homebase")
	var home: Node = flow.get_node("HomebaseScreen")
	home.call("request_operation", "navigate", {"mode": "base"})
	await _wait(1.5)
	var skip: Button = root.find_child("SkipButton", true, false) as Button
	if skip != null and skip.is_visible_in_tree():
		skip.pressed.emit()
	await _wait(1.0)
	flow.call("_show_star_map")
	await _wait(2.5)
	var screen: Control = flow.get("_star_map_screen") as Control
	if screen == null:
		print("NO_STAR_MAP")
		quit(1)
		return
	await _pair(screen, out_dir, "sternkarte")
	# Streifen „Treibstoff & Reichweite“ ueber den Schalter der Sternkarte.
	screen.set("_fuel_pinned", true)
	screen.call("_update_fuel_help")
	await _wait(1.5)
	await _pair(screen, out_dir, "treibstoff")
	quit(0)

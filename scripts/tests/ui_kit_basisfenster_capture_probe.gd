extends SceneTree
## Bildbeleg UI_BAUKASTEN_2026_12_06, Paket 1: Streifenfenster der Basis (Bauen, RRR-Service, Flugdeck, Leute & Material) je mit Kit (nachher)
## und gleich danach ohne Kit (vorher), gleicher Spielstand. Werkstatt hat ihren eigenen Beleg (ui_kit_vorher_nachher_capture_probe).
## Ohne --headless mit fester Aufloesung starten: --resolution 1920x1080 -- <ausgabeordner>
## Dateien: paket1_<fenster>_vorher.png / paket1_<fenster>_nachher.png
const WINDOWS: Array = [
	["bauen", "build", "BaseAction_build", ""],
	["rrr_service", "service", "OpenBaseServices", ""],
	["flugdeck", "mission", "", "mission"],
	["leute_material", "people", "", "personnel"],
]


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


func _run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var out_dir: String = args[0] if args.size() > 0 else OS.get_user_data_dir()
	DirAccess.make_dir_recursive_absolute(out_dir)
	load("res://scripts/meta/game_start_contract.gd").request_start(self, "campaign", "new")
	var flow: Node = load("res://scenes/meta/meta_layer_test.tscn").instantiate()
	root.add_child(flow)
	await _wait(1.0)
	flow.set("_current_meta_view", "homebase")
	var screen: Node = flow.get_node("HomebaseScreen")
	var presenter: Node = screen.get("_operations_presenter")
	screen.call("request_operation", "navigate", {"mode": "base"})
	await _wait(1.5)
	# Einfuehrungskarten der neuen Kampagne ueberspringen (sie liegen sonst ueber den Fenstern).
	var skip: Button = root.find_child("SkipButton", true, false) as Button
	if skip != null and skip.is_visible_in_tree():
		skip.pressed.emit()
	await _wait(1.0)
	var drawer: Control = presenter.get("_shell_drawer")
	for spec: Array in WINDOWS:
		var label: String = String(spec[0])
		if not String(spec[3]).is_empty():
			screen.call("request_operation", "navigate", {"mode": String(spec[3])})
		else:
			screen.call("request_operation", "navigate", {"mode": "base"})
			await _wait(0.6)
			var button: Button = presenter.find_child(String(spec[2]), true, false) as Button
			if button == null:
				print("MISSING ", spec[2])
				continue
			button.pressed.emit()
		await _wait(2.0)
		if String(drawer.call("current_id")) != String(spec[1]):
			print("NOT_OPEN ", label, " current=", drawer.call("current_id"))
			continue
		_save(out_dir.path_join("paket1_%s_nachher.png" % label))
		var panel: Control = drawer.call("panel")
		var close_button: Control = drawer.get("_close_button")
		UiKit.apply(panel, false)
		UiKit.remove_lamps(close_button.get_parent())
		await _wait(0.5)
		_save(out_dir.path_join("paket1_%s_vorher.png" % label))
		UiKit.apply(panel, true)
		UiKit.add_lamps(close_button.get_parent(), close_button, ["gruen", "ocker", "aus"])
	quit(0)

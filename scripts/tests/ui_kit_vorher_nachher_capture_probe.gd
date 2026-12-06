extends SceneTree
## Bildbeleg UI_BAUKASTEN_2026_12_06: Werkstatt der Heimatbasis einmal oeffnen, mit Panzerplatte-Kit aufnehmen (nachher),
## dann das Kit ablegen und denselben Stand ohne Kit aufnehmen (vorher). Gleicher Spielstand, gleiche Lage.
## Ohne --headless mit fester Aufloesung starten, z. B. --resolution 1920x1080.
## Argumente nach "--": <vorher.png> <nachher.png>
func _init() -> void:
	call_deferred("_run")


func _wait(seconds: float) -> void:
	var until: int = Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < until:
		await process_frame


func _save(path: String) -> void:
	var image: Image = root.get_viewport().get_texture().get_image()
	image.save_png(path)
	print("CAPTURED ", path, " ", image.get_size())


func _run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var before_path: String = args[0] if args.size() > 0 else "user://ui_kit_vorher.png"
	var after_path: String = args[1] if args.size() > 1 else "user://ui_kit_nachher.png"
	load("res://scripts/meta/game_start_contract.gd").request_start(self, "campaign", "new")
	var flow: Node = load("res://scenes/meta/meta_layer_test.tscn").instantiate()
	root.add_child(flow)
	await _wait(1.0)
	flow.set("_current_meta_view", "homebase")
	var screen: Node = flow.get_node("HomebaseScreen")
	var presenter: Node = screen.get("_operations_presenter")
	screen.call("request_operation", "navigate", {"mode": "base"})
	await _wait(1.5)
	# Einfuehrungskarten der neuen Kampagne ueberspringen (sie liegen sonst ueber der Werkstatt).
	var skip: Button = root.find_child("SkipButton", true, false) as Button
	if skip != null and skip.is_visible_in_tree():
		skip.pressed.emit()
	await _wait(1.0)
	(presenter.find_child("BaseAction_workshop", true, false) as Button).pressed.emit()
	await _wait(2.0)
	_save(after_path)
	var drawer: Control = presenter.get("_shell_drawer")
	var panel: Control = drawer.call("panel")
	var close_button: Control = drawer.get("_close_button")
	UiKit.apply(panel, false)
	UiKit.remove_lamps(close_button.get_parent())
	await _wait(0.5)
	_save(before_path)
	quit(0)

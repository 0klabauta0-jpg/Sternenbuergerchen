extends SceneTree
## Bildbeleg Figurenvorschau "Leute und Material" (Task docs/tasks/AUSRUESTUNG_FIGUR_VORSCHAU_2026_12_06.md).
## Neue Kampagne, Einfuehrung uebersprungen, Streifen ueber "Personal" offen, je Startfigur ein Bild.
## Start (ohne --headless): godot_console.exe --path . --resolution 1280x720 -s res://scripts/tests/personnel_preview_capture_probe.gd
## Umgebungsvariable SB_UI_OUT = Zielordner der PNG.

const FIGURES := {"campaign_leader": "anja_voss", "campaign_pilot": "tomas_ibarra"}


func _initialize() -> void:
	call_deferred("_run")


func _settle(frames: int) -> void:
	for i in frames:
		await process_frame


func _run() -> void:
	create_timer(120.0).timeout.connect(func() -> void:
		print("CAPTURE_TIMEOUT")
		quit(2))
	var out_dir := OS.get_environment("SB_UI_OUT").strip_edges()
	if out_dir.is_empty():
		out_dir = OS.get_user_data_dir()
	DirAccess.make_dir_recursive_absolute(out_dir)
	load("res://scripts/meta/game_start_contract.gd").request_start(self, "campaign", "new")
	var flow: Node = load("res://scenes/meta/meta_layer_test.tscn").instantiate()
	root.add_child(flow)
	await _settle(40)
	for node in root.find_children("*", "", true, false):
		var script: Script = node.get_script()
		if script != null and script.resource_path.ends_with("campaign_intro_cards.gd"):
			node.call("skip")
	var screen: Control = flow.get_node("HomebaseScreen")
	var presenter: Control = screen.get("_operations_presenter")
	screen.call("request_operation", "navigate", {"mode": "base"})
	await _settle(6)
	presenter.call("set_nav_collapsed", false)
	((presenter.get("_shell_rail") as Control).call("entry_button", "personnel") as Button).pressed.emit()
	await _settle(12)
	for unit_id: String in FIGURES:
		screen.call("request_operation", "focus_unit", {"unit_id": unit_id})
		await _settle(20)
		await create_timer(0.5, true, false, true).timeout
		await RenderingServer.frame_post_draw
		var path := "%s/ausruestung_%s_%d.png" % [out_dir, FIGURES[unit_id], root.size.x]
		var error := root.get_texture().get_image().save_png(path)
		print("CAPTURE ", path, " error=", error)
	flow.queue_free()
	await process_frame
	quit(0)

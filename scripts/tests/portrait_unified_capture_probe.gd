extends SceneTree
## Bildbeleg Porträts aus einem Guss (docs/tasks/PORTRAETS_EINHEITLICH_2026_12_06.md).
## 1) "Leute und Material" mit Anja Voss und Tomas Ibarra (neue Kampagne, Einfuehrung uebersprungen).
## 2) Polisa-Rekrutierung: zwei Angebotsrunden nebeneinander in einem Fenster.
## Start (ohne --headless): godot_console.exe --path . --resolution 1280x720 -s res://scripts/tests/portrait_unified_capture_probe.gd
## Umgebungsvariable SB_UI_OUT = Zielordner der PNG.

const FIGURES := {"campaign_leader": "anja_voss", "campaign_pilot": "tomas_ibarra"}
const RECRUITER := {"unit_id": "recruiter", "skill_values": {"leadership": 0.6}, "communication_values": {"speech_quality": 0.6}}


func _initialize() -> void:
	call_deferred("_run")


func _settle(frames: int) -> void:
	for i in frames:
		await process_frame


func _shot(path: String) -> void:
	await create_timer(0.5, true, false, true).timeout
	await RenderingServer.frame_post_draw
	var error := root.get_texture().get_image().save_png(path)
	print("CAPTURE ", path, " error=", error)


func _run() -> void:
	create_timer(150.0).timeout.connect(func() -> void:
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
		await _shot("%s/leute_material_%s_%d.png" % [out_dir, FIGURES[unit_id], root.size.x])
	flow.queue_free()
	await _settle(4)
	# Rekrutierung: Startkader belegt seine Porträts, wie im Spiel.
	var occupied := {}
	var config: Script = load("res://scripts/meta/campaign_start_configuration.gd")
	for unit: Dictionary in config.new().call("_initial_roster"):
		occupied[String(unit.get("portrait_id", ""))] = true
	var generator: Script = load("res://scripts/meta/polisa_recruit_offers.gd")
	var backdrop := ColorRect.new()
	backdrop.color = Color(0.07, 0.12, 0.14)
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(backdrop)
	var row := HBoxContainer.new()
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(row)
	var used := occupied.duplicate()
	for batch in ["kampagne-1", "kampagne-2"]:
		var offers: Array = generator.build_offers(batch, RECRUITER, used)
		var ids: Array = []
		for offer: Dictionary in offers:
			var portrait_id := String(Dictionary(offer.profile).get("portrait_id", ""))
			ids.append(portrait_id)
			used[portrait_id] = true
		print("OFFERS ", batch, " ", ids)
		var view: Control = load("res://scripts/ui/polisa_recruitment_view.gd").new()
		view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(view)
		view.call("show_offers", offers, 2000, 4, 2, true)
	await _settle(10)
	await _shot("%s/rekrutierung_%d.png" % [out_dir, root.size.x])
	quit(0)

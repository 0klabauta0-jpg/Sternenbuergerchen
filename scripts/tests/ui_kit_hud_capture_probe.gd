extends SceneTree
## Bildbeleg UI_BAUKASTEN_2026_12_06, Stufe Einsatz-HUD: Fireteam-Karten, Befehlsknoepfe und unteres Band.
## Gleicher Einsatzaufbau wie befehlsleiste_bild_probe (vier Leute, ft1 gewaehlt). Nimmt erst den aktuellen Stand auf
## (nachher, mit Kit falls aktiv), legt dann das HUD-Kit ab und nimmt denselben Stand ohne Kit auf (vorher).
## Aufruf (nicht headless): godot --path . --resolution 1920x1080 -s res://scripts/tests/ui_kit_hud_capture_probe.gd -- <vorher.png> <nachher.png>
func _init() -> void:
	call_deferred("_run")


func _frames(count: int) -> void:
	for _i in count:
		await process_frame
	await RenderingServer.frame_post_draw


func _save(path: String) -> void:
	var image: Image = root.get_texture().get_image()
	image.save_png(path)
	print("CAPTURED ", path, " ", image.get_size())


func _run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var before_path: String = args[0] if args.size() > 0 else "user://ui_kit_hud_vorher.png"
	var after_path: String = args[1] if args.size() > 1 else "user://ui_kit_hud_nachher.png"
	root.content_scale_size = Vector2i.ZERO
	root.size = Vector2i(1920, 1080)
	var mission: Node = load("res://scenes/tests/mission_reactivity_test.tscn").instantiate()
	var setup: Node = mission.get_node("MissionSetup")
	setup.set("defer_friendly_runtime_activation", false)
	setup.set("selected_team_unit_ids", PackedStringArray(["unit_alpha", "unit_bravo", "unit_charlie", "unit_delta"]))
	setup.set("selected_team_fireteam_ids", PackedStringArray(["ft1", "ft1", "ft2", "ft3"]))
	root.add_child(mission)
	await _frames(24)
	var controller: Node = mission.get_node("TacticalController")
	controller.call("_set_selected_fireteams", PackedStringArray(["ft1"]), false)
	controller.call("_update_ui")
	await _frames(12)
	_save(after_path)
	var hud_kit: GDScript = load("res://scripts/ui/kit/ui_kit_hud.gd") if ResourceLoader.exists("res://scripts/ui/kit/ui_kit_hud.gd") else null
	if hud_kit != null:
		hud_kit.call("set_enabled", controller, false)
		controller.call("_update_ui")
		await _frames(12)
	_save(before_path)
	quit(0)

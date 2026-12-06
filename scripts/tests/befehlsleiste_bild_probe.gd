extends SceneTree
## Bildbeleg Befehlsleiste im Einsatz: ganzes Band plus echte Hover-Tooltips einzelner Knöpfe.
## Aufruf (nicht headless): godot --path . --resolution 1920x1080 -s res://scripts/tests/befehlsleiste_bild_probe.gd -- <ausgabeordner> <praefix>

const BASE := "TacticalUI/BottomDock/BottomMargin/BottomRow/"
const GRID := BASE + "CommandPanel/CommandMargin/CommandScroll/CommandVBox/CommandGrid/"
const STANCE := BASE + "FireteamPanel/FireteamMargin/FireteamVBox/FireteamBodyRow/FireteamInfoScroll/FireteamInfoVBox/TacticalStancePanel/MarginContainer/VBoxContainer/HBoxContainer/"
const HOVER: Array = [
	["bewegen", GRID + "MoveButton"],
	["halten", GRID + "HoldButton"],
	["ziel", GRID + "TargetButton"],
	["ordnen", GRID + "SortCommandMatrixButton"],
	["feuer", BASE + "FireteamPanel/A5FireRuleSelector"],
	["feuer_frei", GRID + "FireRuleFreeButton"],
	["haltung", STANCE + "AggressiveButton"],
	["aufsitzen", BASE + "FireteamPanel/A5TeamBoard"],
]


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out_dir: String = args[0] if args.size() > 0 else OS.get_user_data_dir()
	var prefix: String = args[1] if args.size() > 1 else "bild"
	DirAccess.make_dir_recursive_absolute(out_dir)
	root.content_scale_size = Vector2i.ZERO
	root.size = Vector2i(1920, 1080)
	var mission: Node = load("res://scenes/tests/mission_reactivity_test.tscn").instantiate()
	var setup: Node = mission.get_node("MissionSetup")
	setup.set("defer_friendly_runtime_activation", false)
	setup.set("selected_team_unit_ids", PackedStringArray(["unit_alpha", "unit_bravo", "unit_charlie", "unit_delta"]))
	setup.set("selected_team_fireteam_ids", PackedStringArray(["ft1", "ft1", "ft2", "ft3"]))
	root.add_child(mission)
	for _i in range(24):
		await process_frame
	var controller: Node = mission.get_node("TacticalController")
	controller.call("_set_selected_fireteams", PackedStringArray(["ft1"]), false)
	controller.call("_update_ui")
	for _i in range(12):
		await process_frame
	await RenderingServer.frame_post_draw
	var full := root.get_texture().get_image()
	full.save_png(out_dir.path_join("%s_ganz.png" % prefix))
	var band := full.get_region(Rect2i(0, 1080 - 300, 1320, 300))
	band.save_png(out_dir.path_join("%s_band.png" % prefix))
	var lines: PackedStringArray = []
	for spec in HOVER:
		var control := mission.get_node_or_null(String(spec[1])) as Control
		if control == null or not control.is_visible_in_tree():
			lines.append("%s\t(nicht sichtbar)" % spec[0])
			continue
		lines.append("%s\t%s" % [spec[0], control.tooltip_text.replace("\n", " ⏎ ")])
		var center := control.get_global_rect().get_center()
		for step in range(3):
			var motion := InputEventMouseMotion.new()
			motion.position = center + Vector2(step, 0)
			motion.global_position = motion.position
			root.push_input(motion)
			await process_frame
		await create_timer(1.2).timeout
		await RenderingServer.frame_post_draw
		var shot := root.get_texture().get_image()
		# Ausschnitt um Knopf und das echte Tooltip-Fenster, damit der Ausschnitt nie selbst etwas abschneidet.
		var tip := find_tooltip_rect(root, control)
		var area := Rect2i(control.get_global_rect().grow(24.0))
		if tip.has_area():
			area = area.merge(Rect2i(tip.grow(24.0)))
			var screen := Rect2(Vector2.ZERO, Vector2(root.size))
			lines.append("%s_tooltip_rect	%s	im_bild=%s" % [spec[0], str(tip), str(screen.encloses(tip))])
		else:
			lines.append("%s_tooltip_rect	(kein Tooltip gefunden)" % spec[0])
		area = area.intersection(Rect2i(Vector2i.ZERO, root.size))
		shot.get_region(area).save_png(out_dir.path_join("%s_tip_%s.png" % [prefix, spec[0]]))
		var away := InputEventMouseMotion.new()
		away.position = Vector2(960, 200)
		away.global_position = away.position
		root.push_input(away)
		for _i in range(6):
			await process_frame
	var f := FileAccess.open(out_dir.path_join("%s_tooltips.txt" % prefix), FileAccess.WRITE)
	f.store_string("\n".join(lines) + "\n")
	f.close()
	print("BEFEHLSLEISTE_BILD_OK ", out_dir)
	quit(0)


## Sichtbares Tooltip-Fenster (eingebettetes Popup). Godot hängt es intern an den Knopf; leeres Rechteck sonst.
static func find_tooltip_rect(window: Window, owner_control: Control = null) -> Rect2:
	var candidates: Array[Node] = window.get_children(true)
	if owner_control != null:
		candidates = owner_control.get_children(true) + candidates
	for child in candidates:
		var popup := child as PopupPanel
		if popup != null and popup.visible:
			return Rect2(Vector2(popup.position), Vector2(popup.size))
	return Rect2()

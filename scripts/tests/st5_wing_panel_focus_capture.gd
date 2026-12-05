extends SceneTree
## ST5 Bildbeleg (nicht headless): Schiffsgruppen-Panel mit fokussierter Schiffskarte.
## Aufruf: <godot> --path . --rendering-method forward_plus --rendering-driver vulkan --resolution 1280x720 -s res://scripts/tests/st5_wing_panel_focus_capture.gd -- <ziel.png>
## Besitzer ist ein echter SpaceWingState. Gewaehlt (gelb) ist Bravo, fokussiert (Teal-Kontur) ist Alpha.
const PANEL = preload("res://scripts/ui/space_wing_panel.gd")
const WING_STATE = preload("res://scripts/core/space_wing_state.gd")
const PILOTS := {"a": "p1", "b": "p2", "c": "p3"}
var state: RefCounted

func _initialize() -> void: call_deferred("_run")

func _context() -> Dictionary:
	return {"actor_id": "singleplayer", "authorized": true, "phase": "grounded", "craft_pilots": PILOTS.duplicate(), "owned_crafts": PILOTS.keys(), "flying_crafts": []}

func _seed(operation: String, data: Dictionary) -> void:
	var revision := int(state.get_snapshot().revision)
	state.apply_command({"contract_category": "space_combat", "operation": operation, "payload": data, "request_id": "seed-%d" % revision, "expected_revision": revision}, _context())

func _snapshot() -> Dictionary:
	return {"crafts": [{"craft_id": "a", "display_name": "Alpha"}, {"craft_id": "b", "display_name": "Bravo"}, {"craft_id": "c", "display_name": "Charlie"}], "space_wings": state.get_snapshot()}

func _run() -> void:
	var target := "user://st5_wing_panel_focus.png"
	var args := OS.get_cmdline_user_args()
	if not args.is_empty(): target = args[0]
	state = WING_STATE.new()
	_seed("wing_create", {"wing_id": "w1"}); _seed("wing_assign", {"wing_id": "w1", "craft_id": "a"}); _seed("wing_assign", {"wing_id": "w1", "craft_id": "b"}); _seed("wing_rename", {"wing_id": "w1", "name": "Erste"})
	_seed("wing_create", {"wing_id": "w2"}); _seed("wing_assign", {"wing_id": "w2", "craft_id": "c"}); _seed("wing_rename", {"wing_id": "w2", "name": "Zweite"})
	var backdrop := Panel.new()
	backdrop.theme = TacticalUITheme.get_theme()
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(backdrop)
	var panel: Control = PANEL.new()
	backdrop.add_child(panel)
	panel.position = Vector2(40, 30)
	panel.size = Vector2(460, 660)
	panel.configure(_snapshot, func(_op, payload): return state.apply_command(payload.command, _context()))
	panel.call("select_for_craft", "b")
	for i in 3: await process_frame
	(panel.find_child("ShipCard_a", true, false) as Control).grab_focus()
	for i in 10: await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var error := image.save_png(target)
	print("ST5_CAPTURE focus=%s size=%s save=%d path=%s" % [str(root.gui_get_focus_owner().name if root.gui_get_focus_owner() != null else "<keiner>"), str(image.get_size()), error, target])
	quit(0 if error == OK else 1)

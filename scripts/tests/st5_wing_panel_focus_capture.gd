extends SceneTree
## ST5 Bildbelege (nicht headless): Schiffsgruppen-Panel.
## Aufruf: <godot> --path . --rendering-method forward_plus --rendering-driver vulkan --resolution 1280x720 -s res://scripts/tests/st5_wing_panel_focus_capture.gd -- <ziel.png> [zustaende|om|abgelehnt]
## Besitzer ist ein echter SpaceWingState.
## zustaende: links drei Panels nebeneinander: nur fokussiert (Alpha), nur gewaehlt (Bravo), beides (Alpha gewaehlt und fokussiert).
##            Fokus = abgesetzter Amber-Ring, Auswahl = hellere Flaeche mit breiter Amber-Kante links.
## om:        reiche Schiffskarten (OM-Karte), Bravo gewaehlt, Alpha fokussiert.
## abgelehnt: Charlie fliegt; "Aus der Gruppe nehmen" wird abgelehnt, die Rueckmeldung steht bei "Gewaehltes Schiff".
const PANEL = preload("res://scripts/ui/space_wing_panel.gd")
const WING_STATE = preload("res://scripts/core/space_wing_state.gd")
const PILOTS := {"a": "p1", "b": "p2", "c": "p3"}
var state: RefCounted
var flying: Array = []

func _initialize() -> void: call_deferred("_run")

func _context() -> Dictionary:
	return {"actor_id": "singleplayer", "authorized": true, "phase": "grounded", "craft_pilots": PILOTS.duplicate(), "owned_crafts": PILOTS.keys(), "flying_crafts": flying.duplicate()}

func _seed(operation: String, data: Dictionary) -> void:
	var revision := int(state.get_snapshot().revision)
	state.apply_command({"contract_category": "space_combat", "operation": operation, "payload": data, "request_id": "seed-%d" % revision, "expected_revision": revision}, _context())

func _snapshot() -> Dictionary:
	return {"crafts": [{"craft_id": "a", "display_name": "Alpha", "craft_type": "dropship"}, {"craft_id": "b", "display_name": "Bravo", "craft_type": "fighter"}, {"craft_id": "c", "display_name": "Charlie", "craft_type": "fighter"}],
		"space_wings": state.get_snapshot(), "supply": {"fuel_capacity": 100.0, "fuel_by_craft_id": {"a": 80.0, "b": 55.0, "c": 30.0}}}

func _panel(parent: Control, at: Vector2, width: float, rich: bool) -> Control:
	var panel: Control = PANEL.new()
	parent.add_child(panel)
	panel.position = at
	panel.size = Vector2(width, 660)
	if rich: panel.call("set_rich_cards", true)
	panel.configure(_snapshot, func(_op, payload): return state.apply_command(payload.command, _context()))
	return panel

func _caption(parent: Control, text: String, at: Vector2) -> void:
	var label := Label.new()
	label.text = text
	label.position = at
	label.add_theme_font_size_override("font_size", 16)
	parent.add_child(label)

func _run() -> void:
	var target := "user://st5_wing_panel.png"
	var mode := "zustaende"
	var args := OS.get_cmdline_user_args()
	if args.size() > 0: target = args[0]
	if args.size() > 1: mode = args[1]
	state = WING_STATE.new()
	_seed("wing_create", {"wing_id": "w1"}); _seed("wing_assign", {"wing_id": "w1", "craft_id": "a"}); _seed("wing_assign", {"wing_id": "w1", "craft_id": "b"}); _seed("wing_rename", {"wing_id": "w1", "name": "Erste"})
	_seed("wing_create", {"wing_id": "w2"}); _seed("wing_assign", {"wing_id": "w2", "craft_id": "c"}); _seed("wing_rename", {"wing_id": "w2", "name": "Zweite"})
	var backdrop := Panel.new()
	backdrop.theme = TacticalUITheme.get_theme()
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(backdrop)
	var focus_card: Control = null
	match mode:
		"zustaende":
			var only_focus := _panel(backdrop, Vector2(30, 40), 390, false)
			_caption(backdrop, "Nur fokussiert (Alpha)", Vector2(30, 8))
			var only_chosen := _panel(backdrop, Vector2(445, 40), 390, false)
			_caption(backdrop, "Nur gewählt (Bravo)", Vector2(445, 8))
			only_chosen.call("select_for_craft", "b")
			var both := _panel(backdrop, Vector2(860, 40), 390, false)
			_caption(backdrop, "Gewählt und fokussiert (Alpha)", Vector2(860, 8))
			both.call("select_for_craft", "a")
			# Ein Viewport hat nur einen Tastaturfokus: im ersten und dritten Panel wird der Ring nachgezeichnet,
			# indem jeweils die Karte fokussiert und das Bild erst danach zusammengesetzt wird (zwei Aufnahmen).
			for i in 3: await process_frame
			(only_focus.find_child("ShipCard_a", true, false) as Control).grab_focus()
			for i in 6: await process_frame
			await RenderingServer.frame_post_draw
			var first := root.get_texture().get_image()
			(both.find_child("ShipCard_a", true, false) as Control).grab_focus()
			for i in 6: await process_frame
			await RenderingServer.frame_post_draw
			var second := root.get_texture().get_image()
			# Panel 1 und 2 aus der ersten Aufnahme, das rechte Panel (ab logisch x=850) aus der zweiten.
			# Das Projekt skaliert die logische Flaeche ins Fenster; die Grenze deshalb in Bildpunkte umrechnen.
			var scale := float(first.get_width()) / root.get_visible_rect().size.x
			var split := int(850.0 * scale)
			first.blit_rect(second, Rect2i(split, 0, first.get_width() - split, first.get_height()), Vector2i(split, 0))
			var error := first.save_png(target)
			print("ST5_CAPTURE mode=%s size=%s save=%d path=%s" % [mode, str(first.get_size()), error, target])
			quit(0 if error == OK else 1)
			return
		"om":
			var rich := _panel(backdrop, Vector2(30, 30), 380, true)
			rich.call("select_for_craft", "b")
			for i in 3: await process_frame
			focus_card = rich.find_child("ShipCard_a", true, false) as Control
		"abgelehnt":
			var panel := _panel(backdrop, Vector2(30, 30), 460, false)
			panel.call("select_for_craft", "c")
			flying = ["c"]
			for i in 3: await process_frame
			var remove := panel.find_child("WingRemoveShip", true, false) as Button
			remove.grab_focus()
			remove.pressed.emit()
			focus_card = remove
	if focus_card != null: focus_card.grab_focus()
	for i in 10: await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var save_error := image.save_png(target)
	var owner := root.gui_get_focus_owner()
	print("ST5_CAPTURE mode=%s focus=%s size=%s save=%d path=%s" % [mode, str(owner.name) if owner != null else "<keiner>", str(image.get_size()), save_error, target])
	quit(0 if save_error == OK else 1)

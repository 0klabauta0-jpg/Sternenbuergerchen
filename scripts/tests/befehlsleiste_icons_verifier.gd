extends SceneTree
## Befehlsleiste Teil 3 (06.12.2026): Icon-Satz eingebaut. Befehlskacheln zeigen ihr gerendertes Icon ohne Wort,
## die Knopfreihen Feuer und Haltung ihr Strichzeichen ohne Wort; der Name steht im Tooltip und als Metadatum.
## Gesperrte Kacheln werden per modulate TEXT_DISABLED gedaempft. Das Icon liegt in der Kachel und unter der Tastenkappe.

const ICONS := preload("res://scripts/ui/command_icon_set.gd")
const LAYOUT := preload("res://scripts/ui/mission_a5_hud_layout.gd")
const BASE := "TacticalUI/BottomDock/BottomMargin/BottomRow/"
const GRID := BASE + "CommandPanel/CommandMargin/CommandScroll/CommandVBox/CommandGrid/"
const STANCE := BASE + "FireteamPanel/FireteamMargin/FireteamVBox/FireteamBodyRow/FireteamInfoScroll/FireteamInfoVBox/TacticalStancePanel/MarginContainer/VBoxContainer/HBoxContainer/"
const STANCE_LABELS := {"Cautious": "Vorsichtig", "Normal": "Normal", "Aggressive": "Aggressiv"}

var _passed := 0
var _failed := 0
var _mission: Node
var _controller: Node


func _check(ok: bool, text: String) -> void:
	if ok:
		_passed += 1
		print("PASS: ", text)
	else:
		_failed += 1
		print("FAIL: ", text)


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	# Bestand: alle Kachel-Icons und Reihenzeichen sind als Datei vorhanden.
	var missing: PackedStringArray = []
	for name in LAYOUT.RENDER_ICON_IDS:
		if ICONS.get_icon(String(LAYOUT.RENDER_ICON_IDS[name])) == null:
			missing.append(String(LAYOUT.RENDER_ICON_IDS[name]))
	_check(missing.is_empty(), "jede Befehlskachel hat ihr gerendertes Icon (fehlend: %s)" % ", ".join(missing))
	var missing_png_import: PackedStringArray = []
	for id in ICONS.all_ids():
		var path := ICONS.DIR + id + ".png"
		if not FileAccess.file_exists(path):
			missing_png_import.append(id + " (png)")
		elif not FileAccess.file_exists(path + ".import"):
			missing_png_import.append(id + " (.import)")
	_check(missing_png_import.is_empty(), "alle %d gerenderten Icons liegen mit .import vor (fehlend: %s)" % [ICONS.all_ids().size(), ", ".join(missing_png_import)])
	var icon := ICONS.get_icon("bewegen")
	_check(icon != null and icon.get_width() == 128 and icon.get_height() == 128, "gerenderte Icons haben 128 px (%s)" % (str(icon.get_size()) if icon != null else "fehlt"))
	for size in [Vector2i(1920, 1080), Vector2i(1280, 720)]:
		await _run_size(size)
	print("=== RESULTS: %d passed, %d failed ===" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _refresh() -> void:
	_controller.call("_update_ui")
	for _i in range(6):
		await process_frame


func _run_size(size: Vector2i) -> void:
	var tag := "%dx%d" % [size.x, size.y]
	root.size = size
	_mission = load("res://scenes/tests/mission_reactivity_test.tscn").instantiate()
	var setup: Node = _mission.get_node("MissionSetup")
	setup.set("defer_friendly_runtime_activation", false)
	setup.set("selected_team_unit_ids", PackedStringArray(["unit_alpha", "unit_bravo", "unit_charlie", "unit_delta"]))
	setup.set("selected_team_fireteam_ids", PackedStringArray(["ft1", "ft1", "ft2", "ft3"]))
	root.add_child(_mission)
	for _i in range(24):
		await process_frame
	_controller = _mission.get_node("TacticalController")
	_controller.call("_set_selected_fireteams", PackedStringArray(["ft1"]), false)
	await _refresh()

	# Befehlskacheln.
	var tile_notes: PackedStringArray = []
	var seen := 0
	for name in LAYOUT.RENDER_ICON_IDS:
		var button := _mission.get_node_or_null(GRID + String(name)) as Button
		if button == null or not button.is_visible_in_tree():
			continue
		seen += 1
		var image := button.get_node_or_null("A5TileIcon") as TextureRect
		var label := String(LAYOUT.LABELS[name])
		var expected := ICONS.get_icon(String(LAYOUT.RENDER_ICON_IDS[name]))
		var problems: PackedStringArray = []
		if button.text != "":
			problems.append("Wort '%s'" % button.text)
		if image == null or image.texture != expected or not bool(image.get_meta("a5_rendered_icon", false)):
			problems.append("Icon")
		if String(button.get_meta("a5_player_label", "")) != label:
			problems.append("Name-Metadatum")
		if not button.tooltip_text.contains(label):
			problems.append("Tooltip ohne Namen")
		if image != null:
			var inside := Rect2(Vector2.ZERO, button.size)
			var rect := Rect2(image.position, image.size)
			if not inside.encloses(rect) or rect.size.x < 28.0:
				problems.append("Lage %s in %s" % [str(rect), str(button.size)])
			var cap := button.get_node_or_null("A5KeyCap") as Control
			if cap != null and cap.visible and Rect2(cap.position, cap.size).intersects(rect):
				problems.append("unter Tastenkappe %s" % str(Rect2(cap.position, cap.size)))
			var tint: Color = image.modulate
			var want: Color = UiTokens.TEXT_DISABLED if button.disabled else Color.WHITE
			if not tint.is_equal_approx(want):
				problems.append("Farbe %s (gesperrt=%s)" % [str(tint), str(button.disabled)])
		if not problems.is_empty():
			tile_notes.append("%s: %s" % [name, ", ".join(problems)])
	_check(seen >= 6, "%s: mindestens sechs Befehlskacheln sichtbar (%d)" % [tag, seen])
	_check(tile_notes.is_empty(), "%s: Kacheln zeigen gerendertes Icon ohne Wort, Name im Tooltip, Icon frei von der Tastenkappe, gesperrt gedaempft (%s)" % [tag, "; ".join(tile_notes)])

	# Knopfreihen.
	var row_notes: PackedStringArray = []
	var rows := 0
	for name in LAYOUT.RULE_ICON_IDS:
		rows += 1
		row_notes.append_array(_row_problems(_mission.get_node_or_null(GRID + String(name)) as Button, String(LAYOUT.RULE_ICON_IDS[name]), String(LAYOUT.RULE_LABELS[name])))
	for name in LAYOUT.STANCE_ICON_IDS:
		rows += 1
		row_notes.append_array(_row_problems(_mission.get_node_or_null(STANCE + "%sButton" % name) as Button, String(LAYOUT.STANCE_ICON_IDS[name]), String(STANCE_LABELS[name])))
	_check(rows == 7 and row_notes.is_empty(), "%s: Feuer- und Haltungsknöpfe zeigen ihr Zeichen ohne Wort, Name im Tooltip (%s)" % [tag, "; ".join(row_notes)])
	var free := _mission.get_node_or_null(GRID + "FireRuleFreeButton") as Button
	_check(free != null and free.tooltip_text.begins_with("Feuer frei\n"), "%s: Tooltip nennt den Namen zuerst (%s)" % [tag, free.tooltip_text.replace("\n", " ⏎ ") if free != null else "fehlt"])
	_mission.queue_free()
	for _i in range(4):
		await process_frame


func _row_problems(button: Button, icon_id: String, label: String) -> PackedStringArray:
	var problems: PackedStringArray = []
	if button == null:
		problems.append("%s fehlt" % label)
		return problems
	if button.text != "":
		problems.append("%s: Wort '%s'" % [label, button.text])
	if button.icon == null or button.icon != UiShellIcons.get_icon(icon_id):
		problems.append("%s: Zeichen %s" % [label, icon_id])
	if button.get_theme_constant("icon_max_width") != LAYOUT.PARAM_ICON:
		problems.append("%s: Zeichengroesse %d" % [label, button.get_theme_constant("icon_max_width")])
	# Ohne Wort traegt der Tooltip den Namen: erste Zeile nicht leer, nennt das Kurzwort, und das Metadatum ist genau diese Zeile.
	var first_line := button.tooltip_text.get_slice("\n", 0).strip_edges()
	var short := label.trim_suffix(".").to_lower()
	if first_line.is_empty() or not first_line.to_lower().contains(short.left(6)):
		problems.append("%s: Tooltip ohne Namen ('%s')" % [label, button.tooltip_text.left(40)])
	if String(button.get_meta("a5_player_label", "")) != first_line:
		problems.append("%s: Name-Metadatum '%s'" % [label, String(button.get_meta("a5_player_label", ""))])
	return problems

extends SceneTree
## Icon-Tafel UI-Runde 0 (nur Beobachtung): alle Bedienzeichen des Projekts in 20 px auf dunklem Grund (#0c2630), mit Namen darunter,
## gruppiert nach Quelle, dazu eine Zeile mit den Schriftzeichen, die heute als Icon benutzt werden (in der Projektschrift).
## Start (Fenster): godot.exe --path . -s res://scripts/tests/ui_icon_tafel_probe.gd   (APPDATA umbiegen)
## SB_UI_OUT = Zielordner (Vorgabe C:/dev/SternenBuergerchen-builds/oberflaeche-2026-11-29/runde_0). Schreibt icons_20px.png.
const THEME = preload("res://scripts/ui/tactical_ui_theme.gd")
const NAV = preload("res://scripts/ui/homebase_navigation_icons.gd")
const NATIVE = preload("res://scripts/ui/native_ui_icons.gd")
const EQUIP = preload("res://scripts/ui/menu_equipment_icons.gd")
const EDITOR_ICONS = preload("res://scripts/ui/editor_tool_icons.gd")
const FEEDBACK = preload("res://scripts/terrain/unit_feedback_icons.gd")
const TOOLTIP_HELPER = preload("res://scripts/ui/components/ui_tooltip_icon_helper.gd")
const DEFAULT_OUT := "C:/dev/SternenBuergerchen-builds/oberflaeche-2026-11-29/runde_0"
const ICON_PX := 20
const BG := Color("0c2630")
const GLYPHS := ["▸", "▾", "✓", "✕", "×", "◆", "◇", "◈", "⌂", "★", "○", "●", "➜", "⋯", "•"]
var _missing_icons: Array[String] = []
var _missing_glyphs: Array[String] = []

func _init() -> void:
	call_deferred("_run")

func _groups() -> Array:
	var groups: Array = []
	var nav_ids: Array = []
	nav_ids.append_array(NAV.REGIONS.keys()); nav_ids.append_array(NAV.SVG_BODIES.keys()); nav_ids.append_array(NAV.SVG_BODIES_NAV.keys()); nav_ids.append("jobs")
	groups.append({"title": "homebase_navigation_icons.gd", "icons": _from(nav_ids, func(id): return NAV.get_icon(id))})
	var native_ids: Array = []
	native_ids.append_array(NATIVE.ITEMS.keys()); native_ids.append_array(NATIVE.ORDER_GLYPHS.keys())
	groups.append({"title": "native_ui_icons.gd (nav_* ohne Aufrufer)", "icons": _from(native_ids, func(id): return NATIVE.get_icon(id))})
	var equip_ids: Array = EQUIP.CELLS.keys()
	groups.append({"title": "menu_equipment_icons.gd", "icons": _from(equip_ids, func(id): return EQUIP.get_icon(id))})
	groups.append({"title": "editor_tool_icons.gd", "icons": _from(EDITOR_ICONS.SVG_BODIES.keys(), func(id): return EDITOR_ICONS.get_icon(id))})
	var feedback_ids: Array = ["wounded", "down", "bleedout", "respawn", "shot", "contact", "move", "defend", "take"]
	groups.append({"title": "terrain/unit_feedback_icons.gd (Weltmarker, 64 px Plakette)", "icons": _from(feedback_ids, func(id): return FEEDBACK.get_icon(id))})
	var smart: Array = [["inspect", load("res://Assets/curated/smart_mobile_icons/inspect.svg")], ["orbit_map", load("res://Assets/curated/smart_mobile_icons/orbit_map.svg")]]
	groups.append({"title": "smart_mobile_icons (SVG-Dateien)", "icons": _pairs(smart)})
	var kenney: Array = [["target_marker", load("res://Assets/curated/kenney/tactical_icons/target_marker.png")]]
	groups.append({"title": "Kenney tactical_icons (im HUD benutzt)", "icons": _pairs(kenney)})
	var unused: Array = []
	for id in ["dice_sword_attack", "move_prompt", "pointer_triangle", "sword_attack"]:
		unused.append([id + " (ungenutzt)", load("res://Assets/curated/kenney/tactical_icons/%s.png" % id)])
	groups.append({"title": "Kenney tactical_icons (nicht benutzt, zum Vergleich)", "icons": _pairs(unused)})
	return groups

func _from(ids: Array, getter: Callable) -> Array:
	var result: Array = []
	for id in ids:
		result.append([String(id), getter.call(String(id))])
	return _pairs(result)

func _pairs(pairs: Array) -> Array:
	for pair in pairs:
		if pair[1] == null: _missing_icons.append(String(pair[0]))
	return pairs

func _cell(texture: Texture2D, label_text: String, font_size: int = 11) -> Control:
	var cell := VBoxContainer.new()
	cell.add_theme_constant_override("separation", 3)
	cell.custom_minimum_size.x = 84
	var picture := TextureRect.new()
	picture.custom_minimum_size = Vector2(ICON_PX, ICON_PX)
	picture.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.texture = texture
	if texture == null:
		var hole := ColorRect.new()
		hole.color = Color(0.8, 0.2, 0.2)
		hole.custom_minimum_size = Vector2(ICON_PX, ICON_PX)
		hole.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		cell.add_child(hole)
	else:
		cell.add_child(picture)
	var label := Label.new()
	label.text = label_text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", Color("b9d3d6"))
	label.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	cell.add_child(label)
	return cell

func _heading(text_value: String) -> Label:
	var label := Label.new()
	label.text = text_value
	label.add_theme_font_size_override("font_size", 15)
	label.add_theme_color_override("font_color", Color("edbb6c"))
	return label

func _run() -> void:
	var out_dir := OS.get_environment("SB_UI_OUT").replace("\\", "/")
	if out_dir.is_empty(): out_dir = DEFAULT_OUT
	DirAccess.make_dir_recursive_absolute(out_dir)
	root.mode = Window.MODE_WINDOWED
	root.borderless = true
	root.position = Vector2i(0, 0)
	root.size = Vector2i(1920, 1080)
	var back := ColorRect.new()
	back.color = BG
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(back)
	var margin := MarginContainer.new()
	margin.position = Vector2.ZERO
	margin.size = Vector2(1920, 10)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 16)
	root.add_child(margin)
	margin.theme = THEME.get_theme()
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	margin.add_child(column)
	var title := _heading("Icon-Tafel Runde 0 · %d px auf #0c2630 · Stand %s" % [ICON_PX, Time.get_date_string_from_system()])
	column.add_child(title)
	for group: Dictionary in _groups():
		column.add_child(_heading("%s · %d" % [group.title, Array(group.icons).size()]))
		var flow := HFlowContainer.new()
		flow.add_theme_constant_override("h_separation", 6)
		flow.add_theme_constant_override("v_separation", 8)
		column.add_child(flow)
		for pair in Array(group.icons):
			var texture: Texture2D = pair[1]
			flow.add_child(_cell(texture, String(pair[0])))
	column.add_child(_heading("Schriftzeichen als Icon (Projektschrift, Schriftgröße %d)" % ICON_PX))
	var glyph_flow := HFlowContainer.new()
	glyph_flow.add_theme_constant_override("h_separation", 6)
	column.add_child(glyph_flow)
	var probe_label := Label.new()
	probe_label.theme = THEME.get_theme()
	probe_label.add_theme_font_size_override("font_size", ICON_PX)
	root.add_child(probe_label)
	var font: Font = probe_label.get_theme_font("font")
	for glyph: String in GLYPHS:
		var cell := VBoxContainer.new()
		cell.custom_minimum_size.x = 84
		var big := Label.new()
		big.text = glyph
		big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		big.add_theme_font_size_override("font_size", ICON_PX)
		big.add_theme_color_override("font_color", Color("f4f2e9"))
		cell.add_child(big)
		var has_char: bool = font != null and font.has_char(glyph.unicode_at(0))
		if not has_char: _missing_glyphs.append(glyph)
		var small := Label.new()
		small.text = "U+%04X%s" % [glyph.unicode_at(0), "" if has_char else " fehlt" ]
		small.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		small.add_theme_font_size_override("font_size", 11)
		small.add_theme_color_override("font_color", Color("b9d3d6") if has_char else Color("ff7a6a"))
		cell.add_child(small)
		glyph_flow.add_child(cell)
	probe_label.queue_free()
	for i in 15: await process_frame
	await create_timer(0.4, true, false, true).timeout
	await RenderingServer.frame_post_draw
	var used_height := int(ceil(margin.get_combined_minimum_size().y)) + 8
	var image: Image = root.get_texture().get_image()
	var ok := image != null and not image.is_empty() and used_height <= image.get_height()
	if image != null and not image.is_empty():
		var cropped := image.get_region(Rect2i(0, 0, image.get_width(), mini(used_height, image.get_height())))
		cropped.save_png(out_dir + "/icons_20px.png")
		print("UI_ICONS saved %dx%d used_height=%d" % [cropped.get_width(), cropped.get_height(), used_height])
	print("UI_ICONS ok=%s missing_icons=%s missing_glyphs=%s font=%s" % [ok, str(_missing_icons), str(_missing_glyphs), font.get_font_name() if font != null else "-"])
	quit(0 if ok else 1)

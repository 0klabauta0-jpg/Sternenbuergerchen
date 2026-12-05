extends SceneTree
## Hauptmenue lesbar und Gefecht-Feld als ruhige Tafel (Nutzerrueckmeldung 05.12.2026). Kopflos, unter 60 s.
## Kontrast: Jede Menueschrift links gegen das echte Hintergrundbild jeder Rotationsstufe, gerechnet wie im Spiel
## (Bild "keep aspect covered" auf 1920x1080, dann Abdunkler, dann linker Verlauf). Massgeblich ist das 95. Perzentil
## der Hintergrundhelligkeit unter dem Text, Ziel mindestens 4,5:1.
## Task: docs/tasks/HAUPTMENUE_LESBARKEIT_GEFECHT_FELD_2026_12_05.md
const MENU_SCRIPT = preload("res://scripts/ui/main_menu_screen.gd")
const CATALOG = preload("res://scripts/assets/background_image_catalog.gd")
const TOKENS = preload("res://scripts/ui/ui_tokens.gd")
const SCREEN := Vector2(1920.0, 1080.0)
const MIN_CONTRAST := 4.5
## Im Bild "Vor dem Aufbruch" beginnt das Gesicht bei etwa x 1230 (1920er Flaeche); die Tafel bleibt links davon.
const FACE_LEFT := 1230.0

class MenuProbe:
	extends "res://scripts/ui/main_menu_screen.gd"
	func _change_scene(_path: String) -> void:
		pass

var passed := 0
var failed := 0


func _init() -> void:
	call_deferred("_run")


func check(ok: bool, label: String) -> void:
	if ok:
		passed += 1
		print("PASS: " + label)
	else:
		failed += 1
		print("FAIL: " + label)


func _run() -> void:
	var started := Time.get_ticks_msec()
	var menu = load("res://scenes/ui/main_menu.tscn").instantiate()
	menu.set_script(MenuProbe)
	root.add_child(menu)
	await process_frame
	menu.get_node("MenuRail/MenuMargin/MenuVBox/MenuButtons/SingleplayerButton").pressed.emit()
	for _i in range(4):
		await process_frame
	_check_scrim(menu)
	_check_contrast(menu)
	_check_panel(menu)
	print("Laufzeit %d ms" % (Time.get_ticks_msec() - started))
	print("=== RESULTS: %d passed, %d failed ===" % [passed, failed])
	quit(0 if failed == 0 and passed > 0 else 1)


func _check_scrim(menu: Control) -> void:
	var scrim := menu.get_node_or_null("MenuScrim") as TextureRect
	check(scrim != null, "Linker Verlauf vorhanden")
	if scrim == null:
		return
	var shade := menu.get_node_or_null("Shade")
	var rail := menu.get_node_or_null("MenuRail")
	check(scrim.get_index() > shade.get_index() and scrim.get_index() < rail.get_index(), "Verlauf liegt ueber dem Bild und unter der Menueleiste")
	check(scrim.mouse_filter == Control.MOUSE_FILTER_IGNORE, "Verlauf faengt keine Eingabe")
	check(MENU_SCRIPT.menu_scrim_alpha_at(0.0) >= 0.85 and MENU_SCRIPT.menu_scrim_alpha_at(480.0) >= 0.8, "Links fast deckend bis hinter die Menuetexte")
	check(MENU_SCRIPT.menu_scrim_alpha_at(FACE_LEFT) == 0.0, "Rechts ab dem Gesicht kein Verlauf mehr")


func _check_contrast(menu: Control) -> void:
	var labels := _left_text_labels(menu)
	check(labels.size() >= 15, "Genug Menueschriften links gefunden (%d)" % labels.size())
	var entry: Dictionary = CATALOG.get_entry(MENU_SCRIPT.BACKGROUND_ID)
	var default_dim := float(entry.get("dim_strength", 0.1))
	for item_variant in Array(CATALOG.get_rotation(MENU_SCRIPT.BACKGROUND_ID)):
		var item: Dictionary = item_variant
		var path := String(item.get("res_path", ""))
		var image := Image.load_from_file(ProjectSettings.globalize_path(path))
		check(image != null and not image.is_empty(), "Hintergrund lesbar: " + path.get_file())
		if image == null or image.is_empty():
			continue
		var dim := clampf(float(item.get("dim_strength", default_dim)), 0.0, 0.6)
		var worst := 99.0
		var worst_name := ""
		for label: Label in labels:
			var ratio := _label_contrast(label, image, dim)
			if ratio < worst:
				worst = ratio
				worst_name = "%s „%s“" % [label.get_parent().name if label.name == "EntryLabel" else label.name, label.text.left(24)]
		check(worst >= MIN_CONTRAST, "Kontrast links mindestens 4,5:1 auf %s (schwaechste %.2f:1 bei %s)" % [path.get_file(), worst, worst_name])


## Sichtbare Texte der Menueleiste; Eintraege gesperrter Knoepfe sind ausgenommen (WCAG 1.4.3).
func _left_text_labels(menu: Control) -> Array[Label]:
	var result: Array[Label] = []
	for node in menu.get_node("MenuRail").find_children("*", "Label", true, false):
		var label := node as Label
		if not label.is_visible_in_tree() or label.text.strip_edges().is_empty():
			continue
		if label.get_parent() is Button and (label.get_parent() as Button).disabled:
			continue
		result.append(label)
	return result


func _label_contrast(label: Label, image: Image, dim: float) -> float:
	var font := label.get_theme_font("font")
	var size := label.get_theme_font_size("font_size")
	var inset := 0.0
	var box := label.get_theme_stylebox("normal")
	if box != null:
		inset = box.content_margin_left
	var text_width := font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var origin := label.get_global_rect().position + Vector2(inset, 0.0)
	var width := minf(text_width, label.size.x - inset)
	var height := label.size.y
	var lumas: Array[float] = []
	var step := 3.0
	var y := origin.y
	while y < origin.y + height:
		var x := origin.x
		while x < origin.x + width:
			lumas.append(_luminance(_composited(image, Vector2(x, y), dim)))
			x += step
		y += step
	if lumas.is_empty():
		return 99.0
	lumas.sort()
	var background := lumas[int(floor(float(lumas.size() - 1) * 0.95))]
	var color: Color = label.get_theme_color("font_color")
	return _ratio(_luminance(color), background)


## Bildpunkt wie im Spiel: Bild auf 1920x1080 gedeckt und mittig, dann Tinte des Abdunklers, dann Tinte des Verlaufs.
func _composited(image: Image, screen: Vector2, dim: float) -> Color:
	var scale := maxf(SCREEN.x / image.get_width(), SCREEN.y / image.get_height())
	var offset := (Vector2(image.get_width(), image.get_height()) * scale - SCREEN) * 0.5
	var px := clampi(int((screen.x + offset.x) / scale), 0, image.get_width() - 1)
	var py := clampi(int((screen.y + offset.y) / scale), 0, image.get_height() - 1)
	var color := image.get_pixel(px, py)
	color = color.lerp(TOKENS.INK, dim)
	return color.lerp(TOKENS.INK, MENU_SCRIPT.menu_scrim_alpha_at(screen.x))


func _check_panel(menu: Control) -> void:
	var panel := menu.find_child("GefechtPreviewPanel", true, false) as PanelContainer
	check(panel != null and panel.is_visible_in_tree(), "Gefecht-Feld sichtbar")
	if panel == null:
		return
	var rect := panel.get_global_rect()
	var rail := menu.get_node("MenuRail") as Control
	check(rect.position.x >= rail.offset_right + 16.0, "Tafel rechts neben der Menueleiste (x %.0f)" % rect.position.x)
	check(rect.end.x <= FACE_LEFT - 48.0, "Tafel endet vor dem Gesicht (rechts %.0f)" % rect.end.x)
	check(rect.end.y <= SCREEN.y - 40.0, "Tafel passt in die Hoehe (unten %.0f)" % rect.end.y)
	var style := panel.get_theme_stylebox("panel") as StyleBoxFlat
	check(style != null and style.bg_color.a > 0.7 and style.bg_color.a < 1.0, "Tafel halbtransparent")
	var even := style != null and is_equal_approx(style.content_margin_left, style.content_margin_top) \
		and is_equal_approx(style.content_margin_left, style.content_margin_right) and is_equal_approx(style.content_margin_left, style.content_margin_bottom)
	check(even and style.content_margin_left >= 16.0, "Gleichmaessiger Innenabstand")
	var image_rect := panel.find_child("GefechtPreviewImage", true, false) as TextureRect
	check(image_rect != null and image_rect.size.x >= 520.0 and image_rect.size.y >= 260.0, "Vorschau gross genug (%s)" % str(image_rect.size if image_rect != null else Vector2.ZERO))
	var grid := panel.find_child("GefechtFactsGrid", true, false) as GridContainer
	check(grid != null and grid.columns == 2 and grid.get_child_count() == 8, "Angaben als Bezeichnung/Wert-Zeilen")
	var enemy := panel.find_child("GefechtEnemyLabel", true, false) as Label
	check(enemy != null and not enemy.text.begins_with("Gegner"), "Wert ohne doppelte Bezeichnung (%s)" % (enemy.text if enemy != null else ""))
	var button := panel.find_child("GefechtStartButton", true, false) as Button
	var box := panel.find_child("GefechtPreviewBox", true, false) as Control
	check(button != null and button.size.x <= box.size.x * 0.5, "Startknopf kein Balken ueber die ganze Breite")
	var normal := button.get_theme_stylebox("normal") as StyleBoxFlat
	check(normal != null and _ratio(_luminance(normal.bg_color), _luminance(TOKENS.AMBER)) > 3.0, "Startknopf dunkel, nicht ockergefuellt")
	check(_ratio(_luminance(button.get_theme_color("font_color")), _luminance(normal.bg_color)) >= MIN_CONTRAST, "Knopfschrift kontrastreich")
	var accent := button.get_node_or_null("GefechtStartAccent") as ColorRect
	check(accent != null and accent.visible and accent.size.x <= 4.0, "Ocker nur als schmaler Strich")
	# Schwaechste Tafelschrift: gedaempft auf der Tafel, darunter schlimmstenfalls Weiss.
	var surface := Color(style.bg_color, 1.0).lerp(Color.WHITE, 1.0 - style.bg_color.a)
	check(_ratio(_luminance(TOKENS.TEXT_MUTED), _luminance(surface)) >= MIN_CONTRAST, "Gedaempfte Tafelschrift lesbar auch ueber hellem Bild")
	panel.call("show_map", {})
	check(button.disabled and not accent.visible, "Ohne Karte gesperrt, Strich aus")


func _luminance(color: Color) -> float:
	var channels: Array[float] = []
	for value in [color.r, color.g, color.b]:
		channels.append(value / 12.92 if value <= 0.04045 else pow((value + 0.055) / 1.055, 2.4))
	return 0.2126 * channels[0] + 0.7152 * channels[1] + 0.0722 * channels[2]


func _ratio(a: float, b: float) -> float:
	return (maxf(a, b) + 0.05) / (minf(a, b) + 0.05)

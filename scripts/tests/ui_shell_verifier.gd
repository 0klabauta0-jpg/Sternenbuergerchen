extends SceneTree
## Prüfer Rahmen-Bausteine (Paket O5a, erweitert in O5a-2 für Entwurf E1), kopflos:
## Kopfzeile, Leiste, Fenster (Streifen und schwebendes Gerät), Band, Leute-Karten, rechte Spalte, Strichzeichen, Tafel im Schaukasten.
## - Kopfzeile: 32 hoch, Pfad mit "›", Zahlen (Zahl fett, Wort gedämpft, Einzahl bei 1), Speicherzeit, Lagen-Umschalter (unsichtbar bei 0/1 Eintrag),
##   Knopf "?" 24 x 24 meldet help_requested, Breite passt in 1280.
## - Leiste: 48/208 Breite, Eintrag 36 hoch, Unterpunkt 16 eingerückt, Gruppenabstand 12 (+4), aktiv = Grund SURFACE_3 und Rand AMBER (kein Streifen),
##   Einklappen ist der letzte Eintrag unten, eingeklappt 36 x 36 je Eintrag, geteilter Zustand, entry_pressed.
## - Fenster: open (Streifen) und open_floating (Gerät); nur eines offen über beide Arten; Streifen endet über dem Band (set_bottom_inset);
##   Inhalt kommt unverändert zurück; Esc; Klick-Durchlass (Kette der mouse_filter, Geometrie, echte Eingabe über Viewport.push_input) für beide Arten.
## - Band: ohne Auswahl unsichtbar und klickdurchlässig; set_commands, command_pressed, gesperrte Kachel feuert nicht, Kacheln 64 x 52, Höhe 120.
## - Leute: Auswahl, Signal, Scrollen ab sieben Karten. Rechte Spalte: drei Teile einzeln ausblendbar, Funk zeigt die letzten drei.
## - Strichzeichen: alle laden. Tafel: Zustände E1a und E1b, Band von der Leistenkante bis zum rechten Rand, nichts überlappt bei 1280 x 720.
## - Quelltext in scripts/ui/shell: kein Color("…"), kein StyleBoxFlat.new, keine festen Radien, keine festen Schriftgrößen.
## Schreibt nichts. Ausgabe: UI_SHELL passed=N failed=M
const HEADER: GDScript = preload("res://scripts/ui/shell/ui_shell_header.gd")
const RAIL: GDScript = preload("res://scripts/ui/shell/ui_shell_rail.gd")
const DRAWER: GDScript = preload("res://scripts/ui/shell/ui_shell_drawer.gd")
const BAND: GDScript = preload("res://scripts/ui/shell/ui_shell_band.gd")
const PEOPLE: GDScript = preload("res://scripts/ui/shell/ui_shell_people.gd")
const SIDE: GDScript = preload("res://scripts/ui/shell/ui_shell_side.gd")
const ICONS: GDScript = preload("res://scripts/ui/shell/ui_shell_icons.gd")
const SHELL_DIR: String = "res://scripts/ui/shell/"

var passed: int = 0
var failed: int = 0
var _stage: Control = null


func _init() -> void:
	_run.call_deferred()


func check(ok: bool, label: String) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
	print("PASS: " if ok else "FAIL: ", label)


func _frames(count: int = 2) -> void:
	for i in count:
		await process_frame


func _click(position: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = position
	motion.global_position = position
	root.push_input(motion, true)
	await _frames(1)
	var hovered: Control = root.gui_get_hovered_control()
	print("INFO Maus bei %s: Control darunter = %s, Fenster %s, input_disabled=%s" % [str(position), str(hovered.get_path()) if hovered != null else "keins", str(root.size), str(root.is_input_disabled())])
	for pressed: bool in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = pressed
		click.position = position
		click.global_position = position
		click.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
		root.push_input(click, true)
		await _frames(1)


func _reset_rail_state(collapsed: bool) -> void:
	var tmp: Control = RAIL.new()
	tmp.call("set_collapsed", collapsed)
	tmp.free()


func _run() -> void:
	UiMotion.set_reduced(true)
	root.size = Vector2i(1920, 1080)
	root.content_scale_size = Vector2i(1920, 1080)
	_stage = Control.new()
	_stage.position = Vector2.ZERO
	_stage.size = Vector2(1000, 600)
	root.add_child(_stage)
	await _frames(2)
	_check_icons()
	await _check_header()
	await _check_rail()
	await _check_drawer()
	await _check_band()
	await _check_people()
	await _check_side()
	await _check_board()
	_check_sources()
	UiMotion.set_reduced(false)
	print("UI_SHELL passed=%d failed=%d" % [passed, failed])
	quit(0 if failed == 0 else 1)


func _style_of(control: Control, style_name: String) -> StyleBoxFlat:
	return control.get_theme_stylebox(style_name) as StyleBoxFlat


# ---------------------------------------------------------------- Strichzeichen

func _check_icons() -> void:
	var ids: Array[String] = ICONS.all_ids()
	var missing: Array[String] = []
	for id: String in ids:
		if ICONS.get_icon(id) == null:
			missing.append(id)
	check(ids.size() >= 27 and missing.is_empty(), "Strichzeichen: alle %d laden (fehlend: %s)" % [ids.size(), str(missing)])
	check((ICONS.RAIL_IDS as Array).size() == 11 and (ICONS.COMMAND_IDS as Array).size() == 9, "Strichzeichen: 11 für die Leiste, 9 für die Befehle")
	check(ICONS.get_icon("gibtsnicht") == null, "Strichzeichen: unbekannte Kennung gibt null")
	var texture: Texture2D = ICONS.get_icon("base")
	check(texture != null and texture.get_width() == 24 and texture.get_height() == 24, "Strichzeichen: 24 x 24")


# ---------------------------------------------------------------- Kopfzeile

func _check_header() -> void:
	var header: Control = HEADER.new()
	_stage.add_child(header)
	header.call("set_location_path", PackedStringArray(["Börner", "Asterholm", "Heimatbasis"]))
	check(String(header.call("path_text")) == "Börner › Asterholm › Heimatbasis", "Kopfzeile: Pfad gesetzt mit Trenner ›")
	var path_box: Node = header.find_child("Pfad", true, false)
	var first: Label = path_box.get_child(0) as Label
	var separator: Label = path_box.get_child(1) as Label
	var last: Label = path_box.get_child(path_box.get_child_count() - 1) as Label
	check(first.get_theme_color("font_color") == UiTokens.TEXT_MUTED and separator.text == "›" and separator.get_theme_color("font_color") == UiTokens.TEXT_DISABLED and last.get_theme_color("font_color") == UiTokens.TEXT, "Kopfzeile: frühere Teile TEXT_MUTED, Trenner TEXT_DISABLED, letzter Teil TEXT")
	header.call("set_stats", {"credits": 500, "people_base": 2, "people_away": 0, "ships_base": 1, "ships_away": 0, "fuel": 60, "fuel_max": 100})
	check(String(header.call("stat_text", "credits")) == "500 Credits", "Kopfzeile: Credits")
	check(String(header.call("stat_text", "people")) == "2 Leute, 0 unterwegs", "Kopfzeile: Leute")
	check(String(header.call("stat_text", "ships")) == "1 Schiff, 0 unterwegs", "Kopfzeile: Schiff in der Einzahl bei 1")
	check(String(header.call("stat_text", "fuel")) == "60 / 100 Sprit", "Kopfzeile: Sprit mit Höchstwert")
	header.call("set_stats", {"credits": 1, "people_base": 1, "people_away": 3, "ships_base": 2, "ships_away": 1})
	check(String(header.call("stat_text", "credits")) == "1 Credit" and String(header.call("stat_text", "people")) == "1 Person, 3 unterwegs" and String(header.call("stat_text", "ships")) == "2 Schiffe, 1 unterwegs", "Kopfzeile: Einzahl bei 1, Mehrzahl sonst")
	check(String(header.call("stat_text", "fuel")).is_empty(), "Kopfzeile: fehlende Schlüssel werden nicht gezeigt")
	header.call("set_stats", {"credits": 500, "people_base": 2, "people_away": 0, "ships_base": 1, "ships_away": 0, "fuel": 60, "fuel_max": 100})
	var number: Label = header.find_child("Wert", true, false) as Label
	var caption: Label = header.find_child("Wort", true, false) as Label
	check(number != null and caption != null and number.get_theme_color("font_color") == UiTokens.TEXT and caption.get_theme_color("font_color") == UiTokens.TEXT_MUTED, "Kopfzeile: Zahl hell (TEXT), Wort gedämpft (TEXT_MUTED)")
	check(number != null and number.get_theme_font("font") == UiTokens.font_heading(UiTokens.WEIGHT_SEMIBOLD), "Kopfzeile: Zahl in Barlow Condensed fett")
	header.call("set_saved_time", "Gespeichert 23:02")
	check(String(header.call("saved_text")) == "Gespeichert 23:02", "Kopfzeile: Speicherzeit")
	var saved: Label = header.find_child("Gespeichert", true, false) as Label
	check(saved != null and saved.visible, "Kopfzeile: Speicherzeit sichtbar")
	var base_width: float = header.get_combined_minimum_size().x
	check(base_width <= 1232.0, "Kopfzeile passt mit Beispieldaten in 1280 (Mindestbreite %d <= 1232)" % int(base_width))
	header.call("set_locations", [])
	check(not bool(header.call("locations_visible")), "Lagen-Umschalter unsichtbar bei 0 Einträgen")
	header.call("set_locations", ["Heimat"])
	check(not bool(header.call("locations_visible")), "Lagen-Umschalter unsichtbar bei 1 Eintrag")
	header.call("set_locations", [{"id": "a", "name": "Heimat", "active": true}, {"id": "b", "name": "Außenposten"}])
	check(bool(header.call("locations_visible")), "Lagen-Umschalter sichtbar bei 2 Einträgen")
	var picked: Array[String] = []
	header.connect("location_selected", func(id: String) -> void: picked.append(id))
	var location_buttons: Node = header.find_child("Lagen", true, false)
	(location_buttons.get_child(1) as Button).pressed.emit()
	check(picked.size() == 1 and picked[0] == "b", "Lagen-Umschalter meldet die Kennung")
	var help_count: Array[int] = [0]
	header.connect("help_requested", func() -> void: help_count[0] += 1)
	var help: Button = header.call("help_button")
	help.pressed.emit()
	check(help_count[0] == 1, "Knopf ? meldet help_requested")
	check(help.text == "?" and is_equal_approx(help.custom_minimum_size.x, 24.0) and is_equal_approx(help.custom_minimum_size.y, 24.0), "Knopf ?: Beschriftung ? und 24 x 24")
	header.call("set_locations", [])
	await _frames(3)
	check(is_equal_approx(header.size.y, 32.0) and header.custom_minimum_size.y == 32.0, "Kopfzeile: 32 hoch (%s)" % str(header.size.y))
	check(is_equal_approx(help.size.x, 24.0) and is_equal_approx(help.size.y, 24.0), "Knopf ?: tatsächlich 24 x 24 (%s)" % str(help.size))
	var panel_style: StyleBoxFlat = _style_of(header, "panel")
	check(panel_style.bg_color == UiTokens.INK and panel_style.border_width_left == 0 and panel_style.content_margin_left == 12.0 and panel_style.content_margin_right == 16.0, "Kopfzeile: Grund INK, kein Rahmen, Innenabstand links 12 rechts 16")
	header.queue_free()


# ---------------------------------------------------------------- Leiste

func _add_rail_entries(rail: Control) -> void:
	# id, Zeichen, Name, Abzeichen, Elternpunkt, neue Gruppe
	var entries: Array[Array] = [["jobs", "jobs", "Smart Mobile", "1", "", false], ["base", "base", "Basis", "", "", true], ["build", "build", "Bauen", "", "base", false],
		["workshop", "workshop", "Werkstatt", "", "base", false], ["personnel", "personnel", "Personal", "", "", true], ["map", "map", "Sternkarte", "", "", true]]
	for entry: Array in entries:
		rail.call("add_entry", String(entry[0]), ICONS.get_icon(String(entry[1])), String(entry[2]), String(entry[3]), String(entry[4]), bool(entry[5]))


func _check_rail() -> void:
	_reset_rail_state(false)
	var rail: Control = RAIL.new()
	_stage.add_child(rail)
	var seen: Array[String] = []
	rail.connect("entry_pressed", func(id: String) -> void: seen.append(id))
	_add_rail_entries(rail)
	await _frames(3)
	check(not bool(rail.call("is_collapsed")) and int(rail.call("current_width")) == 208, "Leiste: ausgeklappt = 208")
	check(is_equal_approx(rail.size.x, 208.0), "Leiste: Breite tatsächlich 208 (%d)" % int(rail.size.x))
	var jobs: Button = rail.call("entry_button", "jobs")
	var base: Button = rail.call("entry_button", "base")
	var build: Button = rail.call("entry_button", "build")
	var workshop: Button = rail.call("entry_button", "workshop")
	var personnel: Button = rail.call("entry_button", "personnel")
	check(is_equal_approx(jobs.size.y, 36.0) and is_equal_approx(build.size.y, 36.0), "Leiste: Eintrag 36 hoch (%s, Unterpunkt %s)" % [str(jobs.size.y), str(build.size.y)])
	check(is_equal_approx(jobs.global_position.x - rail.global_position.x, 8.0) and is_equal_approx(jobs.size.x, 192.0), "Leiste: Innenabstand 8 (Eintrag 192 breit, x %s)" % str(jobs.global_position.x - rail.global_position.x))
	check(is_equal_approx(build.global_position.x - base.global_position.x, 16.0) and is_equal_approx(build.size.x, 176.0), "Leiste: Unterpunkt 16 eingerückt (%s)" % str(build.global_position.x - base.global_position.x))
	check(String(rail.call("parent_of", "build")) == "base" and String(rail.call("parent_of", "base")).is_empty(), "Leiste: parent_of")
	check(is_equal_approx(build.global_position.y - (base.global_position.y + base.size.y), 4.0) and is_equal_approx(workshop.global_position.y - (build.global_position.y + build.size.y), 4.0), "Leiste: Abstand zwischen Einträgen 4")
	check(is_equal_approx(base.global_position.y - (jobs.global_position.y + jobs.size.y), 16.0) and is_equal_approx(personnel.global_position.y - (workshop.global_position.y + workshop.size.y), 16.0), "Leiste: vor neuer Gruppe 12 zusätzlich (zusammen 16) (%s)" % str(base.global_position.y - (jobs.global_position.y + jobs.size.y)))
	check(String(rail.call("badge_text", "jobs")) == "1", "Leiste: Abzeichen gesetzt")
	var badge: Label = jobs.find_child("Abzeichen", true, false) as Label
	var badge_style: StyleBoxFlat = _style_of(badge, "normal")
	check(badge.visible and badge_style.bg_color == UiTokens.TEAL and badge.get_theme_color("font_color") == UiTokens.INK and badge.custom_minimum_size.y == 18.0, "Leiste: Marke 18 hoch, Grund TEAL, Schrift INK")
	rail.call("set_badge", "base", "Neu")
	check(String(rail.call("badge_text", "base")) == "Neu", "Leiste: set_badge")
	# Aktiv
	rail.call("set_active", "base")
	await _frames(1)
	var active_style: StyleBoxFlat = _style_of(base, "normal")
	var idle_style: StyleBoxFlat = _style_of(jobs, "normal")
	check(active_style.bg_color == UiTokens.SURFACE_3 and active_style.border_color == UiTokens.AMBER, "Leiste: aktiv = Grund SURFACE_3, Rand AMBER")
	check(idle_style.bg_color == UiTokens.SURFACE_1 and idle_style.border_color == UiTokens.LINE and idle_style.corner_radius_top_left == UiTokens.RADIUS, "Leiste: sonst Grund SURFACE_1, Rand LINE, Ecke 4")
	check(base.find_child("Marke", true, false) == null, "Leiste: kein Streifen links")
	var base_name: Label = base.find_child("Name", true, false) as Label
	var jobs_name: Label = jobs.find_child("Name", true, false) as Label
	var base_icon: TextureRect = base.find_child("Icon", true, false) as TextureRect
	var jobs_icon: TextureRect = jobs.find_child("Icon", true, false) as TextureRect
	check(base_name.get_theme_color("font_color") == UiTokens.TEXT and jobs_name.get_theme_color("font_color") == UiTokens.TEXT_MUTED, "Leiste: Schrift aktiv TEXT, sonst TEXT_MUTED")
	check(base_icon.modulate == UiTokens.TEXT and jobs_icon.modulate == UiTokens.TEXT_MUTED and is_equal_approx(base_icon.custom_minimum_size.x, 20.0), "Leiste: Zeichen 20, Farbe aktiv TEXT, sonst TEXT_MUTED")
	var marked: int = 0
	for id: String in rail.call("entry_ids"):
		if bool(rail.call("is_marked", id)):
			marked += 1
	check(marked == 1 and String(rail.call("active_id")) == "base", "Leiste: genau ein Eintrag aktiv (base)")
	rail.call("set_active", "gibtsnicht")
	check(String(rail.call("active_id")).is_empty(), "Leiste: unbekannte Kennung = keine Markierung")
	rail.call("set_active", "map")
	# Signal
	personnel.pressed.emit()
	check(seen.size() == 1 and seen[0] == "personnel", "Leiste: entry_pressed feuert mit Kennung")
	# Einklappen unten
	var toggle: Button = rail.call("toggle_button")
	var map_button: Button = rail.call("entry_button", "map")
	check(toggle.text == "Einklappen" and toggle.global_position.y >= map_button.global_position.y + map_button.size.y, "Leiste: Einklappen ist der letzte Eintrag unten")
	toggle.pressed.emit()
	await _frames(3)
	check(bool(rail.call("is_collapsed")) and int(rail.call("current_width")) == 48, "Leiste: eingeklappt = 48")
	check(is_equal_approx(rail.size.x, 48.0), "Leiste: Breite tatsächlich 48 (%d)" % int(rail.size.x))
	check(toggle.text.is_empty() and toggle.icon == ICONS.get_icon("ausklappen"), "Leiste: eingeklappt zeigt der Knopf nur das Doppelpfeil-Zeichen")
	var all_square: bool = true
	for id: String in rail.call("entry_ids"):
		var entry_button: Button = rail.call("entry_button", id)
		if not (is_equal_approx(entry_button.size.x, 36.0) and is_equal_approx(entry_button.size.y, 36.0)):
			all_square = false
	check(all_square, "Leiste: eingeklappt 36 x 36 je Eintrag, auch Unterpunkte")
	check(is_equal_approx(build.global_position.x, jobs.global_position.x) and is_equal_approx(jobs.global_position.x - rail.global_position.x, 6.0), "Leiste: eingeklappt stehen Unterpunkte nicht eingerückt, Einträge mittig (x %s)" % str(jobs.global_position.x - rail.global_position.x))
	check((rail.call("entry_button", "personnel") as Button).tooltip_text.begins_with("Personal"), "Leiste: eingeklappt hat Tooltip mit dem Namen")
	check(base.tooltip_text.begins_with("Basis"), "Leiste: Tooltip auch mit Abzeichen")
	# Zustand geht auf neue Instanz über
	var rail2: Control = RAIL.new()
	_stage.add_child(rail2)
	rail2.call("add_entry", "a", ICONS.get_icon("base"), "Basis")
	await _frames(2)
	check(bool(rail2.call("is_collapsed")) and is_equal_approx(rail2.size.x, 48.0), "Leiste: eingeklappter Zustand geht auf neue Instanz über")
	rail2.call("toggle_collapsed")
	var rail3: Control = RAIL.new()
	_stage.add_child(rail3)
	await _frames(1)
	check(not bool(rail3.call("is_collapsed")) and int(rail3.call("current_width")) == 208, "Leiste: ausgeklappter Zustand geht ebenfalls über")
	rail.queue_free()
	rail2.queue_free()
	rail3.queue_free()
	_reset_rail_state(false)


# ---------------------------------------------------------------- Fenster

func _mouse_blockers_outside(node: Node, point: Vector2, result: Array[String]) -> void:
	for child: Node in node.get_children():
		if child is Control:
			var control := child as Control
			if control.visible and control.mouse_filter != Control.MOUSE_FILTER_IGNORE and control.get_global_rect().has_point(point):
				result.append(str(control.name))
		_mouse_blockers_outside(child, point, result)


func _check_drawer() -> void:
	# Spielfeld darunter: ein Button über die ganze Fläche; darüber die Überlagerung.
	var base := Button.new()
	base.name = "Spielfeld"
	base.position = Vector2.ZERO
	base.size = _stage.size
	_stage.add_child(base)
	var base_clicks: Array[int] = [0]
	base.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
			base_clicks[0] += 1)
	var origin := Control.new()
	origin.name = "Herkunft"
	origin.position = Vector2(900, 500)
	origin.size = Vector2(10, 10)
	_stage.add_child(origin)
	var content_a := Label.new()
	content_a.text = "Fenster A"
	content_a.size_flags_horizontal = Control.SIZE_SHRINK_END
	content_a.anchor_right = 0.5
	content_a.offset_left = 3.0
	origin.add_child(content_a)
	var content_b := Label.new()
	content_b.text = "Fenster B"
	origin.add_child(content_b)
	var content_c := Label.new()
	content_c.text = "Gerät C"
	origin.add_child(content_c)
	var drawer: Control = DRAWER.new()
	_stage.add_child(drawer)
	var closed_ids: Array[String] = []
	drawer.connect("closed", func(id: String) -> void: closed_ids.append(id))
	await _frames(2)
	var panel: Control = drawer.call("panel")
	var device: Control = drawer.call("device_panel")
	check(not bool(drawer.call("is_open")) and String(drawer.call("current_id")).is_empty() and String(drawer.call("current_kind")).is_empty(), "Fenster: anfangs zu")
	check(drawer.mouse_filter == Control.MOUSE_FILTER_IGNORE and panel.mouse_filter == Control.MOUSE_FILTER_IGNORE and device.mouse_filter == Control.MOUSE_FILTER_IGNORE and not panel.visible and not device.visible, "Fenster zu: Wurzel, Streifen und Gerät klickdurchlässig und unsichtbar")
	var flags_before: int = content_a.size_flags_horizontal
	var anchor_before: float = content_a.anchor_right
	var offset_before: float = content_a.offset_left
	drawer.call("open", "a", content_a, 300, "Personal")
	await _frames(2)
	check(bool(drawer.call("is_open")) and String(drawer.call("current_id")) == "a" and String(drawer.call("current_kind")) == "strip", "Streifen: open(a) öffnet")
	check(drawer.is_ancestor_of(content_a) and content_a.get_parent() != origin, "Streifen: Inhalt a liegt im Streifen")
	check(is_equal_approx(panel.size.x, 300.0) and is_equal_approx(panel.global_position.x, 0.0) and is_equal_approx(panel.size.y, _stage.size.y), "Streifen: 300 breit am linken Rand, volle Höhe (%s)" % str(panel.get_global_rect()))
	# Streifen endet über dem Band
	drawer.call("set_bottom_inset", 120)
	await _frames(2)
	check(is_equal_approx(panel.get_global_rect().end.y, _stage.size.y - 120.0), "Streifen: endet 120 über dem unteren Rand, wenn das Band sichtbar ist (%s)" % str(panel.get_global_rect().end.y))
	drawer.call("set_bottom_inset", 0)
	await _frames(2)
	check(is_equal_approx(panel.get_global_rect().end.y, _stage.size.y), "Streifen: ohne Band wieder volle Höhe")
	# Nur eine offen, Streifen -> Streifen
	drawer.call("open", "b", content_b, 300)
	await _frames(1)
	check(String(drawer.call("current_id")) == "b" and drawer.is_ancestor_of(content_b), "Fenster: open(b) ersetzt a durch b")
	check(content_a.get_parent() == origin and not drawer.is_ancestor_of(content_a) and content_a.get_index() == 0, "Fenster: Inhalt a ist zurück beim alten Elternknoten, an alter Stelle")
	check(content_a.size_flags_horizontal == flags_before and is_equal_approx(content_a.anchor_right, anchor_before) and is_equal_approx(content_a.offset_left, offset_before), "Fenster: Inhalt a kommt unverändert zurück (Flags, Anker, Offset)")
	check(closed_ids.is_empty(), "Fenster: Ersetzen meldet kein closed")
	# Streifen -> Gerät: nur eines offen über beide Arten
	drawer.call("open_floating", "c", content_c, 520, "Smart Mobile · SM-01")
	await _frames(3)
	check(String(drawer.call("current_id")) == "c" and String(drawer.call("current_kind")) == "floating" and drawer.is_ancestor_of(content_c), "Gerät: open_floating ersetzt den offenen Streifen")
	check(content_b.get_parent() == origin and not drawer.is_ancestor_of(content_b), "Gerät: Inhalt des Streifens b ist zurückgegeben")
	check(panel.mouse_filter == Control.MOUSE_FILTER_IGNORE and device.mouse_filter == Control.MOUSE_FILTER_STOP and device.visible and not panel.visible, "Gerät: Streifen klickdurchlässig und unsichtbar, nur das Gerät fängt Klicks")
	check(is_equal_approx(device.size.x, 520.0) and is_equal_approx(device.global_position.x, 16.0) and is_equal_approx(device.global_position.y, 16.0), "Gerät: 520 breit, links 16, oben 16 (%s)" % str(device.get_global_rect()))
	check(device.size.y < _stage.size.y / 2.0, "Gerät: Höhe nach Inhalt (%d)" % int(device.size.y))
	var bezel: StyleBoxFlat = _style_of(device, "panel")
	check(bezel.bg_color == UiTokens.DEVICE_BEZEL and bezel.corner_radius_top_left == UiTokens.RADIUS_DEVICE and bezel.shadow_size > 0 and is_equal_approx(bezel.shadow_offset.y, 6.0) and is_equal_approx(bezel.shadow_color.a, 0.45), "Gerät: Gehäuse DEVICE_BEZEL, Ecke RADIUS_DEVICE, Schatten 0/6/20 Schwarz 45 %")
	var screen: PanelContainer = device.find_child("Bildschirm", true, false) as PanelContainer
	var screen_style: StyleBoxFlat = _style_of(screen, "panel")
	check(screen_style.bg_color == UiTokens.SURFACE_1 and screen_style.corner_radius_top_left == UiTokens.RADIUS_DEVICE_SCREEN and screen_style.content_margin_left == 12.0, "Gerät: Bildschirm SURFACE_1, Ecke RADIUS_DEVICE_SCREEN, Innenabstand 12")
	check(is_equal_approx(bezel.content_margin_left, 10.0) and is_equal_approx(bezel.content_margin_top, 10.0), "Gerät: Rand 10")
	check(not content_c.is_queued_for_deletion() and closed_ids.is_empty(), "Gerät: Ersetzen meldet kein closed")
	# Gerät -> Streifen
	drawer.call("open", "a", content_a, 300, "Personal")
	await _frames(2)
	check(String(drawer.call("current_kind")) == "strip" and content_c.get_parent() == origin and not device.visible and panel.visible, "Streifen ersetzt das Gerät, Inhalt c zurück")
	# Umschalten bei gleicher Kennung
	drawer.call("open", "a", content_a, 300)
	check(not bool(drawer.call("is_open")) and closed_ids.size() == 1 and closed_ids[0] == "a", "Fenster: open mit gleicher Kennung schließt (umschalten), closed(a)")
	check(content_a.get_parent() == origin and content_a.get_index() == 0, "Fenster: close gibt Inhalt a an alte Stelle zurück")
	check(not content_a.is_queued_for_deletion(), "Fenster: Inhalt wird nicht freigegeben")
	drawer.call("open_floating", "c", content_c, 520)
	await _frames(1)
	drawer.call("open_floating", "c", content_c, 520)
	check(not bool(drawer.call("is_open")) and closed_ids.size() == 2 and closed_ids[1] == "c", "Gerät: gleiche Kennung schließt (umschalten), closed(c)")
	# Esc (Streifen und Gerät)
	for kind: String in ["strip", "floating"]:
		if kind == "strip":
			drawer.call("open", "a", content_a, 300, "Personal")
		else:
			drawer.call("open_floating", "c", content_c, 520)
		await _frames(1)
		var escape := InputEventKey.new()
		escape.keycode = KEY_ESCAPE
		escape.physical_keycode = KEY_ESCAPE
		escape.pressed = true
		root.push_input(escape, true)
		await _frames(1)
		check(not bool(drawer.call("is_open")), "Fenster (%s): Esc schließt" % kind)
	check(content_a.get_parent() == origin and content_c.get_parent() == origin, "Fenster: nach Esc sind die Inhalte zurück")
	var escape_menu: Node = root.get_node_or_null("GlobalEscapeMenu")
	check(escape_menu == null or not bool(escape_menu.call("is_overlay_open")), "Fenster: Esc wurde verbraucht, das Spielmenü ging nicht zusätzlich auf")
	# Schließen-Knöpfe
	drawer.call("open", "a", content_a, 300, "Personal")
	await _frames(1)
	((panel.find_child("Schliessen", true, false)) as Button).pressed.emit()
	check(not bool(drawer.call("is_open")), "Streifen: Schließen-Knopf schließt")
	drawer.call("open_floating", "c", content_c, 520)
	await _frames(1)
	((device.find_child("Schliessen", true, false)) as Button).pressed.emit()
	check(not bool(drawer.call("is_open")), "Gerät: Schließen-Knopf schließt")
	# Klick-Durchlass: Streifen
	drawer.call("open", "a", content_a, 300, "Personal")
	await _frames(3)
	check(drawer.mouse_filter == Control.MOUSE_FILTER_IGNORE and panel.mouse_filter == Control.MOUSE_FILTER_STOP, "Streifen offen: Wurzel IGNORE, nur das Feld STOP")
	await _check_click_through(drawer, panel, base, base_clicks, Vector2(700, 300), Vector2(100, 300), "Streifen")
	drawer.call("close")
	await _frames(1)
	await _click(Vector2(100, 300))
	check(base_clicks[0] == 2, "Streifen: nach dem Schließen kommt auch der Klick an der alten Stelle beim Spielfeld an (%d)" % base_clicks[0])
	# Klick-Durchlass: Gerät
	drawer.call("open_floating", "c", content_c, 520, "Smart Mobile")
	await _frames(3)
	check(drawer.mouse_filter == Control.MOUSE_FILTER_IGNORE and device.mouse_filter == Control.MOUSE_FILTER_STOP and panel.mouse_filter == Control.MOUSE_FILTER_IGNORE, "Gerät offen: Wurzel IGNORE, nur das Gerät STOP")
	var inside: Vector2 = device.get_global_rect().get_center()
	await _check_click_through(drawer, device, base, base_clicks, Vector2(800, 300), inside, "Gerät")
	# Klick neben dem Gerät, aber innerhalb der Streifen-Spalte links, kommt auch durch
	var beside_device: Vector2 = Vector2(100, 560)
	var before: int = base_clicks[0]
	await _click(beside_device)
	check(base_clicks[0] == before + 1, "Gerät: Klick unterhalb des Geräts kommt beim Spielfeld an (%d)" % (base_clicks[0] - before))
	drawer.call("close")
	await _frames(1)
	# rechts andocken
	drawer.set("dock_right", true)
	drawer.call("open", "a", content_a, 300, "Personal")
	await _frames(2)
	check(is_equal_approx(panel.get_global_rect().end.x, _stage.size.x), "Streifen: dock_right liegt am rechten Rand")
	drawer.call("close")
	content_a.queue_free()
	content_b.queue_free()
	content_c.queue_free()
	drawer.queue_free()
	base.queue_free()
	origin.queue_free()
	await _frames(2)


func _check_click_through(drawer: Control, panel: Control, base: Button, base_clicks: Array[int], outside: Vector2, inside: Vector2, label: String) -> void:
	var blockers_outside: Array[String] = []
	_mouse_blockers_outside(drawer, outside, blockers_outside)
	check(blockers_outside.is_empty(), "%s: kein klickfangendes Control neben dem Fenster (%s)" % [label, str(blockers_outside)])
	var blockers_inside: Array[String] = []
	_mouse_blockers_outside(drawer, inside, blockers_inside)
	check(not blockers_inside.is_empty(), "%s: im Fenster fängt es Klicks" % label)
	var panel_clicks: Array[int] = [0]
	panel.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
			panel_clicks[0] += 1)
	var before: int = base_clicks[0]
	await _click(outside)
	check(base_clicks[0] == before + 1, "%s: Klick neben das offene Fenster kommt beim Spielfeld an (%d)" % [label, base_clicks[0] - before])
	await _click(inside)
	check(base_clicks[0] == before + 1 and panel_clicks[0] == 1, "%s: Klick ins Fenster bleibt im Fenster (Spielfeld +%d, Fenster %d)" % [label, base_clicks[0] - before - 1, panel_clicks[0]])


# ---------------------------------------------------------------- Band

func _check_band() -> void:
	var band: Control = BAND.new()
	band.anchor_top = 1.0
	band.anchor_bottom = 1.0
	band.anchor_right = 1.0
	band.offset_top = -120.0
	_stage.add_child(band)
	await _frames(1)
	check(not band.visible and band.mouse_filter == Control.MOUSE_FILTER_IGNORE and not bool(band.call("has_selection")), "Band: ohne Auswahl unsichtbar und klickdurchlässig")
	var pressed_ids: Array[String] = []
	band.connect("command_pressed", func(id: String) -> void: pressed_ids.append(id))
	var commands: Array[Dictionary] = []
	for id: String in ICONS.COMMAND_IDS:
		commands.append({"id": id, "label": id.capitalize(), "icon": id, "enabled": id != "aussteigen" and id != "aufwecken"})
	band.call("set_commands", commands)
	var content := Label.new()
	content.text = "Anja Voss, wach"
	band.call("show_selection", "Anja Voss", content)
	await _frames(3)
	check(band.visible and bool(band.call("has_selection")) and band.mouse_filter == Control.MOUSE_FILTER_STOP, "Band: mit Auswahl sichtbar")
	check(String(band.call("title_text")) == "Anja Voss" and band.is_ancestor_of(content), "Band: Titel gemerkt, Detailkarte gesetzt")
	check(is_equal_approx(band.size.y, 120.0) and is_equal_approx(band.size.x, _stage.size.x), "Band: Höhe 120, Breite wie die Fläche (%s)" % str(band.size))
	var band_style: StyleBoxFlat = _style_of(band, "panel")
	check(band_style.bg_color == UiTokens.INK and band_style.border_width_left == 0 and band_style.border_width_top == 0, "Band: Grund INK, kein Rand")
	var ids: Array[String] = band.call("command_ids")
	check(ids.size() == 9 and ids[0] == "bewegen" and ids[8] == "abbrechen", "Band: set_commands legt die Kacheln in Reihenfolge an (%d)" % ids.size())
	var first: Button = band.call("command_tile", "bewegen")
	var second: Button = band.call("command_tile", "einsteigen")
	var sixth: Button = band.call("command_tile", "schlafen")
	check(is_equal_approx(first.size.x, 64.0) and is_equal_approx(first.size.y, 52.0), "Band: Kachel 64 x 52 (%s)" % str(first.size))
	check(is_equal_approx(second.global_position.x - first.global_position.x, 68.0) and is_equal_approx(sixth.global_position.y - first.global_position.y, 56.0) and is_equal_approx(sixth.global_position.x, first.global_position.x), "Band: fünf Spalten, Abstand 4, zweite Reihe beginnt wieder links")
	var divider: Node = band.find_child("Trennlinie", true, false)
	check(divider != null and (divider as ColorRect).color == UiTokens.SURFACE_2 and is_equal_approx((divider as Control).size.x, 1.0) and is_equal_approx((divider as Control).size.y, 88.0), "Band: Trennlinie 1 x 88 in SURFACE_2")
	check(content.global_position.x > (divider as Control).global_position.x, "Band: Detailkarte steht rechts neben der Trennlinie")
	var word: Label = first.find_child("Wort", true, false) as Label
	check(word != null and word.get_theme_font_size("font_size") == UiTokens.FONT_14 and word.get_theme_font("font") == UiTokens.font_heading(UiTokens.WEIGHT_SEMIBOLD), "Band: Kachelwort in Barlow Condensed 14")
	var icon_rect: TextureRect = first.find_child("Icon", true, false) as TextureRect
	check(icon_rect != null and icon_rect.texture != null and is_equal_approx(icon_rect.custom_minimum_size.x, 20.0), "Band: Zeichen 20 oben in der Kachel")
	var locked: Button = band.call("command_tile", "aussteigen")
	var locked_word: Label = locked.find_child("Wort", true, false) as Label
	check(locked.disabled and _style_of(locked, "disabled").border_color == UiTokens.SURFACE_2 and locked_word.get_theme_color("font_color") == UiTokens.TEXT_DISABLED, "Band: gesperrte Kachel bleibt stehen (Rand SURFACE_2, Schrift TEXT_DISABLED)")
	check(not bool(band.call("command_enabled", "aussteigen")) and bool(band.call("command_enabled", "bewegen")), "Band: command_enabled")
	check(first.get_theme_stylebox("normal") != null and _style_of(first, "normal").border_color == UiTokens.LINE, "Band: freigegebene Kachel mit Rand LINE")
	first.pressed.emit()
	locked.pressed.emit()
	check(pressed_ids.size() == 1 and pressed_ids[0] == "bewegen", "Band: command_pressed feuert, die gesperrte Kachel feuert nicht (%s)" % str(pressed_ids))
	# Kacheln behalten ihren Platz, wenn die Befehle neu gesetzt werden (nur eine Sperre ändert sich)
	var x_before: float = second.global_position.x
	commands[2]["enabled"] = true
	band.call("set_commands", commands)
	await _frames(2)
	var second_again: Button = band.call("command_tile", "einsteigen")
	check(is_equal_approx(second_again.global_position.x, x_before) and not (band.call("command_tile", "aussteigen") as Button).disabled, "Band: Kacheln behalten ihren Platz beim Neusetzen, Sperre aufgehoben")
	band.call("clear_selection")
	await _frames(2)
	check(not band.visible and band.mouse_filter == Control.MOUSE_FILTER_IGNORE and not bool(band.call("has_selection")), "Band: nach clear_selection wieder unsichtbar und klickdurchlässig")
	check(not is_instance_valid(content) or content.is_queued_for_deletion(), "Band: clear_selection gibt die Detailkarte frei (Standard)")
	var kept := Label.new()
	band.call("show_selection", "Zwei", kept)
	band.call("clear_selection", false)
	await _frames(1)
	check(not kept.is_queued_for_deletion() and kept.get_parent() == null, "Band: clear_selection(false) gibt die Detailkarte dem Aufrufer zurück")
	kept.free()
	band.call("set_detail", Label.new())
	check(band.call("content") != null, "Band: set_detail setzt die Detailkarte")
	band.queue_free()
	await _frames(1)


# ---------------------------------------------------------------- Leute

func _check_people() -> void:
	var people: Control = PEOPLE.new()
	_stage.add_child(people)
	var seen: Array[String] = []
	people.connect("person_pressed", func(id: String) -> void: seen.append(id))
	var entries: Array[Dictionary] = []
	for i in 7:
		entries.append({"id": "p%d" % i, "name": "Person %d Test" % i, "status": "wach"})
	people.call("set_people", entries)
	await _frames(3)
	check(bool(people.call("is_scrollable")), "Leute: sieben Karten scrollen")
	var card0: Button = people.call("card", "p0")
	check(is_equal_approx(card0.size.x, 240.0) and is_equal_approx(card0.size.y, 56.0), "Leute: Karte 240 x 56 (%s)" % str(card0.size))
	var portrait: Control = card0.find_child("Portraet", true, false) as Control
	check(portrait != null and is_equal_approx(portrait.size.x, 40.0) and is_equal_approx(portrait.size.y, 40.0), "Leute: Porträt 40 x 40 (%s)" % str(portrait.size if portrait != null else Vector2.ZERO))
	var scroll: ScrollContainer = people.call("scroll_container")
	check(is_equal_approx(scroll.size.y, 6.0 * 56.0 + 5.0 * 6.0), "Leute: sichtbar sind sechs Karten, darüber wird gescrollt (%s)" % str(scroll.size.y))
	var list_height: float = (scroll.get_child(0) as Control).size.y
	check(list_height > scroll.size.y + 1.0 and scroll.get_v_scroll_bar().max_value > scroll.get_v_scroll_bar().page, "Leute: Inhalt höher als der Ausschnitt (%d > %d)" % [int(list_height), int(scroll.size.y)])
	var card6: Button = people.call("card", "p6")
	check(card6 != null, "Leute: siebte Karte vorhanden")
	scroll.scroll_vertical = 1000
	await _frames(2)
	check(scroll.scroll_vertical > 0 and card6.get_global_rect().end.y <= scroll.get_global_rect().end.y + 1.0, "Leute: nach unten scrollen zeigt die siebte Karte")
	# Auswahl
	people.call("set_selected", "p2")
	await _frames(2)
	var selected_style: StyleBoxFlat = _style_of(people.call("card", "p2"), "normal")
	var idle_style: StyleBoxFlat = _style_of(card0, "normal")
	check(String(people.call("selected_id")) == "p2" and selected_style.bg_color == UiTokens.SURFACE_3 and idle_style.bg_color == UiTokens.SURFACE_1, "Leute: gewählte Karte Grund SURFACE_3, andere SURFACE_1")
	var corners: Control = people.call("selection_corners")
	check(corners != null and is_instance_valid(corners) and int(corners.get("arm_length")) == 10 and int(corners.get("line_width")) == 2 and int(corners.get("outset")) == 3 and corners.get("corner_color") == UiTokens.AMBER, "Leute: Eckwinkel AMBER, 10 lang, 2 stark, 3 außerhalb")
	check(seen.is_empty(), "Leute: set_selected meldet person_pressed nicht")
	(people.call("card", "p4") as Button).pressed.emit()
	check(seen.size() == 1 and seen[0] == "p4", "Leute: Klick auf eine Karte meldet person_pressed")
	people.call("set_selected", "")
	await _frames(1)
	check(String(people.call("selected_id")).is_empty() and people.call("selection_corners") == null, "Leute: ohne Auswahl keine Eckwinkel")
	people.call("set_selected", "gibtsnicht")
	check(String(people.call("selected_id")).is_empty(), "Leute: unbekannte Kennung = keine Auswahl")
	# sechs Karten scrollen nicht
	people.call("set_people", entries.slice(0, 6))
	await _frames(3)
	check(not bool(people.call("is_scrollable")) and is_equal_approx((people.call("scroll_container") as ScrollContainer).size.y, 6.0 * 56.0 + 5.0 * 6.0), "Leute: bis sechs Karten ohne Scrollen")
	people.call("set_people", entries.slice(0, 2))
	await _frames(3)
	var two_height: float = (people.call("scroll_container") as ScrollContainer).size.y
	check(is_equal_approx(two_height, 2.0 * 56.0 + 6.0), "Leute: zwei Karten, Ausschnitt passt sich an (%s)" % str(two_height))
	check(PEOPLE.initials_of("Anja Voss") == "AV", "Leute: Initialen als Platzhalter für das Porträt")
	people.queue_free()
	await _frames(1)


# ---------------------------------------------------------------- Rechte Spalte

func _check_side() -> void:
	var side: Control = SIDE.new()
	_stage.add_child(side)
	var ship_seen: Array[String] = []
	side.connect("ship_pressed", func(id: String) -> void: ship_seen.append(id))
	side.call("set_step", "Kampagne · Schritt 1 von 7", "Mondbasis vorbereiten", [{"text": "Zwei Personen ausrüsten", "done": true}, {"text": "Satellitenauftrag annehmen", "done": false}])
	side.call("set_ships", [{"id": "e1", "name": "Entermesser 1", "state": "am Boden", "fuel": 60, "fuel_max": 100, "seats_text": "0 von 8 belegt, kein Pilot"}])
	side.call("set_radio_lines", [{"time": "23:00", "text": "eins"}, {"time": "23:01", "text": "zwei"}, {"time": "23:02", "text": "drei"}, {"time": "23:03", "text": "vier"}, {"time": "23:04", "text": "fünf"}])
	await _frames(3)
	check(side.mouse_filter == Control.MOUSE_FILTER_IGNORE, "Rechte Spalte: Wurzel klickdurchlässig")
	var step_card: Control = side.call("step_card")
	var ships_box: Control = side.call("ships_box")
	var radio: Control = side.call("radio_card")
	check(is_equal_approx(step_card.size.x, 320.0) and is_equal_approx(step_card.get_global_rect().end.x, _stage.size.x - 16.0), "Rechte Spalte: Auftragskarte 320 breit, rechts 16 (%s)" % str(step_card.get_global_rect()))
	check(is_equal_approx(step_card.global_position.y, 16.0), "Rechte Spalte: oben 16 von der Fläche (48 vom Bildrand) (%s)" % str(step_card.global_position.y))
	var ship: PanelContainer = side.call("ship_card", "e1")
	var ship_button: Button = side.call("ship_button", "e1")
	check(ship != null and is_equal_approx(ship.global_position.y - (step_card.global_position.y + step_card.size.y), 8.0), "Rechte Spalte: Abstand 8 zwischen Auftragskarte und Schiffskarte (%s)" % str(ship.global_position.y - (step_card.global_position.y + step_card.size.y) if ship != null else -1))
	check(ship != null and is_equal_approx(ship.size.x, 320.0), "Rechte Spalte: Schiffskarte 320 breit")
	var bar: ProgressBar = ship.find_child("Balken", true, false) as ProgressBar
	check(bar != null and _style_of(bar, "fill").bg_color == UiTokens.TEAL and is_equal_approx(bar.value, 60.0) and is_equal_approx(bar.max_value, 100.0), "Rechte Spalte: Spritbalken in TEAL, 60 von 100")
	var card_style: StyleBoxFlat = _style_of(step_card as Control, "panel")
	check(card_style.bg_color == UiTokens.SURFACE_1 and card_style.corner_radius_top_left == UiTokens.RADIUS and card_style.shadow_size > 0 and is_equal_approx(card_style.shadow_offset.y, 2.0) and is_equal_approx(card_style.shadow_color.a, 0.35), "Rechte Spalte: Tafel SURFACE_1, Ecke 4, Schatten 0/2/8 Schwarz 35 %")
	check(_style_of(ship_button, "normal").border_color == UiTokens.LINE and card_style.border_width_left == 0, "Rechte Spalte: nur die Schiffskarte hat einen Rand")
	var seats: Control = ship.find_child("Plaetze", true, false) as Control
	var fuel_row: Control = ship.find_child("Sprit", true, false) as Control
	check(seats != null and fuel_row != null and ship.get_global_rect().encloses(seats.get_global_rect()) and ship.get_global_rect().encloses(fuel_row.get_global_rect()) and ship.size.y > 80.0, "Schiffskarte: Tafel umschließt Sprit und Plätze (Höhe %d)" % int(ship.size.y))
	check(ship_button.get_global_rect().is_equal_approx(ship.get_global_rect()), "Schiffskarte: Klickknopf deckt die ganze Tafel")
	ship_button.pressed.emit()
	check(ship_seen.size() == 1 and ship_seen[0] == "e1", "Rechte Spalte: ship_pressed")
	check(int(side.call("step_count")) == 2 and String(side.call("step_title_text")) == "Mondbasis vorbereiten", "Rechte Spalte: Schritte gesetzt")
	side.call("set_ships", [{"id": "e1", "name": "Entermesser 1", "state": "am Boden", "seats_compact": "0 von 8"}], true)
	await _frames(3)
	var compact_card: PanelContainer = side.call("ship_card", "e1")
	check(compact_card.find_child("Balken", true, false) == null and compact_card.find_child("Plaetze", true, false) == null and compact_card.size.y < 70.0 and (compact_card.find_child("Zustand", true, false) as Label).text == "am Boden · 0 von 8", "Schiffskarte kompakt: eine Zeile mit Zustand und Plätzen (Höhe %d)" % int(compact_card.size.y))
	side.call("set_ships", [{"id": "e1", "name": "Entermesser 1", "state": "am Boden", "fuel": 60, "fuel_max": 100, "seats_text": "0 von 8 belegt, kein Pilot"}])
	side.call("set_step", "Kampagne", "Titel", [{"text": "Als Nächstes: X", "plain": true}])
	await _frames(2)
	check(step_card.find_child("Haken", true, false) == null, "Auftragskarte: Schritt ohne Kästchen (plain)")
	side.call("set_step", "Kampagne · Schritt 1 von 7", "Mondbasis vorbereiten", [{"text": "Zwei Personen ausrüsten", "done": true}, {"text": "Satellitenauftrag annehmen", "done": false}])
	await _frames(2)
	check(step_card.find_children("Haken", "Panel", true, false).size() == 2, "Auftragskarte: abhakbare Schritte mit Kästchen")
	# Funk
	var texts: Array[String] = side.call("radio_texts")
	check(texts.size() == 3 and texts[0] == "fünf" and texts[2] == "drei", "Funk: zeigt die letzten drei, die neueste oben (%s)" % str(texts))
	check(is_equal_approx(radio.size.x, 320.0) and is_equal_approx(radio.get_global_rect().end.x, _stage.size.x - 16.0) and is_equal_approx(radio.get_global_rect().end.y, _stage.size.y - 16.0), "Funk: 320 breit, rechts 16, unten 16 (%s)" % str(radio.get_global_rect()))
	side.call("set_bottom_inset", 120)
	await _frames(2)
	check(is_equal_approx(radio.get_global_rect().end.y, _stage.size.y - 136.0), "Funk: mit Band unten 136 (%s)" % str(radio.get_global_rect().end.y))
	side.call("set_radio_lines", [{"time": "23:00", "text": "eins"}])
	check((side.call("radio_texts") as Array).size() == 1, "Funk: auch weniger als drei Zeilen")
	# Einklappen
	var step_toggle: Button = side.call("step_toggle_button")
	step_toggle.pressed.emit()
	await _frames(2)
	check(bool(side.call("is_step_collapsed")) and not (step_card.find_child("Schritte", true, false) as Control).visible, "Auftragskarte: einklappen blendet die Schritte aus")
	step_toggle.pressed.emit()
	await _frames(1)
	check(not bool(side.call("is_step_collapsed")) and (step_card.find_child("Schritte", true, false) as Control).visible, "Auftragskarte: aufklappen zeigt sie wieder")
	# Teile einzeln ausblendbar
	for part: String in ["step", "ships", "radio"]:
		side.call("set_part_visible", part, false)
		var states: Dictionary = {"step": step_card.visible, "ships": ships_box.visible, "radio": radio.visible}
		var hidden_only: bool = true
		for other: String in states.keys():
			if other == part and bool(states[other]):
				hidden_only = false
			if other != part and not bool(states[other]):
				hidden_only = false
		check(hidden_only and not bool(side.call("part_visible", part)), "Rechte Spalte: Teil %s lässt sich einzeln ausblenden" % part)
		side.call("set_part_visible", part, true)
		check(step_card.visible and ships_box.visible and radio.visible, "Rechte Spalte: Teil %s lässt sich wieder einblenden" % part)
	side.queue_free()
	await _frames(1)


# ---------------------------------------------------------------- Tafel im Schaukasten

func _rects_overlap(a: Control, b: Control) -> bool:
	return a.get_global_rect().intersects(b.get_global_rect())


## Leiste in jeder Auflösung von der Kopfzeile bis zur Unterkante, Grund INK, "Einklappen" bündig unten (Innenabstand 8).
func _check_rail_full_height(rail: Control, header: Control, label: String) -> void:
	var rect: Rect2 = rail.get_global_rect()
	var toggle: Button = rail.call("toggle_button")
	var bottom_gap: float = rect.end.y - toggle.get_global_rect().end.y
	check(is_equal_approx(rect.position.y, header.size.y) and is_equal_approx(rect.end.y, float(root.size.y)), "Leiste %s: von der Kopfzeile bis zur Unterkante (%s)" % [label, str(rect)])
	check(is_equal_approx(bottom_gap, 8.0), "Leiste %s: Einklappen sitzt unten bündig, Innenabstand 8 (%s)" % [label, str(bottom_gap)])
	check(_style_of(rail, "panel").bg_color == UiTokens.INK, "Leiste %s: Grund INK" % label)


func _check_board() -> void:
	_stage.visible = false
	var board := (load("res://scripts/ui/ui_schaukasten.gd") as GDScript).new() as Control
	board.set("shell_only", true)
	root.add_child(board)
	await _frames(4)
	var rail: Control = board.get("_shell_rail") as Control
	var drawer: Control = board.get("_shell_drawer") as Control
	var band: Control = board.get("_shell_band") as Control
	var people: Control = board.get("_shell_people") as Control
	var side: Control = board.get("_shell_side") as Control
	var header: Control = board.get("_shell_header") as Control
	check(rail != null and drawer != null and band != null and people != null and side != null and header != null, "Tafel shell: baut sich (Kopfzeile, Leiste, Fenster, Band, Leute, rechte Spalte)")
	var map: Control = board.find_child("Karte", true, false) as Control
	check(map != null and map.get_global_rect().size.is_equal_approx(Vector2(root.size)) and (map as ColorRect).color == UiTokens.MAP_PLANET_ROCK, "Tafel shell: Karte randlos über das ganze Bild")
	# E1a
	board.call("shell_apply_state", "e1a")
	await _frames(4)
	check(bool(rail.call("is_collapsed")) and is_equal_approx(rail.size.x, 48.0) and not bool(drawer.call("is_open")), "Tafel E1a: Leiste zu (48), kein Fenster offen")
	_check_rail_full_height(rail, header, "1920")
	check(not band.visible and String(people.call("selected_id")).is_empty(), "Tafel E1a: nichts gewählt, Band weg")
	check(is_equal_approx(header.size.y, 32.0) and is_equal_approx(header.size.x, float(root.size.x)), "Tafel E1a: Kopfzeile 32 hoch, ganze Breite")
	check(is_equal_approx(people.get_global_rect().end.y, float(root.size.y) - 16.0) and is_equal_approx(people.global_position.x, 48.0 + 16.0), "Tafel E1a: Leute-Karten links Leistenbreite + 16, unten 16")
	var radio: Control = side.call("radio_card")
	check(is_equal_approx(radio.get_global_rect().end.y, float(root.size.y) - 16.0) and (side.call("radio_texts") as Array).size() == 2, "Tafel E1a: Funk mit zwei Zeilen unten 16")
	# E1b
	board.call("shell_apply_state", "e1b")
	await _frames(4)
	check(not bool(rail.call("is_collapsed")) and is_equal_approx(rail.size.x, 208.0), "Tafel E1b: Leiste auf (208)")
	check(bool(drawer.call("is_open")) and String(drawer.call("current_kind")) == "floating", "Tafel E1b: Smart Mobile als schwebendes Gerät")
	check(band.visible and String(people.call("selected_id")) == "av", "Tafel E1b: Person gewählt, Band sichtbar")
	check(is_equal_approx(band.global_position.x, 208.0) and is_equal_approx(band.get_global_rect().end.x, float(root.size.x)) and is_equal_approx(band.size.y, 120.0) and is_equal_approx(band.get_global_rect().end.y, float(root.size.y)), "Tafel E1b: Band von der Leistenkante bis zum rechten Rand, 120 hoch (%s)" % str(band.get_global_rect()))
	check(is_equal_approx(people.get_global_rect().end.y, float(root.size.y) - 136.0) and is_equal_approx(radio.get_global_rect().end.y, float(root.size.y) - 136.0), "Tafel E1b: Leute-Karten und Funk mit Band unten 136")
	var device: Control = drawer.call("device_panel")
	check(is_equal_approx(device.global_position.x, 208.0 + 16.0) and is_equal_approx(device.global_position.y, 48.0) and is_equal_approx(device.size.x, 520.0), "Tafel E1b: Gerät links Leistenbreite + 16, oben 48, 520 breit (%s)" % str(device.get_global_rect()))
	var tiles: Array[String] = band.call("command_ids")
	check(tiles.size() == 9 and not bool(band.call("command_enabled", "aussteigen")) and not bool(band.call("command_enabled", "aufwecken")), "Tafel E1b: neun Kacheln, Aussteigen und Aufwecken gesperrt")
	check(is_equal_approx(side.call("step_card").get_global_rect().end.x, float(root.size.x) - 16.0), "Tafel E1b: rechte Spalte rechts 16")
	# 1280 x 720
	root.size = Vector2i(1280, 720)
	root.content_scale_size = Vector2i(1280, 720)
	await _frames(3)
	board.call("shell_apply_state", "e1b")
	await _frames(4)
	var vp: Rect2 = Rect2(Vector2.ZERO, Vector2(root.size))
	_check_rail_full_height(rail, header, "E1b 1280")
	check(vp.encloses(device.get_global_rect()) and vp.encloses(band.get_global_rect()) and vp.encloses(people.get_global_rect()) and vp.encloses(side.call("step_card").get_global_rect()) and vp.encloses(radio.get_global_rect()), "Tafel E1b 1280: nichts ragt aus dem Bild")
	check(not _rects_overlap(device, people) and not _rects_overlap(device, band), "Tafel E1b 1280: Gerät überlappt weder Leute-Karten noch Band (Gerät %s, Leute %s)" % [str(device.get_global_rect()), str(people.get_global_rect())])
	check(not _rects_overlap(device, side.call("step_card")) and not _rects_overlap(side.call("step_card"), radio) and not _rects_overlap(side.call("ships_box"), radio), "Tafel E1b 1280: rechte Spalte überlappt weder Gerät noch Funk")
	check(not _rects_overlap(people, band) and not _rects_overlap(radio, band), "Tafel E1b 1280: Leute-Karten und Funk stehen über dem Band")
	board.call("shell_apply_state", "e1a")
	await _frames(4)
	check(bool(rail.call("is_collapsed")) and not bool(drawer.call("is_open")) and not band.visible and is_equal_approx(people.get_global_rect().end.y, 704.0), "Tafel E1a 1280: Leiste zu, Fenster zu, Band weg, Leute unten 16")
	check(vp.encloses(side.call("step_card").get_global_rect()) and not _rects_overlap(side.call("ships_box"), radio), "Tafel E1a 1280: rechte Spalte vollständig im Bild, ohne Überlappung")
	_check_rail_full_height(rail, header, "E1a 1280")
	root.size = Vector2i(1920, 1080)
	root.content_scale_size = Vector2i(1920, 1080)
	board.queue_free()
	_stage.visible = true
	_reset_rail_state(false)
	await _frames(2)


# ---------------------------------------------------------------- Quelltext

func _check_sources() -> void:
	var patterns: Dictionary = {
		"Color(\"…\")": r'Color\("',
		"StyleBoxFlat.new": r"StyleBoxFlat\.new",
		"feste Eckradien": r"corner_radius[a-z_]* *[=(] *[0-9]+|set_corner_radius_all\( *[0-9]+",
		"feste Schriftgröße": r'font_size"?, *[1-9][0-9]*',
	}
	var files: PackedStringArray = DirAccess.get_files_at(SHELL_DIR)
	var counted: int = 0
	for file_name: String in files:
		if not file_name.ends_with(".gd"):
			continue
		counted += 1
		var text: String = FileAccess.get_file_as_string(SHELL_DIR + file_name)
		for label: String in patterns.keys():
			var regex := RegEx.new()
			regex.compile(String(patterns[label]))
			var hits: int = regex.search_all(text).size()
			check(hits == 0, "%s: kein %s (%d)" % [file_name, label, hits])
	check(counted >= 8, "Quelltext: %d Dateien in scripts/ui/shell geprüft" % counted)

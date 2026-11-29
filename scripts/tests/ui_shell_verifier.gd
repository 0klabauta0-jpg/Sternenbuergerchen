extends SceneTree
## Prüfer Rahmen-Bausteine (Paket O5a), kopflos: Kopfzeile, Leiste, Schublade, Band.
## - Kopfzeile: Pfad, Zahlen, Speicherzeit, Lagen-Umschalter (unsichtbar bei 0/1 Eintrag, sichtbar bei 2), Hilfe-Signal, Breite passt in 1280.
## - Leiste: 48/208 Breite, geteilter Zustand geht auf neue Instanz über, genau ein Eintrag markiert, entry_pressed.
## - Schublade: nur eine offen, Ersetzen, Umschalten bei gleicher Kennung, Inhalt unverändert zurück an alte Stelle, Esc.
##   Klick-Durchlass: (1) Kette der mouse_filter, (2) Geometrie (kein klickfangendes Control außerhalb des Feldes),
##   (3) echte Eingabe: Viewport.push_input mit Mausbewegung + Klick; ein Button unter der Schublade bekommt den Klick neben
##   dem Feld, nicht aber den Klick im Feld.
## - Band: ohne Auswahl unsichtbar und klickdurchlässig, mit Auswahl sichtbar.
## - Quelltext in scripts/ui/shell: kein Color("…"), kein StyleBoxFlat.new, keine festen Radien, keine festen Schriftgrößen.
## Schreibt nichts. Ausgabe: UI_SHELL passed=N failed=M
const HEADER: GDScript = preload("res://scripts/ui/shell/ui_shell_header.gd")
const RAIL: GDScript = preload("res://scripts/ui/shell/ui_shell_rail.gd")
const DRAWER: GDScript = preload("res://scripts/ui/shell/ui_shell_drawer.gd")
const BAND: GDScript = preload("res://scripts/ui/shell/ui_shell_band.gd")
const NAV_ICONS: GDScript = preload("res://scripts/ui/homebase_navigation_icons.gd")
const SHELL_DIR: String = "res://scripts/ui/shell/"

var passed: int = 0
var failed: int = 0
var _stage: Control = null
var _log: Array[String] = []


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
	_check_header()
	await _check_rail()
	await _check_drawer()
	await _check_band()
	await _check_board()
	_check_sources()
	UiMotion.set_reduced(false)
	print("UI_SHELL passed=%d failed=%d" % [passed, failed])
	quit(0 if failed == 0 else 1)


# ---------------------------------------------------------------- Kopfzeile

func _check_header() -> void:
	var header: Control = HEADER.new()
	_stage.add_child(header)
	header.call("set_location_path", PackedStringArray(["Börner", "Asterholm", "Heimatbasis"]))
	check(String(header.call("path_text")) == "Börner / Asterholm / Heimatbasis", "Kopfzeile: Pfad gesetzt")
	header.call("set_stats", {"credits": 12450, "people_base": 7, "people_away": 3, "ships_base": 2, "ships_away": 1, "fuel": 640, "fuel_max": 1000})
	check(String(header.call("stat_text", "credits")) == "12450 Cr", "Kopfzeile: Credits")
	check(String(header.call("stat_text", "people")) == "7 Basis, 3 weg", "Kopfzeile: Personal Basis/weg")
	check(String(header.call("stat_text", "ships")) == "2 Basis, 1 weg", "Kopfzeile: Schiffe Basis/weg")
	check(String(header.call("stat_text", "fuel")) == "640 / 1000", "Kopfzeile: Treibstoff mit Höchstwert")
	header.call("set_stats", {"credits": 5})
	check(String(header.call("stat_text", "fuel")).is_empty() and String(header.call("stat_text", "credits")) == "5 Cr", "Kopfzeile: fehlende Schlüssel werden nicht gezeigt")
	header.call("set_stats", {"credits": 12450, "people_base": 7, "people_away": 3, "ships_base": 2, "ships_away": 1, "fuel": 640, "fuel_max": 1000})
	header.call("set_saved_time", "Gespeichert 23:10")
	check(String(header.call("saved_text")) == "Gespeichert 23:10", "Kopfzeile: Speicherzeit")
	var saved: Label = header.find_child("Gespeichert", true, false) as Label
	check(saved != null and saved.visible, "Kopfzeile: Speicherzeit sichtbar")
	# Ohne Lagen-Umschalter (der Normalfall): mindestens bis 1280 breit mit eingeklappter Leiste (1280 - 48).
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
	(header.call("help_button") as Button).pressed.emit()
	check(help_count[0] == 1, "Hilfeknopf meldet help_requested")
	check((header.call("help_button") as Button).text == "Hilfe", "Hilfeknopf trägt das Wort Hilfe")
	print("INFO Kopfzeile Mindestbreite mit Beispieldaten ohne / mit 2 Lagen: %d / %d" % [int(base_width), int(header.get_combined_minimum_size().x)])
	check(header.custom_minimum_size.y == float(UiTokens.H_PRIMARY + UiTokens.SPACE_8), "Kopfzeile: Höhe aus H_PRIMARY")
	header.queue_free()


# ---------------------------------------------------------------- Leiste

func _check_rail() -> void:
	_reset_rail_state(false)
	var rail: Control = RAIL.new()
	_stage.add_child(rail)
	var seen: Array[String] = []
	rail.connect("entry_pressed", func(id: String) -> void: seen.append(id))
	for entry: Array in [["a", "base", "Basis", ""], ["b", "personnel", "Personal", "7"], ["c", "map", "Sternkarte", ""]]:
		rail.call("add_entry", String(entry[0]), NAV_ICONS.get_icon(String(entry[1])), String(entry[2]), String(entry[3]))
	await _frames(2)
	check(not bool(rail.call("is_collapsed")) and int(rail.call("current_width")) == 208, "Leiste: ausgeklappt = 208")
	check(is_equal_approx(rail.size.x, 208.0), "Leiste: Breite tatsächlich 208 (%d)" % int(rail.size.x))
	check(NAV_ICONS.get_icon("nav_collapse") != null and NAV_ICONS.get_icon("nav_expand") != null, "Icons nav_collapse / nav_expand vorhanden")
	check(String(rail.call("badge_text", "b")) == "7", "Leiste: Abzeichen gesetzt")
	rail.call("set_badge", "a", "Neu")
	check(String(rail.call("badge_text", "a")) == "Neu", "Leiste: set_badge")
	# Auswahl
	rail.call("set_active", "b")
	check(bool(rail.call("is_marked", "b")) and not bool(rail.call("is_marked", "a")) and not bool(rail.call("is_marked", "c")), "Leiste: set_active markiert nur b")
	rail.call("set_active", "a")
	var marked: int = 0
	for id: String in rail.call("entry_ids"):
		if bool(rail.call("is_marked", id)):
			marked += 1
	check(marked == 1 and String(rail.call("active_id")) == "a", "Leiste: genau ein Eintrag markiert (a)")
	rail.call("set_active", "gibtsnicht")
	check(String(rail.call("active_id")).is_empty(), "Leiste: unbekannte Kennung = keine Markierung")
	rail.call("set_active", "c")
	# Signal
	(rail.call("entry_button", "b") as Button).pressed.emit()
	check(seen.size() == 1 and seen[0] == "b", "Leiste: entry_pressed feuert mit Kennung")
	# Einklappen
	rail.call("toggle_collapsed")
	await _frames(2)
	check(bool(rail.call("is_collapsed")) and int(rail.call("current_width")) == 48, "Leiste: eingeklappt = 48")
	check(is_equal_approx(rail.size.x, 48.0), "Leiste: Breite tatsächlich 48 (%d)" % int(rail.size.x))
	check((rail.call("entry_button", "b") as Button).tooltip_text.begins_with("Personal"), "Leiste: eingeklappt hat Tooltip mit dem Namen")
	# Zustand geht auf neue Instanz über
	var rail2: Control = RAIL.new()
	_stage.add_child(rail2)
	rail2.call("add_entry", "a", NAV_ICONS.get_icon("base"), "Basis")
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


# ---------------------------------------------------------------- Schublade

func _mouse_blockers_outside(node: Node, panel_rect: Rect2, point: Vector2, result: Array[String]) -> void:
	for child: Node in node.get_children():
		if child is Control:
			var control := child as Control
			if control.visible and control.mouse_filter != Control.MOUSE_FILTER_IGNORE and control.get_global_rect().has_point(point):
				result.append(str(control.name))
		_mouse_blockers_outside(child, panel_rect, point, result)


func _check_drawer() -> void:
	# Spielfeld darunter: ein Button über die ganze Fläche; darüber die Schublade als Überlagerung.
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
	var drawer: Control = DRAWER.new()
	_stage.add_child(drawer)
	var closed_ids: Array[String] = []
	drawer.connect("closed", func(id: String) -> void: closed_ids.append(id))
	await _frames(2)
	var panel: Control = drawer.call("panel")
	check(not bool(drawer.call("is_open")) and String(drawer.call("current_id")).is_empty(), "Schublade: anfangs zu")
	check(drawer.mouse_filter == Control.MOUSE_FILTER_IGNORE and panel.mouse_filter == Control.MOUSE_FILTER_IGNORE and not panel.visible, "Schublade zu: Wurzel und Feld klickdurchlässig, Feld unsichtbar")
	var flags_before: int = content_a.size_flags_horizontal
	var anchor_before: float = content_a.anchor_right
	var offset_before: float = content_a.offset_left
	drawer.call("open", "a", content_a, 300, "Personal")
	await _frames(2)
	check(bool(drawer.call("is_open")) and String(drawer.call("current_id")) == "a", "Schublade: open(a) öffnet")
	check(drawer.is_ancestor_of(content_a) and content_a.get_parent() != origin, "Schublade: Inhalt a liegt in der Schublade")
	check(is_equal_approx(panel.size.x, 300.0) and is_equal_approx(panel.global_position.x, 0.0), "Schublade: Feld 300 breit am linken Rand (%s)" % str(panel.get_global_rect()))
	# Nur eine offen
	drawer.call("open", "b", content_b, 300)
	await _frames(1)
	check(String(drawer.call("current_id")) == "b" and drawer.is_ancestor_of(content_b), "Schublade: open(b) ersetzt a durch b")
	check(content_a.get_parent() == origin and not drawer.is_ancestor_of(content_a) and content_a.get_index() == 0, "Schublade: Inhalt a ist zurück beim alten Elternknoten, an alter Stelle")
	check(content_a.size_flags_horizontal == flags_before and is_equal_approx(content_a.anchor_right, anchor_before) and is_equal_approx(content_a.offset_left, offset_before), "Schublade: Inhalt a kommt unverändert zurück (Flags, Anker, Offset)")
	check(closed_ids.is_empty(), "Schublade: Ersetzen meldet kein closed")
	# Umschalten bei gleicher Kennung
	drawer.call("open", "b", content_b, 300)
	check(not bool(drawer.call("is_open")) and closed_ids.size() == 1 and closed_ids[0] == "b", "Schublade: open mit gleicher Kennung schließt (umschalten), closed(b)")
	check(content_b.get_parent() == origin and content_b.get_index() == 1, "Schublade: close gibt Inhalt b an alte Stelle zurück")
	check(not content_b.is_queued_for_deletion(), "Schublade: Inhalt wird nicht freigegeben")
	# Esc
	drawer.call("open", "a", content_a, 300)
	await _frames(1)
	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.physical_keycode = KEY_ESCAPE
	escape.pressed = true
	root.push_input(escape, true)
	await _frames(1)
	check(not bool(drawer.call("is_open")) and closed_ids.size() == 2 and closed_ids[1] == "a", "Schublade: Esc schließt")
	check(content_a.get_parent() == origin, "Schublade: nach Esc ist Inhalt a zurück")
	var escape_menu: Node = root.get_node_or_null("GlobalEscapeMenu")
	check(escape_menu == null or not bool(escape_menu.call("is_overlay_open")), "Schublade: Esc wurde verbraucht, das Spielmenü ging nicht zusätzlich auf")
	# Schließen-Knopf
	drawer.call("open", "a", content_a, 300)
	await _frames(1)
	((panel.find_child("Schliessen", true, false)) as Button).pressed.emit()
	check(not bool(drawer.call("is_open")) and closed_ids.size() == 3, "Schublade: Schließen-Knopf schließt")
	# Klick-Durchlass
	drawer.call("open", "a", content_a, 300)
	await _frames(3)
	check(drawer.mouse_filter == Control.MOUSE_FILTER_IGNORE and panel.mouse_filter == Control.MOUSE_FILTER_STOP, "Schublade offen: Wurzel IGNORE, nur das Feld STOP")
	var outside: Vector2 = Vector2(700, 300)
	var inside: Vector2 = Vector2(100, 300)
	var blockers_outside: Array[String] = []
	_mouse_blockers_outside(drawer, panel.get_global_rect(), outside, blockers_outside)
	check(blockers_outside.is_empty(), "Schublade: kein klickfangendes Control neben dem Feld (%s)" % str(blockers_outside))
	var blockers_inside: Array[String] = []
	_mouse_blockers_outside(drawer, panel.get_global_rect(), inside, blockers_inside)
	check(not blockers_inside.is_empty(), "Schublade: im Feld fängt sie Klicks")
	var panel_clicks: Array[int] = [0]
	panel.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
			panel_clicks[0] += 1)
	await _click(outside)
	check(base_clicks[0] == 1, "Klick neben die offene Schublade kommt beim Spielfeld an (%d)" % base_clicks[0])
	await _click(inside)
	check(base_clicks[0] == 1 and panel_clicks[0] == 1, "Klick ins Feld bleibt in der Schublade (Spielfeld %d, Feld %d)" % [base_clicks[0], panel_clicks[0]])
	drawer.call("close")
	await _frames(1)
	await _click(inside)
	check(base_clicks[0] == 2, "Nach dem Schließen kommt auch der Klick an der alten Stelle beim Spielfeld an (%d)" % base_clicks[0])
	# rechts andocken
	drawer.set("dock_right", true)
	drawer.call("open", "a", content_a, 300)
	await _frames(2)
	check(is_equal_approx(panel.get_global_rect().end.x, _stage.size.x), "Schublade: dock_right liegt am rechten Rand")
	drawer.call("close")
	drawer.queue_free()
	base.queue_free()
	origin.queue_free()


# ---------------------------------------------------------------- Band

func _check_band() -> void:
	var band: Control = BAND.new()
	_stage.add_child(band)
	await _frames(1)
	check(not band.visible and band.mouse_filter == Control.MOUSE_FILTER_IGNORE and not bool(band.call("has_selection")), "Band: ohne Auswahl unsichtbar und klickdurchlässig")
	var content := Label.new()
	content.text = "Mara Voss, bereit"
	band.call("show_selection", "Mara Voss", content)
	await _frames(1)
	check(band.visible and bool(band.call("has_selection")) and band.mouse_filter == Control.MOUSE_FILTER_STOP, "Band: mit Auswahl sichtbar")
	check(String(band.call("title_text")) == "Mara Voss" and band.is_ancestor_of(content), "Band: Titel und Inhalt gesetzt")
	band.call("clear_selection")
	await _frames(2)
	check(not band.visible and band.mouse_filter == Control.MOUSE_FILTER_IGNORE and not bool(band.call("has_selection")), "Band: nach clear_selection wieder unsichtbar und klickdurchlässig")
	check(not is_instance_valid(content) or content.is_queued_for_deletion(), "Band: clear_selection gibt den Inhalt frei (Standard)")
	var kept := Label.new()
	band.call("show_selection", "Zwei", kept)
	band.call("clear_selection", false)
	await _frames(1)
	check(not kept.is_queued_for_deletion() and kept.get_parent() == null, "Band: clear_selection(false) gibt den Inhalt dem Aufrufer zurück")
	kept.free()
	band.queue_free()


# ---------------------------------------------------------------- Tafel im Schaukasten

func _check_board() -> void:
	var board := (load("res://scripts/ui/ui_schaukasten.gd") as GDScript).new() as Control
	board.set("shell_only", true)
	root.add_child(board)
	await _frames(3)
	var rail: Control = board.get("_shell_rail") as Control
	var drawer: Control = board.get("_shell_drawer") as Control
	check(rail != null and drawer != null and bool(drawer.call("is_open")), "Tafel shell: baut sich, Schublade offen, Leiste da")
	check(not bool(rail.call("is_collapsed")) and is_equal_approx(rail.size.x, 208.0), "Tafel shell 1920: Leiste ausgeklappt (208)")
	board.call("shell_apply_variant", false)
	await _frames(3)
	check(bool(rail.call("is_collapsed")) and is_equal_approx(rail.size.x, 48.0) and not bool(drawer.call("is_open")), "Tafel shell 1280: Leiste eingeklappt (48), Schublade zu")
	board.call("shell_apply_variant", true)
	await _frames(3)
	check(not bool(rail.call("is_collapsed")) and bool(drawer.call("is_open")), "Tafel shell: zurück auf breit öffnet Schublade und Leiste")
	var band: Node = board.find_child("UiShellBand", true, false)
	check(band != null and (band as Control).visible, "Tafel shell: Band sichtbar")
	board.queue_free()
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
	check(counted >= 5, "Quelltext: %d Dateien in scripts/ui/shell geprüft" % counted)

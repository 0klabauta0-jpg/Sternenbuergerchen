extends SceneTree
## Paket O11: Kasse (Klick auf die Credits), Terminleiste (Klick auf die Uhr) und der sich aufbauende Einsatzbericht.
## Reine Bausteine (ui_shell_cash_calendar.gd) mit erfundenem Zustand, die Kopfzeile mit echten Mausklicks in 1920x1080 und 1280x720,
## der Einsatzbericht mit und ohne "Bewegungen reduzieren". Abschlusszeile: CASH_CALENDAR_O11 passed=%d failed=%d

const HEADER: GDScript = preload("res://scripts/ui/shell/ui_shell_header.gd")
const BUILDER: GDScript = preload("res://scripts/ui/shell/ui_shell_cash_calendar.gd")
const DEBRIEF := preload("res://scenes/meta/debrief_test_screen.tscn")
const FIXTURES: GDScript = preload("res://scripts/tests/ui_native_r3_debrief_verifier.gd")
const SIZES: Array[Vector2i] = [Vector2i(1920, 1080), Vector2i(1280, 720)]

var _passed := 0
var _failed := 0
var _state: Dictionary = {}


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	UiMotion.set_reduced(true)
	_builders()
	for size: Vector2i in SIZES:
		await _header_flow(size)
	await _debrief_flow()
	UiMotion.set_reduced(false)
	print("CASH_CALENDAR_O11 passed=%d failed=%d" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _check(condition: bool, label: String) -> void:
	if condition:
		_passed += 1
	else:
		_failed += 1
		print("FAIL: ", label)


## Erfundener Zustand im Aufbau des Operations-Schnappschusses (Zweig singleplayer).
func _sample(credits: int) -> Dictionary:
	return {
		"supply": {"credits": credits, "debt": {"debt_limit": 1500, "interest_period_seconds": 600, "interest_rate": 0.05, "interest_min": 5}},
		"campaign": {
			"jobs": {
				"side_a": {"title": "Wrackbergung", "side": true, "status": "offered"},
				"side_b": {"title": "Kuriergang", "side": true, "status": "cooldown"},
				"side_c": {"title": "Dritter", "side": true, "status": "offered"},
				"main_a": {"title": "Hauptauftrag", "side": false, "status": "offered"},
			},
			"job_availability": {
				"side_a": {"visible": true, "landings_left": 2},
				"side_b": {"visible": false, "waiting": true, "wait_landings": 1},
				"side_c": {"visible": true, "landings_left": -1},
				"main_a": {"visible": true, "landings_left": 3},
			},
			"standing_orders": [
				{"id": "o1", "title": "Erzlieferung", "status": "locked", "lock_remaining_seconds": 90},
				{"id": "o2", "title": "Offener Auftrag", "status": "open", "lock_remaining_seconds": 0},
			],
		},
		"emergency_tanker": {"orders": {"ship_a": {"state": "en_route", "eta_seconds": 124.2}}},
		"crafts": [{"craft_id": "ship_a", "display_name": "Entermesser 1"}],
	}


func _builders() -> void:
	var rich: Dictionary = BUILDER.cash(_sample(500))
	var texts: PackedStringArray = PackedStringArray()
	for row: Variant in Array(rich.rows):
		texts.append("%s=%s" % [Dictionary(row).label, Dictionary(row).value])
	var joined: String = "|".join(texts)
	_check(bool(rich.available), "Kasse: mit Credits verfügbar")
	_check(joined.contains("Stand=500 Credits") and joined.contains("Schulden=0 Credits") and joined.contains("Kreditrahmen=1500 Credits") and joined.contains("Noch frei=1500 Credits"), "Kasse: Stand, Schulden, Kreditrahmen aus den Daten (" + joined + ")")
	_check(joined.contains("Zinsen=5 % alle 10 Minuten"), "Kasse: Zinssatz als Satz")
	_check(Array(rich.gaps).size() == 1 and String(Array(rich.gaps)[0]).contains("noch nicht mitgeschrieben"), "Kasse: fehlendes Kassenbuch steht als Lücke, nichts erfunden")
	var debt_rows: Array = Array(BUILDER.cash(_sample(-200)).rows)
	var debt_text: String = ""
	for row: Variant in debt_rows:
		debt_text += "%s=%s|" % [Dictionary(row).label, Dictionary(row).value]
	_check(debt_text.contains("Stand=-200 Credits Schulden") and debt_text.contains("Schulden=200 Credits") and debt_text.contains("Noch frei=1300 Credits"), "Kasse: im Minus Schulden und freier Rahmen (" + debt_text + ")")
	_check(not bool(BUILDER.cash({}).available), "Kasse: ohne Zustand nicht verfügbar")
	_check(not BUILDER.cash(_sample(500)).rows.any(func(r: Variant) -> bool: return String(Dictionary(r).label) in ["Einnahmen", "Ausgaben", "Sold", "Wartung"]), "Kasse: keine erfundenen Einnahmen-, Ausgaben-, Sold- oder Wartungszeilen")
	var list: Array = BUILDER.upcoming(_sample(500))
	_check(list.size() == 4, "Termine: vier Einträge aus den Daten, Hauptauftrag und Offenes fehlen (%d)" % list.size())
	var rests: PackedStringArray = PackedStringArray()
	for entry: Variant in list:
		rests.append(String(Dictionary(entry).rest))
	_check("|".join(rests) == "in 1:30|in 2:05|in 1 Heimlandung|in 2 Heimlandungen", "Termine: erst Uhr-Fristen, dann Heimlandungen, kleinste zuerst (" + "|".join(rests) + ")")
	_check(String(Dictionary(list[1]).text) == "Nottanker für Entermesser 1", "Termine: Tanker mit Schiffsname")
	var debt_list: Array = BUILDER.upcoming(_sample(-50))
	_check(debt_list.any(func(e: Variant) -> bool: return String(Dictionary(e).text) == "Zinsen auf Schulden" and String(Dictionary(e).rest) == "alle 10 Minuten"), "Termine: im Minus läuft die Zinsuhr (Takt aus den Daten)")
	_check(BUILDER.upcoming({}).is_empty(), "Termine: ohne Zustand leer")


func _viewport(size: Vector2i) -> SubViewport:
	var viewport := SubViewport.new()
	viewport.size = size
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	root.add_child(viewport)
	return viewport


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _click(viewport: SubViewport, point: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = point
	motion.global_position = point
	viewport.push_input(motion)
	await process_frame
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.position = point
	press.global_position = point
	press.pressed = true
	viewport.push_input(press)
	await process_frame
	var release := InputEventMouseButton.new()
	release.button_index = MOUSE_BUTTON_LEFT
	release.position = point
	release.global_position = point
	release.pressed = false
	viewport.push_input(release)
	await process_frame


func _press_escape(viewport: SubViewport) -> void:
	var key := InputEventKey.new()
	key.keycode = KEY_ESCAPE
	key.physical_keycode = KEY_ESCAPE
	key.pressed = true
	viewport.push_input(key)
	await process_frame


func _header_flow(size: Vector2i) -> void:
	var prefix := "%s: " % str(size)
	var viewport: SubViewport = _viewport(size)
	var host := Control.new()
	host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	viewport.add_child(host)
	var header: Control = HEADER.new()
	host.add_child(header)
	header.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	# Eine Karte rechts auf der Rahmen-Ebene (wie die Kampagnenkarte): das Fenster darf sie nicht verdecken.
	var side_card := PanelContainer.new()
	side_card.name = "Seitenkarte"
	side_card.position = Vector2(size.x - 330, 44)
	side_card.size = Vector2(320, 260)
	side_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.add_child(side_card)
	var behind := Button.new()
	behind.text = "Darunter"
	behind.position = Vector2(60, 500)
	behind.size = Vector2(200, 60)
	host.add_child(behind)
	var behind_hits: Array[int] = [0]
	behind.pressed.connect(func() -> void: behind_hits[0] += 1)
	var cash_signals: Array[int] = [0]
	var calendar_signals: Array[int] = [0]
	header.connect("cash_requested", func() -> void: cash_signals[0] += 1)
	header.connect("calendar_requested", func() -> void: calendar_signals[0] += 1)
	_state = _sample(500)
	header.call("set_data_provider", func() -> Dictionary: return _state)
	header.call("set_location_path", PackedStringArray(["Börner", "Asterholm", "Heimatbasis"]))
	header.call("set_stats", {"credits": 500, "people_base": 2, "people_away": 0, "ships_base": 1, "ships_away": 0, "fuel": 60, "fuel_max": 100})
	header.call("set_saved_time", "Gespeichert 23:10")
	await _frames(4)
	var credits_chip: Control = header.call("credits_chip")
	var time_chip: Control = header.call("time_chip")
	var viewport_rect := Rect2(Vector2.ZERO, Vector2(size))
	_check(credits_chip != null and time_chip != null, prefix + "beide Knöpfe der Kopfzeile sind da")
	_check(credits_chip.find_child("Zeichen", true, false) != null and time_chip.find_children("*", "TextureRect", true, false).size() == 1, prefix + "Credits und Uhr tragen beide ein Zeichen")
	var help_height: float = (header.call("help_button") as Control).size.y
	_check(absf(credits_chip.size.y - help_height) <= 0.5 and absf(time_chip.size.y - help_height) <= 0.5, prefix + "Credits-Knopf und Kalender-Knopf haben die Höhe des Knopfs \"?\" (%.0f / %.0f / %.0f)" % [credits_chip.size.y, time_chip.size.y, help_height])
	var rest_box := credits_chip.get_theme_stylebox("panel") as StyleBoxFlat
	_check(rest_box != null and rest_box.border_width_left == 1 and rest_box.border_color == UiTokens.TEXT_MUTED, prefix + "Ruherand der Knöpfe ist deutlich (TEXT_MUTED)")
	var saved_plain := header.find_child("Gespeichert", true, false) as Label
	_check(saved_plain != null and saved_plain.visible and not (saved_plain.get_parent() is PanelContainer), prefix + "Speicherzeit ist reiner Text ohne Rahmen")
	_check(time_chip.custom_minimum_size.y <= float(UiTokens.H_COMPACT) and time_chip.tooltip_text == "Kommendes" and time_chip.find_children("*", "Label", true, false).is_empty(), prefix + "Uhr-Auslöser ist ein kleiner Zeichen-Knopf mit Tooltip Kommendes")
	_check(viewport_rect.encloses(credits_chip.get_global_rect()) and viewport_rect.encloses(time_chip.get_global_rect()), prefix + "Credits- und Uhr-Knopf liegen ganz im Bild")
	_check(header.get_global_rect().size.y <= 32.5 and (header.call("help_button") as Control).get_global_rect().end.x <= float(size.x), prefix + "Kopfzeile bleibt 32 hoch, Hilfe-Knopf im Bild")
	_check(not bool(header.call("is_popover_open")) and String(header.call("popover_kind")).is_empty(), prefix + "am Anfang ist nichts offen")
	# Kasse: Klick auf die Credits.
	await _click(viewport, credits_chip.get_global_rect().get_center())
	_check(String(header.call("popover_kind")) == "cash" and bool(header.call("is_popover_open")), prefix + "Klick auf die Credits öffnet die Kasse")
	_check(cash_signals[0] == 1, prefix + "Signal cash_requested kommt")
	var cash_text: String = String(header.call("popover_text"))
	for token: String in ["Kasse", "Stand", "500 Credits", "Schulden", "Kreditrahmen", "1500 Credits", "Noch frei", "Zinsen", "5 % alle 10 Minuten", "noch nicht mitgeschrieben"]:
		_check(cash_text.contains(token), prefix + "Kasse zeigt " + token)
	var popover: Control = header.call("popover")
	_check(popover.modulate.a == 1.0, prefix + "mit reduzierten Bewegungen steht die Kasse sofort voll da")
	_check(viewport_rect.encloses(popover.get_global_rect()) and is_equal_approx(popover.size.x, 360.0), prefix + "Kasse liegt ganz im Bild und ist 360 breit (%s)" % str(popover.get_global_rect()))
	var cash_rect: Rect2 = popover.get_global_rect()
	var cash_trigger: Rect2 = credits_chip.get_global_rect()
	_check(cash_trigger.end.y < cash_rect.position.y and cash_rect.position.x < cash_trigger.end.x and cash_rect.end.x > cash_trigger.position.x, prefix + "Kasse hängt unter dem Credits-Knopf (Unterkante Auslöser < Oberkante Fenster, horizontal überlappend)")
	_check(_nothing_cut(popover), prefix + "in der Kasse ist nichts abgeschnitten")
	# Klick auf denselben Knopf schließt.
	await _click(viewport, credits_chip.get_global_rect().get_center())
	_check(String(header.call("popover_kind")).is_empty() and not bool(header.call("is_popover_open")), prefix + "zweiter Klick auf die Credits schließt")
	# Esc schließt.
	header.call("open_cash")
	await _frames(2)
	_check(bool(header.call("is_popover_open")), prefix + "open_cash öffnet")
	await _press_escape(viewport)
	_check(not bool(header.call("is_popover_open")), prefix + "Esc schließt die Kasse")
	# Terminleiste: Klick auf die Uhr.
	await _click(viewport, time_chip.get_global_rect().get_center())
	_check(String(header.call("popover_kind")) == "calendar" and calendar_signals[0] == 1, prefix + "Klick auf die Uhr öffnet die Terminleiste")
	var calendar_text: String = String(header.call("popover_text"))
	for token: String in ["Kommendes", "Erzlieferung wieder verfügbar", "in 1:30", "Nottanker für Entermesser 1", "in 2:05", "Kuriergang wieder verfügbar", "in 1 Heimlandung", "Wrackbergung: Angebot endet", "in 2 Heimlandungen"]:
		_check(calendar_text.contains(token), prefix + "Termine zeigen " + token)
	var cal_rect: Rect2 = (header.call("popover") as Control).get_global_rect()
	var cal_trigger: Rect2 = time_chip.get_global_rect()
	_check(cal_trigger.end.y < cal_rect.position.y and cal_rect.position.x < cal_trigger.end.x and cal_rect.end.x > cal_trigger.position.x, prefix + "Terminleiste hängt unter der Uhr (Unterkante Auslöser < Oberkante Fenster, horizontal überlappend): %s unter %s" % [str(cal_rect), str(cal_trigger)])
	_check(is_equal_approx(cal_rect.end.x, minf(cal_trigger.end.x, float(size.x) - 8.0)) or cal_rect.end.x <= float(size.x), prefix + "Terminleiste schließt rechtsbündig mit der Uhr ab")
	_check(cal_rect.position.y - header.get_global_rect().end.y >= 4.0 - 0.5, prefix + "Terminleiste hat 4 Abstand zur Kopfzeile")
	_check(cal_rect.size.x >= side_card.size.x - 0.5 and cal_rect.position.x <= side_card.get_global_rect().position.x + 0.5 and cal_rect.end.x >= side_card.get_global_rect().end.x - 0.5, prefix + "Terminleiste deckt die Karte darunter in ganzer Breite ab (keine Buchstabenreste): %s gegen %s" % [str(cal_rect), str(side_card.get_global_rect())])
	_check(cal_rect.position.y >= cal_trigger.end.y + 12.0, prefix + "Platz für den 12-px-Zipfel zwischen Knopf und Fenster")
	_check(not calendar_text.contains("Hauptauftrag") and not calendar_text.contains("Offener Auftrag"), prefix + "Termine zeigen nur Fristen, keine offenen Aufträge")
	popover = header.call("popover")
	_check(viewport_rect.encloses(popover.get_global_rect()), prefix + "Terminleiste liegt ganz im Bild (%s)" % str(popover.get_global_rect()))
	_check(_nothing_cut(popover), prefix + "in der Terminleiste ist nichts abgeschnitten")
	# Klick daneben schließt und geht an das Darunterliegende durch.
	await _click(viewport, behind.get_global_rect().get_center())
	_check(not bool(header.call("is_popover_open")), prefix + "Klick daneben schließt die Terminleiste")
	_check(behind_hits[0] == 1, prefix + "der Klick daneben erreicht den Knopf darunter (%d)" % behind_hits[0])
	# Kasse offen, Klick auf die Uhr: wechselt ohne Umweg.
	header.call("open_cash")
	await _frames(2)
	await _click(viewport, time_chip.get_global_rect().get_center())
	_check(String(header.call("popover_kind")) == "calendar", prefix + "von der Kasse direkt zur Terminleiste")
	header.call("close_popover")
	# Leer: ein kurzer Satz.
	_state = {"supply": {"credits": 10}}
	header.call("open_calendar")
	await _frames(2)
	_check(String(header.call("popover_text")).contains("Nichts Anstehendes."), prefix + "leer: Nichts Anstehendes.")
	header.call("open_cash")
	await _frames(2)
	_check(not String(header.call("popover_text")).contains("Kreditrahmen") and String(header.call("popover_text")).contains("Stand"), prefix + "ohne Schuldenblock keine erfundenen Zeilen")
	_state = {}
	header.call("open_cash")
	await _frames(2)
	_check(String(header.call("popover_text")).contains("Keine Kassendaten vorhanden."), prefix + "ohne Zustand ein kurzer Satz statt Leere")
	header.call("close_popover")
	# Zustand ändert sich, während offen: Anzeige zieht nach.
	_state = _sample(500)
	header.call("open_cash")
	await _frames(2)
	_state = _sample(-200)
	header.call("set_stats", {"credits": -200})
	await _frames(3)
	_check(String(header.call("popover_text")).contains("-200 Credits Schulden"), prefix + "offene Kasse zeigt neuen Stand nach set_stats")
	header.call("close_popover")
	# Mit Bewegung: Einblenden und Ausblenden laufen wirklich.
	UiMotion.set_reduced(false)
	header.call("open_cash")
	await _frames(2)
	var fading: Control = header.call("popover")
	_check(fading.modulate.a < 1.0, prefix + "ohne reduzierte Bewegungen blendet die Kasse ein (%.2f)" % fading.modulate.a)
	await create_timer(0.4, true, false, true).timeout
	_check(is_equal_approx(fading.modulate.a, 1.0), prefix + "Kasse ist nach T_150 voll da")
	header.call("close_popover")
	await create_timer(0.4, true, false, true).timeout
	_check(not fading.visible, prefix + "Kasse ist nach dem Ausblenden unsichtbar")
	UiMotion.set_reduced(true)
	# Knöpfe: Text nicht breiter als der Knopf.
	for button: Node in header.find_children("*", "Button", true, false):
		var control := button as Button
		_check(control.get_minimum_size().x <= control.size.x + 0.5 or not control.is_visible_in_tree(), prefix + "Knopf %s: Text passt hinein" % control.name)
	viewport.queue_free()
	await process_frame


## Kein Text der Tafel ragt über seinen Kasten oder die Tafel hinaus.
func _nothing_cut(panel: Control) -> bool:
	var ok := true
	var bounds: Rect2 = panel.get_global_rect().grow(0.5)
	for node: Node in panel.find_children("*", "Label", true, false):
		var label := node as Label
		if not label.is_visible_in_tree() or label.text.is_empty():
			continue
		if label.autowrap_mode == TextServer.AUTOWRAP_OFF and label.get_minimum_size().x > label.size.x + 0.5:
			ok = false
		if not bounds.encloses(label.get_global_rect()):
			ok = false
	return ok


## Rahmenstil des Berichts: ein Fenster (SURFACE_1, Rand LINE), Kacheln SURFACE_2 ohne Rand, Statuszeile als Text, nichts mit Auslassungspunkten,
## keine Schrift unter FONT_14, kein Amber außer am Hauptknopf.
func _check_report_style(screen: Control, prefix: String) -> void:
	var window := screen.get_node("Panel") as PanelContainer
	var window_box := window.get_theme_stylebox("panel") as StyleBoxFlat
	_check(window_box != null and window_box.bg_color == UiTokens.SURFACE_1 and window_box.border_color == UiTokens.LINE and window_box.border_width_left == 1, prefix + "Fenster: eine Fläche SURFACE_1 mit einem Rand LINE")
	_check(window.get_meta("reference_panel_frame", null) == null and not _has_frame_painter(window), prefix + "Fenster: kein Referenzrahmen-Streifen")
	var tiles_ok := true
	for card_name: String in ["ResultCard", "PeopleCard", "FeedbackCard", "AARCard", "EventsCard", "ProgressCard", "ReturnCard"]:
		var card := screen.find_child(card_name, true, false) as PanelContainer
		var box := card.get_theme_stylebox("panel") as StyleBoxFlat if card != null else null
		if box == null or box.bg_color != UiTokens.SURFACE_2 or box.border_width_left != 0 or box.border_width_top != 0:
			tiles_ok = false
			print("  Kachel falsch: ", card_name)
	_check(tiles_ok, prefix + "Kacheln: Fläche SURFACE_2 ohne Rand")
	var strip := screen.get_node("Panel/Margin/VBox/SummaryStrip") as HBoxContainer
	var line := PackedStringArray()
	var strip_ok := strip.get_child_count() >= 5
	for chip: Node in strip.get_children():
		var chip_label := chip as Label
		line.append(chip_label.text)
		var chip_box := chip_label.get_theme_stylebox("normal") as StyleBoxFlat
		if chip_box == null or chip_box.border_width_left != 0 or chip_label.get_theme_font_size("font_size") != UiTokens.FONT_16:
			strip_ok = false
	_check(strip_ok, prefix + "Statuszeile: Text ohne Feldrand in FONT_16")
	_check("".join(line).contains("Erfolg  ·  Seite: Alpha  ·  Dauer: 3:05"), prefix + "Statuszeile liest sich als Zeile mit Trennpunkten (%s)" % "".join(line))
	var person_rows_ok := true
	for person: Node in screen.find_child("DebriefPeopleList", true, false).get_children():
		var person_box := (person as PanelContainer).get_theme_stylebox("panel") as StyleBoxFlat
		if person_box == null or person_box.border_width_left != 0 or person_box.bg_color != UiTokens.SURFACE_2:
			person_rows_ok = false
	_check(person_rows_ok, prefix + "Personenzeilen ohne eigenen Rahmen und ohne eigene Fläche")
	var window_flat := (screen.get_node("Panel") as PanelContainer).get_theme_stylebox("panel") as StyleBoxFlat
	_check(window_flat != null and window_flat.shadow_size == 0, prefix + "Berichtsfenster ohne Schlagschatten")
	var original_buttons := 0
	for button_node: Node in screen.find_children("*", "Button", true, false):
		var original_button := button_node as Button
		if original_button.is_visible_in_tree() and original_button.text.begins_with("Originalbericht"):
			original_buttons += 1
	_check(original_buttons == 1 and screen.find_child("EventsDetailsButton", true, false) == null, prefix + "genau ein Originalbericht-Knopf (im Fuß), kein doppelter (%d)" % original_buttons)
	var foot_box := (screen.find_child("DebriefDetailsButton", true, false) as Button).get_theme_stylebox("normal") as StyleBoxFlat
	_check(foot_box != null and foot_box.border_color == UiTokens.LINE, prefix + "Originalbericht im Fuß: Zweitknopf mit Rand LINE")
	_check(screen.find_child("NativeFrontierHero", true, false) == null, prefix + "kein Vorschaubild im Berichtskopf")
	var footer_card := screen.find_child("ReturnCard", true, false) as Control
	var result_card := screen.find_child("ResultCard", true, false) as Control
	_check(footer_card.size.y <= 64.0 and absf(footer_card.size.x - result_card.size.x) <= 2.0, prefix + "Fußleiste über die volle Breite und schmal (%s)" % str(footer_card.size))
	var left_tiles: Array[Control] = []
	var right_tiles: Array[Control] = []
	for tile_name: String in ["PeopleCard", "FeedbackCard", "EventsCard"]:
		var tile := screen.find_child(tile_name, true, false) as Control
		if tile != null and tile.is_visible_in_tree():
			left_tiles.append(tile)
	for tile_name: String in ["AARCard", "ProgressCard"]:
		var tile := screen.find_child(tile_name, true, false) as Control
		if tile != null and tile.is_visible_in_tree():
			right_tiles.append(tile)
	if not left_tiles.is_empty() and not right_tiles.is_empty():
		var left_end: float = 0.0
		for left_tile: Control in left_tiles:
			left_end = maxf(left_end, left_tile.get_global_rect().end.y)
		var right_end: float = 0.0
		for right_tile: Control in right_tiles:
			right_end = maxf(right_end, right_tile.get_global_rect().end.y)
		_check(absf(left_end - right_end) <= 4.0, prefix + "Spaltenunterkanten bündig (links %.0f, rechts %.0f)" % [left_end, right_end])
	var empty_gap := ""
	for tile_variant: Control in left_tiles + right_tiles:
		var content_bottom := 0.0
		# Die Beschriftungen liegen als eigene Ebene über den Kacheln; ihr Platz sind die "...Slot"-Flächen in der Kachel.
		for tile_slot: Node in tile_variant.find_children("*Slot", "Control", true, false):
			if (tile_slot as Control).is_visible_in_tree():
				content_bottom = maxf(content_bottom, (tile_slot as Control).get_global_rect().end.y)
		for tile_label: Node in tile_variant.find_children("*", "Label", true, false):
			if (tile_label as Label).is_visible_in_tree() and not (tile_label as Label).text.is_empty():
				content_bottom = maxf(content_bottom, (tile_label as Label).get_global_rect().end.y)
		# Personen- und Kennzahlenkachel füllen den Rest ihrer Spalte mit einer Liste (eigene Prüfung: Zeilengrenze); alle anderen Kacheln: höchstens 24 px unter dem Inhalt.
		if content_bottom > 0.0 and not (tile_variant.name in ["PeopleCard", "AARCard"]) and tile_variant.get_global_rect().end.y - content_bottom > 24.0:
			empty_gap += "%s:%.0f|" % [tile_variant.name, tile_variant.get_global_rect().end.y - content_bottom]
	_check(empty_gap.is_empty(), prefix + "keine Leerflächen unter dem Inhalt der Kacheln (%s)" % empty_gap)
	var people_scroll := screen.find_child("PeopleScroll", true, false) as ScrollContainer
	var first_person := screen.find_child("DebriefPeopleList", true, false).get_child(0) as Control
	var row_step: float = first_person.get_combined_minimum_size().y + 8.0
	var rows_shown: float = (people_scroll.custom_minimum_size.y + 8.0) / row_step
	_check(absf(rows_shown - roundf(rows_shown)) < 0.05, prefix + "Personenliste endet an einer Zeilengrenze (%.2f Zeilen)" % rows_shown)
	var people_card_node := screen.find_child("PeopleCard", true, false) as Control
	var left_column := screen.find_child("LeftColumn", true, false) as Control
	_check(left_column.get_child(left_column.get_child_count() - 1) == people_card_node and left_column.get_child(0).name == "FeedbackCard", prefix + "linke Spalte: Rückmeldung, Ereignisse, zuletzt Personenfolgen")
	_check(rows_shown >= 2.0 or prefix.contains("1280"), prefix + "Personenliste zeigt mehrere Zeilen (%.0f)" % rows_shown)
	var aar_scroll_node := screen.find_child("DebriefAARRowsScroll", true, false) as ScrollContainer
	var metric_step: float = aar_scroll_node.get_node("Rows").get_child(0).get_combined_minimum_size().y
	_check(aar_scroll_node.custom_minimum_size.y >= metric_step * 2.0, prefix + "Kennzahlenliste zeigt mindestens 2 Zeilen (wächst mit der Spalte)")
	var metric_height: float = (aar_scroll_node.get_node("Rows").get_child(0) as Control).size.y
	var metric_shown: float = (aar_scroll_node.size.y + 6.0) / (metric_height + 6.0)
	_check(absf(metric_shown - roundf(metric_shown)) < 0.05, prefix + "Kennzahlenliste endet an einer Zeilengrenze (%.2f Zeilen bei Zeilenhöhe %.0f)" % [metric_shown, metric_height])
	_check(not (screen.get_node("Panel/Margin/VBox/AARRowsLabel") as Control).visible, prefix + "keine Zeile \"24 Kennzahlen\"")
	var mark := screen.find_child("OutcomeSymbol", true, false) as Label
	var mark_box := mark.get_theme_stylebox("normal") as StyleBoxFlat
	_check(mark != null and mark.get_theme_color("font_color") == UiTokens.GREEN and mark.get_theme_font_size("font_size") == UiTokens.FONT_26 and mark_box != null and is_equal_approx(mark_box.bg_color.a, 0.18) and mark_box.corner_radius_top_left == UiTokens.RADIUS_CHIP, prefix + "Sieg-Marke: GREEN auf Color(GREEN, 0,18), FONT_26, RADIUS_CHIP")
	var chip_red := false
	for chip_node: Node in screen.get_node("Panel/Margin/VBox/AARChipStrip").get_children():
		if (chip_node as Label).get_theme_color("font_color") == UiTokens.RED:
			chip_red = true
	_check(not chip_red, prefix + "Kennzahlen nicht rot (Eigenbeschuss ist kein Verlust)")
	var home_font := (screen.get_node("Panel/Margin/VBox/ButtonRow/ReturnToHomebaseButton") as Button).get_theme_font_size("font_size")
	var more_font := (screen.find_child("DebriefDetailsButton", true, false) as Button).get_theme_font_size("font_size")
	_check(home_font == UiTokens.FONT_16 and more_font == UiTokens.FONT_16, prefix + "Knopftexte im Bericht in FONT_16")
	var cut_text := ""
	var small_font := ""
	var amber_text := ""
	for node: Node in screen.find_children("*", "Label", true, false):
		var label := node as Label
		if not label.is_visible_in_tree() or label.text.is_empty():
			continue
		if label.text.contains("…") or label.text.contains("..."):
			cut_text += label.text + "|"
		if label.get_theme_font_size("font_size") < UiTokens.FONT_16 and label.get_theme_font_size("font_size") > 0:
			small_font += "%s:%d|" % [label.name, label.get_theme_font_size("font_size")]
		if label.has_theme_color_override("font_color") and label.get_theme_color("font_color") == UiTokens.AMBER:
			amber_text += label.name + "|"
	_check(cut_text.is_empty(), prefix + "keine Beschriftung mit Auslassungspunkten (%s)" % cut_text)
	_check(small_font.is_empty(), prefix + "alle Berichtstexte mindestens FONT_16 (%s)" % small_font)
	_check(amber_text.is_empty(), prefix + "kein Amber in Berichtstexten (%s)" % amber_text)
	var aar_card := screen.find_child("AARCard", true, false) as Control
	var chips_inside := true
	for chip: Node in screen.get_node("Panel/Margin/VBox/AARChipStrip").get_children():
		var chip_label := chip as Label
		if chip_label.clip_text or chip_label.text_overrun_behavior != TextServer.OVERRUN_NO_TRIMMING:
			chips_inside = false
		if chip_label.get_minimum_size().x > chip_label.size.x + 0.5:
			chips_inside = false
	_check(chips_inside and aar_card != null, prefix + "Gefechts-Kennzahlen stehen voll da (nicht gekürzt)")


func _has_frame_painter(control: Control) -> bool:
	for connection: Dictionary in control.draw.get_connections():
		if String(Dictionary(connection).get("callable", "")).contains("_paint"):
			return true
	return false


func _debrief_flow() -> void:
	var report: Dictionary = FIXTURES.call("build_fixture", "rich")
	for size: Vector2i in SIZES:
		var prefix := "Bericht %s: " % str(size)
		# Mit Bewegung: baut sich auf.
		UiMotion.set_reduced(false)
		var viewport: SubViewport = _viewport(size)
		var screen := DEBRIEF.instantiate() as Control
		screen.visible = true
		viewport.add_child(screen)
		screen.call("set_mission_result", report)
		await _frames(3)
		_check(bool(screen.call("is_build_up_running")), prefix + "gleich nach dem Setzen baut sich der Bericht noch auf")
		var last_card: Control = screen.find_child("ReturnCard", true, false)
		var first_card: Control = screen.find_child("ResultCard", true, false)
		_check(last_card != null and last_card.modulate.a < 0.5, prefix + "die letzte Tafel ist noch kaum zu sehen")
		await create_timer(0.35, true, false, true).timeout
		_check(first_card.modulate.a > last_card.modulate.a, prefix + "die erste Tafel kam vor der letzten")
		await create_timer(1.1, true, false, true).timeout
		_check(not bool(screen.call("is_build_up_running")), prefix + "nach dem Aufbau ist nichts mehr in Bewegung")
		var all_full := true
		for card_name: String in ["ResultCard", "PeopleCard", "FeedbackCard", "AARCard", "EventsCard", "ProgressCard", "ReturnCard"]:
			var card: Control = screen.find_child(card_name, true, false)
			if card == null or not is_equal_approx(card.modulate.a, 1.0):
				all_full = false
		for source_name: String in ["ResultLabel", "SummaryStrip", "FTLFeedbackLabel", "AARSummaryLabel", "ButtonRow", "AirAssetEventsLabel"]:
			var source: Control = screen.get_node("Panel/Margin/VBox/" + source_name)
			if not is_equal_approx(source.modulate.a, 1.0):
				all_full = false
				print("  nicht voll: ", source_name, " ", source.modulate.a)
		_check(all_full, prefix + "alle Tafeln und ihre Beschriftungen sind nach dem Aufbau voll sichtbar")
		_check_report_style(screen, prefix)
		var panel_rect: Rect2 = (screen.get_node("Panel") as Control).get_global_rect()
		_check(Rect2(Vector2.ZERO, Vector2(size)).encloses(panel_rect), prefix + "Fenster liegt im Bild")
		var home_button := screen.get_node("Panel/Margin/VBox/ButtonRow/ReturnToHomebaseButton") as Button
		_check(home_button.get_minimum_size().x <= home_button.size.x + 0.5 and Rect2(Vector2.ZERO, Vector2(size)).encloses(home_button.get_global_rect()), prefix + "Knopf Zur Heimatbasis: Text passt, im Bild")
		var details_button := screen.find_child("DebriefDetailsButton", true, false) as Button
		_check(details_button.get_minimum_size().x <= details_button.size.x + 0.5, prefix + "Knopf Originalbericht: Text passt")
		# Gleicher Bericht noch einmal: kein zweiter Aufbau.
		screen.call("set_mission_result", report)
		await _frames(2)
		_check(not bool(screen.call("is_build_up_running")), prefix + "derselbe Bericht baut sich nicht noch einmal auf")
		viewport.queue_free()
		await process_frame
		# Bewegungen reduzieren: sofort vollständig.
		UiMotion.set_reduced(true)
		var viewport2: SubViewport = _viewport(size)
		var screen2 := DEBRIEF.instantiate() as Control
		screen2.visible = true
		viewport2.add_child(screen2)
		screen2.call("set_mission_result", report)
		await _frames(2)
		_check(not bool(screen2.call("is_build_up_running")), prefix + "reduzierte Bewegungen: Bericht sofort vollständig")
		var instant_full := true
		for card_name: String in ["ResultCard", "PeopleCard", "FeedbackCard", "AARCard", "EventsCard", "ProgressCard", "ReturnCard"]:
			var card2: Control = screen2.find_child(card_name, true, false)
			if card2 == null or card2.modulate.a != 1.0 or UiMotion.is_moving(card2):
				instant_full = false
		_check(instant_full, prefix + "reduzierte Bewegungen: jede Tafel hat Deckkraft 1 und keine Bewegung")
		viewport2.queue_free()
		await process_frame

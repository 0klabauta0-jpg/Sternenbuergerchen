extends SceneTree
## Prüfer Terminal-Baustein (Paket O12), kopflos: Kopf mit Gerätename, Schließen, Esc, Knöpfe mit Text und mindestens Textbreite,
## nichts ragt bei 1280x720 heraus, Öffnen schluckt keine Klicks daneben; dazu die Versorgungsansicht im Terminal
## (alte Knotennamen, Abschnitte, Fußzeile, genau ein Hauptknopf, Schließen/Esc nur im eigenständigen Terminal).
## Schreibt nichts. Start: godot_console.exe --headless --path . -s scripts/tests/terminal_panel_verifier.gd  (über nachlauf.ps1)
const TERMINAL: GDScript = preload("res://scripts/ui/shell/ui_terminal_panel.gd")
const SERVICES: GDScript = preload("res://scripts/meta/singleplayer_services_presenter.gd")
const STAGE_SIZES: Array[Vector2] = [Vector2(1280, 720), Vector2(1920, 1080)]

var passed: int = 0
var failed: int = 0
var _stage: Control = null
var _closed: int = 0
var _side_presses: int = 0


func _init() -> void:
	_run.call_deferred()


func check(ok: bool, label: String) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
	print("PASS: " if ok else "FAIL: ", label)


func _wait(seconds: float) -> void:
	await create_timer(seconds, true, false, true).timeout


func _escape_event() -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = KEY_ESCAPE
	event.pressed = true
	return event


## Bedienelement, das die Maus an diesem Punkt bekommt (wie button_click_coverage_verifier: Bewegung, dann Abfrage).
func _hover(point: Vector2) -> Control:
	var motion := InputEventMouseMotion.new()
	motion.position = point
	motion.global_position = point
	root.push_input(motion)
	var hit: Control = root.gui_get_hovered_control()
	if hit == null:
		await process_frame
		hit = root.gui_get_hovered_control()
	return hit


## Alle sichtbaren Steuerelemente im Baum: Rechteck liegt im Rechteck der Bühne.
func _protruding(node: Node, bounds: Rect2) -> Array[String]:
	var found: Array[String] = []
	for child: Node in node.find_children("*", "Control", true, false):
		var control: Control = child as Control
		if not control.is_visible_in_tree() or control.get_global_rect().size == Vector2.ZERO:
			continue
		# Inhalt eines ScrollContainers darf nach unten weiterlaufen (er scrollt); die Breite darf nie herausragen.
		var rect: Rect2 = control.get_global_rect()
		if rect.position.x < bounds.position.x - 0.5 or rect.end.x > bounds.end.x + 0.5:
			found.append("%s %s" % [control.name, str(rect)])
	return found


## Wirksamer Alpha-Wert eines Textes: Schriftfarbe mal alle Modulate bis zur Bühne.
func _effective_alpha(label: Label) -> float:
	var alpha: float = label.get_theme_color("font_color").a
	var node: Node = label
	while node is CanvasItem and node != _stage:
		alpha *= (node as CanvasItem).modulate.a
		node = node.get_parent()
	return alpha


## Sichtbare Texte unter 14 (Schrift) oder unter 0,75 (wirksames Alpha) und gesperrte Knöpfe mit Rand.
func _legibility_issues(host: Node) -> Array[String]:
	var issues: Array[String] = []
	for node: Node in host.find_children("*", "Control", true, false):
		var control: Control = node as Control
		if not control.is_visible_in_tree():
			continue
		if control is Label and not (control as Label).text.is_empty():
			var label: Label = control as Label
			if label.get_theme_font_size("font_size") < UiTokens.FONT_14:
				issues.append("%s: Schrift %d" % [label.name, label.get_theme_font_size("font_size")])
			elif _effective_alpha(label) < 0.749:
				issues.append("%s: Alpha %.2f (%s)" % [label.name, _effective_alpha(label), label.text])
		elif control is Button and (control as Button).disabled and not (control is OptionButton):
			var box: StyleBoxFlat = control.get_theme_stylebox("disabled") as StyleBoxFlat
			if box != null and box.border_width_left > 0 and box.border_color.a > 0.101:
				issues.append("%s: gesperrter Knopf mit Rand" % control.name)
	return issues


## Amberfarbene Fläche, wie sie gerade gezeichnet wird (gesperrt: Sperr-Stil, nie Amber).
func _is_amber(button: Button) -> bool:
	var style: StyleBox = button.get_theme_stylebox("disabled" if button.disabled else "normal")
	return style is StyleBoxFlat and (style as StyleBoxFlat).bg_color == UiTokens.AMBER


func _text_fits(button: Button) -> bool:
	var font: Font = button.get_theme_font("font")
	var size_px: int = button.get_theme_font_size("font_size")
	var text_width: float = font.get_string_size(button.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x
	return button.size.x + 0.5 >= text_width or button.autowrap_mode != TextServer.AUTOWRAP_OFF


func _run() -> void:
	root.size = Vector2i(1920, 1080)
	root.content_scale_size = Vector2i(1920, 1080)
	_stage = Control.new()
	_stage.size = STAGE_SIZES[0]
	root.add_child(_stage)
	await process_frame
	await _test_block()
	await _test_services()
	print("TERMINAL_PANEL passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 else 0)


# ---------------------------------------------------------------- Baustein

func _test_block() -> void:
	var side := Button.new()
	side.text = "Nebenknopf"
	side.position = Vector2(100, 100)
	side.size = Vector2(160, 40)
	side.pressed.connect(func() -> void: _side_presses += 1)
	_stage.add_child(side)
	var terminal: PanelContainer = TERMINAL.new()
	_stage.add_child(terminal)
	terminal.call("set_device_name", "Frachtaufzug · Landepad 1", "FA-01  /  LANDEPAD")
	var content: VBoxContainer = terminal.call("content")
	content.add_child(TERMINAL.section_label("Frachtaufzug"))
	var load_button := Button.new()
	load_button.text = "Fracht ins Schiff laden"
	TERMINAL.style_button(load_button)
	content.add_child(load_button)
	var note := Label.new()
	note.text = "Ein langer deutscher Satz über Kisten, Schiffe und Frachtaufzüge, der bei 330 Pixel Breite umbrechen muss, ohne herauszuragen."
	TERMINAL.style_label(note, UiTokens.FONT_16)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(note)
	var go := Button.new()
	go.text = "Fracht abliefern"
	TERMINAL.style_button(go, true)
	var back := Button.new()
	back.text = "Zur Heimatbasis"
	TERMINAL.style_button(back)
	terminal.call("footer").add_child(back)
	terminal.call("footer").add_child(go)
	terminal.close_requested.connect(func() -> void: _closed += 1)
	terminal.position = Vector2(STAGE_SIZES[0].x - 350.0, 80.0)
	terminal.size = Vector2(330, 0)
	for i in 4:
		await process_frame
	var title: Label = terminal.call("title_label")
	check(title.text == "Frachtaufzug · Landepad 1", "Kopf: Name des Geräts steht im Titel")
	check((terminal.call("subtitle_label") as Label).visible, "Kopf: Unterzeile sichtbar, wenn gesetzt")
	terminal.call("set_device_name", "Händler")
	check(not (terminal.call("subtitle_label") as Label).visible, "Kopf: leere Unterzeile ist ausgeblendet")
	terminal.call("set_device_name", "Frachtaufzug · Landepad 1", "FA-01  /  LANDEPAD")
	check(title.get_theme_color("font_color") == UiTokens.TERMINAL_TEXT, "Kopf: Titel in TERMINAL_TEXT")
	var box: StyleBoxFlat = terminal.get_theme_stylebox("panel") as StyleBoxFlat
	check(box != null and box.bg_color == UiTokens.TERMINAL_BG, "Rahmen: Grund ist TERMINAL_BG")
	check(box != null and box.border_width_left == 0, "Rahmen: keine Linie am Nicht-Anklickbaren")
	var heading_font: Font = title.get_theme_font("font")
	check(heading_font == UiTokens.font_heading(UiTokens.WEIGHT_SEMIBOLD), "Kopf: Barlow Condensed")
	check(go.get_theme_font("font") == UiTokens.font_heading(UiTokens.WEIGHT_SEMIBOLD), "Knopf: Barlow Condensed")
	# Schließen: eingebettet aus, eigenständig sichtbar, Signal und Esc
	var close_button: Button = terminal.call("close_button")
	check(not close_button.visible, "Schließen: eingebettet gibt es keinen eigenen Knopf (das Fenster schließt)")
	terminal.call("_input", _escape_event())
	check(_closed == 0, "Esc: eingebettet verbraucht der Baustein Esc nicht")
	terminal.call("set_standalone", true)
	await process_frame
	check(close_button.visible and close_button.icon != null and close_button.text.is_empty(), "Schließen: eigenständig sichtbarer X-Knopf (Zeichen, kein Text)")
	check(absf(close_button.size.x - close_button.size.y) < 1.0 and close_button.size.x >= UiTokens.H_COMPACT - 0.5, "Schließen: quadratisch, mindestens %d px (%s)" % [UiTokens.H_COMPACT, str(close_button.size)])
	check(close_button.get_theme_color("icon_normal_color") == UiTokens.TERMINAL_TEXT, "Schließen: Zeichen in Terminalfarbe")
	close_button.pressed.emit()
	check(_closed == 1, "Schließen: Knopf sendet close_requested")
	terminal.call("_input", _escape_event())
	check(_closed == 2, "Esc: eigenständig sendet close_requested")
	terminal.hide()
	terminal.call("_input", _escape_event())
	check(_closed == 2, "Esc: ein verstecktes Terminal reagiert nicht")
	# Öffnen über UiMotion: nach dem Einblenden Endzustand, und Klicks daneben kommen am Nebenknopf an
	terminal.show()
	for i in 4:
		await process_frame
	await _wait(0.4)
	check(not UiMotion.is_moving(terminal) and is_equal_approx(terminal.modulate.a, 1.0), "Öffnen: nach T_150 steht das Terminal voll sichtbar (UiMotion)")
	terminal.call("close_terminal")
	await _wait(0.3)
	check(not terminal.visible, "Schließen: UiMotion blendet aus und versteckt")
	terminal.call("open_terminal")
	await _wait(0.4)
	check(terminal.visible and is_equal_approx(terminal.modulate.a, 1.0), "Öffnen: open_terminal zeigt wieder")
	var hit: Control = await _hover(side.position + side.size * 0.5)
	check(hit == side, "Klick daneben: unter dem Nebenknopf liegt bei offenem Terminal der Nebenknopf (%s)" % [str(hit.get_path()) if hit != null else "nichts"])
	var over_terminal: Vector2 = terminal.get_global_rect().get_center()
	hit = await _hover(over_terminal)
	check(hit != null and (hit == terminal or terminal.is_ancestor_of(hit)), "Klick auf das Terminal: es fängt den eigenen Klick ab (nichts dahinter)")
	# Fußzeile
	var footer: HBoxContainer = terminal.call("footer")
	terminal.call("refresh_footer")
	check(footer.visible, "Fußzeile: sichtbar, solange eine Aktion in ihr sichtbar ist")
	back.hide()
	go.hide()
	terminal.call("refresh_footer")
	check(not footer.visible, "Fußzeile: ohne sichtbare Aktion verschwindet sie")
	back.show()
	go.show()
	terminal.call("refresh_footer")
	# Knöpfe: Text, Textbreite, ein Hauptknopf
	for button: Button in [load_button, go, back, close_button]:
		check(not button.text.is_empty() or button.icon != null, "Knopf hat Text oder Zeichen: %s" % button.name)
		check(_text_fits(button), "Knopf ist mindestens so breit wie sein Text: %s (%.0f px)" % [button.text, button.size.x])
		check(button.size.y >= UiTokens.H_COMPACT, "Knopf ist mindestens %d px hoch: %s" % [UiTokens.H_COMPACT, button.name])
	check(go.size.y >= UiTokens.H_PRIMARY - 0.5, "Hauptknopf ist %d px hoch (%.0f)" % [UiTokens.H_PRIMARY, go.size.y])
	var amber_buttons: int = 0
	for button: Button in [load_button, go, back, close_button]:
		if _is_amber(button):
			amber_buttons += 1
	check(amber_buttons == 1, "Genau ein amberfarbener Hauptknopf (%d)" % amber_buttons)
	check(go.get_theme_color("font_color") == UiTokens.INK, "Hauptknopf: Schrift INK")
	check(load_button.get_theme_color("font_color") == UiTokens.TERMINAL_TEXT, "Normaler Knopf: Schrift TERMINAL_TEXT")
	# Nichts ragt heraus (1280x720 und 1920x1080)
	for stage_size: Vector2 in STAGE_SIZES:
		_stage.size = stage_size
		terminal.position = Vector2(stage_size.x - 350.0, 80.0)
		terminal.size = Vector2(330, 0)
		for i in 4:
			await process_frame
		var out: Array[String] = _protruding(terminal, Rect2(Vector2.ZERO, stage_size))
		check(out.is_empty(), "Bei %dx%d ragt nichts seitlich heraus %s" % [int(stage_size.x), int(stage_size.y), str(out)])
		check(terminal.get_global_rect().end.y <= stage_size.y, "Bei %dx%d endet das Terminal im Bild (%.0f)" % [int(stage_size.x), int(stage_size.y), terminal.get_global_rect().end.y])
	_stage.size = STAGE_SIZES[0]
	terminal.queue_free()
	side.queue_free()
	await process_frame


# ---------------------------------------------------------------- Versorgungsansicht im Terminal

func _fixture() -> Dictionary:
	return {
		"mode": "campaign",
		"location_view": {"location_id": "trade_outpost", "craft_id": "craft_one"},
		"crafts": [{"craft_id": "craft_one", "id": "craft_one", "location_id": "trade_outpost", "busy": false}],
		"service_contexts_by_craft_id": {"craft_one": {"location_id": "trade_outpost", "craft_busy": false, "ground_service_verified": true,
			"services": ["refuel", "repair", "cargo", "trade"], "cargo_lift_container_id": "cargo_lift_1"}},
		"supply": {"credits": 500, "revision": 1, "fuel_capacity": 100.0, "fuel_price_per_unit": 2.0,
			"fuel_by_craft_id": {"craft_one": 40.0}, "offers": {}, "stock_by_offer_id": {}, "item_quantities": {}, "inventory": {}}}


func _test_services() -> void:
	var services: PanelContainer = SERVICES.new()
	services.configure(Callable(self, "_fixture"), func(_operation: String, _payload: Dictionary = {}) -> Dictionary: return {"ok": true})
	services.set_standalone(true)
	_stage.add_child(services)
	services.size = Vector2(330, 0)
	services.position = Vector2(STAGE_SIZES[0].x - 350.0, 80.0)
	for i in 6:
		await process_frame
	services.call("refresh")
	await _wait(0.4)
	var terminal: Node = services.find_child("ServiceTerminal", true, false)
	check(terminal != null and terminal.get_script() == TERMINAL, "Versorgung: steht im Terminal-Baustein")
	if terminal == null:
		services.queue_free()
		return
	for node_name: String in ["RefuelCraft", "RepairCraft", "LoadGroundCargo", "UnloadGroundCargo", "ServiceReturnHomebase", "ServiceCraftSelector",
			"SupplyCredits", "ServiceFeedback", "StandingOrders", "BuySupply", "SellBenit", "ShipServiceCard"]:
		check(services.find_child(node_name, true, false) != null, "Versorgung: Knoten %s bleibt" % node_name)
	var refuel: Button = services.find_child("RefuelCraft", true, false)
	var lift: Button = services.find_child("LoadGroundCargo", true, false)
	var back: Button = services.find_child("ServiceReturnHomebase", true, false)
	check(lift.visible, "Frachtaufzug: Knopf sichtbar am Handelsposten")
	var footer: Node = terminal.call("footer")
	check(back.get_parent() == footer and footer.visible, "Fußzeile: Zur Heimatbasis steht in der Fußzeile")
	var head_credits: Node = terminal.find_child("TerminalStatus", true, false).get_node_or_null("SupplyCredits")
	check(head_credits != null and (head_credits as Label).text.begins_with("Credits"), "Kopf: Credits stehen rechts im Kopf")
	# Reiter: Tanken | Händler | Frachtaufzug; jeder Reiter zeigt nur sein Gerät, alle Knoten bleiben im Baum
	var tabs_row: Control = terminal.call("tabs_row")
	check(tabs_row.visible and tabs_row.name == "TerminalTabs", "Reiter: Zeile TerminalTabs sichtbar")
	var tab_expect: Dictionary = {"fuel": ["Tankstelle · ", "RefuelAmount"], "trade": ["Händler · ", "BuySupply"], "lift": ["Frachtaufzug · Landepad", "LoadGroundCargo"]}
	for tab_id: String in ["fuel", "trade", "lift"]:
		check(tabs_row.get_node_or_null("Tab_" + tab_id) != null, "Reiter: Knopf Tab_%s vorhanden" % tab_id)
		terminal.call("select_tab", tab_id)
		await process_frame
		var title_now: String = (terminal.call("title_label") as Label).text
		check(title_now.begins_with(String(tab_expect[tab_id][0])), "Reiter %s: Kopf nennt das Gerät (%s)" % [tab_id, title_now])
		for other: String in ["fuel", "trade", "lift"]:
			var box: Control = services.find_child("Tab" + other.capitalize(), true, false)
			check(box != null and box.visible == (other == tab_id), "Reiter %s: Behälter %s %s" % [tab_id, other, "sichtbar" if other == tab_id else "versteckt"])
		check(services.find_child(String(tab_expect[tab_id][1]), true, false) != null, "Reiter %s: Knoten %s bleibt im Baum" % [tab_id, String(tab_expect[tab_id][1])])
		# Aktiver Reiter: Fläche Color(TERMINAL_TEXT, 0,15) und Unterstrich 2 px; inaktive ohne Rand
		for tab_name: String in ["fuel", "trade", "lift"]:
			var tab_button: Button = tabs_row.get_node("Tab_" + tab_name) as Button
			if tab_name == tab_id:
				var active_box: StyleBoxFlat = tab_button.get_theme_stylebox("pressed") as StyleBoxFlat
				check(tab_button.button_pressed and active_box.border_width_bottom == 2 and active_box.border_color == UiTokens.TERMINAL_TEXT and is_equal_approx(active_box.bg_color.a, 0.15), "Reiter %s: aktiv mit Fläche 0,15 und Unterstrich 2 px" % tab_name)
			else:
				var idle_box: StyleBoxFlat = tab_button.get_theme_stylebox("normal") as StyleBoxFlat
				check(not tab_button.button_pressed and idle_box.border_width_bottom == 0 and idle_box.border_width_left == 0 and is_equal_approx(idle_box.bg_color.a, 0.0), "Reiter %s: inaktiv ohne Rand und Fläche" % tab_name)
		var amber: Array[String] = []
		var dead: Array[String] = []
		var arrows: Array[String] = []
		var tiny: Array[String] = []
		var internal: Array[String] = []
		var identifier := RegEx.new()
		identifier.compile("[a-z]+_[a-z_]+")
		for node: Node in services.find_children("*", "Control", true, false):
			var control: Control = node as Control
			if not control.is_visible_in_tree():
				continue
			var shown_text: String = ""
			if control is OptionButton:
				# Schiffsname aus dem Prüfstand-Schnappschuss (ohne Namensdaten steht die Kennung des Prüfschiffs da); nicht Teil der Anzeige-Regel.
				continue
			if control is Button:
				var button: Button = control as Button
				shown_text = button.text
				if _is_amber(button):
					amber.append(String(button.name))
				if button.text.is_empty() and button.icon == null:
					dead.append(String(button.name))
			elif control is Label:
				shown_text = (control as Label).text
			if shown_text.is_empty():
				continue
			if shown_text.contains("→"):
				arrows.append(shown_text)
			if identifier.search(shown_text) != null:
				internal.append(shown_text)
			if control.get_theme_font_size("font_size") < UiTokens.FONT_14:
				tiny.append(String(control.name))
		check(amber == ["RefuelCraft"], "Reiter %s: genau ein Hauptknopf (Auftanken, rechts unten) %s" % [tab_id, str(amber)])
		check(dead.is_empty(), "Reiter %s: kein sichtbarer Knopf ohne Text oder Zeichen %s" % [tab_id, str(dead)])
		check(arrows.is_empty(), "Reiter %s: kein Pfeil-Zeichen als Text %s" % [tab_id, str(arrows)])
		check(internal.is_empty(), "Reiter %s: keine interne Kennung sichtbar %s" % [tab_id, str(internal)])
		check(tiny.is_empty(), "Reiter %s: jede Schrift mindestens %d %s" % [tab_id, UiTokens.FONT_14, str(tiny)])
		var legibility: Array[String] = _legibility_issues(services)
		check(legibility.is_empty(), "Reiter %s: Schrift mindestens 14, Alpha mindestens 0,75, gesperrte Knöpfe ohne Rand %s" % [tab_id, str(legibility)])
		check(refuel.get_parent() == terminal.call("footer") and refuel.is_visible_in_tree(), "Reiter %s: Hauptaktion Auftanken steht in der Fußzeile" % tab_id)
	# Händlertabelle: Zeile = Name, Preis, Bestand, kleiner Knopf (Kaufen/Verkaufen)
	terminal.call("select_tab", "trade")
	await process_frame
	var table_rows: int = 0
	for node: Node in services.find_children("Row_*", "VBoxContainer", true, false):
		var row: Control = node as Control
		if not row.is_visible_in_tree():
			continue
		table_rows += 1
		var row_button: Button = null
		for sub: Node in row.find_children("*", "Button", true, false):
			row_button = sub as Button
		check(row_button != null and row_button.text in ["Kaufen", "Verkaufen"] and row_button.size.y >= UiTokens.H_COMPACT - 0.5 and row_button.size.y < UiTokens.H_NORMAL, "Händlerzeile %s: kleiner Knopf Kaufen/Verkaufen (%s)" % [row.name, str(row_button.size) if row_button != null else "-"])
	check(table_rows >= 1, "Händlertabelle: mindestens eine Zeile (%d)" % table_rows)
	check(not (services.find_child("SupplyCredits", true, false) as Control).is_visible_in_tree(), "Ortsbesuch-Terminal: Kredite stehen nicht doppelt (Kopfzeile zeigt sie)")
	terminal.call("select_tab", "fuel")
	await process_frame
	check(_text_fits(refuel) and _text_fits(lift) and _text_fits(back), "Knöpfe der Versorgung: mindestens Textbreite")
	# Auswahlfeld mit Fläche und Pfeil, Knopf nur mit Rand: unterscheidbar
	var picker: OptionButton = services.find_child("ServiceCraftSelector", true, false)
	var picker_box: StyleBoxFlat = picker.get_theme_stylebox("normal") as StyleBoxFlat
	var button_box: StyleBoxFlat = (services.find_child("RepairCraft", true, false) as Button).get_theme_stylebox("normal") as StyleBoxFlat
	check(picker_box.bg_color.a >= 0.05 and button_box.bg_color.a < 0.01 and picker.has_theme_icon("arrow"), "Auswahlfeld hat Fläche und Pfeil, ein Knopf nur den Rand")
	var feedback_label: Label = services.find_child("ServiceFeedback", true, false)
	check(feedback_label.get_parent() == terminal.find_child("TerminalStatus", true, false), "Statuszeile (Meldung) steht rechts im Kopf")
	var minus: Button = services.find_child("RefuelAmountMinus", true, false)
	var plus: Button = services.find_child("RefuelAmountPlus", true, false)
	var amount: SpinBox = services.find_child("RefuelAmount", true, false)
	var before: float = amount.value
	plus.pressed.emit()
	check(amount.value == before + amount.step, "Tankmenge: Plus-Knopf erhöht um einen Schritt")
	minus.pressed.emit()
	minus.pressed.emit()
	check(amount.value == before - amount.step, "Tankmenge: Minus-Knopf verringert um einen Schritt")
	plus.pressed.emit()
	check(plus.icon != null and minus.icon != null and plus.size.y >= UiTokens.H_COMPACT, "Tankmenge: eigene Knöpfe mit Zeichen")
	# Eigenständig: Schließen und Esc melden nach außen
	var closes: Array[int] = [0]
	services.close_requested.connect(func() -> void: closes[0] += 1)
	var close_button: Button = terminal.call("close_button")
	check(close_button.visible, "Eigenständig: Schließen-Knopf sichtbar")
	close_button.pressed.emit()
	terminal.call("_input", _escape_event())
	check(closes[0] == 2, "Eigenständig: Schließen und Esc senden close_requested (%d)" % closes[0])
	# Ortsbesuch-Terminal: breiter als das alte 330er-Panel, mittig, überdeckt die rechte Spalte (Kampagnenkarte, Funk) nicht
	for stage_size: Vector2 in STAGE_SIZES:
		root.size = Vector2i(stage_size)
		root.content_scale_size = Vector2i(stage_size)
		_stage.size = stage_size
		services.call("fit_to_viewport")
		for i in 4:
			await process_frame
		var rect: Rect2 = services.get_global_rect()
		check(rect.size.x >= 500.0, "Ortsbesuch-Terminal bei %dx%d: mindestens 500 px breit (%.0f)" % [int(stage_size.x), int(stage_size.y), rect.size.x])
		check(rect.end.x <= stage_size.x - 352.0, "Ortsbesuch-Terminal bei %dx%d: rechte Spalte (352 px) bleibt frei (Ende %.0f)" % [int(stage_size.x), int(stage_size.y), rect.end.x])
		check(rect.position.y >= 32.0 and rect.end.y <= stage_size.y - 100.0, "Ortsbesuch-Terminal bei %dx%d: unter der Kopfzeile, über dem Band (%.0f bis %.0f)" % [int(stage_size.x), int(stage_size.y), rect.position.y, rect.end.y])
		var scroll_node: ScrollContainer = terminal.call("scroll")
		check(scroll_node.size.y >= 96.0, "Ortsbesuch-Terminal bei %dx%d: Inhaltsbereich mindestens 96 px hoch (%.0f)" % [int(stage_size.x), int(stage_size.y), scroll_node.size.y])
		# Fußzeile direkt unter dem Inhalt (kein Loch), Terminal endet gleich nach der Fußzeile
		var footer_row: Control = terminal.call("footer")
		var gap: float = footer_row.get_global_rect().position.y - scroll_node.get_global_rect().end.y
		check(gap <= 16.5, "Ortsbesuch-Terminal bei %dx%d: Fußzeile direkt unter dem Inhalt (Abstand %.0f)" % [int(stage_size.x), int(stage_size.y), gap])
		check(rect.end.y - footer_row.get_global_rect().end.y <= 24.5, "Ortsbesuch-Terminal bei %dx%d: kein Leerraum unter der Fußzeile (%.0f)" % [int(stage_size.x), int(stage_size.y), rect.end.y - footer_row.get_global_rect().end.y])
	root.size = Vector2i(1920, 1080)
	root.content_scale_size = Vector2i(1920, 1080)
	# Kein Außenrand am Terminal
	var frame: StyleBoxFlat = terminal.get_theme_stylebox("panel") as StyleBoxFlat
	check(frame != null and frame.border_width_left == 0 and frame.border_width_top == 0 and frame.border_width_right == 0 and frame.border_width_bottom == 0, "Terminal: kein eigener Außenrand")
	# Eingebettet (Fenster des Rahmens): kein eigenes Schließen, Esc gehört dem Fenster
	services.set_standalone(false)
	await process_frame
	check(not close_button.visible, "Eingebettet: kein eigener Schließen-Knopf")
	terminal.call("_input", _escape_event())
	check(closes[0] == 2, "Eingebettet: Esc wird nicht verbraucht")
	check(not (services.find_child("SupplyCredits", true, false) as Control).is_visible_in_tree(), "Eingebettet: keine Kredite im Terminal (die Kopfzeile des Spiels zeigt sie)")
	# Im Streifen des Rahmens: SPACE_16 Abstand zum Streifenrand (nicht bündig)
	var drawer: Control = load("res://scripts/ui/shell/ui_shell_drawer.gd").new()
	_stage.add_child(drawer)
	_stage.size = STAGE_SIZES[1]
	drawer.call("open", "service", services, 640, "RRR-Service")
	for i in 6:
		await process_frame
	await _wait(0.4)
	var strip: Control = drawer.find_child("Feld", true, false)
	var edge_left: float = terminal.get_global_rect().position.x - strip.get_global_rect().position.x
	var edge_right: float = strip.get_global_rect().end.x - terminal.get_global_rect().end.x
	check(absf(edge_left - float(UiTokens.SPACE_16)) <= 1.5 and absf(edge_right - float(UiTokens.SPACE_16)) <= 1.5, "Im Streifen: Terminal %d px vom Streifenrand, nicht bündig (links %.0f, rechts %.0f)" % [UiTokens.SPACE_16, edge_left, edge_right])
	var frame_box: StyleBoxFlat = terminal.get_theme_stylebox("panel") as StyleBoxFlat
	# UI_BAUKASTEN_2026_12_06 Paket 1: Im Kit-Fenster ist das Terminal der vertiefte Bildschirm der Panzerplatte (eckig).
	if UiKit.is_active(terminal):
		check(frame_box != null and frame_box.bg_color == UiKit.SCREEN, "Im Streifen (Panzerplatte): Terminal als vertiefter Bildschirm")
	else:
		check(frame_box != null and frame_box.corner_radius_top_left == UiTokens.RADIUS, "Im Streifen: Ecken RADIUS (%d)" % UiTokens.RADIUS)
	check(terminal.get_global_rect().position.y - strip.get_global_rect().position.y <= 100.0, "Im Streifen: Terminal oben ausgerichtet (unter der Titelzeile des Streifens)")
	drawer.call("close")
	await _wait(0.3)
	drawer.queue_free()
	_stage.size = STAGE_SIZES[0]
	for stage_size: Vector2 in STAGE_SIZES:
		_stage.size = stage_size
		services.size = Vector2(330, 0)
		services.position = Vector2(stage_size.x - 350.0, 80.0)
		for i in 4:
			await process_frame
		var out: Array[String] = _protruding(services, Rect2(Vector2.ZERO, stage_size))
		check(out.is_empty(), "Versorgung bei %dx%d: nichts ragt seitlich heraus %s" % [int(stage_size.x), int(stage_size.y), str(out)])
	for section_name: String in ["workshop", "data"]:
		services.call("set_section", section_name)
		await process_frame
		check(not back.visible and not refuel.is_visible_in_tree(), "Abschnitt %s: weder Zur Heimatbasis noch Auftanken" % section_name)
		var section_amber: Array[String] = []
		for node: Node in services.find_children("*", "Button", true, false):
			var section_button: Button = node as Button
			if section_button.is_visible_in_tree() and _is_amber(section_button):
				section_amber.append(String(section_button.name))
		# Im Streifen trägt der Streifenkopf den Gerätenamen: das Terminal zeigt nur die Kennzeile, kein doppelter Name
		var expected_title: String = "Werkstatt · Heimatbasis" if section_name == "workshop" else "Datenterminal · Heimatbasis"
		check((terminal.call("title_label") as Label).text == expected_title and not (terminal.call("title_label") as Control).visible, "Abschnitt %s: eingebettet kein doppelter Gerätename (Titel versteckt)" % section_name)
		check((terminal.call("subtitle_label") as Label).text == "Heimatbasis" and (terminal.call("subtitle_label") as Control).is_visible_in_tree(), "Abschnitt %s: eingebettet nur die Kennzeile 'Heimatbasis' (%s)" % [section_name, (terminal.call("subtitle_label") as Label).text])
		var locked_notes: int = 0
		for label_node: Node in services.find_children("*", "Label", true, false):
			var note_label: Label = label_node as Label
			if note_label.is_visible_in_tree() and note_label.text.begins_with("Gesperrt:"):
				locked_notes += 1
		check(locked_notes <= 1, "Abschnitt %s: der Sperrgrund steht höchstens einmal (%d)" % [section_name, locked_notes])
		var section_issues: Array[String] = _legibility_issues(services)
		check(section_issues.is_empty(), "Abschnitt %s: Schrift mindestens 14, Alpha mindestens 0,75, gesperrte Knöpfe ohne Rand %s" % [section_name, str(section_issues)])
		var action: Button = services.find_child("TerminalAction", true, false)
		check(action != null, "Abschnitt %s: Hauptaktion der Fußzeile vorhanden" % section_name)
		if action != null and action.is_visible_in_tree():
			# Gesperrt: Knopf ohne Amber-Fläche (Sperr-Stil), Grund daneben; frei: genau ein Amber-Knopf.
			check(section_amber == ([] if action.disabled else ["TerminalAction"]), "Abschnitt %s: Hauptaktion %s %s" % [section_name, "gesperrt ohne Amber" if action.disabled else "als einziger Amber-Knopf", str(section_amber)])
			check(action.size.y >= UiTokens.H_PRIMARY - 0.5, "Abschnitt %s: Hauptaktion ist %d px hoch (%.0f)" % [section_name, UiTokens.H_PRIMARY, action.size.y])
			check(not action.text.is_empty(), "Abschnitt %s: Hauptaktion hat Text (%s)" % [section_name, action.text])
			if action.disabled:
				var note: Label = services.find_child("TerminalLockNote", true, false)
				check(note != null and note.visible and note.text.begins_with("Gesperrt:"), "Abschnitt %s: gesperrte Aktion nennt den Grund als Text" % section_name)
		else:
			check(section_amber.is_empty(), "Abschnitt %s: ohne Karte kein Hauptknopf %s" % [section_name, str(section_amber)])
	# Karten der Werkstatt: wählbar (Klick), gewählte Karte mit amberfarbenem Rand
	services.call("set_section", "workshop")
	services.set("_selected_key", "")
	services.call("_sync_selection")
	await process_frame
	var any_enabled: bool = false
	for entry: Dictionary in (services.get("_campaign_buttons") as Dictionary).values():
		if (entry.card as Control).visible and not (entry.button as Button).disabled:
			any_enabled = true
	check(any_enabled or String(services.get("_selected_key")) == "", "Werkstatt: ohne herstellbare Karte ist nichts vorgewählt (keine Scheinauswahl)")
	check(not any_enabled or String(services.get("_selected_key")) != "", "Werkstatt: mit herstellbarer Karte ist die erste davon gewählt")
	var visible_cards: Array[Control] = []
	for entry: Dictionary in (services.get("_campaign_buttons") as Dictionary).values():
		if (entry.card as Control).visible:
			visible_cards.append(entry.card as Control)
	check(visible_cards.size() >= 2, "Werkstatt: mindestens zwei Karten sichtbar (%d)" % visible_cards.size())
	if visible_cards.size() >= 2:
		var second: Control = visible_cards[1]
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = true
		second.gui_input.emit(click)
		await process_frame
		var edge: StyleBoxFlat = second.get_theme_stylebox("panel") as StyleBoxFlat
		var other: StyleBoxFlat = visible_cards[0].get_theme_stylebox("panel") as StyleBoxFlat
		check(edge != null and edge.border_color == UiTokens.TERMINAL_TEXT and edge.border_width_left == 2, "Werkstatt: gewählte Karte hat Rand in TERMINAL_TEXT, 2 px (Amber nur am Hauptknopf)")
		var locked_icons: int = 0
		for entry: Dictionary in (services.get("_campaign_buttons") as Dictionary).values():
			if (entry.card as Control).visible and (entry.button as Button).disabled:
				locked_icons += 1
				check((entry.lock_icon as Control).visible, "Werkstatt: gesperrte Karte trägt ein Schloss-Zeichen")
		# Sperrgrund nur in der Fußzeile (oben keine Zeile), Kartenbilder einheitlich als Strichzeichen in TERMINAL_TEXT
		var summary: Label = services.find_child("TerminalLockSummary", true, false)
		check(summary != null and not summary.visible, "Werkstatt: oben keine zweite Sperrgrund-Zeile")
		# RRR_WERKSTATT_BILDER_2026_12_06: Werkstatt-Karten mit Modell tragen ihr Renderbild ungetoent, die uebrigen das
		# Strichzeichen in TERMINAL_TEXT als Platzhalter.
		var unified: bool = true
		for entry: Dictionary in (services.get("_campaign_buttons") as Dictionary).values():
			if (entry.card as Control).visible:
				var card_picture: TextureRect = (entry.card as Control).find_children("*", "TextureRect", true, false).filter(func(node: Node) -> bool: return (node as TextureRect).custom_minimum_size.x >= 80.0).front() as TextureRect
				var payload: Dictionary = entry.payload
				var render: String = String(services.call("workshop_icon_path", String(entry.operation), String(payload.get("blueprint_id", payload.get("research_id", "")))))
				var wanted: Color = UiTokens.TERMINAL_TEXT if render.is_empty() else Color.WHITE
				if card_picture == null or card_picture.texture == null or card_picture.modulate != wanted:
					unified = false
		check(unified, "Werkstatt: jede Karte trägt ihr Renderbild (ungetönt) oder das Strichzeichen in TERMINAL_TEXT als Platzhalter")
		# Gesperrte Karten ohne Rand (nur Fläche), wählbare mit Rand 0,35, die gewählte 2 px
		for entry: Dictionary in (services.get("_campaign_buttons") as Dictionary).values():
			if not (entry.card as Control).visible or entry.card == second:
				continue
			var box: StyleBoxFlat = (entry.card as Control).get_theme_stylebox("panel") as StyleBoxFlat
			if (entry.button as Button).disabled:
				check(box.border_width_left == 0, "Werkstatt: gesperrte Karte ohne Rand")
			else:
				check(box.border_width_left == 1 and is_equal_approx(box.border_color.a, 0.35), "Werkstatt: wählbare Karte mit Rand 0,35")
		check(other != null, "Werkstatt: erste Karte vorhanden")
		for card: Control in visible_cards:
			check(card.size.y >= 259.0, "Werkstatt: Karte mindestens 260 px hoch (%.0f)" % card.size.y)
	services.queue_free()
	await process_frame

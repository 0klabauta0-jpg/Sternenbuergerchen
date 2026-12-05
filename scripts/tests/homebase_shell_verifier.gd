extends SceneTree
## Paket O5b: Heimatbasis im Rahmen nach Entwurf E1. Echter Kampagnenstart, kopflos. Prueft Leiste, Fenster, Band, Leute-Karten,
## Auftragsknoepfe im Smart Mobile, "Versorgung öffnen" und die Ziele der Hinweispfeile. Liest nur und bedient wie ein Spieler.
const RAIL_ORDER: Array[String] = ["jobs", "base", "build", "workshop", "inventory", "data", "personnel", "squad", "mission", "service", "map"]
const SUB_PARENTS: Dictionary = {"build": "base", "workshop": "base", "inventory": "base", "data": "base", "service": "mission"}
const OLD_NAMES: Dictionary = {"jobs": "Navigate_jobs", "base": "Navigate_base", "build": "BaseAction_build", "workshop": "BaseAction_workshop",
	"inventory": "BaseAction_inventory", "data": "BaseAction_data", "personnel": "Navigate_personnel", "squad": "Navigate_squad",
	"mission": "Navigate_mission", "service": "OpenBaseServices", "map": "Navigate_map"}
## Erwartetes Fenster je Leisteneintrag: [Kennung im Rahmen, Art].
## O7 (30.11.): Lager, Personal und Trupp oeffnen denselben Streifen "Leute und Material" (Kennung "people").
const WINDOWS: Dictionary = {"jobs": ["jobs", "floating"], "build": ["build", "strip"], "workshop": ["workshop", "strip"], "inventory": ["people", "strip"],
	"data": ["data", "strip"], "personnel": ["people", "strip"], "squad": ["people", "strip"], "mission": ["mission", "strip"], "service": ["service", "strip"]}
var passed := 0
var failed := 0


func _init() -> void:
	call_deferred("_run")


func _check(value: bool, label: String) -> void:
	if value:
		passed += 1
	else:
		failed += 1
	print(("PASS " if value else "FAIL ") + label)


func _settle(frames: int = 8) -> void:
	for i in frames:
		await process_frame


func _click_at(point: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = point
	motion.global_position = point
	root.push_input(motion)
	await process_frame
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = point
		event.global_position = point
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
		root.push_input(event)
		await process_frame


## Jeder sichtbare Knopf unter `host` hat Text (eigenen oder in einem Kind-Label; reine Zeichen-Knoepfe mit Icon ausgenommen)
## und ist mindestens so breit wie sein eigener Text samt Innenabstand.
func _check_button_texts(host: Control, label: String) -> void:
	var empty := ""
	var narrow := ""
	for node: Node in host.find_children("*", "BaseButton", true, false):
		var button := node as Button
		if button == null or not button.is_visible_in_tree():
			continue
		var own: String = button.text
		var child_text := ""
		for label_node: Node in button.find_children("*", "Label", true, false):
			child_text += (label_node as Label).text
		if own.is_empty() and child_text.is_empty() and button.icon == null and button.find_child("Icon", true, false) == null:
			empty += " " + String(button.name)
		if not own.is_empty() and button.autowrap_mode == TextServer.AUTOWRAP_OFF and not own.contains("\n"):
			var font: Font = button.get_theme_font("font")
			var needed: float = font.get_string_size(own, HORIZONTAL_ALIGNMENT_LEFT, -1, button.get_theme_font_size("font_size")).x
			var box: StyleBox = button.get_theme_stylebox("normal")
			if box != null:
				needed += box.get_margin(SIDE_LEFT) + box.get_margin(SIDE_RIGHT)
			if button is CheckBox:
				continue
			if button.size.x + 1.0 < needed:
				narrow += " %s(%.0f<%.0f)" % [button.name, button.size.x, needed]
	_check(empty.is_empty(), "%s: jeder sichtbare Knopf hat Text oder Zeichen (%s)" % [label, empty])
	_check(narrow.is_empty(), "%s: jeder Knopf ist so breit wie sein Text samt Innenabstand (%s)" % [label, narrow])


func _visible_in_view(control: Control) -> bool:
	return control != null and control.is_visible_in_tree() and Rect2(Vector2.ZERO, Vector2(root.size)).encloses(control.get_global_rect())


func _run() -> void:
	root.size = Vector2i(1920, 1080)
	root.content_scale_size = Vector2i(1920, 1080)
	load("res://scripts/meta/game_start_contract.gd").request_start(self, "campaign", "new")
	var flow: Node = load("res://scenes/meta/meta_layer_test.tscn").instantiate()
	root.add_child(flow)
	await _settle(10)
	var screen: Node = flow.get_node("HomebaseScreen")
	var presenter: Control = screen.get("_operations_presenter")
	var base: Control = presenter.get("_base")
	var rail: Control = presenter.get("_shell_rail")
	var drawer: Control = presenter.get("_shell_drawer")
	presenter.call("set_nav_collapsed", false)
	screen.call("request_operation", "navigate", {"mode": "base"})
	await _settle(12)
	# --- Leiste: 11 Kennungen in der alten Reihenfolge, Unterpunkte, Altnamen
	var ids: Array[String] = []
	for id: String in rail.call("entry_ids"):
		# "einsatz" (Zum Einsatz, EINSATZ_RUECKWEG_STERNKARTE_2026_12_05) steht oben und erscheint nur bei laufendem Einsatz.
		if id not in ["shop", "einsatz"]:
			ids.append(id)
	_check(ids == RAIL_ORDER, "Leiste: 11 Kennungen in Reihenfolge (beobachtet %s)" % str(ids))
	var return_entry: Button = rail.call("entry_button", "einsatz")
	_check(return_entry != null and String(rail.call("entry_ids")[0]) == "einsatz" and not return_entry.is_visible_in_tree(), "Leiste: 'Zum Einsatz' steht oben und ist ohne laufenden Einsatz unsichtbar")
	var parents_ok := true
	var names_ok := true
	for id: String in RAIL_ORDER:
		if String(rail.call("parent_of", id)) != String(SUB_PARENTS.get(id, "")):
			parents_ok = false
		var button: Button = rail.call("entry_button", id)
		if button == null or String(button.name) != String(OLD_NAMES[id]) or flow.find_child(String(OLD_NAMES[id]), true, false) != button:
			names_ok = false
	_check(parents_ok, "Leiste: Bauen, Werkstatt, Lager, Datenterminal unter Basis, RRR-Service unter Flugdeck")
	_check(names_ok, "Leiste: Knoepfe tragen die Altnamen (Navigate_*, BaseAction_*, OpenBaseServices) und sind per find_child auffindbar")
	var subs_visible := true
	for id: String in SUB_PARENTS:
		# A2: "Lager" ist kein sichtbarer Unterpunkt mehr (steht in "Leute & Material"); der Knoten bleibt als unsichtbares Ziel.
		subs_visible = subs_visible and (rail.call("entry_button", id) as Button).is_visible_in_tree() != (id in ["inventory", "data"])  # 01.12.2026: auch "Datenterminal" ist unsichtbar (Verwaltung in Polisa)
	_check(subs_visible, "Leiste: Unterpunkte sind immer offen")
	_check(presenter.find_child("ToggleSubmenu_base", true, false) == null and presenter.find_child("ToggleSubmenu_mission", true, false) == null, "Leiste: keine Klappknoepfe der Untermenues")
	_check(presenter.find_child("ToggleSkirmishShop", true, false) != null and not (presenter.find_child("ToggleSkirmishShop", true, false) as Control).is_visible_in_tree(), "Leiste: 'Aufbau & Einkauf' ist in der Kampagne unsichtbar")
	_check(String(rail.call("badge_text", "jobs")).is_empty(), "Leiste: Smart Mobile ohne Zahl (keine echte Quelle)")
	# --- Kopfzeile
	var header: Control = presenter.get("_shell_header")
	_check(header.is_visible_in_tree() and absf(header.get_global_rect().size.y - 32.0) < 0.5 and header.get_global_rect().position == Vector2.ZERO, "Kopfzeile: 32 hoch, oben am Bildrand")
	_check(String(header.call("path_text")).ends_with("› Heimatbasis"), "Kopfzeile: Pfad endet mit Heimatbasis (%s)" % String(header.call("path_text")))
	_check(String(header.call("stat_text", "people")).contains("unterwegs") and not String(header.call("stat_text", "credits")).is_empty(), "Kopfzeile: Kennzahlen (%s, %s)" % [String(header.call("stat_text", "credits")), String(header.call("stat_text", "people"))])
	# --- Karte randlos
	var host: Control = base.get("_host")
	_check(host.get_global_rect().position == Vector2.ZERO and host.get_global_rect().size == Vector2(1920, 1080), "Karte randlos: Ansicht fuellt das Fenster (%s)" % str(host.get_global_rect()))
	# --- Ohne Auswahl: Band weg
	base.call("clear_world_selection")
	await _settle(6)
	var band_holder: Control = base.get("_person_panel")
	_check(not band_holder.is_visible_in_tree() and not bool(base.call("is_band_visible")), "ohne Auswahl ist das Band weg")
	_check(not (presenter.call("get_overlay_safe_rect") as Rect2).size.y < 1079.0, "ohne Auswahl reicht die sichere Flaeche bis unten")
	# --- Leute-Karte waehlt wie ein Kartenklick
	var roster: Array = Array(screen.call("get_operations_snapshot").get("roster", []))
	var person_id := String(Dictionary(roster[0]).get("id", "")) if not roster.is_empty() else ""
	var card: Button = base.find_child("SelectPerson_" + person_id.validate_node_name(), true, false)
	_check(card != null and card.is_visible_in_tree(), "Leute-Karte der ersten Person ist sichtbar (%s)" % person_id)
	if card != null:
		await _click_at(card.get_global_rect().get_center())
		await _settle(6)
	_check(String(base.get("_selected_person_id")) == person_id and String(screen.get("_focused_unit_id")) == person_id, "Klick auf die Leute-Karte waehlt die Person wie ein Kartenklick (Auswahl und Fokus)")
	_check(band_holder.is_visible_in_tree() and bool(base.call("is_band_visible")), "mit Auswahl ist das Band da")
	var band_rect: Rect2 = band_holder.get_global_rect()
	var rail_w: float = float(rail.call("current_width"))
	_check(absf(band_rect.position.x - rail_w) < 1.0 and absf(band_rect.end.x - 1920.0) < 1.0 and absf(band_rect.end.y - 1080.0) < 1.0 and absf(band_rect.size.y - 120.0) < 1.0, "Band: von der Leistenkante bis zum rechten Rand, unten, 120 hoch (%s)" % str(band_rect))
	var safe: Rect2 = presenter.call("get_overlay_safe_rect")
	_check(safe.end.y <= band_rect.position.y, "sichere Flaeche endet ueber dem Band (%.0f / %.0f)" % [safe.end.y, band_rect.position.y])
	var band: Control = base.get("_band")
	await create_timer(0.4).timeout
	await _settle(4)
	var band_panel_rect: Rect2 = band.get_global_rect()
	_check(absf(band_panel_rect.position.x - rail_w) < 1.0 and absf(band_panel_rect.end.x - 1920.0) < 1.0, "Band: dunkler Grund durchgehend bis zum rechten Rand (%s)" % str(band_panel_rect))
	var name_label: Label = base.get("_person_name_label")
	_check(name_label.is_visible_in_tree() and not name_label.text.is_empty() and name_label.size.x > 20.0, "Band: Name der Person steht in der Detailkarte (%s)" % name_label.text)
	_check(String(header.tooltip_text).is_empty(), "Kopfzeile: kein Tooltip an der ganzen Kopfzeile")
	var tiles: Array = band.call("command_ids")
	_check(tiles == ["move", "base_board", "base_unboard", "equipment", "pilot", "base_sleep", "base_wake", "details", "base_cancel"], "Band: Kacheln in der Reihenfolge des Entwurfs (%s)" % str(tiles))
	var marker: Control = base.call("get_selection_marker")
	base.call("_refresh_screen_world_labels")
	await _settle(2)
	_check(marker != null and marker.is_visible_in_tree(), "gewaehlte Person hat eine Auswahlmarke (Eckwinkel)")
	var person_label: Label = Dictionary(base.get("_screen_world_labels")).get("person:" + person_id)
	_check(person_label != null and person_label.visible, "gewaehlte Person hat ein Namensschild")
	var other_visible := 0
	for key: String in Dictionary(base.get("_screen_world_labels")):
		if key.begins_with("terminal:") and (Dictionary(base.get("_screen_world_labels"))[key] as Label).visible:
			other_visible += 1
	_check(other_visible == 0, "Gebaeudenamen stehen nicht dauernd im Bild (%d sichtbar ohne Ueberfahren)" % other_visible)
	# --- Jeder Leisteneintrag oeffnet das richtige Fenster, immer nur eines
	for id: String in RAIL_ORDER:
		screen.call("request_operation", "navigate", {"mode": "base"})
		await _settle(6)
		var button: Button = rail.call("entry_button", id)
		if button.disabled:
			_check(false, "Leisteneintrag %s ist gesperrt" % id)
			continue
		button.pressed.emit()
		await _settle(10)
		var want: Array = WINDOWS.get(id, ["", ""])
		var current := String(drawer.call("current_id"))
		var kind := String(drawer.call("current_kind"))
		if id == "base":
			_check(current.is_empty(), "Basis: kein Fenster offen (beobachtet '%s')" % current)
		elif id == "map":
			var region: Control = presenter.get("_region_map")
			_check(current.is_empty() and region.is_visible_in_tree() and region.get_global_rect().position.x >= rail_w - 0.5, "Sternkarte: Flaeche rechts neben der Leiste, kein Fenster (%s)" % str(region.get_global_rect()))
		else:
			_check(current == String(want[0]) and kind == String(want[1]), "%s oeffnet %s als %s (beobachtet %s/%s)" % [id, want[0], want[1], current, kind])
			var strip: Control = drawer.call("panel")
			var device: Control = drawer.call("device_panel")
			var takes_clicks := int(strip.mouse_filter == Control.MOUSE_FILTER_STOP) + int(device.mouse_filter == Control.MOUSE_FILTER_STOP)
			_check(takes_clicks == 1, "%s: nur ein Fenster offen (nimmt Klicks: %d)" % [id, takes_clicks])
			var active: Control = drawer.call("active_panel")
			_check(active != null and Rect2(Vector2.ZERO, Vector2(1920, 1080)).encloses(active.get_global_rect()), "%s: Fenster liegt ganz im Bild (%s)" % [id, str(active.get_global_rect() if active != null else Rect2())])
		# A2: Trupp und Lager sind unsichtbare Ziele; markiert wird der sichtbare Eintrag "Leute & Material" (personnel).
		var marked_id: String = "personnel" if id in ["squad", "inventory", "data"] else id
		_check(String(rail.call("active_id")) == marked_id, "%s: Leisteneintrag %s ist aktiv markiert (beobachtet %s)" % [id, marked_id, String(rail.call("active_id"))])
	# --- Offenes Fenster verschluckt keinen Klick auf die Karte daneben (echte Eingabe)
	screen.call("request_operation", "navigate", {"mode": "base"})
	await _settle(6)
	(rail.call("entry_button", "build") as Button).pressed.emit()
	await _settle(10)
	var strip_rect: Rect2 = (drawer.call("active_panel") as Control).get_global_rect()
	var hits := [0]
	var counter := func(event: InputEvent) -> void:
		if event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
			hits[0] += 1
	host.gui_input.connect(counter)
	var beside := Vector2(strip_rect.end.x + 120.0, 540.0)
	await _click_at(beside)
	await _settle(2)
	host.gui_input.disconnect(counter)
	_check(hits[0] >= 1, "offener Streifen 'Bauen': Klick daneben (%s) kommt bei der Karte an (%d)" % [str(beside), hits[0]])
	_check(String(drawer.call("current_id")) == "build", "Klick daneben laesst den Streifen offen")
	# --- Smart Mobile: Annehmen nur bei nicht angenommenem, Abbrechen nur bei angenommenem Auftrag
	screen.call("request_operation", "navigate", {"mode": "base"})
	await _settle(6)
	(rail.call("entry_button", "jobs") as Button).pressed.emit()
	await _settle(10)
	var board: Control = presenter.get("_job_board")
	board.set("_job_id", "satellite_recovery")
	board.set("_details_expanded", true)
	board.call("refresh")
	await _settle(4)
	var accept: Button = board.get("_accept")
	var abandon: Button = board.get("_abandon")
	_check(accept.is_visible_in_tree() and not abandon.is_visible_in_tree(), "Smart Mobile, Auftrag offen: 'Auftrag annehmen' sichtbar, 'Auftrag abbrechen' nicht")
	# Geraet nach E1b: Reiter statt Grosstitel und Auswahlliste, Knoepfe in der Kampagnenkarte.
	var tabs: Control = board.find_child("DeviceTabs", true, false) as Control
	_check(tabs != null and tabs.is_visible_in_tree() and (board.find_child("DeviceTab_jobs", true, false) as Control).is_visible_in_tree(), "Smart Mobile: Reiter Aufträge/Börse/Routen/Nachrichten/Hilfe sichtbar")
	_check(not (board.get("_heading") as Control).is_visible_in_tree() and not (board.get("_jobs") as Control).is_visible_in_tree(), "Smart Mobile: kein Grosstitel, keine Auswahlliste oben")
	var job_card: Control = board.get("_detail_card")
	_check(job_card.get_global_rect().encloses(accept.get_global_rect()), "Smart Mobile: 'Auftrag annehmen' steht in der Kampagnenkarte")
	_check((board.get("_campaign_heading") as Label).is_visible_in_tree() and (board.get("_campaign_heading") as Label).text == "KAMPAGNE", "Smart Mobile: Abschnitt KAMPAGNE ueber der Karte")
	_check(String((board.get("_reward_label") as Label).text).ends_with("Credits"), "Smart Mobile: Belohnung rechts im Titel (%s)" % (board.get("_reward_label") as Label).text)
	_check((board.get("_facts_row") as Control).is_visible_in_tree() and not (board.get("_details") as Control).is_visible_in_tree(), "Smart Mobile: Angaben als drei kleine Spalten (Ort, Auftraggeber, Status)")
	_check(not (board.get("_show_map") as Button).disabled, "Smart Mobile: 'Auf Karte zeigen' ist ein normaler Zweitknopf")
	# Geraet nach E1b: feste Hoehe, Unterkante ueber den Leute-Karten samt Titel (die bleiben bei 1080 sichtbar).
	await create_timer(0.3).timeout
	var device_bottom: float = (drawer.call("device_panel") as Control).get_global_rect().end.y
	var people_node: Control = base.get("_people")
	_check(people_node.is_visible_in_tree() and device_bottom <= people_node.get_global_rect().position.y - 4.0, "1080: Geraet endet ueber den Leute-Karten (Unterkante %.0f, Leute ab %.0f)" % [device_bottom, people_node.get_global_rect().position.y])
	# Keine verwaisten Eckwinkel: jeder sichtbare Winkel hat ein sichtbares Ziel.
	var orphan := ""
	var corners_script: Script = load("res://scripts/ui/components/ui_selection_corners.gd")
	for node: Node in root.find_children("*", "Control", true, false):
		if node.get_script() == corners_script and (node as Control).visible:
			var corner_target: Control = node.get("target")
			if corner_target == null or not is_instance_valid(corner_target) or not corner_target.is_visible_in_tree():
				orphan = String(node.get_path())
	_check(orphan.is_empty(), "keine sichtbaren Eckwinkel ohne sichtbares Ziel (%s)" % orphan)
	# Hinweis bei offenem Geraet: Pfeil/Schild verdecken weder das Geraet noch eine Leistenbeschriftung.
	var tutorial: Node = flow.get("_campaign_tutorial")
	for i in 6:
		tutorial.call("refresh")
		await process_frame
	var hint_arrow: Control = tutorial.call("get_hint_arrow")
	var arrow_rect: Rect2 = hint_arrow.call("get_arrow_rect") if bool(hint_arrow.call("is_showing")) else Rect2()
	var covered_label := ""
	for label_node: Node in rail.find_children("Name", "Label", true, false):
		var rail_label: Label = label_node
		if rail_label.is_visible_in_tree() and arrow_rect.has_area() and arrow_rect.intersects(rail_label.get_global_rect()):
			covered_label = rail_label.text
	print("INFO Hinweis bei offenem Geraet: aktiv=%s Pfeil=%s Ziel=%s Layout=%s" % [String(tutorial.call("get_hint_arrows").call("get_active_hint_id")), str(arrow_rect), str(hint_arrow.get("_target")), str(Dictionary(hint_arrow.call("get_layout_snapshot")).get("box", ""))])
	_check(covered_label.is_empty(), "Hinweis bei offenem Geraet: Pfeil/Schild verdeckt keine Leistenbeschriftung (%s)" % covered_label)
	var device_window: Rect2 = presenter.call("get_shell_window_rect")
	var target_rect: Rect2 = hint_arrow.get("_target")
	_check(not arrow_rect.has_area() or device_window.grow(2.0).encloses(target_rect) or not arrow_rect.intersects(device_window), "Hinweis bei offenem Geraet: Pfeil/Schild liegt nicht ueber dem Geraet")
	var device_rect: Rect2 = (drawer.call("device_panel") as Control).get_global_rect()
	_check(absf(device_rect.size.x - 520.0) < 1.0 and absf(device_rect.position.x - (rail_w + 16.0)) < 1.0 and absf(device_rect.position.y - 48.0) < 1.0, "Smart Mobile: Geraet 520 breit, links Leiste + 16, oben 48 (%s)" % str(device_rect))
	# Knoepfe im Geraet und im Band zeigen ihren Text in voller Breite (Rueckschritt Feilrunde: leere Kaestchen).
	_check_button_texts(drawer.call("device_panel") as Control, "Geraet")
	_check_button_texts(base.get("_person_panel") as Control, "Band")
	# Echter Klick auf die Mitte von "Auftrag annehmen" nimmt den Auftrag an.
	await _click_at(accept.get_global_rect().get_center())
	await _settle(6)
	var job_status: String = String(Dictionary(Dictionary(Dictionary(flow.get("_singleplayer_runtime").call("get_snapshot")).get("campaign", {})).get("jobs", {})).get("satellite_recovery", {}).get("status", ""))
	_check(job_status in ["accepted", "active"], "Klick auf die Mitte von 'Auftrag annehmen' nimmt den Auftrag an (%s)" % job_status)
	board.set("_signature", "")
	board.call("refresh")
	await _settle(4)
	_check(not accept.is_visible_in_tree() and abandon.is_visible_in_tree(), "Smart Mobile, Auftrag angenommen: 'Auftrag abbrechen' sichtbar, 'Auftrag annehmen' nicht")
	_check((board.get("_accepted_marker") as Control).is_visible_in_tree(), "Smart Mobile, Auftrag angenommen: gruene Marke 'Angenommen'")
	_check(board.find_child("AcceptJob", true, false) != null and board.find_child("AbandonJob", true, false) != null and board.find_child("ShowOnMap", true, false) != null, "Smart Mobile: alle drei Knoten bleiben vorhanden")
	# O6 Korrektur 1: Kopfgeld-Dauerauftrag ueber denselben Weg wie die Aufnahmeprobe (request_operation des Bildschirms) annehmen:
	# LAEUFT GERADE steht sichtbar im Geraet-Ausschnitt, mit sichtbarem Knopf "Abgeben".
	var bounty: Dictionary = screen.call("request_operation", "standing_accept", {"order_id": "bounty:rebels"})
	_check(bool(bounty.get("ok", false)), "Kopfgeld annehmen ueber den Bildschirm: ok (%s)" % str(bounty.get("reason", bounty.get("message", ""))))
	board.set("_signature", "")
	board.call("refresh")
	await _settle(6)
	var running_box: Control = board.get("_running_box")
	var scroll_rect: Rect2 = (board.get("_scroll") as Control).get_global_rect()
	var abandon_row: Button = null
	for row_action: Node in board.find_children("RowAction", "Button", true, false):
		if (row_action as Control).is_visible_in_tree():
			abandon_row = row_action as Button
	_check(running_box.is_visible_in_tree() and (board.find_child("RunningOrdersHeading", true, false) as Control).is_visible_in_tree() and scroll_rect.encloses(running_box.get_global_rect()), "LAEUFT GERADE steht sichtbar im Geraet-Ausschnitt (ohne Scrollen)")
	_check(abandon_row != null and abandon_row.is_visible_in_tree() and abandon_row.text == "Abgeben" and scroll_rect.encloses(abandon_row.get_global_rect()), "Knopf 'Abgeben' sichtbar im Geraet-Ausschnitt")
	# --- "Versorgung öffnen" im Basisbild unsichtbar; Schiffsklick oeffnet den RRR-Service-Streifen
	screen.call("request_operation", "navigate", {"mode": "base"})
	await _settle(8)
	flow.call("_refresh_singleplayer_services")
	var toggle: Control = flow.get("_singleplayer_services_toggle")
	_check(not toggle.visible and not (flow.get("_singleplayer_services") as Control).visible, "Basisbild: 'Versorgung öffnen' und das alte Versorgungsfenster sind unsichtbar")
	var craft_id := String(Dictionary(Array(flow.get("_homebase_aircraft_definitions"))[0]).get("craft_id", ""))
	_check(bool(base.call("select_world_craft", craft_id)), "Schiff auf der Karte waehlbar")
	await _settle(8)
	_check(String(drawer.call("current_id")) == "service" and not toggle.visible, "Schiffsklick oeffnet den RRR-Service-Streifen (kein altes Fenster)")
	# --- Ziele der Hinweispfeile auffindbar und sichtbar, auch bei eingeklappter Leiste
	screen.call("request_operation", "navigate", {"mode": "base"})
	await _settle(6)
	for collapsed: bool in [false, true]:
		presenter.call("set_nav_collapsed", collapsed)
		await _settle(6)
		for target: String in ["Navigate_jobs", "Navigate_personnel", "Navigate_mission", "OpenBaseServices"]:
			var node: Control = flow.find_child(target, true, false) as Control
			_check(_visible_in_view(node) and node.get_global_rect().size.x >= 35.5 and node.get_global_rect().size.y >= 35.5, "Hinweisziel %s sichtbar (%s, Leiste %s)" % [target, str(node.get_global_rect() if node != null else Rect2()), "zu" if collapsed else "auf"])
	_check(absf(float(rail.call("current_width")) - 48.0) < 0.5, "eingeklappte Leiste ist 48 breit")
	presenter.call("set_nav_collapsed", false)
	await _settle(4)
	# --- 1280 x 720: Geraet und Streifen bleiben im Bild
	root.size = Vector2i(1280, 720)
	root.content_scale_size = Vector2i(1280, 720)
	await _settle(8)
	for id: String in ["jobs", "mission", "squad"]:
		screen.call("request_operation", "navigate", {"mode": "base"})
		await _settle(6)
		(rail.call("entry_button", id) as Button).pressed.emit()
		await _settle(10)
		var active: Control = drawer.call("active_panel")
		_check(active != null and Rect2(Vector2.ZERO, Vector2(1280, 720)).encloses(active.get_global_rect()), "1280x720: %s liegt ganz im Bild (%s)" % [id, str(active.get_global_rect() if active != null else Rect2())])
	root.size = Vector2i(1920, 1080)
	root.content_scale_size = Vector2i(1920, 1080)
	flow.queue_free()
	await process_frame
	print("HOMEBASE_SHELL passed=%d failed=%d" % [passed, failed])
	quit(1 if failed else 0)

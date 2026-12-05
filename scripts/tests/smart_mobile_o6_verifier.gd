extends SceneTree
## Paket O6 "Smart Mobile": Auftragskarten im Geraet (E1b). Echte Tafel im Geraetemodus, echter Kampagnenstand und echter
## Dauerauftrags-Besitzer; die Tafel liest nur (Fixture wie smart_mobile_job_cards_verifier). Prueft: ganze Karte klickbar (echter Klick
## auf die Mitte waehlt), Knopf in der Karte schluckt nicht doppelt, Sperrgrund sichtbar, Sprit hin und zurueck nur mit Daten, Ablaufring nur
## bei Frist (Farbe, Tooltip), LAEUFT GERADE mit "Abgeben", jeder sichtbare Knopf zeigt Text und ist breit genug, nichts ragt bei 1280x720 aus dem Geraet.
const CAMPAIGN = preload("res://scripts/core/singleplayer_campaign_state.gd")
const TRAVEL = preload("res://scripts/core/singleplayer_space_travel_state.gd")
const BOARD = preload("res://scripts/meta/singleplayer_job_board_presenter.gd")
const STANDING = preload("res://scripts/core/standing_orders_state.gd")
const RELAY := "side_relay_silence"
const LOCK_REASON := "Person und Kiste fehlen."
const DEVICE := Vector2(520, 528)
var passed := 0
var failed := 0


class SnapshotScreen extends Control:
	var snapshot: Dictionary = {}
	var commands: Array = []
	func get_operations_snapshot() -> Dictionary: return {"singleplayer": snapshot}
	func request_operation(operation: String, payload: Dictionary) -> Dictionary:
		commands.append([operation, payload])
		return {"ok": false, "reason": "read_only_fixture"}


func _init() -> void:
	call_deferred("_run")


func _check(value: bool, label: String) -> void:
	if value:
		passed += 1
	else:
		failed += 1
	print(("PASS " if value else "FAIL ") + label)


func _click(point: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = point
	motion.global_position = point
	root.push_input(motion, true)
	await process_frame
	for pressed: bool in [true, false]:
		var button := InputEventMouseButton.new()
		button.button_index = MOUSE_BUTTON_LEFT
		button.pressed = pressed
		button.position = point
		button.global_position = point
		button.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
		root.push_input(button, true)
		await process_frame
	await process_frame


func _settle(frames: int = 6) -> void:
	for i in frames:
		await process_frame


func _row_label(card: Control, part: String) -> Label:
	return card.find_child(part, true, false) as Label


func _run() -> void:
	root.size = Vector2i(1280, 720)
	var campaign_owner := CAMPAIGN.new()
	var travel_owner := TRAVEL.new()
	_check(campaign_owner.configure().get("ok", false) and travel_owner.configure("ship").get("ok", false), "echte Kampagne und Reise konfigurieren")
	var standing := STANDING.new()
	_check(standing.configure(JSON.parse_string(FileAccess.get_file_as_string("res://data/singleplayer/standing_orders.json"))), "echte Dauerauftraege konfigurieren")
	standing.set_names(load("res://scripts/mission/campaign_display_catalog.gd").LOCATION_NAMES, load("res://scripts/ui/components/personnel_inventory_panel.gd").LABELS)
	var screen := SnapshotScreen.new()
	root.add_child(screen)
	screen.position = Vector2(20, 20)
	screen.size = DEVICE
	screen.custom_minimum_size = DEVICE
	var board := BOARD.new()
	screen.add_child(board)
	board.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	board.configure(screen)
	board.call("set_device_mode", true)
	var campaign: Dictionary = campaign_owner.get_campaign_snapshot()
	campaign["job_availability"] = campaign_owner.get_job_availability(true)
	campaign["standing_orders"] = standing.get_snapshot({})
	campaign.job_availability["benit_delivery"] = {"visible": true, "shown_as_locked": true, "can_accept": false, "reason": "outpost_preparation_required", "message": LOCK_REASON}
	var travel: Dictionary = travel_owner.get_snapshot()
	travel["round_trip_fuel"] = {"satellite_crash": 24.0, "trade_outpost": 18.0}
	travel["fuel_reachability"] = {"satellite_crash": {"ok": true, "route_ok": true, "needed_total": 12.0, "available": 60.0}}
	screen.snapshot = {"mode": "campaign", "campaign": campaign, "space_travel": travel}
	board.set("_job_id", "satellite_recovery")
	board.set("_details_expanded", true)
	board.call("refresh")
	await _settle()
	var cards: Dictionary = board.get("_card_buttons")
	var detail: Control = board.get("_detail_card")
	var device_rect := Rect2(screen.position, DEVICE)
	# --- Sprit hin und zurueck
	var fuel_column: Control = board.find_child("Fact_fuel", true, false) as Control
	var fuel_value: Label = fuel_column.find_child("Value", true, false) as Label
	_check(fuel_column.is_visible_in_tree() and fuel_value.text == "24 von 60", "Sprit hin und zurueck: '24 von 60' aus round_trip_fuel und Tankstand (beobachtet \"%s\")" % fuel_value.text)
	_check(board.find_child("Fact_status", true, false) == null and board.find_child("Fact_danger", true, false) == null, "keine Spalte Status und keine Spalte Gefahr (keine Quelle im Spielstand)")
	travel["round_trip_fuel"] = {}
	board.call("refresh")
	await _settle(3)
	_check(not fuel_column.is_visible_in_tree(), "ohne Bedarfswert fuer den Ort bleibt die Spalte Sprit weg (kein Platzhalter)")
	travel["round_trip_fuel"] = {"satellite_crash": 24.0}
	travel["fuel_reachability"] = {}
	board.call("refresh")
	await _settle(3)
	_check(fuel_column.is_visible_in_tree() and fuel_value.text == "24", "ohne Tankstand nur der Bedarf ('24')")
	travel["fuel_reachability"] = {"satellite_crash": {"available": 10.0}}
	board.call("refresh")
	await _settle(3)
	_check(fuel_value.text == "24 von 10" and fuel_value.get_theme_color("font_color") == UiTokens.RED, "reicht der Tank nicht, steht der Wert rot (%s)" % fuel_value.text)
	travel["fuel_reachability"] = {"satellite_crash": {"available": 60.0}}
	board.call("refresh")
	await _settle(3)
	# --- Angaben: kein Umbruch in den Beschriftungen, Sprit-Beschriftung ganz sichtbar
	var place_value: Label = (board.find_child("Fact_place", true, false) as Control).find_child("Value", true, false) as Label
	var place_width: float = place_value.get_theme_font("font").get_string_size(place_value.text, HORIZONTAL_ALIGNMENT_LEFT, -1, place_value.get_theme_font_size("font_size")).x
	_check(not place_value.clip_text and place_value.text == "Neralis · Aschental" and place_value.get_line_count() == 1 and place_value.size.x + 1.0 >= place_width, "Ort-Wert steht vollstaendig, eine Zeile (\"%s\", %.0f >= %.0f)" % [place_value.text, place_value.size.x, place_width])
	var issuer_line: Label = board.get("_issuer_label")
	_check(issuer_line.is_visible_in_tree() and issuer_line.text.begins_with("Auftraggeber: ") and issuer_line.get_line_count() <= 2, "Auftraggeber als eigene Zeile (\"%s\")" % issuer_line.text)
	_check(board.find_child("Fact_issuer", true, false) == null, "keine Spalte Auftraggeber mehr")
	for column_name: String in ["Fact_place", "Fact_fuel"]:
		var caption: Label = (board.find_child(column_name, true, false) as Control).find_child("Caption", true, false) as Label
		var font: Font = caption.get_theme_font("font")
		var needed_caption: float = font.get_string_size(caption.text, HORIZONTAL_ALIGNMENT_LEFT, -1, caption.get_theme_font_size("font_size")).x
		_check(caption.get_line_count() == 1 and caption.size.x + 1.0 >= needed_caption, "%s: Beschriftung '%s' ohne Umbruch und nicht abgeschnitten (%.0f >= %.0f)" % [column_name, caption.text, caption.size.x, needed_caption])
	var summary_text: String = String((board.get("_summary") as Label).text)
	_check((board.get("_summary") as Control).is_visible_in_tree() and summary_text.ends_with(".") and not summary_text.contains(" · ") and (board.get("_summary") as Label).get_line_count() <= 2, "Kampagnenkarte zeigt den Kurztext als Satz, hoechstens 2 Zeilen (\"%s\")" % summary_text)
	# --- Reiter: nur der aktive hell
	var tab_colors := ""
	for tab_id: String in ["jobs", "market", "routes", "messages", "help"]:
		var tab: Button = board.find_child("DeviceTab_" + tab_id, true, false) as Button
		var expected: Color = UiTokens.TEXT if tab_id == "jobs" else UiTokens.TEXT_MUTED
		var shown: Color = tab.get_theme_color("font_disabled_color" if tab.disabled else "font_color")
		if shown != expected: tab_colors += " " + tab_id
	_check(tab_colors.is_empty(), "Reiter: nur der aktive in TEXT, alle anderen TEXT_MUTED (abweichend:%s)" % tab_colors)
	# --- Gesperrter Auftrag: Sperrgrund in der Unterzeile
	var locked_card: Button = cards.get("benit_delivery")
	_check(locked_card != null and locked_card.is_visible_in_tree(), "gesperrter Auftrag steht als Zeile unter WEITERE AUFTRAEGE")
	if locked_card != null:
		var reason: Label = _row_label(locked_card, "Sub")
		_check(reason != null and reason.is_visible_in_tree() and reason.text.contains(LOCK_REASON) and reason.text.begins_with("Gesperrt."), "Sperrgrund steht in der Unterzeile 'Gesperrt. ...' (beobachtet \"%s\")" % (reason.text if reason != null else "-"))
		var dashed: Control = locked_card.get_node_or_null("DashedFrame") as Control
		_check(dashed != null and dashed.visible, "gesperrte Zeile traegt den gestrichelten Rand")
		_check(not _row_label(locked_card, "Reason").visible and absf(locked_card.size.y - float(BOARD.ROW_HEIGHT)) < 1.0, "gesperrte Zeile: genau zwei Zeilen, Hoehe %.0f" % locked_card.size.y)
		var ring_locked: Control = locked_card.find_child("ExpiryRing", true, false) as Control
		_check(ring_locked != null and not ring_locked.visible, "Kampagnenauftrag ohne Frist: kein Ablaufring")
	_check((board.get("_more_heading") as Control).is_visible_in_tree(), "Abschnitt WEITERE AUFTRAEGE sichtbar, wenn es weitere Auftraege gibt")
	_check(not (cards.satellite_recovery as Control).visible, "der gerade gross offene Auftrag steht nur oben in der Karte (Zeile unsichtbar)")
	# --- Ganze Karte klickbar: echter Klick auf die Mitte der Zeile waehlt den Auftrag
	var commands_before: int = screen.commands.size()
	await _click(locked_card.get_global_rect().get_center())
	await _settle(3)
	_check(String(board.get("_job_id")) == "benit_delivery" and bool(board.get("_details_expanded")) and String((board.get("_dossier_heading") as Label).text) == String(campaign.jobs.benit_delivery.title), "Klick auf die Mitte der Zeile waehlt den gesperrten Auftrag (gewaehlt: %s)" % String(board.get("_job_id")))
	var reason_big: Label = board.get("_reason_label")
	_check(reason_big.is_visible_in_tree() and reason_big.text.contains(LOCK_REASON), "gewaehlter gesperrter Auftrag nennt den Sperrgrund in der Karte (\"%s\")" % reason_big.text)
	_check(screen.commands.size() == commands_before, "Klicks auf Karten geben keinen Befehl aus")
	_check(not (cards.benit_delivery as Control).visible and (cards.satellite_recovery as Control).visible, "nach der Wahl wechselt die Zeile: neu gewaehlte oben, vorige unten")
	# Klick auf die freie Flaeche der grossen Karte: bleibt gewaehlt, kein Befehl, kein Absturz
	var free_point: Vector2 = detail.get_global_rect().position + Vector2(detail.size.x - 6.0, detail.size.y * 0.5)
	await _click(free_point)
	await _settle(2)
	_check(String(board.get("_job_id")) == "benit_delivery" and screen.commands.size() == commands_before, "Klick auf freie Flaeche der grossen Karte: bleibt gewaehlt, kein Befehl")
	await _click((cards.satellite_recovery as Control).get_global_rect().get_center())
	await _settle(3)
	_check(String(board.get("_job_id")) == "satellite_recovery", "Klick auf die Zeile des ersten Auftrags waehlt ihn zurueck")
	# Eckwinkel um die gewaehlte Karte
	var corners_ok := false
	for node: Node in detail.get_children():
		if node.get_script() == load("res://scripts/ui/components/ui_selection_corners.gd") and (node as Control).visible:
			corners_ok = true
	_check(corners_ok, "gewaehlte Karte traegt Eckwinkel")
	# --- Knoepfe in der Karte schlucken nicht doppelt
	var accept: Button = board.get("_accept")
	commands_before = screen.commands.size()
	await _click(accept.get_global_rect().get_center())
	await _settle(3)
	var accept_commands: int = screen.commands.size() - commands_before
	_check(accept_commands == 1 and String(screen.commands[screen.commands.size() - 1][0]) == "accept_job", "Klick auf 'Auftrag annehmen' loest genau einen Befehl aus (%d)" % accept_commands)
	_check(String(board.get("_job_id")) == "satellite_recovery" and bool(board.get("_details_expanded")), "Knopf in der Karte laesst die Wahl unveraendert")
	# --- Dauerauftraege: Zeile klickbar, gesperrte mit Sperrgrund
	var standing_box: Control = board.get("_standing_box")
	var mining: Button = standing_box.find_child("StandingOrder_mining_satellite_crash_a_benit", true, false) as Button
	_check(mining != null and mining.is_visible_in_tree(), "gesperrter Dauerauftrag (Mining) als Zeile da")
	if mining != null:
		_check(_row_label(mining, "Sub").text == "Gesperrt. Braucht: Hand-Mining-Tool.", "Mining: Unterzeile 'Gesperrt. Braucht: Hand-Mining-Tool.' (\"%s\")" % _row_label(mining, "Sub").text)
		var open_row: Button = standing_box.find_child("StandingOrder_freight_trade_outpost_c_benit", true, false) as Button
		_check(open_row != null and absf(open_row.size.y - mining.size.y) < 1.0, "gesperrte Zeile gleich hoch wie eine normale (%.0f / %.0f)" % [mining.size.y, open_row.size.y if open_row != null else -1.0])
		_check(mining.tooltip_text.contains("Mining-Schiff"), "der ganze Satz steht im Tooltip")
		(board.get("_scroll") as ScrollContainer).ensure_control_visible(mining)
		await _settle(3)
		await _click(mining.get_global_rect().get_center())
		await _settle(3)
		_check(String(board.get("_standing_id")) == "mining:satellite_crash:a_benit" and bool((board.get("_reason_label") as Control).is_visible_in_tree()), "Klick auf die Mitte der Dauerauftrag-Zeile waehlt ihn, Sperrgrund steht in der Karte")
		_check(screen.commands.size() == commands_before + 1, "Klick auf Dauerauftrag-Zeile gibt keinen Befehl aus")
	# --- LAEUFT GERADE: Kopfgeld angenommen -> Zeile oben mit "Abgeben"
	standing.accept("bounty:rebels", {})
	campaign["standing_orders"] = standing.get_snapshot({})
	board.set("_standing_id", "")
	board.call("refresh")
	await _settle(4)
	var bounty: Button = board.find_child("StandingOrder_bounty_rebels", true, false) as Button
	var running_box: Control = board.get("_running_box")
	_check(running_box.is_visible_in_tree() and bounty != null and bounty.get_parent() == running_box, "laufender Dauerauftrag steht unter LAEUFT GERADE")
	_check((board.find_child("RunningOrdersHeading", true, false) as Label).is_visible_in_tree() and (board.find_child("RunningOrdersHeading", true, false) as Label).text == "LÄUFT GERADE", "Abschnittszeile LAEUFT GERADE")
	var action: Button = bounty.find_child("RowAction", true, false) as Button
	_check(action != null and action.is_visible_in_tree() and action.text == "Abgeben", "laufender Kopfgeld-Auftrag hat den Knopf 'Abgeben'")
	_check(_row_label(bounty, "Price") != null and not _row_label(bounty, "Price").visible, "statt des Lohns steht der Knopf")
	var bounty_sub: Label = _row_label(bounty, "Sub")
	var bounty_sub_width: float = bounty_sub.get_theme_font("font").get_string_size(bounty_sub.text, HORIZONTAL_ALIGNMENT_LEFT, -1, bounty_sub.get_theme_font_size("font_size")).x
	_check(bounty_sub.text == "Läuft · 50 Credits je Gegner" and bounty_sub.size.x + 1.0 >= bounty_sub_width, "LAEUFT GERADE: kurze Zustandszeile, nicht gekuerzt (\"%s\")" % bounty_sub.text)
	var action_height: float = action.size.y
	_check(absf(action_height - float(UiTokens.H_COMPACT)) < 1.0, "'Abgeben' ist H_COMPACT hoch (%.0f)" % action_height)
	# Liste endet an einer Zeilengrenze: keine Zeile ist von der Unterkante der Liste angeschnitten
	(board.get("_scroll") as ScrollContainer).scroll_vertical = 0
	await _settle(4)
	var list_rect: Rect2 = (board.get("_scroll") as Control).get_global_rect()
	var cut_row := ""
	for row_node: Node in board.find_children("*", "Button", true, false):
		var row_button := row_node as Button
		if row_button.is_visible_in_tree() and row_button.get_node_or_null("Row") != null:
			var rr: Rect2 = row_button.get_global_rect()
			if rr.position.y < list_rect.end.y - 0.5 and rr.end.y > list_rect.end.y + 0.5: cut_row += " " + String(row_button.name)
	_check(cut_row.is_empty(), "Liste endet an einer Zeilengrenze, keine angeschnittene Zeile (%s)" % cut_row)
	(board.get("_scroll") as ScrollContainer).scroll_vertical = 0
	await _settle(3)
	commands_before = screen.commands.size()
	var standing_before: String = String(board.get("_standing_id"))
	await _click(action.get_global_rect().get_center())
	await _settle(3)
	_check(screen.commands.size() == commands_before + 1 and String(screen.commands[screen.commands.size() - 1][0]) == "standing_abandon" and String(Dictionary(screen.commands[screen.commands.size() - 1][1]).get("order_id", "")) == "bounty:rebels", "Klick auf 'Abgeben' loest genau einen Befehl standing_abandon aus")
	_check(String(board.get("_standing_id")) == standing_before, "Knopf in der Zeile oeffnet nicht zusaetzlich die Karte")
	await _click(bounty.get_global_rect().position + Vector2(24, bounty.size.y * 0.5))
	await _settle(3)
	_check(String(board.get("_standing_id")) == "bounty:rebels", "Klick auf die Zeile neben dem Knopf waehlt den laufenden Auftrag")
	# --- Ablaufring nur bei Frist (Nebenauftrag im Angebot)
	board.set("_standing_id", "")
	campaign.job_availability[RELAY] = {"visible": true, "can_accept": true, "shown_as_locked": false, "reason": "", "message": "", "side": true, "faction": "verwaltung", "landings_left": 2, "cooldown_left": 0}
	board.set("_signature", "")
	board.call("refresh")
	await _settle(4)
	cards = board.get("_card_buttons")
	var side_card: Button = cards.get(RELAY)
	_check(side_card != null and side_card.is_visible_in_tree(), "Nebenauftrag mit Frist als Zeile da")
	if side_card != null:
		var ring: Control = side_card.find_child("ExpiryRing", true, false) as Control
		_check(ring != null and ring.visible, "Nebenauftrag mit Frist: Ablaufring sichtbar")
		if ring != null:
			_check(absf(float(ring.get("fraction")) - 2.0 / 3.0) < 0.01 and String(ring.tooltip_text) == "Noch 2 von 3 Heimlandungen", "Ring: Fuellung 2/3, Tooltip nennt die Restzeit (\"%s\")" % ring.tooltip_text)
			_check(ring.call("fill_color") == UiTokens.TEXT_MUTED, "Ring ab 25 Prozent in TEXT_MUTED")
			_check(ring.get_global_rect().size.x >= 16.0 and ring.get_global_rect().size.x <= 20.5, "Ring hat Zeichengroesse 16 bis 20 (%.0f)" % ring.get_global_rect().size.x)
		campaign.job_availability[RELAY]["landings_left"] = 0
		board.call("refresh")
		await _settle(3)
		# Die Karten werden bei geaenderten Daten neu gebaut: neu holen.
		side_card = (board.get("_card_buttons") as Dictionary).get(RELAY)
		ring = side_card.find_child("ExpiryRing", true, false) as Control
		_check(ring != null and ring.visible and ring.call("fill_color") == UiTokens.AMBER, "unter 25 Prozent Rest wird der Ring AMBER")
		campaign.job_availability[RELAY]["landings_left"] = 2
		board.call("refresh")
		await _settle(3)
		side_card = (board.get("_card_buttons") as Dictionary).get(RELAY)
		(board.get("_scroll") as ScrollContainer).ensure_control_visible(side_card)
		await _settle(2)
		await _click(side_card.get_global_rect().get_center())
		await _settle(3)
		_check(String(board.get("_job_id")) == RELAY and (board.get("_detail_ring") as Control).is_visible_in_tree(), "gewaehlter Nebenauftrag mit Frist: Ring auch an der grossen Karte")
		var first_row: Control = (board.get("_card_buttons") as Dictionary).satellite_recovery
		(board.get("_scroll") as ScrollContainer).ensure_control_visible(first_row)
		await _settle(2)
		await _click(first_row.get_global_rect().get_center())
		await _settle(3)
		_check(not (board.get("_detail_ring") as Control).is_visible_in_tree(), "gewaehlter Auftrag ohne Frist: kein Ring an der grossen Karte")
	# --- Knopftexte, Breiten, Ueberstand bei 1280x720
	var empty := ""
	var narrow := ""
	for node: Node in board.find_children("*", "BaseButton", true, false):
		var button := node as Button
		if button == null or not button.is_visible_in_tree():
			continue
		var child_text := ""
		for label_node: Node in button.find_children("*", "Label", true, false):
			child_text += (label_node as Label).text
		if button.text.is_empty() and child_text.is_empty() and button.icon == null:
			empty += " " + String(button.name)
		if not button.text.is_empty() and button.autowrap_mode == TextServer.AUTOWRAP_OFF and not button.text.contains("\n"):
			var font: Font = button.get_theme_font("font")
			var needed: float = font.get_string_size(button.text, HORIZONTAL_ALIGNMENT_LEFT, -1, button.get_theme_font_size("font_size")).x
			var box: StyleBox = button.get_theme_stylebox("normal")
			if box != null:
				needed += box.get_margin(SIDE_LEFT) + box.get_margin(SIDE_RIGHT)
			if button.size.x + 1.0 < needed:
				narrow += " %s(%.0f<%.0f)" % [button.name, button.size.x, needed]
	_check(empty.is_empty(), "jeder sichtbare Knopf zeigt Text oder Zeichen (%s)" % empty)
	_check(narrow.is_empty(), "jeder sichtbare Knopf ist mindestens so breit wie sein Text (%s)" % narrow)
	var outside := ""
	for node: Node in board.find_children("*", "Control", true, false):
		var control := node as Control
		if control.is_visible_in_tree() and control.get_global_rect().size.x > 0.0 and control.get_global_rect().end.x > device_rect.end.x + 1.0 and not (control is ScrollBar):
			outside += " %s(%.0f>%.0f)" % [control.name, control.get_global_rect().end.x, device_rect.end.x]
	_check(outside.is_empty(), "nichts ragt rechts aus dem Geraet (%s)" % outside)
	var cut_text := ""
	for node: Node in board.find_children("*", "Label", true, false):
		var label := node as Label
		if label.is_visible_in_tree() and label.clip_text and label.autowrap_mode == TextServer.AUTOWRAP_OFF and not label.text.is_empty():
			var needed_width: float = label.get_theme_font("font").get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size("font_size")).x
			# Nur Unterzeilen der Listenzeilen duerfen gekuerzt enden (voller Text im Tooltip); alles andere im Geraet steht ganz.
			if label.size.x + 1.0 < needed_width and label.name != "Sub":
				cut_text += " %s \"%s\"" % [label.name, label.text]
	print("INFO Zeilentexte abgeschnitten: ", cut_text if not cut_text.is_empty() else "keine")
	_check(cut_text.is_empty(), "kein sichtbares Label im Geraet endet mit Auslassungspunkten (ausser Unterzeilen): %s" % cut_text)
	screen.queue_free()
	await process_frame
	print("SMART_MOBILE_O6 passed=%d failed=%d" % [passed, failed])
	quit(1 if failed else 0)

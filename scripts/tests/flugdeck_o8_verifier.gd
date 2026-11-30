extends SceneTree
## Paket O8 (Flugdeck): Plaetze auf dem Schiffsumriss, drei Bereitschafts-Lampen aus dem Zustand, Pulsieren freier Plaetze beim Ziehen
## (nur ohne reduzierte Bewegung), Einrasten, Ziehen Person -> Platz im echten Flugdeck, Knoepfe und Breite bei 1920 und 1280.
const SHIP_DETAIL: GDScript = preload("res://scripts/ui/components/ship_detail_panel.gd")
const DRAG_SURFACE: GDScript = preload("res://scripts/meta/operations_drag_surface.gd")
var checks := 0
var failures := 0


func _init() -> void:
	call_deferred("_run")


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: ", label)
	else:
		print("PASS: ", label)


func _settle(presenter: Node, frames: int = 6) -> void:
	presenter.call("refresh")
	for i in frames:
		await process_frame


func _run() -> void:
	root.size = Vector2i(1920, 1080)
	UiMotion.set_reduced(false)
	load("res://scripts/meta/game_start_contract.gd").request_start(self, "campaign", "new")
	var flow: Node = load("res://scenes/meta/meta_layer_test.tscn").instantiate()
	root.add_child(flow)
	await process_frame
	var screen: Node = flow.get_node("HomebaseScreen")
	screen.request_operation("navigate", {"mode": "mission"})
	var presenter: Node = screen.get("_operations_presenter")
	for resolution: Vector2i in [Vector2i(1920, 1080), Vector2i(1280, 720)]:
		root.size = resolution
		(screen as Control).set_deferred("size", Vector2(resolution))
		await process_frame
		if (screen as Control).size != Vector2(resolution):
			(screen as Control).size = Vector2(resolution)
		for i in 24:
			await process_frame
		await _settle(presenter, 4)
		_layout(presenter, "%s" % resolution)
	await _real_window(screen, presenter)
	root.size = Vector2i(1920, 1080)
	await _settle(presenter, 10)
	_real_lamps(screen, presenter)
	_lamp_rules(presenter)
	await _standalone()
	await _real_drag(screen, presenter)
	UiMotion.set_reduced(false)
	flow.queue_free()
	await process_frame
	print("FLUGDECK_O8 passed=%d failed=%d" % [checks - failures, failures])
	quit(1 if failures else 0)


## Plaetze liegen auf dem Umriss, nichts ragt heraus, Knoepfe zeigen ihren Text ganz, Lampenzeile passt.
func _layout(presenter: Node, tag: String) -> void:
	var detail: Control = presenter.find_child("ShipDetail", true, false) as Control
	check(detail != null and detail.is_visible_in_tree(), "Schiffsdetail sichtbar " + tag)
	if detail == null:
		return
	var deck: Control = detail.find_child("SeatDeck", true, false) as Control
	var outline: TextureRect = detail.find_child("ShipOutline", true, false) as TextureRect
	check(deck != null and outline != null and outline.texture != null and outline.visible, "Umriss des Entermessers liegt im Deck " + tag)
	if deck == null or outline == null:
		return
	check(outline.mouse_filter == Control.MOUSE_FILTER_IGNORE and outline.get_index() == 0, "Umriss ist das unterste Kind des Decks und faengt keine Klicks " + tag)
	var deck_rect: Rect2 = deck.get_global_rect()
	check(outline.get_global_rect().size.is_equal_approx(deck_rect.size), "Umriss fuellt das ganze Deck " + tag)
	var contour: TextureRect = detail.find_child("ShipContour", true, false) as TextureRect
	check(contour != null and contour.texture != null and contour.visible and contour.self_modulate.is_equal_approx(Color(UiTokens.TEXT_MUTED, 0.7)), "Kontur in TEXT_MUTED (0,7) liegt ueber der Fuellung " + tag)
	check(outline.self_modulate.is_equal_approx(Color(UiTokens.LINE, 0.25)), "Fuellung LINE mit Deckkraft 0,25 " + tag)
	# Das Rechteck des Umrisses selbst: Bild mit Seitenverhaeltnis eingepasst, zentriert im Deck.
	var texture_size: Vector2 = outline.texture.get_size()
	check(outline.stretch_mode == TextureRect.STRETCH_KEEP_ASPECT_CENTERED and texture_size.x > 0.0, "Umriss behaelt das Seitenverhaeltnis " + tag)
	var fit: float = minf(deck_rect.size.x / texture_size.x, deck_rect.size.y / texture_size.y)
	var hull := Rect2(deck_rect.get_center() - texture_size * fit * 0.5, texture_size * fit)
	check(hull.size.x >= deck_rect.size.x - 1.5 or hull.size.y >= deck_rect.size.y - 1.5, "Umriss fuellt Breite oder Hoehe des Decks (so gross wie das Deck zulaesst) %s: %s x %s in %s" % [tag, hull.size.x, hull.size.y, deck_rect.size])
	# Karten deckend: keine Linie laeuft durch Kartentext.
	var opaque := true
	var all_seats: Array = detail.find_children("TroopSlot_*", "", true, false)
	all_seats.append(detail.find_child("PilotSlot", true, false))
	all_seats.append(detail.find_child("GunnerSlot", true, false))
	for seat_node: Node in all_seats:
		var seat_box := (seat_node as Control).get_theme_stylebox("panel") as StyleBoxFlat
		if seat_box == null or seat_box.bg_color.a < 0.999:
			opaque = false
	check(opaque, "alle Platzkarten sind deckend (kein Umriss unter dem Text) " + tag)
	var gunner_card: Control = detail.find_child("GunnerSlot", true, false) as Control
	check(gunner_card.find_child("GunnerPortrait", true, false) != null and gunner_card.find_child("GunnerInfo", true, false) != null, "Turmschuetze ist eine Karte mit Portraet, Name und Rolle " + tag)
	check(detail.is_ancestor_of(presenter.find_child("CraftSelector", true, false)) and detail.is_ancestor_of(presenter.find_child("PadSelector", true, false)) and detail.is_ancestor_of(presenter.find_child("StartMission", true, false)), "Schiffswahl, Flugdeckwahl und Abheben liegen im Schiffsdetail " + tag)
	var header: Control = detail.find_child("ShipHeader", true, false) as Control
	var name_node: Control = detail.find_child("CraftName", true, false) as Control
	check(header.get_index() < name_node.get_index() and name_node.get_index() < deck.get_index() and deck.get_index() < detail.find_child("ShipActions", true, false).get_index(), "Reihenfolge im Schiff: Kopf, Name, Lampen, Deck, Knoepfe " + tag)
	var seats: Array = [detail.find_child("PilotSlot", true, false)]
	if (detail.find_child("GunnerSlot", true, false) as Control).visible:
		seats.append(detail.find_child("GunnerSlot", true, false))
	seats.append_array(detail.find_children("TroopSlot_*", "", true, false))
	var inside := true
	for seat: Control in seats:
		var seat_rect: Rect2 = seat.get_global_rect()
		# Seitlich im Umriss; senkrecht im Deck (Nase und Heck des Umrisses reichen bis an den Deckrand).
		if not Rect2(hull.position.x, deck_rect.position.y, hull.size.x, deck_rect.size.y).grow(0.5).encloses(seat_rect):
			inside = false
			print("AUSSERHALB ", seat.name, " ", seat_rect, " Umriss ", hull)
	check(seats.size() >= 3 and inside, "alle %d Plaetze liegen innerhalb des Umriss-Rechtecks %s" % [seats.size(), tag])
	# Platzkarten sind kompakt (kein Vollbreitenbalken): Passagierplaetze hoechstens die halbe Deckbreite.
	var compact := true
	for seat: Control in detail.find_children("TroopSlot_*", "", true, false):
		if seat.size.x > deck_rect.size.x * 0.5:
			compact = false
	check(compact, "Passagierplaetze sind kompakte Karten (hoechstens halbe Deckbreite) " + tag)
	# Leere Plaetze: ruhige Flaeche ohne Rand, ohne Schraffur (der Merker Hatch zeichnet nichts).
	var borderless := true
	var empties := 0
	for seat: Control in detail.find_children("TroopSlot_*", "", true, false):
		var hatch_node: Control = seat.find_child("Hatch", true, false) as Control
		if hatch_node != null and hatch_node.visible:
			empties += 1
			var box := seat.get_theme_stylebox("panel") as StyleBoxFlat
			if box == null or box.border_width_left != 0 or box.border_width_top != 0:
				borderless = false
	check(borderless, "%d leere Plaetze ohne Rand %s" % [empties, tag])
	# Kein Debug-Name im Bild: kein 3D-Schiffsname mit Kennung.
	var debug_text := false
	var signs := 0
	for node: Node in (presenter.get("_base") as Node).find_children("ShipSign", "Sprite3D", true, false):
		signs += 1
		if String(node.get_meta("sign_text", "")).contains("dropship_"):
			debug_text = true
			print("DEBUGNAME ", node.get_meta("sign_text", ""))
	for node: Node in (presenter.get("_base") as Node).find_children("*", "Label3D", true, false):
		if String((node as Label3D).text).contains("dropship_"):
			debug_text = true
			print("DEBUGNAME ", (node as Label3D).text)
	check(not debug_text and signs >= 1, "Schiffsschild im Bild (%d) ohne Kennung %s" % [signs, tag])
	var status_node: Label = detail.find_child("CraftStatus", true, false) as Label
	check(not (presenter.get("_craft_status") as Control).visible and (status_node.text == "Bereit" or status_node.text == "Nicht bereit"), "Kopfzeile nur 'Bereit' / 'Nicht bereit' (ohne Grund, den zeigen die Lampen): '%s' %s" % [status_node.text, tag])
	var scroll: Control = presenter.find_child("ShipDetailScroll", true, false) as Control
	var limit: float = scroll.get_global_rect().end.x + 0.5
	var sticks_out := false
	for node: Node in detail.find_children("*", "Control", true, false):
		var control := node as Control
		if control.is_visible_in_tree() and control.get_global_rect().size.x > 0.0 and control.get_global_rect().end.x > limit:
			sticks_out = true
			print("RAGT ", control.get_path(), " ", control.get_global_rect())
	check(not sticks_out, "nichts im Schiffsdetail ragt rechts heraus " + tag)
	# Korrekturrunde 3: das Deck ist ohne Scrollen ganz sichtbar (unterstes Platz-Rect im sichtbaren Spaltenbereich), kein Scrollbalken noetig.
	# Nur wenn die Flaeche so gross ist wie im Spiel (Bezugsgroesse 1080 hoch, auch bei 1280x720-Fenster dank Streckung); das erzwungene
	# 1280x720-Layout dieses Laufs (Flaeche logisch nur 720 hoch) misst _real_window.
	if scroll.size.y >= 800.0:
		_fit_checks(presenter, tag)
	# Abheben ist der Hauptknopf: H_PRIMARY, volle Breite; Einsteigen/Absetzen sind kleine Zweitknoepfe (H_COMPACT).
	var start_node: Button = presenter.find_child("StartMission", true, false) as Button
	check(start_node.custom_minimum_size.y >= UiTokens.H_PRIMARY and start_node.size.x >= detail.size.x * 0.9, "Abheben: H_PRIMARY und volle Breite (%s) %s" % [start_node.size, tag])
	for button_name: String in ["BoardFireteam", "UnboardFireteam"]:
		var second: Button = presenter.find_child(button_name, true, false) as Button
		check(second.custom_minimum_size.y == UiTokens.H_COMPACT and second.size.y <= UiTokens.H_COMPACT + 8.0, "%s ist ein kleiner Zweitknopf (H_COMPACT) %s" % [button_name, tag])
	check(absf(presenter.find_child("PadSelector", true, false).global_position.y - presenter.find_child("CraftSelector", true, false).global_position.y) < 6.0 and presenter.find_child("CraftSelector", true, false).global_position.x > presenter.find_child("PadSelector", true, false).global_position.x, "Flugdeck- und Schiffswahl stehen nebeneinander in einer Zeile " + tag)
	var drop_box: StyleBox = (presenter.find_child("CraftFireteamDropTarget", true, false) as Control).get_theme_stylebox("panel")
	check(drop_box is StyleBoxEmpty, "Schiffswahl ohne Aussenrahmen " + tag)
	# Zustand Abheben: moeglich = AMBER mit INK-Schrift, gesperrt = ohne Amber (gedimmt).
	var was_disabled: bool = start_node.disabled
	start_node.disabled = false
	var go_style := start_node.get_theme_stylebox("normal") as StyleBoxFlat
	check(go_style.bg_color.is_equal_approx(UiTokens.AMBER) and start_node.get_theme_color("font_color").is_equal_approx(UiTokens.INK), "Abheben bei bereit: AMBER gefuellt, Schrift INK %s" % tag)
	var off_style := start_node.get_theme_stylebox("disabled") as StyleBoxFlat
	check(not off_style.bg_color.is_equal_approx(UiTokens.AMBER) and start_node.get_theme_color("font_disabled_color").is_equal_approx(UiTokens.TEXT_DISABLED), "Abheben gesperrt: ohne Amber, gedimmt " + tag)
	start_node.disabled = was_disabled
	# Lampen: Grund steht neben dem Namen, Punkt 18 px.
	for lamp_row: Node in detail.find_child("ReadinessLamps", true, false).get_children():
		var reason_node: Label = lamp_row.find_child("LampReason", true, false) as Label
		check(not reason_node.text.is_empty() and (lamp_row.find_child("LampDot", true, false) as Control).custom_minimum_size == Vector2(18, 18), "Lampe %s: Kurzgrund '%s' und Punkt 18 px %s" % [lamp_row.name, reason_node.text, tag])
	# Schrift: jeder sichtbare Text im Schiffsdetail mindestens FONT_14; Platzstatus und Knoepfe FONT_16.
	var small_text := 0
	for label_node: Node in detail.find_children("*", "Label", true, false):
		var text_label := label_node as Label
		if text_label.is_visible_in_tree() and not text_label.text.is_empty() and text_label.get_theme_font_size("font_size") < UiTokens.FONT_14:
			small_text += 1
			print("KLEINE SCHRIFT ", text_label.get_path(), " ", text_label.text)
	check(small_text == 0, "kein sichtbarer Text im Schiffsdetail unter FONT_14 " + tag)
	check(start_node.get_theme_font_size("font_size") == UiTokens.FONT_16 and (presenter.find_child("BoardFireteam", true, false) as Button).get_theme_font_size("font_size") == UiTokens.FONT_16, "Abheben und Trupp-Knoepfe in FONT_16 " + tag)
	var cargo_box: StyleBox = (detail.find_child("Cargo", true, false) as Control).get_theme_stylebox("panel")
	check(cargo_box is StyleBoxEmpty, "Fracht ist reiner Text ohne Eingabe-Linie " + tag)
	var heading: Label = (presenter.get("_columns")["equipment"] as Control).get_meta("title_label") as Label
	var focus_line: ColorRect = (presenter.get("_columns")["equipment"] as Control).get_meta("focus_line") as ColorRect
	check(focus_line.color.is_equal_approx(UiTokens.AMBER), "Ueberschrift der aktiven Spalte (Schiff) mit Amber-Strich %s" % tag)
	check(presenter.find_child("ReturnZoneFrame", true, false) != null, "Rueckgabe-Zone mit gestricheltem Rahmen " + tag)
	# Lampen: drei, mit Namen in voller Breite.
	var lamps: Control = detail.find_child("ReadinessLamps", true, false) as Control
	check(lamps != null and lamps.visible and lamps.get_child_count() == 3, "drei Lampen sichtbar " + tag)
	if lamps != null:
		for lamp: Control in lamps.get_children():
			var caption: Label = lamp.find_child("LampName", true, false) as Label
			var font_size: int = caption.get_theme_font_size("font_size")
			var wanted: float = caption.get_theme_font("font").get_string_size(caption.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
			check(font_size >= UiTokens.FONT_14 and caption.size.x + 0.5 >= wanted, "Lampenname '%s' ganz lesbar (%d >= %d) %s" % [caption.text, int(caption.size.x), int(wanted), tag])
	# Knoepfe mit Text: Breite reicht fuer die laengste Zeile.
	for button_name: String in ["BoardFireteam", "UnboardFireteam", "StartMission"]:
		var button: Button = presenter.find_child(button_name, true, false) as Button
		if button == null or not button.is_visible_in_tree():
			continue
		var widest := 0.0
		var button_font: Font = button.get_theme_font("font")
		for line in button.text.split("\n"):
			widest = maxf(widest, button_font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, button.get_theme_font_size("font_size")).x)
		# Mit Zeilenumbruch (Abheben mit Grund) darf die laengste Zeile breiter sein; dann zaehlt, dass nichts abgeschnitten wird.
		check(button.size.x + 0.5 >= widest or (button.autowrap_mode != TextServer.AUTOWRAP_OFF and not button.clip_text), "Knopf %s zeigt seinen Text ganz (%d >= %d) %s" % [button_name, int(button.size.x), int(widest), tag])


## Deck ganz sichtbar ohne Scrollen: unterstes Platz-Rect im sichtbaren Spaltenbereich, keine Scrollleiste noetig.
func _fit_checks(presenter: Node, tag: String) -> void:
	var detail: Control = presenter.find_child("ShipDetail", true, false) as Control
	var scroll: Control = presenter.find_child("ShipDetailScroll", true, false) as Control
	var lowest := 0.0
	for seat_control: Node in detail.find_children("TroopSlot_*", "", true, false):
		lowest = maxf(lowest, (seat_control as Control).get_global_rect().end.y)
	check(lowest > 0.0 and lowest <= scroll.get_global_rect().end.y + 0.5, "unterstes Platz-Rect (%s) liegt im sichtbaren Spaltenbereich (bis %s) %s" % [lowest, scroll.get_global_rect().end.y, tag])
	check(detail.get_combined_minimum_size().y <= scroll.size.y + 1.0, "Schiffsspalte braucht keinen Scrollbalken (%s <= %s) %s" % [detail.get_combined_minimum_size().y, scroll.size.y, tag])


## 1280x720-Fenster wie im Spiel: die Flaeche bleibt logisch in Bezugsgroesse (Streckung), die Schiffsspalte passt ohne Scrollen.
func _real_window(screen: Node, presenter: Node) -> void:
	root.size = Vector2i(1280, 720)
	var logical: Vector2 = root.get_visible_rect().size
	print("FENSTER 1280x720 logische Flaeche ", logical)
	(screen as Control).size = logical
	for i in 24:
		await process_frame
	await _settle(presenter, 6)
	var scroll: Control = presenter.find_child("ShipDetailScroll", true, false) as Control
	check(scroll.size.y >= 800.0, "1280x720-Fenster: logische Flaeche in Bezugsgroesse (Schiffsspalte %s hoch)" % scroll.size.y)
	_fit_checks(presenter, "1280x720-Fenster")
	root.size = Vector2i(1920, 1080)
	(screen as Control).size = Vector2(1920, 1080)
	for i in 12:
		await process_frame


## Lampen im echten Flugdeck stimmen mit dem Schnappschuss ueberein.
func _real_lamps(screen: Node, presenter: Node) -> void:
	var detail: Node = presenter.find_child("ShipDetail", true, false)
	var snapshot: Dictionary = screen.call("get_operations_snapshot")
	var craft: Dictionary = Dictionary(snapshot.get("selected_craft", {}))
	var supply: Dictionary = Dictionary(Dictionary(snapshot.get("singleplayer", {})).get("supply", {}))
	var fuel: float = float(Dictionary(supply.get("fuel_by_craft_id", {})).get(String(craft.get("id", "")), -1.0))
	var capacity: float = float(supply.get("fuel_capacity", 0.0))
	var expected_fuel := "missing"
	if fuel <= 0.001 and fuel >= 0.0:
		expected_fuel = "blocked"
	elif fuel >= capacity - 0.001 and fuel >= 0.0:
		expected_fuel = "ready"
	check(String(detail.call("lamp_state", "fuel")) == expected_fuel, "Lampe Sprit = %s (Sprit %s von %s)" % [expected_fuel, fuel, capacity])
	var crew_ready: bool = not String(craft.get("pilot_id", "")).is_empty() and bool(craft.get("pilot_aboard", false)) and (not bool(craft.get("has_payload", false)) or int(craft.get("aboard_count", 0)) >= int(craft.get("passenger_count", 0)))
	check(String(detail.call("lamp_state", "crew")) == ("ready" if crew_ready else "missing"), "Lampe Besatzung = %s" % ("ready" if crew_ready else "missing"))
	var launch_state: String = String(detail.call("lamp_state", "launch"))
	var can_start: bool = bool(craft.get("can_start", false))
	check((launch_state == "ready") == (can_start and launch_state == "ready") and launch_state in ["ready", "missing", "blocked"], "Lampe Abflug hat einen gueltigen Zustand (%s, can_start %s)" % [launch_state, can_start])
	var states := {}
	for lamp_id in ["fuel", "crew", "launch"]:
		states[String(detail.call("lamp_state", lamp_id))] = true
	check(states.size() >= 1 and not states.has(""), "alle drei Lampen haben einen Zustand")
	for lamp: Node in detail.find_child("ReadinessLamps", true, false).get_children():
		check(String((lamp as Control).tooltip_text).length() > 6 and String(lamp.get_meta("state", "")) in ["ready", "missing", "blocked"], "Lampe %s hat Zustand und erklaerenden Tooltip" % lamp.name)


## Die Regeln der Lampen (Datenquelle: Schnappschuss) mit festen Eingaben.
func _lamp_rules(presenter: Node) -> void:
	var craft_id: String = String(presenter.get("_craft_id"))
	var good := {"id": craft_id, "pilot_id": "p", "pilot_aboard": true, "has_payload": true, "passenger_count": 2, "aboard_count": 2, "busy": false}
	var supply_full := {"supply": {"fuel_by_craft_id": {craft_id: 100.0}, "fuel_capacity": 100.0}}
	var supply_part := {"supply": {"fuel_by_craft_id": {craft_id: 60.0}, "fuel_capacity": 100.0}}
	var supply_empty := {"supply": {"fuel_by_craft_id": {craft_id: 0.0}, "fuel_capacity": 100.0}}
	var all_ready: Array = presenter.call("_flight_lamps", good, supply_full, true, "bereit")
	check(_states(all_ready) == ["ready", "ready", "ready"], "voller Tank, volle Besatzung, Abheben frei: drei gruene Lampen " + str(_states(all_ready)))
	var part_lamps: Array = presenter.call("_flight_lamps", good, supply_part, false, "x")
	check(String(Dictionary(part_lamps[0]).reason) == "60 / 100" and String(Dictionary(part_lamps[1]).reason) == "Pilot an Bord", "Lampen nennen den Wert/Grund (Sprit '%s')" % str(Dictionary(part_lamps[0]).reason))
	var no_pilot_lamps: Array = presenter.call("_flight_lamps", {"id": craft_id, "pilot_id": ""}, supply_full, false, "x")
	check(String(Dictionary(no_pilot_lamps[1]).reason) == "wartet auf Pilot", "Besatzungs-Grund 'wartet auf Pilot'")
	var blocked_lamps: Array = presenter.call("_flight_lamps", good, supply_full, false, "Satellitenauftrag im Mobilgerät annehmen")
	check(String(Dictionary(blocked_lamps[2]).reason) == "gesperrt: Satellitenauftrag im Mobilgerät annehmen" and not String(Dictionary(blocked_lamps[2]).reason).contains("…"), "Abflug-Grund voll, ohne Auslassungspunkte: '%s'" % str(Dictionary(blocked_lamps[2]).reason))
	var ready_lamps: Array = presenter.call("_flight_lamps", good, supply_full, true, "bereit")
	check(String(Dictionary(ready_lamps[0]).reason) == "100 / 100" and String(Dictionary(ready_lamps[1]).reason) == "Pilot an Bord" and String(Dictionary(ready_lamps[2]).reason) == "frei", "bereit: die Lampen zeigen Werte ('100 / 100', 'Pilot an Bord', 'frei')")
	check(String(Dictionary(presenter.call("_flight_lamps", good, supply_part, false, "x")[2]).reason) == "wartet auf Sprit", "Abflug wartet auf Sprit")
	check(_states(presenter.call("_flight_lamps", good, supply_part, false, "x")) == ["missing", "ready", "missing"], "Tank nicht voll: Sprit fehlt, Abflug fehlt (nicht gesperrt)")
	check(_states(presenter.call("_flight_lamps", good, supply_empty, false, "x"))[0] == "blocked", "Tank leer: Sprit gesperrt")
	var no_pilot := good.duplicate()
	no_pilot["pilot_id"] = ""
	check(_states(presenter.call("_flight_lamps", no_pilot, supply_full, false, "x")) == ["ready", "missing", "missing"], "kein Pilot: Besatzung fehlt")
	var half := good.duplicate()
	half["aboard_count"] = 1
	check(_states(presenter.call("_flight_lamps", half, supply_full, false, "x"))[1] == "missing", "Trupp noch nicht ganz an Bord: Besatzung fehlt")
	check(_states(presenter.call("_flight_lamps", good, supply_full, false, "Satellitenauftrag annehmen")) == ["ready", "ready", "blocked"], "alles da, Abheben trotzdem gesperrt: Abflug rot")
	var busy := good.duplicate()
	busy["busy"] = true
	check(_states(presenter.call("_flight_lamps", busy, supply_full, false, "x")) == ["ready", "blocked", "blocked"], "Schiff unterwegs: Besatzung und Abflug gesperrt")
	check((presenter.call("_flight_lamps", {}, supply_full, true, "") as Array).is_empty(), "ohne Schiff keine Lampen")


func _states(lamps: Array) -> Array:
	var result: Array = []
	for lamp: Variant in lamps:
		result.append(String(Dictionary(lamp).get("state", "")))
	return result


func _wait_drag_cancel() -> void:
	if root.has_method("gui_cancel_drag"):
		root.call("gui_cancel_drag")
	else:
		var release := InputEventMouseButton.new()
		release.button_index = MOUSE_BUTTON_LEFT
		release.pressed = false
		Input.parse_input_event(release)
	for i in 6:
		await process_frame


func _moving_seats(detail: Node) -> Array:
	var moving: Array = []
	var seats: Array = [detail.find_child("PilotSlot", true, false), detail.find_child("GunnerSlot", true, false)]
	seats.append_array(detail.find_children("TroopSlot_*", "", true, false))
	for seat: Node in seats:
		if UiMotion.is_moving(seat as Control) and String(seat.get_meta(UiMotion.META_KIND, "")) == "pulse":
			moving.append(seat.name)
	return moving


## Baustein allein: Lampen, Pulsieren (mit und ohne reduzierte Bewegung), Einrasten.
func _standalone() -> void:
	var solo: Node = SHIP_DETAIL.new()
	root.add_child(solo)
	var rich := {"name": "Cutlass", "model_id": "cutlass", "crew_capacity": 8, "pilot_name": "Kai", "pilot_id": "u_kai", "pilot_aboard": true,
		"payload_names": ["Kai", "Anna", "Ben"], "payload_unit_ids": ["u_kai", "u_anna", "u_ben"], "payload_aboard": [true, true, true],
		"seat_team_ids": ["ft_a", "ft_a", "ft_a"], "seat_units": [{}, {}, {}],
		"lamps": [{"id": "fuel", "state": "ready", "tip": "Sprit: Tank voll"}, {"id": "crew", "state": "missing", "tip": "Besatzung: Pilot fehlt"}, {"id": "launch", "state": "blocked", "tip": "Abflug: gesperrt"}]}
	solo.call("update_craft", rich, {})
	for i in 3:
		await process_frame
	check(solo.call("lamp_state", "fuel") == "ready" and solo.call("lamp_state", "crew") == "missing" and solo.call("lamp_state", "launch") == "blocked", "Baustein: Lampen zeigen die gelieferten Zustaende")
	check((solo.find_child("ReadinessLamps", true, false) as Control).visible and solo.find_child("Lamp_fuel", true, false).tooltip_text == "Sprit: Tank voll", "Baustein: Lampenzeile sichtbar, Tooltip erklaert")
	var status_label: Label = solo.find_child("CraftStatus", true, false) as Label
	check(status_label.text == "Nicht bereit" and status_label.get_theme_color("font_color").is_equal_approx(UiTokens.TEXT_MUTED), "Kopfzeile: nur 'Nicht bereit' in TEXT_MUTED (%s)" % status_label.text)
	var ready_craft := rich.duplicate()
	ready_craft["lamps"] = [{"id": "fuel", "state": "ready", "reason": "Bereit", "tip": "a"}, {"id": "crew", "state": "ready", "reason": "Bereit", "tip": "b"}, {"id": "launch", "state": "ready", "reason": "Bereit", "tip": "c"}]
	solo.call("update_craft", ready_craft, {})
	check(status_label.text == "Bereit" and status_label.get_theme_color("font_color").is_equal_approx(UiTokens.GREEN) and (solo.find_child("LampReason", true, false) as Label).text == "Bereit", "alle drei gruen: 'Bereit' in GREEN, Lampe zeigt den Grund")
	solo.call("update_craft", rich, {})
	var plain := rich.duplicate()
	plain.erase("lamps")
	solo.call("update_craft", plain, {})
	check(not (solo.find_child("ReadinessLamps", true, false) as Control).visible, "Baustein ohne Lampen-Daten: Zeile bleibt weg")
	var no_model := plain.duplicate()
	no_model["model_id"] = "unbekannt"
	solo.call("update_craft", no_model, {})
	check(not (solo.find_child("ShipOutline", true, false) as Control).visible and solo.find_children("TroopSlot_*", "", true, false).size() == 7, "Schiff ohne Umriss: Raster bleibt, Plaetze bleiben (7 ohne Turmschuetze-Modell)")
	solo.call("update_craft", rich, {})
	check((solo.find_child("ShipOutline", true, false) as Control).visible, "Umriss wieder da beim Entermesser")

	# Pulsieren: eine Person wird gezogen -> freie Plaetze (Pilot ist besetzt) pulsieren, besetzte nicht.
	var source: Control = DRAG_SURFACE.new()
	source.set("drag_payload", {"type": "homebase_unit_card", "unit_id": "u_new", "label": "Neu"})
	source.custom_minimum_size = Vector2(80, 40)
	root.add_child(source)
	await process_frame
	check(_moving_seats(solo).is_empty(), "ohne Ziehen pulsiert kein Platz")
	source.call("begin_drag")
	for i in 4:
		await process_frame
	var moving: Array = _moving_seats(solo)
	check(root.gui_is_dragging(), "Ziehen laeuft (Pruefaufbau)")
	check(moving.has("GunnerSlot") and moving.has("TroopSlot_3") and moving.has("TroopSlot_5"), "Person gezogen: freie Plaetze pulsieren " + str(moving))
	check(not moving.has("PilotSlot") and not moving.has("TroopSlot_0") and not moving.has("TroopSlot_1"), "besetzte Plaetze pulsieren nicht " + str(moving))
	# ALLE passenden freien Plaetze zugleich (Gunner + 4 Passagierplaetze), jeder mit gestricheltem Amber-Rand.
	var marked_all := moving.size() == 5
	for seat_name: String in moving:
		var seat_node: Node = solo.find_child(seat_name, true, false)
		if solo.call("mark_of", seat_node) == null:
			marked_all = false
	check(marked_all, "alle 5 passenden freien Plaetze pulsieren zugleich, jeder mit PulseMark " + str(moving))
	check(solo.call("mark_of", solo.find_child("TroopSlot_0", true, false)) == null, "besetzter Platz ohne Amber-Rand")
	# Der Amber-Rand pulsiert nicht mit dem Platz mit: er liegt auf der Rand-Ebene des Decks, volle Deckkraft, 2 px gestrichelt.
	var first_mark: Control = solo.call("mark_of", solo.find_child("TroopSlot_3", true, false))
	check(first_mark != null and first_mark.get_parent().name == "MarkLayer" and first_mark.modulate.a == 1.0 and float(first_mark.get_meta("mark_width")) == 2.0 and Color(first_mark.get_meta("mark_color")).is_equal_approx(UiTokens.AMBER) and not bool(first_mark.get_meta("solid")), "Zielrand: AMBER voll, 2 px gestrichelt, nicht im pulsierenden Platz")
	# Freie Plaetze sind Ablageziele: gestrichelter LINE-Rand (Stylebox bleibt ohne Rand).
	var free_ok := true
	for seat_free: Node in solo.find_children("TroopSlot_*", "", true, false):
		var seat_hatch: Control = seat_free.find_child("Hatch", true, false) as Control
		if seat_hatch.visible != (solo.call("free_mark_of", seat_free) != null):
			free_ok = false
	check(free_ok, "freie Plaetze haben den gestrichelten LINE-Rand, belegte nicht")
	# Fuehrungslinie und Karte: der Zeiger steht ueber einem Zielplatz; die Linie endet an dessen Rand, die Karte verdeckt keinen Platz.
	var target_seat: Control = solo.find_child("TroopSlot_3", true, false) as Control
	target_seat.call("_can_drop_data", Vector2.ZERO, {"type": "homebase_unit_card", "unit_id": "u_new", "label": "Neu"})
	await process_frame
	var drag_card: Control = DRAG_SURFACE._preview_card.get_ref() as Control if DRAG_SURFACE._preview_card != null else null
	check(DRAG_SURFACE.guide_visible() and target_seat.get_global_rect().grow(2.0).has_point(DRAG_SURFACE.guide_end()), "Fuehrungslinie endet am Rand des Zielplatzes unter dem Zeiger (%s in %s)" % [DRAG_SURFACE.guide_end(), target_seat.get_global_rect()])
	var card_covers := false
	if drag_card != null:
		for seat_name2: String in ["PilotSlot", "GunnerSlot", "TroopSlot_0", "TroopSlot_1", "TroopSlot_2", "TroopSlot_3", "TroopSlot_4", "TroopSlot_5"]:
			if drag_card.get_global_rect().intersects((solo.find_child(seat_name2, true, false) as Control).get_global_rect()):
				card_covers = true
	check(drag_card != null and not card_covers, "Ziehkarte verdeckt keinen Platz (steht neben der Spalte)")
	var pulse_seat: Control = solo.find_child("TroopSlot_4", true, false) as Control
	await create_timer(0.4).timeout
	check(pulse_seat.modulate.a < 0.999 and pulse_seat.modulate.a >= UiMotion.PULSE_LOW - 0.01, "Pulsieren veraendert nur die Deckkraft, nicht unter %s (%s)" % [UiMotion.PULSE_LOW, pulse_seat.modulate.a])
	await _wait_drag_cancel()
	check(_moving_seats(solo).is_empty() and is_equal_approx(pulse_seat.modulate.a, 1.0) and solo.call("mark_of", pulse_seat) == null, "Ziehen zu Ende: Ruhe, Deckkraft 1, Rand weg")
	# Ein Trupp wird gezogen: Pilotplatz nimmt keinen Trupp an und pulsiert deshalb nicht.
	var team_source: Control = DRAG_SURFACE.new()
	team_source.set("drag_payload", {"type": "fob_fireteam_card", "fireteam_id": "ft_x", "label": "Trupp"})
	root.add_child(team_source)
	var pilotless := rich.duplicate()
	pilotless["pilot_name"] = ""
	pilotless["pilot_id"] = ""
	solo.call("update_craft", pilotless, {})
	await process_frame
	team_source.call("begin_drag")
	for i in 4:
		await process_frame
	var team_moving: Array = _moving_seats(solo)
	check(team_moving.has("TroopSlot_5") and not team_moving.has("PilotSlot") and not team_moving.has("GunnerSlot"), "Trupp gezogen: nur Passagierplaetze pulsieren " + str(team_moving))
	await _wait_drag_cancel()
	team_source.queue_free()
	# Reduzierte Bewegung: kein Pulsieren, Endzustand sofort.
	UiMotion.set_reduced(true)
	solo.call("update_craft", rich, {})
	source.call("begin_drag")
	for i in 4:
		await process_frame
	check(_moving_seats(solo).is_empty() and is_equal_approx((solo.find_child("TroopSlot_4", true, false) as Control).modulate.a, 1.0), "reduzierte Bewegung: nichts pulsiert, Deckkraft 1")
	await _wait_drag_cancel()
	var waiting := rich.duplicate()
	waiting["pilot_aboard"] = false
	solo.call("update_craft", waiting, {})
	var card: Control = solo.find_child("PilotCard", true, false) as Control
	check(bool(card.get_meta("waiting", false)) and card.get("_tween") == null and card.modulate.a < 0.71, "reduzierte Bewegung: wartender Pilot bleibt gedimmt, ohne Blinken")
	UiMotion.set_reduced(false)
	solo.call("update_craft", rich, {})
	await process_frame

	# Einrasten beim Ablegen: der Platz hebt sich und federt zurueck (reduziert sofort in Ruhe).
	var free_seat: Control = solo.find_child("TroopSlot_4", true, false) as Control
	free_seat.call("_drop_data", Vector2.ZERO, {"type": "homebase_unit_card", "unit_id": "u_new", "label": "Neu"})
	check(free_seat.scale.is_equal_approx(UiMotion.LIFT_SCALE) and UiMotion.is_moving(free_seat), "Ablegen: Platz rastet ein (angehoben, federt zurueck)")
	await create_timer(UiTokens.T_150 + 0.15).timeout
	check(free_seat.scale.is_equal_approx(Vector2.ONE) and not UiMotion.is_moving(free_seat), "nach dem Einrasten Ruhelage (Groesse 1)")
	UiMotion.set_reduced(true)
	free_seat.call("_drop_data", Vector2.ZERO, {"type": "homebase_unit_card", "unit_id": "u_new", "label": "Neu"})
	check(free_seat.scale.is_equal_approx(Vector2.ONE) and not UiMotion.is_moving(free_seat), "reduziert: Einrasten sofort in Ruhelage")
	UiMotion.set_reduced(false)
	# Neu besetzter Platz (Schnappschuss-Wechsel) rastet ebenfalls ein.
	var more := rich.duplicate(true)
	more["payload_names"] = ["Kai", "Anna", "Ben", "Cleo"]
	more["payload_unit_ids"] = ["u_kai", "u_anna", "u_ben", "u_cleo"]
	more["payload_aboard"] = [true, true, true, true]
	more["seat_team_ids"] = ["ft_a", "ft_a", "ft_a", "ft_b"]
	more["seat_units"] = [{}, {}, {}, {}]
	solo.call("update_craft", more, {})
	await process_frame
	await process_frame
	var cleo: Control = solo.find_child("TroopSlot_2", true, false) as Control
	check(cleo.find_child("SeatName", true, false).text == "Cleo" and (cleo.scale.x > 1.001 or UiMotion.is_moving(cleo)), "neu besetzter Platz rastet ein (%s)" % cleo.scale)
	var snap_mark: Control = solo.call("mark_of", cleo) as Control
	check(snap_mark != null and bool(snap_mark.get_meta("solid", false)) and snap_mark.get_node_or_null("Check") != null, "Einrasten: durchgezogener Amber-Rand mit Haken (nicht gestrichelt wie 'passt hierher')")
	check(snap_mark != null and (snap_mark.get_node("Check") as Control).custom_minimum_size == Vector2(20, 20) and (snap_mark.get_node("Check") as Control).position.x >= snap_mark.size.x - 30.0, "Einrasten-Haken ist 20 px in der Ecke oben rechts")
	var role_craft := more.duplicate(true)
	role_craft["seat_units"] = [{"status": "An Bord"}, {"status": "An Bord"}, {"status": "An Bord"}, {"status": "An Bord"}]
	role_craft["gunner_id"] = "u_cleo"
	solo.call("update_craft", role_craft, {})
	var role_seat: Control = solo.find_child("TroopSlot_0", true, false) as Control
	check(String((role_seat.find_child("SeatStatus", true, false) as Label).text).begins_with("Passagier · "), "belegter Passagierplatz zeigt die Rolle: '%s'" % (role_seat.find_child("SeatStatus", true, false) as Label).text)
	check(String((solo.find_child("GunnerInfo", true, false) as Label).text) == "Turmschütze · An Bord" and (solo.find_child("GunnerTeamDot", true, false) as Control).visible and (solo.find_child("GunnerTeamDot", true, false) as Control).tooltip_text.begins_with("Trupp "), "Turmschuetze zeigt Rolle und Trupp-Punkt mit Tooltip")
	check((solo.find_child("PilotTeamDot", true, false) as Control).visible and (solo.find_child("PilotTeamDot", true, false) as Control).tooltip_text.begins_with("Trupp "), "Pilot im Trupp zeigt den Trupp-Punkt")
	solo.call("update_craft", more, {})
	var clear_x: Control = solo.find_child("SeatClear_0", true, false) as Control
	var seat_0: Control = solo.find_child("TroopSlot_0", true, false) as Control
	check(clear_x != null and clear_x.modulate.a == 0.0, "Schliessen-Zeichen im Ruhezustand unsichtbar")
	seat_0.mouse_entered.emit()
	check(clear_x.modulate.a == 1.0, "Schliessen-Zeichen beim Ueberfahren sichtbar")
	seat_0.mouse_exited.emit()
	check(clear_x.modulate.a == 0.0, "Schliessen-Zeichen nach dem Verlassen wieder unsichtbar")
	var dots := solo.find_children("TeamStripe", "", true, false)
	check(dots.size() >= 3 and (dots[0] as Control).custom_minimum_size == Vector2(8, 8) and (dots[0] as ColorRect).color.is_equal_approx(UiTokens.TEAL), "Teal-Punkt (8 px) nur bei Trupp-Zugehoerigkeit: %d Punkte" % dots.size())
	var anna: Control = solo.find_child("TroopSlot_0", true, false) as Control
	check(anna.scale.is_equal_approx(Vector2.ONE) and not UiMotion.is_moving(anna), "unveraendert besetzter Platz bleibt ruhig")
	source.queue_free()
	solo.queue_free()


## Echtes Flugdeck: eine Person vom Passagierplatz auf den Turmschuetzenplatz ziehen (derselbe Befehl wie das Ziehen mit der Maus).
func _real_drag(screen: Node, presenter: Node) -> void:
	await _settle(presenter, 10)
	var detail: Control = presenter.find_child("ShipDetail", true, false) as Control
	# Quelle: eine Person aus der Personal-Liste (ausserhalb des Schiffsdetails), die nicht der Pilot ist.
	var pilot_id: String = String(Dictionary(screen.call("get_operations_snapshot").get("selected_craft", {})).get("pilot_id", ""))
	var from_seat: Control = null
	var stack: Array[Node] = [presenter]
	while not stack.is_empty() and from_seat == null:
		var node: Node = stack.pop_front()
		if node is Control and not detail.is_ancestor_of(node) and "drag_payload" in node:
			var candidate: Dictionary = Dictionary(node.get("drag_payload"))
			if String(candidate.get("type", "")) == "homebase_unit_card" and not String(candidate.get("unit_id", "")).is_empty() and String(candidate.get("unit_id", "")) != pilot_id:
				from_seat = node as Control
		stack.append_array(node.get_children())
	var gunner: Control = detail.find_child("GunnerSlot", true, false) as Control
	if from_seat == null or gunner == null or not gunner.visible:
		check(false, "echtes Flugdeck: Person in der Liste und Turmschuetzenplatz vorhanden (%s / %s)" % [from_seat != null, gunner != null])
		return
	var payload: Dictionary = Dictionary(from_seat.get("drag_payload")).duplicate(true)
	check(gunner.call("_can_drop_data", Vector2.ZERO, payload), "Turmschuetzenplatz nimmt die Person vom Passagierplatz an")
	var sent: Array = []
	detail.connect("person_dropped", func(id: String, seat: String): sent.append(id + ":" + seat))
	gunner.call("_drop_data", Vector2.ZERO, payload)
	check(gunner.scale.is_equal_approx(UiMotion.LIFT_SCALE), "Ablegen im echten Flugdeck: Platz rastet ein")
	check(sent == [String(payload.unit_id) + ":gunner"], "Ablegen sendet den Befehl board_person fuer den Turmschuetzenplatz " + str(sent))
	await _settle(presenter, 20)
	# Das Einsteigen laeuft im Spiel ueber den Basis-Laufweg (die Person geht zum Schiff); geprueft wird, dass nichts abgelehnt wurde.
	var message: Control = presenter.find_child("SeatMessage", true, false) as Control
	check(not message.visible, "Person auf Turmschuetzenplatz gezogen: keine Ablehnungsmeldung (%s)" % str((message as Label).text))

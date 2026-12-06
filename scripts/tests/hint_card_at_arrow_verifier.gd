extends SceneTree
## Playtest-Befund 06.12.2026 (exe 53acf8ac7), Punkt 6, Task docs/tasks/LEUTE_MATERIAL_EIGNUNG_ZEILE_HINWEIS_2026_12_06.md:
## Die Hinweiskarte startet am Pfeil (nicht auf einem fernen Ankerplatz), laesst sich verschieben und bleibt, wo der Spieler sie
## hinlegt. Dazu R4: die Karte verdeckt keinen Knopf (z. B. "Schliessen" eines offenen Fensters).
## Start: godot_console.exe --headless --path . -s res://scripts/tests/hint_card_at_arrow_verifier.gd

const ARROW: GDScript = preload("res://scripts/ui/campaign_hint_arrow.gd")
const PRESENTER: GDScript = preload("res://scripts/meta/campaign_tutorial_presenter.gd")
const VIEW := Vector2(1920.0, 1080.0)

var _passed := 0
var _failed := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, label: String) -> void:
	if ok:
		_passed += 1
		print("PASS: ", label)
	else:
		_failed += 1
		print("FAIL: ", label)


func _settle(frames: int) -> void:
	for i in frames:
		await process_frame


## Abstand zweier Rechtecke (0 bei Beruehrung oder Ueberlappung).
func _gap(a: Rect2, b: Rect2) -> float:
	var dx: float = maxf(0.0, maxf(a.position.x - b.end.x, b.position.x - a.end.x))
	var dy: float = maxf(0.0, maxf(a.position.y - b.end.y, b.position.y - a.end.y))
	return Vector2(dx, dy).length()


func _new_arrow() -> Control:
	var layer := CanvasLayer.new()
	root.add_child(layer)
	var arrow: Control = ARROW.new()
	arrow.set("view_size_override", VIEW)
	arrow.set("pulse_enabled", false)
	arrow.set("card_slots", PRESENTER.CARD_SLOTS)
	layer.add_child(arrow)
	arrow.call("set_card", "Mission 1 · Schritt 2/19", "", false)
	return arrow


func _run() -> void:
	ARROW.forget_user_card_position()
	# Headless hat ein 64x64-Fenster: fuer den Mausweg ein volles Fenster ohne Streckung.
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(VIEW)
	await _settle(2)
	var none: Array[Rect2] = []

	# --- 1: Karte am Pfeil (Ankermodus wie in der Kampagne) ---
	var arrow: Control = _new_arrow()
	var slot := Rect2(Vector2(640.0, 500.0), Vector2(240.0, 60.0))  # z. B. Waffenplatz in Leute und Material
	arrow.call("show_at", slot, "Hier per Drag and Drop ausrüsten")
	await _settle(2)
	var card: Rect2 = arrow.call("get_card_rect")
	var pointer: Rect2 = arrow.call("get_pointer_rect")
	print("INFO Karte=%s Pfeil=%s Ziel=%s Platz=%s" % [card, pointer, slot, arrow.call("get_card_slot")])
	_check(bool(arrow.call("is_showing")) and card.has_area() and pointer.has_area(), "Pfeil und Karte sichtbar")
	_check(_gap(card, pointer) <= 2.0, "Karte haengt am Pfeilende (Abstand %.1f px)" % _gap(card, pointer))
	_check(not card.intersects(slot), "Karte verdeckt das Ziel nicht")
	_check(String(arrow.call("get_card_slot")) == "arrow", "Karte steht am Pfeil, nicht auf einem Ankerplatz (%s)" % arrow.call("get_card_slot"))

	# --- 2: Pfeil unterdrueckt (Ziel = Leisteneintrag neben offenem Fenster): Karte direkt neben dem Eckwinkel ---
	var rail := Rect2(Vector2(8.0, 224.0), Vector2(192.0, 36.0))
	var window := Rect2(Vector2(208.0, 32.0), Vector2(1700.0, 1040.0))
	var close_button := Rect2(Vector2(1780.0, 40.0), Vector2(110.0, 36.0))
	var window_buttons: Array[Rect2] = [close_button, Rect2(Vector2(240.0, 210.0), Vector2(300.0, 40.0)), Rect2(Vector2(240.0, 260.0), Vector2(300.0, 40.0))]
	arrow.set("avoid_rects", window_buttons)
	arrow.set("preferred_sides", ["below", "above"] as Array[String])
	arrow.set("compact_card", true)
	arrow.set("suppress_pointer", true)
	arrow.call("show_at", rail, "Leute & Material: hier rüstest du deine Leute aus")
	arrow.call("refresh_layout")
	await _settle(2)
	card = arrow.call("get_card_rect")
	print("INFO Karte=%s Leiste=%s" % [card, rail])
	_check(card.has_area() and not bool(arrow.call("is_showing")), "Pfeil aus, Karte sichtbar (Eckwinkel an der Leiste)")
	_check(_gap(card, rail) <= 80.0 and card.position.x < 400.0, "Karte steht beim Leisteneintrag (Abstand %.1f px), nicht weit rechts" % _gap(card, rail))
	var covered := false
	for button: Rect2 in window_buttons:
		covered = covered or card.intersects(button)
	_check(not covered, "Karte verdeckt keinen Knopf des Fensters")

	# --- 3: R4 – am natuerlichen Platz der Karte liegt "Schliessen": sie weicht aus, statt ihn zu verdecken ---
	arrow.set("suppress_pointer", false)
	arrow.set("compact_card", false)
	arrow.set("preferred_sides", [] as Array[String])
	var board := Rect2(Vector2(1500.0, 120.0), Vector2(200.0, 44.0))
	arrow.set("avoid_rects", none)
	arrow.call("show_at", board, "Aufsitzen: alle zurück ins Schiff")
	await _settle(2)
	var natural: Rect2 = arrow.call("get_card_rect")
	var blockers: Array[Rect2] = [Rect2(natural.get_center() - Vector2(55.0, 18.0), Vector2(110.0, 36.0)), Rect2(natural.position + Vector2(4.0, 4.0), Vector2(60.0, 30.0))]
	arrow.set("avoid_rects", blockers)
	arrow.call("show_at", board, "Aufsitzen: alle zurück ins Schiff")
	await _settle(2)
	card = arrow.call("get_card_rect")
	print("INFO natuerlich=%s jetzt=%s" % [natural, card])
	_check(card.has_area() and not card.intersects(blockers[0]) and not card.intersects(blockers[1]), "R4: Karte verdeckt die Knoepfe an ihrem Platz nicht")
	_check(bool(arrow.call("is_showing")) and _gap(card, Rect2(arrow.call("get_pointer_rect"))) <= 160.0, "R4: Karte bleibt in Pfeilnaehe (Abstand %.1f px)" % _gap(card, Rect2(arrow.call("get_pointer_rect"))))
	arrow.set("avoid_rects", none)
	# R4 Rueckfall: Karte ohne Ziel (Ankerplaetze), auf jedem Platz liegt ein Knopf -> naechste knopffreie Flaeche.
	var card_view: Array[Rect2] = []
	for slot_name: String in PRESENTER.CARD_SLOTS:
		card_view.append(Rect2(ARROW.slot_position(slot_name, VIEW, Vector2(300.0, 120.0)) + Vector2(20.0, 20.0), Vector2(110.0, 36.0)))
	var fallback: Dictionary = ARROW.slot_layout(Rect2(), VIEW, Vector2(260.0, 90.0), card_view, none, PRESENTER.CARD_SLOTS)
	var fb_box: Rect2 = fallback["box"]
	var fb_covered := false
	for button: Rect2 in card_view:
		fb_covered = fb_covered or fb_box.intersects(button)
	_check(not fb_covered and Rect2(Vector2.ZERO, VIEW).encloses(fb_box), "R4: alle Ankerplaetze belegt -> Karte rutscht in knopffreie Flaeche (%s)" % fb_box)

	# --- 4: Verschieben: bleibt, wo der Spieler sie hinlegt (auch beim naechsten Hinweis), Doppelklick zurueck ---
	arrow.call("show_at", slot, "Hier per Drag and Drop ausrüsten")
	await _settle(2)
	var grip: Control = arrow.find_child("HintCardGrip", true, false)
	_check(grip != null and grip.visible and grip.mouse_filter == Control.MOUSE_FILTER_STOP and grip.get_global_rect().is_equal_approx(Rect2(arrow.call("get_card_rect"))), "Karte hat einen Griff zum Ziehen ueber ihre ganze Flaeche")
	_check(grip != null and grip.mouse_default_cursor_shape == Control.CURSOR_MOVE, "Griff zeigt den Verschiebe-Zeiger")
	var off: Button = arrow.find_child("HintsOff", true, false)
	_check(off != null and off.get_index() > grip.get_index(), "Knopf 'Hinweise aus' liegt ueber dem Griff (bleibt klickbar)")
	var start_card: Rect2 = arrow.call("get_card_rect")
	print("INFO Fenster=%s Transform=%s" % [root.size, root.get_final_transform()])
	# Echter Mausweg: druecken auf der Karte, ziehen, loslassen.
	var press_at: Vector2 = start_card.position + Vector2(20.0, 10.0)
	_mouse_button(press_at, true)
	await _settle(1)
	_mouse_move(press_at + Vector2(-300.0, 200.0))
	await _settle(1)
	print("INFO nach Zug 1: ", arrow.call("get_card_rect"))
	_mouse_move(press_at + Vector2(-400.0, 260.0))
	await _settle(1)
	print("INFO nach Zug 2: ", arrow.call("get_card_rect"))
	_mouse_button(press_at + Vector2(-400.0, 260.0), false)
	await _settle(2)
	var moved: Rect2 = arrow.call("get_card_rect")
	print("INFO vorher=%s nachher=%s" % [start_card, moved])
	_check(moved.position.distance_to(start_card.position + Vector2(-400.0, 260.0)) <= 2.0, "Ziehen mit der Maus legt die Karte um (-400, +260)")
	_check(bool(ARROW.is_card_user_placed()), "Lage des Spielers ist gemerkt")
	_check(bool(arrow.call("is_showing")) and _gap(Rect2(arrow.call("get_pointer_rect")), slot) <= 12.0, "Pfeil zeigt weiter auf das Ziel")
	var other := Rect2(Vector2(1200.0, 800.0), Vector2(160.0, 40.0))
	arrow.call("show_at", other, "Hier abheben")
	await _settle(2)
	var next: Rect2 = arrow.call("get_card_rect")
	_check(next.position.is_equal_approx(moved.position), "Naechster Hinweis: Karte bleibt am abgelegten Ort")
	_check(_gap(Rect2(arrow.call("get_pointer_rect")), other) <= 12.0, "Naechster Hinweis: Pfeil zeigt auf das neue Ziel")
	# Auch ein zweiter Pfeil (anderer Bildschirm) uebernimmt die Lage.
	var second: Control = _new_arrow()
	second.call("show_at", slot, "Hier per Drag and Drop ausrüsten")
	await _settle(2)
	_check(Rect2(second.call("get_card_rect")).position.is_equal_approx(moved.position), "Anderer Bildschirm: Karte am abgelegten Ort")
	# Nicht aus dem Fenster ziehbar.
	arrow.call("move_card_to", Vector2(-500.0, 5000.0))
	var clamped: Rect2 = arrow.call("get_card_rect")
	_check(Rect2(Vector2.ZERO, VIEW).encloses(clamped), "Karte bleibt im Fenster (%s)" % clamped)
	# Doppelklick: zurueck an den Pfeil.
	var dbl := InputEventMouseButton.new()
	dbl.button_index = MOUSE_BUTTON_LEFT
	dbl.pressed = true
	dbl.double_click = true
	arrow.call("_on_grip_input", dbl)
	await _settle(2)
	card = arrow.call("get_card_rect")
	_check(not bool(ARROW.is_card_user_placed()) and _gap(card, Rect2(arrow.call("get_pointer_rect"))) <= 2.0, "Doppelklick legt die Karte zurueck an den Pfeil")
	ARROW.forget_user_card_position()
	print("=== RESULTS: %d passed, %d failed ===" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _mouse_button(at: Vector2, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	event.position = root.get_final_transform() * at
	event.global_position = event.position
	if pressed:
		event.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(event)


func _mouse_move(at: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = root.get_final_transform() * at
	event.global_position = event.position
	event.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(event)

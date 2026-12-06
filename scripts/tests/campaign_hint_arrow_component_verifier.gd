extends SceneTree
## Baustein "Hinweispfeil": Platzierung, Eingabe-Durchlass, Textumbruch. Kein Spielstart, keine Einstellungen.

const ARROW_SCRIPT: GDScript = preload("res://scripts/ui/campaign_hint_arrow.gd")
const SIZES: Array[Vector2] = [Vector2(1280.0, 720.0), Vector2(1920.0, 1080.0)]
const MARGIN: float = 16.0

var _passed: int = 0
var _failed: int = 0


func _init() -> void:
	call_deferred("_run")


func _check(condition: bool, message: String) -> void:
	if condition:
		_passed += 1
	else:
		_failed += 1
		print("FAIL " + message)


func _run() -> void:
	_check_small_collision_rects()
	var arrow: Control = ARROW_SCRIPT.new()
	arrow.set("pulse_enabled", false)
	root.add_child(arrow)
	await process_frame
	_check(not arrow.call("is_showing"), "Neu: nichts gezeigt")
	_check(Rect2(arrow.call("get_arrow_rect")).size == Vector2.ZERO, "Neu: leeres Pfeilrechteck")
	for view: Vector2 in SIZES:
		arrow.set("view_size_override", view)
		var targets: Dictionary = {
			"mitte": Rect2(view * 0.5 - Vector2(60.0, 20.0), Vector2(120.0, 40.0)),
			"linker Rand": Rect2(0.0, 200.0, 80.0, 60.0),
			"rechts unten": Rect2(view.x - 80.0, view.y - 70.0, 60.0, 50.0),
			"sehr breit": Rect2(40.0, 300.0, view.x - 80.0, 60.0),
		}
		for case_name: String in targets:
			var target: Rect2 = targets[case_name]
			var tag: String = "%s %dx%d" % [case_name, int(view.x), int(view.y)]
			arrow.call("show_at", target, "Hier per Drag and Drop ausrüsten")
			var rect: Rect2 = arrow.call("get_arrow_rect")
			_check(bool(arrow.call("is_showing")), "Zeigt: " + tag)
			_check(rect.size.x > 0.0 and rect.size.y > 0.0, "Rechteck nicht leer: " + tag)
			var inner: Rect2 = Rect2(Vector2(MARGIN, MARGIN), view - Vector2(MARGIN * 2.0, MARGIN * 2.0))
			_check(inner.encloses(rect), "16 px Rand im Fenster: %s %s" % [tag, str(rect)])
			_check(not rect.intersects(target), "Ziel bleibt frei: %s %s vs %s" % [tag, str(rect), str(target)])
			var layout: Dictionary = arrow.call("get_layout_snapshot")
			_check(bool(layout.get("has_box", false)), "Kasten vorhanden: " + tag)
	# Abschalten
	arrow.call("hide_arrow")
	_check(not arrow.call("is_showing"), "hide_arrow: nicht mehr gezeigt")
	_check(not arrow.visible, "hide_arrow: unsichtbar")
	_check(Rect2(arrow.call("get_arrow_rect")).size == Vector2.ZERO, "hide_arrow: leeres Rechteck")
	# Eingabe durchlassen
	arrow.call("show_at", Rect2(600.0, 300.0, 100.0, 40.0), "Kurz")
	var all_ignore: bool = true
	var no_focus: bool = true
	var nodes: Array[Node] = [arrow]
	nodes.append_array(arrow.find_children("*", "Control", true, false))
	for node: Node in nodes:
		var control: Control = node as Control
		if control == null:
			continue
		# Block C: nur die beiden Knoepfe der Hinweiskarte ("Hinweise aus", "Verstanden") nehmen Klicks an.
		if control is Button and String(control.name) in ["HintsOff", "HintDismiss"]:
			continue
		# Playtest 06.12. (Punkt 6): die Karte selbst ist ein Griff zum Verschieben; er deckt nur die Karte ab, nicht das Fenster.
		if String(control.name) == "HintCardGrip":
			continue
		if control.mouse_filter != Control.MOUSE_FILTER_IGNORE:
			all_ignore = false
			print("mouse_filter nicht IGNORE bei " + str(control.name))
		if control.focus_mode != Control.FOCUS_NONE:
			no_focus = false
			print("focus_mode nicht NONE bei " + str(control.name))
	_check(all_ignore, "Alle Knoten MOUSE_FILTER_IGNORE")
	_check(no_focus, "Alle Knoten FOCUS_NONE")
	_check(nodes.size() >= 2, "Textknoten vorhanden")
	_check(not paused, "Baum nicht pausiert")
	# Textumbruch
	arrow.set("view_size_override", Vector2(1920.0, 1080.0))
	var label: Label = arrow.find_child("HintText", true, false) as Label
	_check(label != null, "Textknoten HintText gefunden")
	if label != null:
		var font: Font = label.get_theme_font("font")
		var line_height: float = font.get_height(ARROW_SCRIPT.FONT_SIZE)
		arrow.call("show_at", Rect2(900.0, 500.0, 100.0, 40.0), "Kurz")
		var short_height: float = label.size.y
		_check(short_height < line_height * 1.6, "Kurzer Text: eine Zeile (%f)" % short_height)
		arrow.call("show_at", Rect2(900.0, 500.0, 100.0, 40.0), "Dieser Hinweistext ist absichtlich viel zu lang fuer eine einzige Zeile und muss deshalb umbrechen")
		_check(label.size.x <= ARROW_SCRIPT.MAX_TEXT_WIDTH, "Langer Text: hoechstens %d px breit (%f)" % [int(ARROW_SCRIPT.MAX_TEXT_WIDTH), label.size.x])
		_check(label.size.y >= line_height * 1.8, "Langer Text bricht um (%f)" % label.size.y)
		_check(label.autowrap_mode != TextServer.AUTOWRAP_OFF, "Label bricht um")
		var rect_long: Rect2 = arrow.call("get_arrow_rect")
		_check(Rect2(MARGIN, MARGIN, 1920.0 - 2.0 * MARGIN, 1080.0 - 2.0 * MARGIN).encloses(rect_long), "Langer Text bleibt im Fenster")
	# Fenster zu klein fuer Kasten: Pfeil ohne Kasten, trotzdem im Fenster
	arrow.set("view_size_override", Vector2(300.0, 200.0))
	arrow.call("show_at", Rect2(100.0, 80.0, 100.0, 40.0), "Dieser Hinweistext ist absichtlich viel zu lang fuer eine einzige Zeile")
	var tiny: Dictionary = arrow.call("get_layout_snapshot")
	_check(not bool(tiny.get("has_box", true)), "Enges Fenster: Pfeil ohne Kasten")
	if bool(arrow.call("is_showing")):
		var tiny_rect: Rect2 = arrow.call("get_arrow_rect")
		_check(Rect2(MARGIN, MARGIN, 300.0 - 2.0 * MARGIN, 200.0 - 2.0 * MARGIN).encloses(tiny_rect), "Enges Fenster: Rand eingehalten")
		_check(not tiny_rect.intersects(Rect2(100.0, 80.0, 100.0, 40.0)), "Enges Fenster: Ziel frei")
	# W3: Passt auch der Rueckfall nicht (Ziel fuellt fast das Fenster): lieber kein Pfeil.
	arrow.set("view_size_override", Vector2(1280.0, 720.0))
	arrow.call("show_at", Rect2(20.0, 20.0, 1240.0, 680.0), "Zu gross")
	_check(not bool(arrow.call("is_showing")), "Ziel fuellt das Fenster: kein Pfeil")
	_check(not arrow.visible, "Ziel fuellt das Fenster: Knoten unsichtbar")
	_check(Rect2(arrow.call("get_arrow_rect")).size == Vector2.ZERO, "Ziel fuellt das Fenster: leeres Rechteck")
	arrow.call("show_at", Rect2(600.0, 300.0, 100.0, 40.0), "Wieder da")
	_check(bool(arrow.call("is_showing")), "Danach passendes Ziel: Pfeil wieder da")
	# W2: Gleiche Eingaben rechnen das Layout nur einmal; Kastenstil wird wiederverwendet.
	arrow.call("show_at", Rect2(600.0, 300.0, 100.0, 40.0), "Wieder da")
	var count_a: int = arrow.call("get_layout_count")
	arrow.call("show_at", Rect2(600.0, 300.0, 100.0, 40.0), "Wieder da")
	arrow.call("show_at", Rect2(600.0, 300.0, 100.0, 40.0), "Wieder da")
	_check(int(arrow.call("get_layout_count")) == count_a, "Gleiche Eingaben: Layout nicht neu gerechnet")
	var style_a: Object = arrow.call("get_box_style")
	arrow.call("show_at", Rect2(300.0, 300.0, 100.0, 40.0), "Anderes Ziel")
	_check(int(arrow.call("get_layout_count")) == count_a + 1, "Anderes Ziel: Layout neu gerechnet")
	_check(style_a != null and arrow.call("get_box_style") == style_a, "Kastenstil wird wiederverwendet")
	# Block C: Karte im Rahmenstil (Ueberzeile Schritt x/y, Knopf "Hinweise aus", Amber-Rand) und Karte ohne Pfeil.
	arrow.call("set_card", "Mission 1 · Schritt 3/19", "Das ist die Sternkarte.", true)
	arrow.call("show_at", Rect2(600.0, 300.0, 100.0, 40.0), "Hier abheben")
	var step_label: Label = arrow.find_child("HintStep", true, false) as Label
	_check(step_label != null and step_label.visible and step_label.text == "Mission 1 · Schritt 3/19", "Karte: Ueberzeile mit Schritt x/y")
	var off: Button = arrow.find_child("HintsOff", true, false) as Button
	var dismiss: Button = arrow.find_child("HintDismiss", true, false) as Button
	_check(off != null and off.visible and off.text == "Hinweise aus", "Karte: Knopf 'Hinweise aus' sichtbar")
	_check(dismiss != null and dismiss.visible, "Erklaerkarte: Knopf 'Verstanden' sichtbar")
	var card_rect: Rect2 = arrow.call("get_card_rect")
	_check(off != null and card_rect.encloses(off.get_rect()), "Knopf liegt in der Karte")
	var style_c: StyleBoxFlat = arrow.call("get_box_style")
	_check(style_c.border_color.is_equal_approx(Color(UiTokens.AMBER, 0.85)) and style_c.bg_color.is_equal_approx(Color(UiTokens.SURFACE_1, 0.97)), "Kartenstil aus UiTokens (SURFACE_1, Amber-Rand)")
	var off_pressed := [false]
	arrow.connect("hints_off_requested", func() -> void: off_pressed[0] = true)
	off.pressed.emit()
	_check(off_pressed[0], "'Hinweise aus' meldet sich (Signal hints_off_requested)")
	arrow.call("set_card", "Mission 1 · Schritt 7/19", "", false)
	arrow.call("show_card", "Dein Trupp steigt ein")
	_check(not bool(arrow.call("is_showing")) and bool(arrow.call("has_content")) and bool(arrow.call("is_card_only")), "Karte ohne Ziel: kein Pfeil, aber Karte")
	_check(arrow.visible and Rect2(arrow.call("get_arrow_rect")).has_area(), "Karte ohne Ziel: sichtbar mit Rechteck")
	_check(dismiss != null and not dismiss.visible, "Ohne Erklaerkarte kein 'Verstanden'")
	arrow.call("hide_arrow")
	_check(not bool(arrow.call("has_content")) and not arrow.visible, "hide_arrow: auch die Karte ist weg")
	arrow.call("hide_arrow")
	arrow.free()
	print("CAMPAIGN_HINT_ARROW_COMPONENT passed=%d failed=%d" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _check_small_collision_rects() -> void:
	var bounds := Rect2(90.0, 90.0, 30.0, 30.0)
	var normal_target := Rect2(100.0, 100.0, 10.0, 10.0)
	var parent := Rect2(95.0, 95.0, 20.0, 20.0)
	var neighbor := Rect2(90.0, 90.0, 8.0, 8.0)
	var parents: Array[Rect2] = [parent]
	var neighbors: Array[Rect2] = [neighbor]
	_check(not ARROW_SCRIPT._arrow_blocked(bounds, parents, normal_target), "Elternflaeche des Ziels blockiert nicht")
	_check(ARROW_SCRIPT._arrow_blocked(bounds, neighbors, normal_target), "Normal grosser Nachbar blockiert")
	for dimension in [0.0, 1.0, 2.0]:
		for small_size: Vector2 in [Vector2(dimension, 10.0), Vector2(10.0, dimension)]:
			var thin := Rect2(Vector2(100.0, 100.0), small_size)
			var thin_avoid: Array[Rect2] = [thin]
			_check(not ARROW_SCRIPT._arrow_blocked(bounds, thin_avoid, normal_target), "Ausweichflaeche ohne Innenflaeche blockiert nicht: %s" % small_size)
			_check(ARROW_SCRIPT._arrow_blocked(bounds, parents, thin), "Ziel ohne Innenflaeche befreit keinen Nachbarn: %s" % small_size)

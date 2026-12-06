extends Control
## Hinweispfeil der Kampagnenfuehrung (Block C, 30.11.): ein Amber-Strichpfeil auf das Ziel und EINE Hinweiskarte im Rahmenstil
## (UiTokens): Ueberzeile "Mission 1 · Schritt 3/19", Text, optional ein Erklaersatz, Knopf "Hinweise aus" (bei Erklaerkarten
## zusaetzlich "Verstanden"). Ohne Ziel steht nur die Karte (oben mittig, show_card). Keine Schriftzeichen als Icon.
## Reine Anzeige: faengt keine Eingabe ausser den beiden Knoepfen der Karte, nimmt keinen Fokus, pausiert nichts.
## Der Baustein deckt das ganze Fenster ab (Vollbild-Control im eigenen CanvasLayer); alle Rechtecke sind Fensterkoordinaten.

signal hints_off_requested
signal dismiss_requested

const THEME: GDScript = preload("res://scripts/ui/tactical_ui_theme.gd")
const STYLE: GDScript = preload("res://scripts/ui/shell/ui_shell_style.gd")

const EDGE_MARGIN: float = 16.0
const TARGET_GAP: float = 6.0
const ARROW_LENGTH: float = 64.0
## Runde 3: kurzer Pfeil, wenn der lange fremde Knoepfe schneiden wuerde; sonst Eckwinkel am Ziel (CORNER_*).
const SHORT_ARROW_LENGTH: float = 36.0
const CORNER_OUTSET: float = 3.0
const CORNER_ARM: float = 12.0
## Eckwinkel am Ziel (06.12., Playtest „das nervt“): ruhig und dauerhaft. Einmal je neuem Hinweis kurz einblenden, danach
## stehen sie still; kein Pulsieren, kein Neuzeichnen je Bild. Mit reduzierter Bewegung sofort voll.
const CORNERS_APPEAR_SECONDS: float = UiTokens.T_300
const SHAFT_WIDTH: float = 18.0
const HEAD_WIDTH: float = 40.0
const HEAD_LENGTH: float = 28.0
const BOX_PAD_X: float = 12.0
const BOX_PAD_Y: float = 10.0
const MAX_TEXT_WIDTH: float = 260.0
const FONT_SIZE: int = 16
const SMALL_FONT_SIZE: int = 14
const ROW_GAP: float = 6.0
const BUTTON_HEIGHT: float = 28.0
const BUTTON_GAP: float = 8.0
const STROKE_WIDTH: float = 3.0
## Karte ohne Ziel: oben mittig unter Kopfzeile bzw. Einsatzkopf.
const CARD_TOP: float = 64.0
const PULSE_DISTANCE: float = 4.0
const FALLBACK_VIEW: Vector2 = Vector2(1280.0, 720.0)

var pulse_enabled: bool = true
## Nur fuer Tests: feste Fenstergroesse statt der des Viewports.
var view_size_override: Vector2 = Vector2.ZERO

## Rechtecke mit Text oder Bedienung (Fensterkoordinaten), die der Kasten nicht verdecken soll: er rutscht dann senkrecht
## in eine freie Stelle neben dem Pfeilende. Leer = altes Verhalten (Kasten mittig am Pfeil).
var avoid_rects: Array[Rect2] = []
var _last_avoid: Array[Rect2] = []
## Erlaubte Seiten ("right", "left", "below", "above") in dieser Reihenfolge der Pruefung; leer = alle (altes Verhalten).
## Der Rahmen (O5b) setzt bei offenem Fenster "below"/"above", damit Pfeil und Kasten an der Leiste bleiben.
var preferred_sides: Array[String] = []
var _last_sides: Array[String] = []
## Kurzform der Karte (nur Text, ohne Ueberzeile, Erklaerung und Knoepfe); der Rahmen setzt sie bei offenem Fenster.
var compact_card: bool = false
## Usability M1 (B1/B2): feste Ankerplaetze der Karte in dieser Reihenfolge ("top_center", "right_upper", "right_lower",
## "left_lower"). Gesetzt: der Pfeil zeigt allein auf das Ziel, die Karte steht auf dem ersten freien Platz und bleibt dort,
## solange er frei ist. Leer = Karte am Pfeil (altes Verhalten).
var card_slots: Array[String] = []
## Infofelder und Schilder (Text), die die Karte im Ankermodus nicht verdecken soll. Der Pfeil prueft nur avoid_rects.
var info_rects: Array[Rect2] = []
## Ankermodus: Ziel bekannt, aber ohne Pfeil (Ziel liegt z. B. hinter einem offenen Fenster); die Karte bleibt sichtbar.
var suppress_pointer: bool = false
var _slot: String = ""
var _last_slot_key: String = ""
## Playtest 06.12. (Punkt 6): die Karte startet am Pfeil; zieht der Spieler sie weg, bleibt sie dort (fuer diese Sitzung).
## Lage der linken oberen Ecke in Fensterkoordinaten; geteilt von allen Pfeilen (ein Spieler, eine Vorliebe).
static var _user_card_pos: Vector2 = Vector2.ZERO
static var _user_card_placed: bool = false
var _grip: Control = null
var _dragging: bool = false
var _drag_offset: Vector2 = Vector2.ZERO
var _label: Label = null
var _overline_label: Label = null
var _explain_label: Label = null
var _off_button: Button = null
var _dismiss_button: Button = null
var _showing: bool = false
var _card_only: bool = false
var _target: Rect2 = Rect2()
var _text: String = ""
var _overline: String = ""
var _explain: String = ""
var _dismissable: bool = false
var _card_key: String = ""
var _last_card_key: String = ""
var _layout: Dictionary = {}
var _layout_count: int = 0
var _box_style: StyleBoxFlat = null
var _has_last: bool = false
var _unfit: bool = false
var _last_view: Vector2 = Vector2.ZERO
var _parts: Dictionary = {}
## Einblenden der Eckwinkel: Start (msec, -1 = sofort voll) und Hinweistext, fuer den es lief.
var _corners_appear_msec: int = -1
var _corners_key: String = ""


func _ready() -> void:
	_ensure_label()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = _showing or _card_only
	var viewport: Viewport = get_viewport()
	if viewport != null and not viewport.size_changed.is_connected(_relayout):
		viewport.size_changed.connect(_relayout)


## Ueberzeile, Erklaersatz und "Verstanden" fuer die naechste Anzeige (show_at / show_card).
func set_card(overline: String, explain: String, dismissable: bool) -> void:
	if compact_card:
		# Rahmen mit offenem Fenster: nur der Satz am Pfeil (Schritt und "Hinweise aus" stehen in Auftragskarte und "?"-Menue).
		overline = ""
		explain = ""
		dismissable = false
	_overline = overline
	_explain = explain
	_dismissable = dismissable
	_card_key = "%s|%s|%s|%s" % [overline, explain, str(dismissable), str(compact_card)]


func show_at(target_rect: Rect2, text: String) -> void:
	_ensure_label()
	var view: Vector2 = _view_size()
	# Gleiche Eingaben wie zuletzt (gezeigt oder wegen Platzmangel bewusst ausgeblendet): nichts neu rechnen.
	if _has_last and not _card_only and (_showing or _unfit) and target_rect == _target and text == _text and view == _last_view and avoid_rects == _last_avoid and preferred_sides == _last_sides and _card_key == _last_card_key and _slot_key() == _last_slot_key:
		return
	_last_slot_key = _slot_key()
	_card_only = false
	_target = target_rect
	_text = text
	_last_view = view
	_last_avoid = avoid_rects.duplicate()
	_last_sides = preferred_sides.duplicate()
	_last_card_key = _card_key
	_has_last = true
	_showing = true
	_unfit = false
	_relayout()
	if _unfit:
		_showing = false
		_layout = {}
		visible = false
		set_process(false)
		_hide_parts()
		queue_redraw()
		return
	visible = true
	_update_motion()


## Eckwinkel: einmal einblenden, dann Ruhe (kein _process). Pfeil: wie bisher pulsieren, solange pulse_enabled.
func _update_motion() -> void:
	if is_corner_mode():
		if _text != _corners_key:
			_corners_key = _text
			_corners_appear_msec = -1 if UiMotion.is_reduced() else Time.get_ticks_msec()
		set_process(get_corners_alpha() < 1.0)
	else:
		set_process(_showing and pulse_enabled)
	queue_redraw()


## Zeigt der Hinweis gerade Eckwinkel am Ziel (statt Pfeil)?
func is_corner_mode() -> bool:
	return _showing and not _card_only and not _pointer_off() and bool(_layout.get("has_pointer", true)) and bool(_layout.get("corners", false))


## Deckkraft der Eckwinkel: 0 -> 1 in CORNERS_APPEAR_SECONDS, danach fest 1.
func get_corners_alpha() -> float:
	if _corners_appear_msec < 0:
		return 1.0
	return clampf(float(Time.get_ticks_msec() - _corners_appear_msec) / (CORNERS_APPEAR_SECONDS * 1000.0), 0.0, 1.0)


## Nur die Hinweiskarte, ohne Pfeil (Schritt ohne sichtbares Ziel oder Erklaerkarte). is_showing() bleibt false.
func show_card(text: String) -> void:
	_ensure_label()
	var view: Vector2 = _view_size()
	if _has_last and _card_only and text == _text and view == _last_view and _card_key == _last_card_key and avoid_rects == _last_avoid and _slot_key() == _last_slot_key:
		return
	_last_slot_key = _slot_key()
	_last_avoid = avoid_rects.duplicate()
	_showing = false
	_unfit = false
	_card_only = true
	_target = Rect2()
	_text = text
	_last_view = view
	_last_card_key = _card_key
	_has_last = true
	_relayout()
	visible = true
	set_process(false)


## Wie oft das Layout tatsaechlich gerechnet wurde (Tests).
func get_layout_count() -> int:
	return _layout_count


func get_box_style() -> StyleBoxFlat:
	_ensure_style()
	return _box_style


func hide_arrow() -> void:
	_dragging = false
	_showing = false
	_card_only = false
	_unfit = false
	_has_last = false
	_layout = {}
	_corners_key = ""
	visible = false
	set_process(false)
	_hide_parts()
	queue_redraw()


## Pfeil sichtbar (zeigt auf ein Ziel). Die Karte allein zaehlt nicht (siehe is_card_only / has_content).
func is_showing() -> bool:
	return _showing and not _pointer_off()


func is_card_only() -> bool:
	return _card_only or (_showing and _pointer_off())


## Ziel des letzten show_at (auch bei abgeschaltetem Pfeil im Ankermodus); leer bei Karte allein.
func get_target_rect() -> Rect2:
	return _target if _showing else Rect2()


## Nach Aenderung von suppress_pointer/card_slots sofort neu legen (ohne neuen show_at-Aufruf).
func refresh_layout() -> void:
	if not has_content():
		return
	_last_slot_key = _slot_key()
	_relayout()
	if _showing:
		_update_motion()


## Pfeil bzw. Eckwinkel allein (ohne Karte); leer ohne sichtbaren Pfeil.
func get_pointer_rect() -> Rect2:
	if not is_showing() or _layout.is_empty() or not bool(_layout.get("has_pointer", true)):
		return Rect2()
	return Rect2(_layout.get("bounds", Rect2()))


## Neuer Bildschirm: den bisherigen Platz vergessen, damit die Karte dort wieder in der festen Reihenfolge waehlt.
func reset_card_slot() -> void:
	if _slot.is_empty():
		return
	_slot = ""
	refresh_layout()


## Gewaehlter Ankerplatz der Karte (leer ohne Ankermodus).
func get_card_slot() -> String:
	return _slot if not card_slots.is_empty() and has_content() else ""


func _pointer_off() -> bool:
	return suppress_pointer and not card_slots.is_empty()


func _slot_key() -> String:
	if card_slots.is_empty():
		return ""
	return "%s|%s|%s" % [str(card_slots), str(suppress_pointer), str(info_rects)]


## Irgendetwas sichtbar: Pfeil mit Karte oder Karte allein.
func has_content() -> bool:
	return _showing or _card_only


## Kasten samt Pfeil (bzw. die Karte allein) in Fensterkoordinaten (ohne Pulsieren). Leer, wenn nichts gezeigt wird.
func get_arrow_rect() -> Rect2:
	if not has_content() or _layout.is_empty():
		return Rect2()
	return Rect2(_layout["rect"])


func get_layout_snapshot() -> Dictionary:
	return _layout.duplicate(true)


## Rechteck der Karte (Kasten) allein; leer ohne Kasten.
func get_card_rect() -> Rect2:
	if not has_content() or _layout.is_empty() or not bool(_layout.get("has_box", false)):
		return Rect2()
	return Rect2(_layout["box"])


func _process(_delta: float) -> void:
	if is_corner_mode():
		queue_redraw()
		if get_corners_alpha() >= 1.0:
			set_process(false)
	elif _showing and pulse_enabled:
		queue_redraw()


func _make_label(node_name: String, font_size: int, color: Color, heading: bool) -> Label:
	var label := Label.new()
	label.name = node_name
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.focus_mode = Control.FOCUS_NONE
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	var font: Font = UiTokens.font_heading() if heading else UiTokens.font_body()
	if font != null:
		label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_constant_override("line_spacing", 0)
	label.visible = false
	add_child(label)
	return label


func _make_button(node_name: String, text: String, emit: Signal) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_filter = Control.MOUSE_FILTER_STOP
	STYLE.style_button(button)
	button.add_theme_font_size_override("font_size", SMALL_FONT_SIZE)
	button.visible = false
	button.pressed.connect(func() -> void: emit.emit())
	add_child(button)
	return button


func _ensure_label() -> void:
	if _label != null and is_instance_valid(_label):
		return
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	_grip = Control.new()
	_grip.name = "HintCardGrip"
	_grip.mouse_filter = Control.MOUSE_FILTER_STOP
	_grip.focus_mode = Control.FOCUS_NONE
	_grip.mouse_default_cursor_shape = Control.CURSOR_MOVE
	_grip.tooltip_text = "Hinweis verschieben: ziehen. Doppelklick: zurück an den Pfeil."
	_grip.visible = false
	_grip.gui_input.connect(_on_grip_input)
	add_child(_grip)
	_overline_label = _make_label("HintStep", SMALL_FONT_SIZE, UiTokens.TEXT_MUTED, true)
	_label = _make_label("HintText", FONT_SIZE, UiTokens.TEXT, false)
	_explain_label = _make_label("HintExplain", SMALL_FONT_SIZE, UiTokens.TEXT_MUTED, false)
	_off_button = _make_button("HintsOff", "Hinweise aus", hints_off_requested)
	_off_button.tooltip_text = "Führung ausblenden. Über „?“ oben rechts wieder einschalten."
	_dismiss_button = _make_button("HintDismiss", "Verstanden", dismiss_requested)


func _hide_parts() -> void:
	for node: Control in [_grip, _label, _overline_label, _explain_label, _off_button, _dismiss_button]:
		# Beim Ziehen bleibt der Griff sichtbar: Ausblenden nimmt ihm den Mausfokus, die naechste Bewegung kaeme nicht mehr an.
		if node != null and not (node == _grip and _dragging):
			node.visible = false


func _view_size() -> Vector2:
	if view_size_override.x > 0.0 and view_size_override.y > 0.0:
		return view_size_override
	if is_inside_tree():
		var rect_size: Vector2 = get_viewport_rect().size
		if rect_size.x > 0.0 and rect_size.y > 0.0:
			return rect_size
	return FALLBACK_VIEW


func _measure_text(text: String, font_size: int = FONT_SIZE, label: Label = null) -> Vector2:
	if text.strip_edges().is_empty():
		return Vector2.ZERO
	var font: Font = (label if label != null else _label).get_theme_font("font")
	var single_line: Vector2 = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size)
	var width: float = minf(MAX_TEXT_WIDTH, ceilf(single_line.x) + 2.0)
	var flags: int = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
	var wrapped: Vector2 = font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, width, font_size, -1, flags)
	return Vector2(width, ceilf(wrapped.y) + 2.0)


func _button_width(button: Button) -> float:
	var font: Font = button.get_theme_font("font")
	return ceilf(font.get_string_size(button.text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, SMALL_FONT_SIZE).x) + 2.0 * UiTokens.SPACE_8 + 4.0


## Inhalt der Karte ohne Rand: Groessen der Teile (Ueberzeile, Text, Erklaerung, Knopfzeile) und Gesamtgroesse.
func _measure_card() -> Vector2:
	_parts = {}
	var width: float = 0.0
	var height: float = 0.0
	var rows: Array = []
	for entry: Array in [["overline", _overline, SMALL_FONT_SIZE, _overline_label], ["text", _text, FONT_SIZE, _label], ["explain", _explain, SMALL_FONT_SIZE, _explain_label]]:
		var size: Vector2 = _measure_text(String(entry[1]), int(entry[2]), entry[3])
		if size == Vector2.ZERO:
			continue
		_parts[entry[0]] = size
		rows.append(size)
	if rows.is_empty():
		return Vector2.ZERO
	if not compact_card:
		var buttons_w: float = _button_width(_off_button) + ((_button_width(_dismiss_button) + BUTTON_GAP) if _dismissable else 0.0)
		_parts["buttons"] = Vector2(buttons_w, BUTTON_HEIGHT)
		rows.append(_parts["buttons"])
	for size: Vector2 in rows:
		width = maxf(width, size.x)
		height += size.y
	height += ROW_GAP * float(rows.size() - 1)
	return Vector2(width, height)


func _ensure_style() -> void:
	if _box_style == null:
		# Rahmenstil: Flaeche SURFACE_1, feiner Amber-Rand, Amber-Kante links (wie Auswahl), Schatten 0/2/8.
		_box_style = StyleBoxFlat.new()
		_box_style.bg_color = Color(UiTokens.SURFACE_1, 0.97)
		_box_style.border_color = Color(UiTokens.AMBER, 0.85)
		_box_style.set_border_width_all(1)
		_box_style.border_width_left = 3
		_box_style.set_corner_radius_all(UiTokens.RADIUS)
		_box_style.shadow_color = Color(0.0, 0.0, 0.0, 0.35)
		_box_style.shadow_size = 8
		_box_style.shadow_offset = Vector2(0.0, 2.0)


func _relayout() -> void:
	if not has_content() or _label == null:
		return
	var content: Vector2 = _measure_card()
	_layout_count += 1
	var view: Vector2 = _view_size()
	if not card_slots.is_empty():
		var near: Dictionary = {}
		if not _card_only and _target.has_area():
			near = arrow_card_layout(_target, view, content, avoid_rects, info_rects, preferred_sides, not _pointer_off())
		if not near.is_empty():
			_layout = near
		else:
			var pointer_target: Rect2 = Rect2() if _card_only or _pointer_off() else _target
			_layout = slot_layout(pointer_target, view, content, avoid_rects, info_rects, card_slots, _slot, preferred_sides)
		_slot = String(_layout.get("slot", ""))
		_apply_user_card_pos(view)
		_place_parts(content)
		queue_redraw()
		return
	if _card_only:
		_layout = card_layout(view, content, avoid_rects)
		_apply_user_card_pos(view)
	else:
		_layout = compute_layout(_target, view, content, avoid_rects, preferred_sides)
		if not bool(_layout["fits"]):
			# Lieber kein Pfeil als einer, der das Ziel verdeckt oder aus dem Fenster ragt.
			_unfit = true
			_showing = false
			_layout = {}
			visible = false
			_hide_parts()
			queue_redraw()
			return
		_apply_user_card_pos(view)
	_place_parts(content)
	queue_redraw()


func _place_parts(content: Vector2) -> void:
	var has_box: bool = bool(_layout["has_box"])
	_hide_parts()
	if not has_box:
		return
	var box: Rect2 = Rect2(_layout["box"])
	if _grip != null:
		_grip.position = box.position
		_grip.size = box.size
		_grip.visible = true
	var y: float = box.position.y + BOX_PAD_Y
	var x: float = box.position.x + BOX_PAD_X
	for entry: Array in [["overline", _overline_label, _overline], ["text", _label, _text], ["explain", _explain_label, _explain]]:
		if not _parts.has(entry[0]):
			continue
		var size: Vector2 = _parts[entry[0]]
		var label: Label = entry[1]
		label.text = String(entry[2])
		label.custom_minimum_size = Vector2(content.x, size.y)
		label.position = Vector2(x, y)
		label.size = Vector2(content.x, size.y)
		label.visible = true
		y += size.y + ROW_GAP
	if not _parts.has("buttons"):
		return
	_off_button.position = Vector2(x, y)
	_off_button.size = Vector2(_button_width(_off_button), BUTTON_HEIGHT)
	_off_button.visible = true
	if _dismissable:
		_dismiss_button.position = Vector2(x + _off_button.size.x + BUTTON_GAP, y)
		_dismiss_button.size = Vector2(_button_width(_dismiss_button), BUTTON_HEIGHT)
		_dismiss_button.visible = true


func _draw() -> void:
	if not has_content() or _layout.is_empty():
		return
	var box: Rect2 = Rect2(_layout["box"])
	if bool(_layout["has_box"]):
		_ensure_style()
		draw_style_box(_box_style, box)
	if _card_only or _pointer_off() or not bool(_layout.get("has_pointer", true)):
		return
	if bool(_layout.get("corners", false)):
		# Eckwinkel in Amber am Ziel (wie die Auswahlmarke), statt eines Pfeils ueber fremden Knoepfen.
		var frame: Rect2 = Rect2(_layout["bounds"])
		var corner_color: Color = Color(UiTokens.AMBER, UiTokens.AMBER.a * get_corners_alpha())
		for corner: Array in [[frame.position, Vector2.RIGHT, Vector2.DOWN], [Vector2(frame.end.x, frame.position.y), Vector2.LEFT, Vector2.DOWN], [Vector2(frame.position.x, frame.end.y), Vector2.RIGHT, Vector2.UP], [frame.end, Vector2.LEFT, Vector2.UP]]:
			var p: Vector2 = corner[0]
			draw_polyline(PackedVector2Array([p + (corner[1] as Vector2) * CORNER_ARM, p, p + (corner[2] as Vector2) * CORNER_ARM]), corner_color, STROKE_WIDTH, true)
		return
	var direction: Vector2 = _layout["dir"]
	var shift: Vector2 = Vector2.ZERO
	if pulse_enabled:
		var phase: float = (sin(float(Time.get_ticks_msec()) / 1000.0 * 5.0) + 1.0) * 0.5
		shift = direction * (PULSE_DISTANCE * phase)
	var poly: PackedVector2Array = PackedVector2Array()
	for point: Vector2 in PackedVector2Array(_layout["poly"]):
		poly.append(point + shift)
	# Strichpfeil: dunkle, halbdurchsichtige Fuellung, Amber-Kontur (kein Vollflaechen-Pfeil).
	draw_colored_polygon(poly, Color(UiTokens.INK, 0.55))
	var outline: PackedVector2Array = poly.duplicate()
	outline.append(poly[0])
	draw_polyline(outline, UiTokens.AMBER, STROKE_WIDTH, true)


## Karte ohne Pfeil: oben mittig (unter Kopfzeile), im Fenster gehalten.
static func card_layout(view: Vector2, content: Vector2, avoid: Array[Rect2] = []) -> Dictionary:
	var box_size: Vector2 = content + Vector2(BOX_PAD_X * 2.0, BOX_PAD_Y * 2.0)
	var x: float = clampf((view.x - box_size.x) * 0.5, EDGE_MARGIN, maxf(EDGE_MARGIN, view.x - EDGE_MARGIN - box_size.x))
	var y: float = clampf(CARD_TOP, EDGE_MARGIN, maxf(EDGE_MARGIN, view.y - EDGE_MARGIN - box_size.y))
	var pos := Vector2(x, y)
	if _box_blocked(Rect2(pos, box_size), avoid):
		pos = _free_box_pos(pos, box_size, view, avoid, Rect2(), Rect2())
	var box := Rect2(pos, box_size)
	return {"side": "card", "dir": Vector2.ZERO, "tip": Vector2.ZERO, "tail": Vector2.ZERO, "poly": PackedVector2Array(), "bounds": Rect2(), "box": box, "has_box": content != Vector2.ZERO, "rect": box, "fits": true}


## Usability M1 (B1/B2): Ankermodus. Pfeil ohne Kasten am Ziel (wie compute_layout, sonst Eckwinkel); die Karte steht auf dem
## ersten Ankerplatz, der weder Ziel, Pfeil, Knoepfe (`avoid`) noch Infofelder (`info`) beruehrt. `sticky` (der bisherige
## Platz) wird zuerst geprueft, damit die Karte nicht je Schritt die Ecke wechselt. Nichts frei: erster Platz ohne Ziel und Pfeil.
static func slot_layout(target: Rect2, view: Vector2, content: Vector2, avoid: Array[Rect2], info: Array[Rect2], slots: Array[String], sticky: String = "", sides: Array[String] = []) -> Dictionary:
	var box_size: Vector2 = content + Vector2(BOX_PAD_X * 2.0, BOX_PAD_Y * 2.0) if content != Vector2.ZERO else Vector2.ZERO
	var result: Dictionary = {"side": "card", "dir": Vector2.ZERO, "tip": Vector2.ZERO, "tail": Vector2.ZERO, "poly": PackedVector2Array(), "bounds": Rect2(), "fits": true, "has_pointer": false}
	var keep_clear: Array[Rect2] = []
	if target.has_area():
		var pointer: Dictionary = compute_layout(target, view, Vector2.ZERO, avoid, sides)
		if not bool(pointer["fits"]):
			pointer = corners_layout(target, view, Vector2.ZERO, avoid)
		result = pointer.duplicate()
		result["has_pointer"] = true
		result["fits"] = true
		keep_clear.append(target.grow(8.0))
		keep_clear.append(Rect2(pointer["bounds"]).grow(8.0))
	var order: Array[String] = []
	if not sticky.is_empty() and slots.has(sticky):
		order.append(sticky)
	for slot: String in slots:
		if not order.has(slot):
			order.append(slot)
	var no_buttons: Array[Rect2] = keep_clear.duplicate()
	no_buttons.append_array(avoid)
	var blocked: Array[Rect2] = no_buttons.duplicate()
	blocked.append_array(info)
	var chosen: String = ""
	# Erst ganz frei, dann wenigstens ohne Knoepfe (Text darf notfalls verdeckt werden), dann nur Ziel und Pfeil frei.
	for pass_list: Array in [blocked, no_buttons, keep_clear]:
		for slot: String in order:
			if not _box_blocked(Rect2(slot_position(slot, view, box_size), box_size), pass_list):
				chosen = slot
				break
		if not chosen.is_empty():
			break
	if chosen.is_empty():
		chosen = order[0] if not order.is_empty() else "top_center"
	var box := Rect2(slot_position(chosen, view, box_size), box_size)
	# R4 (06.12.): auf keinem Platz ganz frei (z. B. "Schliessen" eines offenen Fensters): in die naechste Flaeche ohne Knoepfe.
	if box_size != Vector2.ZERO and _box_blocked(box, no_buttons):
		var keep_target: Rect2 = keep_clear[0] if keep_clear.size() > 0 else Rect2()
		var keep_pointer: Rect2 = keep_clear[1] if keep_clear.size() > 1 else Rect2()
		box.position = _free_box_pos(box.position, box_size, view, no_buttons, keep_target, keep_pointer)
	result["slot"] = chosen
	result["box"] = box
	result["has_box"] = box_size != Vector2.ZERO
	var bounds: Rect2 = Rect2(result["bounds"])
	result["rect"] = bounds.merge(box) if bounds.has_area() else box
	return result


## Playtest 06.12. (Punkt 6): Karte am Pfeil. Mit Pfeil: wie compute_layout (Karte am Pfeilende); verdeckt sie dort ein
## Infofeld, rutscht sie in die naechste freie Flaeche. Ohne Pfeil (Ziel ausserhalb eines offenen Fensters, Eckwinkel an der
## Leiste): Karte direkt neben dem Ziel in der naechsten freien Flaeche. Leer, wenn nichts passt (dann Ankerplaetze).
static func arrow_card_layout(target: Rect2, view: Vector2, content: Vector2, avoid: Array[Rect2], info: Array[Rect2], sides: Array[String], with_pointer: bool) -> Dictionary:
	if content == Vector2.ZERO or not target.has_area():
		return {}
	var box_size: Vector2 = content + Vector2(BOX_PAD_X * 2.0, BOX_PAD_Y * 2.0)
	var blocked: Array[Rect2] = avoid.duplicate()
	blocked.append_array(info)
	var view_rect: Rect2 = Rect2(Vector2(EDGE_MARGIN, EDGE_MARGIN), view - Vector2(EDGE_MARGIN * 2.0, EDGE_MARGIN * 2.0))
	if with_pointer:
		var layout: Dictionary = compute_layout(target, view, content, avoid, sides)
		if not bool(layout.get("fits", false)) or not bool(layout.get("has_box", false)):
			return {}
		var box: Rect2 = Rect2(layout["box"])
		var bounds: Rect2 = Rect2(layout["bounds"])
		if _box_blocked(box, info):
			var free_pos: Vector2 = _free_box_pos(box.position, box_size, view, blocked, target.grow(8.0), bounds.grow(8.0))
			box = Rect2(free_pos, box_size)
			if _box_blocked(box, avoid) or box.intersects(target) or box.intersects(bounds) or not view_rect.encloses(box):
				return {}
		var result: Dictionary = layout.duplicate()
		result["box"] = box
		result["rect"] = bounds.merge(box)
		result["has_pointer"] = true
		result["slot"] = "arrow"
		return result
	# Ohne Pfeil: rechts neben dem Ziel auf Hoehe seiner Oberkante, sonst die naechste freie Stelle.
	var start := Vector2(target.end.x + TARGET_GAP + 6.0, target.position.y)
	start = start.clamp(view_rect.position, (view_rect.end - box_size).max(view_rect.position))
	var pos: Vector2 = start
	if _box_blocked(Rect2(start, box_size), blocked) or Rect2(start, box_size).intersects(target.grow(8.0)):
		pos = _free_box_pos(start, box_size, view, blocked, target.grow(8.0), Rect2())
	var card := Rect2(pos, box_size)
	if card.intersects(target) or _box_blocked(card, avoid) or not view_rect.encloses(card):
		return {}
	return {"side": "card", "dir": Vector2.ZERO, "tip": Vector2.ZERO, "tail": Vector2.ZERO, "poly": PackedVector2Array(), "bounds": Rect2(),
		"fits": true, "has_pointer": false, "box": card, "has_box": true, "rect": card, "slot": "arrow"}


## Vom Spieler gelegte Karte: Lage uebernehmen (im Fenster gehalten); der Pfeil zeigt weiter auf das Ziel.
func _apply_user_card_pos(view: Vector2) -> void:
	if not _user_card_placed or _layout.is_empty() or not bool(_layout.get("has_box", false)):
		return
	var box: Rect2 = Rect2(_layout["box"])
	var high: Vector2 = (view - Vector2(EDGE_MARGIN, EDGE_MARGIN) - box.size).max(Vector2(EDGE_MARGIN, EDGE_MARGIN))
	box.position = _user_card_pos.clamp(Vector2(EDGE_MARGIN, EDGE_MARGIN), high)
	_layout["box"] = box
	_layout["slot"] = "user"
	var bounds: Rect2 = Rect2(_layout.get("bounds", Rect2()))
	_layout["rect"] = bounds.merge(box) if bounds.has_area() else box


## Karte ziehen: Druck nimmt sie auf, Bewegen legt sie mit, Loslassen laesst sie dort; Doppelklick legt sie zurueck an den Pfeil.
func _on_grip_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var button: InputEventMouseButton = event
		if button.double_click:
			reset_card_position()
		elif button.pressed:
			_dragging = true
			# Ereignislage ist relativ zum Griff (= linke obere Ecke der Karte): das ist der Griffpunkt auf der Karte.
			_drag_offset = button.position
		else:
			_dragging = false
		_grip.accept_event()
	elif event is InputEventMouseMotion and _dragging:
		move_card_to(_grip.position + (event as InputEventMouseMotion).position - _drag_offset)
		_grip.accept_event()


## Karte an eine Stelle legen (Fensterkoordinaten der linken oberen Ecke); bleibt dort fuer alle folgenden Hinweise.
func move_card_to(position_in_view: Vector2) -> void:
	_user_card_pos = position_in_view
	_user_card_placed = true
	if not has_content() or _layout.is_empty():
		return
	_apply_user_card_pos(_view_size())
	_place_parts(_measure_card())
	queue_redraw()


## Karte wieder an den Pfeil (vergisst die Lage des Spielers).
func reset_card_position() -> void:
	_user_card_placed = false
	_dragging = false
	refresh_layout()


## Hat der Spieler die Karte verschoben?
static func is_card_user_placed() -> bool:
	return _user_card_placed


## Fuer Pruefer: Lage des Spielers vergessen (statisch, gilt fuer alle Pfeile).
static func forget_user_card_position() -> void:
	_user_card_placed = false


## Ankerplatz der Karte (linke obere Ecke), im Fenster gehalten.
static func slot_position(slot: String, view: Vector2, box_size: Vector2) -> Vector2:
	var right: float = view.x - EDGE_MARGIN - box_size.x
	var pos := Vector2((view.x - box_size.x) * 0.5, CARD_TOP)
	match slot:
		"right_upper":
			pos = Vector2(right, view.y * 0.16)
		"right_lower":
			pos = Vector2(right, view.y * 0.58)
		"left_lower":
			pos = Vector2(EDGE_MARGIN, view.y * 0.58)
	return Vector2(clampf(pos.x, EDGE_MARGIN, maxf(EDGE_MARGIN, view.x - EDGE_MARGIN - box_size.x)), clampf(pos.y, EDGE_MARGIN, maxf(EDGE_MARGIN, view.y - EDGE_MARGIN - box_size.y)))


## Reine Rechenfunktion (ohne Baum testbar). `text_size` ist die Groesse des Karteninhalts
## ohne Kastenrand; Vector2.ZERO heisst: kein Kasten.
static func compute_layout(target: Rect2, view: Vector2, text_size: Vector2, avoid: Array[Rect2] = [], sides: Array[String] = []) -> Dictionary:
	var box_size: Vector2 = Vector2.ZERO
	if text_size.x > 0.0 and text_size.y > 0.0:
		box_size = text_size + Vector2(BOX_PAD_X * 2.0, BOX_PAD_Y * 2.0)
	var with_box: Dictionary = _layout_for(target, view, box_size, avoid, sides)
	if avoid.is_empty() or (bool(with_box["fits"]) and not _arrow_blocked(Rect2(with_box["bounds"]), avoid, target)):
		if bool(with_box["fits"]) or box_size == Vector2.ZERO:
			return with_box
		# Zu wenig Platz fuer Kasten und Pfeil: Pfeil ohne Kasten.
		return _layout_for(target, view, Vector2.ZERO, avoid, sides)
	# Runde 3: der Pfeil darf keine fremden Knoepfe schneiden. Zuerst die Seite, auf der die Karte steht, dann die uebrigen;
	# je Seite langer, dann kurzer Pfeil. Geht nichts: nur Eckwinkel am Ziel (die Karte liegt in freier Flaeche).
	var order: Array[String] = []
	var box_side: String = _box_side(Rect2(with_box["box"]), target) if bool(with_box["has_box"]) else ""
	for side: String in [box_side, String(with_box["side"]), "above", "below", "right", "left"]:
		if not side.is_empty() and not order.has(side) and (sides.is_empty() or sides.has(side)):
			order.append(side)
	for length: float in [ARROW_LENGTH, SHORT_ARROW_LENGTH]:
		for side: String in order:
			var candidate: Dictionary = _layout_for(target, view, box_size, avoid, sides, length, side)
			if bool(candidate["fits"]) and not _arrow_blocked(Rect2(candidate["bounds"]), avoid, target):
				return candidate
	return corners_layout(target, view, box_size, avoid)


## Seite des Ziels, auf der die Karte ueberwiegend liegt ("above", "below", "left", "right").
static func _box_side(box: Rect2, target: Rect2) -> String:
	var d: Vector2 = box.get_center() - target.get_center()
	if absf(d.y) >= absf(d.x):
		return "above" if d.y < 0.0 else "below"
	return "left" if d.x < 0.0 else "right"


## Schneidet der Pfeil einen fremden Knopf? Rechtecke, die das Ziel selbst ueberdecken (Ziel, Eltern), zaehlen nicht;
## Nachbarn mit gemeinsamer Kante auch nicht.
static func _arrow_blocked(bounds: Rect2, avoid: Array[Rect2], target: Rect2) -> bool:
	if not bounds.has_area():
		return false
	var target_has_inner: bool = target.size.x > 2.0 and target.size.y > 2.0
	var inner_target: Rect2 = target.grow(-1.0) if target_has_inner else Rect2()
	for other: Rect2 in avoid:
		if other.size.x <= 2.0 or other.size.y <= 2.0:
			continue
		var inner_other: Rect2 = other.grow(-1.0)
		if target_has_inner and inner_other.intersects(inner_target):
			continue
		if bounds.intersects(inner_other):
			return true
	return false


## Kein Platz fuer einen freien Pfeil: Eckwinkel in Amber am Ziel, die Karte in freier Flaeche daneben.
static func corners_layout(target: Rect2, view: Vector2, box_size: Vector2, avoid: Array[Rect2]) -> Dictionary:
	var frame: Rect2 = target.grow(CORNER_OUTSET)
	var has_box: bool = box_size != Vector2.ZERO
	var box := Rect2()
	if has_box:
		var start := Vector2(clampf(target.position.x, EDGE_MARGIN, maxf(EDGE_MARGIN, view.x - EDGE_MARGIN - box_size.x)), clampf(target.position.y - box_size.y - 12.0, EDGE_MARGIN, maxf(EDGE_MARGIN, view.y - EDGE_MARGIN - box_size.y)))
		box = Rect2(_free_box_pos(start, box_size, view, avoid, frame, Rect2()) if _box_blocked(Rect2(start, box_size), avoid) or Rect2(start, box_size).intersects(frame) else start, box_size)
	var edge := Vector2(target.get_center().x, target.position.y - CORNER_OUTSET)
	return {"side": "corners", "dir": Vector2.ZERO, "tip": edge, "tail": edge, "poly": PackedVector2Array(), "bounds": frame, "box": box, "has_box": has_box, "rect": frame.merge(box) if has_box else frame, "corners": true,
		"fits": not has_box or not box.intersects(target)}


static func _box_blocked(rect: Rect2, avoid: Array[Rect2]) -> bool:
	for other: Rect2 in avoid:
		if rect.intersects(other):
			return true
	return false


## Block C Runde 2: Karte in freie Flaeche legen (kein Knopf darunter). Sucht von `start` aus in wachsenden Ringen (12-px-Schritte)
## die naechste Lage im Fenster, die keinen `avoid`-Rechteck, nicht das Ziel und nicht den Pfeil beruehrt. Nichts frei: `start`.
static func _free_box_pos(start: Vector2, box_size: Vector2, view: Vector2, avoid: Array[Rect2], target: Rect2, arrow: Rect2) -> Vector2:
	var low := Vector2(EDGE_MARGIN, EDGE_MARGIN)
	var high: Vector2 = (view - Vector2(EDGE_MARGIN, EDGE_MARGIN) - box_size).max(low)
	for ring in range(1, 90):
		var d: float = float(ring) * 12.0
		for offset: Vector2 in [Vector2(0.0, -d), Vector2(-d, 0.0), Vector2(d, 0.0), Vector2(0.0, d), Vector2(-d, -d), Vector2(d, -d), Vector2(-d, d), Vector2(d, d)]:
			var pos: Vector2 = (start + offset).clamp(low, high)
			var rect := Rect2(pos, box_size)
			if (target.has_area() and rect.intersects(target)) or (arrow.has_area() and rect.intersects(arrow)):
				continue
			if not _box_blocked(rect, avoid):
				return pos
	return start


## Kasten senkrecht verschieben (abwechselnd nach unten und oben), bis er keinen der `avoid`-Rechtecke mehr beruehrt.
static func _free_box_y(box_x: float, y_start: float, box_size: Vector2, view: Vector2, avoid: Array[Rect2]) -> float:
	var low: float = EDGE_MARGIN
	var high: float = maxf(EDGE_MARGIN, view.y - EDGE_MARGIN - box_size.y)
	for step in range(0, 80):
		for sign_value in [1.0, -1.0]:
			var y: float = clampf(y_start + sign_value * float(step) * 6.0, low, high)
			var rect := Rect2(Vector2(box_x, y), box_size)
			var blocked: bool = false
			for other: Rect2 in avoid:
				if rect.intersects(other):
					blocked = true
					break
			if not blocked:
				return y
	return clampf(y_start, low, high)


static func _layout_for(target: Rect2, view: Vector2, box_size: Vector2, avoid: Array[Rect2] = [], allowed: Array[String] = [], length: float = ARROW_LENGTH, only_side: String = "") -> Dictionary:
	var sides: Array[String] = ["right", "left", "below", "above"]
	if not allowed.is_empty():
		sides = allowed
	if not only_side.is_empty():
		sides = [only_side]
	var best_side: String = sides[0]
	var best_slack: float = -INF
	for side: String in sides:
		var space: float = 0.0
		var need: float = TARGET_GAP + length
		match side:
			"right":
				space = view.x - EDGE_MARGIN - target.end.x
				need += box_size.x
			"left":
				space = target.position.x - EDGE_MARGIN
				need += box_size.x
			"below":
				space = view.y - EDGE_MARGIN - target.end.y
				need += box_size.y
			_:
				space = target.position.y - EDGE_MARGIN
				need += box_size.y
		var slack: float = space - need
		if slack > best_slack:
			best_slack = slack
			best_side = side
	var half_head: float = HEAD_WIDTH * 0.5
	var center: Vector2 = target.get_center()
	var ty: float = clampf(center.y, EDGE_MARGIN + half_head, maxf(EDGE_MARGIN + half_head, view.y - EDGE_MARGIN - half_head))
	var tx: float = clampf(center.x, EDGE_MARGIN + half_head, maxf(EDGE_MARGIN + half_head, view.x - EDGE_MARGIN - half_head))
	var direction: Vector2 = Vector2.ZERO
	var tip: Vector2 = Vector2.ZERO
	var tail: Vector2 = Vector2.ZERO
	var box_pos: Vector2 = Vector2.ZERO
	match best_side:
		"right":
			direction = Vector2.LEFT
			tip = Vector2(target.end.x + TARGET_GAP, ty)
			tail = tip - direction * length
			box_pos = Vector2(tail.x, clampf(ty - box_size.y * 0.5, EDGE_MARGIN, maxf(EDGE_MARGIN, view.y - EDGE_MARGIN - box_size.y)))
			if not avoid.is_empty() and box_size != Vector2.ZERO:
				box_pos.y = _free_box_y(box_pos.x, box_pos.y, box_size, view, avoid)
		"left":
			direction = Vector2.RIGHT
			tip = Vector2(target.position.x - TARGET_GAP, ty)
			tail = tip - direction * length
			box_pos = Vector2(tail.x - box_size.x, clampf(ty - box_size.y * 0.5, EDGE_MARGIN, maxf(EDGE_MARGIN, view.y - EDGE_MARGIN - box_size.y)))
		"below":
			direction = Vector2.UP
			tip = Vector2(tx, target.end.y + TARGET_GAP)
			tail = tip - direction * length
			box_pos = Vector2(clampf(tx - box_size.x * 0.5, EDGE_MARGIN, maxf(EDGE_MARGIN, view.x - EDGE_MARGIN - box_size.x)), tail.y)
		_:
			direction = Vector2.DOWN
			tip = Vector2(tx, target.position.y - TARGET_GAP)
			tail = tip - direction * length
			box_pos = Vector2(clampf(tx - box_size.x * 0.5, EDGE_MARGIN, maxf(EDGE_MARGIN, view.x - EDGE_MARGIN - box_size.x)), tail.y - box_size.y)
	if best_side in ["below", "above"] and box_size != Vector2.ZERO and not avoid.is_empty():
		# Block C: Kasten unter/ueber dem Ziel darf links liegende Beschriftungen (z. B. Leiste) nicht verdecken: nach rechts ruecken,
		# solange er im Fenster bleibt und das Pfeilende noch beruehrt.
		for other: Rect2 in avoid:
			if other.end.x <= tx and Rect2(box_pos, box_size).intersects(other):
				var shifted: float = other.end.x + 4.0
				if shifted <= tail.x - 4.0 and shifted + box_size.x <= view.x - EDGE_MARGIN:
					box_pos.x = maxf(box_pos.x, shifted)
	var normal: Vector2 = direction.orthogonal()
	var base: Vector2 = tip - direction * HEAD_LENGTH
	var poly: PackedVector2Array = PackedVector2Array([
		tail + normal * (SHAFT_WIDTH * 0.5),
		base + normal * (SHAFT_WIDTH * 0.5),
		base + normal * half_head,
		tip,
		base - normal * half_head,
		base - normal * (SHAFT_WIDTH * 0.5),
		tail - normal * (SHAFT_WIDTH * 0.5),
	])
	var low: Vector2 = poly[0]
	var high: Vector2 = poly[0]
	for point: Vector2 in poly:
		low = Vector2(minf(low.x, point.x), minf(low.y, point.y))
		high = Vector2(maxf(high.x, point.x), maxf(high.y, point.y))
	var bounds: Rect2 = Rect2(low, high - low)
	var has_box: bool = box_size != Vector2.ZERO
	var moved := false
	if has_box and _box_blocked(Rect2(box_pos, box_size), avoid):
		# Runde 2: die Karte darf nie Knoepfe verdecken; sie rutscht in freie Flaeche, nur der Pfeil zeigt aufs Ziel.
		var free_pos: Vector2 = _free_box_pos(box_pos, box_size, view, avoid, target, bounds)
		moved = free_pos != box_pos
		box_pos = free_pos
	var box: Rect2 = Rect2(box_pos, box_size) if has_box else Rect2()
	var full: Rect2 = bounds.merge(box) if has_box else bounds
	var view_rect: Rect2 = Rect2(Vector2(EDGE_MARGIN, EDGE_MARGIN), view - Vector2(EDGE_MARGIN * 2.0, EDGE_MARGIN * 2.0))
	if moved:
		# Karte liegt abseits: Pfeil und Karte einzeln pruefen (die Huelle beider koennte das Ziel einschliessen).
		return {"side": best_side, "dir": direction, "tip": tip, "tail": tail, "poly": poly, "bounds": bounds, "box": box, "has_box": has_box, "rect": full, "moved": true,
			"fits": view_rect.encloses(bounds) and view_rect.encloses(box) and not bounds.intersects(target) and not box.intersects(target)}
	return {
		"side": best_side,
		"dir": direction,
		"tip": tip,
		"tail": tail,
		"poly": poly,
		"bounds": bounds,
		"box": box,
		"has_box": has_box,
		"rect": full,
		"fits": view_rect.encloses(full) and not full.intersects(target),
	}

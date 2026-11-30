extends PanelContainer
## Native drag adapter. Holds only displayed IDs; owner validates every drop.
## Paket O7: Ziehen ist sichtbar. Abheben = Vorschau als Karte mit Schatten (new_shadow_box), per UiMotion.lift leicht vergroessert;
## Einrasten = ein Ziel zeigt beim Darueberziehen einen AMBER-Rand (nimmt an) oder einen RED-Rand (nimmt nicht an), nach dem
## Ablegen federt es per UiMotion.settle ein; Zurueckfliegen = Ablage ins Leere: ein Abbild fliegt per UiMotion.fly_back (T_200)
## zur Ausgangslage. Mit "Bewegungen reduzieren" gilt sofort der Endzustand (kein Abbild, kein Flug).

signal payload_dropped(payload: Dictionary)

const THEME: GDScript = preload("res://scripts/ui/tactical_ui_theme.gd")
const PREVIEW_MIN := Vector2(72, 40)
const PREVIEW_MAX := Vector2(240, 88)
const MARK_NAME := "DropHighlight"
const GHOST_LAYER_NAME := "UiDragLayer"
const GHOST_LAYER := 120
const GAP_NAME := "DragGap"
## Karte oben rechts neben dem Zeiger (Abstand zur Spitze) und leicht gedreht (Grad).
const PREVIEW_OFFSET := Vector2(28, -28)
const GUIDE_NAME := "DragGuide"
const REASON_NAME := "DropReason"
const PREVIEW_TILT := 4.0
const MARK_WIDTH := 2.0
const MARK_DASH := 6.0

var drag_payload: Dictionary = {}
var accepted_type: String = ""
var equipment_key: String = ""
var drop_validator: Callable = Callable()
## true: der Pruefer entscheidet allein ueber Art und Inhalt (mehrere Zieh-Arten, z. B. Trupp oder Person).
var accept_any: bool = false

## Laufendes Ziehen (fuer alle Flaechen gemeinsam): Quelle, ihr Rechteck beim Abheben, zuletzt markiertes Ziel.
static var _drag_source: WeakRef = null
static var _drag_origin: Rect2 = Rect2()
static var _marked: WeakRef = null
## Vorschau des laufenden Ziehens (Karte und Fuehrungslinie).
static var _preview_card: WeakRef = null
static var _preview_guide: WeakRef = null
## Zaehler fuer Pruefer: begonnene Rueckfluege, davon sofort (reduziert).
static var flights_started: int = 0
static var flights_instant: int = 0


func get_drag_payload() -> Dictionary:
	return drag_payload.duplicate(true)


func _get_drag_data(_at_position: Vector2) -> Variant:
	if drag_payload.is_empty():
		return null
	set_drag_preview(make_drag_preview())
	_mark_as_source()
	return get_drag_payload()


## Ziehen per Code beginnen (Pruefer, Aufnahmen): dieselbe Vorschau wie beim echten Ziehen.
func begin_drag() -> bool:
	if drag_payload.is_empty() or not is_inside_tree():
		return false
	_mark_as_source()
	force_drag(get_drag_payload(), make_drag_preview())
	return true


func _mark_as_source() -> void:
	_drag_source = weakref(self)
	_drag_origin = get_global_rect() if is_inside_tree() else Rect2()
	# Erst im naechsten Takt: nur wenn wirklich gezogen wird (ein Pruefer kann _get_drag_data auch ohne Ziehen rufen).
	_show_gap.call_deferred()


## Vorschau: Halter an der Mausspitze; die Karte steht oben rechts neben dem Zeiger (das Zielfach bleibt sichtbar),
## Abheben = Schatten, Groesse 1,05 und ~4° Drehung (UiMotion.lift).
## Korrektur 3: die Fuehrungslinie gehoert zur Vorschau (erstes Kind, also UNTER der Karte gezeichnet); sie liest ihre Endpunkte in
## Bildschirmlage und rechnet sie in die Lage des Halters um, der mit der Maus wandert.
func make_drag_preview() -> Control:
	var holder := Control.new()
	holder.name = "DragPreview"
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var guide := Control.new()
	guide.name = GUIDE_NAME
	guide.mouse_filter = Control.MOUSE_FILTER_IGNORE
	guide.visible = false
	holder.add_child(guide)
	guide.draw.connect(func() -> void:
		var a: Vector2 = guide.get_meta("from", Vector2.INF)
		var b: Vector2 = guide.get_meta("to", Vector2.INF)
		if a == Vector2.INF or b == Vector2.INF:
			return
		var to_local: Transform2D = guide.get_global_transform().affine_inverse()
		guide.draw_dashed_line(to_local * a, to_local * b, Color(UiTokens.AMBER, 0.5), MARK_WIDTH, MARK_DASH * 1.5, false))
	var card: PanelContainer = _build_card()
	card.name = "DragCard"
	holder.add_child(card)
	card.position = PREVIEW_OFFSET - Vector2(0.0, card.size.y)
	card.tree_entered.connect(func() -> void: UiMotion.lift(card, PREVIEW_TILT), CONNECT_ONE_SHOT)
	_preview_guide = weakref(guide)
	_preview_card = weakref(card)
	return holder


## Vorschau an den Zielzustand anpassen: gueltig = AMBER-Rand + Fuehrungslinie zum Ziel, ungueltig = RED-Rand ohne Linie.
## Korrektur 4: die Linie endet am naechsten Randpunkt des Ziels (nicht im Fachtext); liegt das Ziel in der linken Bildhaelfte,
## steht die Karte links vom Zeiger (sie verdeckt dann weder Figur noch Kopfzeile der Personenkarte).
static func _update_preview(state: String, target_rect: Rect2, short_guide: bool = false, anchor_x: float = INF) -> void:
	var guide: Control = _preview_guide.get_ref() as Control if _preview_guide != null else null
	var card: PanelContainer = _preview_card.get_ref() as PanelContainer if _preview_card != null else null
	var from: Vector2 = _drag_origin.get_center()
	# O8: Plaetze des Schiffsdetails (Meta guide_short = "Sitzplatz"): die Fuehrungslinie bleibt wie in O7, die Karte steht mittig ueber dem Zeiger
	# (nicht seitlich), damit sie nie ueber den Spaltenrand ragt.
	if guide != null:
		guide.visible = state == "valid"
		guide.set_meta("from", from)
		guide.set_meta("to", nearest_edge_point(target_rect, from) if target_rect.has_area() else Vector2.INF)
		guide.queue_redraw()
	if card != null:
		_style_card(card, UiTokens.RED if state == "invalid" else UiTokens.AMBER)
		if target_rect.has_area() and short_guide:
			# O8 K4: die Karte steht neben der Spalte des Ziels (linker Rand am Anker), damit sie keinen Platz verdeckt; die Linie
			# geht von der Karte zum Rand des Zielplatzes unter dem Zeiger.
			var holder_x: float = (card.get_parent() as Control).get_global_transform().origin.x if card.get_parent() is Control else 0.0
			card.position = Vector2((anchor_x - holder_x) if anchor_x != INF else PREVIEW_OFFSET.x, -card.size.y * 0.5)
			if guide != null:
				from = card.get_global_transform() * Vector2(0.0, card.size.y * 0.5)
				guide.set_meta("from", from)
				guide.set_meta("to", nearest_edge_point(target_rect, from))
				guide.queue_redraw()
		elif target_rect.has_area():
			var left_side: bool = target_rect.get_center().x < card.get_viewport_rect().size.x * 0.5
			card.position.x = -PREVIEW_OFFSET.x - card.size.x if left_side else PREVIEW_OFFSET.x


## Naechster Punkt auf dem Rand eines Rechtecks zu einem Punkt ausserhalb (innen: naechste Kante).
static func nearest_edge_point(rect: Rect2, point: Vector2) -> Vector2:
	var inside: Vector2 = point.clamp(rect.position, rect.end)
	if inside != point:
		return inside
	var distances: Array = [point.x - rect.position.x, rect.end.x - point.x, point.y - rect.position.y, rect.end.y - point.y]
	var index: int = distances.find(distances.min())
	return [Vector2(rect.position.x, point.y), Vector2(rect.end.x, point.y), Vector2(point.x, rect.position.y), Vector2(point.x, rect.end.y)][index]


static func _style_card(card: PanelContainer, border: Color) -> void:
	card.add_theme_stylebox_override("panel", THEME.new_shadow_box(UiTokens.SURFACE_3, border, 2 if border == UiTokens.RED else 1,
		Vector4(UiTokens.SPACE_8, UiTokens.SPACE_4, UiTokens.SPACE_8, UiTokens.SPACE_4), UiTokens.RADIUS, 18, 8, 0.6))
	card.set_meta("border", border)


## Karte des gezogenen Gegenstands: Lager-Kachel in Kachelgroesse (Zeichen gross, Name klein), sonst Zeichen und Name in einer Zeile.
func _build_card() -> PanelContainer:
	var card := PanelContainer.new()
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_style_card(card, UiTokens.AMBER)
	var tile: bool = String(drag_payload.get("type", "")) in ["inventory_item", "equipped_item"] and size.x > 0.0 and absf(size.x - size.y) < 4.0
	var row: BoxContainer = VBoxContainer.new() if tile else HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", UiTokens.SPACE_4 if tile else UiTokens.SPACE_8)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	card.add_child(row)
	var texture: Texture2D = _find_texture(self)
	if texture != null:
		var icon := TextureRect.new()
		icon.texture = texture
		var edge: float = size.x * 0.5 if tile else 32.0
		icon.custom_minimum_size = Vector2(edge, edge)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(icon)
	var label := Label.new()
	label.text = String(drag_payload.get("label", ""))
	if label.text.is_empty():
		# Ohne Namen in den Zieh-Daten: der erste sichtbare Text der Quelle (Name der Person), zuletzt die Kennung.
		label.text = _find_label_text(self)
	if label.text.is_empty():
		label.text = String(drag_payload.get("unit_id", drag_payload.get("fireteam_id", drag_payload.get("item_id", ""))))
	label.add_theme_font_size_override("font_size", UiTokens.FONT_14 if tile else UiTokens.FONT_16)
	label.add_theme_color_override("font_color", UiTokens.TEXT)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# Ein Text mit Auslassungspunkten hat die Mindestbreite 0: ohne Dehnen verschwindet der Name neben dem Bild (O8: Zieh-Karte mit Bild UND Name).
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.clip_text = tile
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(label)
	var wanted: Vector2 = size if tile else (size.clamp(PREVIEW_MIN, PREVIEW_MAX) if size.x > 0.0 else PREVIEW_MIN)
	card.custom_minimum_size = wanted
	card.size = card.get_combined_minimum_size().max(wanted)
	return card


## Quelle als Luecke: waehrend des Ziehens liegt ueber ihr eine leere Flaeche mit gestricheltem Rand.
func _show_gap() -> void:
	if not is_inside_tree() or get_node_or_null(GAP_NAME) != null or not get_viewport().gui_is_dragging():
		return
	var source: Object = _drag_source.get_ref() if _drag_source != null else null
	if source != self:
		return
	var gap := Panel.new()
	gap.name = GAP_NAME
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gap.add_theme_stylebox_override("panel", THEME.new_box(UiTokens.SURFACE_1, UiTokens.SURFACE_1, 0))
	add_child(gap, false, Node.INTERNAL_MODE_BACK)
	gap.position = Vector2.ZERO
	gap.size = size
	# Korrektur 3: deutlicher gestrichelter Rand in TEXT_MUTED.
	gap.draw.connect(func() -> void: _draw_dashed_rect(gap, UiTokens.TEXT_MUTED, 1.5))


static func _draw_dashed_rect(canvas: Control, color: Color, width: float) -> void:
	var r := Rect2(Vector2.ONE * width * 0.5, canvas.size - Vector2.ONE * width)
	var corners: Array = [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
	for index in 4:
		canvas.draw_dashed_line(corners[index], corners[(index + 1) % 4], color, width, MARK_DASH, false)


func _hide_gap() -> void:
	var gap: Node = get_node_or_null(GAP_NAME)
	if gap != null:
		remove_child(gap)
		gap.queue_free()


## Liegt gerade die Luecke ueber der Quelle? (fuer Pruefer)
func is_gap_shown() -> bool:
	return get_node_or_null(GAP_NAME) != null


## Erster sichtbarer, nicht leerer Text unterhalb der Quelle (Beschriftung oder Knopftext).
static func _find_label_text(node: Node) -> String:
	for child in node.get_children():
		if child is Label and (child as Control).visible and not (child as Label).text.strip_edges().is_empty():
			return (child as Label).text.strip_edges()
		if child is Button and (child as Control).visible and not (child as Button).text.strip_edges().is_empty():
			return (child as Button).text.strip_edges()
		var inner: String = _find_label_text(child)
		if not inner.is_empty():
			return inner
	return ""


static func _find_texture(node: Node) -> Texture2D:
	for child in node.get_children():
		if child is TextureRect and (child as TextureRect).texture != null and (child as Control).visible:
			return (child as TextureRect).texture
		if child is Button and (child as Button).icon != null and (child as Control).visible:
			return (child as Button).icon
		var inner: Texture2D = _find_texture(child)
		if inner != null:
			return inner
	return null


func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	var ok: bool = _accepts(data)
	_show_drop_state(ok)
	return ok


## Nimmt dieses Ziel die Zieh-Daten an? (Paket O8: freie Plaetze pulsieren, solange eine passende Person oder ein Trupp gezogen wird.)
func accepts_payload(data: Variant) -> bool:
	return _accepts(data)


func _accepts(data: Variant) -> bool:
	if typeof(data) != TYPE_DICTIONARY or (accepted_type.is_empty() and not accept_any):
		return false
	var payload: Dictionary = Dictionary(data)
	if accept_any and drop_validator.is_valid():
		return bool(drop_validator.call(payload))
	if String(payload.get("type", "")) != accepted_type:
		return false
	# Optionaler Besitzer-Pruefer: das Fach leuchtet nur auf, wenn das Ablegen moeglich ist.
	if drop_validator.is_valid() and not bool(drop_validator.call(payload)):
		return false
	match accepted_type:
		"homebase_unit_card":
			return not String(payload.get("unit_id", "")).strip_edges().is_empty()
		"fob_fireteam_card":
			return not String(payload.get("fireteam_id", "")).strip_edges().is_empty()
		"inventory_item":
			return not String(payload.get("source_container_id", "")).is_empty() and not String(payload.get("item_id", "")).is_empty()
		"homebase_loadout_item":
			return String(payload.get("key", "")) == equipment_key and not String(payload.get("item_id", "")).strip_edges().is_empty()
	return false


func _drop_data(_at_position: Vector2, data: Variant) -> void:
	if _accepts(data):
		_clear_drop_state()
		payload_dropped.emit(Dictionary(data).duplicate(true))
		# Einrasten: kurz angehoben, dann federnd zurueck (reduziert: sofort Ruhelage).
		if is_inside_tree() and not is_queued_for_deletion():
			scale = UiMotion.LIFT_SCALE
			UiMotion.settle(self)


## Zustand der Markierung: "valid", "invalid" oder "" (fuer Pruefer).
func get_drop_state() -> String:
	return String(get_meta("drop_state", ""))


## Markierung nur waehrend eines echten Ziehens und nur an Ablageflaechen.
func _show_drop_state(ok: bool) -> void:
	var viewport: Viewport = get_viewport()
	if viewport == null or not viewport.gui_is_dragging() or (accepted_type.is_empty() and not accept_any):
		return
	var previous: Object = _marked.get_ref() if _marked != null else null
	if previous != null and previous != self and is_instance_valid(previous):
		previous.call("_clear_drop_state")
	_marked = weakref(self)
	var state: String = "valid" if ok else "invalid"
	# Vorschau: gueltig = Fuehrungslinie zum Ziel (unter der Karte) und AMBER, ungueltig = RED-Karte ohne Linie.
	_update_preview(state, get_global_rect(), bool(get_meta("guide_short", false)), float(get_meta("card_anchor_x", INF)))
	if get_drop_state() == state:
		return
	set_meta("drop_state", state)
	var mark: Control = get_node_or_null(MARK_NAME) as Control
	if mark == null:
		mark = Control.new()
		mark.name = MARK_NAME
		mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		# Interner Knoten hinten: wird ueber dem Inhalt gezeichnet, zaehlt nicht zu get_children() und nicht zum Layout.
		add_child(mark, false, Node.INTERNAL_MODE_BACK)
		# Gueltig: gestrichelter AMBER-Rand (Einrasten); ungueltig: gestrichelter RED-Rand und eine kleine Marke mit dem Grund.
		mark.draw.connect(func() -> void: _draw_dashed_rect(mark, UiTokens.AMBER if get_drop_state() == "valid" else UiTokens.RED, MARK_WIDTH))
	mark.position = Vector2.ZERO
	mark.size = size
	mark.queue_redraw()
	var reason: Control = get_node_or_null(REASON_NAME) as Control
	if state == "invalid" and reason == null:
		reason = _build_reason()
		add_child(reason, false, Node.INTERNAL_MODE_BACK)
	elif state == "valid" and reason != null:
		remove_child(reason)
		reason.queue_free()


## Marke "Passt nicht: <Fach>" am ungueltigen Ziel: RED FONT_14 auf SURFACE_1, rechts neben dem Fach.
func _build_reason() -> Control:
	# Halter ohne eigene Groesse (ein Container streckt seine Kinder); die Marke sitzt darin oben links.
	var holder := Control.new()
	holder.name = REASON_NAME
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var badge := PanelContainer.new()
	badge.name = "ReasonBadge"
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(badge)
	badge.add_theme_stylebox_override("panel", THEME.new_box(UiTokens.SURFACE_1, UiTokens.RED, 1, Vector4(UiTokens.SPACE_4, 2, UiTokens.SPACE_4, 2), UiTokens.RADIUS_CHIP))
	var label := Label.new()
	label.name = "ReasonText"
	var slot_name: String = String(get_meta("slot_label", ""))
	label.text = "Passt nicht" + (": " + slot_name if not slot_name.is_empty() else "")
	label.add_theme_font_size_override("font_size", UiTokens.FONT_14)
	label.add_theme_color_override("font_color", UiTokens.RED)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.add_child(label)
	# Korrektur 4: die Marke steht AUSSERHALB des Fachs, rechts daneben (eigene Flaeche, verdeckt keinen Fachtext).
	badge.top_level = true
	badge.z_index = 20
	badge.size = badge.get_combined_minimum_size()
	var slot_rect: Rect2 = get_global_rect()
	badge.global_position = Vector2(slot_rect.end.x + UiTokens.SPACE_8, slot_rect.position.y + (slot_rect.size.y - badge.size.y) * 0.5)
	return holder


func _clear_drop_state() -> void:
	if has_meta("drop_state"):
		remove_meta("drop_state")
		_update_preview("", Rect2())
	for node_name: String in [MARK_NAME, REASON_NAME]:
		var node: Node = get_node_or_null(node_name)
		if node != null:
			remove_child(node)
			node.queue_free()


func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT:
		if has_meta("drop_state"):
			_clear_drop_state()
	elif what == NOTIFICATION_DRAG_END:
		_clear_drop_state()
		_hide_gap()
		var source: Object = _drag_source.get_ref() if _drag_source != null else null
		if source == self:
			_drag_source = null
			var viewport: Viewport = get_viewport()
			if viewport != null and not viewport.gui_is_drag_successful():
				_fly_back.call_deferred(get_global_mouse_position())


## Ablage ins Leere: ein Abbild fliegt von der Maus zur Ausgangslage zurueck und verschwindet danach.
func _fly_back(from_global: Vector2) -> void:
	flights_started += 1
	if UiMotion.is_reduced() or not is_inside_tree():
		flights_instant += 1
		return
	var layer: CanvasLayer = _ghost_layer(get_tree())
	var ghost: PanelContainer = _build_card()
	ghost.name = "DragGhost"
	layer.add_child(ghost)
	ghost.position = from_global - ghost.size * 0.5
	ghost.pivot_offset = ghost.size * 0.5
	ghost.scale = UiMotion.LIFT_SCALE
	var target: Vector2 = _drag_origin.position + (_drag_origin.size - ghost.size) * 0.5
	ghost.set_meta("fly_target", target)
	UiMotion.fly_back(ghost, target)
	get_tree().create_timer(UiTokens.T_200 + UiTokens.T_100).timeout.connect(ghost.queue_free)


## Ist die Fuehrungslinie der laufenden Vorschau sichtbar? (fuer Pruefer; das Argument bleibt fuer aeltere Aufrufe)
static func guide_visible(_tree: SceneTree = null) -> bool:
	var guide: Control = _preview_guide.get_ref() as Control if _preview_guide != null else null
	return guide != null and guide.visible


## Endpunkt der Fuehrungslinie in Bildschirmlage (fuer Pruefer; Vector2.INF, wenn keine).
static func guide_end() -> Vector2:
	var guide: Control = _preview_guide.get_ref() as Control if _preview_guide != null else null
	return Vector2(guide.get_meta("to", Vector2.INF)) if guide != null else Vector2.INF


## Randfarbe der laufenden Vorschau-Karte (fuer Pruefer).
static func preview_border() -> Color:
	var card: Control = _preview_card.get_ref() as Control if _preview_card != null else null
	return Color(card.get_meta("border", Color.TRANSPARENT)) if card != null else Color.TRANSPARENT


static func _ghost_layer(tree: SceneTree) -> CanvasLayer:
	var layer: CanvasLayer = tree.root.get_node_or_null(GHOST_LAYER_NAME) as CanvasLayer
	if layer == null:
		layer = CanvasLayer.new()
		layer.name = GHOST_LAYER_NAME
		layer.layer = GHOST_LAYER
		tree.root.add_child(layer)
	return layer


func forward_drag_from(control: Control) -> void:
	control.set_drag_forwarding(_get_drag_data, _can_drop_data, _drop_data)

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


## Vorschau: Halter an der Mausspitze, darin die Karte mittig unter dem Zeiger (Abheben: Schatten und lift).
func make_drag_preview() -> Control:
	var holder := Control.new()
	holder.name = "DragPreview"
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var card: PanelContainer = _build_card()
	card.name = "DragCard"
	holder.add_child(card)
	card.position = -card.size * 0.5
	card.tree_entered.connect(func() -> void: UiMotion.lift(card), CONNECT_ONE_SHOT)
	return holder


## Karte mit Bild und Namen des gezogenen Gegenstands; Groesse wie die Quelle (begrenzt).
func _build_card() -> PanelContainer:
	var card := PanelContainer.new()
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_theme_stylebox_override("panel", THEME.new_shadow_box(UiTokens.SURFACE_3, UiTokens.AMBER, 1,
		Vector4(UiTokens.SPACE_8, UiTokens.SPACE_4, UiTokens.SPACE_8, UiTokens.SPACE_4), UiTokens.RADIUS, 12, 4, 0.45))
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", UiTokens.SPACE_8)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	card.add_child(row)
	var texture: Texture2D = _find_texture(self)
	if texture != null:
		var icon := TextureRect.new()
		icon.texture = texture
		icon.custom_minimum_size = Vector2(32, 32)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(icon)
	var label := Label.new()
	label.text = String(drag_payload.get("label", drag_payload.get("unit_id", drag_payload.get("fireteam_id", drag_payload.get("item_id", "")))))
	label.add_theme_font_size_override("font_size", UiTokens.FONT_16)
	label.add_theme_color_override("font_color", UiTokens.TEXT)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(label)
	var wanted: Vector2 = size.clamp(PREVIEW_MIN, PREVIEW_MAX) if size.x > 0.0 else PREVIEW_MIN
	card.custom_minimum_size = wanted
	card.size = card.get_combined_minimum_size().max(wanted)
	return card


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
		mark.draw.connect(func() -> void:
			var color: Color = UiTokens.AMBER if get_drop_state() == "valid" else UiTokens.RED
			mark.draw_style_box(THEME.new_box(Color(UiTokens.INK, 0.0), color, 2, Vector4.ZERO, UiTokens.RADIUS), Rect2(Vector2.ZERO, mark.size)))
	mark.position = Vector2.ZERO
	mark.size = size
	mark.queue_redraw()


func _clear_drop_state() -> void:
	if has_meta("drop_state"):
		remove_meta("drop_state")
	var mark: Node = get_node_or_null(MARK_NAME)
	if mark != null:
		remove_child(mark)
		mark.queue_free()


func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT:
		if has_meta("drop_state"):
			_clear_drop_state()
	elif what == NOTIFICATION_DRAG_END:
		_clear_drop_state()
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

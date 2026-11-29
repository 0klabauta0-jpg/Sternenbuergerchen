class_name UiShellDrawer
extends Control
## Schublade (Paket O5a): ein Seitenfeld, das über dem Spielfeld liegt. Immer nur eine offen.
##
## Benutzung: Die Schublade (Wurzelknoten) wird als Überlagerung über die ganze Fläche gelegt (Vollbild-Anker, so setzt sie sich
## selbst). Der Wurzelknoten und alles außerhalb des Feldes sind mouse_filter IGNORE: ein Klick neben die Schublade kommt beim
## Spielfeld darunter an. Nur das Feld selbst (Panel) nimmt Klicks (STOP), und nur solange es offen ist.
##
## open(id, content, width, title := "")
##   - Neue Kennung: Feld öffnet (UiMotion.appear). Andere Kennung bei offener Schublade: der alte Inhalt wird zurückgegeben,
##     der neue kommt hinein (kein Zu-und-wieder-Auf).
##   - GLEICHE Kennung bei offener Schublade = UMSCHALTEN: sie schließt (content wird dann ignoriert).
## close(): Inhalt zurückgeben, Feld ausblenden (UiMotion.disappear). Esc schließt ebenfalls (und verbraucht Esc, damit das
## Spielmenü nicht zugleich aufgeht; ist das Spielmenü offen, gehört Esc ihm). Signal closed(id) nach dem Schließen.
## Inhalt wandert UNVERÄNDERT hinein: content wird aus seinem Elternknoten genommen und in die Schublade gelegt (Lage, Anker und
## Größenflags werden vorher gemerkt). Beim Schließen (oder Ersetzen) bekommt er alles zurück und geht an derselben
## Stelle (Index) in den alten Elternknoten zurück, falls dieser noch im Baum ist; sonst bleibt er frei (ohne Elternknoten)
## und wird NICHT freigegeben: der Aufrufer behält ihn (Signal content_released(id, content) kommt kurz vor closed).
## Das Fenster, das 5b hineinlegt, muss also nicht umgebaut werden.

const STYLE: GDScript = preload("res://scripts/ui/shell/ui_shell_style.gd")

signal closed(id: String)
signal content_released(id: String, content: Control)

## false = Feld liegt links (neben der Leiste), true = rechts.
var dock_right: bool = false

var _panel: PanelContainer
var _title_label: Label
var _close_button: Button
var _holder: VBoxContainer
var _id: String = ""
var _content: Control = null
var _origin_parent: Node = null
var _origin_index: int = -1
var _origin_layout: Dictionary = {}
var _width: int = 0


func _init() -> void:
	name = "UiShellDrawer"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel = PanelContainer.new()
	_panel.name = "Feld"
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.visible = false
	_panel.add_theme_stylebox_override("panel", STYLE.box(UiTokens.SURFACE_1, UiTokens.LINE, 1, Vector4(UiTokens.SPACE_12, UiTokens.SPACE_12, UiTokens.SPACE_12, UiTokens.SPACE_12)))
	add_child(_panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", UiTokens.SPACE_12)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(column)
	var head := HBoxContainer.new()
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(head)
	_title_label = STYLE.label("", UiTokens.FONT_20, UiTokens.TEXT, true)
	_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_title_label.clip_text = true
	head.add_child(_title_label)
	_close_button = Button.new()
	_close_button.name = "Schliessen"
	_close_button.text = "Schließen"
	_close_button.custom_minimum_size = Vector2(0, UiTokens.H_NORMAL)
	STYLE.style_button(_close_button)
	_close_button.pressed.connect(close)
	head.add_child(_close_button)
	_holder = VBoxContainer.new()
	_holder.name = "Inhalt"
	_holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(_holder)


func is_open() -> bool:
	return not _id.is_empty()


func current_id() -> String:
	return _id


## Das Feld selbst (nur für Prüfer und Anordnung): der einzige Teil, der Klicks nimmt.
func panel() -> PanelContainer:
	return _panel


func open(id: String, content: Control, width: int, title: String = "") -> void:
	if id.is_empty() or content == null:
		return
	if id == _id:
		close()
		return
	var was_open: bool = is_open()
	if was_open:
		_release_content()
	_id = id
	_width = width
	_title_label.text = title
	_take_content(content)
	_apply_geometry()
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	if not was_open:
		var slide: float = float(UiTokens.SPACE_24)
		UiMotion.appear(_panel, Vector2(slide if dock_right else -slide, 0.0))
		_geometry_after_motion()
	else:
		_panel.visible = true


func close() -> void:
	if not is_open():
		return
	var old_id: String = _id
	var released: Control = _content
	_release_content()
	_id = ""
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var slide: float = float(UiTokens.SPACE_24)
	UiMotion.disappear(_panel, Vector2(slide if dock_right else -slide, 0.0))
	_geometry_after_motion()
	if released != null:
		content_released.emit(old_id, released)
	closed.emit(old_id)


## Esc schließt die Schublade. Bewusst in _input (nicht _unhandled_input): das Spielmenü (Autoload GlobalEscapeMenu) fängt Esc
## selbst schon in _input ab; weil die Schublade später im Baum liegt, kommt sie vorher dran und verbraucht Esc. Ist das
## Spielmenü gerade offen, bleibt Esc für dieses.
func _input(event: InputEvent) -> void:
	if not is_open() or not is_visible_in_tree():
		return
	if event is InputEventKey:
		var key := event as InputEventKey
		if key.pressed and not key.echo and key.keycode == KEY_ESCAPE:
			var menu: Node = get_tree().root.get_node_or_null("GlobalEscapeMenu")
			if menu != null and menu.has_method("is_overlay_open") and bool(menu.call("is_overlay_open")):
				return
			close()
			get_viewport().set_input_as_handled()


## Feld verankern: volle Höhe, links oder rechts, feste Breite. Unabhängig von Bewegungen, folgt Größenänderungen selbst.
func _apply_geometry() -> void:
	_panel.anchor_top = 0.0
	_panel.anchor_bottom = 1.0
	_panel.offset_top = 0.0
	_panel.offset_bottom = 0.0
	if dock_right:
		_panel.anchor_left = 1.0
		_panel.anchor_right = 1.0
		_panel.offset_left = -float(_width)
		_panel.offset_right = 0.0
	else:
		_panel.anchor_left = 0.0
		_panel.anchor_right = 0.0
		_panel.offset_left = 0.0
		_panel.offset_right = float(_width)


## UiMotion rechnet mit der Lage beim Aufruf; nach der Bewegung stellen wir die Verankerung sicher wieder her.
func _geometry_after_motion() -> void:
	var tween: Tween = UiMotion.tween_of(_panel)
	if tween != null and tween.is_valid():
		tween.finished.connect(func() -> void:
			if is_open():
				_apply_geometry())


func _take_content(content: Control) -> void:
	_content = content
	_origin_parent = content.get_parent()
	_origin_index = content.get_index() if _origin_parent != null else -1
	_origin_layout = {
		"anchor_left": content.anchor_left, "anchor_top": content.anchor_top, "anchor_right": content.anchor_right, "anchor_bottom": content.anchor_bottom,
		"offset_left": content.offset_left, "offset_top": content.offset_top, "offset_right": content.offset_right, "offset_bottom": content.offset_bottom,
		"size_flags_horizontal": content.size_flags_horizontal, "size_flags_vertical": content.size_flags_vertical,
	}
	if _origin_parent != null:
		_origin_parent.remove_child(content)
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_holder.add_child(content)


func _release_content() -> void:
	var content: Control = _content
	_content = null
	if content == null or not is_instance_valid(content):
		return
	_holder.remove_child(content)
	for key: String in _origin_layout.keys():
		content.set(key, _origin_layout[key])
	if _origin_parent != null and is_instance_valid(_origin_parent) and _origin_parent.is_inside_tree():
		_origin_parent.add_child(content)
		_origin_parent.move_child(content, mini(_origin_index, _origin_parent.get_child_count() - 1))
	_origin_parent = null
	_origin_index = -1
	_origin_layout = {}

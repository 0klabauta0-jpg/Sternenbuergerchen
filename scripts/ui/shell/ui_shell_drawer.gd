class_name UiShellDrawer
extends Control
## Fenster über dem Spielfeld (Paket O5a, erweitert in O5a-2): Streifen ODER schwebendes Gerät. Immer nur eines offen,
## egal von welcher Art.
##
## Benutzung: Der Wurzelknoten wird als Überlagerung über die Fläche rechts neben der Leiste und unter der Kopfzeile gelegt
## (Vollbild-Anker, so setzt er sich selbst). Der Wurzelknoten und alles außerhalb der Fenster sind mouse_filter IGNORE:
## ein Klick daneben kommt beim Spielfeld darunter an. Nur die Fläche des offenen Fensters nimmt Klicks (STOP).
##
## open(id, content, width, title := "")            Streifen: volle Höhe, links (oder rechts), feste Breite.
## open_floating(id, content, width, title := "")   Schwebendes Gerät (Smart Mobile): Gehäuse DEVICE_BEZEL, Ecke RADIUS_DEVICE, Rand 10,
##                                                  Bildschirm SURFACE_1 mit Ecke RADIUS_DEVICE_SCREEN und Innenabstand 12, Schatten 0/6/20.
##                                                  Lage: float_origin (Standard 16 / 16, vom Feld dieser Überlagerung aus), Höhe nach Inhalt.
## Neue Kennung: Fenster öffnet (UiMotion.appear). Andere Kennung bei offenem Fenster (auch anderer Art): der alte Inhalt wird
## zurückgegeben, der neue kommt hinein. GLEICHE Kennung bei offenem Fenster = UMSCHALTEN: es schließt.
## set_bottom_inset(px): der Streifen endet px über dem unteren Rand (Band sichtbar: Bandhöhe). Das schwebende Gerät bleibt davon unberührt.
## close(): Inhalt zurückgeben, Fenster ausblenden (UiMotion.disappear). Esc schließt ebenfalls (und verbraucht Esc, damit das
## Spielmenü nicht zugleich aufgeht; ist das Spielmenü offen, gehört Esc ihm). Signal closed(id) nach dem Schließen.
## Inhalt wandert UNVERÄNDERT hinein: content wird aus seinem Elternknoten genommen und ins Fenster gelegt (Lage, Anker und
## Größenflags werden vorher gemerkt). Beim Schließen (oder Ersetzen) bekommt er alles zurück und geht an derselben
## Stelle (Index) in den alten Elternknoten zurück, falls dieser noch im Baum ist; sonst bleibt er frei (ohne Elternknoten)
## und wird NICHT freigegeben: der Aufrufer behält ihn (Signal content_released(id, content) kommt kurz vor closed).

const STYLE: GDScript = preload("res://scripts/ui/shell/ui_shell_style.gd")

signal closed(id: String)
signal content_released(id: String, content: Control)

const KIND_NONE: String = ""
const KIND_STRIP: String = "strip"
const KIND_FLOATING: String = "floating"
const DEVICE_PAD_SIDE: int = 10
const DEVICE_PAD_BOTTOM: int = 14
const DEVICE_CLOSE: int = UiTokens.H_COMPACT
## UI-Baukasten (UI_BAUKASTEN_2026_12_06): Streifenfenster mit diesen Kennungen tragen die Panzerplatte.
## Paket 1: alle Streifenfenster der Basis (Werkstatt, Bauen, RRR-Service, Flugdeck, Datenterminal, Aufbau & Einkauf,
## Nachtrag Leute & Material "people"); Sternkarte/Polisa in Paket 2.
## Innenabstaende und Groessen bleiben gleich (UiKit uebernimmt die Content-Margins).
const KIT_WINDOW_IDS: PackedStringArray = ["workshop", "build", "service", "mission", "data", "shop", "people", "help", "fuel"]
## Lämpchen im Kopf der Kit-Fenster: Geraet an (gruen), Bereitschaft (ocker), dritte Leuchte aus. Reine Anzeige, kein Spielzustand.
const KIT_LAMPS: Array = ["gruen", "ocker", "aus"]

## false = Streifen liegt links (neben der Leiste), true = rechts.
var dock_right: bool = false
## Lage des schwebenden Geräts (links oben) vom Feld dieser Überlagerung aus.
var float_origin: Vector2 = Vector2(UiTokens.SPACE_16, UiTokens.SPACE_16)
## Esc zuerst anderswo verbrauchen (z. B. ein Fenster über dem Streifen schließen): liefert true, dann bleibt der Streifen offen.
var escape_override: Callable = Callable()

var _panel: PanelContainer
var _title_label: Label
var _close_button: Button
var _holder: VBoxContainer
var _device: PanelContainer
var _device_title: Label
var _device_close: Button
var _device_holder: VBoxContainer
var _id: String = ""
var _kind: String = KIND_NONE
var _content: Control = null
var _origin_parent: Node = null
var _origin_index: int = -1
var _origin_layout: Dictionary = {}
var _width: int = 0
var _bottom_inset: int = 0


func _init() -> void:
	name = "UiShellDrawer"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_strip()
	_build_device()


func _build_strip() -> void:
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


func _build_device() -> void:
	_device = PanelContainer.new()
	_device.name = "Geraet"
	_device.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_device.visible = false
	_device.add_theme_stylebox_override("panel", STYLE.shadow_box(UiTokens.DEVICE_BEZEL, UiTokens.DEVICE_BEZEL, 0,
		Vector4(DEVICE_PAD_SIDE, DEVICE_PAD_SIDE, DEVICE_PAD_SIDE, DEVICE_PAD_BOTTOM), UiTokens.RADIUS_DEVICE, 20, 6, 0.45))
	add_child(_device)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", UiTokens.SPACE_8)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_device.add_child(column)
	var head := HBoxContainer.new()
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(head)
	var head_margin := MarginContainer.new()
	head_margin.add_theme_constant_override("margin_left", UiTokens.SPACE_8)
	head_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(head_margin)
	_device_title = STYLE.label("", UiTokens.FONT_16, UiTokens.TEXT_MUTED, true)
	_device_title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_device_title.clip_text = true
	head_margin.add_child(_device_title)
	_device_close = STYLE.icon_button("schliessen", Vector2(DEVICE_CLOSE, DEVICE_CLOSE), 16, UiTokens.TEXT)
	_device_close.name = "Schliessen"
	_device_close.tooltip_text = "Schließen"
	_device_close.pressed.connect(close)
	head.add_child(_device_close)
	var screen := PanelContainer.new()
	screen.name = "Bildschirm"
	screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.add_theme_stylebox_override("panel", STYLE.box(UiTokens.SURFACE_1, UiTokens.SURFACE_1, 0,
		Vector4(UiTokens.SPACE_12, UiTokens.SPACE_12, UiTokens.SPACE_12, UiTokens.SPACE_12), UiTokens.RADIUS_DEVICE_SCREEN))
	column.add_child(screen)
	_device_holder = VBoxContainer.new()
	_device_holder.name = "Inhalt"
	_device_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.add_child(_device_holder)


func is_open() -> bool:
	return not _id.is_empty()


func current_id() -> String:
	return _id


## "strip", "floating" oder "" (zu).
func current_kind() -> String:
	return _kind


## Das Streifenfeld (nur für Prüfer und Anordnung): nimmt Klicks nur, solange ein Streifen offen ist.
func panel() -> PanelContainer:
	return _panel


## Das Gehäuse des schwebenden Geräts (nur für Prüfer und Anordnung).
func device_panel() -> PanelContainer:
	return _device


## Das Feld, das gerade offen ist (null, wenn zu).
func active_panel() -> PanelContainer:
	if _kind == KIND_STRIP:
		return _panel
	if _kind == KIND_FLOATING:
		return _device
	return null


func bottom_inset() -> int:
	return _bottom_inset


## Der Streifen endet px über dem unteren Rand (Band sichtbar: Bandhöhe, sonst 0).
func set_bottom_inset(px: int) -> void:
	_bottom_inset = maxi(px, 0)
	if _kind == KIND_STRIP:
		_apply_geometry()


## Breite des offenen Fensters ändern (z. B. nach einer Größenänderung des Bildes), ohne es neu zu öffnen.
func set_width(width: int) -> void:
	if width <= 0 or width == _width:
		return
	_width = width
	if is_open():
		_apply_geometry()


func current_width() -> int:
	return _width


## Der Inhalt des offenen Fensters (null, wenn zu).
func current_content() -> Control:
	return _content


func open(id: String, content: Control, width: int, title: String = "") -> void:
	_open(KIND_STRIP, id, content, width, title)


func open_floating(id: String, content: Control, width: int, title: String = "") -> void:
	_open(KIND_FLOATING, id, content, width, title)


func close() -> void:
	if not is_open():
		return
	var old_id: String = _id
	var old_panel: PanelContainer = active_panel()
	var released: Control = _content
	_release_content()
	# Geschlossenes Fenster: kein Nachkleiden mehr (der Verteiler an node_added faellt mit dem letzten Root weg).
	UiKit.unwatch(_panel)
	_id = ""
	_kind = KIND_NONE
	old_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiMotion.disappear(old_panel, _slide(old_panel))
	_geometry_after_motion(old_panel)
	if released != null:
		content_released.emit(old_id, released)
	closed.emit(old_id)


func _open(kind: String, id: String, content: Control, width: int, title: String) -> void:
	if id.is_empty() or content == null:
		return
	if id == _id:
		close()
		return
	var was_open: bool = is_open()
	var old_panel: PanelContainer = active_panel()
	if was_open:
		_release_content()
	_id = id
	_kind = kind
	_width = width
	_title_label.text = title
	_device_title.text = title
	_take_content(content)
	_apply_kit()
	var panel: PanelContainer = active_panel()
	_apply_geometry()
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	if was_open and old_panel == panel:
		panel.visible = true
		return
	if was_open and old_panel != null:
		# Andere Art Fenster: das alte verschwindet, das neue erscheint.
		old_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		UiMotion.disappear(old_panel, _slide(old_panel))
		_geometry_after_motion(old_panel)
	UiMotion.appear(panel, _slide(panel))
	_geometry_after_motion(panel)


## Weg der Bewegung: Streifen 24 seitlich, Gerät 12 von unten (wie das Band).
func _slide(panel: PanelContainer) -> Vector2:
	if panel == _device:
		return Vector2(0.0, float(UiTokens.SPACE_12))
	var slide: float = float(UiTokens.SPACE_24)
	return Vector2(slide if dock_right else -slide, 0.0)


## Esc schließt das Fenster. Bewusst in _input (nicht _unhandled_input): das Spielmenü (Autoload GlobalEscapeMenu) fängt Esc
## selbst schon in _input ab; weil die Überlagerung später im Baum liegt, kommt sie vorher dran und verbraucht Esc. Ist das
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
			if escape_override.is_valid() and bool(escape_override.call()):
				get_viewport().set_input_as_handled()
				return
			close()
			get_viewport().set_input_as_handled()


## Streifen: volle Höhe (abzüglich bottom_inset), links oder rechts, feste Breite. Gerät: fester Ursprung, feste Breite, Höhe nach Inhalt.
## Unabhängig von Bewegungen, folgt Größenänderungen selbst.
func _apply_geometry() -> void:
	if _kind == KIND_FLOATING:
		_device.anchor_left = 0.0
		_device.anchor_right = 0.0
		_device.anchor_top = 0.0
		_device.anchor_bottom = 0.0
		_device.offset_left = float_origin.x
		_device.offset_right = float_origin.x + float(_width)
		_device.offset_top = float_origin.y
		_device.offset_bottom = float_origin.y
		_device.grow_vertical = Control.GROW_DIRECTION_END
		return
	_panel.anchor_top = 0.0
	_panel.anchor_bottom = 1.0
	_panel.offset_top = 0.0
	_panel.offset_bottom = -float(_bottom_inset)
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
func _geometry_after_motion(panel: PanelContainer) -> void:
	var tween: Tween = UiMotion.tween_of(panel)
	if tween != null and tween.is_valid():
		tween.finished.connect(func() -> void:
			if is_open() and active_panel() == panel:
				_apply_geometry())


func _current_holder() -> VBoxContainer:
	return _device_holder if _kind == KIND_FLOATING else _holder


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
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL if _kind != KIND_FLOATING else Control.SIZE_FILL
	_current_holder().add_child(content)


## Kit an- oder ablegen: nur Streifenfenster mit Kit-Kennung. Einmal beim Oeffnen, nicht pro Frame.
func _apply_kit() -> void:
	var on: bool = _kind == KIND_STRIP and KIT_WINDOW_IDS.has(_id)
	_panel.set_meta(UiKit.META_ROLE, "window")
	_title_label.set_meta(UiKit.META_ROLE, "title")
	UiKit.apply(_panel, on)
	var head: HBoxContainer = _close_button.get_parent() as HBoxContainer
	if on:
		UiKit.add_lamps(head, _close_button, KIT_LAMPS)
		# Vom Besitzer neu gebaute Inhaltsknoten (Karten, Zeilen, Raster) gleich im Kit zeigen, nicht erst beim naechsten Oeffnen.
		if is_visible_in_tree():
			UiKit.watch(_panel)
	else:
		UiKit.remove_lamps(head)
		UiKit.unwatch(_panel)


## Verborgen (Bildschirm gewechselt, Einsatz startet) oder aus dem Baum: kein Nachkleiden; wieder sichtbar und offen: wieder an.
func _notification(what: int) -> void:
	if what == NOTIFICATION_EXIT_TREE:
		UiKit.unwatch(_panel)
	elif what == NOTIFICATION_VISIBILITY_CHANGED and _panel != null:
		if is_visible_in_tree() and _kind == KIND_STRIP and KIT_WINDOW_IDS.has(_id):
			UiKit.watch(_panel)
		else:
			UiKit.unwatch(_panel)


func _release_content() -> void:
	var content: Control = _content
	_content = null
	if content == null or not is_instance_valid(content):
		return
	# Inhalt geht ohne Kit zurueck (er kann anderswo im Bestandsstil gezeigt werden).
	UiKit.apply(content, false)
	if content.get_parent() != null:
		content.get_parent().remove_child(content)
	for key: String in _origin_layout.keys():
		content.set(key, _origin_layout[key])
	if _origin_parent != null and is_instance_valid(_origin_parent) and _origin_parent.is_inside_tree():
		_origin_parent.add_child(content)
		_origin_parent.move_child(content, mini(_origin_index, _origin_parent.get_child_count() - 1))
	_origin_parent = null
	_origin_index = -1
	_origin_layout = {}

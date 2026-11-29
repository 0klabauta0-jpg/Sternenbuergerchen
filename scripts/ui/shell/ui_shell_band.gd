class_name UiShellBand
extends PanelContainer
## Band unten (Paket O5a): zeigt die aktuelle Auswahl. Nur sichtbar, wenn etwas gewählt ist; ohne Auswahl unsichtbar und
## klickdurchlässig (mouse_filter IGNORE).
##
## show_selection(title, content): zeigt Titel und Inhalt (alter Inhalt wird zuvor entfernt). Das Band übernimmt den Inhalt;
## clear_selection(free_content := true) nimmt ihn heraus und gibt ihn frei (false = nur herausnehmen, der Aufrufer behält ihn).
## Lage und Breite bestimmt der Aufrufer (z. B. unten verankert); das Band wächst mit dem Inhalt in der Höhe.

const STYLE: GDScript = preload("res://scripts/ui/shell/ui_shell_style.gd")

var _title_label: Label
var _holder: VBoxContainer
var _content: Control = null
var _selected: bool = false


func _init() -> void:
	name = "UiShellBand"
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_stylebox_override("panel", STYLE.box(UiTokens.SURFACE_1, UiTokens.LINE, 1, Vector4(UiTokens.SPACE_16, UiTokens.SPACE_12, UiTokens.SPACE_16, UiTokens.SPACE_12)))
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", UiTokens.SPACE_8)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(column)
	_title_label = STYLE.label("", UiTokens.FONT_20, UiTokens.TEXT, true)
	_title_label.clip_text = true
	column.add_child(_title_label)
	_holder = VBoxContainer.new()
	_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(_holder)


func has_selection() -> bool:
	return _selected


func title_text() -> String:
	return _title_label.text


func content() -> Control:
	return _content


func show_selection(title: String, content_node: Control) -> void:
	if content_node != _content:
		_remove_content(true)
	_title_label.text = title
	_content = content_node
	if content_node != null and content_node.get_parent() != _holder:
		if content_node.get_parent() != null:
			content_node.get_parent().remove_child(content_node)
		_holder.add_child(content_node)
	var was_selected: bool = _selected
	_selected = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	if not was_selected:
		UiMotion.appear(self, Vector2(0.0, float(UiTokens.SPACE_12)))
	else:
		visible = true


func clear_selection(free_content: bool = true) -> void:
	_remove_content(free_content)
	if not _selected:
		return
	_selected = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiMotion.disappear(self, Vector2(0.0, float(UiTokens.SPACE_12)))


func _remove_content(free_content: bool) -> void:
	var old: Control = _content
	_content = null
	if old == null or not is_instance_valid(old):
		return
	if old.get_parent() == _holder:
		_holder.remove_child(old)
	if free_content:
		old.queue_free()

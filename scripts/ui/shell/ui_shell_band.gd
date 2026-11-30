class_name UiShellBand
extends PanelContainer
## Band unten (Paket O5a, an Entwurf E1 angepasst in O5a-2): zeigt die aktuelle Auswahl. Höhe 120, Grund INK, kein Rand.
## Links ein Raster aus Befehlskacheln (5 Spalten, 64 x 52, Abstand 4), dann eine Trennlinie 1 x 88 in SURFACE_2,
## dann die Detailkarte (frei befüllt, z. B. Porträt 96 x 96 mit Name und Zeilen).
## Nur sichtbar, wenn etwas gewählt ist; ohne Auswahl unsichtbar und klickdurchlässig (mouse_filter IGNORE).
##
## Lage und Breite bestimmt der Aufrufer: unten verankert, von der rechten Kante der Leiste bis zum rechten Bildrand
## (Anker links 0 / rechts 1 in der Fläche neben der Leiste). Die Höhe ist fest 120.
##
## set_commands(commands)    Einträge {id, label, icon, enabled}; icon = Kennung für UiShellIcons (oder Texture2D); enabled fehlt = true.
##                           Eine gesperrte Kachel bleibt stehen (Rand SURFACE_2, Schrift TEXT_DISABLED) und feuert nicht.
## Signal command_pressed(id)
## set_detail(content, free_old := true)   Detailkarte setzen (alter Inhalt wird entfernt und freigegeben).
## show_selection(title, content)          = set_detail(content) und Band zeigen (UiMotion.appear von unten, T_150). title steht nur in title_text().
## clear_selection(free_content := true)   Detailkarte herausnehmen (false = der Aufrufer behält sie) und Band ausblenden.

const STYLE: GDScript = preload("res://scripts/ui/shell/ui_shell_style.gd")
const ICONS: GDScript = preload("res://scripts/ui/shell/ui_shell_icons.gd")

signal command_pressed(id: String)

const HEIGHT: int = 120
const COLUMNS: int = 5
const TILE_SIZE: Vector2 = Vector2(64, 52)
const TILE_GAP: int = UiTokens.SPACE_4
const TILE_ICON: int = 20
const DIVIDER_HEIGHT: int = 88
const GROUP_GAP: int = 20
const PAD_LEFT: int = UiTokens.SPACE_8
const PAD_RIGHT: int = UiTokens.SPACE_16

var _title: String = ""
var _grid: GridContainer
var _detail_holder: Control
var _content: Control = null
var _selected: bool = false
var _commands: Dictionary = {}
var _command_order: Array[String] = []
var _enabled: Dictionary = {}


func _init() -> void:
	name = "UiShellBand"
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(0, HEIGHT)
	add_theme_stylebox_override("panel", STYLE.box(UiTokens.INK, UiTokens.INK, 0, Vector4(PAD_LEFT, 0, PAD_RIGHT, 0)))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", GROUP_GAP)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(row)
	_grid = GridContainer.new()
	_grid.name = "Befehle"
	_grid.columns = COLUMNS
	_grid.add_theme_constant_override("h_separation", TILE_GAP)
	_grid.add_theme_constant_override("v_separation", TILE_GAP)
	_grid.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_grid)
	var divider := ColorRect.new()
	divider.name = "Trennlinie"
	divider.color = UiTokens.SURFACE_2
	divider.custom_minimum_size = Vector2(1, DIVIDER_HEIGHT)
	divider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(divider)
	_detail_holder = Control.new()
	_detail_holder.name = "Detailkarte"
	_detail_holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail_holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_detail_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_detail_holder)


func has_selection() -> bool:
	return _selected


func title_text() -> String:
	return _title


func content() -> Control:
	return _content


## Kacheln neu aufbauen. Reihenfolge = Platz im Raster (von links nach rechts, dann nächste Reihe).
func set_commands(commands: Array) -> void:
	STYLE.clear_children(_grid)
	_commands.clear()
	_command_order.clear()
	_enabled.clear()
	for entry: Variant in commands:
		if not (entry is Dictionary):
			continue
		var data: Dictionary = entry
		var id: String = String(data.get("id", ""))
		if id.is_empty() or _commands.has(id):
			continue
		var enabled: bool = bool(data.get("enabled", true))
		var tile: Button = _make_tile(id, String(data.get("label", id)), data.get("icon", ""), enabled)
		_grid.add_child(tile)
		_commands[id] = tile
		_command_order.append(id)
		_enabled[id] = enabled


func command_ids() -> Array[String]:
	return _command_order.duplicate()


func command_tile(id: String) -> Button:
	return _commands.get(id, null) as Button


func command_enabled(id: String) -> bool:
	return bool(_enabled.get(id, false))


## Sperrt oder gibt eine Kachel frei, ohne das Raster neu zu bauen (die Kachel behält Platz und Knoten).
func set_command_enabled(id: String, enabled: bool) -> void:
	var tile: Button = _commands.get(id, null) as Button
	if tile == null or (bool(_enabled.get(id, false)) == enabled and tile.disabled == not enabled):
		return
	_enabled[id] = enabled
	tile.disabled = not enabled
	tile.add_theme_stylebox_override("disabled", STYLE.box(UiTokens.SURFACE_1, UiTokens.SURFACE_2, 1, Vector4.ZERO))
	var color: Color = UiTokens.TEXT if enabled else UiTokens.TEXT_DISABLED
	var column: Node = tile.get_node_or_null("Inhalt")
	if column != null:
		var icon_rect := column.get_node_or_null("Icon") as TextureRect
		if icon_rect != null:
			icon_rect.modulate = color
		var word := column.get_node_or_null("Wort") as Label
		if word != null:
			word.add_theme_color_override("font_color", color)


func _make_tile(id: String, label: String, icon: Variant, enabled: bool) -> Button:
	var tile := Button.new()
	tile.name = "Kachel_" + id
	tile.custom_minimum_size = TILE_SIZE
	tile.disabled = not enabled
	tile.tooltip_text = label
	STYLE.style_button(tile, UiTokens.SURFACE_1, UiTokens.LINE, Vector4.ZERO)
	if not enabled:
		tile.add_theme_stylebox_override("disabled", STYLE.box(UiTokens.SURFACE_1, UiTokens.SURFACE_2, 1, Vector4.ZERO))
	var column := VBoxContainer.new()
	column.name = "Inhalt"
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 2)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tile.add_child(column)
	var color: Color = UiTokens.TEXT if enabled else UiTokens.TEXT_DISABLED
	var icon_rect := TextureRect.new()
	icon_rect.name = "Icon"
	icon_rect.texture = icon as Texture2D if icon is Texture2D else ICONS.get_icon(String(icon))
	icon_rect.custom_minimum_size = Vector2(TILE_ICON, TILE_ICON)
	icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon_rect.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	icon_rect.modulate = color
	icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(icon_rect)
	var word: Label = STYLE.label(label, UiTokens.FONT_14, color, true)
	word.name = "Wort"
	word.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	word.clip_text = true
	column.add_child(word)
	tile.pressed.connect(func() -> void: _on_tile_pressed(id, tile))
	return tile


func _on_tile_pressed(id: String, tile: Button) -> void:
	if not bool(_enabled.get(id, false)):
		return
	UiMotion.press(tile)
	UiSound.play(UiSound.KLICK, self)
	command_pressed.emit(id)


## Detailkarte setzen. Das Band übernimmt den Inhalt (er füllt die Fläche neben der Trennlinie).
func set_detail(content_node: Control, free_old: bool = true) -> void:
	if content_node != _content:
		_remove_content(free_old)
	_content = content_node
	if content_node == null:
		return
	if content_node.get_parent() != _detail_holder:
		if content_node.get_parent() != null:
			content_node.get_parent().remove_child(content_node)
		_detail_holder.add_child(content_node)
	content_node.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func show_selection(title: String, content_node: Control) -> void:
	_title = title
	set_detail(content_node)
	var was_selected: bool = _selected
	_selected = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	if not was_selected:
		var saved: Array[float] = _layout_offsets()
		UiMotion.appear(self, Vector2(0.0, float(HEIGHT)), UiTokens.T_150)
		_restore_after_motion(saved)
	else:
		visible = true


func clear_selection(free_content: bool = true) -> void:
	_remove_content(free_content)
	_title = ""
	if not _selected:
		return
	_selected = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var saved: Array[float] = _layout_offsets()
	UiMotion.disappear(self, Vector2(0.0, float(HEIGHT)), UiTokens.T_150)
	_restore_after_motion(saved)


func _layout_offsets() -> Array[float]:
	return [offset_left, offset_top, offset_right, offset_bottom]


## UiMotion rechnet mit der Lage beim Aufruf (vor der ersten Anordnung kann sie veraltet sein); nach der Bewegung stehen
## die vom Aufrufer gesetzten Abstände zum Anker sicher wieder so da, wie sie waren.
func _restore_after_motion(saved: Array[float]) -> void:
	var tween: Tween = UiMotion.tween_of(self)
	if tween != null and tween.is_valid():
		tween.finished.connect(func() -> void:
			# In einem Container ordnet der Elternknoten Lage und Groesse: neu ordnen lassen statt alte Werte zurueckschreiben
			# (sonst bliebe die Groesse von vor dem ersten Anordnen stehen, das Band waere zu schmal).
			if get_parent() is Container:
				(get_parent() as Container).queue_sort()
				return
			offset_left = saved[0]
			offset_top = saved[1]
			offset_right = saved[2]
			offset_bottom = saved[3])


func _remove_content(free_content: bool) -> void:
	var old: Control = _content
	_content = null
	if old == null or not is_instance_valid(old):
		return
	if old.get_parent() == _detail_holder:
		_detail_holder.remove_child(old)
	if free_content:
		old.queue_free()

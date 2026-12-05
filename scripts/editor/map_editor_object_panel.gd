extends RefCounted
## Eigenschaftsfeld rechts im Karten-Editor (E3 S10).
## Zeigt das gewaehlte Feld/Objekt: Hinweis, Drehung, Hoehe, Gebaeude-Aktionen, die Felder aus editor_object_properties.gd
## (SchemaFields) und eingeklappt die Kachel-Details. Drehung und Hoehe behandelt der Editor selbst.
## Markereigenschaften bleiben im Fenster Marker (F7): hier steht nur ein Hinweis mit Knopf.

const PROPS_SCRIPT: GDScript = preload("res://scripts/editor/editor_object_properties.gd")
const BAUTEIL_INFO: GDScript = preload("res://scripts/editor/editor_bauteil_info.gd")
const UI_LOCK: GDScript = preload("res://scripts/ui/ui_lock.gd")
const TACTICAL_UI_THEME: GDScript = preload("res://scripts/ui/tactical_ui_theme.gd")
const VBOX_PATH: String = "UI/ObjectPanel/Scroll/VBox"
const SUPPORTED_KINDS: PackedStringArray = ["enum", "int", "float", "text", "bool"]
const ORDER: Array = [
	"TitleLabel", "ObjectHint", "TileLabel", "TypeLabel", "MarkerHintRow", "ObjectRotationRow", "HeightRow",
	"ExplicitRampControls", "BuildingActions", "BauteilInfo", "SchemaFields", "ExtraSection", "DetailsToggle", "DetailsBox",
]

var _host: Node = null
var _provider = PROPS_SCRIPT
var _vbox: VBoxContainer = null
var _hint_label: Label = null
var _marker_row: HBoxContainer = null
var _schema_box: VBoxContainer = null
var _extra_box: VBoxContainer = null
var _info_box: VBoxContainer = null
var _info_signature: String = ""
var _details_toggle: Button = null
var _details_box: VBoxContainer = null
var _refreshing: bool = false
var _schema_signature: String = ""
var _unsupported_kinds: PackedStringArray = PackedStringArray()


func setup(host: Node) -> void:
	_host = host


func set_provider(provider) -> void:
	_provider = provider if provider != null else PROPS_SCRIPT
	_schema_signature = ""
	refresh()


func get_provider():
	return _provider


## E2-Verdrahtung: Platz unter den Schema-Feldern fuer ein eigenes Steuerelement.
func set_extra_section(control: Control) -> void:
	ensure_controls()
	if _extra_box == null:
		return
	for child in _extra_box.get_children():
		_extra_box.remove_child(child)
	if control != null:
		if control.get_parent() != null:
			control.get_parent().remove_child(control)
		_extra_box.add_child(control)
	_extra_box.visible = control != null


func get_schema_row_count() -> int:
	return _schema_box.get_child_count() if _schema_box != null else 0


func get_unsupported_kinds() -> PackedStringArray:
	return _unsupported_kinds


func ensure_controls() -> void:
	if _vbox != null or _host == null:
		return
	_vbox = _host.get_node_or_null(VBOX_PATH) as VBoxContainer
	if _vbox == null:
		return
	var title := _vbox.get_node_or_null("TitleLabel") as Label
	if title != null:
		title.text = "Eigenschaften"
		TACTICAL_UI_THEME.style_section_heading(title, 18)
	var scroll := _vbox.get_parent() as ScrollContainer
	if scroll != null:
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hint_label = Label.new()
	_hint_label.name = "ObjectHint"
	_hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint_label.text = "Nichts gewählt – Werkzeug Auswählen (2) und auf die Karte klicken."
	_vbox.add_child(_hint_label)
	_marker_row = HBoxContainer.new()
	_marker_row.name = "MarkerHintRow"
	_marker_row.add_theme_constant_override("separation", 6)
	var marker_label := Label.new()
	marker_label.name = "MarkerHintLabel"
	marker_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	marker_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_marker_row.add_child(marker_label)
	var marker_button := Button.new()
	marker_button.name = "MarkerEditButton"
	marker_button.text = "Im Fenster Marker bearbeiten"
	marker_button.pressed.connect(_on_marker_edit_pressed)
	_marker_row.add_child(marker_button)
	_vbox.add_child(_marker_row)
	_schema_box = VBoxContainer.new()
	_schema_box.name = "SchemaFields"
	_schema_box.add_theme_constant_override("separation", 6)
	_vbox.add_child(_schema_box)
	_info_box = VBoxContainer.new()
	_info_box.name = "BauteilInfo"
	_info_box.add_theme_constant_override("separation", 2)
	_info_box.visible = false
	_vbox.add_child(_info_box)
	_extra_box = VBoxContainer.new()
	_extra_box.name = "ExtraSection"
	_extra_box.visible = false
	_vbox.add_child(_extra_box)
	_details_toggle = Button.new()
	_details_toggle.name = "DetailsToggle"
	_details_toggle.toggle_mode = true
	_details_toggle.focus_mode = Control.FOCUS_NONE
	_details_toggle.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_details_toggle.toggled.connect(_on_details_toggled)
	_vbox.add_child(_details_toggle)
	_details_box = _vbox.get_node_or_null("DetailsBox") as VBoxContainer
	_update_details_toggle()
	_arrange()


func _arrange() -> void:
	if _vbox == null:
		return
	var index: int = 0
	for node_name in ORDER:
		var node := _vbox.get_node_or_null(String(node_name))
		if node != null:
			_vbox.move_child(node, index)
			index += 1


func _on_details_toggled(pressed: bool) -> void:
	if _details_box != null:
		_details_box.visible = pressed
	_update_details_toggle()


func _update_details_toggle() -> void:
	if _details_toggle == null:
		return
	var opened: bool = _details_box != null and _details_box.visible
	_details_toggle.set_pressed_no_signal(opened)
	_details_toggle.text = "%s Kachel-Details" % ("v" if opened else ">")
	UI_LOCK.set_normal_tip(_details_toggle, "Begehbarkeit, Sicht, Deckung, Kante, Oberfläche und Größe des Feldes.")


func _on_marker_edit_pressed() -> void:
	if _host != null:
		_host.call("open_editor_window", "marker")


func _selected_tile():
	return _host.call("_get_selected_tile") if _host != null else null


func _type_id_for_schema(tile) -> String:
	if tile == null:
		return ""
	var object_type_id: String = String(tile.object_type_id).strip_edges() if tile.object_type_id is String else ""
	if not object_type_id.is_empty():
		return object_type_id
	return String(tile.type_id).strip_edges() if tile.type_id is String else ""


func refresh() -> void:
	ensure_controls()
	if _vbox == null:
		return
	var tile = _selected_tile()
	var selected_marker_id: String = String(_host.get("_selected_marker_id"))
	var marker_selected: bool = not selected_marker_id.is_empty()
	_hint_label.visible = tile == null and not marker_selected
	_marker_row.visible = marker_selected
	if marker_selected:
		(_marker_row.get_node("MarkerHintLabel") as Label).text = "Marker: %s" % String(_host.call("_get_marker_display_label", selected_marker_id))
	_rebuild_schema_rows_if_needed(tile)
	_refresh_schema_values(tile)
	_refresh_info_lines(tile)
	_update_details_toggle()


## E4-Angaben zum gewaehlten Bauteil (Dreiecke, Hoehe, Sperre) aus data/visual/editor_e4_modelle.json. Nur Anzeige.
func _refresh_info_lines(tile) -> void:
	if _info_box == null:
		return
	var type_id: String = String(_host.call("_get_object_info_type_id")) if tile != null and _host != null else ""
	var lines: Array = BAUTEIL_INFO.build_lines(type_id) if not type_id.is_empty() else []
	var signature: String = "%s|%s" % [type_id, str(lines)]
	if signature == _info_signature:
		return
	_info_signature = signature
	for child in _info_box.get_children():
		_info_box.remove_child(child)
		child.queue_free()
	_info_box.visible = not lines.is_empty()
	for index in range(lines.size()):
		var line: Dictionary = Dictionary(lines[index])
		var label := Label.new()
		label.name = "InfoLine_%d" % index
		label.text = String(line.get("text", ""))
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.mouse_filter = Control.MOUSE_FILTER_STOP
		label.tooltip_text = String(line.get("tip", ""))
		if bool(line.get("warn", false)):
			label.add_theme_color_override("font_color", BAUTEIL_INFO.WARN_COLOR)
		_info_box.add_child(label)


func _schema_for_tile(tile) -> Array:
	var type_id: String = _type_id_for_schema(tile)
	if type_id.is_empty() or _provider == null:
		return []
	var schema = _provider.call("get_schema", type_id)
	return Array(schema) if schema is Array else []


func _rebuild_schema_rows_if_needed(tile) -> void:
	var schema: Array = _schema_for_tile(tile)
	var signature: String = "%s|%s" % [_type_id_for_schema(tile), str(schema)]
	if signature == _schema_signature:
		return
	_schema_signature = signature
	for child in _schema_box.get_children():
		_schema_box.remove_child(child)
		child.queue_free()
	_unsupported_kinds = PackedStringArray()
	if tile == null:
		return
	for field_variant in schema:
		if typeof(field_variant) != TYPE_DICTIONARY:
			continue
		_schema_box.add_child(_build_schema_row(Dictionary(field_variant)))


func _build_schema_row(field: Dictionary) -> Control:
	var key: String = String(field.get("key", ""))
	var kind: String = String(field.get("kind", ""))
	var row := HBoxContainer.new()
	row.name = "SchemaRow_%s" % key
	row.add_theme_constant_override("separation", 6)
	var label := Label.new()
	label.name = "SchemaLabel_%s" % key
	label.text = String(field.get("label", key))
	label.custom_minimum_size = Vector2(96.0, 0.0)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.add_child(label)
	row.set_meta("schema_key", key)
	row.set_meta("schema_kind", kind)
	if not SUPPORTED_KINDS.has(kind):
		var unsupported := Label.new()
		unsupported.name = "SchemaInput_%s" % key
		unsupported.text = "wird noch nicht unterstützt"
		unsupported.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(unsupported)
		_unsupported_kinds.append(kind)
		print("MESS: Eigenschaftsfeld: Feldart '%s' (Schlüssel %s) wird noch nicht unterstützt" % [kind, key])
		return row
	var input: Control = null
	match kind:
		"enum":
			var option := OptionButton.new()
			_fill_option_button(option, Array(field.get("options", [])))
			option.item_selected.connect(_on_enum_selected.bind(key, option))
			input = option
		"int", "float":
			var spin := SpinBox.new()
			spin.step = 1.0 if kind == "int" else 0.1
			spin.min_value = float(field.get("min", 0.0))
			spin.max_value = float(field.get("max", 9999.0))
			spin.rounded = kind == "int"
			spin.value_changed.connect(_on_number_changed.bind(key, kind))
			input = spin
		"text":
			var line := LineEdit.new()
			line.text_submitted.connect(_on_text_committed.bind(key, line))
			line.focus_exited.connect(_on_text_focus_lost.bind(key, line))
			input = line
		"bool":
			var check := CheckBox.new()
			check.toggled.connect(_on_bool_toggled.bind(key))
			input = check
	input.name = "SchemaInput_%s" % key
	input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# Das Feld darf nie breiter werden als das Panel: Mindestbreite 0, lange Texte werden abgeschnitten.
	input.custom_minimum_size.x = 0.0
	if input is OptionButton:
		(input as OptionButton).clip_text = true
		(input as OptionButton).fit_to_longest_item = false
	elif input is CheckBox:
		(input as CheckBox).clip_text = true
	elif input is LineEdit:
		(input as LineEdit).expand_to_text_length = false
	row.add_child(input)
	return row


func _fill_option_button(option: OptionButton, options: Array) -> void:
	option.clear()
	for entry_variant in options:
		var entry: Dictionary = Dictionary(entry_variant)
		option.add_item(String(entry.get("label", str(entry.get("value", "")))))
		option.set_item_metadata(option.item_count - 1, entry.get("value"))
	option.set_meta("options_signature", str(options))
	option.fit_to_longest_item = false
	_update_option_tooltip(option)


func _update_option_tooltip(option: OptionButton) -> void:
	option.tooltip_text = option.get_item_text(option.selected) if option.selected >= 0 and option.selected < option.item_count else ""


## Optionen eines Auswahlfeldes zum aktuellen Stand: "options_by" (haengt vom Wert eines anderen Feldes ab)
## und "options_source" = "map_patrol_paths" (Patrouillenwege der Karte, zur Laufzeit gelesen).
func _options_for_field(field: Dictionary, values: Dictionary) -> Array:
	if String(field.get("options_source", "")) == "map_patrol_paths" and _provider != null \
			and (_provider == PROPS_SCRIPT or _provider.has_method("get_patrol_path_options")):
		var runtime_options = _provider.call("get_patrol_path_options")
		if runtime_options is Array:
			return Array(runtime_options)
	var by_field: Variant = field.get("options_by")
	if by_field is Dictionary:
		for depends_on_variant in Dictionary(by_field).keys():
			var table: Dictionary = Dictionary(Dictionary(by_field)[depends_on_variant])
			var current: String = str(values.get(String(depends_on_variant), ""))
			if table.has(current):
				return Array(table[current])
	return Array(field.get("options", []))


## Nacharbeit ED3/5: ein gespeicherter Wert ausserhalb der Liste (z. B. eigenes Taktikprofil einer Gegnergruppe) erscheint als
## eigener Eintrag, statt einen falschen Listeneintrag zu zeigen. Er wird nur geschrieben, wenn der Nutzer etwas anderes waehlt.
func _with_current_value(options: Array, value) -> Array:
	if value == null:
		return options
	for entry_variant in options:
		if str(Dictionary(entry_variant).get("value", "")) == str(value):
			return options
	var result: Array = options.duplicate(true)
	result.append({"value": value, "label": "Keine Vorgabe" if str(value).is_empty() else "Eigener Wert (%s)" % str(value)})
	return result


func _refresh_schema_values(tile) -> void:
	if tile == null or _schema_box == null:
		return
	var values = _provider.call("read_values", tile) if _provider != null else {}
	var values_dict: Dictionary = Dictionary(values) if values is Dictionary else {}
	var schema: Array = _schema_for_tile(tile)
	_refreshing = true
	for field_variant in schema:
		var field: Dictionary = Dictionary(field_variant)
		var key: String = String(field.get("key", ""))
		var row := _schema_box.get_node_or_null("SchemaRow_%s" % key)
		if row == null:
			continue
		var input := row.get_node_or_null("SchemaInput_%s" % key)
		var value = values_dict.get(key, field.get("default"))
		match String(field.get("kind", "")):
			"enum":
				var option := input as OptionButton
				if option != null:
					var wanted_options: Array = _with_current_value(_options_for_field(field, values_dict), value)
					if str(wanted_options) != str(option.get_meta("options_signature", "")):
						_fill_option_button(option, wanted_options)
					for index in range(option.item_count):
						if str(option.get_item_metadata(index)) == str(value):
							option.select(index)
							break
					_update_option_tooltip(option)
			"int", "float":
				var spin := input as SpinBox
				if spin != null:
					spin.set_value_no_signal(float(value if value != null else 0.0))
			"text":
				var line := input as LineEdit
				if line != null and not line.has_focus():
					line.text = str(value if value != null else "")
			"bool":
				var check := input as CheckBox
				if check != null:
					check.set_pressed_no_signal(bool(value))
	_refreshing = false


func _write(key: String, value) -> void:
	if _refreshing or _host == null:
		return
	var tile = _selected_tile()
	if tile == null:
		return
	_host.call("begin_undo_transaction", "eigenschaft")
	_host.call("record_tile_before_change", tile)
	var accepted: bool = bool(_provider.call("write_value", tile, key, value))
	if accepted:
		_host.call("commit_undo_transaction")
		_host.call("_mark_dirty", true)
		_host.call("_refresh_tile_visual", tile)
		_host.call("_on_object_property_written", tile, key)
	else:
		_host.call("cancel_empty_undo_transaction")
		_host.call("_set_status_note", "Wert nicht übernommen.")
	_refresh_schema_values(tile)


func _on_enum_selected(index: int, key: String, option: OptionButton) -> void:
	_update_option_tooltip(option)
	_write(key, option.get_item_metadata(index))


func _on_number_changed(value: float, key: String, kind: String) -> void:
	_write(key, int(round(value)) if kind == "int" else value)


func _on_bool_toggled(pressed: bool, key: String) -> void:
	_write(key, pressed)


func _on_text_committed(text: String, key: String, _line: LineEdit) -> void:
	_write(key, text)


func _on_text_focus_lost(key: String, line: LineEdit) -> void:
	if _refreshing:
		return
	var tile = _selected_tile()
	if tile == null:
		return
	var values = _provider.call("read_values", tile)
	var current: String = str(Dictionary(values).get(key, "")) if values is Dictionary else ""
	if current != line.text:
		_write(key, line.text)

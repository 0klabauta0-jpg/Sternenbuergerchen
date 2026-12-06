extends VBoxContainer
## Tastenbelegung als Tabelle (docs/tasks/TASTENBELEGUNG_2026_12_06.md). Dieselbe Tabelle steht im Einstellungsfenster
## des Hauptmenüs und im Spielmenü (Kartensteuerung, F1). Spalten: Aktion, Taste 1, Taste 2, Standard.
## Bedienung: Feld anklicken, neue Taste drücken (Esc bricht ab); Rechtsklick leert das Feld. Belegt die Taste schon
## eine andere Aktion, fragt die Leiste „Tauschen“ oder „Abbrechen“. Vorlagen im Aufklappfeld, Standard je Zeile und für alle.
## Änderungen gelten sofort: InputMap setzen und in den Einstellungen (user://) speichern, beides über den Katalog.
## Die Tabelle hält nur die Anzeige und eine laufende Aufnahme; die Belegung selbst liest sie beim Öffnen neu.

signal bindings_changed(bindings: Dictionary)

const CATALOG: GDScript = preload("res://scripts/ui/input_binding_catalog.gd")
const SETTINGS_CONTRACT: GDScript = preload("res://scripts/ui/game_settings_contract.gd")
const THEME_SCRIPT: GDScript = preload("res://scripts/ui/tactical_ui_theme.gd")

const FONT_ROW: int = 14
const FONT_SMALL: int = 13
const KEY_COLUMN_WIDTH: float = 140.0
const RESET_COLUMN_WIDTH: float = 92.0
const ROW_HEIGHT: float = 34.0
const COLOR_HEADING: Color = Color("e4d6b9")
const COLOR_MUTED: Color = Color("a7b5b6")
const COLOR_CONFLICT: Color = Color("ff8a6e")
const COLOR_CAPTURE: Color = Color("7fe9ea")
const EMPTY_TEXT: String = "–"
const CAPTURE_TEXT: String = "Taste drücken …"

var config_path: String = SETTINGS_CONTRACT.CONFIG_PATH
var show_hint: bool = true

var _bindings: Dictionary = {}
var _cells: Dictionary = {}  # "action|slot" -> Button
var _row_resets: Dictionary = {}  # action -> Button
var _capture_action: String = ""
var _capture_slot: int = -1
var _pending: Dictionary = {}  # Konfliktfall: action, slot, spec, other_action, other_slot
var _preset_option: OptionButton = null
var _reset_all_button: Button = null
var _hint_label: Label = null
var _status_label: Label = null
var _conflict_bar: PanelContainer = null
var _conflict_label: Label = null
var _built: bool = false


func _init() -> void:
	name = "InputBindingTable"
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 8)


func _ready() -> void:
	theme = THEME_SCRIPT.get_kit_theme()
	_build()
	reload()
	visibility_changed.connect(_on_visibility_changed)


## Belegung aus den Einstellungen lesen und anzeigen (beim Öffnen; nicht pro Frame).
func reload() -> void:
	_bindings = CATALOG.load_bindings(config_path)
	cancel_capture()
	_hide_conflict()
	_refresh()


func get_bindings() -> Dictionary:
	return _bindings.duplicate(true)


func get_cell_button(action: String, slot: int) -> Button:
	return _cells.get("%s|%d" % [action, slot]) as Button


func get_row_reset_button(action: String) -> Button:
	return _row_resets.get(action) as Button


func get_preset_option() -> OptionButton:
	return _preset_option


func get_status_text() -> String:
	return _status_label.text if _status_label != null else ""


func is_capturing() -> bool:
	return not _capture_action.is_empty()


func is_conflict_pending() -> bool:
	return not _pending.is_empty()


# ------------------------------------------------------------------ Aufnahme

func begin_capture(action: String, slot: int) -> void:
	if not CATALOG.is_rebindable(action):
		return
	_hide_conflict()
	cancel_capture()
	_capture_action = action
	_capture_slot = slot
	var button := get_cell_button(action, slot)
	if button != null:
		button.text = CAPTURE_TEXT
		button.add_theme_color_override("font_color", COLOR_CAPTURE)
		button.add_theme_color_override("font_hover_color", COLOR_CAPTURE)
	_set_status("Neue Taste für „%s“ drücken. Esc bricht ab." % String(CATALOG.get_action(action).get("label", action)))


func cancel_capture() -> void:
	if _capture_action.is_empty():
		return
	var action := _capture_action
	_capture_action = ""
	_capture_slot = -1
	_refresh_row(action)


## Ergebnis eines Tastendrucks während der Aufnahme (auch für Prüfer ohne echte Tastatur).
func handle_captured_spec(spec: String) -> Dictionary:
	if _capture_action.is_empty():
		return {"status": "idle"}
	var action := _capture_action
	var slot := _capture_slot
	var result: Dictionary = CATALOG.assign(_bindings, action, slot, spec, false)
	match String(result.get("status", "")):
		"assigned", "unchanged":
			_capture_action = ""
			_capture_slot = -1
			_commit(Dictionary(result.bindings), "„%s“ liegt jetzt auf %s." % [_label_of(action), CATALOG.spec_text(spec)])
		"conflict":
			_capture_action = ""
			_capture_slot = -1
			_pending = {"action": action, "slot": slot, "spec": CATALOG.normalize_spec(spec), "other_action": String(result.other_action), "other_slot": int(result.other_slot)}
			_refresh_row(action)
			_show_conflict()
		"reserved":
			_set_status("%s ist fest belegt (%s). Bitte eine andere Taste drücken." % [CATALOG.spec_text(spec), String(result.get("reason", ""))])
		_:
			pass
	return result


func confirm_swap() -> Dictionary:
	if _pending.is_empty():
		return {"status": "idle"}
	var pending := _pending
	_pending = {}
	var result: Dictionary = CATALOG.assign(_bindings, String(pending.action), int(pending.slot), String(pending.spec), true)
	_hide_conflict()
	if String(result.get("status", "")) == "assigned":
		_commit(Dictionary(result.bindings), "Getauscht: „%s“ liegt jetzt auf %s." % [_label_of(String(pending.action)), CATALOG.spec_text(String(pending.spec))])
	return result


func cancel_pending() -> void:
	if _pending.is_empty():
		return
	_hide_conflict()
	_set_status("Abgebrochen. Nichts geändert.")


func clear_cell(action: String, slot: int) -> void:
	if not CATALOG.is_rebindable(action):
		return
	cancel_capture()
	_hide_conflict()
	_pending = {}
	_commit(CATALOG.clear_slot(_bindings, action, slot), "Feld bei „%s“ geleert." % _label_of(action))


func reset_row(action: String) -> void:
	cancel_capture()
	_pending = {}
	_hide_conflict()
	_commit(CATALOG.reset_action(_bindings, action), "„%s“ steht wieder auf Standard." % _label_of(action))


func reset_all() -> void:
	cancel_capture()
	_pending = {}
	_hide_conflict()
	_commit(CATALOG.get_default_bindings(), "Alle Tasten stehen wieder auf Standard.")


func select_preset(preset_id: String) -> void:
	cancel_capture()
	_pending = {}
	_hide_conflict()
	var label := preset_id
	for preset: Dictionary in CATALOG.get_presets():
		if String(preset.id) == preset_id:
			label = String(preset.label)
	_commit(CATALOG.get_preset_bindings(preset_id), "Vorlage „%s“ übernommen." % label)


## Nur für die Bildsonde: Konfliktleiste wie nach einem echten Tastendruck zeigen.
func debug_show_conflict(action: String, slot: int, spec: String) -> void:
	begin_capture(action, slot)
	handle_captured_spec(spec)


func _input(event: InputEvent) -> void:
	if _capture_action.is_empty() or not is_visible_in_tree():
		return
	var mouse := event as InputEventMouseButton
	if mouse != null and mouse.pressed:
		cancel_capture()
		_set_status("")
		return
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	var viewport := get_viewport()
	if viewport != null:
		viewport.set_input_as_handled()
	if key.keycode == KEY_ESCAPE or key.physical_keycode == KEY_ESCAPE:
		cancel_capture()
		_set_status("Abgebrochen. Nichts geändert.")
		return
	var spec: String = CATALOG.spec_from_event(key)
	if spec.is_empty():
		return  # nur Umschalt/Strg/Alt: auf die eigentliche Taste warten
	handle_captured_spec(spec)


# ------------------------------------------------------------------ Übernehmen

func _commit(bindings: Dictionary, message: String) -> void:
	_bindings = CATALOG.normalize_bindings(bindings)
	CATALOG.apply_bindings(_bindings)
	var error: Error = CATALOG.save_bindings(_bindings, config_path)
	if error != OK:
		message += " Speichern fehlgeschlagen (Fehler %d), gilt nur bis zum Beenden." % error
	_refresh()
	_set_status(message)
	bindings_changed.emit(_bindings.duplicate(true))


# ------------------------------------------------------------------ Aufbau

func _build() -> void:
	if _built:
		return
	_built = true
	var toolbar := HBoxContainer.new()
	toolbar.name = "InputBindingToolbar"
	toolbar.add_theme_constant_override("separation", 10)
	add_child(toolbar)
	var preset_label := _make_label("Vorlage", FONT_ROW, COLOR_MUTED)
	preset_label.name = "InputBindingPresetLabel"
	toolbar.add_child(preset_label)
	_preset_option = OptionButton.new()
	_preset_option.name = "InputBindingPresetOption"
	_preset_option.custom_minimum_size = Vector2(220.0, ROW_HEIGHT)
	_preset_option.add_theme_font_size_override("font_size", FONT_ROW)
	_preset_option.tooltip_text = "Fertige Belegung wählen. Pfeiltasten: Kamera auf den Pfeilen, WASD wird frei."
	for preset: Dictionary in CATALOG.get_presets():
		_preset_option.add_item(String(preset.label))
		_preset_option.set_item_metadata(_preset_option.item_count - 1, String(preset.id))
	_preset_option.add_item("Eigene Belegung")
	_preset_option.set_item_metadata(_preset_option.item_count - 1, "")
	_preset_option.set_item_disabled(_preset_option.item_count - 1, true)
	_preset_option.item_selected.connect(_on_preset_selected)
	toolbar.add_child(_preset_option)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	toolbar.add_child(spacer)
	_reset_all_button = Button.new()
	_reset_all_button.name = "InputBindingResetAllButton"
	_reset_all_button.text = "Alle auf Standard"
	_reset_all_button.custom_minimum_size = Vector2(170.0, ROW_HEIGHT)
	_reset_all_button.add_theme_font_size_override("font_size", FONT_ROW)
	_reset_all_button.tooltip_text = "Alle Tasten auf die Standardbelegung (WASD) zurücksetzen."
	_reset_all_button.pressed.connect(reset_all)
	toolbar.add_child(_reset_all_button)

	_hint_label = _make_label("Feld anklicken und neue Taste drücken. Esc bricht ab, Rechtsklick leert das Feld. Änderungen gelten sofort.", FONT_SMALL, COLOR_MUTED)
	_hint_label.name = "InputBindingHintLabel"
	_hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint_label.visible = show_hint
	add_child(_hint_label)

	_conflict_bar = PanelContainer.new()
	_conflict_bar.name = "InputBindingConflictBar"
	_conflict_bar.theme_type_variation = "KitCard"
	_conflict_bar.visible = false
	add_child(_conflict_bar)
	var conflict_row := HBoxContainer.new()
	conflict_row.add_theme_constant_override("separation", 10)
	_conflict_bar.add_child(conflict_row)
	_conflict_label = _make_label("", FONT_ROW, COLOR_CONFLICT)
	_conflict_label.name = "InputBindingConflictLabel"
	_conflict_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_conflict_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	conflict_row.add_child(_conflict_label)
	var swap := Button.new()
	swap.name = "InputBindingSwapButton"
	swap.text = "Tauschen"
	swap.theme_type_variation = "KitPrimaryButton"
	swap.custom_minimum_size = Vector2(110.0, ROW_HEIGHT)
	swap.add_theme_font_size_override("font_size", FONT_ROW)
	swap.pressed.connect(confirm_swap)
	conflict_row.add_child(swap)
	var cancel := Button.new()
	cancel.name = "InputBindingCancelButton"
	cancel.text = "Abbrechen"
	cancel.custom_minimum_size = Vector2(110.0, ROW_HEIGHT)
	cancel.add_theme_font_size_override("font_size", FONT_ROW)
	cancel.pressed.connect(cancel_pending)
	conflict_row.add_child(cancel)

	var header := _make_grid("InputBindingHeaderGrid")
	add_child(header)
	header.add_child(_make_header_label("Aktion", true))
	header.add_child(_make_header_label("Taste 1"))
	header.add_child(_make_header_label("Taste 2"))
	header.add_child(_make_header_label(""))

	# Ein Raster für Kopf, Gruppen und Zeilen, damit die Spalten über alle Gruppen fluchten.
	var grid := header
	grid.name = "InputBindingGrid"
	for group: Dictionary in CATALOG.get_groups():
		var heading := _make_label(String(group.label), 16, COLOR_HEADING)
		heading.name = "InputBindingGroup_%s" % String(group.id)
		heading.custom_minimum_size = Vector2(0.0, 30.0)
		heading.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		grid.add_child(heading)
		for _filler in 3:
			grid.add_child(Control.new())
		for entry: Dictionary in CATALOG.get_actions():
			if String(entry.get("group", "")) != String(group.id):
				continue
			_build_row(grid, entry)

	_status_label = _make_label("", FONT_SMALL, COLOR_MUTED)
	_status_label.name = "InputBindingStatusLabel"
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_status_label)


func _build_row(grid: GridContainer, entry: Dictionary) -> void:
	var action := String(entry.get("action", ""))
	var name_label := _make_label(String(entry.get("label", action)), FONT_ROW, UiKit.TEXT)
	name_label.name = "Label_%s" % action
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.custom_minimum_size = Vector2(0.0, ROW_HEIGHT)
	name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	grid.add_child(name_label)
	if bool(entry.get("fixed", false)):
		var fixed := _make_label(String(entry.get("fixed_text", "")), FONT_ROW, COLOR_MUTED)
		fixed.name = "Fixed_%s" % action
		fixed.custom_minimum_size = Vector2(KEY_COLUMN_WIDTH, ROW_HEIGHT)
		fixed.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		fixed.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		fixed.tooltip_text = "Feste Taste, nicht änderbar."
		fixed.mouse_filter = Control.MOUSE_FILTER_PASS
		grid.add_child(fixed)
		var note := _make_label("fest", FONT_SMALL, COLOR_MUTED)
		note.name = "FixedNote_%s" % action
		note.custom_minimum_size = Vector2(KEY_COLUMN_WIDTH, ROW_HEIGHT)
		note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		grid.add_child(note)
		var empty := Control.new()
		empty.custom_minimum_size = Vector2(RESET_COLUMN_WIDTH, ROW_HEIGHT)
		grid.add_child(empty)
		return
	for slot in CATALOG.SLOT_COUNT:
		var button := Button.new()
		button.name = "Key_%s_%d" % [action, slot]
		button.custom_minimum_size = Vector2(KEY_COLUMN_WIDTH, ROW_HEIGHT)
		button.add_theme_font_size_override("font_size", FONT_ROW)
		button.clip_text = true
		button.focus_mode = Control.FOCUS_ALL
		button.pressed.connect(begin_capture.bind(action, slot))
		button.gui_input.connect(_on_cell_gui_input.bind(action, slot))
		grid.add_child(button)
		_cells["%s|%d" % [action, slot]] = button
	var reset := Button.new()
	reset.name = "Reset_%s" % action
	reset.text = "Standard"
	reset.custom_minimum_size = Vector2(RESET_COLUMN_WIDTH, ROW_HEIGHT)
	reset.add_theme_font_size_override("font_size", FONT_SMALL)
	reset.tooltip_text = "Diese Zeile auf die Standardtasten zurücksetzen."
	reset.pressed.connect(reset_row.bind(action))
	grid.add_child(reset)
	_row_resets[action] = reset


func _make_grid(node_name: String) -> GridContainer:
	var grid := GridContainer.new()
	grid.name = node_name
	grid.columns = 4
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 4)
	return grid


func _make_header_label(text: String, expand: bool = false) -> Label:
	var label := _make_label(text, FONT_SMALL, COLOR_MUTED)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if expand else HORIZONTAL_ALIGNMENT_CENTER
	if expand:
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	else:
		label.custom_minimum_size = Vector2(KEY_COLUMN_WIDTH if not text.is_empty() else RESET_COLUMN_WIDTH, 0.0)
	return label


func _make_label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label


# ------------------------------------------------------------------ Anzeige

func _refresh() -> void:
	if not _built:
		return
	for action: String in _bindings.keys():
		_refresh_row(action)
	_refresh_preset_option()


func _refresh_row(action: String) -> void:
	var conflicts: Dictionary = CATALOG.find_conflicts(_bindings)
	var defaults: Dictionary = CATALOG.get_default_bindings()
	var slots: Array = Array(_bindings.get(action, ["", ""]))
	for slot in CATALOG.SLOT_COUNT:
		var button := get_cell_button(action, slot)
		if button == null:
			continue
		var spec := String(slots[slot]) if slot < slots.size() else ""
		var text: String = CATALOG.spec_text(spec)
		button.text = text if not text.is_empty() else EMPTY_TEXT
		button.remove_theme_color_override("font_color")
		button.remove_theme_color_override("font_hover_color")
		var tip := "Klicken und neue Taste drücken. Rechtsklick leert das Feld."
		if conflicts.has(spec):
			var others := PackedStringArray()
			for place: Dictionary in Array(conflicts[spec]):
				if String(place.action) != action or int(place.slot) != slot:
					others.append(_label_of(String(place.action)))
			button.add_theme_color_override("font_color", COLOR_CONFLICT)
			button.add_theme_color_override("font_hover_color", COLOR_CONFLICT)
			tip = "Doppelt belegt, auch bei: %s.\n%s" % [", ".join(others), tip]
		if action == _capture_action and slot == _capture_slot:
			button.text = CAPTURE_TEXT
			button.add_theme_color_override("font_color", COLOR_CAPTURE)
		elif not _pending.is_empty() and action == String(_pending.action) and slot == int(_pending.slot):
			button.add_theme_color_override("font_color", COLOR_CONFLICT)
		button.tooltip_text = tip
	var reset := get_row_reset_button(action)
	if reset != null:
		reset.disabled = Array(defaults.get(action, [])) == slots


func _refresh_preset_option() -> void:
	if _preset_option == null:
		return
	var preset_id: String = CATALOG.match_preset(_bindings)
	for index in _preset_option.item_count:
		if String(_preset_option.get_item_metadata(index)) == preset_id:
			_preset_option.select(index)
			break
	if _reset_all_button != null:
		_reset_all_button.disabled = preset_id == CATALOG.PRESET_STANDARD


func _show_conflict() -> void:
	if _conflict_bar == null or _pending.is_empty():
		return
	_conflict_label.text = "%s liegt schon auf „%s“ (Taste %d). Tauschen?" % [
		CATALOG.spec_text(String(_pending.spec)), _label_of(String(_pending.other_action)), int(_pending.other_slot) + 1]
	_conflict_bar.visible = true
	_set_status("")
	var swap := _conflict_bar.find_child("InputBindingSwapButton", true, false) as Button
	if swap != null and is_visible_in_tree():
		swap.grab_focus()


func _hide_conflict() -> void:
	if _conflict_bar != null:
		_conflict_bar.visible = false
	if not _pending.is_empty():
		var action := String(_pending.action)
		_pending = {}
		_refresh_row(action)


func _set_status(text: String) -> void:
	if _status_label != null:
		_status_label.text = text


func _label_of(action: String) -> String:
	return String(CATALOG.get_action(action).get("label", action))


func _on_cell_gui_input(event: InputEvent, action: String, slot: int) -> void:
	var mouse := event as InputEventMouseButton
	if mouse != null and mouse.pressed and mouse.button_index == MOUSE_BUTTON_RIGHT:
		clear_cell(action, slot)
		accept_event()


func _on_preset_selected(index: int) -> void:
	var preset_id := String(_preset_option.get_item_metadata(index))
	if not preset_id.is_empty():
		select_preset(preset_id)


func _on_visibility_changed() -> void:
	if is_visible_in_tree():
		reload()
	else:
		cancel_capture()
		cancel_pending()

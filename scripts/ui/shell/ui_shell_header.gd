class_name UiShellHeader
extends PanelContainer
## Kopfzeile des Rahmens (Paket O5a, an Entwurf E1 angepasst in O5a-2): 32 hoch, Grund INK, kein Rahmen.
## Ortspfad links, Kennzahlen, Speicherzeit, Lagen-Umschalter und der Knopf "?" rechts.
## Alles im Code gebaut. Nur Werte aus UiTokens. Der Lagen-Umschalter ist bei höchstens einem Eintrag unsichtbar.
##
## set_location_path(parts)      z. B. ["Börner", "Asterholm", "Heimatbasis"]; Trenner "›", letzter Teil hell.
## set_stats(stats)              Schlüssel credits, people_base, people_away, ships_base, ships_away, fuel, fuel_max (alle freiwillig).
##                               Zahl fett und hell, Wort gedämpft: "500 Credits", "2 Leute, 0 unterwegs", "1 Schiff, 0 unterwegs",
##                               "60 / 100 Sprit". Einzahl bei 1 (1 Credit, 1 Person, 1 Schiff).
## set_saved_time(text)          z. B. "Gespeichert 23:10"; leer = nur das Wort "Termine" am Uhrzeichen.
## set_locations(entries)        Einträge als String oder {"id", "name", "active"}; ab zwei Einträgen sichtbar, Signal location_selected(id).
## Signal help_requested         Knopf "?" (24 x 24).
##
## Paket O11: Die Credits-Zahl ("Zahl_credits") und die Uhr/Speicherzeit ("Zeit") sind anklickbar.
## Klick auf die Credits öffnet die Kasse, Klick auf die Uhr die Terminleiste ("Kommendes"): ein kleines Fenster (360 breit) unter dem Knopf.
## Esc oder ein Klick daneben schließt es (der Klick geht trotzdem weiter); ein zweiter Klick auf denselben Knopf auch.
## Die Werte kommen aus dem Spielzustand (Zweig "singleplayer" des Operations-Schnappschusses, Bausteine in ui_shell_cash_calendar.gd):
## set_data_provider(callable) liefert ihn; ohne Angabe sucht die Kopfzeile über ihre Eltern einen Knoten mit _singleplayer_snapshot().
## open_cash(), open_calendar(), close_popover(), popover_kind() ("", "cash", "calendar"), popover_text().
## Die Signale cash_requested / calendar_requested kommen bei jedem Klick auf die beiden Knöpfe.

const STYLE: GDScript = preload("res://scripts/ui/shell/ui_shell_style.gd")
const CASH_CALENDAR: GDScript = preload("res://scripts/ui/shell/ui_shell_cash_calendar.gd")

signal help_requested
signal location_selected(id: String)
signal cash_requested
signal calendar_requested

const HEIGHT: int = 32
const HELP_SIZE: int = 24
const PAD_LEFT: int = UiTokens.SPACE_12
const PAD_RIGHT: int = UiTokens.SPACE_16
const STATS_GAP: int = UiTokens.SPACE_24
## Reihenfolge der Zahlen.
const STAT_ORDER: Array[String] = ["credits", "people", "ships", "fuel"]
const PATH_SEPARATOR: String = "›"
## Kasse und Terminleiste (O11).
const POPOVER_WIDTH: int = 360
const POPOVER_GAP: int = UiTokens.SPACE_4
const ANCHOR_SIZE: int = 12
const POPOVER_EDGE: int = UiTokens.SPACE_8
const POPOVER_Z: int = 60
const CHIP_MARGIN: Vector4 = Vector4(UiTokens.SPACE_8, 0, UiTokens.SPACE_8, 0)
const REFRESH_SECONDS: float = 1.0
const KIND_CASH: String = "cash"
const KIND_CALENDAR: String = "calendar"

var _path_parts: PackedStringArray = PackedStringArray()
var _path_box: HBoxContainer
var _stats_box: HBoxContainer
var _stat_texts: Dictionary = {}
var _saved_label: Label
var _locations_box: HBoxContainer
var _location_count: int = 0
var _help_button: Button
var _data_provider: Callable = Callable()
var _credits_chip: PanelContainer
var _time_chip: PanelContainer
var _popover_width: float = 360.0
var _popover: PanelContainer
var _popover_body: VBoxContainer
var _popover_title: Label
var _popover_icon: TextureRect
var _popover_kind: String = ""
var _popover_signature: String = ""
var _anchor_x: float = -100.0
var _refresh_timer: Timer


func _init() -> void:
	name = "UiShellHeader"
	custom_minimum_size = Vector2(0, HEIGHT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_theme_stylebox_override("panel", STYLE.box(UiTokens.INK, UiTokens.INK, 0, Vector4(PAD_LEFT, 0, PAD_RIGHT, 0)))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", STATS_GAP)
	row.alignment = BoxContainer.ALIGNMENT_BEGIN
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(row)
	_path_box = HBoxContainer.new()
	_path_box.name = "Pfad"
	_path_box.add_theme_constant_override("separation", UiTokens.SPACE_8)
	_path_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_path_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_path_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_path_box)
	_stats_box = HBoxContainer.new()
	_stats_box.name = "Zahlen"
	_stats_box.add_theme_constant_override("separation", STATS_GAP)
	_stats_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_stats_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_stats_box)
	_saved_label = STYLE.label("", UiTokens.FONT_16, UiTokens.TEXT_MUTED)
	_saved_label.name = "Gespeichert"
	_saved_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_saved_label.visible = false
	# Runde 3: Die Speicherzeit ist wieder reiner Text ohne Rahmen; daneben ein kleiner Zeichen-Knopf (Kalender) öffnet "Kommendes".
	row.add_child(_saved_label)
	_time_chip = _make_chip("Zeit", "Kommendes")
	_time_chip.custom_minimum_size = Vector2(UiTokens.H_COMPACT, HELP_SIZE)
	var time_icon: TextureRect = STYLE.ICONS.icon_rect("termine", 20, UiTokens.TEXT)
	time_icon.name = "Zeichen"
	_use_color_icon(time_icon, "kommendes")
	time_icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	time_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_time_chip.add_child(time_icon)
	_time_chip.gui_input.connect(_on_chip_input.bind(KIND_CALENDAR))
	row.add_child(_time_chip)
	_locations_box = HBoxContainer.new()
	_locations_box.name = "Lagen"
	_locations_box.add_theme_constant_override("separation", UiTokens.SPACE_4)
	_locations_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_locations_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_locations_box.visible = false
	row.add_child(_locations_box)
	_help_button = Button.new()
	_help_button.name = "Hilfe"
	_help_button.text = "?"
	_help_button.tooltip_text = "Hilfe zeigen"
	_help_button.custom_minimum_size = Vector2(HELP_SIZE, HELP_SIZE)
	_help_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	STYLE.style_button(_help_button, UiTokens.SURFACE_1, UiTokens.LINE, Vector4.ZERO)
	_help_button.pressed.connect(func() -> void: help_requested.emit())
	row.add_child(_help_button)
	set_process_input(false)


func set_location_path(parts: PackedStringArray) -> void:
	_path_parts = parts
	STYLE.clear_children(_path_box)
	for i in parts.size():
		if i > 0:
			_path_box.add_child(STYLE.label(PATH_SEPARATOR, UiTokens.FONT_16, UiTokens.TEXT_DISABLED, true))
		var last: bool = i == parts.size() - 1
		_path_box.add_child(STYLE.label(parts[i], UiTokens.FONT_16, UiTokens.TEXT if last else UiTokens.TEXT_MUTED, true))


## Pfad als Text mit " › " dazwischen.
func path_text() -> String:
	return (" " + PATH_SEPARATOR + " ").join(_path_parts)


## Fehlende Schlüssel = Zahl wird nicht gezeigt. Zahl hell und fett, Wort gedämpft.
func set_stats(stats: Dictionary) -> void:
	STYLE.clear_children(_stats_box)
	_credits_chip = null
	_stat_texts.clear()
	for key: String in STAT_ORDER:
		var parts: Array[String] = _stat_parts(key, stats)
		if parts.is_empty():
			continue
		_stat_texts[key] = "%s %s" % [parts[0], parts[1]]
		var pair: Container
		if key == "credits":
			# O11: die Credits sind ein Knopf (Rand nur an Anklickbarem) und öffnen die Kasse.
			pair = _make_chip("Zahl_credits", "Kasse zeigen")
			_credits_chip = pair as PanelContainer
			_credits_chip.gui_input.connect(_on_chip_input.bind(KIND_CASH))
			var inner := HBoxContainer.new()
			inner.add_theme_constant_override("separation", UiTokens.SPACE_4)
			inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
			pair.add_child(inner)
			var coin: TextureRect = STYLE.ICONS.icon_rect("kasse", 16, UiTokens.TEXT_MUTED)
			coin.name = "Zeichen"
			inner.add_child(coin)
			inner.add_theme_constant_override("separation", UiTokens.SPACE_8)
			var words := HBoxContainer.new()
			words.add_theme_constant_override("separation", UiTokens.SPACE_4)
			words.mouse_filter = Control.MOUSE_FILTER_IGNORE
			inner.add_child(words)
			_fill_pair(words, parts)
		else:
			pair = HBoxContainer.new()
			pair.name = "Zahl_" + key
			pair.add_theme_constant_override("separation", UiTokens.SPACE_4)
			pair.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_fill_pair(pair, parts)
		_stats_box.add_child(pair)
	if is_popover_open():
		_refresh_popover.call_deferred()


func _fill_pair(pair: Container, parts: Array[String]) -> void:
	var number: Label = STYLE.label(parts[0], UiTokens.FONT_16, UiTokens.TEXT, true)
	number.name = "Wert"
	pair.add_child(number)
	var caption: Label = STYLE.label(parts[1], UiTokens.FONT_16, UiTokens.TEXT_MUTED)
	caption.name = "Wort"
	pair.add_child(caption)


## Angezeigter Text einer Kennzahl (credits, people, ships, fuel), z. B. "2 Leute, 0 unterwegs"; leer, wenn nicht gesetzt.
func stat_text(key: String) -> String:
	return String(_stat_texts.get(key, ""))


## [Zahl, Wort] oder leer.
func _stat_parts(key: String, stats: Dictionary) -> Array[String]:
	var result: Array[String] = []
	match key:
		"credits":
			if stats.has("credits"):
				var credits: int = int(stats["credits"])
				result = [str(credits), "Credit" if credits == 1 else "Credits"]
		"people":
			if stats.has("people_base") or stats.has("people_away"):
				var count: int = int(stats.get("people_base", 0))
				result = [str(count), "%s, %d unterwegs" % ["Person" if count == 1 else "Leute", int(stats.get("people_away", 0))]]
		"ships":
			if stats.has("ships_base") or stats.has("ships_away"):
				var count: int = int(stats.get("ships_base", 0))
				result = [str(count), "%s, %d unterwegs" % ["Schiff" if count == 1 else "Schiffe", int(stats.get("ships_away", 0))]]
		"fuel":
			if stats.has("fuel"):
				var value: String = str(int(stats["fuel"]))
				if stats.has("fuel_max"):
					value = "%d / %d" % [int(stats["fuel"]), int(stats["fuel_max"])]
				result = [value, "Sprit"]
	return result


func set_saved_time(text: String) -> void:
	_saved_label.text = text
	_saved_label.visible = not text.is_empty()


## Usability E3: Kurztext zur Zeitangabe (zum Beispiel was die Einsatzzeit bedeutet); leer = kein Tooltip.
func set_saved_time_tooltip(text: String) -> void:
	_saved_label.tooltip_text = text
	_saved_label.mouse_filter = Control.MOUSE_FILTER_PASS if not text.is_empty() else Control.MOUSE_FILTER_IGNORE


func saved_text() -> String:
	return _saved_label.text


## Lagen-Umschalter (später): String oder {"id", "name", "active"}. Höchstens ein Eintrag = unsichtbar.
func set_locations(entries: Array) -> void:
	STYLE.clear_children(_locations_box)
	_location_count = entries.size()
	for entry: Variant in entries:
		var id: String = ""
		var caption: String = ""
		var active: bool = false
		if entry is Dictionary:
			id = String((entry as Dictionary).get("id", ""))
			caption = String((entry as Dictionary).get("name", id))
			active = bool((entry as Dictionary).get("active", false))
		else:
			id = String(entry)
			caption = id
		var button := Button.new()
		button.text = caption
		button.custom_minimum_size = Vector2(0, UiTokens.H_COMPACT)
		STYLE.style_button(button, UiTokens.SURFACE_3 if active else UiTokens.SURFACE_2, UiTokens.LINE)
		button.pressed.connect(func() -> void: location_selected.emit(id))
		_locations_box.add_child(button)
	_locations_box.visible = _location_count > 1


func locations_visible() -> bool:
	return _locations_box.visible


func help_button() -> Button:
	return _help_button


# ---------------------------------------------------------------- Kasse und Terminleiste (O11)

## Quelle des Spielzustands (Zweig "singleplayer" des Operations-Schnappschusses) als Callable ohne Argumente.
func set_data_provider(provider: Callable) -> void:
	_data_provider = provider


func credits_chip() -> Control:
	return _credits_chip


func time_chip() -> Control:
	return _time_chip


func popover() -> Control:
	return _popover


func popover_kind() -> String:
	return _popover_kind


func is_popover_open() -> bool:
	return _popover != null and _popover.visible and not _popover_kind.is_empty()


func open_cash() -> void:
	_open(KIND_CASH)


func open_calendar() -> void:
	_open(KIND_CALENDAR)


## Schließt Kasse oder Terminleiste (mit kurzem Ausblenden; bei "Bewegungen reduzieren" sofort).
func close_popover() -> void:
	if _popover_kind.is_empty():
		return
	_popover_kind = ""
	_popover_signature = ""
	set_process_input(false)
	if _refresh_timer != null:
		_refresh_timer.stop()
	_update_chip_styles()
	if _popover != null and _popover.visible:
		UiMotion.disappear(_popover, Vector2.ZERO, UiTokens.T_100)


## Alle Schrift des offenen Fensters (zum Prüfen), Zeilen mit "\n".
func popover_text() -> String:
	var lines: PackedStringArray = PackedStringArray()
	if _popover != null and _popover.visible and not _popover_kind.is_empty():
		_collect_text(_popover, lines)
	return "\n".join(lines)


func _collect_text(node: Node, lines: PackedStringArray) -> void:
	if node is Label and not (node as Label).text.is_empty():
		lines.append((node as Label).text)
	for child: Node in node.get_children():
		_collect_text(child, lines)


## Knopf mit Rand (nur Anklickbares trägt eine Linie), überfahren SURFACE_3.
func _make_chip(chip_name: String, tip: String) -> PanelContainer:
	var chip := PanelContainer.new()
	chip.name = chip_name
	chip.tooltip_text = tip
	chip.mouse_filter = Control.MOUSE_FILTER_STOP
	chip.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	chip.custom_minimum_size.y = HELP_SIZE  # gleiche Höhe wie der Knopf "?"
	chip.add_theme_stylebox_override("panel", _chip_box(false))
	chip.mouse_entered.connect(_update_chip_styles)
	chip.mouse_exited.connect(_update_chip_styles)
	return chip


func _chip_box(lit: bool) -> StyleBoxFlat:
	return STYLE.box(UiTokens.SURFACE_3 if lit else UiTokens.INK, UiTokens.TEXT if lit else UiTokens.TEXT_MUTED, 1, CHIP_MARGIN)


func _update_chip_styles() -> void:
	for pair: Array in [[_credits_chip, KIND_CASH], [_time_chip, KIND_CALENDAR]]:
		var chip: PanelContainer = pair[0] as PanelContainer
		if chip == null or not is_instance_valid(chip):
			continue
		var lit: bool = _popover_kind == String(pair[1]) or chip.get_global_rect().has_point(chip.get_global_mouse_position()) and chip.is_visible_in_tree()
		chip.add_theme_stylebox_override("panel", _chip_box(lit))


func _on_chip_input(event: InputEvent, kind: String) -> void:
	if not (event is InputEventMouseButton) or not event.pressed or event.button_index != MOUSE_BUTTON_LEFT:
		return
	accept_event()
	if kind == KIND_CASH:
		cash_requested.emit()
	else:
		calendar_requested.emit()
	if _popover_kind == kind:
		close_popover()
	else:
		_open(kind)


func _open(kind: String) -> void:
	if not is_inside_tree():
		return
	if _popover == null:
		_build_popover()
	_popover_kind = kind
	_popover_signature = ""
	_popover_icon.texture = STYLE.ICONS.get_icon("kasse" if kind == KIND_CASH else "termine")
	_popover_icon.modulate = UiTokens.TEAL
	_use_color_icon(_popover_icon, "credits" if kind == KIND_CASH else "kommendes")
	_popover_title.text = "Kasse" if kind == KIND_CASH else "Kommendes"
	_refresh_popover()
	_popover.visible = true
	_place_popover()
	_place_popover.call_deferred()
	UiMotion.fade_in(_popover, 0.0, UiTokens.T_150)
	set_process_input(true)
	_refresh_timer.start(REFRESH_SECONDS)
	_update_chip_styles()


## Farbiges Icon aus dem Icon-Satz (ab 20 px lesbar), ungefaerbt; fehlt die Datei, bleibt das Strichzeichen.
## Die 16-px-Muenze an den Credits bleibt Strich (unter 20 px nicht lesbar).
func _use_color_icon(rect: TextureRect, id: String) -> void:
	var texture: Texture2D = CommandIconSet.get_icon(id)
	if texture == null:
		return
	rect.texture = texture
	rect.modulate = CommandIconSet.tint(false)


func _build_popover() -> void:
	_popover = PanelContainer.new()
	_popover.name = "Kassenfenster"
	_popover.top_level = true
	_popover.z_index = POPOVER_Z
	_popover.visible = false
	_popover.mouse_filter = Control.MOUSE_FILTER_STOP
	_popover.custom_minimum_size = Vector2(240, 0)
	_popover.add_theme_stylebox_override("panel", STYLE.shadow_box(UiTokens.SURFACE_1, UiTokens.LINE, 1, Vector4(UiTokens.SPACE_16, UiTokens.SPACE_12, UiTokens.SPACE_16, UiTokens.SPACE_16), UiTokens.RADIUS, 20, 6, 0.45))
	add_child(_popover)
	_popover.draw.connect(_draw_anchor)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", UiTokens.SPACE_12)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_popover.add_child(column)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", UiTokens.SPACE_8)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(head)
	_popover_icon = STYLE.ICONS.icon_rect("kasse", 20, UiTokens.TEAL)
	_popover_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(_popover_icon)
	_popover_title = STYLE.label("", UiTokens.FONT_20, UiTokens.TEXT, true)
	_popover_title.name = "Titel"
	_popover_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_popover_title)
	var close_button: Button = STYLE.icon_button("schliessen", Vector2(UiTokens.H_COMPACT, UiTokens.H_COMPACT), 16, UiTokens.TEXT)
	close_button.name = "Schliessen"
	close_button.tooltip_text = "Schließen"
	close_button.pressed.connect(close_popover)
	head.add_child(close_button)
	_popover_body = VBoxContainer.new()
	_popover_body.name = "Inhalt"
	_popover_body.add_theme_constant_override("separation", UiTokens.SPACE_8)
	_popover_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(_popover_body)
	_refresh_timer = Timer.new()
	_refresh_timer.one_shot = false
	_refresh_timer.timeout.connect(_refresh_popover)
	add_child(_refresh_timer)
	get_viewport().size_changed.connect(_place_popover)


func _singleplayer_state() -> Dictionary:
	if _data_provider.is_valid():
		return Dictionary(_data_provider.call())
	var node: Node = get_parent()
	while node != null:
		if node.has_method("_singleplayer_snapshot"):
			return Dictionary(node.call("_singleplayer_snapshot"))
		node = node.get_parent()
	return {}


## Baut den Inhalt neu, aber nur wenn sich der Text gegenüber dem letzten Mal geändert hat.
func _refresh_popover() -> void:
	if _popover == null or _popover_kind.is_empty():
		return
	var state: Dictionary = _singleplayer_state()
	var cash: Dictionary = {}
	var entries: Array = []
	if _popover_kind == KIND_CASH:
		cash = CASH_CALENDAR.cash(state)
	else:
		entries = CASH_CALENDAR.upcoming(state)
	var signature: String = JSON.stringify([_popover_kind, cash, entries])
	if signature == _popover_signature:
		return
	_popover_signature = signature
	STYLE.clear_children(_popover_body)
	if _popover_kind == KIND_CASH:
		_fill_cash(cash)
	else:
		_fill_calendar(entries)
	# Breite nach Inhalt (240 bis 360), damit das Fenster Karten darunter möglichst wenig verdeckt.
	_popover_width = _measure_popover_width()
	_popover.custom_minimum_size = Vector2(_popover_width, 0)
	for wrapped: Node in _popover_body.find_children("*", "Label", true, false):
		if (wrapped as Label).autowrap_mode != TextServer.AUTOWRAP_OFF:
			(wrapped as Label).custom_minimum_size = Vector2(_popover_width - 2.0 * float(UiTokens.SPACE_16) - 2.0, 0)
	_place_popover.call_deferred()


func _text_width(label: Label) -> float:
	return label.get_theme_font("font").get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size("font_size")).x


## Breite des Inhalts: Zeile der Kasse = beide Texte nebeneinander, sonst der breiteste Text; dazu Fensterkopf und Ränder.
func _measure_popover_width() -> float:
	var widest: float = 20.0 + 2.0 * float(UiTokens.SPACE_8) + _text_width(_popover_title) + float(UiTokens.H_COMPACT)
	for child: Node in _popover_body.get_children():
		var width: float = 0.0
		if child is Label:
			width = _text_width(child as Label)
		elif child is HBoxContainer:
			for part: Node in child.get_children():
				if part is Label:
					width += _text_width(part as Label) + float(UiTokens.SPACE_12)
		else:
			for part: Node in child.get_children():
				if part is Label:
					width = maxf(width, _text_width(part as Label))
		widest = maxf(widest, width)
	return clampf(ceilf(widest) + 2.0 * float(UiTokens.SPACE_16) + 2.0, 240.0, float(POPOVER_WIDTH))


func _fill_cash(cash: Dictionary) -> void:
	if not bool(cash.get("available", false)):
		_popover_body.add_child(_note("Keine Kassendaten vorhanden."))
		return
	for row_variant: Variant in Array(cash.rows):
		var data: Dictionary = Dictionary(row_variant)
		var row := HBoxContainer.new()
		row.name = "Zeile_" + String(data.label)
		row.add_theme_constant_override("separation", UiTokens.SPACE_12)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var caption: Label = STYLE.label(String(data.label), UiTokens.FONT_16, UiTokens.TEXT_MUTED)
		caption.name = "Wort"
		caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(caption)
		# Stand hervorgehoben (TEXT, halbfett), die übrigen Werte normal.
		var is_stand: bool = String(data.label) == "Stand"
		if String(data.label) == "Kreditrahmen":
			# Zwischen Stand/Schulden und Kreditrahmen/Zinsen: SPACE_12 Abstand (Körperabstand 8 plus 4).
			var block_gap := Control.new()
			block_gap.custom_minimum_size = Vector2(0, UiTokens.SPACE_4)
			block_gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_popover_body.add_child(block_gap)
		var value: Label = STYLE.label(String(data.value), UiTokens.FONT_20 if is_stand else UiTokens.FONT_16, _tone_color(String(data.tone)), is_stand)
		value.name = "Wert"
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(value)
		_popover_body.add_child(row)
	for gap_variant: Variant in Array(cash.gaps):
		# Hinweissatz mit SPACE_12 Abstand zu den Werten (Körperabstand 8 plus 4).
		var spacer := Control.new()
		spacer.custom_minimum_size = Vector2(0, UiTokens.SPACE_4)
		spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_popover_body.add_child(spacer)
		_popover_body.add_child(_note(String(gap_variant)))


func _fill_calendar(entries: Array) -> void:
	if entries.is_empty():
		_popover_body.add_child(_note("Nichts Anstehendes."))
		return
	for entry_variant: Variant in entries:
		var data: Dictionary = Dictionary(entry_variant)
		var item := VBoxContainer.new()
		item.name = "Termin"
		item.add_theme_constant_override("separation", 0)
		item.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var text: Label = STYLE.label(String(data.text), UiTokens.FONT_16, UiTokens.TEXT)
		text.name = "Text"
		text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		item.add_child(text)
		var rest: Label = STYLE.label(String(data.rest), UiTokens.FONT_16, UiTokens.TEAL, true)
		rest.name = "Rest"
		item.add_child(rest)
		_popover_body.add_child(item)


func _note(text: String) -> Label:
	var label: Label = STYLE.label(text, UiTokens.FONT_16, UiTokens.TEXT_MUTED)
	label.name = "Hinweis"
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label


func _tone_color(tone: String) -> Color:
	match tone:
		"warn":
			return UiTokens.RED
		"good":
			return UiTokens.GREEN
	return UiTokens.TEXT


## Unter dem Knopf, rechtsbündig mit ihm, immer ganz im Bild.
func _place_popover() -> void:
	if _popover == null or _popover_kind.is_empty():
		return
	var chip: PanelContainer = _credits_chip if _popover_kind == KIND_CASH else _time_chip
	if chip == null or not is_instance_valid(chip) or not chip.is_inside_tree():
		return
	var viewport_size: Vector2 = get_viewport().get_visible_rect().size
	var width: float = _popover_width
	_popover.size = Vector2(width, 0)
	var rect: Rect2 = chip.get_global_rect()
	var x: float = clampf(rect.end.x - width, float(POPOVER_EDGE), maxf(float(POPOVER_EDGE), viewport_size.x - width - float(POPOVER_EDGE)))
	# Unter dem Auslöser (Platz für den 12-px-Zipfel), mindestens 4 unter der Kopfzeile; ein Fenster liegt oben und darf Karten darunter überdecken.
	var y: float = maxf(rect.end.y + float(ANCHOR_SIZE) + 2.0, get_global_rect().end.y + float(POPOVER_GAP))
	if _popover_kind == KIND_CALENDAR and get_parent() != null:
		# Die Terminleiste deckt die Kampagnenkarte darunter ganz ab (Breite und rechte Kante der Karte, keine Buchstabenreste).
		var card: Rect2 = _card_below(Vector2(rect.get_center().x, y + 8.0), viewport_size.x * 0.5)
		if card.size.x > 0.0:
			width = maxf(width, card.size.x)
			_popover.custom_minimum_size.x = width
			_popover.size = Vector2(width, 0)
			x = clampf(maxf(card.end.x, rect.end.x) - width, float(POPOVER_EDGE), maxf(float(POPOVER_EDGE), viewport_size.x - width - float(POPOVER_EDGE)))
	_popover.position = Vector2(x, y)
	_anchor_x = rect.get_center().x - x
	_popover.queue_redraw()


## Die sichtbare Tafel (PanelContainer, 80 bis max_width breit) unter der Kopfzeile, die den Punkt enthält; leer, wenn es keine gibt.
func _card_below(point: Vector2, max_width: float) -> Rect2:
	return _find_card(get_parent(), point, max_width)


func _find_card(node: Node, point: Vector2, max_width: float) -> Rect2:
	for child: Node in node.get_children():
		if child == self:
			continue
		var control := child as Control
		if control != null and not control.visible:
			continue
		if control is PanelContainer and not control.top_level:
			var rect: Rect2 = control.get_global_rect()
			if rect.has_point(point) and rect.size.x >= 80.0 and rect.size.x <= max_width:
				return rect
		var inner: Rect2 = _find_card(child, point, max_width)
		if inner.size.x > 0.0:
			return inner
	return Rect2()


## Zipfel (Dreieck 12 px hoch, SURFACE_1 mit LINE-Kanten) oben am Fenster, zeigt mittig auf den Auslöser.
func _draw_anchor() -> void:
	if _anchor_x < 16.0 or _anchor_x > _popover_width - 16.0:
		return
	var tip := Vector2(_anchor_x, -float(ANCHOR_SIZE))
	var left := Vector2(_anchor_x - float(ANCHOR_SIZE), 0.0)
	var right := Vector2(_anchor_x + float(ANCHOR_SIZE), 0.0)
	_popover.draw_colored_polygon(PackedVector2Array([left, tip, right]), UiTokens.SURFACE_1)
	_popover.draw_polyline(PackedVector2Array([left, tip, right]), UiTokens.LINE, 1.0)
	_popover.draw_line(left + Vector2(1, 0), right - Vector2(1, 0), UiTokens.SURFACE_1, 2.0)


func _input(event: InputEvent) -> void:
	if _popover_kind.is_empty():
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		close_popover()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton and event.pressed:
		var point: Vector2 = (event as InputEventMouseButton).global_position
		if _popover.get_global_rect().has_point(point):
			return
		for chip: PanelContainer in [_credits_chip, _time_chip]:
			if chip != null and is_instance_valid(chip) and chip.is_visible_in_tree() and chip.get_global_rect().has_point(point):
				return
		# Klick daneben: schließen, der Klick geht weiter.
		close_popover()

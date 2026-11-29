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
## set_saved_time(text)          z. B. "Gespeichert 23:10"; leer = ausgeblendet.
## set_locations(entries)        Einträge als String oder {"id", "name", "active"}; ab zwei Einträgen sichtbar, Signal location_selected(id).
## Signal help_requested         Knopf "?" (24 x 24).

const STYLE: GDScript = preload("res://scripts/ui/shell/ui_shell_style.gd")

signal help_requested
signal location_selected(id: String)

const HEIGHT: int = 32
const HELP_SIZE: int = 24
const PAD_LEFT: int = UiTokens.SPACE_12
const PAD_RIGHT: int = UiTokens.SPACE_16
const STATS_GAP: int = UiTokens.SPACE_24
## Reihenfolge der Zahlen.
const STAT_ORDER: Array[String] = ["credits", "people", "ships", "fuel"]
const PATH_SEPARATOR: String = "›"

var _path_parts: PackedStringArray = PackedStringArray()
var _path_box: HBoxContainer
var _stats_box: HBoxContainer
var _stat_texts: Dictionary = {}
var _saved_label: Label
var _locations_box: HBoxContainer
var _location_count: int = 0
var _help_button: Button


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
	row.add_child(_saved_label)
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
	_stat_texts.clear()
	for key: String in STAT_ORDER:
		var parts: Array[String] = _stat_parts(key, stats)
		if parts.is_empty():
			continue
		_stat_texts[key] = "%s %s" % [parts[0], parts[1]]
		var pair := HBoxContainer.new()
		pair.name = "Zahl_" + key
		pair.add_theme_constant_override("separation", UiTokens.SPACE_4)
		pair.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var number: Label = STYLE.label(parts[0], UiTokens.FONT_16, UiTokens.TEXT, true)
		number.name = "Wert"
		pair.add_child(number)
		var caption: Label = STYLE.label(parts[1], UiTokens.FONT_16, UiTokens.TEXT_MUTED)
		caption.name = "Wort"
		pair.add_child(caption)
		_stats_box.add_child(pair)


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

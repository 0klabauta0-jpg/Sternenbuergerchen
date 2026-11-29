class_name UiShellHeader
extends PanelContainer
## Kopfzeile des Rahmens (Paket O5a): Ortspfad links, Zahlen in der Mitte, Speicherzeit, Lagen-Umschalter, Hilfeknopf rechts.
## Alles im Code gebaut. Nur Werte aus UiTokens. Der Lagen-Umschalter ist bei höchstens einem Eintrag unsichtbar.
##
## set_location_path(parts)      z. B. ["Börner", "Asterholm", "Heimatbasis"]; Trenner "/", letzter Teil hell.
## set_stats(stats)              Schlüssel credits, people_base, people_away, ships_base, ships_away, fuel, fuel_max (alle freiwillig).
## set_saved_time(text)          z. B. "Gespeichert 23:10"; leer = ausgeblendet.
## set_locations(entries)        Einträge als String oder {"id", "name", "active"}; ab zwei Einträgen sichtbar, Signal location_selected(id).
## Signal help_requested         Knopf "Hilfe".

const STYLE: GDScript = preload("res://scripts/ui/shell/ui_shell_style.gd")

signal help_requested
signal location_selected(id: String)

## Höhe: Hauptknopf-Höhe plus Luft oben und unten.
const HEIGHT: int = UiTokens.H_PRIMARY + UiTokens.SPACE_8
## Reihenfolge und Beschriftung der Zahlen.
const STAT_ORDER: Array[String] = ["credits", "people", "ships", "fuel"]
const STAT_CAPTION: Dictionary = {"credits": "Credits", "people": "Personal", "ships": "Schiffe", "fuel": "Treibstoff"}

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
	add_theme_stylebox_override("panel", STYLE.box(UiTokens.SURFACE_1, UiTokens.LINE, 1, Vector4(UiTokens.SPACE_16, UiTokens.SPACE_4, UiTokens.SPACE_16, UiTokens.SPACE_4)))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", UiTokens.SPACE_16)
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
	_stats_box.add_theme_constant_override("separation", UiTokens.SPACE_16)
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
	_help_button.text = "Hilfe"
	_help_button.custom_minimum_size = Vector2(0, UiTokens.H_NORMAL)
	_help_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	STYLE.style_button(_help_button)
	_help_button.pressed.connect(func() -> void: help_requested.emit())
	row.add_child(_help_button)


func set_location_path(parts: PackedStringArray) -> void:
	_path_parts = parts
	STYLE.clear_children(_path_box)
	for i in parts.size():
		if i > 0:
			_path_box.add_child(STYLE.label("/", UiTokens.FONT_20, UiTokens.TEXT_DISABLED, true))
		var last: bool = i == parts.size() - 1
		_path_box.add_child(STYLE.label(parts[i], UiTokens.FONT_20, UiTokens.TEXT if last else UiTokens.TEXT_MUTED, true))


func path_text() -> String:
	return " / ".join(_path_parts)


## Fehlende Schlüssel = Zahl wird nicht gezeigt. Zeigt Beschriftung gedämpft, Zahl hell.
func set_stats(stats: Dictionary) -> void:
	STYLE.clear_children(_stats_box)
	_stat_texts.clear()
	for key: String in STAT_ORDER:
		var value_text: String = _stat_value_text(key, stats)
		if value_text.is_empty():
			continue
		_stat_texts[key] = value_text
		var pair := HBoxContainer.new()
		pair.add_theme_constant_override("separation", UiTokens.SPACE_4)
		pair.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pair.add_child(STYLE.label(String(STAT_CAPTION[key]), UiTokens.FONT_16, UiTokens.TEXT_MUTED))
		pair.add_child(STYLE.label(value_text, UiTokens.FONT_16, UiTokens.TEXT, true))
		_stats_box.add_child(pair)


## Angezeigter Zahlentext einer Kennung (credits, people, ships, fuel); leer, wenn nicht gesetzt.
func stat_text(key: String) -> String:
	return String(_stat_texts.get(key, ""))


func _stat_value_text(key: String, stats: Dictionary) -> String:
	match key:
		"credits":
			return "%d Cr" % int(stats["credits"]) if stats.has("credits") else ""
		"people":
			return _split_text(stats, "people_base", "people_away")
		"ships":
			return _split_text(stats, "ships_base", "ships_away")
		"fuel":
			if not stats.has("fuel"):
				return ""
			if stats.has("fuel_max"):
				return "%d / %d" % [int(stats["fuel"]), int(stats["fuel_max"])]
			return "%d" % int(stats["fuel"])
	return ""


func _split_text(stats: Dictionary, base_key: String, away_key: String) -> String:
	if not stats.has(base_key) and not stats.has(away_key):
		return ""
	return "%d Basis, %d weg" % [int(stats.get(base_key, 0)), int(stats.get(away_key, 0))]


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
		button.custom_minimum_size = Vector2(0, UiTokens.H_NORMAL)
		STYLE.style_button(button, UiTokens.SURFACE_3 if active else UiTokens.SURFACE_2, UiTokens.LINE)
		button.pressed.connect(func() -> void: location_selected.emit(id))
		_locations_box.add_child(button)
	_locations_box.visible = _location_count > 1


func locations_visible() -> bool:
	return _locations_box.visible


func help_button() -> Button:
	return _help_button

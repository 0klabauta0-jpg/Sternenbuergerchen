class_name UiShellIcons
extends RefCounted
## Strichzeichen des Rahmens (Paket O5a-2, Entwurf E1): einfarbige SVG-Dateien unter Assets/curated/ui_icons/, 24x24, Strich 1,6.
## Die Farbe kommt im Spiel über modulate (die Dateien sind weiß). Zugriff: UiShellIcons.get_icon("base").
##
## Leiste (gleiche Kennungen wie homebase_navigation_icons): jobs (Smart Mobile), base, build, workshop, inventory, data,
## personnel, squad, mission, service, map. Befehle: bewegen, einsteigen, aussteigen, ausruesten, pilot, schlafen, aufwecken,
## details, abbrechen. Klein: einklappen, ausklappen, schliessen, hilfe, stift, pfeil_unten.

const DIR: String = "res://Assets/curated/ui_icons/"
const RAIL_IDS: Array[String] = ["jobs", "base", "build", "workshop", "inventory", "data", "personnel", "squad", "mission", "service", "map"]
const COMMAND_IDS: Array[String] = ["bewegen", "einsteigen", "aussteigen", "ausruesten", "pilot", "schlafen", "aufwecken", "details", "abbrechen"]
const SMALL_IDS: Array[String] = ["einklappen", "ausklappen", "schliessen", "hilfe", "stift", "pfeil_unten", "haken", "kasse", "termine", "minus", "plus"]
## Sternkarte (Paket O9): Orbit, Treibstoff, Filter und Gueterzeichen der Ortsschilder.
const MAP_IDS: Array[String] = ["orbit", "treibstoff", "filter", "gut_erz", "gut_bergung", "gut_waffen", "gut_schiffsteile", "gut_waren"]
## Befehlsleiste Teil 3 (06.12.2026): Knopfreihen Feuer und Haltung (Strich 2,0 fuer 12 px), Anflugknoepfe (Strich 1,5).
const PARAMETER_IDS: Array[String] = ["feuer_halten", "feuer_antwort", "feuer_frei", "feuer_unterdruecken", "haltung_vorsichtig", "haltung_normal", "haltung_aggressiv", "anflug_tief", "anflug_normal", "anflug_steil"]

static var _cache: Dictionary = {}


static func all_ids() -> Array[String]:
	var ids: Array[String] = []
	ids.append_array(RAIL_IDS)
	ids.append_array(COMMAND_IDS)
	ids.append_array(SMALL_IDS)
	ids.append_array(MAP_IDS)
	ids.append_array(PARAMETER_IDS)
	return ids


## Null, wenn die Kennung unbekannt ist oder die Datei nicht geladen werden kann (z. B. vor dem Import).
static func get_icon(id: String) -> Texture2D:
	if id.is_empty():
		return null
	if _cache.has(id):
		return _cache[id] as Texture2D
	var path: String = DIR + id + ".svg"
	var texture: Texture2D = null
	if ResourceLoader.exists(path):
		texture = load(path) as Texture2D
	if texture != null:
		_cache[id] = texture
	return texture


## Bildfläche für ein Zeichen: Größe size, Farbe über modulate, fängt keine Mausereignisse.
static func icon_rect(id: String, size: int, color: Color) -> TextureRect:
	var rect := TextureRect.new()
	rect.texture = get_icon(id)
	rect.custom_minimum_size = Vector2(size, size)
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.modulate = color
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect

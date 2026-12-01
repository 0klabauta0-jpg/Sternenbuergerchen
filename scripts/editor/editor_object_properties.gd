extends RefCounted
## Schnittstelle Editor E2/E3 (28.11.2026): welche Eigenschaften ein gesetztes Objekt im Eigenschaftsfeld rechts zeigt.
## E2 (Bestücken) füllt die Schemas und das Lesen/Schreiben im VORHANDENEN Karten-/Szenarioformat.
## E3 (Oberfläche) baut das Eigenschaftsfeld und ruft nur diese drei Funktionen auf; Drehung und Höhe
## behandelt E3 selbst wie bisher.
##
## Ein Schema-Feld ist ein Dictionary:
##   {"key": String, "label": String (deutsch, echte Umlaute), "kind": "enum"|"int"|"float"|"text"|"bool",
##    "options": Array (nur bei enum: [{"value": Variant, "label": String}]), "default": Variant,
##    "min": float, "max": float (freiwillig, bei int/float)}
## Leeres Array = das Objekt hat keine Zusatz-Eigenschaften.
##
## E2-Ergänzungen (abwärtsverträglich, E3 darf sie ignorieren):
##   - bind(map_data, scenario): der Editor sagt einmal (nach Laden/Neu), in welche Karte und welches Szenario geschrieben wird.
##     Ohne bind() liefert read_values() Standardwerte und write_value() gibt false zurück.
##   - Schema-Feld "options_by": {"<Schlüssel eines anderen Feldes>": {"<Wert>": [Optionen]}} = Optionen hängen vom Wert eines anderen Feldes ab
##     (z. B. Kiste: "inhalt" je nach "art"). "options" enthält dann alle Möglichkeiten.
##   - Schema-Feld "options_source": "map_patrol_paths" = die Optionen sind die Patrouillenwege der gebundenen Karte (zur Laufzeit füllen,
##     get_patrol_path_options()).
##   - sync(): vor Speichern und Live-Test aufrufen (legt fehlende Anker an, räumt verwaiste auf).
##   - on_object_placed(tile) / on_object_removed(tile): beim Setzen/Löschen eines Objekts aufrufen.

const BESTUECKEN: GDScript = preload("res://scripts/editor/editor_bestuecken.gd")

static var _map_data: Object = null
static var _scenario: Object = null


static func bind(map_data: Object, scenario: Object) -> void:
	_map_data = map_data
	_scenario = scenario


static func unbind() -> void:
	_map_data = null
	_scenario = null


static func is_bound() -> bool:
	return _map_data != null and _scenario != null


## Ist genau diese Karte mit diesem Szenario gebunden? (Editor löst die Bindung beim Schliessen nur, wenn sie ihm gehört.)
static func is_bound_to(map_data: Object, scenario: Object) -> bool:
	return _map_data == map_data and _scenario == scenario


## Gleicht Karte und Szenario ab (siehe EditorBestuecken.sync). Ohne bind() passiert nichts.
static func sync() -> Dictionary:
	if not is_bound():
		return {"ok": false}
	return Dictionary(BESTUECKEN.call("sync", _map_data, _scenario))


static func on_object_placed(tile: Object) -> bool:
	if not is_bound() or tile == null:
		return false
	return bool(BESTUECKEN.call("ensure_anchor", _map_data, _scenario, tile))


static func on_object_removed(tile: Object) -> void:
	if not is_bound() or tile == null:
		return
	var type_key: String = String(tile.get("object_type_id")).strip_edges().to_lower()
	if not bool(BESTUECKEN.call("is_e2_type", type_key)):
		return
	BESTUECKEN.call("remove_object", _map_data, _scenario, tile)


static func get_schema(type_id: String) -> Array:
	var kind: String = String(BESTUECKEN.call("get_kind", type_id))
	match kind:
		"kiste":
			return [
				{"key": "art", "label": "Art", "kind": "enum", "options": BESTUECKEN.KISTE_ARTEN.duplicate(true), "default": "fund"},
				{
					"key": "inhalt", "label": "Inhalt", "kind": "enum",
					"options": _kiste_inhalt_options(), "default": "zufall",
					"options_by": {"art": {
						"fund": [{"value": "zufall", "label": "Zufallsfund wie in Windbruch"}],
						"munition": BESTUECKEN.AMMO_ITEMS.duplicate(true),
						"lager": BESTUECKEN.LAGER_ITEMS.duplicate(true),
						"fracht": BESTUECKEN.FRACHT_ITEMS.duplicate(true),
					}},
				},
				{"key": "menge", "label": "Menge", "kind": "int", "default": 1, "min": 1.0, "max": 99.0},
			]
		"bodenfund":
			return [
				{"key": "art", "label": "Art", "kind": "enum", "options": BESTUECKEN.BODENFUND_ARTEN.duplicate(true), "default": "waffe"},
				{
					"key": "gegenstand", "label": "Gegenstand", "kind": "enum",
					"options": _bodenfund_options(), "default": "rifle",
					"options_by": {"art": {
						"waffe": BESTUECKEN.WEAPON_ITEMS.duplicate(true),
						"ruestung": BESTUECKEN.ARMOR_ITEMS.duplicate(true),
						"munition": BESTUECKEN.AMMO_ITEMS.duplicate(true),
					}},
				},
				{"key": "menge", "label": "Menge", "kind": "int", "default": 1, "min": 1.0, "max": 99.0},
			]
		"gegnergruppe":
			return [
				{"key": "zahl", "label": "Zahl", "kind": "int", "default": 2, "min": 1.0, "max": float(BESTUECKEN.MAX_GROUP_SIZE)},
				{"key": "waffe", "label": "Waffe", "kind": "enum", "options": BESTUECKEN.WEAPON_ITEMS.duplicate(true), "default": "rifle"},
				{"key": "ruestung", "label": "Rüstung", "kind": "enum", "options": BESTUECKEN.ENEMY_ARMOR.duplicate(true), "default": "medium"},
				{"key": "verhalten", "label": "Verhalten", "kind": "enum", "options": BESTUECKEN.VERHALTEN.duplicate(true), "default": "wache"},
				{"key": "streife_weg", "label": "Streifenweg", "kind": "enum", "options": get_patrol_path_options(), "options_source": "map_patrol_paths", "default": ""},
			]
		"haendler":
			return [
				{"key": "art", "label": "Art (Ware)", "kind": "enum", "options": BESTUECKEN.BENIT_ITEMS.duplicate(true), "default": "a_benit"},
				{"key": "menge", "label": "Menge (Bestand)", "kind": "int", "default": 8, "min": 1.0, "max": 99.0},
			]
		"vorkommen":
			if not BESTUECKEN.fixed_vorkommen_item(type_id).is_empty():
				return [{"key": "menge", "label": "Menge", "kind": "int", "default": 8, "min": 1.0, "max": 99.0}]
			return [
				{"key": "art", "label": "Art", "kind": "enum", "options": BESTUECKEN.VORKOMMEN_ARTEN.duplicate(true), "default": "a_benit"},
				{"key": "menge", "label": "Menge", "kind": "int", "default": 8, "min": 1.0, "max": 99.0},
			]
	return []


## Die Patrouillenwege der gebundenen Karte als Optionen (mit leerem Eintrag = erster Weg der Karte).
static func get_patrol_path_options() -> Array:
	var options: Array = [{"value": "", "label": "(erster Weg der Karte)"}]
	if _map_data == null:
		return options
	var ids: Array = Dictionary(_map_data.call("get_patrol_paths")).keys()
	ids.sort()
	for id_variant in ids:
		options.append({"value": String(id_variant), "label": String(id_variant)})
	return options


static func read_values(tile: Object) -> Dictionary:
	if tile == null:
		return {}
	var type_key: String = String(tile.get("object_type_id")).strip_edges().to_lower()
	if not bool(BESTUECKEN.call("is_e2_type", type_key)):
		return {}
	if not is_bound():
		return _defaults(type_key)
	return Dictionary(BESTUECKEN.call("get_values", _map_data, _scenario, tile))


## Gibt true zurück, wenn der Wert gültig war und geschrieben wurde.
static func write_value(tile: Object, key: String, value: Variant) -> bool:
	if tile == null or not is_bound():
		return false
	var type_key: String = String(tile.get("object_type_id")).strip_edges().to_lower()
	if not bool(BESTUECKEN.call("is_e2_type", type_key)):
		return false
	return bool(BESTUECKEN.call("set_value", _map_data, _scenario, tile, key, value))


static func _defaults(type_key: String) -> Dictionary:
	var result: Dictionary = {}
	for field_variant in get_schema(type_key):
		var field: Dictionary = field_variant
		result[String(field.get("key", ""))] = field.get("default")
	return result


static func _kiste_inhalt_options() -> Array:
	var options: Array = [{"value": "zufall", "label": "Zufallsfund wie in Windbruch"}]
	options.append_array(BESTUECKEN.AMMO_ITEMS.duplicate(true))
	options.append_array(BESTUECKEN.LAGER_ITEMS.duplicate(true))
	options.append_array(BESTUECKEN.FRACHT_ITEMS.duplicate(true))
	return options


static func _bodenfund_options() -> Array:
	var options: Array = []
	options.append_array(BESTUECKEN.WEAPON_ITEMS.duplicate(true))
	options.append_array(BESTUECKEN.ARMOR_ITEMS.duplicate(true))
	options.append_array(BESTUECKEN.AMMO_ITEMS.duplicate(true))
	return options

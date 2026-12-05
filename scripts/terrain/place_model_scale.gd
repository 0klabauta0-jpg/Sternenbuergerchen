extends RefCounted
## Groesse der Ortsausstattung (place_presentation.props / structures) aus dem Katalog statt aus der Karte
## (docs/dev/model_scale_contract.md, Restplan Modellgroessen Teil 2 Schritt 1).
## Platzierung mit "field_metres": true: Modell in Metern; Weltfaktor = Platzierungsfaktor (scale bzw. model_scale,
## Vorgabe 1 = Katalogmass, Editorbereich 0,25-2,5) x metres_per_unit des Modells x UNITS_PER_METER.
## metres_per_unit: data/visual/place_model_metres.json, sonst der Schiffskatalog (model_path), sonst 1,0 (GLB in Metern).
## Ohne "field_metres" ist scale/model_scale Altbestand (fertiger Weltfaktor alter Karten und Checkpoint-Revisionen).
const FIELD_SCALE := preload("res://scripts/terrain/field_asset_scale.gd")
const CATALOG_PATH := "res://data/visual/place_model_metres.json"
const SHIPS_PATH := "res://data/frontier_ship_visual_catalog.json"

static var _metres: Dictionary = {}
static var _loaded := false


static func metres_per_unit(model_path: String) -> float:
	_load()
	return float(_metres.get(model_path, 1.0))


## Weltfaktor einer Platzierung. key = "scale" (props, Pfad "path") oder "model_scale" (structures, Pfad "model").
static func world_scale(spec: Dictionary, key: String = "scale", path_key: String = "path") -> float:
	var factor := float(spec.get(key, 1.0))
	if not bool(spec.get("field_metres", false)):
		return factor
	return factor * FIELD_SCALE.world_scale(metres_per_unit(String(spec.get(path_key, ""))))


static func reset_cache() -> void:
	_metres.clear()
	_loaded = false


static func _load() -> void:
	if _loaded:
		return
	_loaded = true
	var ships: Variant = _read(SHIPS_PATH).get("ships", {})
	if ships is Dictionary:
		for ship: Variant in Dictionary(ships).values():
			if ship is Dictionary and ship.has("model_path") and ship.has("metres_per_unit"):
				_metres[String(ship.model_path)] = float(ship.metres_per_unit)
	var models: Variant = _read(CATALOG_PATH).get("models", {})
	if models is Dictionary:
		for path: String in Dictionary(models):
			_metres[path] = float(Dictionary(models[path]).get("metres_per_unit", 1.0))


static func _read(path: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
	return parsed if parsed is Dictionary else {}

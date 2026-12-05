@tool
extends Node3D
## Editor E4: Vorschau eines Gebaeudemodells, aus den Katalogen gebaut statt mit Faktoren in der Szene
## (docs/dev/model_scale_contract.md, Restplan Modellgroessen Schritt 4). Die Szene traegt nur catalog_id; Modell,
## Groesse, Hoehenstauchung und Drehung kommen aus data/visual/editor_e4_modelle.json (Eintrag, Drehung) und der
## Groessenquelle des Spiels:
##  - Modelle der Aussenposten (Gebaeude, Frachtaufzug, Wohn-Pod der Relaisstation): outpost_structure_models.json,
##    metres_per_unit im Altmass (field_asset_scale.gd legacy_scale), Hoehenstauchung scale_y_factor.
##  - Modelle nur der Heimatbasis (Lager/Werkstatt, Treibstofftank): structure_model_overrides.json scale x K,
##    K = LEGACY_UNITS_PER_METER / HOME_UNITS_PER_METER (field_asset_scale.gd, physikalisches Verhaeltnis der Rahmen;
##    Restplan Teil 2 Punkt 6, vorher 0,8604 aus dem Wohn-Pod abgeleitet).
## Die Vorschau steht im alten Editormassstab (0,2908 je Meter); die Karte setzt sie mit ihrem Platzierungsfaktor.
## Der Knoten "Modell" wird nicht gespeichert (kein owner).
const REGISTRY_PATH := "res://data/visual/editor_e4_modelle.json"
const OUTPOSTS_PATH := "res://data/visual/outpost_structure_models.json"
const OVERRIDES_PATH := "res://data/visual/structure_model_overrides.json"
const FIELD_SCALE := preload("res://scripts/terrain/field_asset_scale.gd")
const MODEL_NODE := "Modell"

@export var catalog_id: String = "":
	set(value):
		catalog_id = value
		_build()


func _ready() -> void:
	_build()


func _build() -> void:
	if catalog_id.is_empty():
		return
	var old := get_node_or_null(MODEL_NODE)
	if old != null:
		if String(old.get_meta("catalog_id", "")) == catalog_id:
			return
		remove_child(old)
		old.queue_free()
	var spec := model_spec(catalog_id)
	var scene: PackedScene = null if spec.is_empty() else load(String(spec.get("model", ""))) as PackedScene
	var model: Node3D = null if scene == null else scene.instantiate() as Node3D
	if model == null:
		push_error("Editor-E4-Vorschau ohne Katalogmodell: %s" % catalog_id)
		return
	model.name = MODEL_NODE
	model.set_meta("catalog_id", catalog_id)
	model.transform = Transform3D(spec.basis, Vector3.ZERO)
	add_child(model)


## Modellpfad und Basis (Drehung x Skala) eines Registereintrags; leer, wenn Eintrag oder Groessenquelle fehlt.
static func model_spec(id: String) -> Dictionary:
	var entry := _entry(_read(REGISTRY_PATH).get("eintraege", []), "id", id)
	var model_path := String(entry.get("modell", ""))
	if model_path.is_empty():
		return {}
	var size := catalog_scale(model_path)
	if size == Vector2.ZERO:
		return {}
	# Die bisherigen Szenen drehen gegengleich zur Spielangabe (Editorebene mit gespiegelter z-Achse).
	var rotation := Basis(Vector3.UP, deg_to_rad(-float(entry.get("drehung_grad", 0.0))))
	return {"model": model_path, "basis": rotation * Basis.from_scale(Vector3(size.x, size.x * size.y, size.x))}


## (Faktor je Modelleinheit im Editormassstab, Hoehenstauchung) aus der Groessenquelle des Spiels.
static func catalog_scale(model_path: String) -> Vector2:
	var outposts := _read(OUTPOSTS_PATH)
	for entry: Dictionary in outposts.get("entries", []):
		var parts: Array = [entry]
		parts.append_array(entry.get("extras", []))
		for part: Dictionary in parts:
			if String(part.get("model", "")) == model_path and part.has("metres_per_unit"):
				return Vector2(FIELD_SCALE.legacy_scale(float(part.metres_per_unit)), float(part.get("scale_y_factor", 1.0)))
	var home := _entry(_read(OVERRIDES_PATH).get("entries", []), "model", model_path)
	if home.is_empty():
		return Vector2.ZERO
	return Vector2(float(home.get("scale", 0.0)) * home_to_editor_factor(), 1.0)


## K: Faktor der Heimatbasis (HOME_UNITS_PER_METER je Meter) -> Editormassstab (LEGACY_UNITS_PER_METER je Meter).
static func home_to_editor_factor() -> float:
	return FIELD_SCALE.LEGACY_UNITS_PER_METER / FIELD_SCALE.HOME_UNITS_PER_METER


static func _entry(entries: Array, key: String, value: String) -> Dictionary:
	for item in entries:
		if item is Dictionary and String(Dictionary(item).get(key, "")) == value:
			return item
	return {}


static func _read(path: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
	return parsed if parsed is Dictionary else {}

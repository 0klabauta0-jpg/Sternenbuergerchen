class_name StructureModelBlocking
extends RefCounted
## Begehbare und gesperrte Rechtecke (Ebene x/z, Meter) der neuen Gebaeudemodelle (data/visual/structure_model_overrides.json):
## walk_rects machen Felder begehbar (Innenraum eines Pods), block_rects sperren Waende/Grundrisse geschlossener Gebaeude,
## damit Figuren nicht durch Waende laufen oder in ein geschlossenes Gebaeude gehen.
## Gelesen von BaseInteriorNavigation (load_map: begehbar; Wegegraph: gesperrt). Bei "enabled": false passiert nichts.
const CONFIG_PATH: String = "res://data/visual/structure_model_overrides.json"
const SCALE := 4


static func _rects(key: String) -> Array[Rect2]:
	var result: Array[Rect2] = []
	if not FileAccess.file_exists(CONFIG_PATH):
		return result
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(CONFIG_PATH))
	if not parsed is Dictionary or not bool(Dictionary(parsed).get("enabled", false)):
		return result
	for entry_variant in Array(Dictionary(parsed).get("entries", [])):
		for raw_variant in Array(Dictionary(entry_variant).get(key, [])):
			var raw: Array = raw_variant
			if raw.size() == 4:
				result.append(Rect2(float(raw[0]), float(raw[1]), float(raw[2]), float(raw[3])))
	return result


## Bettvorlage der Wohncontainer (Kopien des alten Habitats), solange ein Pod das Habitat ersetzt; sonst leer.
static func container_template_beds() -> Array:
	var result: Array = []
	if not FileAccess.file_exists(CONFIG_PATH):
		return result
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(CONFIG_PATH))
	if not parsed is Dictionary or not bool(Dictionary(parsed).get("enabled", false)):
		return result
	for entry_variant in Array(Dictionary(parsed).get("entries", [])):
		var beds: Array = Array(Dictionary(entry_variant).get("container_template_beds", []))
		if not beds.is_empty():
			return beds.duplicate(true)
	return result


static func _config() -> Dictionary:
	if not FileAccess.file_exists(CONFIG_PATH):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(CONFIG_PATH))
	if not parsed is Dictionary or not bool(Dictionary(parsed).get("enabled", false)):
		return {}
	return parsed


## Platzierung eines Gebaeudemodells in der Ebene, dieselbe Rechnung wie StructureModelOverrides.build:
## Mitte des ersetzten Bestandsgebaeudes (mode=replace) oder des Bauplatzes (site), plus offset, Drehung, Skala.
## Ursprung INF, wenn Gebaeude oder Bauplatz im Layout fehlen.
static func entry_transform(layout: Dictionary, entry: Dictionary) -> Transform3D:
	var center := Vector2.INF
	if String(entry.get("mode", "additional")) == "replace":
		for asset_variant in Array(layout.get("assets", [])):
			var asset: Dictionary = asset_variant
			if String(asset.get("id", "")) == String(entry.get("replaces", "")):
				var plane: Array = asset.get("plane", [0, 0])
				center = Vector2(float(plane[0]), float(plane[1]))
	else:
		for area_variant in Array(layout.get("expansion_areas", [])):
			var area: Dictionary = area_variant
			if String(area.get("id", "")) == String(entry.get("site", "")):
				var grid: Array = area.get("grid", [0, 0])
				center = Vector2((float(grid[0]) + float(grid[1]) * 0.5) / SCALE, float(grid[1]) * sqrt(3.0) * 0.5 / SCALE)
	if center == Vector2.INF:
		return Transform3D(Basis.IDENTITY, Vector3.INF)
	var offset: Array = entry.get("offset", [0, 0, 0])
	var basis := Basis(Vector3.UP, deg_to_rad(float(entry.get("rotation_y_deg", 0.0)))).scaled(Vector3.ONE * float(entry.get("scale", 1.0)))
	return Transform3D(basis, Vector3(center.x + float(offset[0]), float(offset[1]), center.y + float(offset[2])))


## Punkt im Modellrahmen (Blender x rechts, y hinten; wie alle *_model-Masse) in Weltkoordinaten.
static func model_point(placement: Transform3D, model_xy: Array, model_z: float = 0.0) -> Vector3:
	return placement * Vector3(float(model_xy[0]), model_z, -float(model_xy[1]))


## Eingaenge der Gebaeudemodelle (entrance_model): Aussenkante der Schwelle bzw. Rampenfuss in der Ebene und die
## Richtung nach draussen, mit dem Modell verschoben und gedreht. Schluessel = Kennung des ersetzten Bestandsgebaeudes
## (bei mode=additional die Eintragskennung). Wege und Pruefer lesen nur hier.
static func entrances(layout: Dictionary) -> Dictionary:
	var result: Dictionary = {}
	for entry_variant in Array(_config().get("entries", [])):
		var entry: Dictionary = entry_variant
		var raw: Array = entry.get("entrance_model", [])
		if raw.size() != 2:
			continue
		var placement := entry_transform(layout, entry)
		if not placement.origin.is_finite():
			continue
		var point := model_point(placement, raw)
		var outward_raw: Array = entry.get("entrance_outward_model", [0.0, -1.0])
		var outward := (placement.basis * Vector3(float(outward_raw[0]), 0.0, -float(outward_raw[1]))).normalized()
		var key := String(entry.get("replaces", "")) if String(entry.get("mode", "additional")) == "replace" else String(entry.get("id", ""))
		result[key] = {"point": Vector2(point.x, point.z), "outward": Vector2(outward.x, outward.z), "entry_id": String(entry.get("id", ""))}
	return result


## Betten eines Gebaeudemodells (bed_model, bed_top_model, bed_ids, bed_head_yaw_model): Matratzenmitte,
## Matratzenoberkante und Richtung zum Kopfende aus der Modelllage. So folgen die Schlaeferposen dem Modell.
static func _apply_model_beds(layout: Dictionary, config: Dictionary) -> void:
	var beds: Array = layout.get("beds", [])
	for entry_variant in Array(config.get("entries", [])):
		var entry: Dictionary = entry_variant
		var ids: Array = entry.get("bed_ids", [])
		var centers: Array = entry.get("bed_model", [])
		if ids.is_empty() or ids.size() != centers.size():
			continue
		var placement := entry_transform(layout, entry)
		if not placement.origin.is_finite():
			continue
		var surface: float = model_point(placement, [0.0, 0.0], float(entry.get("bed_top_model", 0.0))).y
		var yaw: float = deg_to_rad(float(entry.get("rotation_y_deg", 0.0))) + float(entry.get("bed_head_yaw_model", 0.0))
		for index in ids.size():
			var center := model_point(placement, centers[index])
			for bed_variant in beds:
				var bed: Dictionary = bed_variant
				if String(bed.get("id", "")) != String(ids[index]):
					continue
				bed["sleep_plane"] = [center.x, center.z]
				bed["surface_y"] = surface
				bed["rotation_y"] = yaw
				bed["visual_kind"] = String(entry.get("bed_visual_kind", "pod_bed"))
				bed.erase("sleep_y")


## Terminal-Lagen als Ueberlagerung beim Laden des Layouts (terminal_overrides): bestehende Eintraege wandern,
## mit new=true wird ein Eintrag angelegt. Die Karte selbst bleibt unveraendert.
static func apply_to_layout(layout: Dictionary) -> void:
	if not FileAccess.file_exists(CONFIG_PATH):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(CONFIG_PATH))
	if not parsed is Dictionary or not bool(Dictionary(parsed).get("enabled", false)):
		return
	_apply_model_beds(layout, parsed)
	var terminals: Array = layout.get("terminals", [])
	for raw_variant in Array(Dictionary(parsed).get("terminal_overrides", [])):
		var raw: Dictionary = raw_variant
		var plane: Array = raw.get("plane", [])
		if plane.size() != 2:
			continue
		var row := roundi(float(plane[1]) * SCALE / (sqrt(3.0) * 0.5))
		var column := roundi(float(plane[0]) * SCALE - float(row) * 0.5)
		var target: Dictionary = {}
		for terminal_variant in terminals:
			if String(Dictionary(terminal_variant).get("id", "")) == String(raw.get("id", "")):
				target = terminal_variant
		if target.is_empty():
			if not bool(raw.get("new", false)):
				continue
			target = {"id": String(raw.get("id", "")), "title": String(raw.get("title", raw.get("id", ""))), "enabled": true}
			terminals.append(target)
		target["grid"] = [column, row]
		target["model_anchor_plane"] = [float(plane[0]), float(plane[1])]
	layout["terminals"] = terminals


static func blocked_rects() -> Array[Rect2]:
	return _rects("block_rects")


static func walkable_rects() -> Array[Rect2]:
	return _rects("walk_rects")


## The origin belongs to the actual tile, not a process-global grid coordinate.
## Metadata is transient; model rules reconstruct it whenever the map is loaded.
const META_ORIGINALLY_BLOCKED := "base_structure_originally_blocked"


static func was_made_walkable(tile: Variant) -> bool:
	return is_instance_valid(tile) and bool(tile.get_meta(META_ORIGINALLY_BLOCKED, false))


## Vor der Registrierung der Karte im Wegegraph: Felder in walk_rects begehbar machen.
static func apply_to_map(map) -> void:
	for rect: Rect2 in walkable_rects():
		var low_y := floori(rect.position.y * SCALE / (sqrt(3.0) * 0.5)) - 1
		var high_y := ceili(rect.end.y * SCALE / (sqrt(3.0) * 0.5)) + 1
		for y in range(low_y, high_y + 1):
			var low_x := floori(rect.position.x * SCALE - float(y) * 0.5) - 1
			var high_x := ceili(rect.end.x * SCALE - float(y) * 0.5) + 1
			for x in range(low_x, high_x + 1):
				var tile = map.get_tile_at_grid(Vector2i(x, y))
				if tile == null:
					continue
				var plane := Vector2((float(x) + float(y) * 0.5) / SCALE, float(y) * sqrt(3.0) * 0.5 / SCALE)
				if rect.has_point(plane):
					if not tile.walkable:
						tile.set_meta(META_ORIGINALLY_BLOCKED, true)
					tile.walkable = true
					tile.blocks_los = false

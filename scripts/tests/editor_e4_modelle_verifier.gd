extends SceneTree
## Editor E4: erste Runde neuer Modelle in der Palette (Gebäude, Landepad, Bodenstationen), kopflos.
## Prüft: Katalog und Gruppen, Hüllen gegen die Spielquellen (structure_model_overrides.json, outpost_structure_models.json),
## Modelle und Dreiecke, Setzen über die Katalog-API auf einer kleinen Testkarte, Speichern, Neuladen, 3D-Ansicht
## (Unterkante auf Feldhöhe, Höhen im Menschenmaß), gesperrte Felder, Wegsuche um die Gebäude, Sichtsperre.
## Ausgabe: je Prüfung "ok" oder "FAIL", am Ende EDITOR_E4_MODELLE passed=.. failed=.. und PASS oder FAIL.
const MAP: GDScript = preload("res://scripts/terrain/terrain_map_data.gd")
const VIEW: GDScript = preload("res://scripts/terrain/terrain_map_3d_view.gd")
const CATALOG: GDScript = preload("res://scripts/terrain/terrain_tile_catalog.gd")
const BUILDINGS: GDScript = preload("res://scripts/editor/building_layout_authoring.gd")
const HEX: GDScript = preload("res://scripts/terrain/hex_grid.gd")
const FIELD_SCALE: GDScript = preload("res://scripts/terrain/field_asset_scale.gd")
const E4_MODEL: GDScript = preload("res://scripts/terrain/editor_e4_catalog_model.gd")
const REGISTRY_PATH := "res://data/visual/editor_e4_modelle.json"
const OUTPOSTS_PATH := "res://data/visual/outpost_structure_models.json"
const OVERRIDES_PATH := "res://data/visual/structure_model_overrides.json"
const NAV_PATH := "res://maps/base_interior_navigation.json"
const TESTMAP_PATH := "res://maps/editor_e4_testkarte.json"
const TESTMAP_SIZE := Vector2i(40, 24)
const GROUND_TOLERANCE := 0.06
const HULL_TOLERANCE := 0.002

var passed := 0
var failed := 0
var registry: Dictionary = {}
var outposts: Dictionary = {}
var overrides: Dictionary = {}
var nav: Dictionary = {}
var catalog: RefCounted
var ratio: float = 0.0  # Einheiten je echtem Meter (Spielfigur / 1,8 m)


func _init() -> void:
	call_deferred("_run")


func _check(value: bool, label: String) -> void:
	if value:
		passed += 1
		print("ok: ", label)
	else:
		failed += 1
		print("FAIL: ", label)


func _json(path: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return Dictionary(parsed) if parsed is Dictionary else {}


func _entry_by_id(entries: Array, id: String) -> Dictionary:
	for entry in entries:
		if String(Dictionary(entry).get("id", "")) == id:
			return Dictionary(entry)
	return {}


func _bounds(node: Node) -> AABB:
	var result := AABB()
	var first := true
	for n in node.find_children("*", "MeshInstance3D", true, false):
		var m := n as MeshInstance3D
		if m.mesh == null:
			continue
		var a: AABB = m.global_transform * m.get_aabb()
		result = a if first else result.merge(a)
		first = false
	return result


func _tris(node: Node) -> int:
	var total := 0
	for n in node.find_children("*", "MeshInstance3D", true, false):
		var m := n as MeshInstance3D
		if m.mesh != null:
			total += m.mesh.get_faces().size() / 3
	return total


func _figure_ratio() -> float:
	var scene := load("res://Assets/kenney_space-kit/Models/GLTF format/astronautA.glb") as PackedScene
	if scene == null:
		return 0.0
	var node := scene.instantiate() as Node3D
	root.add_child(node)
	var h := _bounds(node).size.y * float(VIEW.UNIT_MODEL_SCALE)
	node.queue_free()
	return h / float(registry.get("einheiten", {}).get("figur_m", 1.8))


## Hülle (x0, z0, x1, z1 in Einheiten, relativ zur Modellmitte) aus den SPIELQUELLEN, nicht aus dem Katalog.
func _hull_from_game(entry: Dictionary) -> Array:
	var source: Dictionary = entry.get("footprint_quelle", {})
	var kind := String(source.get("art", ""))
	if kind == "footprint_m*scale":
		var o: Dictionary = _entry_by_id(outposts.get("entries", []), String(source.get("eintrag", "")))
		var f: Array = o.get("footprint_m", [0, 0])
		var s: float = FIELD_SCALE.legacy_scale(float(o.get("metres_per_unit", 1.0)))
		var rot: float = deg_to_rad(float(o.get("rotation_y_deg", 0.0)))
		var basis := Basis(Vector3.UP, rot)
		var x0 := INF
		var x1 := -INF
		var z0 := INF
		var z1 := -INF
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				var p: Vector3 = basis * Vector3(float(f[0]) * 0.5 * s * sx, 0.0, float(f[1]) * 0.5 * s * sz)
				x0 = minf(x0, p.x)
				x1 = maxf(x1, p.x)
				z0 = minf(z0, p.z)
				z1 = maxf(z1, p.z)
		return [x0, z0, x1, z1]
	# Heimatbasis: Vereinigung der block_rects, relativ zur Modellmitte, mal K
	var e: Dictionary = _entry_by_id(overrides.get("entries", []), String(source.get("eintrag", "")))
	var u := Rect2()
	var first := true
	for r in e.get("block_rects", []):
		var rect := Rect2(float(r[0]), float(r[1]), float(r[2]), float(r[3]))
		u = rect if first else u.merge(rect)
		first = false
	var anchor: Array = source.get("anker", [0, 0])
	var off: Array = source.get("anker_versatz", [0, 0, 0])
	var cx: float = float(anchor[0]) + float(off[0])
	var cz: float = float(anchor[1]) + float(off[2])
	var k: float = _home_hull_factor(entry, e)
	return [(u.position.x - cx) * k, (u.position.y - cz) * k, (u.end.x - cx) * k, (u.end.y - cz) * k]


## Heimatbasis-Sperrrechtecke -> Editorhuelle: Faktor der Vorschau / Faktor der Heimatbasis. Lager und Tank: K
## (field_asset_scale.gd); Wohn-Pod: Vorschau im Einsatzmass 3,4 / 4,5 (Restplan Teil 2), die Huelle folgt dem Modell.
func _home_hull_factor(registry_entry: Dictionary, home_entry: Dictionary) -> float:
	var preview: Vector2 = E4_MODEL.catalog_scale(str(registry_entry.get("modell", "")))
	var home_scale := float(home_entry.get("scale", 0.0))
	return preview.x / home_scale if home_scale > 0.0 else E4_MODEL.home_to_editor_factor()


func _nav_asset_plane(asset_id: String) -> Array:
	for a in Dictionary(nav.get("homebase_exploration", {})).get("assets", []):
		if String(Dictionary(a).get("id", "")) == asset_id:
			return Dictionary(a).get("plane", [0, 0])
	return [0, 0]


func _run() -> void:
	registry = _json(REGISTRY_PATH)
	outposts = _json(OUTPOSTS_PATH)
	overrides = _json(OVERRIDES_PATH)
	nav = _json(NAV_PATH)
	catalog = CATALOG.call("load_from_file")
	_check(not registry.is_empty() and Array(registry.get("eintraege", [])).size() == 10, "Register data/visual/editor_e4_modelle.json hat zehn Einträge")
	ratio = _figure_ratio()
	print("INFO Spielfigur: %.4f Einheiten je echtem Meter (1,8 m); ein Hexfeld = %.2f m nach der Figur" % [ratio, 1.0 / maxf(ratio, 0.0001)])
	_check(absf(ratio - float(registry.get("einheiten", {}).get("einheiten_je_modellmeter", 0.0))) <= 0.002, "Faktor je Meter im Register = Figur/1,8 m (%.4f)" % ratio)
	_phase_data()
	await _phase_map_and_view()
	var ok := failed == 0
	print("EDITOR_E4_MODELLE passed=%d failed=%d" % [passed, failed])
	print("PASS" if ok else "FAIL")
	quit(0 if ok else 1)


# ------------------------------------------------------------------ Daten, Hüllen, Modelle

func _phase_data() -> void:
	var building_catalog: Dictionary = _json("res://data/frontier_building_visual_catalog.json")
	var mapping: Dictionary = Dictionary(_json("res://data/terrain_3d_asset_mapping.json").get("models", {}))
	var group_ids: Array = []
	for g in catalog.call("get_palette_groups"):
		group_ids.append(String(Dictionary(g).get("group_id", "")))
	_check(group_ids.has("bodenstationen"), "Gruppe Bodenstationen steht im Katalog")
	_check(String(Dictionary(catalog.call("get_palette_groups").filter(func(g): return String(Dictionary(g).get("group_id", "")) == "bodenstationen")[0]).get("display_name", "")) == "Bodenstationen", "Gruppe heißt Bodenstationen")
	for entry_variant in registry.get("eintraege", []):
		var entry: Dictionary = entry_variant
		var id := String(entry.get("id", ""))
		var type_entry: Dictionary = catalog.call("get_type", id)
		_check(not type_entry.is_empty() and String(type_entry.get("palette_group", "")) == String(entry.get("gruppe", "?")) and bool(type_entry.get("palette_visible", true)), "%s: Katalogeintrag in Gruppe %s" % [id, String(entry.get("gruppe", ""))])
		_check(String(type_entry.get("display_name", "")) == String(entry.get("anzeige", "?")) and String(type_entry.get("display_name", "")) != "", "%s: Anzeigename \"%s\"" % [id, String(type_entry.get("display_name", ""))])
		var tex := String(type_entry.get("texture_path", ""))
		_check(tex != "" and ResourceLoader.exists(tex), "%s: Vorschaubild vorhanden" % id)
		var scene_path := str(entry.get("szene", "")) if entry.get("szene") != null else ""
		var model_path := str(entry.get("modell", "")) if entry.get("modell") != null else ""
		if String(entry.get("gruppe", "")) == "gebaeude":
			_check(building_catalog.has(id) and String(Dictionary(building_catalog.get(id, {})).get("model_path", "")) == scene_path, "%s: Gebäudekatalog verweist auf die Szene" % id)
			_check(not mapping.has(id), "%s: nicht doppelt im Objekt-Mapping (Weg ist der Gebäudekatalog)" % id)
		else:
			var m: Dictionary = mapping.get(id, {})
			var wanted := scene_path if scene_path != "" else model_path
			_check(String(m.get("model_path", "")) == wanted and ResourceLoader.exists(wanted), "%s: Objekt-Mapping zeigt auf vorhandenes Modell" % id)
			_check(not building_catalog.has(id), "%s: nicht doppelt im Gebäudekatalog" % id)
		_check(bool(catalog.call("is_object_layer_type", id)), "%s: Platzierungsebene Objekt" % id)
		var budget: Dictionary = entry.get("poly_budget_hint", {})
		_check(budget.has("soll") and budget.has("ist") and budget.get("ist") != null, "%s: poly_budget_hint hat Soll-Feld und Ist-Wert" % id)
		# Hülle gegen die Spielquelle
		if String(entry.get("gruppe", "")) == "gebaeude":
			var spec: Dictionary = building_catalog.get(id, {})
			var hull: Array = _hull_from_game(entry)
			var lo: Array = spec.get("min", [0, 0, 0])
			var hi: Array = spec.get("max", [0, 0, 0])
			var same: bool = absf(float(lo[0]) - hull[0]) <= HULL_TOLERANCE and absf(float(lo[2]) - hull[1]) <= HULL_TOLERANCE and absf(float(hi[0]) - hull[2]) <= HULL_TOLERANCE and absf(float(hi[2]) - hull[3]) <= HULL_TOLERANCE
			_check(same, "%s: Hülle im Gebäudekatalog = Hülle aus der Spielquelle %s (x %.3f..%.3f, z %.3f..%.3f)" % [id, String(Dictionary(entry.get("footprint_quelle", {})).get("datei", "")).get_file(), float(lo[0]), float(hi[0]), float(lo[2]), float(hi[2])])
			_check(String(Dictionary(spec).get("footprint_source", "")) == String(Dictionary(entry.get("footprint_quelle", {})).get("datei", "x")).get_file() + "#" + String(Dictionary(entry.get("footprint_quelle", {})).get("eintrag", "")), "%s: Katalog nennt die Footprint-Quelle" % id)
	# Modelle laden, Unterkante, Höhe, Maßstab, Dreiecke
	var building_ids: Array = []
	for entry_variant in registry.get("eintraege", []):
		var entry: Dictionary = entry_variant
		var id := String(entry.get("id", ""))
		var scene_path := str(entry.get("szene", "")) if entry.get("szene") != null else ""
		if scene_path == "":
			scene_path = str(entry.get("modell", ""))
		var scene := load(scene_path) as PackedScene
		_check(scene != null, "%s: Szene/Modell lädt (%s)" % [id, scene_path.get_file()])
		if scene == null:
			continue
		var node := scene.instantiate() as Node3D
		root.add_child(node)
		var box := _bounds(node)
		_check(box.size.y > 0.01, "%s: hat Netze (Höhe %.3f Einheiten)" % [id, box.size.y])
		_check(absf(box.position.y) <= 0.03, "%s: Modell-Unterkante liegt auf y=0 (%.4f)" % [id, box.position.y])
		var h_m := box.size.y / ratio
		var rng: Variant = entry.get("hoehe_soll_m")
		if rng is Array:
			_check(h_m >= float(rng[0]) and h_m <= float(rng[1]), "%s: Höhe %.2f m liegt im Spielbereich %.1f bis %.1f m" % [id, h_m, float(rng[0]), float(rng[1])])
		if String(entry.get("gruppe", "")) == "gebaeude":
			var spec: Dictionary = building_catalog.get(id, {})
			var hi: Array = spec.get("max", [0, 0, 0])
			_check(absf(float(hi[1]) - box.end.y) <= 0.01, "%s: Hüllenhöhe %.3f = Modellhöhe %.3f" % [id, float(hi[1]), box.end.y])
			var model_node := node.get_node_or_null("Modell") as Node3D
			var sx := model_node.basis.x.length() if model_node != null else 0.0
			var sy := model_node.basis.y.length() if model_node != null else 0.0
			var want: Vector2 = E4_MODEL.catalog_scale(str(entry.get("modell", "")))
			_check(absf(sx - want.x) <= 0.0005 and absf(sy - sx * float(entry.get("hoehenstauchung", 1.0))) <= 0.0005 and is_equal_approx(want.y, float(entry.get("hoehenstauchung", 1.0))), "%s: Szenenfaktor %.4f (Höhe %.4f) = Katalog (Szene ohne eigenen Faktor)" % [id, sx, sy])
			if Dictionary(entry.get("footprint_quelle", {})).get("art", "") == "footprint_m*scale":
				var o: Dictionary = _entry_by_id(outposts.get("entries", []), String(entry.footprint_quelle.eintrag))
				_check(absf(sx - ratio) <= 0.002 and absf(sx - FIELD_SCALE.legacy_scale(float(o.get("metres_per_unit", -1.0)))) <= 0.0005, "%s: Maßstab %.4f = Figur/1,8 m (%.4f) = Außenposten-Daten" % [id, sx, ratio])
			building_ids.append(id)
		var tris := _tris(node)
		var ist_value: Variant = Dictionary(entry.get("poly_budget_hint", {})).get("ist")
		var ist: int = int(ist_value) if ist_value != null else -1
		_check(tris == ist, "%s: gezählte Dreiecke %d = poly_budget_hint.ist %d (Soll: %s)" % [id, tris, ist, str(entry.get("poly_budget_hint", {}).get("soll"))])
		if id == "e4_landepad_klein":
			var pad_size: Array = Array(outposts.get("entries", [])[0].get("extras", [])[1].get("size", [0, 0]))
			var pad_script = load("res://scripts/terrain/editor_e4_pad_prop.gd")
			_check(box.size.x >= float(pad_script.SIZE.x) - 0.01 and box.size.x <= float(pad_script.SIZE.x) + 1.2 and absf(float(pad_script.SIZE.x) - float(pad_size[0])) < 0.0001 and absf(float(pad_script.SIZE.y) - float(pad_size[1])) < 0.0001, "Landepad: Größe %.1f x %.1f = Außenposten-Pad %s, Modellbreite %.2f (Rampe zusätzlich)" % [pad_script.SIZE.x, pad_script.SIZE.y, str(pad_size), box.size.x])
			_check(absf(float(pad_script.DECK_TOP) - float(outposts.get("entries", [])[0].get("extras", [])[1].get("deck_top", -1.0))) <= 0.0001 and box.size.y <= 0.06, "Landepad: Deck flach (%.3f hoch) wie im Spiel" % box.size.y)
		node.queue_free()
	# Templer-Posten: Spielhöhe 9 bis 12 m (Grafik 1, 27.11.: 11 m); Björns Richtwert "etwa 9 m" liegt darunter
	var templer: Dictionary = _entry_by_id(registry.get("eintraege", []), "aussenposten_templer_posten_01")
	print("INFO Templer-Posten wirkt %.2f m hoch (Spiel: scale_y_factor 0,82 seit Grafik 1; Vorgabe E4 war 8 bis 10 m)" % float(templer.get("hoehe_m", 0.0)))
	# Frachtcontainer (Paket 1) zum Vergleich des Maßstabs
	var container := load("res://Assets/curated/frachtcontainer_20261128/frachtcontainer_01.glb") as PackedScene
	if container != null:
		var cn := container.instantiate() as Node3D
		root.add_child(cn)
		var cm: float = float(mapping.get("aussenposten_frachtcontainer_01", {}).get("scale", 1.0))
		print("INFO Beobachtung: Frachtcontainer (Paket 1, Mapping-scale %.1f) ist %.2f Einheiten lang = %.1f m nach der Figur (Modell 6 m)" % [cm, _bounds(cn).size.x * cm, _bounds(cn).size.x * cm / ratio])
		cn.queue_free()
	# Bodenkacheln: zehn Dateien, ohne 02, im Code verdrahtet
	var tiles: Array = Dictionary(registry.get("bodenkacheln", {})).get("kacheln", [])
	_check(tiles.size() == 10, "Bodenkacheln: zehn im Register (ohne 02)")
	var art_profile = load("res://scripts/terrain/frontier_art_profile.gd")
	var files: Dictionary = art_profile.GROUND_TILE_FILES
	var all_wired := true
	for t in tiles:
		var td: Dictionary = t
		all_wired = all_wired and ResourceLoader.exists("res://art/ground_tiles_20261124/" + String(td.get("datei", ""))) and String(files.get(String(td.get("uniform", "")), "")) == String(td.get("datei", "?"))
		all_wired = all_wired and not String(td.get("datei", "")).begins_with("boden_02")
	_check(all_wired, "Bodenkacheln: jede Datei vorhanden und im Frontier-Profil unter derselben Uniform verdrahtet (Weg des Spiels, keine Doppelung)")
	_check(files.size() == tiles.size() and not files.values().any(func(f): return String(f).begins_with("boden_02")), "Bodenkacheln: Profil kennt genau diese zehn")
	# Deckung und Bodenstationen
	var deck: Dictionary = Dictionary(registry.get("deckung", {})).get("vorhanden", {})
	var deck_ok := true
	for type_id in deck:
		deck_ok = deck_ok and int(Dictionary(catalog.call("get_type", String(type_id))).get("cover_value", -1)) == int(deck[type_id])
	_check(deck_ok, "Deckungswerte der vorhandenen Requisiten im Katalog wie im Register")
	var solar: Dictionary = catalog.call("get_type", "bodenstation_solaranlage_01")
	var tank: Dictionary = catalog.call("get_type", "bodenstation_tankpaar_01")
	_check(int(solar.get("cover_value", 0)) == 45 and not bool(solar.get("blocks_los", true)) and not bool(solar.get("walkable", true)), "Solaranlage: Deckung 45, keine Sichtsperre, nicht begehbar")
	_check(int(tank.get("cover_value", 0)) == 70 and bool(tank.get("blocks_los", false)) and not bool(tank.get("walkable", true)), "Tankpaar: Deckung 70, Sichtsperre, nicht begehbar")
	var pad: Dictionary = catalog.call("get_type", "e4_landepad_klein")
	_check(bool(pad.get("walkable", false)) and not bool(pad.get("blocks_los", true)) and int(pad.get("cover_value", -1)) == 0, "Landepad: begehbar, keine Sichtsperre, keine Deckung (wie im Spiel)")


# ------------------------------------------------------------------ Karte, Speichern, 3D, Wege

var _placements: Dictionary = {}  # id -> {grid, building_id}
var _object_cells: Dictionary = {}  # id -> Vector2i


func _grid_for_plane(x: float, z: float) -> Vector2i:
	return HEX.round_axial(HEX.plane_to_axial(Vector2(x, z)))


func _phase_map_and_view() -> void:
	var map = MAP.call("create_empty", "editor_e4_testkarte", TESTMAP_SIZE, Vector2.ZERO, 64.0, 32.0, 3, "hex_axial_v1")
	var targets: Dictionary = {
		"aussenposten_muellers_farm_01": Vector2(10.0, 5.2),
		"aussenposten_shady_lab_01": Vector2(21.0, 5.2),
		"aussenposten_templer_posten_01": Vector2(31.5, 5.2),
		"basis_home_pod_4k_01": Vector2(11.0, 13.0),
		"basis_lager_werkstatt_01": Vector2(21.0, 13.0),
		"basis_treibstofftank_01": Vector2(28.5, 13.0),
		"basis_frachtaufzug_01": Vector2(33.5, 13.0),
	}
	# Gebäude über dieselbe Schnittstelle wie der Editor (request_building_operation -> BUILDINGS.plan/apply)
	for id in targets:
		var grid: Vector2i = _grid_for_plane(targets[id].x, targets[id].y)
		var plan: Dictionary = BUILDINGS.plan(map, "place", {"asset_id": id, "grid": grid, "scale": 1.0, "rotation_degrees": 0.0})
		_check(bool(plan.get("ok", false)), "setzen %s auf %s: %s" % [id, str(grid), str(plan.get("error", "ok"))])
		if bool(plan.get("ok", false)):
			BUILDINGS.apply(map, plan)
			_placements[id] = {"grid": grid, "building_id": String(plan.get("building_id", ""))}
	# Objekte über den Katalog (apply_type_to_tile wie die Palette)
	var objects: Dictionary = {
		"e4_landepad_klein": _grid_for_plane(15.0, 19.0),
		"bodenstation_solaranlage_01": _grid_for_plane(21.0, 19.0),
		"bodenstation_tankpaar_01": _grid_for_plane(27.0, 19.0),
		"aussenposten_barriere_01": _grid_for_plane(32.0, 19.0),
	}
	for id in objects:
		var tile = map.call("get_tile_at_grid", objects[id])
		_check(tile != null and bool(catalog.call("apply_type_to_tile", tile, id)) and String(tile.object_type_id) == id, "setzen %s (Objekt)" % id)
		_object_cells[id] = objects[id]
	# Facts der Objekte
	var solar_tile = map.call("get_tile_at_grid", objects["bodenstation_solaranlage_01"])
	var pad_tile = map.call("get_tile_at_grid", objects["e4_landepad_klein"])
	var tank_tile = map.call("get_tile_at_grid", objects["bodenstation_tankpaar_01"])
	_check(not bool(solar_tile.walkable) and int(solar_tile.cover_value) == 45 and not bool(solar_tile.blocks_los), "Karte: Solaranlage sperrt, Deckung 45, Sicht frei")
	_check(not bool(tank_tile.walkable) and int(tank_tile.cover_value) == 70 and bool(tank_tile.blocks_los), "Karte: Tankpaar sperrt, Deckung 70, Sichtsperre")
	_check(bool(pad_tile.walkable) and not bool(pad_tile.blocks_los), "Karte: Landepad begehbar, Sicht frei")
	# Speichern, Neuladen, Vergleichen
	var saved: int = map.call("save_to_file", TESTMAP_PATH)
	_check(saved == OK, "Testkarte gespeichert (%s)" % TESTMAP_PATH)
	var loaded = MAP.call("load_from_file", TESTMAP_PATH)
	_check(loaded != null and not bool(loaded.call("has_load_issue")), "Testkarte lädt neu ohne Fehler")
	if loaded == null:
		return
	var diffs := 0
	for t in map.call("get_tiles"):
		var u = loaded.call("get_tile_at_grid", t.grid_position)
		if u == null or String(u.object_type_id) != String(t.object_type_id) or bool(u.walkable) != bool(t.walkable) or bool(u.blocks_los) != bool(t.blocks_los) or int(u.cover_value) != int(t.cover_value) or int(u.object_height) != int(t.object_height) or int(u.height_level) != int(t.height_level) or String(u.type_id) != String(t.type_id):
			diffs += 1
	_check(diffs == 0 and loaded.call("get_tiles").size() == map.call("get_tiles").size(), "Nach dem Neuladen gleiche Felder (%d Felder, %d Abweichungen)" % [loaded.call("get_tiles").size(), diffs])
	var props_a: Array = map.call("get_place_presentation").get("props", [])
	var props_b: Array = loaded.call("get_place_presentation").get("props", [])
	var props_same := props_a.size() == props_b.size() and props_a.size() == 7
	for i in range(mini(props_a.size(), props_b.size())):
		var a: Dictionary = props_a[i]
		var b: Dictionary = props_b[i]
		props_same = props_same and String(a.get("asset_id", "")) == String(b.get("asset_id", "")) and String(a.get("building_id", "")) == String(b.get("building_id", "")) and String(a.get("path", "")) == String(b.get("path", "")) and absf(float(a.center[0]) - float(b.center[0])) <= 0.0001 and absf(float(a.center[1]) - float(b.center[1])) <= 0.0001 and Array(a.get("reserved_grids", [])).size() == Array(b.get("reserved_grids", [])).size()
	_check(props_same, "Nach dem Neuladen gleiche Gebäude (sieben, Kennung, Szene, Lage, Footprint)")
	var picked := 0
	for id in _placements:
		if BUILDINGS.id_at_grid(loaded, _placements[id].grid) == String(_placements[id].building_id):
			picked += 1
	_check(picked == 7, "Nach dem Neuladen lässt sich jedes Gebäude am Feld wählen (%d von 7)" % picked)
	map = loaded
	_phase_blocking(map)
	await _phase_view(map)
	_phase_paths(map)


func _reserved_for(map, id: String) -> Array:
	for prop in map.call("get_place_presentation").get("props", []):
		if String(Dictionary(prop).get("asset_id", "")) == id:
			return Array(Dictionary(prop).get("reserved_grids", []))
	return []


func _prop_for(map, id: String) -> Dictionary:
	for prop in map.call("get_place_presentation").get("props", []):
		if String(Dictionary(prop).get("asset_id", "")) == id:
			return Dictionary(prop)
	return {}


## Felder unter dem Gebäude gesperrt wie im Spiel; Felder außerhalb frei.
func _phase_blocking(map) -> void:
	var building_catalog: Dictionary = _json("res://data/frontier_building_visual_catalog.json")
	var all_reserved: Dictionary = {}
	for id in _placements:
		for cell in _reserved_for(map, id):
			all_reserved[Vector2i(int(cell[0]), int(cell[1]))] = id
	var outside_blocked := 0
	for t in map.call("get_tiles"):
		var in_object := false
		for oid in _object_cells:
			if _object_cells[oid] == Vector2i(t.grid_position):
				in_object = true
		if not all_reserved.has(Vector2i(t.grid_position)) and not in_object and (not bool(t.walkable) or bool(t.blocks_los)):
			outside_blocked += 1
	_check(outside_blocked == 0, "Außerhalb der Gebäude-Footprints und Objekte ist kein Feld gesperrt (%d)" % outside_blocked)
	for id in _placements:
		var spec: Dictionary = building_catalog.get(id, {})
		var prop: Dictionary = _prop_for(map, id)
		var center := Vector2(float(prop.center[0]), float(prop.center[1]))
		var lo: Array = spec.get("min", [0, 0, 0])
		var hi: Array = spec.get("max", [0, 0, 0])
		var hull := Rect2(center.x + float(lo[0]), center.y + float(lo[2]), float(hi[0]) - float(lo[0]), float(hi[2]) - float(lo[2]))
		var inside_total := 0
		var inside_blocked := 0
		var blocked_far := 0
		var reserved: Array = _reserved_for(map, id)
		for t in map.call("get_tiles"):
			var plane: Vector2 = HEX.axial_to_plane(Vector2(t.grid_position))
			if hull.has_point(plane):
				inside_total += 1
				if not bool(t.walkable) and bool(t.blocks_los):
					inside_blocked += 1
		for cell in reserved:
			var t = map.call("get_tile_at_grid", Vector2i(int(cell[0]), int(cell[1])))
			var plane: Vector2 = HEX.axial_to_plane(Vector2(t.grid_position))
			if not hull.grow(0.6).has_point(plane):
				blocked_far += 1
			if bool(t.walkable) or not bool(t.blocks_los) or String(t.object_type_id) != "frontier_scene_solid":
				blocked_far += 1
		_check(inside_total > 0 and inside_blocked == inside_total, "%s: alle %d Feldmitten in der Hülle gesperrt, Sicht gesperrt" % [id, inside_total])
		_check(reserved.size() >= inside_total and blocked_far == 0, "%s: %d gesperrte Felder, keines weiter als ein Feldradius von der Hülle" % [id, reserved.size()])
		# Spielsperre: Heimatbasis: jedes block_rect des Spiels liegt in der Editor-Hülle; Außenposten (E4b): der Eintrag sperrt im Spiel (blocks_movement) mit derselben Grundfläche
		var entry: Dictionary = _entry_by_id(registry.get("eintraege", []), id)
		if bool(entry.get("sperrt_im_spiel", false)) and String(Dictionary(entry.get("footprint_quelle", {})).get("art", "")) == "footprint_m*scale":
			var outpost_entry: Dictionary = _entry_by_id(outposts.get("entries", []), String(entry.footprint_quelle.eintrag))
			_check(bool(outpost_entry.get("blocks_movement", false)), "%s: Spiel sperrt dieselbe Grundfläche footprint_m x scale (blocks_movement in outpost_structure_models.json, Paket E4b)" % id)
		elif bool(entry.get("sperrt_im_spiel", false)):
			var game_hull: Array = _hull_from_game(entry)
			var rect_in := true
			var e: Dictionary = _entry_by_id(overrides.get("entries", []), String(entry.footprint_quelle.eintrag))
			var anchor: Array = entry.footprint_quelle.anker
			var off: Array = entry.footprint_quelle.anker_versatz
			var k: float = _home_hull_factor(entry, e)
			for r in e.get("block_rects", []):
				var x0: float = (float(r[0]) - float(anchor[0]) - float(off[0])) * k
				var z0: float = (float(r[1]) - float(anchor[1]) - float(off[2])) * k
				var x1: float = (float(r[0]) + float(r[2]) - float(anchor[0]) - float(off[0])) * k
				var z1: float = (float(r[1]) + float(r[3]) - float(anchor[1]) - float(off[2])) * k
				rect_in = rect_in and x0 >= float(lo[0]) - HULL_TOLERANCE and z0 >= float(lo[2]) - HULL_TOLERANCE and x1 <= float(hi[0]) + HULL_TOLERANCE and z1 <= float(hi[2]) + HULL_TOLERANCE
			_check(rect_in and game_hull.size() == 4, "%s: alle %d Sperr-Rechtecke des Spiels (structure_model_overrides.json) liegen in der Editor-Hülle" % [id, e.get("block_rects", []).size()])
		else:
			_check(not bool(entry.get("sperrt_im_spiel", true)), "%s: Spiel sperrt hier nichts (nur Darstellung), Editor sperrt die Grundfläche footprint_m x scale: bewusste Abweichung im Register vermerkt" % id)


## 3D-Ansicht: Modell geladen, Unterkante auf Feldhöhe, Höhen und Maßstab im Menschenmaß.
func _phase_view(map) -> void:
	var view = VIEW.new()
	root.add_child(view)
	view.call("configure_from_map", map)
	for i in range(6):
		await process_frame
	var dressing: Node = view.find_child("PlaceReferenceDressing", true, false)
	_check(dressing != null, "3D-Ansicht baut die Gebäudeebene (PlaceReferenceDressing)")
	var building_catalog: Dictionary = _json("res://data/frontier_building_visual_catalog.json")
	if dressing != null:
		for id in _placements:
			var nodes: Array = dressing.get_children().filter(func(n: Node) -> bool: return String(n.name).begins_with(id))
			_check(nodes.size() == 1, "3D: genau ein Modell für %s (%d)" % [id, nodes.size()])
			if nodes.size() != 1:
				continue
			var node: Node3D = nodes[0]
			var box := _bounds(node)
			_check(box.size.y > 0.1, "3D: %s hat Netze (Höhe %.2f)" % [id, box.size.y])
			var low := INF
			var high := -INF
			for ix in range(5):
				for iz in range(5):
					var p := Vector3(lerpf(box.position.x, box.end.x, ix / 4.0), 0.0, lerpf(box.position.z, box.end.z, iz / 4.0))
					var w: Vector2 = view.call("_position_3d_to_world", p)
					var y: float = view.call("_get_world_surface_y", w)
					low = minf(low, y)
					high = maxf(high, y)
			_check(absf(box.position.y - low) <= GROUND_TOLERANCE, "3D: %s sitzt auf dem Boden: Unterkante %.3f, Feldhöhe %.3f (Toleranz %.2f, Hang %.3f)" % [id, box.position.y, low, GROUND_TOLERANCE, high - low])
			var entry: Dictionary = _entry_by_id(registry.get("eintraege", []), id)
			var h_m := box.size.y / ratio
			var rng: Variant = entry.get("hoehe_soll_m")
			if rng is Array:
				_check(h_m >= float(rng[0]) and h_m <= float(rng[1]), "3D: %s wirkt %.2f m hoch (Spielbereich %.1f bis %.1f m, Figur 1,8 m)" % [id, h_m, float(rng[0]), float(rng[1])])
			print("INFO 3D %s Maße %.2f x %.2f x %.2f Einheiten = %.1f x %.1f x %.1f m" % [id, box.size.x, box.size.z, box.size.y, box.size.x / ratio, box.size.z / ratio, h_m])
			# Hülle gegen sichtbares Modell (Außenposten: Grundfläche = Hülle)
			var spec: Dictionary = building_catalog.get(id, {})
			var hull_w: float = float(spec.get("max", [0, 0, 0])[0]) - float(spec.get("min", [0, 0, 0])[0])
			var hull_d: float = float(spec.get("max", [0, 0, 0])[2]) - float(spec.get("min", [0, 0, 0])[2])
			if String(entry.get("footprint_quelle", {}).get("art", "")) == "footprint_m*scale":
				_check(absf(box.size.x - hull_w) <= 0.05 * hull_w and absf(box.size.z - hull_d) <= 0.05 * hull_d, "3D: %s Modell %.2f x %.2f deckt sich mit Hülle %.2f x %.2f" % [id, box.size.x, box.size.z, hull_w, hull_d])
			else:
				_check(hull_w <= box.size.x + 0.15 and hull_d <= box.size.z + 0.15, "3D: %s Sperr-Hülle %.2f x %.2f liegt höchstens 0,15 Einheiten über dem Modell %.2f x %.2f (Spiel-Sperrrechtecke haben etwas Rand)" % [id, hull_w, hull_d, box.size.x, box.size.z])
	# Objekte (Landepad, Bodenstationen): Szenen/Modelle sitzen auf der Feldoberseite
	var found := 0
	for id in ["e4_landepad_klein", "bodenstation_solaranlage_01", "bodenstation_tankpaar_01"]:
		var cell: Vector2i = _object_cells[id]
		var visual: Node = view.find_child("Asset_%s_%d_%d" % [id, cell.x, cell.y], true, false)
		if visual != null:
			found += 1
			var box := _bounds(visual)
			var plane: Vector3 = view.call("_grid_to_3d_position", Vector2(cell), 0.0)
			var w: Vector2 = view.call("_position_3d_to_world", plane)
			var ground: float = view.call("_get_world_surface_y", w)
			_check(box.size.y > 0.005 and absf(box.position.y - ground) <= GROUND_TOLERANCE, "3D: %s sitzt auf der Feldoberseite (Unterkante %.3f, Feld %.3f)" % [id, box.position.y, ground])
	if found < 3:
		print("INFO 3D: %d von 3 Objekt-Sichtknoten einzeln gefunden (der Rest kann in einem Sammelnetz der Ansicht liegen); Unterkante dort nur am Modell geprüft" % found)
	view.queue_free()


func _make_registry(map) -> Node:
	var node: Node = load("res://scripts/terrain/terrain_registry.gd").new()
	root.add_child(node)
	var size: Dictionary = map.call("get_tile_size")
	node.call("configure_iso_grid", map.call("get_grid_origin"), float(size.half_width), float(size.half_height), String(map.call("get_grid_topology")))
	for t in map.call("get_tiles"):
		node.call("register_tile", t)
	return node


## Wegsuche und Sicht über die Einsatz-Navigation (TerrainRegistry, TerrainPathfinder, LineOfSightSystem).
## Kontrolle: dieselben Start- und Zielfelder auf einer leeren Karte gleicher Größe.
func _phase_paths(map) -> void:
	var registry_node: Node = _make_registry(map)
	var clean_map = MAP.call("create_empty", "editor_e4_leer", TESTMAP_SIZE, Vector2.ZERO, 64.0, 32.0, 3, "hex_axial_v1")
	var clean_registry: Node = _make_registry(clean_map)
	var pathfinder = load("res://scripts/terrain/terrain_pathfinder.gd").new()
	var los = load("res://scripts/core/los_system.gd").new()
	var building_catalog: Dictionary = _json("res://data/frontier_building_visual_catalog.json")
	for id in _placements:
		var prop: Dictionary = _prop_for(map, id)
		var center := Vector2(float(prop.center[0]), float(prop.center[1]))
		var spec: Dictionary = building_catalog.get(id, {})
		var smin: Array = spec.get("min", [0, 0, 0])
		var smax: Array = spec.get("max", [0, 0, 0])
		var hull := Rect2(center.x + float(smin[0]), center.y + float(smin[2]), float(smax[0]) - float(smin[0]), float(smax[2]) - float(smin[2]))
		var reserved: Dictionary = {}
		for cell in _reserved_for(map, id):
			reserved[Vector2i(int(cell[0]), int(cell[1]))] = true
		# Start links, Ziel rechts der Hülle, auf der Höhe der Gebäudemitte, beide begehbar
		var left := _free_cell_near(map, Vector2(hull.position.x - 1.6, center.y), reserved)
		var right := _free_cell_near(map, Vector2(hull.end.x + 1.6, center.y), reserved)
		var valid: bool = left != Vector2i(-9999, -9999) and right != Vector2i(-9999, -9999)
		_check(valid, "%s: Start %s und Ziel %s links und rechts der Hülle sind begehbar" % [id, str(left), str(right)])
		if not valid:
			continue
		var clean_path: Array = pathfinder.call("find_path", left, right, clean_registry)
		var path: Array = pathfinder.call("find_path", left, right, registry_node)
		var through := 0
		for step in path:
			if reserved.has(Vector2i(step)):
				through += 1
		_check(not path.is_empty() and Vector2i(path[-1]) == right, "%s: Wegsuche findet einen Weg (%d Schritte, ohne Gebäude %d)" % [id, path.size(), clean_path.size()])
		_check(through == 0, "%s: der Weg führt um das Gebäude herum, nicht hindurch (%d Schritte in gesperrten Feldern)" % [id, through])
		var clean_through := 0
		for step in clean_path:
			if reserved.has(Vector2i(step)):
				clean_through += 1
		_check(clean_through > 0 and path.size() > clean_path.size(), "%s: Kontrolle: ohne Gebäude geht der Weg geradeaus durch die Felder (%d), mit Gebäude ist der Umweg länger" % [id, clean_through])
		# Sicht quer durch das Gebäude gesperrt, ohne Gebäude frei
		var from_world: Vector2 = registry_node.call("grid_to_world", left)
		var to_world: Vector2 = registry_node.call("grid_to_world", right)
		var sight_with: bool = los.call("has_line_of_sight_with_terrain", from_world, to_world, registry_node, 100000.0)
		var sight_clean: bool = los.call("has_line_of_sight_with_terrain", from_world, to_world, clean_registry, 100000.0)
		_check(sight_clean and not sight_with, "%s: Sicht quer durch das Gebäude gesperrt (ohne Gebäude frei)" % id)
	# Landepad begehbar: Figur kann darüber laufen
	var pad_cell: Vector2i = _object_cells["e4_landepad_klein"]
	var pad_path: Array = pathfinder.call("find_path", pad_cell + Vector2i(-2, 0), pad_cell + Vector2i(2, 0), registry_node)
	var crosses_pad := false
	for step in pad_path:
		crosses_pad = crosses_pad or Vector2i(step) == pad_cell
	_check(crosses_pad, "Landepad: Weg führt über das Pad-Feld (begehbar)")
	# Deckungsobjekte sperren
	var solar_cell: Vector2i = _object_cells["bodenstation_solaranlage_01"]
	var solar_path: Array = pathfinder.call("find_path", solar_cell + Vector2i(-2, 0), solar_cell + Vector2i(2, 0), registry_node)
	var through_solar := false
	for step in solar_path:
		through_solar = through_solar or Vector2i(step) == solar_cell
	_check(not solar_path.is_empty() and not through_solar, "Solaranlage: Weg führt um das gesperrte Feld herum")
	registry_node.queue_free()
	clean_registry.queue_free()


func _free_cell_near(map, plane_target: Vector2, reserved: Dictionary) -> Vector2i:
	var best := Vector2i(-9999, -9999)
	var best_d := INF
	for t in map.call("get_tiles"):
		var g := Vector2i(t.grid_position)
		if reserved.has(g) or not bool(t.walkable) or bool(t.blocks_los):
			continue
		var gp: Vector2 = HEX.axial_to_plane(Vector2(g))
		var d: float = gp.distance_to(plane_target)
		if d < best_d:
			best_d = d
			best = g
	return best

extends SceneTree
## Task MODELLGROESSEN_ZENTRAL_2026_12_05 / docs/dev/model_scale_contract.md.
## Rot, wenn eine Modellgroesse ausserhalb der zentralen Stelle gesetzt wird (Import, Szene, Code-Literal, alte
## Figur) oder wenn die Referenzgroessen (Figur, Plateau) in Metern nicht stimmen. Ausnahmen nur ueber die Listen
## unten, die der Ausnahmeliste im Vertrag entsprechen.
const FIELD_SCALE = preload("res://scripts/terrain/field_asset_scale.gd")
const CAT = preload("res://scripts/terrain/personnel_model_catalog.gd")
const BUILDER = preload("res://scripts/terrain/personnel_figure_builder.gd")
const PROPS = preload("res://scripts/terrain/frontier_place_props.gd")
const PROFILE = preload("res://scripts/terrain/frontier_art_profile.gd")
const SHIPS = preload("res://scripts/terrain/frontier_ship_visuals.gd")
const OUTPOSTS = preload("res://scripts/terrain/outpost_structure_models.gd")
const E4_MODEL = preload("res://scripts/terrain/editor_e4_catalog_model.gd")
const ERROR_MARKER = preload("res://scripts/terrain/model_error_marker.gd")
const DUST = preload("res://scripts/terrain/frontier_model_dust.gd")

const MODEL_EXTENSIONS := ["glb", "gltf", "fbx", "obj", "blend"]
## Vertrag, Ausnahmeliste: Szenen mit begruendeter Modellskala (Baukasten-Anpassung, Editor-Vorschau im Altmass).
const SCENE_EXCEPTION_PREFIXES := [
	"res://scenes/tests/",
	"res://scenes/terrain/editor_polisa/",
	"res://scenes/terrain/polisa_station_tripo_clinic_assembly.tscn",
	"res://scenes/terrain/polisa_station_tripo_network_assembly.tscn",
	"res://scenes/terrain/polisa_station_tripo_production_assembly.tscn",
]
## Altbestand verstreuter Massstabs-Literale (Stand 05.12.2026). Neue Stellen oder mehr Treffer machen den Pruefer rot.
## Restplan Teil 1 (05.12.): frontier_model_dust.gd und personnel_model_catalog.gd auf field_asset_scale.gd umgestellt.
## Teil 2 (05.12.): terrain_map_3d_view.gd liest metres_per_unit direkt; keine Altstellen mehr.
const LITERAL_BASELINE := {}
## Kataloge in Metern (Restplan Schritt 2): kein Altmass-Feld "scale" mehr im Katalog, Groesse als metres_per_unit.
const METRE_CATALOGS := {
	"res://data/visual/personnel_tripo_soldiers.json": "models",
	"res://data/frontier_ship_visual_catalog.json": "ships",
	"res://data/visual/outpost_structure_models.json": "entries",
}
## Vorher-Messung (Stand vor Schritt 2, eingefroren): sichtbare Groessen muessen gleich bleiben.
const FIGURE_LEGACY_SCALE := {"suit": 0.5324, "light": 0.5254, "medium": 0.5194, "heavy": 0.5325}
const SHIP_LEGACY_SCALE := 0.22
## Teil 2 Schritt 1: Wohn-Pod der Relaisstation auf das sichtbare Kartenmass 13,6 (Altmass 3,4) statt Katalog 3,872.
const OUTPOST_LEGACY_SCALE := {"muellers_farm": 0.2908, "shady_lab": 0.2908, "templanon": 0.2908, "relay_ridge": 3.4, "lift": 0.2181}
## Basis (x-, y-, z-Spalte) des Knotens "Modell" in scenes/terrain/editor_e4/*.tscn vor Schritt 4.
## Teil 2 (Punkt 1 und 6): Wohn-Pod 3,872 -> 3,4 wie im Spiel; Tank mit K = 0,2908/0,3383 (vorher 0,8604) 1,77352 -> 1,77179 (-0,1 %).
const E4_OLD_BASIS := {
	"aussenposten_muellers_farm_01": [-0.2908, 0.0, 0.0, 0.0, 0.2908, 0.0, 0.0, 0.0, -0.2908],
	"aussenposten_shady_lab_01": [0.0, 0.0, -0.2908, 0.0, 0.2908, 0.0, 0.2908, 0.0, 0.0],
	"aussenposten_templer_posten_01": [0.0, 0.0, -0.2908, 0.0, 0.238456, 0.0, 0.2908, 0.0, 0.0],
	"basis_frachtaufzug_01": [0.2181, 0.0, 0.0, 0.0, 0.2181, 0.0, 0.0, 0.0, 0.2181],
	"basis_home_pod_4k_01": [3.4, 0.0, 0.0, 0.0, 3.4, 0.0, 0.0, 0.0, 3.4],
	"basis_lager_werkstatt_01": [0.0, 0.0, -0.2908302, 0.0, 0.2908302, 0.0, 0.2908302, 0.0, 0.0],
	"basis_treibstofftank_01": [1.7717912, 0.0, 0.0, 0.0, 1.7717912, 0.0, 0.0, 0.0, 1.7717912],
}
const CURRENT_FIGURE_DIR := "res://art/figuren_soldat_20261128/"
const OLD_FIGURE_MARKERS := ["citizens_pass02", "characterMedium", "astronautA", "astronautB"]
## Vertrag, Ausnahmeliste: 2D-Notfallkarten fuer Einheiten ganz ohne Modelleintrag (nicht der regulaere Weg).
## Teil 2 Schritt 1: Einsatzkarten ohne eigene Modellskalen. Vorher-Stand (05.12.2026, Summe der Weltfaktoren aller
## props / structures je Karte) bleibt sichtbar gleich.
const PLACE_SCALE = preload("res://scripts/terrain/place_model_scale.gd")
const PLACE_MAPS := {
	"res://maps/Ground_Mission02_128x128.json": [69, 101.7841, 0, 0.0],
	"res://maps/trade_outpost.json": [107, 137.3654, 4, 29.5264],
	# Bunker P1 (06.12.2026): Klippenbunker statt Kulisse wb_bunker_entrance, beide in Metern (Weltfaktor je 1,1632)
	"res://maps/windbruch_outpost.json": [142, 263.7472, 0, 0.0],
	"res://maps/satellite_crash_site.json": [104, 106.0982, 1, 1.1632],
}
## Teil 2 (05.12.): Notfallkarten durch model_error_marker.gd ersetzt; keine Ausnahme mehr.
const OLD_FIGURE_FALLBACK_BASELINE := {}

var _passed := 0
var _failed := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, label: String) -> void:
	if ok:
		_passed += 1
		print("PASS: " + label)
	else:
		_failed += 1
		print("FAIL: " + label)


func _files(dir_path: String, extensions: Array, out: Array[String]) -> void:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return
	dir.include_hidden = false
	for sub in dir.get_directories():
		if sub.begins_with(".") or sub == "addons":
			continue
		_files(dir_path.path_join(sub), extensions, out)
	for file in dir.get_files():
		if file.get_extension() in extensions or (extensions.has("import") and file.ends_with(".import")):
			out.append(dir_path.path_join(file))


func _run() -> void:
	await process_frame
	_check_imports()
	_check_scenes()
	_check_code_literals()
	_check_figures()
	_check_mesa()
	_check_metre_catalogs()
	_check_editor_previews()
	_check_error_marker()
	_check_place_presentation()
	print("=== RESULTS: %d passed, %d failed ===" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


## 1. Import: kein Modell bekommt seine Groesse ueber root_scale.
func _check_imports() -> void:
	var files: Array[String] = []
	for root_dir in ["res://Assets", "res://art", "res://assets"]:
		_files(root_dir, ["import"], files)
	var offenders: Array[String] = []
	var model_imports := 0
	for path in files:
		if not path.get_basename().get_extension() in MODEL_EXTENSIONS:
			continue
		model_imports += 1
		for line in FileAccess.get_file_as_string(path).split("\n"):
			var trimmed := line.strip_edges()
			if trimmed.begins_with("nodes/root_scale=") and not is_equal_approx(float(trimmed.get_slice("=", 1)), 1.0):
				offenders.append(path)
	_check(model_imports > 100, "Import: %d Modell-Importdateien gefunden" % model_imports)
	_check(offenders.is_empty(), "Import: root_scale ueberall 1.0 %s" % str(offenders.slice(0, 5)))


## 2. Szenen: Modellinstanzen ausserhalb der Ausnahmeliste tragen Skala 1.
func _check_scenes() -> void:
	var files: Array[String] = []
	_files("res://scenes", ["tscn"], files)
	var offenders: Array[String] = []
	var instances := 0
	var excepted_scaled := 0
	for path in files:
		var excepted := false
		for prefix in SCENE_EXCEPTION_PREFIXES:
			if path.begins_with(prefix):
				excepted = true
		var model_ids := {}
		var current_is_model := false
		for line in FileAccess.get_file_as_string(path).split("\n"):
			if line.begins_with("[ext_resource"):
				var res_path := _attr(line, "path")
				if res_path.get_extension() in MODEL_EXTENSIONS:
					model_ids[_attr(line, "id")] = res_path
			elif line.begins_with("["):
				current_is_model = false
				var marker := "instance=ExtResource(\""
				var at := line.find(marker)
				if line.begins_with("[node") and at >= 0:
					var id := line.substr(at + marker.length()).get_slice("\"", 0)
					current_is_model = model_ids.has(id)
					if current_is_model:
						instances += 1
			elif current_is_model and line.begins_with("transform = Transform3D("):
				var scale := _basis_scale(line)
				if not (is_equal_approx(scale.x, 1.0) and is_equal_approx(scale.y, 1.0) and is_equal_approx(scale.z, 1.0)):
					if excepted:
						excepted_scaled += 1
					else:
						offenders.append("%s %s" % [path, str(scale)])
	_check(instances > 50 and excepted_scaled > 0, "Szenen: %d Modellinstanzen gelesen, %d skaliert in Ausnahmeszenen" % [instances, excepted_scaled])
	_check(offenders.is_empty(), "Szenen: Modellinstanzen ohne eigene Skala %s" % str(offenders.slice(0, 5)))


func _attr(line: String, name: String) -> String:
	var marker := " " + name + "=\""
	var at := line.find(marker)
	return "" if at < 0 else line.substr(at + marker.length()).get_slice("\"", 0)


func _basis_scale(line: String) -> Vector3:
	var inner := line.get_slice("(", 1).get_slice(")", 0)
	var values := inner.split(",")
	if values.size() < 9:
		return Vector3.ONE
	var v: Array[float] = []
	for i in 9:
		v.append(float(values[i]))
	return Vector3(Vector3(v[0], v[1], v[2]).length(), Vector3(v[3], v[4], v[5]).length(), Vector3(v[6], v[7], v[8]).length())


## 3. Code: Massstabszahlen nur in field_asset_scale.gd; Altbestand eingefroren; keine alten Figuren im Code.
func _check_code_literals() -> void:
	var files: Array[String] = []
	_files("res://scripts", ["gd"], files)
	var regex := RegEx.create_from_string("(?<![0-9])(1\\.1632|0\\.3383|0\\.2908|\\.1632|\\.3383|\\.2908)(?![0-9])")
	var over: Array[String] = []
	var old_figures: Array[String] = []
	for path in files:
		if path.begins_with("res://scripts/tests/") or path.ends_with("field_asset_scale.gd"):
			continue
		var text := FileAccess.get_file_as_string(path)
		var count := 0
		var old_count := 0
		for line in text.split("\n"):
			if line.strip_edges().begins_with("#"):
				continue
			count += regex.search_all(line).size()
			if line.contains("load(") or line.contains("preload("):
				for marker in OLD_FIGURE_MARKERS:
					if line.contains(marker):
						old_count += 1
		if old_count > int(OLD_FIGURE_FALLBACK_BASELINE.get(path, 0)):
			old_figures.append("%s:%d" % [path, old_count])
		if count > int(LITERAL_BASELINE.get(path, 0)):
			over.append("%s:%d" % [path, count])
	_check(over.is_empty(), "Code: keine neuen Massstabs-Literale ausserhalb field_asset_scale.gd %s" % str(over))
	_check(old_figures.is_empty(), "Code: kein Laden alter Figurenmodelle %s" % str(old_figures))


## 4. Figuren: regulaerer Weg loest auf den aktuellen Tripo-Satz auf, Hoehe in Metern stimmt.
func _check_figures() -> void:
	CAT.reset_cache()
	CAT.override_enabled = -1
	_check(CAT.is_enabled(), "Figuren: Tripo-Satz aktiv ohne Rueckfall (%s)" % CAT.last_disable_reason)
	for armor in ["suit", "light", "medium", "heavy"]:
		var entry: Dictionary = CAT.figure_entry(armor, true)
		_check(String(entry.get("model_path", "")).begins_with(CURRENT_FIGURE_DIR), "Figuren: %s -> %s" % [armor, String(entry.get("model_path", ""))])
	for frame in [["Heimatbasis", FIELD_SCALE.HOME_UNITS_PER_METER], ["Einsatz", FIELD_SCALE.UNITS_PER_METER]]:
		var figure: Node3D = BUILDER.build_figure("medium", true, float(frame[1]))
		_check(figure != null, "Figuren: Baustein liefert mittlere Ruestung (%s)" % frame[0])
		if figure == null:
			continue
		root.add_child(figure)
		var height_m: float = float(figure.get_meta("figure_height", 0.0)) / float(frame[1])
		_check(height_m >= 1.70 and height_m <= 1.90, "Figuren: Hoehe %.2f m im Rahmen %s (Soll 1,70-1,90)" % [height_m, frame[0]])
		figure.queue_free()


## 5. Plateau: zentrale Groesse in Metern, unabhaengig vom Rahmen und vom Kartenfeld object_scale.
func _check_mesa() -> void:
	var spec: Dictionary = PROPS.mesa_spec()
	_check(float(spec.get("footprint_m", 0.0)) >= 12.0 and float(spec.get("height_m", 0.0)) >= 6.0, "Plateau: Katalogmass %s" % str(spec))
	var profile: RefCounted = PROFILE.new()
	var holder := Node3D.new()
	root.add_child(holder)
	for frame in [["Heimatbasis", FIELD_SCALE.HOME_UNITS_PER_METER], ["Einsatz", FIELD_SCALE.UNITS_PER_METER]]:
		for seed in [0, 1709 * 13 + 73 * 66, -30 * 1709 - 30 * 73]:
			var prop: Node3D = PROPS.build(holder, "spacekit_rock_large_a", profile, seed, float(frame[1]))
			var bounds: AABB = load("res://scripts/terrain/place_reference_dressing.gd").mesh_bounds(prop, holder)
			var variation: float = PROPS.mesa_variation(seed)
			var foot_m: float = maxf(bounds.size.x, bounds.size.z) / float(frame[1]) / variation
			var height_m: float = bounds.size.y / float(frame[1]) / variation
			_check(absf(foot_m - float(spec.footprint_m)) < 0.5 and absf(height_m - float(spec.height_m)) < 0.3,
				"Plateau %s seed %d: %.1f x %.1f m (Variation %.2f)" % [frame[0], seed, foot_m, height_m, variation])
			_check(variation >= 1.0 - float(spec.size_variation) - 0.001 and variation <= 1.0 + float(spec.size_variation) + 0.001, "Plateau: Variation %.2f im Katalogbereich" % variation)
			_check(absf(bounds.position.y) < 0.01 * float(frame[1]), "Plateau: Fuss auf Bodenhoehe (%.3f)" % bounds.position.y)
			if frame[0] == "Heimatbasis":
				_check(maxf(bounds.size.x, bounds.size.z) >= 4.0, "Plateau Heimatbasis: %.1f Felder breit (vorher 0,68)" % maxf(bounds.size.x, bounds.size.z))
			prop.queue_free()
	holder.queue_free()


func _read_json(path: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed if parsed is Dictionary else {}


## 6. Kataloge in Metern; Umrechnung nur ueber field_asset_scale.gd; sichtbare Groessen wie vor der Umstellung.
func _check_metre_catalogs() -> void:
	for path in METRE_CATALOGS:
		var data := _read_json(path)
		var items: Array = []
		var block: Variant = data.get(METRE_CATALOGS[path], {})
		items = Array(block.values()) if block is Dictionary else Array(block)
		var bad: Array[String] = []
		var metre_count := 0
		for item in items:
			var parts: Array = [item]
			parts.append_array(Dictionary(item).get("extras", []))
			for part: Dictionary in parts:
				if part.has("scale"):
					bad.append(String(part.get("id", part.get("path", "?"))))
				if part.has("metres_per_unit"):
					metre_count += 1
		_check(bad.is_empty() and metre_count >= 2 and not data.has("units_per_meter"), "Katalog %s in Metern (%d Eintraege, Altmass-Felder %s)" % [path.get_file(), metre_count, str(bad)])
	var dust_block := Dictionary(_read_json("res://data/visual/structure_model_overrides.json").get("dust", {}))
	_check(not dust_block.has("units_per_meter_home") and not dust_block.has("units_per_meter_mission"), "Staub: Meterfaktoren nicht mehr im Datenblock")
	var dust_opts: Dictionary = DUST.options_for(DUST.load_block(), "home", Color.WHITE)
	_check(is_equal_approx(float(dust_opts.units_per_meter), FIELD_SCALE.HOME_UNITS_PER_METER), "Staub Heimatbasis: Faktor aus field_asset_scale.gd, unveraendert (%.4f)" % float(dust_opts.units_per_meter))
	# Einsatz (Aussenposten, Gebaeude, Requisiten): Feldfaktor, Fussstaub am fertigen Material wirklich 0,6 m hoch.
	var source := StandardMaterial3D.new()
	source.albedo_texture = PlaceholderTexture2D.new()
	for context in ["outpost", "props"]:
		var material: ShaderMaterial = DUST.material_for(source, DUST.options_for(DUST.load_block(), context, Color.WHITE), 0.0)
		var upm := float(material.get_shader_parameter("units_per_meter"))
		var foot_m := float(material.get_shader_parameter("foot_height_m")) * upm / FIELD_SCALE.UNITS_PER_METER
		_check(is_equal_approx(upm, FIELD_SCALE.UNITS_PER_METER) and is_equal_approx(foot_m, 0.6), "Staub Einsatz (%s): Feldfaktor %.4f, Fussstaub %.2f m hoch" % [context, upm, foot_m])
	DUST.clear_cache()
	# Figuren: Einsatzweg bekommt dasselbe Altmass wie vorher; Baustein rechnet nur metres_per_unit x Rahmen.
	for armor in FIGURE_LEGACY_SCALE:
		var entry: Dictionary = CAT.figure_entry(armor, true)
		var field := FIELD_SCALE.world_scale(float(entry.get("metres_per_unit", 0.0)))
		_check(not entry.has("scale") and absf(field - float(FIGURE_LEGACY_SCALE[armor]) * 4.0) < 0.0004,
			"Figur %s: Einsatzfaktor %.4f wie vorher %.4f (metres_per_unit %.4f, kein Uebergangsfeld scale)" % [armor, field, float(FIGURE_LEGACY_SCALE[armor]) * 4.0, float(entry.get("metres_per_unit", 0.0))])
	# Schiffe: Feldprojektion 0,88 und Heimatbasis-Faktor wie vorher, Rumpf 12,1 m.
	for ship_id in ["cutlass_01", "buccaneer_01"]:
		var ship: Dictionary = SHIPS.get_ship(ship_id)
		var field := SHIPS.physical_ground_scale(ship, FIELD_SCALE.UNITS_PER_METER)
		var home := SHIPS.home_ground_scale(ship)
		var legacy := SHIPS.physical_ground_scale(ship, FIELD_SCALE.LEGACY_UNITS_PER_METER)
		_check(absf(field - SHIP_LEGACY_SCALE * 4.0) < 0.0005 and absf(home - SHIP_LEGACY_SCALE * FIELD_SCALE.HOME_UNITS_PER_METER / FIELD_SCALE.LEGACY_UNITS_PER_METER) < 0.0005 and absf(legacy - SHIP_LEGACY_SCALE) < 0.0001 and not ship.has("scale"),
			"Schiff %s: Feld %.4f (vorher 0,88), Heimatbasis %.4f, Altmass %.4f, kein Uebergangsfeld scale" % [ship_id, field, home, legacy])
	var cutlass: Dictionary = SHIPS.get_ship("cutlass_01")
	var length_m: float = float(Array(cutlass.get("bounds_size", [0, 0, 0]))[2]) * float(cutlass.get("metres_per_unit", 0.0))
	_check(absf(length_m - 12.1) < 0.1, "Schiff Pallasch: Rumpf %.2f m (Soll 12,1)" % length_m)
	# Aussenposten: Katalog allein = Altmass x FACTOR; ein Kartenwert (Altbestand) gewinnt.
	for entry: Dictionary in _read_json("res://data/visual/outpost_structure_models.json").get("entries", []):
		var want := float(OUTPOST_LEGACY_SCALE.get(String(entry.id), 0.0)) * 4.0
		_check(absf(OUTPOSTS.world_scale(entry) - want) < 0.002, "Aussenposten %s: Weltfaktor %.4f (Altmass x 4 = %.4f)" % [entry.id, OUTPOSTS.world_scale(entry), want])
		for extra: Dictionary in entry.get("extras", []):
			if extra.has("metres_per_unit"):
				_check(absf(OUTPOSTS.world_scale(extra) - float(OUTPOST_LEGACY_SCALE.lift) * 4.0) < 0.002, "Aussenposten %s: Weltfaktor %.4f (vorher 0,8724)" % [extra.id, OUTPOSTS.world_scale(extra)])
	_check(is_equal_approx(OUTPOSTS.world_scale({"metres_per_unit": 1.0, "scale": 13.6}), 13.6), "Aussenposten: Kartenwert (Altbestand) gewinnt vor dem Katalog")
	var gm02 := TerrainMapData.load_from_file("res://maps/Ground_Mission02_128x128.json")
	for entry: Dictionary in OUTPOSTS.entries_for_map(gm02):
		var want_scale := 13.6 if String(entry.id) == "relay_ridge" else FIELD_SCALE.UNITS_PER_METER
		_check(absf(OUTPOSTS.world_scale(entry) - want_scale) < 0.0005, "Aussenposten %s auf GM02 ohne Kartenwert: Weltfaktor %.4f (Katalog in Metern, vorher Karte %.4f)" % [entry.id, OUTPOSTS.world_scale(entry), want_scale])


## 7. Editorvorschauen E4 aus dem Katalog: Szene ohne Faktor, gebaute Basis wie vorher.
func _check_editor_previews() -> void:
	var k: float = E4_MODEL.home_to_editor_factor()
	_check(is_equal_approx(k, FIELD_SCALE.LEGACY_UNITS_PER_METER / FIELD_SCALE.HOME_UNITS_PER_METER), "Editor E4: K = Altmass / Heimatbasis je Meter (%.5f)" % k)
	for id in E4_OLD_BASIS:
		var path := "res://scenes/terrain/editor_e4/%s.tscn" % id
		var text := FileAccess.get_file_as_string(path)
		_check(not text.contains("Transform3D(") and text.contains("catalog_id = \"%s\"" % id), "Editor E4 %s: Szene ohne eigenen Faktor, nur catalog_id" % id)
		var scene := load(path) as PackedScene
		var node: Node3D = scene.instantiate() as Node3D if scene != null else null
		var model: Node3D = node.get_node_or_null("Modell") as Node3D if node != null else null
		var ok := model != null
		var old: Array = E4_OLD_BASIS[id]
		var b: Basis = model.basis if ok else Basis()
		var got := [b.x.x, b.x.y, b.x.z, b.y.x, b.y.y, b.y.z, b.z.x, b.z.y, b.z.z]
		var worst := 0.0
		for i in 9:
			worst = maxf(worst, absf(float(got[i]) - float(old[i])))
		_check(ok and worst < 0.0005 and model.owner == null, "Editor E4 %s: Basis aus Katalog wie vorher (Abweichung %.5f)" % [id, worst])
		if node != null:
			node.free()


## 8. Fehlermarke statt 2D-Notfallkarte (Schritt 5, Baustein; Einhaengen in der Einsatzansicht offen).
func _check_error_marker() -> void:
	var marker: Node3D = ERROR_MARKER.build("Pruefer", FIELD_SCALE.UNITS_PER_METER)
	root.add_child(marker)
	var bounds: AABB = load("res://scripts/terrain/place_reference_dressing.gd").mesh_bounds(marker, marker)
	var height_m := bounds.size.y / FIELD_SCALE.UNITS_PER_METER
	_check(String(marker.get_meta("unit_body_visual_kind", "")) == ERROR_MARKER.KIND and absf(height_m - 1.8) < 0.05 and absf(bounds.position.y) < 0.01,
		"Fehlermarke: %.2f m hoch, Fuss am Boden, Art %s" % [height_m, String(marker.get_meta("unit_body_visual_kind", ""))])
	marker.free()
	# Einsatzansicht: Einheit ohne Modelleintrag bekommt die Fehlermarke, kein altes Modell, keine Karte, keine Kapsel.
	var view: Node = load("res://scripts/terrain/terrain_map_3d_view.gd").new()
	root.add_child(view)
	var dummy := Node3D.new()
	_check(view.call("_get_unit_model_scene", dummy, {}) == null, "Einsatzansicht: ohne Modelleintrag kein Ersatzmodell nach Namen")
	var proxy: Node3D = Node3D.new()
	view.call("_add_unit_model_error_marker", proxy, dummy, "Pruefer")
	var sprites := proxy.find_children("*", "Sprite3D", true, false)
	_check(String(proxy.get_meta("unit_body_visual_kind", "")) == ERROR_MARKER.KIND and proxy.get_node_or_null("ModelErrorMarker") != null and sprites.is_empty(),
		"Einsatzansicht: Fehlermarke statt Notfallkarte/Kapsel (Art %s, Karten %d)" % [String(proxy.get_meta("unit_body_visual_kind", "")), sprites.size()])
	proxy.free()
	dummy.free()
	view.free()


## 9. Ortsausstattung (Teil 2 Schritt 1): Karten tragen nur noch field_metres + Faktor (1 entfaellt), keine
## Aussenposten-Skalen; Weltfaktoren wie vorher; Katalog ohne Gebaeudekatalog-Modelle, Wohn-Pod gleich Relaisstation.
func _check_place_presentation() -> void:
	PLACE_SCALE.reset_cache()
	for path: String in PLACE_MAPS:
		var pp: Dictionary = Dictionary(_read_json(path).get("place_presentation", {}))
		var want: Array = PLACE_MAPS[path]
		var legacy: Array[String] = []
		var sum_props := 0.0
		var sum_structures := 0.0
		for spec: Dictionary in pp.get("props", []):
			sum_props += PLACE_SCALE.world_scale(spec)
			var file := String(spec.get("path", ""))
			if not bool(spec.get("field_metres", false)) and float(spec.get("scale", 1.0)) != 1.0 and not file.ends_with(".tscn"):
				legacy.append("%s=%s" % [file.get_file(), str(spec.get("scale"))])
		for spec: Dictionary in pp.get("structures", []):
			sum_structures += PLACE_SCALE.world_scale(spec, "model_scale", "model")
			if not bool(spec.get("field_metres", false)) and spec.has("model_scale"):
				legacy.append("%s=%s" % [String(spec.get("model", "")).get_file(), str(spec.get("model_scale"))])
		var sites: Dictionary = pp.get("outpost_field_sites", {})
		var site_scales := sites.values().filter(func(v: Variant) -> bool: return v is Dictionary and Dictionary(v).has("scale"))
		_check(legacy.is_empty() and site_scales.is_empty(), "Karte %s: keine eigenen Modellskalen (Altbestand %s, Aussenposten %d)" % [path.get_file(), str(legacy), site_scales.size()])
		_check(Array(pp.get("props", [])).size() == int(want[0]) and absf(sum_props - float(want[1])) < 0.002
			and Array(pp.get("structures", [])).size() == int(want[2]) and absf(sum_structures - float(want[3])) < 0.002,
			"Karte %s: Weltfaktoren wie vorher (Requisiten %.4f / %.4f, Gebaeude %.4f / %.4f)" % [path.get_file(), sum_props, float(want[1]), sum_structures, float(want[3])])
	var catalog: Dictionary = Dictionary(_read_json(PLACE_SCALE.CATALOG_PATH).get("models", {}))
	var editor_metre_paths: Array = []
	for item: Variant in _read_json("res://data/frontier_building_visual_catalog.json").values():
		if item is Dictionary and bool(Dictionary(item).get("field_metres", false)):
			editor_metre_paths.append(String(Dictionary(item).get("model_path", "")))
	var clash := catalog.keys().filter(func(k: Variant) -> bool: return editor_metre_paths.has(k))
	_check(clash.is_empty(), "Ortsausstattung: Katalog ohne Modelle des Gebaeudekatalogs (field_metres = 1,0) %s" % str(clash))
	var relay: Dictionary = {}
	for entry: Dictionary in _read_json("res://data/visual/outpost_structure_models.json").get("entries", []):
		if String(entry.get("id", "")) == "relay_ridge":
			relay = entry
	var pod := PLACE_SCALE.metres_per_unit("res://art/tripo_models_20261124/basis_home_pod_4k_01_geschlossen.glb")
	_check(is_equal_approx(pod, float(relay.get("metres_per_unit", 0.0))) and absf(FIELD_SCALE.world_scale(pod) - 13.6) < 0.0005,
		"Wohn-Pod: Ortsausstattung %.4f = Relaisstation %.4f m je Modelleinheit (Karte 13,6)" % [pod, float(relay.get("metres_per_unit", 0.0))])
	_check(is_equal_approx(PLACE_SCALE.world_scale({"path": "x.glb", "scale": 7.0858}), 7.0858) and is_equal_approx(PLACE_SCALE.world_scale({"path": "x.glb", "field_metres": true}), FIELD_SCALE.UNITS_PER_METER),
		"Ortsausstattung: Altbestand ohne field_metres gilt unveraendert, field_metres ohne Faktor = Katalogmass")

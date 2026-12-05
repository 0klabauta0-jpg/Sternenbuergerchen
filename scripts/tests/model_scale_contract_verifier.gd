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

const MODEL_EXTENSIONS := ["glb", "gltf", "fbx", "obj", "blend"]
## Vertrag, Ausnahmeliste: Szenen mit begruendeter Modellskala (Baukasten-Anpassung, Editor-Vorschau im Altmass).
const SCENE_EXCEPTION_PREFIXES := [
	"res://scenes/tests/",
	"res://scenes/terrain/editor_e4/",
	"res://scenes/terrain/editor_polisa/",
	"res://scenes/terrain/polisa_station_tripo_clinic_assembly.tscn",
	"res://scenes/terrain/polisa_station_tripo_network_assembly.tscn",
	"res://scenes/terrain/polisa_station_tripo_production_assembly.tscn",
]
## Altbestand verstreuter Massstabs-Literale (Stand 05.12.2026). Neue Stellen oder mehr Treffer machen den Pruefer rot.
const LITERAL_BASELINE := {
	"res://scripts/terrain/frontier_model_dust.gd": 5,
	"res://scripts/terrain/personnel_model_catalog.gd": 1,
	"res://scripts/terrain/terrain_map_3d_view.gd": 2,
}
const CURRENT_FIGURE_DIR := "res://art/figuren_soldat_20261128/"
const OLD_FIGURE_MARKERS := ["citizens_pass02", "characterMedium", "astronautA", "astronautB"]
## Vertrag, Ausnahmeliste: 2D-Notfallkarten fuer Einheiten ganz ohne Modelleintrag (nicht der regulaere Weg).
const OLD_FIGURE_FALLBACK_BASELINE := {"res://scripts/terrain/terrain_map_3d_view.gd": 2}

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

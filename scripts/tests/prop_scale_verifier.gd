extends SceneTree
## Requisiten-Massstab (28.11.2026): die Tripo-Requisiten aus Paket 01 muessen im Einsatz im Massstab der Spielfigur stehen.
## Bezug: astronautA-Hoehe x UNIT_MODEL_SCALE = Spielfigur 1,8 m (= 0,5235 Einheiten, also 0,2908 Einheiten je Meter).
## Je Requisite: gemessene GLB-Groesse (AABB, Meter) x scale aus data/terrain_3d_asset_mapping.json / Faktor je Meter
## = Weltgroesse in Metern; sie muss je Achse innerhalb +-25 % der angenommenen Realgroesse liegen. Kopflos, rechnend.
## Abschlusszeile: PROP_SCALE passed=%d failed=%d
const VIEW = preload("res://scripts/terrain/terrain_map_3d_view.gd")
const MAPPING_PATH := "res://data/terrain_3d_asset_mapping.json"
const HUMAN_M := 1.8
const TOLERANCE := 0.25
# type_id: [Laenge x, Hoehe y, Tiefe z] angenommene Realgroesse in Metern
const REAL_M := {
	"aussenposten_frachtcontainer_01": [6.1, 2.6, 2.44],   # 20-Fuss-Container 6,06 x 2,44 x 2,59
	"aussenposten_fass_01": [0.6, 0.9, 0.6],               # Stahlfass 200 l: 0,58 x 0,88
	"aussenposten_kistenstapel_01": [1.6, 1.4, 1.2],       # zwei Lagen Transportkisten
	"aussenposten_flutlichtmast_01": [6.2, 8.0, 2.0],      # Mast 8 m mit Auslegern
	"aussenposten_funkmast_01": [2.8, 10.0, 2.9],          # Funkmast 10 m mit Geraetehaus
	"aussenposten_drucktank_01": [5.0, 2.6, 2.0],          # liegender Druckbehaelter
	"aussenposten_barriere_01": [2.0, 0.9, 0.6],           # Sperrbarriere 0,9 m
	"aussenposten_schrotthaufen_01": [3.0, 1.2, 2.5],      # Haufen Schrott
	"aussenposten_generator_01": [2.5, 1.6, 1.5],          # Stromgenerator im Gehaeuse
}
var passed := 0
var failed := 0


func _init() -> void:
	call_deferred("_run")


func _check(value: bool, label: String) -> void:
	if value:
		passed += 1
	else:
		failed += 1
	print(("PASS " if value else "FAIL ") + label)


func _bounds(node: Node, parent: Transform3D, acc: Array) -> void:
	var xf := parent
	if node is Node3D:
		xf = parent * (node as Node3D).transform
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		var world: AABB = xf * (node as MeshInstance3D).mesh.get_aabb()
		if acc.is_empty():
			acc.append(world)
		else:
			acc[0] = (acc[0] as AABB).merge(world)
	for child in node.get_children():
		_bounds(child, xf, acc)


func _measure(path: String) -> AABB:
	var scene := load(path) as PackedScene if ResourceLoader.exists(path) else null
	if scene == null:
		return AABB()
	var node := scene.instantiate() as Node3D
	var acc: Array = []
	_bounds(node, Transform3D.IDENTITY, acc)
	node.free()
	return acc[0] if not acc.is_empty() else AABB()


func _run() -> void:
	var figure_box := _measure("res://Assets/kenney_space-kit/Models/GLTF format/astronautA.glb")
	var figure_units := figure_box.size.y * VIEW.UNIT_MODEL_SCALE
	var per_m := figure_units / HUMAN_M
	print("INFO Spielfigur %.4f Einheiten = %.1f m, Faktor je Meter %.4f" % [figure_units, HUMAN_M, per_m])
	_check(figure_units > 0.4 and figure_units < 0.7, "Spielfigur-Hoehe plausibel (%.4f Einheiten)" % figure_units)
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(MAPPING_PATH))
	var mapping: Dictionary = Dictionary(Dictionary(parsed).get("models", {})) if parsed is Dictionary else {}
	_check(not mapping.is_empty(), "Modell-Zuordnung laedt")
	for type_id in REAL_M.keys():
		var entry: Dictionary = Dictionary(mapping.get(type_id, {}))
		_check(not entry.is_empty(), "%s hat eine Modell-Zuordnung" % type_id)
		if entry.is_empty():
			continue
		var scale_value := float(entry.get("scale", 1.0))
		_check(absf(scale_value - per_m) <= 0.0015, "%s scale %.4f = Faktor je Meter %.4f" % [type_id, scale_value, per_m])
		var box := _measure(String(entry.get("model_path", "")))
		_check(box.size.y > 0.0, "%s Modell misst (%s)" % [type_id, box.size])
		if box.size.y <= 0.0:
			continue
		var world_m := box.size * scale_value / per_m
		var want := Vector3(float(REAL_M[type_id][0]), float(REAL_M[type_id][1]), float(REAL_M[type_id][2]))
		var ok := true
		for axis in 3:
			if absf(world_m[axis] - want[axis]) > want[axis] * TOLERANCE:
				ok = false
		var rel_figure := world_m.y / HUMAN_M
		_check(ok, "%s Weltgroesse %.2f x %.2f x %.2f m, Soll %s (+-25 %%), Hoehe = %.2f Figuren" % [type_id, world_m.x, world_m.y, world_m.z, want, rel_figure])
		_check(absf(box.position.y) * scale_value <= 0.01, "%s sitzt auf dem Boden (Unterkante %.4f Einheiten)" % [type_id, box.position.y * scale_value])
		_check(absf(float(entry.get("y_offset", 0.0))) <= 0.001, "%s y_offset 0 (Drehpunkt unten, nichts mitzuskalieren)" % type_id)
	print("PROP_SCALE passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 else 0)

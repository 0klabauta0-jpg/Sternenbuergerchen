extends SceneTree
## N3 (29.11.2026): Dach der begehbaren Gebaeude (gebaeude_dach.gd an PlaceReferenceDressing).
## Dach an ohne Einheit, aus mit eigener Einheit in der Grundflaeche, an mit nur Feind darin, wieder an, wenn die eigene geht.
## Heimatbasis unveraendert: die Originale (ohne Dach-Knoten) stehen weiter in structure_model_overrides.json.
const DRESSING = preload("res://scripts/terrain/place_reference_dressing.gd")
const INNENRAUM = preload("res://scripts/terrain/gebaeude_innenraum.gd")
var passed := 0
var failed := 0


func _init() -> void:
	call_deferred("_run")


func check(ok: bool, label: String) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
	print("PASS: " if ok else "FAIL: ", label)


func _run() -> void:
	for map_path in ["res://maps/satellite_crash_site.json", "res://maps/trade_outpost.json"]:
		var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(map_path))
		var pres: Dictionary = data.place_presentation
		var stage := Node3D.new()
		root.add_child(stage)
		var built: Dictionary = DRESSING.build(stage, pres)
		var ctrl: Node = built.get("dach", null)
		var buildings: Array = INNENRAUM.buildings(pres)
		var name: String = map_path.get_file().get_basename()
		check(ctrl != null and int(ctrl.call("building_count")) == buildings.size() and buildings.size() >= 2, "%s: %d Gebaeude mit Dach-Knoten an der Schaltstelle" % [name, int(ctrl.call("building_count")) if ctrl != null else -1])
		if ctrl == null:
			stage.free()
			continue
		ctrl.call("refresh_from_units", [], "team_alpha")
		var all_on := true
		for i in int(ctrl.call("building_count")):
			all_on = all_on and bool(ctrl.call("roof_visible", i))
		check(all_on, "%s: ohne Einheit sind alle Daecher an" % name)
		var first: Dictionary = buildings[0]
		var inside: Vector2 = Vector2(first.center)
		ctrl.call("refresh_from_units", [{"plane": inside, "team": "team_bravo"}], "team_alpha")
		check(bool(ctrl.call("roof_visible", 0)), "%s: nur Feind im Gebaeude -> Dach bleibt an" % name)
		ctrl.call("refresh_from_units", [{"plane": inside, "team": "team_alpha"}, {"plane": inside, "team": "team_bravo"}], "team_alpha")
		check(not bool(ctrl.call("roof_visible", 0)), "%s: eigene Einheit im Gebaeude -> Dach aus" % name)
		var others_on := true
		for i in range(1, int(ctrl.call("building_count"))):
			others_on = others_on and bool(ctrl.call("roof_visible", i))
		check(others_on, "%s: die anderen Daecher bleiben an" % name)
		var rect: Rect2 = INNENRAUM.plane_rect(first)
		ctrl.call("refresh_from_units", [{"plane": rect.end + Vector2(2.0, 2.0), "team": "team_alpha"}], "team_alpha")
		check(bool(ctrl.call("roof_visible", 0)), "%s: eigene Einheit wieder draussen -> Dach an" % name)
		stage.free()
	# Heimatbasis: Originale ohne Dach-Knoten, weiter in structure_model_overrides.json
	var overrides: String = FileAccess.get_file_as_string("res://data/visual/structure_model_overrides.json")
	check(overrides.contains("basis_lager_werkstatt_01.glb") and overrides.contains("basis_home_pod_4k_01.glb") and not overrides.contains("_geschlossen"), "Heimatbasis nutzt weiter die offenen Originale")
	for path in ["res://art/tripo_models_20261124/basis_lager_werkstatt_01.glb", "res://art/tripo_models_20261124/basis_home_pod_4k_01.glb"]:
		var node: Node = (load(path) as PackedScene).instantiate()
		check(node.find_child("Dach", true, false) == null, "Original ohne Dach-Knoten: " + path.get_file())
		node.free()
	for path in ["res://art/tripo_models_20261124/basis_lager_werkstatt_01_geschlossen.glb", "res://art/tripo_models_20261124/basis_home_pod_4k_01_geschlossen.glb"]:
		var node: Node = (load(path) as PackedScene).instantiate()
		check(node.find_child("Dach", true, false) != null, "Geschlossene Fassung hat den Knoten Dach: " + path.get_file())
		node.free()
	await process_frame
	print("GEBAEUDE_DACH passed=", passed, " failed=", failed)
	quit(1 if failed else 0)

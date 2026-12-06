extends SceneTree
## Absturz nach "Anflug starten" (06.12.2026): In der Release-exe fehlen extrahierte GLB-Texturen in der .pck, load() liefert fuer
## das Modell null, und instantiate() auf null stuerzt die Release-exe ab (0xc0000005). Die Editorversion meldet nur
## "Cannot call method 'instantiate' on a null value" und bricht die Funktion ab.
## Prueft: Ortsausstattung (place_reference_dressing.build) und GM01-Ausstattung ueberspringen ein vorhandenes, aber nicht als
## Szene ladbares Modell und laufen weiter. Stellvertreter fuer "nicht ladbar": eine vorhandene PNG-Datei (exists = true, keine Szene).
const DRESSING = preload("res://scripts/terrain/place_reference_dressing.gd")
## Ueber Object.call, damit der Pruefer auch gegen den alten Stand (ohne Helfer) startet und rot meldet.
var GM01: Object = load("res://scripts/terrain/frontier_gm01_layout.gd")
const NOT_A_SCENE := "res://Assets/kenney_space-kit/Isometric/rock_SW.png"
const REAL_MODEL := "res://Assets/curated/kenney/space_station/models/container-wide.glb"
var passed := 0
var failed := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	await process_frame
	_check(ResourceLoader.exists(NOT_A_SCENE) and (load(NOT_A_SCENE) as PackedScene) == null, "Stellvertreter existiert und ist keine Szene")
	var parent := Node3D.new()
	root.add_child(parent)
	var presentation := {
		"structures": [
			{"id": "kaputt_eigenmodell", "model": NOT_A_SCENE, "model_scale": 1.0, "center": [0, 0], "size": [4, 2, 3]},
			{"id": "kaputt_modell", "model": NOT_A_SCENE, "center": [10, 0], "size": [4, 2, 3]},
			{"id": "huelle", "center": [20, 0], "size": [4, 2, 3]},
		],
		"props": [
			{"path": NOT_A_SCENE, "center": [0, 10]},
			{"path": REAL_MODEL, "center": [5, 10]},
		],
	}
	var result: Variant = DRESSING.build(parent, presentation)
	_check(result is Dictionary, "Ortsausstattung laeuft trotz nicht ladbarer Modelle durch (Ergebnis %s)" % type_string(typeof(result)))
	var dressing: Node = parent.get_node_or_null("PlaceReferenceDressing")
	_check(dressing != null and dressing.get_node_or_null("kaputt_eigenmodell") == null and dressing.get_node_or_null("kaputt_modell") == null, "Nicht ladbare Gebaeudemodelle sind weggelassen")
	_check(dressing != null and dressing.get_node_or_null("huelle") != null, "Gebaeude ohne Modell bekommt weiter seine Huelle")
	var real_props := 0
	if dressing != null:
		for child: Node in dressing.get_children():
			if child.scene_file_path == REAL_MODEL: real_props += 1
	_check(real_props == 1, "Ladbare Requisite steht weiter (%d)" % real_props)
	_check(GM01.call("_instance_or_null", NOT_A_SCENE) == null, "GM01: nicht ladbares Modell ergibt null statt Absturz")
	var real: Node3D = GM01.call("_instance_or_null", REAL_MODEL)
	_check(real != null, "GM01: ladbares Modell wird instanziert")
	if real != null: real.free()
	var gm_root := Node3D.new()
	root.add_child(gm_root)
	var anchor: Variant = GM01.call("_add_field_building", gm_root, "Kaputt", NOT_A_SCENE, Vector2.ZERO, 0.0, 1.0, [], [])
	_check(anchor is Dictionary and (anchor as Dictionary).is_empty() and gm_root.get_child_count() == 0, "GM01: Feldgebaeude ohne ladbares Modell liefert leeren Anker")
	parent.free()
	gm_root.free()
	print("=== RESULTS: %d passed, %d failed ===" % [passed, failed])
	quit(1 if failed else 0)


func _check(value: bool, label: String) -> void:
	if value: passed += 1
	else: failed += 1
	print(("PASS: " if value else "FAIL: ") + label)

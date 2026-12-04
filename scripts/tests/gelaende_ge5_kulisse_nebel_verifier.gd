extends SceneTree
## Review 04.12.2026, GE5: bei jeder Aenderung des Nebelstands tonte die Ansicht alle Kulissenmodelle neu, jeweils mit rekursiver
## Knotensuche (find_children). Zaehlung ueber get_kulisse_debug_snapshot: fog_mesh_searches (Baumsuchen) und fog_writes
## (geschriebene Nebelwerte) bei zehn Nebelaenderungen ohne geaenderten Feldzustand. Erwartet: keine Suche, kein Schreiben.
## Richtigkeit: Moduswechsel schreibt den neuen Rington in jedes Ringmodell; ein spaeter gebautes Modell wird getont.
## Kuenstliche Kulissenmodelle (Node3D + MeshInstance3D) an einer echten Ansicht ohne Karte; kopflos, aendert keine Datei.
## Ausgabe: GE5_KULISSE_NEBEL passed=N failed=M
const VIEW = preload("res://scripts/terrain/terrain_map_3d_view.gd")
const ART = preload("res://scripts/terrain/frontier_art_profile.gd")
const FOW = preload("res://scripts/core/fog_of_war_mode_contract.gd")
const LANDMARKS := 20
const RING := 10
const MESHES_PER_MODEL := 2

var _passed := 0
var _failed := 0


func _init() -> void:
	call_deferred("_run")


func _check(ok: bool, text: String) -> void:
	if ok:
		_passed += 1
	else:
		_failed += 1
	print("%s: %s" % ["PASS" if ok else "FAIL", text])


func _model(holder: Node3D, index: int, ring: bool) -> Node3D:
	var root_node := Node3D.new()
	root_node.name = "%s_%03d" % ["Ring" if ring else "Landmarke", index]
	if ring:
		root_node.set_meta("kulisse_dist", 20.0 + float(index) * 3.0)
	else:
		root_node.set_meta("kulisse_cell", Vector2i(index, index))
	var model := Node3D.new()
	model.name = "Modell"
	root_node.add_child(model)
	for m in MESHES_PER_MODEL:
		var mesh := MeshInstance3D.new()
		mesh.mesh = BoxMesh.new()
		model.add_child(mesh)
	holder.add_child(root_node)
	return root_node


func _stats(view) -> Dictionary:
	var snap: Dictionary = view.get_kulisse_debug_snapshot()
	return {"searches": int(snap.get("fog_mesh_searches", -1)), "writes": int(snap.get("fog_writes", -1))}


func _ring_values_ok(view, holder: Node3D) -> bool:
	var strength: float = float(Dictionary(view.call("_kulisse_ring_fog_tone"))["strength"])
	for child in holder.get_children():
		if not child.has_meta("kulisse_dist"):
			continue
		var expected: float = ART.l4n_fog_for_distance(strength, float(child.get_meta("kulisse_dist")))
		for mesh in child.find_children("*", "MeshInstance3D", true, false):
			if not is_equal_approx(float((mesh as MeshInstance3D).get_instance_shader_parameter("l4n_fog")), expected):
				return false
	return true


func _run() -> void:
	var view = VIEW.new()
	root.add_child(view)
	view.hide()
	view.set_process(false)
	var kulisse := Node3D.new()
	view.add_child(kulisse)
	var holder := Node3D.new()
	holder.name = "Modelle"
	kulisse.add_child(holder)
	for i in LANDMARKS:
		_model(holder, i, false)
	for i in RING:
		_model(holder, i, true)
	view.set("_kulisse_root", kulisse)
	view.set("_kulisse_holder", holder)
	view.call("_update_kulisse_fog")
	var start := _stats(view)
	_check(start.searches >= 0, "Zaehler der Kulissentonung vorhanden (%s)" % str(start))
	for k in 10:
		view.set("_fog_of_war_state_signature", "ge5_nebelstand_%d" % k)
		view.call("_update_kulisse_fog")
	var after := _stats(view)
	var searches: int = after.searches - start.searches
	var writes: int = after.writes - start.writes
	print("INFO zehn Nebelaenderungen bei %d Modellen: %d Baumsuchen, %d geschriebene Nebelwerte" % [LANDMARKS + RING, searches, writes])
	_check(searches == 0, "Nebelaenderung ohne Baumsuche je Kulissenmodell (%d Suchen)" % searches)
	_check(writes == 0, "unveraenderter Nebelwert wird nicht neu geschrieben (%d Schreibvorgaenge)" % writes)
	# Moduswechsel: Rington aendert sich, jedes Ringmodell bekommt den neuen Wert.
	view.set("_fog_of_war_mode", FOW.MODE_UNEXPLORED_BLACKOUT)
	view.call("_update_kulisse_fog")
	var mode := _stats(view)
	_check(mode.writes - after.writes == RING * MESHES_PER_MODEL and _ring_values_ok(view, holder), "Moduswechsel tont alle Ringmodelle mit dem neuen Wert (%d Schreibvorgaenge)" % (mode.writes - after.writes))
	# Spaeter gebautes Modell wird getont.
	var late := _model(holder, RING, true)
	view.call("_update_kulisse_fog")
	_check(_ring_values_ok(view, holder) and late.find_children("*", "MeshInstance3D", true, false).size() == MESHES_PER_MODEL, "nachgeladenes Ringmodell traegt den aktuellen Nebelwert")
	view.queue_free()
	for i in 2:
		await process_frame
	print("=== RESULTS: %d passed, %d failed ===" % [_passed, _failed])
	print("GE5_KULISSE_NEBEL passed=%d failed=%d" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)

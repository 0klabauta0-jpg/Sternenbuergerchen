extends SceneTree
## Schatten mit Tiefe (06.12.2026, Task docs/tasks/SCHATTEN_TIEFE_2026_12_06.md).
## Kopflos, echte Karte „Satellitenbergung“ (Aschental-Referenzgelaende), Struktur; Bildbelege getrennt im Task.
##   A  Sonne: vier Kaskaden, feste Reichweite ueber alle Zoomstufen, weiche Uebergaenge, kleine Versaetze, Schatten an.
##   B  Schattenwurf: die Klippenwaende des Referenzgelaendes werfen Schatten (Hang schon vorher); Talboden und Horizontstreifen nicht.
## Aufruf: godot --headless --path . -s res://scripts/tests/schatten_tiefe_verifier.gd
## Abschluss: === RESULTS: N passed, M failed ===

const MAP = preload("res://scripts/terrain/terrain_map_data.gd")
const VIEW = preload("res://scripts/terrain/terrain_map_3d_view.gd")

var _passed := 0
var _failed := 0


func _initialize() -> void:
	create_timer(170.0).timeout.connect(func() -> void:
		print("SCHATTEN_TIEFE_TIMEOUT")
		quit(2))
	call_deferred("_run")


func _check(ok: bool, text: String) -> bool:
	if ok:
		_passed += 1
		print("PASS: ", text)
	else:
		_failed += 1
		print("FAIL: ", text)
	return ok


func _finish() -> void:
	print("=== RESULTS: %d passed, %d failed ===" % [_passed, _failed])
	quit(0 if _failed == 0 and _passed > 0 else 1)


func _run() -> void:
	var map = MAP.load_from_file("res://maps/satellite_crash_site.json")
	var view = VIEW.new()
	root.add_child(view)
	view.set_mission_atmosphere_enabled(true)
	view.configure_from_map(map, null, 30.0)
	for _i in 4:
		await process_frame
	if not _check(view.get("_reference_surface") != null and view.get("_reference_environment") != null, "Ausgangslage: Aschental-Referenzgelaende und -Umgebung geladen"):
		_finish()
		return
	var world_root := view.get("_world_root") as Node
	var light := world_root.get_node_or_null(String(VIEW.LIGHT_NAME)) as DirectionalLight3D
	if not _check(light != null, "Ausgangslage: Sonne vorhanden"):
		_finish()
		return

	# A: Sonne
	_check(light.shadow_enabled, "A: Schatten an")
	_check(light.directional_shadow_mode == DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS, "A: vier Kaskaden")
	_check(light.directional_shadow_blend_splits, "A: weiche Kaskadenuebergaenge")
	_check(is_equal_approx(light.shadow_bias, VIEW.REFERENCE_SHADOW_BIAS) and is_equal_approx(light.shadow_normal_bias, VIEW.REFERENCE_SHADOW_NORMAL_BIAS),
		"A: kleine Versaetze (%.2f / %.2f), Schatten setzen am Fuss an" % [light.shadow_bias, light.shadow_normal_bias])
	_check(light.shadow_normal_bias < 1.0, "A: Normalversatz unter 1,0 (vorher 2,0 hob die Schatten ab)")
	var distances := {}
	for size in [18.0, 34.0, 56.0, 80.0, 140.0, 34.0]:
		view.set("_camera_size", size)
		view.call("_update_camera_transform")
		view.call("_ensure_nodes")
		await process_frame
		distances[snappedf(light.directional_shadow_max_distance, 0.01)] = true
	_check(distances.size() == 1, "A: feste Reichweite ueber alle Zoomstufen (%s)" % ", ".join(distances.keys().map(func(d): return str(d))))
	var reach: float = distances.keys()[0]
	var camera := view.get("_camera") as Camera3D
	view.set("_camera_size", 80.0)
	view.call("_update_camera_transform")
	await process_frame
	var focus: Vector3 = view.call("_grid_to_3d_position", Vector2(view.get("_focus_grid_position")), 0.0)
	var depth := (focus - camera.global_position).dot(-camera.global_transform.basis.z)
	_check(reach > depth * 1.5, "A: Reichweite %.0f deckt den Boden bis zum oberen Bildrand auch bei Groesse 80 (Fokustiefe %.0f)" % [reach, depth])

	# B: Schattenwurf
	var landscape := view.find_child("AschentalReferenceLandscape", true, false)
	if _check(landscape != null, "B: Referenzlandschaft vorhanden"):
		var cliffs := landscape.get_node_or_null(String(VIEW.REFERENCE_CLIFF_PIECE_NAME)) as GeometryInstance3D
		_check(cliffs != null and cliffs.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON, "B: Klippenwaende werfen Schatten")
		var floor_piece := landscape.get_node_or_null("DurchgehenderTalboden") as GeometryInstance3D
		_check(floor_piece != null and floor_piece.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "B: Talboden wirft weiter keinen Schatten (flach, keine Eigenschatten-Streifen)")
		var slope := landscape.get_node_or_null("Hang") as GeometryInstance3D
		_check(slope == null or slope.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON, "B: Hang wirft wie in der Originalszene Schatten")
	var horizon := view.find_child("AschentalReferenceHorizon", true, false)
	if horizon != null:
		var horizon_off := true
		for piece in horizon.get_children():
			if piece is GeometryInstance3D:
				horizon_off = horizon_off and (piece as GeometryInstance3D).cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_check(horizon_off, "B: Horizontstreifen ausserhalb der Reichweite bleiben ohne Schattenwurf")

	view.queue_free()
	await process_frame
	_finish()

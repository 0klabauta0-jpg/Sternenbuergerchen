extends SceneTree
## Review 04.12.2026, GE6: Abbruch der Kartenvorbereitung waehrend der Einrichtung darf die Ansicht nicht im Bauzustand
## (_is_rendering_map) lassen. Sonst reagieren Kamera-Einpassung (fit_start_view) und Nachladen bis zum naechsten render_map nicht.
## Echte Ansicht, echte Karte (satellite_crash_site), versteckt; kopflos, aendert keine Datei.
## Ausgabe: GE6_VORBEREITUNG_ABBRUCH passed=N failed=M
const VIEW = preload("res://scripts/terrain/terrain_map_3d_view.gd")
const MAP_DATA = preload("res://scripts/terrain/terrain_map_data.gd")
const MAP := "res://maps/satellite_crash_site.json"

var _passed := 0
var _failed := 0


func _init() -> void:
	create_timer(600.0).timeout.connect(func() -> void:
		print("GE6_VORBEREITUNG_ABBRUCH_TIMEOUT")
		quit(2))
	call_deferred("_run")


func _check(ok: bool, text: String) -> void:
	if ok:
		_passed += 1
	else:
		_failed += 1
	print("%s: %s" % ["PASS" if ok else "FAIL", text])


func _run() -> void:
	var map = MAP_DATA.load_from_file(MAP)
	if map == null:
		_check(false, "Karte laedt")
		_finish()
		return
	var view = VIEW.new()
	root.add_child(view)
	view.hide()
	view.set_authoring_markers_visible(false)
	await process_frame
	view.configure_terrain_resource_prefill(map)
	# In die Einrichtung hinein (mehrere Schritte, noch nicht fertig).
	var phase := ""
	for i in 4:
		await process_frame
		phase = String(view.get_terrain_resource_preparation_snapshot().get("setup_phase", ""))
	var mid_setup: bool = bool(view.get("_is_rendering_map")) and not bool(view.get_terrain_resource_preparation_snapshot().get("setup_complete", true))
	_check(mid_setup, "Abbruch faellt in die laufende Einrichtung (Phase %s, Bauzustand %s)" % [phase, str(view.get("_is_rendering_map"))])
	view.cancel_terrain_resource_prefill()
	for i in 3:
		await process_frame
	_check(String(view.get_terrain_resource_preparation_snapshot().get("status", "")) == "cancelled", "Vorbereitung meldet Abbruch")
	_check(not bool(view.get("_is_rendering_map")), "nach dem Abbruch ist die Ansicht nicht mehr im Bauzustand (_is_rendering_map = %s)" % str(view.get("_is_rendering_map")))
	_check(not bool(view.get("_prefill_setup_pending")), "nach dem Abbruch steht keine Einrichtung mehr aus")
	# Kamera-Einpassung wirkt sofort (im Bauzustand wuerde sie nur vorgemerkt).
	view.set("_camera_size", 9.0)
	var a: Vector2 = map.get_tile_at_grid(Vector2i(20, 20)).world_position if map.get_tile_at_grid(Vector2i(20, 20)) != null else Vector2.ZERO
	var b: Vector2 = map.get_tile_at_grid(Vector2i(60, 60)).world_position if map.get_tile_at_grid(Vector2i(60, 60)) != null else Vector2(4000, 4000)
	view.fit_start_view([a, b], 12.0)
	var size_after: float = float(view.get("_camera_size"))
	_check(not is_equal_approx(size_after, 9.0), "Kamera-Einpassung nach dem Abbruch wirkt sofort (Kameragroesse 9,0 -> %.2f)" % size_after)
	view.queue_free()
	for i in 3:
		await process_frame
	_finish()


func _finish() -> void:
	VIEW.drain_orphan_pool_tasks(true)
	print("=== RESULTS: %d passed, %d failed ===" % [_passed, _failed])
	print("GE6_VORBEREITUNG_ABBRUCH passed=%d failed=%d" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)

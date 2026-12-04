extends SceneTree
## Review 04.12.2026, GE2: mit Landschaft ueberspringt der Kachelaufbau den Blocker-Felsen (glut_sandstone_04) auf Feldern, die
## eine Landmarke der Kulisse bekommen (_kulisse_hidden_cells). Die Landmarke kommt erst Bilder spaeter (_update_kulisse) und
## entfaellt ersatzlos, wenn ihr Modell nicht laedt. In dieser Zeit sieht das gesperrte Feld wie freier Boden aus.
## Spielwahrheit bleibt unberuehrt: das Feld ist in den Kartendaten gesperrt (walkable = false), das prueft Fall C.
## A. Direktstart (ohne Anflug-Vorbereitung): Ladestuecke stehen nach render_map, verdeckte Felder ohne Fels und ohne Landmarke;
##    gemessen wird, wie viele Bilder vergehen, bis alle Landmarken stehen.
## B. Fehlendes Modell (ein Landmarkentyp liefert keine Szene): nach dem Aufbau der Kulisse bleiben Felder ohne Fels und Landmarke.
## Echte Karte Ground_Mission02 (ohne Aschental-Referenzlandschaft; satellite_crash_site traegt eine und zeigt keine Kulisse), Umgebung SB_GELAENDE_LANDSCHAFT=1. Kopflos, aendert keine Datei.
## Ausgabe: GE2_LANDMARKE_FENSTER passed=N failed=M
## Stand 04.12.2026: A und B bleiben rot, bis entschieden ist, wie das Ladefenster aussehen soll (Task-Datei GE2).
const VIEW = preload("res://scripts/terrain/terrain_map_3d_view.gd")
const KULISSE = preload("res://scripts/terrain/landscape_kulisse.gd")
const MAP_DATA = preload("res://scripts/terrain/terrain_map_data.gd")
const MAP := "res://maps/Ground_Mission02_128x128.json"

var _passed := 0
var _failed := 0


func _init() -> void:
	create_timer(900.0).timeout.connect(func() -> void:
		print("GE2_LANDMARKE_FENSTER_TIMEOUT")
		quit(2))
	call_deferred("_run")


func _check(ok: bool, text: String) -> void:
	if ok:
		_passed += 1
	else:
		_failed += 1
	print("%s: %s" % ["PASS" if ok else "FAIL", text])


## Verdeckte Felder ohne stehende Landmarke (je Landmarke: Plan-Eintrag mit "cells"; gestellt = Knoten mit kulisse_cell).
func _uncovered(view) -> int:
	var placed_cells := {}
	var holder = view.get("_kulisse_holder")
	if holder != null and is_instance_valid(holder):
		for child in holder.get_children():
			if child.has_meta("kulisse_cell"):
				placed_cells[Vector2i(child.get_meta("kulisse_cell"))] = true
	var hidden: Dictionary = view.get("_kulisse_hidden_cells")
	var covered := {}
	for entry: Dictionary in Array(Dictionary(view.get("_kulisse_plan")).get("landmarks", [])):
		if placed_cells.has(Vector2i(entry["cell"])):
			for cell in Array(entry.get("cells", [])):
				covered[Vector2i(cell)] = true
	var open := 0
	for cell: Vector2i in hidden:
		if not covered.has(cell):
			open += 1
	return open


func _start_view(map, focus: Vector2):
	var view = VIEW.new()
	root.add_child(view)
	view.set_authoring_markers_visible(false)
	# Wie die Einsatzszene (mission_test_setup._configure_primary_3d_view): Einsatz-Stimmung vor dem Aufbau.
	view.set_mission_atmosphere_enabled(true)
	view.configure_from_map(map, focus, 22.0)
	return view


func _wait_kulisse(view, max_frames: int) -> int:
	var frames := 0
	while frames < max_frames and not bool(view.get_kulisse_debug_snapshot().get("nodes_built", false)):
		await process_frame
		frames += 1
	return frames


func _run() -> void:
	_check(OS.get_environment("SB_GELAENDE_LANDSCHAFT") == "1", "Landschaft per Umgebung an")
	var map = MAP_DATA.load_from_file(MAP)
	var plan: Dictionary = KULISSE.plan_landmarks(map, 1.0)
	var hidden: Dictionary = plan.get("hidden_cells", {})
	_check(not hidden.is_empty(), "Karte hat verdeckte Blocker-Felder (%d Felder, %d Landmarken)" % [hidden.size(), Array(plan.landmarks).size()])
	if hidden.is_empty():
		_finish()
		return
	var first_cell: Vector2i = hidden.keys()[0]
	var tile = map.get_tile_at_grid(first_cell)
	# C. Spielwahrheit: das verdeckte Feld ist gesperrt, gleich ob Fels oder Landmarke gezeichnet sind.
	var all_blocked := true
	for cell: Vector2i in hidden:
		all_blocked = all_blocked and not bool(map.get_tile_at_grid(cell).walkable)
	_check(all_blocked, "C: alle verdeckten Felder sind in den Kartendaten gesperrt (walkable = false)")
	# A. Direktstart.
	var started := Time.get_ticks_msec()
	var view = _start_view(map, tile.world_position)
	var render_ms := Time.get_ticks_msec() - started
	var chunk: Vector2i = view.call("_get_ground_batch_chunk_position", first_cell)
	var chunk_built: bool = Dictionary(view.get("_regional_chunk_nodes")).has(chunk)
	var open_at_start := _uncovered(view)
	print("INFO A: Landschaft aktiv=%s (Stufe %s, hex %s, Referenz %s, Streaming %s), Kulisse %s" % [str(view.get("_landscape_active")), str(view.get("_regional_height_step")), str(view.call("_uses_hex_grid")), str(view.get("_reference_surface")), str(view.get("_visual_streaming_active")), str(view.get_kulisse_debug_snapshot()).left(300)])
	print("INFO A: render_map %d ms, Stueck des Feldes %s gebaut=%s, verdeckte Felder ohne Landmarke: %d von %d" % [render_ms, str(chunk), str(chunk_built), open_at_start, hidden.size()])
	var wait_started := Time.get_ticks_msec()
	var frames: int = await _wait_kulisse(view, 6000)
	var open_after := _uncovered(view)
	print("INFO A: Kulisse fertig nach %d Bildern / %d ms (kopflos), danach ohne Landmarke: %d" % [frames, Time.get_ticks_msec() - wait_started, open_after])
	_check(chunk_built and open_at_start == 0, "A: im ersten Bild nach dem Direktstart traegt jedes verdeckte Feld Fels oder Landmarke (%d ohne)" % open_at_start)
	_check(open_after == 0, "A: nach dem Aufbau der Kulisse steht auf jedem verdeckten Feld eine Landmarke (%d ohne)" % open_after)
	view.queue_free()
	await process_frame
	# B. Fehlendes Modell: alle Landmarkentypen des Plans liefern keine Szene.
	var saved: Dictionary = KULISSE._scenes.duplicate()
	var types := {}
	for entry: Dictionary in Array(plan.landmarks):
		types[String(entry["type"])] = true
	for key: String in types:
		KULISSE._scenes[key] = null
	var view_b = _start_view(map, tile.world_position)
	await _wait_kulisse(view_b, 6000)
	var missing: Array = Array(view_b.get_kulisse_debug_snapshot().get("missing", []))
	var open_b := _uncovered(view_b)
	print("INFO B: fehlende Modelle %d, verdeckte Felder ohne Fels und Landmarke: %d" % [missing.size(), open_b])
	_check(open_b == 0, "B: fehlt ein Landmarkenmodell, zeigt das gesperrte Feld trotzdem Fels (%d Felder ohne Fels und Landmarke)" % open_b)
	view_b.queue_free()
	await process_frame
	KULISSE._scenes.clear()
	for key in saved:
		KULISSE._scenes[key] = saved[key]
	_finish()


func _finish() -> void:
	VIEW.drain_orphan_pool_tasks(true)
	if _failed > 0:
		print("ERWARTET_ROT: Entscheidung GE2 offen, siehe docs/tasks/GELAENDE_REVIEW_BEFUNDE_2026_12_04.md")
	print("=== RESULTS: %d passed, %d failed ===" % [_passed, _failed])
	print("GE2_LANDMARKE_FENSTER passed=%d failed=%d" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)

extends SceneTree
## Review 04.12.2026, GE2: mit Landschaft ueberspringt der Kachelaufbau den Blocker-Felsen (glut_sandstone_04) auf Feldern, die
## eine Landmarke der Kulisse bekommen (_kulisse_hidden_cells). Die Landmarke kommt erst Bilder spaeter (_update_kulisse) und
## entfaellt ersatzlos, wenn ihr Modell nicht laedt. In dieser Zeit sieht das gesperrte Feld wie freier Boden aus.
## Spielwahrheit bleibt unberuehrt: das Feld ist in den Kartendaten gesperrt (walkable = false), das prueft Fall C.
## Entscheidung 05.12.2026 (Task-Datei GE2): Option b umgesetzt, Option a (Ladeanzeige bis die Kulisse steht) bewusst NICHT gewaehlt.
## A. Direktstart (ohne Anflug-Vorbereitung), Modelle vorhanden: nach dem Aufbau der Kulisse steht auf jedem verdeckten Feld eine
##    Landmarke, nichts wird freigegeben oder neu gebaut. Das Ladefenster davor (verdeckte Felder ohne Fels und ohne Landmarke, bis die
##    Kulisse steht) wird nur gemessen und als NICHT_GEWAEHLT ausgewiesen; es ist kein Fehlschlag und keine Pruefung.
## B. Fehlendes Modell (alle Landmarkentypen liefern keine Szene): die Ansicht gibt die verdeckten Felder frei und baut die gebauten
##    Ladestuecke mit normalem Blocker-Fels (glut_sandstone_04) neu; danach traegt jedes freigegebene Feld in gebauten Stuecken Fels.
## Echte Karte Ground_Mission02 (ohne Aschental-Referenzlandschaft; satellite_crash_site traegt eine und zeigt keine Kulisse), Umgebung SB_GELAENDE_LANDSCHAFT=1. Kopflos, aendert keine Datei.
## Ausgabe: GE2_LANDMARKE_FENSTER passed=N failed=M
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


## Blocker-Fels (glut_sandstone_04) in den gebauten Ladestuecken: Sammelzeichnung (Instanzen) und Einzelmodelle; nur fuer Pruefer.
func _rock_count(view) -> int:
	var count := 0
	for chunk_node in Dictionary(view.get("_regional_chunk_nodes")).values():
		if not is_instance_valid(chunk_node):
			continue
		for batch in (chunk_node as Node).find_children("StaticPropBatch_glut_sandstone_04*", "MultiMeshInstance3D", true, false):
			var mm: MultiMesh = (batch as MultiMeshInstance3D).multimesh
			if mm != null:
				count += mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count
		count += (chunk_node as Node).find_children("Asset_glut_sandstone_04_*", "Node3D", true, false).size()
	return count


func _wait_rebuilds(view, max_frames: int) -> int:
	var frames := 0
	while frames < max_frames and int(view.get_kulisse_debug_snapshot().get("rock_rebuild_pending", 0)) > 0:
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
	# Option a (Ladeanzeige bis die Kulisse steht) ist nicht gewaehlt: das Ladefenster bleibt bestehen und wird nur ausgewiesen.
	print("NICHT_GEWAEHLT: Option a (Ladefenster) - im ersten Bild nach dem Direktstart %d von %d verdeckten Feldern ohne Fels und Landmarke (Stueck gebaut=%s), Kulisse nach %d Bildern fertig" % [open_at_start, hidden.size(), str(chunk_built), frames])
	_check(open_after == 0, "A: nach dem Aufbau der Kulisse steht auf jedem verdeckten Feld eine Landmarke (%d ohne)" % open_after)
	var snap_a: Dictionary = view.get_kulisse_debug_snapshot()
	_check(int(snap_a.get("released_cells", -1)) == 0 and int(snap_a.get("rock_rebuilt_chunks", -1)) == 0, "A: mit vorhandenen Modellen wird kein Feld freigegeben und kein Stueck neu gebaut (frei %d, neu gebaut %d)" % [int(snap_a.get("released_cells", -1)), int(snap_a.get("rock_rebuilt_chunks", -1))])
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
	var built_chunks: Dictionary = Dictionary(view_b.get("_regional_chunk_nodes")).duplicate()
	var rocks_before := _rock_count(view_b)
	var hidden_in_built := 0
	var built_with_hidden := {}
	for cell: Vector2i in hidden:
		var c: Vector2i = view_b.call("_get_ground_batch_chunk_position", cell)
		if built_chunks.has(c):
			hidden_in_built += 1
			built_with_hidden[c] = true
	await _wait_kulisse(view_b, 6000)
	var rebuild_frames: int = await _wait_rebuilds(view_b, 6000)
	var snap_b: Dictionary = view_b.get_kulisse_debug_snapshot()
	var missing: Array = Array(snap_b.get("missing", []))
	var open_b := _uncovered(view_b)
	var rocks_after := _rock_count(view_b)
	print("INFO B: fehlende Modelle %d, freigegeben %d, verdeckt noch %d, ohne Fels und Landmarke %d; gebaute Stuecke %d (mit verdeckten Feldern %d), neu gebaut %d nach %d Bildern; Fels in gebauten Stuecken %d -> %d (verdeckte Felder darin %d)" % [missing.size(), int(snap_b.get("released_cells", 0)), int(snap_b.get("hidden_cells", 0)), open_b, built_chunks.size(), built_with_hidden.size(), int(snap_b.get("rock_rebuilt_chunks", 0)), rebuild_frames, rocks_before, rocks_after, hidden_in_built])
	_check(missing.size() == Array(plan.landmarks).size(), "B: alle %d Landmarkenmodelle fehlen (gemeldet %d)" % [Array(plan.landmarks).size(), missing.size()])
	_check(int(snap_b.get("released_cells", 0)) == hidden.size() and int(snap_b.get("hidden_cells", -1)) == 0 and open_b == 0, "B: fehlt das Landmarkenmodell, werden alle %d verdeckten Felder freigegeben (frei %d, verdeckt noch %d, ohne Fels und Landmarke %d)" % [hidden.size(), int(snap_b.get("released_cells", 0)), int(snap_b.get("hidden_cells", -1)), open_b])
	_check(int(snap_b.get("rock_rebuild_pending", -1)) == 0 and int(snap_b.get("rock_rebuilt_chunks", 0)) == built_with_hidden.size(), "B: jedes gebaute Stueck mit freigegebenen Feldern ist neu gebaut (%d von %d, wartend %d)" % [int(snap_b.get("rock_rebuilt_chunks", 0)), built_with_hidden.size(), int(snap_b.get("rock_rebuild_pending", -1))])
	_check(hidden_in_built > 0 and rocks_after - rocks_before == hidden_in_built, "B: freigegebene Felder in gebauten Stuecken tragen Blocker-Fels (%d neue Felsen fuer %d Felder)" % [rocks_after - rocks_before, hidden_in_built])
	var still_blocked := true
	for cell: Vector2i in hidden:
		still_blocked = still_blocked and not bool(map.get_tile_at_grid(cell).walkable)
	_check(still_blocked, "B: freigegebene Felder bleiben in den Kartendaten gesperrt (reine Darstellung)")
	view_b.queue_free()
	await process_frame
	KULISSE._scenes.clear()
	for key in saved:
		KULISSE._scenes[key] = saved[key]
	_finish()


func _finish() -> void:
	VIEW.drain_orphan_pool_tasks(true)
	print("=== RESULTS: %d passed, %d failed ===" % [_passed, _failed])
	print("GE2_LANDMARKE_FENSTER passed=%d failed=%d" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)

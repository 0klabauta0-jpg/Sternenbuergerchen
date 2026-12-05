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
##    Kosten je Neubau und Bildzeiten werden als MESSUNG ausgegeben (nur Messwert, keine Zeitschranke).
## E. Kartenneuaufbau (render_map) mitten in der Warteliste: keine doppelten Stuecke, gleiche Felszahl wie beim ersten Aufbau.
## D. Vorbereiteter Zwischenspeicher (configure_terrain_resource_prefill -> set_prepared_terrain_resource_cache): betroffene Stuecke
##    kommen nicht aus dem Zwischenspeicher, capture_chunk ueberschreibt ihn nicht, Entladen/Wiederladen bringt Fels zurueck, eine
##    zweite Ansicht mit vorhandenen Modellen bekommt keinen Fels auf Landmarkenfeldern.
## G. Gemischt: nur ein Landmarkentyp fehlt; nur dessen Felder werden frei, die uebrigen Landmarken stehen.
## Echte Karte Ground_Mission02 (ohne Aschental-Referenzlandschaft; satellite_crash_site traegt eine und zeigt keine Kulisse), Umgebung SB_GELAENDE_LANDSCHAFT=1. Kopflos, aendert keine Datei.
## Ausgabe: GE2_LANDMARKE_FENSTER passed=N failed=M
const VIEW = preload("res://scripts/terrain/terrain_map_3d_view.gd")
const KULISSE = preload("res://scripts/terrain/landscape_kulisse.gd")
const MAP_DATA = preload("res://scripts/terrain/terrain_map_data.gd")
const MAP := "res://maps/Ground_Mission02_128x128.json"

var _passed := 0
var _failed := 0


func _init() -> void:
	create_timer(1800.0).timeout.connect(func() -> void:
		print("GE2_LANDMARKE_FENSTER_TIMEOUT")
		quit(2))
	call_deferred("_run")


func _check(ok: bool, text: String) -> bool:
	if ok:
		_passed += 1
	else:
		_failed += 1
	print("%s: %s" % ["PASS" if ok else "FAIL", text])
	return ok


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


func _start_view(map, focus: Vector2, cache: RefCounted = null):
	var view = VIEW.new()
	root.add_child(view)
	view.set_authoring_markers_visible(false)
	# Wie die Einsatzszene (mission_test_setup._configure_primary_3d_view): Einsatz-Stimmung vor dem Aufbau.
	view.set_mission_atmosphere_enabled(true)
	if cache != null:
		view.set_prepared_terrain_resource_cache(cache)
	view.configure_from_map(map, focus, 22.0)
	return view


func _wait_kulisse(view, max_frames: int) -> int:
	var frames := 0
	while frames < max_frames and not bool(view.get_kulisse_debug_snapshot().get("nodes_built", false)):
		await process_frame
		frames += 1
	return frames


func _rock_count_node(chunk_node) -> int:
	var count := 0
	for batch in (chunk_node as Node).find_children("StaticPropBatch_glut_sandstone_04*", "MultiMeshInstance3D", true, false):
		var mm: MultiMesh = (batch as MultiMeshInstance3D).multimesh
		if mm != null:
			count += mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count
	count += (chunk_node as Node).find_children("Asset_glut_sandstone_04_*", "Node3D", true, false).size()
	return count


## Blocker-Fels (glut_sandstone_04) in den gebauten Ladestuecken: Sammelzeichnung (Instanzen) und Einzelmodelle; nur fuer Pruefer.
func _rock_count(view) -> int:
	var count := 0
	for chunk_node in Dictionary(view.get("_regional_chunk_nodes")).values():
		if is_instance_valid(chunk_node):
			count += _rock_count_node(chunk_node)
	return count


func _chunks_with_hidden(view, hidden: Dictionary, built: Dictionary) -> Dictionary:
	var result := {}
	for cell: Vector2i in hidden:
		var c: Vector2i = view.call("_get_ground_batch_chunk_position", cell)
		if built.has(c):
			result[c] = true
	return result


func _hidden_in(view, hidden: Dictionary, built: Dictionary) -> int:
	var count := 0
	for cell: Vector2i in hidden:
		if built.has(view.call("_get_ground_batch_chunk_position", cell)):
			count += 1
	return count


## Stuecke unter der Kartenwurzel (ohne zum Loeschen vorgemerkte) gegen das Verzeichnis der Ansicht.
func _tree_counts(view) -> Dictionary:
	var map_root: Node = view.get("_map_root")
	var in_tree := 0
	for child in map_root.get_children():
		if not child.is_queued_for_deletion() and String(child.name).begins_with("TerrainChunk_"):
			in_tree += 1
	var nodes: Dictionary = view.get("_regional_chunk_nodes")
	var outside := 0
	for node in nodes.values():
		if not is_instance_valid(node) or node.get_parent() != map_root or node.is_queued_for_deletion():
			outside += 1
	return {"im_baum": in_tree, "verzeichnis": nodes.size(), "verzeichnis_nicht_im_baum": outside}


func _tree_consistent(view) -> bool:
	var counts := _tree_counts(view)
	return int(counts.im_baum) == int(counts.verzeichnis) and int(counts.verzeichnis_nicht_im_baum) == 0


## Bildzeiten bis die Kulisse steht und keine Neubauten mehr warten; Bilder mit Neubau getrennt.
func _measure_until_done(view, max_frames: int) -> Dictionary:
	var rebuild_frames: Array = []
	var other_frames: Array = []
	var last := Time.get_ticks_usec()
	var prev := int(view.get_kulisse_debug_snapshot().get("rock_rebuilt_chunks", 0))
	var frames := 0
	while frames < max_frames:
		var snap: Dictionary = view.get_kulisse_debug_snapshot()
		if bool(snap.get("nodes_built", false)) and int(snap.get("rock_rebuild_pending", 0)) == 0:
			break
		await process_frame
		frames += 1
		var now := Time.get_ticks_usec()
		var n := int(view.get_kulisse_debug_snapshot().get("rock_rebuilt_chunks", 0))
		if n > prev:
			rebuild_frames.append(now - last)
		else:
			other_frames.append(now - last)
		prev = n
		last = now
	# Vergleich: zehn Bilder danach ohne Neubau.
	for i in 10:
		await process_frame
		var now2 := Time.get_ticks_usec()
		other_frames.append(now2 - last)
		last = now2
	rebuild_frames.sort()
	other_frames.sort()
	return {"rebuild": rebuild_frames, "other": other_frames, "frames": frames}


func _ms(values: Array, median: bool) -> float:
	if values.is_empty():
		return -1.0
	return float(values[values.size() / 2] if median else values.back()) / 1000.0


func _print_costs(label: String, view, timing: Dictionary) -> void:
	var snap: Dictionary = view.get_kulisse_debug_snapshot()
	var rebuilt := int(snap.get("rock_rebuilt_chunks", 0))
	var prof: Dictionary = view.get_load_profile()
	print("MESSUNG %s: Neubau je Stueck Mittel %.1f ms, Maximum %.1f ms (%d Stuecke); Bilder mit Neubau n=%d Median %.1f ms Maximum %.1f ms; uebrige Bilder n=%d Median %.1f ms Maximum %.1f ms; frame_kulisse_max %.1f ms (kopflos, tritt nur bei fehlendem Modell auf)" % [label,
		float(int(snap.get("rock_rebuild_usec_total", 0))) / 1000.0 / maxf(rebuilt, 1), float(int(snap.get("rock_rebuild_usec_max", 0))) / 1000.0, rebuilt,
		Array(timing.rebuild).size(), _ms(timing.rebuild, true), _ms(timing.rebuild, false), Array(timing.other).size(), _ms(timing.other, true), _ms(timing.other, false),
		float(int(prof.get("frame_kulisse_max_usec", 0))) / 1000.0])


func _set_missing(types: Dictionary) -> void:
	for key: String in types:
		KULISSE._scenes[key] = null


func _restore_scenes(saved: Dictionary) -> void:
	KULISSE._scenes.clear()
	for key in saved:
		KULISSE._scenes[key] = saved[key]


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
	var focus: Vector2 = tile.world_position
	# C. Spielwahrheit: das verdeckte Feld ist gesperrt, gleich ob Fels oder Landmarke gezeichnet sind.
	var all_blocked := true
	for cell: Vector2i in hidden:
		all_blocked = all_blocked and not bool(map.get_tile_at_grid(cell).walkable)
	_check(all_blocked, "C: alle verdeckten Felder sind in den Kartendaten gesperrt (walkable = false)")
	# A. Direktstart.
	var started := Time.get_ticks_msec()
	var view = _start_view(map, focus)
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
	var rocks_a := _rock_count(view)
	view.queue_free()
	await process_frame
	# B. Fehlendes Modell: alle Landmarkentypen des Plans liefern keine Szene. Kosten je Bild messen (nur Ausgabe, keine Zeitschranke).
	var saved: Dictionary = KULISSE._scenes.duplicate()
	var types := {}
	for entry: Dictionary in Array(plan.landmarks):
		types[String(entry["type"])] = true
	_set_missing(types)
	var view_b = _start_view(map, focus)
	var built_chunks: Dictionary = Dictionary(view_b.get("_regional_chunk_nodes")).duplicate()
	var rocks_before := _rock_count(view_b)
	var built_with_hidden := _chunks_with_hidden(view_b, hidden, built_chunks)
	var hidden_in_built := _hidden_in(view_b, hidden, built_chunks)
	var timing: Dictionary = await _measure_until_done(view_b, 6000)
	var snap_b: Dictionary = view_b.get_kulisse_debug_snapshot()
	var missing: Array = Array(snap_b.get("missing", []))
	var open_b := _uncovered(view_b)
	var rocks_after := _rock_count(view_b)
	print("INFO B: fehlende Modelle %d, freigegeben %d, verdeckt noch %d, ohne Fels und Landmarke %d; gebaute Stuecke %d (mit verdeckten Feldern %d), neu gebaut %d; Fels in gebauten Stuecken %d -> %d (verdeckte Felder darin %d; mit Modellen %d)" % [missing.size(), int(snap_b.get("released_cells", 0)), int(snap_b.get("hidden_cells", 0)), open_b, built_chunks.size(), built_with_hidden.size(), int(snap_b.get("rock_rebuilt_chunks", 0)), rocks_before, rocks_after, hidden_in_built, rocks_a])
	_print_costs("B (Direktstart, ohne Zwischenspeicher)", view_b, timing)
	_check(missing.size() == Array(plan.landmarks).size(), "B: alle %d Landmarkenmodelle fehlen (gemeldet %d)" % [Array(plan.landmarks).size(), missing.size()])
	_check(int(snap_b.get("released_cells", 0)) == hidden.size() and int(snap_b.get("hidden_cells", -1)) == 0 and open_b == 0, "B: fehlt das Landmarkenmodell, werden alle %d verdeckten Felder freigegeben (frei %d, verdeckt noch %d, ohne Fels und Landmarke %d)" % [hidden.size(), int(snap_b.get("released_cells", 0)), int(snap_b.get("hidden_cells", -1)), open_b])
	_check(int(snap_b.get("rock_rebuild_pending", -1)) == 0 and int(snap_b.get("rock_rebuilt_chunks", 0)) == built_with_hidden.size(), "B: jedes gebaute Stueck mit freigegebenen Feldern ist neu gebaut (%d von %d, wartend %d)" % [int(snap_b.get("rock_rebuilt_chunks", 0)), built_with_hidden.size(), int(snap_b.get("rock_rebuild_pending", -1))])
	_check(hidden_in_built > 0 and rocks_after - rocks_before == hidden_in_built, "B: freigegebene Felder in gebauten Stuecken tragen Blocker-Fels (%d neue Felsen fuer %d Felder)" % [rocks_after - rocks_before, hidden_in_built])
	var still_blocked := true
	for cell: Vector2i in hidden:
		still_blocked = still_blocked and not bool(map.get_tile_at_grid(cell).walkable)
	_check(still_blocked, "B: freigegebene Felder bleiben in den Kartendaten gesperrt (reine Darstellung)")
	_check(_tree_consistent(view_b), "B: keine doppelten Stuecke (%s)" % str(_tree_counts(view_b)))
	view_b.queue_free()
	await process_frame
	# E. Kartenneuaufbau mitten in der Warteliste (Modelle fehlen weiter).
	await _case_rebuild_mid_queue(map, focus, rocks_after)
	# D. Vorbereiteter Zwischenspeicher, Entladen/Wiederladen, zweite Ansicht.
	await _case_prepared_cache(map, focus, hidden, rocks_a, rocks_after, saved, types)
	# G. Gemischt: nur ein Landmarkentyp fehlt.
	_restore_scenes(saved)
	await _case_mixed(map, focus, plan, hidden)
	_restore_scenes(saved)
	_finish()


## E: render_map waehrend Neubauten warten; danach keine doppelten Stuecke und dieselbe Felszahl wie beim ersten Aufbau.
func _case_rebuild_mid_queue(map, focus: Vector2, rocks_reference: int) -> void:
	var view = _start_view(map, focus)
	var frames := 0
	while frames < 6000 and int(view.get_kulisse_debug_snapshot().get("rock_rebuild_pending", 0)) == 0 and not bool(view.get_kulisse_debug_snapshot().get("nodes_built", false)):
		await process_frame
		frames += 1
	var pending := int(view.get_kulisse_debug_snapshot().get("rock_rebuild_pending", 0))
	var rebuilt_before := int(view.get_kulisse_debug_snapshot().get("rock_rebuilt_chunks", 0))
	_check(pending > 0, "E: Warteliste ist beim Neuaufbau nicht leer (wartend %d, schon neu gebaut %d, nach %d Bildern)" % [pending, rebuilt_before, frames])
	view.render_map()
	var snap_now: Dictionary = view.get_kulisse_debug_snapshot()
	print("INFO E: direkt nach render_map wartend %d, frei %d, verdeckt %d" % [int(snap_now.get("rock_rebuild_pending", -1)), int(snap_now.get("released_cells", -1)), int(snap_now.get("hidden_cells", -1))])
	await _measure_until_done(view, 6000)
	for i in 2:
		await process_frame
	var counts := _tree_counts(view)
	var rocks := _rock_count(view)
	var snap: Dictionary = view.get_kulisse_debug_snapshot()
	print("INFO E: nach render_map fertig %s, Fels %d (erster Aufbau %d), frei %d, neu gebaut %d" % [str(counts), rocks, rocks_reference, int(snap.get("released_cells", -1)), int(snap.get("rock_rebuilt_chunks", -1))])
	_check(_tree_consistent(view), "E: nach dem Neuaufbau keine doppelten Stuecke (Knoten unter _map_root %d = Verzeichnis %d, ausserhalb %d)" % [int(counts.im_baum), int(counts.verzeichnis), int(counts.verzeichnis_nicht_im_baum)])
	_check(rocks == rocks_reference and int(snap.get("hidden_cells", -1)) == 0, "E: nach dem Neuaufbau dieselbe Felszahl wie beim ersten Aufbau (%d, erwartet %d)" % [rocks, rocks_reference])
	view.queue_free()
	await process_frame


func _cache_fingerprints(cache: RefCounted) -> Dictionary:
	var result := {}
	var chunks: Dictionary = cache.get("_chunks")
	for c in chunks:
		result[c] = String(Dictionary(chunks[c]).get("fingerprint", ""))
	return result


## D: Vorbereitung (versteckt, fuellt den Zwischenspeicher) mit fehlenden Modellen, Uebergabe an die Einsatzansicht.
func _case_prepared_cache(map, focus: Vector2, hidden: Dictionary, rocks_models_present: int, rocks_released: int, saved: Dictionary, types: Dictionary) -> void:
	var prep = VIEW.new()
	root.add_child(prep)
	prep.hide()
	prep.set_authoring_markers_visible(false)
	prep.set_mission_atmosphere_enabled(true)
	prep.configure_terrain_resource_prefill(map)
	var deadline := Time.get_ticks_msec() + 900000
	while prep.get_terrain_resource_preparation_snapshot().status == "preparing_resources" and Time.get_ticks_msec() < deadline:
		await process_frame
	var cache: RefCounted = prep.get_prepared_terrain_resource_cache()
	var prep_snap: Dictionary = prep.get_kulisse_debug_snapshot()
	print("INFO D: Vorbereitung %s, Kulisse der Vorbereitung: frei %d, neu gebaut %d" % [String(prep.get_terrain_resource_preparation_snapshot().status), int(prep_snap.get("released_cells", -1)), int(prep_snap.get("rock_rebuilt_chunks", -1))])
	_check(cache != null, "D: Vorbereitung liefert den Zwischenspeicher (%s)" % String(prep.get_terrain_resource_preparation_snapshot().status))
	prep.queue_free()
	await process_frame
	if cache == null:
		return
	var fingerprints := _cache_fingerprints(cache)
	var mission = _start_view(map, focus, cache)
	var built: Dictionary = Dictionary(mission.get("_regional_chunk_nodes")).duplicate()
	var affected := _chunks_with_hidden(mission, hidden, built)
	var restores_start := int(mission.get_terrain_resource_preparation_snapshot().get("resource_restore_count", 0))
	var timing: Dictionary = await _measure_until_done(mission, 6000)
	var snap: Dictionary = mission.get_kulisse_debug_snapshot()
	var rocks := _rock_count(mission)
	print("INFO D: Stuecke aus dem Zwischenspeicher beim Start %d, betroffen %d, neu gebaut %d, Fels %d (Direktstart mit Freigabe %d)" % [restores_start, affected.size(), int(snap.get("rock_rebuilt_chunks", 0)), rocks, rocks_released])
	_print_costs("D (mit vorbereitetem Zwischenspeicher)", mission, timing)
	_check(restores_start > 0, "D: Einsatzansicht holt Stuecke aus dem Zwischenspeicher (%d)" % restores_start)
	_check(int(snap.get("rock_rebuilt_chunks", 0)) == affected.size() and rocks == rocks_released, "D: betroffene Stuecke sind ohne Zwischenspeicher mit Fels neu gebaut (%d von %d, Fels %d, erwartet %d)" % [int(snap.get("rock_rebuilt_chunks", 0)), affected.size(), rocks, rocks_released])
	_check(_tree_consistent(mission), "D: keine doppelten Stuecke (%s)" % str(_tree_counts(mission)))
	# Entladen und Wiederladen eines betroffenen Stuecks.
	var nodes: Dictionary = mission.get("_regional_chunk_nodes")
	var target := Vector2i(999999, 999999)
	for c: Vector2i in affected:
		if nodes.has(c):
			target = c
			break
	if _check(target.x != 999999, "D: betroffenes Stueck zum Entladen vorhanden (%s)" % str(target)):
		var rock_before := _rock_count_node(nodes[target])
		var restores_before := int(mission.get_terrain_resource_preparation_snapshot().get("resource_restore_count", 0))
		mission.call("_remove_regional_chunk", target)
		mission.call("_build_regional_chunk", target)
		var rock_reload := _rock_count_node(Dictionary(mission.get("_regional_chunk_nodes"))[target])
		var restores_after := int(mission.get_terrain_resource_preparation_snapshot().get("resource_restore_count", 0))
		_check(rock_reload == rock_before and rock_before > 0 and restores_after == restores_before, "D: entladenes und wieder geladenes Stueck %s kommt mit Fels zurueck, nicht aus dem Zwischenspeicher (Fels %d -> %d, Wiederherstellungen %d -> %d)" % [str(target), rock_before, rock_reload, restores_before, restores_after])
	var same := fingerprints == _cache_fingerprints(cache)
	_check(same and not fingerprints.is_empty(), "D: capture_chunk ueberschreibt den Zwischenspeicher nicht mit einer Fels-Fassung (%d Stuecke, Pruefsummen gleich=%s)" % [fingerprints.size(), str(same)])
	mission.queue_free()
	await process_frame
	# Zweite Ansicht derselben Karte und desselben Zwischenspeichers, Modelle wieder da: nichts freigegeben, kein Fels auf Landmarkenfeldern.
	_restore_scenes(saved)
	var second = _start_view(map, focus, cache)
	await _measure_until_done(second, 6000)
	var snap2: Dictionary = second.get_kulisse_debug_snapshot()
	var rocks2 := _rock_count(second)
	var open2 := _uncovered(second)
	print("INFO D2: zweite Ansicht mit Modellen: frei %d, neu gebaut %d, Fels %d (Direktstart mit Modellen %d), ohne Landmarke %d" % [int(snap2.get("released_cells", -1)), int(snap2.get("rock_rebuilt_chunks", -1)), rocks2, rocks_models_present, open2])
	_check(int(snap2.get("released_cells", -1)) == 0 and rocks2 == rocks_models_present and open2 == 0, "D: zweite Ansicht mit vorhandenen Modellen bekommt aus dem Zwischenspeicher keinen Fels auf Landmarkenfeldern (Fels %d, erwartet %d, ohne Landmarke %d)" % [rocks2, rocks_models_present, open2])
	second.queue_free()
	await process_frame
	_set_missing(types)


## G: nur ein Landmarkentyp fehlt (der seltenste); nur dessen Felder werden frei, alle uebrigen Landmarken stehen.
func _case_mixed(map, focus: Vector2, plan: Dictionary, hidden: Dictionary) -> void:
	var counts := {}
	for entry: Dictionary in Array(plan.landmarks):
		counts[String(entry["type"])] = int(counts.get(String(entry["type"]), 0)) + 1
	var one_type := ""
	for key: String in counts:
		if one_type.is_empty() or int(counts[key]) < int(counts[one_type]):
			one_type = key
	var expect_cells := {}
	for entry: Dictionary in Array(plan.landmarks):
		if String(entry["type"]) == one_type:
			for cell in Array(entry.get("cells", [])):
				expect_cells[Vector2i(cell)] = true
	KULISSE._scenes[one_type] = null
	var view = _start_view(map, focus)
	await _measure_until_done(view, 6000)
	var snap: Dictionary = view.get_kulisse_debug_snapshot()
	var holder = view.get("_kulisse_holder")
	var placed_landmarks := 0
	var wrong_type := 0
	for child in (holder as Node).get_children():
		if child.has_meta("kulisse_cell"):
			placed_landmarks += 1
			if String(child.get_meta("kulisse_type", "")) == one_type:
				wrong_type += 1
	var remaining: Dictionary = view.get("_kulisse_hidden_cells")
	var released_ok := true
	for cell: Vector2i in expect_cells:
		released_ok = released_ok and not remaining.has(cell)
	var expect_landmarks := Array(plan.landmarks).size() - int(counts[one_type])
	var open := _uncovered(view)
	print("INFO G: Typ %s fehlt (%d Landmarken, %d Felder): frei %d, verdeckt noch %d, Landmarken gestellt %d (erwartet %d), neu gebaut %d" % [one_type, int(counts[one_type]), expect_cells.size(), int(snap.get("released_cells", -1)), int(snap.get("hidden_cells", -1)), placed_landmarks, expect_landmarks, int(snap.get("rock_rebuilt_chunks", -1))])
	_check(int(snap.get("released_cells", -1)) == expect_cells.size() and released_ok and int(snap.get("hidden_cells", -1)) == hidden.size() - expect_cells.size(), "G: nur die %d Felder des fehlenden Typs %s werden freigegeben (frei %d, verdeckt noch %d von %d)" % [expect_cells.size(), one_type, int(snap.get("released_cells", -1)), int(snap.get("hidden_cells", -1)), hidden.size()])
	_check(placed_landmarks == expect_landmarks and wrong_type == 0 and open == 0, "G: vorhandene Landmarken bleiben stehen (%d von %d, ohne Fels und Landmarke %d)" % [placed_landmarks, expect_landmarks, open])
	view.queue_free()
	await process_frame


func _finish() -> void:
	VIEW.drain_orphan_pool_tasks(true)
	print("=== RESULTS: %d passed, %d failed ===" % [_passed, _failed])
	print("GE2_LANDMARKE_FENSTER passed=%d failed=%d" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)

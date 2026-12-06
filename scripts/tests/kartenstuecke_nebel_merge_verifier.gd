extends SceneTree
## Kartenstück-Wechsel ohne Nebel-Zusammenführen im Decal-Modus (06.12.2026, Task docs/tasks/KARTENSTUECKE_ZOOM_RUCKELN_2026_12_06.md).
## Kopflos, echte TerrainMap3DView mit Hexkarte und Kartenstücken:
##   A  known_terrain (Decal): Veröffentlichen neuer Stücke führt den Nebel-Zwischenspeicher nicht zusammen, merkt ihn vor.
##   B  Moduswechsel auf den MultiMesh-Weg holt das Zusammenführen nach; Ergebnis = Felder genau der veröffentlichten Stücke.
##   C  Auf dem MultiMesh-Weg wird beim Veröffentlichen sofort zusammengeführt (nichts vorgemerkt).
##   D  Leeren des Nebel-Zwischenspeichers und neuer Kartenaufbau lassen keine veraltete Vormerkung stehen.
## Aufruf (Landschaft aus, wie GE4): SB_GELAENDE_LANDSCHAFT=0 godot --headless --path . -s res://scripts/tests/kartenstuecke_nebel_merge_verifier.gd
## Abschluss: === RESULTS: N passed, M failed ===

const VIEW_SCRIPT = preload("res://scripts/terrain/terrain_map_3d_view.gd")
const MAP_DATA = preload("res://scripts/terrain/terrain_map_data.gd")

var passed := 0
var failed := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, label: String) -> bool:
	if ok:
		passed += 1
		print("PASS: ", label)
	else:
		failed += 1
		print("FAIL: ", label)
	return ok


func _set_state(view: Node, mode: String, ids: Array, revision: int) -> void:
	view.call("set_fog_of_war_state", {"mode": mode, "team_id": "team_alpha", "visibility_revision": revision,
		"terrain_knowledge": {"visible_tile_ids": ids, "explored_tile_ids": ids}})


func _expected_ids(view: Node, chunks: Dictionary) -> Dictionary:
	var cache: Dictionary = view.get("_regional_fow_render_cache")
	var out := {}
	for chunk in chunks:
		for id in PackedStringArray(Dictionary(cache[chunk]).ids):
			out[id] = true
	return out


func _as_set(ids: PackedStringArray) -> Dictionary:
	var out := {}
	for id in ids:
		out[id] = true
	return out


func _subset(view: Node, take_first_half: bool) -> Dictionary:
	var keys: Array = Dictionary(view.get("_regional_chunk_nodes")).keys()
	keys.sort()
	var half := maxi(1, keys.size() / 2)
	var out := {}
	for index in range(keys.size()):
		if (index < half) == take_first_half:
			out[keys[index]] = true
	return out


func _make_map():
	# Regionalkarte (Version 3), damit die Ansicht Kartenstücke streamt; eine leere Karte hat keine.
	var tiles: Array = []
	for r in range(22):
		for q in range(30):
			tiles.append({"grid_position": {"x": q, "y": r}, "type_id": "ground_flat", "height_level": 0, "walkable": true, "blocks_los": false})
	var raw := {"map_name": "Nebel Merge Probe", "terrain_visual_theme_id": "frontier_illustrated_v1", "grid_topology": "hex_axial_v1", "tactical_grid_rules": "hex_tactical_v1",
		"regional_terrain_version": 3, "terrain_height_rules": "explicit_hex_ramps_v1", "grid_size": {"x": 30, "y": 22}, "tiles": tiles}
	var file := FileAccess.open("user://kartenstuecke_nebel_merge_map.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(raw))
	file.close()
	return MAP_DATA.load_from_file("user://kartenstuecke_nebel_merge_map.json")


func _run() -> void:
	var holder := Node.new()
	holder.name = "Mission"
	root.add_child(holder)
	await process_frame
	var view: Node = VIEW_SCRIPT.new()
	view.name = "Primary3DView"
	holder.add_child(view)
	view.set_process(false)
	var map = _make_map()
	view.call("configure_from_map", map)
	await process_frame
	var all_ids: Array = []
	for tile in Array(map.get_tiles()):
		all_ids.append(String(tile.tile_id))
	_set_state(view, "known_terrain", all_ids.slice(0, 20), 1)
	# Alle Stücke bauen, wie es das Streaming stufenweise tut.
	for chunk in Dictionary(view.get("_regional_tiles_by_chunk")).keys():
		if not Dictionary(view.get("_regional_chunk_nodes")).has(chunk):
			view.call("_build_regional_chunk", chunk)
	var chunk_count: int = Dictionary(view.get("_regional_chunk_nodes")).size()
	if not _check(chunk_count >= 2 and bool(view.call("_is_fow_known_decal_mode")), "Ausgangslage: Hexkarte mit %d Kartenstücken, Decal-Modus aktiv" % chunk_count):
		print("=== RESULTS: %d passed, %d failed ===" % [passed, failed])
		quit(1)
		return

	var first := _subset(view, true)
	var second := _subset(view, false)
	view.call("_publish_regional_chunks", first)
	var ids_before := PackedStringArray(view.get("_fow_overlay_render_tile_ids"))
	var deferred_before: int = int(view.get("_fow_overlay_regional_merge_deferred_count"))
	view.call("_publish_regional_chunks", second)
	_check(int(view.get("_fow_overlay_regional_merge_deferred_count")) == deferred_before + 1 and not Dictionary(view.get("_fow_overlay_regional_merge_pending")).is_empty(), "A: Stückwechsel im Decal-Modus merkt das Zusammenführen nur vor")
	_check(PackedStringArray(view.get("_fow_overlay_render_tile_ids")) == ids_before, "A: der Nebel-Zwischenspeicher bleibt unangetastet (kein Zusammenführen)")

	var catchup_before: int = int(view.get("_fow_overlay_regional_merge_catchup_count"))
	_set_state(view, "unexplored_blackout", all_ids.slice(0, 20), 2)
	_check(int(view.get("_fow_overlay_regional_merge_catchup_count")) == catchup_before + 1 and Dictionary(view.get("_fow_overlay_regional_merge_pending")).is_empty(), "B: Wechsel auf den MultiMesh-Weg holt das Zusammenführen nach")
	_check(_as_set(PackedStringArray(view.get("_fow_overlay_render_tile_ids"))) == _expected_ids(view, second), "B: nachgeholtes Ergebnis = Felder genau der zuletzt veröffentlichten Stücke")

	var deferred_mm: int = int(view.get("_fow_overlay_regional_merge_deferred_count"))
	view.call("_publish_regional_chunks", first)
	_check(int(view.get("_fow_overlay_regional_merge_deferred_count")) == deferred_mm and Dictionary(view.get("_fow_overlay_regional_merge_pending")).is_empty(), "C: auf dem MultiMesh-Weg nichts vorgemerkt")
	_check(_as_set(PackedStringArray(view.get("_fow_overlay_render_tile_ids"))) == _expected_ids(view, first), "C: auf dem MultiMesh-Weg sofort zusammengeführt")

	_set_state(view, "known_terrain", all_ids.slice(0, 20), 3)
	view.call("_publish_regional_chunks", second)
	_check(not Dictionary(view.get("_fow_overlay_regional_merge_pending")).is_empty(), "D: Vormerkung vorhanden")
	view.call("_clear_fow_overlay_runtime_cache", false)
	_check(Dictionary(view.get("_fow_overlay_regional_merge_pending")).is_empty(), "D: Leeren des Nebel-Zwischenspeichers verwirft die Vormerkung")
	view.call("_publish_regional_chunks", second)
	view.call("render_map", map)
	await process_frame
	# Der Neuaufbau darf seine eigenen Stücke gleich wieder vormerken, aber kein Stück aus dem alten Bestand.
	var stale := 0
	for chunk in Dictionary(view.get("_fow_overlay_regional_merge_pending")):
		if not Dictionary(view.get("_regional_chunk_nodes")).has(chunk):
			stale += 1
	_check(stale == 0, "D: nach neuem Kartenaufbau nur Stücke des neuen Bestands vorgemerkt (%d veraltet)" % stale)

	holder.queue_free()
	await process_frame
	print("=== RESULTS: %d passed, %d failed ===" % [passed, failed])
	quit(1 if failed else 0)

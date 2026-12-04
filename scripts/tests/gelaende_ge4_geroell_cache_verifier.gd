extends SceneTree
## Review 04.12.2026, GE4: Hexfelder-Modus (Landschaft aus). Das Geroell am Wandfuss haengt am Ladestueck und wird mit seinem
## Sichtbarkeitszustand in den Ressourcen-Zwischenspeicher geschrieben. Ein aus dem Zwischenspeicher geholtes Stueck muss die
## Sichtbarkeit der aufnehmenden Ansicht zeigen (Kamera weit = Geroell aus), nicht die der Vorbereitung (Kamera nah = an).
## Kleine kuenstliche Regionalkarte mit Klippe (nur unter user://, isoliert). Umgebung: SB_GELAENDE_LANDSCHAFT=0.
## LIEST/SCHREIBT user://: nur mit umgeleitetem APPDATA ausfuehren (review2_isolated_user_guard, SB_REVIEW2_USER_DIR).
## Ausgabe: GE4_GEROELL_CACHE passed=N failed=M
const GUARD = preload("res://scripts/tests/review2_isolated_user_guard.gd")
const MAP = preload("res://scripts/terrain/terrain_map_data.gd")
const VIEW = preload("res://scripts/terrain/terrain_map_3d_view.gd")
const ART = preload("res://scripts/terrain/frontier_art_profile.gd")
const FAR_SIZE := 70.0   # ueber CLIFF_RUBBLE_HIDE_SIZE (56), unter der Uebersicht (84)

var _passed := 0
var _failed := 0


func _init() -> void:
	if GUARD.require_isolated_user_data():
		call_deferred("_run")


func _check(ok: bool, text: String) -> void:
	if ok:
		_passed += 1
	else:
		_failed += 1
	print("%s: %s" % ["PASS" if ok else "FAIL", text])


func _make_map():
	var tiles: Array = []
	for r in range(16):
		for q in range(24):
			tiles.append({"grid_position": {"x": q, "y": r}, "type_id": "ground_flat", "height_level": 3 if q >= 12 else 0,
				"walkable": true, "blocks_los": false})
	var raw := {"map_name": "GE4 Geroell Cache", "terrain_visual_theme_id": "frontier_illustrated_v1", "grid_topology": "hex_axial_v1", "tactical_grid_rules": "hex_tactical_v1",
		"regional_terrain_version": 3, "terrain_height_rules": "explicit_hex_ramps_v1", "grid_size": {"x": 24, "y": 16}, "tiles": tiles}
	var file := FileAccess.open("user://ge4_geroell_map.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(raw))
	file.close()
	return MAP.load_from_file("user://ge4_geroell_map.json")


func _run() -> void:
	_check(OS.get_environment("SB_GELAENDE_LANDSCHAFT") == "0", "Hexfelder-Modus: Landschaft per Umgebung aus")
	var map = _make_map()
	var focus: Vector2 = map.get_tile_at_grid(Vector2i(12, 8)).world_position
	# Vergleich: direkte Ansicht ohne Zwischenspeicher bei weiter Kamera.
	var direct = VIEW.new()
	root.add_child(direct)
	direct.hide()
	direct.set_authoring_markers_visible(false)
	await process_frame
	direct.configure_from_map(map, focus, FAR_SIZE)
	direct.set_process(false)
	var direct_stats: Dictionary = direct.cliff_rubble_stats()
	print("INFO direkt (Kamera %.0f): %s" % [FAR_SIZE, str(direct_stats)])
	_check(int(direct_stats.multimesh_nodes) > 0, "Klippe erzeugt Geroell (%d Knoten)" % int(direct_stats.multimesh_nodes))
	_check(int(direct_stats.visible_nodes) == 0, "direkte Ansicht bei weiter Kamera: Geroell aus (%d sichtbar)" % int(direct_stats.visible_nodes))
	# Vorbereitung (Kamera Standard, nah): Geroell sichtbar im Zwischenspeicher.
	var producer = VIEW.new()
	root.add_child(producer)
	producer.hide()
	producer.set_authoring_markers_visible(false)
	await process_frame
	producer.configure_terrain_resource_prefill(map)
	var deadline := Time.get_ticks_msec() + 60000
	while producer.get_terrain_resource_preparation_snapshot().status == "preparing_resources" and Time.get_ticks_msec() < deadline:
		await process_frame
	var cache: RefCounted = producer.get_prepared_terrain_resource_cache()
	_check(cache != null, "Vorbereitung liefert den Zwischenspeicher (%s)" % String(producer.get_terrain_resource_preparation_snapshot().status))
	producer.queue_free()
	await process_frame
	if cache == null:
		direct.free()
		_finish()
		return
	var restored = VIEW.new()
	root.add_child(restored)
	restored.hide()
	restored.set_authoring_markers_visible(false)
	await process_frame
	restored.set_prepared_terrain_resource_cache(cache)
	restored.configure_from_map(map, focus, FAR_SIZE)
	restored.set_process(false)
	var snapshot: Dictionary = restored.get_terrain_resource_preparation_snapshot()
	var stats: Dictionary = restored.cliff_rubble_stats()
	print("INFO aus dem Zwischenspeicher (Kamera %.0f): %s, Wiederherstellungen %d" % [FAR_SIZE, str(stats), int(snapshot.get("resource_restore_count", 0))])
	_check(int(snapshot.get("resource_restore_count", 0)) > 0, "aufnehmende Ansicht holt Stuecke aus dem Zwischenspeicher (%d)" % int(snapshot.get("resource_restore_count", 0)))
	_check(not bool(restored.get("_cliff_rubble_visible")), "aufnehmende Ansicht: Geroell-Zustand aus (Kamera weit)")
	_check(int(stats.multimesh_nodes) > 0 and int(stats.visible_nodes) == 0, "Stuecke aus dem Zwischenspeicher zeigen das Geroell nach dem aktuellen Kamerastand (%d von %d sichtbar)" % [int(stats.visible_nodes), int(stats.multimesh_nodes)])
	# Zurueck nah: Umschaltung erreicht auch die wiederhergestellten Stuecke.
	restored.set("_camera_size", 20.0)
	restored.call("_update_cliff_rubble_visibility")
	var near_stats: Dictionary = restored.cliff_rubble_stats()
	_check(int(near_stats.visible_nodes) == int(near_stats.multimesh_nodes), "Kamera wieder nah: alles Geroell sichtbar (%d von %d)" % [int(near_stats.visible_nodes), int(near_stats.multimesh_nodes)])
	# Nacharbeit: Kameragroesse aendert sich ohne sofortiges Transform-Update (wie explorable_homebase), dann wird ein Stueck
	# aus dem Zwischenspeicher wiederhergestellt. Danach muessen alle Stuecke dieselbe Geroell-Sichtbarkeit haben, auch nach
	# dem naechsten regulaeren Umschaltaufruf.
	restored.set("_camera_size", FAR_SIZE)
	var chunks: Array = Dictionary(restored.get("_regional_chunk_nodes")).keys()
	var chunk: Vector2i = chunks[0]
	restored.call("_remove_regional_chunk", chunk)
	restored.call("_build_regional_chunk", chunk)
	var mixed_stats: Dictionary = restored.cliff_rubble_stats()
	restored.call("_update_cliff_rubble_visibility")
	var after_stats: Dictionary = restored.cliff_rubble_stats()
	print("INFO Kamera weit ohne Transform-Update, Stueck %s wiederhergestellt: %s, nach Umschaltaufruf %s" % [str(chunk), str(mixed_stats), str(after_stats)])
	_check(int(mixed_stats.visible_nodes) == 0 or int(mixed_stats.visible_nodes) == int(mixed_stats.multimesh_nodes), "nach Wiederherstellung: alle Stuecke gleich sichtbar (%d von %d)" % [int(mixed_stats.visible_nodes), int(mixed_stats.multimesh_nodes)])
	_check(int(after_stats.visible_nodes) == 0, "nach dem naechsten Umschaltaufruf: Geroell ueberall aus (%d von %d sichtbar)" % [int(after_stats.visible_nodes), int(after_stats.multimesh_nodes)])
	direct.free()
	restored.free()
	_finish()


func _finish() -> void:
	VIEW.drain_orphan_pool_tasks(true)
	print("=== RESULTS: %d passed, %d failed ===" % [_passed, _failed])
	print("GE4_GEROELL_CACHE passed=%d failed=%d" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)

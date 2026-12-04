extends SceneTree
## Review 04.12.2026, GE7: der Blut-Schalter darf beim Kachelaufbau nicht je Blutkachel die Einstellungsdatei lesen.
## Zaehlung: e2_object_rules.settings_read_count (Lesezugriffe auf load_show_blood) waehrend eines render_map mit mehreren
## Blutkacheln. Erwartet: hoechstens ein Zugriff je render_map, alle Blutkacheln gezeichnet (Schalter Standard an).
## Nacharbeit: Einstellung im Esc-Menue umgelegt (Datei gespeichert, Gruppe terrain_map_3d_views/refresh_landscape_mode)
## -> naechstes neu gebautes Ladestueck (Ground_Mission02) liest genau einmal neu, ohne Neuaufbau der Karte.
## LIEST UND SCHREIBT Einstellungen: nur mit umgeleitetem APPDATA ausfuehren (review2_isolated_user_guard, SB_REVIEW2_USER_DIR).
## Kopflos, liest maps/test_mission.json und Ground_Mission02 nur; schreibt nur die Einstellungsdatei im isolierten user://
## und stellt sie danach wieder her.
## Ausgabe: GE7_BLUT_SCHALTER passed=N failed=M
const GUARD = preload("res://scripts/tests/review2_isolated_user_guard.gd")
const VIEW = preload("res://scripts/terrain/terrain_map_3d_view.gd")
const RULES = preload("res://scripts/terrain/e2_object_rules.gd")
const MAP_DATA = preload("res://scripts/terrain/terrain_map_data.gd")
const SETTINGS = preload("res://scripts/ui/game_settings_contract.gd")
const MAP := "res://maps/test_mission.json"
const REGIONAL_MAP := "res://maps/Ground_Mission02_128x128.json"
const BLOOD_TILES := 6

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


func _blood_nodes(view: Node) -> int:
	return view.find_children("Asset_e2_blut_fleck_*", "Node3D", true, false).size() \
		+ view.find_children("Asset_e2_blut_schleif_*", "Node3D", true, false).size()


func _run() -> void:
	RULES.blood_override = -1
	var map = MAP_DATA.load_from_file(MAP)
	if map == null:
		_check(false, "Karte laedt")
		_finish()
		return
	var placed: Array = []
	for tile in map.get_tiles():
		if placed.size() >= BLOOD_TILES:
			break
		if bool(tile.walkable) and String(tile.object_type_id).is_empty() and int(tile.height_level) == 0:
			tile.object_type_id = "e2_blut_fleck" if placed.size() % 2 == 0 else "e2_blut_schleif"
			placed.append(tile.grid_position)
	_check(placed.size() == BLOOD_TILES, "%d Blutkacheln gesetzt (nur im Speicher)" % placed.size())
	var view = VIEW.new()
	root.add_child(view)
	view.hide()
	view.set_authoring_markers_visible(false)
	var before: int = RULES.settings_read_count
	view.configure_from_map(map, map.get_tile_at_grid(placed[0]).world_position, 14.0)
	var reads_first: int = RULES.settings_read_count - before
	var drawn: int = _blood_nodes(view)
	print("INFO erster Aufbau: %d Lesezugriffe, %d Blutkacheln gezeichnet" % [reads_first, drawn])
	_check(drawn == BLOOD_TILES, "alle %d Blutkacheln gezeichnet (Schalter Standard an): %d" % [BLOOD_TILES, drawn])
	_check(reads_first <= 1, "erster Aufbau liest die Einstellungsdatei hoechstens einmal (%d Zugriffe bei %d Blutkacheln)" % [reads_first, drawn])
	before = RULES.settings_read_count
	view.render_map()
	var reads_second: int = RULES.settings_read_count - before
	print("INFO zweiter Aufbau: %d Lesezugriffe" % reads_second)
	_check(reads_second <= 1, "erneuter render_map liest hoechstens einmal (%d Zugriffe)" % reads_second)
	# Schalter fuer Pruefer: ueberschreibt ohne Dateizugriff.
	RULES.blood_override = 0
	before = RULES.settings_read_count
	view.render_map()
	_check(RULES.settings_read_count == before and _blood_nodes(view) == 0, "Blut aus (Pruefschalter): keine Blutkachel, kein Dateizugriff (%d gezeichnet)" % _blood_nodes(view))
	RULES.blood_override = -1
	view.queue_free()
	for i in 2:
		await process_frame
	await _settings_change_case()
	_finish()


## Nacharbeit: "Blut anzeigen" im Esc-Menue umgelegt. Das Menue speichert die Datei und ruft ueber die Gruppe
## terrain_map_3d_views refresh_landscape_mode auf (global_escape_menu._apply_runtime_settings). Danach liest das naechste
## neu gebaute Stueck den Schalter genau einmal neu, ohne Neuaufbau der Karte; weitere Stuecke lesen nicht erneut.
## Schreibt die Einstellungsdatei nur im umgeleiteten user:// (Guard) und stellt sie danach wieder her.
func _settings_change_case() -> void:
	# Regional gestreamte Karte (test_mission baut ohne Ladestuecke); Blut nur im Speicher in zwei Ladestuecken.
	var map = MAP_DATA.load_from_file(REGIONAL_MAP)
	var view = VIEW.new()
	root.add_child(view)
	view.hide()
	view.set_authoring_markers_visible(false)
	var focus_tile = map.get_tile_at_grid(Vector2i(64, 64))
	view.configure_from_map(map, focus_tile.world_position, 14.0)
	var nodes: Dictionary = view.get("_regional_chunk_nodes")
	_check(nodes.size() >= 2, "Regionalkarte hat mindestens zwei Ladestuecke (%d)" % nodes.size())
	if nodes.size() < 2:
		view.queue_free()
		return
	var chunk: Vector2i = view.call("_get_ground_batch_chunk_position", Vector2i(64, 64))
	if not nodes.has(chunk):
		chunk = nodes.keys()[0]
	var other: Vector2i = chunk
	for key: Vector2i in nodes.keys():
		if key != chunk:
			other = key
			break
	var placed: Array = []
	var per_chunk := {chunk: 0, other: 0}
	for tile in map.get_tiles():
		var c: Vector2i = view.call("_get_ground_batch_chunk_position", tile.grid_position)
		if per_chunk.has(c) and int(per_chunk[c]) < 3 and bool(tile.walkable) and String(tile.object_type_id).is_empty():
			tile.object_type_id = "e2_blut_fleck"
			per_chunk[c] = int(per_chunk[c]) + 1
			placed.append(tile.grid_position)
	_check(int(per_chunk[chunk]) == 3 and int(per_chunk[other]) == 3, "je 3 Blutkacheln in Stueck %s und %s (nur im Speicher)" % [str(chunk), str(other)])
	# Aufbau mit Blut: die Ansicht haelt danach eine Lesekopie (Schalter an).
	view.render_map()
	nodes = view.get("_regional_chunk_nodes")
	var drawn_before: int = 0
	for key: Vector2i in [chunk, other]:
		if nodes.has(key):
			var chunk_root: Node = nodes[key]
			drawn_before += chunk_root.find_children("Asset_e2_blut_*", "Node3D", true, false).size()
	_check(drawn_before == 6 and int(view.get("_e2_blood_visible")) == 1, "Aufbau mit Blut an: 6 Blutkacheln gezeichnet (%d), Lesekopie gesetzt" % drawn_before)
	var path: String = SETTINGS.CONFIG_PATH
	var had_file := FileAccess.file_exists(path)
	var saved: Dictionary = SETTINGS.load_settings()
	var off: Dictionary = saved.duplicate(true)
	off[SETTINGS.KEY_SHOW_BLOOD] = false
	_check(SETTINGS.save_settings(off) == OK, "Einstellung Blut aus gespeichert (isoliertes user://)")
	var builds_before: int = int(view.get("_regional_chunk_build_count"))
	call_group("terrain_map_3d_views", "refresh_landscape_mode")
	var rebuilt_map: bool = int(view.get("_regional_chunk_build_count")) != builds_before
	var blood_in_chunk: int = int(per_chunk[chunk])
	var before: int = RULES.settings_read_count
	view.call("_remove_regional_chunk", chunk)
	view.call("_build_regional_chunk", chunk)
	var reads_new: int = RULES.settings_read_count - before
	var chunk_node: Node = Dictionary(view.get("_regional_chunk_nodes")).get(chunk)
	var blood_left: int = 0 if chunk_node == null else chunk_node.find_children("Asset_e2_blut_*", "Node3D", true, false).size()
	print("INFO Einstellung geaendert: Neubau der Karte=%s, Stueck %s mit %d Blutkacheln, Lesezugriffe %d, danach gezeichnet %d" % [str(rebuilt_map), str(chunk), blood_in_chunk, reads_new, blood_left])
	_check(not rebuilt_map, "Anwenden der Einstellung baut die Karte nicht neu auf")
	_check(reads_new == 1, "naechstes neu gebautes Stueck liest den Schalter genau einmal neu (%d Zugriffe)" % reads_new)
	_check(chunk_node != null and blood_left == 0, "neu gebautes Stueck folgt dem neuen Wert (Blut aus): %d Blutkacheln gezeichnet" % blood_left)
	before = RULES.settings_read_count
	if other != chunk:
		view.call("_remove_regional_chunk", other)
		view.call("_build_regional_chunk", other)
	_check(other != chunk and RULES.settings_read_count == before, "weiteres Stueck liest nicht erneut (%d Zugriffe)" % (RULES.settings_read_count - before))
	if had_file:
		SETTINGS.save_settings(saved)
	else:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	call_group("terrain_map_3d_views", "refresh_landscape_mode")
	view.queue_free()
	await process_frame


func _finish() -> void:
	VIEW.drain_orphan_pool_tasks(true)
	print("=== RESULTS: %d passed, %d failed ===" % [_passed, _failed])
	print("GE7_BLUT_SCHALTER passed=%d failed=%d" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)

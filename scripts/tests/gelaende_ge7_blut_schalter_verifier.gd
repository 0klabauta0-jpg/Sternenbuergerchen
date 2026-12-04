extends SceneTree
## Review 04.12.2026, GE7: der Blut-Schalter darf beim Kachelaufbau nicht je Blutkachel die Einstellungsdatei lesen.
## Zaehlung: e2_object_rules.settings_read_count (Lesezugriffe auf load_show_blood) waehrend eines render_map mit mehreren
## Blutkacheln. Erwartet: hoechstens ein Zugriff je render_map, alle Blutkacheln gezeichnet (Schalter Standard an).
## LIEST Einstellungen: nur mit umgeleitetem APPDATA ausfuehren (review2_isolated_user_guard, SB_REVIEW2_USER_DIR).
## Kopflos, liest maps/test_mission.json nur, schreibt keine Datei.
## Ausgabe: GE7_BLUT_SCHALTER passed=N failed=M
const GUARD = preload("res://scripts/tests/review2_isolated_user_guard.gd")
const VIEW = preload("res://scripts/terrain/terrain_map_3d_view.gd")
const RULES = preload("res://scripts/terrain/e2_object_rules.gd")
const MAP_DATA = preload("res://scripts/terrain/terrain_map_data.gd")
const MAP := "res://maps/test_mission.json"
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
	_finish()


func _finish() -> void:
	VIEW.drain_orphan_pool_tasks(true)
	print("=== RESULTS: %d passed, %d failed ===" % [_passed, _failed])
	print("GE7_BLUT_SCHALTER passed=%d failed=%d" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)

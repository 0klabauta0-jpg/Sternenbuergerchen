extends SceneTree
## Review 04.12.2026, Bildbelege zu GE2, GE4 und GE5 (nicht kopflos, 1280 x 720). Schreibt nur PNG-Dateien in den Ordner
## SB_GE_CAPTURE_DIR (ausserhalb des Projekts) und eine kleine Kartendatei unter user:// (nur mit umgeleitetem APPDATA).
## SB_GE_CAPTURE_MODE:
##   ge4  kuenstliche Klippe, Stuecke aus dem Zwischenspeicher der Vorbereitung bei weiter Kamera (62): Geroell an oder aus.
##        SB_GELAENDE_LANDSCHAFT=0 (Hexfelder-Modus).
##   ge25 Ground_Mission02 mit Landschaft: erstes Bild nach dem Direktstart (GE2, Landmarken fehlen noch) und nach Aufbau der
##        Kulisse mit Nebel des Krieges (GE5, getonte Landmarken). SB_GELAENDE_LANDSCHAFT=1.
const GUARD = preload("res://scripts/tests/review2_isolated_user_guard.gd")
const MAP = preload("res://scripts/terrain/terrain_map_data.gd")
const VIEW = preload("res://scripts/terrain/terrain_map_3d_view.gd")
const KULISSE = preload("res://scripts/terrain/landscape_kulisse.gd")

var _output := ""
var _tag := ""


func _initialize() -> void:
	if GUARD.require_isolated_user_data():
		call_deferred("_run")


func _frames(count: int = 8) -> void:
	for i in count:
		await process_frame


func _capture(id: String, info: String) -> void:
	await _frames(12)
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var path := _output.path_join(id + _tag + ".png")
	var ok := image != null and image.get_size() == Vector2i(1280, 720) and image.save_png(path) == OK
	print("CAPTURE %s %s %s" % ["OK" if ok else "FAIL", path, info])


func _settle(view) -> void:
	await _frames(8)
	for i in 900:
		if Array(view.get("_regional_pending_chunks")).is_empty():
			break
		await process_frame
	view.call("_request_viewport_redraw", true)
	await _frames(4)


func _run() -> void:
	_output = OS.get_environment("SB_GE_CAPTURE_DIR")
	_tag = OS.get_environment("SB_GE_CAPTURE_TAG")
	if _output.is_empty() or DisplayServer.get_name() == "headless":
		printerr("Bildbeleg braucht SB_GE_CAPTURE_DIR und ein echtes Fenster")
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(_output)
	root.size = Vector2i(1280, 720)
	root.content_scale_size = root.size
	match OS.get_environment("SB_GE_CAPTURE_MODE"):
		"ge4":
			await _ge4()
		"ge25":
			await _ge25()
		_:
			printerr("SB_GE_CAPTURE_MODE fehlt")
	print("CAPTURE_ENDE")
	quit(0)


func _ge4() -> void:
	# Streifen aus Stufe 0 und 3 (je 10 Felder), damit bei Kamera 62 viele Klippen im Bild stehen.
	var tiles: Array = []
	for r in range(80):
		for q in range(120):
			tiles.append({"grid_position": {"x": q, "y": r}, "type_id": "ground_flat", "height_level": 3 if (q / 10) % 2 == 1 else 0,
				"walkable": true, "blocks_los": false})
	var raw := {"map_name": "GE4 Geroell Cache", "terrain_visual_theme_id": "frontier_illustrated_v1", "grid_topology": "hex_axial_v1",
		"tactical_grid_rules": "hex_tactical_v1", "regional_terrain_version": 3, "terrain_height_rules": "explicit_hex_ramps_v1",
		"grid_size": {"x": 120, "y": 80}, "tiles": tiles}
	var file := FileAccess.open("user://ge4_geroell_capture_map.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(raw))
	file.close()
	var map = MAP.load_from_file("user://ge4_geroell_capture_map.json")
	var producer = VIEW.new()
	root.add_child(producer)
	producer.hide()
	producer.set_authoring_markers_visible(false)
	await process_frame
	producer.configure_terrain_resource_prefill(map)
	for i in 3000:
		if producer.get_terrain_resource_preparation_snapshot().status != "preparing_resources":
			break
		await process_frame
	var cache: RefCounted = producer.get_prepared_terrain_resource_cache()
	producer.queue_free()
	await process_frame
	var view = VIEW.new()
	root.add_child(view)
	view.set_authoring_markers_visible(false)
	view.set_mission_atmosphere_enabled(true)
	if cache != null:
		view.set_prepared_terrain_resource_cache(cache)
	view.configure_from_map(map, map.get_tile_at_grid(Vector2i(45, 40)).world_position, 62.0)
	await _settle(view)
	await _capture("ge4_geroell_kamera62", "stats=%s restore=%d" % [str(view.cliff_rubble_stats()), int(view.get_terrain_resource_preparation_snapshot().get("resource_restore_count", 0))])
	view.queue_free()


func _ge25() -> void:
	var map = MAP.load_from_file("res://maps/Ground_Mission02_128x128.json")
	var plan: Dictionary = KULISSE.plan_landmarks(map, 1.0)
	var landmarks: Array = Array(plan.get("landmarks", []))
	var focus: Vector2 = map.get_tile_at_grid(Vector2i(landmarks[0]["cell"])).world_position if not landmarks.is_empty() else map.get_marker_position("spawn_alpha")
	var view = VIEW.new()
	root.add_child(view)
	view.set_authoring_markers_visible(false)
	view.set_mission_atmosphere_enabled(true)
	view.configure_from_map(map, focus, 18.0)
	# Erstes gezeichnetes Bild nach dem Aufbau (Landmarken noch nicht gestellt).
	view.call("_request_viewport_redraw", true)
	await RenderingServer.frame_post_draw
	var early := root.get_texture().get_image()
	var placed_early: int = int(view.get_kulisse_debug_snapshot().get("placed", 0))
	var early_path := _output.path_join("ge2_erstes_bild" + _tag + ".png")
	print("CAPTURE %s %s Landmarken gestellt=%d von %d" % ["OK" if early != null and early.save_png(early_path) == OK else "FAIL", early_path, placed_early, landmarks.size()])
	for i in 3000:
		if bool(view.get_kulisse_debug_snapshot().get("nodes_built", false)):
			break
		await process_frame
	await _settle(view)
	await _capture("ge2_nach_kulisse", "Landmarken gestellt=%d" % int(view.get_kulisse_debug_snapshot().get("placed", 0)))
	# GE5: Nebel des Krieges an, Landmarke im bekannten Gelaende.
	view.call("set_fog_of_war_state", {"mode": "known_terrain", "team_id": "ge5", "visible_tile_ids": PackedStringArray(),
		"explored_tile_ids": PackedStringArray(), "visibility_revision": 1})
	await _frames(6)
	view.call("set_fog_of_war_state", {"mode": "known_terrain", "team_id": "ge5", "visible_tile_ids": PackedStringArray(),
		"explored_tile_ids": PackedStringArray(), "visibility_revision": 2})
	await _settle(view)
	var snap: Dictionary = view.get_kulisse_debug_snapshot()
	await _capture("ge5_kulisse_nebel", "fog_mesh_searches=%d fog_writes=%d" % [int(snap.get("fog_mesh_searches", -1)), int(snap.get("fog_writes", -1))])
	view.queue_free()

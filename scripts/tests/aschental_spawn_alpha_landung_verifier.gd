extends "res://scripts/tests/playtest_bedienfaelle_landing_base.gd"
## Aschental: Der Marker spawn_alpha ist eine landbare Stelle (docs/tasks/ASCHENTAL_SPAWN_ALPHA_LANDBAR_2026_12_05.md).
## Echter Kampagnenweg Basis -> Orbit -> Quantum -> Anflug -> satellite_crash_site, dann LZ-Klick genau auf den Marker und Absetzen.
## Geprueft wird mit der echten Landepruefung des Spiels (_validate_campaign_field_lz, Fussabdruck des tatsaechlich fliegenden Schiffs):
## 1. Die Markerstelle besteht die Landepruefung; der Klick auf den Marker landet, der Trupp steht draussen.
## 2. Die Anfangskamera des Einsatzes zeigt den Marker (er liegt im Bild, bevor die Pruefung die Kamera bewegt).
## 3. Schiffsrueckkehr (ship_return) und Landepad-Eintrag (singleplayer_site.landing_pads) liegen auf demselben Feld wie der Marker.
## 4. Vom Marker aus sind Satellitendaten, Haendler und Pumpstation zu Fuss erreichbar (TILE.allows_step ueber das Register).
## Mit "-- --scan" listet die Pruefung zusaetzlich die naechsten landbaren Felder um den Marker (Diagnose fuer die Markerwahl).
## Schlusszeile: === RESULTS: N passed, M failed ===

const HEX = preload("res://scripts/terrain/hex_grid.gd")
const TILE = preload("res://scripts/terrain/terrain_tile_data.gd")
const TARGET_MARKERS := ["satellite_data", "objective_point", "trade_service", "aschental_pumpstation"]
const FIELD_LANDING = preload("res://scripts/mission/field_landing_contract.gd")
const SCAN_RADIUS := 60
const SCAN_HITS := 4

var _marker_landed := false


func _pilot_disembarks_in_fixture() -> bool:
	return true


func _landing_target(map) -> Vector2:
	var mission: Node = _flow.get("_active_mission")
	var controller: Node = mission.get_node("TacticalController")
	var view: Node = mission.get_node("Primary3DView")
	var registry: Node = controller.call("_get_terrain_registry")
	var marker: Vector2 = map.get_marker_position("spawn_alpha")
	var cell: Vector2i = registry.call("world_to_grid", marker)
	# 2) Anfangskamera: vor jeder Kamerabewegung der Pruefung muss der Marker im Bild liegen.
	var screen: Vector2 = view.call("world_to_screen_position", marker)
	var rect: Rect2 = Rect2(Vector2.ZERO, view.get_viewport().get_visible_rect().size)
	_check(rect.has_point(screen), "Anfangskamera zeigt den Marker spawn_alpha %s (Bildpunkt %s in %s)" % [str(cell), str(screen.round()), str(rect.size)])
	_save_beleg("anfangsansicht", "marker_bildpunkt=%s" % str(screen.round()))
	# 1) Echte Landepruefung am Marker
	var checked: Dictionary = controller.call("_validate_campaign_field_lz", marker)
	print("ASCHENTAL_SPAWN_ALPHA cell=", cell, " height=", int(registry.call("get_height_at", cell)), " world=", marker, " check=", checked)
	_check(bool(checked.get("ok", false)), "Landepruefung am Marker spawn_alpha %s besteht (%s)" % [str(cell), str(checked.get("reason", "ok"))])
	# 3) Rueckkehrmarke und Landepad-Eintrag am selben Feld
	var ret: Vector2i = registry.call("world_to_grid", map.get_marker_position("ship_return"))
	_check(ret == cell, "ship_return liegt am Marker spawn_alpha (%s / %s)" % [str(ret), str(cell)])
	# TerrainMapData reicht singleplayer_site nicht durch; der Eintrag wird wie im Kartenwerkzeug aus der Datei gelesen.
	var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(MAP_PATH))
	var site: Dictionary = Dictionary(raw.get("singleplayer_site", {})) if raw is Dictionary else {}
	var pads: Array = Array(site.get("landing_pads", []))
	var pad_grid: Array = Array(Dictionary(pads[0]).get("grid", [])) if not pads.is_empty() else []
	_check(pad_grid.size() == 2 and Vector2i(int(pad_grid[0]), int(pad_grid[1])) == cell, "Landepad-Eintrag der Karte liegt am Marker (%s)" % str(pad_grid))
	# 4) Zu Fuss erreichbar
	var reach: Dictionary = _reachable_from(registry, cell)
	print("ASCHENTAL_SPAWN_ALPHA reachable_cells=", reach.size())
	for id: String in TARGET_MARKERS:
		if not map.has_marker(id): continue
		var goal: Vector2i = registry.call("world_to_grid", map.get_marker_position(id))
		_check(reach.has(goal), "Vom Marker zu Fuss erreichbar: %s %s (Luftlinie %.0f, %d Felder)" % [id, str(goal), marker.distance_to(map.get_marker_position(id)), HEX.distance(cell, goal)])
	if OS.get_cmdline_user_args().has("--scan"):
		_scan(map, controller, registry, cell)
	return marker


## Diagnose: naechste Felder um den Marker, die die echte Landepruefung bestehen (sortiert nach Weltabstand).
func _scan(map, controller: Node, registry: Node, center: Vector2i) -> void:
	var origin: Vector2 = registry.call("grid_to_world", center)
	var cells: Array = []
	for q in range(-SCAN_RADIUS, SCAN_RADIUS + 1):
		for r in range(-SCAN_RADIUS, SCAN_RADIUS + 1):
			var c := center + Vector2i(q, r)
			if HEX.distance(center, c) > SCAN_RADIUS or registry.call("get_tile_at_grid", c) == null: continue
			cells.append([origin.distance_to(registry.call("grid_to_world", c)), c])
	cells.sort_custom(func(a, b): return a[0] < b[0] or (a[0] == b[0] and (a[1].x < b[1].x or (a[1].x == b[1].x and a[1].y < b[1].y))))
	var reasons := {}
	var hits := 0
	var deck_hits := 0
	var reach_of_marker: Dictionary = _reachable_from(registry, center)
	var map_data = controller.call("_get_active_mission_terrain_map_data_for_readability")
	for entry in cells:
		var c: Vector2i = entry[1]
		var res: Dictionary = controller.call("_validate_campaign_field_lz", registry.call("grid_to_world", c))
		if not bool(res.get("ok", false)):
			var reason := String(res.get("reason", "?"))
			reasons[reason] = int(reasons.get(reason, 0)) + 1
			continue
		# Ein Klick im Rechteck eines Landedecks wird zur Deckmitte gefuehrt; das Deck nur einmal melden, dann freie Feldstellen suchen.
		var deck: Variant = FIELD_LANDING.authored_deck_center(map_data, registry, registry.call("grid_to_world", c))
		if deck is Vector2:
			deck_hits += 1
			if deck_hits == 1:
				print("ASCHENTAL_SCAN deck_click cell=", c, " hex=", HEX.distance(center, c), " world_dist=", snappedf(entry[0], 0.1),
					" deck_center=", registry.call("world_to_grid", deck), " deck_center_world=", deck, " deck_center_dist=", snappedf(origin.distance_to(deck), 0.1),
					" deck_center_hex=", HEX.distance(center, registry.call("world_to_grid", deck)), " refusals_so_far=", reasons)
			continue
		hits += 1
		var reach: Dictionary = _reachable_from(registry, c)
		var goals := []
		for id: String in TARGET_MARKERS:
			if map.has_marker(id):
				var g: Vector2i = registry.call("world_to_grid", map.get_marker_position(id))
				goals.append("%s=%s/%.0f" % [id, "ja" if reach.has(g) else "NEIN", registry.call("grid_to_world", c).distance_to(map.get_marker_position(id))])
		print("ASCHENTAL_SCAN hit=", hits, " cell=", c, " hex=", HEX.distance(center, c), " world_dist=", snappedf(entry[0], 0.1),
			" height=", int(registry.call("get_height_at", c)), " same_component_as_marker=", reach_of_marker.has(c), " reach=", reach.size(), " ", " ".join(goals))
		if hits >= SCAN_HITS: break
	print("ASCHENTAL_SCAN refusals_before_last_hit=", reasons)


func _reachable_from(registry: Node, start: Vector2i) -> Dictionary:
	var seen := {start: true}
	var queue: Array[Vector2i] = [start]
	var head := 0
	while head < queue.size():
		var c: Vector2i = queue[head]
		head += 1
		var from = registry.call("get_tile_at_grid", c)
		for d in HEX.DIRECTIONS:
			var n: Vector2i = c + d
			if seen.has(n): continue
			var to = registry.call("get_tile_at_grid", n)
			if to != null and TILE.allows_step(from, to):
				seen[n] = true
				queue.append(n)
	return seen


func _on_actual_landed(controller: Node) -> void:
	super._on_actual_landed(controller)
	_marker_landed = true


func _run() -> void:
	if not await _prepare_campaign():
		await _end(); return
	var landed: bool = await _launch_and_land("satellite_recovery", MAP_PATH)
	_check(landed and _marker_landed, "Klick auf spawn_alpha landet, der Trupp ist abgesetzt")
	if landed:
		var controller: Node = _flow.get("_active_mission").get_node("TacticalController")
		var registry: Node = controller.call("_get_terrain_registry")
		var map = MAP.load_from_file(MAP_PATH)
		var ship: Vector2 = controller.call("_campaign_landed_craft_position", _craft_id)
		var marker_cell: Vector2i = registry.call("world_to_grid", map.get_marker_position("spawn_alpha"))
		var ship_cell: Vector2i = registry.call("world_to_grid", ship)
		print("ASCHENTAL_SPAWN_ALPHA landed_ship=", ship, " cell=", ship_cell)
		_check(HEX.distance(ship_cell, marker_cell) <= 2, "Schiff steht am Marker (%s, Marker %s)" % [str(ship_cell), str(marker_cell)])
		if not _beleg_dir().is_empty():
			for i in 90: await process_frame
			_save_beleg("gelandet", "schiff=%s" % str(ship_cell))
	await _end()


## Bildbeleg nur im gerenderten Lauf: "-- --beleg=<Ordner>" speichert den aktuellen Viewport (Anfangsansicht vor dem LZ-Klick, Lage nach der Landung).
func _beleg_dir() -> String:
	if DisplayServer.get_name() == "headless": return ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--beleg="): return arg.trim_prefix("--beleg=")
	return ""


func _save_beleg(tag: String, info: String) -> void:
	var dir := _beleg_dir()
	if dir.is_empty(): return
	var image: Image = root.get_texture().get_image()
	var path := dir.path_join("aschental_spawn_alpha_%s_%dx%d.png" % [tag, image.get_width(), image.get_height()])
	print("ASCHENTAL_BELEG ", path, " ", image.save_png(path), " ", info)


func _end() -> void:
	await _finish()


func _finish() -> void:
	if is_instance_valid(_flow): _flow.queue_free()
	await process_frame
	print("=== RESULTS: %d passed, %d failed ===" % [_passed, _failed])
	quit(1 if _failed else 0)

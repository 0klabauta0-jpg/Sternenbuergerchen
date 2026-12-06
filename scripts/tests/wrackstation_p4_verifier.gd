extends "res://scripts/tests/hex_ground_lifecycle_verifier.gd"
## Weltraum P4 (docs/tasks/WELTRAUM_P4_WRACKSTATION_2026_12_06.md): Wrackstation als Karte.
## Karte, Landedecks aus dem Ortslayout, Cutlass-Rumpf, Aussteigen, begehbare Innenräume,
## Marker, Friedlich-Feld, Optikbudget. Polisa bleibt Standard und unverändert.
const WRACK_MAP := "res://maps/wrackstation.json"
const POLISA_MAP := "res://maps/polisa_station.json"
const WRACK_SCENE := "res://scenes/terrain/wrackstation_visual.tscn"
const CRAFT_RUNTIME := preload("res://scripts/mission/polisa_station_craft_runtime.gd")
const LANDING := preload("res://scripts/mission/field_landing_contract.gd")
const MAPS := preload("res://scripts/mission/productive_ground_maps.gd")
var HUD: GDScript = load("res://scripts/ui/mission_a5_hud_layout.gd")
const FOOTPRINT := preload("res://scripts/mission/hex_ground_ship_footprint.gd")
const PROFILE := preload("res://scripts/mission/polisa_ground_body_profile.gd")
const DEPLOY := preload("res://scripts/mission/hex_ground_deployment_adapter.gd")
const POLISA_WALKABLE := 3415

func _run() -> void:
	_check_polisa_unchanged()
	_check_peaceful_flag()
	_check_map_registered()
	if not FileAccess.file_exists(WRACK_MAP):
		_check(false, "maps/wrackstation.json vorhanden")
		_done()
		return
	var map = MAP.load_from_file(WRACK_MAP)
	_check(map != null and map.get_grid_topology() == "hex_axial_v1", "Wrackstation lädt als hex_axial_v1")
	if map == null:
		_done()
		return
	var size: Vector2i = map.get_grid_size()
	_check(size == Vector2i(512, 256), "großes 512x256-Raster wie Polisa (%s)" % size)
	var presentation: Dictionary = map.get_place_presentation()
	_check(bool(presentation.get("orbital_station", false)) and bool(presentation.get("field_craft_scale", false)), "Station im Orbit mit Feldmaßstab")
	_check(String(presentation.get("station_layout_facts", "")).begins_with("res://art/wrackstation_"), "Karte nennt ihr eigenes Ortslayout")
	var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(WRACK_MAP))
	_check(String(Dictionary(raw.get("place_world", {})).get("id", "")) == "wrackstation", "Ortskennung wrackstation")
	var registry = REGISTRY.new()
	var tile_size: Dictionary = map.get_tile_size()
	registry.configure_iso_grid(map.get_grid_origin(), tile_size.half_width, tile_size.half_height, map.get_grid_topology())
	var walkable: Dictionary = {}
	for tile in map.get_tiles():
		registry.register_tile(tile)
		if tile.walkable: walkable[tile.grid_position] = true
	var ratio := float(walkable.size()) / POLISA_WALKABLE
	_check(ratio >= 0.25 and ratio <= 0.45, "etwa ein Drittel von Polisa begehbar (%d Felder, %.2f)" % [walkable.size(), ratio])
	var pads: Array = CRAFT_RUNTIME.station_pads(map)
	var ids: Array = pads.map(func(pad: Dictionary) -> String: return String(pad.pad_id))
	_check(ids == ["wrack_pad_01", "wrack_pad_02"], "Pads aus dem Ortslayout: %s" % [ids])
	var decks: Array = LANDING.authored_decks(map)
	_check(decks.size() == 2 and decks.all(func(deck: Dictionary) -> bool: return bool(deck.get("field_craft_scale", false))), "Landevertrag führt die zwei Wrackdecks")
	_check(LANDING.uses_field_body_scale(map) == LANDING.uses_field_body_scale(MAP.load_from_file(POLISA_MAP)), "Rumpfmaßstab wie Polisa")
	if pads.size() != 2:
		registry.free()
		_done()
		return
	# Innenräume und Marker sind vom ersten Deck aus erreichbar.
	var start: Vector2i = registry.world_to_grid(pads[0].position)
	var reached := _flood(walkable, start)
	_check(reached.size() == walkable.size(), "eine zusammenhängende begehbare Fläche (%d/%d)" % [reached.size(), walkable.size()])
	var facts: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(String(presentation.station_layout_facts)))
	var interiors := 0
	for room: Dictionary in Array(facts.get("interiors", [])):
		var anchor := Vector2(float(room.anchor[0]), float(room.anchor[1])) + Vector2(float(facts.origin_plane[0]), float(facts.origin_plane[1]))
		var grid := HEX.round_axial(HEX.plane_to_axial(anchor))
		if reached.has(grid): interiors += 1
		else: print("INNENRAUM NICHT ERREICHT: ", room.id, " ", grid)
	_check(interiors >= 2, "mindestens zwei begehbare Innenräume erreichbar (%d)" % interiors)
	var enemies := 0
	var loot := 0
	var marker_ok := true
	for id: String in map.get_marker_ids():
		# Gegnerstarts sind Markerkennungen (spawn_marker_id im Szenario), der Katalog kennt keinen Gegnertyp.
		if id.begins_with("wrack_enemy_"): enemies += 1
		elif map.get_marker_type_id(id) == "loot_cache": loot += 1
		else: continue
		if not reached.has(registry.world_to_grid(map.get_marker_position(id))):
			marker_ok = false
			print("MARKER NICHT ERREICHBAR: ", id)
	_check(enemies >= 3 and loot >= 2 and marker_ok, "Gegner- (%d) und Beutemarker (%d) auf erreichbaren Feldern" % [enemies, loot])
	for id in ["spawn_alpha", "spawn_bravo", "ship_return", "objective_point"]:
		_check(map.has_marker(id) and reached.has(registry.world_to_grid(map.get_marker_position(id))), "Pflichtmarker %s erreichbar" % id)
	var holes := 0
	var hole_walkable := 0
	for zone: Dictionary in Array(facts.get("blocked_zones", [])):
		if String(zone.get("kind", "")) != "missing_plates": continue
		holes += 1
		var rect: Array = zone.rect
		var area := Rect2(float(rect[0]) + float(facts.origin_plane[0]), float(rect[1]) + float(facts.origin_plane[1]), float(rect[2]) - float(rect[0]), float(rect[3]) - float(rect[1]))
		for grid: Vector2i in walkable:
			if area.has_point(HEX.axial_to_plane(Vector2(grid))): hole_walkable += 1
	_check(holes >= 2 and hole_walkable == 0, "fehlende Deckplatten gesperrt (%d Löcher, %d begehbar)" % [holes, hole_walkable])
	# Feldlandung: Klick neben die Deckmitte wird auf die Deckmitte gezogen und ist frei.
	for pad: Dictionary in pads:
		var clicked := Vector2(pad.position) + Vector2(48.0, 16.0)
		var centered: Variant = LANDING.authored_deck_center(map, registry, clicked)
		var deck: Rect2 = pad.deck
		_check(centered is Vector2 and deck.has_point(HEX.axial_to_plane(registry.world_to_grid_float(centered))), "%s: Klick wird auf das Deck zentriert" % pad.pad_id)
		if centered is Vector2:
			_check(bool(LANDING.validate(registry, registry.world_to_grid(centered), []).get("ok", false)), "%s: Landefläche frei und eben" % pad.pad_id)
	# Realer Cutlass-Rumpf aus dem Renderer passt auf beide Decks.
	var view = load("res://scripts/terrain/terrain_map_3d_view.gd").new()
	var ship := {"craft_id": "wrack-test", "model_id": "cutlass", "craft_type": "dropship", "crew_capacity": 8}
	var holder := Node.new()
	root.add_child(holder)
	holder.add_child(view)
	view.configure_from_map(map, map.get_marker_position("spawn_alpha"), 60.0)
	var projection: Dictionary = view.get_station_craft_body_projection(ship)
	_check(bool(projection.get("ok", false)), "Cutlass-Rumpf aus dem Renderer")
	for pad: Dictionary in pads:
		var admission: Dictionary = CRAFT_RUNTIME.preview_admission(ship, [pad], projection, [])
		_check(bool(admission.get("ok", false)), "%s nimmt die Cutlass auf (%s)" % [pad.pad_id, admission.get("reason", "ok")])
	_check_deployment(map, pads, view, ship, projection)
	holder.free()
	registry.free()
	_check_visual()
	_done()


func _check_deployment(map, pads: Array, _view, ship: Dictionary, projection: Dictionary) -> void:
	var rig: Dictionary = _admission_rig([])
	for tile in map.get_tiles(): rig.terrain.register_tile(tile)
	var configured: Dictionary = rig.sim.configure_hex_ground_runtime(map, rig.terrain)
	_check(bool(configured.get("ok", false)), "Wrackkarte aktiviert den echten Bodenbesitzer")
	var bound: Dictionary = PROFILE.from_projection(ship, projection)
	if not bool(bound.get("ok", false)):
		_check(false, "Rumpfprofil (%s)" % bound.get("reason", ""))
		return
	var own: Dictionary = FOOTPRINT.new().cells_for_body(rig.terrain, ship, pads[0].position, bound.profile)
	var actor_a = _add_admission_actor(rig, "pilot")
	var actor_b = _add_admission_actor(rig, "recruit")
	actor_a.set_meta("dropship_embarked", true)
	actor_b.set_meta("dropship_embarked", true)
	# Ausstiegsanker wie _hex_ship_unload_anchor im Controller: Gangkante des Decks.
	_check(CRAFT_RUNTIME.uses_walkway_exit(map, ""), "Wrack: Ausstieg an der Gangkante (Ortslayout)")
	var polisa = MAP.load_from_file(POLISA_MAP)
	_check(CRAFT_RUNTIME.uses_walkway_exit(polisa, "polisa") and not CRAFT_RUNTIME.uses_walkway_exit(polisa, ""), "Polisa: Gangkante weiter über die Ortskennung")
	_check(not CRAFT_RUNTIME.uses_walkway_exit(MAP.load_from_file("res://maps/windbruch_outpost.json"), ""), "Bodenkarte ohne Stationsdeck: normaler Ausstieg")
	var anchor: Vector2 = pads[0].walkway_world
	var sequence := {"craft_id": "wrack-test", "units": [actor_a, actor_b], "unit_index": 0}
	var adapter = DEPLOY.new()
	# Leere Kennung: alle Rümpfe; mit Kennung: nur fremde Rümpfe (hier keine). Wie der Polisa-Ausstiegsprüfer.
	var mask = func(id: String): return {"ok": true, "registry_id": rig.terrain.get_instance_id(), "blocked_cells": own.blocked_cells if id.is_empty() else []}
	for index in range(2):
		sequence.unit_index = index
		var outcome := {}
		for attempt in range(8):
			outcome = adapter.advance_phase(rig.sim, sequence, anchor, mask)
			if outcome.get("phase", "") == "committed": break
			rig.sim._physics_process(0.1)
		_check(outcome.get("phase", "") == "committed", "Wrack: Person %d steigt aus (%s)" % [index, outcome.get("reason", outcome.get("phase", ""))])
		var state: Dictionary = rig.sim.get_hex_unit_state("pilot" if index == 0 else "recruit")
		_check(not state.is_empty() and not own.blocked_cells.has(state.get("grid")) and bool(rig.terrain.is_walkable(state.get("grid", Vector2i(-9999, -9999)))), "Wrack: Person %d steht auf Boden außerhalb des Rumpfs" % index)
	rig.scene.free()


func _check_polisa_unchanged() -> void:
	var map = MAP.load_from_file(POLISA_MAP)
	var presentation: Dictionary = map.get_place_presentation()
	_check(not presentation.has("station_layout_facts"), "Polisa setzt kein Ortslayout-Feld (Standardpfad)")
	var ids: Array = CRAFT_RUNTIME.station_pads(map).map(func(pad: Dictionary) -> String: return String(pad.pad_id))
	_check(ids == ["polisa_pad_01", "polisa_pad_02", "polisa_pad_03", "polisa_pad_04", "polisa_pad_05", "polisa_pad_06", "polisa_pad_07"], "Polisa liefert unverändert sieben Pads")
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/mission_scenarios/polisa_visit.json"))
	_check(data.get("enemy_groups", null) == [], "polisa_visit bleibt ohne Gegner")


func _check_peaceful_flag() -> void:
	for id in ["polisa_visit", "wrackstation_visit"]:
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/mission_scenarios/%s.json" % id)) if FileAccess.file_exists("res://data/mission_scenarios/%s.json" % id) else null
		_check(data is Dictionary and data.get("peaceful_station", false) == true, "%s trägt peaceful_station" % id)
		_check(_peaceful({"singleplayer_scenario_id": id}), "%s: Kampfbefehle ausgeblendet" % id)
	_check(_has_peaceful() and not _peaceful({"singleplayer_scenario_id": "windbruch_free_camp"}), "Einsatz ohne Feld behält Kampfbefehle")
	_check(_has_peaceful() and not _peaceful({"singleplayer_scenario_id": ""}), "leerer Kontext ist nicht friedlich")
	var readout: Dictionary = HUD.call("build_player_readout", {"singleplayer_scenario_id": "polisa_visit", "objective": {"available": true}})
	_check(String(readout.get("mission_heading", "")) == "STATIONSBESUCH", "Polisa-Anzeige unverändert STATIONSBESUCH")
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/mission_scenarios/wrackstation_visit.json")) if FileAccess.file_exists("res://data/mission_scenarios/wrackstation_visit.json") else null
	_check(data is Dictionary and data.get("enemy_groups", null) == [] and String(data.get("map_file_path", "")) == WRACK_MAP, "wrackstation_visit ohne Gegner auf der Wrackkarte")


func _check_map_registered() -> void:
	_check(MAPS.PLAYABLE.has(WRACK_MAP), "Wrackkarte in productive_ground_maps.PLAYABLE")
	_check(not MAPS.SELECTABLE.has(WRACK_MAP), "Wrackkarte vor P5 nicht in Lobbylisten")
	_check(MAPS.candidates_for_map_id("wrackstation") == PackedStringArray([WRACK_MAP]), "Kartenkennung wrackstation auflösbar")


func _check_visual() -> void:
	var packed := load(WRACK_SCENE) as PackedScene if ResourceLoader.exists(WRACK_SCENE) else null
	_check(packed != null, "Visualszene der Wrackstation lädt")
	if packed == null: return
	var visual: Node3D = packed.instantiate()
	root.add_child(visual)
	var metrics: Dictionary = visual.get_meta("wrack_visual_metrics", {})
	_check(int(metrics.get("deck_modules", 0)) >= 40 and int(metrics.get("deck_modules", 0)) <= 80, "Polisa-Bauteile wiederverwendet (%d Module)" % int(metrics.get("deck_modules", 0)))
	_check(int(metrics.get("decay_surfaces", 0)) > 0, "Verfallsshader überzieht die Bauteile (%d Flächen)" % int(metrics.get("decay_surfaces", 0)))
	var lights: Array = visual.find_children("*", "OmniLight3D", true, false)
	_check(lights.size() >= 2 and lights.size() <= 6, "2 bis 6 Flackerlichter (%d)" % lights.size())
	_check(lights.all(func(light: OmniLight3D) -> bool: return not light.shadow_enabled and not light.is_processing()), "Lichter ohne Schatten und ohne eigenen Takt")
	var flicker := visual.find_children("*", "Node", true, false).filter(func(node: Node) -> bool: return node.has_meta("wrack_flicker_clock"))
	_check(flicker.size() == 1, "genau ein gemeinsamer Flackertakt")
	var multimeshes: Array = visual.find_children("*", "MultiMeshInstance3D", true, false)
	var asteroid_meshes := multimeshes.filter(func(node: MultiMeshInstance3D) -> bool: return String(node.name).begins_with("WrackAsteroids_"))
	var debris_meshes := multimeshes.filter(func(node: MultiMeshInstance3D) -> bool: return String(node.name).begins_with("WrackDebris_"))
	_check(asteroid_meshes.size() >= 3, "Asteroiden-Kulisse als MultiMesh je Brockenvariante (%d)" % asteroid_meshes.size())
	_check(debris_meshes.size() >= 1, "Trümmer als MultiMesh (%d)" % debris_meshes.size())
	_check(multimeshes.all(func(node: MultiMeshInstance3D) -> bool: return node.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF), "MultiMeshes ohne Schatten")
	var bodies: Array = visual.find_children("*", "CollisionObject3D", true, false)
	_check(bodies.is_empty(), "keine Kollisionskörper in der Optik")
	_check(visual.get_node_or_null("WrackCutlass") != null, "Cutlass-Wrack angedockt")
	_check(visual.get_node_or_null("WrackBrokenRing") != null, "abgebrochenes Ringsegment ohne Anschluss")
	var rooms := 0
	for id in ["WrackRoom_frachtraum", "WrackRoom_verwaltung"]:
		if visual.find_child(id, true, false) != null: rooms += 1
	_check(rooms == 2, "beide Innenräume als Modelle (%d)" % rooms)
	visual.free()


func _has_peaceful() -> bool:
	return HUD.get_script_method_list().any(func(method: Dictionary) -> bool: return String(method.name) == "is_peaceful_station")


func _peaceful(context: Dictionary) -> bool:
	return _has_peaceful() and bool(HUD.call("is_peaceful_station", context))


func _flood(walkable: Dictionary, start: Vector2i) -> Dictionary:
	var seen := {}
	if not walkable.has(start): return seen
	seen[start] = true
	var queue: Array[Vector2i] = [start]
	while not queue.is_empty():
		var cell: Vector2i = queue.pop_back()
		for next: Vector2i in HEX.neighbors(cell):
			if walkable.has(next) and not seen.has(next):
				seen[next] = true
				queue.append(next)
	return seen


func _done() -> void:
	print("=== RESULTS: %d passed, %d failed ===" % [passed, failed])
	quit(0 if failed == 0 else 1)

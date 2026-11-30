extends SceneTree
## Paket A4 Schritt 4 (Gegner mit unerreichbarem Ziel): echte Satelliten-Karte (maps/satellite_crash_site.json, Terrassen-Massive), echte
## SimulationRoot mit Sechseck-Bewegungslaufzeit (Muster hex_movement_verifier). Ein Gegner steht am Boden unter einem Plateau, die Figur steht
## oben auf dem Randfeld. Der Gegner bekommt Marschbefehle auf die Figur (Randfeld) und tief ins Plateau (Landemitte).
##  1. Der Befehl wird sofort als blockiert gemeldet (status blocked, reason unreachable_target), ohne Wegsuche (navigation_jobs <= 1),
##     der Gegner bleibt stehen und kein Takt dauert laenger als TICK_MSEC_MAX. WARMER Fall: die Ortswahl (_pick_site) baut die
##     Komponententabelle synchron vor; der KALTE Fall (Tabelle fehlt noch, Aufbau in Zeitscheiben, Wegsuche bis dahin) steht in
##     connectivity_cold_tick_probe.gd und wird hier nicht verdeckt, sondern nicht beansprucht.
##  2. Kontrolle: ein erreichbares Bodenziel wird auf demselben Boden angelaufen (der Pruefer misst wirklich Bewegung).
##  3. Sichtlinie Gegner <-> Figur: vom Randfeld frei (die Gefechtsschleife haelt dann die Feuerstellung), tief im Plateau gesperrt.
## Ausgabe: MASSIF_ENEMY passed=N failed=M
const SIM = preload("res://scripts/core/simulation_root.gd")
const MAP = preload("res://scripts/terrain/terrain_map_data.gd")
const REGISTRY = preload("res://scripts/terrain/terrain_registry.gd")
const UNITS = preload("res://scripts/registries/unit_registry.gd")
const TILE = preload("res://scripts/terrain/terrain_tile_data.gd")
const HEX = preload("res://scripts/terrain/hex_grid.gd")
const LAYOUT = preload("res://scripts/terrain/massif_layout.gd")
const LOS = preload("res://scripts/core/los_system.gd")
const CONNECTIVITY = preload("res://scripts/terrain/terrain_connectivity.gd")
const MAP_PATH := "res://maps/satellite_crash_site.json"
const PAD := Vector2i(7, 11)
## Obergrenze fuer einen Takt in Millisekunden. Die Tabelle ist hier vorgewaermt (siehe Kopf); auch der erste Takt darf nicht aufbauen.
const TICK_MSEC_MAX := 100.0
const FIRST_MSEC_MAX := 100.0

class Actor extends Node2D:
	var unit_id: String
	var team := "blue"
	var current_command: RefCounted
	var target_position: Vector2
	var vital_state := "fit"
	var health := 100
	func get_unit_id(): return unit_id
	func get_team_id(): return team
	func get_vital_state(): return vital_state
	func get_current_unit_command(): return current_command
	func assign_unit_command(value): current_command = value
	func set_target_position(value): target_position = value
	func get_target_position(): return target_position
	func get_move_speed_factor(): return 1.0
	func get_combat_speed_multiplier(): return 1.0
	func refresh_terrain_readability(): pass
	func get_health(): return health
	func apply_damage(amount: int, _context: Dictionary = {}):
		health = maxi(0, health - amount)
		if health == 0: vital_state = "down"
		return true

var _passed := 0
var _failed := 0


func _init() -> void:
	create_timer(400.0).timeout.connect(func() -> void:
		print("MASSIF_ENEMY_TIMEOUT")
		quit(2))
	call_deferred("_run")


func _check(ok: bool, text: String) -> bool:
	if ok:
		_passed += 1
		print("PASS: ", text)
	else:
		_failed += 1
		print("FAIL: ", text)
	return ok


func _command(id: String, team: String, target: Vector2, token: String) -> Dictionary:
	return {"type": "move_to_position", "unit_id": id, "team_id": team, "target_position": target, "move_speed_factor": 1.0, "command_token": token, "requeue_until_target": true}


func _run() -> void:
	var map = MAP.load_from_file(MAP_PATH)
	if not _check(map != null and not map.has_load_issue(), "Karte laedt"):
		_finish()
		return
	var terrain = REGISTRY.new()
	terrain.name = "MassifEnemyTerrain"
	root.add_child(terrain)
	var size: Dictionary = map.get_tile_size()
	terrain.configure_iso_grid(map.get_grid_origin(), size.half_width, size.half_height, map.get_grid_topology())
	var tiles: Array = Array(map.get_tiles())
	for tile in tiles:
		terrain.register_tile(tile)
	terrain.prepare_spatial_queries()
	var layout = LAYOUT.for_registry(terrain)
	var link = CONNECTIVITY.for_registry(terrain)
	var site := _pick_site(terrain, layout, link)
	if not _check(not site.is_empty(), "Plateau mit Randfeld und Bodenfeld unten gefunden"):
		_finish()
		return
	print("INFO Ort: Randfeld %s, Boden unten %s, Landemitte %s (Massiv %d)" % [str(site.edge), str(site.ground), str(site.center), int(site.massif)])
	var registry = UNITS.new()
	registry.name = "MassifEnemyUnits"
	root.add_child(registry)
	var sim = SIM.new()
	root.add_child(sim)
	sim.unit_registry_path = sim.get_path_to(registry)
	sim.terrain_registry_path = sim.get_path_to(terrain)
	sim.local_avoidance_enabled = true
	sim.unit_minimum_spacing_enabled = true
	sim.bottleneck_reservation_enabled = true
	var configured: Dictionary = sim.configure_hex_ground_runtime(map, terrain)
	if not _check(bool(configured.get("ok", false)), "Sechseck-Bewegungslaufzeit auf der Satelliten-Karte eingerichtet (%s)" % str(configured)):
		_finish()
		return
	var actors := {}
	var records := [
		{"id": "fig", "team": "blue", "grid": site.edge},
		{"id": "red_a", "team": "red", "grid": site.ground},
		{"id": "red_b", "team": "red", "grid": site.ground2},
	]
	var batch: Array[Dictionary] = []
	for record in records:
		var actor = Actor.new()
		actor.unit_id = record.id
		actor.team = record.team
		root.add_child(actor)
		actor.global_position = terrain.grid_to_world(record.grid)
		registry.register_unit(record.id, actor)
		sim.register_known_unit(record.id, actor)
		actors[record.id] = actor
		batch.append({"unit_id": record.id, "grid": record.grid})
	sim.admit_hex_ground_units(batch)

	# 1. unerreichbare Ziele: Figur am Randfeld, Landemitte tief im Plateau
	var first_msec := 0.0
	var max_msec := 0.0
	var tick_no := 0
	var rejects := 0
	var jobs := 0
	sim.enqueue_command(_command("red_a", "red", terrain.grid_to_world(site.edge_free), "chase_edge"))
	sim.enqueue_command(_command("red_b", "red", terrain.grid_to_world(site.center), "chase_center"))
	for i in range(60):
		var t0 := Time.get_ticks_usec()
		sim._physics_process(0.25)
		var ms := float(Time.get_ticks_usec() - t0) / 1000.0
		if tick_no == 0:
			first_msec = ms
		else:
			max_msec = maxf(max_msec, ms)
		tick_no += 1
		var audit_now: Dictionary = sim.get_hex_movement_audit_snapshot()
		rejects += int(audit_now.get("navigation_component_rejects", 0))
		jobs += int(audit_now.get("navigation_jobs_created", 0))
	var ra: Dictionary = sim.get_hex_movement_readout("red_a")
	var rb: Dictionary = sim.get_hex_movement_readout("red_b")
	print("INFO red_a ", ra)
	print("INFO red_b ", rb)
	print("INFO WARM (Tabelle durch Ortswahl vorbereitet): erster Takt %.1f ms, laengster weiterer Takt %.1f ms, navigation_component_rejects=%d navigation_jobs_created=%d (ueber 60 Takte)" % [first_msec, max_msec, rejects, jobs])
	_check(String(ra.get("status", "")) == "blocked" and String(ra.get("reason", "")) == "unreachable_target", "Gegner mit Ziel freies Feld neben der Figur auf dem Randfeld: sofort blockiert / unreachable_target (%s / %s)" % [str(ra.get("status", "")), str(ra.get("reason", ""))])
	_check(String(rb.get("status", "")) == "blocked" and String(rb.get("reason", "")) == "unreachable_target", "Gegner mit Ziel tief im Plateau: sofort blockiert / unreachable_target (%s / %s)" % [str(rb.get("status", "")), str(rb.get("reason", ""))])
	_check(int(ra.get("navigation_jobs", 9)) <= 1 and int(rb.get("navigation_jobs", 9)) <= 1 and jobs == 0, "keine Wegsuche ueber die Bodenflaeche (navigation_jobs %s / %s, angelegt %d)" % [str(ra.get("navigation_jobs", "?")), str(rb.get("navigation_jobs", "?")), jobs])
	_check(rejects >= 2, "Komponenten-Vergleich hat beide Befehle abgelehnt (%d)" % rejects)
	_check(first_msec <= FIRST_MSEC_MAX, "erster Takt (Tabelle vorgewaermt, kein Aufbau im Takt) %.0f ms <= %.0f" % [first_msec, FIRST_MSEC_MAX])
	_check(max_msec <= TICK_MSEC_MAX, "kein Takt danach laenger als %.0f ms (%.1f ms) – 60 Takte = 15 s Spielzeit ohne Einfrieren" % [TICK_MSEC_MAX, max_msec])
	_check(sim.get_hex_unit_state("red_a").grid == site.ground and sim.get_hex_unit_state("red_b").grid == site.ground2, "beide Gegner bleiben stehen (kein Teleport, keine Bewegung ueber die Wand)")

	# 1b. Ziel = das besetzte Feld der Figur selbst (so zielt ein Gegner auf eine Figur): keine Wegsuche, kein Einfrieren, kein Weg nach oben
	sim.enqueue_command(_command("red_a", "red", terrain.grid_to_world(site.edge), "chase_figure"))
	var occupied_jobs := 0
	var occupied_max := 0.0
	for i in range(60):
		var t1 := Time.get_ticks_usec()
		sim._physics_process(0.25)
		occupied_max = maxf(occupied_max, float(Time.get_ticks_usec() - t1) / 1000.0)
		occupied_jobs += int(sim.get_hex_movement_audit_snapshot().get("navigation_jobs_created", 0))
	var rf: Dictionary = sim.get_hex_movement_readout("red_a")
	print("INFO red_a auf die Figur ", rf)
	_check(occupied_jobs == 0 and occupied_max <= TICK_MSEC_MAX and sim.get_hex_unit_state("red_a").grid == site.ground, "Ziel = besetztes Feld der Figur oben: keine Wegsuche, kein langer Takt (%.1f ms), Gegner bleibt unten (Status %s / %s)" % [occupied_max, str(rf.get("status", "")), str(rf.get("reason", ""))])

	# 2. Kontrolle: erreichbares Bodenziel wird angelaufen
	var near: Vector2i = site.ground_walk
	sim.enqueue_command(_command("red_a", "red", terrain.grid_to_world(near), "walk_ground"))
	var arrived := false
	for i in range(160):
		sim._physics_process(0.25)
		if sim.has_hex_destination_arrived("red_a", "walk_ground"):
			arrived = true
			break
	_check(arrived and sim.get_hex_unit_state("red_a").grid == near, "Kontrolle: erreichbares Bodenziel %s wird angelaufen (Bewegung wird wirklich gemessen)" % str(near))

	# 3. Sicht Gegner <-> Figur
	var los = LOS.new()
	if los.has_method("set_native_visibility_enabled"): los.set_native_visibility_enabled(false)
	var a: Vector2 = terrain.grid_to_world(site.ground)
	var b: Vector2 = terrain.grid_to_world(site.edge)
	_check(bool(los.has_line_of_sight_between_points(a, b, -1.0, terrain)) and bool(los.has_line_of_sight_between_points(b, a, -1.0, terrain)), "Sichtlinie Gegner am Boden <-> Figur auf dem Randfeld ist frei (beide Richtungen): die Gefechtsschleife haelt dann die Feuerstellung")
	var deep: Vector2 = terrain.grid_to_world(site.center)
	_check(not bool(los.has_line_of_sight_between_points(a, deep, -1.0, terrain)), "Sichtlinie Gegner am Boden -> Figur tief im Plateau ist gesperrt (Randfeld sperrt): dann kein Feuer, nur das blockierte Ziel")

	for actor in actors.values():
		actor.free()
	sim.free()
	registry.free()
	terrain.free()
	_finish()


func _pick_site(terrain: Node, layout, link) -> Dictionary:
	var los = LOS.new()
	if los.has_method("set_native_visibility_enabled"): los.set_native_visibility_enabled(false)
	var centers := {}
	for c: Vector2i in layout.land_cells:
		var mi: int = layout.massif_at(c)
		if mi >= 0 and (not centers.has(mi) or HEX.distance(c, PAD) < HEX.distance(centers[mi], PAD)):
			centers[mi] = c
	var ids: Array = centers.keys()
	ids.sort_custom(func(a, b): return HEX.distance(centers[a], PAD) < HEX.distance(centers[b], PAD))
	for mi in ids:
		var center: Vector2i = centers[mi]
		var level: int = int(terrain.get_height_at(center))
		for c: Vector2i in layout.cells:
			if layout.massif_at(c) != mi or layout.kind_at(c) != LAYOUT.K_EDGE or HEX.distance(c, center) > 12:
				continue
			if int(terrain.get_height_at(c)) != level or not bool(terrain.is_walkable(c)):
				continue
			for d in HEX.DIRECTIONS:
				for k in range(4, 10):
					var gc: Vector2i = c + d * k
					var tt = terrain.get_tile_at_grid(gc)
					if tt == null or layout.kind_at(gc) != LAYOUT.K_NONE or not bool(tt.walkable) or int(tt.height_level) != 0 or TILE.is_explicit_ramp(tt) or not String(tt.object_type_id).is_empty():
						continue
					if link.connected(gc, PAD) != 1:
						continue
					if not bool(los.has_line_of_sight_between_points(terrain.grid_to_world(c), terrain.grid_to_world(gc), -1.0, terrain)):
						continue
					# zweiter Bodenpunkt und ein Laufziel am Boden (4 Felder entfernt, gleiche Komponente, frei)
					var ground2 := Vector2i(999999, 999999)
					var walk := Vector2i(999999, 999999)
					for d2 in HEX.DIRECTIONS:
						var g2: Vector2i = gc + d2
						var t2 = terrain.get_tile_at_grid(g2)
						if ground2.x == 999999 and t2 != null and layout.kind_at(g2) == LAYOUT.K_NONE and bool(t2.walkable) and int(t2.height_level) == 0 and not TILE.is_explicit_ramp(t2) and String(t2.object_type_id).is_empty():
							ground2 = g2
					for d3 in HEX.DIRECTIONS:
						var g3: Vector2i = gc + d3 * 4
						var t3 = terrain.get_tile_at_grid(g3)
						if walk.x == 999999 and t3 != null and layout.kind_at(g3) == LAYOUT.K_NONE and bool(t3.walkable) and int(t3.height_level) == 0 and not TILE.is_explicit_ramp(t3) and String(t3.object_type_id).is_empty() and link.connected(g3, gc) == 1 and g3 != ground2:
							walk = g3
					# freies Plateau-Feld neben dem Randfeld (Ziel ohne Besetzung)
					var edge_free := Vector2i(999999, 999999)
					for d4 in HEX.DIRECTIONS:
						var g4: Vector2i = c + d4
						var t4 = terrain.get_tile_at_grid(g4)
						if edge_free.x == 999999 and t4 != null and layout.is_top_field(g4) and bool(t4.walkable) and int(t4.height_level) == level and String(t4.object_type_id).is_empty():
							edge_free = g4
					if ground2.x == 999999 or walk.x == 999999 or edge_free.x == 999999:
						continue
					return {"massif": mi, "center": center, "edge": c, "edge_free": edge_free, "ground": gc, "ground2": ground2, "ground_walk": walk}
	return {}


func _finish() -> void:
	print("MASSIF_ENEMY passed=%d failed=%d" % [_passed, _failed])
	quit(1 if _failed else 0)

extends SceneTree
## Reviewfix P2 (Erreichbarkeitsdaten pro Karte besitzen und rechtzeitig vorbereiten).
## Echte Owner (SimulationRoot + TerrainRegistry + Sechseck-Bewegungslaufzeit) auf der Satelliten-Karte
## (maps/satellite_crash_site.json, 131 072 Felder), Muster massif_enemy_unreachable_probe.
## Die Ortswahl laeuft ueber eine eigene Hilfsregistry: die zu messenden Orte A und B bleiben KALT (die Vorwaermung
## der Massiv-Probe verdeckt den Kaltfall, hier nicht).
##  C1 kalter erster Befehl an Ort A (unerreichbares Ziel): gesamter Tick (sim._physics_process) je Takt, Neuaufbauten.
##  C2 kalter erster Befehl an Ort B (erreichbares Ziel): Ankunft, gesamter Tick.
##  C3 abwechselnd Befehle an die zwei gleichzeitig aktiven Orte A/B: Neuaufbauten pro Runde.
##  C4 reine Deckungs-/Sichtaenderung (blocks_los/cover) an A: kein Neuaufbau, Entscheidung unveraendert.
##  C5 kleine Karte: geschlossene Verbindung -> blockiert, per Override geoeffnet -> Ankunft, wieder geschlossen -> blockiert.
##  C6 Entscheidungsvergleich Komponententabelle <-> bestehende Wegsuche (Stichprobe).
##  C7 Entladen/Neuladen von Ort B: Speicher der Tabelle frei, Neuladen korrekt, A ohne Neuaufbau.
## Ausgabe: CONNECTIVITY_COLD_TICK passed=N failed=M
const SIM = preload("res://scripts/core/simulation_root.gd")
const MAP = preload("res://scripts/terrain/terrain_map_data.gd")
const REGISTRY = preload("res://scripts/terrain/terrain_registry.gd")
const UNITS = preload("res://scripts/registries/unit_registry.gd")
const TILE = preload("res://scripts/terrain/terrain_tile_data.gd")
const HEX = preload("res://scripts/terrain/hex_grid.gd")
const LAYOUT = preload("res://scripts/terrain/massif_layout.gd")
const LOS = preload("res://scripts/core/los_system.gd")
const PATHFINDER = preload("res://scripts/terrain/terrain_pathfinder.gd")
const CONNECTIVITY = preload("res://scripts/terrain/terrain_connectivity.gd")
const MAP_PATH := "res://maps/satellite_crash_site.json"
const PAD := Vector2i(7, 11)
## Obergrenze fuer EINEN Takt (gesamter sim._physics_process) in ms; Schwelle fuer "kein Einfrieren".
const TICK_MSEC_MAX := 80.0
const TICK_DELTA := 0.25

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
var _serial := 0


func _init() -> void:
	create_timer(900.0).timeout.connect(func() -> void:
		print("CONNECTIVITY_COLD_TICK_TIMEOUT")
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


func _next_token(prefix: String) -> String:
	_serial += 1
	return "%s_%d" % [prefix, _serial]


## Ein Ort = eigene TerrainRegistry + UnitRegistry + SimulationRoot (wie ein zweiter Ort im Mehrort-Vertrag).
func _make_location(label: String, map, units: Array) -> Dictionary:
	var terrain = REGISTRY.new()
	terrain.name = "Terrain" + label
	root.add_child(terrain)
	var size: Dictionary = map.get_tile_size()
	terrain.configure_iso_grid(map.get_grid_origin(), size.half_width, size.half_height, map.get_grid_topology())
	for tile in Array(map.get_tiles()):
		terrain.register_tile(tile)
	terrain.prepare_spatial_queries()
	return _make_sim_for(label, map, terrain, units)


func _make_sim_for(label: String, map, terrain: Node, units: Array) -> Dictionary:
	var registry = UNITS.new()
	registry.name = "Units" + label
	root.add_child(registry)
	var sim = SIM.new()
	root.add_child(sim)
	sim.unit_registry_path = sim.get_path_to(registry)
	sim.terrain_registry_path = sim.get_path_to(terrain)
	sim.local_avoidance_enabled = true
	sim.unit_minimum_spacing_enabled = true
	sim.bottleneck_reservation_enabled = true
	var configured: Dictionary = sim.configure_hex_ground_runtime(map, terrain)
	var actors := {}
	var batch: Array[Dictionary] = []
	for record in units:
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
	# Wie der Missionsladeabschluss: native Navigation vorbereiten (Contract native_navigation_runtime_contract); getrennt ausweisen.
	var prewarm: Dictionary = sim.prewarm_navigation(terrain)
	print("INFO Ort %s: prewarm_navigation %.0f ms (native %s)" % [label, float(prewarm.get("duration_usec", 0)) / 1000.0, str(prewarm.get("native_prepared", false))])
	return {"label": label, "terrain": terrain, "units": registry, "sim": sim, "actors": actors, "ok": bool(configured.get("ok", false))}


func _free_location(loc: Dictionary) -> void:
	for actor in loc.actors.values():
		actor.free()
	loc.sim.free()
	loc.units.free()
	loc.terrain.free()


## Fuehrt n Takte aus (oder bis stop.call() wahr ist) und misst jeden GESAMTEN Takt.
func _ticks(loc: Dictionary, n: int, stop: Callable = Callable()) -> Dictionary:
	var times: Array[float] = []
	var jobs := 0
	for i in range(n):
		var t0 := Time.get_ticks_usec()
		loc.sim._physics_process(TICK_DELTA)
		times.append(float(Time.get_ticks_usec() - t0) / 1000.0)
		jobs += int(loc.sim.get_hex_movement_audit_snapshot().get("navigation_jobs_created", 0))
		if stop.is_valid() and bool(stop.call()):
			break
	var max_after_first := 0.0
	for i in range(1, times.size()):
		max_after_first = maxf(max_after_first, times[i])
	var sum := 0.0
	for t in times:
		sum += t
	return {"times": times, "first": times[0] if not times.is_empty() else 0.0, "max": maxf(max_after_first, times[0] if not times.is_empty() else 0.0), "max_after_first": max_after_first, "sum": sum, "ticks": times.size(), "jobs": jobs}


func _fmt(r: Dictionary) -> String:
	var head: Array[String] = []
	for i in range(mini(6, r.times.size())):
		head.append("%.1f" % r.times[i])
	return "Takte=%d erster=%.1f ms, danach max=%.1f ms, Summe=%.0f ms, Wegsuch-Jobs=%d, erste Takte [%s]" % [r.ticks, r.first, r.max_after_first, r.sum, r.jobs, ", ".join(head)]


func _stats_line(tag: String, before: Dictionary, after: Dictionary) -> String:
	var parts: Array[String] = []
	var log: Array = after.get("log", [])
	for i in range(int(before.get("builds", 0)), log.size()):
		parts.append("%s %.0f ms" % [str(log[i].get("reason", "?")), float(log[i].get("msec", 0.0))])
	return "INFO %s: Neuaufbauten +%d (%s), Abbrueche +%d" % [tag, int(after.get("builds", 0)) - int(before.get("builds", 0)), ", ".join(parts), int(after.get("restarts", 0)) - int(before.get("restarts", 0))]


func _builds() -> int:
	return int(CONNECTIVITY.get_stats().get("builds", 0))


func _restarts() -> int:
	return int(CONNECTIVITY.get_stats().get("restarts", 0))


func _run() -> void:
	print("INFO Rechner: %d logische Kerne, Godot %s" % [OS.get_processor_count(), Engine.get_version_info().string])
	var map = MAP.load_from_file(MAP_PATH)
	if not _check(map != null and not map.has_load_issue(), "Karte laedt"):
		_finish()
		return
	# Hilfsregistry nur fuer die Ortswahl (baut Layout und Komponenten; A/B bleiben kalt).
	var picker = REGISTRY.new()
	picker.name = "TerrainPicker"
	root.add_child(picker)
	var size: Dictionary = map.get_tile_size()
	picker.configure_iso_grid(map.get_grid_origin(), size.half_width, size.half_height, map.get_grid_topology())
	for tile in Array(map.get_tiles()):
		picker.register_tile(tile)
	picker.prepare_spatial_queries()
	var site := _pick_site(picker, LAYOUT.for_registry(picker), CONNECTIVITY.for_registry(picker))
	if not _check(not site.is_empty(), "Plateau mit Randfeld und Bodenfeld unten gefunden"):
		_finish()
		return
	picker.free()
	CONNECTIVITY.reset_stats()
	print("INFO Ort: Randfeld %s, Boden unten %s, Boden2 %s, Laufziel %s, Landemitte %s, Massiv %d" % [str(site.edge), str(site.ground), str(site.ground2), str(site.ground_walk), str(site.center), int(site.massif)])
	var records := [
		{"id": "fig", "team": "blue", "grid": site.edge},
		{"id": "red_a", "team": "red", "grid": site.ground},
		{"id": "red_b", "team": "red", "grid": site.ground2},
	]
	var loc_a: Dictionary = _make_location("A", map, records)
	var loc_b: Dictionary = _make_location("B", map, records)
	if not _check(loc_a.ok and loc_b.ok, "zwei Orte A und B mit eigener Registry/SimulationRoot eingerichtet"):
		_finish()
		return
	_check(_builds() == 0, "Ortsaufbau loest keinen Komponentenaufbau aus (Neuaufbauten %d)" % _builds())
	var terrain_a: Node = loc_a.terrain
	var terrain_b: Node = loc_b.terrain

	# C1: kalter erster Befehl an A, Ziel unerreichbar (freies Plateaufeld neben der Figur)
	var s0: Dictionary = CONNECTIVITY.get_stats()
	loc_a.sim.enqueue_command(_command("red_a", "red", terrain_a.grid_to_world(site.edge_free), _next_token("chase_edge")))
	var done_a := func() -> bool:
		return String(loc_a.sim.get_hex_movement_readout("red_a").get("status", "")) == "blocked" and String(loc_a.sim.get_hex_movement_readout("red_a").get("reason", "")) == "unreachable_target"
	var r1: Dictionary = _ticks(loc_a, 800, done_a)
	var ra: Dictionary = loc_a.sim.get_hex_movement_readout("red_a")
	print("INFO C1 kalt, unerreichbar (Ort A): ", _fmt(r1))
	print(_stats_line("C1", s0, CONNECTIVITY.get_stats()))
	print("INFO C1 red_a ", ra)
	_check(String(ra.get("status", "")) == "blocked" and String(ra.get("reason", "")) == "unreachable_target", "C1: kalter unerreichbarer Befehl endet blockiert/unreachable_target (%s / %s)" % [str(ra.get("status", "")), str(ra.get("reason", ""))])
	_check(r1.max <= TICK_MSEC_MAX, "C1: kein Takt (gesamter Tick, auch der erste) laenger als %.0f ms (max %.1f ms)" % [TICK_MSEC_MAX, r1.max])
	_check(loc_a.sim.get_hex_unit_state("red_a").grid == site.ground, "C1: Gegner bleibt stehen")

	# C2: kalter erster Befehl an B, erreichbares Bodenziel
	var s1: Dictionary = CONNECTIVITY.get_stats()
	loc_b.sim.enqueue_command(_command("red_a", "red", terrain_b.grid_to_world(site.ground_walk), "walk_b"))
	var arrived_b := func() -> bool: return loc_b.sim.has_hex_destination_arrived("red_a", "walk_b")
	var r2: Dictionary = _ticks(loc_b, 160, arrived_b)
	print("INFO C2 kalt, erreichbar (Ort B): ", _fmt(r2))
	print(_stats_line("C2", s1, CONNECTIVITY.get_stats()))
	_check(arrived_b.call() and loc_b.sim.get_hex_unit_state("red_a").grid == site.ground_walk, "C2: kalter erreichbarer Befehl laeuft bis zur Ankunft")
	_check(r2.max <= TICK_MSEC_MAX, "C2: kein Takt laenger als %.0f ms (max %.1f ms)" % [TICK_MSEC_MAX, r2.max])

	# C2b: die Vorbereitung laeuft in Zeitscheiben mit: beide Orte takten, bis ihre Tabelle fertig ist (Dauer in Takten, laengster Takt).
	var prep_ticks := 0
	var prep_max := 0.0
	var prep_sum := 0.0
	var ready_after := {"A": -1, "B": -1}
	var s_prep: Dictionary = CONNECTIVITY.get_stats()
	while prep_ticks < 1500 and (ready_after.A < 0 or ready_after.B < 0):
		for loc in [loc_a, loc_b]:
			var t0 := Time.get_ticks_usec()
			loc.sim._physics_process(TICK_DELTA)
			var ms := float(Time.get_ticks_usec() - t0) / 1000.0
			prep_max = maxf(prep_max, ms)
			prep_sum += ms
		prep_ticks += 1
		if ready_after.A < 0 and CONNECTIVITY.ready_table(terrain_a) != null:
			ready_after.A = prep_ticks
		if ready_after.B < 0 and CONNECTIVITY.ready_table(terrain_b) != null:
			ready_after.B = prep_ticks
	print("INFO C2b Vorbereitung: Tabelle A nach %d Takten, B nach %d Takten (je Takt beide Orte), laengster gesamter Tick %.1f ms, Summe beider Orte %.0f ms" % [ready_after.A, ready_after.B, prep_max, prep_sum])
	print(_stats_line("C2b", s_prep, CONNECTIVITY.get_stats()))
	_check(ready_after.A >= 0 and ready_after.B >= 0, "C2b: beide Orte bekommen ihre Tabelle in Zeitscheiben (A %d, B %d Takte)" % [ready_after.A, ready_after.B])
	_check(prep_max <= TICK_MSEC_MAX, "C2b: kein Takt waehrend der schrittweisen Vorbereitung laenger als %.0f ms (max %.1f ms)" % [TICK_MSEC_MAX, prep_max])

	# C3: abwechselnd Befehle an die zwei aktiven Orte
	var rounds_builds: Array[int] = []
	var rounds_restarts: Array[int] = []
	var c3_max := 0.0
	var c3_sum := 0.0
	var c3_ticks := 0
	var targets: Array = site.alts
	var s2: Dictionary = CONNECTIVITY.get_stats()
	for round_no in range(10):
		var loc: Dictionary = loc_a if round_no % 2 == 0 else loc_b
		var token := _next_token("alt")
		var goal: Vector2i = targets[(round_no / 2) % 2]
		if loc.sim.get_hex_unit_state("red_b").grid == goal:
			goal = targets[((round_no / 2) + 1) % 2]
		var b0 := _builds()
		var rs0 := _restarts()
		loc.sim.enqueue_command(_command("red_b", "red", loc.terrain.grid_to_world(goal), token))
		var r3: Dictionary = _ticks(loc, 6)
		rounds_builds.append(_builds() - b0)
		rounds_restarts.append(_restarts() - rs0)
		c3_max = maxf(c3_max, r3.max)
		c3_sum += r3.sum
		c3_ticks += r3.ticks
		print("INFO C3 Runde %d Ort %s: %s, Neuaufbauten +%d" % [round_no, loc.label, _fmt(r3), rounds_builds.back()])
	print(_stats_line("C3 gesamt", s2, CONNECTIVITY.get_stats()))
	var total_builds := 0
	for v in rounds_builds:
		total_builds += v
	var late_builds := 0
	var late_restarts := 0
	for i in range(rounds_builds.size()):
		late_builds += rounds_builds[i]
		late_restarts += rounds_restarts[i]
	_check(late_builds == 0 and late_restarts == 0, "C3: abwechselnde Befehle an zwei vorbereitete Orte: in keiner Runde Neuaufbau oder Abbruch durch Ortswechsel (+%d/+%d)" % [late_builds, late_restarts])
	_check(total_builds == 0, "C3: die zwei Orte verdraengen sich nicht (Neuaufbauten gesamt %d)" % total_builds)
	_check(c3_max <= TICK_MSEC_MAX, "C3: kein Takt laenger als %.0f ms (max %.1f ms, %d Takte, Summe %.0f ms)" % [TICK_MSEC_MAX, c3_max, c3_ticks, c3_sum])

	# C4: reine Deckungs-/Sichtaenderung an A (walkable bleibt, Rampen/Kanten unveraendert). Vorher laufende Wege zu Ende fuehren, damit C4a
	# keine Wegsuche samt revisionsgebundener nativer Snapshot-Neuvorbereitung (Navigation, nicht Konnektivitaet) enthaelt.
	_ticks(loc_a, 200, func() -> bool: return loc_a.sim.has_hex_destination_arrived("red_b", String(loc_a.sim.get_hex_movement_readout("red_b").get("source_command_id", ""))))
	var s3: Dictionary = CONNECTIVITY.get_stats()
	var rev_before: int = terrain_a.get_revision()
	terrain_a.set_runtime_tile_overrides([{"grid_position": site.center, "blocks_los_override": true, "cover_value_override": 60, "object_height_override": 2}])
	var rev_after: int = terrain_a.get_revision()
	# C4a: unerreichbarer Befehl nach der Aenderung (reine Komponentenentscheidung, keine Wegsuche)
	loc_a.sim.enqueue_command(_command("red_a", "red", terrain_a.grid_to_world(site.center), _next_token("cover_unreach")))
	var r4: Dictionary = _ticks(loc_a, 12)
	print("INFO C4a Deckung/Sicht: Registry-Revision %d -> %d; %s" % [rev_before, rev_after, _fmt(r4)])
	print(_stats_line("C4a", s3, CONNECTIVITY.get_stats()))
	# C4b: erreichbarer Befehl: die native Terrainvorbereitung haengt an der Registry-Revision und baut synchron neu (Navigation, nicht Konnektivitaet) - nur ausweisen
	var c4_goal: Vector2i = site.alts[0] if loc_a.sim.get_hex_unit_state("red_b").grid != site.alts[0] else site.alts[1]
	loc_a.sim.enqueue_command(_command("red_b", "red", terrain_a.grid_to_world(c4_goal), _next_token("cover_walk")))
	var r4b: Dictionary = _ticks(loc_a, 12)
	print("INFO C4b erreichbarer Befehl nach der Aenderung (enthaelt ggf. native Snapshot-Neuvorbereitung): ", _fmt(r4b))
	print("INFO C4b Navigations-Debug: ", loc_a.sim.get_navigation_backend_debug_snapshot())
	var after4: Dictionary = CONNECTIVITY.get_stats()
	_check(rev_after != rev_before, "C4: Deckungs-/Sicht-Override erhoeht die Registry-Revision (Ausgangslage des Befunds)")
	_check(int(after4.get("builds", 0)) == int(s3.get("builds", 0)) and int(after4.get("restarts", 0)) == int(s3.get("restarts", 0)), "C4: reine Deckungs-/Sichtaenderung loest keinen Neuaufbau und keinen Abbruch aus")
	var rc: Dictionary = loc_a.sim.get_hex_movement_readout("red_a")
	_check(String(rc.get("status", "")) == "blocked" and String(rc.get("reason", "")) == "unreachable_target", "C4: unerreichbares Ziel bleibt blockiert/unreachable_target (%s / %s)" % [str(rc.get("status", "")), str(rc.get("reason", ""))])
	_check(r4.max <= TICK_MSEC_MAX, "C4a: kein Takt laenger als %.0f ms (max %.1f ms)" % [TICK_MSEC_MAX, r4.max])
	_check(int(CONNECTIVITY.get_stats().get("builds", 0)) == int(s3.get("builds", 0)), "C4b: auch der erreichbare Befehl loest keinen Konnektivitaetsaufbau aus")
	terrain_a.clear_runtime_tile_overrides()

	# C5: kleine Karte, Verbindung per Override geoeffnet/geschlossen
	_run_connection_probe()

	# C6: Entscheidung der Komponententabelle gegen die bestehende Wegsuche
	_run_parity(loc_a, site)

	# C7: Entladen und Neuladen von Ort B
	var table_b = CONNECTIVITY.for_registry(terrain_b)
	var weak_b: WeakRef = weakref(table_b)
	table_b = null
	var s7: Dictionary = CONNECTIVITY.get_stats()
	_free_location(loc_b)
	_check(weak_b.get_ref() == null, "C7: Tabelle von Ort B ist nach Freigabe der Registry freigegeben (kein Leak)")
	var loc_b2: Dictionary = _make_location("B2", map, records)
	loc_b2.sim.enqueue_command(_command("red_a", "red", loc_b2.terrain.grid_to_world(site.edge_free), "unreach_b2"))
	loc_b2.sim.enqueue_command(_command("red_b", "red", loc_b2.terrain.grid_to_world(site.ground_walk), "walk_b2"))
	var done_b2 := func() -> bool:
		return loc_b2.sim.has_hex_destination_arrived("red_b", "walk_b2") and String(loc_b2.sim.get_hex_movement_readout("red_a").get("reason", "")) == "unreachable_target"
	var r7: Dictionary = _ticks(loc_b2, 600, done_b2)
	print("INFO C7 neu geladener Ort B2: ", _fmt(r7))
	print(_stats_line("C7", s7, CONNECTIVITY.get_stats()))
	_check(done_b2.call(), "C7: neu geladener Ort B2: erreichbarer Befehl kommt an, unerreichbarer wird blockiert")
	_check(r7.max <= TICK_MSEC_MAX, "C7: kein Takt laenger als %.0f ms (max %.1f ms)" % [TICK_MSEC_MAX, r7.max])
	var s7b: Dictionary = CONNECTIVITY.get_stats()
	loc_a.sim.enqueue_command(_command("red_b", "red", terrain_a.grid_to_world(site.ground2), _next_token("after_reload")))
	var r7a: Dictionary = _ticks(loc_a, 6)
	var s7c: Dictionary = CONNECTIVITY.get_stats()
	_check(int(s7c.get("builds", 0)) == int(s7b.get("builds", 0)) and int(s7c.get("restarts", 0)) == int(s7b.get("restarts", 0)), "C7: Entladen/Neuladen von B verdraengt die Daten von Ort A nicht (kein Neuaufbau an A)")
	print("INFO C7 A nach Neuladen von B: ", _fmt(r7a))

	_free_location(loc_b2)
	_free_location(loc_a)
	_finish()


## C5: Karte 10 x 3, Wand bei x = 5. Override oeffnet/schliesst die Verbindung (tatsaechliche Begehbarkeitsaenderung).
func _run_connection_probe() -> void:
	var terrain = REGISTRY.new()
	terrain.name = "TerrainConnection"
	root.add_child(terrain)
	terrain.configure_iso_grid(Vector2.ZERO, 64, 32, "hex_axial_v1")
	for x in range(10):
		for y in range(3):
			terrain.register_tile(TILE.new({"tile_id": "c_%d_%d" % [x, y], "grid_position": Vector2i(x, y), "explicit_hex_ramps": true, "walkable": x != 5}))
	var map = MAP.create_empty("connection_probe", Vector2i(10, 3), Vector2.ZERO, 64, 32, 3, "hex_axial_v1")
	map.set_tactical_grid_rules("hex_tactical_v1")
	var loc: Dictionary = _make_sim_for("Conn", map, terrain, [{"id": "u", "team": "red", "grid": Vector2i(1, 1)}])
	var s: Dictionary = CONNECTIVITY.get_stats()
	loc.sim.enqueue_command(_command("u", "red", terrain.grid_to_world(Vector2i(8, 1)), "closed"))
	_ticks(loc, 60, func() -> bool: return String(loc.sim.get_hex_movement_readout("u").get("reason", "")) == "unreachable_target")
	var r1: Dictionary = loc.sim.get_hex_movement_readout("u")
	_check(String(r1.get("status", "")) == "blocked" and String(r1.get("reason", "")) == "unreachable_target", "C5: geschlossene Verbindung: blockiert/unreachable_target (%s / %s)" % [str(r1.get("status", "")), str(r1.get("reason", ""))])
	var builds_closed := _builds() - int(s.get("builds", 0))
	# Verbindung oeffnen (Tor)
	terrain.set_runtime_tile_overrides([{"grid_position": Vector2i(5, 1), "walkable_override": true}])
	var s_open: Dictionary = CONNECTIVITY.get_stats()
	_ticks(loc, 200, func() -> bool: return loc.sim.has_hex_destination_arrived("u", "closed"))
	print(_stats_line("C5 geoeffnet", s_open, CONNECTIVITY.get_stats()))
	_check(loc.sim.has_hex_destination_arrived("u", "closed") and loc.sim.get_hex_unit_state("u").grid == Vector2i(8, 1), "C5: nach dem Oeffnen wird die Verbindung genutzt, Einheit erreicht das Ziel (veraltete Komponente weist keinen moeglichen Weg ab)")
	# Verbindung wieder schliessen, Rueckweg
	terrain.clear_runtime_tile_overrides()
	var s_close: Dictionary = CONNECTIVITY.get_stats()
	loc.sim.enqueue_command(_command("u", "red", terrain.grid_to_world(Vector2i(1, 1)), "back"))
	_ticks(loc, 60, func() -> bool: return String(loc.sim.get_hex_movement_readout("u").get("reason", "")) == "unreachable_target")
	print(_stats_line("C5 geschlossen", s_close, CONNECTIVITY.get_stats()))
	var r3: Dictionary = loc.sim.get_hex_movement_readout("u")
	_check(String(r3.get("status", "")) == "blocked" and String(r3.get("reason", "")) == "unreachable_target" and loc.sim.get_hex_unit_state("u").grid == Vector2i(8, 1), "C5: wieder gesperrt: blockiert/unreachable_target, Einheit bleibt (%s / %s)" % [str(r3.get("status", "")), str(r3.get("reason", ""))])
	# Schliessen laesst die fertige Tabelle gueltig: sie ueberschaetzt nur ("moeglich" = 1, die Wegsuche entscheidet, siehe oben) und weist nichts ab.
	var table_closed = CONNECTIVITY.ready_table(terrain)
	_check(table_closed != null and table_closed.connected(Vector2i(1, 1), Vector2i(8, 1)) == 1, "C5: nach dem Schliessen bleibt die Tabelle gueltig und ueberschaetzt nur (kein Neuaufbau, nie eine falsche Abweisung)")
	CONNECTIVITY.release(terrain)
	var table_fresh = CONNECTIVITY.for_registry(terrain)
	_check(table_fresh != null and table_fresh.connected(Vector2i(1, 1), Vector2i(8, 1)) == 0, "C5: frisch gebaut auf dem geschlossenen Gelaende trennt die Tabelle die Haelften")
	terrain.set_runtime_tile_overrides([{"grid_position": Vector2i(5, 1), "walkable_override": true}])
	_check(CONNECTIVITY.ready_table(terrain) == null, "C5: nach dem Oeffnen liefert ready_table keine veraltete Tabelle")
	var table_open = CONNECTIVITY.for_registry(terrain)
	_check(table_open != null and table_open.connected(Vector2i(1, 1), Vector2i(8, 1)) == 1, "C5: nach dem Oeffnen verbindet die neu gebaute Tabelle die Haelften")
	print("INFO C5 Neuaufbauten vor dem ersten Oeffnen: %d" % builds_closed)
	# Registry-Revisionen: welche Aenderungen sind begehbarkeitsrelevant (oeffnend)?
	terrain.clear_runtime_tile_overrides()
	var nav0: int = terrain.get_navigation_open_revision()
	var rev0: int = terrain.get_revision()
	terrain.set_runtime_tile_overrides([{"grid_position": Vector2i(2, 1), "blocks_los_override": true, "cover_value_override": 40, "object_height_override": 2}])
	_check(terrain.get_navigation_open_revision() == nav0 and terrain.get_revision() != rev0, "C5 Revision: Deckung/Sicht/Objekthoehe aendern get_revision, aber nicht die oeffnende Revision")
	terrain.set_runtime_tile_overrides([{"grid_position": Vector2i(2, 1), "walkable_override": false}])
	_check(terrain.get_navigation_open_revision() == nav0, "C5 Revision: ein Feld per Override sperren oeffnet nichts (Revision unveraendert)")
	terrain.clear_runtime_tile_overrides()
	_check(terrain.get_navigation_open_revision() == nav0 + 1, "C5 Revision: den Sperr-Override aufheben oeffnet wieder (Revision +1)")
	terrain.set_runtime_tile_overrides([{"grid_position": Vector2i(5, 1), "walkable_override": true}])
	var nav1: int = terrain.get_navigation_open_revision()
	terrain.set_runtime_tile_overrides([{"grid_position": Vector2i(5, 1), "walkable_override": true, "cover_value_override": 10}])
	_check(terrain.get_navigation_open_revision() == nav1, "C5 Revision: gleiche Begehbarkeit mit anderer Deckung oeffnet nichts")
	terrain.register_tile(TILE.new({"tile_id": "c_new", "grid_position": Vector2i(20, 1), "explicit_hex_ramps": true}))
	_check(terrain.get_navigation_open_revision() == nav1 + 1, "C5 Revision: neue Kachel oeffnet (Revision +1)")
	_free_location(loc)


## C6: Stichprobe Zellpaare: Tabelle gegen eine vollstaendig durchgelaufene bestehende Wegsuche (nur Gelaende, keine Blocker).
func _run_parity(loc: Dictionary, site: Dictionary) -> void:
	var terrain: Node = loc.terrain
	var table = CONNECTIVITY.for_registry(terrain)
	if not _check(table != null and table.supported, "C6: Komponententabelle der Satelliten-Karte vorhanden"):
		return
	var pairs := [
		[site.ground, PAD], [site.ground, site.ground_walk], [site.ground2, PAD],
		[site.ground, site.edge_free], [site.ground, site.center], [site.edge, site.edge_free],
	]
	var agree := 0
	var total := 0
	for pair in pairs:
		var a: Vector2i = pair[0]
		var b: Vector2i = pair[1]
		var decision: int = table.connected(a, b)
		var t0 := Time.get_ticks_usec()
		var search = loc.sim.create_regional_navigation_search(a, b, terrain, {})
		var finder = PATHFINDER.new()
		var guard := 0
		while not search.finished and guard < 100000:
			search.advance(finder, terrain, 256)
			guard += 1
		var found: bool = not search.path.is_empty() and search.path.back() == b
		var ms := float(Time.get_ticks_usec() - t0) / 1000.0
		total += 1
		var same: bool = (decision == 1 and found) or (decision == 0 and not found)
		if same:
			agree += 1
		print("INFO C6 %s -> %s: Tabelle=%d Wegsuche=%s (%.0f ms, %d Slices)" % [str(a), str(b), decision, "Weg" if found else "kein Weg", ms, guard])
	_check(agree == total and total >= 5, "C6: Erreichbarkeitsentscheidung = bestehende Wegsuche in %d/%d Stichproben" % [agree, total])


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
					var edge_free := Vector2i(999999, 999999)
					for d4 in HEX.DIRECTIONS:
						var g4: Vector2i = c + d4
						var t4 = terrain.get_tile_at_grid(g4)
						if edge_free.x == 999999 and t4 != null and layout.is_top_field(g4) and bool(t4.walkable) and int(t4.height_level) == level and String(t4.object_type_id).is_empty():
							edge_free = g4
					if ground2.x == 999999 or walk.x == 999999 or edge_free.x == 999999:
						continue
					# zwei weitere freie Bodenziele (je 2 Felder von gc), ohne Besetzung durch die Probe-Einheiten
					var alts: Array = []
					for d5 in HEX.DIRECTIONS:
						var g5: Vector2i = gc + d5 * 2
						var t5 = terrain.get_tile_at_grid(g5)
						if alts.size() < 2 and g5 != ground2 and g5 != walk and t5 != null and layout.kind_at(g5) == LAYOUT.K_NONE and bool(t5.walkable) and int(t5.height_level) == 0 and not TILE.is_explicit_ramp(t5) and String(t5.object_type_id).is_empty() and link.connected(g5, gc) == 1:
							alts.append(g5)
					if alts.size() < 2:
						continue
					return {"massif": mi, "center": center, "edge": c, "edge_free": edge_free, "ground": gc, "ground2": ground2, "ground_walk": walk, "alts": alts}
	return {}


func _finish() -> void:
	print("CONNECTIVITY_COLD_TICK passed=%d failed=%d" % [_passed, _failed])
	quit(1 if _failed else 0)

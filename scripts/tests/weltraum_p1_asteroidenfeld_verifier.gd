extends SceneTree
## Weltraum P1: Asteroidenfeld mit Kollision. Feldsamen, Ort, Aufprall, Totalverlust, Streufeld, Radardeckung, Kursvorschau.
const ROOT = preload("res://scripts/core/simulation_root.gd")
const FLEET = preload("res://scripts/core/singleplayer_fleet_travel_state.gd")
const FLIGHT = preload("res://scripts/core/space_flight_state.gd")
const GRID = preload("res://scripts/core/strategic_hex_grid.gd")
const CATALOG = preload("res://scripts/mission/space_component_catalog.gd")
const V4 = preload("res://scripts/mission/blankenstein_system_v4_catalog.gd")
const ORBIT_LAYOUT = preload("res://scripts/mission/orbit_approach_layout.gd")
const DISPLAY = preload("res://scripts/mission/campaign_display_catalog.gd")
const AREA := "orbit_approach:truemmerguertel"
const DT := 1.0 / 60.0
const HULL := 240.0
var FIELD: GDScript = null
var _passed := 0
var _failed := 0

func check(condition: bool, label: String) -> void:
	if condition:
		_passed += 1; print("PASS: " + label)
	else:
		_failed += 1; print("FAIL: " + label)

func _initialize() -> void:
	if ResourceLoader.exists("res://scripts/mission/asteroid_field_layout.gd"): FIELD = load("res://scripts/mission/asteroid_field_layout.gd")
	check(FIELD != null, "Feld-Layout vorhanden")
	_check_location()
	if FIELD != null:
		_check_seed()
		_check_flight()
		_check_radar()
		_check_course_preview()
	print("=== RESULTS: %d passed, %d failed ===" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)

func _check_location() -> void:
	var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/singleplayer/star_system_v4.json"))
	check(raw is Dictionary and raw.orbits.has("truemmerguertel_orbit") and raw.bodies.has("truemmerguertel"), "Trümmergürtel als Orbit im V4-System")
	if raw is Dictionary:
		check(V4.validate(raw).get("ok", false), "V4-System bleibt gültig")
		check(String(raw.bodies.get("truemmerguertel", {}).get("name", "")) == "Trümmergürtel", "Anzeigename Trümmergürtel")
	check(GRID.orbits_for_version(4).get("truemmerguertel_orbit") == "truemmerguertel", "Orbitliste V4 kennt den Trümmergürtel")
	check(ORBIT_LAYOUT.build_cached("truemmerguertel").get("body_map_id") == AREA, "lokaler Orbitbereich orbit_approach:truemmerguertel")
	var fleet := FLEET.new()
	var configured: Dictionary = fleet.configure(4)
	fleet.register_craft("ship")
	var travel: Dictionary = fleet.get_craft_snapshot("ship")
	check(configured.get("ok", false) and Dictionary(travel.get("orbits", {})).has("truemmerguertel_orbit"), "V4-Reiseowner bietet den Trümmergürtel als Quantum-Ziel")
	check(String(Dictionary(travel.get("bodies", {})).get("truemmerguertel", {}).get("surface_location_id", "x")) == "", "Trümmergürtel hat keinen Bodenort (freier Orbitbesuch)")

func _check_seed() -> void:
	var definition: Dictionary = FIELD.definition_for_area(AREA)
	check(not definition.is_empty(), "Felddaten für den Trümmergürtel")
	var a: Dictionary = FIELD.build(definition)
	var b: Dictionary = FIELD.build(definition)
	check(a.ok and a.rocks.size() > 300 and a.blocked.size() > a.rocks.size(), "Feld hat Brocken (%d) und Brockenzellen (%d)" % [a.get("rocks", []).size(), a.get("blocked", {}).size()])
	check(a.blocked == b.blocked and var_to_str(a.rocks) == var_to_str(b.rocks), "gleicher Samen = gleiches Feld")
	var other := definition.duplicate(true); other.seed = int(definition.seed) + 1
	check(FIELD.build(other).blocked != a.blocked, "anderer Samen = anderes Feld")
	var sizes := {}
	for rock: Dictionary in a.rocks: sizes[rock.size] = true
	check(sizes.has("klein") and sizes.has("mittel") and sizes.has("gross"), "drei Brockengrößen")
	check(not a.scatter.is_empty(), "Streufeldzellen vorhanden")
	var overlap := false
	for cell in a.scatter: if a.blocked.has(cell): overlap = true
	check(not overlap, "Streufeld sperrt nichts (keine Brockenzelle im Streufeld)")
	var anchor := GRID.HEX.axial_to_plane(Vector2(GRID.from_offset(Vector2i(definition.station_anchor_offset[0], definition.station_anchor_offset[1]))))
	var anchor_free := true
	var band_free := true
	for cell: Vector2i in a.blocked:
		if GRID.HEX.axial_to_plane(Vector2(cell)).distance_to(anchor) < float(definition.station_clearance_hex): anchor_free = false
		var row := GRID.to_offset(cell).y
		if row < 12 or row >= ORBIT_LAYOUT.ENTRY_BAND.position.y: band_free = false
	check(anchor_free, "Freiraum um den Stationsanker")
	check(band_free, "Planetenbogen und Eintrittsband frei")
	var lane_start := GRID.HEX.axial_to_plane(Vector2(GRID.from_offset(Vector2i(190, 150))))
	var lane_end := GRID.HEX.axial_to_plane(Vector2(GRID.from_offset(Vector2i(256, 136))))
	check(not FIELD.first_rock_on_line(a, lane_start, lane_end, 1).hit, "Gasse zur Station ist frei")
	check(FIELD.build_cached_for_area("orbit_approach:planet").get("empty", false), "Planetenorbit (Notruf) hat kein Feld")
	check(FIELD.build_cached_for_area(AREA) == FIELD.build_cached_for_area(AREA), "Feld gecacht")
	var tiny := definition.duplicate(true); tiny.max_rocks = 50
	check(FIELD.build(tiny).rocks.size() == 50, "max_rocks begrenzt die Brockenzahl")

## Freie Startzelle links neben einer Brockenzelle; Weg dorthin ohne andere Brocken.
func _approach(field: Dictionary, distance: int) -> Dictionary:
	var cells: Array = field.blocked.keys()
	cells.sort_custom(func(x: Vector2i, y: Vector2i) -> bool: return x.y < y.y or (x.y == y.y and x.x < y.x))
	for cell: Vector2i in cells:
		var ok := true
		for step in range(1, distance + 3):
			var probe: Vector2i = cell - Vector2i(step, 0)
			for n in [probe, probe + Vector2i(0, -1), probe + Vector2i(0, 1), probe + Vector2i(1, -1), probe + Vector2i(-1, 1)]:
				if field.blocked.has(n) or field.scatter.has(n): ok = false
		if ok and not field.blocked.has(cell - Vector2i(1, 0)): return {"rock":cell, "start":cell - Vector2i(distance, 0)}
	return {}

func _make_sim() -> Dictionary:
	var sim := ROOT.new(); root.add_child(sim)
	var fleet := FLEET.new(); fleet.configure(); fleet.register_craft("ship")
	sim.configure_singleplayer_owners(null, null, null, fleet)
	return {"sim":sim, "fleet":fleet, "combat":sim.get("_space_combat_state")}

func _admit(combat: RefCounted, id: String, flight: RefCounted, cell: Vector2i, faction: String, domain: String, velocity := Vector2.ZERO) -> bool:
	var proposal := {"expected_revision":flight.get_snapshot().revision, "coordinate_frame":"local", "space_area_id":AREA, "position_plane":GRID.HEX.axial_to_plane(Vector2(cell)), "velocity_plane":velocity, "heading_rad":velocity.angle() if velocity != Vector2.ZERO else 0.0, "motion_mode":"tactical", "assist_mode":"decoupled", "mass":10.0}
	var movement: Dictionary = flight.validate_area_transition(proposal, 1)
	var admission: Dictionary = combat.validate_new_local_admission({"craft_id":id, "faction_id":faction, "control_domain":domain, "footprint_hexes":[Vector2i.ZERO]}, flight, proposal, 1)
	if not movement.get("ok", false) or not admission.get("ok", false): return false
	flight._publish_area_transition(movement); combat._publish_new_local_admission(admission)
	return true

func _fixture(env: Dictionary, id: String, cell: Vector2i, velocity: Vector2) -> RefCounted:
	var flight := FLIGHT.new(); flight.configure(id, {"position_plane":Vector2.ZERO, "mass":10.0})
	if not _admit(env.combat, id, flight, cell, "blue_" + id, "player", velocity): return null
	env.combat.bind_ship_systems(id, CATALOG.effective_stats("cutlass", CATALOG.default_loadout("cutlass")), HULL)
	# Ohne Schub weiterfliegen (entkoppelt): die Geschwindigkeit bleibt, wie sie gesetzt ist.
	env.combat.set_flight_control(id, {"intent":{"forward":0.0, "lateral":0.0, "turn":0.0, "assist_mode":"decoupled"}, "hull":{"main_thrust":10.0, "reverse_thrust":10.0, "side_thrust":10.0, "turn_acceleration":10.0}, "power":{"thrust_fraction":1.0}})
	return flight

func _hull(env: Dictionary, id: String) -> float:
	return float(env.combat.get_ship_systems(id).state.hull)

func _run(env: Dictionary, seconds: float, start_tick: int) -> int:
	var tick := start_tick
	for i in int(seconds / DT):
		tick += 1
		env.sim._advance_space_flights(DT, tick)
	return tick

func _check_flight() -> void:
	var field: Dictionary = FIELD.build_cached_for_area(AREA)
	var spot := _approach(field, 6)
	check(not spot.is_empty(), "Anflugstelle neben einem Brocken gefunden")
	if spot.is_empty(): return
	var env := _make_sim()
	var direction := (GRID.HEX.axial_to_plane(Vector2(spot.rock)) - GRID.HEX.axial_to_plane(Vector2(spot.start))).normalized()
	# Langsam (Schleichfahrt) gegen den Brocken.
	var slow: RefCounted = _fixture(env, "space_fixture_slow", spot.start, direction * 0.8)
	check(slow != null, "langsames Schiff im Feld zugelassen")
	if slow == null: env.sim.free(); return
	var tick := _run(env, 10.0, 1)
	var pose: Dictionary = slow.get_snapshot()
	var hull := _hull(env, "space_fixture_slow")
	var inside: bool = field.blocked.has(GRID.HEX.round_axial(GRID.HEX.plane_to_axial(pose.position_plane)))
	check(not inside, "Schiff steckt nach dem Aufprall nicht im Brocken")
	check(hull < HULL and hull > HULL * 0.9, "Schleichfahrt-Aufprall kostet wenig Rumpf (%.1f)" % hull)
	check(Vector2(pose.velocity_plane).length() < 0.001, "nach dem Aufprall Stillstand")
	check(String(env.combat.get_flight_status("space_fixture_slow").get("reason", "")) == "asteroid_collision", "Flugstatus meldet asteroid_collision")
	check(not env.combat.get_flight_controls().has("space_fixture_slow"), "Kurs nach Aufprall gelöscht")
	var goal_hull := {"main_thrust":10.0, "reverse_thrust":10.0, "side_thrust":10.0, "turn_acceleration":10.0}
	# Nach 10 s ist die Sperre (2,5 s) laengst vorbei; ein zweiter Aufprall prueft die Sperre direkt.
	env.combat.clear_flight_control("space_fixture_slow")
	var again: Dictionary = env.sim.set_space_fixture_goal("space_fixture_slow", {"target_plane":GRID.HEX.axial_to_plane(Vector2(spot.start))}, goal_hull, {"thrust_fraction":1.0}, {"runtime_authorized":true})
	check(again.get("ok", false), "nach der Sperre wieder steuerbar")
	env.sim.free()
	# Sperre direkt nach dem Aufprall
	env = _make_sim()
	var probe: RefCounted = _fixture(env, "space_fixture_probe", spot.start, direction * 0.8)
	tick = 1
	var recovering := false
	for i in 900:
		tick += 1
		env.sim._advance_space_flights(DT, tick)
		if env.sim.get_space_collision_recovery("space_fixture_probe") > 0.0: recovering = true; break
	check(recovering, "Aufprall startet kurze Sperre")
	var blocked_goal: Dictionary = env.sim.set_space_fixture_goal("space_fixture_probe", {"target_plane":GRID.HEX.axial_to_plane(Vector2(spot.start))}, goal_hull, {"thrust_fraction":1.0}, {"runtime_authorized":true})
	check(blocked_goal.get("reason", "") == "collision_recovering", "während der Sperre kein neuer Kurs")
	env.sim.free()
	# Volle Fahrt: Totalverlust (Datenwert full_speed_destroys).
	env = _make_sim()
	var fast: RefCounted = _fixture(env, "space_fixture_fast", spot.start, direction * 4.0)
	_run(env, 4.0, 1)
	check(_hull(env, "space_fixture_fast") == 0.0, "Aufprall mit voller Fahrt zerstört das Schiff")
	check(String(env.combat.get_flight_status("space_fixture_fast").get("reason", "")) in ["asteroid_collision", "ship_destroyed"], "Status nach Totalverlust")
	var dead_goal: Dictionary = env.sim.set_space_fixture_goal("space_fixture_fast", {"target_plane":GRID.HEX.axial_to_plane(Vector2(spot.start))}, goal_hull, {"thrust_fraction":1.0}, {"runtime_authorized":true})
	check(dead_goal.get("reason", "") == "ship_destroyed", "zerstörtes Schiff nimmt keinen Kurs an")
	env.sim.free()
	# Streufeld: schneller als Schleichfahrt kostet Rumpf je Sekunde, langsam nicht.
	var scatter_cells: Array = field.scatter.keys()
	scatter_cells.sort_custom(func(x: Vector2i, y: Vector2i) -> bool: return x.y < y.y or (x.y == y.y and x.x < y.x))
	var zone: Dictionary = field.scatter_zones[0]
	var center: Vector2i = GRID.from_offset(zone.offset)
	env = _make_sim()
	var quick: RefCounted = _fixture(env, "space_fixture_quick", center - Vector2i(3, 0), Vector2(2.0, 0.0))
	var crawl: RefCounted = _fixture(env, "space_fixture_crawl", center + Vector2i(0, 4), Vector2(0.5, 0.0))
	check(quick != null and crawl != null, "zwei Schiffe im Streufeld")
	if quick != null and crawl != null:
		_run(env, 2.0, 1)
		var quick_loss := HULL - _hull(env, "space_fixture_quick")
		var expected := float(field.scatter_rules.damage_fraction_per_second) * HULL * 2.0
		check(quick_loss > expected * 0.7 and quick_loss < expected * 1.3, "Streufeld: %.2f Rumpf in 2 s bei 2 Feldern/s (erwartet ~%.2f)" % [quick_loss, expected])
		check(_hull(env, "space_fixture_crawl") == HULL, "Streufeld bei Schleichfahrt kostet nichts")
	env.sim.free()

func _check_radar() -> void:
	var field: Dictionary = FIELD.build_cached_for_area(AREA)
	var big: Vector2i = Vector2i(-1, -1)
	var rocks: Array = field.rocks
	for rock: Dictionary in rocks:
		if rock.size != "gross": continue
		var free := true
		for step in [5, 6]:
			for c in [rock.cell - Vector2i(step, 0), rock.cell + Vector2i(step, 0)]:
				if field.blocked.has(c) or field.scatter.has(c): free = false
		if free: big = rock.cell; break
	check(big != Vector2i(-1, -1), "großer Brocken für den Sichttest")
	if big == Vector2i(-1, -1): return
	var env := _make_sim()
	var wings: RefCounted = env.sim.get("_space_wing_state")
	wings.ensure_flying_wings("singleplayer", ["ship"], ["ship"], {"ship":"pilot"})
	var own: RefCounted = env.fleet.get_flight_state("ship")
	check(_admit(env.combat, "ship", own, big - Vector2i(5, 0), "blue", "player"), "eigenes Schiff vor dem Brocken")
	var hidden := FLIGHT.new(); hidden.configure("hidden", {"position_plane":Vector2.ZERO})
	check(_admit(env.combat, "hidden", hidden, big + Vector2i(5, 0), "red", "enemy"), "Gegner hinter dem Brocken")
	var contacts: Dictionary = env.sim.get_space_radar_contacts("ship")
	check(contacts.get("ok", false) and not Array(contacts.contacts).has("hidden"), "Gegner hinter Brocken ist kein Radarkontakt")
	env.sim.free()
	var anchor_offset: Array = FIELD.definition_for_area(AREA).station_anchor_offset
	var anchor := GRID.from_offset(Vector2i(anchor_offset[0], anchor_offset[1]))
	env = _make_sim()
	wings = env.sim.get("_space_wing_state")
	wings.ensure_flying_wings("singleplayer", ["ship"], ["ship"], {"ship":"pilot"})
	own = env.fleet.get_flight_state("ship")
	_admit(env.combat, "ship", own, anchor - Vector2i(4, 0), "blue", "player")
	var open := FLIGHT.new(); open.configure("open", {"position_plane":Vector2.ZERO})
	_admit(env.combat, "open", open, anchor + Vector2i(4, 0), "red", "enemy")
	contacts = env.sim.get_space_radar_contacts("ship")
	check(contacts.get("ok", false) and Array(contacts.contacts).has("open"), "freie Sicht: Gegner ist Radarkontakt")
	env.sim.free()

func _check_course_preview() -> void:
	var field: Dictionary = FIELD.build_cached_for_area(AREA)
	var spot := _approach(field, 6)
	if spot.is_empty(): return
	var canvas_script: GDScript = load("res://scripts/ui/orbit_area_canvas.gd")
	var canvas: Control = canvas_script.new()
	root.add_child(canvas)
	canvas.size = Vector2(1280, 720)
	var start_plane := GRID.HEX.axial_to_plane(Vector2(spot.start))
	var actor := {"craft_id":"s", "model_id":"", "flight":{"craft_id":"s", "coordinate_frame":"local", "space_area_id":AREA, "motion_mode":"tactical", "position_plane":start_plane, "heading_rad":0.0, "velocity_plane":Vector2.ZERO}}
	canvas.set_projection({"ok":true, "space_area_id":AREA, "actors":[actor], "dock_targets":[]}, "s")
	canvas.zoom_at(canvas.plane_to_screen(start_plane), 12.0)
	check(canvas.has_method("get_orbit_caption") and canvas.get_orbit_caption() == "Trümmergürtel Orbit", "Überschrift ohne Ortsdaten zeigt den Anzeigenamen: " + str(canvas.call("get_orbit_caption") if canvas.has_method("get_orbit_caption") else ""))
	var v4: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/singleplayer/star_system_v4.json"))
	var shown := DISPLAY.body_name("truemmerguertel", Dictionary(v4.bodies.get("truemmerguertel", {})))
	canvas.set_projection({"ok":true, "space_area_id":AREA, "actors":[actor], "dock_targets":[]}, "s", {"name":shown})
	check(shown == "Trümmergürtel" and canvas.call("get_orbit_caption") == "Trümmergürtel Orbit", "Überschrift im Sternkartenpfad (Anzeigename aus V4): " + shown)
	canvas.set_projection({"ok":true, "space_area_id":AREA, "actors":[actor], "dock_targets":[]}, "s")
	check(canvas.has_method("get_course_collision"), "Orbitkarte kennt Kurswarnung")
	if canvas.has_method("get_course_collision"):
		var behind: Vector2i = spot.rock + Vector2i(4, 0)
		while field.blocked.has(behind): behind += Vector2i(1, 0)
		check(canvas.request_move_at(canvas.hex_to_screen(behind)) and canvas.get_course_collision(), "Kurs durch Brocken: Kollision!")
		var back: Vector2i = spot.start - Vector2i(2, 0)
		check(canvas.request_move_at(canvas.hex_to_screen(back)) and not canvas.get_course_collision(), "freier Kurs: keine Warnung")
		check(not canvas.request_move_at(canvas.hex_to_screen(spot.rock)), "Ziel im Brocken wird abgelehnt")
		var stats: Dictionary = canvas.get_asteroid_draw_stats()
		check(int(stats.get("total", 0)) == field.rocks.size() and int(stats.get("visible", -1)) < field.rocks.size(), "nur sichtbarer Ausschnitt (%d von %d)" % [int(stats.get("visible", -1)), field.rocks.size()])
		var rebuilds := int(stats.get("rebuilds", 0))
		canvas.get_asteroid_draw_stats(); canvas.get_asteroid_draw_stats()
		check(int(canvas.get_asteroid_draw_stats().rebuilds) == rebuilds, "Sichtliste ohne Kamerawechsel nicht neu gebaut")
		canvas.pan_by(Vector2(5, 0))
		check(int(canvas.get_asteroid_draw_stats().rebuilds) == rebuilds + 1, "Kamerawechsel baut Sichtliste einmal neu")
		for hull in [240.0, 200.0]:
			var with_hull := actor.duplicate(true); with_hull["systems"] = {"hull":hull, "hull_capacity":240.0}
			canvas.set_projection({"ok":true, "space_area_id":AREA, "actors":[with_hull], "dock_targets":[]}, "s")
		check(canvas.get_hull_notice("s").begins_with("Aufprall!"), "Aufprall wird angezeigt: " + canvas.get_hull_notice("s"))
		var dead := actor.duplicate(true); dead["systems"] = {"hull":0.0, "hull_capacity":240.0}
		canvas.set_projection({"ok":true, "space_area_id":AREA, "actors":[dead], "dock_targets":[]}, "s")
		check(canvas.get_hull_notice("s") == "Schiff zerstört", "Totalverlust wird angezeigt")
	canvas.free()

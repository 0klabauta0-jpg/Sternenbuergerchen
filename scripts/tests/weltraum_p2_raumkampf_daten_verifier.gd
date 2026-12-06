extends SceneTree
## Weltraum P2: Raumbegegnung aus Stufendaten, Piratenverband, Gegner-KI um Brocken, Deckung gegen Feindfeuer,
## Mission 5 (buccaneer_rescue) unveraendert, Piratenlackierung und Begegnungsfenster mit Liste.
const ROOT = preload("res://scripts/core/simulation_root.gd")
const FLEET = preload("res://scripts/core/singleplayer_fleet_travel_state.gd")
const FLIGHT = preload("res://scripts/core/space_flight_state.gd")
const GRID = preload("res://scripts/core/strategic_hex_grid.gd")
const CATALOG = preload("res://scripts/mission/space_component_catalog.gd")
const ORBIT_LAYOUT = preload("res://scripts/mission/orbit_approach_layout.gd")
const ENCOUNTER = preload("res://scripts/core/campaign_space_encounter.gd")
const AREA_FIELD := "orbit_approach:truemmerguertel"
const AREA_PLANET := "orbit_approach:planet"
const DT := 1.0 / 60.0
var TIERS: GDScript = null
var LIVERY: GDScript = null
var AI: GDScript = null
var FIELD: GDScript = null
var _passed := 0
var _failed := 0

class PilotStub extends Node:
	func is_pilot_aboard(_craft_id: String) -> bool: return true

class RuntimeStub extends Node:
	var snapshot: Dictionary = {}
	func get_space_encounter_snapshot() -> Dictionary: return snapshot.duplicate(true)
	func request_operation(_operation: String, _payload: Dictionary) -> Dictionary: return {"ok":true}

func check(condition: bool, label: String) -> void:
	if condition:
		_passed += 1; print("PASS: " + label)
	else:
		_failed += 1; print("FAIL: " + label)

func _initialize() -> void:
	for pair in [["TIERS", "res://scripts/mission/space_tier_catalog.gd"], ["LIVERY", "res://scripts/mission/ship_livery_catalog.gd"], ["AI", "res://scripts/tactical/space_encounter_ai_resolver.gd"], ["FIELD", "res://scripts/mission/asteroid_field_layout.gd"]]:
		if ResourceLoader.exists(pair[1]): set(pair[0], load(pair[1]))
	check(TIERS != null, "Stufenkatalog vorhanden")
	check(LIVERY != null, "Lackierungskatalog vorhanden")
	check(AI != null, "Gegner-KI-Resolver vorhanden")
	if TIERS != null: _check_data()
	_check_owner_legacy()
	if TIERS != null and AI != null:
		_check_notruf_admission()
		for tier in ["leicht", "mittel", "schwer"]: _check_tier_admission(tier)
		_check_ai_rocks()
		_check_scatter_rule()
		_check_cover()
	if LIVERY != null: _check_livery()
	_check_presenter()
	print("=== RESULTS: %d passed, %d failed ===" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)

# --- Daten -----------------------------------------------------------------------------------------------------------
func _check_data() -> void:
	var ids: Array = TIERS.tier_ids()
	check(ids.has("notruf") and ids.has("leicht") and ids.has("mittel") and ids.has("schwer"), "Stufen notruf/leicht/mittel/schwer geladen")
	var counts := {"leicht":1, "mittel":3, "schwer":6}
	for tier in counts:
		var hostile := 0
		for contact: Dictionary in TIERS.tier(tier).get("contacts", []):
			if contact.role == "hostile": hostile += 1
		check(hostile == counts[tier], "Stufe %s: %d Feinde aus den Daten (%d)" % [tier, counts[tier], hostile])
	var mittel: Array = TIERS.tier("mittel").contacts
	check(mittel.size() == 3 and mittel[0].id == "hostile_buccaneer" and mittel[1].id == "hostile_buccaneer_2" and mittel[2].id == "hostile_cutlass", "Kennungen der Stufe mittel fest und lesbar")
	check(String(mittel[1].display_name) == "Sturmvogel 2" and String(mittel[2].display_name) == "Pallasch", "Anzeigenamen Sturmvogel/Pallasch")
	var notruf: Dictionary = TIERS.tier("notruf")
	check(notruf.contacts.size() == 2 and notruf.contacts[0].id == "hostile_cutlass" and notruf.contacts[1].id == "neutral_buccaneer", "Mission 5 behaelt hostile_cutlass und neutral_buccaneer")
	var all_pirates := true
	for tier in ["notruf", "leicht", "mittel", "schwer"]:
		for contact: Dictionary in TIERS.tier(tier).contacts:
			if contact.role == "hostile" and contact.faction != "pirates": all_pirates = false
	check(all_pirates, "alle feindlichen Flieger gehoeren der Fraktion pirates")
	var job := _job("buccaneer_rescue")
	check(Array(notruf.steps) == Array(job.get("required_step_ids", [])), "Stufe notruf: Schritte wie jobs.json")
	check(Dictionary(notruf.reward) == Dictionary(job.get("reward", {})), "Stufe notruf: Belohnung wie jobs.json (300 Credits)")
	var schwer: Dictionary = TIERS.tier("schwer")
	check(int(schwer.reward.credits) == 800 and Dictionary(schwer.empfohlen).get("schiffe") == 2 and int(Dictionary(schwer.besatzung).anzahl) == 8, "Stufe schwer: reward, empfohlen und besatzung aus den Daten")
	var base: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/space/space_tiers.json"))
	var broken: Array = [["unknown_type", func(d): d.space_tiers.leicht.flieger = [{"typ":"zeppelin", "anzahl":1}]],
		["zero", func(d): d.space_tiers.leicht.flieger = [{"typ":"buccaneer", "anzahl":0}]],
		["seven", func(d): d.space_tiers.schwer.flieger = [{"typ":"buccaneer", "anzahl":7}]],
		["stufe", func(d): d.space_tiers.mittel.stufe = "schwer"],
		["reward", func(d): d.space_tiers.leicht.reward = {"credits":-5}]]
	for case in broken:
		var copy: Dictionary = base.duplicate(true)
		case[1].call(copy)
		check(not TIERS.parse(copy).get("ok", true), "kaputte Stufendaten abgelehnt (%s)" % case[0])

func _job(job_id: String) -> Dictionary:
	var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/singleplayer/jobs.json"))
	var jobs: Variant = raw.get("jobs", raw) if raw is Dictionary else raw
	for job in (jobs if jobs is Array else Dictionary(jobs).values()):
		if job is Dictionary and String(job.get("id", "")) == job_id: return job
	return {}

# --- Mission 5 ohne Kampfbesitzer: gleiche Zahlen wie vorher -----------------------------------------------------------
func _check_owner_legacy() -> void:
	var owner = ENCOUNTER.new()
	check(owner.call("start_encounter", "dropship_1").get("ok", false), "Mission 5 startet ohne Stufenangabe (notruf)")
	var snap: Dictionary = owner.get_snapshot()
	check(snap.get("cutlass_hull") == 180.0 and snap.get("buccaneer_hull") == 150.0 and snap.get("player_hull") == 240.0 and snap.get("enemy") == "Pallasch" and snap.get("neutral") == "Sturmvogel", "Altwerte 180/150/240 und Namen bleiben")
	check(Array(snap.get("contacts", [])).size() == 2, "Snapshot enthaelt die Kontaktliste")
	owner.apply_command({"contract_category":"campaign_space", "operation":"engage", "payload":{}})
	for i in range(4): owner.apply_command({"contract_category":"campaign_space", "operation":"advance", "payload":{"delta_seconds":1}}, {"runtime_authorized":true})
	snap = owner.get_snapshot()
	check(is_equal_approx(float(snap.cutlass_hull), 76.0) and is_equal_approx(float(snap.buccaneer_hull), 138.0) and is_equal_approx(float(snap.player_hull), 212.0), "nach 4 s Gefecht exakt 76/138/212 wie vorher")
	for i in range(4): owner.apply_command({"contract_category":"campaign_space", "operation":"advance", "payload":{"delta_seconds":1}}, {"runtime_authorized":true})
	owner.apply_command({"contract_category":"campaign_space", "operation":"rescue", "payload":{}})
	var result: Dictionary = owner.get_completed_result()
	check(result.get("result") == "victory" and result.get("scenario_id") == "buccaneer_rescue" and Array(result.mission_scenario_runtime_gates.completed_step_ids) == ["enemy_cutlass_destroyed", "rescue_buccaneer"], "Mission-5-Ergebnis: Sieg, gleiche Schritte, gleiches Szenario")
	var tier_owner = ENCOUNTER.new()
	check(not tier_owner.call("start_encounter", "x", false, {"tier_id":"gibtsnicht"}).get("ok", true), "unbekannte Stufe abgelehnt")
	check(tier_owner.call("start_encounter", "x", false, {"tier_id":"schwer"}).get("ok", false) and Array(tier_owner.get_snapshot().contacts).size() == 6 and float(tier_owner.get_snapshot().buccaneer_hull) == 0.0, "Stufe schwer im Owner: sechs Kontakte, kein Neutraler")
	tier_owner.apply_command({"contract_category":"campaign_space", "operation":"engage", "payload":{"target_id":"hostile_buccaneer_3"}})
	check(tier_owner.get_snapshot().target_id == "hostile_buccaneer_3", "Ziel per Kennung waehlbar")
	check(not tier_owner.apply_command({"contract_category":"campaign_space", "operation":"engage", "payload":{"target_id":"neutral_buccaneer"}}).get("ok", true), "kein unbekanntes/neutrales Ziel")

# --- Umgebung ------------------------------------------------------------------------------------------------------------
func _env(area: String, tier: String, player_cell: Vector2i, heading := 0.0, player_hull := 240.0) -> Dictionary:
	var sim := ROOT.new(); root.add_child(sim)
	var fleet := FLEET.new(); fleet.configure(4); fleet.register_craft("ship")
	sim.configure_singleplayer_owners(null, null, null, fleet)
	var pilots := PilotStub.new(); sim.add_child(pilots); sim.set("_base_personnel_owner", pilots)
	var encounter = ENCOUNTER.new(); sim.configure_space_encounter(encounter)
	var combat: RefCounted = sim.get("_space_combat_state")
	var flight: RefCounted = fleet.get_flight_state("ship")
	flight.configure("ship", {"position_plane":Vector2.ZERO, "mass":10.0})
	var proposal := {"expected_revision":flight.get_snapshot().revision, "coordinate_frame":"local", "space_area_id":area, "position_plane":GRID.HEX.axial_to_plane(Vector2(player_cell)), "heading_rad":heading, "motion_mode":"tactical", "assist_mode":"decoupled", "mass":10.0}
	var movement: Dictionary = flight.validate_area_transition(proposal, 1)
	var admission: Dictionary = combat.validate_new_local_admission({"craft_id":"ship", "faction_id":"player", "control_domain":"player", "footprint_hexes":[Vector2i.ZERO]}, flight, proposal, 1)
	var ok: bool = movement.get("ok", false) and admission.get("ok", false)
	if ok:
		flight._publish_area_transition(movement); combat._publish_new_local_admission(admission)
		combat.bind_ship_systems("ship", CATALOG.effective_stats("cutlass", CATALOG.default_loadout("cutlass")), player_hull)
		sim.get("_space_wing_state").ensure_flying_wings("singleplayer", ["ship"], ["ship"], {"ship":"pilot"})
	sim.tick_counter = 2
	var started: Dictionary = encounter.call("start_encounter", "ship", true, {"tier_id":tier}) if ok else {}
	return {"sim":sim, "fleet":fleet, "combat":combat, "encounter":encounter, "wings":sim.get("_space_wing_state"), "ok":ok and started.get("ok", false)}

func _cell(combat: RefCounted, id: String) -> Vector2i:
	return GRID.HEX.round_axial(GRID.HEX.plane_to_axial(combat.get_actor(id).get_snapshot().position_plane))

## Bisherige Platzierung (vor P2) als Bezug: Ring 3–8, sortiert nach Blickrichtung; Pallasch Zelle 0, Sturmvogel Zelle 1.
func _legacy_cells(center: Vector2i, heading: float, area: String) -> Array:
	var layout: Dictionary = ORBIT_LAYOUT.build_cached(area.trim_prefix("orbit_approach:"))
	var pose := {"coordinate_frame":"local", "space_area_id":area}
	var candidates: Array[Vector2i] = []
	for ring in range(3, 9):
		for q in range(-ring, ring + 1):
			for r in range(-ring, ring + 1):
				var cell := center + Vector2i(q, r)
				if GRID.HEX.distance(center, cell) != ring or not load("res://scripts/core/space_area_grid.gd").contains(cell, pose) or layout.body_cells.has(GRID.to_offset(cell)): continue
				candidates.append(cell)
	var origin := GRID.HEX.axial_to_plane(Vector2(center))
	var forward := Vector2.from_angle(heading)
	candidates.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return (GRID.HEX.axial_to_plane(Vector2(a)) - origin).normalized().dot(forward) > (GRID.HEX.axial_to_plane(Vector2(b)) - origin).normalized().dot(forward))
	return [candidates[0], candidates[1]]

func _check_notruf_admission() -> void:
	var center := GRID.from_offset(Vector2i(256, 150))
	var env := _env(AREA_PLANET, "notruf", center, 0.4)
	check(env.ok, "Mission-5-Umgebung im Planetenorbit")
	if not env.ok: env.sim.free(); return
	var admitted: Dictionary = env.sim.admit_campaign_space_contacts("ship", {"runtime_authorized":true})
	check(admitted.get("ok", false) and admitted.get("hostile") == "hostile_cutlass" and admitted.get("neutral") == "neutral_buccaneer", "Mission 5: Kontakte hostile_cutlass/neutral_buccaneer zugelassen")
	if not admitted.get("ok", false): env.sim.free(); return
	var legacy := _legacy_cells(center, 0.4, AREA_PLANET)
	check(_cell(env.combat, "hostile_cutlass") == legacy[0] and _cell(env.combat, "neutral_buccaneer") == legacy[1], "Mission 5: gleiche Startzellen wie vorher")
	check(env.combat.get_metadata("hostile_cutlass").get("faction_id") == "pirates" and env.combat.get_metadata("neutral_buccaneer").get("faction_id") == "neutral", "Mission 5: Pallasch ist Pirat, Sturmvogel neutral")
	check(not String(env.wings.get_craft_wing("hostile_cutlass", "pirates")).is_empty() and String(env.wings.get_craft_wing("neutral_buccaneer", "pirates")).is_empty(), "Mission 5: Pallasch im Piratenverband, Sturmvogel nicht")
	check(env.encounter.get_snapshot().get("ai") == "statisch" and env.encounter.get_snapshot().phase == "combat", "Mission 5: statische Gegner wie bisher, Gefecht gebunden")
	var before: Vector2 = env.combat.get_actor("hostile_cutlass").get_snapshot().position_plane
	var hull_before := float(env.combat.get_ship_systems("ship").state.hull)
	_run(env, 120)
	check(env.combat.get_actor("hostile_cutlass").get_snapshot().position_plane == before and float(env.combat.get_ship_systems("ship").state.hull) == hull_before, "Mission 5: vor dem Angriffsbefehl kein Flug und kein Feindfeuer (wie bisher)")
	var checkpoint: Dictionary = env.wings.export_checkpoint_state()
	check(not var_to_str(checkpoint).contains("pirates"), "Piratenverband kommt nicht in den Spielstand")
	env.sim.free()

func _field_player_cell() -> Vector2i:
	# Gasse zur Station (P1: frei von Brocken), Spieler mitten im Feld.
	return GRID.from_offset(Vector2i(190, 150))

func _check_tier_admission(tier: String) -> void:
	var env := _env(AREA_FIELD, tier, _field_player_cell())
	check(env.ok, "Testbegegnung %s im Trümmergürtel" % tier)
	if not env.ok: env.sim.free(); return
	var admitted: Dictionary = env.sim.admit_campaign_space_contacts("ship", {"runtime_authorized":true})
	var expected: int = {"leicht":1, "mittel":3, "schwer":6}[tier]
	check(admitted.get("ok", false) and Array(admitted.get("hostiles", [])).size() == expected, "%s: %d Feindkontakte zugelassen" % [tier, expected])
	if not admitted.get("ok", false): print("  ", admitted); env.sim.free(); return
	var wing_id := String(admitted.wing_id)
	var same := true
	for id in admitted.hostiles:
		if env.wings.get_craft_wing(id, "pirates") != wing_id: same = false
	var wing: Dictionary = env.wings.get_snapshot().wings.get(wing_id, {})
	check(same and Array(wing.get("craft_ids", [])).size() == expected and wing.get("active", false), "%s: alle Feinde in einem Piratenverband" % tier)
	var field: Dictionary = FIELD.build_cached_for_area(AREA_FIELD)
	var free := true
	for id in admitted.hostiles:
		if field.blocked.has(_cell(env.combat, id)): free = false
	check(free, "%s: kein Feind startet im Brocken" % tier)
	_run(env, 30)
	var order: Dictionary = env.wings.get_snapshot().wings.get(wing_id, {}).get("order", {})
	check(String(order.get("verb", "")) in ["attack_target", "move"], "%s: Verbandsbefehl über den Vertrag (%s)" % [tier, order.get("verb", "-")])
	var radar: Dictionary = env.sim.get_space_radar_contacts("ship")
	check(radar.get("ok", false), "%s: Spielerradar liest die Kontakte" % tier)
	env.sim.free()

func _run(env: Dictionary, ticks: int) -> void:
	for i in range(ticks):
		env.sim.tick_counter += 1
		env.sim.advance_campaign_space_fire({"runtime_authorized":true})
		env.sim._advance_space_flights(DT, env.sim.tick_counter)
		env.encounter.apply_command({"contract_category":"campaign_space", "operation":"advance", "payload":{"delta_seconds":DT}}, {"runtime_authorized":true})

# --- Gegner-KI im Feld ---------------------------------------------------------------------------------------------------
func _check_ai_rocks() -> void:
	var env := _env(AREA_FIELD, "schwer", _field_player_cell(), 0.0, 100000.0)
	var admitted: Dictionary = env.sim.admit_campaign_space_contacts("ship", {"runtime_authorized":true}) if env.ok else {}
	check(admitted.get("ok", false), "schwer: Verband für den Flugtest (Spieler mit großem Rumpf, damit das Gefecht 30 s läuft)")
	if not admitted.get("ok", false): env.sim.free(); return
	var ids: Array = admitted.hostiles
	var player_plane: Vector2 = env.combat.get_actor("ship").get_snapshot().position_plane
	var start_plane := {}
	for id in ids: start_plane[id] = env.combat.get_actor(id).get_snapshot().position_plane
	var collisions := 0
	var steered := {}
	var started := Time.get_ticks_msec()
	for step in range(1800):
		_run(env, 1)
		var controls: Dictionary = env.combat.get_flight_controls()
		for id in ids:
			if Dictionary(controls.get(id, {})).get("encounter_hostile_move", false): steered[id] = true
			if String(env.combat.get_flight_status(id).get("reason", "")) == "asteroid_collision" or env.sim.get_space_collision_recovery(id) > 0.0: collisions += 1
	var elapsed := Time.get_ticks_msec() - started
	var hex_length: float = AI.plane_of(Vector2i(1, 0)).length()
	var moved := 0
	var in_range := 0
	for id in ids:
		var plane: Vector2 = env.combat.get_actor(id).get_snapshot().position_plane
		if plane.distance_to(start_plane[id]) > hex_length: moved += 1
		var distance := plane.distance_to(player_plane) / hex_length
		if distance >= 2.0 and distance <= AI.STANDOFF_HEX + 3.0: in_range += 1
	check(env.encounter.get_snapshot().phase == "combat", "schwer: Gefecht läuft nach 30 s noch")
	check(collisions == 0, "schwer: 30 s im Feld ohne einen Brockenaufprall (%d)" % collisions)
	check(steered.size() == ids.size(), "schwer: jeder Pirat bekommt einen eigenen Kurs (%d von 6)" % steered.size())
	check(moved >= 4, "schwer: der Verband fliegt (%d von 6 mehr als ein Feld bewegt)" % moved)
	check(in_range >= 4, "schwer: Verband hält Gefechtsabstand zum Spieler (%d von 6 in 2 bis 9 Feldern)" % in_range)
	var ai: Dictionary = env.sim.get_campaign_hostile_ai_snapshot()
	check(ai.has("last_known"), "KI kennt die letzte Spielerlage")
	print("  Laufzeit 1800 Takte mit 6 Piraten (inkl. vorbestehendem Bewegungsschritt): %d ms" % elapsed)
	env.sim.free()

func _check_scatter_rule() -> void:
	var field: Dictionary = FIELD.build_cached_for_area(AREA_FIELD)
	var zone: Dictionary = field.scatter_zones[0]
	var center: Vector2i = GRID.from_offset(zone.offset)
	var r := int(ceil(float(zone.radius))) + 3
	var start := center - Vector2i(r, 0)
	var goal := center + Vector2i(r, 0)
	var area := {"coordinate_frame":"local", "space_area_id":AREA_FIELD}
	var ctx := {"blocked":field.blocked, "scatter":field.scatter, "body":{}, "area":area, "avoid_scatter":true}
	start = AI.free_cell_near(start, ctx); goal = AI.free_cell_near(goal, ctx)
	var calm: Array[Vector2i] = AI.plan_path(start, goal, ctx, 6000)
	var through := 0
	for cell in calm: if field.scatter.has(cell): through += 1
	ctx.avoid_scatter = false
	var chase: Array[Vector2i] = AI.plan_path(start, goal, ctx, 6000)
	var chase_through := 0
	for cell in chase: if field.scatter.has(cell): chase_through += 1
	check(not calm.is_empty() and calm[-1] == goal, "Kursplanung erreicht das Ziel hinter dem Streufeld")
	check(through < chase_through and chase_through > 0, "ohne Verfolgung weicht der Kurs dem Streufeld aus (%d Felder statt %d)" % [through, chase_through])
	var blocked_hit := false
	for cell in chase: if field.blocked.has(cell): blocked_hit = true
	check(not blocked_hit, "Kurs führt nie durch Brocken")

# --- Deckung gegen Feindfeuer ---------------------------------------------------------------------------------------------
func _check_cover() -> void:
	var field: Dictionary = FIELD.build_cached_for_area(AREA_FIELD)
	var big := Vector2i(-1, -1)
	for rock: Dictionary in field.rocks:
		if rock.size != "gross": continue
		var ok := true
		for step in [4, 5]:
			for c in [rock.cell - Vector2i(step, 0), rock.cell + Vector2i(step, 0)]:
				if field.blocked.has(c) or field.scatter.has(c): ok = false
		if ok: big = rock.cell; break
	check(big != Vector2i(-1, -1), "großer Brocken für den Deckungstest")
	if big == Vector2i(-1, -1): return
	var hidden := _fire_case(big - Vector2i(4, 0), big + Vector2i(4, 0))
	var anchor_offset: Array = FIELD.definition_for_area(AREA_FIELD).station_anchor_offset
	var anchor := GRID.from_offset(Vector2i(anchor_offset[0], anchor_offset[1]))
	var open := _fire_case(anchor - Vector2i(4, 0), anchor + Vector2i(4, 0))
	check(hidden >= 0.0 and is_equal_approx(hidden, 0.0), "Spieler hinter einem Brocken nimmt keinen Feindtreffer (%.1f)" % hidden)
	check(open > 0.0, "ohne Brocken trifft der Pirat (%.1f Schaden)" % open)

## Pirat (Stufe leicht) in fester Lage mit Nase zum Spieler; Rueckgabe: Rumpf- plus Schildverlust des Spielers.
func _fire_case(player_cell: Vector2i, pirate_cell: Vector2i) -> float:
	var env := _env(AREA_FIELD, "leicht", player_cell)
	if not env.ok: env.sim.free(); return -1.0
	var pirate := FLIGHT.new(); pirate.configure("hostile_buccaneer", {"position_plane":Vector2.ZERO, "mass":10.0})
	var target_plane := GRID.HEX.axial_to_plane(Vector2(pirate_cell))
	var heading := (GRID.HEX.axial_to_plane(Vector2(player_cell)) - target_plane).angle()
	var proposal := {"expected_revision":pirate.get_snapshot().revision, "coordinate_frame":"local", "space_area_id":AREA_FIELD, "position_plane":target_plane, "heading_rad":heading, "motion_mode":"tactical", "mass":10.0}
	var movement: Dictionary = pirate.validate_area_transition(proposal, 1)
	var admission: Dictionary = env.combat.validate_new_local_admission({"craft_id":"hostile_buccaneer", "faction_id":"pirates", "control_domain":"enemy", "footprint_hexes":[Vector2i.ZERO]}, pirate, proposal, 1)
	if not movement.get("ok", false) or not admission.get("ok", false): env.sim.free(); return -1.0
	pirate._publish_area_transition(movement); env.combat._publish_new_local_admission(admission)
	env.combat.bind_ship_systems("hostile_buccaneer", CATALOG.effective_stats("buccaneer", CATALOG.default_loadout("buccaneer")), 150.0)
	if not env.sim.bind_campaign_space_combat({"player":"ship", "hostile":["hostile_buccaneer"], "neutral":[]}, {"runtime_authorized":true}).get("ok", false): env.sim.free(); return -1.0
	var systems: Dictionary = env.combat.get_ship_systems("ship")
	var before := float(systems.state.hull) + float(systems.state.get("shield", 0.0))
	for i in range(180):
		env.sim.tick_counter += 1
		env.sim._advance_campaign_hostile_fire("ship")
		env.combat.advance_ship_systems(DT)
	systems = env.combat.get_ship_systems("ship")
	var after := float(systems.state.hull) + float(systems.state.get("shield", 0.0))
	env.sim.free()
	return before - after

# --- Lackierung ------------------------------------------------------------------------------------------------------------
func _check_livery() -> void:
	check(LIVERY.livery_for("pirates", "buccaneer") == "pirate" and LIVERY.livery_for("pirates", "cutlass") == "pirate", "Piraten-Sturmvogel und -Pallasch bekommen die Lackierung")
	check(LIVERY.livery_for("player", "cutlass") == "" and LIVERY.livery_for("neutral", "buccaneer") == "", "eigene und neutrale Schiffe bleiben im Werkslack")
	check(LIVERY.marker_color("pirates", Color.RED) == LIVERY.PIRATE_MARKER and LIVERY.marker_color("enemy", Color.RED) == Color.RED, "Markenfarbe aus der Fraktion")
	var star_map: GDScript = load("res://scripts/ui/star_map_canvas.gd")
	check(star_map.hostile_mark_color("pirates") == LIVERY.PIRATE_MARKER, "Sternkarte nutzt dieselbe Piratenfarbe")
	var canvas_source := FileAccess.get_file_as_string("res://scripts/ui/orbit_area_canvas.gd")
	check(canvas_source.contains("LIVERY.marker_color(faction") and canvas_source.contains("LIVERY.livery_for(faction"), "Orbitkarte färbt Piratenmarke und Sprite aus der Fraktion")
	var visual: Dictionary = load("res://scripts/terrain/frontier_ship_visuals.gd").get_ship("buccaneer_01")
	var packed: PackedScene = load(String(visual.get("model_path", "")))
	check(packed != null, "Sturmvogel-Modell ladbar")
	if packed == null: return
	var pirate: Node3D = packed.instantiate()
	var own: Node3D = packed.instantiate()
	root.add_child(pirate); root.add_child(own)
	var surfaces: int = LIVERY.apply(pirate, "pirate", visual.get("bounds_min"), visual.get("bounds_size"))
	check(surfaces > 0 and pirate.get_meta("ship_livery", "") == "pirate", "Lackierung liegt auf %d Flächen" % surfaces)
	var all_shader := true
	var own_clean := true
	for pair in [[pirate, true], [own, false]]:
		var stack: Array[Node] = [pair[0]]
		while not stack.is_empty():
			var node: Node = stack.pop_back()
			stack.append_array(node.get_children())
			if node is MeshInstance3D:
				for index in node.mesh.get_surface_count():
					var material: Material = node.get_surface_override_material(index)
					if pair[1] and not (material is ShaderMaterial and String(material.shader.resource_path).ends_with("pirate_livery.gdshader")): all_shader = false
					if not pair[1] and material != null: own_clean = false
	check(all_shader, "jede Fläche des Piraten trägt den Piratenshader")
	check(own_clean, "unlackiertes Modell bleibt unverändert (kein zweites Modell)")
	pirate.free(); own.free()

# --- Begegnungsfenster -----------------------------------------------------------------------------------------------------
func _check_presenter() -> void:
	var owner = ENCOUNTER.new()
	owner.call("start_encounter", "ship", false, {"tier_id":"schwer"} if TIERS != null else {})
	var runtime := RuntimeStub.new()
	runtime.snapshot = owner.get_snapshot()
	root.add_child(runtime)
	var panel: PanelContainer = load("res://scripts/meta/campaign_space_encounter_presenter.gd").new()
	root.add_child(panel)
	panel.configure(runtime)
	panel.refresh()
	var list: Variant = panel.get("_contact_list")
	var rows: int = list.get_child_count() if list is Node else 0
	check(rows == 7, "Begegnungsfenster: sechs Piraten und eigenes Schiff als Zeilen (%d)" % rows)
	var text := ""
	if list is Node:
		for row in list.get_children():
			for child in row.get_children():
				if child is Label: text += child.text + "\n"
	check(text.contains("Sturmvogel 6") and text.contains("Rumpf 150") and text.contains("PIRAT"), "Zeilen zeigen Name, Lage und Rumpf")
	check(not panel._rescue.visible and panel._attack.text == "Piraten angreifen", "ohne Neutralen kein Bergeknopf")
	var visuals: Array = panel.get("_visuals")
	check(visuals.size() == 6, "3D-Ansicht zeigt jeden Piraten (%d)" % visuals.size())
	panel.free(); runtime.free()

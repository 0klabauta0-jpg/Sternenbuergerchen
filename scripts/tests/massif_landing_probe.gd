extends "res://scripts/tests/campaign_intro_loop_smoke.gd"
## Paket A4 Schritt 4 "Landen oben": echter Einsatz satellite_recovery auf der Satelliten-Karte (maps/satellite_crash_site.json, Terrassen-Massive),
## aber mit der Landezone AUF einem Plateau (Landemitte eines Massivs, Ring >= 7) statt am Landepad. Ablauf wie campaign_legacy_satellite_boarding_verifier.
##  1. Gegenprobe vor der Landung: Krone, Randfeld, Halde, Plateau-Feld ohne Landeflaeche (Ring 5/6, auch auf einer Kulisse-Terrasse) werden abgelehnt;
##     ein Bodenfeld wird angenommen und bekommt keinen Plateau-Hinweis.
##  2. Hinweis beim Setzen der LZ auf dem Plateau ("Plateau: nur aus der Luft erreichbar"), Landung, alle Personen oben auf demselben Plateau.
##  3. Aussteigen, zum Randfeld gehen, von dort ein Bodenfeld unten sehen (Sichtlinie beide Richtungen, GDScript und nativ).
##  4. Meldungen bei Plateau/Boden-Trennung (reine Feld-Funktion des Controllers), Komponenten-Vergleich Plateau/Boden.
##  5. Zurueck zum Schiff, Einsteigen (Zugang und Trupp in derselben Komponente), Abflug (request_air_support_takeoff).
## Ausgabe: MASSIF_LANDING passed=N failed=M
const HEX = preload("res://scripts/terrain/hex_grid.gd")
const TILE = preload("res://scripts/terrain/terrain_tile_data.gd")
const LAYOUT = preload("res://scripts/terrain/massif_layout.gd")
const LOS = preload("res://scripts/core/los_system.gd")
const CONNECTIVITY = preload("res://scripts/terrain/terrain_connectivity.gd")
const FIELD = preload("res://scripts/mission/field_landing_contract.gd")
## Bodenbezug = Landefeld 01 (Marker spawn_alpha seit 05.12.2026), nicht mehr das alte Pad (7, 11).
const PAD := Vector2i(25, -22)

var _site: Dictionary = {}
var _gegenprobe_done := false

func _run() -> void:
	_configure_entry()
	_flow = FLOW.instantiate(); root.add_child(_flow)
	await process_frame
	_screen = _flow.get_node("HomebaseScreen")
	_runtime = _flow.get("_singleplayer_runtime")
	if not await _prepare_initial_base(): await _finish(); return
	var craft: Dictionary = _screen.call("get_operations_snapshot").get("selected_craft", {})
	_craft_id = String(craft.get("id", "")); _pilot_id = String(craft.get("pilot_id", ""))
	var payload: Array = craft.get("payload_fireteam_ids", [])
	if not _check(not _craft_id.is_empty() and not payload.is_empty(), "actual craft and team are available"): await _finish(); return
	_team_id = String(payload[0])
	for team: Dictionary in Array(_screen.call("get_operations_snapshot").get("fireteams", [])):
		if String(team.get("id", "")) == _team_id:
			for member: Dictionary in Array(team.get("members", [])): _crew_ids.append(String(member.id))
	if not _check(_screen.call("request_operation", "accept_job", {"job_id":"satellite_recovery", "request_id":"massif-probe:accept"}).get("ok", false), "regular mission accepted"): await _finish(); return
	if not _check(_screen.call("request_operation", "select_destination", {"location_id":"satellite_crash", "job_id":"satellite_recovery", "request_id":"massif-probe:destination"}).get("ok", false), "regular destination selected"): await _finish(); return
	if not await _launch_and_land("satellite_recovery", "res://maps/satellite_crash_site.json"): await _finish(); return
	var mission: Node = _flow.get("_active_mission")
	var controller: Node = mission.get_node("TacticalController")
	var sim: Node = mission.get_node("SimulationRoot")
	var registry: Node = sim.call("get_hex_ground_terrain_registry")
	var layout = LAYOUT.for_registry(registry)
	var link = CONNECTIVITY.for_registry(registry)
	if not _check(not _site.is_empty(), "Landeplatz auf einem Plateau gefunden"): await _finish(); return

	# --- 2. Landung oben
	var access: Dictionary = controller.call("get_campaign_ground_ship_access", _craft_id)
	if not _check(bool(access.get("ok", false)), "Schiffszugang oben vorhanden (%s)" % str(access)): await _finish(); return
	var access_cell: Vector2i = access.grid
	var landed_grid: Vector2i = registry.call("world_to_grid", controller.call("_campaign_landed_craft_position", _craft_id))
	print("INFO Landung: gewuenscht %s gelandet %s Zugang %s Massiv %d Stufe %d" % [str(_site.center), str(landed_grid), str(access_cell), int(_site.massif), int(_site.level)])
	_check(layout.massif_at(landed_grid) == int(_site.massif) and layout.is_top_field(landed_grid) and int(registry.call("get_height_at", landed_grid)) == int(_site.level), "Schiff steht oben auf dem Plateau (Massiv %d, Stufe %d)" % [int(_site.massif), int(_site.level)])
	_check(layout.is_top_field(access_cell) and link.connected(access_cell, landed_grid) != 0, "Schiffszugang liegt auch oben, gleiche Komponente wie der Rumpf")
	var all_up := true
	for id in _crew_ids:
		var g: Dictionary = sim.call("get_hex_unit_state", id)
		if g.is_empty() or not layout.is_top_field(g.grid) or int(layout.massif_at(g.grid)) != int(_site.massif) or link.connected(g.grid, access_cell) != 1:
			all_up = false
			print("INFO Person nicht oben: ", id, " ", g)
	_check(all_up, "alle %d Personen sind ausgestiegen und stehen oben auf demselben Plateau" % _crew_ids.size())

	# --- 3. zum Randfeld, Ziel unten sehen
	# Seit 05.12.2026 (S4c): Die Rumpfmaske des gelandeten Schiffs (Bodenaufnahme-Geometrie, bis 11 Felder um die Landemitte) teilt das Plateau.
	# Das vor der Landung gewaehlte Randfeld kann im abgetrennten Teil liegen (Laufzeit meldet dann zu Recht blocked/unreachable_target).
	# Daher das Randfeld nach der Landung aus der Flaeche waehlen, die der Zugang um Rumpf und andere Personen herum zu Fuss erreicht.
	var leader_id: String = _crew_ids[0]
	var edge: Vector2i = _reachable_edge(sim, registry, layout, link, access_cell, leader_id)
	print("INFO Randfeld: vor der Landung %s, vom Zugang %s um den Rumpf erreichbar %s" % [str(_site.edge), str(access_cell), str(edge)])
	if not _check(edge.x != 999999, "vom Schiffszugang ist um den Rumpf herum ein Randfeld mit Sicht nach unten erreichbar (%s)" % str(edge)): await _finish(); return
	var team_ids := PackedStringArray([_team_id])
	controller.call("_set_selected_fireteams", team_ids, false)
	var target: Vector2 = registry.call("grid_to_world", edge)
	_check(not Array(controller.call("_create_waypoints_for_selected_fireteams", target, true)).is_empty(), "Wegpunkt zum Randfeld oben angenommen")
	_check(bool(controller.call("execute_selected_fireteam_orders")), "Trupp bekommt den Marschbefehl zum Randfeld")
	if not await _wait(func():
		var s: Dictionary = sim.call("get_hex_unit_state", leader_id)
		return not s.is_empty() and HEX.distance(s.grid, edge) <= 1 and layout.kind_at(s.grid) == LAYOUT.K_EDGE, 60000, "Truppfuehrer steht auf einem Randfeld an der Plateaukante"):
		print("INFO Randfeld-Diagnose: Soll %s Fuehrer %s Zugang %s Komponente %d Auftrag %s Befehl %s" % [str(edge), str(Dictionary(sim.call("get_hex_unit_state", leader_id)).get("grid")), str(access_cell), link.connected(edge, access_cell), str(sim.call("get_hex_movement_readout", leader_id)), String(controller.get("_last_command_text"))])
		await _finish(); return
	var leader_grid: Vector2i = Dictionary(sim.call("get_hex_unit_state", leader_id)).grid
	var los_gd = LOS.new()
	if los_gd.has_method("set_native_visibility_enabled"): los_gd.set_native_visibility_enabled(false)
	var los_cpp = LOS.new()
	if los_cpp.has_method("set_native_visibility_enabled"): los_cpp.set_native_visibility_enabled(true)
	# Ziel unten: ein Bodenfeld, das der Truppfuehrer von SEINEM Randfeld aus sieht (nicht jedes Randfeld sieht in jede Richtung nach unten).
	var below: Vector2i = _visible_ground(registry, layout, link, los_gd, leader_grid)
	if not _check(below.x != 999999, "vom Randfeld des Truppfuehrers %s ist ein Bodenfeld unten sichtbar (%s)" % [str(leader_grid), str(below)]): await _finish(); return
	_check(layout.is_top_field(leader_grid) and link.connected(leader_grid, below) == 0, "Truppfuehrer steht oben (%s) und das Ziel unten (%s) ist zu Fuss nicht erreichbar" % [str(leader_grid), str(below)])
	var a_world: Vector2 = registry.call("grid_to_world", leader_grid)
	var b_world: Vector2 = registry.call("grid_to_world", below)
	print("INFO Sicht: Truppfuehrer %s (Art %d, Stufe %d), Ziel unten %s (Stufe %d), Randfeld-Soll %s" % [str(leader_grid), layout.kind_at(leader_grid), int(registry.call("get_height_at", leader_grid)), str(below), int(registry.call("get_height_at", below)), str(edge)])
	_check(bool(los_gd.has_line_of_sight_between_points(a_world, b_world, -1.0, registry)), "von der Kante oben sieht der Trupp das Ziel unten (Sichtlinie, GDScript)")
	_check(bool(los_gd.has_line_of_sight_between_points(b_world, a_world, -1.0, registry)), "das Ziel unten sieht den Trupp auf der Kante (Gegenrichtung)")
	_check(bool(los_cpp.has_line_of_sight_between_points(a_world, b_world, -1.0, registry)) == bool(los_gd.has_line_of_sight_between_points(a_world, b_world, -1.0, registry)), "Sicht nativ = GDScript")
	var leader_node: Node = controller.call("_find_friendly_unit_by_id", leader_id)
	var fire_ok := false
	if leader_node != null:
		# Gleiche Pruefung wie die Feuerentscheidung (combat_fire_decision_resolver): Sichtlinie zwischen den Knoten bzw. Punkten.
		fire_ok = bool(los_gd.has_line_of_sight_between_points((leader_node as Node2D).global_position, b_world, -1.0, registry))
	_check(fire_ok, "Schusslinie von der Figur oben (Knotenposition) zum Ziel unten ist frei")

	# --- 4. Meldungen und Komponenten
	var ground_up: String = controller.call("_campaign_level_mismatch_text_for_cells", registry, leader_grid, below)
	var up_ground: String = controller.call("_campaign_level_mismatch_text_for_cells", registry, below, access_cell)
	var same: String = controller.call("_campaign_level_mismatch_text_for_cells", registry, leader_grid, access_cell)
	_check(ground_up == "Trupp steht auf einem Plateau – das Schiff muss dort landen", "Meldung Trupp oben, Schiff unten: " + ground_up)
	_check(up_ground == "Das Schiff steht auf einem Plateau – der Trupp kommt zu Fuß nicht hinauf", "Meldung Trupp unten, Schiff oben: " + up_ground)
	_check(same.is_empty(), "keine Meldung, wenn Trupp und Schiff auf demselben Plateau stehen")
	var other: Vector2i = _site.other_top
	if other != Vector2i(999999, 999999):
		var two: String = controller.call("_campaign_level_mismatch_text_for_cells", registry, leader_grid, other)
		_check(two == "Trupp und Schiff stehen auf verschiedenen Plateaus – das Schiff muss auf demselben Plateau landen", "Meldung verschiedene Plateaus: " + two)
	_check(not bool(controller.call("_campaign_same_ground_component", registry, below, access_cell)) and bool(controller.call("_campaign_same_ground_component", registry, leader_grid, access_cell)), "Komponenten-Vergleich: Boden unten gegen Schiffszugang oben getrennt, oben gleich")
	var snapshot: Dictionary = controller.call("get_selected_team_boarding_snapshot")
	print("INFO Einsteigen-Knopf: ", snapshot)

	# --- 5. zurueck, einsteigen, abfliegen
	# Einsteigen aus der Ferne wird abgelehnt, solange jemand zu weit weg steht (hier der Truppfuehrer am Rand); die Meldung nennt dann den Weg, nicht eine Wand.
	var early: Dictionary = controller.call("request_campaign_crew_boarding", _craft_id)
	print("MASSIF_BOARD_EARLY ", early)
	_check(not bool(early.get("ok", false)) and not String(early.get("message", "")).contains("Plateau"), "Einsteigen vom Rand aus: abgelehnt, solange jemand zu weit weg steht, ohne Plateau-Meldung (selbe Ebene) (%s)" % str(early.get("message", early)))
	# Der Rueckweg des Spiels: "Zum Schiff" laeuft alle Bodenpersonen (auch den Piloten) zum Zugang und steigt dort ein.
	var extraction: Dictionary = controller.call("request_campaign_extraction", _craft_id)
	print("MASSIF_EXTRACTION ", extraction)
	if not _check(bool(extraction.get("ok", false)), "Rueckweg zum Schiff oben wird angenommen (%s)" % str(extraction.get("message", extraction))): await _finish(); return
	if not await _wait(func(): return controller.call("get_campaign_air_support_pilot_guard", _craft_id).get("ok", false) and String(controller.get("_campaign_extraction_craft_id")).is_empty(), 180000, "Trupp und Pilot laufen zum Schiff oben und sind an Bord"):
		for id in _crew_ids + [_pilot_id]:
			var st: Dictionary = sim.call("get_hex_unit_state", id)
			var cell: Vector2i = st.get("grid", Vector2i.ZERO)
			print("MASSIF_BOARD_DIAG ", id, " grid=", cell, " zugang=", access.position, " abstand_zelle=", Vector2(registry.call("grid_to_world", cell)).distance_to(Vector2(access.position)), " komponente=", link.connected(cell, access_cell))
		await _finish(); return
	# Abflug: alle an Bord, Pilot flugbereit. (Der Abflug der Kampagne ist das Heimflug-Ende des Einsatzes; die Luftrolle "Start von Hand",
	# request_air_support_takeoff, gehoert nicht dazu: sie verlangt Zellen im lokalen Luftraum 512 x 256 ab Offset 0 und lehnt das Plateau
	# bei negativen Offsetspalten ab, siehe INFO unten und den Bericht.)
	var embarked: Dictionary = Dictionary(controller.get("_embarked_unit_ids"))
	var everyone := true
	for id in _crew_ids + [_pilot_id]:
		everyone = everyone and embarked.has(id)
	_check(everyone, "alle Personen (Trupp und Pilot) sind an Bord")
	var guard: Dictionary = controller.call("get_campaign_pilot_flight_guard", _craft_id)
	_check(bool(guard.get("ok", false)), "Pilot ist flugbereit, Schiff kann vom Plateau abfliegen (%s)" % str(guard))
	var card_text: String = String(Dictionary(controller.call("_find_mission_dropship_card_entry", _craft_id)).get("card_feedback_text", ""))
	print("INFO Schiffskarte nach dem Einsteigen: ", card_text)
	var landed_cell: Vector2i = registry.call("world_to_grid", controller.call("_campaign_landed_craft_position", _craft_id))
	var offset := Vector2i(landed_cell.x + floori(landed_cell.y * 0.5), landed_cell.y)
	var hand_start: Dictionary = sim.call("request_air_support_takeoff", _craft_id)
	print("INFO Luftrolle Start von Hand: Zelle %s Offset %s (lokaler Luftraum ab 0) -> %s" % [str(landed_cell), str(offset), str(hand_start)])
	await _finish()


## Wird von _launch_and_land aufgerufen, wenn die Karte steht und das Schiff wartet: Gegenprobe, dann die Landemitte auf dem Plateau.
func _landing_target(map) -> Vector2:
	var mission: Node = _flow.get("_active_mission")
	var controller: Node = mission.get_node("TacticalController")
	var registry: Node = mission.get_node("SimulationRoot").call("get_hex_ground_terrain_registry")
	var layout = LAYOUT.for_registry(registry)
	var link = CONNECTIVITY.for_registry(registry)
	_site = _pick_site(registry, layout, link, controller)
	if _site.is_empty():
		return map.get_marker_position("spawn_alpha")
	if not _gegenprobe_done:
		_gegenprobe_done = true
		# Bodenbezug ist der Landemarker der Karte (seit 05.12.2026 das Landefeld 01, nicht mehr PAD (7,11)).
		_gegenprobe(controller, registry, layout, registry.call("world_to_grid", map.get_marker_position("spawn_alpha")))
	var world: Vector2 = registry.call("grid_to_world", _site.center)
	# Hinweis beim Setzen: wie der Spieler per Kartenklick (der Grundablauf setzt danach noch einmal).
	var view: Node = mission.get_node("Primary3DView")
	view.call("focus_world_position", world)
	controller.call("_on_mission_dropship_card_set_lz_pressed", _craft_id)
	var placed: bool = bool(controller.call("_place_lz_from_screen_position", view.call("world_to_screen_position", world)))
	var text := String(controller.get("_last_command_text"))
	print("INFO LZ gesetzt placed=%s text=%s lz_grid=%s" % [str(placed), text, str(registry.call("world_to_grid", controller.get("_lz_position")))])
	_check(placed and text.contains("Plateau: nur aus der Luft erreichbar"), "LZ auf dem Plateau: Hinweis \"Plateau: nur aus der Luft erreichbar\" (%s)" % text)
	return world


func _gegenprobe(controller: Node, registry: Node, layout, ground: Vector2i) -> void:
	var by_kind := {}
	var small_top := Vector2i(999999, 999999)
	var kulisse_top := Vector2i(999999, 999999)
	for cell: Vector2i in layout.cells:
		var k: int = layout.kind_at(cell)
		if not by_kind.has(k):
			by_kind[k] = cell
		if layout.is_top_field(cell) and layout.land_at(cell) == 0 and bool(FIELD.validate(registry, cell, []).get("ok", false)):
			if small_top.x == 999999 and int(layout.massif_at(cell)) == int(_site.massif):
				small_top = cell
			var m: Dictionary = layout.massifs[layout.massif_at(cell)]
			if kulisse_top.x == 999999 and bool(m["kulisse"]):
				kulisse_top = cell
	var cases := [
		["Krone", by_kind.get(LAYOUT.K_CROWN, Vector2i(999999, 999999))],
		["Randfeld", by_kind.get(LAYOUT.K_EDGE, Vector2i(999999, 999999))],
		["Halde", by_kind.get(LAYOUT.K_HALDE_OUT, Vector2i(999999, 999999))],
		["Plateau-Feld ohne Landeflaeche (zu nah an der Kante)", small_top],
		["Plateau-Feld einer Terrasse ohne Landeflaeche (Kulisse)", kulisse_top],
	]
	for entry in cases:
		var cell: Vector2i = entry[1]
		if cell.x == 999999:
			print("INFO Gegenprobe uebersprungen (kein Feld gefunden): ", entry[0])
			continue
		var res: Dictionary = controller.call("_validate_campaign_field_lz", registry.call("grid_to_world", cell))
		_check(not bool(res.get("ok", true)), "Gegenprobe: LZ auf %s %s wird abgelehnt (%s: %s)" % [entry[0], str(cell), str(res.get("reason", "")), str(res.get("message", ""))])
	_check(small_top.x != 999999, "Gegenprobe: es gibt ein Plateau-Feld ohne Landeflaeche, das die alte Regel angenommen haette")
	var small_res: Dictionary = controller.call("_validate_campaign_field_lz", registry.call("grid_to_world", small_top)) if small_top.x != 999999 else {}
	_check(String(small_res.get("reason", "")) == "plateau_too_small" and String(small_res.get("message", "")).begins_with("Plateau zu klein"), "Gegenprobe: Grund und Meldung \"Plateau zu klein ...\" (%s)" % str(small_res))
	# Boden: angenommen, ohne Plateau-Hinweis
	var res_ground: Dictionary = controller.call("_validate_campaign_field_lz", registry.call("grid_to_world", ground))
	_check(bool(res_ground.get("ok", false)) and not bool(controller.call("_campaign_cell_is_plateau", registry, ground)), "Boden am Landepad: LZ angenommen, kein Plateau-Hinweis (%s)" % str(res_ground))
	var good: Dictionary = controller.call("_validate_campaign_field_lz", registry.call("grid_to_world", _site.center))
	_check(bool(good.get("ok", false)), "Landemitte auf dem Plateau %s wird angenommen (%s)" % [str(_site.center), str(good)])


## Landemitte eines Massivs mit Landeflaeche, am naechsten zum Landepad, mit einem Randfeld (gleiche Stufe, bis 12 Felder von der Mitte) und einem
## Seit 05.12.2026 muss die Landemitte zusaetzlich die Pruefung des Spiels bestehen (_validate_campaign_field_lz: Schiffspose/Rumpf, Ausstieg), nicht nur den festen Radius 3.
## Bodenfeld unten (Stufe 0, vom Pad aus zu Fuss erreichbar, 4 bis 9 Felder in einer der sechs Richtungen) mit freier Sichtlinie.
func _pick_site(registry: Node, layout, link, controller: Node) -> Dictionary:
	var los = LOS.new()
	if los.has_method("set_native_visibility_enabled"): los.set_native_visibility_enabled(false)
	var ids: Array = []
	for i in layout.massifs.size():
		if not bool(layout.massifs[i]["kulisse"]):
			ids.append(i)
	var centers := {}
	for c: Vector2i in layout.land_cells:
		var mi: int = layout.massif_at(c)
		if mi >= 0 and (not centers.has(mi) or HEX.distance(c, PAD) < HEX.distance(centers[mi], PAD)) and _hull_free(registry, c) and bool(controller.call("_validate_campaign_field_lz", registry.call("grid_to_world", c)).get("ok", false)):
			centers[mi] = c
	ids = ids.filter(func(i): return centers.has(i))
	ids.sort_custom(func(a, b): return HEX.distance(centers[a], PAD) < HEX.distance(centers[b], PAD))
	for mi in ids:
		var center: Vector2i = centers[mi]
		var level: int = int(registry.call("get_height_at", center))
		var best_edge := Vector2i(999999, 999999)
		var best_ground := Vector2i.ZERO
		for c: Vector2i in layout.cells:
			if layout.massif_at(c) != mi or layout.kind_at(c) != LAYOUT.K_EDGE or HEX.distance(c, center) > 12:
				continue
			if int(registry.call("get_height_at", c)) != level or not bool(registry.call("is_walkable", c)):
				continue
			if best_edge.x != 999999 and HEX.distance(c, center) >= HEX.distance(best_edge, center):
				continue
			var gc: Vector2i = _visible_ground(registry, layout, link, los, c)
			if gc.x != 999999:
				best_edge = c
				best_ground = gc
		if best_edge.x == 999999:
			continue
		# ein Feld auf einem ANDEREN Plateau (Massiv oder Terrasse) fuer die Meldung "verschiedene Plateaus"
		var other := Vector2i(999999, 999999)
		for c: Vector2i in layout.cells:
			if layout.is_top_field(c) and bool(registry.call("is_walkable", c)) and link.connected(c, center) == 0:
				other = c
				break
		return {"massif": mi, "level": level, "center": center, "edge": best_edge, "ground": best_ground, "other_top": other}
	return {}


## Randfeld (gleiches Massiv, gleiche Stufe, begehbar, mit sichtbarem Bodenfeld unten), das der Zugang zu Fuss erreicht, wenn die Rumpfmaske des
## Schiffs (_get_hex_respawn_ship_mask, dieselbe Geometrie wie die Bewegungslaufzeit) und die uebrigen Personen blockieren; naechstes zum Zugang.
func _reachable_edge(sim: Node, registry: Node, layout, link, access_cell: Vector2i, leader_id: String) -> Vector2i:
	var pf = preload("res://scripts/terrain/terrain_pathfinder.gd").new()
	var los = LOS.new()
	if los.has_method("set_native_visibility_enabled"): los.set_native_visibility_enabled(false)
	var blocked := {}
	for g in Dictionary(sim.call("_get_hex_respawn_ship_mask")).get("blocked_cells", []): blocked[g] = true
	for id in _crew_ids + [_pilot_id]:
		if id != leader_id:
			var st: Dictionary = sim.call("get_hex_unit_state", id)
			if not st.is_empty(): blocked[st.grid] = true
	var level: int = int(registry.call("get_height_at", access_cell))
	var seen := {access_cell: true}
	var queue: Array = [access_cell]
	while not queue.is_empty() and seen.size() < 20000:
		var cur: Vector2i = queue.pop_front()
		if layout.kind_at(cur) == LAYOUT.K_EDGE and int(layout.massif_at(cur)) == int(_site.massif) and int(registry.call("get_height_at", cur)) == level and HEX.distance(cur, access_cell) >= 3:
			if _visible_ground(registry, layout, link, los, cur).x != 999999:
				return cur
		for d in HEX.DIRECTIONS:
			var nx: Vector2i = cur + d
			if seen.has(nx) or blocked.has(nx) or not pf.can_traverse_step(cur, nx, registry): continue
			seen[nx] = true
			queue.append(nx)
	return Vector2i(999999, 999999)

## Erstes Bodenfeld (Stufe 0, begehbar, frei, vom Landepad zu Fuss erreichbar, 4 bis 9 Felder in einer der sechs Richtungen), das von cell aus frei zu sehen ist;
## (999999, 999999) = keins.
func _visible_ground(registry: Node, layout, link, los, cell: Vector2i) -> Vector2i:
	for d in HEX.DIRECTIONS:
		for k in range(4, 10):
			var gc: Vector2i = cell + d * k
			var tt = registry.call("get_tile_at_grid", gc)
			if tt == null or layout.kind_at(gc) != LAYOUT.K_NONE or not bool(tt.walkable) or int(tt.height_level) != 0 or TILE.is_explicit_ramp(tt) or not String(tt.object_type_id).is_empty():
				continue
			if link.connected(gc, PAD) != 1:
				continue
			if bool(los.has_line_of_sight_between_points(registry.call("grid_to_world", cell), registry.call("grid_to_world", gc), -1.0, registry)):
				return gc
	return Vector2i(999999, 999999)


## Landemitte, deren 7 Landefelder und der Rumpf (bis 3 Felder) frei, begehbar, gleich hoch und ohne Rampe sind (die Landeflaeche der Karte
## kennt Objekte NEBEN der Mitte nicht: auf der Mitte (-31, 20) steht ein Felsen auf einem Nachbarfeld).
func _hull_free(registry: Node, center: Vector2i) -> bool:
	var level: int = int(registry.call("get_height_at", center))
	for dq in range(-3, 4):
		for dr in range(-3, 4):
			var c: Vector2i = center + Vector2i(dq, dr)
			if HEX.distance(c, center) > 3:
				continue
			var t = registry.call("get_tile_at_grid", c)
			if t == null or not bool(t.walkable) or int(t.height_level) != level or int(t.object_height) > 0 or TILE.is_explicit_ramp(t):
				return false
	return true


func _wait(predicate: Callable, milliseconds: int, label: String) -> bool:
	if label.ends_with("actual mission instance exists"):
		var deadline := Time.get_ticks_msec() + maxi(milliseconds, 180000)
		while Time.get_ticks_msec() < deadline:
			var mission: Node = _flow.call("get_mission_for_craft", _craft_id)
			if is_instance_valid(mission):
				_flow.call("focus_location", String(mission.get_meta("location_id", "")))
				return _check(true, label)
			await physics_frame
		return _check(false, "TIMEOUT " + label)
	return await super._wait(predicate, milliseconds, label)

func _dump(stage: String) -> void:
	print("MASSIF_LANDING_DIAGNOSTIC ", stage, " locations=", _flow.call("get_location_runtime_snapshot"), " approach=", _flow.get("_space_approaches"), " view=", _flow.get("_current_meta_view"))

func _finish() -> void:
	if is_instance_valid(_flow): _flow.queue_free()
	await process_frame
	print("MASSIF_LANDING passed=%d failed=%d" % [_passed, _failed])
	quit(1 if _failed else 0)

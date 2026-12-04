extends "res://scripts/tests/polisa_verwaltung_verifier.gd"
## New campaign and real Polisar visit. Only the injury is synthetic. It
## goes through the live SimulationRoot effect queue and its damage owner.
const TREATMENT_MARKER := "medical_treatment"
const PATIENT_ID := "campaign_leader"
const CLINIC_WALK := "station_walk_to_clinic"
const CLINIC_TREAT := "station_treat_crew"
const CLINIC_WALK_BUTTON := "MedicalWalk_" + PATIENT_ID
const CLINIC_TREAT_BUTTON := "MedicalTreat_" + PATIENT_ID

func _run() -> void:
	if not ISOLATION.require_isolated_user_data(): return
	_check_historical_station_maps()
	if not await _open_polisa_campaign():
		await _finish()
		return
	var at_home := _clinic_operation(CLINIC_TREAT)
	_check(not at_home.get("ok", true) and at_home.get("reason") == "clinic_unavailable", "Die Heimatbasis lehnt eine Behandlung per Polisar-Dienst ab")
	var landed := await _land_at_polisa(TREATMENT_MARKER)
	if not landed.is_empty():
		await _walk_and_treat(landed)
	await _finish()

func _check_historical_station_maps() -> void:
	var revisions := [PREVIOUS.POLISA_FINGERPRINT, PREVIOUS.POLISA_BEFORE_ADMINISTRATION_FINGERPRINT,
		PREVIOUS.POLISA_BEFORE_CLINIC_FINGERPRINT, PREVIOUS.POLISA_BEFORE_ORIGINAL_MODULES_FINGERPRINT,
		PREVIOUS.POLISA_BEFORE_REMAINING_ORIGINAL_SHOPS_FINGERPRINT, PREVIOUS.POLISA_BEFORE_TRIPO_PRODUCTION_FINGERPRINT,
		PREVIOUS.POLISA_BEFORE_TRIPO_NETWORK_FINGERPRINT, PREVIOUS.POLISA_BEFORE_TRIPO_CLINIC_FINGERPRINT]
	for index in revisions.size():
		var reference := PREVIOUS.reference_for_checkpoint(PREVIOUS.POLISA, PREVIOUS.POLISA_MAP_ID, revisions[index])
		var map := PREVIOUS.load_previous(PREVIOUS.POLISA, reference)
		if _check(map != null, "Historische Polisar-Karte %d ist für laufende Besuche verfügbar" % (index + 1)):
			_check(_map_fingerprint(map) == revisions[index] and map.has_marker(TREATMENT_MARKER) == (index >= 3)
				and map.has_marker(TERMINAL_ID) == (index >= 2), "Historische Polisar-Karte %d behält Fingerprint und Marker" % (index + 1))
	var unknown := PREVIOUS.reference_for_checkpoint(PREVIOUS.POLISA, PREVIOUS.POLISA_MAP_ID, "0".repeat(64))
	_check(unknown.is_empty(), "Ein unbekannter Polisar-Fingerprint wählt keine historische Karte")

func _walk_and_treat(landed: Dictionary) -> void:
	var sim: Node = landed.simulation
	var terrain: Node = landed.terrain
	var station: Node = landed.station
	var point: Vector2 = landed.map.get_marker_position(TREATMENT_MARKER)
	var clinic_grid: Vector2i = terrain.call("world_to_grid", point)
	if not _check(terrain.call("is_walkable", clinic_grid), "Das MapData-Behandlungsfeld ist auf der aktiven Hexkarte begehbar"):
		return
	if not _check(await _wait(func(): return not Dictionary(sim.call("get_hex_actor_execution_binding", PATIENT_ID)).is_empty(), TIMEOUT_MS), "Die echte Besatzungsperson ist nach der Landung auf dem Boden registriert"):
		return
	var actor: Node = sim.call("get_unit_registry").call("get_unit", PATIENT_ID)
	if not _check(is_instance_valid(actor), "Der Missionsbesitzer liefert die Person aus seiner Registry"):
		return
	var max_health: int = actor.call("get_max_health_points")
	var before: int = actor.call("get_health")
	var initial: Dictionary = sim.call("get_hex_unit_state", PATIENT_ID)
	var initial_grid: Vector2i = initial.grid
	_check(before == max_health and HEX_GRID.distance(initial_grid, clinic_grid) > 1, "Die Person startet gesund und außerhalb der Klinik")
	var healthy := _clinic_operation(CLINIC_TREAT)
	_check(not healthy.get("ok", true) and healthy.get("reason") == "patient_healthy" and int(actor.call("get_health")) == before,
		"Gesundes Personal erhält keine Behandlung (%s)" % String(healthy.get("reason", "")))
	var unknown := _clinic_operation(CLINIC_TREAT, "__unknown_crew__")
	_check(not unknown.get("ok", true) and unknown.get("reason") == "patient_unavailable", "Die Behandlung prüft die Zugehörigkeit zur Besatzung")
	sim.call("enqueue_effect", {"effect_type": "damage", "unit_id": PATIENT_ID, "damage": maxi(1, int(max_health / 4.0)), "hit_chance": 1.0, "roll_override": 0.0})
	if not _check(await _wait(func(): return int(actor.call("get_health")) < before, 5000), "Die kontrollierte Verletzungsfixture benutzt die echte Schadenverarbeitung"):
		return
	var injured: int = actor.call("get_health")
	if not _check(injured > 0 and actor.call("get_vital_state") == "fit", "Die Verletzte bleibt am Boden gehfähig (%d/%d HP)" % [injured, max_health]):
		return
	var outside := _clinic_operation(CLINIC_TREAT)
	_check(not outside.get("ok", true) and outside.get("reason") == "patient_not_at_clinic" and int(actor.call("get_health")) == injured,
		"Die Behandlung am Landedeck bleibt vor dem Lauf gesperrt (%s)" % String(outside.get("reason", "")))

	station.call("refresh", _runtime.call("get_polisa_snapshot"))
	station.call("_select_page", "medical")
	var row := _clinic_row()
	_check(row.get("health") == injured and row.get("max_health") == max_health and row.get("can_walk",false) and not row.get("can_treat",true),
		"Die Klinikprojektion zeigt die aktuelle Gesundheit und den erlaubten Gehauftrag")
	var treat := _button(station, CLINIC_TREAT_BUTTON)
	_check(treat != null and treat.disabled, "Die sichtbare Behandlungsaktion ist am Landedeck gesperrt")
	var hints_off := _button(root, "HintsOff")
	if DisplayServer.get_name() != "headless" and hints_off != null and hints_off.is_visible_in_tree():
		await _click(hints_off)
	if not _check(await _click(_button(station, CLINIC_WALK_BUTTON)), "Der sichtbare Klinikknopf löst den Gehauftrag aus"):
		return

	var geometry := _clinic_geometry(landed.map)
	var trace := await _trace_clinic_walk(landed, initial_grid, clinic_grid, geometry)
	var endpoint: Dictionary = sim.call("get_hex_unit_state", PATIENT_ID)
	if not _check(trace.arrived and not endpoint.is_empty() and HEX_GRID.distance(endpoint.grid, clinic_grid) <= 1,
		"Die autoritative Bodenposition erreicht das Behandlungshex oder seinen unmittelbaren Zugang"):
		return
	_check(trace.corridor and trace.door and int(trace.cells) > 5, "Die echte Route passiert Ostgang und Türöffnung")
	_check_clinic_walls(terrain, geometry.corridor)
	_check(int(actor.call("get_health")) == injured, "Die Gesundheit ändert sich erst mit dem Behandlungsbefehl")
	if not _check(await _wait(func():
		var current := _button(station, CLINIC_TREAT_BUTTON)
		return current != null and current.is_visible_in_tree() and not current.disabled
	, 6000), "Die Klinik schaltet den tatsächlich sichtbaren Behandlungsbutton frei"):
		return
	if _capture_enabled():
		await _capture(landed.view, point, "polisar_krankenstation_innen")
		await _capture(landed.view, point, "polisar_krankenstation_behandlung", true)
	if not _check(await _click(_button(station, CLINIC_TREAT_BUTTON)), "Die Behandlung wird im Klinikfenster angefordert"):
		return
	_check(await _wait(func(): return int(actor.call("get_health")) == max_health, 6000) and actor.call("get_vital_state") == "fit",
		"Der Laufzeitbesitzer stellt die Gesundheit tatsächlich wieder her (%d/%d HP)" % [int(actor.call("get_health")), max_health])
	var already_healthy := _clinic_operation(CLINIC_TREAT)
	_check(not already_healthy.get("ok", true) and already_healthy.get("reason") == "patient_healthy", "Eine zweite Behandlung der gesunden Person wird abgewiesen")
	_check(await _wait(func():
		var clinic: Dictionary = _runtime.call("get_polisa_snapshot").get("medical_clinic", {})
		var status := station.find_child("MedicalClinicStatus", true, false) as Label
		return not clinic.is_empty() and clinic.patients.is_empty() and status != null and status.is_visible_in_tree() and status.text == clinic.message
	, 3000), "Die Klinikliste und das sichtbare Menü melden keine unbehandelten Personen")
	if _capture_enabled():
		await _capture(landed.view, point, "polisar_krankenstation_versorgt", true)

func _clinic_operation(operation: String, unit_id := PATIENT_ID) -> Dictionary:
	return _runtime.call("request_operation", operation, {"craft_id": _craft_id, "unit_id": unit_id, "service_location_id": "polisa"})

func _clinic_row() -> Dictionary:
	var snapshot: Dictionary = _runtime.call("get_polisa_snapshot")
	for row: Dictionary in snapshot.get("medical_clinic", {}).get("patients", []):
		if row.get("unit_id") == PATIENT_ID:
			return row
	return {}

func _clinic_geometry(map: TerrainMapData) -> Dictionary:
	var revision: String = map.get("_extension_metadata").get("place_world", {}).get("layout_revision", "")
	if revision != CLINIC_FITOUT_REVISION:
		return {"corridor": Rect2(34.0, -23.124, 6, 44.124), "door": Vector2(37, -23.4), "door_width": 4.3}
	var facts: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(CLINIC_FITOUT_FACTS))
	for deck: Dictionary in facts.decks:
		if deck.id == "medical_corridor":
			var bounds: Array = deck.rect
			return {"corridor": Rect2(bounds[0], bounds[1], bounds[2]-bounds[0], bounds[3]-bounds[1]),
				"door": Vector2(facts.medical.door[0], facts.medical.door[1]), "door_width": float(facts.medical.door_width)}
	return {}

func _trace_clinic_walk(landed: Dictionary, initial: Vector2i, clinic: Vector2i, geometry: Dictionary) -> Dictionary:
	var visited := {initial:true}
	var hall: Rect2 = geometry.corridor
	var doorway: Vector2 = geometry.door
	var half_width: float = float(geometry.door_width) * .5
	var corridor := false
	var door := false
	var deadline := Time.get_ticks_msec() + 150000
	while Time.get_ticks_msec() < deadline:
		var state: Dictionary = landed.simulation.call("get_hex_unit_state", PATIENT_ID)
		if not state.is_empty() and not visited.has(state.grid):
			visited[state.grid] = true
			var position: Vector2 = landed.terrain.call("grid_to_world", state.grid)
			var local := STATION.iso_to_plane(position) - STATION_ORIGIN
			corridor = corridor or (hall.has_point(local) and absf(local.y - hall.get_center().y) < hall.size.y * .24)
			if not door and absf(local.x - doorway.x) <= half_width and absf(local.y - doorway.y) <= 1.45:
				door = true
				if _capture_enabled():
					await _capture(landed.view, position, "polisar_krankenstation_tuer")
		if not state.is_empty() and HEX_GRID.distance(state.grid, clinic) <= 1 and _clinic_row().get("can_treat", false):
			print("POLISAR_CLINIC_WALK patient=",PATIENT_ID," start=",initial," end=",state.grid," cells=",visited.size())
			return {"arrived":true,"corridor":corridor,"door":door,"cells":visited.size()}
		await process_frame
	print("POLISAR_CLINIC_WALK_TIMEOUT patient=",PATIENT_ID," cells=",visited.size()," clinic=",_clinic_row())
	return {"arrived":false,"corridor":corridor,"door":door,"cells":visited.size()}

func _check_clinic_walls(terrain: Node, hall: Rect2) -> void:
	var walls_present := true
	for wall_x: float in [hall.position.x + .26, hall.end.x - .26]:
		var plane := Vector2(wall_x, hall.get_center().y) + STATION_ORIGIN
		var probe := Vector2(64.0 * (plane.x - plane.y), 32.0 * (plane.x + plane.y))
		var center: Vector2i = terrain.call("world_to_grid", probe)
		var wall := false
		for grid: Vector2i in [center] + HEX_GRID.neighbors(center):
			var local := STATION.iso_to_plane(terrain.call("grid_to_world", grid)) - STATION_ORIGIN
			if absf(local.x - wall_x) <= 0.65 and terrain.call("get_tile_at_grid", grid) != null and not terrain.call("is_walkable", grid) and terrain.call("blocks_los_at_grid", grid):
				wall = true
		walls_present = walls_present and wall
	_check(walls_present, "Beide Klinikgangwände sperren Bewegung und Sicht in der aktiven TerrainRegistry")

func _finish() -> void:
	if is_instance_valid(_flow):
		_flow.queue_free()
	await process_frame
	await process_frame
	print("POLISAR_KRANKENSTATION passed=%d failed=%d" % [_passed, _failed])
	quit(1 if _failed else 0)

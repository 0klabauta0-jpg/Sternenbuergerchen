extends "res://scripts/tests/orbit_quantum_flow_verifier.gd"
## Real Polisar visit, ground movement and terminal interaction. Only the
## recovered chip and its job progress are seeded, in an isolated profile.
const ISOLATION = preload("res://scripts/tests/review2_isolated_user_guard.gd")
const STATION = preload("res://scripts/mission/polisa_station_craft_runtime.gd")
const HEX_GRID = preload("res://scripts/terrain/hex_grid.gd")
const REGISTRY = preload("res://scripts/terrain/terrain_registry.gd")
const PREVIOUS = preload("res://scripts/mission/field_scale_checkpoint_map.gd")
const VISUAL_PATH := "res://scenes/terrain/polisa_station_administration_visual.tscn"
const LAYOUT_PATH := "res://art/polisar_r09_20261114/layout_administration_compiled.json"
const TERMINAL_ID := "administration_terminal"
const JOB_ID := "satellite_recovery"
const CHIP_ID := "satellite_chip"
const UPLOAD_BUTTON := "AdminUpload_satellite_recovery"
const WALK_BUTTON := "AdminWalkToTerminal"
const TIMEOUT_MS := 90000
const STATION_ORIGIN := Vector2(0, -70)
const NETWORK_REVISION := "polisar_tripo_network"
const NETWORK_FACTS := "res://art/polisar_r09_20261114/layout_tripo_network_compiled.json"
const CLINIC_FITOUT_REVISION := "polisar_tripo_clinic"
const CLINIC_FITOUT_FACTS := "res://art/polisar_r09_20261114/layout_tripo_clinic_compiled.json"

func _network_shop_geometry(rig: Dictionary, shop: Dictionary) -> Dictionary:
	var revision: String = rig.map.get("_extension_metadata").get("place_world", {}).get("layout_revision", "")
	if revision not in [NETWORK_REVISION, CLINIC_FITOUT_REVISION]:
		return shop
	var fact_path := CLINIC_FITOUT_FACTS if revision == CLINIC_FITOUT_REVISION else NETWORK_FACTS
	var facts: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(fact_path))
	var module: Dictionary = facts.shop_modules[shop.id]
	var result := shop.duplicate()
	var door := Vector2(float(module.door[0]), float(module.door[1]))
	result.door = door
	result.along_x = false
	for phase: String in ["outside", "inside"]:
		var offset := 1.65 if phase == "outside" else -3.1
		result[phase] = _shop_probe_grid(rig.terrain, door + Vector2(0, offset), true)
	if shop.has("wall"):
		result.wall = _shop_probe_grid(rig.terrain, door + Vector2(3.2, 0), false)
		result.counter = _shop_probe_grid(rig.terrain, door + Vector2(3.0, -8.0), false)
	return result

func _shop_probe_grid(terrain: Node, local: Vector2, walkable: bool) -> Vector2i:
	var guess := HEX_GRID.round_axial(HEX_GRID.plane_to_axial(STATION_ORIGIN + local))
	var result := guess
	var distance := INF
	for dr: int in range(-2, 3):
		for dq: int in range(-2, 3):
			var candidate := guess + Vector2i(dq, dr)
			if terrain.call("get_tile_at_grid", candidate) == null or bool(terrain.call("is_walkable", candidate)) != walkable:
				continue
			var point := HEX_GRID.axial_to_plane(Vector2(candidate)) - STATION_ORIGIN
			var error := point.distance_squared_to(local)
			if error < distance:
				result = candidate
				distance = error
	return result

func _static_checks() -> void:
	var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/singleplayer/polisa_station.json"))
	var ids: Array = []
	var names := {}
	for category: Dictionary in catalog.get("categories", []):
		ids.append(String(category.id))
		names[String(category.id)] = String(category.name)
	_check(ids.has("administration") and String(names.get("administration", "")) == "Verwaltung", "Polisa-Menue hat die Seite Verwaltung")
	_check(ids.has("medical") and String(names.get("medical", "")) == "Krankenstation", "Polisa-Menue hat die Seite Krankenstation")
	var rail: GDScript = load("res://scripts/meta/homebase_operations_presenter.gd")
	var hidden: Array = rail.get("HIDDEN_RAIL_IDS")
	_check(hidden.has("data"), "Heimatbasis: Leisteneintrag Datenterminal ist nicht mehr sichtbar")
	var arrows: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/campaign_hint_arrows.json")) if FileAccess.file_exists("res://data/campaign_hint_arrows.json") else {}
	var upload_text := ""
	for entry: Dictionary in arrows.get("hints", arrows.get("arrows", [])):
		# Usability M1 (A8, 05.12.2026): Verwaltung oeffnen und Hochladen sind eigene Schritte (m1_polisa_admin, m1_upload).
		if String(entry.get("id", "")) in ["m1_polisa_admin", "m1_upload"]: upload_text += JSON.stringify(entry)
	_check(upload_text.contains("PolisaCategory_administration") and upload_text.contains("AdminUpload_satellite_recovery") and not upload_text.contains("BaseAction_data"), "Hinweiskette m1_polisa_admin/m1_upload zeigt auf die Verwaltung, nicht aufs Datenterminal")
	if not _check(ResourceLoader.exists(VISUAL_PATH) and FileAccess.file_exists(LAYOUT_PATH), "New station scene and authored layout are available"):
		return
	var scene := load(VISUAL_PATH) as PackedScene
	if not _check(scene != null, "New Polisar administration visual loads"):
		return
	var visual: Node3D = scene.instantiate()
	root.add_child(visual)
	await process_frame
	var kit: Dictionary = visual.get_meta("polisa_kit_parts", {})
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LAYOUT_PATH))
	var shaft: Dictionary = layout.engineering
	var left: Node3D = visual.get_node_or_null("PolisaKitRing")
	var right: Node3D = visual.get_node_or_null("PolisaKitRingRight")
	_check(bool(kit.get("ring", false)) and left != null and right != null, "Polisa zeigt beide Tripo-Ringe")
	if left != null and right != null:
		for index in range(2):
			var ring: Node3D = [left, right][index]
			var center := ring.transform * Vector3(0.0, 0.0452, 0.0)
			var bearing := Vector3(float(shaft.ring_x[index]), float(shaft.axle_y), float(shaft.axle_z))
			_check(center.is_equal_approx(bearing) and ring.basis.y.normalized().is_equal_approx(Vector3.LEFT),
				"Tripo-Ring %d steht senkrecht auf der Blender-Achse" % (index + 1))
	_check(visual.has_node("PolisaRingMounts"), "Streben verbinden beide Ringe mit der Achse")
	_check(int(kit.get("rear_rooms", 0)) == 2 and visual.get_node_or_null("PolisaRoom_administration") != null and visual.get_node_or_null("PolisaRoom_medical") != null, "Polisa zeigt die Raeume Verwaltung und Krankenstation")
	visual.queue_free()
	_check_legacy_map()

func _check_legacy_map() -> void:
	var reference := PREVIOUS.reference_for_checkpoint(PREVIOUS.POLISA, PREVIOUS.POLISA_MAP_ID, PREVIOUS.POLISA_BEFORE_ADMINISTRATION_FINGERPRINT)
	var map := PREVIOUS.load_previous(PREVIOUS.POLISA, reference)
	if not _check(map != null and map.has_marker("polisa_pad_01") and not map.has_marker(TERMINAL_ID), "Der vorige Polisar-Spielstand bindet weiterhin seine historische Karte"):
		return
	_check(_map_fingerprint(map) == reference.fingerprint, "Die historische Karte behält den exakten Checkpoint-Fingerprint")

func _map_fingerprint(map: TerrainMapData) -> String:
	var terrain := REGISTRY.new()
	var size: Dictionary = map.get_tile_size()
	terrain.configure_iso_grid(map.get_grid_origin(), size.half_width, size.half_height, map.get_grid_topology())
	for tile in map.get_tiles():
		terrain.register_tile(tile)
	var fingerprint := terrain.get_checkpoint_map_fingerprint()
	terrain.free()
	return fingerprint

class StubAdapter extends Node:
	var requests: Array = []
	func request_operation(operation: String, payload: Dictionary = {}) -> Dictionary:
		requests.append({"operation": operation, "payload": payload})
		return {"ok": true, "message": "ok"}
	func get_polisa_snapshot(_snapshot: Dictionary = {}) -> Dictionary:
		return {}

func _screen_checks() -> void:
	var adapter := StubAdapter.new()
	root.add_child(adapter)
	var screen: Control = load("res://scripts/ui/polisa_station_screen.gd").new()
	root.add_child(screen)
	screen.call("configure", adapter)
	var snapshot := {"service_ready": true, "craft_id": "craft_a", "craft_name": "A", "credits": 100, "fuel": 10.0, "fuel_capacity": 100.0, "fuel_price_per_unit": 2.0, "fuel_registered": true,
		"offers": {}, "stock": {}, "inventory": {}, "people": [], "uploads": [{"job_id": JOB_ID, "title": "Satellitendaten bergen", "chip_here": true}],
		"administration_terminal": {"ready": false, "can_walk": true, "reason": "crew_not_at_terminal"}}
	screen.call("refresh", snapshot)
	screen.call("_select_page", "administration")
	var button := _button(screen, UPLOAD_BUTTON)
	_check(button != null and button.disabled, "Panel fixture: chip alone does not enable upload")
	var walk := _button(screen, WALK_BUTTON)
	if _check(walk != null and not walk.disabled, "Panel fixture: a grounded crew member can walk to the terminal"):
		walk.pressed.emit()
	var sent: Dictionary = adapter.requests.back() if not adapter.requests.is_empty() else {}
	_check(sent.get("operation") == "station_walk_to_terminal" and sent.get("payload", {}).get("craft_id") == "craft_a" and sent.get("payload", {}).get("service_location_id") == "polisa", "Panel fixture: walk command binds the selected Polisar ship")
	snapshot.administration_terminal = {"ready": true, "can_walk": false}
	screen.call("refresh", snapshot.duplicate(true))
	button = _button(screen, UPLOAD_BUTTON)
	if _check(button != null and not button.disabled, "Panel fixture: chip and terminal presence enable upload"):
		button.pressed.emit()
	sent = adapter.requests.back() if not adapter.requests.is_empty() else {}
	_check(sent.get("operation") == "campaign_upload" and sent.get("payload", {}).get("service_location_id") == "polisa", "Panel fixture: upload uses the existing Polisar command")
	snapshot.uploads[0].chip_here = false
	screen.call("refresh", snapshot.duplicate(true))
	button = _button(screen, UPLOAD_BUTTON)
	_check(button != null and button.disabled, "Panel fixture: a crew member at the terminal still needs the chip")
	screen.call("_select_page", "medical")
	_check(screen.find_child("MedicalEmpty", true, false) != null, "Panel fixture: Krankenstation meldet fehlende Dienstverbindung")
	screen.queue_free()
	adapter.queue_free()

func _run() -> void:
	if not ISOLATION.require_isolated_user_data(): return
	await _static_checks()
	_screen_checks()
	if not await _open_polisa_campaign():
		await _finish(); return
	# Heimatbasis: Hochladen wird abgewiesen (Datenterminal ist weg), auch mit Chip und wartendem Auftrag.
	var jobs: Dictionary = _runtime.get("_campaign").get("_jobs")
	jobs[JOB_ID]["status"] = "pending_upload"
	var seeded: Dictionary = _runtime.call("_campaign_cargo", _craft_id, CHIP_ID, 1, "verwaltung:chip_fixture")
	if not _check(seeded.get("ok", false) and _chip_count() == 1, "Fixture seeds exactly one recovered chip and a pending job"):
		await _finish(); return
	var at_home := _op("campaign_upload", {"job_id": JOB_ID, "service_location_id": "polisa"})
	_check(not bool(at_home.get("ok", true)) and String(at_home.get("reason", "")) == "upload_requires_station", "Heimatbasis: Hochladen wird abgewiesen (%s)" % String(at_home.get("reason", "")))
	jobs[JOB_ID]["status"] = "offered"
	var landed := await _land_at_polisa(TERMINAL_ID)
	if not landed.is_empty():
		jobs[JOB_ID]["status"] = "pending_upload"
		await _walk_and_upload(landed.station, landed.controller, landed.simulation, landed.terrain, landed.map, landed.view)
	await _finish()

func _open_polisa_campaign() -> bool:
	load("res://scripts/meta/game_start_contract.gd").request_start(self, "campaign", "new")
	_flow = load("res://scenes/meta/meta_layer_test.tscn").instantiate()
	root.add_child(_flow)
	await process_frame
	_screen = _flow.get_node("HomebaseScreen")
	_runtime = _flow.get("_singleplayer_runtime")
	_craft_id = String(Dictionary(_screen.call("get_operations_snapshot").get("selected_craft", {})).get("id", ""))
	return _check(not _craft_id.is_empty(), "Campaign supplies an actual ship")

func _land_at_polisa(required_marker: String) -> Dictionary:
	if not _board_real_crew(_runtime.call("get_base_personnel_runtime")):
		return {}
	var result: Dictionary = _op("select_destination", {"location_id": "polisa", "job_id": ""})
	if not _check(result.get("ok", false), "Polisa als freies Ziel waehlen"):
		return {}
	result = _op("start")
	if not _check(result.get("ok", false), "Besatzung startet von der Heimatbasis"):
		return {}
	if not _check(await _wait(func(): return _space().get("orbit_id", "") == "moon_orbit", TIMEOUT_MS), "Schiff erreicht den Heimatmondorbit"):
		return {}
	result = _op("space_start_quantum", {"target_orbit_id": "polisa_orbit"})
	if not _check(result.get("ok", false), "Sprung nach Polisa"):
		return {}
	if not _check(await _wait(func(): return _space().get("orbit_id", "") == "polisa_orbit" and _space().get("phase", "") == "orbit", TIMEOUT_MS), "Polisa-Orbit erreicht"):
		return {}
	result = _op("space_begin_approach", {"location_id": "polisa"})
	if not _check(result.get("ok", false), "Anflug auf Polisa"):
		return {}
	if not _check(await _wait(func(): return is_instance_valid(_flow.get("_active_mission")), TIMEOUT_MS), "Polisa-Szene laedt"):
		return {}
	_flow.call("_show_mission")
	var mission: Node = _flow.get("_active_mission")
	var controller: Node = mission.get_node("TacticalController")
	if not _check(await _wait(func(): return controller.call("_find_mission_dropship_card_entry", _craft_id).get("state", "") == "waiting", TIMEOUT_MS), "Schiff wartet auf die Landewahl"):
		return {}
	var view: Node = mission.get_node("Primary3DView")
	var map: RefCounted = view.get("_terrain_map_data")
	if not _check(map != null and map.has_marker("polisa_pad_01") and map.has_marker(required_marker), "Die aktive Polisar-Karte besitzt Landedeck 01 und den Zielmarker " + required_marker):
		return {}
	var visual := view.find_child("PolisarR09Visual", true, false)
	var props: Array = map.get_place_presentation().get("props", [])
	_check(visual != null and props.size() == 1 and visual.scene_file_path == props[0].path, "Der aktive Besuch instanziiert die aktuelle Polisar-Szene")
	var pad: Vector2 = map.get_marker_position("polisa_pad_01")
	view.call("focus_world_position", pad)
	controller.call("_on_mission_dropship_card_approach_pressed", _craft_id, "NW")
	controller.call("_on_mission_dropship_card_set_lz_pressed", _craft_id)
	if not _check(controller.call("_place_lz_from_screen_position", view.call("world_to_screen_position", pad)), "Echtes Landepad gewaehlt"):
		return {}
	controller.call("_on_mission_dropship_card_drop_pressed", _craft_id)
	if not _check(await _wait(func(): return controller.call("_is_parked_campaign_dropship", _craft_id), TIMEOUT_MS), "Nordwestanflug landet tatsaechlich auf Polisar"):
		return {}
	var terrain: Node = mission.get_node("TerrainRegistry")
	var parked: Vector2 = controller.call("_campaign_landed_craft_position", _craft_id)
	_check(terrain.call("world_to_grid", parked) == terrain.call("world_to_grid", pad), "Schiff steht auf dem tatsaechlich gewaehlten Landedeck 01")
	_flow.call("select_location_view_craft", "polisa", _craft_id)
	_flow.call("_refresh_singleplayer_services")
	var station: Node = _flow.get("_polisa_station_screen")
	if not _check(is_instance_valid(station), "Stationsmenue ist da"):
		return {}
	return {"station": station, "controller": controller, "simulation": mission.get_node("SimulationRoot"), "terrain": terrain, "map": map, "view": view}

func _button(panel: Node, name: String) -> Button:
	return panel.find_child(name, true, false) as Button

func _chip_count() -> int:
	var supply: Dictionary = _runtime.call("get_snapshot").get("supply", {})
	var cargo: Dictionary = supply.get("inventory", {}).get("craft:" + _craft_id, {})
	return int(cargo.get("items", {}).get(CHIP_ID, 0))

func _job_status() -> String:
	var campaign: Dictionary = _runtime.get("_campaign").call("get_campaign_snapshot")
	return String(campaign.get("jobs", {}).get(JOB_ID, {}).get("status", ""))

func _walk_and_upload(station: Node, controller: Node, sim: Node, terrain: Node, map: RefCounted, view: Node) -> void:
	var terminal: Vector2 = map.get_marker_position(TERMINAL_ID)
	var terminal_grid: Vector2i = terrain.call("world_to_grid", terminal)
	_check(terrain.call("is_walkable", terminal_grid), "Das MapData-Terminal steht auf einer echten begehbaren Zelle")
	if not _check(await _wait(func(): return bool(controller.call("get_polisa_administration_access",_craft_id).get("can_walk",false)), TIMEOUT_MS), "Landed crew can start a ground walk"):
		return
	var access: Dictionary = controller.call("get_polisa_administration_access", _craft_id)
	var unit_id := String(access.get("approach_unit_id", ""))
	var initial: Dictionary = sim.call("get_hex_unit_state", unit_id)
	if not _check(not initial.is_empty() and not access.get("ready",true) and access.get("terminal_grid") == terminal_grid, "A real crew member is on the deck, outside terminal reach"):
		return
	var initial_grid: Vector2i = initial.grid
	station.call("refresh", _runtime.call("get_polisa_snapshot"))
	station.call("_select_page", "administration")
	var upload := _button(station, UPLOAD_BUTTON)
	_check(upload != null and upload.disabled and _chip_count() == 1, "Vor dem Fußweg ist der vorhandene Chip im Verwaltungspanel gesperrt")
	var denied := _op("campaign_upload", {"job_id": JOB_ID, "service_location_id": "polisa"})
	_check(not denied.get("ok",true) and denied.get("reason") == "crew_not_at_terminal" and _chip_count() == 1 and _job_status() == "pending_upload",
		"Upload am Schiff wird abgewiesen, Chip und Auftrag bleiben erhalten (%s)" % String(denied.get("reason","")))
	var walk := _button(station, WALK_BUTTON)
	if not _check(walk != null and walk.is_visible_in_tree() and not walk.disabled, "Der sichtbare Verwaltungsbefehl zum Terminal ist benutzbar"):
		return
	var hints_off := _button(root, "HintsOff")
	if DisplayServer.get_name() != "headless" and hints_off != null and hints_off.is_visible_in_tree():
		await _click(hints_off)
		_check(not is_instance_valid(hints_off) or not hints_off.is_visible_in_tree(), "Der reguläre Hinweise-aus-Knopf schließt das Tutorial-Popup")
	if not _check(await _click(_button(station, WALK_BUTTON)), "Der Gehauftrag wird über den sichtbaren Stationsknopf ausgelöst"):
		return
	var visited := {initial_grid:true}
	var reached := await _trace_walk(unit_id, visited, station, controller, sim, terrain, view)
	var final: Dictionary = controller.call("get_polisa_administration_access", _craft_id)
	print("POLISAR_ADMIN_WALK unit=",unit_id," start=",initial_grid," terminal=",terminal_grid," observed_cells=",visited.size()," access=",final)
	if not _check(reached and String(final.get("unit_id","")) == unit_id, "Ein regulärer Bodenbefehl bringt dieselbe Besatzungsperson tatsächlich zum Terminal"):
		return
	var endpoint: Dictionary = sim.call("get_hex_unit_state", unit_id)
	_check(not endpoint.is_empty() and HEX_GRID.distance(endpoint.grid, terminal_grid) <= 1, "SimulationRoot bestätigt das Terminalhex oder eine direkte Nachbarzelle")
	_check_corridor(terrain, visited)
	if not _check(await _wait(func():
		var refreshed := _button(station, UPLOAD_BUTTON)
		return refreshed != null and refreshed.is_visible_in_tree() and not refreshed.disabled
	, 5000), "Die aktive Stations-UI schaltet den Upload nach echter Ankunft frei"):
		return
	if _capture_enabled():
		await _capture(view, terminal, "polisar_verwaltung_terminal")
		await _capture(view, terminal, "polisar_verwaltung_upload", true)
	if not _check(await _click(_button(station, UPLOAD_BUTTON)), "Der Upload wird über den sichtbaren Stationsknopf ausgelöst"):
		return
	_check(_job_status() == "completed" and _chip_count() == 0, "Der echte Upload verbraucht genau diesen Chip und schliesst den Auftrag ab")

func _click(button: Button) -> bool:
	if not is_instance_valid(button) or not button.is_visible_in_tree() or button.disabled:
		return false
	if DisplayServer.get_name() == "headless":
		button.pressed.emit()
		return true
	var point := button.get_global_rect().get_center()
	if not root.get_visible_rect().has_point(point):
		return false
	var motion := InputEventMouseMotion.new()
	motion.position = point
	motion.global_position = point
	root.push_input(motion, true)
	var press := InputEventMouseButton.new()
	press.position = point
	press.global_position = point
	press.button_index = MOUSE_BUTTON_LEFT
	press.button_mask = MOUSE_BUTTON_MASK_LEFT
	press.pressed = true
	root.push_input(press, true)
	var release := press.duplicate() as InputEventMouseButton
	release.button_mask = 0
	release.pressed = false
	root.push_input(release, true)
	await process_frame
	return true

func _trace_walk(unit_id: String, visited: Dictionary, station: Node, controller: Node, sim: Node, terrain: Node, view: Node) -> bool:
	var deadline := Time.get_ticks_msec() + 150000
	var gate_captured := false
	while Time.get_ticks_msec() < deadline:
		var state: Dictionary = sim.call("get_hex_unit_state", unit_id)
		if not state.is_empty():
			visited[state.grid] = true
			var position: Vector2 = terrain.call("grid_to_world", state.grid)
			if _capture_enabled() and not gate_captured and _at_door(STATION.iso_to_plane(position) - STATION_ORIGIN):
				gate_captured = true
				station.call("_select_page", "explore")
				await _capture(view, position, "polisar_verwaltung_tuer")
				station.call("_select_page", "administration")
		if controller.call("get_polisa_administration_access", _craft_id).get("ready", false):
			return true
		await process_frame
	return false

func _capture_enabled() -> bool:
	return OS.get_cmdline_user_args().has("--capture") and DisplayServer.get_name() != "headless"

func _capture(view: Node, position: Vector2, filename: String, include_ui: bool = false) -> void:
	view.call("frame_world_positions", [position], 0.0, 27.0, 27.0)
	await process_frame
	await RenderingServer.frame_post_draw
	var viewport: Viewport = root if include_ui else view.get("_subviewport")
	var image := viewport.get_texture().get_image()
	var error := image.save_png("user://" + filename + ".png")
	_check(error == OK, "Native Ansicht aufgezeichnet: " + filename)

func _at_door(local: Vector2) -> bool:
	return local.x >= -39.16 and local.x <= -34.84 and local.y >= -24.4 and local.y <= -21.5

func _check_corridor(terrain: Node, visited: Dictionary) -> void:
	var through_corridor := false
	var through_door := false
	for grid: Vector2i in visited:
		var local := STATION.iso_to_plane(terrain.call("grid_to_world", grid)) - STATION_ORIGIN
		if local.x >= -40.0 and local.x <= -34.0 and local.y >= -18.0 and local.y <= 12.0:
			through_corridor = true
		through_door = through_door or _at_door(local)
	_check(visited.size() > 5 and through_corridor and through_door, "Der tatsächlich verfolgte Gehweg passiert Stationsgang und Türöffnung")
	var walls_present := true
	for wall_x: float in [-39.8, -34.2]:
		var plane := Vector2(wall_x, 0) + STATION_ORIGIN
		var world := Vector2(64.0 * (plane.x - plane.y), 32.0 * (plane.x + plane.y))
		var center: Vector2i = terrain.call("world_to_grid", world)
		var wall := false
		for grid: Vector2i in [center] + HEX_GRID.neighbors(center):
			var local := STATION.iso_to_plane(terrain.call("grid_to_world", grid)) - STATION_ORIGIN
			if absf(local.x - wall_x) <= 0.65 and terrain.call("get_tile_at_grid", grid) != null and not terrain.call("is_walkable", grid) and terrain.call("blocks_los_at_grid", grid):
				wall = true
		walls_present = walls_present and wall
	_check(walls_present, "Beide Gangwände sperren in der aktiven TerrainRegistry Bewegung und Sicht")

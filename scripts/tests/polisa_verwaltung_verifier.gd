extends "res://scripts/tests/orbit_quantum_flow_verifier.gd"
## Paket Polisa-Verwaltung (01.12.2026): Polisa zeigt den Tripo-Ring und die neuen Raeume (Verwaltung, Krankenstation);
## Missionsdaten werden in der Verwaltung von Polisa hochgeladen, nicht mehr in der Heimatbasis.
## Teil 1 statisch (Katalog, Leiste, Hinweiskette, Bildmodell), Teil 2 auf der echten Route bis zur Landung in Polisa.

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
		if String(entry.get("id", "")) == "m1_upload": upload_text = JSON.stringify(entry)
	_check(upload_text.contains("PolisaCategory_administration") and not upload_text.contains("BaseAction_data"), "Hinweiskette m1_upload zeigt auf die Verwaltung, nicht aufs Datenterminal")
	var visual: Node3D = load("res://scenes/terrain/polisa_station_field_visual.tscn").instantiate()
	root.add_child(visual)
	await process_frame
	var kit: Dictionary = visual.get_meta("polisa_kit_parts", {})
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://art/polisar_r09_20261114/layout_field_compiled.json"))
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
		"offers": {}, "stock": {}, "inventory": {}, "people": [], "uploads": [{"job_id": "satellite_recovery", "title": "Satellitendaten bergen", "chip_here": true}]}
	screen.call("refresh", snapshot)
	screen.call("_select_page", "administration")
	var button: Button = screen.find_child("AdminUpload_satellite_recovery", true, false) as Button
	_check(button != null and not button.disabled, "Verwaltung: Hochladen-Knopf fuer den Datenauftrag ist anklickbar")
	if button != null: button.pressed.emit()
	var sent: Dictionary = adapter.requests.back() if not adapter.requests.is_empty() else {}
	_check(String(sent.get("operation", "")) == "campaign_upload" and String(Dictionary(sent.get("payload", {})).get("service_location_id", "")) == "polisa", "Verwaltung: Hochladen geht als campaign_upload mit Dienstort polisa")
	snapshot.uploads = [{"job_id": "satellite_recovery", "title": "Satellitendaten bergen", "chip_here": false}]
	screen.call("_select_page", "administration")
	screen.call("refresh", snapshot.duplicate(true))
	button = screen.find_child("AdminUpload_satellite_recovery", true, false) as Button
	_check(button != null and button.disabled, "Verwaltung: ohne Chip am Schiff ist Hochladen gesperrt")
	screen.call("_select_page", "medical")
	_check(screen.find_child("MedicalComingSoon", true, false) != null, "Krankenstation: Raum mit Hinweis 'kommt noch'")
	screen.queue_free()
	adapter.queue_free()

func _run() -> void:
	await _static_checks()
	_screen_checks()
	load("res://scripts/meta/game_start_contract.gd").request_start(self, "campaign", "new")
	_flow = load("res://scenes/meta/meta_layer_test.tscn").instantiate()
	root.add_child(_flow)
	await process_frame
	_screen = _flow.get_node("HomebaseScreen")
	_runtime = _flow.get("_singleplayer_runtime")
	_craft_id = String(Dictionary(_screen.call("get_operations_snapshot").get("selected_craft", {})).get("id", ""))
	if not _check(not _craft_id.is_empty(), "Campaign supplies an actual ship"):
		await _finish(); return
	# Heimatbasis: Hochladen wird abgewiesen (Datenterminal ist weg), auch mit Chip und wartendem Auftrag.
	var jobs: Dictionary = _runtime.get("_campaign").get("_jobs")
	jobs["satellite_recovery"]["status"] = "pending_upload"
	_runtime.call("_campaign_cargo", _craft_id, "satellite_chip", 1, "verwaltung:chip")
	var at_home: Dictionary = _runtime.call("request_operation", "campaign_upload", {"craft_id": _craft_id, "job_id": "satellite_recovery"})
	_check(not bool(at_home.get("ok", true)) and String(at_home.get("reason", "")) == "upload_requires_station", "Heimatbasis: Hochladen wird abgewiesen (%s)" % String(at_home.get("reason", "")))
	jobs["satellite_recovery"]["status"] = "offered"
	if not _board_real_crew(_runtime.call("get_base_personnel_runtime")):
		await _finish(); return
	var result: Dictionary = _op("select_destination", {"location_id": "polisa", "job_id": ""})
	if not _check(result.get("ok", false), "Polisa als freies Ziel waehlen"):
		await _finish(); return
	result = _op("start")
	if not _check(result.get("ok", false), "Besatzung startet von der Heimatbasis"):
		await _finish(); return
	result = _op("space_start_quantum", {"target_orbit_id": "polisa_orbit"})
	if not _check(result.get("ok", false), "Sprung nach Polisa"):
		await _finish(); return
	if not _check(await _wait(func(): return _space().get("orbit_id", "") == "polisa_orbit", 10000), "Polisa-Orbit erreicht"):
		await _finish(); return
	result = _op("space_begin_approach", {"location_id": "polisa"})
	if not _check(result.get("ok", false), "Anflug auf Polisa"):
		await _finish(); return
	if not _check(await _wait(func(): return is_instance_valid(_flow.get("_active_mission")), 30000), "Polisa-Szene laedt"):
		await _finish(); return
	_flow.call("_show_mission")
	var mission: Node = _flow.get("_active_mission")
	var controller: Node = mission.get_node("TacticalController")
	if not _check(await _wait(func(): return controller.call("_find_mission_dropship_card_entry", _craft_id).get("state", "") == "waiting", 45000), "Schiff wartet auf die Landewahl"):
		await _finish(); return
	var map = load("res://scripts/terrain/terrain_map_data.gd").load_from_file("res://maps/polisa_station.json")
	var view: Node = mission.get_node("Primary3DView")
	var pad: Vector2 = map.get_marker_position("polisa_pad_01")
	view.call("focus_world_position", pad)
	controller.call("_on_mission_dropship_card_set_lz_pressed", _craft_id)
	if not _check(controller.call("_place_lz_from_screen_position", view.call("world_to_screen_position", pad)), "Echtes Landepad gewaehlt"):
		await _finish(); return
	controller.call("_on_mission_dropship_card_drop_pressed", _craft_id)
	if not _check(await _wait(func(): return controller.call("_is_parked_campaign_dropship", _craft_id), 45000), "Schiff steht in Polisa"):
		await _finish(); return
	_flow.call("select_location_view_craft", "polisa", _craft_id)
	_flow.call("_refresh_singleplayer_services")
	var station: Node = _flow.get("_polisa_station_screen")
	if not _check(is_instance_valid(station), "Stationsmenue ist da"):
		await _finish(); return
	# Auftrag wartet, Chip fehlt: Verwaltung zeigt die Zeile, Hochladen ist gesperrt.
	jobs["satellite_recovery"]["status"] = "pending_upload"
	station.call("_select_page", "administration")
	station.call("refresh", _runtime.call("get_polisa_snapshot"))
	var row: Dictionary = {}
	for entry: Dictionary in Array(_runtime.call("get_polisa_snapshot").get("uploads", [])): row = entry
	_check(String(row.get("job_id", "")) == "satellite_recovery", "Verwaltung listet den wartenden Datenauftrag")
	# Chip ins Schiffslager, dann in Polisa hochladen.
	_runtime.call("_campaign_cargo", _craft_id, "satellite_chip", 1, "verwaltung:chip2")
	station.call("refresh", _runtime.call("get_polisa_snapshot"))
	var button: Button = station.find_child("AdminUpload_satellite_recovery", true, false) as Button
	_check(button != null and not button.disabled, "Chip im Schiff: Hochladen-Knopf in der Verwaltung anklickbar")
	station.call("_request", "campaign_upload", {"job_id": "satellite_recovery"})
	var after: Dictionary = _runtime.get("_campaign").call("get_campaign_snapshot")
	var status := String(Dictionary(Dictionary(after.get("jobs", {})).get("satellite_recovery", {})).get("status", ""))
	_check(status == "completed", "Hochladen in Polisa schliesst den Datenauftrag ab (Status %s)" % status)
	await _finish()

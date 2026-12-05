extends "res://scripts/tests/campaign_first_sortie_player_path_probe.gd"
## Usability M1 Paket D (05.12.2026): Messprobe und Bildbeleg im echten Kampagneneinsatz „Satellitenbergung“.
## Weg wie campaign_first_sortie_player_path_probe (Auftrag annehmen, Ziel, Abflug, Landung), dann:
##   D4  Kameragröße, Grenzen, Figurenhöhe und Weltbeschriftung in Bildschirmpixeln, fünf Mausradrasten hinein/heraus.
##   D5  Trupp aus dem Bild, Randzeiger lesen.
## Nur ohne --headless sinnvoll; Aufruf mit --resolution 1920x1080. Bilder nach SB_CAPTURE_DIR (Vorgabe: user://usability_d).
## Abschluss: USABILITY_D_CAPTURE passed=%d failed=%d

var _capture_dir := ""


func _shot(name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if image == null:
		print("CAPTURE_SKIPPED ", name)
		return
	var path := _capture_dir.path_join(name + ".png")
	image.save_png(path)
	print("CAPTURE ", path, " ", image.get_size())


func _measure(view: Node, controller: Node, tag: String) -> Dictionary:
	var camera := view.get("_camera") as Camera3D
	var anchor: Node2D = controller.call("_get_selection_anchor_for_fireteam", _team_id) as Node2D
	var result := {"tag": tag, "camera_size": float(view.call("get_camera_size")), "limit": float(view.call("get_camera_zoom_limit"))}
	if camera != null and anchor != null:
		var foot: Vector3 = view.call("_world_to_surface_3d_position", anchor.global_position, 0.0)
		# Figur 1,8 m im Feldmaßstab der Figuren (FIELD_SCALE.UNITS_PER_METER).
		var head: Vector3 = foot + Vector3(0.0, 1.8 * 1.1632, 0.0)
		var screen_scale := float(root.size.y) / maxf(float(view.call("_get_viewport_size").y), 1.0) if view.has_method("_get_viewport_size") else 1.0
		result["figure_px"] = absf(camera.unproject_position(foot).y - camera.unproject_position(head).y) * screen_scale
		# Weltbeschriftung (Label3D, font 18 x pixel_size 0.018) in Bildschirmpixeln.
		var label_world_height := 18.0 * 0.018
		result["label18_px"] = absf(camera.unproject_position(foot).y - camera.unproject_position(foot + Vector3(0.0, label_world_height, 0.0)).y) * screen_scale
	print("D4_MEASURE ", JSON.stringify(result))
	return result


func _wheel(view: Node, steps: int, zoom_in: bool) -> void:
	var map_center := Vector2(root.size) * Vector2(0.5, 0.45)
	for _i in range(steps):
		for pressed in [true, false]:
			var wheel := InputEventMouseButton.new()
			wheel.button_index = MOUSE_BUTTON_WHEEL_UP if zoom_in else MOUSE_BUTTON_WHEEL_DOWN
			wheel.pressed = pressed
			wheel.factor = 1.0
			wheel.position = map_center
			wheel.global_position = map_center
			Input.warp_mouse(map_center)
			root.push_input(wheel)
		await process_frame


func _run() -> void:
	_capture_dir = OS.get_environment("SB_CAPTURE_DIR")
	if _capture_dir.is_empty():
		_capture_dir = ProjectSettings.globalize_path("user://usability_d")
	DirAccess.make_dir_recursive_absolute(_capture_dir)
	Engine.time_scale = 4.0
	_configure_entry()
	_flow = FLOW.instantiate(); root.add_child(_flow)
	await process_frame
	_screen = _flow.get_node("HomebaseScreen"); _runtime = _flow.get("_singleplayer_runtime")
	var initial: Dictionary = _screen.call("get_operations_snapshot")
	_pilot_id = String(Dictionary(initial.get("selected_craft", {})).get("pilot_id", ""))
	# D8: Porträtpfade der Basisliste (homebase_screen._get_profile_portrait_path, wie explorable_homebase).
	var portrait_paths: Array[String] = []
	for person_id in ["campaign_leader", "campaign_pilot"]:
		var profile = Dictionary(_screen.get("_profiles_by_id")).get(person_id, null)
		var path := String(_screen.call("_get_profile_portrait_path", person_id))
		portrait_paths.append(path)
		print("D8_PORTRAIT %s name=%s id=%s path=%s -> %s" % [person_id, String(profile.get("display_name")) if profile != null else "-", String(profile.portrait_id) if profile != null else "-", String(profile.portrait_path) if profile != null else "-", path])
	_check(portrait_paths.size() == 2 and not portrait_paths[0].is_empty() and portrait_paths[0] != portrait_paths[1], "D8: Anja Voss und Tomas Ibarra haben in der Basisliste verschiedene Porträts")
	if DisplayServer.get_name() != "headless":
		Engine.time_scale = 1.0
		await create_timer(2.0).timeout
		await _shot("d8_basis_personen_1920")
		if OS.get_environment("SB_BASE_ONLY") == "1":
			print("USABILITY_D_CAPTURE passed=%d failed=%d" % [_passed, _failed])
			_flow.queue_free()
			await process_frame
			quit(1 if _failed else 0)
			return
		Engine.time_scale = 4.0
	if not await _prepare_initial_base(): await _finish(); return
	var operations: Dictionary = _screen.call("get_operations_snapshot")
	var craft: Dictionary = operations.selected_craft
	_craft_id = String(craft.id); _pilot_id = String(craft.pilot_id)
	_team_id = String(Array(craft.payload_fireteam_ids)[0])
	for team: Dictionary in Array(operations.fireteams):
		if String(team.id) == _team_id:
			for unit: Dictionary in Array(team.members): _crew_ids.append(String(unit.id))
	_check(_screen.call("request_operation", "accept_job", {"job_id": "satellite_recovery"}).get("ok", false), "Auftrag 1 annehmen")
	_check(_screen.call("request_operation", "select_destination", {"location_id": "satellite_crash", "job_id": "satellite_recovery"}).get("ok", false), "Ziel Absturzstelle waehlen")
	if not await _launch_and_land("satellite_recovery", MAP_PATH): await _finish(); return
	Engine.time_scale = 1.0
	var mission: Node = _flow.get("_active_mission")
	var controller: Node = mission.get_node("TacticalController")
	var view: Node = mission.get_node_or_null("Primary3DView")
	controller.call("_set_selected_fireteams", PackedStringArray([_team_id]), false)
	await create_timer(1.5).timeout
	var start := _measure(view, controller, "start")
	await _shot("d4_einsatz_start_1920")
	await _wheel(view, 5, true)
	await create_timer(0.3).timeout
	var zoomed_in := _measure(view, controller, "5_rasten_hinein")
	await _shot("d4_einsatz_5_rasten_hinein_1920")
	await _wheel(view, 10, false)
	await create_timer(0.3).timeout
	_measure(view, controller, "5_rasten_heraus_vom_start")
	view.call("focus_world_position", (controller.call("_get_selection_anchor_for_fireteam", _team_id) as Node2D).global_position)
	view.set("_camera_size", float(view.get("CAMERA_MIN_SIZE")) if view.get("CAMERA_MIN_SIZE") != null else 5.5)
	view.call("zoom_camera_by_factor_steps", 0.0)
	await create_timer(0.3).timeout
	var closest := _measure(view, controller, "naechste_stufe")
	await _shot("d4_einsatz_naechste_stufe_1920")
	print("D4_SUMMARY start=%.1f hinein=%.1f Aenderung=%.0f%% Figur start=%.1fpx naechste=%.1fpx Label18 start=%.1fpx naechste=%.1fpx" % [
		float(start.camera_size), float(zoomed_in.camera_size), 100.0 * (1.0 - float(zoomed_in.camera_size) / maxf(float(start.camera_size), 0.001)),
		float(start.get("figure_px", -1.0)), float(closest.get("figure_px", -1.0)), float(start.get("label18_px", -1.0)), float(closest.get("label18_px", -1.0))])
	# D5: Trupp aus dem Bild schieben und Randzeiger lesen.
	view.set("_camera_size", float(start.camera_size))
	var anchor: Node2D = controller.call("_get_selection_anchor_for_fireteam", _team_id) as Node2D
	view.call("focus_world_position", anchor.global_position + Vector2(-2400.0, -1400.0))
	await create_timer(0.5).timeout
	var shell := mission.get_node_or_null("TacticalUI/MissionShellHud")
	if shell != null:
		for arrow in Array(Dictionary(shell.call("situation_snapshot")).arrows):
			print("D5_ARROW ", arrow.text)
	await _shot("d5_randzeiger_1920")
	print("USABILITY_D_CAPTURE passed=%d failed=%d" % [_passed, _failed])
	if is_instance_valid(_flow):
		_flow.queue_free()
	await process_frame
	quit(1 if _failed else 0)

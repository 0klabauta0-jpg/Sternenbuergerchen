extends SceneTree
## Usability Mission 1, Paket D (05.12.2026), Task docs/tasks/USABILITY_M1_PAKET_D_2026_12_05.md.
## D5: Randzeiger nennt echte Meter (nicht 2D-Weltpixel), das Ziel misst ab dem Trupp, ein Klick auf den Randzeiger holt die Kamera.
## E4-Rest: Beim Stationsbesuch (polisa_visit) geben die Tasten 2, 3 und 4 keine Kampfbefehle; 1 bleibt.
## Aufruf: godot --headless --path . -s res://scripts/tests/usability_m1_paket_d_verifier.gd [-- d5|d4|d6|d9|d8]

const MISSION_SCENE_PATH := "res://scenes/tests/mission_reactivity_test.tscn"

var _checks := 0
var _failed: PackedStringArray = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	print("=== Usability M1 Paket D ===")
	var wanted := PackedStringArray(OS.get_cmdline_user_args())
	var all := wanted.is_empty()
	if all or wanted.has("d5"):
		await _check_d5()
	if all or wanted.has("d4"):
		await _check_d4()
	if all or wanted.has("karte"):
		await _check_objective_card(Vector2i(1920, 1080), true)
		await _check_objective_card(Vector2i(1280, 720), false)
	if all or wanted.has("e4tasten"):
		await _check_station_order_keys()
	for failure in _failed:
		print("FAIL: ", failure)
	print("=== RESULTS: %d passed, %d failed ===" % [_checks - _failed.size(), _failed.size()])
	quit(0 if _failed.is_empty() and _checks > 0 else 1)


func _frames(count: int) -> void:
	for _i in range(count):
		await process_frame


func _check(passed: bool, message: String) -> void:
	_checks += 1
	if passed:
		print("PASS: ", message)
	else:
		_failed.append(message)


func _number_in(text: String) -> int:
	var parts := text.split("·")
	if parts.size() < 2:
		return -1
	return int(parts[parts.size() - 1].strip_edges().trim_suffix("m").strip_edges())


func _check_d5() -> void:
	root.size = Vector2i(1920, 1080)
	var scene: Node = (load(MISSION_SCENE_PATH) as PackedScene).instantiate()
	root.add_child(scene)
	await _frames(20)
	await create_timer(0.3).timeout
	var controller: Node = scene.get_node("TacticalController")
	var shell := scene.get_node_or_null("TacticalUI/MissionShellHud") as Control
	var view: Node = scene.get_node_or_null("Primary3DView")
	_check(shell != null and view != null, "D5: Einsatzrahmen und 3D-Ansicht vorhanden")
	if shell == null or view == null:
		scene.queue_free()
		return
	var team_ids := PackedStringArray(controller.call("_get_displayable_fireteam_ids"))
	var team_id: String = team_ids[0] if not team_ids.is_empty() else ""
	var anchor: Node2D = controller.call("_get_selection_anchor_for_fireteam", team_id) as Node2D
	_check(anchor != null, "D5: Trupp %s hat einen Anker" % team_id)
	if anchor == null:
		scene.queue_free()
		return
	# Maßstab: ein Hexfeld in Metern (Feldmaßstab der Figuren).
	var step_world: Vector2 = anchor.global_position + Vector2(128.0, 0.0)
	var hex_metres: float = float(view.call("world_distance_metres", anchor.global_position, step_world)) if view.has_method("world_distance_metres") else -1.0
	print("INFO: 128 Weltpixel = %.2f m" % hex_metres)
	_check(hex_metres > 0.2 and hex_metres < 5.0, "D5: 3D-Ansicht rechnet Weltabstand in Meter um (128 px = %.2f m)" % hex_metres)
	# Trupp aus dem Bild schieben (wie mission_hud_o10_verifier).
	var offset := Vector2(-2400.0, -1400.0)
	view.call("focus_world_position", anchor.global_position + offset)
	await _frames(6)
	await create_timer(0.25).timeout
	var snapshot: Dictionary = shell.call("situation_snapshot")
	await _shot("d5_randzeiger_1920")
	var team_arrow: Dictionary = {}
	for arrow in Array(snapshot.arrows):
		if String(arrow.kind) == "fireteam" and String(arrow.id) == team_id:
			team_arrow = arrow
	_check(not team_arrow.is_empty(), "D5: Trupp außerhalb der Sicht hat einen Randzeiger")
	if not team_arrow.is_empty():
		var shown := _number_in(String(team_arrow.text))
		var raw_world := offset.length()
		var expected_metres: float = float(view.call("world_distance_metres", anchor.global_position, anchor.global_position + offset)) if view.has_method("world_distance_metres") else -1.0
		print("INFO: Schild „%s“, Rohabstand %.0f Weltpixel, erwartet etwa %.0f m" % [team_arrow.text, raw_world, expected_metres])
		_check(shown > 0 and shown < raw_world * 0.25, "D5: Schild nennt keine Weltpixel als Meter (%d gegen %.0f px)" % [shown, raw_world])
		_check(expected_metres > 0.0 and absf(float(shown) - expected_metres) <= maxf(3.0, expected_metres * 0.25), "D5: Schild-Meter passen zum Feldmaßstab (%d m, erwartet %.0f m)" % [shown, expected_metres])
		# Klick auf den Randzeiger holt die Kamera zum Trupp (vorhandener Fokusweg der Truppauswahl).
		var chip: Rect2 = Rect2(team_arrow.chip_rect)
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = true
		click.position = shell.get_global_transform_with_canvas() * chip.get_center()
		click.global_position = click.position
		root.push_input(click)
		var release := click.duplicate() as InputEventMouseButton
		release.pressed = false
		root.push_input(release)
		await _frames(6)
		await create_timer(0.25).timeout
		snapshot = shell.call("situation_snapshot")
		var still_off := false
		for arrow in Array(snapshot.arrows):
			if String(arrow.kind) == "fireteam" and String(arrow.id) == team_id:
				still_off = true
		_check(not still_off, "D5: Klick auf den Randzeiger holt den Trupp ins Bild")
	scene.queue_free()
	await _frames(3)


func _shot(name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var dir := OS.get_environment("SB_CAPTURE_DIR")
	if dir.is_empty():
		return
	var image := root.get_texture().get_image()
	if image != null:
		image.save_png(dir.path_join(name + ".png"))
		print("CAPTURE ", dir.path_join(name + ".png"), " ", image.get_size())


## Figurenhöhe (1,8 m) und eine Weltbeschriftung (font 18 x pixel_size 0.018) in Bildschirmpixeln bei der aktuellen Kamera.
func _measure(view: Node, anchor: Node2D, tag: String) -> Dictionary:
	var camera := view.get("_camera") as Camera3D
	var result := {"tag": tag, "camera_size": float(view.call("get_camera_size")), "limit": float(view.call("get_camera_zoom_limit"))}
	if camera != null and anchor != null:
		var foot: Vector3 = view.call("_world_to_surface_3d_position", anchor.global_position, 0.0)
		var sub_size := Vector2(view.call("_get_viewport_size"))
		var factor := float(root.size.y) / maxf(sub_size.y, 1.0)
		result["figure_px"] = absf(camera.unproject_position(foot).y - camera.unproject_position(foot + Vector3(0.0, 1.8 * 1.1632, 0.0)).y) * factor
		result["label18_px"] = absf(camera.unproject_position(foot).y - camera.unproject_position(foot + Vector3(0.0, 18.0 * 0.018, 0.0)).y) * factor
	print("D4_MEASURE ", JSON.stringify(result))
	return result


func _wheel(steps: int, zoom_in: bool) -> void:
	var at := Vector2(root.size) * Vector2(0.5, 0.45)
	for _i in range(steps):
		for pressed in [true, false]:
			var wheel := InputEventMouseButton.new()
			wheel.button_index = MOUSE_BUTTON_WHEEL_UP if zoom_in else MOUSE_BUTTON_WHEEL_DOWN
			wheel.pressed = pressed
			wheel.factor = 1.0
			wheel.position = at
			wheel.global_position = at
			root.push_input(wheel)
		await process_frame


func _check_d4() -> void:
	root.size = Vector2i(1920, 1080)
	var scene: Node = (load(MISSION_SCENE_PATH) as PackedScene).instantiate()
	root.add_child(scene)
	await _frames(20)
	await create_timer(0.5).timeout
	var controller: Node = scene.get_node("TacticalController")
	var view: Node = scene.get_node_or_null("Primary3DView")
	var team_ids := PackedStringArray(controller.call("_get_displayable_fireteam_ids"))
	var anchor: Node2D = controller.call("_get_selection_anchor_for_fireteam", team_ids[0]) as Node2D if not team_ids.is_empty() else null
	view.call("focus_world_position", anchor.global_position)
	await _frames(3)
	var start := _measure(view, anchor, "start")
	await _shot("d4_einsatz_start_1920")
	await _wheel(5, true)
	await _frames(3)
	var five_in := _measure(view, anchor, "5_rasten_hinein")
	await _wheel(30, true)
	await _frames(3)
	view.call("focus_world_position", anchor.global_position)
	await _frames(3)
	var closest := _measure(view, anchor, "naechste_stufe")
	await _shot("d4_einsatz_naechste_stufe_1920")
	await _wheel(60, false)
	await _frames(3)
	var farthest := _measure(view, anchor, "weiteste_stufe")
	print("D4_SUMMARY start=%.1f 5_hinein=%.1f (%.0f%%) naechste=%.1f weiteste=%.1f | Figur px: start %.1f, naechste %.1f, weiteste %.1f | Label18 px: start %.1f, naechste %.1f" % [
		float(start.camera_size), float(five_in.camera_size), 100.0 * (1.0 - float(five_in.camera_size) / maxf(float(start.camera_size), 0.001)),
		float(closest.camera_size), float(farthest.camera_size), float(start.get("figure_px", -1)), float(closest.get("figure_px", -1)), float(farthest.get("figure_px", -1)),
		float(start.get("label18_px", -1)), float(closest.get("label18_px", -1))])
	# Mindestschrift Weltbeschriftung: echte Label3D aus _add_label3d bei Kampagnenstart (60) und weitester Stufe.
	var label_root := Node3D.new()
	view.get("_world_root").add_child(label_root)
	var probe_label: Label3D = view.call("_add_label3d", label_root, "Probe", Vector3.ZERO, "D4ProbeLabel", Color.WHITE, 18)
	for size in [60.0, float(farthest.camera_size)]:
		view.set("_camera_size", size)
		view.call("_update_camera_transform")
		await _frames(2)
		var measured := _measure(view, anchor, "label_%d" % int(size))
		var label_px := float(measured.get("label18_px", 0.0)) * probe_label.pixel_size / 0.018
		if is_equal_approx(size, 60.0):
			view.call("focus_world_position", anchor.global_position)
			await _frames(3)
			await _shot("d4_kameragroesse60_wie_kampagnenstart_1920")
		_check(label_px >= 13.0, "D4: Weltbeschriftung (18) bei Kameragröße %.0f mindestens 13 px (%.1f px)" % [size, label_px])
	label_root.queue_free()
	_check(float(five_in.camera_size) < float(start.camera_size) * 0.6, "D4: fünf Mausradrasten zoomen deutlich (%.1f -> %.1f)" % [float(start.camera_size), float(five_in.camera_size)])
	_check(float(closest.get("figure_px", 0.0)) >= 60.0, "D4: nächste Stufe zeigt Figuren mindestens 60 px hoch (%.1f px)" % float(closest.get("figure_px", 0.0)))
	scene.queue_free()
	await _frames(3)


const CARD_SCRIPT := "res://scripts/ui/mission_context_cursor.gd"
const HUD_PANELS := ["TacticalUI/TacticalEventLogPanel", "TacticalUI/FireteamMiniPanel", "TacticalUI/BottomDock", "TacticalUI/MissionIdentityPanel", "TacticalUI/MissionDropshipPanel", "TacticalUI/MissionShellHud/EinsatzKopfzeile"]


func _visible_card(scene: Node) -> PanelContainer:
	var cursor := scene.get_node_or_null("TacticalController/MissionContextCursor")
	var card := cursor.get("_objective_panel") as PanelContainer if cursor != null else null
	if card != null:
		# Im Testeinsatz gibt es keine Satellitendaten: Karte mit dem Kampagnentext zeigen und den vorhandenen Platzierungsweg rufen.
		cursor.set_process(false)
		(cursor.get("_objective_text") as Label).text = "Daten sichern: annähern, dann Linksklick auf den Marker.
Vom begehbaren Nachbarfeld bedienen. Nicht auf das Wrack laufen."
		card.show()
		if cursor.has_method("place_objective_panel"):
			cursor.call("place_objective_panel")
	return card


func _screen_rect(control: Control) -> Rect2:
	return control.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, control.size)


## Zusatz Auftragskarte (05.12.2026): Standardplatz rechts ohne Überdeckung, Ziehen an der Kopfleiste, Position für die Sitzung, ins Bild geklemmt.
func _check_objective_card(window_size: Vector2i, deep: bool) -> void:
	var p := "Karte %dx%d: " % [window_size.x, window_size.y]
	root.size = window_size
	var script: GDScript = load(CARD_SCRIPT)
	if script.get("objective_user_position") != null:
		script.set("objective_user_position", Vector2.INF)
	var scene: Node = (load(MISSION_SCENE_PATH) as PackedScene).instantiate()
	root.add_child(scene)
	await _frames(20)
	await create_timer(0.3).timeout
	var card := _visible_card(scene)
	await _frames(3)
	_check(card != null and card.visible, p + "Auftragskarte sichtbar")
	if card == null:
		scene.queue_free()
		return
	var rect := _screen_rect(card)
	var view := scene.get_viewport().get_visible_rect()
	_check(rect.get_center().x > view.size.x * 0.6, p + "Standardplatz rechts (%s)" % rect)
	_check(view.encloses(rect), p + "Karte liegt im Fenster (%s)" % rect)
	var covered: PackedStringArray = []
	for path in HUD_PANELS:
		var panel := scene.get_node_or_null(path) as Control
		if panel != null and panel.is_visible_in_tree() and _screen_rect(panel).intersects(rect):
			covered.append("%s %s" % [path.get_file(), _screen_rect(panel)])
	_check(covered.is_empty(), p + "Karte verdeckt keine HUD-Karte und nicht die Kopfzeile: " + ", ".join(covered))
	await _shot("karte_standard_%dx%d" % [window_size.x, window_size.y])
	if deep:
		var handle := card.find_child("ObjectiveDragHandle", true, false) as Control
		_check(handle != null, p + "Kopfleiste zum Ziehen vorhanden")
		if handle != null:
			var start := card.position
			var from := handle.get_global_rect().get_center()
			var press := InputEventMouseButton.new()
			press.button_index = MOUSE_BUTTON_LEFT
			press.pressed = true
			press.position = from
			press.global_position = from
			root.push_input(press)
			await _frames(1)
			var motion := InputEventMouseMotion.new()
			motion.position = from + Vector2(-300.0, 120.0)
			motion.global_position = motion.position
			motion.relative = Vector2(-300.0, 120.0)
			motion.button_mask = MOUSE_BUTTON_MASK_LEFT
			root.push_input(motion)
			await _frames(1)
			var release := press.duplicate() as InputEventMouseButton
			release.pressed = false
			release.position = motion.position
			release.global_position = motion.position
			root.push_input(release)
			await _frames(3)
			var cursor := scene.get_node("TacticalController/MissionContextCursor")
			cursor.call("place_objective_panel")
			await _frames(2)
			_check(card.position.distance_to(start + Vector2(-300.0, 120.0)) <= 2.0, p + "Ziehen an der Kopfleiste verschiebt die Karte (%s -> %s)" % [start, card.position])
	else:
		# Gemerkte Position (aus größerem Fenster) wird ins Bild geklemmt.
		script.set("objective_user_position", Vector2(5000.0, 5000.0))
		scene.get_node("TacticalController/MissionContextCursor").call("place_objective_panel")
		await _frames(2)
		var clamped := _screen_rect(card)
		_check(view.encloses(clamped) and absf(clamped.end.x - view.size.x) <= 1.0, p + "gemerkte Position außerhalb wird ins Fenster geklemmt (%s)" % clamped)
	var remembered = script.get("objective_user_position")
	scene.queue_free()
	await _frames(3)
	if deep:
		_check(remembered is Vector2 and Vector2(remembered).is_finite(), p + "gezogene Position bleibt für die Sitzung gemerkt (%s)" % str(remembered))


func _order_key(controller: Node, keycode: Key) -> String:
	controller.set("_last_command_text", "PRUEFMARKE")
	var key := InputEventKey.new()
	key.physical_keycode = keycode
	key.keycode = keycode
	key.pressed = true
	controller.call("_unhandled_input", key)
	return String(controller.get("_last_command_text"))


## E4-Rest: Tasten 2/3/4 folgen den ausgeblendeten Kampfknöpfen (gleiches Szenarioflag wie Paket E).
func _check_station_order_keys() -> void:
	var scene: Node = (load(MISSION_SCENE_PATH) as PackedScene).instantiate()
	root.add_child(scene)
	await _frames(20)
	var controller: Node = scene.get_node("TacticalController")
	var team_ids := PackedStringArray(controller.call("_get_displayable_fireteam_ids"))
	controller.call("_set_selected_fireteams", PackedStringArray([team_ids[0]]), false)
	await _frames(2)
	var combat_defend := _order_key(controller, KEY_2)
	_check(combat_defend != "PRUEFMARKE", "E4-Rest: im Kampfeinsatz gibt Taste 2 einen Befehl (%s)" % combat_defend)
	scene.set_meta("campaign_ground_pilot_id", "pruef_pilot")
	scene.set_meta("singleplayer_mission_identity", {"scenario_id": "polisa_visit"})
	for spec in [[KEY_2, "2"], [KEY_3, "3"], [KEY_4, "4"]]:
		var text := _order_key(controller, spec[0])
		_check(text == "PRUEFMARKE", "E4-Rest: auf der Station gibt Taste %s keinen Kampfbefehl (%s)" % [spec[1], text])
	var move := _order_key(controller, KEY_1)
	_check(move != "PRUEFMARKE", "E4-Rest: auf der Station bleibt Taste 1 Bewegen (%s)" % move)
	scene.queue_free()
	await _frames(2)

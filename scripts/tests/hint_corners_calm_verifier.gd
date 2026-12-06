extends SceneTree
## Eckwinkel als Hinweisziel blinken nicht (Playtest 06.12.2026, "Das nervt voll"): Die vier Amber-Ecken um das Fach
## "Primaer" (Hinweis "Hier per Drag and Drop ausruesten") blenden einmal in ~0,3 s ein und stehen danach still:
## kein _process, kein Tween, keine Alpha- oder Skalierungsaenderung. Gilt zentral fuer campaign_hint_arrow (Eckmodus)
## und UiSelectionCorners.appear_once (Leisteneintrag als Hinweisziel). Der Hinweis selbst bleibt.
## Start: godot_console.exe --headless --path . -s res://scripts/tests/hint_corners_calm_verifier.gd

const CORNERS := preload("res://scripts/ui/components/ui_selection_corners.gd")

var passed := 0
var failed := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, label: String) -> bool:
	if ok:
		passed += 1
		print("PASS: ", label)
	else:
		failed += 1
		print("FAIL: ", label)
	return ok


func _settle(frames: int) -> void:
	for i in frames:
		await process_frame


func _run() -> void:
	create_timer(180.0).timeout.connect(func() -> void:
		print("FAIL: Zeitlimit 180 s erreicht")
		quit(2))
	root.size = Vector2i(1280, 720)
	load("res://scripts/meta/game_start_contract.gd").request_start(self, "campaign", "new")
	var flow: Node = load("res://scenes/meta/meta_layer_test.tscn").instantiate()
	root.add_child(flow)
	await _settle(40)
	for node in root.find_children("*", "", true, false):
		var script: Script = node.get_script()
		if script != null and script.resource_path.ends_with("campaign_intro_cards.gd"):
			node.call("skip")
	var screen: Control = flow.get_node("HomebaseScreen")
	_check(bool(screen.call("request_operation", "accept_job", {"job_id": "satellite_recovery"}).get("ok", false)), "Auftrag satellite_recovery angenommen")
	var presenter: Control = screen.get("_operations_presenter")
	screen.call("request_operation", "navigate", {"mode": "base"})
	await _settle(6)
	presenter.call("set_nav_collapsed", false)
	((presenter.get("_shell_rail") as Control).call("entry_button", "personnel") as Button).pressed.emit()
	await _settle(2)
	screen.call("request_operation", "focus_unit", {"unit_id": "campaign_leader"})
	await _settle(10)
	var arrow: Control = null
	for node in root.find_children("*", "", true, false):
		var script: Script = node.get_script()
		if script != null and script.resource_path.ends_with("campaign_hint_arrow.gd"):
			arrow = node
	if not _check(arrow != null, "Hinweispfeil vorhanden"):
		_finish(flow)
		return
	_check(String(arrow.get("_text")) == "Hier per Drag and Drop ausrüsten", "Hinweis 'Hier per Drag and Drop ausrüsten' bleibt")
	_check(bool(arrow.call("is_corner_mode")), "Hinweis zeigt Eckwinkel am Fach Primaer")
	# Einmaliges Einblenden: neu zeigen (wie beim Oeffnen) und die ersten Bilder messen.
	arrow.call("hide_arrow")
	var first_alpha := -1.0
	for i in 30:
		await process_frame
		if bool(arrow.call("is_corner_mode")):
			first_alpha = float(arrow.call("get_corners_alpha"))
			break
	_check(first_alpha >= 0.0 and first_alpha < 1.0, "Eckwinkel blenden ein (erste Deckkraft %.2f < 1)" % first_alpha)
	_check(bool(arrow.is_processing()), "waehrend des Einblendens wird nachgezeichnet")
	await create_timer(0.45).timeout
	await _settle(2)
	_check(is_equal_approx(float(arrow.call("get_corners_alpha")), 1.0), "nach 0,45 s volle Deckkraft")
	_check(not arrow.is_processing(), "nach dem Einblenden kein _process (kein Neuzeichnen je Bild)")
	await _check_still(arrow, "Hinweispfeil-Ecken")
	_check(bool(arrow.call("is_corner_mode")), "Eckwinkel bleiben stehen (Hinweis nicht verschwunden)")
	# Leisteneintrag als Hinweisziel (UiSelectionCorners).
	var host := Control.new()
	host.size = Vector2(120, 30)
	root.add_child(host)
	var corners: Control = CORNERS.new().configure(10, 2, 3).attach(host).appear_once()
	await process_frame
	_check(corners.modulate.a < 1.0, "Leisten-Ecken blenden ein (Deckkraft %.2f)" % corners.modulate.a)
	await create_timer(0.45).timeout
	await _settle(2)
	_check(is_equal_approx(corners.modulate.a, 1.0), "Leisten-Ecken nach 0,45 s voll sichtbar")
	await _check_still(corners, "Leisten-Ecken")
	host.queue_free()
	_finish(flow)


## Eine Sekunde lang: keine laufende Bewegung (UiMotion), keine Alpha- oder Skalierungsaenderung.
func _check_still(control: Control, label: String) -> void:
	var alpha := control.modulate.a * control.self_modulate.a
	var scale := control.scale
	var draw_alpha := float(control.call("get_corners_alpha")) if control.has_method("get_corners_alpha") else alpha
	var changed := false
	for i in 20:
		await create_timer(0.05).timeout
		var now_draw := float(control.call("get_corners_alpha")) if control.has_method("get_corners_alpha") else control.modulate.a
		if not is_equal_approx(control.modulate.a * control.self_modulate.a, alpha) or control.scale != scale or not is_equal_approx(now_draw, draw_alpha) or UiMotion.is_moving(control):
			changed = true
	_check(not changed, "%s: 1 s ohne Alpha-/Skalierungsanimation und ohne laufenden Tween" % label)


func _finish(flow: Node) -> void:
	flow.queue_free()
	await process_frame
	print("=== RESULTS: %d passed, %d failed ===" % [passed, failed])
	quit(1 if failed else 0)

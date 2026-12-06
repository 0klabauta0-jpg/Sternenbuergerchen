extends SceneTree
## HUD-Durchgänge im Einsatz günstiger (06.12.2026, Task docs/tasks/HUD_DURCHGANG_KOSTEN_2026_12_06.md).
## Kopflos, echte Einsatzszene mit nativem HUD:
##   A  Der Knopfvertrag des Truppfelds läuft je Durchgang einmal statt dreimal; das Ergebnis ist dasselbe.
##   B  Der periodische leichte Durchgang baut die verborgenen Quelllabel (Befehl, Trupp-Status) nicht.
##   C  Befehls-Leichtdurchgang und schwerer Durchgang bauen sie weiter; ein offenes Detailfenster oder ein sichtbares Label ebenso.
## Aufruf: godot --headless --path . -s res://scripts/tests/hud_durchgang_kosten_verifier.gd
## Abschluss: === RESULTS: N passed, M failed ===

const SCENE := preload("res://scenes/tests/mission_reactivity_test.tscn")
const STALE := "VERALTET_PRUEFWERT"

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


func _guard(controller: Node) -> Dictionary:
	return Dictionary(controller.call("get_hud_pass_cost_guard_snapshot"))


func _button_state(controller: Node) -> Array:
	var vbox := controller.get_node_or_null(NodePath(String(controller.get("FIRETEAM_INFO_VBOX_PATH"))))
	var out: Array = []
	if vbox == null:
		return out
	for node in vbox.find_children("*", "Button", true, false):
		var button := node as Button
		var styles: Array = []
		for style_name in ["normal", "hover", "pressed", "disabled"]:
			var box := button.get_theme_stylebox(style_name)
			styles.append(box.get_class() + ":" + (str((box as StyleBoxFlat).bg_color) if box is StyleBoxFlat else ""))
		out.append([String(button.name), button.text, button.tooltip_text, button.disabled, button.visible, button.custom_minimum_size,
			button.get_theme_color("font_color"), button.get_theme_font_size("font_size"), styles])
	return out


func _periodic_light(controller: Node) -> void:
	# Wie _process: der periodische leichte Durchgang ist markiert.
	controller.set("_periodic_light_hud_pass_active", true)
	controller.call("_update_ui", false, false)
	controller.set("_periodic_light_hud_pass_active", false)


func _run() -> void:
	root.size = Vector2i(1920, 1080)
	var scene := SCENE.instantiate()
	root.add_child(scene)
	for _frame in range(16):
		await process_frame
	var controller := scene.get_node("TacticalController")
	var feedback := controller.get_node_or_null(NodePath(String(controller.get("command_feedback_label_path")))) as Label
	var status := controller.get_node_or_null(NodePath(String(controller.get("FIRETEAM_STATUS_LABEL_PATH")))) as Label
	if not _check(feedback != null and status != null and not feedback.is_visible_in_tree() and not status.is_visible_in_tree(), "Ausgangslage: Befehls- und Trupp-Statuslabel sind im nativen HUD verborgen"):
		print("=== RESULTS: %d passed, %d failed ===" % [passed, failed])
		quit(1)
		return

	# A: ein leichter Durchgang wendet den Knopfvertrag genau einmal an.
	var before := _guard(controller)
	controller.call("_update_ui", false, false)
	var after := _guard(controller)
	var applied := int(after.fireteam_button_contract_apply_count) - int(before.fireteam_button_contract_apply_count)
	var batched := int(after.fireteam_button_contract_batched_skip_count) - int(before.fireteam_button_contract_batched_skip_count)
	_check(applied == 1, "A: Knopfvertrag je leichtem Durchgang einmal angewendet (%d)" % applied)
	_check(batched >= 2, "A: die früheren Zwischenanwendungen sind gebündelt (%d)" % batched)
	var batched_state := _button_state(controller)
	controller.call("_apply_fireteam_panel_action_button_contract")
	_check(not batched_state.is_empty() and _button_state(controller) == batched_state, "A: zusätzliche Einzelanwendung ändert nichts mehr (Endzustand gleich, %d Knöpfe)" % batched_state.size())
	before = _guard(controller)
	controller.call("_update_ui", true, true)
	after = _guard(controller)
	_check(int(after.fireteam_button_contract_apply_count) - int(before.fireteam_button_contract_apply_count) == 1, "A: auch der schwere Durchgang wendet ihn einmal an")
	before = _guard(controller)
	controller.call("_refresh_fireteam_status_panel")
	after = _guard(controller)
	_check(int(after.fireteam_button_contract_apply_count) - int(before.fireteam_button_contract_apply_count) == 1, "A: Truppfeld-Auffrischung außerhalb eines Durchgangs wendet ihn einmal an")

	# B: periodischer leichter Durchgang lässt verborgene Quelllabel unangetastet.
	feedback.text = STALE
	status.text = STALE
	before = _guard(controller)
	_periodic_light(controller)
	after = _guard(controller)
	_check(feedback.text == STALE and status.text == STALE, "B: periodischer leichter Durchgang baut verborgene Quelltexte nicht")
	_check(int(after.hidden_hud_source_text_skip_count) - int(before.hidden_hud_source_text_skip_count) == 2, "B: beide Auslassungen gezählt")

	# C: Befehls-Leichtdurchgang (unmarkiert) zeigt die Rückmeldung sofort (R4-Vertrag).
	var original_command: String = controller.get("_last_command_text")
	controller.set("_last_command_text", "SCHRITT2_BEFEHL_SOFORT")
	controller.call("_update_ui", false, false)
	_check(feedback.text.contains("SCHRITT2_BEFEHL_SOFORT") and status.text != STALE, "C: Befehls-Leichtdurchgang baut Befehls- und Statustext sofort")
	controller.set("_last_command_text", original_command)

	# C: schwerer Durchgang baut sie.
	controller.call("_update_ui", true, true)
	_check(feedback.text != STALE and not feedback.text.is_empty(), "C: schwerer Durchgang baut den Befehlstext")
	_check(status.text != STALE, "C: schwerer Durchgang baut den Trupp-Status")

	# C: offenes Detailfenster lässt auch den leichten Durchgang bauen.
	var popup := controller.get_node_or_null("../TacticalUI/A5TeamDetailsPopup") as Window
	if _check(popup != null, "C: Detailfenster des nativen HUD vorhanden"):
		feedback.text = STALE
		status.text = STALE
		popup.visible = true
		_periodic_light(controller)
		_check(feedback.text != STALE and status.text != STALE, "C: bei offenem Detailfenster baut der leichte Durchgang die Quellen")
		popup.visible = false

	# C: ein sichtbares Label wird im leichten Durchgang gebaut.
	status.text = STALE
	status.visible = true
	var visible_now := status.is_visible_in_tree()
	_periodic_light(controller)
	if visible_now:
		_check(status.text != STALE, "C: sichtbares Trupp-Statuslabel wird im leichten Durchgang gebaut")
	status.visible = false

	scene.queue_free()
	await process_frame
	print("=== RESULTS: %d passed, %d failed ===" % [passed, failed])
	quit(1 if failed else 0)

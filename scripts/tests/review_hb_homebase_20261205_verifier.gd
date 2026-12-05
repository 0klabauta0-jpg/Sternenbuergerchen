extends SceneTree
## Code-Review 04.12., Gruppe HB (Heimatbasis): je Befund eine Pruefung in einer echten Kampagnen-Basis.
## HB2 Hinweis-Gedaechtnis gilt nur fuer eine Kampagne, HB3 Pilot eines anderen Schiffs wird abgelehnt,
## HB4 Hinweisflaechen: kein Abstieg in Unsichtbares, nichts bei ausgeschalteten Hinweisen, HB5 Schiffskarte zaehlt wie die Sitzregel,
## HB6 Schiffsschild zeichnet einmal, HB7 Charakterblatt merkt sich das Lager, HB8 Auftragszeile setzt Farben nur bei Wechsel.
const HINT_ARROWS: GDScript = preload("res://scripts/meta/campaign_hint_arrows.gd")
const JOB_BOARD: GDScript = preload("res://scripts/meta/singleplayer_job_board_presenter.gd")

var passed := 0
var failed := 0


func check(ok: bool, label: String) -> bool:
	if ok:
		passed += 1
		print("PASS: ", label)
	else:
		failed += 1
		print("FAIL: ", label)
	return ok


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	root.size = Vector2i(1920, 1080)
	_hb8()
	load("res://scripts/meta/game_start_contract.gd").request_start(self, "campaign", "new")
	var flow: Node = load("res://scenes/meta/meta_layer_test.tscn").instantiate()
	root.add_child(flow)
	for i in 30:
		await process_frame
	var screen: Node = flow.get_node_or_null("HomebaseScreen")
	if screen == null:
		check(false, "Kampagnen-Basis mit Bildschirm steht")
	else:
		_hb2(flow)
		await _hb4(flow)
		_hb5(screen)
		_hb6(flow)
		await _hb7(screen)
		_hb3(screen)
	flow.queue_free()
	for i in 3:
		await process_frame
	print("=== RESULTS: %d passed, %d failed ===" % [passed, failed])
	quit(1 if failed > 0 else 0)


func _hb2(flow: Node) -> void:
	var tutorial: Node = flow.get("_campaign_tutorial")
	if not is_instance_valid(tutorial):
		check(false, "HB2 Kampagnen-Hilfe ist da")
		return
	HINT_ARROWS._dismissed["hb2_probe"] = true
	HINT_ARROWS._passed_once["hb2_probe"] = true
	# configure() laeuft einmal je Kampagnen-Szene: neue Kampagne und jedes Laden bauen die Szene neu.
	tutorial.call("configure", flow.get("_singleplayer_runtime"), flow)
	check(not HINT_ARROWS._dismissed.has("hb2_probe") and not HINT_ARROWS._passed_once.has("hb2_probe"), "HB2 neue Kampagnen-Szene vergisst verstandene Karten und einmalige Schritte")


func _hb4(flow: Node) -> void:
	var tutorial: Node = flow.get("_campaign_tutorial")
	if not is_instance_valid(tutorial):
		check(false, "HB4 Kampagnen-Hilfe ist da")
		return
	var host := Control.new()
	host.size = Vector2(400, 400)
	root.add_child(host)
	var hidden := Control.new()
	hidden.visible = false
	host.add_child(hidden)
	for i in 40:
		var label := Label.new()
		label.text = "Probe %d" % i
		hidden.add_child(label)
	tutorial.set("_avoid_scan_nodes", 0)
	var rects: Array[Rect2] = []
	tutorial.call("_append_text_rects", host, rects)
	var visited: Variant = tutorial.get("_avoid_scan_nodes")
	print("HB4_SCAN visited=", visited, " rects=", rects.size())
	check(visited != null and int(visited) <= 2 and rects.is_empty(), "HB4 unsichtbare Teilbaeume werden nicht betreten")
	host.queue_free()
	await process_frame
	var hints: Object = tutorial.get("_hint_arrows")
	var arrow: Object = tutorial.get("_hint_arrow")
	hints.call("set_enabled", false)
	arrow.set("avoid_rects", [Rect2(1, 1, 5, 5)] as Array[Rect2])
	tutorial.set("_avoid_msec", 0)
	tutorial.call("_refresh_arrow_avoid")
	var avoid: Array = arrow.get("avoid_rects")
	print("HB4_DISABLED avoid=", avoid.size())
	check(avoid.is_empty(), "HB4 ausgeschaltete Hinweise rechnen keine Ausweichflaechen")
	hints.call("set_enabled", true)


func _hb5(screen: Node) -> void:
	var presenter: Node = screen.get("_operations_presenter")
	var side: Node = presenter.get("_shell_side") if presenter != null else null
	if side == null:
		check(false, "HB5 rechte Spalte mit Schiffskarten ist da")
		return
	var ids: Array = ["p", "a", "b", "c", "d", "e", "f", "g"]
	var craft := {"id": "hb5_probe", "name": "Probe", "status": "", "away": false, "crew_capacity": 8, "model_id": "cutlass",
		"pilot_id": "p", "passenger_count": 7, "payload_unit_ids": ids.slice(1), "gunner_id": "g"}
	presenter.set("_ships_signature", "")
	presenter.call("_update_shell_ships", {"crafts": [craft]}, {})
	var card: Node = side.call("ship_card", "hb5_probe")
	var texts: Array = []
	if card != null:
		for label: Node in card.find_children("*", "Label", true, false):
			texts.append((label as Label).text)
	print("HB5_TEXTS ", texts)
	check(texts.any(func(t: String) -> bool: return t.contains("6 / 6")) and not texts.any(func(t: String) -> bool: return t.contains("7 / 6")), "HB5 Schiffskarte zaehlt den Turmschuetzen nicht als Passagier")


func _hb6(flow: Node) -> void:
	var signs: Array = flow.find_children("ShipSignView", "SubViewport", true, false)
	print("HB6_SIGNS ", signs.size())
	var all_once: bool = not signs.is_empty()
	for sign: Node in signs:
		if (sign as SubViewport).render_target_update_mode == SubViewport.UPDATE_ALWAYS:
			all_once = false
	check(all_once, "HB6 Schiffsschilder zeichnen nicht jedes Bild neu")


func _hb7(screen: Node) -> void:
	var presenter: Node = screen.get("_operations_presenter")
	var profiles: Dictionary = screen.get("_profiles_by_id")
	if presenter == null or profiles.is_empty():
		check(false, "HB7 Personal fuer das Charakterblatt ist da")
		return
	var unit_id: String = String(profiles.keys()[0])
	screen.call("_on_compact_card_open_requested", unit_id, profiles[unit_id], "")
	for i in 3:
		await process_frame
	presenter.call("_sync_sheet_overlay")
	var popup: Node = screen.get_node_or_null("CharacterSheetPopup")
	var inventory: Control = popup.find_child("CharacterInventoryScroll", true, false) as Control if popup != null else null
	if not check(inventory != null and bool(presenter.call("_character_sheet_visible")), "HB7 Charakterblatt mit Lager ist offen"):
		return
	var wanted: bool = inventory.visible
	# Umbenennen: eine erneute Namenssuche faende das Lager nicht mehr; der gemerkte Knoten wird weiter abgeglichen.
	inventory.name = "HB7Renamed"
	inventory.visible = not wanted
	presenter.call("_sync_sheet_overlay")
	check(inventory.visible == wanted, "HB7 offenes Blatt sucht das Lager nicht in jedem Bild neu")
	inventory.name = "CharacterInventoryScroll"
	presenter.call("_close_character_sheet_if_open")


func _hb3(screen: Node) -> void:
	var crafts: Array = screen.call("_get_visible_homebase_aircraft_definitions")
	if crafts.is_empty():
		check(false, "HB3 ein Schiff steht an der Basis")
		return
	var craft_id: String = String(Dictionary(crafts[0]).get("craft_id", ""))
	var own_pilot: String = String(screen.call("_get_assigned_pilot_id", craft_id))
	var profiles: Dictionary = screen.get("_profiles_by_id")
	var probe: String = ""
	for id: Variant in profiles.keys():
		if String(id) != own_pilot and String(screen.call("_find_assigned_craft_for_unit", String(id))).is_empty():
			probe = String(id)
			break
	if probe.is_empty():
		check(false, "HB3 freie Person gefunden")
		return
	# Die Person wird Pilotin eines zweiten Schiffs an der Basis (ohne Ortseintrag gilt "homebase").
	var manager: Object = screen.get("_aircraft_manager")
	manager.call("assign_pilot", "hb3_other_craft", probe)
	var result: Dictionary = screen.call("request_operation", "board_person", {"craft_id": craft_id, "unit_id": probe, "seat": "passenger"})
	print("HB3_RESULT ", result)
	check(not bool(result.get("ok", false)) and String(result.get("reason", "")) == "pilot_of_other_craft", "HB3 Pilot eines anderen Schiffs steigt nicht als Passagier ein")
	check(String(screen.call("_find_assigned_craft_for_unit", probe)) == "hb3_other_craft", "HB3 Pilotenzuordnung bleibt unveraendert")
	manager.call("clear_assigned_pilot", "hb3_other_craft")


func _hb8() -> void:
	var board: Node = JOB_BOARD.new()
	root.add_child(board)
	var line := Button.new()
	board.add_child(line)
	board.call("_build_card_row", line)
	var spec := {"title": "Probe", "sub": "Unterzeile", "reason": "", "price": "10 Cr", "locked": false}
	board.call("_set_row", line, spec)
	var title := line.find_child("Title", true, false) as Label
	var marker := Color(0.1, 0.9, 0.2)
	title.add_theme_color_override("font_color", marker)
	board.call("_set_row", line, spec)
	check(title.get_theme_color("font_color") == marker, "HB8 gleiche Sperre setzt die Farben nicht erneut")
	spec["locked"] = true
	board.call("_set_row", line, spec)
	check(title.get_theme_color("font_color") == UiTokens.TEXT_DISABLED, "HB8 Wechsel der Sperre setzt die Farbe")
	board.queue_free()

extends SceneTree
## Pakete O5d und O10 (30.11.2026): Einsatz im Rahmen. Prüft im echten Einsatz (mission_reactivity_test.tscn) bei 1920x1080 und 1280x720:
## Kopfzeile und Leiste (gleicher Baustein wie in der Basis), alte Navigation nur unsichtbar und über die Leiste bedienbar,
## Karten links/oben rücken um Leiste und Kopfzeile, Zustand je Person (Gesundheit, Magazine, Verbluten aus dem Zustand),
## Tastenkappen an allen Befehlskacheln mit Taste, Meldungen in drei Stufen, Weglinie und Zielmarke bei Befehl, Randpfeile,
## Knopftext passt in den Knopf, nichts ragt aus dem Bild, die Kartenmitte bleibt frei für Klicks.

const MISSION_SCENE := preload("res://scenes/tests/mission_reactivity_test.tscn")
const LAYOUT := preload("res://scripts/meta/drop_light_layout_contract.gd")
const RAIL := preload("res://scripts/ui/shell/ui_shell_rail.gd")
const HEADER := preload("res://scripts/ui/shell/ui_shell_header.gd")
const SHELL := preload("res://scripts/ui/mission_shell_hud.gd")
const A5 := preload("res://scripts/ui/mission_a5_hud_layout.gd")
const BLEEDOUT := preload("res://scripts/combat/bleedout_stages.gd")
const GRID_PATH := "TacticalUI/BottomDock/BottomMargin/BottomRow/CommandPanel/CommandMargin/CommandScroll/CommandVBox/CommandGrid"
const TEAM_PATH := "TacticalUI/BottomDock/BottomMargin/BottomRow/FireteamPanel"
const NAV_ROW := "TacticalUI/TopNavPanel/NavMargin/NavRow/"

var _checks := 0
var _failed: PackedStringArray = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	print("=== Mission HUD O5d/O10 ===")
	await _check_mission(Vector2i(1920, 1080), true)
	await _check_mission(Vector2i(1280, 720), false)
	for failure in _failed:
		print("FAIL: ", failure)
	print("mission_hud_o10: %d checks, %d failures" % [_checks, _failed.size()])
	if _failed.is_empty():
		print("PASS: mission_hud_o10")
	quit(0 if _failed.is_empty() else 1)


func _frames(count: int) -> void:
	for _i in range(count):
		await process_frame


func _check_mission(window_size: Vector2i, deep: bool) -> void:
	root.size = window_size
	RAIL.shared_collapsed = true
	var scene: Node = MISSION_SCENE.instantiate()
	root.add_child(scene)
	await _frames(20)
	var p := "%dx%d: " % [window_size.x, window_size.y]
	var viewport_rect := scene.get_viewport().get_visible_rect()
	var controller: Node = scene.get_node("TacticalController")
	var layer := scene.get_node("TacticalUI") as CanvasLayer
	var shell := layer.get_node_or_null("MissionShellHud") as Control
	_check(shell != null, p + "Einsatz-Rahmen ist angelegt")
	if shell == null:
		scene.queue_free()
		await _frames(2)
		return
	await create_timer(0.3).timeout
	# --- O5d: Kopfzeile und Leiste
	var header := shell.call("header") as Control
	var rail := shell.call("rail") as Control
	_check(header != null and header.get_script() == HEADER, p + "Kopfzeile ist der Baustein UiShellHeader")
	_check(rail != null and rail.get_script() == RAIL, p + "Leiste ist der Baustein UiShellRail (wie in der Basis)")
	var header_rect := header.get_global_rect()
	_check(is_equal_approx(header_rect.position.y, 0.0) and absf(header_rect.size.y - float(HEADER.HEIGHT)) <= 1.0 and absf(header_rect.size.x - viewport_rect.size.x) <= 1.0, p + "Kopfzeile oben, volle Breite, %d hoch (%s)" % [HEADER.HEIGHT, header_rect])
	_check(String(header.call("path_text")).begins_with("Einsatz"), p + "Kopfzeile nennt den Ort: " + String(header.call("path_text")))
	var rail_rect := rail.get_global_rect()
	_check(absf(rail_rect.size.x - float(RAIL.WIDTH_COLLAPSED)) <= 1.0 and absf(rail_rect.position.y - float(HEADER.HEIGHT)) <= 1.0, p + "Leiste eingeklappt 48 breit unter der Kopfzeile (%s)" % rail_rect)
	var band := scene.get_node("TacticalUI/BottomDock") as Control
	_check(rail_rect.end.y <= band.get_global_rect().position.y + 1.0, p + "Leiste endet über dem Befehlsband")
	_check(Array(rail.call("entry_ids")) == ["base", "fob", "mission"] and String(rail.call("active_id")) == "mission", p + "Leiste: Heimatbasis, FOB, Einsatz (aktiv)")
	var entry := rail.call("entry_button", "base") as Button
	_check(entry != null and absf(entry.size.y - float(RAIL.ENTRY_H)) <= 1.0, p + "Leisteneintrag so hoch wie in der Basis")
	var nav := layer.get_node("TopNavPanel") as Control
	_check(not nav.visible, p + "alte Navigationsleiste ist unsichtbar (Knoten bleiben)")
	var home := scene.get_node(NAV_ROW + "HomebaseNavButton") as Button
	_check(home != null and not home.get_signal_connection_list("pressed").is_empty(), p + "HomebaseNavButton behält seinen Befehl")
	var mini := layer.get_node("FireteamMiniPanel") as Control
	var team := scene.get_node(TEAM_PATH) as Control
	_check(mini.get_global_rect().position.x >= rail_rect.end.x, p + "Truppkarten liegen rechts der Leiste")
	var identity := layer.get_node("MissionIdentityPanel") as Control
	_check(identity.get_global_rect().position.y >= header_rect.end.y, p + "Einsatzziel liegt unter der Kopfzeile")
	var ship := layer.get_node_or_null("MissionDropshipPanel") as Control
	if ship != null and ship.visible:
		_check(ship.get_global_rect().position.y >= header_rect.end.y, p + "Schiffskarte liegt unter der Kopfzeile")
	if deep:
		rail.call("set_collapsed", false)
		await _frames(6)
		await create_timer(0.25).timeout
		await _frames(4)
		_check(absf(rail.get_global_rect().size.x - float(RAIL.WIDTH_EXPANDED)) <= 1.0, p + "Leiste ausgeklappt 208 breit")
		_check(mini.get_global_rect().position.x >= float(RAIL.WIDTH_EXPANDED), p + "Truppkarten rücken mit der ausgeklappten Leiste (%s)" % mini.get_global_rect())
		rail.call("set_collapsed", true)
		await _frames(6)
		await create_timer(0.25).timeout
	# --- Befehlskacheln: Tastenkappen und Stil
	var grid := scene.get_node(GRID_PATH) as GridContainer
	var caps := 0
	for name in A5.KEY_ACTIONS.keys():
		var button := grid.get_node_or_null(NodePath(String(name))) as Button
		var wanted := String(A5.key_text(String(A5.KEY_ACTIONS[name])))
		var cap := button.get_node_or_null("A5KeyCap") as Label if button != null else null
		_check(cap != null and cap.is_visible_in_tree() and cap.text == wanted and not wanted.is_empty(), p + "%s trägt die Tastenkappe '%s'" % [name, wanted])
		if cap != null and button != null:
			caps += 1
			_check(button.get_global_rect().grow(8.0).encloses(cap.get_global_rect()), p + name + ": Kappe sitzt an der Kachel")
			_check(cap.get_theme_font_size("font_size") >= UiTokens.FONT_14, p + name + ": Kappe in Schrift >= 14")
	for name in A5.FIRST + A5.SECOND:
		if not A5.KEY_ACTIONS.has(name):
			var button := grid.get_node_or_null(NodePath(String(name))) as Button
			var cap := button.get_node_or_null("A5KeyCap") as Control if button != null else null
			_check(cap == null or not cap.visible, p + name + " hat keine Taste und zeigt keine Kappe")
	_check(caps == A5.KEY_ACTIONS.size(), p + "alle Kacheln mit Taste haben Kappen (%d)" % caps)
	# --- Auswahl: Eckwinkel nur mit gewähltem Trupp (Runde 1: Winkel standen auch an „Kein Fireteam ausgewählt")
	controller.call("_set_selected_fireteams", PackedStringArray(), false)
	await _frames(6)
	await create_timer(0.3).timeout
	_check(team.get_node_or_null("SelectionCorners") == null, p + "ohne Auswahl keine Eckwinkel an der Truppkarte")
	# --- Zustand je Person
	controller.call("_set_selected_fireteams", PackedStringArray([String(controller.call("_get_displayable_fireteam_ids")[0])]), false)
	await _frames(10)
	await create_timer(0.3).timeout
	var team_corners := team.get_node_or_null("SelectionCorners") as Control
	_check(team_corners != null and team_corners.visible and (team_corners as UiSelectionCorners).corner_color == UiTokens.AMBER, p + "gewählter Trupp: amberfarbene Eckwinkel statt Vollrahmen")
	var team_id := String(controller.call("_get_selected_fireteam_id"))
	var portraits := team.get_node_or_null("A5TeamPortraits")
	var vitals_count := 0
	var driver = controller.call("_get_combat_loop_driver")
	if portraits != null:
		for portrait in portraits.get_children():
			if not (portrait as Control).is_visible_in_tree():
				continue
			var vitals := (portrait as Node).get_node_or_null("O10Vitals")
			_check(vitals != null, p + "Bild trägt die Zustandsanzeige")
			if vitals == null:
				continue
			vitals_count += 1
			var unit_id := String(vitals.get_meta("o10_unit_id", ""))
			var unit = _unit(controller, team_id, unit_id)
			if unit != null:
				var expected := float(unit.get_health()) / float(unit.get_max_health_points())
				_check(absf(float(vitals.get("health")) - expected) <= 0.01, p + "Gesundheit aus dem Zustand (%s)" % unit_id)
				if driver != null:
					var ammo: Dictionary = driver.call("get_unit_ammo_status", unit_id)
					var want := -1 if String(ammo.get("state", "none")) == "none" or int(ammo.get("reserve", -1)) < 0 else 1 + int(ammo.reserve)
					_check(int(vitals.get("magazines")) == want, p + "Magazinpunkte aus dem Munitionsstand (%s: %d / %d)" % [unit_id, int(vitals.get("magazines")), want])
			_check((vitals as Control).mouse_filter == Control.MOUSE_FILTER_IGNORE, p + "Zustandsanzeige fängt keine Klicks")
	_check(vitals_count > 0, p + "gewählter Trupp zeigt Zustand je Person (%d)" % vitals_count)
	if deep and driver != null:
		var units: Array = controller.call("_get_fireteam_units", team_id, true)
		var wounded = units[units.size() - 1] if not units.is_empty() else null
		if wounded != null:
			var wounded_id := String(wounded.get_unit_id())
			wounded.apply_damage(int(wounded.get_health()) + 5, {})
			await _frames(20)
			var starts: Dictionary = driver.get("_down_state_started_tick_by_unit_id")
			if starts.has(wounded_id):
				starts[wounded_id] = int(driver.get_game_tick()) - 150 * 60
			var state: Dictionary = SHELL.unit_vitals(wounded_id, wounded, driver)
			var lying := float(driver.get_unit_down_seconds(wounded_id))
			var stages: Array = BLEEDOUT.stages()
			var last := float(Dictionary(stages[stages.size() - 1]).at_seconds)
			_check(String(wounded.get_vital_state()) == "down" and bool(state.down), p + "Verwundeter liegt (Testaufbau)")
			_check(lying >= 0.0 and absf(float(state.bleed) - (1.0 - lying / last)) <= 0.01, p + "Verblutungsring = Rest bis zur letzten Stufe der Regel (%.2f, %.0f s von %.0f s)" % [float(state.bleed), lying, last])
			_check(PackedFloat32Array(state.marks).size() == stages.size(), p + "Stufen der Regel als Marken auf dem Ring")
	# --- Weglinie und Zielmarke
	if deep:
		var anchor: Node2D = controller.call("_get_selection_anchor_for_fireteam", team_id) as Node2D
		if anchor != null:
			var ordered := bool(controller.call("issue_right_click_command_for_test", anchor.global_position + Vector2(192.0, 64.0), "move"))
			await _frames(6)
			await create_timer(0.25).timeout
			var snapshot: Dictionary = shell.call("situation_snapshot")
			_check(ordered and PackedVector2Array(snapshot.path).size() >= 2, p + "Befehl zeichnet die Weglinie (%d Punkte)" % PackedVector2Array(snapshot.path).size())
			_check(Vector2(snapshot.target).is_finite(), p + "Befehl setzt die Zielmarke")
			var view: Node = scene.get_node_or_null("Primary3DView")
			if view != null and view.has_method("focus_world_position"):
				view.call("focus_world_position", anchor.global_position + Vector2(-2400.0, -1400.0))
				await _frames(6)
				await create_timer(0.25).timeout
				snapshot = shell.call("situation_snapshot")
				var arrows: Array = snapshot.arrows
				_check(not arrows.is_empty(), p + "Trupp außerhalb der Sicht bekommt einen Randpfeil (%d)" % arrows.size())
				view.call("focus_world_position", anchor.global_position)
				await _frames(4)
	# --- Meldungen in drei Stufen
	var toasts := shell.call("toasts") as Control
	for card in toasts.get_children():
		card.free()
	var log_model = controller.get("_tactical_event_log")
	if log_model != null:
		var now := Time.get_ticks_msec()
		log_model.ingest_events([
			{"event_id": "o10v_info_%d" % now, "event_type": "phase_completed", "priority": 50, "short_text": "Abschnitt erreicht", "created_msec": now},
			{"event_id": "o10v_wichtig_%d" % now, "event_type": "needs_orders", "priority": 80, "short_text": "Trupp wartet auf Befehle", "created_msec": now + 1},
			{"event_id": "o10v_gefahr_%d" % now, "event_type": "contact_report", "priority": 100, "short_text": "Feindkontakt Nordost", "created_msec": now + 2},
		])
		await create_timer(0.3).timeout
		await _frames(4)
		var tiers: Dictionary = {}
		for card in toasts.get_children():
			tiers[String(card.get_meta("o10_tier", ""))] = card
		_check(tiers.has("info") and tiers.has("wichtig") and tiers.has("gefahr"), p + "drei Stufen sichtbar: " + str(tiers.keys()))
		# Erste Runde: Einblenden bewegte die Lage, neue Karten lagen übereinander (nur die letzte war zu sehen).
		var cards: Array = toasts.get_children()
		for first in range(cards.size()):
			for second in range(first + 1, cards.size()):
				_check(not (cards[first] as Control).get_global_rect().intersects((cards[second] as Control).get_global_rect()), p + "Meldungen liegen untereinander, nicht übereinander")
		if tiers.has("info") and tiers.has("gefahr"):
			var info_label := (tiers.info as Node).find_child("Text", true, false) as Label
			var danger_label := (tiers.gefahr as Node).find_child("Text", true, false) as Label
			_check(info_label.get_theme_color("font_color") == UiTokens.TEXT_MUTED, p + "Info in TEXT_MUTED")
			_check(danger_label.get_theme_color("font_color") == UiTokens.RED and danger_label.get_theme_font_size("font_size") >= UiTokens.FONT_16, p + "Gefahr in RED ab 16 px")
			var close := (tiers.gefahr as Node).find_child("Bestaetigen", true, false) as Button
			_check(close != null, p + "Gefahr hat einen Bestätigen-Knopf")
			_check((tiers.info as Control).mouse_filter == Control.MOUSE_FILTER_IGNORE, p + "Info-Meldung fängt keine Klicks")
			if deep:
				await create_timer(3.4).timeout
				await _frames(4)
				_check(not is_instance_valid(tiers.info) or not (tiers.info as Control).visible, p + "Info verschwindet nach kurzer Zeit")
				_check(is_instance_valid(tiers.gefahr) and (tiers.gefahr as Control).visible, p + "Gefahr bleibt bis zur Bestätigung")
				if close != null and is_instance_valid(close):
					close.pressed.emit()
					await create_timer(0.3).timeout
					_check(not is_instance_valid(tiers.gefahr) or not (tiers.gefahr as Control).visible, p + "Gefahr geht nach Bestätigung")
	# --- Knöpfe: Text passt; nichts ragt heraus; Kartenmitte frei
	var too_narrow: PackedStringArray = []
	var outside: PackedStringArray = []
	for node in layer.find_children("*", "Control", true, false):
		var control := node as Control
		if not control.is_visible_in_tree() or control.get_global_rect().size == Vector2.ZERO:
			continue
		var rect := control.get_global_rect()
		if control is Button and not (control as Button).text.is_empty() and not (control as Button).clip_text and (control as Button).text_overrun_behavior == TextServer.OVERRUN_NO_TRIMMING:
			var button := control as Button
			var font := button.get_theme_font("font")
			var size_px := button.get_theme_font_size("font_size")
			var widest := 0.0
			for line in button.text.split("\n"):
				widest = maxf(widest, font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x)
			if button.icon == null and rect.size.x + 1.0 < widest:
				too_narrow.append("%s (%.0f < %.0f)" % [button.name, rect.size.x, widest])
		# Geprüft werden die frei gelegten Karten/Knöpfe (top_level) und alles im Rahmen; Inhalte in Scrollflächen nicht.
		var placed := control.is_set_as_top_level() or shell.is_ancestor_of(control)
		if placed and not viewport_rect.grow(1.0).encloses(rect):
			outside.append("%s %s" % [control.name, rect])
	_check(too_narrow.is_empty(), p + "Knöpfe mindestens so breit wie ihr Text: " + ", ".join(too_narrow))
	_check(outside.is_empty(), p + "nichts ragt aus dem Bild: " + ", ".join(outside.slice(0, 6)))
	var map_rect: Rect2 = shell.call("map_rect")
	var probe := map_rect.get_center()
	var blockers: PackedStringArray = []
	for node in layer.find_children("*", "Control", true, false):
		var control := node as Control
		if control.is_visible_in_tree() and control.mouse_filter != Control.MOUSE_FILTER_IGNORE and control.get_global_rect().has_point(probe):
			blockers.append(String(control.get_path()))
	_check(blockers.is_empty(), p + "Kartenmitte %s ist frei für Klicks: %s" % [probe, ", ".join(blockers)])
	_check(shell.mouse_filter == Control.MOUSE_FILTER_IGNORE, p + "Rahmenfläche selbst fängt keine Klicks")
	# --- Unsichtbarer Einsatz: Rahmen verschwindet mit
	controller.call("set_tactical_ui_visible", false)
	await _frames(2)
	_check(not shell.is_visible_in_tree(), p + "Rahmen folgt der Sichtbarkeit der Einsatz-Oberfläche")
	controller.call("set_tactical_ui_visible", true)
	await _frames(2)
	_check(shell.is_visible_in_tree() and not nav.visible, p + "zurück im Einsatz: Rahmen sichtbar, alte Navigation bleibt unsichtbar")
	scene.queue_free()
	await _frames(3)
	_check(LAYOUT.mission_shell_inset == Vector2i.ZERO, p + "Einzug endet mit dem Einsatz")


func _unit(controller: Node, team_id: String, unit_id: String):
	for unit in Array(controller.call("_get_fireteam_units", team_id, true)):
		if unit != null and String(unit.get_unit_id()) == unit_id:
			return unit
	return null


func _check(passed: bool, message: String) -> void:
	_checks += 1
	if not passed:
		_failed.append(message)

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
	# Runde 2: Die Basis darf ausgeklappt sein – der Einsatz startet trotzdem eingeklappt und lässt den Basis-Zustand in Ruhe.
	UiShellRail.shared_collapsed = false
	MissionShellHud.mission_rail_collapsed = true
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
	_check(absf(rail_rect.size.x - float(RAIL.WIDTH_COLLAPSED)) <= 1.0 and absf(rail_rect.position.y - float(HEADER.HEIGHT)) <= 1.0, p + "Leiste im Einsatz eingeklappt 48 breit unter der Kopfzeile (%s)" % rail_rect)
	_check(not RAIL.shared_collapsed, p + "Leistenzustand der Basis bleibt unberührt (ausgeklappt)")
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
			var cap_rect := cap.get_global_rect()
			var tile_rect := button.get_global_rect()
			_check(tile_rect.encloses(cap_rect), p + name + ": Kappe liegt in der Kachel")
			_check(cap_rect.size.x >= A5.KEY_CAP_MIN.x and cap_rect.size.y >= A5.KEY_CAP_MIN.y, p + name + ": Kappe mindestens 20 x 18 (%s)" % cap_rect.size)
			_check(float(cap.get_theme_font_size("font_size")) * cap.get_global_transform().get_scale().y >= 14.0, p + name + ": Kappe effektiv >= 14 px (Schrift x Skalierung)")
			_check(float(button.get_theme_font_size("font_size")) * button.get_global_transform().get_scale().y >= 14.0, p + name + ": Kachelwort effektiv >= 14 px")
			if button.icon != null and button.icon_alignment == HORIZONTAL_ALIGNMENT_LEFT:
				var icon_right: float = tile_rect.position.x + 4.0 + float(button.get_theme_constant("icon_max_width"))
				_check(cap_rect.position.x >= icon_right, p + name + ": Kappe liegt nicht über dem Zeichen (%.0f >= %.0f)" % [cap_rect.position.x, icon_right])
	# Reihenfolge der ersten Reihe nach Tasten: 1 Bewegen, 2 Halten, 3 Flanke, 4 Nehmen, G Plan ausführen.
	var previous_x := -1.0
	var keys_ordered := true
	for name in ["MoveButton", "HoldButton", "FlankButton", "TakeButton", "GoCommandMatrixButton"]:
		var tile := grid.get_node(NodePath(name)) as Control
		keys_ordered = keys_ordered and tile.get_global_rect().position.x > previous_x
		previous_x = tile.get_global_rect().position.x
	_check(keys_ordered, p + "Kacheln nach Tasten geordnet (1, 2, 3, 4, G)")
	var sort_style := (grid.get_node("SortCommandMatrixButton") as Button).get_theme_stylebox("normal")
	_check(_no_amber_edge(sort_style, "knopf_normal.svg"), p + "Ordnen im normalen Kachelstil (kein heller Sonderrand)")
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
	# Runde 5: an der Truppkarte nur eine Amber-Ebene je Bedeutung – Kartenrand und Knopf „Alle" ohne Amber.
	_check(_no_amber_edge((team as PanelContainer).get_theme_stylebox("panel"), "hud_karte.svg"), p + "Truppkarte ohne Amber-Kartenrahmen (nur Eckwinkel)")
	var all_button := scene.get_node_or_null(TEAM_PATH + "/FireteamMargin/FireteamVBox/FireteamHeaderRow/AllFireteamsButton") as Button
	if all_button != null:
		for state in ["normal", "pressed"]:
			# Kitplatte des Knopfs: neutral, gedrueckt die Druckplatte (keine Ockerkante).
			_check(_no_amber_edge(all_button.get_theme_stylebox(state), "knopf_normal.svg" if state == "normal" else "knopf_gedrueckt.svg"), p + "Knopf „Alle\" ohne Amber-Rand (%s)" % state)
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
			# Runde 3: kein Quadratrahmen am Bild (Rand nur bei gewählter Person), Gesundheit als 6-px-Balken, Punkte ≥ 8 px.
			var person_selected: bool = String(vitals.get_meta("o10_unit_id", "")) == String(controller.get("_selected_unit_id"))
			_check(bool(vitals.get("selected")) == person_selected, p + "Bild hat nur bei gewählter Person einen Rand")
			_check(absf((vitals.call("health_bar_rect") as Rect2).size.y - 6.0) <= 0.1, p + "Gesundheitsbalken 6 px")
			_check(UiUnitVitals.DOT >= 8.0, p + "Magazinpunkte mindestens 8 px")
			_check((vitals as Control).mouse_filter == Control.MOUSE_FILTER_IGNORE, p + "Zustandsanzeige fängt keine Klicks")
	_check(vitals_count > 0, p + "gewählter Trupp zeigt Zustand je Person (%d)" % vitals_count)
	# Runde 4: Auswahl je Person – die gewählte Person bekommt den Amber-Rand am Bild.
	var first_units: Array = controller.call("_get_fireteam_units", team_id, true)
	if not first_units.is_empty() and portraits != null:
		var person_id := String(first_units[0].get_unit_id())
		controller.call("select_single_unit", person_id)
		await _frames(4)
		await create_timer(0.3).timeout
		var marked := false
		for portrait in portraits.get_children():
			var vitals := (portrait as Node).get_node_or_null("O10Vitals")
			if vitals != null and String(vitals.get_meta("o10_unit_id", "")) == person_id:
				marked = bool(vitals.get("selected"))
		_check(marked, p + "gewählte Person trägt den Amber-Rand am Bild")
		controller.call("_set_selected_fireteams", PackedStringArray([team_id]), false)
		await _frames(4)
	# Runde 4: Magazinreihe – mit 1 + 3 Magazinen vier 8-px-Punkte in einer Reihe über dem Gesundheitsbalken.
	var probe_vitals: UiUnitVitals = UiUnitVitals.new()
	probe_vitals.size = Vector2(72, 88)
	shell.add_child(probe_vitals)
	probe_vitals.set_anchors_preset(Control.PRESET_TOP_LEFT)
	probe_vitals.size = Vector2(72, 88)
	probe_vitals.set_state(1.0, 4, true, false, -1.0, PackedFloat32Array(), false)
	var bar_rect: Rect2 = probe_vitals.health_bar_rect()
	var row_ok: bool = probe_vitals.dot_count() == 4
	for index in range(4):
		var center: Vector2 = probe_vitals.dot_center(index)
		row_ok = row_ok and center.y + UiUnitVitals.DOT * 0.5 <= bar_rect.position.y and absf(center.y - probe_vitals.dot_center(0).y) < 0.1
		if index > 0:
			row_ok = row_ok and absf(center.x - probe_vitals.dot_center(index - 1).x - (UiUnitVitals.DOT + UiUnitVitals.DOT_GAP)) < 0.1
	_check(row_ok, p + "Magazinreihe 1 + 3: vier Punkte in einer Reihe über dem Balken")
	probe_vitals.queue_free()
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
			await create_timer(0.3).timeout
			var down_texts: Array = []
			for mark in Array(Dictionary(shell.call("situation_snapshot")).down_marks):
				down_texts.append(String(mark.text))
			_check(down_texts.has("Liegt"), p + "Liegender bekommt das deutsche Schild „Liegt\" (%s)" % str(down_texts))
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
			_check(float(snapshot.target_size) >= 40.0, p + "Zielmarke mindestens 40 px")
			if not String(snapshot.eta).is_empty():
				var eta_rect: Rect2 = snapshot.eta_rect
				# Zielmarke ist seit 06.12.2026 das gekippte Feld (target_corners); Schild 8 px rechts der rechten Feldecke.
				var half := float(snapshot.target_size) * 0.5
				for corner: Vector2 in PackedVector2Array(snapshot.get("target_corners", PackedVector2Array())):
					half = maxf(half, corner.x - Vector2(snapshot.target).x)
				_check(absf(eta_rect.position.x - (Vector2(snapshot.target).x + half) - 8.0) <= 0.5, p + "Ankunftsschild direkt rechts an der Zielmarke (Abstand 8)")
			var view: Node = scene.get_node_or_null("Primary3DView")
			if view != null and view.has_method("focus_world_position"):
				view.call("focus_world_position", anchor.global_position + Vector2(-2400.0, -1400.0))
				await _frames(6)
				await create_timer(0.25).timeout
				snapshot = shell.call("situation_snapshot")
				var arrows: Array = snapshot.arrows
				_check(not arrows.is_empty(), p + "Trupp außerhalb der Sicht bekommt einen Randpfeil (%d)" % arrows.size())
				var map_area: Rect2 = snapshot.map_rect
				var panels: Array[Rect2] = []
				for path in ["TacticalUI/TacticalEventLogPanel", "TacticalUI/FireteamMiniPanel", TEAM_PATH, "TacticalUI/MissionIdentityPanel", "TacticalUI/MissionDropshipPanel"]:
					var panel := scene.get_node_or_null(path) as Control
					if panel != null and panel.is_visible_in_tree():
						panels.append(panel.get_global_rect())
				for arrow in arrows:
					var arrow_rect: Rect2 = arrow.get("arrow_rect", Rect2())
					var chip_rect: Rect2 = arrow.get("chip_rect", Rect2())
					_check(map_area.encloses(arrow_rect) and map_area.encloses(chip_rect), p + "Randpfeil %s und Schild liegen in der Kartenfläche (%s, %s)" % [arrow.label, arrow_rect, chip_rect])
					var hidden := false
					for panel_rect in panels:
						hidden = hidden or panel_rect.intersects(arrow_rect) or panel_rect.intersects(chip_rect)
					_check(not hidden, p + "Randpfeil %s liegt nicht unter einer Karte (z. B. Protokoll)" % arrow.label)
					_check(arrow_rect.size.x >= 32.0, p + "Randpfeil ist ein 32-px-Zeichen")
					_check(map_area.grow(-15.0).encloses(arrow_rect), p + "Randpfeil hält 16 px Innenabstand zum Rand der Kartenfläche")
					_check(float(snapshot.chip_font_size) * float(snapshot.chip_scale) >= 14.0, p + "Schild effektiv >= 14 px (Schrift x Skalierung)")
					_check(String(arrow.text).begins_with(String(arrow.label)) and String(arrow.text).ends_with(" m"), p + "Schild nennt Name und Entfernung: " + String(arrow.text))
					_check(Color(arrow.color) == (UiTokens.AMBER if arrow.kind == "target" else UiTokens.TEAL), p + "Farbe: Teal für Trupps, Amber nur fürs Ziel")
				for first in range(arrows.size()):
					for second in range(first + 1, arrows.size()):
						var a: Rect2 = Rect2(arrows[first].arrow_rect).merge(arrows[first].chip_rect)
						var b: Rect2 = Rect2(arrows[second].arrow_rect).merge(arrows[second].chip_rect)
						_check(not a.grow(15.0).intersects(b), p + "Randpfeile mit Schild mindestens 16 px auseinander")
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
			# Runde 2: Stufen klar getrennt – Info ohne Rand, gedämpft, 14; Wichtig Rand LINE, TEXT; Gefahr Rand RED 2 px, Text TEXT, rotes Zeichen.
			var info_box := (tiers.info as PanelContainer).get_theme_stylebox("panel") as StyleBoxFlat
			var danger_box := (tiers.gefahr as PanelContainer).get_theme_stylebox("panel") as StyleBoxFlat
			_check(info_label.get_theme_color("font_color") == UiTokens.TEXT_MUTED and info_label.get_theme_font_size("font_size") == UiTokens.FONT_14 and info_box.border_width_left == 0, p + "Info: ohne Rand, TEXT_MUTED, 14")
			_check(danger_label.get_theme_color("font_color") == UiTokens.TEXT and danger_label.get_theme_font_size("font_size") >= UiTokens.FONT_16, p + "Gefahr: Text TEXT (nicht rot auf rot), ab 16 px")
			_check(danger_box.border_color == UiTokens.RED and danger_box.border_width_left == 2, p + "Gefahr: Rand RED 2 px")
			var warn := (tiers.gefahr as Node).find_children("*", "TextureRect", true, false)
			_check(not warn.is_empty() and (warn[0] as TextureRect).modulate == UiTokens.RED and (warn[0] as TextureRect).custom_minimum_size.x >= 24.0, p + "Gefahr: rotes Warnzeichen 24 px")
			_check((tiers.gefahr as Control).size.y >= 96.0, p + "Gefahr mindestens 96 hoch (Runde 5)")
			# Runde 4: Gefahr klar dominant – 420 breit, Titel FONT_20, Fläche rötlich, Zeichen 32.
			var danger_title := (tiers.gefahr as Node).find_child("Titel", true, false) as Label
			_check((tiers.gefahr as Control).size.x >= 480.0, p + "Gefahr mindestens 480 breit (%.0f)" % (tiers.gefahr as Control).size.x)
			_check(danger_title != null and danger_title.get_theme_font_size("font_size") == UiTokens.FONT_20, p + "Gefahr mit Titel in FONT_20")
			_check(danger_box.bg_color != UiTokens.SURFACE_1 and danger_box.bg_color.r > UiTokens.SURFACE_1.r, p + "Gefahr-Fläche rötlich getönt")
			_check(not warn.is_empty() and (warn[0] as TextureRect).custom_minimum_size.x >= 32.0, p + "Gefahr-Warnzeichen 32 px")
			var ship_panel := layer.get_node_or_null("MissionDropshipPanel") as Control
			if ship_panel != null and ship_panel.is_visible_in_tree():
				_check(toasts.get_global_rect().position.y >= ship_panel.get_global_rect().end.y + 23.0, p + "Meldungen mit 24 px Abstand unter der Schiffskarte")
			_check(toasts.get_theme_constant("separation") >= UiTokens.SPACE_12, p + "Meldungen mit 12 px Abstand untereinander")
			if tiers.has("wichtig"):
				var important_box := (tiers.wichtig as PanelContainer).get_theme_stylebox("panel") as StyleBoxFlat
				_check(important_box.border_color == UiTokens.TEXT and important_box.border_width_left == 1, p + "Wichtig: Rand TEXT (hebt sich ab)")
			# Runde 4: Stapel 420 breit (Gefahr), rechts oben unter der Schiffskarte.
			_check(toasts.size.x <= 480.0 and toasts.get_global_rect().end.x >= viewport_rect.size.x * 0.75 and toasts.get_global_rect().position.y < viewport_rect.size.y * 0.4, p + "Meldungsstapel rechts oben, höchstens 480 breit (%s)" % toasts.get_global_rect())
			var close := (tiers.gefahr as Node).find_child("Bestaetigen", true, false) as Button
			_check(close != null and close.text == "Verstanden" and close.icon == null, p + "Gefahr: Knopf „Verstanden\" statt ×")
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
	# Runde 2: Schrift >= 14 und keine englischen Reste in sichtbaren Texten der Einsatz-Oberfläche (unsichtbare Texte – Schrift
	# durchsichtig, z. B. der Funk-Knopf als Zeichen – zählen nicht).
	var small: PackedStringArray = []
	var english: PackedStringArray = []
	var english_words := RegEx.create_from_string("\\b(UNKNOWN|ETA|DOWN|BLEEDOUT|All)\\b")
	for node in layer.find_children("*", "Control", true, false):
		var control := node as Control
		if not control.is_visible_in_tree() or not (control is Label or control is Button):
			continue
		var text: String = String(control.get("text")).strip_edges()
		if text.is_empty() or control.get_theme_color("font_color").a < 0.1:
			continue
		if control.get_theme_font_size("font_size") < UiTokens.FONT_14:
			small.append("%s=%d '%s'" % [control.name, control.get_theme_font_size("font_size"), text.left(20)])
		if english_words.search(text) != null:
			english.append("%s '%s'" % [control.name, text.left(30)])
	_check(small.is_empty(), p + "sichtbare Schrift >= 14: " + ", ".join(small.slice(0, 12)))
	_check(english.is_empty(), p + "keine englischen Reste: " + ", ".join(english.slice(0, 8)))
	# Runde 3: Protokoll ohne Amber (Amber nur Handeln); Band nur so breit wie sein Inhalt; Zahlen in der Kopfzeile.
	var amber_rows: PackedStringArray = []
	var log_panel := layer.get_node_or_null("TacticalEventLogPanel")
	if log_panel != null:
		for node in log_panel.find_children("*", "", true, false):
			if node is Label and (node as Label).get_theme_color("font_color") == UiTokens.AMBER:
				amber_rows.append(String(node.name))
			elif node is ColorRect and (node as ColorRect).color == UiTokens.AMBER:
				amber_rows.append(String(node.name))
	_check(amber_rows.is_empty(), p + "Protokoll ohne Amber: " + ", ".join(amber_rows))
	var surface := layer.get_node_or_null("BottomDock/A5InstrumentSurface") as Control
	var params_rect: Rect2i = LAYOUT.get_mission_hud_layout(Vector2i(viewport_rect.size)).team_parameters
	_check(surface != null and surface.get_global_rect().end.x <= float(params_rect.end.x + UiTokens.SPACE_16) + 1.0, p + "Befehlsband nur so breit wie sein Inhalt, rechts bleibt die Karte frei")
	var stat_words: PackedStringArray = []
	for node in header.find_children("Wort", "Label", true, false):
		stat_words.append((node as Label).text)
	_check(" ".join(stat_words).contains("Trupp") and " ".join(stat_words).contains("verwundet"), p + "Kopfzeile zeigt Zahlen des Einsatzes: " + ", ".join(stat_words))
	var funk := team.get_node_or_null("A5FunkSwitch") as Button
	_check(funk != null and funk.icon != null and absf(funk.size.x - SHELL.ICON_BUTTON) <= 1.0, p + "Funk an der Truppkarte als Zeichen-Knopf")
	# Paket F: „Kamera zum Trupp“ als vierter Zeichen-Knopf links vom Funk, ohne Überdeckung, Tooltip mit Pos1.
	var camera_focus := team.get_node_or_null("A5CameraFocusButton") as Button
	var camera_ok: bool = camera_focus != null and camera_focus.visible and camera_focus.text.is_empty() and camera_focus.tooltip_text.contains("Pos1") and absf(camera_focus.size.x - SHELL.ICON_BUTTON) <= 1.0
	if camera_ok and funk != null:
		camera_ok = camera_focus.get_global_rect().end.x <= funk.get_global_rect().position.x + 0.5
	var identity_label := team.get_node_or_null("A5TeamIdentity") as Control
	if camera_ok and identity_label != null:
		camera_ok = identity_label.get_global_rect().end.x <= camera_focus.get_global_rect().position.x + 0.5
	_check(camera_ok, p + "Kamera zum Trupp als Zeichen-Knopf links vom Funk")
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


## Bestandsstil: Rand nicht Amber. UI-Baukasten (UiKitHud): die neutrale Kitplatte plate_file (ohne Ockerkante).
func _no_amber_edge(box: StyleBox, plate_file: String) -> bool:
	if box is StyleBoxFlat:
		return (box as StyleBoxFlat).border_color != UiTokens.AMBER
	var plate := box as StyleBoxTexture
	return plate != null and plate.texture != null and plate.texture.resource_path.get_file() == plate_file

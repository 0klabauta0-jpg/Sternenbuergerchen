extends SceneTree
## D4 (Spielfluss 01.12.2026): Sprechblasen an der Karte. Prueft im echten Einsatz (mission_reactivity_test.tscn) bei 1920x1080 und 1280x720:
##  A) Truppblase (Bestaetigung nach einem Befehl): der GEZEICHNETE Knoten sitzt rechts neben der eigenen Truppkarte, auf Hoehe dieser Karte,
##     ueberdeckt keine Truppkarte und keinen sichtbaren Knopf, liegt im Bild, ist im Rahmenstil (UiTokens), steht kurz und verschwindet dann.
##  B) Schiffsmeldungen an der Schiffskarte bei Zustandswechsel: Starte Anflug, Anflug tief, Gelandet, Hebe ab, Kehre zur Landezone zurueck
##     (je Meldung: rechts oder links neben der Schiffskarte auf ihrer Hoehe, ohne Knopf zu ueberdecken, Rahmenstil, verschwindet).
##  C) Die reine Regel (ShipSpeechRules) fuer alle Zustandswechsel.
## Schlusszeile: SPEECH_BUBBLE_D4 passed=N failed=M

const MISSION_SCENE := preload("res://scenes/tests/mission_reactivity_test.tscn")
const RULES := preload("res://scripts/ui/ship_speech_rules.gd")
const MINI_CARDS_PATH := "TacticalUI/FireteamMiniPanel/MiniMargin/MiniVBox/MiniCardsScroll/MiniCardsVBox"
const SHIP_PANEL_PATH := "TacticalUI/MissionDropshipPanel"
const SPEECH_LAYER_PATH := "TacticalUI/CardSpeechLayer"
const SURFACES: Array[Color] = [UiTokens.SURFACE_1, UiTokens.SURFACE_2, UiTokens.SURFACE_3, UiTokens.INK]

var _passed := 0
var _failed := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	print("=== Sprechblasen D4 ===")
	_check_rules()
	await _check_mission(Vector2i(1920, 1080))
	await _check_mission(Vector2i(1280, 720))
	print("SPEECH_BUBBLE_D4 passed=%d failed=%d" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _frames(count: int) -> void:
	for _i in range(count):
		await process_frame


func _check(ok: bool, label: String) -> void:
	if ok:
		_passed += 1
		print("PASS: ", label)
	else:
		_failed += 1
		print("FAIL: ", label)


## C) reine Regel
func _check_rules() -> void:
	var idle := {"state": "waiting", "airborne": false, "returning": "", "deep": false}
	var inbound := {"state": "inbound", "airborne": false, "returning": "", "deep": false}
	var deep := {"state": "inbound", "airborne": false, "returning": "", "deep": true}
	var landed := {"state": "landed", "airborne": false, "returning": "", "deep": false}
	var air := {"state": "complete", "airborne": true, "returning": "", "deep": false}
	var back := {"state": "complete", "airborne": true, "returning": "player", "deep": false}
	_check(RULES.message({}, inbound) == "", "Regel: die erste Beobachtung meldet nichts")
	_check(RULES.message(idle, inbound) == "Starte Anflug", "Regel: Wartend -> Anflug = 'Starte Anflug' (%s)" % RULES.message(idle, inbound))
	_check(RULES.message(inbound, deep) == "Anflug tief", "Regel: Anflug wird tief = 'Anflug tief' (%s)" % RULES.message(inbound, deep))
	_check(RULES.message(deep, landed) == "Gelandet", "Regel: Anflug -> gelandet = 'Gelandet' (%s)" % RULES.message(deep, landed))
	_check(RULES.message(landed, air) == "Hebe ab", "Regel: am Boden -> in der Luft = 'Hebe ab' (%s)" % RULES.message(landed, air))
	_check(RULES.message(air, back) == "Kehre zur Landezone zurück", "Regel: Rueckflug beginnt = 'Kehre zur Landezone zurück' (%s)" % RULES.message(air, back))
	_check(RULES.message(back, landed) == "Gelandet", "Regel: Luft -> Boden = 'Gelandet' (%s)" % RULES.message(back, landed))
	_check(RULES.message(landed, {"state": "outbound", "airborne": false, "returning": "", "deep": false}) == "Hebe ab", "Regel: Zustand 'outbound' = 'Hebe ab'")
	_check(RULES.message(landed, landed) == "" and RULES.message(deep, deep) == "" and RULES.message(back, back) == "", "Regel: gleicher Zustand meldet nichts")


func _buttons_in(root_node: Node) -> Array:
	var rects: Array = []
	for node in root_node.find_children("*", "BaseButton", true, false):
		var button := node as BaseButton
		if button != null and button.is_visible_in_tree() and button.get_global_rect().size.x > 2.0:
			rects.append([button.name, button.get_global_rect()])
	return rects


func _style_ok(panel: PanelContainer, label: Label) -> bool:
	var box := panel.get_theme_stylebox("panel") as StyleBoxFlat
	if box == null: return false
	var fill_ok := false
	for surface in SURFACES:
		if box.bg_color.is_equal_approx(Color(surface.r, surface.g, surface.b, box.bg_color.a)):
			fill_ok = true
	return fill_ok and label.get_theme_color("font_color").is_equal_approx(UiTokens.TEXT)


## A2) Nur ein Trupp gewaehlt: im Einsatzrahmen steht dann seine Karte (Karte des gewaehlten Trupps) links unten, die Kleinkarte ist ausgeblendet.
## Die Blase muss an der SICHTBAREN Karte sitzen (Fehler vom 01.12.: Anker an der ausgeblendeten Kleinkarte, die Blase stand weit oben im Bild).
func _check_single_selected_team(mission: Node, controller: Node, view: Node, viewport_rect: Rect2, prefix: String) -> void:
	controller.call("_set_selected_fireteams", PackedStringArray(["blue"]), false)
	await _frames(8)
	controller.call("_record_fireteamleader_feedback_for_fireteam", "blue", "move", "accepted", "accepted")
	controller.call("_refresh_order_visuals")
	await _frames(10)
	var own := Rect2()
	var own_source := "keine sichtbare Karte"
	var host := mission.get_node_or_null(MINI_CARDS_PATH) as VBoxContainer
	if host != null:
		for child in host.get_children():
			var card := child as Control
			if card != null and card.is_visible_in_tree() and String(card.get_meta("fireteam_id", "")).strip_edges().to_lower() == "blue":
				own = card.get_global_rect()
				own_source = "Kleinkarte"
	var panel := mission.get_node_or_null("TacticalUI/BottomDock/BottomMargin/BottomRow/FireteamPanel") as Control
	if own_source == "keine sichtbare Karte" and panel != null and panel.is_visible_in_tree():
		own = panel.get_global_rect()
		own_source = "Karte des gewaehlten Trupps"
	_check(own.size.x > 0.0, prefix + "Einzelwahl: blue hat eine sichtbare Karte (%s %s)" % [own_source, str(own)])
	var hud_root := view.get("_feedback_bubble_hud_root") as Control
	var node: Control = null
	if hud_root != null:
		for child in hud_root.get_children():
			if String(child.name).begins_with("HudFeedbackBubble_"): node = child as Control
	_check(node != null, prefix + "Einzelwahl: die Bestaetigung wird gezeichnet")
	if node == null or own.size.x <= 0.0: return
	var rect: Rect2 = node.get_global_rect()
	print("D4_EINZEL ", prefix, own_source, " blase=", rect, " karte=", own)
	_check(viewport_rect.grow(0.5).encloses(rect), prefix + "Einzelwahl: Blase liegt ganz im Bild (%s)" % str(rect))
	_check(rect.position.x >= own.end.x - 1.0, prefix + "Einzelwahl: Blase sitzt rechts neben der sichtbaren Karte (x %.0f, Kartenrand %.0f)" % [rect.position.x, own.end.x])
	_check(rect.position.y < own.end.y and rect.end.y > own.position.y, prefix + "Einzelwahl: Blase steht auf Hoehe der sichtbaren Karte (Blase y %.0f-%.0f, Karte y %.0f-%.0f)" % [rect.position.y, rect.end.y, own.position.y, own.end.y])
	var covered: PackedStringArray = PackedStringArray()
	for button_entry in _buttons_in(mission):
		if rect.intersects(Rect2(button_entry[1])): covered.append(String(button_entry[0]))
	_check(covered.is_empty(), prefix + "Einzelwahl: Blase ueberdeckt keinen Knopf (%s)" % ", ".join(covered))
	_check(not rect.intersects(own), prefix + "Einzelwahl: Blase ueberdeckt die Karte nicht")
	var fallback := node.get_node_or_null("BubbleFallback") as PanelContainer
	var label := node.get_node_or_null("BubbleText") as Label
	_check(fallback != null and label != null and _style_ok(fallback, label), prefix + "Einzelwahl: Rahmenstil")
	# andere Panels (ausser Karte) nicht ueberdecken: Meldungsfenster, Auftragskarte, Schiffskarte, Kampagnenhinweis
	for path in ["TacticalUI/MissionDropshipPanel", "TacticalUI/MissionIdentityPanel", "TacticalUI/TacticalEventLogPanel", "TacticalUI/A5TargetOrderPanel", "TacticalUI/BottomDock"]:
		var other := mission.get_node_or_null(path) as Control
		if other != null and other.is_visible_in_tree():
			_check(not rect.intersects(other.get_global_rect()), prefix + "Einzelwahl: Blase ueberdeckt nicht %s" % path)


func _check_mission(window_size: Vector2i) -> void:
	var prefix := "%dx%d: " % [window_size.x, window_size.y]
	root.size = window_size
	var mission: Node = MISSION_SCENE.instantiate()
	root.add_child(mission)
	await _frames(14)
	var controller: Node = mission.get_node("TacticalController")
	var view: Node = mission.get_node("Primary3DView")
	# Kopflos bleibt die Fenstergroesse unveraendert; massgeblich ist das tatsaechliche Bild (die echten Groessen zeigt die Aufnahmeprobe).
	var viewport_rect: Rect2 = mission.get_viewport().get_visible_rect()

	# ---- A) Truppblase
	controller.call("_set_selected_fireteams", PackedStringArray(["blue", "gold"]), false)
	controller.call("create_area_order_for_fireteams_from_world_rect", PackedStringArray(["blue", "gold"]), Vector2(880.0, 880.0), Vector2(1020.0, 1000.0), "take")
	controller.call("_refresh_order_visuals")
	await _frames(10)
	var cards: Dictionary = {}
	var host := mission.get_node_or_null(MINI_CARDS_PATH) as VBoxContainer
	if host != null:
		for child in host.get_children():
			var card := child as Control
			if card != null and card.is_visible_in_tree():
				cards[String(card.get_meta("fireteam_id", "")).strip_edges().to_lower()] = card.get_global_rect()
	_check(cards.size() >= 2, prefix + "mindestens zwei Truppkarten links (%d)" % cards.size())
	var hud_root := view.get("_feedback_bubble_hud_root") as Control
	var entries: Array = Array(Dictionary(view.call("get_render_snapshot")).get("feedback_bubble_entries", []))
	var nodes: Array = []
	if hud_root != null:
		for child in hud_root.get_children():
			if String(child.name).begins_with("HudFeedbackBubble_"): nodes.append(child)
	_check(not nodes.is_empty() and nodes.size() == entries.size(), prefix + "Truppblasen sind gezeichnet (Knoten %d, Eintraege %d)" % [nodes.size(), entries.size()])
	var buttons: Array = _buttons_in(mission)
	for i in range(mini(nodes.size(), entries.size())):
		var node := nodes[i] as Control
		var team_id := String(Dictionary(entries[i]).get("fireteam_id", ""))
		var rect: Rect2 = node.get_global_rect()
		print("D4_TRUPP ", prefix, team_id, " blase=", rect, " karte=", cards.get(team_id, "?"))
		_check(viewport_rect.grow(0.5).encloses(rect), prefix + "Blase %s liegt ganz im Bild (%s)" % [team_id, str(rect)])
		if cards.has(team_id):
			var own: Rect2 = cards[team_id]
			_check(rect.position.x >= own.end.x - 1.0, prefix + "Blase %s sitzt rechts neben ihrer Karte (x %.0f, Kartenrand %.0f)" % [team_id, rect.position.x, own.end.x])
			_check(rect.position.y < own.end.y and rect.end.y > own.position.y, prefix + "Blase %s steht auf Hoehe ihrer Karte (Blase y %.0f-%.0f, Karte y %.0f-%.0f)" % [team_id, rect.position.y, rect.end.y, own.position.y, own.end.y])
		for other in cards.keys():
			_check(not rect.intersects(cards[other]), prefix + "Blase %s ueberdeckt nicht die Karte %s" % [team_id, other])
		var covered_buttons: PackedStringArray = PackedStringArray()
		for button_entry in buttons:
			if rect.intersects(Rect2(button_entry[1])): covered_buttons.append(String(button_entry[0]))
		_check(covered_buttons.is_empty(), prefix + "Blase %s ueberdeckt keinen Knopf (%s)" % [team_id, ", ".join(covered_buttons)])
		var fallback := node.get_node_or_null("BubbleFallback") as PanelContainer
		var label := node.get_node_or_null("BubbleText") as Label
		_check(fallback != null and label != null and _style_ok(fallback, label), prefix + "Blase %s im Rahmenstil (Flaeche aus UiTokens, Schrift UiTokens.TEXT)" % team_id)
	for i in range(nodes.size()):
		for j in range(i + 1, nodes.size()):
			_check(not (nodes[i] as Control).get_global_rect().intersects((nodes[j] as Control).get_global_rect()), prefix + "Truppblasen %d und %d ueberdecken sich nicht" % [i, j])
	# kurz sichtbar, dann weg (echte Zeit)
	var gone := false
	var until := Time.get_ticks_msec() + 6500
	while Time.get_ticks_msec() < until:
		await process_frame
		controller.call("_update_ui")
		if Array(Dictionary(view.call("get_render_snapshot")).get("feedback_bubble_entries", [])).is_empty():
			gone = true
			break
	_check(gone, prefix + "Truppblasen blenden nach wenigen Sekunden aus")
	await _check_single_selected_team(mission, controller, view, viewport_rect, prefix)

	# ---- B) Schiffsmeldungen
	var ship_panel := mission.get_node_or_null(SHIP_PANEL_PATH) as Control
	_check(ship_panel != null, prefix + "Schiffskarte (MissionDropshipPanel) ist da")
	if ship_panel != null:
		var craft_id := "d4_ship"
		controller.set("_mission_drop_craft_id", "")
		controller.set("_mission_drop_cards", [{"craft_id": craft_id, "display_name": "Falke", "state": "waiting", "eta_seconds": 0, "progress": 0.0, "passenger_count": 0, "embarked_unit_ids": []}])
		controller.call("_refresh_mission_dropship_panel")
		await _frames(6)
		_check(ship_panel.is_visible_in_tree(), prefix + "Schiffskarte ist sichtbar (%s)" % str(ship_panel.get_global_rect()))
		controller.call("_update_ship_speech", true)
		# Ab hier gibt der Pruefer die Zustaende vor: die Beobachtung der Karte ruht eine Stunde.
		controller.set("_ship_speech_next_poll_msec", Time.get_ticks_msec() + 3600000)
		var steps: Array = [
			["Starte Anflug", {"state": "inbound", "progress": 5.0, "airborne": false, "returning": ""}],
			["Anflug tief", {"state": "inbound", "progress": 80.0, "airborne": false, "returning": ""}],
			["Gelandet", {"state": "landed", "progress": 100.0, "airborne": false, "returning": ""}],
			["Hebe ab", {"state": "complete", "progress": 100.0, "airborne": true, "returning": ""}],
			["Kehre zur Landezone zurück", {"state": "complete", "progress": 100.0, "airborne": true, "returning": "player"}],
		]
		for step in steps:
			var expected: String = step[0]
			var snapshot: Dictionary = Dictionary(step[1])
			controller.call("_observe_ship_speech", craft_id, snapshot)
			controller.call("_layout_card_speech")
			await _frames(3)
			var layer := mission.get_node_or_null(SPEECH_LAYER_PATH) as Control
			var bubble: Control = null
			if layer != null:
				for child in layer.get_children():
					if String(child.get_meta("speech_craft_id", "")) == craft_id: bubble = child as Control
			_check(bubble != null and String(bubble.get_meta("speech_text", "")) == expected, prefix + "Schiffsmeldung '%s' erscheint (%s)" % [expected, "keine Blase" if bubble == null else String(bubble.get_meta("speech_text", ""))])
			if bubble == null: continue
			var rect: Rect2 = bubble.get_global_rect()
			var card_rect: Rect2 = ship_panel.get_global_rect()
			print("D4_SCHIFF ", prefix, expected, " blase=", rect, " karte=", card_rect)
			_check(viewport_rect.grow(0.5).encloses(rect), prefix + "Schiffsmeldung '%s' liegt ganz im Bild" % expected)
			_check(rect.position.x >= card_rect.end.x - 1.0 or rect.end.x <= card_rect.position.x + 1.0, prefix + "Schiffsmeldung '%s' sitzt neben der Schiffskarte, nicht darauf" % expected)
			_check(rect.position.y < card_rect.end.y and rect.end.y > card_rect.position.y, prefix + "Schiffsmeldung '%s' steht auf Hoehe der Schiffskarte" % expected)
			var covered: PackedStringArray = PackedStringArray()
			for button_entry in _buttons_in(mission):
				if rect.intersects(Rect2(button_entry[1])): covered.append(String(button_entry[0]))
			_check(covered.is_empty(), prefix + "Schiffsmeldung '%s' ueberdeckt keinen Knopf (%s)" % [expected, ", ".join(covered)])
			for other in cards.keys():
				_check(not rect.intersects(cards[other]), prefix + "Schiffsmeldung '%s' ueberdeckt nicht die Truppkarte %s" % [expected, other])
			var panel := bubble as PanelContainer
			var text_label := bubble.find_child("SpeechText", true, false) as Label
			_check(panel != null and text_label != null and _style_ok(panel, text_label), prefix + "Schiffsmeldung '%s' im Rahmenstil" % expected)
		# Keine Wiederholung ohne Zustandswechsel
		var count_before := 0
		var layer_after := mission.get_node_or_null(SPEECH_LAYER_PATH) as Control
		if layer_after != null: count_before = layer_after.get_child_count()
		controller.call("_observe_ship_speech", craft_id, {"state": "complete", "progress": 100.0, "airborne": true, "returning": "player"})
		await _frames(2)
		_check(layer_after == null or layer_after.get_child_count() == count_before, prefix + "ohne Zustandswechsel kommt keine neue Meldung")
		# Ausblenden
		var vanished := false
		var until_ship := Time.get_ticks_msec() + 6500
		while Time.get_ticks_msec() < until_ship:
			await process_frame
			controller.call("_layout_card_speech")
			var visible_count := 0
			if layer_after != null:
				for child in layer_after.get_children():
					if (child as Control).visible: visible_count += 1
			if visible_count == 0:
				vanished = true
				break
		_check(vanished, prefix + "Schiffsmeldungen blenden nach wenigen Sekunden aus")
	mission.queue_free()
	await process_frame

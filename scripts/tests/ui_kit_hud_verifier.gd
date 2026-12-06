extends SceneTree
## UI_BAUKASTEN_2026_12_06, Paket 3a/3b/3c (Einsatz-HUD): Truppkarten, Befehlskacheln, Haltungs-/Feuerknoepfe und das Band unten
## tragen die Panzerplatte (UiKitHud, Stilquelle des HUD). Gewaehlte Wahl (auch im Zustand pressed) mit Ockerkante, Hauptkachel
## als Ockerplatte, gewaehlte Truppkarte mit Ockerlinie. Alle sichtbaren HUD-Controls sind mit und ohne Kit gleich gross und
## gleich platziert. Wiederholte _update_ui-Laeufe behalten dieselben Stilobjekte (kein Neubau pro Refresh).
## Aufbau wie ui_kit_hud_capture_probe (vier Leute, ft1 gewaehlt), kopflos.
var passed := 0
var failed := 0


func _init() -> void:
	call_deferred("_run")


func _check(value: bool, label: String) -> void:
	if value:
		passed += 1
	else:
		failed += 1
	print(("PASS: " if value else "FAIL: ") + label)


func _frames(count: int) -> void:
	for i in count:
		await process_frame


func _file(box: StyleBox) -> String:
	var texture_box := box as StyleBoxTexture
	if texture_box == null or texture_box.texture == null:
		return ""
	return texture_box.texture.resource_path.get_file()


func _visible_controls(layer: Node) -> Array:
	var result: Array = []
	for node: Node in layer.find_children("*", "Control", true, false):
		if (node as Control).is_visible_in_tree():
			result.append(node)
	return result


func _rects(layer: Node) -> Dictionary:
	var result: Dictionary = {}
	for control: Control in _visible_controls(layer):
		result[layer.get_path_to(control)] = [control.get_global_rect(), control.get_combined_minimum_size()]
	return result


func _parameter_buttons(layer: Node) -> Array:
	var result: Array = []
	for control: Control in _visible_controls(layer):
		if control is Button and control.has_meta("a5_parameter_selected"):
			result.append(control)
	return result


func _tiles(layer: Node) -> Array:
	var result: Array = []
	for control: Control in _visible_controls(layer):
		if control is Button and control.get_node_or_null("A5TileIcon") != null:
			result.append(control)
	return result


func _cards(layer: Node) -> Array:
	var result: Array = []
	for control: Control in _visible_controls(layer):
		if control.has_meta("native_a5_portrait_team_card"):
			result.append(control)
	return result


func _run() -> void:
	root.size = Vector2i(1920, 1080)
	var mission: Node = load("res://scenes/tests/mission_reactivity_test.tscn").instantiate()
	var setup: Node = mission.get_node("MissionSetup")
	setup.set("defer_friendly_runtime_activation", false)
	setup.set("selected_team_unit_ids", PackedStringArray(["unit_alpha", "unit_bravo", "unit_charlie", "unit_delta"]))
	setup.set("selected_team_fireteam_ids", PackedStringArray(["ft1", "ft1", "ft2", "ft3"]))
	root.add_child(mission)
	await _frames(24)
	var controller: Node = mission.get_node("TacticalController")
	var layer: Node = controller.get_node("../TacticalUI")
	controller.call("_set_selected_fireteams", PackedStringArray(["ft1"]), false)
	controller.call("_update_ui")
	await _frames(6)
	_check(UiKitHud.is_enabled(), "HUD-Kit ist im Spiel an")

	# Band unten.
	var band := layer.find_child("A5InstrumentSurface", true, false) as Control
	_check(band != null and _file(band.get_theme_stylebox("panel")) == "band.svg", "Band unten mit Metallkante (%s)" % [_file(band.get_theme_stylebox("panel")) if band != null else "-"])

	# Truppkarten: Minikarten der uebrigen Trupps und die grosse Truppkarte des gewaehlten Trupps tragen den Metallrand.
	var cards: Array = _cards(layer)
	var plain_cards: Array = []
	for card: Control in cards:
		var file: String = _file(card.get_theme_stylebox("panel"))
		if file != "hud_karte.svg":
			plain_cards.append("%s(%s)" % [card.name, file])
	_check(cards.size() >= 1 and plain_cards.is_empty(), "Truppkarten im Kitrahmen (%d Minikarten, falsch: %s)" % [cards.size(), plain_cards])
	var team: Control = null
	for control: Control in _visible_controls(layer):
		if control.has_meta("native_a5_parameter_group_left"):
			team = control
	# O10 Runde 5: Auswahl nur ueber die Amber-Eckwinkel, der Kartenrahmen bleibt neutral.
	_check(team != null and _file(team.get_theme_stylebox("panel")) == "hud_karte.svg" and team.get_node_or_null("SelectionCorners") != null, "Gewaehlter Trupp: grosse Truppkarte mit Metallrand, Auswahl nur ueber Eckwinkel (%s)" % [_file(team.get_theme_stylebox("panel")) if team != null else "-"])
	cards.append(team)

	# Haltung/Feuer: gewaehlt (Umschaltzustand pressed) mit Ockerkante, sonst Metallplatte.
	var params: Array = _parameter_buttons(layer)
	var wrong_params: Array = []
	var chosen := 0
	for button: Button in params:
		var selected: bool = bool(button.get_meta("a5_parameter_selected"))
		var expected: String = "knopf_gewaehlt.svg" if selected else "knopf_normal.svg"
		if selected:
			chosen += 1
		var shown: String = _file(button.get_theme_stylebox("pressed" if button.button_pressed else "normal"))
		if _file(button.get_theme_stylebox("normal")) != expected or (selected and shown != "knopf_gewaehlt.svg"):
			wrong_params.append("%s(%s)" % [button.name, shown])
	_check(params.size() >= 4 and chosen >= 1, "Haltungs- und Feuerknoepfe gefunden (%d, gewaehlt %d)" % [params.size(), chosen])
	_check(wrong_params.is_empty(), "Gewaehlte Wahl auch gedrueckt mit Ockerkante, uebrige Metallplatte (falsch: %s)" % [wrong_params])

	# Befehlskacheln: Hauptkachel Ockerplatte, uebrige Metall; gewaehlt Ockerkante.
	var tiles: Array = _tiles(layer)
	var wrong_tiles: Array = []
	for tile: Button in tiles:
		var file: String = _file(tile.get_theme_stylebox("normal"))
		var expected: Array = ["knopf_haupt.svg"] if tile.name == "GoCommandMatrixButton" else ["knopf_normal.svg", "knopf_gewaehlt.svg"]
		if not file in expected:
			wrong_tiles.append("%s(%s)" % [tile.name, file])
	_check(tiles.size() >= 6 and wrong_tiles.is_empty(), "Befehlskacheln in Metall-/Ockerplatten (%d Kacheln, falsch: %s)" % [tiles.size(), wrong_tiles])

	# 3b: Knoepfe mit einmaligem Stilweg (Symbolknoepfe der Truppkarte, Funk, Alle Trupps, Aufsitzen, Plan).
	var once: Array = []
	var wrong_once: Array = []
	for name: String in ["A5CameraFocusButton", "A5DetailsButton", "A5FunkSwitch", "AllFireteamsButton", "A5TeamBoard"]:
		var button := layer.find_child(name, true, false) as Button
		if button == null or not button.is_visible_in_tree():
			continue
		once.append(button)
		if _file(button.get_theme_stylebox("normal")) != "knopf_normal.svg":
			wrong_once.append("%s(%s)" % [name, _file(button.get_theme_stylebox("normal"))])
	_check(once.size() >= 3 and wrong_once.is_empty(), "Symbolknoepfe, Funk, Alle Trupps, Aufsitzen als Metallplatte (%d Knoepfe, falsch: %s)" % [once.size(), wrong_once])
	# 3c: Symbolknoepfe auf den Minikarten der uebrigen Trupps (Kamera zum Trupp, Funk).
	var mini_icons: Array = []
	var wrong_mini: Array = []
	for card: Control in cards:
		for name: String in ["A5CameraFocusButton", "A5FunkSwitch"]:
			var button := card.find_child(name, true, false) as Button
			if button == null or not button.is_visible_in_tree():
				continue
			mini_icons.append(button)
			if _file(button.get_theme_stylebox("normal")) != "knopf_normal.svg":
				wrong_mini.append("%s/%s(%s)" % [card.name, name, _file(button.get_theme_stylebox("normal"))])
	_check(mini_icons.size() >= 2 and wrong_mini.is_empty(), "Minikarten: Kamera- und Funkknoepfe als Metallplatte (%d Knoepfe, falsch: %s)" % [mini_icons.size(), wrong_mini])
	once.append_array(mini_icons)
	var plan := layer.find_child("PlanModeSwitch", true, false) as Button
	_check(plan != null and _file(plan.get_theme_stylebox("normal")) == "knopf_normal.svg" and _file(plan.get_theme_stylebox("pressed")) == "knopf_gewaehlt.svg", "Plan: aus Metallplatte, an Ockerkante (%s/%s)" % [_file(plan.get_theme_stylebox("normal")) if plan != null else "-", _file(plan.get_theme_stylebox("pressed")) if plan != null else "-"])
	if plan != null:
		once.append(plan)

	# Refresh: dieselben Stilobjekte (Zwischenspeicher), kein Neubau pro _update_ui.
	var watched: Array = params + tiles + cards + once
	var before: Array = []
	for control: Control in watched:
		before.append(control.get_theme_stylebox("panel" if control is PanelContainer else "normal"))
	for i in 3:
		controller.call("_update_ui")
		await _frames(1)
	var changed: Array = []
	for index in watched.size():
		var control: Control = watched[index]
		if is_instance_valid(control) and control.get_theme_stylebox("panel" if control is PanelContainer else "normal") != before[index]:
			if control.name == "AllFireteamsButton":
				# Vorbestehend, auch ohne Kit: Controller (style_tactical_button) und MissionShellHud stylen den Knopf in jedem
				# Lauf abwechselnd mit verschiedenen Innenabstaenden (daher auch 28x24 <-> 40x32). Das Kit folgt nur.
				print("INFO: AllFireteamsButton wechselt sein Stilobjekt je Lauf (zwei Besitzer, auch ohne Kit)")
				continue
			changed.append(control.name)
	_check(changed.is_empty(), "Drei weitere _update_ui behalten dieselben Stilobjekte (geaendert: %s)" % [changed])

	# Groessen und Lagen gleich mit und ohne Kit. Beide Seiten nach demselben Cache-Ruecksetzen (set_enabled), damit nur
	# der Stil sich unterscheidet und nicht ein erster gegen einen wiederholten Stilaufbau.
	UiKitHud.set_enabled(controller, true)
	controller.call("_update_ui")
	await _frames(4)
	var with_kit: Dictionary = _rects(layer)
	UiKitHud.set_enabled(controller, false)
	controller.call("_update_ui")
	await _frames(4)
	var without_kit: Dictionary = _rects(layer)
	# Zweites Ruecksetzen ohne Kit: Mindestgroessen, die schon dabei kippen, kommen vom Geometrie-Neuaufbau des HUD
	# (z. B. AllFireteamsButton 28x24 <-> 40x32 bei gleicher Lage), nicht vom Kit. Lagen zaehlen immer.
	UiKitHud.set_enabled(controller, false)
	controller.call("_update_ui")
	await _frames(4)
	var without_again: Dictionary = _rects(layer)
	var moved: Array = []
	for path: NodePath in with_kit:
		if not without_kit.has(path):
			continue
		var a: Array = with_kit[path]
		var b: Array = without_kit[path]
		var unstable: bool = without_again.has(path) and Array(without_again[path])[1] != b[1]
		if a[0] != b[0] or (a[1] != b[1] and not unstable):
			moved.append("%s %s/%s" % [String(path).get_file(), a, b])
		elif a[1] != b[1]:
			print("INFO: %s Mindestgroesse kippt schon beim Ruecksetzen ohne Kit (%s / %s), Lage gleich" % [String(path).get_file(), b[1], Array(without_again[path])[1]])
	_check(with_kit.size() == without_kit.size() and moved.is_empty(), "Alle %d sichtbaren HUD-Controls gleich gross und gleich platziert (ohne Kit %d; abweichend: %s)" % [with_kit.size(), without_kit.size(), moved.slice(0, 4)])
	_check(band != null and _file(band.get_theme_stylebox("panel")) == "", "Ohne Kit: Band im Bestandsstil")
	var kit_left: Array = []
	for button: Button in once:
		if _file(button.get_theme_stylebox("normal")) != "":
			kit_left.append(button.name)
	_check(kit_left.is_empty(), "Ohne Kit: Knoepfe mit einmaligem Stilweg wieder im Bestandsstil (noch Kit: %s)" % [kit_left])
	UiKitHud.set_enabled(controller, true)
	controller.call("_update_ui")
	await _frames(4)
	_check(band != null and _file(band.get_theme_stylebox("panel")) == "band.svg", "Kit wieder an: Band wieder mit Metallkante")
	_finish()


func _finish() -> void:
	print("=== RESULTS: %d passed, %d failed ===" % [passed, failed])
	quit(0 if failed == 0 else 1)

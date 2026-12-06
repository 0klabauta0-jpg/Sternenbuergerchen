extends SceneTree
## UI_BAUKASTEN_2026_12_06: Panzerplatte-Theme laedt vollstaendig; Werkstatt und Bauen (Paket 1) tragen das Kit, ohne dass sich
## Groessen oder Lagen ihrer Bedienelemente aendern (auch Leute & Material, Nachtrag Paket 1); Lämpchen sind eigene Knoten.
## Echter Kampagnenstand, kopflos; Werkstatt ueber den Leisteneintrag geoeffnet (wie werkstatt_bilder_verifier).
var passed := 0
var failed := 0

const KIT_PATH: String = "res://scripts/ui/kit/ui_kit.gd"
const REQUIRED: Array = [
	["panel", "KitWindow"], ["panel", "KitScreen"], ["panel", "KitCard"], ["panel", "KitCardSelectable"], ["panel", "KitCardSelected"],
	["panel", "KitColumn"], ["panel", "KitPlate"], ["panel", "KitRowSelected"],
	["normal", "Button"], ["hover", "Button"], ["pressed", "Button"], ["disabled", "Button"], ["focus", "Button"],
	["normal", "KitPrimaryButton"], ["hover", "KitPrimaryButton"], ["pressed", "KitPrimaryButton"], ["disabled", "KitPrimaryButton"],
	["pressed", "KitToggleButton"], ["hover_pressed", "KitToggleButton"],
	["normal", "KitTab"], ["hover", "KitTab"], ["pressed", "KitTab"],
	["normal", "LineEdit"], ["focus", "LineEdit"], ["background", "ProgressBar"], ["fill", "ProgressBar"],
	["panel", "TooltipPanel"], ["separator", "HSeparator"],
	["panel", "KitLampSlot"], ["panel", "KitLampGruen"], ["panel", "KitLampOcker"], ["panel", "KitLampCyan"], ["panel", "KitLampAus"],
]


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


func _texture_file(box: StyleBox) -> String:
	var texture_box := box as StyleBoxTexture
	if texture_box == null or texture_box.texture == null:
		return ""
	return texture_box.texture.resource_path.get_file()


## Lage und Mindestgroesse der Pilot-Bedienelemente (ohne Titel: er teilt sich die Kopfzeile mit den Lämpchen).
func _measure(nodes: Dictionary) -> Dictionary:
	var result: Dictionary = {}
	for key: String in nodes:
		# Vom Besitzer zwischendurch neu gebaute Knoten sind freigegeben: als "neu gebaut" markieren statt zu vergleichen.
		if not is_instance_valid(nodes[key]):
			result[key] = "neu gebaut"
			continue
		var control: Control = nodes[key]
		result[key] = [control.get_global_rect(), control.get_combined_minimum_size()]
	return result


func _run() -> void:
	# --- Theme ---
	var kit: GDScript = load(KIT_PATH)
	var theme_path: String = String(kit.get("THEME_PATH"))
	_check(ResourceLoader.exists(theme_path), "Theme-Datei vorhanden: " + theme_path)
	var theme: Theme = load(theme_path) as Theme
	_check(theme != null, "Theme laedt als Theme")
	if theme == null:
		_finish()
		return
	var missing: Array = []
	var broken: Array = []
	for entry: Array in REQUIRED:
		if not theme.has_stylebox(String(entry[0]), String(entry[1])):
			missing.append("%s/%s" % entry)
			continue
		var box: StyleBox = theme.get_stylebox(String(entry[0]), String(entry[1]))
		if box is StyleBoxTexture and ((box as StyleBoxTexture).texture == null or (box as StyleBoxTexture).texture.get_width() <= 0):
			broken.append("%s/%s" % entry)
	_check(missing.is_empty(), "Alle Bauteile im Theme (fehlend: %s)" % [missing])
	_check(broken.is_empty(), "Alle Rahmenbilder geladen (kaputt: %s)" % [broken])
	_check(load("res://scripts/ui/tactical_ui_theme.gd").call("get_kit_theme") == theme, "TacticalUITheme.get_kit_theme liefert das gespeicherte Theme")

	# --- Pilot: Werkstatt ---
	load("res://scripts/meta/game_start_contract.gd").request_start(self, "campaign", "new")
	var flow: Node = load("res://scenes/meta/meta_layer_test.tscn").instantiate()
	root.add_child(flow)
	await _frames(4)
	flow.set("_current_meta_view", "homebase")
	var screen: Node = flow.get_node("HomebaseScreen")
	var presenter: Node = screen.get("_operations_presenter")
	screen.call("request_operation", "navigate", {"mode": "base"})
	await _frames(6)
	(presenter.find_child("BaseAction_workshop", true, false) as Button).pressed.emit()
	await _frames(8)
	var drawer: Control = presenter.get("_shell_drawer")
	var services: Control = presenter.get("_services_view")
	_check(String(drawer.call("current_id")) == "workshop", "Werkstatt ist offen")
	var panel: PanelContainer = drawer.call("panel")
	_check(_texture_file(panel.get_theme_stylebox("panel")) == "fenster.svg", "Fensterrahmen ist die Panzerplatte")
	var close_button: Button = drawer.get("_close_button")
	_check(_texture_file(close_button.get_theme_stylebox("normal")) == "knopf_normal.svg", "Schliessen ist ein Metallknopf")
	var footer: Button = services.get("_footer_action")
	_check(_texture_file(footer.get_theme_stylebox("normal")) == "knopf_haupt.svg", "Hauptaktion ist die Ockerplatte")
	var terminal: Control = services.get("_terminal")
	_check(terminal.get_theme_stylebox("panel") is StyleBoxFlat and (terminal.get_theme_stylebox("panel") as StyleBoxFlat).bg_color == Color("111a1d"), "Bildschirm ist dunkel vertieft")
	var lamps: Node = panel.find_child("KitLampen", true, false)
	_check(lamps != null and lamps.find_children("Lampe*", "Panel", true, false).size() == 3, "Drei Lämpchen als eigene Panel-Knoten")
	var buttons: Dictionary = services.get("_campaign_buttons")
	var selected_key: String = String(services.get("_selected_key"))
	var selected_ok := true
	var shown_cards := 0
	for key: String in buttons:
		var card: PanelContainer = buttons[key].card
		if not card.visible:
			continue
		shown_cards += 1
		var file: String = _texture_file(card.get_theme_stylebox("panel"))
		if file.is_empty() or (key == selected_key) != (file == "karte_gewaehlt.svg"):
			selected_ok = false
	_check(shown_cards > 0 and selected_ok, "Karten tragen Kitrahmen, nur die gewaehlte den Ockerrand (%d Karten)" % shown_cards)
	# Kartenwechsel: der Presenter setzt seine Stile neu, das Kit folgt.
	var other_key: String = ""
	for key: String in buttons:
		if key != selected_key and (buttons[key].card as Control).visible and not (buttons[key].button as Button).disabled:
			other_key = key
			break
	if not other_key.is_empty():
		services.call("select_card", other_key)
		await _frames(2)
		_check(_texture_file((buttons[other_key].card as PanelContainer).get_theme_stylebox("panel")) == "karte_gewaehlt.svg", "Neu gewaehlte Karte traegt den Ockerrand")
		_check(_texture_file((buttons[selected_key].card as PanelContainer).get_theme_stylebox("panel")) != "karte_gewaehlt.svg" if not selected_key.is_empty() else true, "Vorige Karte verliert den Ockerrand")

	# --- Groessen bleiben gleich: mit Kit messen, Kit ablegen, erneut messen ---
	var nodes: Dictionary = {"Fenster": panel, "Schliessen": close_button, "Inhalt": drawer.get("_holder"), "Terminal": terminal,
		"Hauptaktion": footer, "Karten": services.get("_cards")}
	for key: String in buttons:
		if (buttons[key].card as Control).visible:
			nodes["Karte " + key] = buttons[key].card
	var with_kit: Dictionary = _measure(nodes)
	kit.call("apply", panel, false)
	kit.call("remove_lamps", close_button.get_parent())
	await _frames(3)
	_check(panel.get_theme_stylebox("panel") is StyleBoxFlat, "Kit abgelegt: Bestandsrahmen wieder da")
	var without_kit: Dictionary = _measure(nodes)
	var moved: Array = []
	for key: String in nodes:
		if key == "Fenster":
			# Die Lämpchenleiste sitzt in der Kopfzeile und hebt nur die Mindestbreite; Lage und Groesse bleiben.
			var window_rect: Rect2 = with_kit[key][0]
			if window_rect != without_kit[key][0] or (with_kit[key][1] as Vector2).x > window_rect.size.x:
				moved.append("%s %s -> %s" % [key, without_kit[key], with_kit[key]])
			continue
		if with_kit[key] != without_kit[key]:
			moved.append("%s %s -> %s" % [key, without_kit[key], with_kit[key]])
	_check(moved.is_empty(), "Pilotgroessen und Lagen gleich mit und ohne Kit (abweichend: %s)" % [moved])
	kit.call("apply", panel, true)
	await _frames(2)

	# --- Paket 1: Bauen traegt das Kit ebenfalls, Groessen bleiben gleich ---
	(presenter.find_child("BaseAction_build", true, false) as Button).pressed.emit()
	await _frames(8)
	_check(String(drawer.call("current_id")) == "build", "Bauen ist offen")
	_check(_texture_file(panel.get_theme_stylebox("panel")) == "fenster.svg", "Bauen: Panzerplatte")
	_check(panel.find_child("KitLampen", true, false) != null, "Bauen: Lämpchen")
	var build_nodes: Dictionary = {"Inhalt": drawer.get("_holder"), "Terminal": terminal, "Hauptaktion": footer, "Karten": services.get("_cards")}
	for key: String in buttons:
		if (buttons[key].card as Control).visible:
			build_nodes["Karte " + key] = buttons[key].card
	var build_kit: Dictionary = _measure(build_nodes)
	kit.call("apply", panel, false)
	await _frames(3)
	var build_plain: Dictionary = _measure(build_nodes)
	var build_moved: Array = []
	for key: String in build_nodes:
		if build_kit[key] != build_plain[key]:
			build_moved.append("%s %s -> %s" % [key, build_plain[key], build_kit[key]])
	_check(build_moved.is_empty(), "Bauen: Groessen und Lagen gleich mit und ohne Kit (abweichend: %s)" % [build_moved])
	kit.call("apply", panel, true)
	await _frames(2)

	# --- Nachtrag Paket 1: Leute & Material traegt das Kit; jedes sichtbare Element im Inhalt bleibt an Lage und Groesse ---
	screen.call("request_operation", "navigate", {"mode": "personnel"})
	await _frames(8)
	_check(String(drawer.call("current_id")) == "people", "Leute & Material ist offen")
	_check(_texture_file(panel.get_theme_stylebox("panel")) == "fenster.svg", "Leute & Material: Panzerplatte")
	_check(panel.find_child("KitLampen", true, false) != null, "Leute & Material: Lämpchen")
	var people_nodes: Dictionary = {}
	var holder: Control = drawer.get("_holder")
	var index := 0
	for node: Node in holder.find_children("*", "Control", true, false):
		var control := node as Control
		if control.is_visible_in_tree():
			people_nodes["%03d %s" % [index, control.name]] = control
			index += 1
	var people_kit: Dictionary = _measure(people_nodes)
	kit.call("apply", panel, false)
	await _frames(3)
	var people_plain: Dictionary = _measure(people_nodes)
	var people_moved: Array = []
	var people_rebuilt: Array = []
	for key: String in people_nodes:
		if people_plain[key] is String:
			people_rebuilt.append(key)
		elif people_kit[key] != people_plain[key]:
			people_moved.append("%s %s -> %s" % [key, people_plain[key], people_kit[key]])
	print("INFO: Leute & Material, zwischendurch neu gebaut: %s" % [people_rebuilt])
	_check(index > 20 and people_moved.is_empty(), "Leute & Material: %d Elemente gleich mit und ohne Kit (abweichend: %s)" % [index, people_moved.slice(0, 6)])
	kit.call("apply", panel, true)
	await _frames(2)
	var flat_cards := true
	for key: String in buttons:
		if not (buttons[key].card.get_theme_stylebox("panel") is StyleBoxFlat):
			flat_cards = false
	_check(flat_cards, "Zurueckgegebene Werkstattkarten wieder im Bestandsstil")
	screen.call("request_operation", "navigate", {"mode": "base"})
	await _frames(6)
	(presenter.find_child("BaseAction_workshop", true, false) as Button).pressed.emit()
	await _frames(8)
	_check(_texture_file(panel.get_theme_stylebox("panel")) == "fenster.svg", "Zurueck in der Werkstatt: Panzerplatte wieder an")
	_finish()


func _finish() -> void:
	print("=== RESULTS: %d passed, %d failed ===" % [passed, failed])
	quit(0 if failed == 0 else 1)

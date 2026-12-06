extends SceneTree
## UI_BAUKASTEN_2026_12_06, Paket 2a: Sternkarte im Rahmen traegt die Panzerplatte (Baum und Spalten als durchscheinende Platte,
## gewaehlte Baumzeile mit Ockermarke, Knoepfe als Metallplatte, Filter-Chips als Umschaltplatte), ohne dass sich Lage oder Groesse
## eines sichtbaren Elements aendert; Streifen "Treibstoff & Reichweite" mit Kitfenster und Lämpchen; spaeter gebaute Knoepfe
## werden nachgekleidet. Echter Kampagnenstand, kopflos; Sternkarte direkt aus der Basis geoeffnet.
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


func _texture_file(box: StyleBox) -> String:
	var texture_box := box as StyleBoxTexture
	if texture_box == null or texture_box.texture == null:
		return ""
	return texture_box.texture.resource_path.get_file()


func _visible_controls(roots: Array) -> Dictionary:
	var result: Dictionary = {}
	var index := 0
	for root: Control in roots:
		for node: Node in [root] + root.find_children("*", "Control", true, false):
			var control := node as Control
			if control.is_visible_in_tree():
				result["%03d %s" % [index, control.name]] = control
				index += 1
	return result


func _measure(nodes: Dictionary) -> Dictionary:
	var result: Dictionary = {}
	for key: String in nodes:
		if not is_instance_valid(nodes[key]):
			result[key] = "neu gebaut"
			continue
		var control: Control = nodes[key]
		result[key] = [control.get_global_rect(), control.get_combined_minimum_size()]
	return result


func _run() -> void:
	load("res://scripts/meta/game_start_contract.gd").request_start(self, "campaign", "new")
	var flow: Node = load("res://scenes/meta/meta_layer_test.tscn").instantiate()
	root.add_child(flow)
	await _frames(4)
	flow.set("_current_meta_view", "homebase")
	flow.get_node("HomebaseScreen").call("request_operation", "navigate", {"mode": "base"})
	await _frames(6)
	flow.call("_show_star_map")
	await _frames(10)
	var screen: Control = flow.get("_star_map_screen") as Control
	_check(screen != null and screen.is_visible_in_tree(), "Sternkarte ist offen")
	if screen == null:
		_finish()
		return
	var roots: Array = screen.call("_kit_roots")
	var tree: Tree = screen.get("_navigation")
	var details: Control = screen.get("_details")
	var orbit_left: Control = screen.get("_orbit_left")
	var system_button: Button = screen.get("_system_button")
	var filters: Dictionary = screen.get("_filter_buttons")
	_check(roots.size() == 5, "Fuenf Kitwurzeln: Baum, Schiffsspalte, Zielfeld, Kartenknoepfe, Gesamtansicht (%d)" % roots.size())
	_check(UiKit.is_active(tree) and UiKit.is_active(details), "Kit an Baum und Zielfeld aktiv")
	_check(_texture_file(tree.get_theme_stylebox("panel")) == "spalte.svg", "Baum ist eine durchscheinende Spaltenplatte")
	_check(_texture_file(tree.get_theme_stylebox("selected")) == "zeile_gewaehlt.svg", "Gewaehlte Baumzeile mit Ockerkante und Marke links")
	_check(tree.get_theme_stylebox("cursor") is StyleBoxEmpty, "Baum-Cursor bleibt leer (keine Rahmen je Zeile)")
	_check(_texture_file(details.get_theme_stylebox("panel")) == "spalte.svg", "Zielfeld ist eine Spaltenplatte")
	_check(_texture_file(orbit_left.get_theme_stylebox("panel")) == "spalte.svg", "Schiffsspalte (Orbitansicht) ist eine Spaltenplatte")
	_check(_texture_file(system_button.get_theme_stylebox("normal")) == "knopf_normal.svg", "Kartenknopf System ist ein Metallknopf")
	var chip: Button = filters.get("jobs") as Button
	_check(chip != null and _texture_file(chip.get_theme_stylebox("pressed")) == "knopf_aktiv.svg", "Filter-Chip eingeschaltet: Platte mit Leuchtstreifen")
	_check(chip != null and chip.get_theme_color("font_color") == UiKit.TEXT_MUTED and chip.get_theme_color("font_pressed_color") == UiKit.TEXT, "Filter-Chip: aus gedaempft, an hell")
	var fill := (tree.get_theme_stylebox("panel") as StyleBoxTexture)
	var image: Image = fill.texture.get_image() if fill != null else null
	_check(image != null and image.get_pixel(24, 24).a < 0.8, "Spaltenplatte laesst die Karte durchscheinen")

	# Groessen und Lagen: jedes sichtbare Element unter den Kitwurzeln gleich mit und ohne Kit.
	var nodes: Dictionary = _visible_controls(roots)
	var with_kit: Dictionary = _measure(nodes)
	for kit_root: Control in roots:
		UiKit.apply(kit_root, false)
	await _frames(3)
	_check(tree.get_theme_stylebox("panel") is StyleBoxFlat, "Kit abgelegt: Bestandsspalte wieder da")
	var plain: Dictionary = _measure(nodes)
	var moved: Array = []
	var rebuilt: Array = []
	for key: String in nodes:
		if plain[key] is String or with_kit[key] is String:
			rebuilt.append(key)
		elif with_kit[key] != plain[key]:
			moved.append("%s %s -> %s" % [key, plain[key], with_kit[key]])
	print("INFO: Sternkarte, zwischendurch neu gebaut: %s" % [rebuilt])
	_check(nodes.size() > 20 and moved.is_empty(), "Sternkarte: %d Elemente gleich mit und ohne Kit (abweichend: %s)" % [nodes.size(), moved.slice(0, 6)])
	screen.call("_apply_kit")
	await _frames(2)
	_check(_texture_file(tree.get_theme_stylebox("panel")) == "spalte.svg", "Kit wieder angelegt")

	# Spaeter gebaute Knoepfe (z. B. "Ort ansehen") werden gesammelt nachgekleidet.
	var visit_list: Control = screen.get("_visit_list")
	var late := Button.new()
	late.name = "LateKitProbe"
	late.text = "Spaeter Knopf"
	visit_list.add_child(late)
	await _frames(3)
	_check(_texture_file(late.get_theme_stylebox("normal")) == "knopf_normal.svg", "Spaeter gebauter Knopf traegt das Kit")
	late.queue_free()

	# Streifen "Treibstoff & Reichweite": Kitfenster mit Lämpchen.
	screen.set("_fuel_pinned", true)
	screen.call("_update_fuel_help")
	await _frames(6)
	var drawer: Control = screen.get("_shell_drawer")
	var panel: Control = drawer.get("_panel")
	_check(String(drawer.call("current_id")) == "fuel", "Treibstoff & Reichweite ist offen")
	_check(_texture_file(panel.get_theme_stylebox("panel")) == "fenster.svg", "Treibstoff & Reichweite: Panzerplatte")
	_check(panel.find_child("KitLampen", true, false) != null, "Treibstoff & Reichweite: Lämpchen")
	_finish()


func _finish() -> void:
	print("=== RESULTS: %d passed, %d failed ===" % [passed, failed])
	quit(0 if failed == 0 else 1)

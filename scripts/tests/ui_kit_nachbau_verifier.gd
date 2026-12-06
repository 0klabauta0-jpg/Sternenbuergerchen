extends SceneTree
## UI_BAUKASTEN_2026_12_06: Knoten, die ein Fensterbesitzer nach dem Oeffnen neu baut, erscheinen sofort in der Panzerplatte
## (UiKit.watch am Fenster-Root), nicht im Bestandsstil bis zum naechsten Oeffnen.
## 1. Leute & Material: echter Neubau der Personenzeilen durch den Besitzer (_update_roster), danach Stil aller neuen Kitknoten.
## 2. Werkstatt: neuer Knopf und neue Karte in einem Raster nachgebaut, danach Kitstil.
## 3. Kit abgelegt (Fenster ohne Kit): neu gebaute Knoten bleiben im Bestandsstil.
## Echter Kampagnenstand, kopflos.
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


func _ids(root: Node) -> Dictionary:
	var result: Dictionary = {}
	for node: Node in root.find_children("*", "Control", true, false):
		result[node.get_instance_id()] = true
	return result


## Neue sichtbare Knoten (nicht in before), die das Kit umkleidet (Knopf, Karte, Feld, Balken).
func _new_styled(root: Node, before: Dictionary) -> Array:
	var fresh: Array = []
	for node: Node in root.find_children("*", "Control", true, false):
		var control := node as Control
		if before.has(node.get_instance_id()) or not control.is_visible_in_tree():
			continue
		if String(UiKit._role(control)) in ["button", "primary", "tab", "card", "field", "bar"]:
			fresh.append(control)
	return fresh


func _run() -> void:
	load("res://scripts/meta/game_start_contract.gd").request_start(self, "campaign", "new")
	var flow: Node = load("res://scenes/meta/meta_layer_test.tscn").instantiate()
	root.add_child(flow)
	await _frames(4)
	flow.set("_current_meta_view", "homebase")
	var screen: Node = flow.get_node("HomebaseScreen")
	var presenter: Node = screen.get("_operations_presenter")
	screen.call("request_operation", "navigate", {"mode": "base"})
	await _frames(6)
	var drawer: Control = presenter.get("_shell_drawer")
	var panel: Control = drawer.get("_panel")

	# --- 1. Leute & Material: echter Neubau durch den Besitzer ---
	screen.call("request_operation", "navigate", {"mode": "personnel"})
	await _frames(8)
	_check(String(drawer.call("current_id")) == "people", "Leute & Material ist offen")
	_check(UiKit.is_watching(panel) and UiKit.dispatcher_connected(), "Fenster-Root beobachtet neue Knoten (UiKit.watch, Verteiler verbunden)")
	# Personalliste: der Besitzer baut fehlende Personenzeilen (Karte mit Knopf) beim naechsten Stand neu (_update_roster).
	var rows: Dictionary = presenter.get("_rows")
	var roster: Control = presenter.get("_roster_list")
	_check(not rows.is_empty() and panel.is_ancestor_of(roster), "Personalliste mit Zeilen liegt im Kitfenster")
	var before: Dictionary = _ids(roster)
	var dropped: Array = rows.keys().slice(0, 2)
	for key: Variant in dropped:
		var old_root: Control = Dictionary(rows[key]).root
		old_root.get_parent().remove_child(old_root)
		old_root.queue_free()
		rows.erase(key)
	presenter.call("refresh")
	await _frames(2)
	var fresh: Array = _new_styled(roster, before)
	var plain: Array = []
	for control: Control in fresh:
		if not control.has_meta(UiKit.META_APPLIED):
			plain.append("%s(%s)" % [control.name, UiKit._role(control)])
	var rebuilt := 0
	for key: Variant in dropped:
		if rows.has(key): rebuilt += 1
	print("INFO: Personalliste neu gebaut: %d Zeilen, %d neue Kitknoten" % [rebuilt, fresh.size()])
	_check(rebuilt == dropped.size() and fresh.size() > 0, "Besitzer hat die Zeilen wirklich neu gebaut (%d Zeilen, %d neue Kitknoten)" % [rebuilt, fresh.size()])
	_check(plain.is_empty(), "Alle neu gebauten Knoepfe und Karten in der Panzerplatte (ohne Kit: %s)" % [plain.slice(0, 6)])
	var button: Button = null
	for control: Control in fresh:
		if control is Button: button = control
	_check(button != null and _texture_file(button.get_theme_stylebox("normal")) != "", "Neuer Zeilenknopf zeigt eine Kitplatte (%s)" % [_texture_file(button.get_theme_stylebox("normal")) if button != null else "-"])

	# --- 2. Werkstatt: Knopf und Rasterkarte nachgebaut ---
	screen.call("request_operation", "navigate", {"mode": "base"})
	await _frames(6)
	(presenter.find_child("BaseAction_workshop", true, false) as Button).pressed.emit()
	await _frames(8)
	_check(String(drawer.call("current_id")) == "workshop", "Werkstatt ist offen")
	var holder: Control = drawer.get("_holder")
	var host := holder.find_children("*", "VBoxContainer", true, false)[0] as VBoxContainer
	var late_button := Button.new()
	late_button.name = "LateButton"
	late_button.text = "Spaeter Knopf"
	late_button.add_theme_stylebox_override("normal", TacticalUITheme.new_box(UiTokens.SURFACE_2, UiTokens.LINE, 1, Vector4(8, 4, 8, 4)))
	var grid := GridContainer.new()
	grid.name = "LateGrid"
	var late_card := PanelContainer.new()
	late_card.name = "LateCard"
	late_card.add_theme_stylebox_override("panel", TacticalUITheme.new_box(UiTokens.SURFACE_1, UiTokens.LINE, 1, Vector4(8, 8, 8, 8)))
	grid.add_child(late_card)
	host.add_child(late_button)
	host.add_child(grid)
	await _frames(2)
	_check(_texture_file(late_button.get_theme_stylebox("normal")) == "knopf_normal.svg", "Nachgebauter Knopf traegt die Metallplatte")
	_check(_texture_file(late_card.get_theme_stylebox("panel")) == "karte_waehlbar.svg", "Nachgebaute Rasterkarte traegt den Kitrahmen")
	_check(late_button.get_theme_stylebox("normal").get_margin(SIDE_LEFT) == 8.0, "Innenabstand der nachgebauten Knoepfe bleibt (8 px)")
	late_button.queue_free()
	grid.queue_free()
	await _frames(1)

	# --- 3. Ohne Kit: Nachbau bleibt im Bestandsstil ---
	UiKit.apply(panel, false)
	await _frames(1)
	var plain_button := Button.new()
	plain_button.name = "PlainButton"
	var flat := TacticalUITheme.new_box(UiTokens.SURFACE_2, UiTokens.LINE, 1, Vector4(8, 4, 8, 4))
	plain_button.add_theme_stylebox_override("normal", flat)
	host.add_child(plain_button)
	await _frames(2)
	_check(plain_button.get_theme_stylebox("normal") == flat, "Kit abgelegt: Nachbau bleibt im Bestandsstil")
	plain_button.queue_free()
	drawer.call("_apply_kit")
	await _frames(1)

	# --- 4. Fenster zu: Verteiler an node_added getrennt (kostet ausserhalb offener Kitfenster nichts) ---
	drawer.call("close")
	await _frames(2)
	_check(not UiKit.is_watching(panel), "Geschlossenes Fenster wird nicht mehr beobachtet")
	_check(not UiKit.dispatcher_connected(), "Kein Kitfenster offen: kein Verteiler an SceneTree.node_added")
	(presenter.find_child("BaseAction_workshop", true, false) as Button).pressed.emit()
	await _frames(6)
	_check(UiKit.dispatcher_connected(), "Wieder geoeffnet: Verteiler wieder verbunden")
	drawer.visible = false
	await _frames(1)
	_check(not UiKit.dispatcher_connected(), "Fenster verborgen (z. B. Einsatzstart): Verteiler getrennt")
	drawer.visible = true
	_finish()


func _finish() -> void:
	print("=== RESULTS: %d passed, %d failed ===" % [passed, failed])
	quit(0 if failed == 0 else 1)

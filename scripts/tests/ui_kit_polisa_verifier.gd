extends SceneTree
## UI_BAUKASTEN_2026_12_06, Paket 2b: Polisa-Station in der Panzerplatte. Menue und Laden sind deckende Tafeln (tafel.svg),
## Knoepfe Metallplatten, Produktkarten Kitkarten. Groessen und Positionen aller sichtbaren Controls sind mit und ohne Kit
## gleich. Seitenwechsel baut die Karten neu; die neuen Karten erscheinen sofort im Kit (UiKit.watch). Station verborgen:
## kein Verteiler an node_added. Fixture-Adapter wie polisa_recruit_ui_wiring_verifier, kopflos.
class FixtureAdapter extends Node:
	func get_polisa_globe_controller() -> Node: return null
	func get_polisa_snapshot() -> Dictionary:
		var offers := {
			"rifle_std": {"category": "infantry", "item_id": "rifle", "name": "Sturmgewehr M4", "unit_price": 120, "unlimited": true},
			"pistol_std": {"category": "infantry", "item_id": "pistol", "name": "Dienstpistole", "unit_price": 60, "unlimited": true},
			"ammo_rifle": {"category": "infantry", "item_id": "ammo_rifle", "name": "Gewehrmunition", "unit_price": 10, "unlimited": true},
			"backpack": {"category": "infantry", "item_id": "backpack", "name": "Rucksack", "unit_price": 40, "unlimited": false},
		}
		return {"service_ready": true, "campaign_mode": true, "craft_id": "ship", "craft_name": "Pallasch", "credits": 900,
			"fuel": 60.0, "fuel_capacity": 100.0, "local_crafts": [{"craft_id": "ship", "name": "Pallasch"}], "stock": {"backpack": 3},
			"offers": offers, "inventory": {}, "people": [{"unit_id": "u1", "name": "Mara Voss", "equipment_allowed": true}]}
	func request_operation(_operation: String, _payload: Dictionary = {}) -> Dictionary:
		return {"ok": true}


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


func _rects(screen: Control) -> Dictionary:
	var result: Dictionary = {}
	for node: Node in screen.find_children("*", "Control", true, false):
		var control := node as Control
		if control.is_visible_in_tree():
			result[screen.get_path_to(control)] = [control.get_global_rect(), control.get_combined_minimum_size()]
	return result


func _cards(screen: Control) -> Array:
	var cards: Array = []
	for node: Node in screen.find_children("*", "PanelContainer", true, false):
		if node.get_meta(UiKit.META_ROLE, "") == "card" and (node as Control).is_visible_in_tree():
			cards.append(node)
	return cards


func _buttons(root: Control) -> Array:
	var buttons: Array = []
	for node: Node in root.find_children("*", "Button", true, false):
		if (node as Control).is_visible_in_tree():
			buttons.append(node)
	return buttons


func _run() -> void:
	var adapter := FixtureAdapter.new()
	root.add_child(adapter)
	var screen: Control = load("res://scripts/ui/polisa_station_screen.gd").new()
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(screen)
	screen.theme = TacticalUITheme.get_theme()
	screen.call("configure", adapter)
	screen.call("refresh", adapter.get_polisa_snapshot())
	await _frames(4)
	var roots: Array = screen.get("_kit_roots")
	_check(roots.size() == 2, "Menue und Laden sind Kit-Roots")
	for kit_root: Control in roots:
		_check(_file(kit_root.get_theme_stylebox("panel")) == "tafel.svg", "%s ist deckende Tafel (%s)" % [kit_root.name, _file(kit_root.get_theme_stylebox("panel"))])
	var menu: Control = roots[0]
	var plain: Array = []
	for button: Button in _buttons(menu):
		if not _file(button.get_theme_stylebox("normal")).begins_with("knopf_"):
			plain.append(button.name)
	_check(_buttons(menu).size() > 0 and plain.is_empty(), "Menueknoepfe tragen Metallplatten (ohne: %s)" % [plain])
	_check(UiKit.is_watching(menu) and UiKit.dispatcher_connected(), "Sichtbare Station beobachtet neue Knoten")

	# Laden: Seite Handwaffen, Karten werden neu gebaut und erscheinen sofort im Kit.
	screen.call("_select_page", "infantry")
	screen.call("refresh", adapter.get_polisa_snapshot())
	await _frames(4)
	var cards: Array = _cards(screen)
	var off_cards: Array = []
	for card: PanelContainer in cards:
		if not _file(card.get_theme_stylebox("panel")).begins_with("karte_"):
			off_cards.append(card.name)
	_check(cards.size() >= 4, "Laden zeigt Produktkarten (%d)" % cards.size())
	_check(off_cards.is_empty(), "Neu gebaute Produktkarten im Kitrahmen (ohne: %s)" % [off_cards])
	var shop: Control = roots[1]
	var plain_shop: Array = []
	for button: Button in _buttons(shop):
		if not _file(button.get_theme_stylebox("normal")).begins_with("knopf_"):
			plain_shop.append(button.name)
	_check(plain_shop.is_empty(), "Ladenknoepfe tragen Metallplatten (ohne: %s)" % [plain_shop.slice(0, 6)])

	# Groessen und Positionen gleich mit und ohne Kit.
	var with_kit: Dictionary = _rects(screen)
	for kit_root: Control in roots:
		UiKit.apply(kit_root, false)
	await _frames(3)
	var without_kit: Dictionary = _rects(screen)
	var moved: Array = []
	for path: NodePath in with_kit:
		if not without_kit.has(path) or without_kit[path] != with_kit[path]:
			moved.append(String(path).get_file())
	_check(with_kit.size() == without_kit.size() and moved.is_empty(), "Alle %d sichtbaren Controls gleich gross und gleich platziert (abweichend: %s)" % [with_kit.size(), moved.slice(0, 6)])
	_check(_file(shop.get_theme_stylebox("panel")) != "tafel.svg", "Ohne Kit: Laden im Bestandsstil")
	screen.call("_apply_kit")
	await _frames(1)

	# Verborgen: Verteiler getrennt; wieder sichtbar: wieder verbunden.
	screen.visible = false
	await _frames(1)
	_check(not UiKit.dispatcher_connected(), "Station verborgen: kein Verteiler an node_added")
	screen.visible = true
	await _frames(1)
	_check(UiKit.dispatcher_connected(), "Station wieder sichtbar: Verteiler verbunden")
	screen.queue_free()
	await _frames(2)
	_check(not UiKit.dispatcher_connected(), "Station entfernt: Verteiler getrennt")
	_finish()


func _finish() -> void:
	print("=== RESULTS: %d passed, %d failed ===" % [passed, failed])
	quit(0 if failed == 0 else 1)

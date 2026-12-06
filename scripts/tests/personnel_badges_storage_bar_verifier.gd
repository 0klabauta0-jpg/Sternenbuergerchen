extends SceneTree
## Playtest-Befunde 06.12.2026 (exe 53acf8ac7), Punkte 4 und 5, Task docs/tasks/LEUTE_MATERIAL_EIGNUNG_ZEILE_HINWEIS_2026_12_06.md.
## Echte Heimatbasis, neue Kampagne, Streifen "Leute & Material" offen, Anja Voss gewaehlt.
## Punkt 4: Eignungszeichen stehen in der Zeile "Hauptrolle" und ueberschneiden die Figurenvorschau nicht.
## Punkt 5: die alte Leiste "Menge / Ziel / Verschieben / Fach / Ausruesten" ist in Leute und Material nicht mehr sichtbar.
## Start: godot_console.exe --headless --path . -s res://scripts/tests/personnel_badges_storage_bar_verifier.gd

var _passed := 0
var _failed := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, label: String) -> void:
	if ok:
		_passed += 1
		print("PASS: ", label)
	else:
		_failed += 1
		print("FAIL: ", label)


func _settle(frames: int) -> void:
	for i in frames:
		await process_frame


func _visible(name: String) -> Control:
	for node: Node in root.find_children(name, "", true, false):
		if node is Control and (node as Control).is_visible_in_tree():
			return node
	return null


func _run() -> void:
	create_timer(150.0).timeout.connect(func() -> void:
		print("FAIL: Zeitlimit")
		quit(2))
	load("res://scripts/meta/game_start_contract.gd").request_start(self, "campaign", "new")
	var flow: Node = load("res://scenes/meta/meta_layer_test.tscn").instantiate()
	root.add_child(flow)
	await _settle(40)
	for node in root.find_children("*", "", true, false):
		var script: Script = node.get_script()
		if script != null and script.resource_path.ends_with("campaign_intro_cards.gd"):
			node.call("skip")
	var screen: Control = flow.get_node("HomebaseScreen")
	var presenter: Control = screen.get("_operations_presenter")
	screen.call("request_operation", "navigate", {"mode": "base"})
	await _settle(6)
	presenter.call("set_nav_collapsed", false)
	((presenter.get("_shell_rail") as Control).call("entry_button", "personnel") as Button).pressed.emit()
	await _settle(12)
	screen.call("request_operation", "focus_unit", {"unit_id": "campaign_leader"})
	await _settle(24)

	# --- Punkt 4: Eignungszeichen ---
	var badges := _visible("PersonnelBadges")
	var role := _visible("PrimaryRole")
	var preview := _visible("PersonnelBodyPreview")
	_check(badges != null and role != null and preview != null, "Eignung, Hauptrolle und Figurenvorschau sichtbar")
	if badges != null and role != null and preview != null:
		_check(badges.get_parent() == role.get_parent() and String(badges.get_parent().name) == "PrimaryRoleLine", "Eignungszeichen stehen in der Zeile der Hauptrolle")
		var badge_icons := badges.find_children("RankBadge_*", "", true, false)
		_check(not badge_icons.is_empty(), "Anja Voss zeigt mindestens ein Eignungszeichen (%d)" % badge_icons.size())
		var badge_rect := badges.get_global_rect()
		var role_rect := role.get_global_rect()
		var preview_rect := preview.get_global_rect()
		print("INFO badges=%s role=%s preview=%s" % [badge_rect, role_rect, preview_rect])
		_check(badge_rect.position.x >= role_rect.end.x - 1.0, "Eignungszeichen rechts neben dem Rollentext")
		_check(absf(badge_rect.get_center().y - role_rect.get_center().y) <= 6.0, "Eignungszeichen auf der Hoehe des Rollentexts")
		_check(not badge_rect.intersects(preview_rect), "Eignungszeichen ragen nicht in die Figurenvorschau")
		_check(preview_rect.position.y >= badge_rect.end.y, "Figur beginnt unter der Eignungszeile")

	# --- Punkt 5: alte Leiste ---
	_check(_visible("StorageActions") == null, "Leiste Menge/Ziel/Verschieben/Fach/Ausruesten in Leute und Material nicht sichtbar")
	var panel: Node = null
	for node: Node in root.find_children("PersonnelInventory", "", true, false):
		if node is Control and (node as Control).is_visible_in_tree():
			panel = node
	_check(panel != null, "Leute-und-Material-Panel gefunden")
	if panel != null:
		for field: String in ["_amount", "_target", "_transfer", "_slot_target", "_equip", "_remove_backpack", "_remove_armor"]:
			var control: Control = panel.get(field)
			_check(control == null or not control.is_visible_in_tree(), "%s in Leute und Material nicht sichtbar" % field)
		var bag: Control = panel.get("_bag_preview")
		_check(bag != null and String(bag.get("accepted_type")) == "inventory_item", "Rucksack-Block nimmt Gegenstaende per Ziehen an")
	flow.queue_free()
	await process_frame
	await _check_backpack_drag()
	print("=== RESULTS: %d passed, %d failed ===" % [_passed, _failed])
	await process_frame
	quit(0 if _failed == 0 else 1)


## Punkt 5: Rucksack anlegen und ablegen ohne Leiste, nur per Ziehen (Panel allein, Befehl wie frueher ueber die Leiste).
func _check_backpack_drag() -> void:
	var panel: VBoxContainer = load("res://scripts/ui/components/personnel_inventory_panel.gd").new()
	panel.size = Vector2(1100, 700)
	root.add_child(panel)
	var storage: Control = panel.call("detach_storage")
	root.add_child(storage)
	panel.call("set_storage_size", 600.0, 600.0)
	var requests: Array = []
	panel.connect("operation_requested", func(operation: String, payload: Dictionary) -> void: requests.append([operation, payload]))
	var unit := {"id": "u1", "name": "Test", "loadout": {"armor": "suit", "weapon_1": "rifle", "weapon_2": "none"}}
	var accessible := ["base:homebase", "unit:u1:backpack"]
	var no_bag := {"base:homebase": {"capacity": 200, "items": {"backpack": 1}}, "unit:u1:backpack": {"capacity": 0, "armor_chip_capacity": 1, "items": {}}}
	panel.call("update_snapshot", no_bag, unit, "", accessible, true, null)
	await _settle(3)
	var bag: Control = panel.get("_bag_preview")
	_check(Dictionary(bag.get("drag_payload")).is_empty(), "Ohne Rucksack ist der Stauraum nicht ziehbar")
	panel.call("_drop_to_personal", {"type": "inventory_item", "source_container_id": "base:homebase", "item_id": "backpack"})
	var last: Array = requests.back() if not requests.is_empty() else ["", {}]
	_check(last[0] == "inventory_equip" and String(last[1].get("slot", "")) == "backpack" and String(last[1].get("item_id", "")) == "backpack" and String(last[1].get("source_container_id", "")) == "base:homebase", "Rucksack auf den Stauraum ziehen legt ihn an (inventory_equip, Fach Rucksack): %s" % str(last))
	panel.call("_drop_to_personal", {"type": "inventory_item", "source_container_id": "base:homebase", "item_id": "ammo_light"})
	last = requests.back()
	_check(last[0] == "inventory_transfer" and String(last[1].get("destination_container_id", "")) == "unit:u1:backpack", "Anderer Gegenstand auf den Stauraum wandert hinein (inventory_transfer)")
	var worn := {"base:homebase": {"capacity": 200, "items": {}}, "unit:u1:backpack": {"capacity": 12, "armor_chip_capacity": 1, "items": {}}}
	panel.call("update_snapshot", worn, unit, "", accessible, true, null)
	await _settle(3)
	var payload: Dictionary = bag.get("drag_payload")
	_check(String(payload.get("type", "")) == "equipped_item" and String(payload.get("slot", "")) == "backpack", "Getragener leerer Rucksack ist ziehbar: %s" % str(payload))
	_check(bool(panel.call("_storage_accepts", payload)), "Lager nimmt den gezogenen Rucksack an")
	panel.call("_unequip_to", payload, "base:homebase")
	last = requests.back()
	_check(last[0] == "inventory_equip" and String(last[1].get("slot", "")) == "backpack" and String(last[1].get("item_id", "")) == "none" and String(last[1].get("source_container_id", "")) == "base:homebase", "Rucksack ins Lager ziehen legt ihn ab (wie frueher 'Rucksack ablegen'): %s" % str(last))
	var filled := {"base:homebase": {"capacity": 200, "items": {}}, "unit:u1:backpack": {"capacity": 12, "armor_chip_capacity": 1, "items": {"ammo_light": 2}}}
	panel.call("update_snapshot", filled, unit, "", accessible, true, null)
	await _settle(3)
	_check(Dictionary(bag.get("drag_payload")).is_empty(), "Voller Rucksack ist nicht als Ganzes ziehbar (Inhalt bleibt einzeln ziehbar)")
	storage.queue_free()
	panel.queue_free()
	await process_frame

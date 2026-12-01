extends SceneTree
## Paket O7 "Leute und Material": ein Streifen mit drei Spalten fuer Personal, Trupp und Lager; Lager ohne Scrollen;
## jedes Fach per Ziehen befuellbar und (wo die Regel es kennt) leerbar; Ablage ins Leere fliegt zurueck; Doppelklick
## oeffnet das Charakterblatt; Werte als Punkte; Verwundung mit Restzeit; Knoepfe so breit wie ihr Text; nichts ragt bei
## 1280 heraus; Esc schliesst erst das Blatt, dann den Streifen.
## Start: godot_console.exe --headless --path . -s scripts/tests/people_material_o7_verifier.gd (APPDATA umbiegen)

const PRESENTER: GDScript = preload("res://scripts/meta/homebase_operations_presenter.gd")
const DRAG: GDScript = preload("res://scripts/meta/operations_drag_surface.gd")
const ITEMS: GDScript = preload("res://scripts/mission/inventory_transfer_contract.gd")
const SHEET: GDScript = preload("res://scripts/meta/character_sheet_view.gd")
const LEADER := "campaign_leader"

class FixtureOwner extends Control:
	var snapshot: Dictionary = {}
	var inventory: Dictionary = {}
	var equips: Array = []
	var _character_sheet_open := false
	func get_operations_snapshot() -> Dictionary:
		return snapshot.duplicate(true)
	func request_operation(operation: String, payload: Dictionary) -> Dictionary:
		if operation == "inventory_equip":
			equips.append(payload.duplicate())
		return {"ok": true, "message": ""}
	func get_personnel_inventory_view(_unit_id: String, operations_snapshot: Dictionary = {}) -> Dictionary:
		var unit: Dictionary = Dictionary(operations_snapshot.get("focused_unit", {}))
		return {"inventory": inventory.duplicate(true), "unit": unit, "craft_id": "", "accessible": inventory.keys(), "equipment_allowed": true, "actor": null, "person": unit}

var passed := 0
var failed := 0
var flow: Node
var screen: Control
var presenter: Control
var rail: Control
var drawer: Control


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, label: String) -> void:
	if ok:
		passed += 1
		print("PASS ", label)
	else:
		failed += 1
		print("FAIL ", label)


func _settle(frames: int = 8) -> void:
	for i in frames:
		await process_frame


func _run() -> void:
	root.size = Vector2i(1920, 1080)
	load("res://scripts/meta/game_start_contract.gd").request_start(self, "campaign", "new")
	flow = load("res://scenes/meta/meta_layer_test.tscn").instantiate()
	root.add_child(flow)
	await _settle(30)
	screen = flow.get_node("HomebaseScreen")
	presenter = screen.get("_operations_presenter")
	rail = presenter.get("_shell_rail")
	drawer = presenter.get("_shell_drawer")
	presenter.call("set_nav_collapsed", false)
	await _check_entries("1920x1080")
	await _check_strict_1280()
	await _check_slots_real()
	await _check_slots_fixture()
	await _check_fly_back()
	await _check_double_click_and_escape()
	_check_wound_and_dots()
	flow.queue_free()
	await process_frame
	print("PEOPLE_MATERIAL_O7 passed=%d failed=%d" % [passed, failed])
	quit(1 if failed else 0)


func _open(entry: String) -> void:
	screen.call("request_operation", "navigate", {"mode": "base"})
	await _settle(6)
	(rail.call("entry_button", entry) as Button).pressed.emit()
	await _settle(12)


## Personal, Trupp und Lager oeffnen denselben Streifen mit vier sichtbaren Spaltenflaechen (links oben/unten, Mitte, rechts).
func _check_entries(tag: String) -> void:
	for entry: String in ["personnel", "squad", "inventory"]:
		await _open(entry)
		_check(String(drawer.call("current_id")) == "people" and String(drawer.call("current_kind")) == "strip", "%s %s oeffnet den Streifen 'people' (beobachtet %s)" % [tag, entry, String(drawer.call("current_id"))])
		_check(String((drawer.get("_title_label") as Label).text) == "Leute und Material", "%s %s: Titel 'Leute und Material'" % [tag, entry])
		# A2: Personal, Trupp und Lager teilen den einen sichtbaren Leisteneintrag "Leute & Material" (personnel).
		_check(String(rail.call("active_id")) == "personnel", "%s %s: Leisteneintrag 'Leute & Material' aktiv" % [tag, entry])
		var focus: Dictionary = {"personnel": "roster", "squad": "squad", "inventory": "storage"}
		var amber_titles := 0
		var lines_on: Array = []
		for key: String in ["roster", "squad", "equipment", "storage"]:
			var column: Control = (presenter.get("_columns") as Dictionary)[key]
			amber_titles += int((column.get_meta("title_label") as Label).get_theme_color("font_color") == UiTokens.AMBER)
			if (column.get_meta("focus_line") as ColorRect).color == UiTokens.AMBER:
				lines_on.append(key)
		_check(amber_titles == 0, "%s %s: keine Spaltenueberschrift ist amber" % [tag, entry])
		_check(lines_on == [focus[entry]], "%s %s: nur die passende Spalte traegt den AMBER-Strich (%s)" % [tag, entry, str(lines_on)])
		var marked: Array = []
		for id: String in rail.call("entry_ids"):
			var box: StyleBox = (rail.call("entry_button", id) as Button).get_theme_stylebox("normal")
			if box is StyleBoxFlat and (box as StyleBoxFlat).border_color == UiTokens.AMBER:
				marked.append(id)
		_check(marked == ["personnel"],"%s %s: genau ein Leisteneintrag ist markiert (%s)" % [tag, entry, str(marked)])
		_check_raster("%s %s" % [tag, entry])
		_check_columns("%s %s" % [tag, entry], Rect2(Vector2.ZERO, root.get_visible_rect().size))
	var names_ok := true
	for pair: Array in [["personnel", "Navigate_personnel"], ["squad", "Navigate_squad"], ["inventory", "BaseAction_inventory"]]:
		names_ok = names_ok and presenter.find_child(String(pair[1]), true, false) == rail.call("entry_button", pair[0])
	_check(names_ok, "%s: Knotennamen der Leisteneintraege bleiben" % tag)


## Lager als Raster: quadratische Faecher, leere Faecher sichtbar, Schiffsfracht auch als Raster, Belegung in der Kopfzeile.
func _check_raster(tag: String) -> void:
	var base: Control = _base_box()
	var grid: GridContainer = base.find_child("StorageGrid", true, false) as GridContainer if base != null else null
	_check(grid != null and grid.columns >= 3, "%s: Basislager ist ein Raster (%d Spalten)" % [tag, grid.columns if grid != null else 0])
	if grid == null:
		return
	var squares := true
	var empties := 0
	var tiles := 0
	for cell: Control in grid.get_children():
		squares = squares and absf(cell.size.x - cell.size.y) <= 1.0
		empties += int(cell.name.begins_with("EmptyCell"))
		tiles += int(cell.name.begins_with("StorageTile_"))
	_check(squares and tiles > 0 and empties > 0, "%s: Faecher quadratisch, belegte (%d) und leere (%d) sichtbar" % [tag, tiles, empties])
	# Korrektur 3: belegt (SURFACE_3, Rand) und leer (dunkel, ohne Rand) klar unterscheidbar; Bild >= 50 % der Kachel; Name ungekuerzt.
	var filled_box: StyleBoxFlat = null
	var empty_box: StyleBoxFlat = null
	var big_icons := true
	var names_ok := true
	for cell: Control in grid.get_children():
		var box: StyleBox = (cell as PanelContainer).get_theme_stylebox("panel")
		if cell.name.begins_with("EmptyCell") and box is StyleBoxFlat:
			empty_box = box
		elif cell.name.begins_with("StorageTile_"):
			if box is StyleBoxFlat:
				filled_box = box
			var icon: TextureRect = null
			for child in cell.find_children("*", "TextureRect", true, false):
				icon = child
			big_icons = big_icons and icon != null and icon.size.x >= cell.size.x * 0.5 - 0.5
			var tile_name: Label = cell.find_child("TileName", true, false) as Label
			if tile_name != null:
				names_ok = names_ok and tile_name.autowrap_mode != TextServer.AUTOWRAP_OFF and not tile_name.clip_text and tile_name.text_overrun_behavior == TextServer.OVERRUN_NO_TRIMMING
	_check(filled_box != null and empty_box != null and filled_box.border_width_left >= 1 and empty_box.border_width_left == 0 and empty_box.bg_color.get_luminance() < filled_box.bg_color.get_luminance() - 0.03, "%s: belegte und leere Faecher klar unterscheidbar" % tag)
	_check(big_icons, "%s: Bild in der Kachel mindestens halb so breit wie die Kachel" % tag)
	_check(names_ok, "%s: Kachelnamen ungekuerzt (Umbruch statt '…')" % tag)
	var amount: Label = grid.find_child("TileAmount", true, false) as Label
	_check(amount != null and amount.get_theme_font_size("font_size") >= UiTokens.FONT_16, "%s: Menge gross in der Kachel" % tag)
	var ship: Control = null
	for node in presenter.find_children("Inventory_craft_*", "", true, false):
		if (node as Control).is_visible_in_tree():
			ship = node
	_check(ship == null or ship.find_child("StorageGrid", true, false) != null, "%s: Schiffsfracht ebenfalls als Raster" % tag)
	var header_ok := false
	for label in base.find_children("*", "Label", true, false):
		header_ok = header_ok or (label as Label).text.begins_with("Basislager · ") and (label as Label).text.contains(" / ")
	_check(header_ok, "%s: Kopfzeile 'Basislager · n / m'" % tag)
	var small := 0
	for label in (presenter.get("_columns") as Dictionary).storage.find_children("*", "Label", true, false):
		small += int((label as Label).is_visible_in_tree() and not (label as Label).text.is_empty() and (label as Label).get_theme_font_size("font_size") < UiTokens.FONT_14)
	_check(small == 0, "%s: keine Schrift unter 14 im Lager (%d)" % [tag, small])


func _check_columns(tag: String, view: Rect2) -> void:
	var columns: Dictionary = presenter.get("_columns")
	var strip: Control = drawer.call("panel")
	var strip_rect: Rect2 = strip.get_global_rect()
	_check(view.grow(1.0).encloses(strip_rect), "%s: Streifen liegt im Bild (%s)" % [tag, str(strip_rect)])
	var rects: Dictionary = {}
	for key: String in ["roster", "squad", "equipment", "storage"]:
		var column: Control = columns[key]
		rects[key] = column.get_global_rect()
		_check(column.is_visible_in_tree() and (rects[key] as Rect2).size.x > 100.0, "%s: Spalte %s sichtbar (%s)" % [tag, key, str(rects[key])])
		_check(strip_rect.grow(1.0).encloses(rects[key]), "%s: Spalte %s liegt im Streifen" % [tag, key])
	_check((rects.roster as Rect2).end.y <= (rects.squad as Rect2).position.y + 1.0 and absf((rects.roster as Rect2).position.x - (rects.squad as Rect2).position.x) < 1.0, "%s: Trupp unter Personal (links)" % tag)
	_check((rects.roster as Rect2).end.x <= (rects.equipment as Rect2).position.x + 1.0 and (rects.equipment as Rect2).end.x <= (rects.storage as Rect2).position.x + 1.0, "%s: drei Spalten nebeneinander: Leute, Person, Lager (%s | %s | %s)" % [tag, str(rects.roster), str(rects.equipment), str(rects.storage)])
	_check((rects.equipment as Rect2).size.x <= 620.5, "%s: Personenspalte hoechstens 620 breit" % tag)
	var storage: Control = columns.storage
	var area: Node = storage.find_child("StorageArea", true, false)
	if area != null:
		var parts: Array = []
		parts.append("col=%s min=%s" % [str(storage.size), str(storage.get_combined_minimum_size())])
		for child in area.get_children():
			parts.append("%s=%.0f min %s" % [child.name, (child as Control).size.y, str((child as Control).get_combined_minimum_size())])
		var grid: Control = storage.find_child("StorageGrid", true, false) as Control
		if grid != null:
			parts.append("grid min %s cols %d first %s" % [str(grid.get_combined_minimum_size()), int(grid.get("columns")), str((grid.get_child(0) as Control).get_combined_minimum_size()) if grid.get_child_count() > 0 else "-"])
		for child in (area.get_child(0) as Node).get_children():
			parts.append("%s=%.0fx%.0f" % [child.name, (child as Control).size.x, (child as Control).size.y])
		print("STORAGE ", tag, " ", parts)
	var scrolls := 0
	for node in storage.find_children("*", "ScrollContainer", true, false):
		scrolls += int((node as Control).is_visible_in_tree())
	for node in storage.find_children("*", "ScrollBar", true, false):
		scrolls += int((node as Control).is_visible_in_tree())
	_check(scrolls == 0, "%s: Lager ohne Scrollbereich und Scrollbalken (%d)" % [tag, scrolls])
	var base_box: Control = presenter.find_child("Inventory_base_homebase", true, false) as Control
	_check(base_box != null and base_box.is_visible_in_tree() and (rects.storage as Rect2).grow(1.0).encloses(base_box.get_global_rect()), "%s: Basislager ganz in der Lager-Spalte" % tag)
	for key: String in ["roster", "squad", "equipment", "storage"]:
		var worst := 0.0
		var worst_name := ""
		var column_rect: Rect2 = rects[key]
		for node in (columns[key] as Control).find_children("*", "Control", true, false):
			var control := node as Control
			if not control.is_visible_in_tree() or control.size.x <= 0.0 or control.top_level:
				continue
			var r: Rect2 = control.get_global_rect()
			var out: float = maxf(r.end.x - column_rect.end.x, column_rect.position.x - r.position.x)
			if out > worst:
				worst = out
				worst_name = control.name
		_check(worst <= 1.0, "%s: nichts ragt waagerecht aus Spalte %s (%.1f %s)" % [tag, key, worst, worst_name])
	var narrow: Array[String] = []
	for node in strip.find_children("*", "Button", true, false):
		var button := node as Button
		if not button.is_visible_in_tree() or button.text.is_empty() or button is OptionButton or button.autowrap_mode != TextServer.AUTOWRAP_OFF:
			continue
		var font: Font = button.get_theme_font("font")
		var need: float = font.get_string_size(button.text, HORIZONTAL_ALIGNMENT_LEFT, -1, button.get_theme_font_size("font_size")).x
		var style: StyleBox = button.get_theme_stylebox("normal")
		if style != null:
			need += style.get_margin(SIDE_LEFT) + style.get_margin(SIDE_RIGHT)
		if button.icon != null:
			need += 16.0
		if button.size.x + 1.0 < need:
			narrow.append("%s (%.0f < %.0f)" % [button.text, button.size.x, need])
	_check(narrow.is_empty(), "%s: jeder Knopf ist mindestens so breit wie sein Text %s" % [tag, str(narrow)])
	_check_font_floor("%s Streifen" % tag, strip)


## Keine sichtbare Schrift unter FONT_14 (Labels, Knoepfe, Auswahllisten, Eingabefelder samt Platzhalter).
func _check_font_floor(tag: String, host: Control) -> void:
	var small: Array[String] = []
	for node in host.find_children("*", "Control", true, false):
		var control := node as Control
		if not control.is_visible_in_tree():
			continue
		var text: String = ""
		if control is Label:
			text = (control as Label).text
		elif control is Button:
			text = (control as Button).text
		elif control is LineEdit:
			text = (control as LineEdit).text if not (control as LineEdit).text.is_empty() else (control as LineEdit).placeholder_text
		if text.strip_edges().is_empty():
			continue
		var font_size: int = control.get_theme_font_size("font_size")
		if font_size < UiTokens.FONT_14:
			small.append("%s '%s' %d" % [control.name, text.left(24), font_size])
	_check(small.is_empty(), "%s: keine Schrift unter 14 %s" % [tag, str(small.slice(0, 6))])


## Echtes 1280 x 720 (logische Groesse 1280): drei Spalten, nichts ragt heraus.
func _check_strict_1280() -> void:
	root.size = Vector2i(1280, 720)
	root.content_scale_size = Vector2i(1280, 720)
	await _settle(10)
	await _open("squad")
	screen.call("request_operation", "focus_unit", {"unit_id": LEADER})
	await _settle(12)
	_check_columns("1280x720", Rect2(Vector2.ZERO, Vector2(1280, 720)))
	root.size = Vector2i(1920, 1080)
	root.content_scale_size = Vector2i(1920, 1080)
	await _settle(10)


func _view() -> Dictionary:
	return screen.call("get_personnel_inventory_view", LEADER)


func _slot(key: String) -> Control:
	return (presenter.get("_inventory_panel") as Node).find_child("InventorySlot_" + key, true, false) as Control


func _base_box() -> Control:
	return presenter.find_child("Inventory_base_homebase", true, false) as Control


func _drop(target: Control, payload: Dictionary) -> bool:
	if target == null or not bool(target.call("_can_drop_data", Vector2(4, 4), payload)):
		return false
	target.call("_drop_data", Vector2(4, 4), payload)
	return true


## Echte Kampagne: Sekundaer befuellen und leeren, Primaer tauschen, Ruestungsfach befuellen und leeren.
func _check_slots_real() -> void:
	await _open("squad")
	screen.call("request_operation", "focus_unit", {"unit_id": LEADER})
	await _settle(12)
	var base_items: Dictionary = Dictionary(Dictionary(_view().inventory).get("base:homebase", {}).get("items", {}))
	var weapon: String = "pistol" if int(base_items.get("pistol", 0)) > 0 else ""
	_check(not weapon.is_empty(), "Testlage: Pistole im Basislager (%s)" % str(base_items))
	var item := {"type": "inventory_item", "source_container_id": "base:homebase", "item_id": weapon, "label": "Pistole"}
	_check(not bool(_slot("armor").call("_can_drop_data", Vector2(4, 4), item)), "Ruestungsfach lehnt eine Pistole ab")
	var before: int = int(base_items.get(weapon, 0))
	_check(_drop(_slot("weapon_2"), item), "Sekundaer nimmt die Pistole an")
	await _settle(8)
	_check(String(Dictionary(_view().unit).loadout.weapon_2) == weapon, "Sekundaer ist befuellt (%s)" % String(Dictionary(_view().unit).loadout.weapon_2))
	var out: Dictionary = Dictionary(_slot("weapon_2").get("drag_payload"))
	_check(String(out.get("type", "")) == "equipped_item" and String(out.get("slot", "")) == "weapon_2", "befuelltes Sekundaer-Fach ist ziehbar (%s)" % str(out))
	_check(_drop(_base_box(), out), "Basislager nimmt das Teil aus dem Fach an")
	await _settle(8)
	_check(String(Dictionary(_view().unit).loadout.weapon_2) == "none", "Sekundaer ist nach dem Ziehen ins Lager leer")
	_check(int(Dictionary(_view().inventory)["base:homebase"].items.get(weapon, 0)) == before, "Pistole liegt wieder im Basislager")
	_check(Dictionary(_slot("weapon_1").get("drag_payload")).is_empty(), "Primaer wird nur getauscht (Regel kennt kein Leeren)")
	var medic: int = int(Dictionary(_view().inventory)["base:homebase"].items.get("medictool", 0))
	if medic > 0:
		_check(_drop(_slot("weapon_1"), {"type": "inventory_item", "source_container_id": "base:homebase", "item_id": "medictool", "label": "Sanitätsgerät"}), "Primaer nimmt das Sanitaetsgeraet an")
		await _settle(8)
		_check(String(Dictionary(_view().unit).loadout.weapon_1) == "medictool", "Primaer getauscht")
	var bag: Control = presenter.find_child("CarriedBackpack", true, false) as Control
	var ammo := {"type": "inventory_item", "source_container_id": "base:homebase", "item_id": "ammo_light", "label": "Magazin"}
	_check(bag != null and bag.is_visible_in_tree() and _drop(bag, ammo), "Ruestungsfach/Rucksack-Block nimmt ein Magazin an")
	await _settle(8)
	var personal: String = "unit:%s:backpack" % LEADER
	_check(int(Dictionary(_view().inventory)[personal].items.get("ammo_light", 0)) > 0, "Magazin liegt im Fach der Person")
	var source: Control = null
	for node in presenter.find_child("CarriedBackpack", true, false).find_children("*", "PanelContainer", true, false):
		if "drag_payload" in node and String(Dictionary(node.get("drag_payload")).get("item_id", "")) == "ammo_light":
			source = node
	_check(source != null, "Magazin im Fach ist ziehbar")
	if source != null:
		_check(_drop(_base_box(), Dictionary(source.get("drag_payload"))), "Basislager nimmt das Magazin zurueck")
		await _settle(8)
		_check(int(Dictionary(_view().inventory)[personal].items.get("ammo_light", 0)) == 0, "Fach der Person ist wieder leer")


## Ruestung (in der Kampagne liegt keine im Lager): mit Testbesitzer, der die Befehle mitschreibt.
func _check_slots_fixture() -> void:
	var owner := FixtureOwner.new()
	var unit := {"id": "fx", "name": "Test", "role": "Test", "status": "", "loadout": {"armor": "suit", "weapon_1": "pistol", "weapon_2": "none"}, "can_edit": true}
	owner.snapshot = {"singleplayer": {"supply": {"inventory": {"base:homebase": {}}}}, "mode": "squad", "roster": [unit], "focused_unit": unit, "focused_fireteam_id": "", "focused_fireteam": {}, "fireteams": [], "selected_craft": {}, "crafts": [], "missions": [], "loadout_options": {}}
	owner.inventory = {"base:homebase": {"capacity": 200, "items": {"armor_light": 1, "pistol": 1}}, "unit:fx:backpack": {"capacity": 0, "armor_chip_capacity": 1, "items": {}}}
	root.add_child(owner)
	owner.size = Vector2(1920, 1080)
	var fixture: Control = PRESENTER.new()
	fixture.call("configure", owner)
	owner.add_child(fixture)
	await _settle(4)
	fixture.set_process(false)
	fixture.call("refresh")
	await _settle(4)
	var armor: Control = (fixture.get("_inventory_panel") as Node).find_child("InventorySlot_armor", true, false) as Control
	var light := {"type": "inventory_item", "source_container_id": "base:homebase", "item_id": "armor_light", "label": "Leichte Rüstung"}
	_check(armor != null and _drop(armor, light), "Ruestungsfach nimmt leichte Ruestung an")
	_check(not owner.equips.is_empty() and String(owner.equips.back().slot) == "armor" and String(owner.equips.back().item_id) == "armor_light", "Ablegen ins Ruestungsfach schickt 'inventory_equip' armor_light")
	unit.loadout.armor = "light"
	owner.snapshot.focused_unit = unit
	owner.snapshot.roster = [unit]
	fixture.call("refresh")
	await _settle(4)
	armor = (fixture.get("_inventory_panel") as Node).find_child("InventorySlot_armor", true, false) as Control
	var out: Dictionary = Dictionary(armor.get("drag_payload"))
	var box: Control = fixture.find_child("Inventory_base_homebase", true, false) as Control
	_check(String(out.get("type", "")) == "equipped_item" and _drop(box, out), "angelegte Ruestung laesst sich ins Basislager ziehen")
	_check(String(owner.equips.back().slot) == "armor" and String(owner.equips.back().item_id) == "suit" and String(owner.equips.back().source_container_id) == "base:homebase", "Leeren schickt denselben Befehl wie 'Ruestung ablegen' (Anzug, Ziel Basislager)")
	owner.queue_free()
	await _settle(2)


## Ablage ins Leere: Rueckflug zur Ausgangslage (T_200), reduziert sofort; Einrasten zeigt AMBER/RED.
func _check_fly_back() -> void:
	await _open("inventory")
	screen.call("request_operation", "focus_unit", {"unit_id": LEADER})
	await _settle(12)
	var source: Control = null
	for node in _base_box().find_children("*", "PanelContainer", true, false):
		if "drag_payload" in node and not Dictionary(node.get("drag_payload")).is_empty() and (node as Control).is_visible_in_tree():
			source = node
			break
	_check(source != null, "Basislager hat eine ziehbare Kachel")
	if source == null:
		return
	var payload: Dictionary = Dictionary(source.get("drag_payload"))
	var stock_before: Dictionary = Dictionary(_view().inventory).duplicate(true)
	var started: int = DRAG.flights_started
	_check(bool(source.call("begin_drag")) and root.gui_is_dragging(), "Ziehen beginnt (Abheben)")
	var preview_card: Control = null
	for node in root.find_children("DragCard", "", true, false):
		preview_card = node as Control
	_check(preview_card != null and preview_card.get_theme_stylebox("panel") is StyleBoxFlat and (preview_card.get_theme_stylebox("panel") as StyleBoxFlat).shadow_size > 0, "Vorschau ist eine Karte mit Schatten")
	await create_timer(UiTokens.T_100 + 0.1).timeout
	_check(preview_card != null and preview_card.scale.is_equal_approx(UiMotion.LIFT_SCALE), "Vorschau ist angehoben (scale %s)" % str(preview_card.scale if preview_card != null else Vector2.ZERO))
	_check(preview_card != null and absf(preview_card.rotation_degrees - 4.0) < 0.5, "Vorschau leicht gedreht (~4°)")
	_check(preview_card != null and preview_card.size.is_equal_approx(source.size), "gezogene Kachel hat Kachelgroesse (%s / %s)" % [str(preview_card.size if preview_card != null else Vector2.ZERO), str(source.size)])
	_check(preview_card != null and preview_card.position.x > 0.0 and preview_card.position.y + preview_card.size.y <= 0.0, "Vorschau steht oben rechts neben dem Zeiger")
	_check(bool(source.call("is_gap_shown")), "Quelle zeigt eine gestrichelte Luecke")
	var fits: bool = ITEMS.compatible(String(payload.get("item_id", "")), "weapon_2")
	_slot("weapon_2").call("_can_drop_data", Vector2(4, 4), payload)
	_check(String(_slot("weapon_2").call("get_drop_state")) == ("valid" if fits else "invalid"), "Sekundaer zeigt %s beim Darueberziehen" % ("AMBER" if fits else "RED"))
	_check(bool(DRAG.guide_visible(self)) == fits, "Fuehrungslinie Quelle -> Ziel nur bei gueltigem Ziel")
	# Korrektur 4: Zeiger am linken Fachrand; die Karte steht links daneben und verdeckt das Ziel nicht.
	if preview_card != null:
		var target_rect: Rect2 = _slot("weapon_2").get_global_rect()
		var cursor := Vector2(target_rect.position.x + 4.0, target_rect.get_center().y)
		var card_rect := Rect2(cursor + preview_card.position, preview_card.size * preview_card.scale.x)
		_check(not card_rect.grow(-4.0).intersects(target_rect), "gezogene Karte verdeckt das Zielfach nicht (%s / %s)" % [str(card_rect), str(target_rect)])
		if fits:
			var end: Vector2 = DRAG.guide_end()
			var on_edge: bool = target_rect.grow(0.5).has_point(end) and not target_rect.grow(-0.5).has_point(end)
			_check(on_edge, "Fuehrungslinie endet am Rand des Zielfachs (%s)" % str(end))
	_check(_slot("weapon_2").get_node_or_null("DropHighlight") != null, "Markierung ist gezeichnet")
	_slot("armor").call("_can_drop_data", Vector2(4, 4), payload)
	_check(String(_slot("armor").call("get_drop_state")) == "invalid", "Ruestungsfach zeigt RED fuer %s" % String(payload.get("item_id", "")))
	_check(not bool(DRAG.guide_visible(self)), "keine Fuehrungslinie ueber einem ungueltigen Fach")
	_check(DRAG.preview_border() == UiTokens.RED, "ungueltig: gezogene Karte mit RED-Rand")
	var reason: Control = _slot("armor").get_node_or_null("DropReason") as Control
	var reason_text: Label = reason.find_child("ReasonText", true, false) as Label if reason != null else null
	_check(reason_text != null and reason_text.text.begins_with("Passt nicht") and reason_text.get_theme_font_size("font_size") >= UiTokens.FONT_14 and reason_text.get_theme_color("font_color") == UiTokens.RED, "ungueltig: Marke mit Grund am Fach (%s)" % (reason_text.text if reason_text != null else "-"))
	var badge: Control = reason.find_child("ReasonBadge", true, false) as Control if reason != null else null
	_check(badge != null and not badge.get_global_rect().intersects(_slot("armor").get_global_rect()), "ungueltig: Marke steht ausserhalb des Fachs (%s)" % str(badge.get_global_rect() if badge != null else Rect2()))
	var image: TextureRect = null
	for node in _slot("weapon_1").find_children("*", "TextureRect", true, false):
		image = node
	_check(image != null and image.texture != null, "belegtes Fach (Primaer) zeigt das Gegenstandsbild")
	_check(String(_slot("weapon_2").call("get_drop_state")) == "", "vorige Markierung ist weg, wenn ein anderes Ziel markiert wird")
	await _release_in_void()
	await _settle(4)
	_check(not root.gui_is_dragging(), "Ziehen ist beendet")
	_check(DRAG.flights_started == started + 1, "Ablage ins Leere startet den Rueckflug")
	_check(String(_slot("armor").call("get_drop_state")) == "", "Markierung nach dem Ziehen entfernt")
	_check(not bool(source.call("is_gap_shown")), "Luecke nach dem Ziehen entfernt")
	var layer: Node = root.get_node_or_null("UiDragLayer")
	var ghost: Control = layer.get_node_or_null("DragGhost") as Control if layer != null else null
	_check(ghost != null, "Abbild fliegt zurueck")
	if ghost != null:
		var target: Vector2 = ghost.get_meta("fly_target")
		var origin_center: Vector2 = source.get_global_rect().get_center()
		_check(target.distance_to(origin_center - ghost.size * 0.5) < 2.0, "Ziel des Rueckflugs ist die Ausgangslage")
		await create_timer(UiTokens.T_200 + 0.03).timeout
		_check(is_instance_valid(ghost) and ghost.position.distance_to(target) < 1.0, "nach T_200 steht das Abbild an der Ausgangslage")
		await create_timer(0.2).timeout
		_check(not is_instance_valid(ghost), "Abbild danach entfernt")
	_check(Dictionary(_view().inventory) == stock_before, "Lager unveraendert nach Ablage ins Leere")
	UiMotion.set_reduced(true)
	var instant: int = DRAG.flights_instant
	source.call("begin_drag")
	await _settle(2)
	await _release_in_void()
	await _settle(4)
	_check(not root.gui_is_dragging(), "Bewegungen reduziert: Ziehen ist beendet")
	if root.gui_is_dragging():
		root.gui_cancel_drag()
	_check(DRAG.flights_instant == instant + 1 and (layer == null or layer.get_node_or_null("DragGhost") == null), "Bewegungen reduziert: sofort Endzustand, kein Abbild")
	UiMotion.set_reduced(false)


func _release_in_void() -> void:
	var point: Vector2 = root.get_final_transform() * Vector2(900, 12)
	var motion := InputEventMouseMotion.new()
	motion.position = point
	motion.global_position = point
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(motion)
	await process_frame
	var release := InputEventMouseButton.new()
	release.button_index = MOUSE_BUTTON_LEFT
	release.pressed = false
	release.position = point
	release.global_position = point
	root.push_input(release)
	await process_frame


func _double_click(control: Control) -> void:
	var point: Vector2 = root.get_final_transform() * control.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = point
	motion.global_position = point
	root.push_input(motion)
	await process_frame
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.double_click = true
	click.button_mask = MOUSE_BUTTON_MASK_LEFT
	click.position = point
	click.global_position = point
	root.push_input(click)
	await process_frame
	var up := click.duplicate() as InputEventMouseButton
	up.pressed = false
	up.double_click = false
	up.button_mask = 0
	root.push_input(up)
	await process_frame


func _escape() -> void:
	var key := InputEventKey.new()
	key.keycode = KEY_ESCAPE
	key.physical_keycode = KEY_ESCAPE
	key.pressed = true
	root.push_input(key)
	await process_frame
	var up := key.duplicate() as InputEventKey
	up.pressed = false
	root.push_input(up)
	await process_frame


func _sheet_open() -> bool:
	var popup: Control = screen.get_node_or_null("CharacterSheetPopup") as Control
	return bool(screen.get("_character_sheet_open")) and popup != null and popup.is_visible_in_tree()


func _check_double_click_and_escape() -> void:
	await _open("personnel")
	var rows: Dictionary = presenter.get("_rows")
	var focus: Button = Dictionary(rows.get(LEADER, {})).get("focus") as Button
	_check(focus != null and focus.is_visible_in_tree(), "Personalzeile der Person sichtbar")
	if focus != null:
		await _double_click(focus)
		await _settle(10)
	_check(_sheet_open() and String(screen.get("_focused_unit_id")) == LEADER, "Doppelklick in der Personalliste oeffnet das Charakterblatt")
	var popup: Control = screen.get_node("CharacterSheetPopup")
	await _settle(3)
	var scrim: Control = presenter.find_child("CharacterSheetScrim", true, false) as Control
	_check(scrim != null and scrim.is_visible_in_tree() and scrim.get_global_rect().encloses(drawer.call("panel").get_global_rect()), "Blatt dunkelt den Streifen darunter ab (kein Anschnitt)")
	var inventory_column: Control = popup.find_child("CharacterInventoryScroll", true, false) as Control
	_check(inventory_column != null and not inventory_column.visible, "Blatt zeigt im Streifen kein zweites Lager mit Faechern")
	var header: Label = popup.find_child("PopupHeaderLabel", true, false) as Label
	_check(header != null and header.get_theme_font_size("font_size") == UiTokens.FONT_26, "Ueberschrift des Blatts FONT_26")
	var toggles := 0
	for key: String in ["values", "core", "communication", "behavior"]:
		var toggle: Control = popup.find_child("CharacterSheetToggle_" + key, true, false) as Control
		toggles += int(toggle != null and toggle.is_visible_in_tree())
	_check(toggles == 0, "Werte als feste Abschnitte ohne Klappknoepfe (%d sichtbar)" % toggles)
	var any_toggle := 0
	for node in popup.find_children("CharacterSheetToggle_*", "Button", true, false):
		any_toggle += int((node as Control).is_visible_in_tree())
	_check(any_toggle == 0, "Blatt ohne jeden Klappknopf (%d sichtbar)" % any_toggle)
	var framed: Array = []
	for node in popup.find_children("Character*Overview", "PanelContainer", true, false):
		if (node as Control).is_visible_in_tree() and not ((node as PanelContainer).get_theme_stylebox("panel") is StyleBoxEmpty):
			framed.append(node.name)
	_check(framed.is_empty(), "Blatt-Abschnitte ohne eigenen Rahmen %s" % str(framed))
	_check(popup.size.x <= 760.5 and absf(popup.get_global_rect().get_center().x - root.get_visible_rect().size.x * 0.5) < 2.0, "Blatt ueber dem Streifen hoechstens 760 breit und mittig (%s)" % str(popup.get_global_rect()))
	_check_font_floor("Charakterblatt", popup)
	var dots: Control = popup.find_child("ReadOnlyMetricBar_accuracy", true, false) as Control
	_check(dots != null and dots.has_method("filled_count") and dots.is_visible_in_tree(), "Kernwert als Punkte gezeichnet (Treffsicherheit)")
	var numbers := 0
	var values: Control = popup.find_child("CharacterSheetDetails_values", true, false) as Control
	if values != null:
		for node in values.find_children("ReadOnlyMetricValue_*", "Label", true, false):
			numbers += int((node as Control).is_visible_in_tree())
	_check(values != null and numbers == 0, "Werte ohne sichtbare Zahlen (%d Zahlen sichtbar)" % numbers)
	await _escape()
	await _settle(6)
	_check(not _sheet_open() and String(drawer.call("current_id")) == "people", "Esc schliesst zuerst das Charakterblatt, der Streifen bleibt")
	await _escape()
	await _settle(6)
	_check(String(drawer.call("current_id")).is_empty(), "zweites Esc schliesst den Streifen")
	screen.call("request_operation", "navigate", {"mode": "base"})
	await _settle(6)
	var base: Control = presenter.get("_base")
	base.call("_select_person", LEADER)
	await _settle(12)
	var portrait: Control = base.get("_person_portrait")
	_check(portrait != null and portrait.is_visible_in_tree(), "Porträt im Band sichtbar")
	if portrait != null:
		await _double_click(portrait)
		await _settle(10)
	_check(_sheet_open(), "Doppelklick auf das Porträt im Band oeffnet das Charakterblatt")
	await _escape()
	await _settle(6)
	_check(not _sheet_open(), "Esc schliesst das Charakterblatt auch ohne Streifen")


## Verwundung: Stufe und Restzeit aus dem Erholungsstand, Ring = Restanteil; Werte als Punkte.
func _check_wound_and_dots() -> void:
	var profile: Variant = Dictionary(screen.get("_profiles_by_id")).get(LEADER)
	_check(profile != null, "Profil der Person vorhanden")
	if profile == null:
		return
	var old_status: Variant = profile.availability_status
	var old_state: Variant = profile.recovery_state
	profile.availability_status = "wounded"
	profile.recovery_state = {"state": "wounded", "severity": "medium", "seconds_total": 600.0, "seconds_remaining": 300.0, "source": "campaign_casualty"}
	var host := VBoxContainer.new()
	root.add_child(host)
	SHEET.render(host, profile, {"editable_metrics": false, "compact_read_only": true, "expand_details": true})
	var wound: Control = host.find_child("CharacterWoundOverview", true, false) as Control
	var text: Label = host.find_child("WoundRemaining", true, false) as Label
	var ring: Control = host.find_child("WoundRing", true, false) as Control
	_check(wound != null, "Charakterblatt zeigt den Abschnitt VERWUNDUNG")
	_check(text != null and text.text.contains("mittel") and text.text.contains("5:00"), "Verwundung mit Stufe und Restzeit (%s)" % (text.text if text != null else "-"))
	_check(ring != null and is_equal_approx(float(ring.get("fraction")), 0.5), "Ring zeigt den Restanteil (Haelfte)")
	var dots: Control = host.find_child("ReadOnlyMetricBar_accuracy", true, false) as Control
	var expected: int = roundi(clampf(float(Dictionary(profile.skill_values).get("accuracy", 0.0)), 0.0, 1.0) * 5.0)
	_check(dots != null and int(dots.call("filled_count")) == expected, "Punkte = Wert in Fuenfteln (%d)" % expected)
	profile.availability_status = old_status
	profile.recovery_state = old_state
	host.queue_free()
	var healthy := VBoxContainer.new()
	root.add_child(healthy)
	SHEET.render(healthy, profile, {"editable_metrics": false, "compact_read_only": true})
	_check(healthy.find_child("CharacterWoundOverview", true, false) == null or not old_status == "wounded", "ohne Verwundung kein Abschnitt VERWUNDUNG")
	healthy.queue_free()

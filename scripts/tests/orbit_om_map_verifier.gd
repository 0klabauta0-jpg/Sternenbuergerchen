extends SceneTree
## Kopflos: OM-Karte (Paket D) – Titel statt Systemliste, Anflugzone ueber die ganze Breite, Schiffskarten mit Ziehen und Ablegen,
## Rahmenauswahl, die den einfachen Klick (Kurs) nicht verschluckt.
const LAYOUT = preload("res://scripts/mission/orbit_approach_layout.gd")
const GRID = preload("res://scripts/core/strategic_hex_grid.gd")
const HEX = preload("res://scripts/terrain/hex_grid.gd")
const PLAN = preload("res://scripts/mission/orbit_auto_transit_planner.gd")
const CANVAS = preload("res://scripts/ui/orbit_area_canvas.gd")
const PANEL = preload("res://scripts/ui/space_wing_panel.gd")
const SCREEN = preload("res://scripts/ui/star_map_screen.gd")
const DISPLAY = preload("res://scripts/mission/campaign_display_catalog.gd")
const WING_STATE = preload("res://scripts/core/space_wing_state.gd")
var checks := 0
var failures := 0
var wings: Dictionary = {}
var revision := 1
var calls: Array = []
var fail_assign_for := ""
var moves: Array = []
var selected_one: Array = []
var selected_box: Array = []

func check(ok: bool, text: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL: ", text)

func _initialize() -> void: call_deferred("_run")

func _run() -> void:
	_layout_checks()
	await _canvas_checks()
	await _panel_checks()
	await _keyboard_checks()
	await _screen_checks()
	print("ORBIT_OM_MAP checks=%d failures=%d" % [checks, failures])
	quit(0 if failures == 0 else 1)

# ---------------------------------------------------------------- Schritt 2: Anflugzone
func _layout_checks() -> void:
	var built: Dictionary = LAYOUT.build("moon")
	check(bool(built.get("ok", false)) and built.revision == "orbit_approach_limb_v1", "Layout baut, Revision unveraendert (Speicherformat)")
	var gates: Array = built.gate_cells
	var per_column := {}
	var gate_set := {}
	for cell: Vector2i in gates:
		per_column[cell.x] = int(per_column.get(cell.x, 0)) + 1
		gate_set[cell] = true
	var margin: int = LAYOUT.ZONE_EDGE_MARGIN
	var wide_ok := true
	var min_depth := 999
	var max_depth := 0
	for column in range(margin, LAYOUT.MAP_SIZE.x - margin):
		if not per_column.has(column): wide_ok = false
		else:
			min_depth = mini(min_depth, int(per_column[column]))
			max_depth = maxi(max_depth, int(per_column[column]))
	check(wide_ok, "Zone reicht ueber die ganze Kartenbreite (ausser dem Randstreifen von %d Spalten)" % margin)
	check(min_depth >= 3 and max_depth <= 5 and LAYOUT.ZONE_DEPTH in [3, 4], "Zone ist 3 bis 4 Felder tief (Tiefe %d bis %d)" % [min_depth, max_depth])
	var edge_free := true
	for cell: Vector2i in gates:
		if (cell.x < margin or cell.x >= LAYOUT.MAP_SIZE.x - margin) and not (cell.x >= (LAYOUT.MAP_SIZE.x - LAYOUT.LIMB_WIDTH) / 2 and cell.x < (LAYOUT.MAP_SIZE.x + LAYOUT.LIMB_WIDTH) / 2): edge_free = false
		if cell.y < 1 or cell.y > 8: edge_free = false
	check(edge_free, "Keine Torzelle im Randstreifen und keine in Zeile 0: Fussabdruecke passen auf die Karte")
	check(gate_set.size() == gates.size(), "Keine Zelle doppelt in der Zone")
	var body_set := {}
	for cell: Vector2i in built.body_cells: body_set[cell] = true
	var overlap := false
	var outside := false
	for cell: Vector2i in gates:
		if body_set.has(cell): overlap = true
		if not LAYOUT.contains_local_cell(cell): outside = true
	check(not overlap and not outside, "Zone liegt ausserhalb des Planetenkoerpers und innerhalb der Karte")
	# Bisherige Torzellen gelten weiter: erste freie Zelle unter dem Bogen, 256 Spalten, in alter Reihenfolge am Anfang.
	var old_ok := true
	var index := 0
	for column in range((LAYOUT.MAP_SIZE.x - LAYOUT.LIMB_WIDTH) / 2, (LAYOUT.MAP_SIZE.x + LAYOUT.LIMB_WIDTH) / 2):
		if gates[index] != Vector2i(column, ceili(LAYOUT.limb_depth_at(column))): old_ok = false
		index += 1
	check(old_ok, "Die bisherigen 256 Torzellen stehen unveraendert am Anfang der Zone")
	var expected_body := 0
	for column in range((LAYOUT.MAP_SIZE.x - LAYOUT.LIMB_WIDTH) / 2, (LAYOUT.MAP_SIZE.x + LAYOUT.LIMB_WIDTH) / 2): expected_body += ceili(LAYOUT.limb_depth_at(column))
	check(built.body_cells.size() == expected_body and built.entry_band == LAYOUT.ENTRY_BAND, "Planetenkoerper und Eintrittsband unveraendert")
	# Planer: ein Schiff weit links findet jetzt ein Tor in seiner Naehe statt erst in Spalte 128.
	var start: Vector2i = GRID.from_offset(Vector2i(50, 240))
	var plan: Dictionary = PLAN.plan("orbit_approach:moon", start, "inbound", [Vector2i.ZERO], [], [])
	var target_offset: Vector2i = GRID.to_offset(plan.get("target_hex", Vector2i.ZERO)) if plan.get("ok", false) else Vector2i(-1, -1)
	check(bool(plan.get("ok", false)) and target_offset.x == 50 and target_offset.y >= LAYOUT.ZONE_TOP_ROW and target_offset.y < LAYOUT.ZONE_TOP_ROW + LAYOUT.ZONE_DEPTH, "Anflug-Planer waehlt das Tor in der Naehe (Spalte 50), nicht erst unter dem Bogen: %s" % str(target_offset))
	# Ecke unten links (dort tritt ein Schiff ein): mit mehrfeldrigem Fussabdruck muss das Ziel ganz auf der Karte liegen.
	var footprint: Array = [Vector2i.ZERO, Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, -1), Vector2i(-1, 1)]
	var corner_plan: Dictionary = PLAN.plan("orbit_approach:moon", GRID.from_offset(Vector2i(4, 245)), "inbound", footprint, [], [])
	var corner_ok := bool(corner_plan.get("ok", false))
	if corner_ok:
		var target: Vector2i = corner_plan.target_hex
		for part: Vector2i in footprint:
			if not LAYOUT.contains_local_cell(GRID.to_offset(target + part)): corner_ok = false
		check(corner_ok and GRID.to_offset(target).x >= LAYOUT.ZONE_EDGE_MARGIN, "Planer aus der linken Ecke: Ziel mit ganzem Fussabdruck auf der Karte (%s)" % str(GRID.to_offset(target)))
	else:
		check(false, "Planer aus der linken Ecke findet ein Ziel (%s)" % str(corner_plan))

# ---------------------------------------------------------------- Schritt 4: Rahmenauswahl auf der OM-Karte
func _area_snapshot(position: Vector2, body_id: String = "moon") -> Dictionary:
	var area_id := "orbit_approach:" + body_id
	return {"ok": true, "space_area_id": area_id, "actors": [{"craft_id": "a", "model_id": "", "footprint_cells": [],
		"flight": {"craft_id": "a", "coordinate_frame": "local", "space_area_id": area_id, "motion_mode": "tactical", "position_plane": position, "heading_rad": 0.0}}]}

func _mouse(canvas: Control, pressed: bool, point: Vector2, ctrl: bool = false) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	event.position = point
	event.ctrl_pressed = ctrl
	canvas._gui_input(event)

func _right(canvas: Control, point: Vector2) -> void:
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_RIGHT
		event.pressed = pressed
		event.position = point
		canvas._gui_input(event)

func _motion(canvas: Control, point: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = point
	event.button_mask = MOUSE_BUTTON_MASK_LEFT
	canvas._gui_input(event)

func _canvas_checks() -> void:
	var canvas: Control = CANVAS.new()
	root.add_child(canvas)
	canvas.size = Vector2(900, 520)
	await process_frame
	var ship_plane: Vector2 = HEX.axial_to_plane(Vector2(GRID.from_offset(Vector2i(256, 100))))
	canvas.set_projection(_area_snapshot(ship_plane), "a", {"name": "Mond"})
	check(canvas.get_selected_craft_id() == "a", "Schiff a ist im Orbitbereich gewaehlt")
	canvas.move_requested.connect(func(id: String, hex: Vector2i): moves.append([id, hex]))
	canvas.craft_selected.connect(func(id: String): selected_one.append(id))
	canvas.crafts_box_selected.connect(func(ids: Array, additive: bool): selected_box.append([ids, additive]))
	var ship_screen: Vector2 = canvas.plane_to_screen(ship_plane)
	var empty_screen: Vector2 = canvas.hex_to_screen(GRID.from_offset(Vector2i(300, 120)))
	# Linksklick auf freie Flaeche: schickt nichts los und aendert die Auswahl nicht (Entscheidung 12).
	_mouse(canvas, true, empty_screen)
	_mouse(canvas, false, empty_screen)
	check(moves.is_empty() and selected_one.is_empty() and selected_box.is_empty(), "Linksklick ins Leere: kein Kurs, keine Auswahlaenderung")
	# Rechtsklick auf freie Flaeche: Kurs fuer das gewaehlte Schiff.
	_right(canvas, empty_screen)
	check(moves.size() == 1 and moves[0][0] == "a", "Rechtsklick setzt den Kurs")
	# Rechtsklick auf den Planetenkoerper (ungueltiges Ziel): kein Kurs.
	moves.clear()
	_right(canvas, canvas.hex_to_screen(GRID.from_offset(Vector2i(256, 0))))
	check(moves.is_empty(), "Rechtsklick auf den Planeten setzt keinen Kurs")
	# Kleine Bewegung (unter der Schwelle) bleibt ein Klick: kein Rahmen, keine Auswahl, kein Kurs.
	_mouse(canvas, true, empty_screen)
	_motion(canvas, empty_screen + Vector2(6, 5))
	check(not canvas.is_box_selecting(), "Unter der Schwelle kein Rahmen (verwackelter Klick)")
	_mouse(canvas, false, empty_screen + Vector2(6, 5))
	check(moves.is_empty() and selected_box.is_empty(), "Verwackelter Linksklick: kein Kurs, Auswahl bleibt")
	# Rechtsklick waehrend eines Linksdrucks wird ignoriert.
	_mouse(canvas, true, empty_screen)
	_right(canvas, empty_screen)
	check(moves.is_empty(), "Rechtsklick waehrend Linksdruck setzt keinen Kurs")
	_mouse(canvas, false, empty_screen)
	check(canvas.HINT_TEXT.contains("Rechtsklick") and canvas.HINT_TEXT.contains("Linksklick"), "Bedienhinweis nennt Rechts- und Linksklick")
	# Rahmen um das Schiff: Auswahl, kein Kurs.
	moves.clear()
	var corner_a: Vector2 = ship_screen - Vector2(60, 60)
	var corner_b: Vector2 = ship_screen + Vector2(60, 60)
	_mouse(canvas, true, corner_a)
	_motion(canvas, corner_b)
	check(canvas.is_box_selecting(), "Ab der Schwelle beginnt der Rahmen")
	_mouse(canvas, false, corner_b)
	check(selected_box.size() == 1 and selected_box[0][0] == ["a"] and selected_box[0][1] == false and moves.is_empty() and not canvas.is_box_selecting(), "Rahmen waehlt Schiff a, setzt keinen Kurs")
	# Rahmen daneben: leere Auswahl, kein Kurs.
	selected_box.clear()
	_mouse(canvas, true, empty_screen + Vector2(40, 40))
	_motion(canvas, empty_screen + Vector2(120, 100))
	_mouse(canvas, false, empty_screen + Vector2(120, 100))
	check(selected_box.size() == 1 and selected_box[0][0].is_empty() and moves.is_empty(), "Leerer Rahmen: leere Auswahl, kein Kurs")
	# Klick auf das Schiff: waehlt es, setzt keinen Kurs.
	_mouse(canvas, true, ship_screen + Vector2(2, 2))
	_mouse(canvas, false, ship_screen + Vector2(2, 2))
	check(selected_one == ["a"] and moves.is_empty(), "Klick auf ein Schiff waehlt es, ohne Kurs")
	# Strg-Klick auf das Schiff: Auswahl ergaenzen.
	selected_box.clear()
	_mouse(canvas, true, ship_screen, true)
	_mouse(canvas, false, ship_screen, true)
	check(selected_box.size() == 1 and selected_box[0][1] == true, "Strg-Klick ergaenzt die Auswahl")
	canvas.queue_free()
	await process_frame

# ---------------------------------------------------------------- Schritt 3: Schiffskarten
func _runtime() -> Dictionary:
	return {"crafts": [{"craft_id": "a", "display_name": "Alpha"}, {"craft_id": "b", "display_name": "Bravo"}, {"craft_id": "c", "display_name": "Charlie"}],
		"space_wings": {"revision": revision, "wings": wings.duplicate(true)}}

func _command(_operation: String, payload: Dictionary) -> Dictionary:
	var command: Dictionary = payload.command
	var op := String(command.operation)
	var data: Dictionary = command.payload
	calls.append([op, data.duplicate(true)])
	match op:
		"wing_create": wings[data.wing_id] = {"name": data.wing_id, "craft_ids": [], "leader_craft_id": ""}
		"wing_assign":
			if fail_assign_for == String(data.wing_id): return {"ok": false, "reason": "pilot_missing"}
			wings[data.wing_id].craft_ids.append(data.craft_id)
			if String(wings[data.wing_id].leader_craft_id).is_empty(): wings[data.wing_id].leader_craft_id = data.craft_id
		"wing_remove":
			wings[data.wing_id].craft_ids.erase(data.craft_id)
			if wings[data.wing_id].craft_ids.is_empty(): wings.erase(data.wing_id)
		"wing_rename": wings[data.wing_id].name = data.name
	revision += 1
	return {"ok": true}

func _ops() -> Array:
	var result: Array = []
	for entry in calls: result.append(entry[0])
	return result

func _panel_checks() -> void:
	wings = {"w1": {"name": "solo:a", "craft_ids": ["a"], "leader_craft_id": "a"}, "w2": {"name": "solo:b", "craft_ids": ["b"], "leader_craft_id": "b"}}
	var panel: Control = PANEL.new()
	root.add_child(panel)
	panel.configure(func(): return _runtime(), _command)
	await process_frame
	check(panel.find_children("*", "OptionButton", true, false).is_empty(), "Keine Auswahlfelder (OptionButton) mehr in der Schiffsliste")
	check(panel.find_child("ShipCard_a", true, false) != null and panel.find_child("ShipCard_b", true, false) != null, "Schiffe als Karten (ShipCard_*)")
	var free_box := panel.find_child("WingFreeShips", true, false)
	check(free_box != null and free_box.find_child("ShipCard_c", true, false) != null, "Schiff ohne Gruppe steht in der Ablage 'Ohne Gruppe'")
	check(panel.find_children("WingTab_*", "Button", true, false).size() == 2, "Reiter fuer beide Gruppen bleiben")
	var drag := {"kind": "space_craft", "craft_id": "a", "wing_id": "w1"}
	check(panel.call("_can_drop_craft", Vector2.ZERO, drag) and not panel.call("_can_drop_craft", Vector2.ZERO, {"kind": "x"}) and not panel.call("_can_drop_craft", Vector2.ZERO, "text"), "Nur Schiffskarten lassen sich ablegen")
	# Ablegen auf eine andere Gruppe: wing_remove, dann wing_assign.
	calls.clear()
	panel.call("_drop_craft", Vector2.ZERO, drag, "w2")
	check(_ops() == ["wing_remove", "wing_assign"] and calls[0][1] == {"wing_id": "w1", "craft_id": "a"} and calls[1][1] == {"wing_id": "w2", "craft_id": "a"}, "Ablegen auf Gruppe = wing_remove + wing_assign (%s)" % str(_ops()))
	check(wings.has("w2") and wings.w2.craft_ids == ["b", "a"] and not wings.has("w1"), "Zustand: a steht jetzt in w2")
	# Ablegen auf 'Neue Schiffsgruppe'.
	calls.clear()
	panel.call("_drop_craft", Vector2.ZERO, {"kind": "space_craft", "craft_id": "a", "wing_id": "w2"}, PANEL.NEW_WING)
	check(_ops() == ["wing_remove", "wing_create", "wing_assign"], "Neue Gruppe = wing_remove, wing_create, wing_assign (%s)" % str(_ops()))
	check(wings.size() == 2 and wings.w2.craft_ids == ["b"], "Zustand: neue Gruppe mit a, w2 nur noch mit b")
	var new_id := ""
	for id in wings:
		if id != "w2": new_id = String(id)
	# Ablegen auf 'Ohne Gruppe'.
	calls.clear()
	panel.call("_drop_craft", Vector2.ZERO, {"kind": "space_craft", "craft_id": "b", "wing_id": "w2"}, PANEL.FREE_SHIPS)
	check(_ops() == ["wing_remove"] and not wings.has("w2"), "Ohne Gruppe = nur wing_remove")
	# Gleiche Gruppe: nichts passiert.
	calls.clear()
	panel.call("_drop_craft", Vector2.ZERO, {"kind": "space_craft", "craft_id": "a", "wing_id": new_id}, new_id)
	check(calls.is_empty(), "Ablegen auf die eigene Gruppe sendet nichts")
	# Scheitert die Zuordnung: das Schiff kommt in seine alte Gruppe zurueck, der Grund steht im Rueckmeldefeld.
	wings["w9"] = {"name": "Neun", "craft_ids": ["c"], "leader_craft_id": "c"}
	revision += 1
	panel.call("refresh", _runtime())
	fail_assign_for = "w9"
	calls.clear()
	panel.call("_drop_craft", Vector2.ZERO, {"kind": "space_craft", "craft_id": "a", "wing_id": new_id}, "w9")
	fail_assign_for = ""
	check(wings.has(new_id) and wings[new_id].craft_ids == ["a"] and wings.w9.craft_ids == ["c"], "Abgelehnte Zuordnung: a bleibt in seiner Gruppe (%s)" % str(_ops()))
	check(not String(panel.call("get_feedback")).is_empty(), "Abgelehnte Zuordnung: Grund steht im Rueckmeldefeld")
	# Volle Gruppe: gar nicht erst entfernen.
	wings["wf"] = {"name": "Voll", "craft_ids": ["x1", "x2", "x3", "x4", "x5", "x6"], "leader_craft_id": "x1"}
	revision += 1
	panel.call("refresh", _runtime())
	calls.clear()
	panel.call("_drop_craft", Vector2.ZERO, {"kind": "space_craft", "craft_id": "a", "wing_id": new_id}, "wf")
	check(calls.is_empty() and String(panel.call("get_feedback")).contains("sechs"), "Volle Gruppe: keine Befehle, Hinweis im Rueckmeldefeld")
	panel.queue_free()
	await process_frame

# ---------------------------------------------------------------- ST5: Schiffe ohne Maus (Fokus + Eingabeaktionen)
## Besitzer ist ein echter SpaceWingState; geprueft wird an ihm, nicht am Panel. Keine Mausereignisse ausser im Regressionsteil (echtes Ziehen).
var owner_state: RefCounted
var owner_ops: Array = []
## "d.e": Kennung mit Sonderzeichen; der Knotenname (validate_node_name) ist dann "ShipCard_d_e", nicht die echte Kennung.
const PILOTS := {"a": "p1", "b": "p2", "c": "p3", "d.e": "p4"}
var owner_flying: Array = []
var owner_hidden: Array = []

func _owner_snapshot() -> Dictionary:
	var crafts: Array = []
	for entry in [["a", "Alpha"], ["b", "Bravo"], ["c", "Charlie"], ["d.e", "Delta"]]:
		if not owner_hidden.has(entry[0]): crafts.append({"craft_id": entry[0], "display_name": entry[1]})
	return {"crafts": crafts, "space_wings": owner_state.get_snapshot()}

func _owner_context() -> Dictionary:
	return {"actor_id": "singleplayer", "authorized": true, "phase": "grounded", "craft_pilots": PILOTS.duplicate(), "owned_crafts": PILOTS.keys(), "flying_crafts": owner_flying.duplicate()}

func _feedback_visible(panel: Control) -> String:
	var label := panel.find_child("WingFeedback", true, false) as Label
	if label == null: return "kein Feld WingFeedback"
	if label.text.is_empty(): return "leer"
	return "" if label.is_visible_in_tree() else "unsichtbar: " + label.text

func _card_of(panel: Control, craft_id: String) -> Control:
	for card: Control in panel.find_children("ShipCard_*", "", true, false):
		if String(card.get_meta("craft_id", "")) == craft_id: return card
	return null

func _disabled(panel: Control, node_name: String) -> bool:
	var button := panel.find_child(node_name, true, false) as BaseButton
	return button != null and button.disabled

## Echtes Ziehen ueber die Oberflaeche: Druck, Bewegung in Schritten, Loslassen. Gibt zurueck, ob Godot ein Ziehen gesehen hat.
func _real_drag(start: Vector2, finish: Vector2) -> bool:
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT; press.pressed = true; press.position = start; press.global_position = start; press.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(press, true)
	await process_frame
	var previous := start
	var dragging_seen := false
	for step in 6:
		var point := start.lerp(finish, float(step + 1) / 6.0)
		var motion := InputEventMouseMotion.new()
		motion.position = point; motion.global_position = point; motion.relative = point - previous; motion.button_mask = MOUSE_BUTTON_MASK_LEFT
		root.push_input(motion, true)
		previous = point
		await process_frame
		dragging_seen = dragging_seen or root.gui_is_dragging()
	var release := InputEventMouseButton.new()
	release.button_index = MOUSE_BUTTON_LEFT; release.pressed = false; release.position = finish; release.global_position = finish
	root.push_input(release, true)
	for i in 2: await process_frame
	return dragging_seen

func _owner_command(_operation: String, payload: Dictionary) -> Dictionary:
	owner_ops.append(String(payload.command.operation))
	return owner_state.apply_command(payload.command, _owner_context())

func _owner_seed(operation: String, data: Dictionary) -> void:
	var revision_now := int(owner_state.get_snapshot().revision)
	var result: Dictionary = owner_state.apply_command({"contract_category": "space_combat", "operation": operation, "payload": data, "request_id": "seed-%d" % revision_now, "expected_revision": revision_now}, _owner_context())
	if not result.get("ok", false): print("FAIL: Vorbereitung %s abgelehnt: %s" % [operation, str(result)])

func _wing_of_owner(craft_id: String) -> String:
	var all: Dictionary = owner_state.get_snapshot().wings
	for id in all:
		if craft_id in Array(all[id].craft_ids): return String(id)
	return ""

func _action(action_name: String) -> void:
	for down in [true, false]:
		var event := InputEventAction.new()
		event.action = action_name
		event.pressed = down
		root.push_input(event)
	await process_frame
	await process_frame

func _focus_owner() -> Control:
	return root.gui_get_focus_owner()

func _focus_name() -> String:
	var current := _focus_owner()
	return String(current.name) if current != null else "<keiner>"

## Mit ui_focus_next weiter, bis ein Control dieses Namens den Fokus hat (hoechstens 40 Schritte).
func _tab_to(node_name: String) -> bool:
	for step in 40:
		if _focus_name() == node_name: return true
		await _action("ui_focus_next")
	return _focus_name() == node_name

func _focus_in_panel(panel: Control) -> bool:
	var current := _focus_owner()
	return current != null and panel.is_ancestor_of(current) and current.is_visible_in_tree()

## Liste "Zuordnen zu ...": mit Bestaetigen oeffnen, mit ui_down zum Eintrag, mit Bestaetigen waehlen.
func _menu_pick(panel: Control, label_part: String) -> bool:
	if not await _tab_to("WingAssignMenu"): return false
	await _action("ui_accept")
	var menu := panel.find_child("WingAssignMenu", true, false) as MenuButton
	var popup := menu.get_popup()
	if not popup.visible: return false
	var index := -1
	for i in popup.item_count:
		if popup.get_item_text(i).contains(label_part): index = i
	if index < 0:
		popup.hide()
		return false
	# Per Tastatur geoeffnet steht Godot schon auf dem ersten freien Eintrag.
	for i in index - maxi(popup.get_focused_item(), -1): await _action("ui_down")
	await _action("ui_accept")
	return true

func _keyboard_checks() -> void:
	root.size = Vector2i(900, 1200)
	owner_state = WING_STATE.new()
	_owner_seed("wing_create", {"wing_id": "w1"})
	_owner_seed("wing_assign", {"wing_id": "w1", "craft_id": "a"})
	_owner_seed("wing_rename", {"wing_id": "w1", "name": "Erste"})
	_owner_seed("wing_create", {"wing_id": "w2"})
	_owner_seed("wing_assign", {"wing_id": "w2", "craft_id": "b"})
	_owner_seed("wing_rename", {"wing_id": "w2", "name": "Zweite"})
	_owner_seed("wing_create", {"wing_id": "w3"})
	_owner_seed("wing_assign", {"wing_id": "w3", "craft_id": "d.e"})
	_owner_seed("wing_rename", {"wing_id": "w3", "name": "Dritte"})
	owner_flying = []
	owner_hidden = []
	var panel: Control = PANEL.new()
	root.add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.configure(_owner_snapshot, _owner_command)
	for i in 3: await process_frame
	var cards: Array = panel.find_children("ShipCard_*", "", true, false)
	var all_focusable := cards.size() == 4
	for card: Control in cards: all_focusable = all_focusable and card.focus_mode == Control.FOCUS_ALL
	check(all_focusable, "ST5: alle vier Schiffskarten sind fokussierbar (%d Karten)" % cards.size())
	# Nacharbeit 6: gesperrte Zustaende ohne gewaehltes Schiff.
	check(_disabled(panel, "WingAssignMenu") and _disabled(panel, "WingRemoveShip") and _disabled(panel, "WingLeaderShip"), "ST5-N6: ohne gewaehltes Schiff sind alle drei Aktionen gesperrt")
	# Einstieg wie ein Spieler: Fokus auf die Ueberschrift, danach nur noch Eingabeaktionen.
	(panel.find_child("WingHeading", true, false) as Control).grab_focus()
	check(await _tab_to("ShipCard_a"), "ST5: Schiffskarte Alpha ist per ui_focus_next erreichbar (Fokus: %s)" % _focus_name())
	var key_name := String(panel.call("accept_key_name")) if panel.has_method("accept_key_name") else ""
	var hint_ok := false
	for label: Label in panel.find_children("*", "Label", true, false):
		if not key_name.is_empty() and label.text.contains(key_name) and label.text.contains("zuordnen"): hint_ok = true
	check(hint_ok, "ST5: Bedienhilfe nennt die Bestaetigungstaste aus der Input-Map ('%s')" % key_name)
	await _action("ui_accept")
	var chosen := panel.find_child("WingShipChosen", true, false) as Label
	check(chosen != null and chosen.text.contains("Alpha"), "ST5: ui_accept auf der Karte waehlt das Schiff (%s)" % (chosen.text if chosen != null else "kein Feld"))
	check(_focus_name() == "ShipCard_a", "ST5: nach dem Waehlen bleibt der Fokus auf der Karte (%s)" % _focus_name())
	check(not _disabled(panel, "WingAssignMenu") and not _disabled(panel, "WingRemoveShip") and _disabled(panel, "WingLeaderShip"), "ST5-N6: Alpha fuehrt schon: 'Als Fuehrung festlegen' gesperrt, Zuordnen/Entfernen frei")
	# Nacharbeit 2: abgelehnter Befehl (Schiff fliegt) -> Rueckmeldung sichtbar bei der Zeile 'Gewaehltes Schiff'.
	owner_flying = ["a"]
	check(await _tab_to("WingRemoveShip"), "ST5-N2: Vorbereitung, 'Aus der Gruppe nehmen' erreichbar")
	await _action("ui_accept")
	var feedback_state := _feedback_visible(panel)
	check(_wing_of_owner("a") == "w1" and feedback_state.is_empty(), "ST5-N2: abgelehntes Entfernen: Rueckmeldung sichtbar (%s)" % feedback_state)
	owner_flying = []
	(panel.find_child("ShipCard_a", true, false) as Control).grab_focus()
	await process_frame
	# Zuordnen zu einer anderen Gruppe: dieselbe Befehlsfolge wie das Ablegen (wing_remove, wing_assign).
	owner_ops.clear()
	check(await _menu_pick(panel, "Zweite"), "ST5: 'Zuordnen zu ...' oeffnet die Liste mit der Gruppe 'Zweite' (Fokus: %s)" % _focus_name())
	check(_wing_of_owner("a") == "w2" and not owner_state.get_snapshot().wings.has("w1"), "ST5: Besitzer: Alpha steht in w2 (%s)" % str(owner_state.get_snapshot().wings.keys()))
	check(owner_ops == ["wing_remove", "wing_assign"], "ST5: Tastaturweg sendet dieselben Befehle wie das Ablegen (%s)" % str(owner_ops))
	check(_focus_in_panel(panel), "ST5: nach dem Zuordnen hat ein sichtbares Control des Panels den Fokus (%s)" % _focus_name())
	# Als Fuehrung festlegen.
	check(String(Dictionary(owner_state.get_snapshot().wings.get("w2", {})).get("leader_craft_id", "")) == "b", "ST5: Ausgangslage: Bravo fuehrt w2")
	owner_ops.clear()
	check(await _tab_to("WingLeaderShip"), "ST5: Knopf 'Als Fuehrung festlegen' ist per Tab erreichbar")
	await _action("ui_accept")
	check(String(Dictionary(owner_state.get_snapshot().wings.get("w2", {})).get("leader_craft_id", "")) == "a" and owner_ops == ["wing_leader_set"], "ST5: Besitzer: Alpha fuehrt w2 (%s)" % str(owner_ops))
	check(_focus_name() == "ShipCard_a", "ST5-N3: nach 'Als Fuehrung festlegen' (Knopf jetzt gesperrt) liegt der Fokus auf der Karte des Schiffs (%s)" % _focus_name())
	# Aus der Gruppe nehmen.
	owner_ops.clear()
	check(await _tab_to("WingRemoveShip"), "ST5: Knopf 'Aus der Gruppe nehmen' ist per Tab erreichbar")
	await _action("ui_accept")
	check(_wing_of_owner("a").is_empty() and owner_ops == ["wing_remove"], "ST5: Besitzer: Alpha ist ohne Gruppe (%s)" % str(owner_ops))
	check(_focus_name() == "ShipCard_a", "ST5-N3: nach dem Entfernen (Knopf jetzt gesperrt) liegt der Fokus auf der Karte des Schiffs (%s)" % _focus_name())
	check(not _disabled(panel, "WingAssignMenu") and _disabled(panel, "WingRemoveShip") and _disabled(panel, "WingLeaderShip"), "ST5-N6: Schiff ohne Gruppe: nur Zuordnen frei")
	# In eine neue Gruppe legen (wie Ablegen auf 'Neue Schiffsgruppe').
	owner_ops.clear()
	check(await _menu_pick(panel, "Neue Schiffsgruppe"), "ST5: Liste bietet 'Neue Schiffsgruppe'")
	var new_wing := _wing_of_owner("a")
	check(not new_wing.is_empty() and new_wing != "w2" and owner_ops == ["wing_create", "wing_assign"], "ST5: Besitzer: Alpha in neuer Gruppe '%s' (%s)" % [new_wing, str(owner_ops)])
	# Gruppen-Reiter reagiert auf ui_accept wie auf den Klick.
	var heading := panel.find_child("WingHeading", true, false) as Control
	if heading != null: heading.grab_focus()
	check(await _tab_to("WingTab_w2"), "ST5: Reiter der Gruppe w2 ist per Tab erreichbar")
	await _action("ui_accept")
	check(panel.call("selected_wing_ids") == ["w2"], "ST5: ui_accept auf dem Reiter waehlt die Gruppe (%s)" % str(panel.call("selected_wing_ids")))
	check(_focus_name() == "WingTab_w2", "ST5: nach dem Neuaufbau bleibt der Fokus auf dem Reiter (%s)" % _focus_name())
	# Regression: echtes Ziehen mit der Maus (Druck, Bewegung, Loslassen ueber die Oberflaeche) ordnet weiter zu.
	for i in 2: await process_frame
	owner_ops.clear()
	var dragging_seen: bool = await _real_drag((panel.find_child("ShipCard_c", true, false) as Control).get_global_rect().get_center(), (panel.find_child("WingTab_w2", true, false) as Control).get_global_rect().get_center())
	check(dragging_seen and _wing_of_owner("c") == "w2" and owner_ops == ["wing_assign"], "ST5-Regression: Ziehen mit der Maus legt Charlie in w2 (gezogen=%s, '%s', %s)" % [dragging_seen, _wing_of_owner("c"), str(owner_ops)])
	# Nacharbeit 2: abgelehntes Ziehen mit der Maus (Schiff fliegt) -> Rueckmeldung ebenfalls sichtbar.
	owner_flying = ["c"]
	owner_ops.clear()
	var drag_target := panel.find_child("WingTab_w3", true, false) as Control
	dragging_seen = await _real_drag((panel.find_child("ShipCard_c", true, false) as Control).get_global_rect().get_center(), drag_target.get_global_rect().get_center())
	feedback_state = _feedback_visible(panel)
	check(dragging_seen and _wing_of_owner("c") == "w2" and owner_ops == ["wing_remove"] and feedback_state.is_empty(), "ST5-N2: abgelehntes Ziehen: Charlie bleibt, Rueckmeldung sichtbar (%s, %s)" % [str(owner_ops), feedback_state])
	owner_flying = []
	# Nacharbeit 6: ein Mausklick auf den Reiter klappt genau einmal um.
	var was_open: bool = bool(panel.call("_is_expanded", "w3"))
	var tab_point := (panel.find_child("WingTab_w3", true, false) as Control).get_global_rect().get_center()
	for down in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT; click.pressed = down; click.position = tab_point; click.global_position = tab_point
		if down: click.button_mask = MOUSE_BUTTON_MASK_LEFT
		root.push_input(click, true)
	for i in 3: await process_frame
	check(bool(panel.call("_is_expanded", "w3")) != was_open and (_card_of(panel, "d.e") == null) == was_open, "ST5-N6: Mausklick auf den Reiter klappt genau einmal um (vorher offen=%s)" % was_open)
	if not bool(panel.call("_is_expanded", "w3")):
		(panel.find_child("WingTab_w3", true, false) as Control).grab_focus()
		await _action("ui_accept")
	# Nacharbeit 4: Kennung mit Sonderzeichen; verschwindet die fokussierte Karte (Gruppe zugeklappt), geht der Fokus auf den Reiter ihrer Gruppe.
	var delta := _card_of(panel, "d.e")
	check(delta != null, "ST5-N4: Vorbereitung, Karte von 'd.e' sichtbar")
	if delta != null:
		delta.grab_focus()
		await process_frame
		var expanded: Dictionary = panel.get("_expanded_wings")
		expanded["w3"] = false
		panel.call("_rebuild_cards")
		await process_frame
		check(_focus_name() == "WingTab_w3", "ST5-N4: Karte 'd.e' zugeklappt: Fokus auf dem Reiter ihrer Gruppe (%s)" % _focus_name())
	# Nacharbeit 6: kein Fokusdiebstahl aus dem Namensfeld beim Neuaufbau.
	var name_edit: LineEdit = null
	for edit: LineEdit in panel.find_children("*", "LineEdit", true, false):
		if edit.placeholder_text == "Name der Schiffsgruppe": name_edit = edit
	(panel.find_child("WingManagement", true, false) as Control).show()
	name_edit.grab_focus()
	await process_frame
	_owner_seed("wing_rename", {"wing_id": "w2", "name": "Zweite neu"})
	panel.call("refresh", _owner_snapshot())
	await process_frame
	check(_focus_owner() == name_edit, "ST5-N6: Neuaufbau nimmt dem Namensfeld den Fokus nicht (%s)" % _focus_name())
	# Nacharbeit 6: gewaehltes Schiff verschwindet aus dem Bestand.
	panel.call("select_for_craft", "b")
	await process_frame
	owner_hidden = ["b"]
	_owner_seed("wing_rename", {"wing_id": "w2", "name": "Zweite"})
	panel.call("refresh", _owner_snapshot())
	await process_frame
	var gone_label := panel.find_child("WingShipChosen", true, false) as Label
	check(gone_label.text.begins_with("Kein Schiff") and _disabled(panel, "WingAssignMenu") and _disabled(panel, "WingRemoveShip") and _disabled(panel, "WingLeaderShip"), "ST5-N6: gewaehltes Schiff verschwindet: Zeile leer, Aktionen gesperrt (%s)" % gone_label.text)
	owner_hidden = []
	panel.queue_free()
	await process_frame
	# Nacharbeit 6: volle Gruppe ist in der Liste gesperrt (Anzeige aus einem festen Schnappschuss).
	var full_snapshot := {"crafts": [{"craft_id": "a", "display_name": "Alpha"}], "space_wings": {"revision": 1, "wings": {
		"wa": {"name": "Eigene", "craft_ids": ["a"], "leader_craft_id": "a"}, "wf": {"name": "Voll", "craft_ids": ["x1", "x2", "x3", "x4", "x5", "x6"], "leader_craft_id": "x1"}}}}
	var full_panel: Control = PANEL.new()
	root.add_child(full_panel)
	full_panel.configure(func(): return full_snapshot, func(_op, _payload): return {"ok": false})
	full_panel.call("select_for_craft", "a")
	full_panel.call("_fill_assign_menu")
	var popup: PopupMenu = (full_panel.find_child("WingAssignMenu", true, false) as MenuButton).get_popup()
	var full_locked := false
	var new_free := false
	for i in popup.item_count:
		if popup.get_item_text(i).begins_with("Voll"): full_locked = popup.is_item_disabled(i)
		if popup.get_item_text(i) == "Neue Schiffsgruppe": new_free = not popup.is_item_disabled(i)
	check(full_locked and new_free and popup.item_count == 2, "ST5-N6: volle Gruppe in der Liste gesperrt, eigene Gruppe nicht gelistet (%d Eintraege)" % popup.item_count)
	full_panel.queue_free()
	await process_frame
	# OM-Karte (reiche Schiffskarten): ebenfalls fokussierbar.
	var rich: Control = PANEL.new()
	root.add_child(rich)
	rich.call("set_rich_cards", true)
	rich.configure(_owner_snapshot, _owner_command)
	await process_frame
	var rich_list: Array = rich.find_children("ShipCard_*", "", true, false)
	var rich_ok := not rich_list.is_empty()
	for card: Control in rich_list: rich_ok = rich_ok and card.focus_mode == Control.FOCUS_ALL
	check(rich_ok, "ST5: Schiffskarten der OM-Karte sind fokussierbar (%d)" % rich_list.size())
	rich.queue_free()
	await process_frame

# ---------------------------------------------------------------- Schritt 1: Titel statt Systemliste, Liste links
func _screen_checks() -> void:
	root.size = Vector2i(1500, 900)
	wings = {"w1": {"name": "solo:a", "craft_ids": ["a"], "leader_craft_id": "a"}, "w2": {"name": "solo:b", "craft_ids": ["b"], "leader_craft_id": "b"}}
	var area := _area_snapshot(HEX.axial_to_plane(Vector2(GRID.from_offset(Vector2i(256, 100)))), "moon")
	var runtime := _runtime()
	runtime["campaign"] = {"selected_location_id": "homebase", "selected_job_id": "", "locations": {}, "jobs": {}}
	runtime["space_travel"] = {"phase": "orbit", "craft_id": "a", "orbit_id": "moon_orbit", "position": [0.25, 0.62], "target_orbit_id": "", "origin_position": [0.25, 0.62],
		"progress": 0.0, "orbit_transit_automatic": true, "orbit_transit_available": false}
	var view: Control = SCREEN.new()
	root.add_child(view)
	view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	view.configure(func(): return runtime.duplicate(true), func(_op, _payload = {}): return {"ok": true}, func(_craft_id: String): return area.duplicate(true))
	for i in 4: await process_frame
	var tree: Control = view.get("_navigation")
	var caption: Label = view.find_child("SystemCaption", true, false)
	var column: Control = view.find_child("OrbitShipColumn", true, false)
	var wing_panel: Control = view.find_child("SpaceWingPanel", true, false)
	check(tree.visible and caption.text.begins_with("SYSTEM") and column != null and not column.visible, "Systemansicht: Systemliste und Systemzeile wie bisher, Schiffsspalte aus")
	check(wing_panel != null and wing_panel.get_parent() == view.get("_details_tools"), "Systemansicht: Schiffsgruppen in der Spalte Schiffsdienste (ShipServices)")
	view.set("_orbit_craft_id", "a")
	view.call("_refresh_orbit_projection")
	view.call("_show_orbit_view")
	for i in 3: await process_frame
	check(bool(view.get("_orbit_visible")), "Orbit-Ansicht ist offen")
	check(not tree.visible and not view.get("_navigation_toggle").visible, "OM-Karte: keine Systemliste links")
	check(caption.text == DISPLAY.body_name("moon", {}) + " Orbit", "OM-Karte: oben der Name des OM, z. B. \"Vespa Orbit\" (hier \"%s\")" % caption.text)
	check(column.visible and wing_panel.get_parent() == view.get("_orbit_left_box"), "OM-Karte: Schiffs-/Gruppenliste links")
	check(view.find_child("ShipCard_a", true, false) != null and view.find_child("ShipCard_a", true, false).is_visible_in_tree(), "OM-Karte: Schiffskarten sichtbar")
	view.call("_show_system_view")
	for i in 2: await process_frame
	check(tree.visible and caption.text.begins_with("SYSTEM") and not column.visible and wing_panel.get_parent() == view.get("_details_tools"), "Zurueck zur Systemansicht: alles wie vorher")
	view.queue_free()
	await process_frame

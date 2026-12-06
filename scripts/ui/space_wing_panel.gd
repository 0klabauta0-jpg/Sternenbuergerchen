extends VBoxContainer
## Selection and feedback only; membership belongs to the simulation owner.
## Schiffe sind Karten: Ziehen und Ablegen auf eine Schiffsgruppe ordnet zu, auf "Ohne Gruppe" nimmt aus der Gruppe,
## auf "Neue Schiffsgruppe" legt eine an. Alles laeuft ueber dieselben Befehle wie zuvor (wing_create, wing_assign, wing_remove ...).
## Ohne Maus (ST5): Schiffskarten sind fokussierbar, ui_accept waehlt; die Zeile "Gewähltes Schiff" ruft move_craft/_set_leader wie das Ablegen.
signal wing_focus_requested(craft_id: String)
const NAV_ICONS = preload("res://scripts/ui/homebase_navigation_icons.gd")
const NEW_WING := "<new>"
const FREE_SHIPS := ""
const DRAG_KIND := "space_craft"
const MAX_MEMBERS := 6
var _provider: Callable
var _commands: Callable
var _snapshot: Dictionary = {}
var _signature := ""
var _sequence := 0
var _session := ""
var _name_edit: LineEdit
var _feedback: Label
var _cards: VBoxContainer
var _free_cards: VBoxContainer
var _management: VBoxContainer
var _selected_wings: Dictionary = {}
var _selected_craft := ""
var _expanded_wings: Dictionary = {}
var _drag_start := Vector2.ZERO
var _drag_end := Vector2.ZERO
var _drag_wing := ""
var _drag_additive := false
var _drag_active := false
var _heading: Button
var _body: VBoxContainer
var _open_override = null
var _ship_count := 0
var _chosen_label: Label
var _assign_menu: MenuButton
var _remove_button: Button
var _leader_button: Button
## O5c/O9 Korrektur 1: OM-Karte links = echte Schiffskarten (Name FONT_20, Typ und Zustand, Spritbalken) und schmale gestrichelte
## Ablageflaechen. Nur Darstellung; Befehle und Knotennamen (ShipCard_*, WingTab_*, WingFreeShips) bleiben.
var rich_cards := false
var _zones: Dictionary = {}
const RICH_ZONE_TEXT := {"WingNewZone": "Neue Schiffsgruppe: hierher ziehen", "WingFreeZone": "Ohne Gruppe: hierher ziehen"}
const CRAFT_TYPES := {"dropship": "Dropship", "fighter": "Jäger", "cutlass": "Dropship", "buccaneer": "Jäger"}
const PHASE_TEXT := {"grounded": "Gelandet", "orbit": "Im Orbit", "quantum": "Im Sprung", "stopped": "Sprung gestoppt", "approach": "Im Anflug", "surface": "Am Ort"}

## Statuszeilen je Schiff (craft_id -> Text, z. B. "Fliegt: Neralis · Orbit OM-1 → Aschental"); nur in den Schiffskarten der OM-Karte.
var status_lines: Dictionary = {}

func set_status_lines(lines: Dictionary) -> void:
	if lines == status_lines: return
	status_lines = lines.duplicate()
	if rich_cards:
		_signature = ""
		refresh(_snapshot)

func set_rich_cards(on: bool) -> void:
	if on == rich_cards: return
	rich_cards = on
	for zone_name in _zones:
		_style_zone(_zones[zone_name], String(zone_name))
	_apply_open_state()
	if not on: _heading.remove_theme_color_override("icon_normal_color")
	_signature = ""
	refresh(_snapshot)

## Anzeige: Ein-Schiff-Gruppen heissen wie ihr Schiff, die technische Kennung ("solo:...") wird nie gezeigt.
func _wing_label(id, wing: Dictionary, names: Dictionary) -> String:
	var wing_name := String(wing.get("name", id))
	if not wing_name.begins_with("solo:"):
		return wing_name
	var craft_ids: Array = Array(wing.get("craft_ids", []))
	var craft_name := String(names.get(String(craft_ids[0]), "")) if not craft_ids.is_empty() else ""
	if craft_name.is_empty() or craft_name.begins_with("solo:"): return "Einzelschiff"
	return craft_name

func _craft_names() -> Dictionary:
	var names := {}
	for craft: Dictionary in Array(_snapshot.get("crafts", [])):
		names[String(craft.get("craft_id", ""))] = String(craft.get("display_name", craft.get("craft_id", "")))
	return names

func _wings_dict() -> Dictionary:
	return Dictionary(Dictionary(_snapshot.get("space_wings", {})).get("wings", {}))

func _wing_of(craft_id: String) -> String:
	var wings := _wings_dict()
	for id in wings:
		if craft_id in Array(Dictionary(wings[id]).get("craft_ids", [])): return String(id)
	return ""

## Mit mehreren Schiffen sind die Gruppen anfangs aufgeklappt (die Schiffskarten sind dann zu sehen); ein Klick auf den Reiter schaltet um.
func _is_expanded(id) -> bool:
	return bool(_expanded_wings.get(id, _ship_count > 1 or rich_cards))

func _apply_open_state() -> void:
	if _body == null: return
	var open: bool = bool(_open_override) if _open_override != null else _ship_count > 1
	_body.visible = open
	_heading.text = "SCHIFFSGRUPPEN"
	_set_fold_icon(_heading, open)
	if rich_cards:
		# OM-Karte: Strichzeichen des Rahmens statt Doppelpfeil-Glyphe.
		_heading.icon = UiShellIcons.get_icon("einklappen" if open else "ausklappen")
		_heading.add_theme_color_override("icon_normal_color", UiTokens.TEXT_MUTED)

## Auf-/Zuklapp-Zeichen aus dem Symbolsatz (statt ▾ ▸ im Text): offen = nav_collapse, zu = nav_expand.
static func _set_fold_icon(button: Button, expanded: bool) -> void:
	button.icon = NAV_ICONS.get_icon("nav_collapse" if expanded else "nav_expand")
	button.add_theme_constant_override("icon_max_width", 16)

func configure(snapshot_provider: Callable, command_handler: Callable) -> void:
	_provider = snapshot_provider
	_commands = command_handler
	_session = "%d-%d" % [get_instance_id(), Time.get_ticks_usec()]
	if _cards == null: _build()
	refresh(_read())

func _build() -> void:
	name = "SpaceWingPanel"
	# Ueberschrift ist zugleich der Knopf zum Ein- und Ausklappen; mit nur einem Schiff ist der Block anfangs eingeklappt.
	_heading = Button.new()
	_heading.name = "WingHeading"
	_heading.flat = true
	_heading.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_heading.pressed.connect(func():
		_open_override = not _body.visible
		_apply_open_state())
	add_child(_heading)
	_body = VBoxContainer.new()
	_body.name = "WingBody"
	add_child(_body)
	_cards = VBoxContainer.new()
	_cards.name = "WingCards"
	_body.add_child(_cards)
	# Ablageflaeche "Neue Schiffsgruppe": ein Schiff hierher ziehen legt eine eigene Gruppe an.
	var new_zone := _zone("WingNewZone", "Neue Schiffsgruppe: Schiff hierher ziehen", NEW_WING)
	_body.add_child(new_zone)
	# Ablageflaeche "Ohne Gruppe": zeigt Schiffe ohne Gruppe; ein Schiff hierher ziehen nimmt es aus seiner Gruppe.
	var free_zone := _zone("WingFreeZone", "Ohne Gruppe (hierher ziehen: aus der Gruppe nehmen)", FREE_SHIPS)
	_body.add_child(free_zone)
	_free_cards = VBoxContainer.new()
	_free_cards.add_theme_constant_override("separation", CARD_SEPARATION)
	_free_cards.name = "WingFreeShips"
	free_zone.get_child(0).add_child(_free_cards)
	_build_ship_actions()
	var manage := Button.new()
	manage.text = "Schiffsgruppen verwalten"
	_set_fold_icon(manage, false)
	_body.add_child(manage)
	_management = VBoxContainer.new()
	_management.name = "WingManagement"
	_management.hide()
	_body.add_child(_management)
	_apply_open_state()
	manage.pressed.connect(func():
		_management.visible = not _management.visible
		_set_fold_icon(manage, _management.visible))
	var hint := Label.new()
	hint.text = "Schiffe per Ziehen und Ablegen zwischen den Karten bewegen. Reiter anklicken: Gruppe wählen; Schiffskarte anklicken: Schiff wählen."
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_management.add_child(hint)
	_name_edit = LineEdit.new()
	_name_edit.placeholder_text = "Name der Schiffsgruppe"
	_management.add_child(_name_edit)
	_add_button("Neue Schiffsgruppe", _create)
	_add_button("Umbenennen (gewählte Gruppe)", _rename)
	var notice := Label.new()
	notice.text = "Schiffsgruppen werden noch nicht im Spielstand gespeichert."
	notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_management.add_child(notice)

## ST5: Zeile "Gewähltes Schiff" – derselbe Weg wie das Ablegen, aber ohne Maus erreichbar (Tab, ui_accept).
## Wird einmal gebaut und nur beschriftet/gesperrt; der Fokus auf diesen Knöpfen überlebt jeden Neuaufbau der Karten.
func _build_ship_actions() -> void:
	var row := VBoxContainer.new()
	row.name = "WingShipActions"
	_body.add_child(row)
	_chosen_label = Label.new()
	_chosen_label.name = "WingShipChosen"
	_chosen_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.add_child(_chosen_label)
	var buttons := HFlowContainer.new()
	buttons.name = "WingShipButtons"
	row.add_child(buttons)
	_assign_menu = MenuButton.new()
	_assign_menu.name = "WingAssignMenu"
	_assign_menu.text = "Zuordnen zu …"
	_assign_menu.flat = false
	_assign_menu.focus_mode = Control.FOCUS_ALL
	_assign_menu.tooltip_text = "Gewähltes Schiff einer anderen oder einer neuen Schiffsgruppe zuordnen (wie Ziehen und Ablegen)"
	_assign_menu.about_to_popup.connect(_fill_assign_menu)
	_assign_menu.get_popup().index_pressed.connect(_assign_menu_chosen)
	buttons.add_child(_assign_menu)
	_remove_button = Button.new()
	_remove_button.name = "WingRemoveShip"
	_remove_button.text = "Aus der Gruppe nehmen"
	_remove_button.pressed.connect(_remove_selected)
	buttons.add_child(_remove_button)
	_leader_button = Button.new()
	_leader_button.name = "WingLeaderShip"
	_leader_button.text = "Als Führung festlegen"
	_leader_button.pressed.connect(_set_leader)
	buttons.add_child(_leader_button)
	# Rückmeldung (abgelehnte Befehle aus Knöpfen, Liste, Ziehen und Verwaltung) steht hier, wo der Spieler handelt.
	_feedback = Label.new()
	_feedback.name = "WingFeedback"
	_feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_feedback.add_theme_color_override("font_color", TacticalUITheme.status_color("warning"))
	row.add_child(_feedback)
	var hint := Label.new()
	hint.name = "WingKeyboardHint"
	hint.text = "Ohne Maus: Schiffskarte mit Tab ansteuern und mit %s wählen, dann zuordnen, aus der Gruppe nehmen oder als Führung festlegen." % accept_key_name()
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.add_theme_font_size_override("font_size", UiTokens.FONT_14)
	hint.add_theme_color_override("font_color", UiTokens.TEXT_MUTED)
	row.add_child(hint)
	_update_ship_actions()

## Name der Bestätigungstaste aus der Input-Map (ui_accept), keine fest verdrahtete Taste.
static func accept_key_name() -> String:
	var parts: PackedStringArray = []
	for event in InputMap.action_get_events("ui_accept"):
		if event is InputEventKey and parts.is_empty():
			var key := event as InputEventKey
			var code: Key = key.keycode if key.keycode != KEY_NONE else key.physical_keycode
			if code != KEY_NONE: parts.append(OS.get_keycode_string(code))
		elif event is InputEventJoypadButton and (event as InputEventJoypadButton).button_index == JOY_BUTTON_A and not parts.has("Controller A"):
			parts.append("Controller A")
	return " / ".join(parts) if not parts.is_empty() else "Bestätigen"

func _update_ship_actions() -> void:
	if _chosen_label == null: return
	var names := _craft_names()
	var known := not _selected_craft.is_empty() and names.has(_selected_craft)
	var wing_id := _wing_of(_selected_craft) if known else ""
	if not known:
		_chosen_label.text = "Kein Schiff gewählt."
	else:
		var wing: Dictionary = Dictionary(_wings_dict().get(wing_id, {}))
		_chosen_label.text = "Gewähltes Schiff: %s · %s" % [String(names[_selected_craft]), _wing_label(wing_id, wing, names) if not wing_id.is_empty() else "ohne Gruppe"]
	_assign_menu.disabled = not known
	_remove_button.disabled = wing_id.is_empty()
	var leader := String(Dictionary(_wings_dict().get(wing_id, {})).get("leader_craft_id", ""))
	_leader_button.disabled = wing_id.is_empty() or leader == _selected_craft

## Liste erst beim Öffnen füllen: alle anderen Gruppen (volle gesperrt) und "Neue Schiffsgruppe".
func _fill_assign_menu() -> void:
	var popup := _assign_menu.get_popup()
	popup.clear()
	var from := _wing_of(_selected_craft)
	var wings := _wings_dict()
	var ids := wings.keys()
	ids.sort()
	var names := _craft_names()
	for id in ids:
		if String(id) == from: continue
		var wing: Dictionary = wings[id]
		var full := Array(wing.get("craft_ids", [])).size() >= MAX_MEMBERS
		popup.add_item(_wing_label(id, wing, names) + (" (voll)" if full else ""))
		popup.set_item_metadata(popup.item_count - 1, String(id))
		popup.set_item_disabled(popup.item_count - 1, full)
	popup.add_item("Neue Schiffsgruppe")
	popup.set_item_metadata(popup.item_count - 1, NEW_WING)

func _assign_menu_chosen(index: int) -> void:
	if _selected_craft.is_empty(): return
	var target := String(_assign_menu.get_popup().get_item_metadata(index))
	move_craft(_selected_craft, _wing_of(_selected_craft), target)

func _remove_selected() -> void:
	if _selected_craft.is_empty(): return
	var craft_id := _selected_craft
	if move_craft(craft_id, _wing_of(craft_id), FREE_SHIPS).get("ok", false): _focus_craft(craft_id)

## Nach einer Aktion, die ihren eigenen Knopf sperrt: Fokus auf die Karte des Schiffs, sonst auf den Reiter seiner Gruppe.
func _focus_craft(craft_id: String) -> void:
	var card := _card_of(craft_id)
	if card != null and card.is_visible_in_tree():
		card.grab_focus()
		return
	var tab := _tab_of(_wing_of(craft_id))
	if tab != null and tab.is_visible_in_tree():
		tab.grab_focus()
	elif _heading.is_visible_in_tree():
		_heading.grab_focus()

## Karten und Reiter tragen die echte Kennung als Meta (Knotennamen sind über validate_node_name bereinigt).
func _card_of(craft_id: String) -> Control:
	for box in [_cards, _free_cards]:
		for card: Node in box.find_children("ShipCard_*", "", true, false):
			if String(card.get_meta("craft_id", "")) == craft_id: return card as Control
	return null

func _tab_of(wing_id: String) -> Control:
	if wing_id.is_empty(): return null
	for tab: Node in _cards.find_children("WingTab_*", "", true, false):
		if String(tab.get_meta("wing_id", "")) == wing_id: return tab as Control
	return null

## Klick oder ui_accept auf eine Schiffskarte: Schiff wählen (nur Auswahl, keine Gruppenwahrheit).
func _choose_craft(craft_id: String) -> void:
	_selected_craft = craft_id
	wing_focus_requested.emit(craft_id)
	call_deferred("_rebuild_cards")

## Schiffskarte per Tastatur/Controller erreichbar. Fokus = abgesetzter Ring (Fokusrahmen von TacticalUITheme: COLOR_ACTION, 2 px)
## mit 3 px Abstand außen um die Karte; Auswahl = gefüllte Fläche mit breiter Kante links (_chosen_box). So sind
## "nur fokussiert", "nur gewählt" und "beides" getrennt lesbar, ohne die globale Fokusfarbe zu ändern.
const FOCUS_RING_OFFSET := 5
const CARD_SEPARATION := 10
func _make_card_focusable(card: PanelContainer) -> void:
	card.focus_mode = Control.FOCUS_ALL
	card.draw.connect(func():
		if card.has_focus():
			var grow := Vector2(FOCUS_RING_OFFSET, FOCUS_RING_OFFSET)
			card.draw_style_box(TacticalUITheme.build_flat_stylebox(Color.TRANSPARENT, TacticalUITheme.COLOR_ACTION, 7, 2), Rect2(-grow, card.size + grow * 2.0)))
	card.focus_entered.connect(card.queue_redraw)
	card.focus_exited.connect(card.queue_redraw)

## Gewählte Karte: Auswahlfarbe (COLOR_BORDER_SELECTED) als Rand und als 5-px-Kante links, dazu die hellere Fläche.
static func _chosen_box(base: StyleBoxFlat) -> StyleBoxFlat:
	var box := base.duplicate() as StyleBoxFlat
	box.border_color = TacticalUITheme.COLOR_BORDER_SELECTED
	box.border_width_left = 5
	box.content_margin_left = base.content_margin_left + 4
	return box

## Reiter: ui_accept wählt die Gruppe und öffnet sie; ein weiterer Druck auf die schon gewählte Gruppe klappt sie um.
## Der Mausdruck wird in _card_input verbraucht und kommt hier nicht an.
func _wing_tab_pressed(id: String) -> void:
	if _drag_active: return
	var only_this := _selected_wings.size() == 1 and _selected_wings.has(id)
	_expanded_wings[id] = (not _is_expanded(id)) if only_this else true
	select_wing(id)

func _add_button(label: String, action: Callable) -> void:
	var button := Button.new()
	button.text = label
	button.pressed.connect(action)
	_management.add_child(button)

## Ablageflaeche mit Titel; das erste Kind ist ein VBoxContainer, in den weitere Karten kommen koennen.
func _zone(node_name: String, title: String, target: String) -> PanelContainer:
	var zone := PanelContainer.new()
	zone.name = node_name
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_PASS
	zone.add_child(box)
	var caption := Label.new()
	caption.name = "ZoneCaption"
	caption.text = title
	caption.set_meta("plain_text", title)
	caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caption.add_theme_font_size_override("font_size", UiTokens.FONT_14)
	box.add_child(caption)
	var dashed := UiShellDashedFrame.new()
	dashed.name = "ZoneDashes"
	zone.add_child(dashed)
	_zones[node_name] = zone
	_style_zone(zone, node_name)
	_make_drop_target(zone, target)
	_make_drop_target(box, target)
	return zone

## Ablageflaeche: normal Kasten mit Rand; mit Schiffskarten (OM-Karte) schmale gestrichelte Flaeche mit Kurztext FONT_14.
func _style_zone(zone: PanelContainer, node_name: String) -> void:
	var caption := zone.find_child("ZoneCaption", true, false) as Label
	var dashed := zone.find_child("ZoneDashes", false, false) as Control
	if rich_cards:
		zone.add_theme_stylebox_override("panel", TacticalUITheme.new_box(Color(UiTokens.SURFACE_1, 0.0), Color(UiTokens.SURFACE_1, 0.0), 0, Vector4(UiTokens.SPACE_8, UiTokens.SPACE_4, UiTokens.SPACE_8, UiTokens.SPACE_4)))
		if caption != null:
			caption.text = String(RICH_ZONE_TEXT.get(node_name, caption.get_meta("plain_text", caption.text)))
			caption.add_theme_color_override("font_color", UiTokens.TEXT_MUTED)
	else:
		zone.add_theme_stylebox_override("panel", TacticalUITheme.new_box(Color(UiTokens.SURFACE_1, 0.7), UiTokens.LINE, 1, Vector4(6, 6, 6, 6)))
		if caption != null:
			caption.text = String(caption.get_meta("plain_text", caption.text))
			caption.remove_theme_color_override("font_color")
	if dashed != null: dashed.visible = rich_cards

func refresh(snapshot: Dictionary) -> void:
	_snapshot = snapshot
	var craft_labels: Array = []
	for craft: Dictionary in Array(snapshot.get("crafts", [])):
		craft_labels.append([craft.get("craft_id", ""), craft.get("display_name", craft.get("craft_id", ""))])
	var rich_state: Array = []
	if rich_cards:
		# Schiffskarten zeigen Sprit und Flugzustand: diese Werte gehoeren dann zur Signatur (nur bei Aenderung neu bauen).
		rich_state = [Dictionary(Dictionary(snapshot.get("supply", {})).get("fuel_by_craft_id", {})).values().map(func(v): return roundi(float(v))), _phase_signature(snapshot)]
	var signature := var_to_str([snapshot.get("space_wings", {}), craft_labels, rich_cards, rich_state])
	if signature == _signature: return
	_signature = signature
	var ships := Array(snapshot.get("crafts", [])).size()
	if (ships > 1) != (_ship_count > 1): _open_override = null
	_ship_count = ships
	_apply_open_state()
	var wings := _wings_dict()
	for id in _selected_wings.keys():
		if not wings.has(id): _selected_wings.erase(id)
	for id in _expanded_wings.keys():
		if not wings.has(id): _expanded_wings.erase(id)
	if not _selected_craft.is_empty() and _wing_of(_selected_craft).is_empty() and not _craft_names().has(_selected_craft): _selected_craft = ""
	_rebuild_cards()

func selected_wing_ids() -> Array:
	var ids := _selected_wings.keys()
	ids.sort()
	return ids

func select_for_craft(craft_id: String) -> void:
	var wings := _wings_dict()
	_selected_wings.clear()
	for id in wings:
		if craft_id in Array(Dictionary(wings[id]).get("craft_ids", [])):
			_selected_wings[id] = true
			break
	_selected_craft = craft_id
	_rebuild_cards()

func select_for_crafts(craft_ids: Array, additive: bool = false) -> void:
	var wings := _wings_dict()
	if not additive: _selected_wings.clear()
	for id in wings:
		for craft_id in Array(Dictionary(wings[id]).get("craft_ids", [])):
			if craft_id in craft_ids:
				_selected_wings[id] = true
				break
	if _selected_wings.size() == 1:
		var id: String = String(_selected_wings.keys()[0])
		var leader := String(Dictionary(wings[id]).get("leader_craft_id", ""))
		if not leader.is_empty(): wing_focus_requested.emit(leader)
	_rebuild_cards()

func select_wing(id: String, additive: bool = false) -> void:
	var wings := _wings_dict()
	if not wings.has(id): return
	if not additive: _selected_wings.clear()
	if additive and _selected_wings.has(id): _selected_wings.erase(id)
	else: _selected_wings[id] = true
	if _selected_wings.size() == 1:
		var remaining: String = String(_selected_wings.keys()[0])
		var leader := String(Dictionary(wings[remaining]).get("leader_craft_id", ""))
		if not leader.is_empty(): wing_focus_requested.emit(leader)
	_rebuild_cards()

func _card_input(event: InputEvent, id: String) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		_drag_start = event.global_position
		_drag_end = _drag_start
		_drag_wing = id
		_drag_additive = event.ctrl_pressed
		_drag_active = true
		_show_tab_pressed(id, true)
		accept_event()

## Der Druck wird hier verbraucht, der Knopf zeichnet ihn deshalb nicht selbst: Druckzustand von Hand zeigen und wieder loesen.
func _show_tab_pressed(id: String, pressed: bool) -> void:
	if _cards == null: return
	for card in _cards.get_children():
		var button := card.get_child(0) as Button
		if button == null or String(button.get_meta("wing_id", "")) != id: continue
		if pressed:
			button.add_theme_stylebox_override("normal", button.get_theme_stylebox("pressed"))
			button.add_theme_stylebox_override("hover", button.get_theme_stylebox("pressed"))
		else:
			button.remove_theme_stylebox_override("normal")
			button.remove_theme_stylebox_override("hover")
			# Sternkarte mit UI-Baukasten: losgelassenen Reiter wieder in die Panzerplatte kleiden.
			UiKit.refresh_if_active(button)

func cancel_modal_input() -> void:
	_show_tab_pressed(_drag_wing, false)
	_drag_active = false
	_drag_wing = ""
	_drag_start = Vector2.ZERO
	_drag_end = Vector2.ZERO
	_drag_additive = false
	queue_redraw()


func _input(event: InputEvent) -> void:
	if not _drag_active: return
	if not is_visible_in_tree():
		_drag_active = false
		queue_redraw()
		return
	if event is InputEventMouseMotion:
		_drag_end = event.global_position
		queue_redraw()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		_drag_end = event.global_position
		_drag_active = false
		_show_tab_pressed(_drag_wing, false)
		if _drag_start.distance_to(_drag_end) < 6.0:
			_expanded_wings[_drag_wing] = not _is_expanded(_drag_wing)
			select_wing(_drag_wing, _drag_additive)
		else:
			var box := Rect2(_drag_start, _drag_end - _drag_start).abs()
			if not _drag_additive: _selected_wings.clear()
			for card in _cards.get_children():
				var button: Control = card.get_child(0)
				if box.intersects(button.get_global_rect()): _selected_wings[String(button.get_meta("wing_id"))] = true
			if _selected_wings.size() == 1:
				var id: String = String(_selected_wings.keys()[0])
				var wing: Dictionary = Dictionary(_wings_dict().get(id, {}))
				var leader := String(wing.get("leader_craft_id", ""))
				if not leader.is_empty(): wing_focus_requested.emit(leader)
			_rebuild_cards()
		queue_redraw()
		get_viewport().set_input_as_handled()

func _draw() -> void:
	if _drag_active and _drag_start.distance_to(_drag_end) >= 6.0:
		var box := Rect2(_drag_start - global_position, _drag_end - _drag_start).abs()
		draw_rect(box, Color(UiTokens.TEAL, 0.18), true)
		draw_rect(box, UiTokens.TEAL, false, 1.0)

func _rebuild_cards() -> void:
	if _cards == null: return
	# Fokus merken: liegt er auf einer Karte oder einem Reiter, bekommt ihn nach dem Neuaufbau das gleichnamige neue Control.
	# Gemerkt wird die echte Kennung (Meta), nicht der bereinigte Knotenname.
	var focus_craft := ""
	var focus_wing := ""
	var focused: Control = get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	if focused != null and (_cards.is_ancestor_of(focused) or _free_cards.is_ancestor_of(focused)):
		focus_craft = String(focused.get_meta("craft_id", ""))
		focus_wing = String(focused.get_meta("wing_id", ""))
	for child in _cards.get_children():
		_cards.remove_child(child)
		child.queue_free()
	for child in _free_cards.get_children():
		_free_cards.remove_child(child)
		child.queue_free()
	var wings := _wings_dict()
	var ids := wings.keys()
	ids.sort()
	var names := _craft_names()
	var assigned := {}
	for id in ids:
		var wing: Dictionary = wings[id]
		for craft_id in Array(wing.get("craft_ids", [])): assigned[String(craft_id)] = true
		var card := VBoxContainer.new()
		card.name = "WingCard_" + String(id).validate_node_name()
		_cards.add_child(card)
		var button := Button.new()
		button.name = "WingTab_" + String(id).validate_node_name()
		button.set_meta("wing_id", id)
		button.text = _wing_label(id, wing, names)
		_set_fold_icon(button, _is_expanded(id))
		if _selected_wings.has(id): button.add_theme_color_override("font_color", UiTokens.AMBER)
		button.tooltip_text = "Klicken: auswählen und öffnen · Strg: Auswahl ergänzen · Schiffe hierher ziehen: zuordnen"
		button.gui_input.connect(_card_input.bind(String(id)))
		button.pressed.connect(_wing_tab_pressed.bind(String(id)))
		card.add_child(button)
		# OM-Karte: Ein-Schiff-Gruppe braucht keinen eigenen Kopf, der Name steht schon in der Schiffskarte.
		if rich_cards and String(wing.get("name", "")).begins_with("solo:"): button.visible = false
		_make_drop_target(button, String(id))
		_make_drop_target(card, String(id))
		if _is_expanded(id):
			var members := VBoxContainer.new()
			members.add_theme_constant_override("separation", CARD_SEPARATION)
			members.name = "WingMembers_" + String(id).validate_node_name()
			card.add_child(members)
			_make_drop_target(members, String(id))
			var craft_ids: Array = Array(wing.get("craft_ids", []))
			for craft_id in craft_ids:
				members.add_child(_ship_card(String(craft_id), String(id), String(wing.get("leader_craft_id", "")) == String(craft_id), names))
			if craft_ids.is_empty():
				var empty := Label.new()
				empty.text = "Keine Schiffe zugeordnet"
				empty.mouse_filter = Control.MOUSE_FILTER_IGNORE
				members.add_child(empty)
	for craft: Dictionary in Array(_snapshot.get("crafts", [])):
		var craft_id := String(craft.get("craft_id", ""))
		if craft_id.is_empty() or assigned.has(craft_id) or bool(craft.get("service_only", false)): continue
		_free_cards.add_child(_ship_card(craft_id, FREE_SHIPS, false, names))
	_update_ship_actions()
	# Karte verschwunden (Gruppe zugeklappt): _focus_craft nimmt den Reiter ihrer Gruppe, sonst die Ueberschrift.
	if not focus_craft.is_empty(): _focus_craft(focus_craft)
	elif not focus_wing.is_empty():
		var tab := _tab_of(focus_wing)
		if tab != null and tab.is_visible_in_tree(): tab.grab_focus()
		elif _heading.is_visible_in_tree(): _heading.grab_focus()

func _phase_signature(snapshot: Dictionary) -> Array:
	var result: Array = []
	var travel: Dictionary = Dictionary(snapshot.get("space_travel", {}))
	var routes: Dictionary = Dictionary(travel.get("routes", {}))
	for craft: Dictionary in Array(snapshot.get("crafts", [])):
		var id := String(craft.get("craft_id", ""))
		result.append(String(Dictionary(routes.get(id, travel if id == String(travel.get("craft_id", "")) else {})).get("phase", "grounded")))
	return result

## Zustandstext eines Schiffs aus dem Flugzustand (nur Anzeige).
func _craft_phase(craft_id: String) -> String:
	var travel: Dictionary = Dictionary(_snapshot.get("space_travel", {}))
	var route: Dictionary = Dictionary(Dictionary(travel.get("routes", {})).get(craft_id, travel if craft_id == String(travel.get("craft_id", "")) else {}))
	var phase := String(route.get("phase", "grounded"))
	return String(PHASE_TEXT.get(phase, phase))

## Schiffskarte im Stil der rechten Spalte der Basis (UiShellSide): Name FONT_20, darunter Typ und Zustand, Spritbalken.
func _rich_ship_card(craft_id: String, wing_id: String, leader: bool, names: Dictionary) -> PanelContainer:
	var card := PanelContainer.new()
	card.name = "ShipCard_" + craft_id.validate_node_name()
	card.set_meta("craft_id", craft_id)
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	card.tooltip_text = "Klicken oder %s: Schiff wählen · Ziehen: in eine andere Schiffsgruppe legen" % accept_key_name()
	var chosen := craft_id == _selected_craft
	var rich_box: StyleBoxFlat = UiShellStyle.tile_box(UiTokens.SURFACE_3 if chosen else UiTokens.SURFACE_1, UiTokens.LINE, 1, Vector4(UiTokens.SPACE_12, UiTokens.SPACE_8, UiTokens.SPACE_12, UiTokens.SPACE_8))
	card.add_theme_stylebox_override("panel", _chosen_box(rich_box) if chosen else rich_box)
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", UiTokens.SPACE_4)
	card.add_child(column)
	var title: Label = UiShellStyle.label(String(names.get(craft_id, craft_id)), UiTokens.FONT_20, UiTokens.TEXT, true)
	title.name = "Name"
	title.clip_text = true
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(title)
	var craft: Dictionary = {}
	for entry: Dictionary in Array(_snapshot.get("crafts", [])):
		if String(entry.get("craft_id", "")) == craft_id: craft = entry
	var kind := String(craft.get("craft_type", ""))
	var parts: PackedStringArray = []
	if not kind.is_empty(): parts.append(String(CRAFT_TYPES.get(kind, kind.capitalize())))
	parts.append(_craft_phase(craft_id))
	if leader: parts.append("Anführer")
	var info: Label = UiShellStyle.label(" · ".join(parts), UiTokens.FONT_14, UiTokens.TEXT_MUTED)
	info.name = "Zustand"
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(info)
	if status_lines.has(craft_id):
		# Fluglinie (Route) als Statuszeile in der Karte: Teal, FONT_14, umbricht.
		var route: Label = UiShellStyle.label(String(status_lines[craft_id]), UiTokens.FONT_14, UiTokens.TEAL)
		route.name = "Statuszeile"
		route.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		route.mouse_filter = Control.MOUSE_FILTER_IGNORE
		column.add_child(route)
	var supply: Dictionary = Dictionary(_snapshot.get("supply", {}))
	var fuel_values: Dictionary = Dictionary(supply.get("fuel_by_craft_id", {}))
	if fuel_values.has(craft_id):
		var capacity := float(supply.get("fuel_capacity", 0.0))
		var row := HBoxContainer.new()
		row.name = "Sprit"
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation", UiTokens.SPACE_8)
		column.add_child(row)
		var caption: Label = UiShellStyle.label("Sprit", UiTokens.FONT_14, UiTokens.TEXT_MUTED)
		caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(caption)
		var bar := ProgressBar.new()
		bar.show_percentage = false
		bar.max_value = maxf(capacity, 1.0)
		bar.value = clampf(float(fuel_values[craft_id]), 0.0, maxf(capacity, 1.0))
		bar.custom_minimum_size = Vector2(0, 6)
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.add_theme_stylebox_override("background", UiShellStyle.box(UiTokens.SURFACE_2, UiTokens.SURFACE_2, 0, Vector4.ZERO, UiTokens.RADIUS_CHIP))
		bar.add_theme_stylebox_override("fill", UiShellStyle.box(UiTokens.TEAL, UiTokens.TEAL, 0, Vector4.ZERO, UiTokens.RADIUS_CHIP))
		row.add_child(bar)
		var value: Label = UiShellStyle.label("%d / %d" % [roundi(float(fuel_values[craft_id])), roundi(capacity)] if capacity > 0.0 else str(roundi(float(fuel_values[craft_id]))), UiTokens.FONT_14, UiTokens.TEXT)
		value.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(value)
	_make_card_focusable(card)
	card.gui_input.connect(_ship_card_input.bind(craft_id))
	card.set_drag_forwarding(_ship_drag.bind(card, craft_id, wing_id), _can_drop_craft, _drop_craft.bind(wing_id))
	return card

## Schiffskarte: Klick waehlt das Schiff, Ziehen nimmt es mit. wing_id ist die Gruppe, in der es steht ("" = ohne Gruppe).
func _ship_card(craft_id: String, wing_id: String, leader: bool, names: Dictionary) -> PanelContainer:
	if rich_cards: return _rich_ship_card(craft_id, wing_id, leader, names)
	var card := PanelContainer.new()
	card.name = "ShipCard_" + craft_id.validate_node_name()
	card.set_meta("craft_id", craft_id)
	card.custom_minimum_size = Vector2(0, 30)
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	card.tooltip_text = "Klicken oder %s: Schiff wählen · Ziehen: in eine andere Schiffsgruppe legen" % accept_key_name()
	var chosen := craft_id == _selected_craft
	var plain_box: StyleBoxFlat = TacticalUITheme.new_box(UiTokens.SURFACE_3 if chosen else UiTokens.SURFACE_1, UiTokens.LINE, 1, Vector4(8, 3, 8, 3))
	card.add_theme_stylebox_override("panel", _chosen_box(plain_box) if chosen else plain_box)
	var label := Label.new()
	label.text = String(names.get(craft_id, craft_id)) + (" (Anführer)" if leader else "")
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.clip_text = true
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	card.add_child(label)
	_make_card_focusable(card)
	card.gui_input.connect(_ship_card_input.bind(craft_id))
	card.set_drag_forwarding(_ship_drag.bind(card, craft_id, wing_id), _can_drop_craft, _drop_craft.bind(wing_id))
	return card

func _ship_card_input(event: InputEvent, craft_id: String) -> void:
	# Ein Klick (ohne Ziehen) waehlt das Schiff; nach einem Zug kommt hier keine Loslassen-Meldung an.
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		_choose_craft(craft_id)
	elif event.is_action_pressed("ui_accept", false, true):
		# Tastatur/Controller: Bestätigen auf der fokussierten Karte wirkt wie der Klick.
		get_viewport().set_input_as_handled()
		_choose_craft(craft_id)

func _ship_drag(_at_position: Vector2, card: Control, craft_id: String, wing_id: String) -> Variant:
	if craft_id.is_empty(): return null
	var preview := PanelContainer.new()
	var label := Label.new()
	label.text = String(_craft_names().get(craft_id, craft_id))
	preview.add_child(label)
	card.set_drag_preview(preview)
	return {"kind": DRAG_KIND, "craft_id": craft_id, "wing_id": wing_id}

func _make_drop_target(control: Control, target: String) -> void:
	control.set_drag_forwarding(Callable(), _can_drop_craft, _drop_craft.bind(target))

func _can_drop_craft(_at_position: Vector2, data: Variant) -> bool:
	return data is Dictionary and String(data.get("kind", "")) == DRAG_KIND and not String(data.get("craft_id", "")).is_empty()

func _drop_craft(_at_position: Vector2, data: Variant, target: String) -> void:
	if not _can_drop_craft(_at_position, data): return
	move_craft(String(data.get("craft_id", "")), String(data.get("wing_id", "")), target)

## Schiff zwischen Gruppen bewegen: aus der alten Gruppe nehmen (wing_remove), dann in die neue legen (wing_assign); fuer eine neue
## Gruppe vorher wing_create. Scheitert ein Schritt, steht der Grund im Rueckmeldefeld und das Schiff kommt in seine alte Gruppe zurueck.
func move_craft(craft_id: String, from_wing: String, target: String) -> Dictionary:
	if craft_id.is_empty() or from_wing == target: return {"ok": true, "unchanged": true}
	var wings := _wings_dict()
	if target != NEW_WING and target != FREE_SHIPS:
		var members: Array = Array(Dictionary(wings.get(target, {})).get("craft_ids", []))
		if not wings.has(target): return _say("Diese Schiffsgruppe gibt es nicht mehr.")
		if members.size() >= MAX_MEMBERS: return _say("Diese Schiffsgruppe hat bereits sechs Schiffe.")
	var from_name := String(Dictionary(wings.get(from_wing, {})).get("name", from_wing))
	if not from_wing.is_empty():
		var removed := submit("wing_remove", {"wing_id": from_wing, "craft_id": craft_id})
		if not removed.get("ok", false): return removed
	if target == FREE_SHIPS:
		_selected_craft = craft_id
		_rebuild_cards()
		return {"ok": true}
	var wing_id := target
	if target == NEW_WING:
		wing_id = "wing-%s-%d" % [_session, _sequence + 1]
		var created := submit("wing_create", {"wing_id": wing_id})
		if not created.get("ok", false):
			var message := _feedback.text
			_restore_membership(craft_id, from_wing, from_name)
			_feedback.text = message
			return created
	var assigned := submit("wing_assign", {"wing_id": wing_id, "craft_id": craft_id})
	if not assigned.get("ok", false):
		var message := _feedback.text
		_restore_membership(craft_id, from_wing, from_name)
		_feedback.text = message + (" Das Schiff bleibt in seiner Gruppe." if not from_wing.is_empty() else "")
		return assigned
	if target == NEW_WING: _selected_wings = {wing_id: true}
	_selected_craft = craft_id
	_rebuild_cards()
	return assigned

func _restore_membership(craft_id: String, from_wing: String, from_name: String) -> void:
	if from_wing.is_empty(): return
	if not _wings_dict().has(from_wing):
		if not submit("wing_create", {"wing_id": from_wing}).get("ok", false): return
		if not from_name.is_empty() and from_name != from_wing: submit("wing_rename", {"wing_id": from_wing, "name": from_name})
	submit("wing_assign", {"wing_id": from_wing, "craft_id": craft_id})

func _say(text: String) -> Dictionary:
	if _feedback != null: _feedback.text = text
	return {"ok": false, "message": text}

func submit(operation: String, payload: Dictionary) -> Dictionary:
	if not _commands.is_valid(): return {"ok":false, "reason":"runtime_unavailable"}
	_sequence += 1
	var command := {"contract_category":"space_combat", "operation":operation, "payload":payload,
		"request_id":"wing-ui:%s:%d" % [_session, _sequence],
		"expected_revision":int(Dictionary(_snapshot.get("space_wings", {})).get("revision", 0))}
	var result: Dictionary = _commands.call("space_wing_command", {"command":command})
	var reasons := {"craft_already_assigned":"Schiff gehört bereits zu einer Schiffsgruppe.", "wing_full":"Diese Schiffsgruppe hat bereits sechs Schiffe.", "pilot_missing":"Dem Schiff ist kein Pilot zugeordnet.", "not_member":"Dieses Schiff gehört nicht zu der ausgewählten Schiffsgruppe.", "stale_revision":"Der Bestand wurde geändert. Bitte erneut versuchen.", "craft_flying":"Das Schiff fliegt gerade und kann nicht umgeordnet werden."}
	_feedback.text = "" if result.get("ok", false) else String(result.get("message", reasons.get(result.get("reason", ""), result.get("reason", "Aktion abgelehnt"))))
	refresh(_read())
	return result

func get_feedback() -> String:
	return _feedback.text

func _read() -> Dictionary:
	return Dictionary(_provider.call()) if _provider.is_valid() else {}

func _single_selected_wing() -> String:
	return String(_selected_wings.keys()[0]) if _selected_wings.size() == 1 else ""

func _create() -> void:
	var id := "wing-%s-%d" % [_session, _sequence + 1]
	var result := submit("wing_create", {"wing_id":id})
	if result.get("ok", false):
		_selected_wings = {id: true}
		if not _name_edit.text.strip_edges().is_empty(): submit("wing_rename", {"wing_id":id, "name":_name_edit.text})
		_rebuild_cards()

func _rename() -> void:
	var id := _single_selected_wing()
	if id.is_empty() or _name_edit.text.strip_edges().is_empty():
		_feedback.text = "Eine Schiffsgruppe wählen und einen Namen eintragen."
		return
	submit("wing_rename", {"wing_id":id, "name":_name_edit.text})

func _set_leader() -> void:
	var wing := _wing_of(_selected_craft) if not _selected_craft.is_empty() else ""
	if wing.is_empty():
		_feedback.text = "Ein Schiff in einer Schiffsgruppe wählen (Schiffskarte anklicken oder mit %s wählen)." % accept_key_name()
		return
	var craft_id := _selected_craft
	if submit("wing_leader_set", {"wing_id":wing, "leader_craft_id":craft_id}).get("ok", false): _focus_craft(craft_id)

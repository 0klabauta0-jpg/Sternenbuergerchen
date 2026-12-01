extends RefCounted
## H5 (Spielfluss 01.12.2026): Befehlsband fuer das gewaehlte Schiff. Reine Darstellung: die Kacheln zeigen nur, was die Schiffsbefehle des
## Einsatzes schon koennen (Starten, Fliegen, Landen, Kreisen, Trupp absetzen, Trupp aufnehmen); jeder Druck geht an den Controller
## (`press_ship_tile`), der die vorhandenen Funktionen aufruft. Ist ein Schiff gewaehlt, ersetzt das Band die Truppkacheln
## (CommandPanel wird ausgeblendet) und die Schiffskarte bekommt Amber-Eckwinkel (UiSelectionCorners wie bei den Truppkarten).
const LAYOUT := preload("res://scripts/meta/drop_light_layout_contract.gd")
const STYLE := preload("res://scripts/ui/shell/ui_shell_style.gd")
const SHELL_ICONS := preload("res://scripts/ui/shell/ui_shell_icons.gd")
const A5 := preload("res://scripts/ui/mission_a5_hud_layout.gd")

const BAND_PATH := "../TacticalUI/BottomDock/ShipCommandBand"
const DOCK_PATH := "../TacticalUI/BottomDock"
const COMMAND_PANEL_PATH := "../TacticalUI/BottomDock/BottomMargin/BottomRow/CommandPanel"
const CARD_PATH := "../TacticalUI/MissionDropshipPanel/CompactCard"
## Reihenfolge = Platz im Band (Reihe 1: Spalten 0 bis 4, Reihe 2 darunter). Tasten wie bei den Truppkacheln (1 bis 4).
const TILES: Array = [
	{"id": "start", "label": "Starten", "icon": "schiff", "action": "tactical_issue_move", "tip": "Das Schiff hebt ab und bleibt in der Luft."},
	{"id": "move", "label": "Fliegen", "icon": "bewegen", "action": "tactical_issue_defend", "tip": "Das Schiff fliegt zum markierten Feld. Rechtsklick auf ein Feld setzt Marke und Kurs."},
	{"id": "land", "label": "Landen", "icon": "pfeil_unten", "action": "tactical_issue_flank", "tip": "Das Schiff fliegt zur Landezone und landet. Danach Rechtsklick auf ein Feld: dort landen (wenn der Platz taugt)."},
	{"id": "circle", "label": "Kreisen", "icon": "sechseck", "action": "tactical_issue_take", "tip": "Das Schiff kreist um das markierte Feld. Mit Waffe und Pilot unterstützt es den Trupp (greift sichtbare Gegner im Umkreis an)."},
	{"id": "drop", "label": "Absetzen", "icon": "aussteigen", "action": "", "tip": "Der Trupp steigt aus. Nur am Boden."},
	{"id": "board", "label": "Aufnehmen", "icon": "einsteigen", "action": "", "tip": "Der Trupp geht zum Schiff und steigt ein. Nur am Boden."},
]


static func ensure(controller: Node) -> Control:
	var dock := controller.get_node_or_null(DOCK_PATH) as Control
	if dock == null:
		return null
	var band := dock.get_node_or_null("ShipCommandBand") as Control
	if band != null:
		return band
	band = Control.new()
	band.name = "ShipCommandBand"
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	band.visible = false
	band.set_meta("ui_sets_gameplay_truth", false)
	dock.add_child(band)
	band.set_as_top_level(true)
	band.z_index = 14 # ueber der Feuerregel-Ueberschrift (12) des Truppfelds, unter den Zeichen-Ebenen (64)
	# G1-Runde 1 (01.12.2026): deckender Grund unter Kacheln und Tafel, damit vom Truppband (z. B. "Auftrag ...") nichts durch die Luecken schaut.
	var backdrop := ColorRect.new()
	backdrop.name = "ShipBackdrop"
	backdrop.color = UiTokens.INK
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	backdrop.set_meta("ui_sets_gameplay_truth", false)
	band.add_child(backdrop)
	# Rechts neben den Kacheln deckt die Schiffstafel das Ziel-/Truppfeld des Bandes zu: wer das Schiff gewaehlt hat, sieht keine Truppeinstellungen.
	var info := PanelContainer.new()
	info.name = "ShipInfo"
	info.mouse_filter = Control.MOUSE_FILTER_STOP
	var info_style: StyleBoxFlat = STYLE.box(UiTokens.INK, UiTokens.LINE, 0, Vector4(UiTokens.SPACE_16, UiTokens.SPACE_8, UiTokens.SPACE_16, UiTokens.SPACE_8), 0)
	info_style.border_width_left = 1
	info.add_theme_stylebox_override("panel", info_style)
	info.set_meta("ui_sets_gameplay_truth", false)
	band.add_child(info)
	var info_box := VBoxContainer.new()
	info_box.name = "ShipInfoBox"
	info_box.add_theme_constant_override("separation", UiTokens.SPACE_4)
	info_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.add_child(info_box)
	var heading: Label = STYLE.label("SCHIFFSBEFEHLE", UiTokens.FONT_16, UiTokens.TEXT_MUTED, true)
	heading.name = "ShipInfoHeading"
	info_box.add_child(heading)
	var title: Label = STYLE.label("", UiTokens.FONT_20, UiTokens.TEXT, true)
	title.name = "ShipInfoTitle"
	info_box.add_child(title)
	var detail: Label = STYLE.label("", UiTokens.FONT_16, UiTokens.TEXT_MUTED)
	detail.name = "ShipInfoDetail"
	info_box.add_child(detail)
	var hint: Label = STYLE.label("Rechtsklick auf ein Feld: Kurs dorthin. Tasten 1 bis 4 wie die Kacheln. Esc: zurück zum Trupp.", UiTokens.FONT_16, UiTokens.TEXT_MUTED)
	hint.name = "ShipInfoHint"
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.custom_minimum_size = Vector2(200, 0)
	info_box.add_child(hint)
	var message: Label = STYLE.label("", UiTokens.FONT_16, UiTokens.AMBER)
	message.name = "ShipInfoMessage"
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	message.custom_minimum_size = Vector2(200, 0)
	info_box.add_child(message)
	for spec in TILES:
		var button := Button.new()
		button.name = "ShipTile_" + String(spec.id)
		button.focus_mode = Control.FOCUS_NONE
		button.mouse_filter = Control.MOUSE_FILTER_STOP
		button.clip_text = false
		button.alignment = HORIZONTAL_ALIGNMENT_CENTER
		button.set_meta("ship_tile_id", String(spec.id))
		button.set_meta("ui_sets_gameplay_truth", false)
		band.add_child(button)
		button.pressed.connect(Callable(controller, "press_ship_tile").bind(String(spec.id)))
	return band


## state: {"selected": bool, "craft_id": String, "tiles": {id: {"disabled": bool, "reason": String}}}
static func refresh(controller: Node, state: Dictionary) -> void:
	var selected: bool = bool(state.get("selected", false))
	var command_panel := controller.get_node_or_null(COMMAND_PANEL_PATH) as Control
	if command_panel != null and command_panel.visible == selected:
		command_panel.visible = not selected
	_refresh_card_corners(controller, selected)
	var band: Control = ensure(controller)
	if band == null:
		return
	if band.visible != selected:
		band.visible = selected
	if not selected:
		return
	var viewport_size := Vector2i(controller.get_viewport().get_visible_rect().size)
	var layout: Dictionary = LAYOUT.get_mission_hud_layout(viewport_size)
	var dock: Rect2i = layout.bottom_dock
	var edge: int = int(layout.action_edge)
	var gap: int = int(layout.action_gap)
	var inset: int = int(layout.action_inset)
	var origin := Vector2(dock.position)
	band.position = origin
	# Teil 2 (01.12.2026): alle Kacheln in EINER Zeile (vorher brach die 6. Kachel "Aufnehmen" in eine zweite Zeile um); die Schiffstafel rueckt rechts daneben.
	var tiles_end: float = float(inset + TILES.size() * edge + (TILES.size() - 1) * gap)
	band.size = Vector2(maxf(1.0, tiles_end + float(gap)), float(dock.size.y))
	var info := band.get_node_or_null("ShipInfo") as PanelContainer
	var backdrop := band.get_node_or_null("ShipBackdrop") as ColorRect
	if backdrop != null:
		var backdrop_end: float = maxf(float(Rect2i(layout.team_parameters).end.x), tiles_end + float(gap))
		backdrop.position = Vector2.ZERO
		backdrop.size = Vector2(backdrop_end, float(dock.size.y))
	if info != null:
		var from_x: float = maxf(float(Rect2i(layout.target_order).position.x), tiles_end + float(gap))
		var to_x: float = float(Rect2i(layout.team_parameters).end.x)
		info.position = Vector2(from_x, 0.0)
		info.size = Vector2(maxf(to_x - from_x, 100.0), float(dock.size.y))
		info.custom_minimum_size = info.size
		_set_label(info, "ShipInfoTitle", String(state.get("title", "")))
		_set_label(info, "ShipInfoDetail", String(state.get("detail", "")))
		_set_label(info, "ShipInfoMessage", String(state.get("message", "")))
		if state.has("hint"):
			_set_label(info, "ShipInfoHint", String(state.get("hint", "")))
	var tiles: Dictionary = Dictionary(state.get("tiles", {}))
	for index in range(TILES.size()):
		var spec: Dictionary = TILES[index]
		var button := band.get_node_or_null("ShipTile_" + String(spec.id)) as Button
		if button == null:
			continue
		var tile: Dictionary = Dictionary(tiles.get(String(spec.id), {}))
		var place := Vector2(float(inset + index * (edge + gap)), float(inset))
		button.position = place
		button.size = Vector2(edge, edge)
		button.custom_minimum_size = Vector2(edge, edge)
		var disabled: bool = bool(tile.get("disabled", false))
		var reason: String = String(tile.get("reason", ""))
		var active: bool = bool(tile.get("active", false))
		button.disabled = disabled
		button.text = String(spec.label)
		var tip: String = String(spec.tip)
		button.tooltip_text = tip if reason.is_empty() else "%s\nGerade nicht möglich: %s" % [tip, reason]
		var font_size: int = UiTokens.FONT_16 if edge >= 64 else 14
		A5._style_tile(button, active, false, font_size)
		button.icon = SHELL_ICONS.get_icon(String(spec.icon))
		button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		button.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		button.expand_icon = true
		var icon_width: int = maxi(18, roundi(edge * 0.3))
		button.add_theme_constant_override("icon_max_width", icon_width)
		button.set_meta("native_a5_action_edge", edge)
		A5._ensure_tile_icon(button, icon_width)
		_ensure_key_cap(button, String(spec.action), edge)


static func _set_label(info: Control, label_name: String, text: String) -> void:
	var label := info.find_child(label_name, true, false) as Label
	if label != null and label.text != text:
		label.text = text
		label.tooltip_text = text


## Kappe wie bei den Truppkacheln (Taste der Eingabe-Aktion); Kacheln ohne Taste bekommen keine.
static func _ensure_key_cap(button: Button, action: String, edge: int) -> void:
	var cap := button.get_node_or_null("A5KeyCap") as Label
	var text: String = A5.key_text(action)
	if text.is_empty():
		if cap != null:
			cap.visible = false
		return
	if cap == null:
		cap = STYLE.label(text, UiTokens.FONT_16, UiTokens.TEXT, true)
		cap.name = "A5KeyCap"
		cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cap.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cap.add_theme_stylebox_override("normal", STYLE.box(UiTokens.INK, UiTokens.LINE, 1, Vector4(3, 0, 3, 0), UiTokens.RADIUS_CHIP))
		cap.set_meta("ui_sets_gameplay_truth", false)
		button.add_child(cap)
	cap.text = text
	cap.visible = true
	var minimum := cap.get_combined_minimum_size()
	var cap_size := Vector2(maxf(A5.KEY_CAP_MIN.x, minimum.x), maxf(A5.KEY_CAP_MIN.y, minimum.y))
	cap.position = Vector2(float(edge) - cap_size.x - 3.0, 3.0)
	cap.size = cap_size


## Amber-Eckwinkel an der Schiffskarte, solange das Schiff gewaehlt ist (wie an der Truppkarte, FireteamPanel).
static func _refresh_card_corners(controller: Node, selected: bool) -> void:
	var card := controller.get_node_or_null(CARD_PATH) as Control
	if card == null:
		return
	var corners := card.get_node_or_null("SelectionCorners")
	if selected and corners == null:
		UiSelectionCorners.new().configure(10, 2, 3).attach(card)
	elif not selected and corners != null:
		card.remove_child(corners)
		corners.queue_free()

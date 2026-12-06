extends RefCounted
## Pure presentation of existing mission Controls. No command, transport or unit state.
## Existing Control instances and their NodePaths/callbacks remain intact.

const THEME := preload("res://scripts/ui/tactical_ui_theme.gd")
const INPUT_BINDINGS := preload("res://scripts/ui/input_binding_catalog.gd")
const LAYOUT := preload("res://scripts/meta/drop_light_layout_contract.gd")
const ICONS := preload("res://scripts/ui/native_ui_icons.gd")
const FUNK_UI := preload("res://scripts/ui/funk_schalter_ui.gd")
const HUD_LANGUAGE := preload("res://scripts/ui/tactical_hud_language_presenter.gd")
const HIERARCHY := preload("res://scripts/ui/mission_command_hierarchy_contract.gd")
const TARGET_ICON := preload("res://Assets/curated/kenney/tactical_icons/target_marker.png")
const BASE := "../TacticalUI/BottomDock/BottomMargin/BottomRow/"
const GRID := BASE + "CommandPanel/CommandMargin/CommandScroll/CommandVBox/CommandGrid"
const INFO := BASE + "FireteamPanel/FireteamMargin/FireteamVBox/FireteamBodyRow/FireteamInfoScroll/FireteamInfoVBox"
# O10 Runde 2: erste Reihe nach Tasten geordnet (1 Bewegen, 2 Halten, 3 Flanke, 4 Nehmen, G Plan ausführen).
const FIRST: PackedStringArray = ["MoveButton", "HoldButton", "FlankButton", "TakeButton", "GoCommandMatrixButton"]
const SECOND: PackedStringArray = ["TargetButton", "ClearTargetButton", "DeleteOrderButton", "SortCommandMatrixButton"]
const RULES: PackedStringArray = ["FireRuleHoldButton", "FireRuleReturnButton", "FireRuleFreeButton", "FireRuleSuppressButton"]
const RULE_LABELS := {"FireRuleHoldButton": "Halten", "FireRuleReturnButton": "Antwort", "FireRuleFreeButton": "Frei", "FireRuleSuppressButton": "Unterdr."}
## Befehlsleiste Teil 2 (06.12.2026): Haltung und Feuerregel als zwei gleich gebaute Knopfreihen im Truppfeld.
## Kopfwort links (PARAM_LABEL_WIDTH), rechts die Knöpfe auf PARAM_ROW_WIDTH; Zeilen bei inset + PARAM_ROW_Y.
const PARAM_LABEL_WIDTH := 68.0
const PARAM_ROW_X := 76.0
const PARAM_ROW_WIDTH := 280.0
## Mindestschrift 14 (O10).
const PARAM_FONT := 14
const PARAM_ROW_GAP := 4.0
const PARAM_ROW_HEIGHT := 28.0
const PARAM_ROW_Y := [32.0, 72.0]
const LABELS := {"MoveButton": "Bewegen", "TakeButton": "Nehmen", "HoldButton": "Halten", "FlankButton": "Flanke", "GoCommandMatrixButton": "GO", "TargetButton": "Ziel", "ClearTargetButton": "Leeren", "DeleteOrderButton": "Löschen", "SortCommandMatrixButton": "Ordnen"}
const ICON_IDS := {"MoveButton": "move", "TakeButton": "take", "HoldButton": "defend", "FlankButton": "flank", "TargetButton": "order_target", "ClearTargetButton": "order_clear", "DeleteOrderButton": "order_delete", "SortCommandMatrixButton": "order_sort", "GoCommandMatrixButton": "order_go"}
const CHARACTER_OVERLAY_Z := 64
## Usability E4: friedlicher Stationsbesuch. Dort fehlen Feuerregel und Kampfbefehle; Bewegen, Ausführen und Löschen bleiben.
## Weltraum P4: Szenariofeld `peaceful_station` (polisa_visit, wrackstation_visit) statt ID-Liste.
const PEACEFUL_STATION := preload("res://scripts/mission/peaceful_station_contract.gd")
const STATION_HIDDEN_ACTIONS: PackedStringArray = ["HoldButton", "FlankButton", "TakeButton", "TargetButton", "ClearTargetButton"]
const FIRE_CODES: PackedStringArray = ["hold", "return", "free", "suppress"]
const FIRE_NAMES: PackedStringArray = ["Feuer halten", "Antwortfeuer", "Feuer frei", "Unterdrücken"]
const IDENTITY := "../TacticalUI/MissionIdentityPanel"
const IDENTITY_SOURCES := IDENTITY + "/MissionIdentityMargin/MissionIdentityVBox/"
const STRATEGIC := BASE + "StrategicPanel"
const STRATEGIC_SOURCES := STRATEGIC + "/StrategicMargin/StrategicScroll/StrategicVBox/"
const EVACUATION_SOURCE := STRATEGIC_SOURCES + "StrategicActionRow/MissionEvacuationButton"
# O5d/O10 (30.11.2026): Rahmen, Kachelstil wie im Band der Basis, Strichzeichen, Tastenkappen, Auswahl mit Eckwinkeln.
const STYLE := preload("res://scripts/ui/shell/ui_shell_style.gd")
const SHELL_ICONS := preload("res://scripts/ui/shell/ui_shell_icons.gd")
const SHELL_HUD := preload("res://scripts/ui/mission_shell_hud.gd")
## Befehlsleiste Teil 3 (06.12.2026): gerenderte Icons der Kacheln, ohne Wort (der Name steht im Tooltip).
## Fehlt die Datei, bleibt die Kachel beim Strichzeichen mit Wort.
const COMMAND_ICONS := preload("res://scripts/ui/command_icon_set.gd")
const RENDER_ICON_IDS := {"MoveButton": "bewegen", "TakeButton": "nehmen", "HoldButton": "halten", "FlankButton": "flanke", "GoCommandMatrixButton": "go", "TargetButton": "ziel", "ClearTargetButton": "leeren", "DeleteOrderButton": "loeschen", "SortCommandMatrixButton": "ordnen"}
## Knopfreihen Feuer und Haltung: Strichzeichen ohne Wort, 16 px.
const RULE_ICON_IDS := {"FireRuleHoldButton": "feuer_halten", "FireRuleReturnButton": "feuer_antwort", "FireRuleFreeButton": "feuer_frei", "FireRuleSuppressButton": "feuer_unterdruecken"}
const STANCE_ICON_IDS := {"Cautious": "haltung_vorsichtig", "Normal": "haltung_normal", "Aggressive": "haltung_aggressiv"}
const PARAM_ICON := 16
## Gerendertes Kachel-Icon: 56 % der Kante (36 px in der 64er-Kachel), unten 6 px Rand, oben bleibt die Tastenkappe frei.
const RENDER_ICON_SHARE := 0.56
const RENDER_ICON_BOTTOM := 6.0
const STROKE_ICON_IDS := {"MoveButton": "bewegen", "TakeButton": "nehmen", "HoldButton": "halten", "FlankButton": "flanke", "GoCommandMatrixButton": "plan", "TargetButton": "ziel", "ClearTargetButton": "leeren", "DeleteOrderButton": "loeschen", "SortCommandMatrixButton": "ordnen"}
## Kachel -> Eingabe-Aktion (project.godot). Ziel und Leeren haben keine Taste und darum keine Kappe.
const KEY_ACTIONS := {"MoveButton": "tactical_issue_move", "TakeButton": "tactical_issue_take", "HoldButton": "tactical_issue_defend", "FlankButton": "tactical_issue_flank", "GoCommandMatrixButton": "tactical_execute_orders", "DeleteOrderButton": "tactical_delete_order", "SortCommandMatrixButton": "tactical_sort_fireteam"}
const KEY_WORDS := {"Delete": "Entf", "Escape": "Esc", "Space": "Leer", "Enter": "Enter", "Tab": "Tab"}
## Zeichen-Knöpfe der Truppkarten-Kopfzeile (O10 Runde 2).
const ICON_BUTTON := 28.0
## Paket F „Kamera zum Trupp“: Zeichen-Knopf in der Kopfzeile der Truppkarte (Taste Pos1, Aktion tactical_camera_focus_fireteam).
const CAMERA_FOCUS_BUTTON := "A5CameraFocusButton"
const CAMERA_FOCUS_TOOLTIP := "Kamera zum Trupp (Pos1). Nochmal: nächster Trupp"
const CAMERA_FOCUS_CARD_TOOLTIP := "Kamera zu diesem Trupp"
const CAMERA_FOCUS_CRAFT_TOOLTIP := "Kamera zu diesem Schiff"
## Tastenkappe: Mindestgröße (O10 Runde 2).
const KEY_CAP_MIN := Vector2(24, 20)


static func configure(controller: Node, state: Dictionary = {}) -> void:
	# MetaFlow supplies planning state before entering the mission into the
	# SceneTree. The normal ready/layout pass owns the first viewport geometry.
	if controller == null or not controller.is_inside_tree():
		return
	var viewport: Viewport = controller.get_viewport()
	if viewport == null:
		return
	var layer := controller.get_node_or_null("../TacticalUI") as CanvasLayer
	var grid := controller.get_node_or_null(GRID) as GridContainer
	if layer == null or grid == null:
		return
	# O5d: Kopfzeile und Leiste des Einsatzes (einmal angelegt; setzt den Einzug für die Lagen unten).
	SHELL_HUD.ensure(controller, layer)
	var viewport_size := Vector2i(viewport.get_visible_rect().size)
	var character_overlay := layer.get_node_or_null("CharacterOverlay") as Control
	if character_overlay != null:
		character_overlay.z_as_relative = false
		character_overlay.z_index = CHARACTER_OVERLAY_Z
	var geometry_signature := _geometry_signature(controller, grid, viewport_size)
	if String(grid.get_meta("native_a5_geometry_signature", "")) == geometry_signature:
		grid.set_meta("native_a5_geometry_skip_count", int(grid.get_meta("native_a5_geometry_skip_count", 0)) + 1)
		_refresh_presentation(controller, grid, state)
		return
	grid.set_meta("native_a5_geometry_apply_count", int(grid.get_meta("native_a5_geometry_apply_count", 0)) + 1)
	var layout: Dictionary = LAYOUT.get_mission_hud_layout(viewport_size)
	var band: Rect2i = layout.bottom_dock
	var team: Rect2i = layout.selected_fireteam
	var target := _ensure_target_panel(layer)
	_place(target, Rect2(layout.target_order))
	target.z_index = 2
	_layout_target_labels(target, Rect2(layout.target_order))
	var team_panel := controller.get_node_or_null(BASE + "FireteamPanel") as PanelContainer
	if team_panel != null:
		if not bool(team_panel.get_meta("native_a5_quiet_frame", false)):
			team_panel.set_meta("native_a5_quiet_frame", true)
			team_panel.queue_redraw()
		_ensure_team_controls(controller, team_panel, layer)
		_layout_selected_team_controls(controller, team_panel, Rect2(team), layout)
	var command_panel := controller.get_node_or_null(BASE + "CommandPanel") as PanelContainer
	if command_panel != null:
		_style_dock_module(command_panel, false)
	var band_root := controller.get_node_or_null("../TacticalUI/BottomDock") as Control
	if band_root != null:
		# Production scenes own a plain Control here, not a PanelContainer.
		# A passive child supplies the complete opaque instrument surface while
		# every existing command and absolute A5 slot stays in its original owner.
		var band_panel := band_root.get_node_or_null("A5InstrumentSurface") as Panel
		if band_panel == null:
			band_panel = Panel.new()
			band_panel.name = "A5InstrumentSurface"
			band_panel.mouse_filter = Control.MOUSE_FILTER_STOP
			band_panel.focus_mode = Control.FOCUS_NONE
			band_panel.theme = THEME.get_theme()
			# O5d: Grund wie Band und Leiste der Basis (INK), oben eine Trennlinie LINE.
			var style: StyleBoxFlat = STYLE.box(UiTokens.INK, UiTokens.LINE, 0, Vector4.ZERO, 0)
			style.border_width_top = 1
			style.border_width_right = 1
			style.corner_radius_top_right = UiTokens.RADIUS
			band_panel.set_meta("a5_band_style", style)
			band_root.add_child(band_panel)
			band_root.move_child(band_panel, 0)
		# O10 Runde 3: Die Fläche des Bandes ist nur so breit wie sein Inhalt (Befehle, Ziel/Auftrag, Trupp-Einstellungen);
		# rechts daneben bleibt die Karte frei. Der Knoten BottomDock behält seine volle Lage (Vertrag, Prüfer).
		# UI-Baukasten Panzerplatte: Metallkante oben/rechts statt Linie (UiKitHud), sonst der Bestandsstil.
		var band_style: StyleBox = band_panel.get_meta("a5_band_style", null) as StyleBox
		band_panel.add_theme_stylebox_override("panel", UiKitHud.band_box(band_style))
		var params_rect: Rect2i = layout.team_parameters
		var surface := Rect2(band)
		surface.size.x = minf(surface.size.x, float(params_rect.end.x + UiTokens.SPACE_16) - surface.position.x)
		_place(band_panel, surface)
		band_panel.z_as_relative = false
		band_panel.z_index = 0
		band_root.set_meta("native_r4_continuous_instrument_surface", true)
	for path in [BASE + "CommandPanel", BASE + "CommandPanel/CommandMargin", BASE + "CommandPanel/CommandMargin/CommandScroll", BASE + "CommandPanel/CommandMargin/CommandScroll/CommandVBox", GRID, BASE + "FireteamPanel", BASE + "FireteamPanel/FireteamMargin", BASE + "FireteamPanel/FireteamMargin/FireteamVBox", BASE + "FireteamPanel/FireteamMargin/FireteamVBox/FireteamBodyRow"]:
		var control := controller.get_node_or_null(path) as Control
		if control != null:
			control.clip_contents = false
	for path in [BASE + "CommandPanel/CommandMargin/CommandScroll/CommandVBox/CommandHeaderLabel", BASE + "FireteamPanel/FireteamMargin/FireteamVBox/FireteamHeaderRow/FireteamHeaderLabel"]:
		var label := controller.get_node_or_null(path) as Control
		if label != null:
			label.visible = false
	grid.columns = 5
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grid.set_meta("native_a5_layout", true)
	grid.set_meta("command_hierarchy_order", PackedStringArray(["move", "defend", "flank", "take", "go_plan", "engage", "clear_target", "delete_order", "sort_fireteam"]))
	var context_buttons: Array[Button] = []
	for child in grid.get_children():
		var button := child as Button
		if button == null:
			continue
		_hide_internal_slot_badge(button)
		var name := String(button.name)
		if FIRST.has(name) or SECOND.has(name):
			var row := 0 if FIRST.has(name) else 1
			var column := FIRST.find(name) if row == 0 else SECOND.find(name)
			button.set_meta("native_a5_action_font", int(layout.body_font_size) - 2)
			button.set_meta("native_a5_action_edge", int(layout.action_edge))
			_present_primary_action(button, state)
			button.visible = not bool(button.get_meta("a5_station_hidden", false))
			var action_edge: int = int(layout.action_edge)
			var step: int = action_edge + int(layout.action_gap)
			_place(button, Rect2(Vector2(band.position + Vector2i(int(layout.action_inset) + column * step, int(layout.action_inset) + row * (action_edge + int(layout.action_inset)))), Vector2(action_edge, action_edge)))
			button.set_meta("native_a5_primary_action", true)
		elif RULES.has(name):
			var index := RULES.find(name)
			_present_fire_rule(button, state)
			_place(button, _parameter_button_rect(layout, 1, index, RULES.size()))
		elif bool(button.get_meta("drop_light_command_placeholder", false)):
			var active_context := not button.disabled and not button.text.strip_edges().is_empty() and not button.get_signal_connection_list("pressed").is_empty()
			button.visible = active_context
			if active_context:
				context_buttons.append(button)
	var context_offset := 48 if not context_buttons.is_empty() else 0
	for index in range(context_buttons.size()):
		var button := context_buttons[index]
		_present_context_button(button)
		_place(button, Rect2(maxf(float(layout.target_order.position.x), float(team.end.x + 12)) + index * 128, band.position.y - 44, 120, 36))
	_place_context_tool(controller, "DoorBreachButton", _context_tool_rect(layout, 0), true)
	_place_context_tool(controller, "WaypointEraseButton", _context_tool_rect(layout, 1), false)
	var all_button := controller.get_node_or_null(BASE + "FireteamPanel/FireteamMargin/FireteamVBox/FireteamHeaderRow/AllFireteamsButton") as Button
	if all_button != null:
		_place(all_button, Rect2(Vector2(team.position) + Vector2(team.size.x - 8 - ICON_BUTTON, 8), Vector2(ICON_BUTTON, 24)))
	var stance_panel := controller.get_node_or_null(INFO + "/TacticalStancePanel") as Control
	if stance_panel != null:
		stance_panel.clip_contents = false
		var stance_row := _parameter_button_rect(layout, 0, 0, 1)
		_place(stance_panel, stance_row)
		_refresh_stance_buttons(stance_panel)
	var info_scroll := controller.get_node_or_null(BASE + "FireteamPanel/FireteamMargin/FireteamVBox/FireteamBodyRow/FireteamInfoScroll") as ScrollContainer
	if info_scroll != null:
		info_scroll.clip_contents = true
		_place(info_scroll, Rect2(Vector2(team.position + Vector2i(8, 40)), Vector2(team.size.x - 16, team.size.y - 48)))
		# Legacy status strings remain readable in the existing scroll and tooltip,
		# but their old 640px/large-label minimum may not spill over the header.
		for label_name in ["CommandFeedbackLabel", "HotkeyLegendLabel"]:
			var detail := controller.get_node_or_null(INFO + "/" + label_name) as Label
			if detail != null:
				detail.custom_minimum_size = Vector2.ZERO
				detail.clip_text = true
				detail.max_lines_visible = 3
				detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				detail.tooltip_text = detail.text
				THEME.style_label(detail, label_name == "HotkeyLegendLabel", 12)
	_layout_team_readouts(controller, Rect2(team))
	var members := controller.get_node_or_null(BASE + "FireteamPanel/FireteamMargin/FireteamVBox/FireteamBodyRow/FireteamCardsScroll") as ScrollContainer
	if members != null:
		var members_rect := Rect2(layout.selected_members)
		members_rect.position.y -= context_offset
		_place(members, members_rect)
		members.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
		members.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
		members.mouse_filter = Control.MOUSE_FILTER_PASS
		members.clip_contents = true
		# A5 carries member identity in the portrait-led team cards on the left.
		# Keep the original NPC controls and their data/character paths available,
		# but do not duplicate the same people as a second horizontal HUD strip.
		members.visible = false
	var mini := controller.get_node_or_null("../TacticalUI/FireteamMiniPanel") as Control
	if mini != null:
		_place(mini, Rect2(layout.fireteam_mini))
		mini.set_meta("native_a5_layout", true)
		var mini_header := mini.get_node_or_null("MiniMargin/MiniVBox/MiniHeaderLabel") as Control
		if mini_header != null:
			mini_header.visible = false
		var mini_margin := mini.get_node_or_null("MiniMargin") as MarginContainer
		if mini_margin != null:
			for side in ["margin_left", "margin_top", "margin_right", "margin_bottom"]:
				mini_margin.add_theme_constant_override(side, 0)
		var mini_cards := mini.get_node_or_null("MiniMargin/MiniVBox/MiniCardsScroll/MiniCardsVBox") as VBoxContainer
		if mini_cards != null:
			mini_cards.size_flags_vertical = Control.SIZE_EXPAND_FILL
			mini_cards.alignment = BoxContainer.ALIGNMENT_END
			mini_cards.add_theme_constant_override("separation", 8)
			for card in mini_cards.get_children():
				if card is Control and controller.has_method("_resize_native_a5_fireteam_card"):
					controller.call("_resize_native_a5_fireteam_card", card)
		var mini_scroll := mini.get_node_or_null("MiniMargin/MiniVBox/MiniCardsScroll") as ScrollContainer
		if mini_scroll != null:
			mini_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
			mini_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
			mini_scroll.clip_contents = true
		if mini is PanelContainer:
			(mini as PanelContainer).add_theme_stylebox_override("panel", THEME.build_flat_stylebox(Color.TRANSPARENT, Color.TRANSPARENT, 0, 0))
	var log_panel := controller.get_node_or_null("../TacticalUI/TacticalEventLogPanel") as Control
	if log_panel != null:
		var log_rect := Rect2(layout.event_log)
		log_rect.position.y -= context_offset
		_place(log_panel, log_rect)
		log_panel.set_meta("native_a5_layout", true)
		log_panel.clip_contents = true
		log_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_style_protocol(controller, layout)
	_refresh_navigation(controller, layout)
	var strategic := controller.get_node_or_null(BASE + "StrategicPanel") as Control
	if strategic != null:
		_layout_player_readouts(controller, viewport_size)
	_refresh_fire_rule_selector(controller, state)
	grid.set_meta("native_a5_geometry_signature", geometry_signature)


static func _geometry_signature(controller: Node, grid: GridContainer, viewport_size: Vector2i) -> String:
	var context: PackedStringArray = []
	for child in grid.get_children():
		if child is Button and _is_active_context_button(child):
			context.append("%s:%s" % [child.name, child.text])
	var craft := controller.get_node_or_null("../TacticalUI/MissionDropshipPanel") as Control
	var transport := str(craft.get_global_rect()) if craft != null and craft.visible else "hidden"
	return "playtest_a5_readable_left_v1|%s|%d|%s|%s|%s" % [viewport_size, grid.get_child_count(), "|".join(context), transport, LAYOUT.mission_shell_inset]


static func _is_active_context_button(button: Button) -> bool:
	return bool(button.get_meta("drop_light_command_placeholder", false)) and not button.disabled and not button.text.strip_edges().is_empty() and not button.get_signal_connection_list("pressed").is_empty()


static func _refresh_presentation(controller: Node, grid: GridContainer, state: Dictionary) -> void:
	# Bounded existing controls only. Selection, disabled state and source text
	# can change without invalidating geometry or rebuilding a control tree.
	for child in grid.get_children():
		var button := child as Button
		if button == null:
			continue
		_hide_internal_slot_badge(button)
		var name := String(button.name)
		if FIRST.has(name) or SECOND.has(name):
			_present_primary_action(button, state)
		elif RULES.has(name):
			_present_fire_rule(button, state)
		elif _is_active_context_button(button):
			_present_context_button(button)
	var layout: Dictionary = LAYOUT.get_mission_hud_layout(Vector2i(controller.get_viewport().get_visible_rect().size))
	_refresh_navigation(controller, layout)
	_style_protocol(controller, layout)
	_place_context_tool(controller, "DoorBreachButton", _context_tool_rect(layout, 0), true)
	_place_context_tool(controller, "WaypointEraseButton", _context_tool_rect(layout, 1), false)
	var stance := controller.get_node_or_null(INFO + "/TacticalStancePanel") as Control
	if stance != null:
		_refresh_stance_buttons(stance)
	_layout_team_readouts(controller, Rect2(layout.selected_fireteam))
	_hide_raw_readouts(controller)
	_refresh_fire_rule_selector(controller, state)


static func _hide_internal_slot_badge(button: Button) -> void:
	# Legacy refreshes can create this direct child after the initial layout.
	# Keep diagnostic text/slot metadata; only hide the internal player badge.
	var marker := button.get_node_or_null("TinyButtonMarker") as Control
	if marker != null and marker.visible:
		marker.visible = false
		marker.set_meta("command_matrix_player_hidden", true)


static func _button_style_dirty(button: Button, selected: bool, font_size: int) -> bool:
	if not button.has_meta("native_a5_normal_style"):
		return true
	return button.get_meta("native_a5_normal_style") != button.get_theme_stylebox("normal") \
		or bool(button.get_meta("native_a5_selected", not selected)) != selected \
		or button.get_theme_font_size("font_size") != font_size \
		or button.get_meta("native_a5_font_color", Color.TRANSPARENT) != button.get_theme_color("font_color") \
		or button.self_modulate != Color.WHITE


static func _remember_button_style(button: Button, selected: bool) -> void:
	button.set_meta("native_a5_normal_style", button.get_theme_stylebox("normal"))
	button.set_meta("native_a5_font_color", button.get_theme_color("font_color"))
	button.set_meta("native_a5_selected", selected)


static func _present_primary_action(button: Button, state: Dictionary) -> void:
	if not button.visible and not bool(button.get_meta("a5_station_hidden", false)):
		button.visible = true
	var name := String(button.name)
	var selected := bool(state.get("target_armed", false)) if name == "TargetButton" else button.button_pressed
	if name == "DeleteOrderButton":
		selected = bool(state.get("delete_active", false))
	elif name == "SortCommandMatrixButton":
		# „sort_active" heißt nur „Ordnen ist möglich", nicht „gewählt": normaler Kachelstil ohne Amber-Rand (O10 Runde 2).
		selected = false
	# Schrift mindestens FONT_14 in der Kachelgröße des Spiels (64, logisch immer 1920x1080). Die kleine 52er-Stufe des Vertrags
	# (echte Bildhöhe unter 900, nur in Prüfern) behält ihre alte Größe, sonst passt „ausführen" nicht in das Quadrat.
	var action_font: int = int(button.get_meta("native_a5_action_font", 12))
	# Runde 5: in der 64er-Kachel FONT_16 (14 in Barlow Condensed wirkte im Bild wie 11–12 px).
	var font_size: int = UiTokens.FONT_16 if int(button.get_meta("native_a5_action_edge", 52)) >= 64 else action_font
	if _button_style_dirty(button, selected, font_size):
		_style_tile(button, selected, name == "GoCommandMatrixButton", font_size)
		button.self_modulate = Color.WHITE
		_remember_button_style(button, selected)
	# Teil 3: mit gerendertem Icon steht kein Wort in der Kachel; der Name bleibt als Metadatum und im Tooltip (Teil 1).
	var render_icon: Texture2D = COMMAND_ICONS.get_icon(String(RENDER_ICON_IDS.get(name, "")))
	var tile_text: String = "" if render_icon != null else String(LABELS[name])
	if button.text != tile_text:
		button.text = tile_text
	button.set_meta("a5_player_label", LABELS[name])
	# The native slot owns the final size even after a generic theme refresh.
	# At 1280px the generic 64px minimum otherwise expands the 52px square.
	var edge := float(button.get_meta("native_a5_action_edge", 52))
	var native_size := Vector2(edge, edge)
	if button.custom_minimum_size != native_size:
		button.custom_minimum_size = native_size
	if button.size != native_size:
		button.size = native_size
	if render_icon != null:
		if button.icon != render_icon:
			button.icon = render_icon
	elif STROKE_ICON_IDS.has(name):
		# Einfarbige Strichzeichen (Assets/curated/ui_icons); vor dem ersten Import fällt es auf das alte Zeichen zurück.
		var icon: Texture2D = SHELL_ICONS.get_icon(STROKE_ICON_IDS[name])
		if icon == null and ICON_IDS.has(name):
			icon = ICONS.get_icon(ICON_IDS[name])
		if button.icon != icon:
			button.icon = icon
	# O10 Runde 2: oben eine Zeile „Zeichen links · Tastenkappe rechts", darunter das Wort über die ganze Breite. So liegt die Kappe
	# nie über dem Zeichen. „Plan ausführen": links sitzt der vorhandene Planmodus-Schalter, das Zeichen steht darum mittig.
	# Die Kachel behält ihr Knopf-Zeichen (mittig, wie bisher – Godot rechnet ein links stehendes Zeichen sonst in die Breite und
	# sprengt das Quadrat); bei den normalen Kacheln wird es durchsichtig gezeichnet und als eigenes Bild links oben gezeigt.
	var go_tile := name == "GoCommandMatrixButton"
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	button.expand_icon = true
	var icon_width: int = maxi(12, roundi(edge * 0.22)) if go_tile else maxi(18, roundi(edge * 0.3))
	if button.get_theme_constant("icon_max_width") != icon_width:
		button.add_theme_constant_override("icon_max_width", icon_width)
	button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.clip_text = false
	_ensure_key_cap(button)
	if render_icon != null:
		_ensure_tile_icon(button, roundi(edge * RENDER_ICON_SHARE), true)
	elif not go_tile:
		_ensure_tile_icon(button, icon_width)
	if go_tile:
		_style_plan_mode_switch(button)


static func _present_fire_rule(button: Button, state: Dictionary) -> void:
	# Teil 2: Die Originalknöpfe (Callback, Sperre, Metadaten) sind selbst die Knopfreihe.
	# Hervorgehoben ist die bestätigte Regel aus dem Zustand (state.fire_rule), nicht ein eigener UI-Wert.
	var should_show := not _is_station_peaceful(button)
	if button.visible != should_show:
		button.visible = should_show
	var selected := String(button.get_meta("fire_rule", "")) == String(state.get("fire_rule", ""))
	_style_parameter_button(button, selected)
	_present_parameter_icon(button, String(RULE_ICON_IDS[String(button.name)]), String(RULE_LABELS[String(button.name)]))


## Teil 3: Knopf der Knopfreihe zeigt sein Strichzeichen (16 px) statt des Wortes; der Name steht im Tooltip und als Metadatum.
## Fehlt das Zeichen, bleibt das Wort.
static func _present_parameter_icon(button: Button, icon_id: String, label: String) -> void:
	var icon: Texture2D = SHELL_ICONS.get_icon(icon_id)
	var text: String = "" if icon != null else label
	if button.text != text:
		button.text = text
	if button.icon != icon:
		button.icon = icon
	# Name fuer Leser und Pruefer: die erste Tooltip-Zeile (Teil 1, z. B. „Feuer frei“), sonst das Kurzwort.
	var first_line := button.tooltip_text.get_slice("\n", 0).strip_edges()
	button.set_meta("a5_player_label", first_line if not first_line.is_empty() else label)
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.expand_icon = false
	if button.get_theme_constant("icon_max_width") != PARAM_ICON:
		button.add_theme_constant_override("icon_max_width", PARAM_ICON)
	var color: Color = UiTokens.TEXT_DISABLED if button.disabled else UiTokens.TEXT
	if button.get_theme_color("icon_normal_color") != color:
		for color_name in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_hover_pressed_color", "icon_focus_color"]:
			button.add_theme_color_override(color_name, color)
		button.add_theme_color_override("icon_disabled_color", UiTokens.TEXT_DISABLED)


## Friedlicher Stationsbesuch: Nehmen ist dort ausgeblendet, Feuerregeln ebenso.
static func _is_station_peaceful(rule_button: Button) -> bool:
	var take := rule_button.get_parent().get_node_or_null("TakeButton") if rule_button.get_parent() != null else null
	return take != null and bool(take.get_meta("a5_station_hidden", false))


## Gleiches Aussehen für Haltungs- und Feuerknöpfe: aktive Wahl mit Auswahlrahmen, sonst neutral.
static func _style_parameter_button(button: Button, selected: bool) -> void:
	if _button_style_dirty(button, selected, PARAM_FONT):
		THEME.style_command_button(button, "selected" if selected else "neutral")
		# Schmale Innenränder, damit „Vorsichtig“ und „Antwort“ ungekürzt in die Reihe passen.
		for state_name in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
			var box := button.get_theme_stylebox(state_name)
			if box != null:
				var narrow := box.duplicate() as StyleBox
				narrow.content_margin_left = 4
				narrow.content_margin_right = 4
				button.add_theme_stylebox_override(state_name, narrow)
		UiKitHud.restyle_button(button, "selected" if selected else "button")
		button.self_modulate = Color.WHITE
		button.add_theme_font_size_override("font_size", PARAM_FONT)
		_remember_button_style(button, selected)
	button.set_meta("a5_parameter_selected", selected)
	button.clip_text = true
	button.alignment = HORIZONTAL_ALIGNMENT_CENTER


static func _parameter_button_rect(layout: Dictionary, row: int, index: int, count: int) -> Rect2:
	var params := Rect2(layout.team_parameters)
	var width := (PARAM_ROW_WIDTH - PARAM_ROW_GAP * float(count - 1)) / float(count)
	var y := float(layout.action_inset) + float(PARAM_ROW_Y[row])
	return Rect2(params.position + Vector2(PARAM_ROW_X + float(index) * (width + PARAM_ROW_GAP), y), Vector2(width, PARAM_ROW_HEIGHT))


static func _present_context_button(button: Button) -> void:
	if not button.visible:
		button.visible = true
	if _button_style_dirty(button, false, UiTokens.FONT_14):
		THEME.style_command_button(button, "accent")
		button.self_modulate = Color.WHITE
		button.add_theme_font_size_override("font_size", UiTokens.FONT_14)
		_remember_button_style(button, false)


static func _refresh_stance_buttons(stance: Control) -> void:
	# Teil 2 (06.12.2026): dieselbe Knopfreihe wie die Feuerregel – ohne eigenen Rahmen, 28 px hoch,
	# aktive Haltung mit Auswahlrahmen. Gewählt ist, was der Controller als bestätigte Haltung setzt (button_pressed).
	if stance is PanelContainer and not (stance.get_theme_stylebox("panel") is StyleBoxEmpty):
		stance.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	var margin := stance.get_node_or_null("MarginContainer") as MarginContainer
	if margin != null:
		for side in ["margin_top", "margin_bottom", "margin_left", "margin_right"]:
			if margin.get_theme_constant(side) != 0:
				margin.add_theme_constant_override(side, 0)
	var row := stance.get_node_or_null("MarginContainer/VBoxContainer/HBoxContainer") as HBoxContainer
	if row != null and row.get_theme_constant("separation") != int(PARAM_ROW_GAP):
		row.add_theme_constant_override("separation", int(PARAM_ROW_GAP))
	var summary := stance.get_node_or_null("MarginContainer/VBoxContainer/SummaryLabel") as Label
	if summary != null:
		summary.visible = false
		stance.tooltip_text = HUD_LANGUAGE.stance_tooltip(summary.tooltip_text)
	var labels := {"Cautious": "Vorsichtig", "Normal": "Normal", "Aggressive": "Aggressiv"}
	for name in ["Cautious", "Normal", "Aggressive"]:
		var button := stance.get_node_or_null("MarginContainer/VBoxContainer/HBoxContainer/%sButton" % name) as Button
		if button != null:
			button.set_meta("mission_selected_fireteam_stance_player_label", labels[name])
			_style_parameter_button(button, button.button_pressed)
			# Teil 3: Haltungszeichen (Chevrons) statt Wort, 16 px wie die Feuerreihe.
			_present_parameter_icon(button, String(STANCE_ICON_IDS[name]), String(labels[name]))
			if button.get_theme_constant("h_separation") != 2:
				button.add_theme_constant_override("h_separation", 2)
			button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			button.custom_minimum_size = Vector2(0, PARAM_ROW_HEIGHT)


static func refresh(controller: Node, view_model: Dictionary) -> void:
	var panel := controller.get_node_or_null("../TacticalUI/A5TargetOrderPanel") as PanelContainer
	if panel == null:
		return
	panel.visible = bool(view_model.get("visible", true))
	var feedback := String(view_model.get("feedback", ""))
	if view_model.has("player_context"):
		refresh_player_readout(controller, Dictionary(view_model.player_context))
	else:
		# Small presenter fixtures can refresh a rule independently of the full VM.
		_set_text(panel.get_node("Contents/Target") as Label, "Ziel gewählt" if bool(view_model.get("target_selected", false)) else "Ziel auswählen")
		_set_text(panel.get_node("Contents/Order") as Label, String(view_model.get("order", "Auftrag: Befehl auswählen")))
		_set_text(panel.get_node("Contents/Feedback") as Label, _player_command_feedback(feedback))
	panel.tooltip_text = "Ziel: %s\n%s\n%s\n\n%s" % [view_model.get("target", "—"), view_model.get("order", ""), feedback, view_model.get("detail", "")]
	var title := controller.get_node_or_null(BASE + "FireteamPanel/A5TeamIdentity") as Label
	if title != null:
		_set_text(title, String(view_model.get("team", "Kein Trupp ausgewählt")))
	var summary := controller.get_node_or_null(BASE + "FireteamPanel/A5TeamSummary") as Label
	if summary != null:
		_set_text(summary, String(view_model.get("team_summary", "")))
	_refresh_fire_rule_selector(controller, view_model)
	_refresh_details_text(controller)
	_refresh_combined_team_card(controller)


static func _refresh_combined_team_card(controller:Node) -> void:
	var team:=controller.get_node_or_null(BASE+"FireteamPanel") as Control
	if team==null or not team.has_node("A5TeamPortraits"):return
	var id:=String(controller.call("_get_selected_fireteam_id"))
	var source:Node=controller.get_node_or_null("../TacticalUI/FireteamMiniPanel/MiniMargin/MiniVBox/MiniCardsScroll/MiniCardsVBox/FireteamMiniCard_"+id.capitalize()+"/Margin/VBox/FireteamMemberPortraitStrip")
	var row:=team.get_node("A5TeamPortraits") as HBoxContainer
	var sources:Array=source.get_children() if source!=null else []
	while row.get_child_count()>sources.size():row.get_child(-1).free()
	while row.get_child_count()<sources.size():
		var portrait:=TextureRect.new();portrait.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;portrait.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED;portrait.mouse_filter=Control.MOUSE_FILTER_STOP;row.add_child(portrait)
	var card_layout:Dictionary=LAYOUT.get_mission_hud_layout(Vector2i(controller.get_viewport().get_visible_rect().size))
	var ph:float=float(card_layout.portrait_height)
	var count:int=sources.size()
	var edge:float=floorf((float(card_layout.card_width)-20.0-4.0*(count-1))/maxf(1.0,float(count)))
	for i in sources.size():
		var portrait:=row.get_child(i) as TextureRect
		var original:=sources[i] as TextureRect
		portrait.texture=original.texture;portrait.modulate=original.modulate;portrait.tooltip_text=original.tooltip_text;portrait.custom_minimum_size=Vector2(minf(edge,ph),ph)
		var unit_id:=String(original.get_meta("mission_member_unit_id",""))
		# Sprechzeilen der Mitglieder (Funk) finden ihr Bild ueber diese Merker.
		portrait.set_meta("funk_band_unit_id",unit_id)
		portrait.set_meta("funk_band_name",String(original.get_meta("mission_member_name","")))
		var callback:=Callable(controller,"_on_native_member_portrait_gui_input").bind(unit_id,id)
		var route_key:=id+":"+unit_id
		if String(portrait.get_meta("combined_member_route",""))!=route_key:
			for connection in portrait.get_signal_connection_list("gui_input"):portrait.gui_input.disconnect(connection.callable)
			portrait.gui_input.connect(callback)
			portrait.set_meta("combined_member_route",route_key)
	var boarding:Dictionary=controller.call("get_selected_team_boarding_snapshot")
	var board:=team.get_node("A5TeamBoard") as Button
	board.disabled=not bool(boarding.can_board);board.tooltip_text=HIERARCHY.build_player_tooltip("board","Stand: "+String(boarding.message))
	var status:=team.get_node("A5BoardStatus") as Label
	_set_text(status,String(boarding.message))


static func build_player_readout(context: Dictionary) -> Dictionary:
	# This projection consumes confirmed snapshots only. It never submits a
	# command or promotes a request, selected control or fallback cue to truth.
	var objective: Dictionary = Dictionary(context.get("objective", {}))
	var mission_text := "Einsatzziel nicht verfügbar"
	var mission_heading := "EINSATZ"
	var local_team := String(context.get("local_team_id", "")).strip_edges().to_lower()
	if bool(objective.get("available", false)):
		mission_heading = "EINSATZZIEL"
		var owner := String(objective.get("owning_team_id", "")).strip_edges().to_lower()
		var progress := clampf(float(objective.get("capture_progress", 0.0)), 0.0, 1.0)
		mission_text = "Einsatzziel sichern"
		if bool(objective.get("contested", false)):
			mission_text = "Einsatzziel umkämpft"
		elif not owner.is_empty() and progress >= 1.0:
			mission_text = "Einsatzziel besetzt" if local_team.is_empty() else ("Einsatzziel gesichert" if owner == local_team else "Einsatzziel gegnerisch besetzt")
		elif progress > 0.0 and not local_team.is_empty() and String(objective.get("capturing_team_id", "")).to_lower() == local_team:
			mission_text = "Einsatzziel sichern · %d %%" % int(floor(progress * 100.0))
	# The old CUE WAIT fallback exists even without a route. Only an explicitly
	# active route may replace the objective with its actual next runtime step.
	if bool(context.get("route_active", false)):
		var cue: Dictionary = Dictionary(context.get("route_cue", {}))
		var route_text := _player_route_step(cue)
		if not route_text.is_empty():
			mission_heading = "EINSATZROUTE"
			mission_text = route_text
	var scenario_id:=String(context.get("singleplayer_scenario_id",""))
	var confirmed: Dictionary=context.get("confirmed_interactions",{})
	if scenario_id=="satellite_recovery":
		mission_heading="SATELLITENBERGUNG"
		mission_text="Satellitendaten sichern"
		if bool(Dictionary(confirmed.get("satellite_data",{})).get("complete",false)): mission_text="Daten gesichert · zum Schiff zurückkehren"
		if bool(Dictionary(confirmed.get("ship_return",{})).get("complete",false)): mission_text="Rückkehr bestätigt · Einsteigen und abheben"
	elif scenario_id=="trade_outpost_visit":
		mission_heading="HANDELSBESUCH"
		mission_text="Händler aufsuchen"
		if bool(Dictionary(confirmed.get("trade_service",{})).get("complete",false)): mission_text="Handel freigeschaltet · Versorgung / Rückflug"
	elif PEACEFUL_STATION.is_peaceful(scenario_id):
		mission_heading="STATIONSBESUCH"
		mission_text="Verwaltung aufsuchen"
		if bool(Dictionary(confirmed.get("trade_service",{})).get("complete",false)): mission_text="Verwaltung erledigt · zurück zum Schiff"
	var cards: Array = Array(context.get("transport_cards", []))
	var transport_text := "Kein Dropship im Einsatz"
	if cards.size() > 1:
		transport_text = "%d Dropships im Einsatz" % cards.size()
	elif cards.size() == 1:
		var card: Dictionary = Dictionary(cards[0])
		var transport_state := _player_transport_state(String(card.get("state", "")))
		transport_text = "Dropship · %s" % transport_state
		if String(card.get("state", "")) in ["to_mission", "to_fob", "to_homebase"] and float(card.get("eta_seconds", 0)) > 0.0:
			transport_text += " · %d s" % int(ceil(float(card.eta_seconds)))
	var remaining := float(context.get("remaining_seconds", -1.0))
	if remaining >= 0.0:
		var seconds := int(ceil(remaining))
		transport_text += "\nZeitlimit %02d:%02d" % [int(seconds / 60), seconds % 60]
	var order := "Auftrag: Befehl auswählen"
	var selected := int(context.get("selection_count", 0))
	var executing := clampi(int(context.get("executing_count", 0)), 0, maxi(selected, 0))
	var planned := int(context.get("planned_count", 0))
	var focused := String(context.get("focused_order_label", "")).strip_edges()
	var command_labels := {"MOVE": "Bewegen", "TAKE": "Nehmen", "DEFEND": "Halten", "FLANK": "Flankieren", "ENGAGE": "Ziel bekämpfen"}
	focused = String(command_labels.get(focused.to_upper(), focused))
	if selected <= 0:
		order = "Auftrag: Trupp auswählen"
	elif not focused.is_empty():
		order = "Auftrag: %s" % focused
	elif executing > 0:
		order = "Auftrag: Wird ausgeführt" if executing == selected else "Auftrag: %d von %d Teams aktiv" % [executing, selected]
		if executing == selected:
			var active_labels: Array = Array(context.get("active_order_labels", []))
			var labels_complete: bool = active_labels.size() == executing
			var active_names: Dictionary = {}
			for label_variant in active_labels:
				var active_name := String(command_labels.get(String(label_variant).strip_edges().to_upper(), ""))
				if active_name.is_empty():
					labels_complete = false
				else:
					active_names[active_name] = true
			if labels_complete and active_names.size() == 1:
				order = "Auftrag: %s" % String(active_names.keys()[0])
			elif labels_complete and active_names.size() > 1:
				order = "Auftrag: Verschiedene Befehle"
	elif planned > 0:
		order = "Auftrag: %d %s geplant" % [planned, "Befehl" if planned == 1 else "Befehle"]
	var feedback := _player_command_feedback(String(context.get("feedback", "")))
	if feedback.is_empty() and bool(context.get("target_armed", false)):
		feedback = "Ziel auf Karte wählen"
	elif feedback.is_empty() and executing > 0:
		# A focused future order is still only a selection, not the running one.
		feedback = "Ausführung läuft" if focused.is_empty() else "Team führt Befehle aus"
	elif feedback.is_empty() and bool(context.get("can_execute", false)) and planned > 0:
		feedback = "Mit Plan ausführen starten"
	return {"read_only": true, "ui_sets_gameplay_truth": false, "mission_heading": mission_heading, "mission_text": mission_text, "transport_heading": "TRANSPORT / ZEIT" if remaining >= 0.0 else "TRANSPORT", "transport_text": transport_text, "target": "Ziel gewählt" if bool(context.get("target_selected", false)) else "Ziel auswählen", "order": order, "feedback": feedback}


static func _player_route_step(cue: Dictionary) -> String:
	var token := String(cue.get("next_token", "")).to_upper()
	var labels := {"AA": "Luftabwehr ausschalten", "DOOR": "Tür öffnen", "COM": "Computer halten", "CARGO": "Fracht-Landezone sichern", "DONE": "Einsatzroute abgeschlossen"}
	if not labels.has(token):
		return ""
	var label := String(labels[token])
	match String(cue.get("runtime_status", "")):
		"blocked": return "%s · blockiert" % label
		"in_progress": return "%s · läuft" % label
		"out_of_range": return "%s · näher heran" % label
		"interrupted": return "%s · unterbrochen" % label
		"departing": return "Fracht fliegt ab"
		"departed": return "Fracht abgeflogen"
		"complete": return "Einsatzroute abgeschlossen" if token == "DONE" else "%s · erledigt" % label
	return label


static func _player_transport_state(state: String) -> String:
	match state.strip_edges().to_lower():
		"waiting": return "Wartet"
		"to_mission", "inbound": return "Im Anflug"
		"on_mission", "landed": return "Vor Ort"
		"unloading": return "Ausstieg läuft"
		"to_fob": return "Rückflug zur FOB"
		"to_homebase": return "Rückflug zur Heimatbasis"
		"outbound": return "Verlässt das Einsatzgebiet"
		"complete": return "Absetzen abgeschlossen"
		"recovering": return "Wird geborgen"
		"unavailable": return "Nicht verfügbar"
		"destroyed", "lost": return "Verloren"
	return "Status nicht verfügbar"


static func _player_command_feedback(raw: String) -> String:
	var code := raw.strip_edges().to_upper()
	if code.contains("TIMEOUT"):
		return "Keine Bestätigung · Details"
	if code.contains("BLOCKED") or code.contains("BLOCKIERT") or code.contains("REJECT") or code.contains("FAILED"):
		return "Aktion blockiert · Details"
	if code.contains("REQUEST") or code.contains("WARTE AUF HOST") or code.contains("-> HOST") or code.contains("HOST PENDING"):
		return "Anfrage wird geprüft"
	match code:
		"PREVIEW MODE": return "Vorschau · Einsatz zuerst starten"
		"OBSERVER MODE": return "Beobachten · keine Befehlsfreigabe"
		"NO TILE UNDER CURSOR", "SELECT TILE FIRST": return "Ziel auf Karte wählen"
		"NO ORDERS TO EXECUTE", "NO ORDERS TO SEND": return "Zuerst einen Befehl planen"
		"NO ORDER SELECTED": return "Befehl zum Löschen auswählen"
		"ALTE PLANUNGSDATEN": return "Plan konnte nicht geladen werden"
	if code.begins_with("WAIT FOR INSERTION"):
		return "Trupp muss zuerst aussteigen"
	# A3 (docs/tasks/SPIELFEHLER_EINSATZ_2026_12_05.md): Rechtsklick aufs gelandete Schiff = Aufsitzen; sonst sah der Spieler nur ein graues „Ausführen“.
	if code.begins_with("AUFSITZEN:"):
		return "Trupp geht zum Schiff und steigt ein"
	if code.ends_with(" AN BORD"):
		return "Trupp ist an Bord · Aussteigen mit „Absetzen“"
	return ""


## Friedlicher Stationsbesuch laut Szenariofeld; derselbe Wert sperrt im Controller die Kampftasten.
static func is_peaceful_station(context: Dictionary) -> bool:
	return PEACEFUL_STATION.is_peaceful(String(context.get("singleplayer_scenario_id", "")))


static func refresh_player_readout(controller: Node, context: Dictionary) -> void:
	var model := build_player_readout(context)
	_apply_station_mode(controller, is_peaceful_station(context))
	for spec in [[IDENTITY + "/A5MissionHeading", "mission_heading"], [IDENTITY + "/A5MissionState", "mission_text"], [STRATEGIC + "/A5TransportHeading", "transport_heading"], [STRATEGIC + "/A5TransportState", "transport_text"], ["../TacticalUI/A5TargetOrderPanel/Contents/Target", "target"], ["../TacticalUI/A5TargetOrderPanel/Contents/Order", "order"], ["../TacticalUI/A5TargetOrderPanel/Contents/Feedback", "feedback"]]:
		var label := controller.get_node_or_null(String(spec[0])) as Label
		if label != null:
			_set_text(label, String(model.get(String(spec[1]), "")))
			if String(spec[1]) in ["mission_text", "transport_text"]:
				label.tooltip_text = label.text
	# The production light refresh runs the legacy stance writer first. Restore
	# only these three known controls; no configure(), placement or tree scan.
	refresh_selected_stance(controller)
	_hide_raw_readouts(controller)
	_refresh_details_text(controller)


## Usability E4: Beim friedlichen Stationsbesuch Feuerregel und Kampfbefehle ausblenden (nur Darstellung; Befehle und Regeln bleiben beim Controller).
static func _apply_station_mode(controller: Node, peaceful: bool) -> void:
	for name in STATION_HIDDEN_ACTIONS:
		var button := controller.get_node_or_null(GRID + "/" + name) as Button
		if button == null:
			continue
		if bool(button.get_meta("a5_station_hidden", false)) != peaceful:
			button.set_meta("a5_station_hidden", peaceful)
		if peaceful and button.visible:
			button.visible = false
		elif not peaceful and not button.visible:
			button.visible = true
	var fire_controls: Array[Control] = [controller.get_node_or_null(BASE + "FireteamPanel/A5FireRuleHeading") as Control]
	for name in RULES:
		fire_controls.append(controller.get_node_or_null(GRID + "/" + name) as Control)
	for control in fire_controls:
		if control != null and control.visible == peaceful:
			control.visible = not peaceful
	# Teil 2: Die Auswahlliste ist durch die Knopfreihe ersetzt und bleibt immer verborgen.
	var selector := controller.get_node_or_null(BASE + "FireteamPanel/A5FireRuleSelector") as Control
	if selector != null and selector.visible:
		selector.visible = false


static func refresh_selected_stance(controller: Node) -> void:
	# This bounded restore is also called after the owner's direct button-state
	# refresh, which can run after the ordinary readout in a live mission.
	var stance := controller.get_node_or_null(INFO + "/TacticalStancePanel") as Control
	if stance != null and bool(stance.get_meta("native_a5_layout", false)):
		_refresh_stance_buttons(stance)


static func _layout_player_readouts(controller: Node, viewport_size: Vector2i) -> void:
	var layout: Dictionary = LAYOUT.get_mission_hud_layout(viewport_size)
	var font_size: int = int(layout.body_font_size)
	for spec in [[IDENTITY, Rect2(layout.mission_identity), "A5MissionHeading", "A5MissionState"], [STRATEGIC, Rect2(layout.mission_control), "A5TransportHeading", "A5TransportState"]]:
		var panel := controller.get_node_or_null(String(spec[0])) as Control
		if panel == null:
			continue
		var rect: Rect2 = spec[1]
		_place(panel, rect)
		panel.clip_contents = false
		var heading := _ensure_label(panel, String(spec[2]), font_size + 2)
		THEME.style_section_heading(heading, font_size + 2)
		var body := _ensure_label(panel, String(spec[3]), font_size)
		for label in [heading, body]:
			label.clip_text = true
			label.max_lines_visible = 1 if rect.size.y < 80 else 2
		body.tooltip_text = body.text
		body.mouse_filter = Control.MOUSE_FILTER_PASS
		_place(heading, Rect2(rect.position + Vector2(52, 6), Vector2(rect.size.x - 148, font_size + 10)))
		_place(body, Rect2(rect.position + Vector2(52, font_size + 18), Vector2(rect.size.x - 62, rect.size.y - (font_size + 18) - 4)))
		var icon_id := "dropship" if String(spec[0]) == STRATEGIC else "target"
		var icon := _ensure_readout_icon(panel, icon_id)
		_place(icon, Rect2(rect.position + Vector2(10, (rect.size.y - 30) / 2), Vector2(26, 30)))
		var card := panel as PanelContainer
		if card != null:
			THEME.style_card(card)
			card.set_meta("native_a5_quiet_frame", true)
		if String(spec[0]) == IDENTITY:
			var details := panel.get_node_or_null("A5ReadoutDetailsButton") as Button
			if details == null:
				details = Button.new()
				details.name = "A5ReadoutDetailsButton"
				details.text = "Details"
				details.tooltip_text = "Vollständige Einsatz-, Transport- und Befehlsmeldungen sowie Evakuieren anzeigen"
				details.pressed.connect(Callable(controller, "_open_native_team_details"))
				panel.add_child(details)
				THEME.style_command_button(details)
				details.add_theme_font_size_override("font_size", font_size - 1)
			_place(details, Rect2(rect.position + Vector2(rect.size.x - 86, 4), Vector2(76, 24)))
	_hide_raw_readouts(controller)


static func _hide_raw_readouts(controller: Node) -> void:
	var strategic := controller.get_node_or_null(STRATEGIC) as Control
	if strategic != null:
		# The compact Cutlass card owns the visible transport projection. Keep
		# the old source tree intact for the explicit diagnostic detail view.
		strategic.visible = false
	# Direct known labels only: owners keep writing their full source strings.
	for path in [IDENTITY_SOURCES + "MissionIdentityHeaderLabel", IDENTITY_SOURCES + "MissionIdentityBodyLabel", STRATEGIC_SOURCES + "StrategicHeaderLabel", STRATEGIC_SOURCES + "StrategicStatusLabel", STRATEGIC_SOURCES + "MissionTeamChipLabel"]:
		var label := controller.get_node_or_null(path) as Label
		if label != null and label.visible:
			label.visible = false
		if label != null:
			label.set_meta("native_a5_source_readout_hidden", true)


static func _layout_selected_team_controls(controller: Node, team: PanelContainer, rect: Rect2, metrics: Dictionary) -> void:
	var font_size: int = int(metrics.body_font_size)
	var params := Rect2(metrics.team_parameters)
	var inset: float = float(metrics.action_inset)
	var identity := _ensure_label(team, "A5TeamIdentity", font_size + 2)
	THEME.style_section_heading(identity, font_size + 2)
	identity.max_lines_visible = 1
	identity.add_theme_color_override("font_color", THEME.COLOR_BORDER_SELECTED)
	_place(identity, Rect2(rect.position + Vector2(10, 8), Vector2(rect.size.x - 20 - 4 * (ICON_BUTTON + 4), 26)))
	var summary := _ensure_label(team, "A5TeamSummary", font_size - 1)
	summary.max_lines_visible = 1
	_place(summary, Rect2(params.position + Vector2(8, inset), Vector2(336, 24)))
	# Teil 2: zwei gleich gebaute Zeilen „Haltung“ und „Feuer“ mit Kopfwort links und Knopfreihe rechts.
	var stance_heading := _ensure_label(team, "A5StanceHeading", PARAM_FONT)
	stance_heading.text = "Haltung"
	stance_heading.max_lines_visible = 1
	stance_heading.clip_text = true
	stance_heading.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_place(stance_heading, Rect2(params.position + Vector2(8, inset + float(PARAM_ROW_Y[0])), Vector2(PARAM_LABEL_WIDTH, PARAM_ROW_HEIGHT)))
	stance_heading.z_index = 12
	var fire_heading := _ensure_label(team, "A5FireRuleHeading", PARAM_FONT)
	fire_heading.text = "Feuer"
	fire_heading.max_lines_visible = 1
	fire_heading.clip_text = true
	fire_heading.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var take := controller.get_node_or_null(GRID + "/TakeButton")
	fire_heading.visible = take == null or not bool(take.get_meta("a5_station_hidden", false))
	_place(fire_heading, Rect2(params.position + Vector2(8, inset + float(PARAM_ROW_Y[1])), Vector2(PARAM_LABEL_WIDTH, PARAM_ROW_HEIGHT)))
	fire_heading.z_index = 12
	# Die frühere Auswahlliste bleibt als unsichtbarer Kompatibilitätsknoten (gleicher Callback-Weg), die Knopfreihe ersetzt sie.
	var selector := team.get_node("A5FireRuleSelector") as OptionButton
	selector.visible = false
	# O10 Runde 2: Kopfzeile von rechts als Zeichen-Knöpfe 28 x 24 mit Tooltip statt gequetschter Wörter:
	# „Alle Trupps" (squad) | Details (details) | Funk (funk; Darstellung über MissionShellHud.style_funk_switch)
	# | Paket F: Kamera zum Trupp (ziel).
	var camera_focus := team.get_node_or_null(CAMERA_FOCUS_BUTTON) as Button
	if camera_focus != null:
		_style_icon_button(camera_focus, "ziel")
		UiKitHud.dress_button(camera_focus, "button")
		_place(camera_focus, Rect2(rect.position + Vector2(rect.size.x - 8 - 4 * ICON_BUTTON - 12, 8), Vector2(ICON_BUTTON, 24)))
	var details := team.get_node("A5DetailsButton") as Button
	_style_icon_button(details, "details")
	UiKitHud.dress_button(details, "button")
	_place(details, Rect2(rect.position + Vector2(rect.size.x - 8 - 2 * ICON_BUTTON - 4, 8), Vector2(ICON_BUTTON, 24)))
	var funk_switch := team.get_node_or_null(FUNK_UI.SWITCH_NAME) as Button
	if funk_switch != null:
		SHELL_HUD.style_funk_switch(funk_switch)
		UiKitHud.dress_button(funk_switch, "button")
		_place(funk_switch, Rect2(rect.position + Vector2(rect.size.x - 8 - 3 * ICON_BUTTON - 8, 8), Vector2(ICON_BUTTON, 24)))
	var all := controller.get_node_or_null(BASE + "FireteamPanel/FireteamMargin/FireteamVBox/FireteamHeaderRow/AllFireteamsButton") as Button
	if all != null:
		_style_icon_button(all, "squad")
		all.tooltip_text = "Alle Trupps auswählen"
	var portraits:=team.get_node("A5TeamPortraits") as HBoxContainer
	_place(portraits,Rect2(rect.position+Vector2(10,36),Vector2(rect.size.x-20,metrics.portrait_height)))
	var board:=team.get_node("A5TeamBoard") as Button
	board.add_theme_font_size_override("font_size",font_size)
	UiKitHud.dress_button(board, "button")
	_place(board,Rect2(params.position+Vector2(360,inset+30),Vector2(104,28)))
	var status:=team.get_node("A5BoardStatus") as Label
	# Runde 2: Schrift 14 statt 13 – höchstens zwei Zeilen, damit der Text im Feld bleibt (ganzer Satz im Tooltip).
	# Runde 3: zweizeilig ohne Abschneiden (Feld 40 hoch für zwei Zeilen in 14 px).
	status.max_lines_visible = 2
	status.clip_text = false
	status.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	status.tooltip_text = status.text
	_place(status,Rect2(params.position+Vector2(360,inset+62),Vector2(160,42)))
	team.mouse_filter = Control.MOUSE_FILTER_STOP
	THEME.style_card(team, true)
	_style_team_card(team)
	team.set_meta("native_a5_parameter_group_left", true)
	team.set_meta("native_a5_parameter_group_band", true)


static func _refresh_navigation(controller: Node, metrics: Dictionary) -> void:
	var panel := controller.get_node_or_null("../TacticalUI/TopNavPanel") as Control
	if panel == null:
		return
	var route: String = String(controller.call("_get_mission_drop_payload_source_for_craft")) if controller.has_method("_get_mission_drop_payload_source_for_craft") else ""
	var font_size: int = int(metrics.body_font_size)
	var row := panel.get_node_or_null("NavMargin/NavRow") as HBoxContainer
	if row == null:
		return
	for name in ["HomebaseNavButton", "FOBNavButton", "MissionNavButton"]:
		var button := row.get_node_or_null(NodePath(name)) as Button
		if button == null:
			continue
		if name == "FOBNavButton":
			button.visible = route != "homebase_direct"
			button.set_meta("native_a5_route_presentation_only", true)
		button.add_theme_font_size_override("font_size", font_size)
		button.custom_minimum_size = Vector2(100 if font_size < 18 else 128, 36 if font_size < 18 else 44)
	var timer := row.get_node_or_null("MissionTimerLabel") as Label
	if timer != null:
		timer.add_theme_font_size_override("font_size", font_size)
		timer.custom_minimum_size.x = 62 if font_size < 18 else 80
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.clip_contents = false


static func _style_protocol(controller: Node, metrics: Dictionary) -> void:
	var panel := controller.get_node_or_null("../TacticalUI/TacticalEventLogPanel") as Control
	if panel == null:
		return
	# O10 Runde 2: Protokollschrift nie unter FONT_14 (auch in der kleinen Vertragsstufe).
	var font_size: int = maxi(UiTokens.FONT_14 + 1, int(metrics.body_font_size))
	for name in ["EventLogHeaderLabel", "EventLogCountLabel", "EventLogSelectedFilterButton"]:
		var control := panel.get_node_or_null("EventLogMargin/EventLogVBox/EventLogHeader/" + name) as Control
		if control != null and control.get_theme_font_size("font_size") != font_size - 1:
			control.add_theme_font_size_override("font_size", font_size - 1)
	var entries := panel.get_node_or_null("EventLogMargin/EventLogVBox/EventLogScroll/EventLogEntries")
	if entries == null:
		return
	for row in entries.get_children():
		for name in ["EventTextLabel", "TimeLabel"]:
			var label := row.get_node_or_null(NodePath(name)) as Label
			if label != null:
				if label.get_theme_font_size("font_size") != font_size - 1:
					label.add_theme_font_size_override("font_size", font_size - 1)
				if name == "TimeLabel":
					label.custom_minimum_size.x = 56 if font_size >= 16 else 46


static func _ensure_team_controls(controller: Node, team: PanelContainer, layer: CanvasLayer) -> void:
	if team.get_node_or_null("A5TeamPortraits") == null:
		var portraits:=HBoxContainer.new();portraits.name="A5TeamPortraits";portraits.add_theme_constant_override("separation",4);team.add_child(portraits)
		var board:=Button.new();board.name="A5TeamBoard";board.text="Aufsitzen";board.pressed.connect(Callable(controller,"request_selected_team_boarding"));team.add_child(board);THEME.style_command_button(board)
		var status:=Label.new();status.name="A5BoardStatus";status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;status.add_theme_font_size_override("font_size",UiTokens.FONT_14);team.add_child(status)
	if team.get_node_or_null("A5FireRuleSelector") == null:
		var selector := OptionButton.new()
		selector.name = "A5FireRuleSelector"
		selector.fit_to_longest_item = false
		selector.clip_text = true
		selector.focus_mode = Control.FOCUS_ALL
		selector.theme = THEME.get_theme()
		for index in range(FIRE_CODES.size()):
			selector.add_item(FIRE_NAMES[index], index)
			selector.set_item_metadata(index, FIRE_CODES[index])
		selector.item_selected.connect(Callable(controller, "_on_native_fire_rule_selected"))
		selector.set_meta("ui_sets_gameplay_truth", false)
		team.add_child(selector)
		THEME.style_command_button(selector)
		selector.add_theme_font_size_override("font_size", 14)
	if team.get_node_or_null(FUNK_UI.SWITCH_NAME) == null:
		var funk_button: Button = FUNK_UI.build_switch()
		funk_button.pressed.connect(Callable(controller, "_on_funk_band_switch_pressed"))
		team.add_child(funk_button)
	if team.get_node_or_null("A5DetailsButton") == null:
		var button := Button.new()
		button.name = "A5DetailsButton"
		button.text = "Details"
		button.tooltip_text = "Teamzustand, Befehlsdetails, Evakuieren und Tastenkürzel anzeigen"
		button.pressed.connect(Callable(controller, "_open_native_team_details"))
		team.add_child(button)
		THEME.style_command_button(button)
		button.add_theme_font_size_override("font_size", 12)
	if team.get_node_or_null(CAMERA_FOCUS_BUTTON) == null and controller.has_method("_on_camera_focus_fireteam_pressed"):
		var camera_button := build_camera_focus_button(CAMERA_FOCUS_TOOLTIP)
		camera_button.pressed.connect(Callable(controller, "_on_camera_focus_fireteam_pressed"))
		team.add_child(camera_button)
	if layer.get_node_or_null("A5TeamDetailsPopup") == null:
		var popup := PopupPanel.new()
		popup.name = "A5TeamDetailsPopup"
		popup.theme = THEME.get_theme()
		popup.min_size = Vector2i(360, 240)
		popup.exclusive = true
		popup.set_meta("ui_sets_gameplay_truth", false)
		layer.add_child(popup)
		var margin := MarginContainer.new()
		margin.name = "Margin"
		for side in ["left", "top", "right", "bottom"]:
			margin.add_theme_constant_override("margin_" + side, 12)
		popup.add_child(margin)
		margin.set_anchors_preset(Control.PRESET_FULL_RECT)
		var box := VBoxContainer.new()
		box.name = "Box"
		box.add_theme_constant_override("separation", 10)
		margin.add_child(box)
		var header := HBoxContainer.new()
		box.add_child(header)
		var heading := Label.new()
		heading.text = "Einsatz-, Team- und Befehlsdetails"
		heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		header.add_child(heading)
		var close := Button.new()
		close.name = "Close"
		close.text = "Schließen"
		close.pressed.connect(Callable(popup, "hide"))
		header.add_child(close)
		var scroll := ScrollContainer.new()
		scroll.name = "Scroll"
		scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		box.add_child(scroll)
		var text := Label.new()
		text.name = "Text"
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		text.mouse_filter = Control.MOUSE_FILTER_IGNORE
		THEME.style_label(text, false, 14)
		scroll.add_child(text)
		var evacuation := Button.new()
		evacuation.name = "A5EvacuationButton"
		evacuation.text = "Evakuieren · Einsatz abbrechen"
		evacuation.disabled = true
		evacuation.custom_minimum_size.y = 32
		evacuation.set_meta("ui_sets_gameplay_truth", false)
		evacuation.pressed.connect(_request_existing_evacuation.bind(controller))
		box.add_child(evacuation)
		THEME.style_command_button(evacuation)


static func _refresh_fire_rule_selector(controller: Node, state: Dictionary) -> void:
	var selector := controller.get_node_or_null(BASE + "FireteamPanel/A5FireRuleSelector") as OptionButton
	if selector == null:
		return
	if selector.visible:
		selector.visible = false
	var menu := selector.get_popup()
	var any_enabled := false
	for index in range(RULES.size()):
		var original := controller.get_node_or_null(GRID + "/" + RULES[index]) as Button
		var disabled := original == null or original.disabled
		if selector.is_item_disabled(index) != disabled:
			selector.set_item_disabled(index, disabled)
		any_enabled = any_enabled or not disabled
		if original != null and menu.get_item_tooltip(index) != original.tooltip_text:
			menu.set_item_tooltip(index, original.tooltip_text)
	selector.disabled = not bool(state.get("fire_rule_enabled", false)) or not any_enabled
	var consensus := String(state.get("fire_rule", ""))
	var index := FIRE_CODES.find(consensus)
	if selector.selected != index:
		selector.select(index)
	if index < 0:
		var placeholder := "Gemischte Feuerregeln" if consensus == "mixed" else "Trupp auswählen"
		if selector.text != placeholder:
			selector.text = placeholder
	else:
		selector.set_meta("help_id", "mission.rule.fire_rule_" + consensus)
	selector.tooltip_text = (menu.get_item_tooltip(index) + "\nAktive Feuerregel der gewählten Trupps.") if index >= 0 else "Feuerregel\n%s: Wähle eine gemeinsame Regel für die gewählten Trupps." % selector.text
	var heading := controller.get_node_or_null(BASE + "FireteamPanel/A5FireRuleHeading") as Label
	if heading != null:
		var feedback := String(state.get("feedback", ""))
		var status := "Feuer"
		if feedback.begins_with("FIRE "):
			if feedback.contains(" REQUEST"):
				status = "Angefragt"
			elif feedback.contains("REJECT"):
				status = "Abgelehnt"
			elif feedback.contains("TIMEOUT"):
				status = "Zeitablauf"
		_set_text(heading, status)
		heading.tooltip_text = "Feuerregel · Änderung angefragt" if status == "Angefragt" else feedback


static func _refresh_details_text(controller: Node) -> void:
	var popup := controller.get_node_or_null("../TacticalUI/A5TeamDetailsPopup") as PopupPanel
	if popup == null or not popup.visible:
		return
	_refresh_evacuation_action(controller, popup)
	var parts: PackedStringArray = []
	for path in [IDENTITY_SOURCES + "MissionIdentityHeaderLabel", IDENTITY_SOURCES + "MissionIdentityBodyLabel", STRATEGIC_SOURCES + "StrategicHeaderLabel", STRATEGIC_SOURCES + "MissionTeamChipLabel", STRATEGIC_SOURCES + "StrategicStatusLabel", BASE + "FireteamPanel/FireteamMargin/FireteamVBox/FireteamHeaderRow/FireteamStatusLabel", INFO + "/CommandFeedbackLabel", INFO + "/HotkeyLegendLabel"]:
		var source := controller.get_node_or_null(path) as Label
		if source != null and not source.text.strip_edges().is_empty():
			parts.append(source.text)
			# The legacy 1280 presenter caps only its visible copy. Preserve its
			# complete source and the detailed tooltips as well as that copy.
			var full := String(source.get_meta("mission_control_1280_full_status_text", ""))
			if not full.is_empty() and full != source.text:
				parts.append(full)
			if not source.tooltip_text.is_empty() and source.tooltip_text != source.text and source.tooltip_text != full:
				parts.append(source.tooltip_text)
	_set_text(popup.get_node("Margin/Box/Scroll/Text") as Label, "\n\n".join(parts))


static func _refresh_evacuation_action(controller: Node, popup: PopupPanel) -> void:
	# The ordinary craft-controls cache does not track moving ground teams.
	# Ask the existing UI owner to refresh its gate while details are visible;
	# eligibility and the eventual result remain in their original owners.
	controller.call("_refresh_mission_evacuation_button")
	var source := controller.get_node_or_null(EVACUATION_SOURCE) as Button
	var action := popup.get_node("Margin/Box/A5EvacuationButton") as Button
	action.disabled = source == null or source.disabled or not source.visible
	action.tooltip_text = source.tooltip_text if source != null else "Evakuierung für diesen Einsatz nicht verfügbar."


static func _request_existing_evacuation(controller: Node) -> void:
	var popup := controller.get_node_or_null("../TacticalUI/A5TeamDetailsPopup") as PopupPanel
	if popup == null or not popup.visible:
		return
	_refresh_evacuation_action(controller, popup)
	var action := popup.get_node("Margin/Box/A5EvacuationButton") as Button
	if not action.is_visible_in_tree() or action.disabled:
		return
	var source := controller.get_node_or_null(EVACUATION_SOURCE) as Button
	if source != null:
		source.pressed.emit()


static func _ensure_target_panel(layer: CanvasLayer) -> PanelContainer:
	var panel := layer.get_node_or_null("A5TargetOrderPanel") as PanelContainer
	if panel != null:
		return panel
	panel = PanelContainer.new()
	panel.name = "A5TargetOrderPanel"
	panel.theme = THEME.get_theme()
	_style_dock_module(panel, true)
	panel.set_meta("ui_sets_gameplay_truth", false)
	layer.add_child(panel)
	var contents := VBoxContainer.new()
	contents.name = "Contents"
	contents.add_theme_constant_override("separation", 6)
	panel.add_child(contents)
	var heading := _ensure_label(contents, "Heading", 16)
	THEME.style_section_heading(heading, 16)
	heading.text = "ZIEL / AUFTRAG"
	_ensure_label(contents, "Target", 14)
	_ensure_label(contents, "Order", 13).max_lines_visible = 2
	_ensure_label(contents, "Feedback", 12).max_lines_visible = 2
	return panel


static func _layout_target_labels(panel: PanelContainer, rect: Rect2) -> void:
	var contents := panel.get_node("Contents") as Control
	contents.clip_contents = false
	contents.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var body_font: int = 18 if rect.size.y >= 185 else (16 if rect.size.y >= 150 else 14)
	var slots := {"Heading": Rect2(12, 6, rect.size.x - 24, rect.size.y * 0.19), "Target": Rect2(12, rect.size.y * 0.23, rect.size.x - 24, rect.size.y * 0.20), "Order": Rect2(12, rect.size.y * 0.46, rect.size.x - 24, rect.size.y * 0.22), "Feedback": Rect2(12, rect.size.y * 0.72, rect.size.x - 24, rect.size.y * 0.23)}
	for name in slots:
		var label := contents.get_node(NodePath(name)) as Label
		var slot: Rect2 = slots[name]
		_place(label, Rect2(rect.position + slot.position, slot.size))
		label.max_lines_visible = 1 if name in ["Heading", "Feedback"] else 2
		THEME.style_label(label, false, body_font + (2 if name == "Heading" else 0))
		label.clip_text = true


static func _style_dock_module(panel: PanelContainer, divider: bool) -> void:
	# One continuous instrument surface; separators group the existing modules
	# without drawing three unrelated rounded dialog frames over the band.
	var key := "native_r4_dock_divider" if divider else "native_r4_dock_clear"
	if not panel.has_meta(key):
		var style: StyleBoxFlat = THEME.build_flat_stylebox(Color.TRANSPARENT, THEME.COLOR_BORDER, 0, 0, Vector4.ZERO).duplicate()
		style.border_width_left = 1 if divider else 0
		panel.set_meta(key, style)
	panel.add_theme_stylebox_override("panel", panel.get_meta(key))


static func _ensure_readout_icon(panel: Control, icon_id: String) -> TextureRect:
	var icon := panel.get_node_or_null("A5ReadoutIcon") as TextureRect
	if icon == null:
		icon = TextureRect.new()
		icon.name = "A5ReadoutIcon"
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture = TARGET_ICON if icon_id == "target" else ICONS.get_icon(icon_id)
		icon.modulate = THEME.COLOR_ACCENT if icon_id == "target" else Color.WHITE
		icon.set_meta("native_r4_decorative_readout_icon", true)
		panel.add_child(icon)
	return icon


static func _layout_team_readouts(controller: Node, _rect: Rect2) -> void:
	var members := controller.get_node_or_null(BASE + "FireteamPanel/FireteamMargin/FireteamVBox/FireteamBodyRow/FireteamCardsScroll") as Control
	if members != null:
		members.visible = false
	# The source nodes remain owned and updated by their existing presenters.
	# Their complete text is available in the explicit details popup.
	for path in [BASE + "FireteamPanel/FireteamMargin/FireteamVBox/FireteamHeaderRow/FireteamStatusLabel", INFO + "/CommandFeedbackLabel", INFO + "/HotkeyLegendLabel"]:
		var label := controller.get_node_or_null(NodePath(path)) as Label
		if label == null:
			continue
		label.visible = false
		label.set_meta("native_a5_source_readout_hidden", true)
		if not label.has_meta("native_a5_layout"):
			label.set_meta("native_a5_layout", true)


static func _ensure_label(parent: Node, name: String, font_size: int) -> Label:
	var label := parent.get_node_or_null(NodePath(name)) as Label
	if label == null:
		label = Label.new()
		label.name = name
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		parent.add_child(label)
	THEME.style_label(label, false, font_size)
	return label


static func _place(control: Control, rect: Rect2) -> void:
	if control == null:
		return
	var setup_required := not control.is_set_as_top_level()
	var rect_changed := not control.position.is_equal_approx(rect.position) or not control.size.is_equal_approx(rect.size)
	if setup_required:
		control.set_as_top_level(true)
		control.set_anchors_preset(Control.PRESET_TOP_LEFT)
		control.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		control.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	if control.custom_minimum_size != rect.size:
		control.custom_minimum_size = rect.size
	if rect_changed or setup_required:
		control.position = rect.position
		control.size = rect.size
		control.set_deferred("position", rect.position)
		control.set_deferred("size", rect.size)
		var layer := control.get_canvas_layer_node()
		if layer != null:
			layer.set_meta("native_a5_rect_write_count", int(layer.get_meta("native_a5_rect_write_count", 0)) + 2)
	# These are the original nodes under earlier container siblings. Raising only
	# their native drawing layer prevents later panel backgrounds covering them.
	if control.z_index != 5:
		control.z_index = 5
	if not control.has_meta("native_a5_layout"):
		control.set_meta("native_a5_layout", true)


static func _context_tool_rect(layout: Dictionary, index: int) -> Rect2:
	# Context editing has a real slot after the team parameters, so pending,
	# rejected and timed-out command feedback stays visible in the target block.
	var team: Rect2i = layout.selected_fireteam
	return Rect2(team.end.x + 8, team.position.y + 8 + index * 36, 176, 28)


static func _place_context_tool(controller: Node, name: String, rect: Rect2, interaction: bool) -> void:
	var button := controller.get_node_or_null(GRID + "/" + name) as Button
	if button == null:
		return
	# O10 Runde 2: Auch der Bedien-Knopf (z. B. „COMPUTER") zeigt sich nur, wenn er gerade benutzbar ist; gesperrt war er ein
	# leerer grauer Balken. Der Weg bleibt der Marker-Linksklick auf der Karte; der Knopf behält Befehl und Sperrgrund.
	button.visible = (not String(button.get_meta("mission_interaction_type", "")).is_empty() and not button.disabled) if interaction else not button.disabled
	if not button.visible:
		return
	if _button_style_dirty(button, false, UiTokens.FONT_14):
		THEME.style_command_button(button)
		button.self_modulate = Color.WHITE
		button.add_theme_font_size_override("font_size", UiTokens.FONT_14)
		_remember_button_style(button, false)
	_place(button, rect)


static func _set_text(label: Label, text: String) -> void:
	if label.text != text:
		label.text = text


# ------------------------------------------------------------------ O5d / O10: Kacheln im Rahmenstil, Tastenkappen

## Kachel wie im Band der Basis (UiShellBand): Grund SURFACE_1, Rand LINE; gewählt SURFACE_3 mit Rand AMBER;
## „Plan ausführen" ist der eine amberfarbene Hauptknopf des Bildschirms (Schrift INK).
static func _style_tile(button: Button, selected: bool, primary: bool, font_size: int) -> void:
	# „Plan ausführen" trägt Zeichen und zwei Zeilen: schmalerer Innenrand wie bisher (2/3), damit alles im Quadrat bleibt.
	var margin := Vector4(2, 3, 2, 3) if primary else Vector4(4, 4, 4, 4)
	STYLE.style_button(button, UiTokens.SURFACE_1, UiTokens.LINE, margin)
	var text_color: Color = UiTokens.TEXT
	if primary:
		button.add_theme_stylebox_override("normal", STYLE.box(UiTokens.AMBER, UiTokens.AMBER, 1, margin))
		button.add_theme_stylebox_override("hover", STYLE.box(UiTokens.AMBER, UiTokens.TEXT, 1, margin))
		text_color = UiTokens.INK
	elif selected:
		button.add_theme_stylebox_override("normal", STYLE.box(UiTokens.SURFACE_3, UiTokens.AMBER, 1, margin))
		button.add_theme_stylebox_override("hover", STYLE.box(UiTokens.SURFACE_3, UiTokens.AMBER, 1, margin))
	button.add_theme_stylebox_override("disabled", STYLE.box(UiTokens.SURFACE_1, UiTokens.SURFACE_2, 1, margin))
	for color_name in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color", "icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_hover_pressed_color", "icon_focus_color"]:
		button.add_theme_color_override(color_name, text_color)
	button.add_theme_color_override("font_disabled_color", UiTokens.TEXT_DISABLED)
	button.add_theme_color_override("icon_disabled_color", UiTokens.TEXT_DISABLED)
	if primary:
		# Runde 4: „Ausführen" ohne Plan = normaler Knopf (SURFACE_1, Rand LINE) mit Text TEXT_MUTED, nicht fast unsichtbar.
		button.add_theme_stylebox_override("disabled", STYLE.box(UiTokens.SURFACE_1, UiTokens.LINE, 1, margin))
		button.add_theme_color_override("font_disabled_color", UiTokens.TEXT_MUTED)
		button.add_theme_color_override("icon_disabled_color", UiTokens.TEXT_MUTED)
	button.add_theme_font_override("font", UiTokens.font_heading(UiTokens.WEIGHT_SEMIBOLD))
	button.add_theme_font_size_override("font_size", font_size)
	# UI-Baukasten Panzerplatte: Metall-/Ockerplatten mit denselben Innenabstaenden.
	UiKitHud.restyle_button(button, "primary" if primary else ("selected" if selected else "button"))


## Text der ersten Taste einer Eingabe-Aktion (InputMap), z. B. „1", „G", „Entf"; leer ohne Taste.
## Tastenbelegung 06.12.2026: Name kommt aus dem Katalog (eine Quelle für Tabelle, Kappen und Tooltips).
static func key_text(action: String) -> String:
	if action.is_empty() or not InputMap.has_action(StringName(action)):
		return ""
	var text: String = INPUT_BINDINGS.key_text(action, true)
	return "Leer" if text == "Leertaste" else String(KEY_WORDS.get(text, text))


## Kleine Kappe an der Kachel (FONT_14, Rand LINE), nur für Kacheln mit Taste. Fängt keine Klicks.
static func _ensure_key_cap(button: Button) -> void:
	var name := String(button.name)
	var cap := button.get_node_or_null("A5KeyCap") as Label
	var text: String = key_text(String(KEY_ACTIONS.get(name, "")))
	if text.is_empty():
		if cap != null:
			cap.visible = false
		return
	if cap == null:
		cap = STYLE.label(text, UiTokens.FONT_16, UiTokens.TEXT, true)
		cap.name = "A5KeyCap"
		cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cap.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		cap.add_theme_stylebox_override("normal", STYLE.box(UiTokens.INK, UiTokens.LINE, 1, Vector4(3, 0, 3, 0), UiTokens.RADIUS_CHIP))
		cap.set_meta("ui_sets_gameplay_truth", false)
		button.add_child(cap)
	if cap.text != text:
		cap.text = text
	if not cap.visible:
		cap.visible = true
	var minimum := cap.get_combined_minimum_size()
	var cap_size := Vector2(maxf(KEY_CAP_MIN.x, minimum.x), maxf(KEY_CAP_MIN.y, minimum.y))
	var edge := float(button.get_meta("native_a5_action_edge", 52))
	# Runde 2: Kappe IN der Kachel, oben rechts in der Zeile des (links stehenden) Zeichens – nicht über dem Zeichen, nicht über
	# dem Wort. Unten neben dem Wort war kein Platz: „Bewegen"/„Löschen" füllen in 14 px die Kachelbreite.
	var place := Vector2(edge - cap_size.x - 3.0, 3.0)
	if cap.position != place or cap.size != cap_size:
		cap.position = place
		cap.size = cap_size


## Zeichen der Kachel als eigenes Bild links oben (O10 Runde 2): so ist rechts daneben Platz für die Tastenkappe.
## Das Knopf-Zeichen bleibt gesetzt (Befehlsknopf unverändert), wird aber durchsichtig gezeichnet.
## Teil 3: gerendertes Icon (rendered) mittig unter der Tastenkappe, eigene Farben (modulate weiss, gesperrt TEXT_DISABLED).
static func _ensure_tile_icon(button: Button, icon_width: int, rendered: bool = false) -> void:
	var image := button.get_node_or_null("A5TileIcon") as TextureRect
	if image == null:
		image = TextureRect.new()
		image.name = "A5TileIcon"
		image.mouse_filter = Control.MOUSE_FILTER_IGNORE
		image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		button.add_child(image)
	if image.texture != button.icon:
		image.texture = button.icon
	var place := Rect2(4, 4, icon_width, icon_width)
	if rendered:
		# Unter der Tastenkappe (oben rechts, rund 23 px hoch) bleibt ein Feld bis zum unteren Rand; das Icon steht darin mittig.
		var edge := float(button.get_meta("native_a5_action_edge", 52))
		var top := RENDER_ICON_BOTTOM
		var cap := button.get_node_or_null("A5KeyCap") as Control
		if cap != null and cap.visible:
			top = cap.position.y + cap.size.y + 2.0
		var side := minf(float(icon_width), edge - top - RENDER_ICON_BOTTOM)
		place = Rect2(roundf((edge - side) * 0.5), roundf(top + (edge - RENDER_ICON_BOTTOM - top - side) * 0.5), side, side)
	if image.position != place.position or image.size != place.size:
		image.position = place.position
		image.size = place.size
	image.set_meta("a5_rendered_icon", rendered)
	var color: Color = COMMAND_ICONS.tint(button.disabled) if rendered else (UiTokens.TEXT_DISABLED if button.disabled else UiTokens.TEXT)
	if image.modulate != color:
		image.modulate = color
	var clear := Color(UiTokens.INK, 0.0)
	if button.get_theme_color("icon_normal_color") != clear:
		for color_name in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_hover_pressed_color", "icon_focus_color", "icon_disabled_color"]:
			button.add_theme_color_override(color_name, clear)


## Zeichen-Knopf (Truppkarten-Kopfzeile): Strichzeichen 16 px, Wort nur als Tooltip.
## Paket F: der eine kleine „Kamera zu Einheit“-Knopf (Zeichen „ziel“, 28 x 24) für Truppkarten und Schiffskarte.
## Nur Darstellung; den Klick verbindet der Aufrufer mit dem Controller (focus_camera_on_unit).
static func build_camera_focus_button(tooltip: String) -> Button:
	var button := Button.new()
	button.name = CAMERA_FOCUS_BUTTON
	button.tooltip_text = tooltip
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_filter = Control.MOUSE_FILTER_STOP
	_style_icon_button(button, "ziel")
	button.custom_minimum_size = Vector2(ICON_BUTTON, 24)
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return button


static func _style_icon_button(button: Button, icon_id: String) -> void:
	if button == null or String(button.get_meta("o10_icon_button", "")) == icon_id:
		return
	button.set_meta("o10_icon_button", icon_id)
	if button.tooltip_text.strip_edges().is_empty():
		button.tooltip_text = button.text
	button.text = ""
	STYLE.style_button(button, UiTokens.SURFACE_1, UiTokens.LINE, Vector4.ZERO)
	button.icon = SHELL_ICONS.get_icon(icon_id)
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.expand_icon = false
	button.add_theme_constant_override("icon_max_width", 16)
	for color_name in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_hover_pressed_color", "icon_focus_color"]:
		button.add_theme_color_override(color_name, UiTokens.TEXT)


## Planmodus-Schalter des Controllers (CheckButton in „Plan ausführen"): gleiche Funktion, Darstellung als Strichzeichen
## (schalter_an / schalter_aus) statt des alten Schalter-Bildes.
static func _style_plan_mode_switch(go: Button) -> void:
	var switch := go.get_node_or_null("PlanModeSwitch") as CheckButton
	if switch == null:
		return
	# Runde 5: Der Planmodus-Schalter ist ein eigener kleiner Knopf „Plan" im freien Platz UNTER „Ausführen" (zweite Reihe,
	# fünfte Spalte); die Ausführen-Kachel zeigt nur ihr eigenes Zeichen. Funktion und Signal bleiben beim Controller.
	var edge := float(go.get_meta("native_a5_action_edge", 52))
	var place := Rect2(Vector2(0.0, edge + 8.0 + (edge - 32.0) * 0.5), Vector2(edge, 32.0))
	if switch.scale != Vector2.ONE:
		switch.scale = Vector2.ONE
	if switch.position != place.position or switch.size != place.size:
		switch.set_anchors_preset(Control.PRESET_TOP_LEFT)
		switch.custom_minimum_size = place.size
		switch.position = place.position
		switch.size = place.size
	if switch.self_modulate != Color.WHITE:
		switch.self_modulate = Color.WHITE
	if bool(switch.get_meta("o10_switch_styled", false)):
		UiKitHud.dress_button(switch, "toggle")
		return
	switch.text = "Plan"
	STYLE.style_button(switch, UiTokens.SURFACE_1, UiTokens.LINE, Vector4(UiTokens.SPACE_8, 0, UiTokens.SPACE_4, 0))
	switch.add_theme_font_size_override("font_size", UiTokens.FONT_16)
	switch.add_theme_constant_override("h_separation", UiTokens.SPACE_4)
	switch.set_meta("o10_switch_styled", true)
	var on: Texture2D = SHELL_ICONS.get_icon("schalter_an")
	var off: Texture2D = SHELL_ICONS.get_icon("schalter_aus")
	if on == null or off == null:
		return
	for state in ["checked", "checked_mirrored", "checked_disabled", "checked_disabled_mirrored"]:
		switch.add_theme_icon_override(state, on)
	for state in ["unchecked", "unchecked_mirrored", "unchecked_disabled", "unchecked_disabled_mirrored"]:
		switch.add_theme_icon_override(state, off)
	UiKitHud.dress_button(switch, "toggle")


## Gewählter Trupp (O5d): Karte im Rahmenstil (Tafel SURFACE_1, Rand LINE). Die amberfarbenen Eckwinkel setzt der
## MissionShellHud nur, solange wirklich ein Trupp gewählt ist.
static func _style_team_card(team: PanelContainer) -> void:
	if not team.has_meta("o5d_card_style"):
		team.set_meta("o5d_card_style", STYLE.tile_box(UiTokens.SURFACE_1, UiTokens.LINE, 1, Vector4(8, 8, 8, 8)))
	team.add_theme_stylebox_override("panel", UiKitHud.card_box(team.get_meta("o5d_card_style"), true))

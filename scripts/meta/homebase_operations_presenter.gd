extends Control
## One-built view over HomebaseTestScreen. Only focus, controls and render caches.

const DISPLAY = preload("res://scripts/mission/campaign_display_catalog.gd")
const PORTRAITS: GDScript = preload("res://scripts/meta/portrait_identity_catalog.gd")
const BASE_SCENE: PackedScene = preload("res://scenes/meta/explorable_homebase.tscn")
const THEME: GDScript = preload("res://scripts/ui/tactical_ui_theme.gd")
const DRAG_SURFACE: GDScript = preload("res://scripts/meta/operations_drag_surface.gd")
const BADGES: GDScript = preload("res://scripts/meta/npc_rank_badge_resolver.gd")
const NAV_ICONS: GDScript = preload("res://scripts/ui/homebase_navigation_icons.gd")
const CREDIT_TEXT: GDScript = preload("res://scripts/core/credit_text.gd")
const SERVICE_TOOLTIP := "Tanken · Reparieren · Aufmunitionieren"
const INK := UiTokens.INK
const PANEL := UiTokens.SURFACE_2
const CREAM := UiTokens.TEXT
const MUTED := UiTokens.TEXT_MUTED
const CYAN := UiTokens.TEAL
const GOLD := UiTokens.AMBER
const REFRESH_SECONDS: float = 0.25
const HEADER_REFRESH_SECONDS: float = 0.5
const EQUIPMENT_LABELS: Dictionary = {"suit": "Anzug", "light": "Leicht", "medium": "Mittel", "heavy": "Schwer", "rifle": "Sturmgewehr", "smg": "Maschinenpistole", "sniper": "Scharfschützengewehr", "rail_gun": "Railgun", "rocket_launcher": "Raketenwerfer", "medictool": "Sanitätsgerät", "pistol": "Pistole", "none": "Keine"}
const SHIP_BACKDROP_SCRIPT: GDScript = preload("res://scripts/meta/ship_context_backdrop.gd")
# PC density, user decision 14.11.2026: mouse and keyboard sizes at 1920x1080.
# Floors: no click target below 28 px, no body text below 14 px.
const DENSITY: Dictionary = {
	"button_height": 30, "button_primary_height": 34, "button_font": 15, "button_padding_y": 4,
	"input_height": 30, "option_height": 30, "option_font": 15,
	"nav_width": 166, "nav_button_height": 36, "nav_base_height": 45, "nav_icon": 24, "nav_font": 15,
	"nav_collapsed_width": 52, "nav_collapsed_button": 44,
	"nav_toggle_size": Vector2(32, 36), "nav_sub_height": 32, "nav_sub_font": 15, "nav_sub_width": 142, "nav_sub_icon": 22,
	"card_min_height": 64, "card_empty_min_height": 48, "card_padding_y": 3, "card_text_separation": 0,
	"card_portrait": 48, "card_name_height": 28, "card_name_padding_y": 1, "card_name_padding_x": 4,
	"card_name_font": 16, "card_name_font_compact": 15, "card_name_font_wide": 23,
	"card_role_font": 14, "card_role_font_wide": 17, "card_status_font": 14, "card_status_font_wide": 16,
	"card_action_size": Vector2(40, 30),
	"palette_chip_size": Vector2(86, 30),
}

var _screen: WeakRef
var _built: bool = false
var _mode: String = "squad"
var _elapsed: float = 0.0
var _refresh_count: int = 0
var _row_create_count: int = 0
var _rows: Dictionary = {}
var _slots: Array[Dictionary] = []
var _nav: Dictionary = {}
var _columns: Dictionary = {}
var _selectors: Dictionary = {}
var _workspace: Control
var _homebase_location: Label
var _header_title: Label
var _header_status: Label
var _status_variants: Array[String] = []
var _roster_list: VBoxContainer
var _search: LineEdit
var _sort_selector: OptionButton
var _roster_return_target: PanelContainer
var _team_drag_source: PanelContainer
var _craft_drop_target: PanelContainer
var _squad_craft_image: TextureRect
var _squad_craft_selector: OptionButton
var _squad_craft_caption: Label
var _inventory_panel: VBoxContainer
var _equipment_slots: Dictionary = {}
var _equipment_palette: VBoxContainer
var _equipment_palette_toggle: Button
var _equipment_palette_flow: HFlowContainer
var _equipment_palette_tabs: Dictionary = {}
var _equipment_palette_chips: Dictionary = {}
var _equipment_palette_options: Dictionary = {}
var _equipment_palette_key: String = "armor"
var _team_selector: OptionButton
var _team_title: Label
var _team_note: Label
var _focused_portrait: TextureRect
var _focused_name: Label
var _focused_role: Label
var _focused_status: Label
var _identity_row: BoxContainer
var _focused_details: Button
var _remove_member: Button
var _pad_selector: OptionButton
var _selected_pad_id: String = ""
var _flight_actions: BoxContainer
## Flugdeck-Aufbau v2: Schiffsdetail (Spalte equipment), Schiffsleiste (flight), Trupp-Zeilen (squad).
const SHIP_DETAIL_SCRIPT: GDScript = preload("res://scripts/ui/components/ship_detail_panel.gd")
var _ship_detail: VBoxContainer
var _detail_craft: Dictionary = {}
var _detail_fireteams: Array = []
var _equipment_scroll: Control
var _ship_strip: VBoxContainer
var _ship_cards: Dictionary = {}
var _slots_scroll: Control
var _team_list_scroll: Control
var _team_rows_host: VBoxContainer
var _team_rows: Dictionary = {}
var _squad_extras: Array[Control] = []
var _craft_selector: OptionButton
var _craft_image: TextureRect
var _pilot_selector: OptionButton
var _pilot_status: Label
var _craft_status: Label
var _payload_label: Label
var _progress: ProgressBar
var _board: Button
var _unboard: Button
var _start: Button
var _launch_reason: Label
var _mission_selector: OptionButton
var _mission_name: Label
var _feedback: Label
var _base: Control
var _skirmish_shop: Control
var _skirmish_shop_toggle: Button
var _skirmish_shop_open := true
var _focused_id: String = ""
var _craft_id: String = ""
var _fireteam_id: String = ""
var _option_signatures: Dictionary = {}
var _reference_stage: PanelContainer
var _stage_content: Control
var _stage_name: Label
var _stage_caption: Label
var _ship_backdrop: Control
var _ship_preview_context: Dictionary = {}
var _preview_layout_rect := Rect2()
var _workflow: HBoxContainer
var _workflow_labels: Dictionary = {}
var _job_board: Control
var _region_map: Control
var _base_management_bar: VBoxContainer
var _base_navigation_group: VBoxContainer
var _flight_navigation_group: VBoxContainer
var _flight_management_bar: VBoxContainer
var _nav_group_toggles: Dictionary = {}
var _nav_column: VBoxContainer
var _nav_dock_spacer: Control
# Linke Leiste ein-/ausgeklappt (Sitzungszustand, kein Speicherstand): eingeklappt nur Icons mit Tooltip.
var _nav_toggle: Button
var _nav_inner: VBoxContainer
var _nav_collapsed := false
var _nav_items: Array[Button] = []
var _nav_group_open: Dictionary = {"base": true, "mission": true}
var _interface_settings_path: String = "user://sternenbuergerchen_settings.cfg"
var _right_flyout_active:=false
var _flyout_kind:String=""
var _flyout_scrim:ColorRect
var _flyout_close:Button
var _flyout_tween:Tween
var _services_view: Control


func configure(screen: Control) -> void:
	_screen = weakref(screen)
	if is_node_ready():
		refresh()


func _ready() -> void:
	name = "OperationsRoot"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build()
	visibility_changed.connect(_visibility_changed)
	set_process(true)
	refresh()


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_elapsed += delta
	if _mode == "base":
		# Auf dem Basisbild laeuft nicht die ganze Ansicht, aber die Kopfzeile bleibt aktuell (hoechstens zweimal je Sekunde).
		if _elapsed >= HEADER_REFRESH_SECONDS:
			_elapsed = 0.0
			_refresh_header_only()
		return
	if _elapsed >= REFRESH_SECONDS:
		_elapsed = 0.0
		refresh()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and _built:
		_layout_columns()


func _visibility_changed() -> void:
	set_process(is_visible_in_tree())
	if _base != null:
		_base.call("set_active", is_visible_in_tree() and (_mode == "base" or _right_flyout_active))
	if is_visible_in_tree():
		refresh()


func _owner_screen() -> Control:
	return _screen.get_ref() as Control if _screen != null else null


func _act(operation: String, payload: Dictionary = {}) -> void:
	var screen: Control = _owner_screen()
	if screen == null:
		return
	var result: Dictionary = screen.call("request_operation", operation, payload)
	if _feedback != null:
		_feedback.text = String(result.get("message", ""))
	refresh()


## Einzelperson auf einen Passagier- oder Turmschuetzenplatz des gewaehlten Schiffs (Befehl `board_person`); Ablehnungen stehen im Schiffsdetail.
func _board_person(unit_id: String, seat: String) -> void:
	var screen: Control = _owner_screen()
	if screen == null:
		return
	var result: Dictionary = screen.call("request_operation", "board_person", {"unit_id": unit_id, "seat": seat, "craft_id": _craft_id})
	var message: String = String(result.get("message", ""))
	if _feedback != null:
		_feedback.text = message
	if not bool(result.get("ok", false)) and not message.is_empty() and _ship_detail != null:
		_ship_detail.call("show_message", message)
	refresh()


func _build() -> void:
	var backdrop := ColorRect.new()
	backdrop.color = INK
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var margin := MarginContainer.new()
	add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 16)
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 12)
	margin.add_child(outer)
	var header := HBoxContainer.new()
	header.custom_minimum_size.y = 56
	outer.add_child(header)
	header.add_theme_constant_override("separation", 28)
	var title: Label = _label("HEIMATBASIS", 27, CREAM)
	title.name = "HomebaseTitle"
	THEME.style_section_heading(title, 30)
	title.autowrap_mode = TextServer.AUTOWRAP_OFF
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	header.add_child(title)
	_header_title = title
	# Die wichtigsten Zahlen der Basis, rechts neben dem Titel, aus den vorhandenen Besitzern (nur Anzeige).
	_header_status = _label("", 17, CREAM)
	_header_status.name = "HomebaseStatus"
	_header_status.autowrap_mode = TextServer.AUTOWRAP_OFF
	_header_status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_header_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_header_status.clip_text = true
	_header_status.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_header_status.resized.connect(_fit_header_status)
	header.add_child(_header_status)
	_homebase_location = _label("", 16, MUTED)
	_homebase_location.name = "HomebaseLocation"
	# A header badge needs its text width. A wrapping, non-expanding HBox child
	# otherwise shrinks to one glyph and displaces the entire base viewport.
	_homebase_location.autowrap_mode = TextServer.AUTOWRAP_OFF
	_homebase_location.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	header.add_child(_homebase_location)
	_workflow = HBoxContainer.new()
	_workflow.name = "PreparationSequence"
	_workflow.add_theme_constant_override("separation", 24)
	outer.add_child(_workflow)
	for entry in [{"id": "personnel", "label": "01  PERSONAL"}, {"id": "squad", "label": "02  TRUPP & AUSRÜSTUNG"}, {"id": "mission", "label": "03  FLUGDECK"}]:
		var step: Label = _label(String(entry.label), 16, MUTED)
		THEME.style_section_heading(step, 18)
		step.autowrap_mode = TextServer.AUTOWRAP_OFF
		_workflow.add_child(step)
		_workflow_labels[String(entry.id)] = step
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 12)
	outer.add_child(body)
	var nav := VBoxContainer.new()
	nav.custom_minimum_size.x = DENSITY.nav_width
	nav.add_theme_constant_override("separation", 4)
	# Playtest L04: the navigation ends above the full-width base command dock and scrolls
	# instead of sliding underneath it when the unfolded submenus need more height.
	_nav_column = VBoxContainer.new()
	_nav_column.name = "NavigationColumn"
	_nav_column.custom_minimum_size.x = DENSITY.nav_width
	_nav_column.add_theme_constant_override("separation", 0)
	body.add_child(_nav_column)
	_nav_inner = nav
	# Umschalter oben: Leiste ein-/ausklappen. Heisst "Toggle…", damit er nicht als Leistenknopf der Reihenfolge zaehlt.
	_nav_toggle = _nav_button("Einklappen", "nav_collapse", DENSITY.nav_collapsed_button, DENSITY.nav_icon)
	_nav_toggle.name = "ToggleNavigation"
	_nav_toggle.tooltip_text = "Leiste einklappen"
	_nav_toggle.pressed.connect(func(): set_nav_collapsed(not _nav_collapsed))
	_nav_column.add_child(_nav_toggle)
	var nav_gap := Control.new()
	nav_gap.custom_minimum_size.y = 4
	nav_gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_nav_column.add_child(nav_gap)
	var nav_scroll := ScrollContainer.new()
	nav_scroll.name = "NavigationScroll"
	nav_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	nav_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_nav_column.add_child(nav_scroll)
	nav.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nav.size_flags_vertical = Control.SIZE_EXPAND_FILL
	nav_scroll.add_child(nav)
	_nav_dock_spacer = Control.new()
	_nav_dock_spacer.name = "NavigationDockSpacer"
	_nav_dock_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_nav_column.add_child(_nav_dock_spacer)
	# Wunsch 24.11.: Smart Mobile oben, dann Basis (mit Unterpunkten), Personal, Trupp, Flugdeck (mit RRR-Service), Sternkarte.
	# Alle Knoepfe: eine Schrift, eine Groesse, einzeilig, Icon links, dieselbe Rahmenform.
	for item in [{"id": "jobs", "label": "Smart Mobile"}, {"id": "base", "label": "Basis"}, {"id": "personnel", "label": "Personal"}, {"id": "squad", "label": "Trupp"}, {"id": "mission", "label": "Flugdeck"}, {"id": "map", "label": "Sternkarte"}]:
		var key: String = String(item.id)
		var button: Button = _nav_button(String(item.label), key, DENSITY.nav_base_height if key == "base" else DENSITY.nav_button_height, DENSITY.nav_icon)
		button.name = "Navigate_" + key
		if key == "base":
			_base_navigation_group = VBoxContainer.new()
			_base_navigation_group.name = "BaseNavigationGroup"
			_base_navigation_group.add_theme_constant_override("separation", 3)
			nav.add_child(_base_navigation_group)
			_base_navigation_group.add_child(_nav_group_header(button, "base"))
		elif key == "mission":
			_flight_navigation_group = VBoxContainer.new()
			_flight_navigation_group.name = "FlightNavigationGroup"
			nav.add_child(_flight_navigation_group)
			_flight_navigation_group.add_child(_nav_group_header(button, "mission"))
			_flight_management_bar = VBoxContainer.new()
			_flight_management_bar.name = "FlightManagementActions"
			_flight_navigation_group.add_child(_flight_management_bar)
			_flight_management_bar.hide()
		else:
			nav.add_child(button)
		button.pressed.connect(_navigate_from_sidebar.bind(key))
		button.disabled = key in ["jobs", "map"]
		if button.disabled:
			button.tooltip_text = "Noch nicht verfügbar"
		_nav[key] = button
		_register_nav_item(button, String(item.label), key, button.tooltip_text)
	var nav_spacer := Control.new()
	_skirmish_shop_toggle = _button("Aufbau & Einkauf", false)
	_register_nav_item(_skirmish_shop_toggle, "Aufbau & Einkauf", "build")
	_skirmish_shop_toggle.name = "ToggleSkirmishShop"
	nav.add_child(_skirmish_shop_toggle)
	_skirmish_shop_toggle.hide()
	_skirmish_shop_toggle.pressed.connect(func():
		_skirmish_shop_open = not _skirmish_shop.visible
		_act("navigate", {"mode": "base"})
		refresh())
	nav_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	nav.add_child(nav_spacer)
	var detail_button: Button = _button("Charakterdetails", false)
	# RRR = Refuel, Repair, Restock. Heute bietet das Fenster Tanken und Reparieren (siehe Bericht); die Funktion bleibt unveraendert.
	var refuel := _nav_sub_button("RRR-Service", "service")
	refuel.name = "OpenBaseServices"
	refuel.tooltip_text = SERVICE_TOOLTIP
	_register_nav_item(refuel, "RRR-Service", "service", SERVICE_TOOLTIP)
	_flight_management_bar.add_child(refuel)
	refuel.pressed.connect(func(): _open_base_management("ship"))
	_register_nav_item(detail_button, "Charakterdetails", "details")
	nav.add_child(detail_button)
	detail_button.pressed.connect(func(): _act("details", {"unit_id": _focused_id}))
	# Keep Smart Mobile with the other navigation entries. A bottom-pinned
	# button sits underneath the full-width base command dock.
	_workspace = Control.new()
	_workspace.name = "Workspace"
	_workspace.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_workspace.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(_workspace)
	_workspace.resized.connect(_layout_columns)
	_build_roster()
	_build_squad()
	_build_equipment()
	_build_flightdeck()
	_base = BASE_SCENE.instantiate() as Control
	_base.name = "ExplorableBase"
	_workspace.add_child(_base)
	_base.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_base.call("set_active", false)
	_base.connect("terminal_open_requested", _terminal_requested)
	_base.connect("command_dock_geometry_changed", _on_command_dock_geometry_changed)
	_base.connect("exploration_exit_requested", func(): _act("navigate", {"mode": "squad"}))
	_base.set("side_window_open_probe", is_workspace_flyout_open)
	_base.connect("side_window_close_requested", _close_workspace_flyout)
	_skirmish_shop = load("res://scripts/ui/skirmish_base_shop.gd").new()
	_skirmish_shop.name = "SkirmishBaseShop"
	_skirmish_shop.call("configure", _singleplayer_snapshot, _singleplayer_request)
	_workspace.add_child(_skirmish_shop)
	_skirmish_shop.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	_skirmish_shop.offset_right = 360
	_skirmish_shop.resized.connect(_layout_base_surface)
	_skirmish_shop.z_index = 1
	_skirmish_shop.hide()
	_job_board = load("res://scripts/meta/singleplayer_job_board_presenter.gd").new()
	_workspace.add_child(_job_board)
	_job_board.call("configure", _owner_screen() if _owner_screen() != null else get_parent())
	_job_board.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_job_board.hide()
	_region_map = load("res://scripts/meta/singleplayer_region_map_presenter.gd").new()
	_workspace.add_child(_region_map)
	_region_map.call("configure", _owner_screen() if _owner_screen() != null else get_parent())
	_region_map.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_region_map.hide()
	_services_view = load("res://scripts/meta/singleplayer_services_presenter.gd").new()
	_services_view.name = "BaseServices"
	_workspace.add_child(_services_view)
	_services_view.call("configure", _singleplayer_snapshot, _singleplayer_request)
	_services_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_services_view.hide()
	_base_management_bar = VBoxContainer.new()
	_base_management_bar.name = "BaseManagementActions"
	_base_management_bar.add_theme_constant_override("separation", 3)
	_base_navigation_group.add_child(_base_management_bar)
	for entry in [["Bauen", "build"], ["Werkstatt", "workshop"], ["Lager", "inventory"], ["Datenterminal", "data"]]:
		var action := _nav_sub_button(String(entry[0]), String(entry[1]))
		action.name = "BaseAction_" + String(entry[1])
		_register_nav_item(action, String(entry[0]), String(entry[1]))
		_base_management_bar.add_child(action)
		action.pressed.connect(_open_base_management.bind(String(entry[1])))
	_load_nav_groups()
	_apply_nav_groups()
	_flyout_scrim=ColorRect.new();_flyout_scrim.name="BaseFlyoutBackdrop";_flyout_scrim.color=Color(UiTokens.INK,.16);_flyout_scrim.z_index=1;_workspace.add_child(_flyout_scrim);_flyout_scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);_flyout_scrim.hide()
	_flyout_scrim.gui_input.connect(func(event:InputEvent):
		if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:_close_workspace_flyout())
	_flyout_close=_button("",false);_flyout_close.icon=NAV_ICONS.get_icon("nav_expand");_flyout_close.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER;_flyout_close.add_theme_constant_override("icon_max_width",16);_flyout_close.name="CloseBaseFlyout";_flyout_close.tooltip_text="Seitenfenster schließen";_flyout_close.z_index=3;_workspace.add_child(_flyout_close);_flyout_close.hide();_flyout_close.pressed.connect(_close_workspace_flyout)

	_feedback = _label("", 15, UiTokens.TEAL)
	_feedback.custom_minimum_size.y = 24
	outer.add_child(_feedback)
	_built = true
	_layout_columns()


func _column(key: String, heading: String) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.name = key.capitalize() + "Column"
	panel.add_theme_stylebox_override("panel", _style(UiTokens.SURFACE_1, UiTokens.LINE))
	_workspace.add_child(panel)
	_columns[key] = panel
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 12)
	panel.add_child(margin)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 10)
	margin.add_child(content)
	var title: Label = _label(heading, 23, CREAM)
	THEME.style_section_heading(title, 26)
	content.add_child(title)
	panel.set_meta("title_label", title)
	return content


func _scroll(parent: Control) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 8)
	scroll.add_child(list)
	return list


func _build_roster() -> void:
	var content: VBoxContainer = _column("roster", "Personal")
	_search = LineEdit.new()
	_search.placeholder_text = "Name suchen"
	_search.custom_minimum_size.y = DENSITY.input_height
	content.add_child(_search)
	_search.text_changed.connect(func(_value: String): _filter_rows())
	_sort_selector = _option(content, "PersonnelSort")
	_sort_selector.item_selected.connect(func(index: int): _act("sort_roster", {"sort_mode": String(_sort_selector.get_item_metadata(index))}))
	_roster_return_target = DRAG_SURFACE.new()
	_roster_return_target.name = "ReturnPersonToRoster"
	_roster_return_target.set("accepted_type", "homebase_unit_card")
	_roster_return_target.custom_minimum_size.y = DENSITY.input_height
	_roster_return_target.tooltip_text = "Truppmitglied hierher ziehen, um es aus dem Trupp zu lösen"
	_roster_return_target.add_theme_stylebox_override("panel", _style(PANEL, CYAN))
	content.add_child(_roster_return_target)
	_roster_return_target.add_child(_label("Person zurück ins Personal", 14, CYAN))
	_roster_return_target.connect("payload_dropped", func(data: Dictionary): _act("remove", {"unit_id": String(data.unit_id)}))
	_roster_list = _scroll(content)
	# Auch die freie Fläche der Liste nimmt ein Truppmitglied an (Zeilen selbst werden einzeln in _update_roster angebunden).
	for area in [_roster_list, _roster_list.get_parent()]:
		(area as Control).set_drag_forwarding(Callable(), _roster_area_can_drop, _roster_area_drop)


func _roster_area_can_drop(_at: Vector2, data: Variant) -> bool:
	return typeof(data) == TYPE_DICTIONARY and _is_team_member_drag(Dictionary(data))


func _roster_area_drop(at: Vector2, data: Variant) -> void:
	if _roster_area_can_drop(at, data):
		_act("remove", {"unit_id": String(Dictionary(data).get("unit_id", ""))})


## Zieh-Daten eines Truppmitglieds (Trupp-Spalte): Person mit Herkunft "team".
func _is_team_member_drag(payload: Dictionary) -> bool:
	return String(payload.get("type", "")) == "homebase_unit_card" and String(payload.get("source_context", "")) == "team" \
		and not String(payload.get("unit_id", "")).strip_edges().is_empty()


func _build_squad() -> void:
	var content: VBoxContainer = _column("squad", "Trupp")
	_team_selector = _option(content, "TeamSelector")
	_team_selector.item_selected.connect(func(index: int): _act("focus_fireteam", {"fireteam_id": String(_team_selector.get_item_metadata(index))}))
	_team_drag_source = DRAG_SURFACE.new()
	_team_drag_source.name = "DragFocusedFireteam"
	_team_drag_source.set("accepted_type", "homebase_unit_card")
	_team_drag_source.tooltip_text = "Person hier zuweisen · Trupp von hier ins Schiff ziehen"
	_team_drag_source.add_theme_stylebox_override("panel", _style(PANEL, CYAN))
	content.add_child(_team_drag_source)
	_team_title = _label("0 / 4", 16, CREAM)
	_team_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_team_drag_source.add_child(_team_title)
	_team_drag_source.connect("payload_dropped", func(data: Dictionary): _act("assign", {"unit_id": String(data.unit_id), "fireteam_id": _fireteam_id}))
	var list: VBoxContainer = _scroll(content)
	_slots_scroll = list.get_parent()
	for index in range(4):
		var slot: Dictionary = _person_row(list, "slot_%d" % index, false)
		_slots.append(slot)
		var focus: Button = slot.focus
		focus.pressed.connect(_slot_pressed.bind(index))
	# Flugdeck-Ansicht: je Trupp eine Zeile (Fuehrer mit Stern, daneben die Mitglieder) statt der vier Plaetze.
	_team_rows_host = _scroll(content)
	_team_rows_host.name = "TeamRows"
	_team_list_scroll = _team_rows_host.get_parent()
	_team_list_scroll.visible = false
	_team_note = _label("", 15, MUTED)
	_team_note.tooltip_text = "Person auf einen Platz ziehen · Trupp ins Schiff ziehen."
	content.add_child(_team_note)
	var row := HBoxContainer.new()
	content.add_child(row)
	var add: Button = _button("Neuer Trupp", false)
	row.add_child(add)
	add.pressed.connect(func(): _act("add_fireteam"))
	_squad_craft_selector=_option(content,"SquadCraftSelector")
	_squad_craft_selector.item_selected.connect(func(index:int): _act("craft",{"craft_id":String(_squad_craft_selector.get_item_metadata(index))}))
	_squad_craft_image=_portrait(Vector2(180,110))
	_squad_craft_image.name="SquadCraftPreview"
	_squad_craft_image.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	content.add_child(_squad_craft_image)
	_squad_craft_caption=_label("",14,MUTED)
	content.add_child(_squad_craft_caption)


func _build_equipment() -> void:
	var content: VBoxContainer = _column("equipment", "Lager & Ausrüstung")
	_ship_detail = SHIP_DETAIL_SCRIPT.new()
	_ship_detail.visible = false
	var detail_scroll := ScrollContainer.new()
	detail_scroll.name = "ShipDetailScroll"
	detail_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	detail_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_scroll.visible = false
	content.add_child(detail_scroll)
	_ship_detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_scroll.add_child(_ship_detail)
	_ship_detail.visible = true
	var list: VBoxContainer = _scroll(content)
	_equipment_scroll = list.get_parent()
	_identity_row = BoxContainer.new()
	_identity_row.vertical = false
	_identity_row.add_theme_constant_override("separation", 16)
	list.add_child(_identity_row)
	_focused_portrait = _portrait(Vector2(176, 176))
	_focused_portrait.name = "FocusedPortrait"
	_focused_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_focused_portrait.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_focused_portrait.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_identity_row.add_child(_focused_portrait)
	var identity_text := VBoxContainer.new()
	identity_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	identity_text.add_theme_constant_override("separation", 10)
	_identity_row.add_child(identity_text)
	_focused_name = _label("Mitglied auswählen", 24, CREAM)
	THEME.style_section_heading(_focused_name, 28)
	_focused_name.max_lines_visible = 2
	_focused_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	identity_text.add_child(_focused_name)
	_focused_role = _label("", 17, MUTED)
	identity_text.add_child(_focused_role)
	_focused_status = _label("", 15, CYAN)
	identity_text.add_child(_focused_status)
	for spec in [{"id": "armor", "label": "Rüstung"}, {"id": "weapon_1", "label": "Primär"}, {"id": "weapon_2", "label": "Sekundär"}]:
		var key: String = String(spec.id)
		var slot: PanelContainer = DRAG_SURFACE.new()
		slot.name = "EquipmentSlot_" + key
		slot.set("accepted_type", "homebase_loadout_item")
		slot.set("equipment_key", key)
		slot.tooltip_text = "Ausrüstung wählen oder passendes Ausrüstungsteil hierher ziehen"
		slot.add_theme_stylebox_override("panel", _style(PANEL, CYAN))
		list.add_child(slot)
		_equipment_slots[key] = slot
		slot.connect("payload_dropped", func(data: Dictionary): _act("loadout", {"unit_id": _focused_id, "key": key, "value": String(data.get("item_id", ""))}))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		slot.add_child(row)
		var field: Label = _label(String(spec.label), 16, MUTED)
		field.custom_minimum_size.x = 76
		field.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.add_child(field)
		var selector: OptionButton = _option(row, key.capitalize() + "Selector")
		selector.item_selected.connect(func(index: int): _act("loadout", {"unit_id": _focused_id, "key": key, "value": String(selector.get_item_metadata(index))}))
		slot.call("forward_drag_from", selector)
		_selectors[key] = selector
	_build_equipment_palette(list)
	_inventory_panel=load("res://scripts/ui/components/personnel_inventory_panel.gd").new()
	_inventory_panel.name="PersonnelInventory"
	_inventory_panel.set("bag_below_when_narrow", true)
	list.add_child(_inventory_panel)
	_inventory_panel.operation_requested.connect(_act)
	_remove_member = _button("Aus Trupp entfernen", false)
	_remove_member.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	list.add_child(_remove_member)
	_remove_member.pressed.connect(func(): _act("remove", {"unit_id": _focused_id}))
	_focused_details = _button("Charakter ansehen", false)
	_focused_details.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	list.add_child(_focused_details)
	_focused_details.pressed.connect(func(): _act("details", {"unit_id": _focused_id}))


func _build_equipment_palette(parent: Control) -> void:
	_equipment_palette_toggle = _button("Ausrüstung ziehen", false)
	_equipment_palette_toggle.icon = NAV_ICONS.get_icon("nav_expand")
	_equipment_palette_toggle.add_theme_constant_override("icon_max_width", 16)
	_equipment_palette_toggle.name = "EquipmentPaletteToggle"
	_equipment_palette_toggle.custom_minimum_size.y = DENSITY.button_height
	_equipment_palette_toggle.tooltip_text = "Ausrüstungsoptionen zum Ziehen öffnen"
	parent.add_child(_equipment_palette_toggle)
	_equipment_palette = VBoxContainer.new()
	_equipment_palette.name = "EquipmentPalette"
	_equipment_palette.visible = false
	parent.add_child(_equipment_palette)
	_equipment_palette_toggle.pressed.connect(func():
		_equipment_palette.visible = not _equipment_palette.visible
		_equipment_palette_toggle.icon = NAV_ICONS.get_icon("nav_collapse" if _equipment_palette.visible else "nav_expand")
		_update_equipment_palette())
	var tabs := HBoxContainer.new()
	_equipment_palette.add_child(tabs)
	for spec: Dictionary in [{"id": "armor", "label": "Rüstung"}, {"id": "weapon_1", "label": "Primär"}, {"id": "weapon_2", "label": "Sekundär"}]:
		var key: String = String(spec.id)
		var button: Button = _button(String(spec.label), false)
		button.custom_minimum_size.y = DENSITY.button_height
		button.add_theme_font_size_override("font_size", DENSITY.nav_sub_font)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tabs.add_child(button)
		_equipment_palette_tabs[key] = button
		button.pressed.connect(func():
			_equipment_palette_key = key
			_update_equipment_palette())
	_equipment_palette_flow = HFlowContainer.new()
	_equipment_palette_flow.name = "EquipmentChoices"
	_equipment_palette_flow.add_theme_constant_override("h_separation", 6)
	_equipment_palette_flow.add_theme_constant_override("v_separation", 6)
	_equipment_palette.add_child(_equipment_palette_flow)
	_equipment_palette_flow.tooltip_text = "Auf einen passenden Ausrüstungsslot ziehen."


func _update_equipment_palette() -> void:
	if _equipment_palette == null or not _equipment_palette.visible:
		return
	for key in _equipment_palette_tabs:
		(_equipment_palette_tabs[key] as Button).disabled = String(key) == _equipment_palette_key
	var live: Dictionary = {}
	for option: Dictionary in Array(_equipment_palette_options.get(_equipment_palette_key, [])):
		var item_id: String = String(option.get("id", ""))
		if item_id.is_empty():
			continue
		var cache_key: String = _equipment_palette_key + ":" + item_id
		var label: String = String(EQUIPMENT_LABELS.get(item_id, option.get("label", item_id)))
		live[cache_key] = true
		if not _equipment_palette_chips.has(cache_key):
			var chip: PanelContainer = DRAG_SURFACE.new()
			chip.name = "EquipmentChoice_" + _equipment_palette_key + "_" + item_id.validate_node_name()
			chip.custom_minimum_size = DENSITY.palette_chip_size
			chip.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			chip.add_theme_stylebox_override("panel", _style(UiTokens.SURFACE_3, UiTokens.LINE))
			_equipment_palette_flow.add_child(chip)
			var caption: Label = _label(label, 14, CREAM)
			caption.autowrap_mode = TextServer.AUTOWRAP_OFF
			caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
			chip.add_child(caption)
			_equipment_palette_chips[cache_key] = chip
		var source: PanelContainer = _equipment_palette_chips[cache_key]
		source.tooltip_text = label + " auf den passenden Slot ziehen"
		source.set("drag_payload", {"type": "homebase_loadout_item", "key": _equipment_palette_key, "item_id": item_id, "label": label})
	for key in _equipment_palette_chips:
		(_equipment_palette_chips[key] as Control).visible = live.has(key)


func _build_flightdeck() -> void:
	var content: VBoxContainer = _column("flight", "Flugdeck")
	content.add_theme_constant_override("separation", 5)
	# Untereinander statt nebeneinander: beide Auswahlfelder bekommen die volle Spaltenbreite ("Flugdeck 1", "Entermesser 1" lesbar).
	var selection := VBoxContainer.new()
	selection.name = "FlightdeckSelection"
	selection.add_theme_constant_override("separation", 10)
	content.add_child(selection)
	_pad_selector = _option(selection, "PadSelector")
	_pad_selector.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pad_selector.item_selected.connect(_pad_selected)
	_craft_drop_target = DRAG_SURFACE.new()
	_craft_drop_target.name = "CraftFireteamDropTarget"
	_craft_drop_target.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_craft_drop_target.set("accepted_type", "fob_fireteam_card")
	_craft_drop_target.tooltip_text = "Kompletten Trupp auf das ausgewählte Schiff ziehen"
	selection.add_child(_craft_drop_target)
	_craft_drop_target.connect("payload_dropped", func(data: Dictionary): _act("board", {"fireteam_id": String(data.get("fireteam_id", "")), "craft_id": _craft_id}))
	_craft_selector = _option(_craft_drop_target, "CraftSelector")
	_craft_drop_target.call("forward_drag_from", _craft_selector)
	_craft_selector.item_selected.connect(func(index: int):
		_pad_selector.set_meta("empty_pad_focus", false)
		_act("craft", {"craft_id": String(_craft_selector.get_item_metadata(index))}))
	# Schiffsleiste: je Schiff eine Karte mit Bild (Karten entstehen in _update_flight).
	_ship_strip = VBoxContainer.new()
	_ship_strip.name = "ShipStrip"
	_ship_strip.add_theme_constant_override("separation", 6)
	content.add_child(_ship_strip)
	# Pilotplatz gehoert zum Schiffsdetail (linke Spalte); Befehl `pilot` und Knotennamen bleiben.
	var pilot: VBoxContainer = _ship_detail.pilot_host
	_pilot_selector = _option(pilot, "PilotSelector")
	_pilot_selector.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_pilot_selector.custom_minimum_size.x = 200
	_pilot_selector.item_selected.connect(func(index: int): _act("pilot", {"unit_id": String(_pilot_selector.get_item_metadata(index)), "craft_id": _craft_id}))
	# Ziehen: Person auf den Pilotplatz = derselbe Befehl `pilot` wie der Auswahlkasten; Trupp auf einen Platz = `board`.
	_ship_detail.pilot_validator = _can_drop_pilot
	_ship_detail.fireteam_check = _fireteam_drop_message
	_ship_detail.pilot_cleared.connect(func(): _act("pilot", {"unit_id": "", "craft_id": _craft_id}))
	_ship_detail.unboard_requested.connect(func(team_id: String): _act("unboard", {"fireteam_id": team_id, "craft_id": _craft_id}))
	# Der Auswahlkasten bleibt als Knoten (Pruefer, erster Einsatz), ist fuer den Spieler aber ersetzt durch den Pilotplatz.
	_pilot_selector.visible = false
	_ship_detail.pilot_dropped.connect(func(unit_id: String): _act("pilot", {"unit_id": unit_id, "craft_id": _craft_id}))
	_ship_detail.fireteam_dropped.connect(func(team_id: String): _act("board", {"fireteam_id": team_id, "craft_id": _craft_id}))
	_ship_detail.person_dropped.connect(_board_person)
	_ship_detail.find_child("PilotSlot", true, false).call("forward_drag_from", _pilot_selector)
	_pilot_status = _label("Nicht an Bord", 14, UiTokens.AMBER)
	pilot.add_child(_pilot_status)
	var status := VBoxContainer.new()
	status.name = "FlightdeckReadiness"
	status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_child(status)
	_craft_status = _label("Kein Schiff verfügbar", 16, THEME.status_color("neutral"))
	status.add_child(_craft_status)
	_payload_label = _label("", 14, CREAM)
	status.add_child(_payload_label)
	_progress = ProgressBar.new()
	_progress.custom_minimum_size.y = 6
	_progress.show_percentage = false
	status.add_child(_progress)
	_mission_name = _label("", 14, MUTED)
	content.add_child(_mission_name)
	_mission_selector = _option(content, "MissionSelector")
	_mission_selector.item_selected.connect(func(index: int): _act("mission", {"mission_id": String(_mission_selector.get_item_metadata(index))}))
	_flight_actions = VBoxContainer.new()
	_flight_actions.name = "FlightdeckActions"
	_flight_actions.add_theme_constant_override("separation", 6)
	content.add_child(_flight_actions)
	_board = _button("Trupp einsteigen", false)
	_board.name = "BoardFireteam"
	_flight_actions.add_child(_board)
	_board.pressed.connect(func(): _act("board", {"fireteam_id": _fireteam_id, "craft_id": _craft_id}))
	_unboard = _button("Trupp absetzen", false)
	_unboard.name = "UnboardFireteam"
	_flight_actions.add_child(_unboard)
	_unboard.pressed.connect(func(): _act("unboard", {"fireteam_id": _fireteam_id, "craft_id": _craft_id}))
	_start = _button("Abheben · Mondorbit", true)
	_start.name = "StartMission"
	_flight_actions.add_child(_start)
	_start.pressed.connect(func(): _act("start", {"craft_id": _craft_id}))
	for button in [_board, _unboard, _start]:
		# Kleine Knoepfe in der Form der linken Leiste (kein Spaltenbreit-Knopf mehr).
		button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		button.custom_minimum_size = Vector2(150, DENSITY.nav_button_height)
		THEME.style_command_button(button, "go" if button == _start else "neutral")
		button.add_theme_font_size_override("font_size", DENSITY.nav_font)
		button.clip_text = true
	_start.size_flags_horizontal = Control.SIZE_EXPAND_FILL  # volle Spaltenbreite, damit der Text ganz lesbar ist
	_launch_reason = _label("Abflugbereitschaft wird geprüft …", 13, UiTokens.AMBER)
	_launch_reason.name = "LaunchReadiness"
	content.add_child(_launch_reason)
	_build_reference_stage()


func _flight_group(parent: Control, id: String) -> VBoxContainer:
	var group := VBoxContainer.new()
	group.name = id
	group.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	group.add_theme_constant_override("separation", 6)
	parent.add_child(group)
	return group


func _build_reference_stage() -> void:
	_reference_stage = PanelContainer.new()
	_reference_stage.name = "ReferenceBaseStage"
	_reference_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_reference_stage.clip_contents = true
	_reference_stage.add_theme_stylebox_override("panel", _style(UiTokens.SURFACE_1, UiTokens.LINE))
	_reference_stage.set_meta("visual_only", true)
	_reference_stage.set_meta("source_resource", "res://scripts/meta/ship_context_backdrop.gd")
	_reference_stage.set_meta("image_status", "runtime_snapshot_projection")
	_workspace.add_child(_reference_stage)
	_stage_content = Control.new()
	_stage_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_reference_stage.add_child(_stage_content)
	_ship_backdrop = SHIP_BACKDROP_SCRIPT.new()
	_ship_backdrop.name = "ShipContextBackdrop"
	_stage_content.add_child(_ship_backdrop)
	_ship_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_stage_name = _label("Heimatbasis", 28, CREAM)
	_stage_name.name = "SelectedCraftName"
	THEME.style_section_heading(_stage_name, 30)
	_stage_content.add_child(_stage_name)
	_craft_image = _portrait(Vector2.ZERO)
	_craft_image.name = "SelectedCraftPreview"
	_craft_image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_stage_content.add_child(_craft_image)
	_stage_caption = _label("Schiffsposition wird gelesen …", 15, CREAM)
	_stage_caption.name = "StageCaption"
	_stage_content.add_child(_stage_caption)
	_reference_stage.resized.connect(_layout_reference_stage)
	_stage_content.resized.connect(_layout_reference_stage)


func _layout_reference_stage() -> void:
	if _stage_content == null or _craft_image == null:
		return
	var area: Vector2 = _stage_content.size
	_stage_name.position = Vector2(16, 12)
	_stage_name.size = Vector2(maxf(area.x - 32, 0), 42)
	var preview_width: float = minf(maxf(area.x - 48, 0), 320.0)
	var preview_height: float = maxf(minf(area.y * 0.55, area.y - 92), 0.0)
	_craft_image.position = Vector2((area.x - preview_width) * 0.5, 58 + maxf((area.y - 84 - preview_height) * 0.5, 0.0))
	_craft_image.size = Vector2(preview_width, preview_height)
	_stage_caption.position = Vector2(16, maxf(area.y - 48, 0))
	_stage_caption.size = Vector2(maxf(area.x - 32, 0), 42)


func _person_row(parent: Control, id: String, with_assign: bool) -> Dictionary:
	var panel: PanelContainer = DRAG_SURFACE.new()
	panel.name = "Person_" + id.validate_node_name()
	panel.custom_minimum_size.y = DENSITY.card_min_height
	panel.add_theme_stylebox_override("panel", _card_style(UiTokens.SURFACE_2, UiTokens.LINE))
	parent.add_child(panel)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	row.add_theme_constant_override("separation", 9)
	panel.add_child(row)
	var portrait: TextureRect = _portrait(Vector2(DENSITY.card_portrait, DENSITY.card_portrait))
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(portrait)
	var text := VBoxContainer.new()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.mouse_filter = Control.MOUSE_FILTER_PASS
	text.custom_minimum_size.x = 100.0
	text.add_theme_constant_override("separation", DENSITY.card_text_separation)
	text.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(text)
	var focus := Button.new()
	focus.flat = true
	focus.alignment = HORIZONTAL_ALIGNMENT_LEFT
	focus.add_theme_font_size_override("font_size", DENSITY.card_name_font)
	focus.custom_minimum_size.y = DENSITY.card_name_height
	# Flat name button: compact inset, text aligned with role and status; nothing is drawn for these states.
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var inset := StyleBoxEmpty.new()
		inset.content_margin_left = 0
		inset.content_margin_right = DENSITY.card_name_padding_x
		inset.content_margin_top = DENSITY.card_name_padding_y
		inset.content_margin_bottom = DENSITY.card_name_padding_y
		focus.add_theme_stylebox_override(state, inset)
	# Name nie abschneiden: notfalls zweizeilig an der Wortgrenze.
	focus.autowrap_mode = TextServer.AUTOWRAP_WORD
	focus.clip_text = false
	text.add_child(focus)
	panel.call("forward_drag_from", focus)
	focus.gui_input.connect(func(event: InputEvent): _person_input(event, panel))
	panel.gui_input.connect(func(event: InputEvent): _person_input(event, panel, true))
	var role: Label = _label("", DENSITY.card_role_font, MUTED)
	role.autowrap_mode = TextServer.AUTOWRAP_OFF
	role.clip_text = true
	role.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	text.add_child(role)
	var status: Label = _label("", DENSITY.card_status_font, CYAN)
	# Status und Ausruestung: je eine Zeile; passt sie nicht, bricht _refit_status an den Teilgrenzen um (nie nach "·" oder "/").
	status.autowrap_mode = TextServer.AUTOWRAP_OFF
	status.clip_text = true
	status.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	status.resized.connect(func(): _refit_status(status))
	text.add_child(status)
	var badge := TextureRect.new()
	badge.custom_minimum_size = Vector2(20, 20)
	badge.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	badge.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	badge.mouse_filter = Control.MOUSE_FILTER_PASS  # PASS statt IGNORE: sonst erscheint der Tooltip des Abzeichens nie
	row.add_child(badge)
	var action: Button
	if with_assign:
		action = _button("", false)
		action.icon = NAV_ICONS.get_icon("assign_add")
		action.expand_icon = true
		action.add_theme_constant_override("icon_max_width", 18)
		action.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		action.custom_minimum_size = DENSITY.card_action_size
		action.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(action)
	if not with_assign:
		panel.set("accepted_type", "homebase_unit_card")
		panel.connect("payload_dropped", func(data: Dictionary): _act("assign", {"unit_id": String(data.unit_id), "fireteam_id": _fireteam_id}))
	return {"root": panel, "text": text, "portrait": portrait, "focus": focus, "role": role, "status": status, "badge": badge, "assign": action, "unit_id": ""}


func _person_input(event: InputEvent, panel: PanelContainer, allow_single: bool = false) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		var id: String = String(Dictionary(panel.get("drag_payload")).get("unit_id", ""))
		if not id.is_empty() and event.double_click:
			_act("details", {"unit_id": id})
			panel.accept_event()
		elif not id.is_empty() and allow_single:
			_act("focus_unit", {"unit_id": id})


func _slot_pressed(index: int) -> void:
	var id: String = String(_slots[index].get("unit_id", ""))
	if not id.is_empty():
		_act("focus_unit", {"unit_id": id})


func refresh() -> void:
	var screen: Control = _owner_screen()
	if screen == null or not _built or not is_visible_in_tree():
		return
	var snapshot: Dictionary = screen.call("get_operations_snapshot")
	_refresh_count += 1
	var mode: String = String(snapshot.get("mode", "squad"))
	var changed_mode: bool = mode != _mode
	_mode = mode
	if _right_flyout_active:
		var expected:String="squad" if _flyout_kind=="inventory" else ("jobs" if _flyout_kind=="jobs" else "services")
		if _mode!=expected:_right_flyout_active=false
	var campaign_ready: bool = not Dictionary(snapshot.get("singleplayer", {})).is_empty()
	var points_base := not Dictionary(snapshot.get("singleplayer", {}).get("skirmish_economy", {})).is_empty()
	_skirmish_shop_toggle.visible = points_base
	_skirmish_shop.visible = points_base and _mode == "base" and _skirmish_shop_open
	if _skirmish_shop.visible: _skirmish_shop.call("refresh")
	for key in ["jobs", "map"]:
		_nav[key].disabled = not campaign_ready
		_set_nav_tip(_nav[key], "" if campaign_ready else "Noch nicht verfügbar")
	if _job_board != null:
		_job_board.visible = _mode == "jobs"
		if _job_board.visible:
			_job_board.call("refresh")
	if _region_map != null:
		_region_map.visible = _mode == "map"
		if _region_map.visible:
			_region_map.call("refresh")
	if _services_view != null:
		_services_view.visible = _mode == "services"
		if _services_view.visible:
			_services_view.call("refresh", snapshot.get("singleplayer", {}))
	var focused: Dictionary = Dictionary(snapshot.get("focused_unit", {}))
	_focused_id = String(focused.get("id", ""))
	_fireteam_id = String(snapshot.get("focused_fireteam_id", ""))
	if changed_mode or _refresh_count == 1:
		for key in _nav:
			var button: Button = _nav[key]
			THEME.style_command_button(button, "selected" if key == _mode else "neutral")
			button.add_theme_font_size_override("font_size", DENSITY.nav_font)
		for key in _workflow_labels:
			(_workflow_labels[key] as Label).add_theme_color_override("font_color", GOLD if key == _mode else MUTED)
		_workflow.visible = _mode != "base" and not _right_flyout_active
	if _nav_collapsed:
		_apply_nav_collapsed()
	_set_options(_sort_selector, Array(snapshot.get("roster_sort_options", [])), String(snapshot.get("roster_sort_mode", "name_asc")))
	_update_roster(Array(snapshot.get("roster", [])))
	var team: Dictionary = Dictionary(snapshot.get("focused_fireteam", {}))
	_update_team(team, Array(snapshot.get("fireteams", [])))
	_update_equipment(focused, Dictionary(snapshot.get("loadout_options", {})))
	var singleplayer: Dictionary=snapshot.get("singleplayer",{})
	var bodies: Dictionary = Dictionary(singleplayer.get("space_travel", {})).get("bodies", {})
	_update_header(snapshot, singleplayer)
	var home_body := DISPLAY.body_name("moon", bodies.moon) if bodies.has("moon") else ""
	var home_location: Dictionary = Dictionary(Dictionary(singleplayer.get("campaign", {})).get("locations", {})).get("homebase", {})
	_homebase_location.text = "Standort: %s · %s" % [DISPLAY.location_name("homebase", home_location), home_body] if not home_body.is_empty() else ""
	# Der Standort steht jetzt im Titel (System / Himmelskoerper / HEIMATBASIS); die Zeile bleibt als Text vorhanden, nimmt im Kopf aber keinen Platz.
	_homebase_location.visible = false
	var inventory: Dictionary=Dictionary(singleplayer.get("supply",{})).get("inventory",{})
	_inventory_panel.visible=not inventory.is_empty()
	_identity_row.visible=inventory.is_empty()
	for slot in _equipment_slots.values(): slot.visible=inventory.is_empty()
	_equipment_palette_toggle.visible=inventory.is_empty()
	if not inventory.is_empty():
		_equipment_palette.visible=false
		var view: Dictionary = screen.call("get_personnel_inventory_view", _focused_id, snapshot)
		_inventory_panel.update_snapshot(view.inventory, view.unit, view.craft_id, view.accessible, view.equipment_allowed,view.actor)
		_inventory_panel.update_rest_snapshot(view.person)
	if bool(screen.get("_character_sheet_open")):
		screen.call("_update_character_inventory", snapshot)
	_update_flight(Dictionary(snapshot.get("selected_craft", {})), snapshot)
	_update_pad_options(snapshot)
	if changed_mode:
		_layout_columns()
	_update_base_surface(snapshot)


## Kopfzeile: "<System> / <Himmelskoerper> / HEIMATBASIS" und die Statuszeile. Nur Anzeige aus den vorhandenen Besitzern:
## System = Koerper ohne parent_id, Himmelskoerper = Koerper mit surface_location_id "homebase" (ohne den Zusatz nach " · "),
## Credits und Treibstoff aus supply, Personal und Schiffe aus den Listen der Operationsansicht (busy = unterwegs).
func _update_header(snapshot: Dictionary, singleplayer: Dictionary) -> void:
	var bodies: Dictionary = Dictionary(Dictionary(singleplayer.get("space_travel", {})).get("bodies", {}))
	var system_name := ""
	var place_name := ""
	for id in bodies:
		var record: Dictionary = Dictionary(bodies[id])
		if system_name.is_empty() and record.has("parent_id") and String(record.get("parent_id", "")).is_empty():
			system_name = DISPLAY.body_name(String(id), record)
		if place_name.is_empty() and String(record.get("surface_location_id", "")) == "homebase":
			place_name = DISPLAY.body_name(String(id), record)
	place_name = place_name.split(" · ")[0].strip_edges()
	var parts: PackedStringArray = PackedStringArray()
	if not system_name.is_empty():
		parts.append(system_name.to_upper())
	if not place_name.is_empty():
		parts.append(place_name.to_upper())
	parts.append("HEIMATBASIS")
	_header_title.text = "  /  ".join(parts)
	# "Unterwegs" nur, wer/was die Basis wirklich verlassen hat (Feld "away"); an Bord eines Schiffs, das noch am Pad steht, zaehlt als in der Basis.
	var people_in := 0
	var people_out := 0
	for unit_variant in Array(snapshot.get("roster", [])):
		if bool(Dictionary(unit_variant).get("away", false)):
			people_out += 1
		else:
			people_in += 1
	var crafts_in := 0
	var crafts_out := 0
	for craft_variant in Array(snapshot.get("crafts", [])):
		if bool(Dictionary(craft_variant).get("away", false)):
			crafts_out += 1
		else:
			crafts_in += 1
	var supply: Dictionary = Dictionary(singleplayer.get("supply", {}))
	var credits_text := "Credits %s" % CREDIT_TEXT.format(int(supply.credits)) if supply.has("credits") else ""
	var fuel_long := ""
	var fuel_short := ""
	var fuel_values: Dictionary = Dictionary(supply.get("fuel_by_craft_id", {}))
	if not fuel_values.is_empty():
		var fuel_sum := 0.0
		for craft_id in fuel_values:
			fuel_sum += float(fuel_values[craft_id])
		var capacity: float = float(supply.get("fuel_capacity", 0.0)) * fuel_values.size()
		fuel_long = "Treibstoff %d / %d" % [roundi(fuel_sum), roundi(capacity)] if capacity > 0.0 else "Treibstoff %d" % roundi(fuel_sum)
		fuel_short = "Tank %d/%d" % [roundi(fuel_sum), roundi(capacity)] if capacity > 0.0 else "Tank %d" % roundi(fuel_sum)
	# Drei Fassungen, von ausfuehrlich bis kurz; gewaehlt wird die erste, die in die Zeile passt (_fit_header_status).
	_status_variants = [
		_join_status([credits_text, "Personal %d in der Basis, %d unterwegs" % [people_in, people_out], "Schiffe %d in der Basis, %d unterwegs" % [crafts_in, crafts_out], fuel_long]),
		_join_status([credits_text, "Personal %d Basis / %d weg" % [people_in, people_out], "Schiffe %d Basis / %d weg" % [crafts_in, crafts_out], fuel_long]),
		_join_status([credits_text, "Personal %d/%d" % [people_in, people_out], "Schiffe %d/%d" % [crafts_in, crafts_out], fuel_short]),
	]
	_header_status.tooltip_text = "%s\nTreibstoff: Summe der registrierten Schiffe / Gesamtfassungsvermögen. Unterwegs/weg = hat die Basis verlassen (Flug, Orbit, Einsatz, anderer Ort); in der Kurzform steht Basis/weg." % _status_variants[0]
	_fit_header_status()


func _join_status(entries: Array) -> String:
	var kept: PackedStringArray = PackedStringArray()
	for entry in entries:
		if not String(entry).is_empty():
			kept.append(String(entry))
	return "  ·  ".join(kept)


## Waehlt die laengste Fassung der Statuszeile, die ganz in die Zeile passt (kein Abschneiden der vier Angaben).
func _fit_header_status() -> void:
	if _header_status == null or _status_variants.is_empty():
		return
	var font: Font = _header_status.get_theme_font("font")
	var font_size: int = _header_status.get_theme_font_size("font_size")
	var available: float = _header_status.size.x
	var chosen: String = _status_variants[_status_variants.size() - 1]
	if available <= 1.0:
		chosen = _status_variants[0]
	else:
		for variant in _status_variants:
			if font.get_string_size(String(variant), HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x <= available:
				chosen = String(variant)
				break
	if _header_status.text != chosen:
		_header_status.text = chosen


## Nur die Kopfzeile neu (Basisbild): kein Neuaufbau der Ansicht.
func _refresh_header_only() -> void:
	var screen: Control = _owner_screen()
	if screen == null or not _built or not is_visible_in_tree():
		return
	var snapshot: Dictionary = screen.call("get_operations_snapshot")
	_update_header(snapshot, Dictionary(snapshot.get("singleplayer", {})))


func _update_roster(roster: Array) -> void:
	var live: Dictionary = {}
	for unit_variant in roster:
		var unit: Dictionary = Dictionary(unit_variant)
		var id: String = String(unit.get("id", ""))
		if id.is_empty():
			continue
		live[id] = true
		if not _rows.has(id):
			var row: Dictionary = _person_row(_roster_list, id, true)
			_rows[id] = row
			# Die ganze Personal-Spalte nimmt ein aus dem Trupp gezogenes Mitglied an (wie der Streifen "Person zurück ins Personal").
			var roster_row: Control = row.root
			roster_row.set("accepted_type", "homebase_unit_card")
			roster_row.set("drop_validator", func(payload: Dictionary) -> bool: return _is_team_member_drag(payload))
			roster_row.connect("payload_dropped", func(data: Dictionary): _act("remove", {"unit_id": String(data.get("unit_id", ""))}))
			_row_create_count += 1
			var focus: Button = row.focus
			focus.pressed.connect(func(): _act("focus_unit", {"unit_id": id}))
			var assign: Button = row.assign
			assign.pressed.connect(func(): _act("assign", {"unit_id": id}))
		var item: Dictionary = Dictionary(_rows[id])
		_fill_person(item, unit)
		if (item.root as Control).get_index() != live.size() - 1:
			_roster_list.move_child(item.root, live.size() - 1)
		var action: Button = item.assign
		action.disabled = not bool(unit.get("can_assign", false))
		var in_team: bool = String(unit.get("fireteam_id", "")) == _fireteam_id
		action.icon = NAV_ICONS.get_icon("assign_done" if in_team else "assign_add")
		action.tooltip_text = "Gehört schon zu diesem Trupp" if in_team else ("Diesem Trupp zuweisen" if not action.disabled else String(unit.get("status", "")))
	for key in _rows.keys():
		if not live.has(key):
			Dictionary(_rows[key]).root.queue_free()
			_rows.erase(key)
	_compact_rows(_mode == "mission")
	_filter_rows()


func _filter_rows() -> void:
	var query: String = _search.text.strip_edges().to_lower()
	for item_variant in _rows.values():
		var item: Dictionary = Dictionary(item_variant)
		var root_control: Control = item.root
		var focus: Button = item.focus
		root_control.visible = query.is_empty() or focus.text.to_lower().contains(query)


## Jede Gruppe (Status: "An Bord · Pilot", Ausruestung: "Anzug / Pistole") steht in einer Zeile, wenn sie passt;
## sonst bekommt jedes Teil eine eigene Zeile. So hängt nie ein Trennzeichen am Zeilenende oder -anfang.
func _refit_status(label: Label) -> void:
	var groups: Array = Array(label.get_meta("fit_groups", []))
	var font: Font = label.get_theme_font("font")
	var font_size: int = label.get_theme_font_size("font_size")
	var width: float = label.size.x
	var lines: PackedStringArray = PackedStringArray()
	for group_variant in groups:
		var group: Dictionary = Dictionary(group_variant)
		var parts: PackedStringArray = PackedStringArray(group.parts)
		var joined: String = String(group.sep).join(parts)
		if width <= 0.0 or font.get_string_size(joined, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x <= width:
			lines.append(joined)
		else:
			lines.append_array(parts)
	var wanted: String = "\n".join(lines)
	if label.text != wanted:
		label.text = wanted


func _fill_person(row: Dictionary, unit: Dictionary) -> void:
	var portrait: TextureRect = row.portrait
	var panel: PanelContainer = row.root
	var wide: bool = _workspace.size.x > 2200.0
	var compact_slot: bool = row.assign == null and size.x < 1600.0
	var portrait_edge: float = DENSITY.card_portrait
	var style_signature: String = "%s:%s" % [wide, compact_slot]
	if String(panel.get_meta("operations_row_style", "")) != style_signature:
		portrait.custom_minimum_size = Vector2(portrait_edge, portrait_edge)
		(row.focus as Button).add_theme_font_size_override("font_size", DENSITY.card_name_font_compact if compact_slot else (DENSITY.card_name_font_wide if wide else DENSITY.card_name_font))
		(row.role as Label).add_theme_font_size_override("font_size", DENSITY.card_role_font_wide if wide and not compact_slot else DENSITY.card_role_font)
		(row.status as Label).add_theme_font_size_override("font_size", DENSITY.card_status_font_wide if wide and not compact_slot else DENSITY.card_status_font)
		panel.set_meta("operations_row_style", style_signature)
	portrait.visible = not unit.is_empty()
	_set_portrait(portrait, unit)
	var focus: Button = row.focus
	focus.text = String(unit.get("name", "Freier Platz"))
	focus.tooltip_text = focus.text
	focus.disabled = unit.is_empty()
	var role: Label = row.role
	role.text = String(unit.get("role", "Personal zuweisen"))
	role.tooltip_text = role.text
	var status: Label = row.status
	var loadout: Dictionary = Dictionary(unit.get("loadout", {}))
	# Zweite Zeile nur mit den belegten Teilen ("Anzug / Pistole", "Anzug"): kein haengendes " /" mehr, nichts wird abgeschnitten.
	var gear_parts: PackedStringArray = PackedStringArray()
	for gear_key in ["armor", "weapon_1"]:
		var gear_label: String = String(EQUIPMENT_LABELS.get(String(loadout.get(gear_key, "")), ""))
		if not gear_label.is_empty() and gear_label != "Keine":
			gear_parts.append(gear_label)
	var status_text: String = String(unit.get("status", ""))
	var gear_text: String = " / ".join(gear_parts)
	var status_groups: Array = []
	if not unit.is_empty():
		# Teile, die schon als Rolle darueber stehen ("Pilot"), nicht noch einmal im Status zeigen.
		var status_parts: PackedStringArray = PackedStringArray()
		for status_part in status_text.split(" · ", false):
			if status_part != role.text and not status_parts.has(status_part):
				status_parts.append(status_part)
		if not status_parts.is_empty():
			status_groups.append({"parts": status_parts, "sep": " · "})
		if not gear_parts.is_empty():
			status_groups.append({"parts": gear_parts, "sep": " / "})
	status.set_meta("fit_groups", status_groups)
	_refit_status(status)
	var status_flat: String = " · ".join(PackedStringArray([status_text, gear_text]) if not status_text.is_empty() and not gear_text.is_empty() else PackedStringArray([status_text + gear_text])) if not unit.is_empty() else ""
	status.tooltip_text = status_flat
	panel.tooltip_text = "%s · %s" % [String(unit.get("name", "Freier Platz")), status_flat]
	panel.custom_minimum_size.y = DENSITY.card_empty_min_height if unit.is_empty() else DENSITY.card_min_height
	panel.set("drag_payload", {"type": "homebase_unit_card", "unit_id": String(unit.get("id", "")), "source_context": "operations" if row.assign != null else "team", "label": String(unit.get("name", ""))} if not unit.is_empty() else {})
	var badges: Array = Array(unit.get("badges", []))
	var badge: TextureRect = row.badge
	badge.visible = not badges.is_empty()
	if not badges.is_empty():
		var badge_data: Dictionary = Dictionary(badges[0])
		_set_texture(badge, BADGES.get_badge_asset_path(String(badge_data.get("badge_id", ""))))
		badge.tooltip_text = "Eignungsabzeichen · " + BADGES.format_badge_tooltip(badge_data)
	var selected: bool = not unit.is_empty() and String(unit.get("id", "")) == _focused_id
	if not panel.has_meta("operations_selected") or bool(panel.get_meta("operations_selected")) != selected:
		panel.add_theme_stylebox_override("panel", _card_style(UiTokens.SURFACE_2, UiTokens.AMBER if selected else UiTokens.LINE))
		panel.set_meta("operations_selected", selected)


func _update_team(team: Dictionary, teams: Array) -> void:
	_set_options(_team_selector, teams, _fireteam_id)
	var members: Array = Array(team.get("members", []))
	_team_title.text = "%d / 4 Mitglieder" % members.size()
	_team_drag_source.set("drag_payload", {"type": "fob_fireteam_card", "fireteam_id": _fireteam_id, "label": String(team.get("label", _fireteam_id))} if not team.is_empty() else {})
	for index in range(4):
		var unit: Dictionary = Dictionary(members[index]) if index < members.size() else {}
		_slots[index]["unit_id"] = String(unit.get("id", ""))
		_fill_person(_slots[index], unit)
	_team_note.text = "Trupp an Bord · zum Bearbeiten zurückholen" if bool(team.get("busy", false)) else ""
	if members.size() > 4:
		_team_note.text = "%d weitere Mitglieder in den Charakterdetails/Werkzeugen." % (members.size() - 4)
	_team_note.visible = not _team_note.text.is_empty() and _mode != "mission"
	_update_team_rows(teams)


## Liste "Trupps": je Trupp eine Zeile `TeamRow_<id>`: Fuehrer klein mit Stern (`LeaderStar`), daneben die uebrigen Mitglieder.
## Fuehrer = `lead_unit_id` aus dem Schnappschuss, sonst das erste Mitglied (kein neuer Speicher).
func _update_team_rows(teams: Array) -> void:
	var live: Dictionary = {}
	for team_variant in teams:
		var team: Dictionary = Dictionary(team_variant)
		var id: String = String(team.get("id", ""))
		if id.is_empty():
			continue
		live[id] = true
		if not _team_rows.has(id):
			var row: PanelContainer = DRAG_SURFACE.new()
			row.name = "TeamRow_" + id.validate_node_name()
			row.set("accepted_type", "homebase_unit_card")
			row.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			row.custom_minimum_size.y = 62
			var card_box := VBoxContainer.new()
			card_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
			card_box.add_theme_constant_override("separation", 2)
			row.add_child(card_box)
			var card_title := _label("", 15, CREAM)
			card_title.name = "TeamTitle"
			card_title.autowrap_mode = TextServer.AUTOWRAP_OFF
			card_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
			card_box.add_child(card_title)
			var line := HBoxContainer.new()
			line.name = "LeaderLine"
			line.visible = false  # ersetzt durch die ziehbaren Mitgliederzeilen (Knoten bleiben fuer Pruefer)
			line.mouse_filter = Control.MOUSE_FILTER_IGNORE
			line.add_theme_constant_override("separation", 6)
			card_box.add_child(line)
			var member_rows := VBoxContainer.new()
			member_rows.name = "MemberRows"
			member_rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
			member_rows.add_theme_constant_override("separation", 3)
			card_box.add_child(member_rows)
			var star := _label("Leiter", 13, MUTED)
			star.name = "LeaderStar"
			star.autowrap_mode = TextServer.AUTOWRAP_OFF
			star.mouse_filter = Control.MOUSE_FILTER_IGNORE
			line.add_child(star)
			var leader := _label("", 13, CREAM)
			leader.name = "LeaderName"
			leader.autowrap_mode = TextServer.AUTOWRAP_OFF
			leader.clip_text = true
			leader.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			leader.custom_minimum_size.x = 0
			leader.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			leader.size_flags_stretch_ratio = 0.8
			leader.mouse_filter = Control.MOUSE_FILTER_IGNORE
			line.add_child(leader)
			var members := _label("", 13, MUTED)
			members.name = "Members"
			members.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			members.custom_minimum_size.x = 0
			members.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			members.mouse_filter = Control.MOUSE_FILTER_IGNORE
			line.add_child(members)
			row.gui_input.connect(func(event: InputEvent):
				if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
					_act("focus_fireteam", {"fireteam_id": id}))
			row.connect("payload_dropped", func(data: Dictionary): _act("assign", {"unit_id": String(data.get("unit_id", "")), "fireteam_id": id}))
			_team_rows_host.add_child(row)
			_team_rows[id] = row
		var item: PanelContainer = _team_rows[id]
		var member_list: Array = Array(team.get("members", []))
		var lead_id: String = String(team.get("lead_unit_id", ""))
		var leader_unit: Dictionary = {}
		for member_variant in member_list:
			if String(Dictionary(member_variant).get("id", "")) == lead_id:
				leader_unit = Dictionary(member_variant)
		if leader_unit.is_empty() and not member_list.is_empty():
			leader_unit = Dictionary(member_list[0])
		var others: PackedStringArray = PackedStringArray()
		for member_variant in member_list:
			if String(Dictionary(member_variant).get("id", "")) != String(leader_unit.get("id", "")):
				others.append(String(Dictionary(member_variant).get("name", "")))
		(item.find_child("LeaderStar", true, false) as Control).visible = not leader_unit.is_empty()
		(item.find_child("LeaderName", true, false) as Label).text = String(leader_unit.get("name", String(team.get("label", id))))
		(item.find_child("Members", true, false) as Label).text = ", ".join(others)
		(item.find_child("TeamTitle", true, false) as Label).text = "%s · %d / 4 Mitglieder" % [String(team.get("label", id)), member_list.size()]
		_sync_team_members(item.find_child("MemberRows", true, false) as VBoxContainer, member_list, String(leader_unit.get("id", "")), id)
		item.set("drag_payload", {"type": "fob_fireteam_card", "fireteam_id": id, "label": String(team.get("label", id))})
		item.tooltip_text = "%s · Trupp wählen · auf ein Schiff ziehen zum Boarden" % String(team.get("label", id))
		var selected: bool = id == _fireteam_id
		if not item.has_meta("selected") or bool(item.get_meta("selected")) != selected:
			item.add_theme_stylebox_override("panel", _card_style(UiTokens.SURFACE_2, UiTokens.AMBER if selected else UiTokens.LINE))
			item.set_meta("selected", selected)
	for id in _team_rows.keys():
		if not live.has(id):
			(_team_rows[id] as Control).queue_free()
			_team_rows.erase(id)


## Mitgliederzeilen `TeamMember_<unit_id>` einer Trupp-Karte: je Mitglied ziehbar (Person-Zieh-Daten, Herkunft "team");
## auf die Spalte Personal gezogen loest es dieselbe Aktion wie "Aus Trupp entfernen" aus. Neuaufbau nur bei geaenderten Daten.
func _sync_team_members(host: VBoxContainer, members: Array, leader_id: String, team_id: String) -> void:
	var rows: Array = []
	for member_variant in members:
		var member: Dictionary = Dictionary(member_variant)
		rows.append([String(member.get("id", "")), String(member.get("name", "")), String(member.get("role", ""))])
	var signature: String = JSON.stringify([rows, leader_id])
	if String(host.get_meta("members_signature", "")) == signature:
		return
	host.set_meta("members_signature", signature)
	for child in host.get_children():
		host.remove_child(child)
		child.queue_free()
	for member_variant in members:
		var member: Dictionary = Dictionary(member_variant)
		var unit_id: String = String(member.get("id", ""))
		if unit_id.is_empty():
			continue
		var panel: PanelContainer = DRAG_SURFACE.new()
		panel.name = "TeamMember_" + unit_id.validate_node_name()
		panel.set("accepted_type", "homebase_unit_card")
		panel.set("drag_payload", {"type": "homebase_unit_card", "unit_id": unit_id, "source_context": "team", "label": String(member.get("name", ""))})
		panel.mouse_default_cursor_shape = Control.CURSOR_DRAG
		panel.tooltip_text = "%s · auf die Spalte Personal ziehen, um aus dem Trupp zu lösen" % String(member.get("name", ""))
		panel.add_theme_stylebox_override("panel", _card_style(UiTokens.SURFACE_3, UiTokens.LINE))
		var line := HBoxContainer.new()
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		line.add_theme_constant_override("separation", 6)
		panel.add_child(line)
		if unit_id == leader_id:
			var star := _label("Leiter", 13, MUTED)
			star.autowrap_mode = TextServer.AUTOWRAP_OFF
			star.mouse_filter = Control.MOUSE_FILTER_IGNORE
			line.add_child(star)
		var name_label := _label(String(member.get("name", "")), 14, CREAM)
		name_label.name = "MemberName"
		name_label.autowrap_mode = TextServer.AUTOWRAP_OFF
		name_label.clip_text = true
		name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		name_label.custom_minimum_size.x = 0
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		line.add_child(name_label)
		var role_label := _label(String(member.get("role", "")), 12, MUTED)
		role_label.autowrap_mode = TextServer.AUTOWRAP_OFF
		role_label.clip_text = true
		role_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		role_label.custom_minimum_size.x = 0
		role_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		line.add_child(role_label)
		panel.gui_input.connect(func(event: InputEvent):
			if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
				_act("focus_fireteam", {"fireteam_id": team_id}))
		panel.connect("payload_dropped", func(data: Dictionary): _act("assign", {"unit_id": String(data.get("unit_id", "")), "fireteam_id": team_id}))
		host.add_child(panel)


func _update_equipment(unit: Dictionary, options: Dictionary) -> void:
	_equipment_palette_options = options.duplicate(true)
	_set_portrait(_focused_portrait, unit)
	_focused_name.text = String(unit.get("name", "Mitglied auswählen"))
	_focused_role.text = String(unit.get("role", ""))
	_focused_status.text = String(unit.get("status", ""))
	var loadout: Dictionary = Dictionary(unit.get("loadout", {}))
	for key in _selectors:
		var selector: OptionButton = _selectors[key]
		_set_options(selector, Array(options.get(key, [])), String(loadout.get(key, "")))
		selector.disabled = not bool(unit.get("can_edit", false))
		(_equipment_slots[key] as PanelContainer).set("drag_payload", {"type": "homebase_loadout_item", "key": key, "item_id": String(loadout.get(key, "")), "label": "%s: %s" % [key, String(loadout.get(key, ""))]} if not unit.is_empty() else {})
	_remove_member.disabled = not bool(unit.get("can_remove", false))
	_focused_details.disabled = unit.is_empty()
	_update_equipment_palette()


func _update_flight(craft: Dictionary, snapshot: Dictionary) -> void:
	_craft_id = String(craft.get("id", ""))
	_set_options(_craft_selector, Array(snapshot.get("crafts", [])), _craft_id)
	_set_options(_squad_craft_selector,Array(snapshot.get("crafts",[])),_craft_id)
	_set_texture(_squad_craft_image,String(craft.get("texture_path","")))
	_squad_craft_caption.text="%s · Pilot: %s\n%d Kräfte · %s" % [String(craft.get("name","")),String(craft.get("pilot_name","Nicht zugewiesen")),int(craft.get("passenger_count",0)),String(craft.get("status",""))]
	_set_options(_mission_selector, Array(snapshot.get("missions", [])), String(snapshot.get("mission_id", "")))
	_set_options(_pilot_selector, Array(craft.get("pilot_options", [])), String(craft.get("pilot_id", "")))
	_pilot_selector.disabled = bool(craft.get("busy", false)) or craft.is_empty()
	_pilot_status.text = "An Bord" if bool(craft.get("pilot_aboard", false)) else "Nicht an Bord"
	_pilot_status.add_theme_color_override("font_color", UiTokens.GREEN if bool(craft.get("pilot_aboard", false)) else UiTokens.AMBER)
	_set_texture(_craft_image, String(craft.get("texture_path", "")))
	_stage_name.text = String(craft.get("name", "Heimatbasis"))
	_craft_status.text = String(craft.get("status", "Kein Schiff verfügbar"))
	var status_color: Color = THEME.status_color(_craft_status_key(craft))
	if _craft_status.get_theme_color("font_color") != status_color:
		_craft_status.add_theme_color_override("font_color", status_color)
	_payload_label.text = "%d / %d Kräfte an Bord" % [int(craft.get("aboard_count",0)),int(craft.get("passenger_count", 0))]
	_progress.value = float(craft.get("progress", 0.0))
	_board.disabled = not bool(craft.get("can_board", false))
	_unboard.disabled = not bool(craft.get("can_unboard", false))
	_unboard.visible = bool(craft.get("has_payload", false))
	_start.disabled = not bool(craft.get("can_start", false))
	_start.tooltip_text = String(craft.get("next_step", ""))
	var space_route: bool = bool(Dictionary(Dictionary(snapshot.get("singleplayer", {})).get("space_travel", {})).get("enabled", false))
	var launch_message: String = String(craft.get("next_step", "Schiff vorbereiten"))
	if space_route:
		var readiness: Dictionary = Dictionary(Dictionary(snapshot.get("singleplayer", {})).get("space_launch_readiness_by_craft_id", {})).get(_craft_id, {})
		_start.disabled = _start.disabled or not bool(readiness.get("ok", false))
		if not bool(readiness.get("ok", false)):
			launch_message = String(readiness.get("message", "Abflugbereitschaft wird geprüft …"))
		elif not _start.disabled:
			launch_message = "Bereit zum Abheben in den Mondorbit."
	_launch_reason.text = launch_message
	_launch_reason.add_theme_color_override("font_color", UiTokens.AMBER if _start.disabled else UiTokens.GREEN)
	_start.tooltip_text = launch_message
	_start.text = "Abheben\nMondorbit" if space_route else "Einsatz starten"
	# A location catalogue also exists in ordinary Skirmish. Only the active
	# orbital-route projection changes its selector and launch requirements.
	_mission_selector.visible = not space_route
	_mission_name.visible = not space_route
	_mission_name.text = "Einsatz"
	var inventory: Dictionary = Dictionary(Dictionary(Dictionary(snapshot.get("singleplayer", {})).get("supply", {})).get("inventory", {}))
	_detail_craft = craft
	_detail_fireteams = Array(snapshot.get("fireteams", []))
	# Je belegtem Platz (Reihenfolge wie payload_unit_ids): Trupp (Absetzen/Streifen) und Kartendaten der Person.
	var seat_craft: Dictionary = craft.duplicate()
	var roster_by_id: Dictionary = {}
	for roster_variant in Array(snapshot.get("roster", [])):
		roster_by_id[String(Dictionary(roster_variant).get("id", ""))] = Dictionary(roster_variant)
	var team_of_unit: Dictionary = {}
	for payload_team in Array(craft.get("payload_fireteam_ids", [])):
		for team_variant in _detail_fireteams:
			if String(Dictionary(team_variant).get("id", "")) == String(payload_team):
				for member in Array(Dictionary(team_variant).get("members", [])):
					team_of_unit[String(Dictionary(member).get("id", ""))] = String(payload_team)
	var seat_teams: Array = []
	var seat_units: Array = []
	for seat_unit_id in Array(craft.get("payload_unit_ids", [])):
		seat_teams.append(String(team_of_unit.get(String(seat_unit_id), "")))
		seat_units.append(Dictionary(roster_by_id.get(String(seat_unit_id), {})))
	seat_craft["seat_team_ids"] = seat_teams
	seat_craft["seat_units"] = seat_units
	seat_craft["pilot_unit"] = Dictionary(roster_by_id.get(String(craft.get("pilot_id", "")), {}))
	_ship_detail.update_craft(seat_craft, Dictionary(inventory.get("craft:" + _craft_id, {})))
	_update_ship_strip(Array(snapshot.get("crafts", [])))


## Pilotplatz nimmt nur Personen an, die auch im Auswahlkasten stehen (gleiche Regeln wie Befehl `pilot`); belegtes oder unterwegs befindliches Schiff nimmt nichts an.
func _can_drop_pilot(unit_id: String) -> bool:
	if _detail_craft.is_empty() or bool(_detail_craft.get("busy", false)) or unit_id.is_empty():
		return false
	for option in Array(_detail_craft.get("pilot_options", [])):
		if String(Dictionary(option).get("id", "")) == unit_id:
			return true
	return false

## Trupp auf Passagierplatz/Schiffsdetail: leer = passt; sonst die kurze Meldung fuer das Schiffsdetail.
## Passagierplaetze zaehlen ohne Pilot und Turmschuetze (Aufteilung im Schiffsdetail-Baustein).
func _fireteam_drop_message(team_id: String) -> String:
	if _detail_craft.is_empty() or bool(_detail_craft.get("busy", false)):
		return "Das Schiff ist nicht an der Heimatbasis."
	# Der zugewiesene Pilot steht im Pilotplatz und belegt keinen Passagierplatz: weder die schon Eingestiegenen noch der neue Trupp zaehlen ihn.
	var pilot_id: String = String(_detail_craft.get("pilot_id", ""))
	var gunner_id: String = String(_detail_craft.get("gunner_id", ""))
	var seated: int = 0
	var seated_ids: Array = Array(_detail_craft.get("payload_unit_ids", []))
	if seated_ids.is_empty():
		seated = Array(_detail_craft.get("payload_names", [])).size()
	else:
		for seated_id in seated_ids:
			# Der Turmschuetze sitzt auf seinem eigenen Platz, nicht auf einem Passagierplatz.
			if (pilot_id.is_empty() or String(seated_id) != pilot_id) and (gunner_id.is_empty() or String(seated_id) != gunner_id):
				seated += 1
	var free: int = int(SHIP_DETAIL_SCRIPT.seat_layout(_detail_craft).passengers) - seated
	for team_variant in _detail_fireteams:
		var team: Dictionary = Dictionary(team_variant)
		if String(team.get("id", "")) == team_id:
			var members: int = 0
			for member in Array(team.get("members", [])):
				if pilot_id.is_empty() or String(Dictionary(member).get("id", "")) != pilot_id:
					members += 1
			if Array(team.get("members", [])).is_empty():
				return "Der Trupp hat keine Mitglieder."
			if bool(team.get("busy", false)):
				return "Der Trupp ist schon an Bord."
			if members > free:
				return "Nicht genug Plätze: Trupp hat %d, frei sind %d." % [members, maxi(free, 0)]
			return ""
	return "Trupp nicht verfügbar."

## Schiffsleiste: je Schiff eine Karte `ShipCard_<id>` mit Bild und Name; die gewaehlte hat gelben Rahmen (Meta `selected`).
## Klick waehlt das Schiff (Befehl `craft`), ein daraufgezogener Trupp geht an Bord (Befehl `board`).
func _update_ship_strip(crafts: Array) -> void:
	var live: Dictionary = {}
	for craft_variant in crafts:
		var craft: Dictionary = Dictionary(craft_variant)
		var id: String = String(craft.get("id", ""))
		if id.is_empty():
			continue
		live[id] = true
		if not _ship_cards.has(id):
			var card: PanelContainer = DRAG_SURFACE.new()
			card.name = "ShipCard_" + id.validate_node_name()
			card.set("accepted_type", "fob_fireteam_card")
			card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			var body := VBoxContainer.new()
			body.mouse_filter = Control.MOUSE_FILTER_IGNORE
			body.add_theme_constant_override("separation", 2)
			card.add_child(body)
			var picture := _portrait(Vector2(0, 88))
			picture.name = "Picture"
			picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			body.add_child(picture)
			var caption := _label("", 14, CREAM)
			caption.name = "Caption"
			caption.autowrap_mode = TextServer.AUTOWRAP_OFF
			caption.clip_text = true
			caption.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
			body.add_child(caption)
			card.gui_input.connect(func(event: InputEvent):
				if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
					_pad_selector.set_meta("empty_pad_focus", false)
					_act("craft", {"craft_id": id}))
			card.connect("payload_dropped", func(data: Dictionary): _act("board", {"fireteam_id": String(data.get("fireteam_id", "")), "craft_id": id}))
			_ship_strip.add_child(card)
			_ship_cards[id] = card
		var item: PanelContainer = _ship_cards[id]
		_set_texture(item.find_child("Picture", true, false), String(craft.get("texture_path", "")))
		(item.find_child("Caption", true, false) as Label).text = String(craft.get("name", id))
		item.tooltip_text = "%s · %s" % [String(craft.get("name", id)), String(craft.get("status", ""))]
		var selected: bool = id == _craft_id
		if not item.has_meta("selected") or bool(item.get_meta("selected")) != selected:
			item.add_theme_stylebox_override("panel", _card_style(UiTokens.SURFACE_2, UiTokens.AMBER if selected else UiTokens.LINE))
			item.set_meta("selected", selected)
	for id in _ship_cards.keys():
		if not live.has(id):
			(_ship_cards[id] as Control).queue_free()
			_ship_cards.erase(id)


func _update_pad_options(snapshot: Dictionary) -> void:
	if String(_craft_selector.get_meta("pad_craft", _craft_id)) != _craft_id:
		_pad_selector.set_meta("empty_pad_focus", false)
	var runtime: Dictionary = snapshot.get("singleplayer", {})
	var pads: Array = []
	for pad: Dictionary in runtime.get("base_personnel", {}).get("layout", {}).get("landing_pads", []):
		if bool(pad.get("built", true)):
			pads.append({"id":String(pad.id), "label":"Flugdeck %d" % (pads.size() + 1)})
	var selected_craft_pad := ""
	for craft: Dictionary in runtime.get("crafts", []):
		if String(craft.get("craft_id", "")) == _craft_id:
			selected_craft_pad = String(craft.get("landing_pad_id", ""))
	if not _pad_selector.has_meta("empty_pad_focus") or not bool(_pad_selector.get_meta("empty_pad_focus")):
		_selected_pad_id = selected_craft_pad
	if not pads.any(func(pad:Dictionary): return String(pad.id) == _selected_pad_id):
		_selected_pad_id = String(pads[0].id) if not pads.is_empty() else ""
	_set_options(_pad_selector, pads, _selected_pad_id)
	_pad_selector.visible = not pads.is_empty()
	_pad_selector.disabled = pads.size() < 2
	var empty_pad: bool = bool(_pad_selector.get_meta("empty_pad_focus", false))
	_craft_selector.disabled = empty_pad
	if empty_pad:
		_pilot_selector.disabled = true
		_board.disabled = true
		_unboard.hide()
		_start.disabled = true
		_craft_status.text = "Landepad frei"
		_payload_label.text = "Kein Schiff auf diesem Flugdeck"
		_launch_reason.text = "Schiff über die Auswahl rechts wählen."
		_craft_selector.disabled = false
	# A craft selection is explicit and ends a previous empty-pad inspection.
	_craft_selector.set_meta("pad_craft", _craft_id)


func _pad_selected(index: int) -> void:
	_selected_pad_id = String(_pad_selector.get_item_metadata(index))
	var runtime: Dictionary = _singleplayer_snapshot()
	for craft: Dictionary in runtime.get("crafts", []):
		if String(craft.get("landing_pad_id", "")) == _selected_pad_id:
			_pad_selector.set_meta("empty_pad_focus", false)
			_act("craft", {"craft_id":String(craft.craft_id)})
			return
	_pad_selector.set_meta("empty_pad_focus", true)
	refresh()


func get_launch_action_rects() -> Array[Rect2]:
	var result: Array[Rect2] = []
	# Also used by the campaign hint card: it must not cover any of these actions (Playtest L04).
	var controls: Array = [_start, _board, _unboard, _launch_reason, _base_management_bar, _flight_management_bar, _team_selector, _flyout_close, _nav_toggle] + _nav.values() + _nav_group_toggles.values()
	if _job_board != null:
		controls.append(_job_board.get("_footer"))
	if _inventory_panel != null:
		controls.append(_inventory_panel.get("_rest"))
	for control in controls:
		if control != null and control.is_visible_in_tree():
			result.append(control.get_global_rect())
	return result


static func _craft_status_key(craft: Dictionary) -> String:
	# Presentation only: use the existing snapshot gates, never localized text.
	if craft.is_empty():
		return "neutral"
	if bool(craft.get("busy", false)):
		return "transit"
	if String(craft.get("pilot_id", "")).is_empty():
		return "blocked"
	if bool(craft.get("can_start", false)):
		return "ready"
	if bool(craft.get("has_payload", false)) and float(craft.get("progress", 0.0)) < 100.0:
		return "transit"
	return "pending"


func _set_portrait(rect: TextureRect, unit: Dictionary) -> void:
	var path: String = PORTRAITS.resolve_path(String(unit.get("portrait_id", "")), String(unit.get("portrait_path", ""))) if not unit.is_empty() else ""
	_set_texture(rect, path)


func _set_texture(rect: TextureRect, path: String) -> void:
	if String(rect.get_meta("rendered_path", "__unset")) == path:
		return
	rect.texture = load(path) as Texture2D if not path.is_empty() and ResourceLoader.exists(path) else null
	rect.set_meta("rendered_path", path)


func _set_options(selector: OptionButton, options: Array, selected: String) -> void:
	var stable_options: Array = []
	for option_variant in options:
		var option: Dictionary = Dictionary(option_variant)
		var id: String = String(option.get("id", ""))
		var label: String = String(option.get("label", option.get("name", "")))
		if _selectors.values().has(selector):
			label = String(EQUIPMENT_LABELS.get(id, label))
		stable_options.append({"id": id, "label": label})
	var signature: String = JSON.stringify(stable_options)
	if String(_option_signatures.get(selector.get_instance_id(), "")) != signature:
		selector.clear()
		for option_variant in stable_options:
			var option: Dictionary = Dictionary(option_variant)
			selector.add_item(String(option.get("label", option.get("name", ""))))
			selector.set_item_metadata(selector.item_count - 1, String(option.get("id", "")))
		_option_signatures[selector.get_instance_id()] = signature
	for index in range(selector.item_count):
		if String(selector.get_item_metadata(index)) == selected:
			selector.select(index)
			break


func _layout_columns() -> void:
	if _workspace == null or _columns.size() != 4:
		return
	var available: Vector2 = _workspace.size
	var gap: float = 12.0
	var narrow: bool = available.x < 1450.0 and size.x < 1600.0
	var rects: Dictionary = {}
	var scene_rect := Rect2()
	if _mode == "personnel":
		var roster_width: float = clampf(available.x * 0.25, 280.0, 380.0)
		var equipment_width: float = clampf(available.x * 0.36, 420.0, 620.0)
		rects["roster"] = Rect2(0, 0, roster_width, available.y)
		rects["equipment"] = Rect2(roster_width + gap, 0, equipment_width, available.y)
	elif _mode in ["base", "jobs", "map", "services"]:
		pass
	elif _mode == "squad":
		var roster_width: float = clampf(available.x*0.18,280.0,320.0)
		var squad_width: float = clampf(available.x*0.20,250.0,320.0)
		rects["roster"] = Rect2(0,0,roster_width,available.y)
		rects["squad"] = Rect2(roster_width+gap,0,squad_width,available.y)
		var right_x: float=roster_width+squad_width+gap*2
		rects["equipment"] = Rect2(right_x,0,clampf(available.x*0.36,420.0,620.0),available.y)
	elif _mode == "mission":
		# Flugdeck v2, von links: Schiffsdetail, Schiffsleiste, Liste Trupps, Liste Personal, Rest = Vorschau (nur wenn >= 280).
		var large: bool = available.x >= 1500.0
		var widths: Array = [400.0, 240.0, 330.0, 250.0] if large else [340.0, 200.0, 280.0, 220.0]
		var column_gap: float = 8.0
		var total: float = 0.0
		for width in widths:
			total += float(width)
		var room: float = maxf(available.x - column_gap * 3.0, 0.0)
		if total > room:
			for index in widths.size():
				widths[index] = float(widths[index]) * room / total
		var cursor: float = 0.0
		for index in 4:
			rects[["equipment", "flight", "squad", "roster"][index]] = Rect2(cursor, 0, float(widths[index]), available.y)
			cursor += float(widths[index]) + column_gap
		if large and available.x - cursor >= 280.0:
			scene_rect = Rect2(cursor, 0, available.x - cursor, available.y)
	else:
		var start_x: float = 0.0
		if _mode != "mission":
			var roster_width: float = clampf(available.x * 0.20, 304.0, 560.0)
			rects["roster"] = Rect2(start_x, 0, roster_width, available.y)
			start_x += roster_width + gap
		var squad_width: float = clampf(available.x * (0.25 if narrow else 0.18), 260.0 if narrow else 280.0, 480.0)
		rects["squad"] = Rect2(start_x, 0, squad_width, available.y)
		start_x += squad_width + gap
		var right_width: float = maxf(available.x - start_x, 0.0)
		var footer_height: float = minf(250.0, available.y)
		var top_height: float = maxf(available.y - footer_height - gap, 0.0)
		var equipment_width: float = clampf(right_width * 0.38, 380.0, 520.0)
		rects["equipment"] = Rect2(start_x, 0, equipment_width, available.y)
		scene_rect = Rect2(start_x + equipment_width + gap, 0, maxf(right_width - equipment_width - gap, 0.0), top_height)
		rects["flight"] = Rect2(scene_rect.position.x, top_height + gap, scene_rect.size.x, footer_height)
	for control in [_squad_craft_selector, _squad_craft_image, _squad_craft_caption]:
		control.visible = _mode != "mission"
	var flight_view: bool = _mode == "mission"
	_equipment_scroll.visible = not flight_view
	_ship_detail.get_parent().visible = flight_view
	_slots_scroll.visible = not flight_view
	_team_list_scroll.visible = flight_view
	# Flugdeck: jeder Trupp ist eine Karte, Auswahlliste und Kopfzeile bleiben als Knoten, sind aber unsichtbar.
	_team_selector.visible = not flight_view
	_team_drag_source.visible = not flight_view
	(_columns.equipment.get_meta("title_label") as Label).text = "Schiffsdetail" if flight_view else "Lager & Ausrüstung"
	(_columns.squad.get_meta("title_label") as Label).text = "Trupps" if flight_view else "Trupp"
	_compact_rows(flight_view)
	for key in _columns:
		var panel: Control = _columns[key]
		panel.visible = rects.has(key)
		if panel.visible:
			var rect: Rect2 = rects[key]
			panel.position = rect.position
			panel.size = rect.size
	_preview_layout_rect = scene_rect
	if _reference_stage != null:
		_reference_stage.visible = scene_rect.size.x > 0 and scene_rect.size.y > 0
		_reference_stage.position = scene_rect.position
		_reference_stage.size = scene_rect.size
		_layout_reference_stage()
	_layout_base_surface()
	_layout_workspace_flyout()
	if _identity_row != null:
		var equipment_panel: Control = _columns.equipment
		_identity_row.vertical = equipment_panel.size.x < 310.0
		var portrait_edge: float = 224.0 if available.x > 2200.0 else (112.0 if narrow else 176.0)
		_focused_portrait.custom_minimum_size = Vector2(portrait_edge, portrait_edge)
		var identity_size: int = 30 if available.x > 2200.0 else (23 if narrow else 26)
		if _focused_name.get_theme_font_size("font_size") != identity_size:
			_focused_name.add_theme_font_size_override("font_size", identity_size)


## Schmale Personalzeilen im Flugdeck (Spalte 220-250 breit): Textblock und Abzeichen duerfen schrumpfen.
func _compact_rows(compact: bool) -> void:
	for item_variant in _rows.values():
		var item: Dictionary = item_variant
		(item.text as Control).custom_minimum_size.x = 40.0 if compact else 100.0
		(item.badge as Control).custom_minimum_size.x = 0.0 if compact else 20.0
		if item.assign != null:
			(item.assign as Control).custom_minimum_size.x = 30.0 if compact else float(DENSITY.card_action_size.x)
		# Engere Abstaende in der schmalen Flugdeck-Spalte: mehr Breite fuer den Text (Name, Rolle, Status in einer Zeile).
		var card_row: Node = (item.root as Control).get_child(0) if (item.root as Control).get_child_count() > 0 else null
		if card_row is BoxContainer:
			(card_row as BoxContainer).add_theme_constant_override("separation", 4 if compact else 9)


func _open_base_management(section: String) -> void:
	_right_flyout_active=true;_flyout_kind=section
	if section == "inventory":
		_act("navigate", {"mode":"squad"})
		_start_workspace_flyout_animation()
		return
	_act("navigate", {"mode":"services"})
	_services_view.call("set_section", section)
	_start_workspace_flyout_animation()


func _navigate_from_sidebar(mode:String)->void:
	_right_flyout_active=mode=="jobs"
	_flyout_kind=mode if _right_flyout_active else ""
	_act("navigate",{"mode":mode})
	if _right_flyout_active:_start_workspace_flyout_animation()


func _close_workspace_flyout()->void:
	_right_flyout_active=false
	_act("navigate",{"mode":"base"})


func _workspace_flyout_panel()->Control:
	if _flyout_kind=="inventory":return _columns.equipment
	return _job_board if _flyout_kind=="jobs" else _services_view

func is_workspace_flyout_open()->bool:
	return _right_flyout_active


func get_overlay_safe_rect() -> Rect2:
	var safe := get_viewport_rect()
	if _base != null:
		var dock: Rect2 = _base.call("get_command_dock_rect")
		if dock.has_area() and safe.intersects(dock):
			safe.size.y = maxf(0.0, minf(safe.end.y, dock.position.y - 8.0) - safe.position.y)
	return safe


func _on_command_dock_geometry_changed() -> void:
	call_deferred("_layout_workspace_flyout")
	var screen := _owner_screen()
	if screen != null and bool(screen.get("_character_sheet_open")):
		screen.call_deferred("_apply_character_popup_rect")


func _layout_workspace_flyout()->void:
	if _flyout_scrim==null:return
	_layout_nav_dock_spacer()
	_flyout_scrim.visible=_right_flyout_active;_flyout_close.visible=_right_flyout_active
	_focused_portrait.visible=true
	for node:Control in [_services_view,_job_board,_columns.equipment]:node.z_index=0
	if not _right_flyout_active:
		for node:Control in [_services_view,_job_board]:node.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		return
	var panel:=_workspace_flyout_panel()
	# GUI picking follows sibling order, not CanvasItem z_index.
	# Keep the displayed flyout ahead of the outside-click scrim for input too.
	_workspace.move_child(panel, _workspace.get_child_count() - 1)
	_workspace.move_child(_flyout_close, _workspace.get_child_count() - 1)
	var width:float=minf(_workspace.size.x,clampf(_workspace.size.x*.72,720,1040))
	if _flyout_kind == "build": width = minf(_workspace.size.x, clampf(_workspace.size.x * 0.38, 380.0, 500.0))
	if _flyout_kind=="inventory":width=minf(_workspace.size.x,840)
	for column:Control in _columns.values():column.visible=column==panel
	_reference_stage.hide()
	var available_height: float = maxf(1.0, minf(_workspace.size.y, get_overlay_safe_rect().end.y - _workspace.global_position.y))
	# The job dossier keeps its readable picture strip at either resolution;
	# extra desktop height should not push its actions below a blank half-page.
	if _flyout_kind == "jobs": available_height = minf(available_height, 500.0)
	panel.z_index=2;panel.set_anchors_preset(Control.PRESET_TOP_LEFT);panel.size=Vector2(width,available_height)
	if _flyout_tween==null or not _flyout_tween.is_running():panel.position=Vector2.ZERO
	_flyout_close.position=Vector2(width-44,8);_flyout_close.size=Vector2(34,30)


func _start_workspace_flyout_animation()->void:
	_layout_workspace_flyout()
	if _flyout_tween!=null:_flyout_tween.kill()
	var panel:=_workspace_flyout_panel();panel.position.x=-36;panel.modulate.a=.3
	_flyout_tween=create_tween().set_parallel(true)
	_flyout_tween.tween_property(panel,"position:x",0.0,.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_flyout_tween.tween_property(panel,"modulate:a",1.0,.18)


func _layout_nav_dock_spacer() -> void:
	if _nav_dock_spacer == null or _nav_column == null:
		return
	var overlap := maxf(0.0, _nav_column.get_global_rect().end.y - get_overlay_safe_rect().end.y)
	if not is_equal_approx(_nav_dock_spacer.custom_minimum_size.y, overlap):
		_nav_dock_spacer.custom_minimum_size.y = overlap


## Gemeinsame Form aller Leistenknoepfe: Schrift, Groesse, einzeilig, linksbuendig, Icon links, gleiche Rahmenform.
func _nav_style(button: Button, icon_key: String, icon_size: int) -> void:
	THEME.style_command_button(button, "neutral")
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.add_theme_font_override("font", THEME.get_heading_font())
	button.add_theme_font_size_override("font_size", DENSITY.nav_font)
	button.icon = NAV_ICONS.get_icon(icon_key)
	button.expand_icon = true
	button.add_theme_constant_override("icon_max_width", icon_size)
	button.autowrap_mode = TextServer.AUTOWRAP_OFF
	button.clip_text = true


func _nav_button(text: String, icon_key: String, height: float, icon_size: int) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size.y = height
	_nav_style(button, icon_key, icon_size)
	return button


## Unterpunkt (Basis: Bauen, Werkstatt, Lager, Datenterminal; Flugdeck: RRR-Service): alle gleich gross, leicht eingerueckt.
func _nav_sub_button(text: String, icon_key: String) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(DENSITY.nav_sub_width, DENSITY.nav_sub_height)
	button.size_flags_horizontal = Control.SIZE_SHRINK_END
	_nav_style(button, icon_key, DENSITY.nav_sub_icon)
	return button


func _nav_group_header(button: Button, key: String) -> HBoxContainer:
	# Playtest L16: a submenu folds only on an explicit click, never on pointer exit.
	var row := HBoxContainer.new()
	row.name = "NavigationHeader_" + key
	row.add_theme_constant_override("separation", 2)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(button)
	var toggle := _button("", false)
	toggle.icon = NAV_ICONS.get_icon("nav_collapse")
	toggle.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toggle.add_theme_constant_override("icon_max_width", 16)
	toggle.name = "ToggleSubmenu_" + key
	toggle.custom_minimum_size = Vector2(DENSITY.nav_toggle_size.x, button.custom_minimum_size.y)
	toggle.pressed.connect(_toggle_nav_group.bind(key))
	row.add_child(toggle)
	_nav_group_toggles[key] = toggle
	return row


## Leistenknopf fuer das Ein-/Ausklappen anmelden: Beschriftung, Icon, Hilfetext und Ausgangsform merken.
func _register_nav_item(button: Button, label: String, icon_key: String, tip: String = "") -> void:
	button.set_meta("nav_label", label)
	button.set_meta("nav_icon_key", icon_key)
	button.set_meta("nav_tip", tip)
	button.set_meta("nav_expanded_icon", button.icon)
	button.set_meta("nav_min", button.custom_minimum_size)
	button.set_meta("nav_hflags", button.size_flags_horizontal)
	button.set_meta("nav_align", button.alignment)
	button.set_meta("nav_icon_max", button.get_theme_constant("icon_max_width"))
	_nav_items.append(button)


func _set_nav_tip(button: Button, tip: String) -> void:
	button.set_meta("nav_tip", tip)
	_update_nav_tooltip(button)


func _update_nav_tooltip(button: Button) -> void:
	var tip := String(button.get_meta("nav_tip", ""))
	if _nav_collapsed:
		var label := String(button.get_meta("nav_label", ""))
		button.tooltip_text = label if tip.is_empty() else "%s · %s" % [label, tip]
	else:
		button.tooltip_text = tip


func is_nav_collapsed() -> bool:
	return _nav_collapsed


func set_nav_collapsed(collapsed: bool) -> void:
	_nav_collapsed = collapsed
	_apply_nav_collapsed()


## Eingeklappt: nur Icons (alle gleich gross, mindestens 44 x 44), Beschriftung als Tooltip, Leiste nur so breit wie Icon + Rand.
## Der frei gewordene Platz faellt dem Inhalt rechts zu (Workspace dehnt sich).
func _apply_nav_collapsed() -> void:
	if _nav_column == null or _nav_toggle == null:
		return
	var width: float = float(DENSITY.nav_collapsed_width if _nav_collapsed else DENSITY.nav_width)
	_nav_column.custom_minimum_size.x = width
	_nav_inner.custom_minimum_size.x = width
	for button: Button in _nav_items:
		if _nav_collapsed:
			button.text = ""
			button.icon = NAV_ICONS.get_icon(String(button.get_meta("nav_icon_key")))
			button.expand_icon = true
			button.alignment = HORIZONTAL_ALIGNMENT_CENTER
			button.custom_minimum_size = Vector2(DENSITY.nav_collapsed_button, DENSITY.nav_collapsed_button)
			button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			button.add_theme_constant_override("icon_max_width", DENSITY.nav_icon)
		else:
			button.text = String(button.get_meta("nav_label"))
			button.icon = button.get_meta("nav_expanded_icon")
			button.alignment = button.get_meta("nav_align")
			button.custom_minimum_size = button.get_meta("nav_min")
			button.size_flags_horizontal = int(button.get_meta("nav_hflags"))
			button.add_theme_constant_override("icon_max_width", int(button.get_meta("nav_icon_max")))
		_update_nav_tooltip(button)
	for toggle: Button in _nav_group_toggles.values():
		toggle.visible = not _nav_collapsed
	# Ohne Pfeile liesse sich eine zugeklappte Gruppe nicht mehr oeffnen: eingeklappt sind alle Gruppen offen dargestellt,
	# ausgeklappt gilt wieder der gemerkte Zustand (_nav_group_open bleibt unberuehrt).
	_apply_nav_groups()
	_nav_toggle.text = "" if _nav_collapsed else "Einklappen"
	_nav_toggle.icon = NAV_ICONS.get_icon("nav_expand" if _nav_collapsed else "nav_collapse")
	_nav_toggle.alignment = HORIZONTAL_ALIGNMENT_CENTER if _nav_collapsed else HORIZONTAL_ALIGNMENT_LEFT
	_nav_toggle.tooltip_text = "Leiste ausklappen" if _nav_collapsed else "Leiste einklappen"


func _toggle_nav_group(key: String) -> void:
	set_nav_group_open(key, not bool(_nav_group_open.get(key, true)))


func set_nav_group_open(key: String, open: bool) -> void:
	_nav_group_open[key] = open
	_apply_nav_groups()
	_save_nav_groups()


func set_interface_settings_path_for_tests(path: String) -> void:
	_interface_settings_path = path


func _apply_nav_groups() -> void:
	for key: String in _nav_group_toggles:
		var open := bool(_nav_group_open.get(key, true))
		var bar: Control = _base_management_bar if key == "base" else _flight_management_bar
		if bar != null:
			bar.visible = open or _nav_collapsed
		var toggle: Button = _nav_group_toggles[key]
		toggle.icon = NAV_ICONS.get_icon("nav_collapse" if open else "nav_expand")
		toggle.tooltip_text = "Untermenü einklappen" if open else "Untermenü aufklappen"


func _load_nav_groups() -> void:
	var config := ConfigFile.new()
	if config.load(_interface_settings_path) != OK:
		return
	for key: String in _nav_group_open:
		_nav_group_open[key] = bool(config.get_value("interface", "nav_open_" + key, _nav_group_open[key]))


func _save_nav_groups() -> void:
	var config := ConfigFile.new()
	var error := config.load(_interface_settings_path)
	if error != OK and error != ERR_FILE_NOT_FOUND:
		return
	for key: String in _nav_group_open:
		config.set_value("interface", "nav_open_" + key, bool(_nav_group_open[key]))
	config.save(_interface_settings_path)


func _terminal_requested(id: String) -> void:
	if id=="refuel":_open_base_management("ship");return
	if id=="workshop":_open_base_management("workshop");return
	if id=="jobs":_navigate_from_sidebar("jobs");return
	var target: String = "personnel" if id == "personnel" else ("squad" if id == "team" else ("jobs" if id == "jobs" else ("services" if id == "refuel" else "mission")))
	_act("navigate", {"mode": target})


func _singleplayer_snapshot() -> Dictionary:
	var screen: Control = _owner_screen()
	return Dictionary(screen.call("get_operations_snapshot").get("singleplayer", {})) if screen != null else {}


func _singleplayer_request(operation: String, payload: Dictionary = {}) -> Dictionary:
	var screen: Control = _owner_screen()
	return screen.call("request_operation", operation, payload) if screen != null else {"ok": false}


func _update_base_surface(snapshot: Dictionary) -> void:
	if _base == null:
		return
	var screen: Control = _owner_screen()
	if screen != null and screen.has_method("get_base_personnel_runtime"):
		_base.call("configure_personnel_runtime", screen.call("get_base_personnel_runtime"), Callable(screen, "request_operation"))
	var runtime: Dictionary = snapshot.get("singleplayer", {})
	if runtime.is_empty():
		_base.call("set_active", (_mode == "base" or _right_flyout_active) and is_visible_in_tree())
		return
	_base.call("set_transport_snapshot", runtime)
	_ship_preview_context = _project_ship_context(runtime)
	var caption: String = String(_ship_preview_context.get("caption", ""))
	_stage_caption.text = caption
	_ship_backdrop.call("set_context", _ship_preview_context)
	_craft_image.visible = String(_ship_preview_context.get("kind", "")) == "space"
	_layout_base_surface()


func _layout_base_surface() -> void:
	if _base == null or _reference_stage == null:
		return
	# PanelContainer clamps an empty rectangle to its 16x12 style minimum.
	# Only the actual computed workspace rectangle authorizes a 3D preview.
	var has_preview: bool = _mode in ["squad", "mission"] and _preview_layout_rect.size.x >= 32.0 and _preview_layout_rect.size.y >= 32.0 and is_visible_in_tree()
	if (_mode == "base" or _right_flyout_active) and is_visible_in_tree():
		_reference_stage.hide()
		_base.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		if _skirmish_shop != null and _skirmish_shop.visible:
			_base.offset_left = _skirmish_shop.size.x + 12
		_base.call("set_active", true)
	elif has_preview and String(_ship_preview_context.get("kind", "")) == "base_pad":
		_base.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
		_base.position = _preview_layout_rect.position
		_base.size = _preview_layout_rect.size
		_reference_stage.hide()
		_base.call("set_pad_preview", true, _craft_id, _selected_pad_id)
	else:
		_base.call("set_active", false)
		_reference_stage.visible = has_preview


func _project_ship_context(runtime: Dictionary) -> Dictionary:
	var craft: Dictionary = {}
	for entry in Array(runtime.get("crafts", [])):
		if String(entry.get("craft_id", "")) == _craft_id:
			craft = entry
			break
	if not _selected_pad_id.is_empty() and String(craft.get("landing_pad_id", "")) != _selected_pad_id:
		return {"kind":"base_pad", "phase":"grounded", "caption":"Flugdeck · freies Landepad", "landing_pad_id":_selected_pad_id}
	var travel: Dictionary = runtime.get("space_travel", {})
	var phase: String = String(travel.get("phase", "grounded"))
	if String(travel.get("craft_id", "")) == _craft_id and phase in ["orbit", "quantum", "stopped", "approach"]:
		var context: Dictionary = travel.duplicate(true)
		context["kind"] = "space"
		var orbit: String = String(travel.get("orbit_id", ""))
		var orbit_name := DISPLAY.orbit_name(orbit, travel)
		var target_name := DISPLAY.orbit_name(String(travel.get("target_orbit_id", "")), travel)
		match phase:
			"orbit": context["caption"] = "Im Weltraum · " + orbit_name
			"quantum": context["caption"] = "Warp-Sprung → %s · %d %%" % [target_name, roundi(float(travel.get("progress", 0.0)) * 100)]
			"stopped": context["caption"] = "Im Weltraum · Sprung abgebrochen, Position gehalten"
			"approach": context["caption"] = "Ortsanflug · %s wird verlassen" % orbit_name
		return context
	if not Dictionary(craft.get("pad_visual",{})).is_empty():
		return {"kind":"base_pad","phase":String(craft.pad_visual.phase),"craft_id":_craft_id,"landing_pad_id":String(craft.get("landing_pad_id","")),"caption":"Mondbasis · An-/Abflug am tatsächlichen Landepad"}
	if not craft.is_empty() and bool(craft.get("visible_on_pad", false)) and String(craft.get("location_id", "")) == "homebase":
		return {"kind": "base_pad", "phase": "grounded", "craft_id": _craft_id, "landing_pad_id": String(craft.get("landing_pad_id", "")), "caption": "Mondbasis · Schiff auf seinem Landepad"}
	var location_id: String = String(craft.get("location_id", ""))
	var location: Dictionary = Dictionary(Dictionary(runtime.get("campaign", {})).get("locations", {})).get(location_id, {})
	return {"kind": "location", "phase": phase if String(travel.get("craft_id", "")) == _craft_id else "", "craft_id": _craft_id, "caption": "Schiff am Zielort · " + DISPLAY.location_name(location_id, location)}


func get_presentation_snapshot() -> Dictionary:
	var rects: Dictionary = {}
	for key in _columns:
		var column: Control = _columns[key]
		rects[key] = {"rect": Rect2(column.global_position, column.size), "visible": column.is_visible_in_tree()}
	var minimum_name_width: float = INF
	var minimum_row_width: float = INF
	var minimum_portrait_width: float = INF
	var minimum_assign_width: float = INF
	var single_line_roles: bool = true
	for row_variant in _rows.values():
		var row: Dictionary = Dictionary(row_variant)
		var row_root: Control = row.root
		if not row_root.is_visible_in_tree():
			continue
		var focus: Button = row.focus
		var portrait: TextureRect = row.portrait
		var assign: Button = row.assign
		var role: Label = row.role
		var status: Label = row.status
		minimum_name_width = minf(minimum_name_width, focus.size.x)
		minimum_row_width = minf(minimum_row_width, row_root.size.x)
		minimum_portrait_width = minf(minimum_portrait_width, portrait.size.x)
		minimum_assign_width = minf(minimum_assign_width, assign.size.x)
		single_line_roles = single_line_roles and role.autowrap_mode == TextServer.AUTOWRAP_OFF and status.autowrap_mode == TextServer.AUTOWRAP_OFF
	var mission_navigation: Button = _nav.mission
	return {"presenter": "homebase_operations_20261105", "refresh_count": _refresh_count,
		"row_create_count": _row_create_count, "cached_row_count": _rows.size(),
		"team_slot_count": _slots.size(), "loadout_selector_count": _selectors.size(),
		"mode": _mode, "columns": rects, "visible": is_visible_in_tree(),
		"base_active": _mode == "base" and is_visible_in_tree(), "poll_seconds": REFRESH_SECONDS,
		"focused_portrait_rect": Rect2(_focused_portrait.global_position, _focused_portrait.size),
		"focused_portrait_stretch_mode": _focused_portrait.stretch_mode,
		"workspace_size": _workspace.size,
		"roster_minimum_name_width": minimum_name_width if is_finite(minimum_name_width) else 0.0,
		"roster_minimum_row_width": minimum_row_width if is_finite(minimum_row_width) else 0.0,
		"roster_minimum_portrait_width": minimum_portrait_width if is_finite(minimum_portrait_width) else 0.0,
		"roster_minimum_assign_width": minimum_assign_width if is_finite(minimum_assign_width) else 0.0,
		"roster_role_status_single_line": single_line_roles,
		"mission_navigation_visible": mission_navigation.is_visible_in_tree(),
		"mission_navigation_rect": Rect2(mission_navigation.global_position, mission_navigation.size),
		"ship_preview_path": String(_craft_image.get_meta("rendered_path", "")),
		"reference_stage_visible": _reference_stage != null and _reference_stage.is_visible_in_tree(),
		"reference_stage_rect": _reference_stage.get_global_rect() if _reference_stage != null else Rect2(),
		"reference_stage_source": "res://scripts/meta/ship_context_backdrop.gd",
		"reference_stage_kind": String(_ship_preview_context.get("kind", "unavailable")),
		"ship_preview_phase": String(_ship_preview_context.get("phase", "")),
		"ship_preview_caption": _stage_caption.text,
		"ship_preview_visible": (_base.is_visible_in_tree() and _mode != "base") or _reference_stage.is_visible_in_tree(),
		"ship_preview_rect": _base.get_global_rect() if _base.is_visible_in_tree() and _mode != "base" else _reference_stage.get_global_rect(),
		"base": _base.call("get_exploration_snapshot") if _base != null else {}}


func _label(value: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = value
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _portrait(minimum: Vector2) -> TextureRect:
	var portrait := TextureRect.new()
	portrait.custom_minimum_size = minimum
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return portrait


func _option(parent: Control, node_name: String) -> OptionButton:
	var option := OptionButton.new()
	option.name = node_name
	option.custom_minimum_size.y = DENSITY.option_height
	option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	option.fit_to_longest_item = false
	option.clip_text = true
	option.add_theme_font_size_override("font_size", DENSITY.option_font)
	parent.add_child(option)
	return option


func _button(value: String, primary: bool) -> Button:
	var button := Button.new()
	button.text = value
	button.custom_minimum_size.y = DENSITY.button_primary_height if primary else DENSITY.button_height
	button.add_theme_font_size_override("font_size", DENSITY.button_font)
	# O2: Hauptknopf AMBER; sonst Fläche SURFACE_2, Überfahren SURFACE_3 mit Rand TEXT_DISABLED, Gedrückt INK mit Rand LINE.
	button.add_theme_stylebox_override("normal", _button_style(UiTokens.AMBER if primary else UiTokens.SURFACE_2, UiTokens.AMBER if primary else UiTokens.LINE))
	button.add_theme_stylebox_override("hover", _button_style(UiTokens.AMBER.lightened(0.14) if primary else UiTokens.SURFACE_3, UiTokens.AMBER.lightened(0.2) if primary else UiTokens.TEXT_DISABLED))
	button.add_theme_stylebox_override("pressed", _button_style(UiTokens.AMBER.darkened(0.08) if primary else UiTokens.INK, UiTokens.AMBER.lightened(0.4) if primary else UiTokens.LINE))
	button.add_theme_color_override("font_color", INK if primary else CREAM)
	return button


func _button_style(background: Color, border: Color) -> StyleBoxFlat:
	var style: StyleBoxFlat = _style(background, border)
	style.content_margin_top = DENSITY.button_padding_y
	style.content_margin_bottom = DENSITY.button_padding_y
	return style


func _card_style(background: Color, border: Color) -> StyleBoxFlat:
	var style: StyleBoxFlat = _style(background, border)
	style.content_margin_top = DENSITY.card_padding_y
	style.content_margin_bottom = DENSITY.card_padding_y
	return style


func _style(background: Color, border: Color) -> StyleBoxFlat:
	return THEME.new_box(background, border, 1, Vector4(8, 6, 8, 6))

extends PanelContainer
## Read-only system map. Requests never move ships or load missions locally.
const APP_THEME = preload("res://scripts/ui/smart_mobile_theme.gd")
const DISPLAY = preload("res://scripts/mission/campaign_display_catalog.gd")
const NAVIGATION = preload("res://scripts/ui/star_map_navigation_tree.gd")
const CANVAS = preload("res://scripts/ui/star_map_canvas.gd")
const WORLD_MAPS = preload("res://scripts/ui/world_map_catalog.gd")
const ORBIT_CANVAS = preload("res://scripts/ui/orbit_area_canvas.gd")
const WING_PANEL = preload("res://scripts/ui/space_wing_panel.gd")
const GRID = preload("res://scripts/core/strategic_hex_grid.gd")
const SERVICE_ROUTE_PROJECTION = preload("res://scripts/ui/polisa_service_route_projection.gd")
const TANKER_PANEL = preload("res://scripts/ui/emergency_tanker_panel.gd")
const SHELL_HEADER = preload("res://scripts/ui/shell/ui_shell_header.gd")
const SHELL_RAIL = preload("res://scripts/ui/shell/ui_shell_rail.gd")
const SHELL_DRAWER = preload("res://scripts/ui/shell/ui_shell_drawer.gd")
const SHELL_ICONS = preload("res://scripts/ui/shell/ui_shell_icons.gd")
const SHELL_STYLE = preload("res://scripts/ui/shell/ui_shell_style.gd")
const PRESENCE = preload("res://scripts/ui/location_presence_projection.gd")
const MODE_BUTTON_WIDTH := 112.0
const MODE_BUTTON_HEIGHT := float(UiTokens.H_COMPACT)
## Paket O5c: Leiste der Sternkarte (Kennung, Zeichen, Name, Elternpunkt, neue Gruppe). Gleicher Baustein wie in der Heimatbasis.
const RAIL_ENTRIES: Array = [
	["base", "base", "Basis", "", false],
	["mission", "mission", "Flugdeck", "", true],
	["squad", "squad", "Trupp", "", false],
	["map", "map", "Sternkarte", "", true],
	["orbit", "orbit", "OM-Karte", "map", false],
	["fuel", "treibstoff", "Reichweite", "map", false],
]
## Schubladen-Breite (Plan: 360 / 560 / 840).
const DRAWER_WIDTH := 360
## Paket O9: drei Kartenfilter (Kennung, Zeichen, Text). Daten: Auftraege (campaign.jobs), Handel (trade_offers.json),
## Erreichbar (space_travel.fuel_reachability: ganzer Hinweg gedeckt).
const MAP_FILTERS: Array = [["jobs", "jobs", "Aufträge"], ["trade", "gut_waren", "Handel"], ["reach", "treibstoff", "Erreichbar"]]
## Befehlsleiste Teil 3 (06.12.2026): gerenderte Icons der Filterchips (20 px, eigene Farben). Fehlt eine Datei, bleibt das Strichzeichen.
const COMMAND_ICONS := preload("res://scripts/ui/command_icon_set.gd")
const MAP_FILTER_RENDER := {"jobs": "auftraege", "trade": "handel", "reach": "erreichbar"}
const FILTER_RENDER_ICON := 20
const HELP_TEXT := "Systembaum: Welten, Karten und ihre Orte ansehen oder Ziel wählen.\nPlanet oder Orbitmarker anklicken: Kurs ansehen, dann Start (Enter).\nDoppelklick auf Welt, Karte oder Kartenschild: hineinzoomen, bei fernen Karten Kurs setzen.\nRechtsklick auf freie Fläche oder Esc: Kurs verwerfen.\nAlt halten: Treibstoff und Reichweite.\nFilter oben an der Karte: Aufträge, Handel, Erreichbar."
## Gueterzeichen je Ort, einmal aus den eingefrorenen Daten gelesen (nur lesen).
static var _goods_cache: Dictionary = {}
static var _goods_loaded := false
## Klick auf einen Orbitmarker merkt das Ziel nur vor (orbit_previewed); erst "Start" fliegt los und sendet orbit_requested.
signal orbit_previewed(orbit_id: String, marker_id: String)
signal orbit_requested(orbit_id: String, marker_id: String)
## Selbst fliegen: Die Ansicht ist nach dem Start von selbst auf die Orbit-Karte gewechselt.
signal orbit_view_opened(craft_id: String)
var _flight_status: Label
var _arrival_note := ""
var _orbit_view_wanted := 0
var _provider: Callable
var _commands: Callable
var _area_provider: Callable
var _orbit_canvas: Control
var _orbit_button: Button
var _system_button: Button
var _orbit_center: Button
var _pending_jump: Dictionary = {}
## Statuszeile nach dem Doppelklick auf einen fernen Ort ("Kurs zu <Ort> gesetzt – Start drücken"); gilt, solange der Kurs vorgemerkt ist.
var _course_notice := ""
var _course_box: VBoxContainer
var _course_text: Label
var _course_heading: Label
var _course_start: Button
var _mode_row: HBoxContainer
var _mode_auto: Button
var _mode_manual: Button
var _course_start_ok := true
var _open_orbit_on_arrival := false
var _outbound_hint_key := ""
var _arrival_saw_quantum := false
var _arrival_attempts := 0
var _arrival_target: Dictionary = {}
var _station_dock: Button
var _orbit_craft_id := ""
var _orbit_visible := false
var _orbit_availability_signature := ""
var _move_sequence := 0
var _move_session := ""
var _runtime: Dictionary = {}
var _last_preparation_status := ""
var _elapsed := 0.0
var _built := false
var _canvas: Control
var _status: Label
var _selection: Label
var _job_guidance: Label
var _fuel_help: Label
var _show_fuel_help := false
var _fuel_toggle: Button
var _fuel_pinned := false
var _tanker_panel: VBoxContainer
var _tanker_view_provider: Callable
var _boundary: Label
var _error: Label
var _progress: ProgressBar
var _abort: Button
var _approach: Button
var _land: Button
var _close: Button
var _view_homebase: Button
var _destination_ids: PackedStringArray = []
var _fleet_selector: OptionButton
var _wing_panel
## OM-Karte (Orbit-Ansicht): Titel mit dem Namen des Orbits statt der Systemzeile, links die Schiffs-/Gruppenliste statt des Systembaums.
var _system_caption: Label
var _orbit_left: PanelContainer
var _orbit_left_box: VBoxContainer
var _details_information: VBoxContainer
var _details_bottom: VBoxContainer
var _details_side: HBoxContainer
var _details_grid: GridContainer
var _details_tools: VBoxContainer
var _details_route: VBoxContainer
var _visit_list: VBoxContainer
var _visit_buttons: Dictionary={}
## Eigene Kraefte je Ort (EINSATZ_RUECKWEG_STERNKARTE_2026_12_05): Leseprojektion des Snapshots und ihre Ortspanel-Bloecke.
var _presence: Dictionary = {}
var _presence_list: VBoxContainer
var _presence_rows: Dictionary = {}
var _details: PanelContainer
var _navigation: Tree
## Usability M1 (A4): der vorgemerkte Kurs ist der selbst gesetzte Heimkurs nach dem Abheben.
var _auto_home_course := false
var _navigation_toggle: Button
var _map_column: VBoxContainer
var _destination_picture: TextureRect
var _picture_location := ""
var _destination_heading: Label
## Rahmen (O5c): nur im Vollbild (Elternknoten CanvasLayer oder Fenster); die eingebettete RegionMap bleibt ohne Rahmen.
var _framed := false
var _heading_row: HBoxContainer
var _shell_header: Control
var _shell_rail: Control
var _shell_area: Control
var _shell_drawer: Control
## UI-Baukasten im Rahmen an (Kartenspalten und Knoepfe in der Panzerplatte); Nachkleiden ueber UiKit.watch, nicht pro Frame.
const KIT_ENABLED: bool = true
var _help_label: Label
var _stats_signature := ""
var _wing_forced_open := false
## Kartenfilter (O9): Kennung -> an/aus, Knoepfe je Kennung.
var _map_filters: Dictionary = {}
var _filter_buttons: Dictionary = {}
var _filter_row: HBoxContainer
var _filter_count: Label

## tanker_view_provider (optional): rein lesender Zugang zur Auskunft des Nottankdienstes, Aufruf mit der Schiffskennung
## (craft_id) -> Dictionary. Ohne ihn (eingebettete Karte, Test-Stubs) bleibt das Tankerfeld verborgen und fragt nichts.
func configure(snapshot_provider: Callable, command_handler: Callable, area_provider: Callable = Callable(), tanker_view_provider: Callable = Callable()) -> void:
	_provider = snapshot_provider
	_commands = command_handler
	_area_provider = area_provider
	_tanker_view_provider = tanker_view_provider
	if not _built:
		_build()
	else:
		_wing_panel.configure(_provider, _commands)
	refresh()

func _process(delta: float) -> void:
	if not _built or not is_visible_in_tree():
		return
	_elapsed += delta
	if _elapsed >= 0.1:
		_elapsed = 0.0
		if _orbit_visible: _refresh_orbit_projection()
		else: refresh()

func cancel_modal_input() -> void:
	_show_fuel_help = false
	_update_fuel_help()


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.keycode == KEY_ALT and not event.echo:
		_show_fuel_help = event.pressed and is_visible_in_tree()
		_update_fuel_help()
	elif event is InputEventKey and event.pressed and not event.echo and not _pending_jump.is_empty() and is_visible_in_tree():
		# Vorgemerkter Kurs: Esc verwirft ihn, Enter startet ihn. Ein offenes Spielmenue behaelt beide Tasten.
		# Reihenfolge: der Autoload GlobalEscapeMenu nimmt Esc ebenfalls schon in _input (global_escape_menu.gd:138);
		# _input laeuft rueckwaerts durch den Baum, die Karte (spaeter im Baum als der Autoload) kommt also zuerst.
		if _game_menu_open():
			return
		if event.keycode == KEY_ESCAPE:
			_discard_preview()
			get_viewport().set_input_as_handled()
		elif event.keycode in [KEY_ENTER, KEY_KP_ENTER] and _enter_means_start():
			_start_pending()
			get_viewport().set_input_as_handled()

func _game_menu_open() -> bool:
	var tree := get_tree()
	var menu: Node = tree.root.get_node_or_null("GlobalEscapeMenu") if tree != null else null
	return menu != null and menu.has_method("is_overlay_open") and bool(menu.call("is_overlay_open"))

## Enter gilt nur dann als "Start", wenn kein anderes Bedienelement den Fokus hat: jedes fokussierte Control
## (Textfeld, Baum, Knopf, Schiffskarte ...) verarbeitet Enter selbst; nur die Karte selbst und Start zählen als Start.
func _enter_means_start() -> bool:
	var focus: Control = get_viewport().gui_get_focus_owner()
	return focus == null or focus == _course_start or focus == self

func _build() -> void:
	_built = true
	name = "StarMapScreen"
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = APP_THEME.get_theme()
	var parent_node: Node = get_parent()
	_framed = parent_node is CanvasLayer or parent_node is Window
	add_theme_stylebox_override("panel", TacticalUITheme.new_box(UiTokens.INK, UiTokens.INK if _framed else UiTokens.LINE, 0 if _framed else 1, Vector4.ZERO if _framed else Vector4(1, 1, 1, 1)))
	var scroll := ScrollContainer.new()
	scroll.name = "MapScroll"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	if _framed:
		# Im Rahmen keine Bildlaufleiste am Bildrand (die Spalten passen ihre Hoehe selbst an).
		scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
		_build_shell(scroll)
	else:
		add_child(scroll)
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for side in ["left", "top", "right", "bottom"]:
		# Im Rahmen schweben Spalten und Zielkarte mit SPACE_16 Abstand zum Rand ueber der randlosen Karte.
		margin.add_theme_constant_override("margin_" + side, UiTokens.SPACE_16 if _framed else UiTokens.SPACE_8)
	scroll.add_child(margin)
	var column := VBoxContainer.new()
	column.name = "Content"
	column.add_theme_constant_override("separation", UiTokens.SPACE_8)
	margin.add_child(column)
	var heading := HBoxContainer.new()
	heading.name = "StarMapHeading"
	_heading_row = heading
	column.add_child(heading)
	var title := _label("KURSBUCH  /  STERNKARTE", UiTokens.FONT_26)
	title.add_theme_font_override("font", APP_THEME.HEADING)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_child(title)
	_navigation_toggle = _button("ToggleSystemTree", "Systembaum", func(): pass)
	_navigation_toggle.toggle_mode = true
	_navigation_toggle.toggled.connect(func(_pressed: bool): _layout_details())
	heading.add_child(_navigation_toggle)
	_close = _button("CloseStarMap", "Abflug zur Sternkarte vorbereiten", _open_operations)
	heading.add_child(_close)
	_view_homebase = _button("ViewHomebase", "Basis ansehen", func(): _send("open_location_view", {"location_id":"homebase"}))
	heading.add_child(_view_homebase)
	var system_caption := _label("SYSTEM: " + DISPLAY.SYSTEM_NAME, 16, APP_THEME.MUTED)
	system_caption.name = "SystemCaption"
	system_caption.tooltip_text = "Baum: Orte ansehen oder Ziel wählen. Kartenmarker: Kurs ansehen, dann Start. Doppelklick zoomt auf Körper oder Ort."
	column.add_child(system_caption)
	_system_caption = system_caption
	if _framed:
		# Im Rahmen uebernehmen Kopfzeile (Ort, "?") und Leiste (Basis, Flugdeck/Trupp) diese Aufgaben; die Knoten bleiben fuer Pruefer.
		title.hide()
		_close.hide()
		_view_homebase.hide()
		system_caption.hide()
	var body := HBoxContainer.new()
	body.name = "SystemAndDetails"
	body.add_theme_constant_override("separation", 8)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(body)
	_navigation = NAVIGATION.new()
	_navigation.custom_minimum_size = Vector2(216, 180 if _framed else 300)
	_navigation.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_navigation.body_focused.connect(_focus_body)
	_navigation.location_requested.connect(_select)
	_navigation.course_requested.connect(_on_location_activated)
	_navigation.zoom_requested.connect(_on_tree_zoom_requested)
	_navigation.location_inspection_requested.connect(func(id: String): _send("inspect_location", {"location_id":id}))
	_navigation.orbit_inspection_requested.connect(func(body_id: String, orbit_id: String): _send("inspect_orbit", {"body_id":body_id, "orbit_id":orbit_id}))
	body.add_child(_navigation)
	if _framed: _style_tree_column(_navigation)
	# Nur in der Orbit-Ansicht sichtbar: nimmt dort die Schiffsliste auf (siehe _place_wing_panel).
	_orbit_left = PanelContainer.new()
	_orbit_left.name = "OrbitShipColumn"
	_orbit_left.custom_minimum_size = Vector2(250, 300)
	_orbit_left.size_flags_vertical = Control.SIZE_SHRINK_BEGIN if _framed else Control.SIZE_EXPAND_FILL
	# Flaeche ohne Rand (eine Linie nur an Anklickbarem); die Schiffs- und Gruppenkarten darin tragen ihren Rand selbst.
	_orbit_left.add_theme_stylebox_override("panel", TacticalUITheme.new_box(_column_fill(), _column_fill(), 0, Vector4(UiTokens.SPACE_8, UiTokens.SPACE_8, UiTokens.SPACE_8, UiTokens.SPACE_8)))
	var left_scroll := ScrollContainer.new()
	left_scroll.name = "OrbitShipScroll"
	left_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_orbit_left.add_child(left_scroll)
	_orbit_left_box = VBoxContainer.new()
	_orbit_left_box.name = "OrbitShipList"
	_orbit_left_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_scroll.add_child(_orbit_left_box)
	_orbit_left.hide()
	body.add_child(_orbit_left)
	var system_column := VBoxContainer.new()
	_map_column = system_column
	system_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	system_column.add_theme_constant_override("separation", 6)
	body.add_child(system_column)
	_flight_status = _label("", 16, UiTokens.TEAL)
	_flight_status.name = "FlightStatus"
	_flight_status.hide()
	system_column.add_child(_flight_status)
	var map_views := HBoxContainer.new()
	map_views.name = "SpaceMapViews"
	system_column.add_child(map_views)
	_system_button = _button("SystemView", "System", _show_system_view)
	map_views.add_child(_system_button)
	_orbit_button = _button("OrbitView", "Orbit ansehen", _show_orbit_view)
	_orbit_button.disabled = true
	_orbit_button.tooltip_text = "Schiff explizit auswählen; benötigt einen aktiven lokalen Orbitbereich."
	map_views.add_child(_orbit_button)
	_orbit_center = _button("OrbitRecenter", "Schiff zentrieren", func(): _orbit_canvas.call("recenter_selected"))
	_orbit_center.hide()
	map_views.add_child(_orbit_center)
	_station_dock = _button("BeginStationDock", "Polisa andocken", _begin_station_dock)
	_station_dock.hide()
	_station_dock.disabled = true
	_station_dock.tooltip_text = "Dockauftrag senden; Gate, Besatzung und Besuch werden vom Spiel geprueft."
	map_views.add_child(_station_dock)
	_build_filter_row(map_views)
	visibility_changed.connect(_refresh_station_dock_button)
	# Wieder sichtbar: sofort den Stand lesen (nicht erst nach dem naechsten 0,1-s-Takt), damit z. B. die Ankunft nicht verpasst wird.
	visibility_changed.connect(func(): if is_visible_in_tree(): refresh())
	_move_session = "%d:%d" % [get_instance_id(),Time.get_ticks_usec()]
	_canvas = CANVAS.new()
	_canvas.name = "SystemMap"
	_canvas.custom_minimum_size.x = 350
	_canvas.clip_contents = true
	_canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_canvas.orbit_previewed.connect(_preview_jump)
	_canvas.preview_cleared.connect(_discard_preview)
	_canvas.location_selected.connect(_on_map_marker_selected)
	_canvas.location_activated.connect(_on_location_activated)
	_canvas.body_selected.connect(func(id: String): _navigation.focus_body(id))
	_canvas.craft_selected.connect(_on_map_craft_selected)
	_canvas.crafts_box_selected.connect(func(ids: Array, additive: bool): _wing_panel.select_for_crafts(ids, additive))
	system_column.add_child(_canvas)
	_orbit_canvas = ORBIT_CANVAS.new()
	_orbit_canvas.name = "LocalOrbitMap"
	_orbit_canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_orbit_canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_orbit_canvas.move_requested.connect(_on_orbit_move_requested)
	# OM-Karte: Klick auf ein Schiff bzw. Rahmen waehlt Schiffe/Gruppen wie auf der Systemkarte (nur Auswahl).
	_orbit_canvas.craft_selected.connect(_on_map_craft_selected)
	_orbit_canvas.crafts_box_selected.connect(func(ids: Array, additive: bool): _wing_panel.select_for_crafts(ids, additive))
	system_column.add_child(_orbit_canvas)
	_orbit_canvas.hide()
	_details = PanelContainer.new()
	_details.name = "DetailsPanel"
	_details.add_theme_stylebox_override("panel", TacticalUITheme.new_box(_column_fill(), _column_fill(), 0, Vector4(1, 1, 1, 1)))
	_details_bottom = column
	_details_side = body
	if _framed:
		_details_bottom.add_child(_details)
	else:
		_details_side.add_child(_details)
	var detail_scroll := ScrollContainer.new()
	detail_scroll.name = "DetailsScroll"
	detail_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_details.add_child(detail_scroll)
	var inset := MarginContainer.new()
	inset.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["left", "top", "right", "bottom"]:
		inset.add_theme_constant_override("margin_" + side, 8)
	detail_scroll.add_child(inset)
	var information := VBoxContainer.new()
	information.name = "DestinationInformation"
	_details_information = information
	information.add_theme_constant_override("separation", 6)
	inset.add_child(information)
	var ship := information
	var flight := information
	var tools := information
	if _framed:
		_details_grid = GridContainer.new()
		_details_grid.name = "ShipBandColumns"
		_details_grid.columns = 3
		_details_grid.add_theme_constant_override("h_separation", UiTokens.SPACE_16)
		information.add_child(_details_grid)
		ship = _add_detail_column("ShipIdentity")
		flight = _add_detail_column("FlightCommands")
		_details_route = _add_detail_column("RouteReadout")
		tools = _add_detail_column("ShipServices")
	_details_tools = tools
	_fleet_selector=OptionButton.new()
	_fleet_selector.name="FleetCraftSelector"
	ship.add_child(_fleet_selector)
	_fleet_selector.item_selected.connect(_on_fleet_craft_selected)
	_visit_list=VBoxContainer.new()
	_visit_list.name="LoadedLocations"
	_destination_heading = _label("ZIEL & ANFLUG", 21, UiTokens.TEXT)
	_destination_heading.add_theme_font_override("font", APP_THEME.HEADING)
	ship.add_child(_destination_heading)
	_destination_picture = TextureRect.new()
	_destination_picture.name = "DestinationPanorama"
	_destination_picture.custom_minimum_size.y = 124
	_destination_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_destination_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_destination_picture.tooltip_text = "Gebietsillustration"
	ship.add_child(_destination_picture)
	# O9 Korrektur 3: Auftrag als normaler Text (Teal nur fuer die Route im Kursblock).
	_job_guidance = _label("", UiTokens.FONT_16, UiTokens.TEXT if _framed else UiTokens.TEAL)
	_job_guidance.name = "AcceptedJobGuidance"
	tools.add_child(_job_guidance)
	_fuel_toggle = _button("FuelReachabilityToggle", "Treibstoff & Reichweite", func(): pass)
	_fuel_toggle.toggle_mode = true
	_fuel_toggle.tooltip_text = "Treibstoff je Etappe anzeigen: Abheben, Sprung, Anflug und Ortsabflug buchen je ihren Anteil. Alt halten zeigt dieselbe Information vorübergehend."
	_fuel_toggle.toggled.connect(func(pressed: bool):
		_fuel_pinned = pressed
		_update_fuel_help())
	tools.add_child(_fuel_toggle)
	_fuel_help = _label("", UiTokens.FONT_14, UiTokens.TEXT)
	_fuel_help.name = "FuelReachability"
	_fuel_help.hide()
	tools.add_child(_fuel_help)
	# Nottankdienst (T3): erscheint nur bei Treibstoffproblem oder offenem Auftrag; liest und bestellt ueber den Befehlsweg.
	_tanker_panel = TANKER_PANEL.new()
	tools.add_child(_tanker_panel)
	_tanker_panel.configure(Callable(self, "_tanker_view"), func(operation: String, payload: Dictionary) -> Variant: return _commands.call(operation, payload) if _commands.is_valid() else {}, UiTokens.FONT_14)
	_status = _label("", UiTokens.FONT_16)
	_status.tooltip_text = "Am Flugdeck abheben, dann den Zielorbit wählen. Ein Zielort wird erst mit Anflug starten betreten."
	_status.name = "TravelStatus"
	flight.add_child(_status)
	_build_course_box(flight)
	_abort = _button("AbortQuantum", "Sprung abbrechen", _cancel_current_travel)
	_abort.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	flight.add_child(_abort)
	_progress = ProgressBar.new()
	_progress.name = "QuantumProgress"
	_progress.custom_minimum_size.y = 8
	_progress.show_percentage = false
	flight.add_child(_progress)

	_selection = _label("", UiTokens.FONT_16, UiTokens.TEXT_MUTED)
	_selection.name = "SelectedDestination"
	flight.add_child(_selection)
	var actions := VBoxContainer.new()
	flight.add_child(actions)
	_approach = _button("BeginApproach", "Anflug starten", _begin_approach)
	_approach.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_child(_approach)
	_land = _button("LandHomebase", "An Mondbasis landen", func(): _send("space_land_homebase", {"craft_id": _craft_id()}))
	_land.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_child(_land)
	_boundary = _label("Ortskarte wird geladen.", UiTokens.FONT_16, UiTokens.TEAL)
	_boundary.name = "LoadBoundary"
	flight.add_child(_boundary)
	_error = _label("", 14, UiTokens.RED)
	_error.name = "CommandError"
	flight.add_child(_error)
	_presence_list = VBoxContainer.new()
	_presence_list.name = "OwnForcesAtLocations"
	_presence_list.add_theme_constant_override("separation", UiTokens.SPACE_8)
	_presence_list.hide()
	tools.add_child(_presence_list)
	tools.add_child(_visit_list)
	_wing_panel = WING_PANEL.new()
	tools.add_child(_wing_panel)
	# Wing tools remain available below the destination actions.
	_wing_panel.wing_focus_requested.connect(_on_map_craft_selected)
	_wing_panel.configure(_provider, _commands)
	_style_buttons()
	if _framed: _float_map_behind()
	if _framed: _setup_kit()
	resized.connect(_layout_details)
	_layout_details()

## UI-Baukasten (Panzerplatte) im Rahmen: Spalten, Baum, Kartenknoepfe und Zielfeld; die Karte selbst bleibt frei.
## Neue Knoten unter diesen Wurzeln (Ortsknoepfe, Schiffskarten, umgehaengte Schiffsliste) werden einmal gesammelt nachgekleidet.
func _kit_roots() -> Array[Control]:
	var roots: Array[Control] = []
	for root: Variant in [_navigation, _orbit_left, _details, _system_button.get_parent(), _canvas.get("_recenter")]:
		if root is Control: roots.append(root)
	return roots

func _setup_kit() -> void:
	if not KIT_ENABLED: return
	_navigation.set_meta(UiKit.META_ROLE, "tree")
	_orbit_left.set_meta(UiKit.META_ROLE, "column")
	_details.set_meta(UiKit.META_ROLE, "column")
	_apply_kit()
	# Nachkleiden nur, solange die Karte sichtbar ist (verborgen, z. B. im Einsatz: kein Verteiler an node_added).
	visibility_changed.connect(_on_kit_visibility)

## Kit an allen Wurzeln (erneut) anlegen; bereits umgekleidete Knoten bleiben unberuehrt. Neu gebaute Knoten kleidet UiKit.watch nach.
func _apply_kit() -> void:
	for root: Control in _kit_roots():
		UiKit.apply(root, true)
		if is_visible_in_tree(): UiKit.watch(root)

func _on_kit_visibility() -> void:
	if is_visible_in_tree():
		_apply_kit()
	else:
		for root: Control in _kit_roots(): UiKit.unwatch(root)

func _exit_tree() -> void:
	if KIT_ENABLED and _built:
		for root: Control in _kit_roots(): UiKit.unwatch(root)

func _add_detail_column(column_name: String) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.name = column_name
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", UiTokens.SPACE_4)
	_details_grid.add_child(column)
	return column


func _layout_details() -> void:
	if _details != null:
		if _framed:
			_place_framed_details()
		else:
			_details.custom_minimum_size.x = clampf(size.x * 0.23, 260, 320)
	if _navigation != null:
		# Im Rahmen schmale schwebende Baumspalte (240), sonst wie bisher.
		_navigation.custom_minimum_size.x = 240.0 if _framed else clampf(size.x * 0.18, 210, 276)
		var narrow := size.x < 1000
		# OM-Karte: keine Systemliste (und kein Umschalter dafuer); die Karte bleibt immer sichtbar.
		_navigation_toggle.visible = narrow and not _orbit_visible
		_navigation.visible = not _orbit_visible and (not narrow or _navigation_toggle.button_pressed)
		_map_column.visible = _orbit_visible or not narrow or not _navigation_toggle.button_pressed
	if _framed and _heading_row != null:
		# Im Rahmen bleibt von der alten Kopfzeile nur der Systembaum-Umschalter (schmale Ansicht).
		_heading_row.visible = _navigation_toggle.visible
	if _filter_row != null:
		_filter_row.visible = _framed and not _orbit_visible
	_place_wing_panel()
	_fit_details_height()
	# Lage der freien Flaeche steht erst nach dem Anordnen fest (Groessenwechsel verschiebt sie, ohne sie zu vergroessern).
	if _framed: call_deferred("_update_map_view_rect")


# ---------------------------------------------------------------- Rahmen (Paket O5c)

## Kopfzeile oben, darunter Leiste links und die Kartenflaeche mit der Schublade daneben (wie Heimatbasis, Entwurf E1).
## Die Schublade liegt ueber der Kartenflaeche und nimmt Klicks nur auf ihrem eigenen Fenster.
func _build_shell(scroll: ScrollContainer) -> void:
	var overlay := VBoxContainer.new()
	overlay.name = "ShellOverlay"
	overlay.add_theme_constant_override("separation", 0)
	add_child(overlay)
	_shell_header = SHELL_HEADER.new()
	_shell_header.name = "ShellHeader"
	overlay.add_child(_shell_header)
	_shell_header.call("set_data_provider", func() -> Dictionary: return _runtime)
	var help: Button = _shell_header.call("help_button")
	help.tooltip_text = "Hilfe zur Sternkarte"
	_shell_header.connect("help_requested", _toggle_help)
	var body := HBoxContainer.new()
	body.name = "ShellBody"
	body.add_theme_constant_override("separation", 0)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	overlay.add_child(body)
	_shell_rail = SHELL_RAIL.new()
	_shell_rail.name = "NavigationColumn"
	body.add_child(_shell_rail)
	for entry: Array in RAIL_ENTRIES:
		var id := String(entry[0])
		_shell_rail.call("add_entry", id, SHELL_ICONS.get_icon(String(entry[1])), String(entry[2]), "", String(entry[3]), bool(entry[4]))
		var button: Button = _shell_rail.call("entry_button", id)
		button.name = "StarRail_" + id
		button.tooltip_text = String(entry[2])
	(_shell_rail.call("entry_button", "orbit") as Button).tooltip_text = "OM-Karte: lokaler Orbit des gewählten Schiffs"
	(_shell_rail.call("entry_button", "fuel") as Button).tooltip_text = "Treibstoff & Reichweite je Ziel"
	_shell_rail.connect("entry_pressed", _on_rail_entry)
	_shell_area = Control.new()
	_shell_area.name = "ShellArea"
	_shell_area.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shell_area.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_shell_area.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(_shell_area)
	_shell_area.add_child(scroll)
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shell_drawer = SHELL_DRAWER.new()
	_shell_drawer.name = "ShellDrawer"
	_shell_area.add_child(_shell_drawer)
	_shell_drawer.connect("closed", _on_drawer_closed)
	_help_label = _label(HELP_TEXT, UiTokens.FONT_14, UiTokens.TEXT)
	_help_label.name = "StarMapHelp"

## Grund der Spalten (Systembaum, Zielfeld, Schiffsspalte): im Rahmen halbdurchsichtig ueber der randlosen Karte.
func _column_fill() -> Color:
	# O9 Korrektur 4: dunkel und durchscheinend (INK 60 %), damit Sterne und Bahnen dahinter sichtbar bleiben.
	return Color(UiTokens.INK, 0.6) if _framed else UiTokens.SURFACE_1

## Systembaum im Rahmen: keine Linien zwischen den Zeilen, kein Rand je Eintrag; nur der gewaehlte Eintrag SURFACE_3 mit Amber-Rand.
func _style_tree_column(tree: Tree) -> void:
	var clear := StyleBoxEmpty.new()
	var tree_fill := Color(UiTokens.INK, 0.55)
	tree.add_theme_stylebox_override("panel", TacticalUITheme.new_box(tree_fill, tree_fill, 0, Vector4(UiTokens.SPACE_8, UiTokens.SPACE_8, UiTokens.SPACE_8, UiTokens.SPACE_8)))
	tree.add_theme_stylebox_override("focus", clear)
	for state in ["cursor", "cursor_unfocused", "hovered", "hovered_dimmed", "button_hover", "button_pressed", "custom_button", "custom_button_hover", "custom_button_pressed"]:
		tree.add_theme_stylebox_override(state, clear)
	for state in ["selected", "selected_focus", "hovered_selected", "hovered_selected_focus"]:
		tree.add_theme_stylebox_override(state, TacticalUITheme.new_box(Color(UiTokens.SURFACE_3, 0.8), UiTokens.AMBER, 1, Vector4(UiTokens.SPACE_4, 0, UiTokens.SPACE_4, 0)))
	tree.add_theme_constant_override("draw_guides", 0)
	tree.add_theme_constant_override("draw_relationship_lines", 0)
	tree.add_theme_color_override("guide_color", Color(UiTokens.LINE, 0.0))
	tree.add_theme_constant_override("v_separation", UiTokens.SPACE_8)

## Rahmen wie in der Heimatbasis: die Systemkarte liegt randlos HINTER Kopfzeile, Leiste und Spalten. Alle Behaelter dazwischen
## lassen Klicks durch; die freie Flaeche der Kartenspalte wird der Leinwand als Ansicht gemeldet (Mitte, Gesamtansicht, Rechtsklick).
func _float_map_behind() -> void:
	var backdrop := Control.new()
	backdrop.name = "MapBackdrop"
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(backdrop)
	move_child(backdrop, 0)
	_canvas.reparent(backdrop, false)
	_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_canvas.custom_minimum_size = Vector2.ZERO
	var spacer := Control.new()
	spacer.name = "MapFreeArea"
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_map_column.add_child(spacer)
	_map_column.move_child(spacer, _orbit_canvas.get_index())
	for node: Node in [find_child("ShellOverlay", true, false), find_child("ShellBody", true, false), find_child("MapScroll", true, false), find_child("StarMapHeading", true, false), find_child("SystemAndDetails", true, false), find_child("SpaceMapViews", true, false), _map_column, _filter_row]:
		if node is Control: (node as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	var content: Control = find_child("Content", true, false)
	if content != null:
		content.mouse_filter = Control.MOUSE_FILTER_IGNORE
		(content.get_parent() as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	spacer.resized.connect(_update_map_view_rect)
	spacer.item_rect_changed.connect(_update_map_view_rect)
	_map_column.item_rect_changed.connect(_update_map_view_rect)
	_canvas.resized.connect(_update_map_view_rect)

func _place_framed_details() -> void:
	var target: Control = _details_side if _orbit_visible else _details_bottom
	var moved := _details.get_parent() != target
	if moved:
		_details.reparent(target, false)
		_details.get_node("DetailsScroll").scroll_vertical = 0
	var wide_band := not _orbit_visible and size.x >= 1140.0
	_details_grid.columns = 1 if _orbit_visible or size.x < 850.0 else (4 if wide_band else 3)
	_details_route.visible = wide_band and not _pending_jump.is_empty()
	var readout: VBoxContainer = _course_box if _orbit_visible else (_details_route if wide_band else _details_tools)
	if _course_text.get_parent() != readout:
		_course_text.reparent(readout, false)
		readout.move_child(_course_text, 1 if _orbit_visible else 0)
	_course_heading.visible = _orbit_visible
	if _orbit_visible:
		_details.custom_minimum_size.x = clampf(size.x * 0.23, 260, 320)
		_details.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		if moved: _destination_picture.custom_minimum_size.y = 124.0
	else:
		_details.custom_minimum_size.x = 0.0
		_details.size_flags_vertical = Control.SIZE_FILL
		_destination_picture.custom_minimum_size.y = 60.0


## Das Systemband reserviert kompakt Hoehe; Zusatzinfos bleiben per Scrollen erreichbar.
## Die lokale Orbitkarte hat weiter das vertikale Zielfeld.
func _fit_details_height() -> void:
	if not _framed or _details == null or _details_information == null: return
	var body: Control = _details.get_parent() as Control
	if body == null: return
	var wanted := _details_information.get_combined_minimum_size().y + float(UiTokens.SPACE_8 * 2) + 2.0
	if not _orbit_visible:
		var band_height := clampf(size.y * 0.23, 100.0, 166.0)
		var height := minf(wanted, band_height)
		if absf(_details.custom_minimum_size.y - height) > 0.5: _details.custom_minimum_size.y = height
		return
	# Zu wenig Hoehe (z. B. 1280 x 720): zuerst das Gebietsbild verkleinern (124 bis 64 px), damit alles ohne Bildlauf passt.
	if _destination_picture != null:
		var overflow := wanted - body.size.y
		if overflow > 0.0 or _destination_picture.custom_minimum_size.y < 124.0:
			var picture := clampf(_destination_picture.custom_minimum_size.y - overflow, 64.0, 124.0)
			if absf(picture - _destination_picture.custom_minimum_size.y) > 0.5:
				wanted -= _destination_picture.custom_minimum_size.y - picture
				_destination_picture.custom_minimum_size.y = picture
	var height := minf(wanted, maxf(body.size.y, 120.0))
	if absf(_details.custom_minimum_size.y - height) > 0.5: _details.custom_minimum_size.y = height
	# Gleiches fuer die Schiffsspalte der OM-Karte: Hoehe nach Inhalt statt leerer Flaeche darunter.
	if _orbit_left != null and _orbit_left_box != null:
		var column := minf(_orbit_left_box.get_combined_minimum_size().y + float(UiTokens.SPACE_8 * 2) + 2.0, maxf(body.size.y, 120.0))
		if absf(_orbit_left.custom_minimum_size.y - column) > 0.5: _orbit_left.custom_minimum_size.y = column

func _refresh_flight_status() -> void:
	var travel: Dictionary = _runtime.get("space_travel", {})
	_update_flight_status(travel, String(travel.get("phase", "grounded")))

func _set_free_area_visible(on: bool) -> void:
	if _map_column == null: return
	var spacer: Control = _map_column.find_child("MapFreeArea", false, false)
	if spacer != null: spacer.visible = on

## Freie Kartenflaeche = Platz der Kartenspalte unter Knopfreihe und Statuszeile (Leinwandraum).
func _update_map_view_rect() -> void:
	if not _framed or _canvas == null or _map_column == null: return
	var spacer: Control = _map_column.find_child("MapFreeArea", false, false)
	if spacer == null or not _map_column.is_visible_in_tree() or spacer.size.y < 50.0: return
	var rect := spacer.get_global_rect()
	_canvas.call("set_view_rect", Rect2(rect.position - _canvas.get_global_rect().position, rect.size))

func is_framed() -> bool:
	return _framed

func shell_header() -> Control:
	return _shell_header

func shell_rail() -> Control:
	return _shell_rail

func shell_drawer() -> Control:
	return _shell_drawer

func _on_rail_entry(id: String) -> void:
	match id:
		"base":
			_send("open_location_view", {"location_id": "homebase"})
		"mission", "squad":
			_open_operations()
		"map":
			if _orbit_visible: _show_system_view()
		"orbit":
			if not _orbit_visible: _show_orbit_view()
		"fuel":
			_fuel_toggle.button_pressed = not _fuel_toggle.button_pressed
	_sync_shell()

## "?" der Kopfzeile: Hilfe als Schublade (zweiter Klick schliesst sie).
func _toggle_help() -> void:
	if _shell_drawer == null: return
	if String(_shell_drawer.call("current_id")) == "help":
		_shell_drawer.call("close")
	else:
		# Immer nur eine Schublade: die angeheftete Treibstoff-Tafel gilt dann als geschlossen.
		_fuel_toggle.set_pressed_no_signal(false)
		_fuel_pinned = false
		_help_label.visible = true
		_shell_drawer.call("open", "help", _help_label, DRAWER_WIDTH, "Sternkarte · Hilfe")
	_sync_shell()

func _on_drawer_closed(id: String) -> void:
	if id == "fuel" and _fuel_pinned:
		_fuel_toggle.set_pressed_no_signal(false)
		_fuel_pinned = false
		_update_fuel_help()
	_sync_shell()

## Leiste, Kopfzeile und Schublade an den Stand angleichen (nur Aenderungen schreiben).
func _sync_shell() -> void:
	if not _framed or _shell_rail == null: return
	var travel: Dictionary = _runtime.get("space_travel", {})
	var phase := String(travel.get("phase", "grounded"))
	(_shell_rail.call("entry_button", "mission") as Button).get_parent().visible = phase == "grounded"
	(_shell_rail.call("entry_button", "squad") as Button).get_parent().visible = phase in ["orbit", "quantum", "stopped"]
	var orbit_entry: Button = _shell_rail.call("entry_button", "orbit")
	orbit_entry.disabled = _orbit_button.disabled and not _orbit_visible
	var drawer_id := String(_shell_drawer.call("current_id"))
	var active := "fuel" if drawer_id == "fuel" else ("orbit" if _orbit_visible else "map")
	if String(_shell_rail.call("active_id")) != active:
		_shell_rail.call("set_active", active)
	var path := PackedStringArray([DISPLAY.SYSTEM_NAME, _system_caption.text if _orbit_visible else "Sternkarte"])
	if String(_shell_header.call("path_text")) != " › ".join(path):
		_shell_header.call("set_location_path", path)
	var stats := _header_stats(travel)
	var signature := JSON.stringify(stats)
	if signature != _stats_signature:
		_stats_signature = signature
		_shell_header.call("set_stats", stats)

## Kennzahlen der Kopfzeile aus dem Schnappschuss (gleiche Schluessel wie in der Heimatbasis): Credits, Schiffe in der Basis /
## unterwegs (Flugzustand), Treibstoff aller Schiffe. Fehlende Werte bleiben weg.
func _header_stats(travel: Dictionary) -> Dictionary:
	var stats := {}
	var supply: Dictionary = Dictionary(_runtime.get("supply", {}))
	if supply.has("credits"): stats["credits"] = int(supply.credits)
	var routes: Dictionary = travel.get("routes", {})
	var hidden: Array = _ship_names()[1]
	var ships_in := 0
	var ships_out := 0
	for craft: Variant in Array(_runtime.get("crafts", [])):
		if not craft is Dictionary or bool(craft.get("service_only", false)): continue
		var id := String(craft.get("craft_id", ""))
		if id in hidden: continue
		var route: Dictionary = Dictionary(routes.get(id, travel if id == String(travel.get("craft_id", "")) else {}))
		var away := String(route.get("phase", "grounded")) != "grounded" or (not String(route.get("location_id", "homebase")).is_empty() and String(route.get("location_id", "homebase")) != "homebase")
		if away: ships_out += 1
		else: ships_in += 1
	if ships_in + ships_out > 0:
		stats["ships_base"] = ships_in
		stats["ships_away"] = ships_out
	var fuel_values: Dictionary = Dictionary(supply.get("fuel_by_craft_id", {}))
	if not fuel_values.is_empty():
		var total := 0.0
		for id in fuel_values: total += float(fuel_values[id])
		stats["fuel"] = roundi(total)
		var capacity := float(supply.get("fuel_capacity", 0.0)) * fuel_values.size()
		if capacity > 0.0: stats["fuel_max"] = roundi(capacity)
	return stats


# ---------------------------------------------------------------- Filter, Gueter, Reichweite (Paket O9)

func _build_filter_row(parent: HBoxContainer) -> void:
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(spacer)
	_filter_row = HBoxContainer.new()
	_filter_row.name = "MapFilters"
	_filter_row.add_theme_constant_override("separation", UiTokens.SPACE_4)
	parent.add_child(_filter_row)
	for entry: Array in MAP_FILTERS:
		var id := String(entry[0])
		var button := Button.new()
		button.name = "MapFilter_" + id
		button.text = String(entry[2])
		button.toggle_mode = true
		button.icon = SHELL_ICONS.get_icon(String(entry[1]))
		button.add_theme_constant_override("icon_max_width", 16)
		button.add_theme_font_size_override("font_size", UiTokens.FONT_14)
		button.custom_minimum_size.y = UiTokens.H_COMPACT
		# Umschalt-Chip (O9 Korrektur 1): Aus = SURFACE_1 ohne Rand, Ein = SURFACE_3 mit Amber-Rand und Haken-Zeichen.
		var pad := Vector4(UiTokens.SPACE_8, UiTokens.SPACE_4, UiTokens.SPACE_12, UiTokens.SPACE_4)
		var off_box := SHELL_STYLE.box(Color(UiTokens.SURFACE_1, 0.92), UiTokens.LINE, 1, pad, UiTokens.RADIUS)
		var off_hover := SHELL_STYLE.box(UiTokens.SURFACE_2, UiTokens.SURFACE_2, 0, pad, UiTokens.RADIUS)
		var on_box := SHELL_STYLE.box(UiTokens.SURFACE_3, UiTokens.AMBER, 1, pad, UiTokens.RADIUS)
		button.add_theme_stylebox_override("normal", off_box)
		button.add_theme_stylebox_override("hover", off_hover)
		button.add_theme_stylebox_override("pressed", on_box)
		button.add_theme_stylebox_override("hover_pressed", on_box)
		button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		button.focus_mode = Control.FOCUS_NONE
		for color_name in ["font_color", "font_hover_color", "icon_normal_color", "icon_hover_color"]:
			button.add_theme_color_override(color_name, UiTokens.TEXT_MUTED)
		for color_name in ["font_pressed_color", "font_hover_pressed_color", "icon_pressed_color", "icon_hover_pressed_color"]:
			button.add_theme_color_override(color_name, UiTokens.TEXT)
		button.set_meta("icon_off", String(entry[1]))
		var render_icon: Texture2D = COMMAND_ICONS.get_icon(String(MAP_FILTER_RENDER.get(id, "")))
		if render_icon != null:
			# Gerendert: Farbe bleibt, Aus leicht gedaempft; Ein zeigt weiter den Haken (O9) in voller Textfarbe.
			button.icon = render_icon
			button.set_meta("render_icon", true)
			button.add_theme_constant_override("icon_max_width", FILTER_RENDER_ICON)
			for color_name in ["icon_normal_color", "icon_hover_color"]:
				button.add_theme_color_override(color_name, Color(1, 1, 1, 0.72))
		button.tooltip_text = {"jobs": "Nur Orte mit Aufträgen zeigen", "trade": "Nur Orte mit Händlern zeigen", "reach": "Nur Orte zeigen, deren ganzer Hinweg mit dem Treibstoff gedeckt ist"}[id]
		button.toggled.connect(func(pressed: bool) -> void: set_map_filter(id, pressed))
		_filter_row.add_child(button)
		_filter_buttons[id] = button
	_filter_row.visible = _framed
	# Zeile unter den Chips: wie viele Orte der Filter zeigt (nur bei aktivem Filter).
	_filter_count = _label("", UiTokens.FONT_14, UiTokens.TEXT)
	_filter_count.name = "MapFilterCount"
	# Abstand SPACE_8 unter den Chips (Spaltenabstand 6 + 2).
	var gap := StyleBoxEmpty.new()
	gap.content_margin_top = UiTokens.SPACE_8 - 6
	_filter_count.add_theme_stylebox_override("normal", gap)
	_filter_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_filter_count.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_filter_count.hide()
	parent.get_parent().add_child(_filter_count)

## Kartenfilter an/aus (Kennungen aus MAP_FILTERS). Nur Anzeige: Orte ohne Treffer werden gedaempft und verlieren ihr Schild.
func set_map_filter(id: String, enabled: bool) -> void:
	if not _filter_buttons.has(id): return
	_map_filters[id] = enabled
	var chip := _filter_buttons[id] as Button
	chip.set_pressed_no_signal(enabled)
	# O9: Ein zeigt den Haken (Zustand nicht nur ueber Farbe); Aus das gerenderte Icon, sonst das Strichzeichen.
	var off_icon: Texture2D = null
	if bool(chip.get_meta("render_icon", false)):
		off_icon = COMMAND_ICONS.get_icon(String(MAP_FILTER_RENDER.get(id, "")))
	if off_icon == null:
		off_icon = SHELL_ICONS.get_icon(String(chip.get_meta("icon_off", "filter")))
	chip.icon = SHELL_ICONS.get_icon("haken") if enabled else off_icon
	_canvas.call("set_filters", get_map_filters())
	_update_reach_ring()
	_update_filter_count()

## "3 von 11 Orten" unter den Chips, solange ein Filter an ist.
func _update_filter_count() -> void:
	if _filter_count == null: return
	var active := not get_map_filters().is_empty() and _framed and not _orbit_visible
	if active:
		var counts: Vector2i = _canvas.call("filter_counts")
		var kinds := {"jobs": "mit Aufträgen", "trade": "mit Handel", "reach": "erreichbar"}
		var parts: PackedStringArray = []
		for id in get_map_filters(): parts.append(String(kinds.get(id, id)))
		var text := "%d von %d Karten %s" % [counts.x, counts.y, ", ".join(parts)]
		if _filter_count.text != text: _filter_count.text = text
	_filter_count.visible = active

func filter_count_text() -> String:
	return _filter_count.text if _filter_count != null and _filter_count.visible else ""

func get_map_filters() -> Array:
	var active: Array = []
	for entry: Array in MAP_FILTERS:
		if bool(_map_filters.get(String(entry[0]), false)): active.append(String(entry[0]))
	return active

## Gueterzeichen je Ort aus location_resources.json (kind ore -> gut_erz, wreck -> gut_bergung) und trade_offers.json (Kategorie ->
## Zeichen; Angebote ohne Kategorie = Werkzeug/Waren). Nur gelesen, einmal je Spiel.
static func goods_for(location_id: String) -> Array:
	if not _goods_loaded:
		_goods_loaded = true
		var order := ["gut_erz", "gut_bergung", "gut_waffen", "gut_schiffsteile", "gut_waren"]
		var found := {}
		var resources: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/singleplayer/location_resources.json"))
		if resources is Dictionary:
			for place in resources:
				for entry: Variant in Dictionary(resources[place]).values():
					if not entry is Dictionary: continue
					var kind := String(entry.get("kind", ""))
					if kind == "ore": found[String(place) + ":gut_erz"] = true
					elif kind == "wreck": found[String(place) + ":gut_bergung"] = true
		var trade: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/singleplayer/trade_offers.json"))
		if trade is Dictionary:
			for offer: Variant in Dictionary(trade.get("offers", {})).values():
				if not offer is Dictionary: continue
				var icon := "gut_waren"
				match String(offer.get("category", "")):
					"infantry", "armor": icon = "gut_waffen"
					"ship_equipment", "ships": icon = "gut_schiffsteile"
				for place: Variant in Array(offer.get("location_ids", [])):
					found[String(place) + ":" + icon] = true
					found[String(place) + ":trade"] = true
		var places := {}
		for key: String in found: places[key.get_slice(":", 0)] = true
		for place: String in places:
			var icons: Array = []
			for icon: String in order:
				if found.has(place + ":" + icon): icons.append(icon)
			_goods_cache[place] = {"goods": icons, "trade": found.has(place + ":trade")}
	return Array(Dictionary(_goods_cache.get(location_id, {})).get("goods", []))

static func has_trade(location_id: String) -> bool:
	goods_for(location_id)
	return bool(Dictionary(_goods_cache.get(location_id, {})).get("trade", false))

## Reichweitenring: um das Schiff bis zum fernsten Ort, dessen ganzer Hinweg laut fuel_reachability gedeckt ist (ok und route_ok).
## Sichtbar bei vorgemerktem Kurs oder Filter "Erreichbar". Die Spritkosten sind je Strecke festgelegt, nicht nach Entfernung:
## der Ring zeigt also die Ausdehnung der erreichbaren Ziele, er rechnet keinen eigenen Sprit.
func _update_reach_ring() -> void:
	if _canvas == null: return
	var travel: Dictionary = _runtime.get("space_travel", {})
	var wanted := (not _pending_jump.is_empty() or bool(_map_filters.get("reach", false))) and not _orbit_visible
	var position: Variant = travel.get("position", [])
	if not wanted or not position is Array or position.size() != 2:
		_canvas.call("set_reach_ring", Vector2.ZERO, 0.0)
		return
	var origin := GRID.pair(position)
	var radius := 0.0
	var reach: Dictionary = travel.get("fuel_reachability", {})
	for id in reach:
		var outcome: Dictionary = reach[id]
		if not bool(outcome.get("ok", false)) or not bool(outcome.get("route_ok", true)): continue
		var point: Vector2 = _canvas.call("location_map_point", String(id))
		if point == Vector2.ZERO: continue
		radius = maxf(radius, ((point - origin) * GRID.EXTENT).length())
	_canvas.call("set_reach_ring", origin, radius + (1.5 if radius > 0.0 else 0.0))

func get_reach_ring() -> Dictionary:
	return _canvas.call("get_reach_ring") if _canvas != null else {}

## Das gleiche Gruppen-Bedienelement wandert in der breiten OM-Ansicht in die linke Spalte.
func _place_wing_panel() -> void:
	if _wing_panel == null or _orbit_left == null or _details_information == null: return
	var left: bool = _orbit_visible and size.x >= 1000.0
	var target: Control = _orbit_left_box if left else _details_tools
	if _wing_panel.get_parent() != target:
		_wing_panel.reparent(target, false)
	if _framed and not left:
		# Gruppen bleiben im Band oberhalb langer Auftrags- und Ortsdetails erreichbar.
		_details_tools.move_child(_wing_panel, _fuel_toggle.get_index() + 1)
	_orbit_left.visible = left
	# O5c: Links in der OM-Karte stehen Schiffe und Rotten als Karten, also aufgeklappt. Zurueck rechts gilt wieder die alte Wahl.
	if left != _wing_forced_open:
		_wing_forced_open = left
		_wing_panel.set("_open_override", true if left else null)
		_wing_panel.call("_apply_open_state")
		_wing_panel.call("set_rich_cards", left)

## Titel der OM-Karte: Name des Orbits (z. B. "Vespa Orbit"); ausserhalb der Orbit-Ansicht die gewohnte Systemzeile.
func _update_orbit_caption() -> void:
	if _system_caption == null: return
	var text := "SYSTEM: " + DISPLAY.SYSTEM_NAME
	if _orbit_visible:
		var visual: Dictionary = _orbit_body_visual(_orbit_canvas.call("get_projection"))
		var body_name := String(visual.get("name", ""))
		text = (body_name + " Orbit") if not body_name.is_empty() else "Orbit"
	if _framed:
		# Im Rahmen: Systemzeile steht in der Kopfzeile; in der OM-Karte zusaetzlich als Titel FONT_26 ueber der Karte.
		_system_caption.visible = _orbit_visible
		_system_caption.add_theme_font_override("font", APP_THEME.HEADING)
	if _system_caption.text == text: return
	_system_caption.text = text
	if _framed:
		_system_caption.add_theme_font_size_override("font_size", UiTokens.FONT_26)
		_system_caption.add_theme_color_override("font_color", UiTokens.TEXT)
		return
	_system_caption.add_theme_font_size_override("font_size", UiTokens.FONT_20 if _orbit_visible else UiTokens.FONT_16)
	_system_caption.add_theme_color_override("font_color", UiTokens.AMBER if _orbit_visible else APP_THEME.MUTED)

func _label(text: String, font_size: int, color: Color = UiTokens.TEXT) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_color_override("font_color", color)
	label.add_theme_font_size_override("font_size", _font_step(font_size))
	return label

## Alte Schriftgroessen auf die fuenf Stufen (Plan: 8-15 -> 14, 16-19 -> 16, 20-24 -> 20, 26-30 -> 26, ab 32 -> 34).
static func _font_step(font_size: int) -> int:
	if font_size < 16: return UiTokens.FONT_14
	if font_size < 20: return UiTokens.FONT_16
	if font_size < 26: return UiTokens.FONT_20
	if font_size < 32: return UiTokens.FONT_26
	return UiTokens.FONT_34

func _button(node_name: String, text: String, action: Callable) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = text
	button.custom_minimum_size.y = UiTokens.H_NORMAL
	button.add_theme_font_size_override("font_size", UiTokens.FONT_16)
	button.pressed.connect(action)
	return button

func _style_buttons() -> void:
	# Theme resources are cached once, including repeated projection refreshes.
	APP_THEME.primary(_approach)
	if _framed:
		# O9 Korrektur 2: Knoepfe im Zielfeld einheitlich mit genau einem Rand (keine doppelten Rahmen aus dem Geraete-Stil).
		# O9 Korrektur 4: alle Knoepfe, Reiter und "Gesamtansicht" einheitlich im Chip-Stil (der Hauptknopf "Anflug starten" bleibt Amber);
		# Tastaturfokus bleibt (die Enter-Regel der Karte haengt daran).
		for button: Button in [_fuel_toggle, _course_start, _land, _abort, _mode_auto, _mode_manual, _system_button, _orbit_button, _orbit_center, _station_dock, _canvas.get("_recenter")]:
			if button != null: _chip_style(button)
		for button: Button in [_fuel_toggle, _course_start, _land, _abort, _mode_auto, _mode_manual]:
			button.focus_mode = Control.FOCUS_ALL
			button.custom_minimum_size.y = UiTokens.H_COMPACT if button in [_mode_auto, _mode_manual] else UiTokens.H_NORMAL

## Chip-Stil (Filter, Reiter, Gesamtansicht): Ruhe SURFACE_1 92 % mit Rand LINE, ueberfahren SURFACE_2, gedrueckt/aktiv
## SURFACE_3 mit Amber-Rand; Schrift FONT_14 TEXT.
func _chip_style(button: Button) -> void:
	var pad := Vector4(UiTokens.SPACE_8, UiTokens.SPACE_4, UiTokens.SPACE_12, UiTokens.SPACE_4)
	var on_box := SHELL_STYLE.box(UiTokens.SURFACE_3, UiTokens.AMBER, 1, pad, UiTokens.RADIUS)
	button.add_theme_stylebox_override("normal", SHELL_STYLE.box(Color(UiTokens.SURFACE_1, 0.92), UiTokens.LINE, 1, pad, UiTokens.RADIUS))
	button.add_theme_stylebox_override("hover", SHELL_STYLE.box(UiTokens.SURFACE_2, UiTokens.LINE, 1, pad, UiTokens.RADIUS))
	button.add_theme_stylebox_override("pressed", on_box)
	button.add_theme_stylebox_override("hover_pressed", on_box)
	button.add_theme_stylebox_override("disabled", SHELL_STYLE.box(Color(UiTokens.SURFACE_1, 0.92), UiTokens.LINE, 1, pad, UiTokens.RADIUS))
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	button.add_theme_font_size_override("font_size", UiTokens.FONT_14)
	for color_name in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(color_name, UiTokens.TEXT)
	button.add_theme_color_override("font_disabled_color", UiTokens.TEXT_DISABLED)
	button.custom_minimum_size.y = UiTokens.H_COMPACT

func _focus_body(body_id: String) -> void:
	_canvas.call("focus_body", body_id)

## Ziele der Sternkarte: alle Orte ausser der Heimat und ausser verborgenen (location_availability.hidden, z. B. der Notruf vor der Annahme).
func _sync_locations(locations: Dictionary, availability: Dictionary = {}) -> void:
	_destination_ids.clear()
	for id: String in locations:
		if id != "homebase" and not bool(Dictionary(availability.get(id, {})).get("hidden", false)): _destination_ids.append(id)

func refresh(snapshot: Dictionary = {}) -> void:
	if not _built:
		return
	var previous_phase: String = String(Dictionary(_runtime.get("space_travel", {})).get("phase", ""))
	_runtime = snapshot.duplicate(true) if not snapshot.is_empty() else (Dictionary(_provider.call()) if _provider.is_valid() else {})
	_wing_panel.refresh(_runtime)
	var travel: Dictionary = _runtime.get("space_travel", {})
	var phase: String = String(travel.get("phase", "grounded"))
	_update_course(travel, phase)
	var fleet_signature:=JSON.stringify(_runtime.get("crafts",[]))
	if String(_fleet_selector.get_meta("fleet_signature",""))!=fleet_signature:
		_fleet_selector.clear()
		for craft: Dictionary in Array(_runtime.get("crafts",[])):
			_fleet_selector.add_item(craft_title(craft))
			_fleet_selector.set_item_metadata(_fleet_selector.item_count-1,String(craft.get("craft_id","")))
		_fleet_selector.set_meta("fleet_signature",fleet_signature)
	for index in range(_fleet_selector.item_count):
		if String(_fleet_selector.get_item_metadata(index))==String(travel.get("craft_id","")): _fleet_selector.select(index)
	var route: Dictionary = Dictionary(travel.get("routes",{})).get(_orbit_craft_id,{})
	var availability_signature := str([_orbit_craft_id,route.get("phase",""),route.get("revision",-1)])
	if availability_signature != _orbit_availability_signature:
		_orbit_availability_signature = availability_signature
		_refresh_orbit_projection()
	var loaded_ids := {}
	for location: Dictionary in Array(_runtime.get("location_runtimes",[])): loaded_ids[String(location.location_id)] = true
	for id: String in _visit_buttons.keys():
		if not loaded_ids.has(id):
			_visit_buttons[id].queue_free()
			_visit_buttons.erase(id)
	for location: Dictionary in Array(_runtime.get("location_runtimes",[])):
		var id:=String(location.location_id)
		if not _visit_buttons.has(id):
			var button:=_button("ViewLocation_"+id,"Ort ansehen",func(): _send("open_location_view",{"location_id":id}))
			_visit_list.add_child(button); _visit_buttons[id]=button
		var place_name: String=DISPLAY.location_name(id, Dictionary(Dictionary(_runtime.get("campaign",{})).get("locations",{})).get(id,{}))
		(_visit_buttons[id] as Button).text="Ansehen: "+place_name
	_presence = PRESENCE.project(_runtime)
	_sync_presence_rows()
	if phase != previous_phase:
		_error.text = ""
	var orbit: String = String(travel.get("orbit_id", ""))
	var map_travel: Dictionary = SERVICE_ROUTE_PROJECTION.merge(travel, Dictionary(travel.get("service_shuttle", {})))
	_canvas.call("set_travel_snapshot", map_travel)
	var preparation: Dictionary = _runtime.get("map_preparation", {})
	_status.text = _phase_text(travel, preparation)
	var service_status: String = SERVICE_ROUTE_PROJECTION.describe(Dictionary(travel.get("service_shuttle", {})), Dictionary(travel.get("service_shuttle_home", {})), Dictionary(travel.get("service_shuttle_dispatch", {})))
	if not service_status.is_empty(): _status.text += "\n" + service_status
	if not _course_notice.is_empty() and not _pending_jump.is_empty(): _status.text += "\n" + _course_notice
	else: _course_notice = ""
	_update_flight_status(travel, phase)
	_abort.visible = phase == "quantum" or (phase == "approach" and bool(preparation.get("cancel_available", false)))
	_abort.text = "Anflug abbrechen" if phase == "approach" else "Sprung abbrechen"
	var preparing := phase == "approach" and String(preparation.get("status", "")) in ["preparing_resources", "ready"]
	_progress.visible = phase in ["quantum", "stopped"] or preparing
	_progress.value = clampf(float(preparation.get("progress", 0.0) if preparing else travel.get("progress", 0.0)) * 100.0, 0, 100)
	# I5: Warpblase vor dem Schiff: Quantumflug (aus dem Reisestand) und Ortskarten-Vorbereitung (Fortschritt aus map_preparation).
	_canvas.call("set_load_progress", preparing, float(preparation.get("progress", 0.0)), "Ortskarte wird geladen")
	if phase == "orbit" and String(preparation.get("status", "")) == "failed":
		_error.text = String(preparation.get("error", "Ortskarte konnte nicht vorbereitet werden."))
	elif phase == "orbit" and String(preparation.get("status", "")) == "cancelled" and _last_preparation_status != "cancelled":
		_error.text = ""
	_last_preparation_status = String(preparation.get("status", ""))
	_close.visible = phase in ["grounded", "orbit", "quantum", "stopped"] and not _framed
	_close.text = "Abflug vorbereiten" if phase == "grounded" else "Trupp"
	var campaign: Dictionary = _runtime.get("campaign", {})
	_update_fuel_help()
	var locations: Dictionary = campaign.get("locations", {})
	_sync_locations(locations, Dictionary(campaign.get("location_availability", {})))
	_navigation.refresh(campaign, travel)
	var selected: String = String(campaign.get("selected_location_id", ""))
	var location_orbits: Dictionary = travel.get("location_orbits", {})
	var accepted_locations := {}
	var job_locations := {}
	var guidance: PackedStringArray = []
	var job_availability: Dictionary = campaign.get("job_availability", {})
	for id: String in Dictionary(campaign.get("jobs", {})):
		var job_data: Dictionary = campaign.jobs[id]
		var job_location := String(job_data.get("location_id", ""))
		var status := String(job_data.get("status", ""))
		if status in ["accepted", "active"]: accepted_locations[job_location] = true
		if bool(Dictionary(job_availability.get(id, {})).get("visible", false)) and status not in ["completed", "failed"]: job_locations[job_location] = true
		if job_location != selected or not bool(Dictionary(job_availability.get(id, {})).get("visible", false)): continue
		var job_orbit := String(location_orbits.get(job_location, ""))
		var job_body := String(Dictionary(Dictionary(travel.get("orbits", {})).get(job_orbit, {})).get("body_id", ""))
		var body_name := DISPLAY.body_name(job_body, Dictionary(travel.get("bodies", {})).get(job_body, {}))
		var job_state := Dictionary(job_availability.get(id, {}))
		var state_text := ("Gesperrt: " + String(job_state.get("message", ""))) if bool(job_state.get("shown_as_locked", false)) else String(DISPLAY.STATUS.get(status, status))
		if _framed:
			# Werte als Zeilen "Bezeichnung: Wert" (Hierarchie: Ort-Titel oben, dann Auftrag, dann Werte).
			guidance.append("Auftrag: %s\nKörper: %s\nStand: %s\nBelohnung: %d Credits" % [String(job_data.get("title", "Auftrag")), body_name, state_text, int(Dictionary(job_data.get("reward", {})).get("credits", 0))])
		else:
			guidance.append("%s\n%s · %s\nBelohnung: %d Credits" % [String(job_data.get("title", "Auftrag")), body_name, state_text, int(Dictionary(job_data.get("reward", {})).get("credits", 0))])
	_job_guidance.text = "\n".join(guidance)
	_job_guidance.visible = not guidance.is_empty()
	var place_markers: Dictionary={}
	for id in _destination_ids:
		var location: Dictionary = locations.get(id, {})
		var reason := _lock_reason(id)
		var required_orbit := String(location_orbits.get(id, "planet_orbit" if location_orbits.is_empty() else ""))
		var at_site_orbit: bool = phase == "orbit" and not required_orbit.is_empty() and orbit == required_orbit
		var selectable: bool = (phase == "grounded" or at_site_orbit) and reason.is_empty()
		# Ferner Ort: freigeschaltet, aber das Schiff steht im Orbit woanders. Einfachklick bleibt wirkungslos, Doppelklick merkt den Kurs vor.
		var course_target: bool = not selectable and reason.is_empty() and phase in ["orbit", "stopped"] and not required_orbit.is_empty() and required_orbit != orbit
		if reason.is_empty():
			# O9: Gueterzeichen und Filter-Kennungen je Ort (nur gelesen: Auftraege, Handelsdaten, Treibstoff-Erreichbarkeit).
			var tags: Array = []
			if accepted_locations.has(id) or job_locations.has(id): tags.append("jobs")
			if has_trade(id): tags.append("trade")
			var outcome: Dictionary = Dictionary(Dictionary(travel.get("fuel_reachability", {})).get(id, {}))
			if bool(outcome.get("ok", false)) and bool(outcome.get("route_ok", true)): tags.append("reach")
			place_markers[id]={"name":DISPLAY.location_name(id, location),"available":selectable,"selected":selected==id,"accepted_job":accepted_locations.has(id),"reason":reason,"region_position":location.get("region_position",[]),"course_target":course_target,"goods":goods_for(id),"tags":tags,
				"course_goal":not _pending_jump.is_empty() and String(location_orbits.get(id, "")) == String(_pending_jump.get("orbit_id", ""))}
	# I2: Die Sternkarte zeigt Karten (Welten) mit Namen, nicht die Orte darauf. Je Karte ein Marker am Einstiegsort (erster freigeschalteter
	# Ort der Karte); Auswahl, Auftrag, Handel, Gueter und Kursziel aller Orte der Karte laufen im Marker zusammen. Die Orte stehen im Baum.
	var location_names := {}
	for id in _destination_ids: location_names[id] = DISPLAY.location_name(id, locations.get(id, {}))
	var marker_locations: Dictionary={}
	for entry: Dictionary in WORLD_MAPS.entries_for(Array(_destination_ids), location_names):
		var entry_id := ""
		for id: String in entry.locations:
			if place_markers.has(id):
				entry_id = id
				break
		if entry_id.is_empty(): continue
		var marker: Dictionary = Dictionary(place_markers[entry_id]).duplicate(true)
		marker["name"] = String(entry.name)
		marker["map_id"] = String(entry.id)
		marker["body_id"] = WORLD_MAPS.body_of_entry(entry, travel)
		marker["places"] = entry.locations
		var all_tags: Array = Array(marker.get("tags", []))
		var all_goods: Array = Array(marker.get("goods", []))
		for id: String in entry.locations:
			if not place_markers.has(id): continue
			var other: Dictionary = place_markers[id]
			if bool(other.get("selected", false)): marker["selected"] = true
			if bool(other.get("accepted_job", false)): marker["accepted_job"] = true
			if bool(other.get("course_goal", false)): marker["course_goal"] = true
			for tag: Variant in Array(other.get("tags", [])):
				if not all_tags.has(tag): all_tags.append(tag)
			for good: Variant in Array(other.get("goods", [])):
				if not all_goods.has(good): all_goods.append(good)
		marker["tags"] = all_tags
		marker["goods"] = all_goods
		# Rueckweg/Lage: eigene Kraefte an Orten dieser Karte tragen ihre Lage in den Marker (leer = kein Ring); mehrere Orte derselben
		# Weltkarte werden zusammengefasst, keiner faellt weg.
		var here_entries: Array = []
		for id: String in entry.locations:
			if _presence.has(id): here_entries.append(_presence[id])
		marker["presence"] = PRESENCE.merge(here_entries)
		marker_locations[entry_id] = marker
	_canvas.call("set_location_snapshot",marker_locations)
	_update_reach_ring()
	var selected_location: Dictionary = locations.get(selected, {})
	_destination_heading.text = DISPLAY.location_name(selected, selected_location)
	if selected != _picture_location:
		_picture_location = selected
		_destination_picture.texture = APP_THEME.location_picture(selected)
		_destination_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED if selected == "satellite_crash" else TextureRect.STRETCH_KEEP_ASPECT_COVERED
	var job: Dictionary = Dictionary(campaign.get("jobs", {})).get(String(campaign.get("selected_job_id", "")), {})
	_selection.text = String(job.get("title", "Ortsbesuch")) if _destination_ids.has(selected) else ""
	var selected_orbit := String(location_orbits.get(selected, "planet_orbit" if location_orbits.is_empty() else ""))
	var at_selected_orbit := phase == "orbit" and not selected_orbit.is_empty() and orbit == selected_orbit
	_maybe_preview_home_course(previous_phase, phase, travel, campaign)
	# Usability M1 (A4): Steht der Heimkurs nach dem Abheben, ist "Start" der Hauptknopf (kein "Anflug starten" zurueck zum erledigten Ort).
	_approach.visible = at_selected_orbit and _destination_ids.has(selected) and not _auto_home_course
	_approach.disabled = not _lock_reason(selected).is_empty() or not at_selected_orbit
	_approach.text = "Anflug starten"
	_land.visible = phase == "orbit" and orbit == "moon_orbit"
	# Usability M1 (B4): Steht nach der Ankunft ein fertiger Knopf bereit, nennt der Ankunftssatz genau diesen Knopf.
	if not _arrival_note.is_empty() and _error.text == _arrival_note and _arrival_note.begins_with("Im Orbit angekommen"):
		var ready_button: Button = _land if _land.visible else (_approach if _approach.visible and not _approach.disabled else null)
		if ready_button != null:
			_error.text = "Im Orbit angekommen: „%s“ drücken." % ready_button.text
			_arrival_note = _error.text
	# Im Rahmen nur, solange wirklich geladen wird (Anflug); kein Dauerhinweis neben "Anflug starten".
	_boundary.visible = phase == "approach" if _framed else (_approach.visible or phase == "approach")
	_error.visible = not _error.text.is_empty()
	_try_orbit_view()
	_sync_shell()
	_update_map_view_rect()
	_fit_details_height()
	_update_filter_count()

## Lage eigener Kraefte je Ort (location_id -> Eintrag aus LocationPresenceProjection); leer, wenn niemand irgendwo ist.
func get_presence_snapshot() -> Dictionary:
	return _presence.duplicate(true)

## Ortspanel-Bloecke je Ort mit Lage: Ort, Lagezeile, Trupps/Schiffe und "Zum Einsatz: <Ort>" (laufender Auftrag) bzw.
## "Zum Ort: <Ort>" (nur Kraefte). Bloecke entstehen/verschwinden nur,
## wenn sich die Orte aendern; sonst werden nur Texte gesetzt, wenn sie sich unterscheiden.
func _sync_presence_rows() -> void:
	if _presence_list == null: return
	for id: String in _presence_rows.keys():
		if not _presence.has(id):
			(_presence_rows[id].box as Control).queue_free()
			_presence_list.remove_child(_presence_rows[id].box)
			_presence_rows.erase(id)
	for id: String in _presence:
		var here: Dictionary = _presence[id]
		if not _presence_rows.has(id):
			var box := PanelContainer.new()
			box.name = "Presence_" + id
			box.add_theme_stylebox_override("panel", TacticalUITheme.new_box(UiTokens.SURFACE_1, UiTokens.GREEN, 1, Vector4(UiTokens.SPACE_8, UiTokens.SPACE_8, UiTokens.SPACE_8, UiTokens.SPACE_8)))
			var column := VBoxContainer.new()
			column.add_theme_constant_override("separation", UiTokens.SPACE_4)
			box.add_child(column)
			var title := _label("", UiTokens.FONT_16, UiTokens.TEXT)
			title.name = "PresenceTitle"
			column.add_child(title)
			# Lagezeile mit geschuetzten Leerzeichen: bricht nur nach "·", nie mitten in "1 Trupp".
			var status := _label("", UiTokens.FONT_14, UiTokens.GREEN)
			status.name = "PresenceLine"
			column.add_child(status)
			var details := _label("", UiTokens.FONT_14, UiTokens.TEXT_MUTED)
			details.name = "PresenceDetails"
			column.add_child(details)
			var location_id := id
			var button := _button("ReturnToMission_" + id, "", func(): _send("focus_location", {"location_id": location_id}))
			button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			APP_THEME.primary(button)
			column.add_child(button)
			_presence_list.add_child(box)
			_presence_rows[id] = {"box": box, "title": title, "status": status, "details": details, "button": button}
		var row: Dictionary = _presence_rows[id]
		var place := String(here.place_name)
		if (row.title as Label).text != place: (row.title as Label).text = place
		var status_text := PRESENCE.wrap_safe(String(here.line))
		if (row.status as Label).text != status_text: (row.status as Label).text = status_text
		if (row.details as Label).text != String(here.details): (row.details as Label).text = String(here.details)
		(row.details as Label).visible = not String(here.details).is_empty()
		var running := bool(here.running)
		var button_text := ("Zum Einsatz: " if running else "Zum Ort: ") + place
		if (row.button as Button).text != button_text:
			(row.button as Button).text = button_text
			(row.button as Button).tooltip_text = "Zurück in den laufenden Einsatz an diesem Ort (dieselbe Einsatzinstanz, kein neuer Einsatz)" if running else "Zu deinen Kräften an diesem Ort (dieselbe Ortsinstanz, kein neuer Einsatz)"
	var any := not _presence.is_empty()
	if _presence_list.visible != any: _presence_list.visible = any

## Namen der Spielerschiffe (craft_id -> Name), Schiffe ohne Marke (nur Stationsshuttle) und Schiffstypen (craft_id -> model_id).
func _ship_names() -> Array:
	var names := {}
	var hidden: Array = []
	var models := {}
	for craft: Variant in Array(_runtime.get("crafts", [])):
		if not craft is Dictionary: continue
		var id := String(craft.get("craft_id", ""))
		if id.is_empty(): continue
		if bool(craft.get("service_only", false)): hidden.append(id)
		else: names[id] = craft_title(craft)
		if not String(craft.get("model_id", "")).is_empty(): models[id] = String(craft.get("model_id", ""))
	return [names, hidden, models]

func _place_name(location_id: String) -> String:
	if location_id.is_empty(): return "Ziel"
	return DISPLAY.location_name(location_id, Dictionary(Dictionary(_runtime.get("campaign", {})).get("locations", {})).get(location_id, {}))

func _marker_short(route: Dictionary, target: bool) -> String:
	var orbit_id := String(route.get("target_orbit_id" if target else "orbit_id", ""))
	if orbit_id.is_empty(): return "Weltraum"
	var marker_id := String(route.get("target_orbit_marker_id" if target else "orbit_marker_id", GRID.ORBIT_MARKER_IDS[0]))
	return "%s OM-%s" % [_orbit_name(orbit_id), marker_id.get_slice("_", 1)]

## Statuszeile ueber der Karte: welches Schiff fliegt gerade wohin (Automatik und Handflug); danach der Ankunftshinweis.
func _update_flight_status(travel: Dictionary, phase: String) -> void:
	if _flight_status == null: return
	var named := _ship_names()
	var names: Dictionary = named[0]
	var hidden: Array = named[1]
	_canvas.call("set_ship_names", names, hidden)
	_canvas.call("set_ship_models", named[2])
	var routes: Dictionary = travel.get("routes", {})
	if routes.is_empty(): routes = {String(travel.get("craft_id", "")): travel}
	var active := String(travel.get("craft_id", ""))
	var transit: Dictionary = Dictionary(travel.get("orbit_transit", {}))
	var by_hand := not bool(travel.get("orbit_transit_automatic", true))
	var lines := PackedStringArray()
	var ids: Array = routes.keys()
	ids.sort()
	for id: Variant in ids:
		var key := String(id)
		if key.is_empty() or key in hidden: continue
		var route: Dictionary = routes[id]
		var name := String(names.get(key, CANVAS.SHIP_FALLBACK_NAME))
		match String(route.get("phase", "grounded")):
			"quantum":
				lines.append("%s fliegt: %s → %s" % [name, _marker_short(route, false), _marker_short(route, true)])
			"approach":
				var place := String(route.get("location_id", ""))
				if place.is_empty(): place = String(Dictionary(_runtime.get("campaign", {})).get("selected_location_id", ""))
				lines.append("%s fliegt: %s → %s" % [name, _marker_short(route, false), _place_name(place)])
			"orbit":
				if key == active and String(transit.get("status", "")) in ["flying", "starting", "manual"]:
					var how := " (von Hand)" if by_hand else ""
					var place := _place_name(String(transit.get("location_id", "")))
					if transit.get("direction") == "outbound": lines.append("%s fliegt%s: %s → Weltraum" % [name, how, place])
					else: lines.append("%s fliegt%s: %s → %s" % [name, how, _marker_short(route, false), place])
	if phase in ["quantum", "approach", "grounded", "surface"]: _arrival_note = ""
	if phase == "orbit" and not _arrival_note.is_empty(): lines.append(_arrival_note)
	_flight_status.text = "\n".join(lines)
	_flight_status.visible = not lines.is_empty()
	# O9 Korrektur 4: In der OM-Karte steht die Fluglinie als Statuszeile in der Schiffskarte links, nicht lose ueber der Karte.
	var per_craft := {}
	for id: Variant in names:
		for line: String in lines:
			if line.begins_with(String(names[id]) + " fliegt"): per_craft[String(id)] = "Fliegt" + line.trim_prefix(String(names[id]) + " fliegt")
	if _wing_panel != null: _wing_panel.call("set_status_lines", per_craft)
	if _framed and _orbit_visible and _orbit_left != null and _orbit_left.visible: _flight_status.visible = false

func _update_fuel_help() -> void:
	if _fuel_help == null: return
	var travel: Dictionary = _runtime.get("space_travel", {})
	var reach: Dictionary = travel.get("fuel_reachability", {})
	var campaign: Dictionary = _runtime.get("campaign", {})
	var locations: Dictionary = campaign.get("locations", {})
	var availability: Dictionary = campaign.get("location_availability", {})
	# Regel 8 / Auftrag 21.11.: erreichbar = die nächste Etappe ist bezahlbar; zusätzlich: reicht der Treibstoff für den ganzen Hinweg?
	var lines: PackedStringArray = ["TREIBSTOFF · nächste Etappe und ganzer Hinweg"]
	for id in reach:
		if not bool(Dictionary(availability.get(id, {})).get("ok", false)): continue
		var outcome: Dictionary = reach[id]
		var name := DISPLAY.location_name(id, locations.get(id, {}))
		var next_ok := bool(outcome.get("ok", false))
		var detail := ""
		if not next_ok:
			detail = " · " + String(outcome.get("message", "Nicht verfügbar"))
		elif not bool(outcome.get("route_ok", true)):
			detail = " · nächste Etappe möglich, der ganze Hinweg braucht %d (vorhanden %d)" % [int(ceil(float(outcome.get("needed_total", 0.0)))), int(floor(float(outcome.get("available", 0.0))))]
		else:
			detail = " · ganzer Hinweg gedeckt"
		lines.append(("Erreichbar: " if next_ok else "Nicht erreichbar: ") + name + detail)
	if lines.size() == 1: lines.append("Keine Routendaten für verfügbare Ziele.")
	_fuel_help.text = "\n".join(lines)
	# O5c: Im Rahmen steht die angeheftete Tafel in der Schublade (Leiste "Reichweite" oder Knopf "Treibstoff & Reichweite");
	# Alt halten zeigt sie wie bisher kurz im Zielfeld.
	if _framed and _shell_drawer != null:
		var open_id := String(_shell_drawer.call("current_id"))
		if _fuel_pinned and open_id != "fuel":
			_fuel_help.visible = true
			_shell_drawer.call("open", "fuel", _fuel_help, DRAWER_WIDTH, "Treibstoff & Reichweite")
		elif not _fuel_pinned and open_id == "fuel":
			_shell_drawer.call("close")
	_fuel_help.visible = (_show_fuel_help or _fuel_pinned) and is_visible_in_tree()

## Auskunft des Nottankdienstes fuer das Schiff, das die Karte gerade zeigt (im Orbitbild das gewaehlte). Nur lesend.
func _tanker_view() -> Dictionary:
	if not _tanker_view_provider.is_valid(): return {}
	var craft_id: String = _orbit_craft_id if _orbit_visible and not _orbit_craft_id.is_empty() else String(Dictionary(_runtime.get("space_travel", {})).get("craft_id", ""))
	if craft_id.is_empty(): return {}
	var result: Variant = _tanker_view_provider.call(craft_id)
	return result if result is Dictionary else {}

func _on_fleet_craft_selected(index: int) -> void:
	_orbit_craft_id = String(_fleet_selector.get_item_metadata(index))
	_orbit_availability_signature = ""
	_send("space_focus_craft", {"craft_id":_orbit_craft_id})

func _on_map_craft_selected(craft_id: String) -> void:
	_canvas.call("set_selected_ship", craft_id)
	if _wing_panel != null: _wing_panel.select_for_craft(craft_id)
	var leader := craft_id
	for wing: Dictionary in Dictionary(Dictionary(_runtime.get("space_wings", {})).get("wings", {})).values():
		if craft_id in Array(wing.get("craft_ids", [])):
			var wing_leader := String(wing.get("leader_craft_id", ""))
			if not wing_leader.is_empty(): leader = wing_leader
			break
	_orbit_craft_id = leader
	_orbit_availability_signature = ""
	_send("space_focus_craft", {"craft_id":leader})

func _refresh_orbit_projection() -> void:
	var projection: Dictionary = {}
	if not _orbit_craft_id.is_empty() and _area_provider.is_valid():
		var result: Variant = _area_provider.call(_orbit_craft_id)
		if result is Dictionary: projection = result
	# Anzeige: Schiffsnamen statt Kennungen an den Marken der OM-Karte.
	_orbit_canvas.set("ship_names", _ship_names()[0])
	_orbit_canvas.call("set_projection",projection,_orbit_craft_id,_orbit_body_visual(projection))
	var available: bool = not _orbit_craft_id.is_empty() and String(_orbit_canvas.call("get_selected_craft_id")) == _orbit_craft_id
	_orbit_button.disabled = not available
	_orbit_button.tooltip_text = "Lokalen Orbit ansehen" if available else "Schiff explizit auswählen; benötigt einen aktiven lokalen Orbitbereich."
	if _orbit_visible and not available: _show_system_view()
	_update_orbit_caption()
	_refresh_station_dock_button()
	if _orbit_visible: _fit_details_height()

func _refresh_station_dock_button() -> void:
	if not is_instance_valid(_station_dock) or not is_instance_valid(_orbit_canvas): return
	var projection: Dictionary = _orbit_canvas.call("get_projection")
	var targets: Variant = projection.get("dock_targets")
	var expected := {"target_id":"polisa_station_dock","revision":"polisa_glut2_dock_v1"}
	var available: bool = is_visible_in_tree() and _orbit_visible and _commands.is_valid() and _area_provider.is_valid() and not _orbit_craft_id.is_empty() and String(_orbit_canvas.call("get_selected_craft_id")) == _orbit_craft_id and projection.get("ok") == true and projection.get("space_area_id") == "orbit_approach:glut_2" and targets is Array and targets.size() == 1 and targets[0] is Dictionary and targets[0] == expected
	_station_dock.visible = available
	_station_dock.disabled = not available

func _begin_station_dock() -> void:
	# Re-read the provider at click time; a displayed target is never a permit.
	_refresh_orbit_projection()
	if _station_dock.disabled or not _station_dock.is_visible_in_tree(): return
	_move_sequence += 1
	_send("space_begin_station_dock", {"craft_id":_orbit_craft_id,"location_id":"polisa","target_id":"polisa_station_dock","layout_revision":"polisa_glut2_dock_v1","request_id":"station-dock-ui:%s:%d" % [_move_session,_move_sequence]})

func _orbit_body_visual(projection: Dictionary) -> Dictionary:
	var area_id := String(projection.get("space_area_id",""))
	if not area_id.begins_with("orbit_approach:"): return {}
	var body_id := area_id.trim_prefix("orbit_approach:").uri_decode()
	var body: Dictionary = Dictionary(Dictionary(_runtime.get("space_travel",{})).get("bodies",{})).get(body_id,{})
	return {"name":DISPLAY.body_name(body_id, body),"color":Color.from_string(String(body.get("color","866349")),UiTokens.MAP_PLANET_ROCK)}

func _show_orbit_view() -> void:
	_refresh_orbit_projection()
	if _orbit_button.disabled: return
	var was_visible := _orbit_visible
	_orbit_visible = true
	_canvas.hide()
	_orbit_canvas.show()
	_orbit_center.show()
	# O9 Zoom System -> Planet -> Karte: die OM-Karte blendet weich ein (reduziert sofort).
	if not was_visible: UiMotion.fade_in(_orbit_canvas)
	_set_free_area_visible(false)
	call_deferred("_refresh_flight_status")
	_update_orbit_caption()
	_layout_details()
	_refresh_station_dock_button()
	_update_reach_ring()
	_sync_shell()
	_elapsed = 0.0

func _show_system_view() -> void:
	var was_orbit := _orbit_visible
	_orbit_visible = false
	_canvas.show()
	_orbit_canvas.hide()
	_orbit_center.hide()
	if was_orbit: UiMotion.fade_in(_canvas)
	_set_free_area_visible(true)
	call_deferred("_refresh_flight_status")
	_update_orbit_caption()
	_layout_details()
	_refresh_station_dock_button()
	_update_reach_ring()
	_sync_shell()
	_elapsed = 0.0

func _on_orbit_move_requested(craft_id: String, target_hex: Vector2i) -> void:
	if not _orbit_visible or craft_id.is_empty() or craft_id != _orbit_craft_id or String(_orbit_canvas.call("get_selected_craft_id")) != craft_id: return
	_move_sequence += 1
	_send("space_move",{"craft_id":craft_id,"target_hex":target_hex,"request_id":"orbit-ui:%s:%d" % [_move_session,_move_sequence]})

## Block "KURS": vorgemerktes Ziel mit Etappen und Treibstoff, Wahl des Durchflugs, Knopf "Start".
func _build_course_box(parent: VBoxContainer) -> void:
	_course_box = VBoxContainer.new()
	_course_box.name = "CoursePanel"
	_course_box.add_theme_constant_override("separation", 6)
	parent.add_child(_course_box)
	_course_heading = _label("KURS", UiTokens.FONT_20, UiTokens.TEXT)
	_course_heading.add_theme_font_override("font", APP_THEME.HEADING)
	_course_box.add_child(_course_heading)
	_course_text = _label("", UiTokens.FONT_16, UiTokens.TEAL)
	_course_text.name = "CourseText"
	_course_box.add_child(_course_text)
	_mode_row = HBoxContainer.new()
	_mode_row.name = "OrbitModeRow"
	_mode_row.add_theme_constant_override("separation", 4)
	_course_box.add_child(_mode_row)
	var caption := _label("Flug:", UiTokens.FONT_16, APP_THEME.MUTED)
	caption.autowrap_mode = TextServer.AUTOWRAP_OFF
	caption.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_mode_row.add_child(caption)
	var group := ButtonGroup.new()
	_mode_auto = _button("OrbitModeAutomatic", "Automatik", func(): _set_orbit_mode(true))
	_mode_manual = _button("OrbitModeManual", "Selbst fliegen", func(): _set_orbit_mode(false))
	_mode_auto.tooltip_text = "Der Durchflug zum Planeten oder ins All läuft von selbst."
	_mode_manual.tooltip_text = "Bei der Ankunft öffnet sich die Orbit-Ansicht; ein Klick schickt das Schiff dorthin."
	for button: Button in [_mode_auto, _mode_manual]:
		button.toggle_mode = true
		button.button_group = group
		# Schmal: eine Zeile, kleine Schrift, nur so breit wie der Text (beide gleich breit), so niedrig wie noetig.
		button.add_theme_font_size_override("font_size", UiTokens.FONT_14)
		button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		button.custom_minimum_size = Vector2(MODE_BUTTON_WIDTH, MODE_BUTTON_HEIGHT)
		_mode_row.add_child(button)
	_mode_auto.button_pressed = true
	_course_start = _button("StartCourse", "Start", _start_pending)
	_course_start.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_course_start.tooltip_text = "Kurs fliegen (Enter). Esc oder Rechtsklick auf freie Fläche verwirft das Ziel."
	_course_box.add_child(_course_start)
	_course_box.hide()

func _preview_jump(orbit_id: String, marker_id: String, fit_view: bool = true) -> void:
	var travel: Dictionary = _runtime.get("space_travel", {})
	if not GRID.can_jump_to_marker(travel, orbit_id, marker_id): return
	var changed := String(_pending_jump.get("orbit_id", "")) != orbit_id or String(_pending_jump.get("marker_id", "")) != marker_id
	_pending_jump = {"orbit_id": orbit_id, "marker_id": marker_id, "craft_id": String(travel.get("craft_id", "")), "wings": _selected_wings()}
	orbit_previewed.emit(orbit_id, marker_id)
	_update_course(travel, String(travel.get("phase", "grounded")))
	# O9 Korrektur 1: nach der Zielwahl passen Kurs und Reichweitenring ganz ins Bild (im Rahmen).
	if fit_view and changed: fit_course_view()

## Kamera auf Kurslinie und Reichweitenring (gleitet, reduziert sofort). Nur im Rahmen.
func fit_course_view() -> void:
	if not _framed or _canvas == null or _pending_jump.is_empty(): return
	var bounds: Rect2 = _canvas.call("course_bounds")
	var free: Rect2 = _canvas.call("get_view_rect")
	# Passt beides schon ins Bild, bleibt die Kamera stehen (kein unnoetiges Springen der Karte unter der Maus).
	if free.has_point(_canvas.call("map_to_screen", bounds.position)) and free.has_point(_canvas.call("map_to_screen", bounds.end)): return
	_canvas.call("fit_map_rect", bounds)

func _discard_preview() -> void:
	if _pending_jump.is_empty(): return
	_pending_jump = {}
	if _canvas != null: _canvas.call("clear_preview_course")
	_update_course(_runtime.get("space_travel", {}), String(Dictionary(_runtime.get("space_travel", {})).get("phase", "grounded")))

## "Start": der alte Weg (_jump) mit dem vorgemerkten Ziel. Gesperrt, wenn der Treibstoff nicht reicht.
func _start_pending() -> void:
	if _pending_jump.is_empty() or not _course_start_ok: return
	var orbit_id := String(_pending_jump.orbit_id)
	var marker_id := String(_pending_jump.marker_id)
	var pending := _pending_jump.duplicate()
	_error.text = ""
	orbit_requested.emit(orbit_id, marker_id)
	_jump(orbit_id, marker_id)
	var travel: Dictionary = _runtime.get("space_travel", {})
	if not _error.text.is_empty():
		# Abgelehnt: Ziel und Kurslinie bleiben stehen, der Grund steht im Fehlerfeld.
		_pending_jump = pending
		_open_orbit_on_arrival = false
		_error.visible = true
		_update_course(travel, String(travel.get("phase", "grounded")))
		return
	_pending_jump = {}
	_canvas.call("clear_preview_course")
	if not bool(travel.get("orbit_transit_automatic", true)):
		_open_orbit_on_arrival = true
		_arrival_saw_quantum = false
		_arrival_attempts = 0
		_arrival_target = {"orbit_id": orbit_id, "marker_id": marker_id}
		if _orbit_craft_id.is_empty():
			_orbit_craft_id = String(travel.get("craft_id", ""))
			_orbit_availability_signature = ""
	else:
		_open_orbit_on_arrival = false
	_update_course(travel, String(travel.get("phase", "grounded")))

## Usability M1 (A4): Hebt das Schiff von einem Ort ohne offenen Auftrag ab (Ort/Anflug -> Orbit), ist der Kurs zur Heimatbasis
## vorgemerkt (nur Vorschau, wie ein Doppelklick auf die Heimatbasis; Esc verwirft ihn).
## Playtest 06.12.2026 (Punkt 13): Wartet ein Auftrag aufs Hochladen (Daten an Bord), ist stattdessen der Kurs nach Polisa vorgemerkt.
func _maybe_preview_home_course(previous_phase: String, phase: String, travel: Dictionary, campaign: Dictionary) -> void:
	var target := auto_course_location(previous_phase, phase, travel, campaign, _pending_jump.is_empty())
	if target.is_empty():
		return
	_on_location_activated(target)
	_auto_home_course = not _pending_jump.is_empty()


## Reine Regel fuer den Heimkurs (pruefbar ohne Bildschirm): steht nach dem Abheben ein Kurs (Heimatbasis oder Polisa)?
static func home_course_wanted(previous_phase: String, phase: String, travel: Dictionary, campaign: Dictionary, no_pending_course: bool) -> bool:
	return not auto_course_location(previous_phase, phase, travel, campaign, no_pending_course).is_empty()


## Ziel des vorgemerkten Kurses nach dem Abheben: "polisa", wenn ein Auftrag aufs Hochladen wartet (pending_upload) und das Schiff
## nicht schon im Polisa-Orbit ist; sonst "homebase"; "" ohne Kurs (offener Auftrag am Ort, kein Abheben, Spielerkurs steht).
static func auto_course_location(previous_phase: String, phase: String, travel: Dictionary, campaign: Dictionary, no_pending_course: bool) -> String:
	if phase != "orbit" or not previous_phase in ["surface", "approach"] or not no_pending_course:
		return ""
	var selected := String(campaign.get("selected_location_id", ""))
	if selected.is_empty() or selected == "homebase":
		return ""
	var upload_waiting := false
	for job: Variant in Dictionary(campaign.get("jobs", {})).values():
		if not job is Dictionary:
			continue
		var status := String((job as Dictionary).get("status", ""))
		if String((job as Dictionary).get("location_id", "")) == selected and status in ["accepted", "active"]:
			return ""
		upload_waiting = upload_waiting or status == "pending_upload"
	var orbits: Dictionary = Dictionary(travel.get("location_orbits", {}))
	var current := String(travel.get("orbit_id", ""))
	var polisa_orbit := String(orbits.get("polisa", ""))
	if upload_waiting and selected != "polisa" and not polisa_orbit.is_empty() and polisa_orbit != current:
		return "polisa"
	var home_orbit := String(orbits.get("homebase", ""))
	return "homebase" if not home_orbit.is_empty() and home_orbit != current else ""


func _selected_wings() -> Array:
	return _wing_panel.selected_wing_ids() if _wing_panel != null else []

func _set_orbit_mode(automatic: bool) -> void:
	var travel: Dictionary = _runtime.get("space_travel", {})
	var craft_id := String(travel.get("craft_id", ""))
	if craft_id.is_empty() or automatic == bool(travel.get("orbit_transit_automatic", true)): return
	_send("space_set_orbit_automatic", {"craft_id": craft_id, "enabled": automatic})

## Fuer das Ziel: Treibstoff aus der Erreichbarkeit des zugehoerigen Ortes (so weit die Daten reichen). {text, ok}
func _course_fuel(travel: Dictionary, orbit_id: String) -> Dictionary:
	var location_orbits: Dictionary = travel.get("location_orbits", {})
	var selected := String(Dictionary(_runtime.get("campaign", {})).get("selected_location_id", ""))
	var location_id := ""
	var ids: Array = []
	for id in location_orbits:
		var hidden := bool(Dictionary(Dictionary(Dictionary(_runtime.get("campaign", {})).get("location_availability", {})).get(id, {})).get("hidden", false))
		if String(location_orbits[id]) == orbit_id and not hidden: ids.append(String(id))
	ids.sort()
	if String(location_orbits.get(selected, "")) == orbit_id:
		location_id = selected
	elif not ids.is_empty():
		location_id = String(ids[0])
	var reach: Dictionary = Dictionary(travel.get("fuel_reachability", {}))
	if location_id.is_empty() or not reach.has(location_id):
		return {"text": "Treibstoff: keine Angabe für dieses Ziel", "ok": true}
	var outcome: Dictionary = reach[location_id]
	# Hat der Koerper mehrere Orte, sagt der Text, fuer welchen die Zahl gilt.
	var label := "Treibstoff"
	if ids.size() > 1:
		var locations: Dictionary = Dictionary(Dictionary(_runtime.get("campaign", {})).get("locations", {}))
		label = "Treibstoff für " + DISPLAY.location_name(location_id, locations.get(location_id, {}))
	if not bool(outcome.get("ok", false)):
		var why := String(outcome.get("message", "Zu wenig Treibstoff"))
		return {"text": label + ": reicht nicht · " + why, "ok": false}
	if not bool(outcome.get("route_ok", true)):
		return {"text": label + ": reicht für die nächste Etappe · ganzer Hinweg braucht %d (vorhanden %d)" % [int(ceil(float(outcome.get("needed_total", 0.0)))), int(floor(float(outcome.get("available", 0.0))))], "ok": true,
			"warning": "Reicht nur bis zum Orbit – dort tanken oder den Nottankdienst rufen."}
	return {"text": label + ": reicht · ganzer Hinweg gedeckt", "ok": true}

func _update_course(travel: Dictionary, phase: String) -> void:
	if _course_box == null: return
	# Ein vorgemerktes Ziel gilt nur, solange der Sprung wirklich noch moeglich ist.
	if not _pending_jump.is_empty() and (phase not in ["orbit", "stopped"] or not GRID.can_jump_to_marker(travel, String(_pending_jump.orbit_id), String(_pending_jump.marker_id))):
		_pending_jump = {}
	# Anderes Schiff oder andere Schiffsgruppe gewaehlt: das Ziel galt fuer die alte Wahl und wird verworfen.
	if not _pending_jump.is_empty() and (String(_pending_jump.get("craft_id", "")) != String(travel.get("craft_id", "")) or _pending_jump.get("wings", []) != _selected_wings()):
		_pending_jump = {}
	var automatic := bool(travel.get("orbit_transit_automatic", true))
	var available := bool(travel.get("orbit_transit_available", false))
	var has_craft := not String(travel.get("craft_id", "")).is_empty()
	_mode_row.visible = available
	_mode_auto.set_pressed_no_signal(automatic)
	_mode_manual.set_pressed_no_signal(not automatic)
	_mode_auto.disabled = not has_craft
	_mode_manual.disabled = not has_craft
	var pending := not _pending_jump.is_empty()
	_course_box.visible = pending or available
	if _details_route != null:
		_details_route.visible = pending and _course_text.get_parent() == _details_route
	_course_text.visible = pending
	_course_start.visible = pending
	if pending:
		var orbit_id := String(_pending_jump.orbit_id)
		var marker_id := String(_pending_jump.marker_id)
		var destination := Vector2.ZERO
		var found := false
		for marker: Dictionary in Array(Dictionary(Dictionary(travel.get("orbits", {})).get(orbit_id, {})).get("markers", [])):
			if String(marker.get("id", "")) == marker_id:
				destination = GRID.normalized(GRID.cell_from_record(marker))
				found = true
		var origin := GRID.pair(travel.get("position", []))
		if found: _canvas.call("set_preview_course", origin, destination)
		var cells := int(_canvas.call("get_preview_cell_count"))
		var fuel := _course_fuel(travel, orbit_id)
		_course_start_ok = bool(fuel.ok) and found
		var lines := PackedStringArray(["Ziel: %s · Marker %s" % [_orbit_name(orbit_id), marker_id.get_slice("_", 1)]])
		lines.append("Etappe: Quantensprung" + (" · %d Felder" % maxi(cells - 1, 1) if cells > 0 else ""))
		lines.append(String(fuel.text))
		if fuel.has("warning"): lines.append(String(fuel.warning))
		if not _course_start_ok: lines.append("Start gesperrt.")
		_course_text.text = "\n".join(lines)
		_course_start.disabled = not _course_start_ok
	else:
		_canvas.call("clear_preview_course")
		_course_start_ok = true
		_auto_home_course = false
	_update_arrival(phase)
	_update_reach_ring()

## "Selbst fliegen": Kommt das Schiff an, oeffnet sich die Orbit-Ansicht von selbst (wenn der lokale Orbit schon bereitsteht).
func _update_arrival(phase: String) -> void:
	# Abflug vom Boden im Handflug: Das Schiff startet am oberen Planetenrand; einmal je Abflug sagen, wie es weitergeht.
	var travel: Dictionary = _runtime.get("space_travel", {})
	var transit: Dictionary = Dictionary(travel.get("orbit_transit", {}))
	if phase == "orbit" and not bool(travel.get("orbit_transit_automatic", true)) and transit.get("direction") == "outbound" and transit.get("status") == "manual":
		var hint_key := String(travel.get("craft_id", "")) + ":" + String(transit.get("location_id", ""))
		if hint_key != _outbound_hint_key:
			_outbound_hint_key = hint_key
			_error.text = "Abgehoben. Fliege auf der Orbit-Karte nach unten ins Weltall, dann kannst du über die Sternkarte weiterfliegen – oder stelle oben auf „Automatisch“."
			_error.add_theme_color_override("font_color", UiTokens.TEXT_MUTED)
			_arrival_note = _error.text
			# Abflug im Handflug: gleich auf die Orbit-Karte, dort wird nach unten ins Weltall geflogen.
			_request_orbit_view()
	elif phase != "orbit":
		_outbound_hint_key = ""
	if not _open_orbit_on_arrival: return
	# War die Karte waehrend des Sprungs verdeckt, wurde "quantum" nie gesehen: dann zaehlt, dass das Schiff am Ziel steht.
	var at_target := not _arrival_target.is_empty() and String(_runtime.get("space_travel", {}).get("orbit_id", "")) == String(_arrival_target.orbit_id) and String(_runtime.get("space_travel", {}).get("orbit_marker_id", "")) == String(_arrival_target.marker_id)
	if phase == "quantum":
		_arrival_saw_quantum = true
	elif phase == "orbit" and (_arrival_saw_quantum or at_target):
		_arrival_attempts += 1
		if _arrival_attempts == 1:
			# Einmal je Ankunft im Handflug: Der Spieler soll nicht ratlos im Orbit stehen.
			_error.text = "Im Orbit angekommen. Öffne „Orbit ansehen“ und klicke auf den Planeten oben – oder stelle oben auf „Automatisch“."
			_error.add_theme_color_override("font_color", UiTokens.TEXT_MUTED)
			_arrival_note = _error.text
		_show_orbit_view()
		if _orbit_visible or _arrival_attempts > 40: _open_orbit_on_arrival = false
	elif phase in ["grounded", "surface", "approach"]:
		_open_orbit_on_arrival = false

func get_course_snapshot() -> Dictionary:
	var travel: Dictionary = _runtime.get("space_travel", {})
	return {"pending": _pending_jump.duplicate(), "text": _course_text.text if not _pending_jump.is_empty() else "", "start_disabled": _course_start.disabled,
		"line_points": Array(_canvas.call("get_preview_course")).size() if _canvas != null else 0,
		"mode": "automatic" if bool(travel.get("orbit_transit_automatic", true)) else "manual", "orbit_view_open": _orbit_visible}

func _phase_text(travel: Dictionary, preparation: Dictionary = {}) -> String:
	var phase := String(travel.get("phase", "grounded"))
	if phase == "orbit":
		var transit: Dictionary = travel.get("orbit_transit", {})
		if transit.get("status") == "flying":
			return "Orbitdurchflug → " + ("Planet" if transit.get("direction") == "inbound" else "Weltraum / System")
		if transit.get("status") == "manual" and not String(transit.get("reason", "")).is_empty():
			return "Orbitdurchflug angehalten · manuelle Steuerung verfügbar"
		if String(preparation.get("status", "")) == "failed": return "Ortskarte konnte nicht vorbereitet werden · Zurück im Orbit."
		if String(preparation.get("status", "")) == "cancelled": return "Anflug abgebrochen · Zurück im Orbit."
	match phase:
		"grounded":
			var location_id := String(travel.get("location_id", "homebase"))
			return DISPLAY.location_name(location_id, Dictionary(Dictionary(_runtime.get("campaign", {})).get("locations", {})).get(location_id, {})) + " · Gelandet"
		"quantum": return "Warp-Sprung → %s · %d %%" % [_marker_name(travel, true), roundi(float(travel.get("progress", 0.0)) * 100)]
		"stopped": return "Sprung abgebrochen · Position gehalten"
		"orbit": return "%s erreicht" % _marker_name(travel)
		"approach":
			match String(preparation.get("status", "loading_data")):
				"preparing_resources": return "Ortskarte wird vorbereitet · %d %%" % roundi(clampf(float(preparation.get("progress", 0.0)), 0.0, 1.0) * 100.0)
				"ready": return "Ortskarte bereit · Einsatz wird geöffnet …"
			return "Anflug · Ortskarte wird geladen …"
		"surface": return "Am Zielort"
	return "Sternkarte wird vorbereitet …"

func _open_operations() -> void:
	var phase: String = String(Dictionary(_runtime.get("space_travel", {})).get("phase", "grounded"))
	_send("space_prepare_launch" if phase == "grounded" else "space_open_operations")

func _orbit_name(id: String) -> String:
	var travel: Dictionary = _runtime.get("space_travel", {})
	return DISPLAY.orbit_name(id, travel)

func _marker_name(travel: Dictionary, target: bool = false) -> String:
	var orbit_id := String(travel.get("target_orbit_id" if target else "orbit_id", ""))
	var marker_id := String(travel.get("target_orbit_marker_id" if target else "orbit_marker_id", GRID.ORBIT_MARKER_IDS[0]))
	return "%s · Marker %s" % [_orbit_name(orbit_id), marker_id.get_slice("_", 1)]

func _lock_reason(location_id: String) -> String:
	var campaign: Dictionary = _runtime.get("campaign", {})
	var availability: Dictionary = Dictionary(campaign.get("location_availability", {})).get(location_id, {})
	return "" if bool(availability.get("ok", false)) else String(availability.get("message", "Ziel zurzeit nicht verfügbar"))

func _craft_id() -> String:
	var runtime: Dictionary = _provider.call() if _provider.is_valid() else _runtime
	return String(Dictionary(runtime.get("space_travel", {})).get("craft_id", ""))

func _jump(orbit_id: String, marker_id: String) -> void:
	var selected: Array = _wing_panel.selected_wing_ids() if _wing_panel != null else []
	if not selected.is_empty() and _commands.is_valid():
		var wings: Dictionary = Dictionary(_runtime.get("space_wings", {})).get("wings", {})
		var sent := {}
		var failures: PackedStringArray = []
		for wing_id in selected:
			for id in Array(Dictionary(wings.get(wing_id, {})).get("craft_ids", [])):
				var craft_id := String(id)
				if craft_id.is_empty() or sent.has(craft_id): continue
				sent[craft_id] = true
				var result: Variant = _commands.call("space_start_quantum", {"craft_id":craft_id, "target_orbit_id":orbit_id, "target_orbit_marker_id":marker_id})
				if not result is Dictionary or not bool(result.get("ok", false)):
					failures.append(craft_id + ": " + (String(result.get("message", "Sprung abgelehnt")) if result is Dictionary else "Sprung abgelehnt"))
		refresh()
		_error.text = "\n".join(failures) if not failures.is_empty() else ("Keine Schiffe in der Auswahl." if sent.is_empty() else "")
		_error.visible = not _error.text.is_empty()
		return
	_send("space_start_quantum", {"craft_id": _craft_id(), "target_orbit_id": orbit_id, "target_orbit_marker_id": marker_id})

## I2: Gehoeren die beiden Orte zur selben Karte (Welt)? Dann bleibt ein schon gewaehlter Ort stehen, wenn das Kartenschild angeklickt wird.
func _same_map(first_id: String, second_id: String) -> bool:
	if first_id.is_empty() or second_id.is_empty(): return false
	if first_id == second_id: return true
	var ids := Array(_destination_ids)
	for entry: Dictionary in WORLD_MAPS.entries_for(ids):
		if Array(entry.locations).has(first_id) and Array(entry.locations).has(second_id): return true
	return false

func _selected_location() -> String:
	return String(Dictionary(_runtime.get("campaign", {})).get("selected_location_id", ""))

func _on_map_marker_selected(location_id: String) -> void:
	if _same_map(_selected_location(), location_id): return
	_select(location_id)

## I4: Doppelklick im Systembaum auf eine Welt (Koerper) oder Karte: Karte zoomt hinein (wie der Doppelklick auf der Karte selbst).
func _on_tree_zoom_requested(kind: String, id: String) -> void:
	if kind == "body":
		_canvas.call("zoom_to_body", id)
		return
	_canvas.call("zoom_to_location", id)
	_on_location_activated(id)

func _select(location_id: String) -> void:
	var runtime: Dictionary = _provider.call() if _provider.is_valid() else _runtime
	var campaign: Dictionary = runtime.get("campaign", {})
	var selected_job: String = String(campaign.get("selected_job_id", ""))
	var jobs: Dictionary = campaign.get("jobs", {})
	var job: Dictionary = jobs.get(selected_job, {})
	var job_id := ""
	if String(job.get("location_id", "")) == location_id and String(job.get("status", "")) in ["accepted", "active"]:
		job_id = selected_job
	if job_id.is_empty():
		for id in jobs:
			var accepted: Dictionary = jobs[id]
			if String(accepted.get("location_id", "")) == location_id and String(accepted.get("status", "")) == "accepted":
				job_id = String(id)
				break
	_send("select_destination", {"location_id": location_id, "job_id": job_id})

## Doppelklick auf einen Ort (die Karte zoomt schon auf ihn): Kurs dorthin vormerken. Der Flug startet NICHT; "Start" (Quantensprung)
## bzw. "Anflug starten" bleibt der Knopf. Ein Ort wird nur gewaehlt, wenn der Befehlsweg das erlaubt (am Boden oder im Orbit des
## Ortes); ein ferner Ort (Schiff im Orbit woanders) bekommt nur den Kurs zu seinem Orbit. Kein Wechsel der Ansicht, darum geht der
## vorgemerkte Kurs nicht verloren. Steht das Schiff schon im Orbit des Ortes, zeigt "Anflug starten" samt Ladehinweis den naechsten Schritt.
func _on_location_activated(location_id: String) -> void:
	var travel: Dictionary = _runtime.get("space_travel", {})
	var phase := String(travel.get("phase", "grounded"))
	var orbit_id := String(Dictionary(travel.get("location_orbits", {})).get(location_id, "planet_orbit" if Dictionary(travel.get("location_orbits", {})).is_empty() else ""))
	var at_site_orbit := phase == "orbit" and not orbit_id.is_empty() and orbit_id == String(travel.get("orbit_id", ""))
	if (phase == "grounded" or at_site_orbit) and not _same_map(_selected_location(), location_id):
		_select(location_id)
	if orbit_id.is_empty() or at_site_orbit: return
	var markers: Array = Dictionary(Dictionary(travel.get("orbits", {})).get(orbit_id, {})).get("markers", [])
	var origin := GRID.pair(travel.get("position", []))
	var best_id := ""
	var best_distance := INF
	for marker: Variant in markers:
		if not marker is Dictionary: continue
		var marker_id := String(marker.get("id", ""))
		if marker_id.is_empty() or not GRID.can_jump_to_marker(travel, orbit_id, marker_id): continue
		var distance := origin.distance_squared_to(GRID.normalized(GRID.cell_from_record(marker)))
		if distance < best_distance:
			best_distance = distance
			best_id = marker_id
	if not best_id.is_empty():
		# Doppelklick hat schon auf den Ort gezoomt: diese Ansicht bleibt (kein Einpassen auf den Kurs).
		_preview_jump(orbit_id, best_id, false)
		if not _pending_jump.is_empty():
			var site_name := DISPLAY.location_name(location_id, Dictionary(Dictionary(_runtime.get("campaign", {})).get("locations", {})).get(location_id, {}))
			_course_notice = "Kurs zu %s gesetzt – Start drücken" % site_name
			_status.text = _phase_text(travel, _runtime.get("map_preparation", {})) + "\n" + _course_notice

func _cancel_current_travel() -> void:
	var phase := String(Dictionary(_runtime.get("space_travel", {})).get("phase", ""))
	if phase == "approach":
		if bool(Dictionary(_runtime.get("map_preparation", {})).get("cancel_available", false)):
			_send("space_cancel_approach", {"craft_id": _craft_id()})
	else:
		_send("space_abort_quantum", {"craft_id": _craft_id()})

func _begin_approach() -> void:
	var runtime: Dictionary = _provider.call() if _provider.is_valid() else _runtime
	_send("space_begin_approach", {"craft_id": _craft_id(), "location_id": String(Dictionary(runtime.get("campaign", {})).get("selected_location_id", ""))})
	# Selbst fliegen: nach "Anflug starten" gleich die Orbit-Ansicht zeigen, statt ueber den Durchflug zu warten.
	if _error.text.is_empty(): _request_orbit_view()

## Selbst fliegen: nach erfolgreichem Start (Anflug oder Abflug) von selbst auf die Orbit-Karte wechseln. Das Schiff, das fliegt,
## wird dort gewaehlt (auch wenn der Spieler vorher keins gewaehlt hat); steht der Orbitbereich noch nicht bereit, versucht es
## die Karte in den naechsten Takten erneut. Bei "Automatik" bleibt die Ansicht, wo sie ist.
func _request_orbit_view() -> void:
	var travel: Dictionary = _runtime.get("space_travel", {})
	var craft_id := String(travel.get("craft_id", ""))
	if bool(travel.get("orbit_transit_automatic", true)) or craft_id.is_empty(): return
	_orbit_craft_id = craft_id
	_orbit_availability_signature = ""
	_orbit_view_wanted = 100
	_try_orbit_view()

func _try_orbit_view() -> void:
	if _orbit_view_wanted <= 0: return
	_orbit_view_wanted -= 1
	if not _orbit_visible: _show_orbit_view()
	if _orbit_visible:
		_orbit_view_wanted = 0
		orbit_view_opened.emit(_orbit_craft_id)

func _send(operation: String, payload: Dictionary = {}) -> void:
	if not _commands.is_valid():
		return
	var result: Variant = _commands.call(operation, payload)
	_error.remove_theme_color_override("font_color")
	_error.text = String(Dictionary(result).get("message", "Aktion wurde abgelehnt.")) if result is Dictionary and not bool(result.get("ok", false)) else ""
	if operation in ["space_move", "space_begin_station_dock"]:
		_refresh_orbit_projection()
		_error.visible = not _error.text.is_empty()
	else:
		var rejected := result is Dictionary and not bool(result.get("ok", false))
		var rejected_message := _error.text
		refresh()
		if rejected:
			_error.text = rejected_message
			_error.visible = not rejected_message.is_empty()

func _notification(what: int) -> void:
	# Die Hilfe-Tafel lebt ausserhalb des Baums, solange die Schublade zu ist.
	if what == NOTIFICATION_PREDELETE and _help_label != null and is_instance_valid(_help_label) and _help_label.get_parent() == null:
		_help_label.free()

func get_ui_snapshot() -> Dictionary:
	return {"phase": String(Dictionary(_runtime.get("space_travel", {})).get("phase", "grounded")), "status": _status.text, "load_boundary": _boundary.text if _boundary.visible else "", "error": _error.text, "trade_reason": _lock_reason("trade_outpost"), "orbit_marker_count": _navigation.orbit_marker_count, "navigation_rebuilds": _navigation.rebuild_count}

## Anzeigename eines Schiffs: Landefaehren (Typ dropship) sind Pallasche; die Startkonfiguration nennt sie noch "Dropship N".
static func craft_title(craft: Dictionary) -> String:
	var dropship := String(craft.get("craft_type", "dropship")) == "dropship"
	var shown := String(craft.get("display_name", ""))
	if shown.is_empty(): shown = CANVAS.SHIP_FALLBACK_NAME if dropship else "Schiff"
	if dropship and shown.begins_with("Dropship") and not shown.contains("Pallasch"): shown += " · Pallasch"  # A7: Rolle mit Nummer, dann Typ (wie frontier_ship_visuals)
	return shown

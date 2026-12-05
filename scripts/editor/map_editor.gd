extends Node2D

const HEX_GRID_SCRIPT = preload("res://scripts/terrain/hex_grid.gd")
const BUILDING_AUTHORING = preload("res://scripts/editor/building_layout_authoring.gd")
const WALL_GATE_AUTHORING = preload("res://scripts/editor/wall_gate_authoring.gd")
const OBJECT_PROPS = preload("res://scripts/editor/editor_object_properties.gd")
const EXTERN_UNDO = preload("res://scripts/editor/editor_extern_undo.gd")
var _regional_authoring_status: Dictionary = {}
var _regional_authoring_status_key: Array = []
var _building_move_id := ""
## ED5: ausdruecklich gewaehltes Gebaeude (Liste, Gebaeudeaktion) und die Auswahlzelle, fuer die es gilt. Nicht gespeichert.
var _selected_building_id := ""
var _selected_building_grid := Vector2i(-1, -1)
## ED5 Nacharbeit: Flaechen- oder Umschalt-Auswahl aktiv -> Feldauswahl, auch wenn das letzte Feld einem Gebaeude gehoert.
var _field_selection_active := false
var _building_list_signature := ""
var _building_list_rebuilds := 0
## Editor S4: derselbe Verschiebe-Modus traegt auch ein Einfeld-Objekt ("obj:x,y" = Quellfeld). So brechen Esc,
## Werkzeug-/Vorlagenwechsel und Undo das Objekt-Verschieben ueber dieselben Stellen ab wie bei Gebaeuden.
const OBJECT_MOVE_PREFIX := "obj:"
var _building_feedback_text := "Gebäude: Vorlage in der Palette wählen oder ein Gebäude auswählen."

const TACTICAL_UI_THEME_SCRIPT: GDScript = preload("res://scripts/ui/tactical_ui_theme.gd")
const UI_LOCK_SCRIPT: GDScript = preload("res://scripts/ui/ui_lock.gd")
const EDITOR_TOOL_ICONS_SCRIPT: GDScript = preload("res://scripts/ui/editor_tool_icons.gd")

const TERRAIN_MAP_DATA_SCRIPT: GDScript = preload("res://scripts/terrain/terrain_map_data.gd")
const TERRAIN_REGISTRY_SCRIPT: GDScript = preload("res://scripts/terrain/terrain_registry.gd")
const TERRAIN_TILE_DATA_SCRIPT: GDScript = preload("res://scripts/terrain/terrain_tile_data.gd")
const TERRAIN_TILE_CATALOG_SCRIPT: GDScript = preload("res://scripts/terrain/terrain_tile_catalog.gd")
const TERRAIN_MAP_RENDERER_SCRIPT: GDScript = preload("res://scripts/terrain/terrain_map_renderer.gd")
const TERRAIN_MARKER_CATALOG_SCRIPT: GDScript = preload("res://scripts/terrain/terrain_marker_catalog.gd")
const TERRAIN_TEXTURE_CATALOG_SCRIPT: GDScript = preload("res://scripts/terrain/terrain_texture_catalog.gd")
const MISSION_SCENARIO_DATA_SCRIPT: GDScript = preload("res://scripts/mission/mission_scenario_data.gd")
const MISSION_INTERACTION_POINT_BINDING_SCRIPT: GDScript = preload("res://scripts/mission/mission_interaction_point_binding.gd")
const ENEMY_TEAM_TACTICS_PROFILE_SCRIPT: GDScript = preload("res://scripts/tactical/enemy_team_tactics_profile.gd")
const MAP_EDITOR_PRIMARY_VIEW_ADAPTER_SCRIPT: GDScript = preload("res://scripts/editor/map_editor_primary_view_adapter.gd")
const MAP_EDITOR_HEIGHT_TOOL_SCRIPT: GDScript = preload("res://scripts/editor/map_editor_height_tool.gd")
const MAP_EDITOR_PATROL_TOOL_SCRIPT: GDScript = preload("res://scripts/editor/map_editor_patrol_tool.gd")
const MAP_EDITOR_PATROL_PREVIEW_SCRIPT: GDScript = preload("res://scripts/editor/map_editor_patrol_preview.gd")
const MAP_EDITOR_TILE_PROPERTY_OVERLAY_SCRIPT: GDScript = preload("res://scripts/editor/map_editor_tile_property_overlay.gd")
const MAP_EDITOR_ADJACENCY_DEBUG_OVERLAY_SCRIPT: GDScript = preload("res://scripts/editor/map_editor_adjacency_debug_overlay.gd")
const TERRAIN_TRUTH_AUDIT_SCRIPT: GDScript = preload("res://scripts/terrain/terrain_truth_audit.gd")
const MAP_EDITOR_MARKER_TOOL_SCRIPT: GDScript = preload("res://scripts/editor/map_editor_marker_tool.gd")
const MAP_EDITOR_MISSION_SCENARIO_PANEL_SCRIPT: GDScript = preload("res://scripts/editor/map_editor_mission_scenario_panel.gd")
const MAP_EDITOR_OBJECT_PANEL_SCRIPT: GDScript = preload("res://scripts/editor/map_editor_object_panel.gd")
const BAUTEIL_NAMEN_SCRIPT: GDScript = preload("res://scripts/editor/editor_bauteil_namen.gd")
const MULTIPLAYER_MAP_MANIFEST_SCRIPT: GDScript = preload("res://scripts/multiplayer/multiplayer_map_manifest.gd")
const HOVER_SCROLL_BEHAVIOR_SCRIPT: GDScript = preload("res://scripts/ui/hover_scroll_behavior.gd")
const MAIN_MENU_SCENE_PATH: String = "res://scenes/ui/main_menu.tscn"
const PRODUCTIVE_MAPS := preload("res://scripts/mission/productive_ground_maps.gd")
const DEFAULT_NEW_MAP_PATH: String = "res://maps/new_map.json"
const DEFAULT_NEW_MAP_NAME: String = "new_map"
const DEFAULT_FALLBACK_GRID_SIZE: Vector2i = Vector2i(64, 64)
const DEFAULT_NEW_MAP_GRID_SIZE: Vector2i = Vector2i(32, 32)
const DEFAULT_GRID_ORIGIN: Vector2 = Vector2(0.0, 0.0)
const DEFAULT_HALF_TILE_WIDTH: float = 64.0
const DEFAULT_HALF_TILE_HEIGHT: float = 32.0
const MIN_NEW_MAP_GRID_DIMENSION: int = 1
const MAX_NEW_MAP_GRID_DIMENSION: int = 512
const MIN_MISSION_SLOT_COUNT: int = 1
const MAX_MISSION_SLOT_COUNT: int = 50
const EDITABLE_MARKER_IDS: PackedStringArray = [
	"spawn_alpha",
	"spawn_bravo",
	"objective_point",
]
const KENNEY_DIAMOND_CENTER := Vector2(256.0, 315.0)
const MIN_CAMERA_ZOOM: float = 0.1
const MAX_CAMERA_ZOOM: float = 3.0
const CAMERA_ZOOM_STEP: float = 0.05
const CAMERA_PAN_SPEED: float = 800.0
const PATROL_OVERLAY_NAME: String = "PatrolOverlay"
const TILE_PROPERTY_OVERLAY_NAME: String = "TilePropertyOverlay"
const ADJACENCY_DEBUG_OVERLAY_NAME: String = "AdjacencyDebugOverlay"
const PATROL_SPAWN_IDS: PackedStringArray = ["enemy_delta", "enemy_echo", "enemy_alpha", "enemy_bravo"]
const PATROL_PICK_RADIUS: float = 28.0
const PATROL_SEGMENT_PICK_RADIUS: float = 18.0
const MARKER_OVERLAY_NAME: String = "MarkerOverlay"
const MARKER_PICK_RADIUS: float = 26.0
const MARKER_DRAG_THRESHOLD: float = 4.0
const PRIMARY_VIEW_LEGACY_VISIBILITY_NODES: PackedStringArray = [
	"TileContainer",
	"Terrain",
	"CliffContainer",
	"WallContainer",
	"ObjectContainer",
	"GridOverlay",
	TILE_PROPERTY_OVERLAY_NAME,
	ADJACENCY_DEBUG_OVERLAY_NAME,
	"SelectionOutline",
	PATROL_OVERLAY_NAME,
	MARKER_OVERLAY_NAME,
]
const PRIMARY_VIEW_LEGACY_CLEAR_NODES: PackedStringArray = [
	"Terrain",
	"CliffContainer",
	"WallContainer",
	"ObjectContainer",
	"GridOverlay",
	TILE_PROPERTY_OVERLAY_NAME,
	ADJACENCY_DEBUG_OVERLAY_NAME,
	"SelectionOutline",
	PATROL_OVERLAY_NAME,
	MARKER_OVERLAY_NAME,
]
const DEFAULT_SCENARIO_PATH: String = "res://data/mission_scenarios/new_mission_scenario.json"
const DEFAULT_SCENARIO_DIR: String = "res://data/mission_scenarios"
const LIVE_TEST_SCENE_PATH: String = "res://scenes/tests/mission_reactivity_test.tscn"
const LIVE_TEST_SCENARIO_SCRATCH_PATH: String = "user://mission_editor_live_test_scenario.json"
const SCENARIO_POSITION_META: String = "__position__"
const HEIGHT_TOOL_MODE_RAISE: String = "raise"
const HEIGHT_TOOL_MODE_LOWER: String = "lower"
const HEIGHT_TOOL_MODE_SET_0: String = "set_0"
const HEIGHT_TOOL_MODE_SET_1: String = "set_1"
const HEIGHT_TOOL_MODE_SET_2: String = "set_2"
const AUTO_CLIFF_EDGE_OFFSETS: Array = [
	Vector2i(-1, 0),
	Vector2i(1, 0),
	Vector2i(0, -1),
	Vector2i(0, 1),
]
const AUTO_CLIFF_CORNER_ENTRIES: Array = [
	[Vector2i(-1, 0), Vector2i(0, -1), Vector2i(-1, -1), "cliff_corner_sw"],
	[Vector2i(1, 0), Vector2i(0, -1), Vector2i(1, -1), "cliff_corner_se"],
	[Vector2i(-1, 0), Vector2i(0, 1), Vector2i(-1, 1), "cliff_corner_nw"],
	[Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), "cliff_corner_ne"],
]
const AUTHORING_TOOL_SELECT: String = "select"
const AUTHORING_TOOL_BRUSH: String = "terrain_brush"
const AUTHORING_TOOL_ERASER: String = "eraser"
const AUTHORING_TOOL_HEIGHT: String = "height"
const AUTHORING_TOOL_MARKER: String = "marker"
const AUTHORING_TOOL_PATROL: String = "patrol"
const AUTHORING_TOOL_NETWORK_DRAG: String = "network_drag"
const AUTHORING_TOOL_ROTATE: String = "rotate"
const AUTHORING_TOOL_NONE: String = "none"
const TOOL_BAR_BUTTON_HEIGHT: float = 40.0
const TOOL_BAR_DEFINITIONS: Array = [
	{"id": "setzen", "label": "Setzen", "icon": "setzen", "key": "1", "tip": "Bauteil aus dem Fenster Bauteile auf die Karte malen."},
	{"id": "auswaehlen", "label": "Auswählen", "icon": "auswaehlen", "key": "2", "tip": "Felder, Objekte und Marker wählen und verschieben."},
	{"id": "drehen", "label": "Drehen", "icon": "drehen", "key": "3", "tip": "Klick dreht ein Objekt um 90 Grad, Umschalt-Klick zurück."},
	{"id": "loeschen", "label": "Löschen", "icon": "loeschen", "key": "4", "tip": "Objekte, Marker und Wegpunkte entfernen. Boden und Höhe bleiben."},
	{"id": "boden", "label": "Boden", "icon": "boden", "key": "5", "tip": "Oberfläche (Erde, Straße, Sand, Fels, Wasser) auf Felder malen."},
	{"id": "hoehe", "label": "Höhe", "icon": "hoehe", "key": "6", "tip": "Gelände anheben, absenken oder auf eine Höhe setzen."},
]
const NETWORK_KIND_OPTIONS: Array = [
	["", "Aus"],
	["road", "Straße"],
	["pipe", "Rohr"],
	["wall", "Mauer"],
	["wall_gate", "Mauer mit Tor"],
	["cliff", "Klippe"],
]
const SURFACE_OPTIONS: Array = [
	["ground", "Erde"],
	["road", "Straße"],
	["sand", "Sand"],
	["rock", "Fels"],
	["water", "Wasser"],
]
const TOOL_BUTTON_SIZE: Vector2 = Vector2(34.0, 30.0)
const MAX_UNDO_STACK_SIZE: int = 32
const PALETTE_PREVIEW_ICON_SIZE: Vector2i = Vector2i(96, 96)
const PALETTE_PANEL_MIN_WIDTH: float = 340.0
const PALETTE_SELECTED_PREVIEW_SIZE: Vector2 = Vector2(64.0, 64.0)
const PALETTE_GROUP_BUTTON_HEIGHT: float = 30.0
const PALETTE_ASSET_COLUMNS: int = 0
const PALETTE_ASSET_LIST_MIN_HEIGHT: float = 0.0
const PALETTE_ASSET_COLUMN_WIDTH: int = 104
const PALETTE_RECENT_MAX_COUNT: int = 8
## Weiche (F1): true = eigene Blender-Bilder vor den Katalogbildern; false = nur dort, wo der Katalog kein Bild hat.
const PALETTE_RENDERED_PREVIEW_FIRST: bool = false
const PALETTE_RENDERED_PREVIEW_DIR: String = "res://Assets/curated/editor_vorschau_20261128/"
const PALETTE_SCALE_PRESETS: Array = [0.5, 1.0, 1.6, 2.0]
const PALETTE_AUTHORING_PREFERENCES_PATH: String = "user://map_editor_builder_preferences.json"
const PALETTE_AUTHORING_PREFERENCES_SCHEMA: String = "sternenbuergerchen.map_editor.palette_preferences.v1"
const RUNTIME_BUILDER_RAIL_NAME: String = "RuntimeBuilderToolRail"
const RUNTIME_BUILDER_RAIL_WIDTH: float = 58.0
const RUNTIME_BUILDER_RAIL_GAP: float = 6.0
const RUNTIME_BUILDER_BUTTON_SIZE: Vector2 = Vector2(44.0, 34.0)
const RUNTIME_BUILDER_ENTRY_SCENE_PATH: String = "res://scenes/editor/map_builder_workbench.tscn"
const RUNTIME_MAP_EDITOR_SCENE_PATH: String = "res://scenes/editor/map_editor.tscn"
const BUILDER_QUICK_TERRAIN_TYPE_ID: String = "ground_flat"
const BUILDER_QUICK_ROAD_TYPE_ID: String = "spacekit_terrain_road_straight"
const BUILDER_QUICK_ASSET_TYPE_ID: String = "frontier_habitat_exterior"
const BUILDER_QUICK_FACTORY_TYPE_ID: String = "frontier_hall_exterior"
const BUILDER_QUICK_SPACE_FLOOR_TYPE_ID: String = "modular_floor"
const BUILDER_QUICK_STATION_DOOR_WALL_TYPE_ID: String = "station_wall_door"
const BUILDER_QUICK_STATION_DOOR_CLOSED_TYPE_ID: String = "station_set_door_single_closed"
const BUILDER_QUICK_STATION_DOOR_HALF_TYPE_ID: String = "station_set_door_single_half"
const BUILDER_QUICK_STATION_DOOR_OPEN_TYPE_ID: String = "station_set_door_single"
const NETWORK_KIND_ROAD: String = "road"
const NETWORK_KIND_RAIL: String = "rail"
const NETWORK_KIND_PIPE: String = "pipe"
const NETWORK_KIND_WALL: String = "wall"
const NETWORK_KIND_WALL_GATE: String = "wall_gate"
const NETWORK_KIND_CLIFF: String = "cliff"
const NETWORK_DIR_N: int = 1
const NETWORK_DIR_E: int = 2
const NETWORK_DIR_S: int = 4
const NETWORK_DIR_W: int = 8
const OBJECT_SCALE_DEFAULT: float = 1.0
const OBJECT_SCALE_MIN: float = 0.25
const OBJECT_SCALE_MAX: float = 2.5
const OBJECT_SCALE_STEP: float = 0.05
## Editor S3 (01.12.2026): Objekte und Gebaeude in 15-Grad-Schritten drehen; Umschalt bzw. die 90-Knoepfe drehen grob.
const ROTATION_FINE_STEP_DEGREES: float = 15.0
const ROTATION_COARSE_STEP_DEGREES: float = 90.0
const RIGHT_CONTEXT_DRAG_THRESHOLD_PX: float = 6.0
const CONTEXT_MENU_ROTATE_LEFT_ID: int = 101
const CONTEXT_MENU_ROTATE_RIGHT_ID: int = 102
const CONTEXT_MENU_ERASE_OBJECT_ID: int = 103
const CONTEXT_MENU_MOVE_BUILDING_ID: int = 104
const INSPECTOR_SECTION_MAP_SETTINGS: String = "map_settings"
const INSPECTOR_SECTION_MARKERS: String = "markers"
const INSPECTOR_SECTION_MISSION_SCENARIO: String = "mission_scenario"
const INSPECTOR_SECTION_CHECK: String = "check"
## Fenster der Leiste -> Abschnitt im PropertyPanel (Bauteile hat ein eigenes Panel).
const RAIL_WINDOW_SECTIONS: Dictionary = {
	"karte": INSPECTOR_SECTION_MAP_SETTINGS,
	"marker": INSPECTOR_SECTION_MARKERS,
	"auftrag": INSPECTOR_SECTION_MISSION_SCENARIO,
	"pruefen": INSPECTOR_SECTION_CHECK,
}
const RAIL_WINDOW_TITLES: Dictionary = {
	"bauteile": "Bauteile",
	"karte": "Karte",
	"marker": "Marker",
	"auftrag": "Auftrag",
	"pruefen": "Prüfen",
}
const EDITOR_LAYOUT_SCRIPT: GDScript = preload("res://scripts/editor/map_editor_layout.gd")
const PANEL_CONTENT_MARGINS: Dictionary = {
	"TopBar": 3.0,
	"ToolBar": 3.0,
	"EditorRail": 4.0,
	"StatusBar": 2.0,
	"PalettePanel": 4.0,
	"PropertyPanel": 4.0,
	"ObjectPanel": 4.0,
}
const EDITOR_UI_REFRESH_SELECTION: int = 1 << 0
const EDITOR_UI_REFRESH_PROPERTIES: int = 1 << 1
const EDITOR_UI_REFRESH_TOOL_STATE: int = 1 << 2
const EDITOR_UI_REFRESH_HOVER: int = 1 << 3
const EDITOR_UI_REFRESH_SCENARIO: int = 1 << 4
const EDITOR_UI_REFRESH_PATROL_PREVIEW: int = 1 << 5
const OBJECT_PANEL_VBOX: String = "UI/ObjectPanel/Scroll/VBox"
const OBJECT_DETAILS_BOX: String = "UI/ObjectPanel/Scroll/VBox/DetailsBox"
const FIXED_AUTHORED_LAYOUT_ID: String ="gm01_frontier_outpost_v1"
const FIXED_AUTHORED_SOLID_TYPE: String = "frontier_scene_solid"
const FIXED_AUTHORED_LAYOUT_NOTICE: String = "Festes Außenpostenlayout: Gelände, Objekte, Marker und Patrouillen sind geschützt. Ansicht und Speichern bleiben möglich."
const SHOP_HEIGHT_LOCKED_NOTICE: String = "Höhe im Laden nicht änderbar (Höhe, Rampe, Klippe). Laden zuerst versetzen."
const SHOP_DOOR_NOTICE: String = "Türfeld eines Ladens bleibt frei: hier keine Objekte und kein unbegehbarer Boden."
const BUILDING_SELECTED_TILE_NOTICE: String = "Gebäude gewählt: Kachelwerte gelten nur für einzelne Felder. Erst ein Feld wählen."

@export var map_file_path: String = ""

## E2-Verdrahtung: Karte und Szenario werden bei jedem Ersetzen an editor_object_properties.gd gebunden.
var _terrain_map_data = null:
	set(value):
		_terrain_map_data = value
		_bind_object_properties()
var _terrain_registry = null
var _tile_catalog = null
var _terrain_renderer = null
var _tile_sprites_by_grid: Dictionary = {}
var _cliff_sprites_by_grid: Dictionary = {}
var _wall_sprites_by_grid: Dictionary = {}
var _object_sprites_by_grid: Dictionary = {}
var _selected_grid_position: Vector2i = Vector2i(-1, -1)
var _last_selected_surface_type: String = TERRAIN_TILE_DATA_SCRIPT.DEFAULT_SURFACE_TYPE
var _last_selected_edge_type: String = TERRAIN_TILE_DATA_SCRIPT.EDGE_CLIFF
var _selected_grids: Array = []
var _selection_tool_enabled: bool = false
var _eraser_tool_enabled: bool = false
var _brush_tool_enabled: bool = false
var _rotate_tool_enabled: bool = false
var _surface_paint_enabled: bool = false
var _type_before_surface_paint: String = ""
var _paint_surface_type: String = "ground"
var _selected_type_id: String = ""
var _is_panning: bool = false
var _is_rotating_3d_camera: bool = false
var _is_painting: bool = false
var _last_painted_grid: Vector2i = Vector2i(-1, -1)
var _hover_preview: Sprite2D = null
var _hover_grid_position: Vector2i = Vector2i(-1, -1)
var _dirty: bool = false
var _is_refreshing_property_controls: bool = false
var _is_refreshing_map_settings_controls: bool = false
var _last_undo_state: Dictionary = {}
var _undo_stack: Array[Dictionary] = []
var _redo_stack: Array[Dictionary] = []
var _height_preview: Node3D
var _height_preview_world := Vector2.ZERO
var _height_preview_has_world := false
var _height_stroke_visited: Dictionary = {}
var _ramp_brush_shape_chosen: bool = false
var _ramp_brush_enabled: bool = false
var _ramp_brush_direction: int = 0
var _active_undo_transaction: Dictionary = {}
const ATOMIC_VERSION_WRITER = preload("res://scripts/core/atomic_file_writer.gd")
var _map_version: String = "missing"
var _scenario_version: String = "missing"
var _current_map_path: String = DEFAULT_NEW_MAP_PATH
var _pending_dialog_action: String = ""
var _pending_scenario_load: Dictionary = {}
var _height_tool_enabled: bool = false
var _height_tool_mode: String = HEIGHT_TOOL_MODE_RAISE
var _height_tool_edge_type: String = TERRAIN_TILE_DATA_SCRIPT.EDGE_SLOPE
var _patrol_tool_enabled: bool = false
var _patrol_spawn_id: String = "enemy_delta"
var _dragged_patrol_waypoint_index: int = -1
var _network_drag_tool_enabled: bool = false
var _network_tool_kind: String = NETWORK_KIND_ROAD
var _is_network_dragging: bool = false
var _network_drag_start_grid: Vector2i = Vector2i(-1, -1)
var _network_drag_current_grid: Vector2i = Vector2i(-1, -1)
var _network_drag_preview_path: Array[Vector2i] = []
var _last_network_apply_snapshot: Dictionary = {}
var _marker_tool_enabled: bool = false
var _selected_marker_id: String = ""
var _dragged_marker_id: String = ""
var _dragged_marker_press_screen_position: Vector2 = Vector2.ZERO
var _is_dragging_marker: bool = false
var _has_dragged_marker: bool = false
var _is_refreshing_marker_controls: bool = false
var _marker_feedback_text: String = ""
var _mission_scenario = null:
	set(value):
		_mission_scenario = value
		_bind_object_properties()
var _current_scenario_path: String = ""
var _scenario_dirty: bool = false
var _is_refreshing_scenario_controls: bool = false
var _scenario_feedback_text: String = ""
var _mission_scenario_panel_controller = null
var _terrain_3d_view = null
var _3d_refresh_queued: bool = false
var _editor_ui_refresh_pending_flags: int = 0
var _editor_ui_refresh_queued: bool = false
var _editor_ui_refresh_request_count: int = 0
var _editor_ui_refresh_flush_count: int = 0
var _editor_ui_refresh_flag_request_counts: Dictionary = {}
var _last_editor_ui_refresh_requested_flags: int = 0
var _last_editor_ui_refresh_flushed_flags: int = 0
var _queued_hover_world_position: Vector2 = Vector2.ZERO
var _queued_hover_has_world_position: bool = false
var _queued_hover_hide: bool = false
var _patrol_preview_path_id: String = ""
var _last_patrol_preview_snapshot: Dictionary = {}
var _queued_patrol_preview_world_position: Vector2 = Vector2.ZERO
var _queued_patrol_preview_has_world_position: bool = false
var _queued_patrol_preview_hide: bool = false
var _tile_property_overlay_enabled: bool = false
var _tile_property_overlay_cells_by_grid: Dictionary = {}
var _tile_property_overlay_rebuild_count: int = 0
var _tile_property_overlay_dirty_refresh_count: int = 0
var _tile_property_overlay_skipped_disabled_count: int = 0
var _tile_property_overlay_last_dirty_grid_count: int = 0
var _adjacency_debug_overlay_enabled: bool = false
var _adjacency_debug_overlay_rebuild_count: int = 0
var _adjacency_debug_overlay_skipped_disabled_count: int = 0
var _adjacency_debug_overlay_drawn_entries_by_grid: Dictionary = {}
var _active_palette_group_id: String = ""
var _palette_preview_textures: Dictionary = {}
var _palette_preview_sources: Dictionary = {}
var _placement_object_scale: float = OBJECT_SCALE_DEFAULT
var _placement_object_rotation_degrees: float = 0.0
var _palette_search_query: String = ""
var _palette_favorite_type_ids: PackedStringArray = PackedStringArray()
var _palette_recent_type_ids: PackedStringArray = PackedStringArray()
var _palette_favorites_filter_enabled: bool = false
var _palette_asset_scale_overrides: Dictionary = {}
var _palette_asset_rotation_overrides: Dictionary = {}
var _palette_preferences_loaded: bool = false
var _palette_preferences_saved: bool = false
var _palette_preferences_last_error: String = ""
var _palette_preferences_load_count: int = 0
var _palette_preferences_save_count: int = 0
var _palette_authoring_preferences_path: String = PALETTE_AUTHORING_PREFERENCES_PATH
var _last_dirty_neighborhood_snapshot: Dictionary = {}
var _right_mouse_pressed: bool = false
var _right_mouse_dragged: bool = false
var _right_mouse_press_screen_position: Vector2 = Vector2.ZERO
var _right_mouse_press_world_position: Vector2 = Vector2.ZERO
var _right_mouse_additive_selection: bool = false
var _right_drag_selection_active: bool = false
var _editor_context_menu: PopupMenu = null
var _runtime_builder_status_text: String = "Runtime Map-Editor bereit."
var _inspector_section_collapsed: Dictionary = {
	INSPECTOR_SECTION_MAP_SETTINGS: false,
	INSPECTOR_SECTION_MARKERS: false,
	INSPECTOR_SECTION_MISSION_SCENARIO: true,
	INSPECTOR_SECTION_CHECK: true,
}
var _editor_rail = null
var _object_panel_controller = null
var _rail_window_title_label: Label = null
var _editor_map_rect: Rect2 = Rect2()
var _status_note: String = ""
var _status_validation_text: String = ""
var _layout_apply_queued: bool = false
var _palette_lock_applied: bool = false
var _last_palette_populate_usec: int = 0
var _main_menu_request_count: int = 0
var _main_menu_change_enabled: bool = true


func _ready() -> void:
	set_process(true)
	set_process_unhandled_input(true)
	_ensure_terrain_registry()
	_load_tile_catalog()
	_terrain_renderer = TERRAIN_MAP_RENDERER_SCRIPT.new(_tile_catalog)
	_ensure_tool_bar()
	_populate_surface_type_options()
	_populate_edge_type_options()
	_populate_brush_size_options()
	_configure_property_height_spinbox()
	_apply_editor_control_panel_style()
	_ensure_editor_save_controls()
	_ensure_map_name_controls()
	_ensure_object_rotation_controls()
	_ensure_object_scale_controls()
	_ensure_palette_workflow_controls()
	_ensure_palette_browser_layout_controls()
	_ensure_palette_quick_filter_controls()
	_ensure_terrain_truth_inspector_controls()
	_ensure_editor_context_menu()
	_load_palette_authoring_preferences()
	_populate_tile_palette()
	_connect_ui_signals()
	_add_tile_property_overlay_controls()
	_add_adjacency_debug_overlay_controls()
	_ensure_marker_editor_controls()
	_add_patrol_tool_controls()
	_ensure_mission_authoring_controls()
	_ensure_authoring_status_controls()
	_ensure_building_controls()
	_ensure_inspector_section_controls()
	HOVER_SCROLL_BEHAVIOR_SCRIPT.call("install", self)
	_apply_contextual_help_ids()
	_ensure_patrol_overlay()
	_ensure_tile_property_overlay()
	_ensure_adjacency_debug_overlay()
	_ensure_marker_overlay()
	_ensure_3d_primary_view()
	_ensure_object_panel_controller().call("ensure_controls")
	_ensure_editor_rail()
	if map_file_path.is_empty():
		_create_new_map()
	else:
		_load_map(map_file_path)
	_apply_native_editor_theme()
	_ignore_mouse_on_layout_containers()
	get_viewport().size_changed.connect(_apply_editor_layout)
	_connect_layout_min_size_signals()
	_apply_editor_layout()


func _apply_contextual_help_ids() -> void:
	_apply_help_id(get_node_or_null("UI/PalettePanel"), "editor.tile_palette")
	_apply_help_id(get_node_or_null("UI/%s" % RUNTIME_BUILDER_RAIL_NAME), "map_editor.runtime_builder")
	_apply_help_id(get_node_or_null("UI/PalettePanel/Margin/VBox/TileTypeList"), "editor.tile_palette")
	_apply_help_id(_get_brush_tool_button(), "editor.tile_palette")
	_apply_help_id(_get_brush_size_option_button(), "editor.brush_size")
	_apply_help_id(_get_height_tool_button(), "editor.height_tool")
	_apply_help_id(_get_height_mode_option_button(), "editor.height_tool")
	_apply_help_id(_get_height_spinbox(), "editor.height_tool")
	_apply_help_id(get_node_or_null("UI/ObjectPanel/Scroll/VBox/HeightRow"), "map_editor.height_tool")
	_apply_help_id(_get_height_edge_option_button(), "editor.edge.slope")
	_apply_help_id(_get_edge_type_option_button(), "editor.edge.cliff")
	_apply_help_id(_get_surface_option_button(), "editor.surface")
	_apply_help_id(_get_marker_tool_button(), "editor.object")
	_apply_help_id(_get_add_marker_type_option_button(), "editor.object")
	_apply_help_id(_get_add_marker_button(), "editor.object")
	_apply_help_id(_get_marker_list(), "editor.object")
	_apply_help_id(_get_remove_marker_button(), "editor.object")
	_apply_help_id(get_node_or_null("UI/TopBar/Margin/HBox/LoadButton"), "editor.load")
	_apply_help_id(get_node_or_null("UI/TopBar/Margin/HBox/SaveButton"), "editor.save")
	_apply_help_id(get_node_or_null("UI/TopBar"), "map_editor.save_load")
	_apply_help_id(get_node_or_null("UI/SaveAsDialog"), "editor.save_as")
	_apply_help_id(_get_scenario_button("ScenarioLoadButton"), "editor.load")
	_apply_help_id(_get_scenario_button("ScenarioSaveButton"), "editor.save")
	_apply_help_id(_get_scenario_button("ScenarioSaveAsButton"), "editor.save_as")
	_apply_help_id(_get_scenario_button("ScenarioLiveTestButton"), "editor.playtest")
	_apply_help_id(_get_scenario_option_button("ScenarioEnemyTacticProfileOption"), "map_editor.tactical_profile")
	_apply_help_id(_get_scenario_option_button("ScenarioEnemyHeavyRoleOption"), "map_editor.tactical_profile")
	_apply_help_id(_get_scenario_option_button("ScenarioEnemyATWeaponOption"), "map_editor.tactical_profile")
	_apply_help_id(_get_scenario_option_button("ScenarioAirAssetRiskOption"), "map_editor.tactical_profile")
	_apply_help_id(_get_scenario_option_button("ScenarioLZThreatZoneOption"), "map_editor.tactical_profile")
	_apply_help_id(_get_scenario_option_button("ScenarioCommIntensityOption"), "map_editor.tactical_profile")


func _apply_help_id(node: Node, help_id: String) -> void:
	if node == null:
		return
	var normalized_id: String = help_id.strip_edges()
	if normalized_id.is_empty():
		return
	node.set_meta("help_id", normalized_id)


func _process(delta: float) -> void:
	# This callback only polls camera input. Respect modal input suspension
	# without pausing editor jobs, deferred redraws, or the simulation.
	if not is_processing_unhandled_input():
		return
	if _text_input_has_focus():
		return # Tippen im Suchfeld oder in einer Zahlenbox darf die Kamera nicht bewegen.
	var primary_3d_view = _get_primary_3d_view()
	if primary_3d_view != null:
		var view_direction := Vector2.ZERO
		if Input.is_key_pressed(KEY_W):
			view_direction.y -= 1.0
		if Input.is_key_pressed(KEY_S):
			view_direction.y += 1.0
		if Input.is_key_pressed(KEY_A):
			view_direction.x -= 1.0
		if Input.is_key_pressed(KEY_D):
			view_direction.x += 1.0
		if view_direction != Vector2.ZERO:
			primary_3d_view.call("pan_camera", view_direction.normalized(), delta)
		if Input.is_key_pressed(KEY_Q):
			primary_3d_view.call("rotate_camera", -80.0 * delta)
		if Input.is_key_pressed(KEY_E):
			primary_3d_view.call("rotate_camera", 80.0 * delta)
		return

	var camera := _get_camera()
	if camera == null:
		return
	var direction := Vector2.ZERO
	if Input.is_key_pressed(KEY_W):
		direction.y -= 1.0
	if Input.is_key_pressed(KEY_S):
		direction.y += 1.0
	if Input.is_key_pressed(KEY_A):
		direction.x -= 1.0
	if Input.is_key_pressed(KEY_D):
		direction.x += 1.0
	if direction != Vector2.ZERO:
		camera.position += direction.normalized() * CAMERA_PAN_SPEED * delta / camera.zoom.x


func cancel_modal_input() -> void:
	# Preserve Undo for edits already applied during a stroke; do not apply
	# another brush sample, finish a network path, or change map selection.
	if _is_painting:
		commit_undo_transaction()
	_is_painting = false
	_last_painted_grid = Vector2i(-1, -1)
	_height_stroke_visited.clear()
	_is_panning = false
	_is_rotating_3d_camera = false
	_right_mouse_pressed = false
	_right_mouse_dragged = false
	_right_drag_selection_active = false
	_right_mouse_additive_selection = false
	_dragged_patrol_waypoint_index = -1
	_is_dragging_marker = false
	_has_dragged_marker = false
	_dragged_marker_id = ""
	_dragged_marker_press_screen_position = Vector2.ZERO
	_clear_network_drag_preview()
	_queue_hover_preview_hide()
	_queue_patrol_route_preview_hide()
	_hide_explicit_height_preview()


## Esc in drei Stufen: (a) laufenden Vorgang abbrechen, (b) Textfeld verlassen, (c) Auswahl und Bauteil leeren.
## Liefert true, wenn Esc verbraucht ist; sonst geht es ans Spielmenue.
func _handle_escape_stages() -> bool:
	var operation_running: bool = not _building_move_id.is_empty() or _is_network_dragging or _is_dragging_marker or _is_painting or _dragged_patrol_waypoint_index >= 0
	if operation_running:
		if not _building_move_id.is_empty():
			_building_move_id = ""
			_building_feedback("Verschieben abgebrochen.")
		cancel_modal_input()
		return true
	var focus_owner: Control = get_viewport().gui_get_focus_owner() if get_viewport() != null else null
	if focus_owner is LineEdit or focus_owner is TextEdit:
		focus_owner.release_focus()
		return true
	var has_selection: bool = _selected_grid_position != Vector2i(-1, -1) or not _selected_grids.is_empty() or not _selected_marker_id.is_empty()
	var has_type: bool = _brush_tool_enabled and not _selected_type_id.is_empty()
	if not has_selection and not has_type:
		return false
	_clear_marker_selection()
	_set_selected_grid_position(Vector2i(-1, -1))
	_queue_editor_ui_refresh(EDITOR_UI_REFRESH_SELECTION | EDITOR_UI_REFRESH_PROPERTIES)
	if has_type:
		_on_tile_type_deselected()
	return true


func _text_input_has_focus() -> bool:
	var viewport := get_viewport()
	var focus_owner: Control = viewport.gui_get_focus_owner() if viewport != null else null
	return focus_owner is LineEdit or focus_owner is TextEdit


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var key_event := event as InputEventKey
		if key_event.pressed and not key_event.echo and key_event.ctrl_pressed and not key_event.alt_pressed and not _text_input_has_focus():
			# Logische Taste zuerst (QWERTZ: die Taste mit dem Z ist physisch Y); ohne logische Taste die physische.
			var history_key: Key = key_event.keycode if key_event.keycode != KEY_NONE else key_event.physical_keycode
			if history_key == KEY_Z and not key_event.shift_pressed:
				_undo_last_change()
				get_viewport().set_input_as_handled()
				return
			if history_key == KEY_Y or (history_key == KEY_Z and key_event.shift_pressed):
				_redo_last_change()
				get_viewport().set_input_as_handled()
				return
		if key_event.pressed and not key_event.echo and not key_event.ctrl_pressed and not key_event.alt_pressed and not key_event.shift_pressed and not key_event.meta_pressed:
			# Werkzeugtasten 1 bis 6 (ein Textfeld mit Fokus verbraucht die Taste vorher selbst).
			var tool_key: Key = key_event.keycode if key_event.keycode != KEY_NONE else key_event.physical_keycode
			var tool_index: int = int(tool_key) - int(KEY_1)
			if tool_index >= 0 and tool_index < TOOL_BAR_DEFINITIONS.size() and not _text_input_has_focus():
				activate_tool_bar_tool(String(Dictionary(TOOL_BAR_DEFINITIONS[tool_index])["id"]))
				get_viewport().set_input_as_handled()
				return
		if key_event.pressed and not key_event.echo and (key_event.keycode == KEY_ESCAPE or (key_event.keycode == KEY_NONE and key_event.physical_keycode == KEY_ESCAPE)):
			if _handle_escape_stages():
				get_viewport().set_input_as_handled()
			return
		if key_event.pressed and not key_event.echo and key_event.physical_keycode == KEY_DELETE:
			if not _building_id_at_selected().is_empty():
				request_building_operation("remove", {"building_id":_building_id_at_selected()})
				return
			if _delete_selected_marker():
				return
			# ED5: Entf entfernt sonst das Objekt des gewaehlten Feldes (wie Loeschen im Kontextmenue).
			if _get_selected_tile() != null and _selected_tile_has_erasable_object():
				_erase_selected_tile_object()
				return

	if event is InputEventMouseButton:
		var mouse_button_event := event as InputEventMouseButton
		if mouse_button_event.button_index == MOUSE_BUTTON_WHEEL_UP and mouse_button_event.pressed and not _is_pointer_over_control():
			_adjust_camera_zoom(CAMERA_ZOOM_STEP)
			return
		if mouse_button_event.button_index == MOUSE_BUTTON_WHEEL_DOWN and mouse_button_event.pressed and not _is_pointer_over_control():
			_adjust_camera_zoom(-CAMERA_ZOOM_STEP)
			return
		if mouse_button_event.button_index == MOUSE_BUTTON_MIDDLE:
			_is_panning = mouse_button_event.pressed and not _is_pointer_over_control()
			return
		if mouse_button_event.button_index == MOUSE_BUTTON_RIGHT:
			if mouse_button_event.pressed:
				_handle_right_mouse_press(mouse_button_event)
			else:
				_handle_right_mouse_release(mouse_button_event)
			return
		if mouse_button_event.button_index == MOUSE_BUTTON_LEFT:
			var world_position: Vector2 = _screen_to_editor_world_position(mouse_button_event.position)
			if (_marker_tool_enabled or _selection_tool_enabled) and not _is_pointer_over_control():
				if mouse_button_event.pressed:
					if _marker_tool_enabled and _handle_marker_left_press(mouse_button_event):
						return
					if _selection_tool_enabled and _handle_marker_select_press(mouse_button_event):
						return
				elif _finish_marker_drag():
					return
			if _patrol_tool_enabled and not _is_pointer_over_control():
				if mouse_button_event.pressed:
					_handle_patrol_left_click(world_position, mouse_button_event.ctrl_pressed)
				else:
					_dragged_patrol_waypoint_index = -1
				return
			if _selection_tool_enabled and mouse_button_event.pressed and not _is_pointer_over_control() and _building_move_id.is_empty():
				# Auswaehlen: ein Wegpunkt der gewaehlten Patrouille unter der Maus wird gezogen.
				var waypoint_index: int = _find_patrol_waypoint_index_at(world_position)
				if waypoint_index >= 0 and not _is_fixed_authored_layout():
					_dragged_patrol_waypoint_index = waypoint_index
					return
			if not mouse_button_event.pressed:
				_dragged_patrol_waypoint_index = -1
				if _is_network_dragging:
					_finish_network_drag_at_world_position(world_position)
					return
				if _is_painting:
					commit_undo_transaction()
				_is_painting = false
				_height_stroke_visited.clear()
				_hide_explicit_height_preview()
				_last_painted_grid = Vector2i(-1, -1)
				return
			if _is_pointer_over_control():
				return
			if not _building_move_id.is_empty():
				if _building_move_id.begins_with(OBJECT_MOVE_PREFIX):
					if _move_object_to_grid(BUILDING_AUTHORING.grid_at(_building_move_id.trim_prefix(OBJECT_MOVE_PREFIX)),_terrain_registry.world_to_grid(world_position)): _building_move_id=""
					return
				var moved:=request_building_operation("move",{"building_id":_building_move_id,"grid":_terrain_registry.world_to_grid(world_position)})
				if bool(moved.get("ok",false)): _building_move_id=""
				return
			if _network_drag_tool_enabled:
				_begin_network_drag_at_world_position(world_position)
				return
			if _height_tool_enabled:
				begin_undo_transaction("height_stroke")
				_is_painting = true
				_last_painted_grid = Vector2i(-1, -1)
				_apply_height_tool_at_world_position(world_position)
				return
			if _rotate_tool_enabled:
				_rotate_at_world_position(world_position, mouse_button_event.ctrl_pressed or mouse_button_event.meta_pressed, mouse_button_event.shift_pressed)
				return
			if _eraser_tool_enabled:
				if _erase_marker_or_waypoint_at(world_position):
					return
				begin_undo_transaction("eraser_stroke")
				_is_painting = true
				_last_painted_grid = Vector2i(-1, -1)
				_apply_eraser_at_world_position(world_position)
				return
			var grid_pos = _terrain_registry.world_to_grid(world_position)
			if _selection_tool_enabled:
				_select_grid_with_selection_tool(grid_pos, mouse_button_event.ctrl_pressed)
				return
			if _brush_can_paint():
				begin_undo_transaction("brush_stroke")
				_is_painting = true
				_last_painted_grid = Vector2i(-1, -1)
				_apply_brush_at_world_position(world_position)
				return
			_select_tile_at_world_position(world_position)
			return

	if event is InputEventMouseMotion:
		var mouse_motion := event as InputEventMouseMotion
		if _is_dragging_marker and not _dragged_marker_id.is_empty():
			if not _is_pointer_over_control():
				_update_marker_drag(_screen_to_editor_world_position(mouse_motion.position), mouse_motion.relative)
			return
		if _dragged_patrol_waypoint_index >= 0 and not _is_pointer_over_control():
			_move_patrol_waypoint(_dragged_patrol_waypoint_index, _screen_to_editor_world_position(mouse_motion.position))
			return
		if _right_mouse_pressed:
			if mouse_motion.position.distance_to(_right_mouse_press_screen_position) >= RIGHT_CONTEXT_DRAG_THRESHOLD_PX:
				_right_mouse_dragged = true
			if _selection_tool_enabled and not _is_pointer_over_control():
				if _right_mouse_dragged:
					_right_drag_selection_active = true
					_select_grid_area_from_world(_right_mouse_press_world_position, _screen_to_editor_world_position(mouse_motion.position), _right_mouse_additive_selection)
				return
		if _is_rotating_3d_camera:
			var primary_3d_view = _get_primary_3d_view()
			if primary_3d_view != null:
				primary_3d_view.call("rotate_camera", -mouse_motion.relative.x * 0.28)
			return
		if _is_panning:
			var primary_3d_view = _get_primary_3d_view()
			if primary_3d_view != null:
				primary_3d_view.call("pan_camera_pixels", -mouse_motion.relative)
			else:
				var camera := _get_camera()
				if camera != null:
					camera.position -= mouse_motion.relative * camera.zoom
			return
		var needs_paint_position: bool = _is_painting and (_height_tool_enabled or _eraser_tool_enabled or _brush_can_paint())
		var needs_preview_position: bool = not _is_pointer_over_control() and (_is_network_dragging or _patrol_tool_enabled or _is_brush_enabled() or (_height_tool_enabled and _uses_explicit_hex_terrain()))
		if not needs_paint_position and not needs_preview_position:
			_queue_patrol_route_preview_hide()
			_queue_hover_preview_hide()
			return
		var world_position: Vector2 = _screen_to_editor_world_position(mouse_motion.position)
		if _is_painting and _height_tool_enabled:
			_apply_height_tool_at_world_position(world_position)
			return
		if _is_painting and _eraser_tool_enabled:
			_apply_eraser_at_world_position(world_position)
			return
		if _is_painting and _brush_can_paint():
			_apply_brush_at_world_position(world_position)
			return
		if _is_network_dragging and not _is_pointer_over_control():
			_update_network_drag_preview_at_world_position(world_position)
			return
		if _patrol_tool_enabled and not _is_pointer_over_control():
			_queue_hover_preview_hide()
			_queue_patrol_route_preview_update(world_position)
			return
		if (_is_brush_enabled() or (_height_tool_enabled and _uses_explicit_hex_terrain())) and not _is_pointer_over_control():
			_queue_patrol_route_preview_hide()
			_queue_hover_preview_update(world_position)
			return
		_queue_patrol_route_preview_hide()
		_queue_hover_preview_hide()


func _handle_right_mouse_press(mouse_button_event: InputEventMouseButton) -> void:
	_right_mouse_pressed = false
	_right_mouse_dragged = false
	_right_drag_selection_active = false
	if mouse_button_event == null or _is_pointer_over_control():
		_is_rotating_3d_camera = false
		_is_panning = false
		return
	_right_mouse_pressed = true
	_right_mouse_press_screen_position = mouse_button_event.position
	# Camera gestures need no terrain position; a context click resolves on release.
	if _selection_tool_enabled:
		_right_mouse_press_world_position = _screen_to_editor_world_position(mouse_button_event.position)
	_right_mouse_additive_selection = mouse_button_event.ctrl_pressed
	_is_rotating_3d_camera = not _selection_tool_enabled and _get_primary_3d_view() != null
	_is_panning = not _selection_tool_enabled and _get_primary_3d_view() == null


func _handle_right_mouse_release(mouse_button_event: InputEventMouseButton) -> void:
	var was_pressed: bool = _right_mouse_pressed
	var release_position: Vector2 = mouse_button_event.position if mouse_button_event != null else _right_mouse_press_screen_position
	if was_pressed and release_position.distance_to(_right_mouse_press_screen_position) >= RIGHT_CONTEXT_DRAG_THRESHOLD_PX:
		_right_mouse_dragged = true
	var had_area_selection: bool = _right_drag_selection_active
	_right_mouse_pressed = false
	_right_drag_selection_active = false
	_is_rotating_3d_camera = false
	_is_panning = false
	if not was_pressed or _is_pointer_over_control():
		return
	if had_area_selection:
		_select_grid_area_from_world(_right_mouse_press_world_position, _screen_to_editor_world_position(release_position), _right_mouse_additive_selection)
		return
	if _right_mouse_dragged:
		return
	var release_world_position: Vector2 = _screen_to_editor_world_position(release_position)
	_select_tile_at_world_position(release_world_position)
	_show_editor_context_menu(release_position)


func _show_editor_context_menu(screen_position: Vector2) -> void:
	var menu := _ensure_editor_context_menu()
	if menu == null:
		return
	_refresh_editor_context_menu_actions()
	menu.position = Vector2i(roundi(screen_position.x), roundi(screen_position.y))
	menu.popup()


func _refresh_editor_context_menu_actions() -> void:
	var menu := _ensure_editor_context_menu()
	if menu == null:
		return
	var has_selected_tile: bool = _get_selected_tile() != null
	var has_rotatable_object: bool = _tile_has_rotatable_object(_get_selected_tile())
	var building_selected: bool = not _building_id_at_selected().is_empty()
	has_rotatable_object = has_rotatable_object or building_selected
	var can_erase_object: bool = has_selected_tile and _selected_tile_has_erasable_object()
	_set_context_menu_item_disabled(menu, CONTEXT_MENU_ROTATE_LEFT_ID, not has_rotatable_object)
	_set_context_menu_item_disabled(menu, CONTEXT_MENU_ROTATE_RIGHT_ID, not has_rotatable_object)
	_set_context_menu_item_disabled(menu, CONTEXT_MENU_ERASE_OBJECT_ID, not can_erase_object)
	_set_context_menu_item_disabled(menu, CONTEXT_MENU_MOVE_BUILDING_ID, not (building_selected or _selected_object_is_movable()))


func _set_context_menu_item_disabled(menu: PopupMenu, item_id: int, disabled: bool) -> void:
	if menu == null:
		return
	var item_index: int = menu.get_item_index(item_id)
	if item_index >= 0:
		menu.set_item_disabled(item_index, disabled)


func _on_editor_context_menu_id_pressed(id: int) -> void:
	match id:
		CONTEXT_MENU_MOVE_BUILDING_ID:
			_begin_building_move()
		CONTEXT_MENU_ROTATE_LEFT_ID:
			_rotate_selected_object(-90.0)
		CONTEXT_MENU_ROTATE_RIGHT_ID:
			_rotate_selected_object(90.0)
		CONTEXT_MENU_ERASE_OBJECT_ID:
			_erase_selected_tile_object()


func _selected_tile_has_erasable_object() -> bool:
	if not _building_id_at_selected().is_empty(): return true
	var tile_data = _get_selected_tile()
	if tile_data == null:
		return false
	var object_type_id: String = String(tile_data.object_type_id).strip_edges().to_lower() if tile_data.object_type_id is String else ""
	if not object_type_id.is_empty():
		return true
	var type_id: String = String(tile_data.type_id).strip_edges().to_lower() if tile_data.type_id is String else ""
	if type_id.is_empty() or _tile_catalog == null:
		return false
	if _tile_catalog.has_method("is_object_layer_type") and bool(_tile_catalog.call("is_object_layer_type", type_id)):
		return true
	if _tile_catalog.has_method("is_structure_layer_type") and bool(_tile_catalog.call("is_structure_layer_type", type_id)):
		return true
	return false


func _erase_selected_tile_object() -> bool:
	if not _building_id_at_selected().is_empty():
		return bool(request_building_operation("remove",{"building_id":_building_id_at_selected()}).get("ok",false))
	var tile_data = _get_selected_tile()
	if tile_data == null or not _erase_object_layer_from_tile(tile_data):
		return false
	_refresh_tile_visual(tile_data)
	_queue_editor_ui_refresh(EDITOR_UI_REFRESH_SELECTION | EDITOR_UI_REFRESH_PROPERTIES)
	_mark_dirty(true)
	return true


func _is_fixed_authored_layout() -> bool:
	if _terrain_map_data == null:
		return false
	if _terrain_map_data.has_authoring_metadata("homebase_exploration"): return true
	var presentation: Dictionary=_terrain_map_data.get_place_presentation()
	if not String(presentation.get("migration_id","")).is_empty() and int(Dictionary(presentation.get("building_authoring",{})).get("schema_version",0))!=1:
		return true # Unknown legacy layouts cannot release guessed substrate.
	return _terrain_map_data.has_method("get_authored_visual_layout_id") and String(_terrain_map_data.call("get_authored_visual_layout_id")) == FIXED_AUTHORED_LAYOUT_ID


func _reject_fixed_authored_layout_edit() -> bool:
	# This concrete multi-cell composition has no per-cell placement editor.
	# Refuse edits instead of silently divorcing visible hulls from saved facts.
	if not _is_fixed_authored_layout():
		return false
	if not _is_refreshing_property_controls and not _is_refreshing_marker_controls:
		_set_marker_feedback(FIXED_AUTHORED_LAYOUT_NOTICE)
		_queue_editor_ui_refresh(EDITOR_UI_REFRESH_PROPERTIES)
	return true


func _load_map(path: String, prepared_map = null, prepared_version: String = "") -> void:
	_hide_explicit_height_preview()
	_height_preview_has_world = false
	_building_move_id=""
	_current_map_path = path
	var before_version: String = prepared_version if not prepared_version.is_empty() else ATOMIC_VERSION_WRITER.file_version(path)
	_terrain_map_data = prepared_map if prepared_map != null else TERRAIN_MAP_DATA_SCRIPT.call("load_from_file", path)
	_map_version = before_version if prepared_map != null or before_version == ATOMIC_VERSION_WRITER.file_version(path) else "unreadable"
	var has_load_issue: bool = _terrain_map_data != null and _terrain_map_data.has_method("has_load_issue") and bool(_terrain_map_data.call("has_load_issue"))
	if has_load_issue:
		var load_issue_message: String = String(_terrain_map_data.call("get_load_issue_message"))
		_current_map_path = DEFAULT_NEW_MAP_PATH
		_map_version = "missing"
		_terrain_map_data = TERRAIN_MAP_DATA_SCRIPT.call(
			"create_empty",
			DEFAULT_NEW_MAP_NAME,
			DEFAULT_FALLBACK_GRID_SIZE,
			DEFAULT_GRID_ORIGIN,
			DEFAULT_HALF_TILE_WIDTH,
			DEFAULT_HALF_TILE_HEIGHT,
			3,
			"hex_axial_v1"
		)
		call_deferred("_show_load_issue_dialog", load_issue_message, path)
	elif _terrain_map_data == null or _terrain_map_data.call("get_tiles").is_empty():
		_terrain_map_data = TERRAIN_MAP_DATA_SCRIPT.call(
			"create_empty",
			path.get_file().get_basename() if not path.is_empty() else DEFAULT_NEW_MAP_NAME,
			DEFAULT_FALLBACK_GRID_SIZE,
			DEFAULT_GRID_ORIGIN,
			DEFAULT_HALF_TILE_WIDTH,
			DEFAULT_HALF_TILE_HEIGHT,
			3,
			"hex_axial_v1"
		)

	_normalize_object_layer_tiles()
	_tile_sprites_by_grid.clear()
	_cliff_sprites_by_grid.clear()
	_object_sprites_by_grid.clear()
	_set_selected_grid_position(Vector2i(-1, -1))
	_clear_patrol_route_preview(false)
	_clear_undo_history()
	_mark_dirty(false)
	_rebuild_registry_from_map_data()
	_rebuild_tile_sprites()
	_center_camera_on_map()
	_refresh_selection_visual()
	_refresh_property_panel()
	_refresh_top_bar()
	_refresh_patrol_overlay()
	_rebuild_tile_property_overlay()
	_clear_adjacency_debug_overlay()
	_refresh_marker_overlay()
	_refresh_marker_editor_controls()
	_settle_mission_scenario_after_map_change(true)
	_refresh_mission_authoring_controls()
	# ED5 Nacharbeit: geschlossene Laeden der geladenen Karte gleich nennen (z. B. Kisten auf allen Tuerfeldern).
	var closed_shops := _closed_shops_notice()
	if not closed_shops.is_empty():
		_set_status_note(closed_shops.strip_edges())


## Nacharbeit ED6: nach Laden einer Karte gehoert der Auftrag zu ihr oder er wird geschlossen (frischer Standard-Auftrag ohne
## Pfad, nicht ungespeichert). Bei "Neu" (allow_keep = false) immer frisch. Ein ungespeicherter Auftrag derselben Karte
## wurde vorher per Rueckfrage verworfen und wird aus seiner Datei neu gelesen.
func _settle_mission_scenario_after_map_change(allow_keep: bool) -> void:
	if allow_keep and _mission_scenario != null and String(_mission_scenario.get("map_file_path")).strip_edges() == _current_map_path:
		if not _scenario_dirty:
			return
		if not _current_scenario_path.is_empty():
			var version: String = ATOMIC_VERSION_WRITER.file_version(_current_scenario_path)
			var reloaded = MISSION_SCENARIO_DATA_SCRIPT.call("load_from_file", _current_scenario_path)
			if reloaded != null and PackedStringArray(reloaded.get("_load_issues")).is_empty() and String(reloaded.get("map_file_path")).strip_edges() == _current_map_path:
				_mission_scenario = reloaded
				_scenario_version = version
				_mark_scenario_dirty(false)
				return
	var closed_path: String = _current_scenario_path
	_mission_scenario = _create_default_mission_scenario()
	_current_scenario_path = ""
	_scenario_version = "missing"
	_mark_scenario_dirty(false)
	if not closed_path.is_empty():
		_scenario_feedback_text = "Auftrag %s geschlossen: Er gehört zu einer anderen Karte. Neuer Auftrag für diese Karte." % closed_path.get_file()


## Gewaehltes Gebaeude: ausdruecklich aus der Liste/Gebaeudeaktion (nur solange dieselbe Auswahlzelle gilt und das Gebaeude
## noch existiert), sonst aus dem gewaehlten Feld abgeleitet. Die Kennung ist reine Editor-Auswahl und wird nicht gespeichert.
func _building_id_at_selected() -> String:
	if _terrain_map_data==null: return ""
	if _field_selection_active: return "" # Flaechen-/Mehrfachauswahl gilt als Feldauswahl (ED5 Nacharbeit)
	if not _selected_building_id.is_empty():
		if _selected_building_grid==_selected_grid_position and _building_exists(_selected_building_id): return _selected_building_id
		_selected_building_id=""
	return BUILDING_AUTHORING.id_at_grid(_terrain_map_data,_selected_grid_position)


func _building_exists(building_id: String) -> bool:
	return not _building_prop(building_id).is_empty()


func _building_prop(building_id: String) -> Dictionary:
	if _terrain_map_data==null or building_id.is_empty(): return {}
	for prop in Array(_terrain_map_data.get_place_presentation().get("props",[])):
		if String(Dictionary(prop).get("building_id",""))==building_id: return Dictionary(prop)
	return {}


func _building_owns_grid(grid: Vector2i) -> bool:
	return _terrain_map_data!=null and not BUILDING_AUTHORING.id_at_grid(_terrain_map_data,grid).is_empty()


## ED5: Hoehe, Rampe und Klippe sind auf Gebaeudefeldern, im ganzen Grundriss begehbarer Laeden und auf ihren Tuerfeldern gesperrt.
func _height_blocked_grid(grid: Vector2i) -> bool:
	return _building_owns_grid(grid) or not BUILDING_AUTHORING.height_locked_shop_id(_terrain_map_data,grid).is_empty()


## ED5 Nacharbeit: Tuerfelder eines Ladens bleiben frei begehbar. Wuerde die Kachel nach der Aenderung ein Objekt tragen oder
## unbegehbar sein, wird abgelehnt (die Probe laeuft auf einer Kopie ueber den Katalog, die Regel bleibt im Katalog).
func _door_rejects_type(tile, type_id: String) -> bool:
	if tile == null or _terrain_map_data == null or BUILDING_AUTHORING.door_shop_id(_terrain_map_data, Vector2i(tile.grid_position)).is_empty():
		return false
	var probe = TERRAIN_TILE_DATA_SCRIPT.from_dict(tile.to_dict())
	_tile_catalog.apply_type_to_tile(probe, type_id)
	var object_id: String = String(probe.object_type_id).strip_edges() if probe.object_type_id is String else ""
	if object_id.is_empty() and bool(probe.walkable):
		return false
	_building_feedback(SHOP_DOOR_NOTICE)
	_set_status_note(SHOP_DOOR_NOTICE)
	return true


func _shop_label(building_id: String) -> String:
	var label:=_get_palette_type_display_name(String(_building_prop(building_id).get("asset_id","")))
	return "%s (%s)" % [label if not label.is_empty() else "Laden", building_id]


## ED5 Nacharbeit: Hinweis fuer jeden Laden der Karte, dessen Innenraum man im Einsatz von aussen nicht erreicht ("" sonst).
func _closed_shops_notice() -> String:
	if _terrain_map_data == null:
		return ""
	var text := ""
	for building_id in BUILDING_AUTHORING.closed_shops(_terrain_map_data):
		text += " Achtung: %s ist in dieser Stellung von außen nicht begehbar (Tür zu, verstellt oder kein Innenraum); im Einsatz bleibt der Laden zu." % _shop_label(String(building_id))
	return text


## Nur die Rueckmeldung erneuern; Liste und Leiste folgen der Auswahl (ED5 Nacharbeit: kein Neuaufbau je Pinselstrich).
func _building_feedback(message: String) -> void:
	_building_feedback_text=message
	var status:=get_node_or_null("UI/ObjectPanel/Scroll/VBox/BuildingActions/Status") as Label
	if status!=null: status.text=message


func _cancel_building_move() -> void:
	if _building_move_id.is_empty(): return
	_building_move_id=""
	_building_feedback("Verschieben beendet. Gebäude auswählen oder eine Vorlage platzieren.")


func _ensure_building_controls() -> void:
	var parent:=get_node_or_null(OBJECT_PANEL_VBOX)
	if parent==null or parent.has_node("BuildingActions"): return
	var panel:=VBoxContainer.new(); panel.name="BuildingActions"; parent.add_child(panel); parent.move_child(panel,0)
	var heading:=Label.new(); heading.text="Gebäude"; TACTICAL_UI_THEME_SCRIPT.style_section_heading(heading,18); panel.add_child(heading)
	var status:=Label.new(); status.name="Status"; status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART; panel.add_child(status)
	var buttons:=GridContainer.new(); buttons.name="Buttons"; buttons.columns=2; panel.add_child(buttons)
	for action in ["move","remove","left","right","left_fine","right_fine"]:
		var button:=Button.new(); button.name=action; button.text={"move":"Verschieben","remove":"Entfernen","left":"-90°","right":"+90°","left_fine":"-15°","right_fine":"+15°"}[action]
		button.size_flags_horizontal=Control.SIZE_EXPAND_FILL; buttons.add_child(button)
		match action:
			"move": button.pressed.connect(_begin_building_move)
			"remove": button.pressed.connect(func(): request_building_operation("remove",{"building_id":_building_id_at_selected()}))
			"left": button.pressed.connect(func(): _rotate_selected_object(-90.0))
			"right": button.pressed.connect(func(): _rotate_selected_object(90.0))
			"left_fine": button.pressed.connect(func(): _rotate_selected_object(-ROTATION_FINE_STEP_DEGREES))
			"right_fine": button.pressed.connect(func(): _rotate_selected_object(ROTATION_FINE_STEP_DEGREES))
	# ED5 (05.12.2026): Gebaeudeliste waehlt jedes Gebaeude. Auf der Karte waehlt man begehbare Laeden nur ueber ihre
	# gesperrten Felder (Wand, Einbauten; ohne Wandmodus-Daten Rand und Anker), nicht ueber Tuer oder freien Innenraum.
	var list:=VBoxContainer.new(); list.name="BuildingList"; parent.add_child(list); parent.move_child(list,0)
	var list_heading:=Label.new(); list_heading.text="Gebäude auf der Karte"; list.add_child(list_heading)
	var picker:=OptionButton.new(); picker.name="Picker"; picker.tooltip_text="Gebäude aus der Liste wählen, auch wenn es in einem anderen liegt. Auf der Karte: Klick auf ein Gebäudefeld; bei Läden auf Wand oder Einbau, denn Tür und freier Innenraum sind Boden."; list.add_child(picker)
	picker.item_selected.connect(_on_building_list_selected)
	_refresh_building_controls()


## ED5: Liste liest place_presentation.props und speichert nichts. Neu gebaut wird sie nur, wenn sich die Gebaeude
## (Kennung, Vorlage) geaendert haben; sonst wird nur der Eintrag der aktuellen Auswahl markiert.
func _refresh_building_list(current: String) -> void:
	var picker:=get_node_or_null(OBJECT_PANEL_VBOX+"/BuildingList/Picker") as OptionButton
	if picker==null: return
	var entries: Array=[]
	var props: Array=Array(_terrain_map_data.get_place_presentation().get("props",[])) if _terrain_map_data!=null else []
	for prop in props:
		var asset_id:=String(Dictionary(prop).get("asset_id",""))
		var id:=String(Dictionary(prop).get("building_id",""))
		if not id.is_empty() and BUILDING_AUTHORING.supported(asset_id): entries.append([id,asset_id])
	var signature:=str(entries)
	if signature!=_building_list_signature:
		_building_list_signature=signature
		_building_list_rebuilds+=1
		picker.clear()
		picker.add_item("Gebäude wählen …"); picker.set_item_metadata(0,"")
		for entry in entries:
			var label:=_get_palette_type_display_name(String(entry[1]))
			picker.add_item("%s (%s)"%[label if not label.is_empty() else String(entry[1]),String(entry[0])])
			picker.set_item_metadata(picker.item_count-1,String(entry[0]))
		(picker.get_parent() as Control).visible=picker.item_count>1
	var selected_index:=0
	if not current.is_empty():
		for i in range(1,picker.item_count):
			if String(picker.get_item_metadata(i))==current: selected_index=i; break
	if picker.selected!=selected_index: picker.select(selected_index)


func _on_building_list_selected(index: int) -> void:
	var picker:=get_node_or_null(OBJECT_PANEL_VBOX+"/BuildingList/Picker") as OptionButton
	if picker==null or index<0 or index>=picker.item_count: return
	var id:=String(picker.get_item_metadata(index))
	if not id.is_empty(): select_building_by_id.call_deferred(id) # Liste wird beim Auswaehlen neu gebaut: erst nach dem Signal


## Waehlt ein Gebaeude ausdruecklich ueber seine Kennung (Liste), auch wenn es ganz in einem anderen liegt.
## Auswahlzelle ist sein Anker; alle Gebaeudeaktionen treffen dieses Gebaeude, bis eine andere Auswahl gilt.
func select_building_by_id(building_id: String) -> bool:
	var prop:=_building_prop(building_id)
	if prop.is_empty() or not BUILDING_AUTHORING.supported(String(prop.get("asset_id",""))):
		var message:="Gebäude %s nicht gefunden; Auswahl unverändert." % building_id
		_building_feedback(message)
		_set_status_note(message)
		return false
	_select_building(building_id)
	_queue_editor_ui_refresh(EDITOR_UI_REFRESH_SELECTION|EDITOR_UI_REFRESH_PROPERTIES|EDITOR_UI_REFRESH_TOOL_STATE)
	return _building_id_at_selected()==building_id


func _select_building(building_id: String) -> void:
	var prop:=_building_prop(building_id)
	if prop.is_empty(): return
	var anchor:=BUILDING_AUTHORING.anchor_grid(_terrain_map_data,prop)
	_set_selected_grid_position(anchor)
	_selected_building_id=building_id
	_selected_building_grid=anchor
	_selected_grids.clear()
	for cell in Array(prop.get("reserved_grids",[])): _selected_grids.append(Vector2i(int(cell[0]),int(cell[1])))
	if _selected_grids.is_empty(): _selected_grids.append(anchor)
	_refresh_building_controls()


func _refresh_building_controls() -> void:
	var current:=_building_id_at_selected()
	_refresh_building_list(current)
	var panel:=get_node_or_null("UI/ObjectPanel/Scroll/VBox/BuildingActions")
	if panel==null: return
	panel.get_node("Status").text=_building_feedback_text
	var selected: bool=not current.is_empty()
	panel.visible=selected
	for button in panel.get_node("Buttons").get_children(): UI_LOCK_SCRIPT.set_locked(button,not selected,"Erst ein Gebäude auswählen.")


func _begin_building_move() -> void:
	var id:=_building_id_at_selected()
	if id.is_empty():
		_begin_object_move()
		return
	set_authoring_tool(AUTHORING_TOOL_SELECT)
	_building_move_id=id
	_building_feedback("Verschieben: Ziel auf der Karte anklicken. Esc bricht ab.")


## Editor S4: gesetztes Einfeld-Objekt (Kiste, Deckung, Bauteil) auf ein anderes Feld verschieben.
func _selected_object_is_movable() -> bool:
	var tile = _get_selected_tile()
	if tile == null or _building_owns_grid(Vector2i(tile.grid_position)) or _is_fixed_authored_layout():
		return false
	return tile.object_type_id is String and not String(tile.object_type_id).strip_edges().is_empty()


func _begin_object_move() -> bool:
	if not _selected_object_is_movable():
		return false
	set_authoring_tool(AUTHORING_TOOL_SELECT)
	_building_move_id = OBJECT_MOVE_PREFIX + BUILDING_AUTHORING.key_at(_selected_grid_position)
	_building_feedback("Objekt verschieben: Zielfeld anklicken. Esc bricht ab.")
	_set_status_note("Objekt verschieben: Zielfeld anklicken. Esc bricht ab.")
	return true


## Verschiebt das Objekt eines Feldes mit Drehung, Massstab und Missionseigenschaften (E2) auf ein freies Feld.
## Ein Undo-Schritt fuer beide Felder. Abgelehnt: nichts geaendert, Rueckmeldung mit Grund.
func move_selected_object_to_grid(target_grid: Vector2i) -> bool:
	return _move_object_to_grid(_selected_grid_position, target_grid)


func _move_object_to_grid(source_grid: Vector2i, target_grid: Vector2i) -> bool:
	if _reject_fixed_authored_layout_edit() or _terrain_map_data == null:
		return false
	var source = _terrain_map_data.get_tile_at_grid(source_grid)
	var target = _terrain_map_data.get_tile_at_grid(target_grid)
	var reason := ""
	var object_id := String(source.object_type_id).strip_edges().to_lower() if source != null and source.object_type_id is String else ""
	if object_id.is_empty() or _building_owns_grid(source_grid):
		reason = "Hier steht kein verschiebbares Objekt."
	elif target == null:
		reason = "Zielfeld liegt außerhalb der Karte."
	elif target_grid == source_grid:
		reason = "Objekt steht schon dort."
	elif _building_owns_grid(target_grid):
		reason = "Zielfeld gehört zu einem Gebäude."
	elif not BUILDING_AUTHORING.door_shop_id(_terrain_map_data, target_grid).is_empty():
		reason = SHOP_DOOR_NOTICE
	elif target.object_type_id is String and not String(target.object_type_id).strip_edges().is_empty():
		reason = "Zielfeld ist schon belegt."
	elif not _object_move_target_is_free_ground(target):
		reason = "Zielfeld ist kein freier Boden."
	elif _tile_catalog == null or not _tile_catalog.has_type(object_id):
		reason = "Unbekanntes Bauteil."
	if not reason.is_empty():
		_building_feedback(reason)
		_set_status_note(reason)
		return false
	_bind_object_properties()
	var values: Dictionary = OBJECT_PROPS.read_values(source)
	var rotation := float(source.object_rotation_degrees)
	var scale_value := float(source.object_scale)
	var own_fields: Dictionary = _object_own_fields(source, object_id)
	var owns_undo_transaction: bool = _ensure_undo_transaction("move_object")
	_store_undo_state(source)
	_store_undo_state(target)
	_erase_object_layer_from_tile(source)
	_tile_catalog.apply_type_to_tile(target, object_id)
	target.object_rotation_degrees = rotation
	target.object_scale = scale_value
	for key in own_fields:
		target.set(key, own_fields[key])
	_on_object_placed(target, object_id)
	for key in values.keys():
		OBJECT_PROPS.write_value(target, String(key), values[key])
	for tile in [source, target]:
		_terrain_registry.register_tile(tile)
		_refresh_tile_visual(tile)
	if owns_undo_transaction:
		commit_undo_transaction()
	_set_selected_grid_position(target_grid)
	_mark_dirty(true)
	_building_feedback("Objekt verschoben. Strg+Z: rückgängig.")
	var moved_grids: Array[Vector2i] = [target_grid]
	_notice_closed_shops_after_tile_change(moved_grids)
	_queue_editor_ui_refresh(EDITOR_UI_REFRESH_SELECTION | EDITOR_UI_REFRESH_PROPERTIES | EDITOR_UI_REFRESH_TOOL_STATE)
	return true


## Befund ED7: Kachelwerte, die der Kartenbauer am Objekt geaendert hat (Abweichung vom Katalogwert desselben Objekts
## auf demselben Boden). Nur diese wandern beim Verschieben mit; alle anderen bleiben Katalogwerte am Zielfeld.
const OBJECT_OWN_TILE_FIELDS: Array = ["walkable", "blocks_los", "cover_value", "object_height"]


func _object_own_fields(tile, object_id: String) -> Dictionary:
	var probe = TERRAIN_TILE_DATA_SCRIPT.from_dict(tile.to_dict())
	_tile_catalog.apply_type_to_tile(probe, object_id)
	var result: Dictionary = {}
	for key in OBJECT_OWN_TILE_FIELDS:
		if probe.get(key) != tile.get(key):
			result[key] = tile.get(key)
	return result


func _object_move_target_is_free_ground(tile) -> bool:
	if tile == null or not bool(tile.walkable):
		return false
	var type_id: String = String(tile.type_id).strip_edges().to_lower() if tile.type_id is String else ""
	if _tile_catalog != null and _tile_catalog.has_method("is_object_layer_type") and bool(_tile_catalog.call("is_object_layer_type", type_id)):
		return false
	if _tile_catalog != null and _tile_catalog.has_method("is_structure_layer_type") and bool(_tile_catalog.call("is_structure_layer_type", type_id)):
		return false
	for prefix in ["wall_", "rock_", "cliff_", "slope_"]:
		if type_id.begins_with(prefix):
			return false
	return true


func request_building_operation(action: String, payload: Dictionary) -> Dictionary:
	var transaction: Dictionary=BUILDING_AUTHORING.plan(_terrain_map_data,action,payload)
	if not bool(transaction.get("ok",false)):
		_building_feedback(String(transaction.get("error","Gebäudeaktion abgelehnt.")))
		return transaction
	if not _active_undo_transaction.is_empty(): commit_undo_transaction()
	_is_painting=false
	var undo: Dictionary={"transaction":true,"action_name":"building_"+action,"tile_states":[],"place_presentation_before":transaction.before,"building_selection_before":_selected_grid_position,"building_selected_id_before":_building_id_at_selected()}
	for change in transaction.changes:
		var tile=_terrain_map_data.get_tile_at_grid(change.grid)
		undo.tile_states.append({"grid_position":change.grid,"tile_dict":tile.to_dict()})
	BUILDING_AUTHORING.apply(_terrain_map_data,transaction)
	_building_move_id=""
	_push_undo_entry(undo)
	var grids: Array[Vector2i]=[]
	for change in transaction.changes:
		var tile=_terrain_map_data.get_tile_at_grid(change.grid)
		_terrain_registry.register_tile(tile)
		grids.append(change.grid)
		_refresh_tile_visual(tile,false)
	_refresh_dirty_visual_neighborhoods(grids)
	# Das bearbeitete Gebaeude bleibt ausdruecklich gewaehlt (ED5: auch wenn es in einem anderen liegt).
	if action!="remove": _select_building(String(transaction.building_id))
	else: _refresh_building_controls()
	var message: String={"place":"Gebäude platziert.","move":"Gebäude verschoben.","rotate":"Gebäude gedreht.","scale":"Gebäudemaßstab geändert.","remove":"Gebäude entfernt."}.get(action,"Gebäude geändert.")+" Strg+Z: rückgängig."
	var built_prop:=_building_prop(String(transaction.building_id)) if action!="remove" else {}
	var trapped:=BUILDING_AUTHORING.objects_under_walls(_terrain_map_data,built_prop) if action!="remove" else 0
	if trapped>0:
		# ED5 Einbauten: Laeden im Wandmodus sperren Wand und Einbauten (wie der Einsatz), nicht den Anker.
		var under:="Wand oder Einbau" if not BUILDING_AUTHORING.wall_mode_cells(_terrain_map_data,built_prop).is_empty() else "Wand oder Anker"
		message+=" " + ("1 Objekt liegt jetzt unter %s." % under if trapped==1 else "%d Objekte liegen jetzt unter %s." % [trapped,under])
	# ED5 Nacharbeit: alle Laeden der Karte pruefen (ein gesetzter Laden kann die Tuer des Nachbarn zustellen).
	var closed:=_closed_shops_notice()
	message+=closed
	_building_feedback(message)
	if trapped>0 or not closed.is_empty(): _set_status_note(message)
	_mark_dirty(true)
	_queue_3d_map_refresh()
	_queue_editor_ui_refresh(EDITOR_UI_REFRESH_SELECTION|EDITOR_UI_REFRESH_PROPERTIES|EDITOR_UI_REFRESH_TOOL_STATE)
	return {"ok":true,"building_id":transaction.building_id}


func _create_new_map(grid_size: Vector2i = DEFAULT_NEW_MAP_GRID_SIZE) -> void:
	_cancel_building_move()
	var normalized_grid_size := Vector2i(
		clampi(grid_size.x, MIN_NEW_MAP_GRID_DIMENSION, MAX_NEW_MAP_GRID_DIMENSION),
		clampi(grid_size.y, MIN_NEW_MAP_GRID_DIMENSION, MAX_NEW_MAP_GRID_DIMENSION)
	)
	_current_map_path = DEFAULT_NEW_MAP_PATH
	_map_version = "missing"
	_terrain_map_data = TERRAIN_MAP_DATA_SCRIPT.call(
		"create_empty",
		DEFAULT_NEW_MAP_NAME,
		normalized_grid_size,
		DEFAULT_GRID_ORIGIN,
		DEFAULT_HALF_TILE_WIDTH,
		DEFAULT_HALF_TILE_HEIGHT,
		3,
		"hex_axial_v1"
	)
	_terrain_map_data.set_tactical_grid_rules("hex_tactical_v1")
	_terrain_map_data.enable_explicit_hex_height_authoring()
	_tile_sprites_by_grid.clear()
	_cliff_sprites_by_grid.clear()
	_object_sprites_by_grid.clear()
	_set_selected_grid_position(Vector2i(-1, -1))
	_clear_patrol_route_preview(false)
	_clear_undo_history()
	_mark_dirty(false)
	_rebuild_registry_from_map_data()
	_rebuild_tile_sprites()
	_center_camera_on_map()
	_refresh_selection_visual()
	_refresh_property_panel()
	_refresh_top_bar()
	_refresh_patrol_overlay()
	_rebuild_tile_property_overlay()
	_clear_adjacency_debug_overlay()
	_refresh_marker_overlay()
	_refresh_marker_editor_controls()
	_settle_mission_scenario_after_map_change(false)
	_refresh_mission_authoring_controls()


func _normalize_object_layer_tiles() -> void:
	if _terrain_map_data == null or _tile_catalog == null or not _tile_catalog.has_method("is_object_layer_type"):
		return

	for tile_data in _terrain_map_data.call("get_tiles"):
		if tile_data == null:
			continue
		var type_id: String = String(tile_data.type_id) if tile_data.type_id is String else ""
		var object_type_id: String = String(tile_data.object_type_id) if tile_data.object_type_id is String else ""
		if type_id.is_empty() or not object_type_id.is_empty():
			continue
		if bool(_tile_catalog.call("is_object_layer_type", type_id)):
			tile_data.object_type_id = type_id
			tile_data.type_id = "ground_flat"


func _save_current_map() -> Error:
	if _terrain_map_data == null or _current_map_path.is_empty():
		return ERR_INVALID_PARAMETER

	_sync_object_anchors() # E2-Verdrahtung: Marker und Szenarioanker vor dem Speichern abgleichen
	_commit_map_name_editor_text(false)
	if _get_current_map_name().is_empty() and _terrain_map_data.has_method("set_map_name"):
		_terrain_map_data.call("set_map_name", _current_map_path.get_file().get_basename())

	var save_error: Error = _terrain_map_data.call("save_to_file", _current_map_path, _map_version)
	if save_error != OK:
		if save_error == ERR_FILE_ALREADY_IN_USE:
			_set_status_note("Karte wurde zwischenzeitlich geändert. Bitte neu laden oder unter anderem Namen speichern.")
		elif save_error == ERR_BUSY:
			_set_status_note("Karte konnte nicht gespeichert werden: Eine zweite laufende Spiel- oder Editorinstanz verwendet die Karte gerade oder ein früherer Speicherfehler in diesem Lauf sperrt sie. Bitte die andere Instanz schließen bzw. neu starten; eine Sperre nach einem Absturz wird automatisch aufgehoben.")
		elif save_error == ERR_UNAVAILABLE:
			_set_status_note("Karte konnte nicht gespeichert werden: Die Windows-Speicherkomponente fehlt. Installation reparieren.")
		else:
			_set_status_note("Karte konnte nicht gespeichert werden (%s, Fehler %d)." % [_current_map_path, save_error])
		return save_error

	_map_version = String(_terrain_map_data.get("last_saved_version"))
	_mark_dirty(false)
	_set_status_note("Karte gespeichert.")
	_refresh_map_settings_panel()
	_refresh_top_bar()
	return OK


func _rebuild_registry_from_map_data() -> void:
	_terrain_registry.clear_tiles()
	if _terrain_map_data == null:
		return

	var tile_size: Dictionary = _terrain_map_data.call("get_tile_size")
	_terrain_registry.configure_iso_grid(
		_terrain_map_data.call("get_grid_origin"),
		float(tile_size.get("half_width", DEFAULT_HALF_TILE_WIDTH)),
		float(tile_size.get("half_height", DEFAULT_HALF_TILE_HEIGHT)),
		String(_terrain_map_data.call("get_grid_topology"))
	)
	for tile_data in _terrain_map_data.call("get_tiles"):
		_terrain_registry.register_tile(tile_data)


func _rebuild_tile_sprites() -> void:
	if _terrain_renderer == null:
		return
	if _get_primary_3d_view() != null:
		_tile_sprites_by_grid.clear()
		_cliff_sprites_by_grid.clear()
		_wall_sprites_by_grid.clear()
		_object_sprites_by_grid.clear()
		_clear_legacy_2d_map_children()
		_rebuild_tile_property_overlay()
		_refresh_adjacency_debug_overlay_from_snapshot()
		_refresh_3d_map_view()
		_set_legacy_2d_map_visible(false)
		return
	_terrain_renderer.set_tile_catalog(_tile_catalog)
	var render_state: Dictionary = _terrain_renderer.render_map(_terrain_map_data, self)
	_tile_sprites_by_grid = render_state.get("tiles", {})
	_cliff_sprites_by_grid = render_state.get("cliffs", {})
	_wall_sprites_by_grid = render_state.get("walls", {})
	_object_sprites_by_grid = render_state.get("objects", {})
	_rebuild_grid_overlay()
	_rebuild_tile_property_overlay()
	_refresh_adjacency_debug_overlay_from_snapshot()
	_refresh_3d_map_view()
	_set_legacy_2d_map_visible(false)


func _refresh_tile_visual(tile_data, refresh_dirty_neighborhood: bool = true) -> void:
	if tile_data == null or not _tile_sprites_by_grid.has(tile_data.grid_position):
		if tile_data != null:
			_refresh_tile_property_overlay_for_grids([tile_data.grid_position])
		_queue_3d_map_refresh()
		return

	var tile_sprite := _tile_sprites_by_grid[tile_data.grid_position] as Sprite2D
	if tile_sprite == null:
		_refresh_tile_property_overlay_for_grids([tile_data.grid_position])
		_queue_3d_map_refresh()
		return

	var tile_texture: Texture2D = _resolve_tile_texture(tile_data)
	tile_sprite.texture = tile_texture
	tile_sprite.position = tile_data.world_position - KENNEY_DIAMOND_CENTER
	tile_sprite.modulate = _build_tile_modulate(tile_data)
	if refresh_dirty_neighborhood:
		_refresh_dirty_visual_neighborhoods([tile_data.grid_position])
	else:
		_refresh_tile_property_overlay_for_grids([tile_data.grid_position])
	_queue_3d_map_refresh()


func _queue_editor_ui_refresh(flags: int) -> void:
	if flags == 0:
		return
	_editor_ui_refresh_pending_flags = _editor_ui_refresh_pending_flags | flags
	_last_editor_ui_refresh_requested_flags = flags
	_editor_ui_refresh_request_count += 1
	for flag_name in _get_editor_ui_refresh_flag_names(flags):
		_editor_ui_refresh_flag_request_counts[flag_name] = int(_editor_ui_refresh_flag_request_counts.get(flag_name, 0)) + 1
	if _editor_ui_refresh_queued:
		return
	_editor_ui_refresh_queued = true
	call_deferred("_flush_editor_ui_refresh")


func _queue_hover_preview_update(world_position: Vector2) -> void:
	_queued_hover_world_position = world_position
	_queued_hover_has_world_position = true
	_queued_hover_hide = false
	_queue_editor_ui_refresh(EDITOR_UI_REFRESH_HOVER)


func _queue_hover_preview_hide() -> void:
	_queued_hover_has_world_position = false
	_queued_hover_hide = true
	_queue_editor_ui_refresh(EDITOR_UI_REFRESH_HOVER)


func _queue_patrol_route_preview_update(world_position: Vector2) -> void:
	_queued_patrol_preview_world_position = world_position
	_queued_patrol_preview_has_world_position = true
	_queued_patrol_preview_hide = false
	_queue_editor_ui_refresh(EDITOR_UI_REFRESH_PATROL_PREVIEW)


func _queue_patrol_route_preview_hide() -> void:
	_queued_patrol_preview_has_world_position = false
	_queued_patrol_preview_hide = true
	_queue_editor_ui_refresh(EDITOR_UI_REFRESH_PATROL_PREVIEW)


func _flush_editor_ui_refresh() -> void:
	var flags: int = _editor_ui_refresh_pending_flags
	_editor_ui_refresh_pending_flags = 0
	_editor_ui_refresh_queued = false
	if flags == 0:
		return
	_last_editor_ui_refresh_flushed_flags = flags
	_editor_ui_refresh_flush_count += 1

	if (flags & EDITOR_UI_REFRESH_HOVER) != 0:
		if _queued_hover_hide or not _queued_hover_has_world_position:
			_hide_hover_preview()
		else:
			_update_hover_preview(_queued_hover_world_position)
		_queued_hover_hide = false
		_queued_hover_has_world_position = false
	if (flags & EDITOR_UI_REFRESH_PATROL_PREVIEW) != 0:
		if _queued_patrol_preview_hide or not _queued_patrol_preview_has_world_position:
			_restore_selected_patrol_route_preview()
		else:
			_update_patrol_route_preview_at_world_position(_queued_patrol_preview_world_position)
		_queued_patrol_preview_hide = false
		_queued_patrol_preview_has_world_position = false
	if (flags & EDITOR_UI_REFRESH_SELECTION) != 0:
		_refresh_selection_visual()
	if (flags & EDITOR_UI_REFRESH_PROPERTIES) != 0:
		_refresh_property_panel()
	if (flags & EDITOR_UI_REFRESH_SCENARIO) != 0:
		_refresh_mission_authoring_controls()
	if (flags & EDITOR_UI_REFRESH_TOOL_STATE) != 0:
		_refresh_top_bar()


func _get_editor_ui_refresh_flag_names(flags: int) -> PackedStringArray:
	var names: PackedStringArray = PackedStringArray()
	if (flags & EDITOR_UI_REFRESH_SELECTION) != 0:
		names.append("selection")
	if (flags & EDITOR_UI_REFRESH_PROPERTIES) != 0:
		names.append("properties")
	if (flags & EDITOR_UI_REFRESH_TOOL_STATE) != 0:
		names.append("tool_state")
	if (flags & EDITOR_UI_REFRESH_HOVER) != 0:
		names.append("hover")
	if (flags & EDITOR_UI_REFRESH_SCENARIO) != 0:
		names.append("scenario")
	if (flags & EDITOR_UI_REFRESH_PATROL_PREVIEW) != 0:
		names.append("patrol_preview")
	return names


func get_editor_ui_refresh_debug_snapshot() -> Dictionary:
	return {
		"batched": true,
		"queued": _editor_ui_refresh_queued,
		"pending_flags": _editor_ui_refresh_pending_flags,
		"pending_flag_names": _get_editor_ui_refresh_flag_names(_editor_ui_refresh_pending_flags),
		"last_requested_flags": _last_editor_ui_refresh_requested_flags,
		"last_requested_flag_names": _get_editor_ui_refresh_flag_names(_last_editor_ui_refresh_requested_flags),
		"last_flushed_flags": _last_editor_ui_refresh_flushed_flags,
		"last_flushed_flag_names": _get_editor_ui_refresh_flag_names(_last_editor_ui_refresh_flushed_flags),
		"request_count": _editor_ui_refresh_request_count,
		"flush_count": _editor_ui_refresh_flush_count,
		"flag_request_counts": _editor_ui_refresh_flag_request_counts.duplicate(true),
		"queued_hover_update": _queued_hover_has_world_position,
		"queued_hover_hide": _queued_hover_hide,
		"queued_patrol_preview_update": _queued_patrol_preview_has_world_position,
		"queued_patrol_preview_hide": _queued_patrol_preview_hide,
		"patrol_route_preview": get_patrol_route_preview_snapshot(),
	}


func _build_tile_modulate(tile_data) -> Color:
	if _terrain_renderer == null:
		return Color(1.0, 1.0, 1.0, 1.0)
	_terrain_renderer.set_tile_catalog(_tile_catalog)
	return _terrain_renderer.build_tile_modulate(tile_data)


func _select_tile_at_world_position(world_position: Vector2) -> void:
	var tile_data = _resolve_tile_at_world_position(world_position)
	if tile_data == null:
		return

	_set_selected_grid_position(tile_data.grid_position)
	_queue_editor_ui_refresh(EDITOR_UI_REFRESH_SELECTION | EDITOR_UI_REFRESH_PROPERTIES)


func _set_selected_grid_position(grid_position: Vector2i) -> void:
	_status_note = ""
	_selected_building_id = ""
	_field_selection_active = false
	_selected_grid_position = grid_position
	_selected_grids.clear()
	if grid_position != Vector2i(-1, -1):
		_selected_grids.append(grid_position)
		var id:=_building_id_at_selected()
		if not id.is_empty():
			for prop in Array(_terrain_map_data.get_place_presentation().get("props",[])):
				if String(prop.get("building_id",""))==id:
					_selected_grids.clear()
					for cell in prop.reserved_grids: _selected_grids.append(Vector2i(cell[0],cell[1]))
	_refresh_building_controls()


func _select_grid_with_selection_tool(grid_position: Vector2i, additive: bool = false) -> bool:
	if _terrain_map_data == null:
		return false
	var tile_data = _terrain_map_data.call("get_tile_at_grid", grid_position)
	if tile_data == null:
		return false
	_selected_building_id = "" # Klick ersetzt eine Listenauswahl (ED5)
	_field_selection_active = additive # Umschalt-Klick baut eine Feldauswahl, kein Gebaeude
	if not additive and _building_owns_grid(grid_position):
		_set_selected_grid_position(grid_position)
		_queue_editor_ui_refresh(EDITOR_UI_REFRESH_SELECTION|EDITOR_UI_REFRESH_PROPERTIES|EDITOR_UI_REFRESH_TOOL_STATE)
		return true
	if additive:
		if _selected_grids.has(grid_position):
			_selected_grids.erase(grid_position)
		else:
			_selected_grids.append(grid_position)
	else:
		_selected_grids = [grid_position]
	if _selected_grids.is_empty():
		_selected_grid_position = Vector2i(-1, -1)
	else:
		_selected_grid_position = Vector2i(_selected_grids[_selected_grids.size() - 1])
	_queue_editor_ui_refresh(EDITOR_UI_REFRESH_SELECTION | EDITOR_UI_REFRESH_PROPERTIES | EDITOR_UI_REFRESH_TOOL_STATE)
	return true


func _select_grid_area_from_world(start_world_position: Vector2, end_world_position: Vector2, additive: bool = false) -> bool:
	if _terrain_registry == null:
		return false
	return _select_grid_area(
		_terrain_registry.world_to_grid(start_world_position),
		_terrain_registry.world_to_grid(end_world_position),
		additive
	)


func _select_grid_area(start_grid_position: Vector2i, end_grid_position: Vector2i, additive: bool = false) -> bool:
	if _terrain_map_data == null:
		return false
	var min_x: int = mini(start_grid_position.x, end_grid_position.x)
	var max_x: int = maxi(start_grid_position.x, end_grid_position.x)
	var min_y: int = mini(start_grid_position.y, end_grid_position.y)
	var max_y: int = maxi(start_grid_position.y, end_grid_position.y)
	var next_selected_grids: Array = _selected_grids.duplicate() if additive else []
	var found_any_tile: bool = false
	for x in range(min_x, max_x + 1):
		for y in range(min_y, max_y + 1):
			var grid_position := Vector2i(x, y)
			if _terrain_map_data.call("get_tile_at_grid", grid_position) == null:
				continue
			found_any_tile = true
			if not next_selected_grids.has(grid_position):
				next_selected_grids.append(grid_position)
	if not found_any_tile:
		return false
	_selected_grids = next_selected_grids
	_selected_grid_position = Vector2i(_selected_grids[_selected_grids.size() - 1]) if not _selected_grids.is_empty() else Vector2i(-1, -1)
	# ED5 Nacharbeit: Flaechenauswahl ist eine Feldauswahl, auch wenn ihr letztes Feld ein Gebaeudefeld ist.
	_selected_building_id = ""
	_field_selection_active = true
	_refresh_building_controls()
	_queue_editor_ui_refresh(EDITOR_UI_REFRESH_SELECTION | EDITOR_UI_REFRESH_PROPERTIES | EDITOR_UI_REFRESH_TOOL_STATE)
	return true


func _apply_brush_at_world_position(world_position: Vector2) -> void:
	if _reject_fixed_authored_layout_edit():
		return
	if BUILDING_AUTHORING.supported(_selected_type_id):
		var target=_resolve_tile_at_world_position(world_position)
		if target!=null:
			request_building_operation("place",{"asset_id":_selected_type_id,"grid":Vector2i(target.grid_position),"scale":_placement_object_scale,"rotation_degrees":_placement_object_rotation_degrees})
		return
	var tile_data = _resolve_tile_at_world_position(world_position)
	if tile_data == null:
		return

	if tile_data.grid_position == _last_painted_grid:
		return
	_last_painted_grid = tile_data.grid_position

	var center_grid: Vector2i = tile_data.grid_position
	var radius: int = _get_brush_radius()
	var any_changed: bool = false
	var changed_grids: Array[Vector2i] = []
	var owns_undo_transaction: bool = _ensure_undo_transaction("brush_stroke")

	for dx in range(-radius, radius + 1):
		for dy in range(-radius, radius + 1):
			var target_grid: Vector2i = center_grid + Vector2i(dx, dy)
			var target_tile = _terrain_map_data.call("get_tile_at_grid", target_grid) if _terrain_map_data != null else null
			if target_tile == null:
				continue
			if _building_owns_grid(target_grid):
				_building_feedback("Belegtes Gebäudefeld: Gebäude als Ganzes bearbeiten.")
				continue

			if not _selected_type_id.is_empty() and _tile_catalog != null and _tile_catalog.has_type(_selected_type_id):
				if _door_rejects_type(target_tile, _selected_type_id):
					continue
				_store_undo_state(target_tile)
				var previous_object_type: String = String(target_tile.object_type_id).strip_edges().to_lower() if target_tile.object_type_id is String else ""
				if not previous_object_type.is_empty() and previous_object_type != _selected_type_id and (_brush_type_replaces_object(target_tile, _selected_type_id) or not _brush_keeps_object_site(target_tile, _selected_type_id)):
					_on_object_removing(target_tile) # E2-Verdrahtung: alter Anker weg, bevor ein anderes Objekt die Kachel übernimmt
				if _tile_catalog.apply_type_to_tile(target_tile, _selected_type_id):
					if _palette_type_uses_object_scale(_selected_type_id):
						target_tile.object_scale = _placement_object_scale
					if _palette_type_uses_object_rotation(_selected_type_id):
						target_tile.object_rotation_degrees = _placement_object_rotation_degrees
					_on_object_placed(target_tile, _selected_type_id) # E2-Verdrahtung
					any_changed = true
					changed_grids.append(target_grid)
					_refresh_tile_visual(target_tile, false)
			else:
				if not _surface_paint_enabled:
					continue
				var patch: Dictionary = {"surface_type": _paint_surface_type}
				if _apply_tile_patch(target_tile, patch):
					any_changed = true
					changed_grids.append(target_grid)
					_refresh_tile_visual(target_tile, false)

	if any_changed:
		_refresh_dirty_visual_neighborhoods(changed_grids)
		if owns_undo_transaction:
			commit_undo_transaction()
		_mark_dirty(true)
	elif owns_undo_transaction:
		cancel_empty_undo_transaction()

	_set_selected_grid_position(center_grid)
	if any_changed:
		_notice_closed_shops_after_tile_change(changed_grids) # nach der Auswahl, die die Statuszeile leert
	_queue_editor_ui_refresh(EDITOR_UI_REFRESH_SELECTION | EDITOR_UI_REFRESH_PROPERTIES)
	_queue_hover_preview_hide()


## ED5 Nacharbeit: Aenderung im Grundriss eines Ladens (z. B. Kisten hinter der Tuer) kann den Innenraum abschneiden -> melden.
func _notice_closed_shops_after_tile_change(grids: Array[Vector2i]) -> void:
	if BUILDING_AUTHORING.walkable_shops_touching(_terrain_map_data, grids).is_empty():
		return
	var notice := _closed_shops_notice()
	if not notice.is_empty():
		_building_feedback(notice.strip_edges())
		_set_status_note(notice.strip_edges())


## Befund ED4: ersetzt oder leert der Pinseltyp das Objekt der Kachel? Boden- und Strukturtypen lassen es stehen.
## Probe auf einer Kopie über denselben Katalogpfad, damit die Regel nur im Katalog steht.
func _brush_type_replaces_object(tile, type_id: String) -> bool:
	var probe = TERRAIN_TILE_DATA_SCRIPT.from_dict(tile.to_dict())
	_tile_catalog.apply_type_to_tile(probe, type_id)
	return String(probe.object_type_id).strip_edges().to_lower() != String(tile.object_type_id).strip_edges().to_lower()


## Nacharbeit ED4: taugt das Feld nach dem Pinsel noch als Standort eines Objekts? Dieselbe Bedingung wie beim Verschieben
## (`_object_move_target_is_free_ground`), geprueft am Boden ohne Objekt. Sonst raeumt der Pinsel ein E2-Objekt samt Anker
## wie vor ED4 ab (`_on_object_removing`); andere Objekte laesst `_on_object_removing` unveraendert.
func _brush_keeps_object_site(tile, type_id: String) -> bool:
	var probe = TERRAIN_TILE_DATA_SCRIPT.from_dict(tile.to_dict())
	_tile_catalog.apply_type_to_tile(probe, type_id)
	probe.object_type_id = ""
	_tile_catalog.apply_base_gameplay_fields_to_tile(probe)
	return _object_move_target_is_free_ground(probe)


func _apply_height_tool_at_world_position(world_position: Vector2) -> void:
	if _reject_fixed_authored_layout_edit():
		return
	var tile_data = _resolve_tile_at_world_position(world_position)
	if tile_data == null:
		return

	if tile_data.grid_position == _last_painted_grid:
		return
	_last_painted_grid = tile_data.grid_position

	var center_grid: Vector2i = tile_data.grid_position
	var radius: int = _get_brush_radius()
	var any_changed: bool = false
	var changed_grids: Array[Vector2i] = []
	var owns_undo_transaction: bool = _ensure_undo_transaction("height_stroke")

	for dx in range(-radius, radius + 1):
		for dy in range(-radius, radius + 1):
			var target_grid: Vector2i = center_grid + Vector2i(dx, dy)
			if _uses_explicit_hex_terrain() and HEX_GRID_SCRIPT.distance(center_grid, target_grid) > radius: continue
			var target_tile = _terrain_map_data.call("get_tile_at_grid", target_grid) if _terrain_map_data != null else null
			if target_tile == null:
				continue

			if _uses_explicit_hex_terrain():
				if _height_stroke_visited.has(target_grid): continue
				_height_stroke_visited[target_grid] = true
			var patch: Dictionary = MAP_EDITOR_HEIGHT_TOOL_SCRIPT.build_tile_height_patch(target_tile, _height_tool_mode, _height_tool_edge_type, _ramp_brush_shape_chosen, _ramp_brush_enabled, _ramp_brush_direction)
			if _apply_tile_patch(target_tile, patch):
				any_changed = true
				changed_grids.append(target_grid)

	if any_changed:
		_refresh_reconciled_height_edges(changed_grids, _height_tool_edge_type)
		if owns_undo_transaction:
			commit_undo_transaction()
		_mark_dirty(true)
	elif owns_undo_transaction:
		cancel_empty_undo_transaction()

	_set_selected_grid_position(center_grid)
	_queue_editor_ui_refresh(EDITOR_UI_REFRESH_SELECTION | EDITOR_UI_REFRESH_PROPERTIES)
	if _uses_explicit_hex_terrain(): _queue_hover_preview_update(world_position)
	else: _queue_hover_preview_hide()


func _apply_eraser_at_world_position(world_position: Vector2) -> void:
	if _reject_fixed_authored_layout_edit():
		return
	var tile_data = _resolve_tile_at_world_position(world_position)
	if tile_data == null:
		return

	if tile_data.grid_position == _last_painted_grid:
		return
	_last_painted_grid = tile_data.grid_position

	var owns_undo_transaction: bool = _ensure_undo_transaction("eraser_stroke")
	if not _erase_object_layer_from_tile(tile_data):
		if owns_undo_transaction:
			cancel_empty_undo_transaction()
		_set_selected_grid_position(tile_data.grid_position)
		_queue_editor_ui_refresh(EDITOR_UI_REFRESH_SELECTION | EDITOR_UI_REFRESH_PROPERTIES)
		_queue_hover_preview_hide()
		return

	_set_selected_grid_position(tile_data.grid_position)
	_refresh_tile_visual(tile_data)
	_queue_editor_ui_refresh(EDITOR_UI_REFRESH_SELECTION | EDITOR_UI_REFRESH_PROPERTIES)
	if owns_undo_transaction:
		commit_undo_transaction()
	_mark_dirty(true)
	_queue_hover_preview_hide()


func _erase_object_layer_from_tile(tile_data) -> bool:
	if tile_data!=null:
		var building_id:=BUILDING_AUTHORING.id_at_grid(_terrain_map_data,Vector2i(tile_data.grid_position))
		if not building_id.is_empty(): return bool(request_building_operation("remove",{"building_id":building_id}).get("ok",false))
	if _reject_fixed_authored_layout_edit():
		return false
	if tile_data == null:
		return false
	var type_id: String = String(tile_data.type_id).strip_edges().to_lower() if tile_data.type_id is String else ""
	var object_type_id: String = String(tile_data.object_type_id).strip_edges().to_lower() if tile_data.object_type_id is String else ""
	var has_object_layer: bool = not object_type_id.is_empty()
	if not has_object_layer and _tile_catalog != null and _tile_catalog.has_method("is_object_layer_type"):
		has_object_layer = bool(_tile_catalog.call("is_object_layer_type", type_id))
	var has_structure_layer: bool = _tile_catalog != null and _tile_catalog.has_method("is_structure_layer_type") and bool(_tile_catalog.call("is_structure_layer_type", type_id))
	if not has_object_layer:
		for prefix in ["wall_", "rock_", "cliff_", "slope_"]:
			if type_id.begins_with(prefix):
				has_structure_layer = true
				break
	if not has_object_layer and not has_structure_layer:
		return false

	_store_undo_state(tile_data)
	if has_object_layer and not object_type_id.is_empty():
		_on_object_removing(tile_data) # E2-Verdrahtung: Anker (Marker, Interaktionspunkt, Gruppe, Vorkommen) mit entfernen
		tile_data.object_type_id = ""
		tile_data.object_rotation_degrees = 0.0
		tile_data.object_scale = OBJECT_SCALE_DEFAULT
		_restore_tile_base_gameplay_fields(tile_data)
		return true

	tile_data.object_type_id = ""
	tile_data.object_rotation_degrees = 0.0
	tile_data.object_scale = OBJECT_SCALE_DEFAULT
	if (
		(_tile_catalog != null and _tile_catalog.has_method("is_object_layer_type") and bool(_tile_catalog.call("is_object_layer_type", type_id)))
		or has_structure_layer
		or type_id.begins_with("wall_")
		or type_id.begins_with("rock_")
		or type_id.begins_with("cliff_")
		or type_id.begins_with("slope_")
	):
		tile_data.type_id = "ground_flat"
	_restore_tile_base_gameplay_fields(tile_data)
	return true


func _restore_tile_base_gameplay_fields(tile_data) -> void:
	if tile_data == null:
		return
	if _tile_catalog != null and _tile_catalog.has_method("apply_base_gameplay_fields_to_tile"):
		_tile_catalog.call("apply_base_gameplay_fields_to_tile", tile_data)
		return
	tile_data.walkable = true
	tile_data.blocks_los = false
	tile_data.cover_value = 0
	tile_data.object_height = 0


func _get_next_height_tool_level(current_height: int) -> int:
	return int(MAP_EDITOR_HEIGHT_TOOL_SCRIPT.call("get_next_height_level", current_height, _height_tool_mode))


func _resolve_tile_at_world_position(world_position: Vector2):
	if _terrain_map_data == null:
		return null

	var grid_position: Vector2i = _terrain_registry.world_to_grid(world_position)
	return _terrain_map_data.call("get_tile_at_grid", grid_position)


func _refresh_selection_visual() -> void:
	var outline_root := get_node_or_null("SelectionOutline") as Node2D
	if outline_root == null or _terrain_map_data == null:
		_update_3d_selection_visual()
		return

	for child in outline_root.get_children():
		child.queue_free()

	var tile_size: Dictionary = _terrain_map_data.call("get_tile_size")
	var half_width: float = float(tile_size.get("half_width", DEFAULT_HALF_TILE_WIDTH))
	var half_height: float = float(tile_size.get("half_height", DEFAULT_HALF_TILE_HEIGHT))

	var grids = _selected_grids.duplicate()
	if grids.is_empty() and _selected_grid_position != Vector2i(-1, -1):
		grids = [_selected_grid_position]

	for grid in grids:
		var tile_data = _terrain_map_data.call("get_tile_at_grid", grid)
		if tile_data == null:
			continue

		var center: Vector2 = tile_data.world_position
		var outline := Line2D.new()
		outline.default_color = Color(1, 1, 1, 0.95)
		outline.width = 3.0
		outline.closed = true
		outline.add_point(center + Vector2(0.0, -half_height))
		outline.add_point(center + Vector2(half_width, 0.0))
		outline.add_point(center + Vector2(0.0, half_height))
		outline.add_point(center + Vector2(-half_width, 0.0))
		outline_root.add_child(outline)
	_update_3d_selection_visual()


## Werkzeugleiste (E3 S6): sechs Werkzeuge, davor die Kopfzeile, dahinter die Optionen des gewaehlten Werkzeugs.
func _ensure_tool_bar() -> void:
	var tool_row := get_node_or_null("UI/ToolBar/Margin/HBox") as HBoxContainer
	if tool_row == null or tool_row.has_node("ToolButton_setzen"):
		return
	var tool_group := ButtonGroup.new()
	tool_group.allow_unpress = false
	for tool_def in TOOL_BAR_DEFINITIONS:
		var button := Button.new()
		button.name = "ToolButton_%s" % String(tool_def["id"])
		button.toggle_mode = true
		button.button_group = tool_group
		button.focus_mode = Control.FOCUS_NONE
		button.text = String(tool_def["label"])
		button.custom_minimum_size = Vector2(0.0, TOOL_BAR_BUTTON_HEIGHT)
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		EDITOR_TOOL_ICONS_SCRIPT.apply_icon(button, String(tool_def["icon"]))
		UI_LOCK_SCRIPT.set_normal_tip(button, "%s (%s): %s" % [String(tool_def["label"]), String(tool_def["key"]), String(tool_def["tip"])])
		button.set_meta("tool_bar_id", String(tool_def["id"]))
		button.pressed.connect(_on_tool_bar_button_pressed.bind(String(tool_def["id"])))
		tool_row.add_child(button)
	var separator := VSeparator.new()
	separator.name = "ToolSeparator"
	tool_row.add_child(separator)
	var options := HBoxContainer.new()
	options.name = "Options"
	options.add_theme_constant_override("separation", 8)
	options.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tool_row.add_child(options)

	var size_option := OptionButton.new()
	size_option.name = "BrushSizeOptionButton"
	UI_LOCK_SCRIPT.set_normal_tip(size_option, "Pinselgröße für Setzen, Löschen, Boden und Höhe.")
	options.add_child(size_option)

	var network_label := Label.new()
	network_label.name = "NetworkKindLabel"
	network_label.text = "Linie"
	options.add_child(network_label)
	var network_option := OptionButton.new()
	network_option.name = "NetworkKindOption"
	UI_LOCK_SCRIPT.set_normal_tip(network_option, "Linie ziehen statt einzeln zu setzen: Straße, Rohr, Mauer, Mauer mit Tor oder Klippe.")
	for entry in NETWORK_KIND_OPTIONS:
		network_option.add_item(String(entry[1]))
		network_option.set_item_metadata(network_option.item_count - 1, String(entry[0]))
	network_option.select(0)
	network_option.item_selected.connect(_on_network_kind_option_selected)
	options.add_child(network_option)

	var surface_label := Label.new()
	surface_label.name = "PaintSurfaceLabel"
	surface_label.text = "Oberfläche"
	options.add_child(surface_label)
	var paint_surface_option := OptionButton.new()
	paint_surface_option.name = "PaintSurfaceOption"
	UI_LOCK_SCRIPT.set_normal_tip(paint_surface_option, "Oberfläche, die mit Boden malen aufgetragen wird.")
	_fill_surface_options(paint_surface_option)
	paint_surface_option.item_selected.connect(_on_paint_surface_option_selected)
	options.add_child(paint_surface_option)

	var mode_option := OptionButton.new()
	mode_option.name = "HeightModeOption"
	UI_LOCK_SCRIPT.set_normal_tip(mode_option, "Höhenmodus: Anheben und Absenken ändern um eine Stufe, H=0 bis H=8 setzen eine genaue Höhe.")
	options.add_child(mode_option)
	_populate_height_mode_options(mode_option)
	mode_option.item_selected.connect(_on_height_mode_selected)
	var edge_option := OptionButton.new()
	edge_option.name = "HeightEdgeOption"
	UI_LOCK_SCRIPT.set_normal_tip(edge_option, "Kante: Hang ist eine begehbare Schräge, Klippe eine harte Kante, Keine blendet die Seitenteile aus.")
	options.add_child(edge_option)
	_populate_height_edge_options(edge_option)
	edge_option.item_selected.connect(_on_height_edge_selected)

	var sets_label := Label.new()
	sets_label.name = "SetsLabel"
	sets_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sets_label.clip_text = true
	sets_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	sets_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	options.add_child(sets_label)
	_refresh_tool_options()


func _fill_surface_options(option_button: OptionButton) -> void:
	option_button.clear()
	for entry in SURFACE_OPTIONS:
		option_button.add_item(String(entry[1]))
		option_button.set_item_metadata(option_button.item_count - 1, String(entry[0]))
	option_button.select(0)


func _get_tool_bar_button(tool_bar_id: String) -> Button:
	return get_node_or_null("UI/ToolBar/Margin/HBox/ToolButton_%s" % tool_bar_id) as Button


func _get_tool_options_node(node_name: String) -> Control:
	return get_node_or_null("UI/ToolBar/Margin/HBox/Options/%s" % node_name) as Control


func _get_network_kind_option() -> OptionButton:
	return _get_tool_options_node("NetworkKindOption") as OptionButton


func _get_paint_surface_option() -> OptionButton:
	return _get_tool_options_node("PaintSurfaceOption") as OptionButton


func _on_tool_bar_button_pressed(tool_bar_id: String) -> void:
	activate_tool_bar_tool(tool_bar_id)


## Tasten 1 bis 6 und die Knoepfe rufen dasselbe. Liefert false, wenn das Werkzeug gesperrt ist.
func activate_tool_bar_tool(tool_bar_id: String) -> bool:
	var locked: bool = _is_fixed_authored_layout() and tool_bar_id != "auswaehlen"
	if locked:
		_refresh_tool_buttons()
		return false
	match tool_bar_id:
		"setzen":
			return _activate_place_tool()
		"auswaehlen":
			return set_authoring_tool(AUTHORING_TOOL_SELECT)
		"drehen":
			return set_authoring_tool(AUTHORING_TOOL_ROTATE)
		"loeschen":
			return set_authoring_tool(AUTHORING_TOOL_ERASER)
		"boden":
			return _activate_surface_paint_tool()
		"hoehe":
			return set_authoring_tool(AUTHORING_TOOL_HEIGHT)
	return false


func _activate_place_tool() -> bool:
	_surface_paint_enabled = false
	if _selected_type_id.is_empty() and not _type_before_surface_paint.is_empty():
		_selected_type_id = _type_before_surface_paint
		_refresh_palette_selection_visual()
		_refresh_palette_workflow_controls()
		_refresh_palette_filter_controls()
	_type_before_surface_paint = ""
	var network_option := _get_network_kind_option()
	var kind: String = String(network_option.get_item_metadata(network_option.selected)) if network_option != null and network_option.selected >= 0 else ""
	if not kind.is_empty():
		return _activate_runtime_builder_network_tool(kind)
	_apply_tool_state(AUTHORING_TOOL_BRUSH)
	return true


func _activate_surface_paint_tool() -> bool:
	if not _selected_type_id.is_empty():
		_type_before_surface_paint = _selected_type_id
	_selected_type_id = ""
	_surface_paint_enabled = true
	_apply_tool_state(AUTHORING_TOOL_BRUSH)
	_refresh_palette_selection_visual()
	_refresh_palette_workflow_controls()
	_refresh_palette_filter_controls()
	return true


func _on_network_kind_option_selected(_index: int) -> void:
	if _network_drag_tool_enabled or (_brush_tool_enabled and not _surface_paint_enabled):
		_activate_place_tool()
	else:
		_refresh_tool_options()


func _on_paint_surface_option_selected(index: int) -> void:
	var option := _get_paint_surface_option()
	if option != null and index >= 0 and index < option.item_count:
		_paint_surface_type = String(option.get_item_metadata(index))
	_refresh_tool_options()


## Zeigt je Werkzeug nur die Optionen, die es braucht (ausgeblendet, nicht gesperrt).
func _refresh_tool_options() -> void:
	var active: String = _get_active_authoring_tool()
	var place_family: bool = active == AUTHORING_TOOL_NETWORK_DRAG or active == AUTHORING_TOOL_MARKER or active == AUTHORING_TOOL_PATROL or (active == AUTHORING_TOOL_BRUSH and not _surface_paint_enabled)
	var surface_mode: bool = active == AUTHORING_TOOL_BRUSH and _surface_paint_enabled
	var uses_brush_size: bool = (active == AUTHORING_TOOL_BRUSH) or active == AUTHORING_TOOL_ERASER or active == AUTHORING_TOOL_HEIGHT
	var visibility: Dictionary = {
		"BrushSizeOptionButton": uses_brush_size,
		"NetworkKindLabel": place_family,
		"NetworkKindOption": place_family,
		"PaintSurfaceLabel": surface_mode,
		"PaintSurfaceOption": surface_mode,
		"HeightModeOption": active == AUTHORING_TOOL_HEIGHT,
		"HeightEdgeOption": active == AUTHORING_TOOL_HEIGHT,
		"SetsLabel": place_family,
	}
	for node_name in visibility.keys():
		var node := _get_tool_options_node(String(node_name))
		if node != null:
			node.visible = bool(visibility[node_name])
	var network_option := _get_network_kind_option()
	if network_option != null and _network_drag_tool_enabled:
		for index in range(network_option.item_count):
			if String(network_option.get_item_metadata(index)) == _network_tool_kind and network_option.selected != index:
				network_option.select(index)
	var sets_label := _get_tool_options_node("SetsLabel") as Label
	if sets_label != null:
		sets_label.text = _build_sets_text(active)
	var edge_option := _get_height_edge_option_button()
	if edge_option != null:
		UI_LOCK_SCRIPT.set_locked(edge_option, _uses_explicit_hex_terrain(), "Auf Hexkarten gibt es Plateau und Rampe im Eigenschaftsfeld statt Kanten.")


func _build_sets_text(active: String) -> String:
	match active:
		AUTHORING_TOOL_MARKER:
			var marker_name: String = _selected_marker_id if not _selected_marker_id.is_empty() else "-"
			return "Setzt: Marker %s" % marker_name
		AUTHORING_TOOL_PATROL:
			return "Setzt: Wegpunkte %s" % _patrol_spawn_id
		AUTHORING_TOOL_NETWORK_DRAG:
			var network_option := _get_network_kind_option()
			var kind_text: String = network_option.get_item_text(network_option.selected) if network_option != null and network_option.selected >= 0 else _network_tool_kind
			return "Setzt: Linie (%s)" % kind_text
		AUTHORING_TOOL_BRUSH:
			var type_text: String = _get_palette_type_display_name(_selected_type_id)
			return "Setzt: %s" % type_text if not type_text.is_empty() else "Setzt: nichts gewählt"
	return ""


func _populate_height_mode_options(option_button: OptionButton) -> void:
	if option_button == null:
		return
	option_button.clear()
	option_button.add_item("Anheben")
	option_button.set_item_metadata(0, HEIGHT_TOOL_MODE_RAISE)
	option_button.add_item("Absenken")
	option_button.set_item_metadata(1, HEIGHT_TOOL_MODE_LOWER)
	option_button.add_item("H=0")
	option_button.set_item_metadata(2, HEIGHT_TOOL_MODE_SET_0)
	option_button.add_item("H=1")
	option_button.set_item_metadata(3, HEIGHT_TOOL_MODE_SET_1)
	option_button.add_item("H=2")
	option_button.set_item_metadata(4, HEIGHT_TOOL_MODE_SET_2)
	for level in range(3, TERRAIN_TILE_DATA_SCRIPT.MAX_HEIGHT_LEVEL + 1):
		option_button.add_item("H=%d" % level)
		option_button.set_item_metadata(option_button.item_count - 1, "set_%d" % level)
	for index in range(option_button.item_count):
		if String(option_button.get_item_metadata(index)) == _height_tool_mode:
			option_button.select(index)
			return
	option_button.select(0)


func _populate_height_edge_options(option_button: OptionButton) -> void:
	if option_button == null:
		return
	option_button.clear()
	option_button.add_item("Hang")
	option_button.set_item_metadata(0, TERRAIN_TILE_DATA_SCRIPT.EDGE_SLOPE)
	option_button.add_item("Klippe")
	option_button.set_item_metadata(1, TERRAIN_TILE_DATA_SCRIPT.EDGE_CLIFF)
	option_button.add_item("Keine")
	option_button.set_item_metadata(2, TERRAIN_TILE_DATA_SCRIPT.EDGE_NONE)
	for index in range(option_button.item_count):
		if String(option_button.get_item_metadata(index)) == _height_tool_edge_type:
			option_button.select(index)
			return
	option_button.select(0)


func _update_height_topbar_state() -> void:
	_refresh_tool_buttons()
	_refresh_tool_options()


func _clear_height_tool() -> void:
	_height_stroke_visited.clear()
	_hide_explicit_height_preview()
	_height_tool_enabled = false
	_update_height_topbar_state()


## Marker-Werkzeug setzen: configure fuer den Knopf im Markerfenster.
func _configure_tool_button(button: Button, label_text: String, tooltip: String) -> void:
	if button == null:
		return
	button.text = label_text
	UI_LOCK_SCRIPT.set_normal_tip(button, tooltip)


## E3: Die alte Schnellleiste mit den Kuerzel-Knoepfen entfaellt. activate_runtime_builder_tool bleibt als Schnittstelle.
func activate_runtime_builder_tool(tool_id: String) -> bool:
	var normalized_tool_id: String = tool_id.strip_edges().to_lower()
	var handled: bool = false
	match normalized_tool_id:
		"select":
			handled = set_authoring_tool(AUTHORING_TOOL_SELECT)
		"terrain":
			handled = _activate_runtime_builder_palette_brush(BUILDER_QUICK_TERRAIN_TYPE_ID)
		"road":
			handled = _activate_runtime_builder_palette_brush(BUILDER_QUICK_ROAD_TYPE_ID)
		"road_line":
			handled = _activate_runtime_builder_network_tool(NETWORK_KIND_ROAD)
		"rail_line":
			handled = _activate_runtime_builder_network_tool(NETWORK_KIND_RAIL)
		"pipe_line":
			handled = _activate_runtime_builder_network_tool(NETWORK_KIND_PIPE)
		"wall_line":
			handled = _activate_runtime_builder_network_tool(NETWORK_KIND_WALL)
		"wall_gate":
			handled = _activate_runtime_builder_network_tool(NETWORK_KIND_WALL_GATE)
		"cliff_line":
			handled = _activate_runtime_builder_network_tool(NETWORK_KIND_CLIFF)
		"asset":
			handled = _activate_runtime_builder_palette_brush(BUILDER_QUICK_ASSET_TYPE_ID)
		"factory":
			handled = _activate_runtime_builder_palette_brush(BUILDER_QUICK_FACTORY_TYPE_ID)
		"space_floor":
			handled = _activate_runtime_builder_palette_brush(BUILDER_QUICK_SPACE_FLOOR_TYPE_ID)
		"door_wall":
			handled = _activate_runtime_builder_palette_brush(BUILDER_QUICK_STATION_DOOR_WALL_TYPE_ID)
		"door_closed":
			handled = _activate_runtime_builder_palette_brush(BUILDER_QUICK_STATION_DOOR_CLOSED_TYPE_ID)
		"door_half":
			handled = _activate_runtime_builder_palette_brush(BUILDER_QUICK_STATION_DOOR_HALF_TYPE_ID)
		"door_open":
			handled = _activate_runtime_builder_palette_brush(BUILDER_QUICK_STATION_DOOR_OPEN_TYPE_ID)
		"erase":
			handled = set_authoring_tool(AUTHORING_TOOL_ERASER)
		"height":
			handled = set_authoring_tool(AUTHORING_TOOL_HEIGHT)
		"marker":
			handled = set_authoring_tool(AUTHORING_TOOL_MARKER)
		"patrol":
			handled = set_authoring_tool(AUTHORING_TOOL_PATROL)
		"rotate_left":
			handled = _rotate_selected_object(-90.0)
		"rotate_right":
			handled = _rotate_selected_object(90.0)
		_:
			handled = false
	if handled:
		_runtime_builder_status_text = _build_runtime_builder_status_text()
	else:
		_runtime_builder_status_text = "Werkzeug nicht verfügbar: %s" % normalized_tool_id
	_refresh_runtime_builder_workbench_controls()
	_refresh_authoring_status_controls()
	return handled


func _activate_runtime_builder_palette_brush(type_id: String) -> bool:
	var normalized_type_id: String = type_id.strip_edges().to_lower()
	if normalized_type_id.is_empty() or _tile_catalog == null or not _tile_catalog.has_type(normalized_type_id):
		return false
	if not bool(Dictionary(_tile_catalog.get_type(normalized_type_id)).get("palette_visible", true)):
		return false
	if not set_palette_type_for_authoring(normalized_type_id):
		return false
	if BUILDING_AUTHORING.supported(normalized_type_id):
		_building_feedback("Gebäude platzieren: freie, ebene Fläche anklicken.")
	return set_authoring_tool(AUTHORING_TOOL_BRUSH)


func _activate_runtime_builder_network_tool(kind: String) -> bool:
	var normalized_kind: String = kind.strip_edges().to_lower()
	if not _network_tool_kind_is_valid(normalized_kind):
		return false
	var default_type_id: String = String(_get_network_tool_definition(normalized_kind).get("default_type_id", "")).strip_edges().to_lower()
	if default_type_id.is_empty() or _tile_catalog == null or not _tile_catalog.has_type(default_type_id):
		return false
	_network_tool_kind = normalized_kind
	_selected_type_id = default_type_id
	_remember_palette_recent_type_id(default_type_id)
	_refresh_palette_selection_visual()
	_refresh_palette_workflow_controls()
	_refresh_palette_filter_controls()
	return set_authoring_tool(AUTHORING_TOOL_NETWORK_DRAG)


func _refresh_runtime_builder_workbench_controls() -> void:
	var rail := get_node_or_null("UI/%s" % RUNTIME_BUILDER_RAIL_NAME) as PanelContainer
	if rail == null:
		return
	var active_tool: String = _get_active_authoring_tool()
	for button in _get_runtime_builder_tool_buttons():
		if button == null or not button.toggle_mode:
			continue
		var tool_id: String = String(button.get_meta("builder_tool_id", "")).strip_edges().to_lower()
		button.button_pressed = _runtime_builder_button_is_active(tool_id, active_tool)


func _runtime_builder_button_is_active(tool_id: String, active_tool: String) -> bool:
	match tool_id:
		"select":
			return active_tool == AUTHORING_TOOL_SELECT
		"terrain":
			return active_tool == AUTHORING_TOOL_BRUSH and _selected_type_id == BUILDER_QUICK_TERRAIN_TYPE_ID
		"road":
			return active_tool == AUTHORING_TOOL_BRUSH and _selected_type_id == BUILDER_QUICK_ROAD_TYPE_ID
		"road_line":
			return active_tool == AUTHORING_TOOL_NETWORK_DRAG and _network_tool_kind == NETWORK_KIND_ROAD
		"rail_line":
			return active_tool == AUTHORING_TOOL_NETWORK_DRAG and _network_tool_kind == NETWORK_KIND_RAIL
		"pipe_line":
			return active_tool == AUTHORING_TOOL_NETWORK_DRAG and _network_tool_kind == NETWORK_KIND_PIPE
		"wall_line":
			return active_tool == AUTHORING_TOOL_NETWORK_DRAG and _network_tool_kind == NETWORK_KIND_WALL
		"wall_gate":
			return active_tool == AUTHORING_TOOL_NETWORK_DRAG and _network_tool_kind == NETWORK_KIND_WALL_GATE
		"cliff_line":
			return active_tool == AUTHORING_TOOL_NETWORK_DRAG and _network_tool_kind == NETWORK_KIND_CLIFF
		"asset":
			return active_tool == AUTHORING_TOOL_BRUSH and _selected_type_id == BUILDER_QUICK_ASSET_TYPE_ID
		"factory":
			return active_tool == AUTHORING_TOOL_BRUSH and _selected_type_id == BUILDER_QUICK_FACTORY_TYPE_ID
		"space_floor":
			return active_tool == AUTHORING_TOOL_BRUSH and _selected_type_id == BUILDER_QUICK_SPACE_FLOOR_TYPE_ID
		"door_wall":
			return active_tool == AUTHORING_TOOL_BRUSH and _selected_type_id == BUILDER_QUICK_STATION_DOOR_WALL_TYPE_ID
		"door_closed":
			return active_tool == AUTHORING_TOOL_BRUSH and _selected_type_id == BUILDER_QUICK_STATION_DOOR_CLOSED_TYPE_ID
		"door_half":
			return active_tool == AUTHORING_TOOL_BRUSH and _selected_type_id == BUILDER_QUICK_STATION_DOOR_HALF_TYPE_ID
		"door_open":
			return active_tool == AUTHORING_TOOL_BRUSH and _selected_type_id == BUILDER_QUICK_STATION_DOOR_OPEN_TYPE_ID
		"erase":
			return active_tool == AUTHORING_TOOL_ERASER
		"height":
			return active_tool == AUTHORING_TOOL_HEIGHT
		"marker":
			return active_tool == AUTHORING_TOOL_MARKER
		"patrol":
			return active_tool == AUTHORING_TOOL_PATROL
	return false


func _get_runtime_builder_tool_buttons() -> Array[Button]:
	var buttons: Array[Button] = []
	var tools := get_node_or_null("UI/%s/Margin/Tools" % RUNTIME_BUILDER_RAIL_NAME) as VBoxContainer
	if tools == null:
		return buttons
	for child in tools.get_children():
		var button := child as Button
		if button != null and button.has_meta("builder_tool_id"):
			buttons.append(button)
	return buttons


func _build_runtime_builder_status_text() -> String:
	var selected_label: String = _get_palette_type_display_name(_selected_type_id)
	if selected_label.is_empty():
		selected_label = "-"
	return "Tool %s | Asset %s" % [_format_option_label(_get_active_authoring_tool()), selected_label]


func _build_runtime_builder_workbench_snapshot() -> Dictionary:
	var rail := get_node_or_null("UI/%s" % RUNTIME_BUILDER_RAIL_NAME) as PanelContainer
	var palette_panel := get_node_or_null("UI/PalettePanel") as Control
	var tool_ids: PackedStringArray = PackedStringArray()
	for button in _get_runtime_builder_tool_buttons():
		tool_ids.append(String(button.get_meta("builder_tool_id", "")))
	return {
		"enabled": rail != null,
		"rail_visible": false,
		"entry_scene_path": RUNTIME_BUILDER_ENTRY_SCENE_PATH,
		"runtime_editor_scene_path": RUNTIME_MAP_EDITOR_SCENE_PATH,
		"runs_from_f6_workbench": true,
		"ui_sets_gameplay_truth": false,
		"tool_ids": tool_ids,
		"tool_count": tool_ids.size(),
		"rail_width": RUNTIME_BUILDER_RAIL_WIDTH,
		"palette_panel_offset_left": palette_panel.offset_left if palette_panel != null else 0.0,
		"palette_panel_offset_right": palette_panel.offset_right if palette_panel != null else 0.0,
		"active_tool": _get_active_authoring_tool(),
		"selected_type_id": _selected_type_id,
		"quick_terrain_type_id": BUILDER_QUICK_TERRAIN_TYPE_ID,
		"quick_road_type_id": BUILDER_QUICK_ROAD_TYPE_ID,
		"quick_asset_type_id": BUILDER_QUICK_ASSET_TYPE_ID,
		"quick_factory_type_id": BUILDER_QUICK_FACTORY_TYPE_ID,
		"quick_space_floor_type_id": BUILDER_QUICK_SPACE_FLOOR_TYPE_ID,
		"quick_station_door_wall_type_id": BUILDER_QUICK_STATION_DOOR_WALL_TYPE_ID,
		"quick_station_door_closed_type_id": BUILDER_QUICK_STATION_DOOR_CLOSED_TYPE_ID,
		"quick_station_door_half_type_id": BUILDER_QUICK_STATION_DOOR_HALF_TYPE_ID,
		"quick_station_door_open_type_id": BUILDER_QUICK_STATION_DOOR_OPEN_TYPE_ID,
		"network": _build_network_drag_tool_snapshot(),
		"network_drag_preview": _build_network_drag_preview_summary(),
		"station_doors": _build_station_door_authoring_snapshot(),
		"status": _runtime_builder_status_text,
	}


func apply_runtime_network_path_for_authoring(kind: String, start_grid: Vector2i, end_grid: Vector2i) -> bool:
	var normalized_kind: String = kind.strip_edges().to_lower()
	if not _network_tool_kind_is_valid(normalized_kind):
		return false
	_network_tool_kind = normalized_kind
	var path: Array[Vector2i] = _build_network_drag_path(start_grid, end_grid)
	var applied: bool = _apply_network_path(normalized_kind, path)
	if applied:
		_clear_network_drag_preview()
	return applied


func preview_runtime_network_path_for_authoring(kind: String, start_grid: Vector2i, end_grid: Vector2i) -> bool:
	var normalized_kind: String = kind.strip_edges().to_lower()
	if not _network_tool_kind_is_valid(normalized_kind) or _terrain_map_data == null:
		return false
	if _terrain_map_data.call("get_tile_at_grid", start_grid) == null or _terrain_map_data.call("get_tile_at_grid", end_grid) == null:
		return false
	_network_tool_kind = normalized_kind
	_network_drag_tool_enabled = true
	_is_network_dragging = true
	_network_drag_start_grid = start_grid
	_network_drag_current_grid = end_grid
	_network_drag_preview_path = _build_network_drag_path(start_grid, end_grid)
	_set_selected_grid_position(end_grid)
	_queue_hover_preview_hide()
	_sync_network_drag_preview_to_primary_view()
	_queue_editor_ui_refresh(EDITOR_UI_REFRESH_SELECTION | EDITOR_UI_REFRESH_PROPERTIES | EDITOR_UI_REFRESH_TOOL_STATE)
	_refresh_runtime_builder_workbench_controls()
	return true


func clear_runtime_network_preview_for_authoring() -> void:
	_clear_network_drag_preview()


func _begin_network_drag_at_world_position(world_position: Vector2) -> bool:
	if _terrain_registry == null or _terrain_map_data == null:
		return false
	var grid_position: Vector2i = _terrain_registry.world_to_grid(world_position)
	if _terrain_map_data.call("get_tile_at_grid", grid_position) == null:
		return false
	_is_network_dragging = true
	_network_drag_start_grid = grid_position
	_network_drag_current_grid = grid_position
	_network_drag_preview_path = _build_network_drag_path(grid_position, grid_position)
	_set_selected_grid_position(grid_position)
	_queue_editor_ui_refresh(EDITOR_UI_REFRESH_SELECTION | EDITOR_UI_REFRESH_PROPERTIES)
	_queue_hover_preview_hide()
	_sync_network_drag_preview_to_primary_view()
	return true


func _update_network_drag_preview_at_world_position(world_position: Vector2) -> bool:
	if not _is_network_dragging or _terrain_registry == null:
		return false
	var grid_position: Vector2i = _terrain_registry.world_to_grid(world_position)
	if _terrain_map_data == null or _terrain_map_data.call("get_tile_at_grid", grid_position) == null:
		return false
	_network_drag_current_grid = grid_position
	_network_drag_preview_path = _build_network_drag_path(_network_drag_start_grid, grid_position)
	_set_selected_grid_position(grid_position)
	_queue_editor_ui_refresh(EDITOR_UI_REFRESH_SELECTION | EDITOR_UI_REFRESH_PROPERTIES)
	_queue_hover_preview_hide()
	_sync_network_drag_preview_to_primary_view()
	return true


func _finish_network_drag_at_world_position(world_position: Vector2) -> bool:
	if not _is_network_dragging:
		return false
	_update_network_drag_preview_at_world_position(world_position)
	var path: Array[Vector2i] = []
	for grid_variant in _network_drag_preview_path:
		path.append(Vector2i(grid_variant))
	_clear_network_drag_preview()
	if path.is_empty():
		return false
	return _apply_network_path(_network_tool_kind, path)


func _clear_network_drag_preview() -> void:
	_is_network_dragging = false
	_network_drag_start_grid = Vector2i(-1, -1)
	_network_drag_current_grid = Vector2i(-1, -1)
	_network_drag_preview_path.clear()
	_sync_network_drag_preview_to_primary_view()


func _build_network_drag_path(start_grid: Vector2i, end_grid: Vector2i) -> Array[Vector2i]:
	var path: Array[Vector2i] = []
	if start_grid == Vector2i(-1, -1) or end_grid == Vector2i(-1, -1):
		return path
	var current := Vector2i(start_grid)
	_append_network_path_grid(path, current)
	var delta: Vector2i = end_grid - start_grid
	var horizontal_first: bool = abs(delta.x) >= abs(delta.y)
	if horizontal_first:
		current = _walk_network_axis(path, current, Vector2i(_network_axis_sign(delta.x), 0), abs(delta.x))
		current = _walk_network_axis(path, current, Vector2i(0, _network_axis_sign(delta.y)), abs(delta.y))
	else:
		current = _walk_network_axis(path, current, Vector2i(0, _network_axis_sign(delta.y)), abs(delta.y))
		current = _walk_network_axis(path, current, Vector2i(_network_axis_sign(delta.x), 0), abs(delta.x))
	return path


func _network_axis_sign(value: int) -> int:
	if value > 0:
		return 1
	if value < 0:
		return -1
	return 0


func _walk_network_axis(path: Array[Vector2i], start_grid: Vector2i, step: Vector2i, count: int) -> Vector2i:
	var current := Vector2i(start_grid)
	if step == Vector2i.ZERO:
		return current
	for _index in range(count):
		current += step
		_append_network_path_grid(path, current)
	return current


func _append_network_path_grid(path: Array[Vector2i], grid_position: Vector2i) -> void:
	if path.is_empty() or Vector2i(path[path.size() - 1]) != grid_position:
		path.append(grid_position)


func _apply_network_path(kind: String, path: Array[Vector2i]) -> bool:
	if _reject_fixed_authored_layout_edit():
		return false
	var normalized_kind: String = kind.strip_edges().to_lower()
	if path.is_empty() or not _network_tool_kind_is_valid(normalized_kind) or _terrain_map_data == null:
		return false
	if normalized_kind == NETWORK_KIND_WALL_GATE:
		return _apply_wall_gate_path(path)
	var candidate_lookup: Dictionary = _build_network_candidate_lookup(normalized_kind, path)
	var candidate_grids: Array[Vector2i] = _sort_grid_lookup_keys(candidate_lookup)
	if candidate_grids.is_empty():
		return false

	var changed_grids: Array[Vector2i] = []
	var owns_undo_transaction: bool = _ensure_undo_transaction("network_drag_%s" % normalized_kind)
	for grid_position in candidate_grids:
		var tile_data = _terrain_map_data.call("get_tile_at_grid", grid_position)
		if tile_data == null:
			continue
		var connection_mask: int = _build_network_connection_mask(grid_position, normalized_kind, candidate_lookup)
		var piece: Dictionary = _resolve_network_piece_for_mask(normalized_kind, connection_mask)
		if _apply_network_piece_to_tile(tile_data, piece):
			changed_grids.append(grid_position)
			_refresh_tile_visual(tile_data, false)
	if changed_grids.is_empty():
		if owns_undo_transaction:
			cancel_empty_undo_transaction()
		_last_network_apply_snapshot = _build_network_apply_snapshot(normalized_kind, path, changed_grids, candidate_grids)
		return false

	_refresh_dirty_visual_neighborhoods(changed_grids)
	if owns_undo_transaction:
		commit_undo_transaction()
	_mark_dirty(true)
	_set_selected_grid_position(Vector2i(path[path.size() - 1]))
	_last_network_apply_snapshot = _build_network_apply_snapshot(normalized_kind, path, changed_grids, candidate_grids)
	_notice_closed_shops_after_tile_change(changed_grids) # ED5 Nacharbeit: Mauer hinter der Tuer schneidet den Laden ab
	_queue_editor_ui_refresh(EDITOR_UI_REFRESH_SELECTION | EDITOR_UI_REFRESH_PROPERTIES | EDITOR_UI_REFRESH_TOOL_STATE)
	return true


func _apply_wall_gate_path(path: Array[Vector2i]) -> bool:
	var gate: Dictionary = WALL_GATE_AUTHORING.plan(_terrain_map_data, path, _building_owns_grid, _terrain_registry.world_to_grid)
	if not gate.get("ok",false):
		_set_marker_feedback(String(gate.message))
		return false
	var candidate_lookup: Dictionary = _build_network_candidate_lookup(NETWORK_KIND_WALL, path)
	var candidates: Array[Vector2i] = _sort_grid_lookup_keys(candidate_lookup)
	var changes: Array = []
	# Catalog application happens on detached tiles first. No partial wall can
	# survive a rejected object, building, missing asset or existing binding.
	for grid: Vector2i in candidates:
		var source = _terrain_map_data.get_tile_at_grid(grid)
		if source == null or _building_owns_grid(grid) or (not path.has(grid) and not WALL_GATE_AUTHORING.is_wall(source)):
			_set_marker_feedback("Eine benachbarte Belegung verhindert den Maueranschluss.")
			return false
		var tile = TERRAIN_TILE_DATA_SCRIPT.from_dict(source.to_dict())
		var piece: Dictionary = _resolve_network_piece_for_mask(NETWORK_KIND_WALL, _build_network_connection_mask(grid, NETWORK_KIND_WALL, candidate_lookup))
		if grid == gate.frame or grid == gate.leaf:
			if WALL_GATE_AUTHORING.is_wall(tile):
				if not _tile_catalog.apply_type_to_tile(tile,"modular_floor"): return false
			piece = {"type_id":WALL_GATE_AUTHORING.FRAME if grid == gate.frame else WALL_GATE_AUTHORING.LEAF,"rotation_degrees":gate.rotation_degrees}
		if not _tile_catalog.apply_type_to_tile(tile,String(piece.type_id)): return false
		# ED5 Nacharbeit: wie beim Pinsel bleibt die Tuer eines Ladens frei (kein Objekt, nicht unbegehbar)
		if not BUILDING_AUTHORING.door_shop_id(_terrain_map_data, grid).is_empty() and (not bool(tile.walkable) or (tile.object_type_id is String and not String(tile.object_type_id).strip_edges().is_empty())):
			_set_marker_feedback(SHOP_DOOR_NOTICE)
			_building_feedback(SHOP_DOOR_NOTICE)
			_set_status_note(SHOP_DOOR_NOTICE)
			return false
		tile.object_rotation_degrees = float(piece.rotation_degrees)
		changes.append({"grid_position":grid,"tile_dict":tile.to_dict()})
	var scenario = _ensure_mission_scenario()
	var vertical: Dictionary = Dictionary(scenario.get("vertical_slice")).duplicate(true)
	var points: Array = Array(vertical.get("interaction_points",[])).duplicate(true)
	for point: Dictionary in points:
		if String(point.get("marker_id","")) == gate.marker_id or String(point.get("interaction_id","")) == gate.marker_id:
			_set_marker_feedback("Diese Torkennung wird bereits von einer Interaktion verwendet.")
			return false
	var binding := {"interaction_id":gate.marker_id,"display_name":"Tor","interaction_type":"door",
		"marker_id":gate.marker_id,"required_order":"breach","duration_seconds":2.0,"radius_world":128.0,
		"required_team":"team_alpha","required_state":String(gate.marker_id)+"_opened","door_cells":gate.door_cells.duplicate(true)}
	begin_undo_transaction("wall_and_gate")
	_active_undo_transaction["wall_gate_before"] = _capture_wall_gate_authoring(String(gate.marker_id))
	for grid: Vector2i in candidates: _store_undo_state(_terrain_map_data.get_tile_at_grid(grid))
	_restore_tile_from_undo_state({"tile_states":changes})
	_terrain_map_data.set_marker(String(gate.marker_id),"interaction_door",_terrain_map_data.get_tile_at_grid(gate.leaf).world_position,{"name":"Tor"})
	points.append(binding)
	vertical["interaction_points"] = points
	if not vertical.has("contract_version"): vertical["contract_version"] = 1
	scenario.set("vertical_slice",vertical)
	_mark_scenario_dirty(true)
	_selected_marker_id = String(gate.marker_id)
	for grid: Vector2i in candidates: _refresh_tile_visual(_terrain_map_data.get_tile_at_grid(grid),false)
	_refresh_dirty_visual_neighborhoods(candidates)
	_refresh_marker_overlay()
	_refresh_marker_editor_controls()
	_refresh_mission_authoring_controls()
	commit_undo_transaction()
	_mark_dirty(true)
	_set_selected_grid_position(path.back())
	_last_network_apply_snapshot = _build_network_apply_snapshot(NETWORK_KIND_WALL_GATE,path,candidates,candidates)
	_set_marker_feedback("Mauer und Tor erstellt. Karte und Szenario speichern.")
	_notice_closed_shops_after_tile_change(candidates)
	_queue_editor_ui_refresh(EDITOR_UI_REFRESH_SELECTION | EDITOR_UI_REFRESH_PROPERTIES | EDITOR_UI_REFRESH_TOOL_STATE)
	return true


func _capture_wall_gate_authoring(marker_id: String) -> Dictionary:
	var bindings: Array = []
	if _mission_scenario != null:
		for point: Dictionary in Array(Dictionary(_mission_scenario.get("vertical_slice")).get("interaction_points",[])):
			if String(point.get("marker_id","")) == marker_id: bindings.append(point.duplicate(true))
	return {"marker_id":marker_id,"marker":_terrain_map_data.get_marker_record(marker_id),"bindings":bindings}


func _restore_wall_gate_authoring(state: Dictionary) -> void:
	var marker_id := String(state.marker_id)
	var marker: Dictionary = state.marker
	_terrain_map_data.remove_marker(marker_id)
	if not marker.is_empty(): _terrain_map_data.set_marker(marker_id,String(marker.marker_type_id),Vector2(marker.position),marker)
	var scenario = _ensure_mission_scenario()
	var vertical: Dictionary = Dictionary(scenario.get("vertical_slice")).duplicate(true)
	var retained: Array = []
	for point: Dictionary in Array(vertical.get("interaction_points",[])):
		if String(point.get("marker_id","")) != marker_id: retained.append(point.duplicate(true))
	retained.append_array(Array(state.bindings).duplicate(true))
	vertical["interaction_points"] = retained
	scenario.set("vertical_slice",vertical)
	_mark_scenario_dirty(true)
	if _selected_marker_id == marker_id and marker.is_empty(): _selected_marker_id = ""
	_refresh_marker_overlay()
	_refresh_marker_editor_controls()
	_refresh_mission_authoring_controls()


func _apply_network_piece_to_tile(tile_data, piece: Dictionary) -> bool:
	if tile_data!=null and _building_owns_grid(Vector2i(tile_data.grid_position)): return false
	if _reject_fixed_authored_layout_edit():
		return false
	if tile_data == null or piece.is_empty() or _tile_catalog == null:
		return false
	var type_id: String = String(piece.get("type_id", "")).strip_edges().to_lower()
	if type_id.is_empty() or not _tile_catalog.has_type(type_id):
		return false
	if type_id.begins_with("cliff_") and not BUILDING_AUTHORING.height_locked_shop_id(_terrain_map_data, Vector2i(tile_data.grid_position)).is_empty():
		_building_feedback(SHOP_HEIGHT_LOCKED_NOTICE)
		return false
	if _door_rejects_type(tile_data, type_id):
		return false
	var rotation_degrees: float = fposmod(float(piece.get("rotation_degrees", 0.0)), 360.0)
	var placement_layer: String = _get_catalog_placement_layer(type_id)
	var current_layer_type: String = String(tile_data.object_type_id).strip_edges().to_lower() if placement_layer == "object" else String(tile_data.type_id).strip_edges().to_lower()
	var next_scale: float = _placement_object_scale if _network_piece_uses_object_scale(type_id) else float(tile_data.object_scale)
	var already_matches: bool = (
		current_layer_type == type_id
		and absf(wrapf(float(tile_data.object_rotation_degrees) - rotation_degrees, -180.0, 180.0)) <= 0.001
		and (not _network_piece_uses_object_scale(type_id) or absf(float(tile_data.object_scale) - next_scale) <= 0.001)
	)
	if already_matches:
		return false
	_store_undo_state(tile_data)
	if not _tile_catalog.apply_type_to_tile(tile_data, type_id):
		return false
	tile_data.object_rotation_degrees = rotation_degrees
	if _network_piece_uses_object_scale(type_id):
		tile_data.object_scale = next_scale
	return true


func _build_network_candidate_lookup(kind: String, path: Array[Vector2i]) -> Dictionary:
	var candidate_lookup: Dictionary = {}
	if _terrain_map_data == null:
		return candidate_lookup
	var normalized_kind: String = kind.strip_edges().to_lower()
	for path_grid in path:
		var grid_position := Vector2i(path_grid)
		if _terrain_map_data.call("get_tile_at_grid", grid_position) == null:
			continue
		candidate_lookup[grid_position] = true
		for offset in _get_network_neighbor_offsets():
			var neighbor_grid: Vector2i = grid_position + offset
			var neighbor_tile = _terrain_map_data.call("get_tile_at_grid", neighbor_grid)
			if _tile_matches_network_kind(neighbor_tile, normalized_kind):
				candidate_lookup[neighbor_grid] = true
	return candidate_lookup


func _build_network_connection_mask(grid_position: Vector2i, kind: String, candidate_lookup: Dictionary) -> int:
	var mask: int = 0
	var direction_entries: Array = [
		[Vector2i(0, -1), NETWORK_DIR_N],
		[Vector2i(1, 0), NETWORK_DIR_E],
		[Vector2i(0, 1), NETWORK_DIR_S],
		[Vector2i(-1, 0), NETWORK_DIR_W],
	]
	for entry in direction_entries:
		var neighbor_grid: Vector2i = grid_position + Vector2i(entry[0])
		var neighbor_tile = _terrain_map_data.call("get_tile_at_grid", neighbor_grid) if _terrain_map_data != null else null
		if candidate_lookup.has(neighbor_grid) or _tile_matches_network_kind(neighbor_tile, kind):
			mask = mask | int(entry[1])
	return mask


func _resolve_network_piece_for_mask(kind: String, mask: int) -> Dictionary:
	var definition: Dictionary = _get_network_tool_definition(kind)
	var connection_count: int = _count_network_mask_dirs(mask)
	var piece_key: String = "straight"
	if connection_count <= 1:
		piece_key = "end" if definition.has("end") and connection_count == 1 else "straight"
	elif connection_count == 2:
		piece_key = "straight" if _network_mask_has_opposite_pair(mask) else "corner"
	elif connection_count == 3:
		piece_key = "split" if definition.has("split") else "straight"
	else:
		piece_key = "cross" if definition.has("cross") else "straight"
	if not definition.has(piece_key):
		piece_key = "straight"
	var type_id: String = String(definition.get(piece_key, definition.get("default_type_id", ""))).strip_edges().to_lower()
	if _tile_catalog != null and not _tile_catalog.has_type(type_id):
		type_id = String(definition.get("default_type_id", "")).strip_edges().to_lower()
	return {
		"type_id": type_id,
		"piece_key": piece_key,
		"rotation_degrees": _resolve_network_piece_rotation_degrees(piece_key, mask),
	}


func _resolve_network_piece_rotation_degrees(piece_key: String, mask: int) -> float:
	match piece_key:
		"straight":
			return 90.0 if (mask & (NETWORK_DIR_E | NETWORK_DIR_W)) != 0 and (mask & (NETWORK_DIR_N | NETWORK_DIR_S)) == 0 else 0.0
		"end":
			return _network_direction_rotation_degrees(_first_network_mask_dir(mask))
		"corner":
			if (mask & NETWORK_DIR_N) != 0 and (mask & NETWORK_DIR_E) != 0:
				return 0.0
			if (mask & NETWORK_DIR_E) != 0 and (mask & NETWORK_DIR_S) != 0:
				return 90.0
			if (mask & NETWORK_DIR_S) != 0 and (mask & NETWORK_DIR_W) != 0:
				return 180.0
			if (mask & NETWORK_DIR_W) != 0 and (mask & NETWORK_DIR_N) != 0:
				return 270.0
		"split":
			return _network_direction_rotation_degrees(_missing_network_mask_dir(mask))
	return 0.0


func _get_network_tool_definition(kind: String) -> Dictionary:
	match kind.strip_edges().to_lower():
		NETWORK_KIND_ROAD:
			return {
				"default_type_id": "spacekit_terrain_road_straight",
				"straight": "spacekit_terrain_road_straight",
				"corner": "spacekit_terrain_road_corner",
				"end": "spacekit_terrain_road_end",
				"split": "spacekit_terrain_road_split",
				"cross": "spacekit_terrain_road_cross",
			}
		NETWORK_KIND_RAIL:
			return {
				"default_type_id": "spacekit_rail",
				"straight": "spacekit_rail",
				"corner": "spacekit_rail_corner",
				"end": "spacekit_rail_end",
				"split": "spacekit_rail_middle",
				"cross": "spacekit_rail_middle",
			}
		NETWORK_KIND_PIPE:
			return {
				"default_type_id": "spacekit_pipe_straight",
				"straight": "spacekit_pipe_straight",
				"corner": "spacekit_pipe_corner",
				"end": "spacekit_pipe_end",
				"split": "spacekit_pipe_split",
				"cross": "spacekit_pipe_cross",
			}
		NETWORK_KIND_WALL, NETWORK_KIND_WALL_GATE:
			return {
				"default_type_id": "modular_wall",
				"straight": "modular_wall",
				"corner": "modular_wall_corner",
			}
		NETWORK_KIND_CLIFF:
			return {
				"default_type_id": "cliff_straight_se",
				"straight": "cliff_straight_se",
				"corner": "cliff_corner_se",
			}
	return {}


func _network_tool_kind_is_valid(kind: String) -> bool:
	return [
		NETWORK_KIND_ROAD,
		NETWORK_KIND_RAIL,
		NETWORK_KIND_PIPE,
		NETWORK_KIND_WALL,
		NETWORK_KIND_WALL_GATE,
		NETWORK_KIND_CLIFF,
	].has(kind.strip_edges().to_lower())


func _tile_matches_network_kind(tile_data, kind: String) -> bool:
	if tile_data == null:
		return false
	var type_id: String = String(tile_data.type_id).strip_edges().to_lower() if tile_data.type_id is String else ""
	var object_type_id: String = String(tile_data.object_type_id).strip_edges().to_lower() if tile_data.object_type_id is String else ""
	match kind.strip_edges().to_lower():
		NETWORK_KIND_ROAD:
			return type_id.begins_with("spacekit_terrain_road_")
		NETWORK_KIND_RAIL:
			return object_type_id.begins_with("spacekit_rail") or type_id.begins_with("spacekit_rail")
		NETWORK_KIND_PIPE:
			return object_type_id.begins_with("spacekit_pipe") or type_id.begins_with("spacekit_pipe")
		NETWORK_KIND_WALL, NETWORK_KIND_WALL_GATE:
			return type_id.begins_with("modular_wall") or type_id.begins_with("wall_") or type_id.begins_with("station_wall") or object_type_id.begins_with("modular_wall") or object_type_id.begins_with("station_wall")
		NETWORK_KIND_CLIFF:
			return type_id.begins_with("cliff_")
	return false


func _network_piece_uses_object_scale(type_id: String) -> bool:
	return _palette_type_uses_object_scale(type_id) or type_id.strip_edges().to_lower().begins_with("spacekit_terrain_road_")


func _get_network_neighbor_offsets() -> Array[Vector2i]:
	return [
		Vector2i(0, -1),
		Vector2i(1, 0),
		Vector2i(0, 1),
		Vector2i(-1, 0),
	]


func _get_catalog_placement_layer(type_id: String) -> String:
	if _tile_catalog == null or not _tile_catalog.has_type(type_id):
		return "terrain"
	return String(Dictionary(_tile_catalog.get_type(type_id)).get("placement_layer", "terrain")).strip_edges().to_lower()


func _count_network_mask_dirs(mask: int) -> int:
	var count: int = 0
	for direction in [NETWORK_DIR_N, NETWORK_DIR_E, NETWORK_DIR_S, NETWORK_DIR_W]:
		if (mask & direction) != 0:
			count += 1
	return count


func _network_mask_has_opposite_pair(mask: int) -> bool:
	return ((mask & NETWORK_DIR_N) != 0 and (mask & NETWORK_DIR_S) != 0) or ((mask & NETWORK_DIR_E) != 0 and (mask & NETWORK_DIR_W) != 0)


func _first_network_mask_dir(mask: int) -> int:
	for direction in [NETWORK_DIR_N, NETWORK_DIR_E, NETWORK_DIR_S, NETWORK_DIR_W]:
		if (mask & direction) != 0:
			return direction
	return NETWORK_DIR_N


func _missing_network_mask_dir(mask: int) -> int:
	for direction in [NETWORK_DIR_N, NETWORK_DIR_E, NETWORK_DIR_S, NETWORK_DIR_W]:
		if (mask & direction) == 0:
			return direction
	return NETWORK_DIR_N


func _network_direction_rotation_degrees(direction: int) -> float:
	match direction:
		NETWORK_DIR_N:
			return 0.0
		NETWORK_DIR_E:
			return 90.0
		NETWORK_DIR_S:
			return 180.0
		NETWORK_DIR_W:
			return 270.0
	return 0.0


func _build_network_piece_snapshots(kind: String, grids: Array[Vector2i], candidate_lookup: Dictionary) -> Array:
	var pieces: Array = []
	var normalized_kind: String = kind.strip_edges().to_lower()
	for grid_position in grids:
		var connection_mask: int = _build_network_connection_mask(grid_position, normalized_kind, candidate_lookup)
		var piece: Dictionary = _resolve_network_piece_for_mask(normalized_kind, connection_mask)
		pieces.append({
			"grid": grid_position,
			"kind": normalized_kind,
			"connection_mask": connection_mask,
			"connections": _network_mask_to_direction_labels(connection_mask),
			"piece_key": String(piece.get("piece_key", "")),
			"type_id": String(piece.get("type_id", "")),
			"rotation_degrees": fposmod(float(piece.get("rotation_degrees", 0.0)), 360.0),
			"ui_sets_gameplay_truth": false,
		})
	return pieces


func _network_mask_to_direction_labels(mask: int) -> PackedStringArray:
	var labels := PackedStringArray()
	for entry in [[NETWORK_DIR_N, "N"], [NETWORK_DIR_E, "E"], [NETWORK_DIR_S, "S"], [NETWORK_DIR_W, "W"]]:
		if (mask & int(entry[0])) != 0:
			labels.append(String(entry[1]))
	return labels


func _build_network_drag_tool_snapshot() -> Dictionary:
	var definitions: Dictionary = {}
	for kind in [NETWORK_KIND_ROAD, NETWORK_KIND_RAIL, NETWORK_KIND_PIPE, NETWORK_KIND_WALL, NETWORK_KIND_WALL_GATE, NETWORK_KIND_CLIFF]:
		var definition: Dictionary = _get_network_tool_definition(kind)
		var available: bool = true
		for key in definition.keys():
			if String(key) == "default_type_id":
				continue
			var type_id: String = String(definition.get(key, "")).strip_edges().to_lower()
			if type_id.is_empty() or _tile_catalog == null or not _tile_catalog.has_type(type_id):
				available = false
		definitions[kind] = {
			"available": available,
			"definition": definition,
		}
	return {
		"enabled": _network_drag_tool_enabled,
		"kind": _network_tool_kind,
		"is_dragging": _is_network_dragging,
		"start_grid": _network_drag_start_grid,
		"current_grid": _network_drag_current_grid,
		"preview_path": _network_drag_preview_path.duplicate(),
		"preview_count": _network_drag_preview_path.size(),
		"preview_summary": _build_network_drag_preview_summary(),
		"definitions": definitions,
		"last_apply": _last_network_apply_snapshot.duplicate(true),
		"scale_correctable_prefixes": PackedStringArray(["factory_", "spacekit_", "station_set_", "modular_", "wall_", "cliff_"]),
	}


func _build_network_drag_preview_summary() -> Dictionary:
	var visual_preview: Dictionary = _build_network_drag_visual_preview_snapshot()
	var path_piece_snapshots: Array = Array(visual_preview.get("path_pieces", []))
	return {
		"active": _network_drag_tool_enabled,
		"dragging": _is_network_dragging,
		"kind": _network_tool_kind,
		"start_grid": _network_drag_start_grid,
		"current_grid": _network_drag_current_grid,
		"path_count": _network_drag_preview_path.size(),
		"path": _network_drag_preview_path.duplicate(),
		"visual_preview": visual_preview,
		"visual_active": bool(visual_preview.get("active", false)),
		"visual_segment_count": int(visual_preview.get("segment_count", 0)),
		"handle_count": int(visual_preview.get("handle_count", 0)),
		"segment_label_count": int(visual_preview.get("segment_label_count", 0)),
		"handles": Array(visual_preview.get("handles", [])).duplicate(true),
		"segment_labels": Array(visual_preview.get("segment_labels", [])).duplicate(true),
		"auto_snapping": {
			"enabled": path_piece_snapshots.size() > 0,
			"kind": _network_tool_kind,
			"piece_count": path_piece_snapshots.size(),
			"path_pieces": path_piece_snapshots.duplicate(true),
			"ui_sets_gameplay_truth": false,
		},
		"ui_sets_gameplay_truth": false,
		"label": "%s line: %d tiles" % [_network_tool_kind.capitalize(), _network_drag_preview_path.size()],
	}


func _build_network_drag_visual_preview_snapshot() -> Dictionary:
	var path: Array = []
	var segments: Array = []
	var handles: Array = []
	var segment_labels: Array = []
	var path_grids: Array[Vector2i] = []
	for grid_variant in _network_drag_preview_path:
		var grid_position := Vector2i(grid_variant)
		path_grids.append(grid_position)
		var tile_data = _terrain_map_data.call("get_tile_at_grid", grid_position) if _terrain_map_data != null else null
		var world_position: Vector2 = Vector2(tile_data.world_position) if tile_data != null else Vector2.ZERO
		path.append({
			"grid": grid_position,
			"world_position": world_position,
		})
	handles = _build_network_drag_preview_handles(path)
	for index in range(1, path.size()):
		var previous: Dictionary = Dictionary(path[index - 1])
		var current: Dictionary = Dictionary(path[index])
		var from_grid := Vector2i(previous.get("grid", Vector2i.ZERO))
		var to_grid := Vector2i(current.get("grid", Vector2i.ZERO))
		var from_world := Vector2(previous.get("world_position", Vector2.ZERO))
		var to_world := Vector2(current.get("world_position", Vector2.ZERO))
		segments.append({
			"from_grid": from_grid,
			"to_grid": to_grid,
			"from_world": from_world,
			"to_world": to_world,
		})
		segment_labels.append(_build_network_drag_preview_segment_label(index, from_grid, to_grid, from_world, to_world))
	var candidate_lookup: Dictionary = _build_network_candidate_lookup(_network_tool_kind, path_grids)
	var path_pieces: Array = _build_network_piece_snapshots(_network_tool_kind, path_grids, candidate_lookup)
	if _network_tool_kind == NETWORK_KIND_WALL_GATE:
		var gate: Dictionary = WALL_GATE_AUTHORING.plan(_terrain_map_data, path_grids, _building_owns_grid, _terrain_registry.world_to_grid)
		if gate.get("ok",false):
			for handle: Dictionary in handles:
				if handle.grid == gate.frame or handle.grid == gate.leaf: handle.label = "Tor"
			for piece: Dictionary in path_pieces:
				if piece.grid == gate.frame or piece.grid == gate.leaf:
					piece.type_id = WALL_GATE_AUTHORING.FRAME if piece.grid == gate.frame else WALL_GATE_AUTHORING.LEAF
					piece.piece_key = "door"
					piece.rotation_degrees = gate.rotation_degrees
		else:
			if not handles.is_empty(): handles.back().label = String(gate.message)
	return {
		"active": _network_drag_tool_enabled and path.size() > 0,
		"dragging": _is_network_dragging,
		"kind": _network_tool_kind,
		"path": path,
		"path_count": path.size(),
		"segments": segments,
		"segment_count": segments.size(),
		"handles": handles,
		"handle_count": handles.size(),
		"segment_labels": segment_labels,
		"segment_label_count": segment_labels.size(),
		"path_pieces": path_pieces,
		"path_piece_count": path_pieces.size(),
		"readability": {
			"handles_available": handles.size() > 0,
			"segment_labels_available": segment_labels.size() > 0,
			"auto_snapping_available": path_pieces.size() > 0,
			"label_mode": "start_target_and_segment_numbers",
		},
		"start_grid": _network_drag_start_grid,
		"current_grid": _network_drag_current_grid,
		"color": _get_network_drag_preview_color(_network_tool_kind),
		"line_width": 0.12,
		"surface_offset": 0.44,
		"ui_sets_gameplay_truth": false,
	}


func _build_network_drag_preview_handles(path: Array) -> Array:
	var handles: Array = []
	for index in range(path.size()):
		var entry: Dictionary = Dictionary(path[index])
		var role := "segment"
		var label := "#%d" % (index + 1)
		if path.size() == 1:
			role = "single"
			label = "S"
		elif index == 0:
			role = "start"
			label = "S"
		elif index == path.size() - 1:
			role = "target"
			label = "T"
		handles.append({
			"index": index,
			"role": role,
			"label": label,
			"grid": Vector2i(entry.get("grid", Vector2i.ZERO)),
			"world_position": Vector2(entry.get("world_position", Vector2.ZERO)),
		})
	return handles


func _build_network_drag_preview_segment_label(index: int, from_grid: Vector2i, to_grid: Vector2i, from_world: Vector2, to_world: Vector2) -> Dictionary:
	var orientation := "point"
	if from_grid.x != to_grid.x:
		orientation = "horizontal"
	elif from_grid.y != to_grid.y:
		orientation = "vertical"
	return {
		"index": index - 1,
		"label": "%02d" % index,
		"from_grid": from_grid,
		"to_grid": to_grid,
		"mid_world": (from_world + to_world) * 0.5,
		"orientation": orientation,
	}


func _get_network_drag_preview_color(kind: String) -> Color:
	match kind.strip_edges().to_lower():
		NETWORK_KIND_PIPE:
			return Color(0.45, 0.9, 1.0, 0.9)
		NETWORK_KIND_WALL, NETWORK_KIND_WALL_GATE:
			return Color(1.0, 0.84, 0.34, 0.92)
		NETWORK_KIND_CLIFF:
			return Color(1.0, 0.56, 0.32, 0.9)
		NETWORK_KIND_RAIL:
			return Color(0.74, 0.78, 0.86, 0.88)
		NETWORK_KIND_ROAD:
			return Color(0.35, 0.95, 0.55, 0.86)
	return Color(0.9, 0.95, 1.0, 0.86)


func _sync_network_drag_preview_to_primary_view() -> void:
	var primary_3d_view = _get_primary_3d_view()
	if primary_3d_view == null or not primary_3d_view.has_method("set_editor_network_drag_preview_snapshot"):
		return
	primary_3d_view.call("set_editor_network_drag_preview_snapshot", _build_network_drag_preview_summary())


func _build_station_door_authoring_snapshot() -> Dictionary:
	var single_states: Dictionary = {
		"closed": BUILDER_QUICK_STATION_DOOR_CLOSED_TYPE_ID,
		"half": BUILDER_QUICK_STATION_DOOR_HALF_TYPE_ID,
		"open": BUILDER_QUICK_STATION_DOOR_OPEN_TYPE_ID,
	}
	var double_states: Dictionary = {
		"closed": "station_set_door_double_closed",
		"half": "station_set_door_double_half",
		"open": "station_set_door_double",
	}
	return {
		"ui_sets_gameplay_truth": false,
		"runtime_animation_truth": false,
		"door_wall_type_id": BUILDER_QUICK_STATION_DOOR_WALL_TYPE_ID,
		"single": _build_station_door_state_family_snapshot(single_states),
		"double": _build_station_door_state_family_snapshot(double_states),
		"quick_tool_ids": PackedStringArray(["door_wall", "door_closed", "door_half", "door_open"]),
	}


func _build_station_door_state_family_snapshot(state_type_ids: Dictionary) -> Dictionary:
	var availability: Dictionary = {}
	var all_available: bool = true
	for state in state_type_ids.keys():
		var type_id: String = String(state_type_ids.get(state, "")).strip_edges().to_lower()
		var available: bool = not type_id.is_empty() and _tile_catalog != null and _tile_catalog.has_type(type_id)
		availability[String(state)] = available
		all_available = all_available and available
	return {
		"available": all_available,
		"states": state_type_ids.duplicate(true),
		"availability": availability,
	}


func _build_network_apply_snapshot(kind: String, path: Array[Vector2i], changed_grids: Array[Vector2i], candidate_grids: Array[Vector2i]) -> Dictionary:
	var candidate_lookup: Dictionary = {}
	for grid_position in candidate_grids:
		candidate_lookup[Vector2i(grid_position)] = true
	var candidate_pieces: Array = _build_network_piece_snapshots(kind, candidate_grids, candidate_lookup)
	var changed_pieces: Array = _build_network_piece_snapshots(kind, changed_grids, candidate_lookup)
	if kind == NETWORK_KIND_WALL_GATE:
		for pieces: Array in [candidate_pieces, changed_pieces]:
			for piece: Dictionary in pieces:
				var tile = _terrain_map_data.get_tile_at_grid(piece.grid)
				if tile != null and String(tile.object_type_id) in [WALL_GATE_AUTHORING.FRAME, WALL_GATE_AUTHORING.LEAF]:
					piece.type_id = String(tile.object_type_id)
					piece.piece_key = "door"
					piece.rotation_degrees = float(tile.object_rotation_degrees)
	return {
		"kind": kind,
		"path": path.duplicate(),
		"path_count": path.size(),
		"changed_grids": changed_grids.duplicate(),
		"changed_count": changed_grids.size(),
		"candidate_grids": candidate_grids.duplicate(),
		"candidate_count": candidate_grids.size(),
		"candidate_pieces": candidate_pieces,
		"changed_pieces": changed_pieces,
		"auto_snapping": {
			"enabled": candidate_pieces.size() > 0,
			"piece_count": candidate_pieces.size(),
			"ui_sets_gameplay_truth": false,
		},
		"ui_sets_gameplay_truth": false,
	}


func _ensure_editor_save_controls() -> void:
	var button_row := get_node_or_null("UI/TopBar/Margin/HBox") as HBoxContainer
	if button_row == null:
		return
	var save_as_button := button_row.get_node_or_null("SaveAsButton") as Button
	if save_as_button == null:
		save_as_button = Button.new()
		save_as_button.name = "SaveAsButton"
		save_as_button.text = "Speichern unter"
		save_as_button.tooltip_text = "Karte unter neuem Dateinamen speichern."
		button_row.add_child(save_as_button)
		var save_button := button_row.get_node_or_null("SaveButton") as Button
		if save_button != null:
			button_row.move_child(save_as_button, save_button.get_index() + 1)
	var undo_button := button_row.get_node_or_null("UndoButton") as Button
	if undo_button != null:
		undo_button.text = "Rückgängig"
		EDITOR_TOOL_ICONS_SCRIPT.apply_icon(undo_button, "rueckgaengig")
		UI_LOCK_SCRIPT.set_normal_tip(undo_button, "Letzte Änderung zurücknehmen (Strg+Z). Marker und Wegpunkte sind nicht im Rückgängig.")
		var redo_button := button_row.get_node_or_null("RedoButton") as Button
		if redo_button == null:
			redo_button = Button.new()
			redo_button.name = "RedoButton"
			button_row.add_child(redo_button)
			button_row.move_child(redo_button, undo_button.get_index() + 1)
		var main_menu_button := button_row.get_node_or_null("HauptmenuButton") as Button
		if main_menu_button == null:
			main_menu_button = Button.new()
			main_menu_button.name = "HauptmenuButton"
			main_menu_button.text = "Hauptmenü"
			UI_LOCK_SCRIPT.set_normal_tip(main_menu_button, "Zurück ins Hauptmenü. Bei ungespeicherter Karte kommt eine Rückfrage.")
			button_row.add_child(main_menu_button)
		redo_button.text = "Wiederholen"
		EDITOR_TOOL_ICONS_SCRIPT.apply_icon(redo_button, "wiederholen")
		UI_LOCK_SCRIPT.set_normal_tip(redo_button, "Zurückgenommene Änderung wiederholen (Strg+Y).")


func _ensure_map_name_controls() -> void:
	var panel_parent := get_node_or_null("UI/PropertyPanel/Margin/VBox") as VBoxContainer
	if panel_parent == null:
		return
	if panel_parent.get_node_or_null("MapNameRow") != null:
		return
	var row := HBoxContainer.new()
	row.name = "MapNameRow"
	row.custom_minimum_size = Vector2(0.0, 28.0)
	var label := Label.new()
	label.name = "MapNameLabel"
	label.text = "Karten-ID"
	label.tooltip_text = "Karten-ID: fester interner Name für Dateien, Manifeste und die Suche von Einsatz und Testkarte."
	label.custom_minimum_size = Vector2(72.0, 0.0)
	row.add_child(label)
	var line_edit := LineEdit.new()
	line_edit.name = "MapNameLineEdit"
	line_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line_edit.placeholder_text = DEFAULT_NEW_MAP_NAME
	line_edit.tooltip_text = "Karten-ID: vor „Speichern unter“ ändern, um die Karte unter einem klaren Namen abzulegen."
	row.add_child(line_edit)
	panel_parent.add_child(row)
	var insert_before := panel_parent.get_node_or_null("GridSizeLabel")
	if insert_before != null:
		panel_parent.move_child(row, insert_before.get_index())


func _ensure_object_rotation_controls() -> void:
	var panel_parent := get_node_or_null(OBJECT_PANEL_VBOX) as VBoxContainer
	if panel_parent == null:
		return
	if panel_parent.get_node_or_null("ObjectRotationRow") != null:
		return
	var row := HBoxContainer.new()
	row.name = "ObjectRotationRow"
	row.custom_minimum_size = Vector2(0.0, 28.0)
	var label := Label.new()
	label.name = "ObjectRotationLabel"
	label.text = "Drehung"
	label.custom_minimum_size = Vector2(72.0, 0.0)
	row.add_child(label)
	var rotate_left := Button.new()
	rotate_left.name = "ObjectRotateLeftButton"
	rotate_left.text = "-90"
	rotate_left.tooltip_text = "Das gewählte Objekt oder Wandteil um 90 Grad nach links drehen."
	row.add_child(rotate_left)
	var rotate_left_fine := Button.new()
	rotate_left_fine.name = "ObjectRotateLeftFineButton"
	rotate_left_fine.text = "-15"
	rotate_left_fine.tooltip_text = "Das gewählte Objekt oder Gebäude um 15 Grad nach links drehen."
	row.add_child(rotate_left_fine)
	var rotate_right_fine := Button.new()
	rotate_right_fine.name = "ObjectRotateRightFineButton"
	rotate_right_fine.text = "+15"
	rotate_right_fine.tooltip_text = "Das gewählte Objekt oder Gebäude um 15 Grad nach rechts drehen."
	row.add_child(rotate_right_fine)
	var rotate_right := Button.new()
	rotate_right.name = "ObjectRotateRightButton"
	rotate_right.text = "+90"
	rotate_right.tooltip_text = "Das gewählte Objekt oder Wandteil um 90 Grad nach rechts drehen."
	row.add_child(rotate_right)
	var value_label := Label.new()
	value_label.name = "ObjectRotationValueLabel"
	value_label.text = "-"
	value_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(value_label)
	panel_parent.add_child(row)
	var insert_after := panel_parent.get_node_or_null("SurfaceRow")
	if insert_after != null:
		panel_parent.move_child(row, insert_after.get_index() + 1)
	# Editor S4: Einfeld-Objekt verschieben (Gebaeude haben ihren eigenen Knopf im Gebaeudebereich).
	var move_row := HBoxContainer.new()
	move_row.name = "ObjectMoveRow"
	move_row.custom_minimum_size = Vector2(0.0, 28.0)
	var move_button := Button.new()
	move_button.name = "ObjectMoveButton"
	move_button.text = "Verschieben"
	move_button.tooltip_text = "Das gewählte Objekt auf ein anderes freies Feld verschieben (Ziel anklicken, Esc bricht ab)."
	move_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	move_button.pressed.connect(_begin_object_move)
	move_row.add_child(move_button)
	panel_parent.add_child(move_row)
	panel_parent.move_child(move_row, row.get_index() + 1)
	move_row.visible = false


func _ensure_object_scale_controls() -> void:
	var panel_parent := get_node_or_null(OBJECT_DETAILS_BOX) as VBoxContainer
	if panel_parent == null:
		return
	if panel_parent.get_node_or_null("ObjectScaleRow") != null:
		return
	var row := HBoxContainer.new()
	row.name = "ObjectScaleRow"
	row.custom_minimum_size = Vector2(0.0, 28.0)
	var label := Label.new()
	label.name = "ObjectScaleLabel"
	label.text = "Größe"
	label.custom_minimum_size = Vector2(72.0, 0.0)
	row.add_child(label)
	var scale_spinbox := SpinBox.new()
	scale_spinbox.name = "ObjectScaleSpinBox"
	scale_spinbox.min_value = OBJECT_SCALE_MIN
	scale_spinbox.max_value = OBJECT_SCALE_MAX
	scale_spinbox.step = OBJECT_SCALE_STEP
	scale_spinbox.value = OBJECT_SCALE_DEFAULT
	scale_spinbox.allow_greater = false
	scale_spinbox.allow_lesser = false
	scale_spinbox.custom_minimum_size = Vector2(92.0, 0.0)
	scale_spinbox.tooltip_text = "Die gespeicherte Größe des gewählten Bauteils ändern."
	row.add_child(scale_spinbox)
	var reset_button := Button.new()
	reset_button.name = "ObjectScaleResetButton"
	reset_button.text = "1.0"
	reset_button.tooltip_text = "Die Größe des gewählten Bauteils auf 1,0 zurücksetzen."
	row.add_child(reset_button)
	panel_parent.add_child(row)
	var insert_after := panel_parent.get_node_or_null("ObjectRotationRow")
	if insert_after != null:
		panel_parent.move_child(row, insert_after.get_index() + 1)


func _ensure_palette_workflow_controls() -> void:
	var palette_parent := get_node_or_null("UI/PalettePanel/Margin/VBox") as VBoxContainer
	if palette_parent == null:
		return
	if palette_parent.get_node_or_null("PaletteSelectedPreviewRow") != null:
		_ensure_palette_scale_preset_buttons(palette_parent.get_node_or_null("PaletteSelectedPreviewRow/PaletteSelectedInfoBox/PalettePlacementScaleRow") as Container)
		_ensure_palette_rotation_row(palette_parent.get_node_or_null("PaletteSelectedPreviewRow/PaletteSelectedInfoBox") as VBoxContainer)
		_refresh_palette_workflow_controls()
		return
	var row := HBoxContainer.new()
	row.name = "PaletteSelectedPreviewRow"
	row.add_theme_constant_override("separation", 6)
	var preview_rect := TextureRect.new()
	preview_rect.name = "PaletteSelectedPreviewTextureRect"
	preview_rect.custom_minimum_size = PALETTE_SELECTED_PREVIEW_SIZE
	preview_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	preview_rect.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	preview_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(preview_rect)
	var info_box := VBoxContainer.new()
	info_box.name = "PaletteSelectedInfoBox"
	info_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var info_label := Label.new()
	info_label.name = "PaletteSelectedInfoLabel"
	info_label.text = "Kein Bauteil gewählt"
	info_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_label.tooltip_text = "Gewähltes Bauteil, Gruppe, Größe und Drehung beim Setzen."
	info_box.add_child(info_label)
	var scale_row := HFlowContainer.new()
	scale_row.name = "PalettePlacementScaleRow"
	var scale_label := Label.new()
	scale_label.name = "PalettePlacementScaleLabel"
	scale_label.text = "Größe"
	scale_label.custom_minimum_size = Vector2(52.0, 0.0)
	scale_row.add_child(scale_label)
	var placement_scale := SpinBox.new()
	placement_scale.name = "PlacementObjectScaleSpinBox"
	placement_scale.min_value = OBJECT_SCALE_MIN
	placement_scale.max_value = OBJECT_SCALE_MAX
	placement_scale.step = OBJECT_SCALE_STEP
	placement_scale.value = _placement_object_scale
	placement_scale.allow_greater = false
	placement_scale.allow_lesser = false
	placement_scale.custom_minimum_size = Vector2(88.0, 0.0)
	placement_scale.tooltip_text = "Größe für neu gesetzte Bauteile. Standard ist 1,0; Korrekturen wie 1,6 werden je Feld gespeichert."
	scale_row.add_child(placement_scale)
	var reset_button := Button.new()
	reset_button.name = "PlacementObjectScaleResetButton"
	reset_button.text = "1.0"
	reset_button.tooltip_text = "Größe für neue Bauteile auf 1,0 zurücksetzen."
	scale_row.add_child(reset_button)
	_ensure_palette_scale_preset_buttons(scale_row)
	info_box.add_child(scale_row)
	var rotation_row := HFlowContainer.new()
	rotation_row.name = "PalettePlacementRotationRow"
	var rotation_label := Label.new()
	rotation_label.name = "PalettePlacementRotationLabel"
	rotation_label.text = "Drehung"
	rotation_label.custom_minimum_size = Vector2(52.0, 0.0)
	rotation_row.add_child(rotation_label)
	_ensure_palette_rotation_buttons(rotation_row)
	info_box.add_child(rotation_row)
	row.add_child(info_box)
	palette_parent.add_child(row)
	var insert_after := palette_parent.get_node_or_null("PaletteTitle")
	if insert_after != null:
		palette_parent.move_child(row, insert_after.get_index() + 1)
	_refresh_palette_workflow_controls()


func _ensure_palette_rotation_row(info_box: VBoxContainer) -> void:
	if info_box == null:
		return
	var rotation_row := info_box.get_node_or_null("PalettePlacementRotationRow") as Container
	if rotation_row == null:
		rotation_row = HFlowContainer.new()
		rotation_row.name = "PalettePlacementRotationRow"
		var rotation_label := Label.new()
		rotation_label.name = "PalettePlacementRotationLabel"
		rotation_label.text = "Drehung"
		rotation_label.custom_minimum_size = Vector2(52.0, 0.0)
		rotation_row.add_child(rotation_label)
		info_box.add_child(rotation_row)
		var scale_row := info_box.get_node_or_null("PalettePlacementScaleRow")
		if scale_row != null:
			info_box.move_child(rotation_row, scale_row.get_index() + 1)
	_ensure_palette_rotation_buttons(rotation_row)


func _ensure_palette_scale_preset_buttons(scale_row: Container) -> void:
	if scale_row == null:
		return
	for preset_variant in PALETTE_SCALE_PRESETS:
		var preset_value: float = float(preset_variant)
		var button_name: String = "PlacementScalePreset_%s" % _format_scale_token(preset_value)
		var button := scale_row.get_node_or_null(button_name) as Button
		if button == null:
			button = Button.new()
			button.name = button_name
			button.text = _format_scale_label(preset_value)
			button.tooltip_text = "Größe beim Setzen auf %s stellen." % _format_scale_label(preset_value).replace(".", ",")
			button.custom_minimum_size = Vector2(36.0, 0.0)
			scale_row.add_child(button)
		if not button.pressed.is_connected(set_object_placement_scale_preset.bind(preset_value)):
			button.pressed.connect(set_object_placement_scale_preset.bind(preset_value))
	_ensure_palette_scale_override_buttons(scale_row)


func _ensure_palette_scale_override_buttons(scale_row: Container) -> void:
	if scale_row == null:
		return
	var save_button := scale_row.get_node_or_null("PaletteSaveScaleOverrideButton") as Button
	if save_button == null:
		save_button = Button.new()
		save_button.name = "PaletteSaveScaleOverrideButton"
		save_button.text = "Merken"
		save_button.tooltip_text = "Die aktuelle Größe für dieses Bauteil merken."
		save_button.custom_minimum_size = Vector2(62.0, 0.0)
		scale_row.add_child(save_button)
	if not save_button.pressed.is_connected(save_palette_scale_override_for_authoring):
		save_button.pressed.connect(save_palette_scale_override_for_authoring)
	var clear_button := scale_row.get_node_or_null("PaletteClearScaleOverrideButton") as Button
	if clear_button == null:
		clear_button = Button.new()
		clear_button.name = "PaletteClearScaleOverrideButton"
		clear_button.text = "Vergessen"
		clear_button.tooltip_text = "Die gemerkte Größe für dieses Bauteil entfernen."
		clear_button.custom_minimum_size = Vector2(76.0, 0.0)
		scale_row.add_child(clear_button)
	if not clear_button.pressed.is_connected(clear_palette_scale_override_for_authoring):
		clear_button.pressed.connect(clear_palette_scale_override_for_authoring)


func _ensure_palette_rotation_buttons(rotation_row: Container) -> void:
	if rotation_row == null:
		return
	var rotate_left := rotation_row.get_node_or_null("PaletteRotatePlacementLeftButton") as Button
	if rotate_left == null:
		rotate_left = Button.new()
		rotate_left.name = "PaletteRotatePlacementLeftButton"
		rotate_left.text = "-90"
		rotate_left.tooltip_text = "Drehung für neue Bauteile um 90 Grad nach links."
		rotate_left.custom_minimum_size = Vector2(42.0, 0.0)
		rotation_row.add_child(rotate_left)
	if not rotate_left.pressed.is_connected(rotate_object_placement_rotation_left_for_authoring):
		rotate_left.pressed.connect(rotate_object_placement_rotation_left_for_authoring)
	var rotate_right := rotation_row.get_node_or_null("PaletteRotatePlacementRightButton") as Button
	if rotate_right == null:
		rotate_right = Button.new()
		rotate_right.name = "PaletteRotatePlacementRightButton"
		rotate_right.text = "+90"
		rotate_right.tooltip_text = "Drehung für neue Bauteile um 90 Grad nach rechts."
		rotate_right.custom_minimum_size = Vector2(42.0, 0.0)
		rotation_row.add_child(rotate_right)
	if not rotate_right.pressed.is_connected(rotate_object_placement_rotation_right_for_authoring):
		rotate_right.pressed.connect(rotate_object_placement_rotation_right_for_authoring)
	var save_button := rotation_row.get_node_or_null("PaletteSaveRotationOverrideButton") as Button
	if save_button == null:
		save_button = Button.new()
		save_button.name = "PaletteSaveRotationOverrideButton"
		save_button.text = "Merken"
		save_button.tooltip_text = "Die aktuelle Drehung für dieses Bauteil merken."
		save_button.custom_minimum_size = Vector2(62.0, 0.0)
		rotation_row.add_child(save_button)
	if not save_button.pressed.is_connected(save_palette_rotation_override_for_authoring):
		save_button.pressed.connect(save_palette_rotation_override_for_authoring)
	var clear_button := rotation_row.get_node_or_null("PaletteClearRotationOverrideButton") as Button
	if clear_button == null:
		clear_button = Button.new()
		clear_button.name = "PaletteClearRotationOverrideButton"
		clear_button.text = "Vergessen"
		clear_button.tooltip_text = "Die gemerkte Drehung für dieses Bauteil entfernen."
		clear_button.custom_minimum_size = Vector2(76.0, 0.0)
		rotation_row.add_child(clear_button)
	if not clear_button.pressed.is_connected(clear_palette_rotation_override_for_authoring):
		clear_button.pressed.connect(clear_palette_rotation_override_for_authoring)


func _ensure_palette_quick_filter_controls() -> void:
	var palette_parent := get_node_or_null("UI/PalettePanel/Margin/VBox") as VBoxContainer
	if palette_parent == null:
		return
	var row := palette_parent.get_node_or_null("PaletteQuickFilterRow") as HBoxContainer
	if row == null:
		row = HBoxContainer.new()
		row.name = "PaletteQuickFilterRow"
		row.add_theme_constant_override("separation", 6)
		palette_parent.add_child(row)
	var search := row.get_node_or_null("PaletteSearchLineEdit") as LineEdit
	if search == null:
		search = LineEdit.new()
		search.name = "PaletteSearchLineEdit"
		search.placeholder_text = "Suchen …"
		search.clear_button_enabled = true
		search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		search.tooltip_text = "Sucht in allen Gruppen nach Name, Gruppe oder Kennung."
		row.add_child(search)
	if not search.text_changed.is_connected(_on_palette_search_text_changed):
		search.text_changed.connect(_on_palette_search_text_changed)
	var favorite_filter := row.get_node_or_null("PaletteFavoriteFilterButton") as Button
	if favorite_filter == null:
		favorite_filter = Button.new()
		favorite_filter.name = "PaletteFavoriteFilterButton"
		favorite_filter.text = "Favoriten"
		favorite_filter.toggle_mode = true
		favorite_filter.tooltip_text = "Nur Favoriten und zuletzt benutzte Bauteile zeigen."
		favorite_filter.focus_mode = Control.FOCUS_NONE
		row.add_child(favorite_filter)
	if not favorite_filter.toggled.is_connected(set_palette_favorites_filter_enabled):
		favorite_filter.toggled.connect(set_palette_favorites_filter_enabled)
	var favorite_toggle := row.get_node_or_null("PaletteFavoriteToggleButton") as Button
	if favorite_toggle == null:
		favorite_toggle = Button.new()
		favorite_toggle.name = "PaletteFavoriteToggleButton"
		favorite_toggle.text = "+"
		favorite_toggle.tooltip_text = "Als Favorit merken."
		favorite_toggle.custom_minimum_size = Vector2(34.0, 0.0)
		favorite_toggle.focus_mode = Control.FOCUS_NONE
		row.add_child(favorite_toggle)
	if not favorite_toggle.pressed.is_connected(toggle_palette_favorite_for_authoring):
		favorite_toggle.pressed.connect(toggle_palette_favorite_for_authoring)
	_arrange_palette_panel_order()
	_refresh_palette_filter_controls()


## Reihenfolge im Fenster Bauteile: Titel, Suche, Reiter, Kacheln, Hinweis, Gewaehlt-Block.
func _arrange_palette_panel_order() -> void:
	var palette_parent := get_node_or_null("UI/PalettePanel/Margin/VBox") as VBoxContainer
	if palette_parent == null:
		return
	var order: Array = ["PaletteTitle", "PaletteQuickFilterRow", "PaletteGroupTabs", "TileTypeList", "PaletteNoHitsLabel", "PaletteSelectedPreviewRow"]
	var index: int = 0
	for node_name in order:
		var node := palette_parent.get_node_or_null(String(node_name))
		if node != null:
			palette_parent.move_child(node, index)
			index += 1


func _ensure_palette_browser_layout_controls() -> void:
	var palette_parent := get_node_or_null("UI/PalettePanel/Margin/VBox") as VBoxContainer
	if palette_parent == null:
		return
	var legacy_groups := palette_parent.get_node_or_null("PaletteGroups")
	if legacy_groups != null:
		palette_parent.remove_child(legacy_groups)
		legacy_groups.queue_free()
	var tabs := palette_parent.get_node_or_null("PaletteGroupTabs") as HFlowContainer
	if tabs == null:
		tabs = HFlowContainer.new()
		tabs.name = "PaletteGroupTabs"
		tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tabs.add_theme_constant_override("h_separation", 4)
		tabs.add_theme_constant_override("v_separation", 4)
		palette_parent.add_child(tabs)
	var no_hits := palette_parent.get_node_or_null("PaletteNoHitsLabel") as Label
	if no_hits == null:
		no_hits = Label.new()
		no_hits.name = "PaletteNoHitsLabel"
		no_hits.text = "Keine Treffer."
		no_hits.visible = false
		palette_parent.add_child(no_hits)
	_arrange_palette_panel_order()


func _ensure_terrain_truth_inspector_controls() -> void:
	var panel_parent := get_node_or_null(OBJECT_DETAILS_BOX) as VBoxContainer
	if panel_parent == null:
		return
	var label := panel_parent.get_node_or_null("TerrainTruthInspectorLabel") as Label
	if label == null:
		label = Label.new()
		label.name = "TerrainTruthInspectorLabel"
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size = Vector2(0.0, 96.0)
		label.tooltip_text = "Nur lesen: dieselben Kachel- und Sichtwerte, die die Überlagerung und der Einsatz benutzen."
		panel_parent.add_child(label)
	var insert_after := panel_parent.get_node_or_null("TypeLabel")
	if insert_after != null:
		panel_parent.move_child(label, insert_after.get_index() + 1)
	_refresh_terrain_truth_inspector(_get_selected_tile())


func _ensure_editor_context_menu() -> PopupMenu:
	if _editor_context_menu != null and is_instance_valid(_editor_context_menu):
		return _editor_context_menu
	_editor_context_menu = get_node_or_null("EditorContextMenu") as PopupMenu
	if _editor_context_menu == null:
		_editor_context_menu = PopupMenu.new()
		_editor_context_menu.name = "EditorContextMenu"
		add_child(_editor_context_menu)
	_editor_context_menu.clear()
	_editor_context_menu.add_item("Drehen links", CONTEXT_MENU_ROTATE_LEFT_ID)
	_editor_context_menu.add_item("Drehen rechts", CONTEXT_MENU_ROTATE_RIGHT_ID)
	_editor_context_menu.add_item("Verschieben", CONTEXT_MENU_MOVE_BUILDING_ID)
	_editor_context_menu.add_separator()
	_editor_context_menu.add_item("Objekt entfernen", CONTEXT_MENU_ERASE_OBJECT_ID)
	if not _editor_context_menu.id_pressed.is_connected(_on_editor_context_menu_id_pressed):
		_editor_context_menu.id_pressed.connect(_on_editor_context_menu_id_pressed)
	return _editor_context_menu


func _apply_editor_control_panel_style() -> void:
	_apply_panel_style(get_node_or_null("UI/TopBar") as PanelContainer, Color(0.06, 0.09, 0.11, 0.94), Color(0.32, 0.55, 0.62, 0.72))
	_apply_panel_style(get_node_or_null("UI/PalettePanel") as PanelContainer, Color(0.055, 0.075, 0.085, 0.96), Color(0.28, 0.47, 0.52, 0.68))
	_apply_panel_style(get_node_or_null("UI/PropertyPanel") as PanelContainer, Color(0.065, 0.075, 0.08, 0.96), Color(0.24, 0.39, 0.43, 0.62))
	for panel_name in ["ToolBar", "EditorRail", "ObjectPanel", "StatusBar"]:
		_apply_panel_style(get_node_or_null("UI/%s" % panel_name) as PanelContainer, Color(0.06, 0.09, 0.11, 0.94), Color(0.32, 0.55, 0.62, 0.72))
	var tile_type_list := _get_tile_type_list()
	if tile_type_list != null:
		# Kacheln (E3 S8): so viele Spalten, wie in das Fenster passen; die Hoehe kommt aus dem Fenster.
		tile_type_list.fixed_icon_size = PALETTE_PREVIEW_ICON_SIZE
		tile_type_list.icon_mode = ItemList.ICON_MODE_TOP
		tile_type_list.max_columns = PALETTE_ASSET_COLUMNS
		tile_type_list.same_column_width = true
		tile_type_list.fixed_column_width = PALETTE_ASSET_COLUMN_WIDTH
		tile_type_list.max_text_lines = 2
		tile_type_list.custom_minimum_size = Vector2(0.0, 0.0)
		tile_type_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
		tile_type_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tile_type_list.add_theme_constant_override("h_separation", 6)
		tile_type_list.add_theme_constant_override("v_separation", 6)


func _apply_panel_style(panel: PanelContainer, _bg_color: Color, _border_color: Color) -> void:
	if panel == null:
		return
	TACTICAL_UI_THEME_SCRIPT.apply_screen(panel)
	var panel_style: StyleBox = TACTICAL_UI_THEME_SCRIPT.get_theme().get_stylebox("panel", "PanelContainer")
	# Schmale Innenraender fuer Leisten, damit die Aufteilung der Rechnung entspricht (E3).
	var compact_margin: float = float(PANEL_CONTENT_MARGINS.get(String(panel.name), -1.0))
	if compact_margin >= 0.0 and panel_style != null:
		panel_style = panel_style.duplicate()
		panel_style.set_content_margin_all(compact_margin)
	panel.add_theme_stylebox_override("panel", panel_style)


func _apply_native_editor_theme() -> void:
	# The editor owns a CanvasLayer rather than a Control root. Apply the
	# inherited resource once to its direct UI roots, including popup Windows.
	var ui := get_node_or_null("UI")
	if ui == null:
		return
	for child in ui.get_children():
		if child is Control:
			TACTICAL_UI_THEME_SCRIPT.apply_screen(child as Control)
			child.set_meta("native_ui_screen_family", "map_editor")
		elif child is Window:
			(child as Window).theme = TACTICAL_UI_THEME_SCRIPT.get_theme()


## Patrouille (E3 S5): Auswahl der Gruppe, "Wegpunkte setzen" und "Patrouille leeren" stehen am Ende des Markerfensters.
func _add_patrol_tool_controls() -> void:
	var marker_panel := get_node_or_null("UI/PropertyPanel/Margin/VBox/MarkerEditorPanel") as VBoxContainer
	if marker_panel == null:
		return
	var patrol_row := marker_panel.get_node_or_null("PatrolRow") as VBoxContainer
	if patrol_row == null:
		patrol_row = VBoxContainer.new()
		patrol_row.name = "PatrolRow"
		patrol_row.add_theme_constant_override("separation", 4)
		marker_panel.add_child(patrol_row)
		var patrol_title := Label.new()
		patrol_title.name = "PatrolTitle"
		patrol_title.text = "Patrouille"
		patrol_row.add_child(patrol_title)
		var patrol_source_row := HBoxContainer.new()
		patrol_source_row.name = "PatrolSourceRow"
		patrol_source_row.add_theme_constant_override("separation", 6)
		patrol_row.add_child(patrol_source_row)
		var spawn_selector := OptionButton.new()
		spawn_selector.name = "PatrolSpawnOption"
		spawn_selector.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		spawn_selector.tooltip_text = "Gegnergruppe wählen, die neue Wegpunkte bekommt."
		patrol_source_row.add_child(spawn_selector)
		var patrol_button_row := HBoxContainer.new()
		patrol_button_row.name = "PatrolButtonRow"
		patrol_button_row.add_theme_constant_override("separation", 6)
		patrol_row.add_child(patrol_button_row)
		var patrol_button := Button.new()
		patrol_button.name = "PatrolSetWaypointsButton"
		patrol_button.toggle_mode = true
		patrol_button.text = "Wegpunkte setzen"
		patrol_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		patrol_button.toggled.connect(_on_patrol_tool_toggled)
		patrol_button_row.add_child(patrol_button)
		var clear_button := Button.new()
		clear_button.name = "ClearPatrolButton"
		clear_button.text = "Patrouille leeren"
		clear_button.pressed.connect(_on_clear_patrol_pressed)
		patrol_button_row.add_child(clear_button)
	var patrol_set_button := _get_patrol_tool_button()
	if patrol_set_button != null:
		UI_LOCK_SCRIPT.set_normal_tip(patrol_set_button, "Wegpunkte der gewählten Gruppe auf die Karte klicken. Strg-Klick entfernt einen Wegpunkt.")
	var clear_patrol_button := _get_clear_patrol_button()
	if clear_patrol_button != null:
		UI_LOCK_SCRIPT.set_normal_tip(clear_patrol_button, "Alle Wegpunkte der gewählten Gruppe entfernen.")
	_refresh_patrol_spawn_selector()
	var spawn_option := _get_patrol_spawn_option()
	if spawn_option != null and not spawn_option.item_selected.is_connected(_on_patrol_spawn_selected):
		spawn_option.item_selected.connect(_on_patrol_spawn_selected)
	_update_patrol_topbar_state()


## Pruefen-Fenster: Zeile mit den beiden Ueberlagerungen (Kachelwerte, Nachbar-Pruefung).
func _ensure_check_overlay_row() -> HBoxContainer:
	var panel_parent := get_node_or_null("UI/PropertyPanel/Margin/VBox") as VBoxContainer
	if panel_parent == null:
		return null
	var row := panel_parent.get_node_or_null("CheckOverlayRow") as HBoxContainer
	if row == null:
		row = HBoxContainer.new()
		row.name = "CheckOverlayRow"
		row.add_theme_constant_override("separation", 6)
		panel_parent.add_child(row)
	return row


func _add_tile_property_overlay_controls() -> void:
	var button_row := _ensure_check_overlay_row()
	if button_row == null:
		return
	var overlay_button := button_row.get_node_or_null("TilePropertyOverlayButton") as Button
	if overlay_button == null:
		overlay_button = Button.new()
		overlay_button.name = "TilePropertyOverlayButton"
		overlay_button.toggle_mode = true
		overlay_button.toggled.connect(_on_tile_property_overlay_toggled)
		button_row.add_child(overlay_button)
	overlay_button.text = "Kachelwerte einblenden"
	overlay_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	overlay_button.tooltip_text = "Kachelwerte einblenden: blau begehbar, rot gesperrt, violett Sichtblock, grün Deckung, gelb Höhe."
	overlay_button.set_pressed_no_signal(_tile_property_overlay_enabled)


func _add_adjacency_debug_overlay_controls() -> void:
	var button_row := _ensure_check_overlay_row()
	if button_row == null:
		return
	var overlay_button := button_row.get_node_or_null("AdjacencyDebugOverlayButton") as Button
	if overlay_button == null:
		overlay_button = Button.new()
		overlay_button.name = "AdjacencyDebugOverlayButton"
		overlay_button.toggle_mode = true
		overlay_button.toggled.connect(_on_adjacency_debug_overlay_toggled)
		button_row.add_child(overlay_button)
	overlay_button.text = "Nachbar-Prüfung einblenden"
	overlay_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	overlay_button.tooltip_text = "Nachbar-Prüfung einblenden: gelb Ausgangsfelder, blau neu berechnete Nachbarn, orange Objektkandidaten."
	overlay_button.set_pressed_no_signal(_adjacency_debug_overlay_enabled)


# --- Leiste, Fenster und Aufteilung (E3 S4/S5) -------------------------------------------------------------------

func _ensure_editor_rail() -> void:
	var rail = get_node_or_null("UI/EditorRail")
	if rail == null or _editor_rail != null:
		return
	_editor_rail = rail
	var properties_vbox := get_node_or_null("UI/PropertyPanel/Margin/VBox") as VBoxContainer
	if properties_vbox != null and _rail_window_title_label == null:
		_rail_window_title_label = Label.new()
		_rail_window_title_label.name = "RailWindowTitle"
		properties_vbox.add_child(_rail_window_title_label)
		properties_vbox.move_child(_rail_window_title_label, 0)
		TACTICAL_UI_THEME_SCRIPT.style_section_heading(_rail_window_title_label, 18)
	_editor_rail.window_opened.connect(_on_rail_window_opened)
	_editor_rail.layout_changed.connect(_apply_editor_layout)
	var palette_panel := get_node_or_null("UI/PalettePanel") as Control
	var property_panel := get_node_or_null("UI/PropertyPanel") as Control
	_editor_rail.add_window("bauteile", "Bauteile", "bauteile", palette_panel, "Bauteile suchen und wählen.")
	_editor_rail.add_window("karte", "Karte", "karte", property_panel, "Kartenname, Raster und Einsatzplätze.")
	_editor_rail.add_window("marker", "Marker", "marker", property_panel, "Marker und Wegpunkte setzen.")
	_editor_rail.add_window("auftrag", "Auftrag", "auftrag", property_panel, "Auftrag, Gegner und Ziele.")
	_editor_rail.add_window("pruefen", "Prüfen", "pruefen", property_panel, "Prüfung der Karte und Überlagerungen.")
	_editor_rail.set_collapsed(EDITOR_LAYOUT_SCRIPT.default_rail_collapsed(get_viewport().get_visible_rect().size.x))
	_editor_rail.open_window("bauteile")
	_on_rail_window_opened("bauteile")


func _on_rail_window_opened(window_id: String) -> void:
	var open_section: String = String(RAIL_WINDOW_SECTIONS.get(window_id, ""))
	for section_id in [INSPECTOR_SECTION_MAP_SETTINGS, INSPECTOR_SECTION_MARKERS, INSPECTOR_SECTION_MISSION_SCENARIO, INSPECTOR_SECTION_CHECK]:
		_inspector_section_collapsed[section_id] = section_id != open_section
	if _rail_window_title_label != null:
		_rail_window_title_label.text = String(RAIL_WINDOW_TITLES.get(window_id, ""))
	_apply_inspector_section_visibility()


func open_editor_window(window_id: String) -> bool:
	if _editor_rail == null:
		return false
	return bool(_editor_rail.open_window(window_id))


## E2-Verdrahtung: ein weiteres Fenster an der Leiste anmelden (z. B. Gegnergruppen oder Haendler).
## Das Control kommt unter UI und wird von _apply_editor_layout wie die anderen Fenster gesetzt.
func register_editor_window(window_id: String, label: String, icon_key: String, control: Control, tip: String = "") -> bool:
	if _editor_rail == null or control == null:
		return false
	var ui := get_node_or_null("UI")
	if ui != null and control.get_parent() == null:
		ui.add_child(control)
	var added: bool = bool(_editor_rail.add_window(window_id, label, icon_key, control, tip))
	if added:
		_apply_editor_layout()
	return added


func _get_rail_width_for_layout() -> float:
	if _editor_rail == null:
		return 0.0
	return float(_editor_rail.get_rail_width())


func _is_rail_window_open() -> bool:
	return _editor_rail != null and bool(_editor_rail.is_window_open())


func _apply_editor_layout() -> void:
	if not is_inside_tree():
		return
	var view: Vector2 = get_viewport().get_visible_rect().size
	var rects: Dictionary = EDITOR_LAYOUT_SCRIPT.compute(view, _get_rail_width_for_layout(), _is_rail_window_open())
	_place_ui_control(get_node_or_null("UI/TopBar") as Control, rects["top_bar"])
	_place_ui_control(get_node_or_null("UI/ToolBar") as Control, rects["tool_bar"])
	_place_ui_control(get_node_or_null("UI/EditorRail") as Control, rects["rail"])
	_place_ui_control(get_node_or_null("UI/ObjectPanel") as Control, rects["object_panel"])
	_place_ui_control(get_node_or_null("UI/StatusBar") as Control, rects["status_bar"])
	if _editor_rail != null:
		for window_id in _editor_rail.get_window_ids():
			_place_ui_control(_editor_rail.get_window_control(window_id), rects["window"])
	_editor_map_rect = rects["map"]


## Ein Control wird nie von selbst kleiner. Aendert sich das Mindestmass eines Panels, setzt die Aufteilung es neu.
func _connect_layout_min_size_signals() -> void:
	for panel_name in ["TopBar", "ToolBar", "EditorRail", "PalettePanel", "PropertyPanel", "ObjectPanel", "StatusBar"]:
		var panel := get_node_or_null("UI/%s" % panel_name) as Control
		if panel != null and not panel.minimum_size_changed.is_connected(_queue_apply_editor_layout):
			panel.minimum_size_changed.connect(_queue_apply_editor_layout)


func _queue_apply_editor_layout() -> void:
	if _layout_apply_queued:
		return
	_layout_apply_queued = true
	call_deferred("_apply_editor_layout_deferred")


func _apply_editor_layout_deferred() -> void:
	_layout_apply_queued = false
	_apply_editor_layout()


func _place_ui_control(control: Control, rect: Rect2) -> void:
	if control == null:
		return
	control.set_anchors_preset(Control.PRESET_TOP_LEFT)
	control.position = rect.position
	control.size = rect.size


func get_editor_map_rect() -> Rect2:
	return _editor_map_rect


# --- Eigenschaftsfeld (E3 S10) und Haken fuer die E2-Verdrahtung ----------------------------------------------------

func _ensure_object_panel_controller():
	if _object_panel_controller == null:
		_object_panel_controller = MAP_EDITOR_OBJECT_PANEL_SCRIPT.new()
		_object_panel_controller.call("setup", self)
	return _object_panel_controller


func get_object_panel_controller():
	return _ensure_object_panel_controller()


## Nur fuer Tests: ersetzt editor_object_properties.gd durch einen Ersatzanbieter (get_schema, read_values, write_value).
func set_object_property_provider_for_test(provider) -> void:
	_ensure_object_panel_controller().call("set_provider", provider)


func _get_marker_display_label(marker_id: String) -> String:
	if _terrain_map_data == null or not bool(_terrain_map_data.call("has_marker", marker_id)):
		return marker_id
	var marker_type_id: String = String(_terrain_map_data.call("get_marker_type_id", marker_id))
	return "%s (%s)" % [marker_id, String(TERRAIN_MARKER_CATALOG_SCRIPT.call("get_display_name", marker_type_id))]


## E2-Verdrahtung: wird nach jedem erfolgreichen Schreiben eines Schemafeldes gerufen (Szenario-Dirty, Anker abgleichen).
func _on_object_property_written(_tile, _key: String) -> void:
	# Marker liegen in der Karte, Anker im Szenario: beides gilt als geändert.
	_mark_dirty(true)
	_mark_scenario_dirty(true)
	_refresh_marker_overlay()
	_refresh_marker_editor_controls()
	_refresh_mission_authoring_controls()


## E2-Verdrahtung: wird nach jedem erfolgreichen Setzen eines Objekts auf eine Kachel gerufen (type_id des Bauteils).
## Legt bei E2-Objekten Marker, Interaktionspunkt, Gruppe oder Vorkommen mit Standardwerten an.
func _on_object_placed(tile, _type_id: String) -> void:
	if tile == null or _terrain_map_data == null:
		return
	_ensure_mission_scenario()
	_bind_object_properties()
	if OBJECT_PROPS.on_object_placed(tile):
		_mark_scenario_dirty(true)
		_refresh_marker_overlay()


## E2-Verdrahtung: direkt VOR dem Leeren oder Überschreiben eines Objekts. Räumt den Anker auf.
func _on_object_removing(tile) -> void:
	if tile == null or _terrain_map_data == null or _mission_scenario == null:
		return
	_bind_object_properties()
	var type_key: String = String(tile.object_type_id).strip_edges().to_lower() if tile.object_type_id is String else ""
	if type_key.is_empty():
		return
	OBJECT_PROPS.on_object_removed(tile)
	_mark_scenario_dirty(true)
	_refresh_marker_overlay()


## Welches Bauteil das Eigenschaftsfeld beschreibt: bei einem Gebäude dessen Vorlage (asset_id), sonst das Objekt der Kachel.
func _get_object_info_type_id() -> String:
	var tile = _get_selected_tile()
	if tile == null or _terrain_map_data == null:
		return ""
	var building_id: String = _building_id_at_selected()
	if not building_id.is_empty():
		for prop in Array(_terrain_map_data.get_place_presentation().get("props", [])):
			if String(Dictionary(prop).get("building_id", "")) == building_id:
				return String(Dictionary(prop).get("asset_id", ""))
	return String(tile.object_type_id).strip_edges().to_lower() if tile.object_type_id is String else ""


## Karte und Szenario an die Eigenschafts-Schnittstelle binden (nach Neu, Laden und Szenariowechsel).
func _bind_object_properties() -> void:
	if _terrain_map_data != null and _mission_scenario != null:
		OBJECT_PROPS.bind(_terrain_map_data, _mission_scenario)


func _exit_tree() -> void:
	# Nur lösen, wenn die Bindung noch uns gehört (ein anderer Editor kann sie inzwischen übernommen haben).
	if OBJECT_PROPS.is_bound() and OBJECT_PROPS.is_bound_to(_terrain_map_data, _mission_scenario):
		OBJECT_PROPS.unbind()


## Abgleich vor Speichern und Live-Test: fehlende Anker anlegen, verwaiste entfernen.
func _sync_object_anchors() -> void:
	if _terrain_map_data == null or _mission_scenario == null:
		return
	_bind_object_properties()
	var result: Dictionary = OBJECT_PROPS.sync()
	if int(result.get("removed", 0)) > 0:
		_mark_scenario_dirty(true)
		_refresh_marker_overlay()


## Nach Rueckgaengig/Wiederholen: Anker ausserhalb der Kachel (Marker, Szenario) abgleichen, falls der Anbieter sync() kennt.
func _sync_external_object_properties() -> void:
	var provider = _ensure_object_panel_controller().call("get_provider")
	if provider == OBJECT_PROPS:
		_sync_object_anchors()
	elif provider != null and provider.has_method("sync"):
		provider.call("sync")


## Nur anzeigende Bausteine duerfen der Karte keine Klicks wegnehmen.
func _ignore_mouse_on_layout_containers() -> void:
	for container_path in ["UI/TopBar/Margin", "UI/TopBar/Margin/HBox", "UI/ToolBar/Margin", "UI/ToolBar/Margin/HBox", "UI/StatusBar/StatusLabel"]:
		var container := get_node_or_null(container_path) as Control
		if container != null:
			container.mouse_filter = Control.MOUSE_FILTER_IGNORE


## Einzige Stelle, die den Werkzeugzustand setzt (E3 S1). Alle Schalter, Tasten und Schnittstellen laufen hierueber.
func _apply_tool_state(tool_id: String) -> void:
	var tool: String = tool_id.strip_edges().to_lower()
	_status_note = ""
	_cancel_building_move()
	_selection_tool_enabled = tool == AUTHORING_TOOL_SELECT
	_brush_tool_enabled = tool == AUTHORING_TOOL_BRUSH
	_eraser_tool_enabled = tool == AUTHORING_TOOL_ERASER
	_height_tool_enabled = tool == AUTHORING_TOOL_HEIGHT
	_marker_tool_enabled = tool == AUTHORING_TOOL_MARKER
	_patrol_tool_enabled = tool == AUTHORING_TOOL_PATROL
	_network_drag_tool_enabled = tool == AUTHORING_TOOL_NETWORK_DRAG
	_rotate_tool_enabled = tool == AUTHORING_TOOL_ROTATE
	if not _brush_tool_enabled:
		_surface_paint_enabled = false
	if not _network_drag_tool_enabled:
		_clear_network_drag_preview()
	if not _marker_tool_enabled:
		_is_dragging_marker = false
		_has_dragged_marker = false
		_dragged_marker_id = ""
	_is_painting = false
	_height_stroke_visited.clear()
	_hide_explicit_height_preview()
	_last_painted_grid = Vector2i(-1, -1)
	_hide_hover_preview()
	if _patrol_tool_enabled:
		preview_patrol_route_for_reference(_patrol_spawn_id, "selected_spawn")
	else:
		_clear_patrol_route_preview(true)
	_refresh_tool_buttons()
	_update_height_topbar_state()
	_update_patrol_topbar_state()
	_refresh_patrol_overlay()
	_refresh_marker_editor_controls()
	_refresh_runtime_builder_workbench_controls()
	_refresh_authoring_status_controls()


## Spiegelt den Werkzeugzustand auf die Knoepfe, ohne Signale auszuloesen.
func _refresh_tool_buttons() -> void:
	var place_family: bool = (_brush_tool_enabled and not _surface_paint_enabled) or _network_drag_tool_enabled or _marker_tool_enabled or _patrol_tool_enabled
	var states: Dictionary = {
		"setzen": place_family,
		"auswaehlen": _selection_tool_enabled,
		"drehen": _rotate_tool_enabled,
		"loeschen": _eraser_tool_enabled,
		"boden": _brush_tool_enabled and _surface_paint_enabled,
		"hoehe": _height_tool_enabled,
	}
	var fixed_layout: bool = _is_fixed_authored_layout()
	var no_map: bool = _terrain_map_data == null
	for tool_bar_id in states.keys():
		var button := _get_tool_bar_button(String(tool_bar_id))
		if button == null:
			continue
		if button.button_pressed != bool(states[tool_bar_id]):
			button.set_pressed_no_signal(bool(states[tool_bar_id]))
		var is_locked: bool = no_map or (fixed_layout and String(tool_bar_id) != "auswaehlen")
		UI_LOCK_SCRIPT.set_locked(button, is_locked, "Keine Karte geladen." if no_map else FIXED_AUTHORED_LAYOUT_NOTICE)
	for mirrored in [[_get_marker_tool_button(), _marker_tool_enabled], [_get_patrol_tool_button(), _patrol_tool_enabled]]:
		var mirrored_button := mirrored[0] as Button
		if mirrored_button != null and mirrored_button.button_pressed != bool(mirrored[1]):
			mirrored_button.set_pressed_no_signal(bool(mirrored[1]))


func _on_selection_tool_toggled(pressed: bool) -> void:
	_apply_tool_state(AUTHORING_TOOL_SELECT if pressed else AUTHORING_TOOL_NONE)


func _on_brush_tool_toggled(pressed: bool) -> void:
	_apply_tool_state(AUTHORING_TOOL_BRUSH if pressed else AUTHORING_TOOL_NONE)


func _on_eraser_tool_toggled(pressed: bool) -> void:
	_apply_tool_state(AUTHORING_TOOL_ERASER if pressed else AUTHORING_TOOL_NONE)


func _on_patrol_tool_toggled(pressed: bool) -> void:
	_apply_tool_state(AUTHORING_TOOL_PATROL if pressed else AUTHORING_TOOL_NONE)


func _on_patrol_spawn_selected(index: int) -> void:
	var spawn_selector := _get_patrol_spawn_option()
	if spawn_selector == null or index < 0 or index >= spawn_selector.item_count:
		return
	_patrol_spawn_id = String(spawn_selector.get_item_metadata(index)).strip_edges()
	preview_patrol_route_for_reference(_patrol_spawn_id, "selected_spawn")
	_refresh_patrol_overlay()
	_refresh_authoring_status_controls()


func _on_tile_property_overlay_toggled(pressed: bool) -> void:
	set_tile_property_overlay_enabled(pressed)


func _on_adjacency_debug_overlay_toggled(pressed: bool) -> void:
	set_adjacency_debug_overlay_enabled(pressed)


func _on_clear_patrol_pressed() -> void:
	if _reject_fixed_authored_layout_edit():
		return
	if _terrain_map_data == null or _patrol_spawn_id.is_empty():
		return
	_terrain_map_data.call("set_patrol_path", _resolve_patrol_edit_path_id(_patrol_spawn_id), [])
	_mark_dirty(true)
	preview_patrol_route_for_reference(_patrol_spawn_id, "selected_spawn")
	_refresh_patrol_overlay()
	_refresh_authoring_status_controls()


func _refresh_property_panel() -> void:
	_refresh_explicit_ramp_controls()
	_refresh_building_controls()
	_ensure_object_panel_controller().call("refresh")
	var tile_data = _get_selected_tile()
	var tile_label := get_node_or_null("UI/ObjectPanel/Scroll/VBox/TileLabel") as Label
	var type_label := get_node_or_null("UI/ObjectPanel/Scroll/VBox/TypeLabel") as Label
	var walkable_checkbox := _get_walkable_checkbox()
	var blocks_los_checkbox := _get_blocks_los_checkbox()
	var cover_spinbox := _get_cover_spinbox()
	var height_spinbox := _get_height_spinbox()
	var surface_option_button := _get_surface_option_button()
	var edge_type_option_button := _get_edge_type_option_button()
	if tile_label == null or walkable_checkbox == null or blocks_los_checkbox == null or cover_spinbox == null or height_spinbox == null or surface_option_button == null:
		return
	_refresh_map_settings_panel()

	_is_refreshing_property_controls = true
	if tile_data == null:
		tile_label.text = "Feld: -"
		if type_label != null:
			type_label.text = "Typ: -"
		walkable_checkbox.button_pressed = false
		blocks_los_checkbox.button_pressed = false
		cover_spinbox.value = 0
		height_spinbox.value = 0
		surface_option_button.select(_find_surface_option_index(_last_selected_surface_type))
		if edge_type_option_button != null:
			var edge_idx := 0
			match _last_selected_edge_type:
				TERRAIN_TILE_DATA_SCRIPT.EDGE_SLOPE:
					edge_idx = 1
				TERRAIN_TILE_DATA_SCRIPT.EDGE_NONE:
					edge_idx = 2
			edge_type_option_button.select(edge_idx)
		_refresh_object_rotation_controls(null)
		_refresh_object_scale_controls(null)
		_refresh_terrain_truth_inspector(null)
		_set_property_controls_enabled(false)
		_is_refreshing_property_controls = false
		_refresh_authoring_status_controls()
		_apply_inspector_section_visibility()
		return

	tile_label.text = "Feld (%d, %d)" % [tile_data.grid_position.x, tile_data.grid_position.y]
	if type_label != null:
		var tile_type_id: String = String(tile_data.type_id) if tile_data.type_id is String else ""
		var object_type_id: String = String(tile_data.object_type_id) if tile_data.object_type_id is String else ""
		var object_label: String = ""
		if not object_type_id.is_empty() and _tile_catalog != null and _tile_catalog.has_type(object_type_id):
			var object_name: String = _get_palette_type_display_name(object_type_id)
			var info_type_id: String = _get_object_info_type_id()
			if not _building_id_at_selected().is_empty() and not info_type_id.is_empty() and _tile_catalog.has_type(info_type_id):
				object_name = _get_palette_type_display_name(info_type_id)
			object_label = " | Objekt: %s" % object_name
		if not tile_type_id.is_empty() and _tile_catalog != null and _tile_catalog.has_type(tile_type_id):
			type_label.text = "Typ: %s%s" % [_get_palette_type_display_name(tile_type_id), object_label]
		else:
			var matched_type_id: String = _find_matching_type_id(tile_data)
			if matched_type_id.is_empty():
				type_label.text = "Typ: (eigene Werte)%s" % object_label
			else:
				type_label.text = "Typ: %s%s" % [_get_palette_type_display_name(matched_type_id), object_label]
		var stack_info: Dictionary = _build_tile_layer_stack_info(tile_data)
		type_label.tooltip_text = String(stack_info.get("help_text", ""))
	_refresh_terrain_truth_inspector(tile_data)
	walkable_checkbox.button_pressed = bool(tile_data.walkable)
	blocks_los_checkbox.button_pressed = bool(tile_data.blocks_los)
	cover_spinbox.value = int(tile_data.cover_value)
	height_spinbox.max_value = float(TERRAIN_TILE_DATA_SCRIPT.MAX_HEIGHT_LEVEL - 1 if tile_data.explicit_hex_ramps and tile_data.ramp_direction >= 0 else TERRAIN_TILE_DATA_SCRIPT.MAX_HEIGHT_LEVEL)
	height_spinbox.value = int(tile_data.height_level)
	surface_option_button.select(_find_surface_option_index(String(tile_data.surface_type)))
	if edge_type_option_button != null:
		var edge_idx: int = 0
		match String(tile_data.edge_type):
			TERRAIN_TILE_DATA_SCRIPT.EDGE_SLOPE:
				edge_idx = 1
			TERRAIN_TILE_DATA_SCRIPT.EDGE_NONE:
				edge_idx = 2
		edge_type_option_button.select(edge_idx)
	_refresh_object_rotation_controls(tile_data)
	_refresh_object_scale_controls(tile_data)
	_set_property_controls_enabled(true)
	_is_refreshing_property_controls = false
	_refresh_authoring_status_controls()
	_apply_inspector_section_visibility()


func get_selected_tile_truth_debug_snapshot() -> Dictionary:
	return _build_tile_truth_inspector_snapshot(_get_selected_tile())


func _refresh_terrain_truth_inspector(tile_data) -> void:
	var label := get_node_or_null("UI/ObjectPanel/Scroll/VBox/DetailsBox/TerrainTruthInspectorLabel") as Label
	if label == null:
		return
	var snapshot: Dictionary = _build_tile_truth_inspector_snapshot(tile_data)
	label.text = _format_tile_truth_inspector_text(snapshot)
	label.tooltip_text = "Nur lesen. Die Sicht im Einsatz nutzt Wandsegmente: %s." % ("ja" if bool(snapshot.get("combat_los_uses_segment_policy", false)) else "nein")


func _build_tile_truth_inspector_snapshot(tile_data) -> Dictionary:
	var policy: Dictionary = Dictionary(TERRAIN_TRUTH_AUDIT_SCRIPT.call("build_policy_snapshot"))
	if tile_data == null:
		return {
			"selected": false,
			"visual_only": true,
			"ui_sets_gameplay_truth": false,
			"combat_los_uses_segment_policy": bool(policy.get("combat_los_uses_segment_policy", false)),
			"wall_los_policy": String(policy.get("wall_los_policy", "")),
		}
	var entry: Dictionary = Dictionary(TERRAIN_TRUTH_AUDIT_SCRIPT.call("build_tile_truth_entry", tile_data))
	var truth_label: String = String(MAP_EDITOR_TILE_PROPERTY_OVERLAY_SCRIPT.call("build_tile_truth_label", tile_data, entry))
	entry["selected"] = true
	entry["visual_only"] = true
	entry["ui_sets_gameplay_truth"] = false
	entry["grid_position"] = tile_data.grid_position
	entry["world_position"] = tile_data.world_position
	entry["truth_label"] = truth_label
	entry["ramp_direction"] = int(tile_data.ramp_direction)
	entry["explicit_hex_ramps"] = bool(tile_data.explicit_hex_ramps)
	entry["logical_stand_height"] = TERRAIN_TILE_DATA_SCRIPT.stand_height(tile_data)
	entry["truth_issue_count"] = _get_variant_count(entry.get("issues", PackedStringArray()))
	entry["combat_los_uses_segment_policy"] = bool(policy.get("combat_los_uses_segment_policy", false))
	entry["combat_los_policy_source"] = String(policy.get("combat_los_policy_source", ""))
	entry["wall_los_policy"] = String(policy.get("wall_los_policy", ""))
	return entry


func _format_tile_truth_inspector_text(snapshot: Dictionary) -> String:
	if not bool(snapshot.get("selected", false)):
		return "Kachelwerte\nKein Feld gewählt.\nSicht im Einsatz: %s" % String(snapshot.get("wall_los_policy", "-"))
	var grid_position: Vector2i = Vector2i(snapshot.get("grid_position", Vector2i(-1, -1)))
	var lines: PackedStringArray = PackedStringArray()
	lines.append("Kachelwerte | %s" % String(snapshot.get("truth_label", "-")))
	lines.append("Feld %d,%d | %s" % [grid_position.x, grid_position.y, String(snapshot.get("tile_id", ""))])
	var object_type_id: String = String(snapshot.get("object_type_id", "")).strip_edges()
	lines.append("Typ %s | Objekt %s" % [String(snapshot.get("type_id", "")), object_type_id if not object_type_id.is_empty() else "-"])
	lines.append("Schicht %s | %s" % [String(snapshot.get("ground_layer_state", "")), String(snapshot.get("object_layer_state", ""))])
	lines.append("Begehbar %s | Sichtblock %s | Deckung %d | Höhe %d | Objekthöhe %d" % [
		"ja" if bool(snapshot.get("walkable", false)) else "nein",
		"ja" if bool(snapshot.get("blocks_los", false)) else "nein",
		int(snapshot.get("cover_value", 0)),
		int(snapshot.get("height_level", 0)),
		int(snapshot.get("object_height", 0)),
	])
	lines.append("Drehung %.0f° | Größe %.2f" % [
		float(snapshot.get("object_rotation_degrees", 0.0)),
		float(snapshot.get("object_scale", OBJECT_SCALE_DEFAULT)),
	])
	lines.append("Sperre %s | Segmente %d | Einsatz %s" % [
		String(snapshot.get("blocker_type", "none")),
		int(snapshot.get("wall_segment_count", 0)),
		String(snapshot.get("wall_los_policy", "")),
	])
	if int(snapshot.get("truth_issue_count", 0)) > 0:
		lines.append("Probleme: %s" % ", ".join(PackedStringArray(snapshot.get("issues", PackedStringArray()))))
	return "\n".join(lines)


func _get_variant_count(value: Variant) -> int:
	if value is PackedStringArray:
		return value.size()
	if value is Array:
		return Array(value).size()
	return 0


func _refresh_map_settings_panel() -> void:
	var grid_size_label := get_node_or_null("UI/PropertyPanel/Margin/VBox/GridSizeLabel") as Label
	var mission_slot_spinbox := _get_mission_slot_spinbox()
	var map_name_line_edit := _get_map_name_line_edit()
	if grid_size_label == null or mission_slot_spinbox == null:
		return

	_is_refreshing_map_settings_controls = true
	if _terrain_map_data == null:
		grid_size_label.text = "Raster: -"
		mission_slot_spinbox.value = MIN_MISSION_SLOT_COUNT
		mission_slot_spinbox.editable = false
		if map_name_line_edit != null:
			map_name_line_edit.text = ""
			map_name_line_edit.editable = false
		_refresh_marker_editor_controls()
		_is_refreshing_map_settings_controls = false
		_apply_inspector_section_visibility()
		return

	var grid_size: Vector2i = _terrain_map_data.call("get_grid_size")
	if map_name_line_edit != null:
		map_name_line_edit.text = _get_current_map_name()
		map_name_line_edit.editable = true
	grid_size_label.text = "Raster: %d x %d" % [grid_size.x, grid_size.y]
	mission_slot_spinbox.value = clampi(int(_terrain_map_data.call("get_mission_slot_count")), MIN_MISSION_SLOT_COUNT, MAX_MISSION_SLOT_COUNT)
	mission_slot_spinbox.editable = true
	_refresh_marker_editor_controls()
	_is_refreshing_map_settings_controls = false
	_apply_inspector_section_visibility()


func _update_marker_controls(marker_id: String, marker_position: Vector2, has_marker: bool, can_assign: bool) -> void:
	var marker_label := _get_marker_label(marker_id)
	var marker_button := _get_marker_button(marker_id)
	if marker_label != null:
		if has_marker:
			marker_label.text = "%s: %d, %d" % [marker_id, int(round(marker_position.x)), int(round(marker_position.y))]
		else:
			marker_label.text = "%s: -" % marker_id
	if marker_button != null:
		marker_button.disabled = not can_assign


func _ensure_marker_editor_controls() -> void:
	var marker_title := get_node_or_null("UI/PropertyPanel/Margin/VBox/MarkersTitle") as Label
	if marker_title != null:
		marker_title.text = "Marker"
	var marker_help_label := get_node_or_null("UI/PropertyPanel/Margin/VBox/MarkerHelpLabel") as Label
	if marker_help_label != null:
		marker_help_label.text = "Marker kommen aus einer festen Liste. Einen hinzufügen, auf der Karte setzen oder ziehen, mit Doppelklick umbenennen und mit Entf löschen. Marker rasten auf Feldern ein und überlappen nicht."
		marker_help_label.tooltip_text = "Marker sind Anmerkungen auf der Karte. Startpunkte und Ziele fließen in den Einsatz ein; Notizen sowie Gefahren-, Beute- und Erkundungspunkte leiten spätere Inhalte."
	_hide_legacy_marker_rows()

	var marker_panel_parent := get_node_or_null("UI/PropertyPanel/Margin/VBox") as VBoxContainer
	if marker_panel_parent == null:
		return
	var marker_panel := marker_panel_parent.get_node_or_null("MarkerEditorPanel") as VBoxContainer
	if marker_panel == null:
		marker_panel = VBoxContainer.new()
		marker_panel.name = "MarkerEditorPanel"
		marker_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
		marker_panel.add_theme_constant_override("separation", 6)
		marker_panel_parent.add_child(marker_panel)

		var toolbar := HFlowContainer.new()
		toolbar.name = "MarkerToolbarRow"
		toolbar.add_theme_constant_override("h_separation", 6)
		toolbar.add_theme_constant_override("v_separation", 6)
		marker_panel.add_child(toolbar)

		var add_type_option := OptionButton.new()
		add_type_option.name = "AddMarkerTypeOption"
		add_type_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		add_type_option.tooltip_text = "Markertyp, der hinzugefügt wird. Das Infofeld erklärt den gewählten Typ."
		toolbar.add_child(add_type_option)

		var add_marker_button := Button.new()
		add_marker_button.name = "AddMarkerButton"
		add_marker_button.text = "Hinzufügen"
		add_marker_button.tooltip_text = "Den gewählten Markertyp anlegen. Einmalige Marker wie Startpunkte werden wiederverwendet statt doppelt angelegt."
		toolbar.add_child(add_marker_button)

		var marker_tool_button := Button.new()
		marker_tool_button.name = "MarkerToolButton"
		marker_tool_button.toggle_mode = true
		toolbar.add_child(marker_tool_button)
		_configure_tool_button(marker_tool_button, "Marker setzen", "Marker setzen: den gewählten Markertyp auf der Karte setzen oder vorhandene Marker ziehen.")

		var remove_marker_button := Button.new()
		remove_marker_button.name = "RemoveMarkerButton"
		remove_marker_button.text = "Entfernen"
		remove_marker_button.tooltip_text = "Den gewählten Marker von dieser Karte löschen."
		toolbar.add_child(remove_marker_button)

		var marker_list := ItemList.new()
		marker_list.name = "MarkerList"
		marker_list.select_mode = ItemList.SELECT_SINGLE
		marker_list.allow_reselect = true
		marker_list.custom_minimum_size = Vector2(0.0, 170.0)
		marker_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
		marker_list.tooltip_text = "Alle Marker dieser Karte. Doppelklick springt zum Marker."
		marker_panel.add_child(marker_list)

		var type_row := HBoxContainer.new()
		type_row.name = "SelectedMarkerTypeRow"
		type_row.add_theme_constant_override("separation", 6)
		marker_panel.add_child(type_row)

		var type_label := Label.new()
		type_label.text = "Typ:"
		type_row.add_child(type_label)

		var selected_type_option := OptionButton.new()
		selected_type_option.name = "SelectedMarkerTypeOption"
		selected_type_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		selected_type_option.tooltip_text = "Den Typ des gewählten Markers ändern; die Position bleibt."
		type_row.add_child(selected_type_option)

		var name_row := HBoxContainer.new()
		name_row.name = "SelectedMarkerNameRow"
		name_row.add_theme_constant_override("separation", 6)
		marker_panel.add_child(name_row)

		var name_label := Label.new()
		name_label.text = "Name:"
		name_row.add_child(name_label)

		var name_line_edit := LineEdit.new()
		name_line_edit.name = "MarkerNameLineEdit"
		name_line_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_line_edit.tooltip_text = "Anzeigename, der mit diesem Marker gespeichert wird."
		name_row.add_child(name_line_edit)

		var color_row := HBoxContainer.new()
		color_row.name = "SelectedMarkerColorRow"
		color_row.add_theme_constant_override("separation", 6)
		marker_panel.add_child(color_row)

		var color_label := Label.new()
		color_label.text = "Farbe:"
		color_row.add_child(color_label)

		var color_picker_button := ColorPickerButton.new()
		color_picker_button.name = "MarkerColorButton"
		color_picker_button.custom_minimum_size = Vector2(88.0, 0.0)
		color_picker_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		color_picker_button.tooltip_text = "Farbe des Markers in der Ansicht des Editors."
		color_row.add_child(color_picker_button)

		var marker_info_label := Label.new()
		marker_info_label.name = "MarkerInfoLabel"
		marker_info_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		marker_info_label.text = "Marker wählen, um ihn zu bearbeiten."
		marker_panel.add_child(marker_info_label)

		var interaction_binding_label := Label.new()
		interaction_binding_label.name = "InteractionBindingInspectorLabel"
		interaction_binding_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		interaction_binding_label.text = "Bindungen: -"
		interaction_binding_label.tooltip_text = "Nur lesen: Szenario-Bindungen für Türen, Computer und Haltezonen. Der Editor zeigt nur, welche Marker gebunden sind."
		marker_panel.add_child(interaction_binding_label)

	var existing_interaction_binding_label := marker_panel.get_node_or_null("InteractionBindingInspectorLabel") as Label
	if existing_interaction_binding_label == null:
		existing_interaction_binding_label = Label.new()
		existing_interaction_binding_label.name = "InteractionBindingInspectorLabel"
		existing_interaction_binding_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		existing_interaction_binding_label.text = "Bindungen: -"
		existing_interaction_binding_label.tooltip_text = "Nur lesen: Szenario-Bindungen für Türen, Computer und Haltezonen. Der Editor zeigt nur, welche Marker gebunden sind."
		marker_panel.add_child(existing_interaction_binding_label)

	_ensure_interaction_binding_editor_controls(marker_panel)

	var marker_tool_button := _get_marker_tool_button()
	if marker_tool_button != null:
		_configure_tool_button(marker_tool_button, "Marker setzen", "Marker setzen: den gewählten Markertyp auf der Karte setzen oder vorhandene Marker ziehen.")
	_populate_marker_type_options()
	_connect_marker_editor_signals()
	_refresh_marker_editor_controls()


func _ensure_interaction_binding_editor_controls(marker_panel: VBoxContainer) -> void:
	if marker_panel == null:
		return
	var editor_panel := marker_panel.get_node_or_null("InteractionBindingEditorPanel") as VBoxContainer
	if editor_panel != null:
		_populate_interaction_binding_editor_static_options()
		return

	var separator := HSeparator.new()
	separator.name = "InteractionBindingEditorSeparator"
	marker_panel.add_child(separator)

	editor_panel = VBoxContainer.new()
	editor_panel.name = "InteractionBindingEditorPanel"
	editor_panel.add_theme_constant_override("separation", 4)
	marker_panel.add_child(editor_panel)

	var title_label := Label.new()
	title_label.name = "InteractionBindingEditorTitle"
	title_label.text = "Interaktions-Bindung"
	editor_panel.add_child(title_label)

	var preset_row := HBoxContainer.new()
	preset_row.name = "InteractionBindingPresetRow"
	preset_row.add_theme_constant_override("separation", 4)
	editor_panel.add_child(preset_row)
	var preset_label := Label.new()
	preset_label.text = "Vorlage:"
	preset_row.add_child(preset_label)
	var preset_option := OptionButton.new()
	preset_option.name = "InteractionBindingPresetOption"
	preset_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preset_option.tooltip_text = "Felder der Bindung aus einer gängigen Vorlage füllen."
	preset_row.add_child(preset_option)

	var id_row := HBoxContainer.new()
	id_row.name = "InteractionBindingIdRow"
	id_row.add_theme_constant_override("separation", 4)
	editor_panel.add_child(id_row)
	var id_label := Label.new()
	id_label.text = "ID:"
	id_row.add_child(id_label)
	var id_line_edit := LineEdit.new()
	id_line_edit.name = "InteractionBindingIdLineEdit"
	id_line_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	id_line_edit.tooltip_text = "Feste Kennung der Interaktion im Szenario für den gewählten Marker."
	id_row.add_child(id_line_edit)

	var type_order_row := HBoxContainer.new()
	type_order_row.name = "InteractionBindingTypeOrderRow"
	type_order_row.add_theme_constant_override("separation", 4)
	editor_panel.add_child(type_order_row)
	var type_option := OptionButton.new()
	type_option.name = "InteractionBindingTypeOption"
	type_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	type_option.tooltip_text = "Art der Interaktion, wie sie im Szenario gespeichert wird."
	type_order_row.add_child(type_option)
	var order_option := OptionButton.new()
	order_option.name = "InteractionBindingOrderOption"
	order_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	order_option.tooltip_text = "Befehl des Kommandanten, der für diese Interaktion nötig ist."
	type_order_row.add_child(order_option)

	var timing_row := HBoxContainer.new()
	timing_row.name = "InteractionBindingTimingRow"
	timing_row.add_theme_constant_override("separation", 4)
	editor_panel.add_child(timing_row)
	var duration_spinbox := SpinBox.new()
	duration_spinbox.name = "InteractionBindingDurationSpinBox"
	duration_spinbox.min_value = 0.0
	duration_spinbox.max_value = 300.0
	duration_spinbox.step = 1.0
	duration_spinbox.tooltip_text = "Dauer des Haltens oder Bedienens in Sekunden."
	duration_spinbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	timing_row.add_child(duration_spinbox)
	var radius_spinbox := SpinBox.new()
	radius_spinbox.name = "InteractionBindingRadiusSpinBox"
	radius_spinbox.min_value = 1.0
	radius_spinbox.max_value = 1000.0
	radius_spinbox.step = 1.0
	radius_spinbox.tooltip_text = "Reichweite der Benutzung in Welteinheiten."
	radius_spinbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	timing_row.add_child(radius_spinbox)

	var gate_row := HBoxContainer.new()
	gate_row.name = "InteractionBindingGateRow"
	gate_row.add_theme_constant_override("separation", 4)
	editor_panel.add_child(gate_row)
	var team_line_edit := LineEdit.new()
	team_line_edit.name = "InteractionBindingTeamLineEdit"
	team_line_edit.placeholder_text = "team_alpha"
	team_line_edit.tooltip_text = "Optional: erforderliches Team. Leer heißt, jedes Team darf."
	team_line_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gate_row.add_child(team_line_edit)
	var step_line_edit := LineEdit.new()
	step_line_edit.name = "InteractionBindingStepLineEdit"
	step_line_edit.placeholder_text = "step/gate"
	step_line_edit.tooltip_text = "Optional: Schritt oder Tor, mit dem diese Interaktion im Einsatz verbunden ist."
	step_line_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gate_row.add_child(step_line_edit)

	var state_row := HBoxContainer.new()
	state_row.name = "InteractionBindingStateRow"
	state_row.add_theme_constant_override("separation", 4)
	editor_panel.add_child(state_row)
	var state_line_edit := LineEdit.new()
	state_line_edit.name = "InteractionBindingStateLineEdit"
	state_line_edit.placeholder_text = "required_state"
	state_line_edit.tooltip_text = "Optional: Zustand, der beim Abschluss dieses Schritts gesetzt wird."
	state_line_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	state_row.add_child(state_line_edit)
	var requires_line_edit := LineEdit.new()
	requires_line_edit.name = "InteractionBindingRequiresLineEdit"
	requires_line_edit.placeholder_text = "requires_step"
	requires_line_edit.tooltip_text = "Optional: Schritt, der zuerst abgeschlossen sein muss, bevor diese Interaktion möglich ist."
	requires_line_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	state_row.add_child(requires_line_edit)

	var action_row := HBoxContainer.new()
	action_row.name = "InteractionBindingActionRow"
	action_row.add_theme_constant_override("separation", 4)
	editor_panel.add_child(action_row)
	var apply_button := Button.new()
	apply_button.name = "InteractionBindingApplyButton"
	apply_button.text = "Übernehmen"
	apply_button.tooltip_text = "Eine Szenario-Bindung für den gewählten Marker anlegen oder ändern."
	action_row.add_child(apply_button)
	var remove_button := Button.new()
	remove_button.name = "InteractionBindingRemoveButton"
	remove_button.text = "Entfernen"
	remove_button.tooltip_text = "Die Szenario-Bindung des gewählten Markers entfernen."
	action_row.add_child(remove_button)

	var status_label := Label.new()
	status_label.name = "InteractionBindingEditorStatusLabel"
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	editor_panel.add_child(status_label)
	_populate_interaction_binding_editor_static_options()


func _ensure_mission_scenario_panel_controller():
	if _mission_scenario_panel_controller == null:
		_mission_scenario_panel_controller = MAP_EDITOR_MISSION_SCENARIO_PANEL_SCRIPT.new()
		_mission_scenario_panel_controller.call("setup", self)
	return _mission_scenario_panel_controller


func _ensure_mission_authoring_controls() -> void:
	_ensure_mission_scenario_panel_controller().call("ensure_controls")


func _ensure_authoring_status_controls() -> void:
	var panel_parent := get_node_or_null("UI/PropertyPanel/Margin/VBox") as VBoxContainer
	if panel_parent == null:
		return
	var status_panel := panel_parent.get_node_or_null("AuthoringStatusPanel") as VBoxContainer
	if status_panel == null:
		var separator := HSeparator.new()
		separator.name = "AuthoringStatusSeparator"
		panel_parent.add_child(separator)

		status_panel = VBoxContainer.new()
		status_panel.name = "AuthoringStatusPanel"
		status_panel.add_theme_constant_override("separation", 3)
		panel_parent.add_child(status_panel)

		var title_label := Label.new()
		title_label.name = "AuthoringStatusTitle"
		title_label.text = "Prüfung"
		status_panel.add_child(title_label)

		for label_name in ["AuthoringToolStatusLabel", "AuthoringValidationLabel", "AuthoringManifestLabel"]:
			var status_label := Label.new()
			status_label.name = label_name
			status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			status_panel.add_child(status_label)

		var insert_index: int = panel_parent.get_node_or_null("MapSettingsSeparator").get_index() if panel_parent.get_node_or_null("MapSettingsSeparator") != null else 3
		panel_parent.move_child(separator, insert_index)
		panel_parent.move_child(status_panel, insert_index + 1)
		var overlay_row := panel_parent.get_node_or_null("CheckOverlayRow")
		if overlay_row != null:
			panel_parent.move_child(overlay_row, status_panel.get_index() + 1)
	_refresh_authoring_status_controls()


func _tool_display_name(tool_id: String) -> String:
	match tool_id:
		AUTHORING_TOOL_SELECT:
			return "Auswählen"
		AUTHORING_TOOL_BRUSH:
			return "Boden malen" if _surface_paint_enabled else "Setzen"
		AUTHORING_TOOL_ERASER:
			return "Löschen"
		AUTHORING_TOOL_HEIGHT:
			return "Höhe"
		AUTHORING_TOOL_MARKER:
			return "Marker setzen"
		AUTHORING_TOOL_PATROL:
			return "Wegpunkte setzen"
		AUTHORING_TOOL_NETWORK_DRAG:
			return "Linie ziehen"
		AUTHORING_TOOL_ROTATE:
			return "Drehen"
	return tool_id


func _refresh_status_bar() -> void:
	var label := get_node_or_null("UI/StatusBar/StatusLabel") as Label
	if label == null:
		return
	var selected_grid: Vector2i = _selected_grid_position
	var tile_text: String = "Feld (%d, %d)" % [selected_grid.x, selected_grid.y] if selected_grid.x >= 0 and selected_grid.y >= 0 else "kein Feld gewählt"
	var type_text: String = _get_palette_type_display_name(_selected_type_id)
	var parts: PackedStringArray = PackedStringArray([_tool_display_name(_get_active_authoring_tool())])
	if not type_text.is_empty() and _brush_tool_enabled and not _surface_paint_enabled:
		parts.append(type_text)
	parts.append(tile_text)
	if not _status_validation_text.is_empty():
		parts.append(_status_validation_text)
	if not _status_note.is_empty():
		parts.append(_status_note)
	label.text = " · ".join(parts)
	label.tooltip_text = _status_note


func _set_status_note(note: String) -> void:
	_status_note = note
	_refresh_status_bar()


func _refresh_authoring_status_controls() -> void:
	var status_panel := get_node_or_null("UI/PropertyPanel/Margin/VBox/AuthoringStatusPanel") as VBoxContainer
	if status_panel == null:
		_refresh_status_bar()
		return
	var snapshot: Dictionary = _authoring_status_snapshot()
	var validation: Dictionary = Dictionary(snapshot.get("validation", {}))
	_status_validation_text = "Prüfung: %d Fehler, %d Hinweise" % [int(validation.get("error_count", 0)), int(validation.get("warning_count", 0))]
	_refresh_status_bar()
	var manifest: Dictionary = Dictionary(snapshot.get("map_manifest", {}))
	var tool_label := status_panel.get_node_or_null("AuthoringToolStatusLabel") as Label
	var validation_label := status_panel.get_node_or_null("AuthoringValidationLabel") as Label
	var manifest_label := status_panel.get_node_or_null("AuthoringManifestLabel") as Label
	if tool_label != null:
		var selected_grid: Vector2i = Vector2i(snapshot.get("selected_grid", Vector2i(-1, -1)))
		var selected_text: String = "(%d,%d)" % [selected_grid.x, selected_grid.y] if selected_grid.x >= 0 and selected_grid.y >= 0 else "-"
		tool_label.text = "Werkzeug: %s | Pinsel: %d | Feld: %s" % [
			_tool_display_name(String(snapshot.get("active_tool", "select"))),
			int(snapshot.get("brush_radius", 0)),
			selected_text,
		]
		tool_label.tooltip_text = "Werkzeug: aktuelle Arbeitsart. Pinsel ist der Radius beim Malen. Feld ist die gewählte Koordinate; „-“ heißt, es ist kein Feld gewählt."
	if validation_label != null:
		validation_label.text = "Prüfung: %s | Fehler: %d | Hinweise: %d" % [
			"in Ordnung" if bool(validation.get("valid", false)) else "bitte ansehen",
			int(validation.get("error_count", 0)),
			int(validation.get("warning_count", 0)),
		]
		validation_label.tooltip_text = _build_authoring_validation_tooltip(validation)
	if manifest_label != null:
		manifest_label.text = "Mehrspieler-Karte: %s" % _translate_manifest_state(String(manifest.get("state", "not_ready")))
		manifest_label.tooltip_text = "Mehrspieler-Karte: ob die Karte als Mehrspieler- oder Einsatzkarte bereit ist, abgeleitet aus dem Karten-Manifest."


func _translate_manifest_state(state: String) -> String:
	match state:
		"manifest_ready":
			return "bereit"
		"not_ready":
			return "nicht bereit"
		"map_needs_save":
			return "Karte erst speichern"
		"map_has_unsaved_changes":
			return "ungespeicherte Änderungen"
		"map_not_loaded":
			return "keine Karte geladen"
		"manifest_invalid":
			return "Manifest ungültig"
	return state.replace("_", " ")


func _authoring_status_snapshot() -> Dictionary:
	if _terrain_map_data == null or float(_terrain_map_data.call("get_regional_height_step")) <= 0.0:
		return get_map_editor_usability_snapshot(false)
	var key := [_terrain_map_data, _current_map_path, _current_scenario_path, _dirty, _scenario_dirty]
	if _regional_authoring_status.is_empty() or _regional_authoring_status_key != key:
		_regional_authoring_status_key = key
		_regional_authoring_status = get_authoring_validation_snapshot(false)
	return {
		"active_tool": _get_active_authoring_tool(),
		"brush_radius": _get_brush_radius(),
		"selected_grid": _selected_grid_position,
		"validation": _regional_authoring_status,
		"map_manifest": _regional_authoring_status.get("sections", {}).get("multiplayer", {}),
	}


func _build_authoring_validation_tooltip(validation: Dictionary) -> String:
	var errors: Array = Array(validation.get("errors", []))
	var warnings: Array = Array(validation.get("warnings", []))
	var lines: Array[String] = [
		"Fehler verhindern einen sauberen Export der Karte oder einen Probelauf.",
		"Hinweise sind spielbar, sollten aber geprüft werden, bevor die Karte als Einsatzkarte dient.",
	]
	if not errors.is_empty():
		lines.append("Fehler:")
		lines.append_array(_format_validation_tooltip_lines(errors, 4))
	if not warnings.is_empty():
		lines.append("Hinweise:")
		lines.append_array(_format_validation_tooltip_lines(warnings, 4))
	if errors.is_empty() and warnings.is_empty():
		lines.append("Keine Befunde in der Prüfung.")
	return "\n".join(lines)


func _format_validation_tooltip_lines(values: Array, max_items: int) -> Array[String]:
	var result: Array[String] = []
	var count: int = mini(values.size(), max_items)
	for index in range(count):
		result.append("- %s" % String(values[index]))
	if values.size() > max_items:
		result.append("- … %d weitere" % int(values.size() - max_items))
	return result


func _ensure_inspector_section_controls() -> void:
	var panel_parent := get_node_or_null("UI/PropertyPanel/Margin/VBox") as VBoxContainer
	if panel_parent == null:
		return
	_ensure_inspector_toggle(panel_parent, "MapSettingsToggle", INSPECTOR_SECTION_MAP_SETTINGS, "Karte", "Raster und Einsatzplätze")
	_ensure_inspector_toggle(panel_parent, "MarkersToggle", INSPECTOR_SECTION_MARKERS, "Marker", "Marker für Karte und Einsatz")
	_ensure_inspector_toggle(panel_parent, "MissionScenarioToggle", INSPECTOR_SECTION_MISSION_SCENARIO, "Auftrag", "Felder des Auftrags")
	_apply_inspector_section_visibility()


func _ensure_inspector_toggle(parent: VBoxContainer, node_name: String, section_id: String, title: String, tooltip: String) -> void:
	var button := parent.get_node_or_null(node_name) as Button
	if button == null:
		button = Button.new()
		button.name = node_name
		button.toggle_mode = true
		button.pressed.connect(_on_inspector_toggle_pressed.bind(section_id))
		parent.add_child(button)
	button.tooltip_text = _get_inspector_section_tooltip(section_id, tooltip)
	var anchor_node := _get_inspector_section_anchor(section_id)
	if anchor_node != null:
		parent.move_child(button, anchor_node.get_index())
	button.button_pressed = not bool(_inspector_section_collapsed.get(section_id, false))
	button.text = "%s %s" % ["v" if button.button_pressed else ">", title]
	button.visible = false # E3: Die Leiste links wechselt die Fenster; die Klappknoepfe bleiben nur als Schnittstelle.


func _get_inspector_section_tooltip(section_id: String, fallback_text: String) -> String:
	match section_id:
		INSPECTOR_SECTION_MAP_SETTINGS:
			return "Karte: Rastergröße, Karten-ID, Einsatzplätze und Angaben zur Karte."
		INSPECTOR_SECTION_MARKERS:
			return "Marker: Punkte für den Einsatz, Gegnerstarts, Ziele, Sammelpunkte und Notizen nur im Editor."
		INSPECTOR_SECTION_MISSION_SCENARIO:
			return "Auftrag: Einstellungen für einen Einsatz auf dieser Karte."
	return fallback_text


func _get_inspector_section_anchor(section_id: String) -> Node:
	match section_id:
		INSPECTOR_SECTION_MAP_SETTINGS:
			return get_node_or_null("UI/PropertyPanel/Margin/VBox/MapSettingsSeparator")
		INSPECTOR_SECTION_MARKERS:
			return get_node_or_null("UI/PropertyPanel/Margin/VBox/MarkersTitle")
		INSPECTOR_SECTION_MISSION_SCENARIO:
			return get_node_or_null("UI/PropertyPanel/Margin/VBox/MissionScenarioSeparator")
	return null


func _on_inspector_toggle_pressed(section_id: String) -> void:
	set_inspector_section_collapsed(section_id, not bool(_inspector_section_collapsed.get(section_id, false)))


func set_inspector_section_collapsed(section_id: String, collapsed: bool) -> bool:
	var normalized_section_id: String = section_id.strip_edges().to_lower()
	if not [
		INSPECTOR_SECTION_MAP_SETTINGS,
		INSPECTOR_SECTION_MARKERS,
		INSPECTOR_SECTION_MISSION_SCENARIO,
		INSPECTOR_SECTION_CHECK,
	].has(normalized_section_id):
		return false
	# E3: Ein Abschnitt ist ein Fenster der Leiste; es ist immer nur eines offen.
	var window_id: String = ""
	for candidate in RAIL_WINDOW_SECTIONS.keys():
		if String(RAIL_WINDOW_SECTIONS[candidate]) == normalized_section_id:
			window_id = String(candidate)
	if _editor_rail != null and not window_id.is_empty():
		if not collapsed:
			return open_editor_window(window_id)
		if _editor_rail.get_open_window_id() == window_id:
			_editor_rail.close_window()
		_inspector_section_collapsed[normalized_section_id] = true
		_apply_inspector_section_visibility()
		return true
	_inspector_section_collapsed[normalized_section_id] = collapsed
	_apply_inspector_section_visibility()
	return true


func _apply_inspector_section_visibility() -> void:
	_set_nodes_visible(_get_map_settings_section_nodes(), _is_inspector_section_visible(INSPECTOR_SECTION_MAP_SETTINGS))
	_set_nodes_visible(_get_marker_section_nodes(), _is_inspector_section_visible(INSPECTOR_SECTION_MARKERS))
	_set_nodes_visible(_get_mission_scenario_section_nodes(), _is_inspector_section_visible(INSPECTOR_SECTION_MISSION_SCENARIO))
	_set_nodes_visible(_get_check_section_nodes(), _is_inspector_section_visible(INSPECTOR_SECTION_CHECK))
	_refresh_inspector_toggle_labels()


func _refresh_inspector_toggle_labels() -> void:
	var label_by_button: Dictionary = {
		"MapSettingsToggle": "Karte",
		"MarkersToggle": "Marker",
		"MissionScenarioToggle": "Auftrag",
	}
	var section_by_button: Dictionary = {
		"MapSettingsToggle": INSPECTOR_SECTION_MAP_SETTINGS,
		"MarkersToggle": INSPECTOR_SECTION_MARKERS,
		"MissionScenarioToggle": INSPECTOR_SECTION_MISSION_SCENARIO,
	}
	for button_name in label_by_button.keys():
		var button := get_node_or_null("UI/PropertyPanel/Margin/VBox/%s" % String(button_name)) as Button
		if button == null:
			continue
		var visible: bool = _is_inspector_section_visible(String(section_by_button.get(button_name, "")))
		button.button_pressed = visible
		button.text = "%s %s" % ["v" if visible else ">", String(label_by_button.get(button_name, button_name))]


func _is_inspector_section_visible(section_id: String) -> bool:
	return not bool(_inspector_section_collapsed.get(section_id, false))


func _set_nodes_visible(nodes: Array, is_visible: bool) -> void:
	for node_variant in nodes:
		var control := node_variant as Control
		if control != null:
			control.visible = is_visible


func _get_map_settings_section_nodes() -> Array:
	return [
		get_node_or_null("UI/PropertyPanel/Margin/VBox/MapSettingsSeparator"),
		get_node_or_null("UI/PropertyPanel/Margin/VBox/MapSettingsTitle"),
		get_node_or_null("UI/PropertyPanel/Margin/VBox/MapNameRow"),
		get_node_or_null("UI/PropertyPanel/Margin/VBox/GridSizeLabel"),
		get_node_or_null("UI/PropertyPanel/Margin/VBox/MissionSlotRow"),
	]


func _get_marker_section_nodes() -> Array:
	return [
		get_node_or_null("UI/PropertyPanel/Margin/VBox/MarkersTitle"),
		get_node_or_null("UI/PropertyPanel/Margin/VBox/MarkerHelpLabel"),
		get_node_or_null("UI/PropertyPanel/Margin/VBox/SpawnAlphaRow"),
		get_node_or_null("UI/PropertyPanel/Margin/VBox/SpawnBravoRow"),
		get_node_or_null("UI/PropertyPanel/Margin/VBox/ObjectivePointRow"),
		get_node_or_null("UI/PropertyPanel/Margin/VBox/MarkerEditorPanel"),
	]


func _get_check_section_nodes() -> Array:
	return [
		get_node_or_null("UI/PropertyPanel/Margin/VBox/AuthoringStatusSeparator"),
		get_node_or_null("UI/PropertyPanel/Margin/VBox/AuthoringStatusPanel"),
		get_node_or_null("UI/PropertyPanel/Margin/VBox/CheckOverlayRow"),
	]


func _get_mission_scenario_section_nodes() -> Array:
	return [
		get_node_or_null("UI/PropertyPanel/Margin/VBox/MissionScenarioSeparator"),
		get_node_or_null("UI/PropertyPanel/Margin/VBox/MissionScenarioPanel"),
	]


func _tile_property_controls_are_visible() -> bool:
	var required_nodes: Array = [
		get_node_or_null("UI/ObjectPanel/Scroll/VBox/TitleLabel"),
		get_node_or_null("UI/ObjectPanel/Scroll/VBox/TileLabel"),
		get_node_or_null("UI/ObjectPanel/Scroll/VBox/TypeLabel"),
		get_node_or_null("UI/ObjectPanel/Scroll/VBox/HeightRow"),
		get_node_or_null("UI/ObjectPanel/Scroll/VBox/ObjectRotationRow"),
	]
	for node_variant in required_nodes:
		var control := node_variant as Control
		if control == null or not control.visible:
			return false
	# Die Kachel-Details sind eingeklappt, muessen aber vorhanden sein.
	for detail_node_path in ["DetailsBox/TerrainTruthInspectorLabel", "DetailsBox/WalkableCheckBox", "DetailsBox/CoverRow"]:
		if get_node_or_null("UI/ObjectPanel/Scroll/VBox/%s" % detail_node_path) == null:
			return false
	return true


func _add_scenario_line_edit_row(parent: VBoxContainer, row_name: String, label_text: String, line_edit_name: String) -> void:
	var row := HBoxContainer.new()
	row.name = row_name
	row.add_theme_constant_override("separation", 4)
	parent.add_child(row)
	var label := Label.new()
	label.text = label_text
	row.add_child(label)
	var line_edit := LineEdit.new()
	line_edit.name = line_edit_name
	line_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(line_edit)


func _add_scenario_option_row(parent: VBoxContainer, row_name: String, label_text: String, option_name: String, button_name: String, button_text: String) -> void:
	var row := HBoxContainer.new()
	row.name = row_name
	row.add_theme_constant_override("separation", 4)
	parent.add_child(row)
	var label := Label.new()
	label.text = label_text
	row.add_child(label)
	var option := OptionButton.new()
	option.name = option_name
	option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(option)
	var button := Button.new()
	button.name = button_name
	button.text = button_text
	row.add_child(button)


func _add_scenario_select_row(parent: VBoxContainer, row_name: String, label_text: String, option_name: String) -> void:
	var row := HBoxContainer.new()
	row.name = row_name
	row.add_theme_constant_override("separation", 4)
	parent.add_child(row)
	var label := Label.new()
	label.text = label_text
	row.add_child(label)
	var option := OptionButton.new()
	option.name = option_name
	option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(option)


func _add_scenario_spinbox_row(parent: VBoxContainer, row_name: String, label_text: String, spinbox_name: String, min_value: float, max_value: float, step_value: float) -> void:
	var row := HBoxContainer.new()
	row.name = row_name
	row.add_theme_constant_override("separation", 4)
	parent.add_child(row)
	var label := Label.new()
	label.text = label_text
	row.add_child(label)
	var spinbox := SpinBox.new()
	spinbox.name = spinbox_name
	spinbox.min_value = min_value
	spinbox.max_value = max_value
	spinbox.step = step_value
	spinbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spinbox)


func _connect_mission_authoring_signals() -> void:
	_ensure_mission_scenario_panel_controller().call("connect_signals")


func _refresh_mission_authoring_controls() -> void:
	_ensure_mission_scenario_panel_controller().call("refresh")
	_refresh_interaction_binding_inspector_controls()
	_refresh_interaction_binding_editor_controls()


func _ensure_mission_scenario():
	if _mission_scenario != null:
		return _mission_scenario
	_mission_scenario = _create_default_mission_scenario()
	_current_scenario_path = ""
	_scenario_dirty = false
	return _mission_scenario


func _create_default_mission_scenario():
	var map_path: String = _current_map_path if not _current_map_path.is_empty() else DEFAULT_NEW_MAP_PATH
	var scenario_id: String = "%s_scenario" % map_path.get_file().get_basename()
	var objective: Dictionary = {
		"capture_radius": 80.0,
	}
	if _terrain_map_data != null and bool(_terrain_map_data.call("has_marker", "objective_point")):
		objective["marker_id"] = "objective_point"
	else:
		objective["position"] = _get_selected_or_map_center_position(Vector2.ZERO)
	var enemy_ids: PackedStringArray = PackedStringArray(["enemy_delta", "enemy_echo"])
	var enemy_group: Dictionary = {
		"group_id": "red_test_group",
		"display_name": "Test Contacts",
		"team_id": "team_bravo",
		"enemy_ids": Array(enemy_ids),
		"tactics": ENEMY_TEAM_TACTICS_PROFILE_SCRIPT.call("serialize_config", ENEMY_TEAM_TACTICS_PROFILE_SCRIPT.call("get_default_config_for_map_size", _get_current_grid_size()), _get_current_grid_size()),
	}
	if _terrain_map_data != null and bool(_terrain_map_data.call("has_marker", "spawn_bravo")):
		enemy_group["spawn_marker_id"] = "spawn_bravo"
	else:
		enemy_group["spawn_position"] = _get_selected_or_map_center_position(Vector2.ZERO)
	return MISSION_SCENARIO_DATA_SCRIPT.new(
		{
			"version": 1,
			"scenario_id": scenario_id,
			"display_name": _scenario_display_name(scenario_id),
			"map_file_path": map_path,
			"time_limit_seconds": 900.0,
			"mission_slot_count_override": _get_current_map_mission_slot_count(),
			"objective": objective,
			"enemy_groups": [enemy_group],
			"wave_config": {
				"wave_count": 1,
				"units_per_wave": 2,
				"first_wave_delay_seconds": 0.0,
				"wave_delay_seconds": 90.0,
			},
			"patrol_bindings": _build_auto_patrol_bindings(enemy_ids),
			"briefing": {
				"title": _scenario_display_name(scenario_id),
				"summary": "Fuehre das Fireteam in den Einsatz und sichere das Zielgebiet.",
				"minimap_mode": "terrain_only",
				"objectives": ["Zielgebiet sichern"],
				"threats": ["Feindkontakt im Einsatzgebiet"],
				"recommended_loadout": [
					{
						"label": "Ausgewogenes Fireteam",
						"weapon_ids": ["rifle", "sniper", "rocket_launcher", "medictool"],
						"reason": "Reichweite, Anti-Armor und Support fuer den ersten Kontakt.",
					},
				],
			},
			"notes": ["Created by the tactical mission editor MVP."],
		}
	)


func _refresh_scenario_marker_options() -> void:
	var scenario = _ensure_mission_scenario()
	if scenario == null:
		return
	var objective: Dictionary = Dictionary(scenario.get("objective"))
	var objective_option := _get_scenario_option_button("ScenarioObjectiveOption")
	if objective_option != null:
		_populate_scenario_marker_option(
			objective_option,
			String(objective.get("marker_id", "")).strip_edges(),
			objective.has("position")
		)

	var spawn_option := _get_scenario_option_button("ScenarioSpawnOption")
	if spawn_option != null:
		var group: Dictionary = _get_primary_enemy_group()
		_populate_scenario_marker_option(
			spawn_option,
			String(group.get("spawn_marker_id", "")).strip_edges(),
			group.has("spawn_position")
		)


func _refresh_enemy_tactics_options() -> void:
	var group: Dictionary = _get_primary_enemy_group()
	var tactics: Dictionary = ENEMY_TEAM_TACTICS_PROFILE_SCRIPT.call("normalize_config", group.get("tactics", {}), _get_current_grid_size())
	_populate_string_option(
		_get_scenario_option_button("ScenarioEnemyTacticProfileOption"),
		ENEMY_TEAM_TACTICS_PROFILE_SCRIPT.call("get_profile_ids"),
		String(tactics.get("profile_id", ""))
	)
	_populate_string_option(
		_get_scenario_option_button("ScenarioEnemySecurityModeOption"),
		ENEMY_TEAM_TACTICS_PROFILE_SCRIPT.call("get_security_modes"),
		String(tactics.get("security_mode", ""))
	)
	_populate_string_option(
		_get_scenario_option_button("ScenarioEnemyFacingOption"),
		ENEMY_TEAM_TACTICS_PROFILE_SCRIPT.call("get_facing_options"),
		String(tactics.get("facing", ""))
	)
	_populate_string_option(
		_get_scenario_option_button("ScenarioEnemyHeavyRoleOption"),
		ENEMY_TEAM_TACTICS_PROFILE_SCRIPT.call("get_heavy_weapon_roles"),
		String(tactics.get("heavy_weapon_role", "none"))
	)
	_populate_optional_string_option(
		_get_scenario_option_button("ScenarioEnemyATWeaponOption"),
		ENEMY_TEAM_TACTICS_PROFILE_SCRIPT.call("get_anti_armor_weapon_ids"),
		String(tactics.get("weapon_id", ""))
	)
	_populate_string_option(
		_get_scenario_option_button("ScenarioAirAssetRiskOption"),
		ENEMY_TEAM_TACTICS_PROFILE_SCRIPT.call("get_air_asset_risk_profiles"),
		String(tactics.get("air_asset_risk_profile", Dictionary(_ensure_mission_scenario().call("get_air_asset_risk_config")).get("profile_id", "none")))
	)
	_populate_optional_marker_option(
		_get_scenario_option_button("ScenarioLZThreatZoneOption"),
		String(tactics.get("lz_threat_zone_id", Dictionary(_ensure_mission_scenario().call("get_air_asset_risk_config")).get("lz_threat_zone_id", "")))
	)
	_populate_string_option(
		_get_scenario_option_button("ScenarioCommIntensityOption"),
		ENEMY_TEAM_TACTICS_PROFILE_SCRIPT.call("get_communication_intensities"),
		String(tactics.get("communication_intensity", Dictionary(_ensure_mission_scenario().call("get_tactical_authoring_config")).get("communication_intensity", "normal")))
	)


func _populate_string_option(option_button: OptionButton, values: PackedStringArray, selected_value: String) -> void:
	if option_button == null:
		return
	option_button.clear()
	var selected_index: int = -1
	var normalized_selected: String = selected_value.strip_edges().to_lower()
	for value_variant in values:
		var value: String = String(value_variant).strip_edges()
		if value.is_empty():
			continue
		option_button.add_item(_format_option_label(value))
		option_button.set_item_metadata(option_button.item_count - 1, value)
		if value == normalized_selected:
			selected_index = option_button.item_count - 1
	if selected_index < 0 and option_button.item_count > 0:
		selected_index = 0
	if selected_index >= 0:
		option_button.select(selected_index)


func _populate_optional_string_option(option_button: OptionButton, values: PackedStringArray, selected_value: String) -> void:
	if option_button == null:
		return
	var options: PackedStringArray = PackedStringArray(["none"])
	for value in values:
		if not options.has(String(value)):
			options.append(String(value))
	_populate_string_option(option_button, options, selected_value if not selected_value.strip_edges().is_empty() else "none")


func _populate_optional_marker_option(option_button: OptionButton, selected_marker_id: String) -> void:
	if option_button == null:
		return
	option_button.clear()
	option_button.add_item("Keine")
	option_button.set_item_metadata(0, "")
	var selected_index: int = 0
	if _terrain_map_data != null:
		for marker_id in PackedStringArray(_terrain_map_data.call("get_marker_ids")):
			var marker_text: String = String(marker_id)
			option_button.add_item(marker_text)
			option_button.set_item_metadata(option_button.item_count - 1, marker_text)
			if marker_text == selected_marker_id:
				selected_index = option_button.item_count - 1
	if not selected_marker_id.is_empty() and selected_index == 0:
		option_button.add_item(selected_marker_id)
		option_button.set_item_metadata(option_button.item_count - 1, selected_marker_id)
		selected_index = option_button.item_count - 1
	option_button.select(selected_index)


## Deutsche Anzeigenamen fuer die Rohwerte der Auftrags- und Marker-Auswahlfelder (Taktikprofil, Sicherung, Blickrichtung,
## Schwerwaffe, Luftrisiko, Funk, Interaktionsart und -reihenfolge). Die Werte selbst (Metadaten) bleiben unveraendert.
const OPTION_LABELS_DE: Dictionary = {
	"none": "Keine", "auto": "Automatisch", "low": "Niedrig", "normal": "Normal", "high": "Hoch",
	"guard_hold": "Wache halten", "patrol_probe": "Streife mit Vorstoß", "aggressive_push": "Offensiver Vorstoß",
	"defensive_cover": "Verteidigung aus der Deckung", "sniper_watch": "Scharfschützen-Überwachung",
	"directional": "Richtung", "360": "Rundum (360°)", "patrol": "Streife", "cover_arc": "Deckungsbogen", "overwatch": "Überwachung",
	"north": "Norden", "north_east": "Nordosten", "east": "Osten", "south_east": "Südosten",
	"south": "Süden", "south_west": "Südwesten", "west": "Westen", "north_west": "Nordwesten",
	"anti_armor": "Panzerabwehr", "support": "Unterstützung", "marksman": "Präzisionsschütze",
	"watch_warning": "Beobachtung und Warnung", "strike_capable": "Kann Angriffe fliegen", "loss_capable": "Kann Verluste verursachen",
	"door": "Tür", "computer": "Computer", "hold_zone": "Haltezone",
	"take": "Einnehmen", "hold": "Halten", "defend": "Verteidigen", "operate": "Bedienen", "breach": "Aufbrechen",
	"rocket_launcher": "Raketenwerfer", "rail_gun": "Schienenkanone",
	"terrain_brush": "Setzen", "select": "Auswählen", "eraser": "Löschen", "height": "Höhe", "marker": "Marker", "rotate": "Drehen",
}


func _format_option_label(value: String) -> String:
	var normalized_value: String = value.strip_edges()
	if normalized_value.is_empty():
		return ""
	if OPTION_LABELS_DE.has(normalized_value.to_lower()):
		return String(OPTION_LABELS_DE[normalized_value.to_lower()])
	return normalized_value.replace("_", " ").capitalize()


func _populate_scenario_marker_option(option_button: OptionButton, selected_marker_id: String, use_position: bool) -> void:
	var previous_selection: String = selected_marker_id
	if use_position:
		previous_selection = SCENARIO_POSITION_META
	option_button.clear()
	var selected_index: int = -1
	if _terrain_map_data != null:
		for marker_id in PackedStringArray(_terrain_map_data.call("get_marker_ids")):
			var marker_text: String = String(marker_id)
			option_button.add_item(marker_text)
			option_button.set_item_metadata(option_button.item_count - 1, marker_text)
			if marker_text == previous_selection:
				selected_index = option_button.item_count - 1
	if not selected_marker_id.is_empty() and selected_index < 0:
		option_button.add_item(selected_marker_id)
		option_button.set_item_metadata(option_button.item_count - 1, selected_marker_id)
		selected_index = option_button.item_count - 1
	option_button.add_item("Position")
	option_button.set_item_metadata(option_button.item_count - 1, SCENARIO_POSITION_META)
	if previous_selection == SCENARIO_POSITION_META:
		selected_index = option_button.item_count - 1
	if selected_index < 0 and option_button.item_count > 0:
		selected_index = 0
	if selected_index >= 0:
		option_button.select(selected_index)


func _sync_mission_scenario_from_controls() -> void:
	_ensure_mission_scenario_panel_controller().call("sync_from_controls")


func _apply_tactical_authoring_from_controls(scenario, group: Dictionary) -> void:
	if scenario == null:
		return
	var tactical_authoring: Dictionary = Dictionary(scenario.call("get_tactical_authoring_config")).duplicate(true)
	var tactics: Dictionary = Dictionary(group.get("tactics", {}))
	var risk: Dictionary = Dictionary(tactical_authoring.get("air_asset_risk", {})).duplicate(true)
	risk["profile_id"] = String(tactics.get("air_asset_risk_profile", risk.get("profile_id", "none"))).strip_edges().to_lower()
	risk["enemy_group_id"] = String(group.get("group_id", risk.get("enemy_group_id", ""))).strip_edges()
	risk["lz_threat_zone_id"] = String(tactics.get("lz_threat_zone_id", risk.get("lz_threat_zone_id", ""))).strip_edges()
	risk["warning_required_before_damage"] = bool(risk.get("warning_required_before_damage", true))
	tactical_authoring["air_asset_risk"] = risk
	tactical_authoring["communication_intensity"] = String(tactics.get("communication_intensity", tactical_authoring.get("communication_intensity", "normal"))).strip_edges().to_lower()
	scenario.set("tactical_authoring", tactical_authoring)


func _get_primary_enemy_group() -> Dictionary:
	if _mission_scenario == null:
		return {}
	var groups: Array = Array(_mission_scenario.get("enemy_groups"))
	if groups.is_empty():
		return {}
	return Dictionary(groups[0])


func _get_current_map_mission_slot_count() -> int:
	if _terrain_map_data == null or not _terrain_map_data.has_method("get_mission_slot_count"):
		return -1
	return int(_terrain_map_data.call("get_mission_slot_count"))


func _get_current_grid_size() -> Vector2i:
	if _terrain_map_data != null and _terrain_map_data.has_method("get_grid_size"):
		return _terrain_map_data.call("get_grid_size")
	return DEFAULT_NEW_MAP_GRID_SIZE


## Anzeigename eines Szenarios; nur die Anzeige, die ID bleibt unverändert.
func _scenario_display_name(scenario_id: String) -> String:
	if scenario_id == DEFAULT_NEW_MAP_NAME + "_scenario":
		return "Neues Szenario"
	return scenario_id.capitalize()


func _build_default_scenario_id() -> String:
	var map_basename: String = _current_map_path.get_file().get_basename() if not _current_map_path.is_empty() else "mission"
	return "%s_scenario" % map_basename


func _get_selected_option_metadata(option_name: String) -> String:
	var option_button := _get_scenario_option_button(option_name)
	if option_button == null or option_button.selected < 0 or option_button.selected >= option_button.item_count:
		return ""
	return String(option_button.get_item_metadata(option_button.selected)).strip_edges()


func _get_selected_or_existing_position(container: Dictionary, fallback_position: Vector2, key: String = "position") -> Vector2:
	if container.has(key):
		return _coerce_vector2(container.get(key, fallback_position), fallback_position)
	return fallback_position


func _get_selected_or_map_center_position(fallback_position: Vector2) -> Vector2:
	var selected_tile = _get_selected_tile()
	if selected_tile != null:
		return selected_tile.world_position
	if _terrain_map_data != null and _terrain_registry != null:
		var grid_size: Vector2i = _terrain_map_data.call("get_grid_size")
		if grid_size.x > 0 and grid_size.y > 0:
			return _terrain_registry.grid_to_world(Vector2i(floori(float(grid_size.x) * 0.5), floori(float(grid_size.y) * 0.5)))
	return fallback_position


func _get_required_selected_tile_world_position(feedback_text: String):
	var selected_tile = _get_selected_tile()
	if selected_tile != null:
		return Vector2(selected_tile.world_position)
	_scenario_feedback_text = feedback_text
	_refresh_mission_authoring_controls()
	return null


func _build_auto_patrol_bindings(enemy_ids: PackedStringArray) -> Array:
	var result: Array = []
	if _terrain_map_data == null or not _terrain_map_data.has_method("get_patrol_paths"):
		return result
	var patrol_paths: Dictionary = Dictionary(_terrain_map_data.call("get_patrol_paths"))
	for enemy_id in enemy_ids:
		var normalized_enemy_id: String = String(enemy_id).strip_edges()
		if normalized_enemy_id.is_empty() or not patrol_paths.has(normalized_enemy_id):
			continue
		result.append(
			{
				"binding_id": "%s_patrol" % normalized_enemy_id,
				"target_id": normalized_enemy_id,
				"patrol_path_id": normalized_enemy_id,
				"mode": "pre_contact",
			}
		)
	return result


func _parse_string_list(text: String) -> PackedStringArray:
	var result: PackedStringArray = PackedStringArray()
	for raw_item in text.split(",", false):
		var item: String = String(raw_item).strip_edges()
		if not item.is_empty() and not result.has(item):
			result.append(item)
	return result


func _format_patrol_bindings_text(patrol_bindings: Array) -> String:
	var entries: PackedStringArray = PackedStringArray()
	for binding_variant in patrol_bindings:
		var binding: Dictionary = Dictionary(binding_variant)
		var target_id: String = String(binding.get("target_id", "")).strip_edges()
		var patrol_path_id: String = String(binding.get("patrol_path_id", "")).strip_edges()
		if target_id.is_empty() or patrol_path_id.is_empty():
			continue
		entries.append("%s:%s" % [target_id, patrol_path_id])
	return ", ".join(entries)


func _parse_patrol_bindings_text(text: String) -> Array:
	var result: Array = []
	for raw_entry in text.split(",", false):
		var entry: String = String(raw_entry).strip_edges()
		if entry.is_empty():
			continue
		var parts: PackedStringArray = entry.split(":", false)
		var target_id: String = String(parts[0]).strip_edges()
		var patrol_path_id: String = String(parts[1]).strip_edges() if parts.size() > 1 else target_id
		if target_id.is_empty() or patrol_path_id.is_empty():
			continue
		result.append(
			{
				"binding_id": "%s_patrol" % target_id,
				"target_id": target_id,
				"patrol_path_id": patrol_path_id,
				"mode": "pre_contact",
			}
		)
	return result


func _build_mission_scenario_info_text() -> String:
	var scenario = _ensure_mission_scenario()
	if scenario == null:
		return ""
	var validation: Dictionary = Dictionary(scenario.call("validate"))
	var base_text: String = _scenario_feedback_text
	if bool(validation.get("valid", false)):
		if base_text.is_empty():
			base_text = "Auftrag in Ordnung."
	else:
		var errors: PackedStringArray = PackedStringArray(validation.get("errors", PackedStringArray()))
		var error_text: String = "; ".join(errors)
		base_text = "%s%s" % [base_text + "\n" if not base_text.is_empty() else "", error_text]
	return base_text


func _mark_scenario_dirty(is_dirty: bool) -> void:
	_regional_authoring_status.clear()
	_scenario_dirty = is_dirty
	_queue_editor_ui_refresh(EDITOR_UI_REFRESH_TOOL_STATE)
	var panel := _get_mission_scenario_panel()
	if panel == null:
		return
	var path_label := panel.get_node_or_null("ScenarioPathLabel") as Label
	if path_label != null:
		path_label.text = "Auftrag: %s%s" % [_current_scenario_path if not _current_scenario_path.is_empty() else "(neu)", " *" if _scenario_dirty else ""]


func _coerce_vector2(value: Variant, fallback: Vector2) -> Vector2:
	if value is Vector2:
		return value
	if value is Vector2i:
		return Vector2(value.x, value.y)
	if typeof(value) == TYPE_DICTIONARY:
		var value_dict: Dictionary = Dictionary(value)
		return Vector2(float(value_dict.get("x", fallback.x)), float(value_dict.get("y", fallback.y)))
	return fallback


func load_mission_scenario_for_editor(path: String) -> bool:
	var prepared: Dictionary = _prepare_mission_scenario_load(path)
	if prepared.is_empty():
		return false
	_apply_prepared_mission_scenario(prepared)
	return true


## The file dialog prepares both inputs before asking to discard either draft.
## An incomplete but parseable mission remains editable; load failures do not.
func _prepare_mission_scenario_load(path: String) -> Dictionary:
	var normalized_path: String = path.strip_edges()
	if normalized_path.is_empty():
		return {}
	var scenario_version: String = ATOMIC_VERSION_WRITER.file_version(normalized_path)
	var scenario = MISSION_SCENARIO_DATA_SCRIPT.call("load_from_file", normalized_path)
	if scenario == null or not PackedStringArray(scenario.get("_load_issues")).is_empty() or scenario_version != ATOMIC_VERSION_WRITER.file_version(normalized_path):
		_scenario_feedback_text = "Auftrag konnte nicht geladen werden: %s" % normalized_path
		_refresh_mission_authoring_controls()
		return {}
	var scenario_map_path: String = String(scenario.get("map_file_path")).strip_edges()
	if scenario_map_path.is_empty() or not FileAccess.file_exists(scenario_map_path):
		_scenario_feedback_text = "Karte des Auftrags fehlt: %s" % scenario_map_path
		_refresh_mission_authoring_controls()
		return {}
	var prepared_map = null
	var map_version: String = ATOMIC_VERSION_WRITER.file_version(scenario_map_path)
	if scenario_map_path != _current_map_path:
		prepared_map = TERRAIN_MAP_DATA_SCRIPT.call("load_from_file", scenario_map_path)
		if prepared_map == null or bool(prepared_map.call("has_load_issue")) or prepared_map.call("get_tiles").is_empty() or map_version != ATOMIC_VERSION_WRITER.file_version(scenario_map_path):
			_scenario_feedback_text = "Karte des Auftrags konnte nicht geladen werden: %s" % scenario_map_path
			_refresh_mission_authoring_controls()
			return {}
	return {"scenario": scenario, "path": normalized_path, "map_path": scenario_map_path, "map": prepared_map, "map_version": map_version, "scenario_version": scenario_version}


func request_mission_scenario_load(path: String) -> void:
	_pending_scenario_load.clear()
	var prepared: Dictionary = _prepare_mission_scenario_load(path)
	if prepared.is_empty():
		return
	var replaces_map: bool = String(prepared.map_path) != _current_map_path
	if _scenario_dirty or (_dirty and replaces_map):
		_pending_scenario_load = prepared
		_open_dirty_confirmation("load_scenario")
		return
	_apply_prepared_mission_scenario(prepared)


func _apply_prepared_mission_scenario(prepared: Dictionary) -> void:
	var scenario = prepared.scenario
	_mission_scenario = scenario
	_current_scenario_path = String(prepared.path)
	_scenario_version = String(prepared.scenario_version)
	_scenario_feedback_text = "Auftrag geladen."
	_mark_scenario_dirty(false)
	var scenario_map_path: String = String(prepared.map_path)
	if scenario_map_path != _current_map_path:
		_load_map(scenario_map_path, prepared.map, String(prepared.map_version))
	else:
		_refresh_mission_authoring_controls()


func save_mission_scenario_from_editor(path: String = "") -> Error:
	_sync_mission_scenario_from_controls()
	var scenario = _ensure_mission_scenario()
	if scenario == null:
		return ERR_CANT_CREATE
	var save_path: String = path.strip_edges()
	if save_path.is_empty():
		save_path = _current_scenario_path
	if save_path.is_empty():
		save_path = DEFAULT_SCENARIO_PATH
	# Nacharbeit ED6, zweite Sicherung: eine Auftragsdatei einer anderen Karte wird nicht still umgehaengt (vor dem Abgleich,
	# der sonst die Anker dieser Karte entfernt).
	var foreign_map: String = _scenario_file_map_path(save_path)
	var own_map: String = _current_map_path if not _current_map_path.is_empty() else DEFAULT_NEW_MAP_PATH
	if not foreign_map.is_empty() and foreign_map != own_map:
		_scenario_feedback_text = "Auftrag nicht gespeichert: %s gehört zu einer anderen Karte (%s). Unter anderem Namen speichern." % [save_path.get_file(), foreign_map.get_file()]
		_refresh_mission_authoring_controls()
		return ERR_FILE_ALREADY_IN_USE
	_sync_object_anchors() # E2-Verdrahtung: auch vor dem Live-Test (der speichert über diese Funktion)
	scenario.set("map_file_path", _current_map_path if not _current_map_path.is_empty() else DEFAULT_NEW_MAP_PATH)
	var expected_version: String = _scenario_version if save_path == _current_scenario_path else ATOMIC_VERSION_WRITER.file_version(save_path)
	var save_error: Error = scenario.call("save_to_file", save_path, expected_version)
	if save_error != OK:
		if save_error == ERR_FILE_ALREADY_IN_USE:
			_scenario_feedback_text = "Auftrag wurde zwischenzeitlich geändert. Bitte neu laden oder unter anderem Namen speichern."
		elif save_error == ERR_BUSY:
			_scenario_feedback_text = "Auftrag konnte nicht gespeichert werden: Eine zweite laufende Spiel- oder Editorinstanz verwendet die Datei gerade oder ein früherer Speicherfehler in diesem Lauf sperrt sie. Bitte die andere Instanz schließen bzw. neu starten; eine Sperre nach einem Absturz wird automatisch aufgehoben."
		elif save_error == ERR_UNAVAILABLE:
			_scenario_feedback_text = "Auftrag konnte nicht gespeichert werden: Die Windows-Speicherkomponente fehlt. Installation reparieren."
		else:
			_scenario_feedback_text = "Auftrag konnte nicht gespeichert werden: %s" % save_path
		_refresh_mission_authoring_controls()
		return save_error
	_current_scenario_path = save_path
	_scenario_version = String(scenario.get("last_saved_version"))
	_scenario_feedback_text = "Auftrag gespeichert."
	_mark_scenario_dirty(false)
	_refresh_mission_authoring_controls()
	return OK


## Karte, zu der eine vorhandene Auftragsdatei gehoert ("" = Datei fehlt oder ohne Karte).
func _scenario_file_map_path(path: String) -> String:
	if path.is_empty() or not FileAccess.file_exists(path):
		return ""
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (parsed is Dictionary):
		return ""
	return String(Dictionary(parsed).get("map_file_path", "")).strip_edges()


func set_mission_scenario_authoring_fields(data: Dictionary) -> void:
	var base_data: Dictionary = Dictionary(_ensure_mission_scenario().call("to_dict"))
	for key_variant in data.keys():
		base_data[key_variant] = data.get(key_variant)
	if not base_data.has("map_file_path") or String(base_data.get("map_file_path", "")).strip_edges().is_empty():
		base_data["map_file_path"] = _current_map_path if not _current_map_path.is_empty() else DEFAULT_NEW_MAP_PATH
	_mission_scenario = MISSION_SCENARIO_DATA_SCRIPT.new(base_data)
	_scenario_feedback_text = "Felder des Auftrags aktualisiert."
	_mark_scenario_dirty(true)
	_refresh_mission_authoring_controls()


func set_enemy_tactics_authoring_fields(data: Dictionary) -> void:
	var scenario = _ensure_mission_scenario()
	if scenario == null:
		return
	var groups: Array = Array(scenario.get("enemy_groups")).duplicate(true)
	var group: Dictionary = _get_primary_enemy_group().duplicate(true)
	if group.is_empty():
		group = {
			"group_id": "red_test_group",
			"display_name": "Test Contacts",
			"team_id": "team_bravo",
			"enemy_ids": ["enemy_delta", "enemy_echo"],
		}
	group["tactics"] = ENEMY_TEAM_TACTICS_PROFILE_SCRIPT.call("serialize_config", data, _get_current_grid_size())
	if groups.is_empty():
		groups.append(group)
	else:
		groups[0] = group
	scenario.set("enemy_groups", groups)
	_scenario_feedback_text = "Gegnertaktik aktualisiert."
	_mark_scenario_dirty(true)
	_refresh_mission_authoring_controls()


func set_tactical_profile_authoring_fields(data: Dictionary) -> void:
	set_enemy_tactics_authoring_fields(data)
	var scenario = _ensure_mission_scenario()
	if scenario == null:
		return
	var tactical_authoring: Dictionary = Dictionary(scenario.call("get_tactical_authoring_config")).duplicate(true)
	if data.has("communication_intensity"):
		tactical_authoring["communication_intensity"] = String(data.get("communication_intensity", "normal")).strip_edges().to_lower()
	var risk: Dictionary = Dictionary(tactical_authoring.get("air_asset_risk", {})).duplicate(true)
	if data.has("air_asset_risk_profile"):
		risk["profile_id"] = String(data.get("air_asset_risk_profile", "none")).strip_edges().to_lower()
	if data.has("lz_threat_zone_id"):
		risk["lz_threat_zone_id"] = String(data.get("lz_threat_zone_id", "")).strip_edges()
	if data.has("enemy_group_id"):
		risk["enemy_group_id"] = String(data.get("enemy_group_id", "")).strip_edges()
	tactical_authoring["air_asset_risk"] = risk
	scenario.set("tactical_authoring", tactical_authoring)
	_scenario_feedback_text = "Taktikprofil aktualisiert."
	_mark_scenario_dirty(true)
	_refresh_mission_authoring_controls()


func set_mission_briefing_authoring_fields(data: Dictionary) -> void:
	var base_data: Dictionary = Dictionary(_ensure_mission_scenario().call("to_dict"))
	base_data["briefing"] = data.duplicate(true)
	_mission_scenario = MISSION_SCENARIO_DATA_SCRIPT.new(base_data)
	_scenario_feedback_text = "Einsatzbesprechung aktualisiert."
	_mark_scenario_dirty(true)
	_refresh_mission_authoring_controls()


func get_enemy_tactics_authoring_snapshot() -> Dictionary:
	_ensure_mission_scenario()
	var group: Dictionary = _get_primary_enemy_group()
	return ENEMY_TEAM_TACTICS_PROFILE_SCRIPT.call("normalize_config", group.get("tactics", {}), _get_current_grid_size())


func get_tactical_profile_authoring_snapshot() -> Dictionary:
	var scenario = _ensure_mission_scenario()
	if scenario == null:
		return {}
	var group: Dictionary = _get_primary_enemy_group()
	var tactics: Dictionary = ENEMY_TEAM_TACTICS_PROFILE_SCRIPT.call("normalize_config", group.get("tactics", {}), _get_current_grid_size())
	var tactical_authoring: Dictionary = Dictionary(scenario.call("get_tactical_authoring_config")).duplicate(true)
	return {
		"group_id": String(group.get("group_id", "")),
		"profile_id": String(tactics.get("profile_id", "")),
		"security_mode": String(tactics.get("security_mode", "")),
		"facing": String(tactics.get("facing", "")),
		"heavy_weapon_role": String(tactics.get("heavy_weapon_role", "none")),
		"weapon_id": String(tactics.get("weapon_id", "")),
		"anti_armor_threat": bool(tactics.get("anti_armor_threat", false)),
		"air_asset_risk_profile": String(tactics.get("air_asset_risk_profile", Dictionary(tactical_authoring.get("air_asset_risk", {})).get("profile_id", "none"))),
		"lz_threat_zone_id": String(tactics.get("lz_threat_zone_id", Dictionary(tactical_authoring.get("air_asset_risk", {})).get("lz_threat_zone_id", ""))),
		"communication_intensity": String(tactics.get("communication_intensity", tactical_authoring.get("communication_intensity", "normal"))),
		"tactical_authoring": tactical_authoring,
		"help_id": "map_editor.tactical_profile",
		"ui_sets_gameplay_truth": false,
	}


func get_mission_briefing_authoring_snapshot() -> Dictionary:
	var scenario = _ensure_mission_scenario()
	if scenario == null:
		return {}
	return Dictionary(scenario.call("get_briefing")).duplicate(true)


func get_current_mission_scenario_dict() -> Dictionary:
	_sync_mission_scenario_from_controls()
	var scenario = _ensure_mission_scenario()
	if scenario == null:
		return {}
	return Dictionary(scenario.call("to_dict")).duplicate(true)


func create_live_test_scene_from_current_scenario():
	var save_path: String = _current_scenario_path if not _current_scenario_path.is_empty() else LIVE_TEST_SCENARIO_SCRATCH_PATH
	var save_error: Error = save_mission_scenario_from_editor(save_path)
	if save_error != OK:
		return null
	var packed_scene: PackedScene = load(LIVE_TEST_SCENE_PATH)
	if packed_scene == null:
		_scenario_feedback_text = "Szene für den Livetest fehlt."
		_refresh_mission_authoring_controls()
		return null
	var scene := packed_scene.instantiate()
	var mission_setup := scene.get_node_or_null("MissionSetup")
	if mission_setup != null:
		mission_setup.set("force_hex_tactical_runtime", true)
		mission_setup.set("scenario_file_path", save_path)
	return scene


func set_authoring_tool(tool_id: String) -> bool:
	var normalized_tool_id: String = tool_id.strip_edges().to_lower()
	if normalized_tool_id.is_empty():
		normalized_tool_id = "select"
	if not ["select", "selection", "terrain_brush", "brush", "eraser", "erase", "height", "marker", "patrol", "network", "network_drag", "rotate"].has(normalized_tool_id):
		return false
	var canonical_tool_id: String = normalized_tool_id
	match normalized_tool_id:
		"selection":
			canonical_tool_id = AUTHORING_TOOL_SELECT
		"brush":
			canonical_tool_id = AUTHORING_TOOL_BRUSH
		"erase":
			canonical_tool_id = AUTHORING_TOOL_ERASER
		"network":
			canonical_tool_id = AUTHORING_TOOL_NETWORK_DRAG
	if canonical_tool_id == AUTHORING_TOOL_BRUSH:
		_surface_paint_enabled = false
	_apply_tool_state(canonical_tool_id)
	return true


func select_grid_for_authoring(grid_position: Vector2i) -> bool:
	if _terrain_map_data == null:
		return false
	var tile_data = _terrain_map_data.call("get_tile_at_grid", grid_position)
	if tile_data == null:
		return false
	_set_selected_grid_position(grid_position)
	_queue_editor_ui_refresh(EDITOR_UI_REFRESH_SELECTION | EDITOR_UI_REFRESH_PROPERTIES | EDITOR_UI_REFRESH_TOOL_STATE)
	return true


func get_map_editor_usability_snapshot(sync_from_controls: bool = true) -> Dictionary:
	if sync_from_controls and not _is_refreshing_scenario_controls:
		_sync_mission_scenario_from_controls()
	var selected_tile_context: Dictionary = _build_selected_tile_context()
	var validation: Dictionary = get_authoring_validation_snapshot(false)
	var manifest_preview: Dictionary = build_multiplayer_map_manifest_preview()
	return {
		"active_tool": _get_active_authoring_tool(),
		"brush_radius": _get_brush_radius(),
		"brush_footprint_tiles": _get_brush_footprint_tile_count(),
		"selected_grid": _selected_grid_position,
		"hover_grid": _hover_grid_position,
		"selected_type_id": _selected_type_id,
		"selected_tile": selected_tile_context,
		"height_tool": {
			"enabled": _height_tool_enabled,
			"mode": _height_tool_mode,
			"edge_type": _height_tool_edge_type,
		},
		"marker_tool": {
			"enabled": _marker_tool_enabled,
			"selected_marker_id": _selected_marker_id,
			"feedback": _marker_feedback_text,
		},
		"patrol_tool": {
			"enabled": _patrol_tool_enabled,
			"spawn_id": _patrol_spawn_id,
			"waypoint_count": _get_patrol_waypoint_count(_patrol_spawn_id),
		},
		"network_drag_tool": _build_network_drag_tool_snapshot(),
		"station_door_authoring": _build_station_door_authoring_snapshot(),
		"interaction_binding_inspector": get_mission_interaction_binding_inspector_snapshot(false),
		"interaction_binding_editor": get_mission_interaction_binding_editor_snapshot(false),
		"patrol_route_preview": get_patrol_route_preview_snapshot(),
		"tile_property_overlay": get_tile_property_overlay_debug_snapshot(),
		"adjacency_debug_overlay": get_adjacency_debug_overlay_snapshot(),
		"eraser_tool": {
			"enabled": _eraser_tool_enabled,
			"scope": "object_layer_only",
		},
		"runtime_builder_workbench": _build_runtime_builder_workbench_snapshot(),
		"toolbar": _build_toolbar_snapshot(),
		"palette": _build_palette_snapshot(),
		"context_menu": _build_context_menu_snapshot(),
		"inspector": _build_inspector_snapshot(),
		"map_name": _get_current_map_name(),
		"map_path": _current_map_path,
		"save_as_suggested_file": _build_suggested_map_filename(),
		"save_routes_to_save_as": _should_route_save_to_save_as(),
		"scenario_path": _current_scenario_path,
		"dirty": _dirty,
		"scenario_dirty": _scenario_dirty,
		"validation": validation,
		"live_test": _build_live_test_readiness(validation),
		"map_manifest": manifest_preview,
		"action_contract": get_authoring_action_contract_snapshot(),
	}


func get_authoring_validation_snapshot(sync_from_controls: bool = true) -> Dictionary:
	if sync_from_controls and not _is_refreshing_scenario_controls:
		_sync_mission_scenario_from_controls()
	var errors: Array = []
	var warnings: Array = []
	var sections: Dictionary = {}
	sections["map"] = _validate_authoring_map(errors, warnings)
	sections["markers"] = _validate_authoring_markers(errors, warnings)
	sections["patrols"] = _validate_authoring_patrols(errors, warnings)
	sections["hills"] = _validate_authoring_hills(errors, warnings)
	sections["walkability"] = _validate_authoring_walkability(errors, warnings)
	sections["fow"] = _build_fow_authoring_diagnostics()
	sections["scenario"] = _validate_authoring_scenario(errors, warnings)
	sections["multiplayer"] = build_multiplayer_map_manifest_preview()
	return {
		"valid": errors.is_empty(),
		"errors": PackedStringArray(errors),
		"warnings": PackedStringArray(warnings),
		"error_count": errors.size(),
		"warning_count": warnings.size(),
		"sections": sections,
	}


func _build_toolbar_snapshot() -> Dictionary:
	var tool_ids: PackedStringArray = PackedStringArray([
		AUTHORING_TOOL_SELECT,
		AUTHORING_TOOL_BRUSH,
		AUTHORING_TOOL_ERASER,
		AUTHORING_TOOL_HEIGHT,
		AUTHORING_TOOL_MARKER,
		AUTHORING_TOOL_PATROL,
		AUTHORING_TOOL_NETWORK_DRAG,
		AUTHORING_TOOL_ROTATE,
	])
	var pressed: Dictionary = {
		AUTHORING_TOOL_ROTATE: _rotate_tool_enabled,
		AUTHORING_TOOL_SELECT: _selection_tool_enabled,
		AUTHORING_TOOL_BRUSH: _is_brush_enabled(),
		AUTHORING_TOOL_ERASER: _eraser_tool_enabled,
		AUTHORING_TOOL_HEIGHT: _height_tool_enabled,
		AUTHORING_TOOL_MARKER: _marker_tool_enabled,
		AUTHORING_TOOL_PATROL: _patrol_tool_enabled,
		AUTHORING_TOOL_NETWORK_DRAG: _network_drag_tool_enabled,
	}
	var active_count: int = 0
	for tool_id in tool_ids:
		if bool(pressed.get(tool_id, false)):
			active_count += 1
	return {
		"tool_ids": tool_ids,
		"pressed": pressed,
		"active_tool": _get_active_authoring_tool(),
		"active_count": active_count,
		"exclusive": active_count <= 1,
		"eraser_scope": "object_layer_only",
	}


func _build_palette_snapshot() -> Dictionary:
	var visible_type_ids: PackedStringArray = PackedStringArray()
	var visible_display_names: PackedStringArray = PackedStringArray()
	var selected_items: PackedInt32Array = PackedInt32Array()
	var preview_icon_count: int = 0
	var catalog_preview_icon_count: int = 0
	var generated_preview_icon_count: int = 0
	var asset_list_icon_mode: int = -1
	var asset_list_max_columns: int = 0
	var asset_list_fixed_column_width: int = 0
	var asset_list_min_size: Vector2 = Vector2.ZERO
	var tile_type_list := _get_tile_type_list()
	if tile_type_list != null:
		asset_list_icon_mode = int(tile_type_list.icon_mode)
		asset_list_max_columns = int(tile_type_list.max_columns)
		asset_list_fixed_column_width = int(tile_type_list.fixed_column_width)
		asset_list_min_size = tile_type_list.custom_minimum_size
		selected_items = tile_type_list.get_selected_items()
		for index in range(tile_type_list.item_count):
			var type_id: String = String(tile_type_list.get_item_metadata(index)).strip_edges()
			if not type_id.is_empty() and not type_id.begins_with("__group:"):
				visible_type_ids.append(type_id)
				visible_display_names.append(tile_type_list.get_item_text(index))
			if tile_type_list.get_item_icon(index) != null:
				preview_icon_count += 1
				var preview_source: String = String(_palette_preview_sources.get(type_id, "")).strip_edges().to_lower()
				if preview_source == "catalog":
					catalog_preview_icon_count += 1
				elif preview_source == "generated":
					generated_preview_icon_count += 1
	var group_ids: PackedStringArray = PackedStringArray()
	if _tile_catalog != null:
		for group_variant in _tile_catalog.get_palette_groups():
			var group: Dictionary = Dictionary(group_variant)
			group_ids.append(String(group.get("group_id", "")))
	var palette_panel := get_node_or_null("UI/PalettePanel") as Control
	var palette_groups_root := _get_palette_groups_root()
	var group_button_count: int = 0
	var group_button_max_height: float = 0.0
	if palette_groups_root != null:
		for child in palette_groups_root.get_children():
			var child_control := child as Control
			if child_control == null:
				continue
			group_button_count += 1
			group_button_max_height = maxf(group_button_max_height, child_control.custom_minimum_size.y)
	var selected_preview_rect := _get_palette_selected_preview_texture_rect()
	var scale_presets: PackedFloat32Array = PackedFloat32Array()
	for preset_variant in PALETTE_SCALE_PRESETS:
		scale_presets.append(float(preset_variant))
	return {
		"active_group": _active_palette_group_id,
		"group_ids": group_ids,
		"visible_type_ids": visible_type_ids,
		"visible_display_names": visible_display_names,
		"visible_count": visible_type_ids.size(),
		"selected_type_id": _selected_type_id,
		"selected_display_name": _get_palette_type_display_name(_selected_type_id),
		"selected_palette_group": _get_palette_group_for_type(_selected_type_id),
		"selected_type_visible": visible_type_ids.has(_selected_type_id),
		"selected_item_count": selected_items.size(),
		"selected_item_index": int(selected_items[0]) if selected_items.size() > 0 else -1,
		"filtered": not _active_palette_group_id.is_empty() or not _palette_search_query.is_empty() or _palette_favorites_filter_enabled,
		"search_query": _palette_search_query,
		"search_active": not _palette_search_query.is_empty(),
		"favorites_filter_enabled": _palette_favorites_filter_enabled,
		"favorite_type_ids": _palette_favorite_type_ids.duplicate(),
		"favorite_count": _palette_favorite_type_ids.size(),
		"recent_type_ids": _palette_recent_type_ids.duplicate(),
		"recent_count": _palette_recent_type_ids.size(),
		"selected_is_favorite": _palette_type_is_favorite(_selected_type_id),
		"asset_scale_overrides": _palette_asset_scale_overrides.duplicate(true),
		"asset_scale_override_count": _palette_asset_scale_overrides.size(),
		"selected_has_scale_override": _palette_has_scale_override(_selected_type_id),
		"selected_scale_override": _get_palette_scale_override(_selected_type_id),
		"asset_rotation_overrides": _palette_asset_rotation_overrides.duplicate(true),
		"asset_rotation_override_count": _palette_asset_rotation_overrides.size(),
		"selected_has_rotation_override": _palette_has_rotation_override(_selected_type_id),
		"selected_rotation_override_degrees": _get_palette_rotation_override(_selected_type_id),
		"preview_icon_count": preview_icon_count,
		"catalog_preview_icon_count": catalog_preview_icon_count,
		"generated_preview_icon_count": generated_preview_icon_count,
		"visible_types_use_catalog_previews": tile_type_list != null and preview_icon_count == tile_type_list.item_count and catalog_preview_icon_count == preview_icon_count and generated_preview_icon_count == 0,
		"all_visible_items_have_preview_icons": tile_type_list != null and preview_icon_count == tile_type_list.item_count,
		"preview_icon_size": PALETTE_PREVIEW_ICON_SIZE,
		"panel_min_width": palette_panel.custom_minimum_size.x if palette_panel != null else 0.0,
		"group_scrollable": false,
		"group_scroll_min_height": 0.0,
		"group_columns": 0,
		"group_button_count": group_button_count,
		"group_button_max_height": group_button_max_height,
		"asset_list_icon_mode": asset_list_icon_mode,
		"asset_list_max_columns": asset_list_max_columns,
		"asset_list_fixed_column_width": asset_list_fixed_column_width,
		"asset_list_min_size": asset_list_min_size,
		"selected_preview_size": selected_preview_rect.custom_minimum_size if selected_preview_rect != null else Vector2.ZERO,
		"placement_scale": _placement_object_scale,
		"placement_rotation_degrees": _placement_object_rotation_degrees,
		"scale_presets": scale_presets,
		"scale_min": OBJECT_SCALE_MIN,
		"scale_max": OBJECT_SCALE_MAX,
		"preferences_persistent": true,
		"preferences_schema": PALETTE_AUTHORING_PREFERENCES_SCHEMA,
		"preferences_path": _get_palette_authoring_preferences_path(),
		"preferences_file_exists": FileAccess.file_exists(_get_palette_authoring_preferences_path()),
		"preferences_loaded": _palette_preferences_loaded,
		"preferences_saved": _palette_preferences_saved,
		"preferences_load_count": _palette_preferences_load_count,
		"preferences_save_count": _palette_preferences_save_count,
		"preferences_last_error": _palette_preferences_last_error,
		"ui_sets_gameplay_truth": false,
	}


func _build_context_menu_snapshot() -> Dictionary:
	var menu := _ensure_editor_context_menu()
	return {
		"activation": "right_mouse_release",
		"drag_threshold_px": RIGHT_CONTEXT_DRAG_THRESHOLD_PX,
		"area_selection_uses_right_drag": true,
		"visible": menu != null and menu.visible,
		"selected_tile_erasable": _selected_tile_has_erasable_object(),
		"selected_tile_rotatable": _tile_has_rotatable_object(_get_selected_tile()),
	}


func _build_inspector_snapshot() -> Dictionary:
	var property_scroll := get_node_or_null("UI/PropertyPanel/Margin") as ScrollContainer
	return {
		"tile_properties_visible": _tile_property_controls_are_visible(),
		"property_panel_scrollable": property_scroll != null,
		"property_panel_vertical_scroll_enabled": property_scroll != null and int(property_scroll.vertical_scroll_mode) != int(ScrollContainer.SCROLL_MODE_DISABLED),
		"sections": _inspector_section_collapsed.duplicate(true),
		"map_settings_visible": _is_inspector_section_visible(INSPECTOR_SECTION_MAP_SETTINGS),
		"markers_visible": _is_inspector_section_visible(INSPECTOR_SECTION_MARKERS),
		"mission_scenario_visible": _is_inspector_section_visible(INSPECTOR_SECTION_MISSION_SCENARIO),
		"terrain_truth_visible": get_node_or_null("UI/ObjectPanel/Scroll/VBox/DetailsBox/TerrainTruthInspectorLabel") != null,
		"selected_tile_terrain_truth": get_selected_tile_truth_debug_snapshot(),
		"interaction_binding_inspector_visible": get_node_or_null("UI/PropertyPanel/Margin/VBox/MarkerEditorPanel/InteractionBindingInspectorLabel") != null,
		"interaction_binding_inspector": get_mission_interaction_binding_inspector_snapshot(false),
		"interaction_binding_editor_visible": get_node_or_null("UI/PropertyPanel/Margin/VBox/MarkerEditorPanel/InteractionBindingEditorPanel") != null,
		"interaction_binding_editor": get_mission_interaction_binding_editor_snapshot(false),
	}


func build_multiplayer_map_manifest_preview(author: String = "") -> Dictionary:
	var result: Dictionary = {
		"ready": false,
		"state": "not_ready",
		"errors": PackedStringArray(),
	}
	if _terrain_map_data == null:
		result["state"] = "map_not_loaded"
		result["errors"] = PackedStringArray(["map_not_loaded"])
		return result
	if _current_map_path.strip_edges().is_empty() or not FileAccess.file_exists(_current_map_path):
		result["state"] = "map_needs_save"
		result["errors"] = PackedStringArray(["map_needs_save"])
		return result
	if _dirty:
		result["state"] = "map_has_unsaved_changes"
		result["errors"] = PackedStringArray(["map_has_unsaved_changes"])
		return result
	var manifest: Dictionary = MULTIPLAYER_MAP_MANIFEST_SCRIPT.call("build_manifest_for_map", _current_map_path, _current_scenario_path, author)
	if not bool(manifest.get("valid", false)):
		result["state"] = "manifest_invalid"
		result["errors"] = PackedStringArray(manifest.get("errors", PackedStringArray()))
		result["manifest"] = manifest
		return result
	result["ready"] = true
	result["state"] = "manifest_ready"
	result["manifest"] = MULTIPLAYER_MAP_MANIFEST_SCRIPT.call("normalize_manifest", manifest)
	return result


func get_authoring_action_contract_snapshot() -> Dictionary:
	return {
		"undo_redo_scope": "tile_transaction_stack_v3",
		"undo_transactional": true,
		"terrain_height_rules": _terrain_map_data.get_terrain_height_rules() if _terrain_map_data != null else "",
		"terrain_mode_owned_by_map": true,
		"undo_available": not _undo_stack.is_empty(),
		"undo_depth": _undo_stack.size(),
		"undo_limit": MAX_UNDO_STACK_SIZE,
		"active_undo_transaction": not _active_undo_transaction.is_empty(),
		"redo_available": not _redo_stack.is_empty(),
		"editor_ui_refresh_batched": true,
		"editor_ui_refresh_flags": _get_editor_ui_refresh_flag_names(EDITOR_UI_REFRESH_SELECTION | EDITOR_UI_REFRESH_PROPERTIES | EDITOR_UI_REFRESH_TOOL_STATE | EDITOR_UI_REFRESH_HOVER | EDITOR_UI_REFRESH_SCENARIO | EDITOR_UI_REFRESH_PATROL_PREVIEW),
		"patrol_route_preview_visual_only": true,
		"tile_property_overlay_visual_only": true,
		"adjacency_debug_overlay_visual_only": true,
		"tile_patch_fields": PackedStringArray([
			"grid_position",
			"walkable",
			"blocks_los",
			"cover_value",
			"height_level",
			"ramp_direction",
			"object_height",
			"surface_type",
			"edge_type",
			"type_id",
			"object_type_id",
			"object_rotation_degrees",
			"object_scale",
		]),
		"tool_action_fields": PackedStringArray([
			"tool_id",
			"brush_radius",
			"affected_grids",
			"before_tiles",
			"after_tiles",
		]),
	}


func _get_active_authoring_tool() -> String:
	if _network_drag_tool_enabled:
		return AUTHORING_TOOL_NETWORK_DRAG
	if _height_tool_enabled:
		return AUTHORING_TOOL_HEIGHT
	if _marker_tool_enabled:
		return AUTHORING_TOOL_MARKER
	if _patrol_tool_enabled:
		return AUTHORING_TOOL_PATROL
	if _rotate_tool_enabled:
		return AUTHORING_TOOL_ROTATE
	if _eraser_tool_enabled:
		return AUTHORING_TOOL_ERASER
	if _selection_tool_enabled:
		return AUTHORING_TOOL_SELECT
	if _is_brush_enabled():
		return AUTHORING_TOOL_BRUSH
	return AUTHORING_TOOL_SELECT


func _get_brush_footprint_tile_count() -> int:
	var radius: int = _get_brush_radius()
	if _uses_explicit_hex_terrain() and _height_tool_enabled: return 1 + 3 * radius * (radius + 1)
	return (radius * 2 + 1) * (radius * 2 + 1)


func _get_patrol_waypoint_count(spawn_id: String) -> int:
	if _terrain_map_data == null:
		return 0
	return Array(_terrain_map_data.call("get_patrol_path", _resolve_patrol_edit_path_id(spawn_id))).size()


func _build_selected_tile_context() -> Dictionary:
	var tile_data = _get_selected_tile()
	if tile_data == null:
		return {
			"has_tile": false,
			"grid_position": Vector2i(-1, -1),
		}
	return {
		"has_tile": true,
		"grid_position": tile_data.grid_position,
		"type_id": String(tile_data.type_id),
		"object_type_id": String(tile_data.object_type_id),
		"layer_stack": _build_tile_layer_stack_info(tile_data),
		"walkable": bool(tile_data.walkable),
		"blocks_los": bool(tile_data.blocks_los),
		"cover_value": int(tile_data.cover_value),
		"height_level": int(tile_data.height_level),
		"ramp_direction": int(tile_data.ramp_direction),
		"explicit_hex_ramps": bool(tile_data.explicit_hex_ramps),
		"regional_grade": bool(tile_data.regional_grade),
		"object_height": int(tile_data.object_height),
		"object_rotation_degrees": _get_tile_object_rotation_degrees(tile_data),
		"object_rotatable": _tile_has_rotatable_object(tile_data),
		"object_scale": _get_tile_object_scale(tile_data),
		"object_scalable": _tile_has_scalable_object(tile_data),
		"surface_type": String(tile_data.surface_type),
		"edge_type": String(tile_data.edge_type),
	}


func _build_tile_layer_stack_info(tile_data) -> Dictionary:
	if tile_data == null:
		return {
			"terrain_layer": "",
			"structure_layer": "",
			"object_layer": "",
			"supports_object_on_structure": false,
			"help_text": "Kein Feld gewählt.",
		}
	var type_id: String = String(tile_data.type_id).strip_edges()
	var object_type_id: String = String(tile_data.object_type_id).strip_edges()
	var type_is_structure: bool = _tile_catalog != null and _tile_catalog.has_method("is_structure_layer_type") and bool(_tile_catalog.call("is_structure_layer_type", type_id))
	var type_is_object: bool = _tile_catalog != null and _tile_catalog.has_method("is_object_layer_type") and bool(_tile_catalog.call("is_object_layer_type", type_id))
	var terrain_layer: String = String(tile_data.surface_type).strip_edges()
	var structure_layer: String = type_id if type_is_structure else ""
	var object_layer: String = object_type_id
	if object_layer.is_empty() and type_is_object:
		object_layer = type_id
	var supports_stack: bool = not structure_layer.is_empty()
	return {
		"terrain_layer": terrain_layer,
		"structure_layer": structure_layer,
		"object_layer": object_layer,
		"supports_object_on_structure": supports_stack,
		"has_object_on_structure": supports_stack and not object_layer.is_empty(),
		"help_text": "Schichten: Der Boden bleibt unten, die Struktur liegt darüber, das Objekt oben. Für eine Satellitenschüssel auf einer Struktur: erst die Struktur setzen, dann ein Objekt; Löschen entfernt zuerst nur das Objekt.",
	}


func _validate_authoring_map(errors: Array, warnings: Array) -> Dictionary:
	if _terrain_map_data == null:
		errors.append("map_not_loaded")
		return {"loaded": false}
	var grid_size: Vector2i = _terrain_map_data.call("get_grid_size")
	var tiles: Array = Array(_terrain_map_data.call("get_tiles"))
	if grid_size.x <= 0 or grid_size.y <= 0:
		errors.append("map_grid_size_invalid")
	if tiles.is_empty():
		errors.append("map_has_no_tiles")
	if _current_map_path.strip_edges().is_empty():
		warnings.append("map_path_empty")
	elif not FileAccess.file_exists(_current_map_path):
		warnings.append("map_not_saved")
	if _dirty:
		warnings.append("map_has_unsaved_changes")
	return {
		"loaded": true,
		"map_name": String(_terrain_map_data.call("get_map_name")),
		"grid_size": grid_size,
		"tile_count": tiles.size(),
		"mission_slot_count": _get_current_map_mission_slot_count(),
		"dirty": _dirty,
	}


func _validate_authoring_markers(errors: Array, warnings: Array) -> Dictionary:
	var marker_ids: PackedStringArray = PackedStringArray()
	if _terrain_map_data == null:
		return {"marker_count": 0, "required_present": false}
	marker_ids = _terrain_map_data.call("get_marker_ids")
	for required_marker_id in EDITABLE_MARKER_IDS:
		if not bool(_terrain_map_data.call("has_marker", required_marker_id)):
			warnings.append("marker_missing:%s" % required_marker_id)
	for marker_id in marker_ids:
		var marker_position: Vector2 = _terrain_map_data.call("get_marker_position", marker_id, Vector2.ZERO)
		var marker_tile = _get_tile_at_authoring_position(marker_position)
		if marker_tile == null:
			errors.append("marker_outside_map:%s" % marker_id)
			continue
		if not bool(marker_tile.walkable):
			warnings.append("marker_on_non_walkable_tile:%s" % marker_id)
	return {
		"marker_count": marker_ids.size(),
		"required_present": _has_required_authoring_markers(),
		"marker_ids": marker_ids,
	}


func _validate_authoring_patrols(errors: Array, warnings: Array) -> Dictionary:
	var path_count: int = 0
	var waypoint_count: int = 0
	if _terrain_map_data == null:
		return {"path_count": 0, "waypoint_count": 0}
	var patrol_paths: Dictionary = Dictionary(_terrain_map_data.call("get_patrol_paths"))
	path_count = patrol_paths.size()
	for path_id_variant in patrol_paths.keys():
		var path_id: String = String(path_id_variant).strip_edges()
		var waypoints: Array = Array(_terrain_map_data.call("get_patrol_path", path_id))
		waypoint_count += waypoints.size()
		if waypoints.size() < 2:
			warnings.append("patrol_path_short:%s" % path_id)
		for waypoint_index in range(waypoints.size()):
			var waypoint_tile = _get_tile_at_authoring_position(Vector2(waypoints[waypoint_index]))
			if waypoint_tile == null:
				errors.append("patrol_waypoint_outside_map:%s:%d" % [path_id, waypoint_index])
	return {
		"path_count": path_count,
		"waypoint_count": waypoint_count,
		"active_spawn_id": _patrol_spawn_id,
	}


func _validate_authoring_hills(errors: Array, warnings: Array) -> Dictionary:
	var hill_tile_count: int = 0
	var exposed_edge_count: int = 0
	var blocker_object_count: int = 0
	if _terrain_map_data == null:
		return {"hill_tile_count": 0, "exposed_edge_count": 0}
	for tile_data in Array(_terrain_map_data.call("get_tiles")):
		if tile_data == null:
			continue
		var height_level: int = int(tile_data.height_level)
		var edge_type: String = String(tile_data.edge_type)
		if _uses_explicit_hex_terrain():
			if height_level > 0 or tile_data.ramp_direction >= 0: hill_tile_count += 1
			if not tile_data.is_valid(): errors.append("invalid_explicit_ramp:%s" % String(tile_data.tile_id))
			if int(tile_data.object_height) > 0: blocker_object_count += 1
			continue
		if int(tile_data.object_height) > 0:
			blocker_object_count += 1
		if height_level <= 0:
			if edge_type != TERRAIN_TILE_DATA_SCRIPT.EDGE_NONE:
				warnings.append("ground_tile_has_edge:%s" % String(tile_data.tile_id))
			continue
		hill_tile_count += 1
		var has_lower_neighbor: bool = _has_lower_neighbor(tile_data.grid_position, height_level)
		if has_lower_neighbor:
			exposed_edge_count += 1
			if edge_type == TERRAIN_TILE_DATA_SCRIPT.EDGE_NONE:
				errors.append("height_edge_missing:%s" % String(tile_data.tile_id))
		elif edge_type != TERRAIN_TILE_DATA_SCRIPT.EDGE_NONE:
			warnings.append("plateau_interior_has_edge:%s" % String(tile_data.tile_id))
	return {
		"hill_tile_count": hill_tile_count,
		"exposed_edge_count": exposed_edge_count,
		"blocker_object_count": blocker_object_count,
	}


func _validate_authoring_walkability(errors: Array, warnings: Array) -> Dictionary:
	var walkable_count: int = 0
	var blocker_count: int = 0
	var cover_tile_count: int = 0
	if _terrain_map_data == null:
		return {"walkable_count": 0}
	for tile_data in Array(_terrain_map_data.call("get_tiles")):
		if tile_data == null:
			continue
		if bool(tile_data.walkable):
			walkable_count += 1
		if bool(tile_data.blocks_los) or int(tile_data.object_height) > 0:
			blocker_count += 1
		if int(tile_data.cover_value) > 0:
			cover_tile_count += 1
	if walkable_count <= 0:
		errors.append("map_has_no_walkable_tiles")
	if cover_tile_count <= 0:
		warnings.append("map_has_no_cover_tiles")
	return {
		"walkable_count": walkable_count,
		"blocker_count": blocker_count,
		"cover_tile_count": cover_tile_count,
	}


func _build_fow_authoring_diagnostics() -> Dictionary:
	var los_blocker_count: int = 0
	var cover_tile_count: int = 0
	var elevated_tile_count: int = 0
	if _terrain_map_data == null:
		return {
			"los_blocker_count": 0,
			"cover_tile_count": 0,
			"elevated_tile_count": 0,
		}
	for tile_data in Array(_terrain_map_data.call("get_tiles")):
		if tile_data == null:
			continue
		if bool(tile_data.blocks_los) or int(tile_data.object_height) > 0:
			los_blocker_count += 1
		if int(tile_data.cover_value) > 0:
			cover_tile_count += 1
		if int(tile_data.height_level) > 0:
			elevated_tile_count += 1
	return {
		"los_blocker_count": los_blocker_count,
		"cover_tile_count": cover_tile_count,
		"elevated_tile_count": elevated_tile_count,
	}


func _validate_authoring_scenario(errors: Array, warnings: Array) -> Dictionary:
	var scenario = _ensure_mission_scenario()
	if scenario == null:
		errors.append("scenario_not_loaded")
		return {"valid": false}
	var validation: Dictionary = Dictionary(scenario.call("validate"))
	for error_variant in PackedStringArray(validation.get("errors", PackedStringArray())):
		errors.append("scenario:%s" % String(error_variant))
	for diagnostic_variant in PackedStringArray(scenario.call("get_enemy_tactics_diagnostics", _terrain_map_data)):
		warnings.append("enemy_tactics:%s" % String(diagnostic_variant))
	if _scenario_dirty:
		warnings.append("scenario_has_unsaved_changes")
	var enemy_ids: PackedStringArray = scenario.call("get_enemy_ids")
	return {
		"valid": bool(validation.get("valid", false)),
		"enemy_count": enemy_ids.size(),
		"enemy_ids": enemy_ids,
		"patrol_binding_count": Array(scenario.get("patrol_bindings")).size(),
		"dirty": _scenario_dirty,
	}


func _build_live_test_readiness(validation: Dictionary) -> Dictionary:
	var errors: PackedStringArray = PackedStringArray()
	if not bool(validation.get("valid", false)):
		errors.append("authoring_validation_failed")
	if _dirty:
		errors.append("map_has_unsaved_changes")
	if _current_map_path.strip_edges().is_empty() or not FileAccess.file_exists(_current_map_path):
		errors.append("map_needs_save")
	if not FileAccess.file_exists(LIVE_TEST_SCENE_PATH):
		errors.append("live_test_scene_missing")
	return {
		"ready": errors.is_empty(),
		"errors": errors,
		"scene_path": LIVE_TEST_SCENE_PATH,
		"scenario_scratch_path": LIVE_TEST_SCENARIO_SCRATCH_PATH,
	}


func _has_required_authoring_markers() -> bool:
	if _terrain_map_data == null:
		return false
	for marker_id in EDITABLE_MARKER_IDS:
		if not bool(_terrain_map_data.call("has_marker", marker_id)):
			return false
	return true


func _get_tile_at_authoring_position(world_position: Vector2):
	if _terrain_registry == null:
		return null
	return _terrain_registry.call("get_tile_at_world", world_position)


func _has_lower_neighbor(grid_position: Vector2i, height_level: int) -> bool:
	if _terrain_map_data == null:
		return false
	for offset in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var neighbor = _terrain_map_data.call("get_tile_at_grid", grid_position + offset)
		var neighbor_height: int = int(neighbor.height_level) if neighbor != null else 0
		if neighbor_height < height_level:
			return true
	return false


func _on_mission_scenario_text_changed(_new_text: String) -> void:
	_on_mission_scenario_control_changed()


func _on_mission_scenario_value_changed(_value: float) -> void:
	_on_mission_scenario_control_changed()


func _on_mission_scenario_option_selected(_index: int) -> void:
	_on_mission_scenario_control_changed()


func _on_mission_scenario_control_changed() -> void:
	if _is_refreshing_scenario_controls:
		return
	_sync_mission_scenario_from_controls()
	_scenario_feedback_text = ""
	_mark_scenario_dirty(true)


func _on_mission_scenario_load_pressed() -> void:
	var load_dialog := get_node_or_null("UI/ScenarioLoadDialog") as FileDialog
	if load_dialog == null:
		return
	load_dialog.current_dir = DEFAULT_SCENARIO_DIR
	load_dialog.popup_centered_ratio(0.65)


func _on_mission_scenario_save_pressed() -> void:
	if _current_scenario_path.is_empty():
		_on_mission_scenario_save_as_pressed()
		return
	save_mission_scenario_from_editor(_current_scenario_path)


func _on_mission_scenario_save_as_pressed() -> void:
	var save_dialog := get_node_or_null("UI/ScenarioSaveAsDialog") as FileDialog
	if save_dialog == null:
		return
	save_dialog.current_dir = DEFAULT_SCENARIO_DIR
	save_dialog.current_file = _current_scenario_path.get_file() if not _current_scenario_path.is_empty() else "%s.json" % _build_default_scenario_id()
	save_dialog.popup_centered_ratio(0.65)


func _on_mission_scenario_live_test_pressed() -> void:
	var scene = create_live_test_scene_from_current_scenario()
	if scene == null:
		return
	var tree := get_tree()
	var current_scene := tree.current_scene
	tree.root.add_child(scene)
	tree.current_scene = scene
	if current_scene != null:
		current_scene.queue_free()


func _on_mission_scenario_use_objective_tile_pressed() -> void:
	var scenario = _ensure_mission_scenario()
	if scenario == null:
		return
	var selected_position = _get_required_selected_tile_world_position("Select a tile first before setting the objective position.")
	if selected_position == null:
		return
	var objective: Dictionary = Dictionary(scenario.get("objective")).duplicate(true)
	objective.erase("marker_id")
	objective["position"] = Vector2(selected_position)
	scenario.set("objective", objective)
	_scenario_feedback_text = "Position des Ziels gesetzt."
	_mark_scenario_dirty(true)
	_refresh_mission_authoring_controls()


func _on_mission_scenario_use_spawn_tile_pressed() -> void:
	var scenario = _ensure_mission_scenario()
	if scenario == null:
		return
	var selected_position = _get_required_selected_tile_world_position("Select a tile first before setting the enemy spawn position.")
	if selected_position == null:
		return
	var groups: Array = Array(scenario.get("enemy_groups")).duplicate(true)
	var group: Dictionary = _get_primary_enemy_group().duplicate(true)
	if group.is_empty():
		group = {
			"group_id": "red_test_group",
			"team_id": "team_bravo",
			"enemy_ids": ["enemy_delta", "enemy_echo"],
		}
	group.erase("spawn_marker_id")
	group["spawn_position"] = Vector2(selected_position)
	if groups.is_empty():
		groups.append(group)
	else:
		groups[0] = group
	scenario.set("enemy_groups", groups)
	_scenario_feedback_text = "Startposition der Gegner gesetzt."
	_mark_scenario_dirty(true)
	_refresh_mission_authoring_controls()


func _on_mission_scenario_auto_bind_pressed() -> void:
	var scenario = _ensure_mission_scenario()
	if scenario == null:
		return
	_sync_mission_scenario_from_controls()
	var enemy_ids: PackedStringArray = scenario.call("get_enemy_ids")
	scenario.set("patrol_bindings", _build_auto_patrol_bindings(enemy_ids))
	_scenario_feedback_text = "Patrouillen-Bindungen aktualisiert."
	_mark_scenario_dirty(true)
	_refresh_mission_authoring_controls()


func _on_mission_scenario_load_file_selected(path: String) -> void:
	request_mission_scenario_load(path)


func _on_mission_scenario_save_as_file_selected(path: String) -> void:
	save_mission_scenario_from_editor(path)


func _get_mission_scenario_panel() -> VBoxContainer:
	return _ensure_mission_scenario_panel_controller().call("get_panel") as VBoxContainer


func _get_scenario_button(button_name: String) -> Button:
	return _ensure_mission_scenario_panel_controller().call("get_button", button_name) as Button


func _get_scenario_line_edit(line_edit_name: String) -> LineEdit:
	return _ensure_mission_scenario_panel_controller().call("get_line_edit", line_edit_name) as LineEdit


func _get_scenario_spinbox(spinbox_name: String) -> SpinBox:
	return _ensure_mission_scenario_panel_controller().call("get_spinbox", spinbox_name) as SpinBox


func _get_scenario_option_button(option_name: String) -> OptionButton:
	return _ensure_mission_scenario_panel_controller().call("get_option_button", option_name) as OptionButton


func get_mission_scenario_panel_debug_snapshot() -> Dictionary:
	return Dictionary(_ensure_mission_scenario_panel_controller().call("get_debug_snapshot"))


func _hide_legacy_marker_rows() -> void:
	for node_path in [
		"UI/PropertyPanel/Margin/VBox/SpawnAlphaRow",
		"UI/PropertyPanel/Margin/VBox/SpawnBravoRow",
		"UI/PropertyPanel/Margin/VBox/ObjectivePointRow",
	]:
		var row := get_node_or_null(node_path) as Control
		if row != null:
			row.visible = false


func _populate_marker_type_options() -> void:
	var editor_marker_type_ids: PackedStringArray = TERRAIN_MARKER_CATALOG_SCRIPT.call("get_type_ids_for_context", TERRAIN_MARKER_CATALOG_SCRIPT.CONTEXT_EDITOR_ONLY)
	for option_button in [_get_add_marker_type_option_button(), _get_selected_marker_type_option_button()]:
		if option_button == null:
			continue
		var previous_type_id: String = ""
		if option_button.selected >= 0 and option_button.selected < option_button.item_count:
			previous_type_id = String(option_button.get_item_metadata(option_button.selected)).strip_edges()
		option_button.clear()
		for marker_type_id in editor_marker_type_ids:
			option_button.add_item(String(TERRAIN_MARKER_CATALOG_SCRIPT.call("get_display_name", marker_type_id)))
			option_button.set_item_metadata(option_button.item_count - 1, marker_type_id)
			var popup: PopupMenu = option_button.get_popup()
			if popup != null and popup.has_method("set_item_tooltip"):
				popup.call("set_item_tooltip", option_button.item_count - 1, _get_marker_type_tooltip(String(marker_type_id)))
		var selected_index: int = 0
		for index in range(option_button.item_count):
			if String(option_button.get_item_metadata(index)) == previous_type_id:
				selected_index = index
				break
		if option_button.item_count > 0:
			option_button.select(selected_index)


func _populate_interaction_binding_editor_static_options() -> void:
	var preset_option := _get_interaction_binding_preset_option()
	if preset_option != null:
		var previous_preset: String = _get_option_selected_metadata(preset_option)
		preset_option.clear()
		for preset in _get_interaction_binding_presets():
			var preset_id: String = String(Dictionary(preset).get("preset_id", "")).strip_edges()
			preset_option.add_item(String(Dictionary(preset).get("label", preset_id)))
			preset_option.set_item_metadata(preset_option.item_count - 1, preset_id)
		_select_option_by_metadata(preset_option, previous_preset if not previous_preset.is_empty() else "auto")
	var type_option := _get_interaction_binding_type_option()
	if type_option != null:
		var previous_type: String = _get_option_selected_metadata(type_option)
		type_option.clear()
		for interaction_type in MISSION_INTERACTION_POINT_BINDING_SCRIPT.ALLOWED_TYPES:
			var type_text: String = String(interaction_type)
			type_option.add_item(_format_option_label(type_text))
			type_option.set_item_metadata(type_option.item_count - 1, type_text)
		_select_option_by_metadata(type_option, previous_type if not previous_type.is_empty() else MISSION_INTERACTION_POINT_BINDING_SCRIPT.TYPE_HOLD_ZONE)
	var order_option := _get_interaction_binding_order_option()
	if order_option != null:
		var previous_order: String = _get_option_selected_metadata(order_option)
		order_option.clear()
		for order_id in MISSION_INTERACTION_POINT_BINDING_SCRIPT.ALLOWED_ORDERS:
			var order_text: String = String(order_id)
			order_option.add_item(_format_option_label(order_text))
			order_option.set_item_metadata(order_option.item_count - 1, order_text)
		_select_option_by_metadata(order_option, previous_order if not previous_order.is_empty() else "take")


func _select_option_by_metadata(option_button: OptionButton, metadata_value: String) -> void:
	if option_button == null:
		return
	var normalized_value: String = metadata_value.strip_edges().to_lower()
	for index in range(option_button.item_count):
		if String(option_button.get_item_metadata(index)).strip_edges().to_lower() == normalized_value:
			option_button.select(index)
			return
	if option_button.item_count > 0:
		option_button.select(0)


func _get_option_selected_metadata(option_button: OptionButton) -> String:
	if option_button == null or option_button.selected < 0 or option_button.selected >= option_button.item_count:
		return ""
	return String(option_button.get_item_metadata(option_button.selected)).strip_edges().to_lower()


func _get_marker_type_tooltip(marker_type_id: String) -> String:
	var normalized_type_id: String = marker_type_id.strip_edges().to_lower()
	if normalized_type_id.is_empty():
		return ""
	if TERRAIN_MARKER_CATALOG_SCRIPT.has_method("get_tooltip"):
		return String(TERRAIN_MARKER_CATALOG_SCRIPT.call("get_tooltip", normalized_type_id)).strip_edges()
	return String(TERRAIN_MARKER_CATALOG_SCRIPT.call("get_display_name", normalized_type_id)).strip_edges()


func _connect_marker_editor_signals() -> void:
	var add_marker_button := _get_add_marker_button()
	if add_marker_button != null and not add_marker_button.pressed.is_connected(_on_add_marker_button_pressed):
		add_marker_button.pressed.connect(_on_add_marker_button_pressed)
	var remove_marker_button := _get_remove_marker_button()
	if remove_marker_button != null and not remove_marker_button.pressed.is_connected(_on_remove_marker_button_pressed):
		remove_marker_button.pressed.connect(_on_remove_marker_button_pressed)
	var marker_tool_button := _get_marker_tool_button()
	if marker_tool_button != null and not marker_tool_button.toggled.is_connected(_on_marker_tool_toggled):
		marker_tool_button.toggled.connect(_on_marker_tool_toggled)
	var marker_list := _get_marker_list()
	if marker_list != null:
		if not marker_list.item_selected.is_connected(_on_marker_list_item_selected):
			marker_list.item_selected.connect(_on_marker_list_item_selected)
		if not marker_list.item_activated.is_connected(_on_marker_list_item_activated):
			marker_list.item_activated.connect(_on_marker_list_item_activated)
	var selected_marker_type_option := _get_selected_marker_type_option_button()
	if selected_marker_type_option != null and not selected_marker_type_option.item_selected.is_connected(_on_selected_marker_type_item_selected):
		selected_marker_type_option.item_selected.connect(_on_selected_marker_type_item_selected)
	var marker_name_line_edit := _get_marker_name_line_edit()
	if marker_name_line_edit != null:
		if not marker_name_line_edit.text_changed.is_connected(_on_marker_name_text_changed):
			marker_name_line_edit.text_changed.connect(_on_marker_name_text_changed)
		if not marker_name_line_edit.text_submitted.is_connected(_on_marker_name_text_submitted):
			marker_name_line_edit.text_submitted.connect(_on_marker_name_text_submitted)
	var marker_color_button := _get_marker_color_button()
	if marker_color_button != null and not marker_color_button.color_changed.is_connected(_on_marker_color_changed):
		marker_color_button.color_changed.connect(_on_marker_color_changed)
	var binding_apply_button := _get_interaction_binding_apply_button()
	if binding_apply_button != null and not binding_apply_button.pressed.is_connected(_on_interaction_binding_apply_pressed):
		binding_apply_button.pressed.connect(_on_interaction_binding_apply_pressed)
	var binding_remove_button := _get_interaction_binding_remove_button()
	if binding_remove_button != null and not binding_remove_button.pressed.is_connected(_on_interaction_binding_remove_pressed):
		binding_remove_button.pressed.connect(_on_interaction_binding_remove_pressed)
	var preset_option := _get_interaction_binding_preset_option()
	if preset_option != null and not preset_option.item_selected.is_connected(_on_interaction_binding_preset_selected):
		preset_option.item_selected.connect(_on_interaction_binding_preset_selected)


func _refresh_marker_editor_controls() -> void:
	var add_type_option := _get_add_marker_type_option_button()
	var add_marker_button := _get_add_marker_button()
	var marker_tool_button := _get_marker_tool_button()
	var remove_marker_button := _get_remove_marker_button()
	var marker_list := _get_marker_list()
	var selected_type_option := _get_selected_marker_type_option_button()
	var marker_name_line_edit := _get_marker_name_line_edit()
	var marker_color_button := _get_marker_color_button()
	var marker_info_label := _get_marker_info_label()
	if add_type_option == null or add_marker_button == null or marker_tool_button == null or remove_marker_button == null or marker_list == null or selected_type_option == null or marker_name_line_edit == null or marker_color_button == null or marker_info_label == null:
		return

	_is_refreshing_marker_controls = true
	_populate_marker_type_options()
	_refresh_marker_list()

	var has_map_data: bool = _terrain_map_data != null
	var selected_record: Dictionary = {}
	if has_map_data and not _selected_marker_id.is_empty() and bool(_terrain_map_data.call("has_marker", _selected_marker_id)):
		selected_record = Dictionary(_terrain_map_data.call("get_marker_record", _selected_marker_id))
	else:
		_selected_marker_id = ""

	add_type_option.disabled = not has_map_data
	var add_marker_type_id: String = _get_option_selected_metadata(add_type_option)
	var add_marker_tooltip: String = _get_marker_type_tooltip(add_marker_type_id)
	add_type_option.tooltip_text = "Markertyp, der hinzugefügt wird.\n%s" % add_marker_tooltip if not add_marker_tooltip.is_empty() else "Markertyp, der hinzugefügt wird."
	add_marker_button.disabled = not has_map_data
	marker_tool_button.disabled = not has_map_data
	marker_tool_button.set_pressed_no_signal(_marker_tool_enabled)
	remove_marker_button.disabled = selected_record.is_empty()
	selected_type_option.disabled = selected_record.is_empty()
	marker_name_line_edit.editable = not selected_record.is_empty()
	marker_color_button.disabled = selected_record.is_empty()

	if selected_record.is_empty():
		marker_name_line_edit.text = ""
		marker_color_button.color = Color(0.9, 0.9, 0.9, 1.0)
		marker_info_label.text = _marker_feedback_text if not _marker_feedback_text.is_empty() else "Marker aus der Liste anlegen und direkt auf der Karte setzen."
		marker_info_label.tooltip_text = add_marker_tooltip
		_is_refreshing_marker_controls = false
		_refresh_interaction_binding_inspector_controls()
		_refresh_interaction_binding_editor_controls()
		_refresh_authoring_status_controls()
		_apply_inspector_section_visibility()
		return

	var marker_type_id: String = String(selected_record.get("marker_type_id", "")).strip_edges()
	for index in range(selected_type_option.item_count):
		if String(selected_type_option.get_item_metadata(index)) == marker_type_id:
			selected_type_option.select(index)
			break
	marker_name_line_edit.text = String(selected_record.get("name", _selected_marker_id))
	marker_color_button.color = Color(selected_record.get("color", Color(0.9, 0.9, 0.9, 1.0)))
	marker_info_label.text = _build_marker_info_text(selected_record)
	var selected_marker_tooltip: String = _get_marker_type_tooltip(marker_type_id)
	selected_type_option.tooltip_text = "Typ des gewählten Markers.\n%s" % selected_marker_tooltip if not selected_marker_tooltip.is_empty() else "Typ des gewählten Markers."
	marker_info_label.tooltip_text = selected_marker_tooltip
	_is_refreshing_marker_controls = false
	_refresh_interaction_binding_inspector_controls()
	_refresh_interaction_binding_editor_controls()
	_refresh_authoring_status_controls()
	_apply_inspector_section_visibility()


func _refresh_marker_list() -> void:
	var marker_list := _get_marker_list()
	if marker_list == null:
		return
	marker_list.clear()
	if _terrain_map_data == null:
		return
	var marker_ids: PackedStringArray = _terrain_map_data.call("get_marker_ids")
	var selected_index: int = -1
	for marker_id in marker_ids:
		var marker_record: Dictionary = Dictionary(_terrain_map_data.call("get_marker_record", marker_id))
		marker_list.add_item(_build_marker_list_label(String(marker_id), marker_record))
		marker_list.set_item_metadata(marker_list.item_count - 1, marker_id)
		marker_list.set_item_custom_fg_color(marker_list.item_count - 1, Color(marker_record.get("color", Color(0.9, 0.9, 0.9, 1.0))))
		if String(marker_id) == _selected_marker_id:
			selected_index = marker_list.item_count - 1
	if selected_index >= 0:
		marker_list.select(selected_index)


func _build_marker_list_label(marker_id: String, marker_record: Dictionary) -> String:
	var marker_type_id: String = String(marker_record.get("marker_type_id", marker_id)).strip_edges()
	var marker_name: String = String(marker_record.get("name", marker_id)).strip_edges()
	var type_name: String = String(TERRAIN_MARKER_CATALOG_SCRIPT.call("get_display_name", marker_type_id)).strip_edges()
	if marker_name.is_empty() or marker_name == type_name:
		return type_name
	return "%s | %s" % [type_name, marker_name]


func _build_marker_info_text(marker_record: Dictionary) -> String:
	var marker_type_id: String = String(marker_record.get("marker_type_id", "")).strip_edges()
	var marker_name: String = String(marker_record.get("name", _selected_marker_id)).strip_edges()
	var marker_position: Vector2 = Vector2(marker_record.get("position", Vector2.ZERO))
	var marker_context: String = String(marker_record.get("placement_context", "")).strip_edges().to_lower()
	var context_text: String = "Editor only" if marker_context == TERRAIN_MARKER_CATALOG_SCRIPT.CONTEXT_EDITOR_ONLY else "Mission player"
	var base_text: String = "%s | %s | %d, %d | %s" % [String(TERRAIN_MARKER_CATALOG_SCRIPT.call("get_display_name", marker_type_id)), marker_name, int(round(marker_position.x)), int(round(marker_position.y)), context_text]
	var tooltip_text: String = _get_marker_type_tooltip(marker_type_id)
	if not tooltip_text.is_empty():
		base_text = "%s\n%s" % [base_text, tooltip_text]
	if _marker_feedback_text.is_empty():
		return base_text
	return "%s\n%s" % [_marker_feedback_text, base_text]


func get_mission_interaction_binding_inspector_snapshot(sync_from_controls: bool = true) -> Dictionary:
	if sync_from_controls and not _is_refreshing_scenario_controls:
		_sync_mission_scenario_from_controls()
	var scenario = _ensure_mission_scenario()
	var binding_snapshot: Dictionary = {}
	if scenario != null and scenario.has_method("get_interaction_point_binding_snapshot"):
		binding_snapshot = Dictionary(scenario.call("get_interaction_point_binding_snapshot", _terrain_map_data, {}))
	else:
		binding_snapshot = Dictionary(MISSION_INTERACTION_POINT_BINDING_SCRIPT.call("build_snapshot", {}, _terrain_map_data, {}))
	var entries: Array = Array(binding_snapshot.get("bindings", []))
	var bound_marker_ids := PackedStringArray()
	var missing_marker_ids := PackedStringArray()
	var selected_marker_bindings: Array = []
	var type_counts: Dictionary = {}
	for entry_variant in entries:
		var entry: Dictionary = Dictionary(entry_variant)
		var marker_id: String = String(entry.get("marker_id", "")).strip_edges()
		if marker_id.is_empty():
			continue
		if not bound_marker_ids.has(marker_id):
			bound_marker_ids.append(marker_id)
		var interaction_type: String = String(entry.get("interaction_type", "unknown")).strip_edges().to_lower()
		type_counts[interaction_type] = int(type_counts.get(interaction_type, 0)) + 1
		if _terrain_map_data == null or not _terrain_map_data.has_method("has_marker") or not bool(_terrain_map_data.call("has_marker", marker_id)):
			missing_marker_ids.append(marker_id)
		if not _selected_marker_id.is_empty() and marker_id == _selected_marker_id:
			selected_marker_bindings.append(_build_interaction_binding_inspector_entry(entry))
	var label_text: String = _build_interaction_binding_inspector_text(binding_snapshot, selected_marker_bindings, missing_marker_ids)
	return {
		"schema": "sternenbuergerchen.map_editor_interaction_binding_inspector.v1",
		"source_schema": String(binding_snapshot.get("schema", "")),
		"read_only": true,
		"ui_sets_gameplay_truth": false,
		"scenario_id": String(binding_snapshot.get("scenario_id", "")),
		"scenario_path": _current_scenario_path,
		"selected_marker_id": _selected_marker_id,
		"binding_count": int(binding_snapshot.get("binding_count", entries.size())),
		"valid": bool(binding_snapshot.get("valid", false)),
		"errors": PackedStringArray(binding_snapshot.get("errors", PackedStringArray())),
		"status_counts": Dictionary(binding_snapshot.get("status_counts", {})).duplicate(true),
		"type_counts": type_counts,
		"bound_marker_ids": bound_marker_ids,
		"missing_marker_ids": missing_marker_ids,
		"selected_marker_binding_count": selected_marker_bindings.size(),
		"selected_marker_bindings": selected_marker_bindings,
		"label_text": label_text,
		"line_char_limit": 160,
		"line_within_limit": label_text.length() <= 160,
		"marker_panel_label_path": "UI/PropertyPanel/Margin/VBox/MarkerEditorPanel/InteractionBindingInspectorLabel",
	}


func _build_interaction_binding_inspector_entry(entry: Dictionary) -> Dictionary:
	return {
		"interaction_id": String(entry.get("interaction_id", "")),
		"display_name": String(entry.get("display_name", entry.get("interaction_id", ""))),
		"interaction_type": String(entry.get("interaction_type", "")),
		"required_order": String(entry.get("required_order", "")),
		"duration_seconds": maxf(float(entry.get("duration_seconds", 0.0)), 0.0),
		"radius_world": maxf(float(entry.get("radius_world", 0.0)), 0.0),
		"step_id": String(entry.get("step_id", "")),
		"required_state": String(entry.get("required_state", "")),
		"requires_step_id": String(entry.get("requires_step_id", "")),
		"status": String(entry.get("status", "")),
		"read_only": true,
		"ui_sets_gameplay_truth": false,
	}


func _build_interaction_binding_inspector_text(binding_snapshot: Dictionary, selected_marker_bindings: Array, missing_marker_ids: PackedStringArray) -> String:
	var binding_count: int = int(binding_snapshot.get("binding_count", Array(binding_snapshot.get("bindings", [])).size()))
	if binding_count <= 0:
		return "Bindungen: keine Interaktionspunkte im Szenario"
	if not missing_marker_ids.is_empty():
		return "Bindungen: %d | Marker fehlt: %s" % [binding_count, ", ".join(missing_marker_ids)]
	if selected_marker_bindings.is_empty():
		var counts: Dictionary = Dictionary(binding_snapshot.get("status_counts", {}))
		return "Bindungen: %d | frei %d | blockiert %d | fertig %d" % [
			binding_count,
			int(counts.get("available", 0)),
			int(counts.get("blocked", 0)),
			int(counts.get("complete", 0)),
		]
	var selected_parts := PackedStringArray()
	for binding_variant in selected_marker_bindings:
		var binding: Dictionary = Dictionary(binding_variant)
		var token: String = String(binding.get("interaction_type", "")).strip_edges().to_upper()
		var interaction_id: String = String(binding.get("interaction_id", "")).strip_edges()
		var order: String = String(binding.get("required_order", "")).strip_edges().to_upper()
		var duration_seconds: int = int(round(float(binding.get("duration_seconds", 0.0))))
		var duration_text: String = " %ds" % duration_seconds if duration_seconds > 0 else ""
		selected_parts.append("%s %s %s%s" % [token, interaction_id, order, duration_text])
	return "Bindungen: %s" % " | ".join(selected_parts)


func _refresh_interaction_binding_inspector_controls() -> void:
	var label := _get_interaction_binding_inspector_label()
	if label == null:
		return
	var snapshot: Dictionary = get_mission_interaction_binding_inspector_snapshot(false)
	label.text = String(snapshot.get("label_text", "Bindungen: -"))
	label.tooltip_text = "Nur lesen: Szenario-Bindungen. Anzahl: %d. Fehlende Marker: %s" % [
		int(snapshot.get("binding_count", 0)),
		", ".join(PackedStringArray(snapshot.get("missing_marker_ids", PackedStringArray()))),
	]


func get_mission_interaction_binding_editor_snapshot(sync_from_controls: bool = true) -> Dictionary:
	if sync_from_controls and not _is_refreshing_scenario_controls:
		_sync_mission_scenario_from_controls()
	var inspector: Dictionary = get_mission_interaction_binding_inspector_snapshot(false)
	var selected_bindings: Array = Array(inspector.get("selected_marker_bindings", []))
	var current_binding: Dictionary = Dictionary(selected_bindings[0]) if not selected_bindings.is_empty() else {}
	var selected_preset_id: String = _get_option_selected_metadata(_get_interaction_binding_preset_option())
	var preset_preview: Dictionary = _build_interaction_binding_preset_fields(selected_preset_id, _selected_marker_id)
	return {
		"schema": "sternenbuergerchen.map_editor_interaction_binding_editor.v1",
		"write_scope": "MissionScenarioData.vertical_slice.interaction_points",
		"runtime_authority": "SimulationRoot",
		"read_only": false,
		"ui_sets_gameplay_truth": false,
		"selected_marker_id": _selected_marker_id,
		"has_selected_marker": not _selected_marker_id.is_empty(),
		"has_existing_binding": not current_binding.is_empty(),
		"current_binding": current_binding.duplicate(true),
		"selected_preset_id": selected_preset_id,
		"preset_preview": preset_preview,
		"preset_count": _get_interaction_binding_presets().size(),
		"available_presets": _get_interaction_binding_presets(),
		"focus_scroll": _build_interaction_binding_focus_scroll_snapshot(),
		"control_paths": {
			"panel": "UI/PropertyPanel/Margin/VBox/MarkerEditorPanel/InteractionBindingEditorPanel",
			"preset_option": "UI/PropertyPanel/Margin/VBox/MarkerEditorPanel/InteractionBindingEditorPanel/InteractionBindingPresetRow/InteractionBindingPresetOption",
			"apply_button": "UI/PropertyPanel/Margin/VBox/MarkerEditorPanel/InteractionBindingEditorPanel/InteractionBindingActionRow/InteractionBindingApplyButton",
			"remove_button": "UI/PropertyPanel/Margin/VBox/MarkerEditorPanel/InteractionBindingEditorPanel/InteractionBindingActionRow/InteractionBindingRemoveButton",
		},
		"allowed_types": MISSION_INTERACTION_POINT_BINDING_SCRIPT.ALLOWED_TYPES,
		"allowed_orders": MISSION_INTERACTION_POINT_BINDING_SCRIPT.ALLOWED_ORDERS,
		"scenario_dirty": _scenario_dirty,
	}


func apply_selected_marker_interaction_binding_from_editor(fields: Dictionary = {}) -> bool:
	if _selected_marker_id.is_empty():
		_set_marker_feedback("Erst einen Marker wählen, dann die Bindung übernehmen.")
		_refresh_interaction_binding_editor_controls()
		return false
	_sync_mission_scenario_from_controls()
	var scenario = _ensure_mission_scenario()
	if scenario == null:
		return false
	var normalized_fields: Dictionary = _normalize_interaction_binding_editor_fields(fields)
	var vertical_slice: Dictionary = Dictionary(scenario.get("vertical_slice")).duplicate(true)
	if vertical_slice.is_empty():
		vertical_slice["contract_version"] = 1
	var interaction_points: Array = Array(vertical_slice.get("interaction_points", [])).duplicate(true)
	var interaction_id: String = String(normalized_fields.get("interaction_id", "")).strip_edges()
	var replaced: bool = false
	for index in range(interaction_points.size()):
		var existing: Dictionary = Dictionary(interaction_points[index]).duplicate(true)
		var existing_marker_id: String = String(existing.get("marker_id", "")).strip_edges()
		var existing_interaction_id: String = String(existing.get("interaction_id", "")).strip_edges()
		if existing_marker_id == _selected_marker_id or (not interaction_id.is_empty() and existing_interaction_id == interaction_id):
			interaction_points[index] = _build_interaction_binding_authoring_record(existing, normalized_fields)
			replaced = true
			break
	if not replaced:
		interaction_points.append(_build_interaction_binding_authoring_record({}, normalized_fields))
	vertical_slice["interaction_points"] = interaction_points
	scenario.set("vertical_slice", vertical_slice)
	_scenario_feedback_text = "Interaktions-Bindung aktualisiert."
	_set_marker_feedback("Interaktions-Bindung für %s aktualisiert." % _selected_marker_id)
	_mark_scenario_dirty(true)
	_refresh_marker_editor_controls()
	_refresh_mission_authoring_controls()
	_focus_interaction_binding_editor_controls(false)
	return true


func remove_selected_marker_interaction_binding_from_editor(interaction_id: String = "") -> bool:
	if _selected_marker_id.is_empty():
		_set_marker_feedback("Erst einen Marker wählen, dann die Bindung entfernen.")
		_refresh_interaction_binding_editor_controls()
		return false
	_sync_mission_scenario_from_controls()
	var scenario = _ensure_mission_scenario()
	if scenario == null:
		return false
	var vertical_slice: Dictionary = Dictionary(scenario.get("vertical_slice")).duplicate(true)
	var interaction_points: Array = Array(vertical_slice.get("interaction_points", []))
	var kept: Array = []
	var removed_count: int = 0
	var normalized_interaction_id: String = interaction_id.strip_edges()
	for binding_variant in interaction_points:
		var binding: Dictionary = Dictionary(binding_variant)
		var binding_marker_id: String = String(binding.get("marker_id", "")).strip_edges()
		var binding_interaction_id: String = String(binding.get("interaction_id", "")).strip_edges()
		var remove_binding: bool = binding_marker_id == _selected_marker_id
		if not normalized_interaction_id.is_empty():
			remove_binding = remove_binding and binding_interaction_id == normalized_interaction_id
		if remove_binding:
			removed_count += 1
			continue
		kept.append(binding.duplicate(true))
	if removed_count <= 0:
		_set_marker_feedback("Für %s gibt es keine Interaktions-Bindung." % _selected_marker_id)
		_refresh_interaction_binding_editor_controls()
		return false
	vertical_slice["interaction_points"] = kept
	scenario.set("vertical_slice", vertical_slice)
	_scenario_feedback_text = "Interaktions-Bindung entfernt."
	_set_marker_feedback("Interaktions-Bindung für %s entfernt." % _selected_marker_id)
	_mark_scenario_dirty(true)
	_refresh_marker_editor_controls()
	_refresh_mission_authoring_controls()
	_focus_interaction_binding_editor_controls(false)
	return true


func _refresh_interaction_binding_editor_controls() -> void:
	var editor_panel := _get_interaction_binding_editor_panel()
	if editor_panel == null:
		return
	_populate_interaction_binding_editor_static_options()
	var preset_option := _get_interaction_binding_preset_option()
	var id_line_edit := _get_interaction_binding_id_line_edit()
	var type_option := _get_interaction_binding_type_option()
	var order_option := _get_interaction_binding_order_option()
	var duration_spinbox := _get_interaction_binding_duration_spinbox()
	var radius_spinbox := _get_interaction_binding_radius_spinbox()
	var team_line_edit := _get_interaction_binding_team_line_edit()
	var step_line_edit := _get_interaction_binding_step_line_edit()
	var state_line_edit := _get_interaction_binding_state_line_edit()
	var requires_line_edit := _get_interaction_binding_requires_line_edit()
	var apply_button := _get_interaction_binding_apply_button()
	var remove_button := _get_interaction_binding_remove_button()
	var status_label := _get_interaction_binding_status_label()
	var has_marker: bool = not _selected_marker_id.is_empty()
	var inspector: Dictionary = get_mission_interaction_binding_inspector_snapshot(false)
	var selected_bindings: Array = Array(inspector.get("selected_marker_bindings", []))
	var binding: Dictionary = Dictionary(selected_bindings[0]) if not selected_bindings.is_empty() else {}
	var defaults: Dictionary = _build_default_interaction_binding_fields_for_marker(_selected_marker_id)
	var source: Dictionary = binding if not binding.is_empty() else defaults
	if preset_option != null:
		preset_option.disabled = not has_marker
		var selected_preset_id: String = _get_option_selected_metadata(preset_option)
		if selected_preset_id.is_empty():
			_select_option_by_metadata(preset_option, "auto")
	if id_line_edit != null:
		id_line_edit.editable = has_marker
		id_line_edit.text = String(source.get("interaction_id", ""))
	if type_option != null:
		type_option.disabled = not has_marker
		_select_option_by_metadata(type_option, String(source.get("interaction_type", defaults.get("interaction_type", MISSION_INTERACTION_POINT_BINDING_SCRIPT.TYPE_HOLD_ZONE))))
	if order_option != null:
		order_option.disabled = not has_marker
		_select_option_by_metadata(order_option, String(source.get("required_order", defaults.get("required_order", "take"))))
	if duration_spinbox != null:
		duration_spinbox.editable = has_marker
		duration_spinbox.value = maxf(float(source.get("duration_seconds", defaults.get("duration_seconds", 0.0))), 0.0)
	if radius_spinbox != null:
		radius_spinbox.editable = has_marker
		radius_spinbox.value = maxf(float(source.get("radius_world", defaults.get("radius_world", 128.0))), 1.0)
	if team_line_edit != null:
		team_line_edit.editable = has_marker
		team_line_edit.text = String(source.get("required_team", defaults.get("required_team", "team_alpha")))
	if step_line_edit != null:
		step_line_edit.editable = has_marker
		step_line_edit.text = String(source.get("step_id", defaults.get("step_id", "")))
	if state_line_edit != null:
		state_line_edit.editable = has_marker
		state_line_edit.text = String(source.get("required_state", defaults.get("required_state", "")))
	if requires_line_edit != null:
		requires_line_edit.editable = has_marker
		requires_line_edit.text = String(source.get("requires_step_id", defaults.get("requires_step_id", "")))
	if apply_button != null:
		apply_button.disabled = not has_marker
	if remove_button != null:
		remove_button.disabled = not has_marker or binding.is_empty()
	if status_label != null:
		if not has_marker:
			status_label.text = "Marker wählen, um eine Interaktion zu binden."
		elif binding.is_empty():
			status_label.text = "Die neue Bindung schreibt nur Daten des Auftrags."
		else:
			status_label.text = "Vorhandene Bindung wird bearbeitet: %s" % String(binding.get("interaction_id", ""))


func _normalize_interaction_binding_editor_fields(fields: Dictionary) -> Dictionary:
	var control_fields: Dictionary = _collect_interaction_binding_editor_fields()
	var merged: Dictionary = control_fields.duplicate(true)
	for key_variant in fields.keys():
		merged[key_variant] = fields.get(key_variant)
	var interaction_type: String = String(merged.get("interaction_type", MISSION_INTERACTION_POINT_BINDING_SCRIPT.TYPE_HOLD_ZONE)).strip_edges().to_lower()
	if not MISSION_INTERACTION_POINT_BINDING_SCRIPT.ALLOWED_TYPES.has(interaction_type):
		interaction_type = MISSION_INTERACTION_POINT_BINDING_SCRIPT.TYPE_HOLD_ZONE
	var required_order: String = String(merged.get("required_order", "take")).strip_edges().to_lower()
	if not MISSION_INTERACTION_POINT_BINDING_SCRIPT.ALLOWED_ORDERS.has(required_order):
		required_order = "take"
	var default_fields: Dictionary = _build_default_interaction_binding_fields_for_marker(_selected_marker_id, interaction_type)
	var interaction_id: String = _normalize_interaction_binding_id(String(merged.get("interaction_id", "")), String(default_fields.get("interaction_id", "")))
	return {
		"interaction_id": interaction_id,
		"display_name": String(merged.get("display_name", interaction_id.replace("_", " ").capitalize())).strip_edges(),
		"interaction_type": interaction_type,
		"marker_id": _selected_marker_id,
		"required_order": required_order,
		"duration_seconds": maxf(float(merged.get("duration_seconds", default_fields.get("duration_seconds", 0.0))), 0.0),
		"radius_world": maxf(float(merged.get("radius_world", default_fields.get("radius_world", 128.0))), 1.0),
		"required_team": String(merged.get("required_team", default_fields.get("required_team", "team_alpha"))).strip_edges(),
		"step_id": String(merged.get("step_id", "")).strip_edges(),
		"gate_id": String(merged.get("gate_id", merged.get("step_id", ""))).strip_edges(),
		"required_state": String(merged.get("required_state", default_fields.get("required_state", ""))).strip_edges(),
		"requires_step_id": String(merged.get("requires_step_id", default_fields.get("requires_step_id", ""))).strip_edges(),
		"asset_hint": String(merged.get("asset_hint", "")).strip_edges(),
	}


func _collect_interaction_binding_editor_fields() -> Dictionary:
	return {
		"interaction_id": _get_interaction_binding_id_line_edit().text if _get_interaction_binding_id_line_edit() != null else "",
		"interaction_type": _get_option_selected_metadata(_get_interaction_binding_type_option()),
		"required_order": _get_option_selected_metadata(_get_interaction_binding_order_option()),
		"duration_seconds": _get_interaction_binding_duration_spinbox().value if _get_interaction_binding_duration_spinbox() != null else 0.0,
		"radius_world": _get_interaction_binding_radius_spinbox().value if _get_interaction_binding_radius_spinbox() != null else 128.0,
		"required_team": _get_interaction_binding_team_line_edit().text if _get_interaction_binding_team_line_edit() != null else "",
		"step_id": _get_interaction_binding_step_line_edit().text if _get_interaction_binding_step_line_edit() != null else "",
		"required_state": _get_interaction_binding_state_line_edit().text if _get_interaction_binding_state_line_edit() != null else "",
		"requires_step_id": _get_interaction_binding_requires_line_edit().text if _get_interaction_binding_requires_line_edit() != null else "",
	}


func _build_interaction_binding_authoring_record(existing: Dictionary, fields: Dictionary) -> Dictionary:
	var result: Dictionary = existing.duplicate(true)
	for key_variant in fields.keys():
		var key: String = String(key_variant)
		var value: Variant = fields.get(key_variant)
		if value is String and String(value).strip_edges().is_empty() and ["required_team", "step_id", "gate_id", "required_state", "requires_step_id", "asset_hint"].has(key):
			result.erase(key)
		else:
			result[key] = value
	return result


func _build_default_interaction_binding_fields_for_marker(marker_id: String, forced_type: String = "") -> Dictionary:
	var interaction_type: String = forced_type.strip_edges().to_lower()
	if interaction_type.is_empty():
		interaction_type = _infer_interaction_type_for_marker(marker_id)
	var required_order: String = "operate" if interaction_type == MISSION_INTERACTION_POINT_BINDING_SCRIPT.TYPE_COMPUTER else "take"
	if interaction_type == MISSION_INTERACTION_POINT_BINDING_SCRIPT.TYPE_DOOR:
		required_order = "breach"
	return {
		"interaction_id": _normalize_interaction_binding_id("%s_%s" % [marker_id, interaction_type], "interaction_point"),
		"interaction_type": interaction_type,
		"required_order": required_order,
		"duration_seconds": 8.0 if interaction_type == MISSION_INTERACTION_POINT_BINDING_SCRIPT.TYPE_COMPUTER else 0.0,
		"radius_world": _default_interaction_binding_radius(interaction_type),
		"required_team": "team_alpha",
		"step_id": "",
		"required_state": "",
		"requires_step_id": "",
	}


func get_mission_interaction_binding_preset_catalog() -> Array:
	return _get_interaction_binding_presets().duplicate(true)


func apply_interaction_binding_preset_to_editor(preset_id: String) -> bool:
	if _selected_marker_id.is_empty():
		_set_marker_feedback("Erst einen Marker wählen, dann die Vorlage übernehmen.")
		_refresh_interaction_binding_editor_controls()
		return false
	var preset_fields: Dictionary = _build_interaction_binding_preset_fields(preset_id, _selected_marker_id)
	if preset_fields.is_empty():
		_set_marker_feedback("Unbekannte Vorlage: %s" % preset_id)
		_refresh_interaction_binding_editor_controls()
		return false
	var preset_option := _get_interaction_binding_preset_option()
	if preset_option != null:
		_select_option_by_metadata(preset_option, String(preset_fields.get("preset_id", preset_id)))
	_apply_interaction_binding_fields_to_controls(preset_fields)
	_set_marker_feedback("Vorlage übernommen: %s." % String(preset_fields.get("label", preset_id)))
	_focus_interaction_binding_editor_controls(true)
	return true


func _get_interaction_binding_presets() -> Array:
	return [
		{
			"preset_id": "auto",
			"label": "Auto",
			"description": "Leitet Tür, Computer oder Haltezone vom gewählten Markertyp ab.",
		},
		{
			"preset_id": "door_breach",
			"label": "Tür / Aufbrechen",
			"interaction_type": MISSION_INTERACTION_POINT_BINDING_SCRIPT.TYPE_DOOR,
			"required_order": "breach",
			"duration_seconds": 0.0,
			"radius_world": 72.0,
			"required_state_suffix": "opened",
		},
		{
			"preset_id": "computer_operate",
			"label": "Computer / 18 s",
			"interaction_type": MISSION_INTERACTION_POINT_BINDING_SCRIPT.TYPE_COMPUTER,
			"required_order": "operate",
			"duration_seconds": 18.0,
			"radius_world": 96.0,
			"required_state_suffix": "controlled",
		},
		{
			"preset_id": "hold_zone_secure",
			"label": "Haltezone / 12 s",
			"interaction_type": MISSION_INTERACTION_POINT_BINDING_SCRIPT.TYPE_HOLD_ZONE,
			"required_order": "defend",
			"duration_seconds": 12.0,
			"radius_world": 128.0,
			"required_state_suffix": "secured",
		},
		{
			"preset_id": "aa_shutdown",
			"label": "Flugabwehr abschalten",
			"interaction_id": "aa_shutdown_zone",
			"display_name": "AA Shutdown Zone",
			"interaction_type": MISSION_INTERACTION_POINT_BINDING_SCRIPT.TYPE_HOLD_ZONE,
			"required_order": "take",
			"duration_seconds": 0.0,
			"radius_world": 160.0,
			"required_team": "team_alpha",
			"step_id": "disable_air_defense",
			"gate_id": "disable_air_defense",
			"required_state": "aa_disabled",
			"asset_hint": "air_defense",
		},
		{
			"preset_id": "cargo_landing_hold",
			"label": "Frachtlandung halten",
			"interaction_id": "cargo_landing_hold",
			"display_name": "Cargo Landing Hold",
			"interaction_type": MISSION_INTERACTION_POINT_BINDING_SCRIPT.TYPE_HOLD_ZONE,
			"required_order": "defend",
			"duration_seconds": 12.0,
			"radius_world": 128.0,
			"required_team": "team_alpha",
			"step_id": "cargo_touchdown_extract",
			"gate_id": "cargo_touchdown_extract",
			"required_state": "cargo_departed",
			"requires_step_id": "disable_air_defense",
			"asset_hint": "cargo_landing_zone",
		},
	]


func _build_interaction_binding_preset_fields(preset_id: String, marker_id: String) -> Dictionary:
	var normalized_preset_id: String = preset_id.strip_edges().to_lower()
	if normalized_preset_id.is_empty():
		normalized_preset_id = "auto"
	var preset: Dictionary = {}
	for preset_variant in _get_interaction_binding_presets():
		var candidate: Dictionary = Dictionary(preset_variant)
		if String(candidate.get("preset_id", "")).strip_edges().to_lower() == normalized_preset_id:
			preset = candidate
			break
	if preset.is_empty():
		return {}
	var selected_marker_id: String = marker_id.strip_edges()
	var interaction_type: String = String(preset.get("interaction_type", "")).strip_edges().to_lower()
	if normalized_preset_id == "auto" or interaction_type.is_empty():
		interaction_type = _infer_interaction_type_for_marker(selected_marker_id)
	var defaults: Dictionary = _build_default_interaction_binding_fields_for_marker(selected_marker_id, interaction_type)
	var fields: Dictionary = defaults.duplicate(true)
	for key_variant in preset.keys():
		var key: String = String(key_variant)
		if ["preset_id", "label", "description", "required_state_suffix"].has(key):
			continue
		fields[key] = preset.get(key_variant)
	var fallback_id: String = "%s_%s" % [selected_marker_id, interaction_type]
	fields["preset_id"] = normalized_preset_id
	fields["label"] = String(preset.get("label", normalized_preset_id))
	fields["marker_id"] = selected_marker_id
	fields["interaction_id"] = _normalize_interaction_binding_id(String(fields.get("interaction_id", "")), fallback_id)
	fields["interaction_type"] = interaction_type
	fields["display_name"] = String(fields.get("display_name", String(fields.get("interaction_id", "")).replace("_", " ").capitalize())).strip_edges()
	fields["required_team"] = String(fields.get("required_team", "team_alpha")).strip_edges()
	if String(fields.get("step_id", "")).strip_edges().is_empty() and normalized_preset_id != "auto":
		fields["step_id"] = String(fields.get("interaction_id", ""))
	if String(fields.get("gate_id", "")).strip_edges().is_empty():
		fields["gate_id"] = String(fields.get("step_id", ""))
	if String(fields.get("required_state", "")).strip_edges().is_empty() and preset.has("required_state_suffix"):
		fields["required_state"] = _normalize_interaction_binding_id("%s_%s" % [selected_marker_id, String(preset.get("required_state_suffix", ""))], "")
	return fields


func _apply_interaction_binding_fields_to_controls(fields: Dictionary) -> void:
	var id_line_edit := _get_interaction_binding_id_line_edit()
	if id_line_edit != null:
		id_line_edit.text = String(fields.get("interaction_id", ""))
	var type_option := _get_interaction_binding_type_option()
	if type_option != null:
		_select_option_by_metadata(type_option, String(fields.get("interaction_type", "")))
	var order_option := _get_interaction_binding_order_option()
	if order_option != null:
		_select_option_by_metadata(order_option, String(fields.get("required_order", "")))
	var duration_spinbox := _get_interaction_binding_duration_spinbox()
	if duration_spinbox != null:
		duration_spinbox.value = maxf(float(fields.get("duration_seconds", 0.0)), 0.0)
	var radius_spinbox := _get_interaction_binding_radius_spinbox()
	if radius_spinbox != null:
		radius_spinbox.value = maxf(float(fields.get("radius_world", 128.0)), 1.0)
	var team_line_edit := _get_interaction_binding_team_line_edit()
	if team_line_edit != null:
		team_line_edit.text = String(fields.get("required_team", ""))
	var step_line_edit := _get_interaction_binding_step_line_edit()
	if step_line_edit != null:
		step_line_edit.text = String(fields.get("step_id", ""))
	var state_line_edit := _get_interaction_binding_state_line_edit()
	if state_line_edit != null:
		state_line_edit.text = String(fields.get("required_state", ""))
	var requires_line_edit := _get_interaction_binding_requires_line_edit()
	if requires_line_edit != null:
		requires_line_edit.text = String(fields.get("requires_step_id", ""))


func _infer_interaction_type_for_marker(marker_id: String) -> String:
	var marker_type_id: String = ""
	if _terrain_map_data != null and not marker_id.is_empty() and bool(_terrain_map_data.call("has_marker", marker_id)):
		marker_type_id = String(_terrain_map_data.call("get_marker_type_id", marker_id)).strip_edges().to_lower()
	if marker_type_id.contains("door"):
		return MISSION_INTERACTION_POINT_BINDING_SCRIPT.TYPE_DOOR
	if marker_type_id.contains("computer") or marker_type_id.contains("console"):
		return MISSION_INTERACTION_POINT_BINDING_SCRIPT.TYPE_COMPUTER
	return MISSION_INTERACTION_POINT_BINDING_SCRIPT.TYPE_HOLD_ZONE


func _default_interaction_binding_radius(interaction_type: String) -> float:
	match interaction_type.strip_edges().to_lower():
		MISSION_INTERACTION_POINT_BINDING_SCRIPT.TYPE_DOOR:
			return 72.0
		MISSION_INTERACTION_POINT_BINDING_SCRIPT.TYPE_COMPUTER:
			return 96.0
		_:
			return 128.0


func _normalize_interaction_binding_id(raw_value: String, fallback: String) -> String:
	var normalized: String = raw_value.strip_edges().to_lower().replace(" ", "_").replace("-", "_")
	if normalized.is_empty():
		normalized = fallback.strip_edges().to_lower()
	return normalized


func _on_interaction_binding_apply_pressed() -> void:
	apply_selected_marker_interaction_binding_from_editor()


func _on_interaction_binding_remove_pressed() -> void:
	remove_selected_marker_interaction_binding_from_editor(String(_collect_interaction_binding_editor_fields().get("interaction_id", "")))


func _on_interaction_binding_preset_selected(_index: int) -> void:
	apply_interaction_binding_preset_to_editor(_get_option_selected_metadata(_get_interaction_binding_preset_option()))


func _set_marker_feedback(feedback_text: String) -> void:
	_marker_feedback_text = feedback_text.strip_edges()
	var marker_info_label := _get_marker_info_label()
	if marker_info_label == null:
		return
	if _marker_feedback_text.is_empty():
		marker_info_label.text = "Marker wählen, um ihn zu bearbeiten."
		return
	marker_info_label.text = _marker_feedback_text


func _on_add_marker_button_pressed() -> void:
	_add_marker_of_selected_type()


func _on_remove_marker_button_pressed() -> void:
	_delete_selected_marker()


func _on_height_tool_toggled(pressed: bool) -> void:
	_apply_tool_state(AUTHORING_TOOL_HEIGHT if pressed else AUTHORING_TOOL_NONE)


func _on_height_mode_selected(index: int) -> void:
	var option_button := _get_height_mode_option_button()
	if option_button == null or index < 0 or index >= option_button.item_count:
		return
	_height_tool_mode = String(option_button.get_item_metadata(index))
	_refresh_authoring_status_controls()


func _on_height_edge_selected(index: int) -> void:
	var option_button := _get_height_edge_option_button()
	if option_button == null or index < 0 or index >= option_button.item_count:
		return
	var edge_type: String = String(option_button.get_item_metadata(index))
	match edge_type:
		TERRAIN_TILE_DATA_SCRIPT.EDGE_CLIFF, TERRAIN_TILE_DATA_SCRIPT.EDGE_SLOPE, TERRAIN_TILE_DATA_SCRIPT.EDGE_NONE:
			_height_tool_edge_type = edge_type
		_:
			_height_tool_edge_type = TERRAIN_TILE_DATA_SCRIPT.EDGE_SLOPE
	_refresh_authoring_status_controls()


func _on_marker_tool_toggled(pressed: bool) -> void:
	_apply_tool_state(AUTHORING_TOOL_MARKER if pressed else AUTHORING_TOOL_NONE)


func _on_marker_list_item_selected(index: int) -> void:
	var marker_list := _get_marker_list()
	if marker_list == null or index < 0 or index >= marker_list.item_count:
		return
	_select_marker(String(marker_list.get_item_metadata(index)))


func _on_marker_list_item_activated(index: int) -> void:
	_on_marker_list_item_selected(index)
	_focus_marker_name_editor()


func _on_selected_marker_type_item_selected(index: int) -> void:
	if _reject_fixed_authored_layout_edit():
		return
	if _is_refreshing_marker_controls or _terrain_map_data == null or _selected_marker_id.is_empty():
		return
	var option_button := _get_selected_marker_type_option_button()
	if option_button == null or index < 0 or index >= option_button.item_count:
		return
	var marker_type_id: String = String(option_button.get_item_metadata(index)).strip_edges()
	if marker_type_id.is_empty():
		return
	if bool(TERRAIN_MARKER_CATALOG_SCRIPT.call("is_single_instance", marker_type_id)):
		for other_marker_id in PackedStringArray(_terrain_map_data.call("get_marker_ids")):
			if String(other_marker_id) == _selected_marker_id:
				continue
			if String(_terrain_map_data.call("get_marker_type_id", other_marker_id)) == marker_type_id:
				_set_marker_feedback("Es ist nur ein Marker „%s“ erlaubt." % String(TERRAIN_MARKER_CATALOG_SCRIPT.call("get_display_name", marker_type_id)))
				_refresh_marker_editor_controls()
				return
	_terrain_map_data.call("set_marker_type", _selected_marker_id, marker_type_id)
	_mark_dirty(true)
	_set_marker_feedback("Markertyp geändert.")
	_refresh_marker_overlay()
	_refresh_marker_editor_controls()


func _on_marker_name_text_changed(new_text: String) -> void:
	if _reject_fixed_authored_layout_edit():
		return
	if _is_refreshing_marker_controls or _terrain_map_data == null or _selected_marker_id.is_empty():
		return
	_terrain_map_data.call("set_marker_display_name", _selected_marker_id, new_text)
	_mark_dirty(true)
	_refresh_marker_overlay()
	_refresh_marker_editor_controls()


func _on_marker_name_text_submitted(_new_text: String) -> void:
	_focus_marker_name_editor(false)


func _on_marker_color_changed(marker_color: Color) -> void:
	if _reject_fixed_authored_layout_edit():
		return
	if _is_refreshing_marker_controls or _terrain_map_data == null or _selected_marker_id.is_empty():
		return
	_terrain_map_data.call("set_marker_color", _selected_marker_id, marker_color)
	_mark_dirty(true)
	_set_marker_feedback("Markerfarbe geändert.")
	_refresh_marker_overlay()
	_refresh_marker_editor_controls()


func _add_marker_of_selected_type() -> bool:
	if _reject_fixed_authored_layout_edit():
		return false
	if _terrain_map_data == null:
		return false
	var add_type_option := _get_add_marker_type_option_button()
	if add_type_option == null or add_type_option.selected < 0 or add_type_option.selected >= add_type_option.item_count:
		return false
	var marker_type_id: String = String(add_type_option.get_item_metadata(add_type_option.selected)).strip_edges()
	if marker_type_id.is_empty():
		return false
	var existing_marker_ids: PackedStringArray = _terrain_map_data.call("get_marker_ids")
	var marker_id: String = String(TERRAIN_MARKER_CATALOG_SCRIPT.call("build_marker_id", marker_type_id, existing_marker_ids))
	if bool(TERRAIN_MARKER_CATALOG_SCRIPT.call("is_single_instance", marker_type_id)) and bool(_terrain_map_data.call("has_marker", marker_id)):
		_select_marker(marker_id)
		_set_marker_feedback("Es gibt schon einen Marker „%s“." % String(TERRAIN_MARKER_CATALOG_SCRIPT.call("get_display_name", marker_type_id)))
		return false
	var spawn_position = _find_first_available_marker_world_position(_get_default_marker_spawn_position())
	if spawn_position == null:
		_set_marker_feedback("Es ist kein freies Feld für einen weiteren Marker da.")
		return false
	_terrain_map_data.call("set_marker", marker_id, marker_type_id, spawn_position)
	_mark_dirty(true)
	_select_marker(marker_id)
	_set_marker_feedback("Marker hinzugefügt. Auf der Karte setzen oder ziehen.")
	_refresh_marker_overlay()
	_refresh_marker_editor_controls()
	return true


## Ankermarker eines E2-Objekts folgen ihrer Kachel (Abgleich nach Undo/Redo und vor dem Speichern).
## Das Marker-Werkzeug versetzt oder loescht sie deshalb nicht, sondern verweist auf das Objekt.
func _reject_anchor_marker_edit(marker_id: String, action_hint: String) -> bool:
	if not EXTERN_UNDO.is_anchor_marker(_terrain_map_data, marker_id):
		return false
	var grid: Vector2i = EXTERN_UNDO.anchor_tile_grid(_terrain_map_data, marker_id)
	var where: String = " auf Feld %d,%d" % [grid.x, grid.y] if grid != Vector2i(-1, -1) else ""
	_set_marker_feedback("Dieser Marker gehört zum Objekt%s. %s" % [where, action_hint])
	return true


func _delete_selected_marker() -> bool:
	if _reject_fixed_authored_layout_edit():
		return false
	if _terrain_map_data == null or _selected_marker_id.is_empty() or not bool(_terrain_map_data.call("has_marker", _selected_marker_id)):
		return false
	if _reject_anchor_marker_edit(_selected_marker_id, "Lösche das Objekt."):
		return false
	_terrain_map_data.call("remove_marker", _selected_marker_id)
	_mark_dirty(true)
	_set_marker_feedback("Marker entfernt.")
	_selected_marker_id = ""
	_refresh_marker_overlay()
	_refresh_marker_editor_controls()
	return true


func _clear_marker_selection() -> void:
	if _selected_marker_id.is_empty():
		return
	_selected_marker_id = ""
	_refresh_marker_overlay()
	_refresh_marker_editor_controls()


func _select_marker(marker_id: String) -> void:
	var normalized_marker_id: String = marker_id.strip_edges()
	if _terrain_map_data == null or normalized_marker_id.is_empty() or not bool(_terrain_map_data.call("has_marker", normalized_marker_id)):
		_selected_marker_id = ""
		_set_selected_grid_position(Vector2i(-1, -1))
	else:
		_selected_marker_id = normalized_marker_id
		var marker_position: Vector2 = _terrain_map_data.call("get_marker_position", normalized_marker_id, Vector2.ZERO)
		if _terrain_registry != null:
			_set_selected_grid_position(_terrain_registry.world_to_grid(marker_position))
	_queue_editor_ui_refresh(EDITOR_UI_REFRESH_SELECTION)
	_refresh_marker_overlay()
	_refresh_marker_editor_controls()
	_focus_interaction_binding_editor_controls(false)


func _handle_marker_left_press(mouse_button_event: InputEventMouseButton) -> bool:
	var world_position: Vector2 = _screen_to_editor_world_position(mouse_button_event.position)
	var hit_marker_id: String = _find_marker_id_at_world_position(world_position)
	if not hit_marker_id.is_empty():
		_select_marker(hit_marker_id)
		if mouse_button_event.double_click:
			_focus_marker_name_editor()
			return true
		_dragged_marker_id = hit_marker_id
		_dragged_marker_press_screen_position = mouse_button_event.position
		_is_dragging_marker = true
		_has_dragged_marker = false
		return true
	if _selected_marker_id.is_empty():
		return false
	return _move_marker_to_world_position(_selected_marker_id, world_position)


## Auswaehlen: Nur ein Marker unter der Maus wird gewaehlt und kann gezogen werden (kein Versetzen auf leere Felder).
func _handle_marker_select_press(mouse_button_event: InputEventMouseButton) -> bool:
	var world_position: Vector2 = _screen_to_editor_world_position(mouse_button_event.position)
	var hit_marker_id: String = _find_marker_id_at_world_position(world_position)
	if hit_marker_id.is_empty():
		return false
	_select_marker(hit_marker_id)
	if mouse_button_event.double_click:
		_focus_marker_name_editor()
		return true
	_dragged_marker_id = hit_marker_id
	_dragged_marker_press_screen_position = mouse_button_event.position
	_is_dragging_marker = not _is_fixed_authored_layout()
	_has_dragged_marker = false
	return true


## Loeschen: Ein Marker oder Wegpunkt unter der Maus wird entfernt. Liefert true, wenn etwas entfernt wurde.
func _erase_marker_or_waypoint_at(world_position: Vector2) -> bool:
	if _reject_fixed_authored_layout_edit():
		return true
	var hit_marker_id: String = _find_marker_id_at_world_position(world_position)
	if not hit_marker_id.is_empty():
		_select_marker(hit_marker_id)
		return _delete_selected_marker()
	var waypoint_index: int = _find_patrol_waypoint_index_at(world_position)
	if waypoint_index >= 0:
		_remove_patrol_waypoint(waypoint_index)
		return true
	return false


## Drehen: Klick dreht ein Objekt oder Gebaeude um 15 Grad, mit Umschalt um 90 Grad, mit Strg zurueck.
## Eine Rampe dreht um 60 Grad (zurueck mit Strg oder wie bisher mit Umschalt).
func _rotate_at_world_position(world_position: Vector2, backwards: bool, coarse: bool = false) -> bool:
	var tile_data = _resolve_tile_at_world_position(world_position)
	if tile_data == null:
		return false
	_set_selected_grid_position(tile_data.grid_position)
	_queue_editor_ui_refresh(EDITOR_UI_REFRESH_SELECTION | EDITOR_UI_REFRESH_PROPERTIES)
	var step: float = ROTATION_COARSE_STEP_DEGREES if coarse else ROTATION_FINE_STEP_DEGREES
	if _rotate_selected_object(-step if backwards else step):
		return true
	if _uses_explicit_hex_terrain() and int(tile_data.ramp_direction) >= 0:
		_rotate_explicit_terrain_selection(-1 if (backwards or coarse) else 1)
		return true
	_set_status_note("Hier ist nichts drehbar.")
	return false


func _update_marker_drag(world_position: Vector2, _relative: Vector2) -> bool:
	if not _is_dragging_marker or _dragged_marker_id.is_empty():
		return false
	if _is_pointer_over_control():
		return true
	var current_screen_position: Vector2 = get_viewport().get_mouse_position()
	if not _has_dragged_marker and _dragged_marker_press_screen_position.distance_to(current_screen_position) < MARKER_DRAG_THRESHOLD:
		return true
	_has_dragged_marker = true
	_move_marker_to_world_position(_dragged_marker_id, world_position, true)
	return true


func _finish_marker_drag() -> bool:
	if not _is_dragging_marker:
		return false
	if _has_dragged_marker:
		_set_marker_feedback("Marker verschoben.")
		_refresh_marker_editor_controls()
	_is_dragging_marker = false
	_has_dragged_marker = false
	_dragged_marker_id = ""
	return true


func _move_marker_to_world_position(marker_id: String, world_position: Vector2, is_drag: bool = false) -> bool:
	if _reject_fixed_authored_layout_edit():
		return false
	if _terrain_map_data == null or marker_id.is_empty():
		return false
	if _reject_anchor_marker_edit(marker_id, "Verschiebe das Objekt."):
		return false
	var snapped_position = _snap_world_position_to_tile_center(world_position)
	if snapped_position == null:
		if not is_drag:
			_set_marker_feedback("Marker lassen sich nur auf vorhandene Felder setzen.")
		return false
	if not _can_place_marker_at_world_position(marker_id, snapped_position):
		if not is_drag:
			_set_marker_feedback("Auf diesem Feld liegt schon ein anderer Marker.")
		return false
	_terrain_map_data.call("set_marker_position", marker_id, snapped_position)
	_mark_dirty(true)
	_select_marker(marker_id)
	_queue_3d_map_refresh()
	if not is_drag:
		_set_marker_feedback("Marker in die Mitte des Feldes gesetzt.")
	return true


func _snap_world_position_to_tile_center(world_position: Vector2):
	var tile_data = _resolve_tile_at_world_position(world_position)
	if tile_data == null:
		return null
	return Vector2(tile_data.world_position)


func _find_marker_id_at_world_position(world_position: Vector2) -> String:
	return String(MAP_EDITOR_MARKER_TOOL_SCRIPT.call("find_marker_id_at_world_position", _terrain_map_data, world_position, MARKER_PICK_RADIUS, true))


func _can_place_marker_at_world_position(marker_id: String, world_position: Vector2) -> bool:
	return bool(MAP_EDITOR_MARKER_TOOL_SCRIPT.call("can_place_marker_at_world_position", _terrain_map_data, marker_id, world_position))


func _find_first_available_marker_world_position(preferred_world_position: Vector2, ignore_marker_id: String = ""):
	var preferred_tile_position = _snap_world_position_to_tile_center(preferred_world_position)
	return MAP_EDITOR_MARKER_TOOL_SCRIPT.call("find_first_available_marker_world_position", _terrain_map_data, preferred_tile_position, ignore_marker_id)


func _marker_positions_equal(a: Vector2, b: Vector2) -> bool:
	return bool(MAP_EDITOR_MARKER_TOOL_SCRIPT.call("marker_positions_equal", a, b))


func _get_default_marker_spawn_position() -> Vector2:
	var selected_tile = _get_selected_tile()
	if selected_tile != null:
		return Vector2(selected_tile.world_position)
	if _terrain_map_data == null:
		return Vector2.ZERO
	var grid_size: Vector2i = _terrain_map_data.call("get_grid_size")
	var center_grid := Vector2i(maxi(grid_size.x / 2, 0), maxi(grid_size.y / 2, 0))
	var center_tile = _terrain_map_data.call("get_tile_at_grid", center_grid)
	if center_tile != null:
		return Vector2(center_tile.world_position)
	var tiles: Array = _terrain_map_data.call("get_tiles")
	if tiles.is_empty():
		return Vector2.ZERO
	return Vector2(tiles[0].world_position)


func _ensure_marker_overlay() -> void:
	var existing_overlay := get_node_or_null(MARKER_OVERLAY_NAME) as Node2D
	if existing_overlay != null:
		return
	var overlay := Node2D.new()
	overlay.name = MARKER_OVERLAY_NAME
	overlay.z_index = 36
	add_child(overlay)


func _refresh_marker_overlay() -> void:
	var overlay := get_node_or_null(MARKER_OVERLAY_NAME) as Node2D
	if overlay == null:
		_queue_3d_map_refresh()
		return
	for child in overlay.get_children():
		child.queue_free()
	if _terrain_map_data == null:
		_queue_3d_map_refresh()
		return
	for marker_id in PackedStringArray(_terrain_map_data.call("get_marker_ids")):
		var marker_record: Dictionary = Dictionary(_terrain_map_data.call("get_marker_record", marker_id))
		var marker_position: Vector2 = Vector2(marker_record.get("position", Vector2.ZERO))
		var marker_host := Node2D.new()
		marker_host.name = "Marker_%s" % marker_id
		marker_host.position = marker_position
		overlay.add_child(marker_host)
		var marker_color: Color = Color(marker_record.get("color", Color(0.9, 0.9, 0.9, 1.0)))
		var marker_symbol: String = String(marker_record.get("symbol", TERRAIN_MARKER_CATALOG_SCRIPT.call("get_symbol", marker_id))).strip_edges().to_lower()
		_add_marker_symbol_to_host(marker_host, marker_symbol, marker_color, String(marker_id) == _selected_marker_id)
		var marker_label := Label.new()
		marker_label.text = String(marker_record.get("name", marker_id)).strip_edges()
		marker_label.position = Vector2(14.0, -22.0)
		marker_label.modulate = marker_color.lightened(0.18)
		marker_label.add_theme_font_size_override("font_size", 11)
		marker_host.add_child(marker_label)
	_queue_3d_map_refresh()


func _add_marker_symbol_to_host(host: Node2D, marker_symbol: String, marker_color: Color, is_selected: bool) -> void:
	var polygon_points: PackedVector2Array = PackedVector2Array()
	match marker_symbol:
		TERRAIN_MARKER_CATALOG_SCRIPT.SYMBOL_SQUARE:
			polygon_points = PackedVector2Array([
				Vector2(-8.0, -8.0),
				Vector2(8.0, -8.0),
				Vector2(8.0, 8.0),
				Vector2(-8.0, 8.0),
			])
		TERRAIN_MARKER_CATALOG_SCRIPT.SYMBOL_DIAMOND:
			polygon_points = PackedVector2Array([
				Vector2(0.0, -10.0),
				Vector2(10.0, 0.0),
				Vector2(0.0, 10.0),
				Vector2(-10.0, 0.0),
			])
		TERRAIN_MARKER_CATALOG_SCRIPT.SYMBOL_TRIANGLE:
			polygon_points = PackedVector2Array([
				Vector2(0.0, -10.0),
				Vector2(10.0, 9.0),
				Vector2(-10.0, 9.0),
			])
		TERRAIN_MARKER_CATALOG_SCRIPT.SYMBOL_FLAG:
			var pole := Line2D.new()
			pole.width = 2.0
			pole.default_color = marker_color
			pole.add_point(Vector2(-6.0, 10.0))
			pole.add_point(Vector2(-6.0, -10.0))
			host.add_child(pole)
			polygon_points = PackedVector2Array([
				Vector2(-6.0, -10.0),
				Vector2(8.0, -6.0),
				Vector2(-6.0, -1.0),
			])
		_:
			polygon_points = PackedVector2Array()
	if not polygon_points.is_empty():
		var polygon := Polygon2D.new()
		polygon.polygon = polygon_points
		polygon.color = marker_color
		host.add_child(polygon)
	if marker_symbol == TERRAIN_MARKER_CATALOG_SCRIPT.SYMBOL_CROSS or marker_symbol == TERRAIN_MARKER_CATALOG_SCRIPT.SYMBOL_CHEVRON:
		var line := Line2D.new()
		line.width = 3.0
		line.default_color = marker_color
		if marker_symbol == TERRAIN_MARKER_CATALOG_SCRIPT.SYMBOL_CROSS:
			line.add_point(Vector2(-8.0, -8.0))
			line.add_point(Vector2(8.0, 8.0))
			line.add_point(Vector2(0.0, 0.0))
			line.add_point(Vector2(-8.0, 8.0))
			line.add_point(Vector2(8.0, -8.0))
		else:
			line.add_point(Vector2(-9.0, -7.0))
			line.add_point(Vector2(0.0, 0.0))
			line.add_point(Vector2(-9.0, 7.0))
			line.add_point(Vector2(0.0, 0.0))
			line.add_point(Vector2(9.0, 0.0))
		host.add_child(line)
	if marker_symbol == TERRAIN_MARKER_CATALOG_SCRIPT.SYMBOL_CIRCLE or (polygon_points.is_empty() and marker_symbol != TERRAIN_MARKER_CATALOG_SCRIPT.SYMBOL_CROSS and marker_symbol != TERRAIN_MARKER_CATALOG_SCRIPT.SYMBOL_CHEVRON):
		var circle := Polygon2D.new()
		var circle_points := PackedVector2Array()
		for point_index in range(14):
			var angle: float = TAU * float(point_index) / 14.0
			circle_points.append(Vector2(cos(angle), sin(angle)) * 8.5)
		circle.polygon = circle_points
		circle.color = marker_color
		host.add_child(circle)
	if is_selected:
		var selection_outline := Line2D.new()
		selection_outline.width = 2.0
		selection_outline.default_color = Color(1.0, 1.0, 1.0, 0.96)
		selection_outline.closed = true
		selection_outline.add_point(Vector2(0.0, -14.0))
		selection_outline.add_point(Vector2(14.0, 0.0))
		selection_outline.add_point(Vector2(0.0, 14.0))
		selection_outline.add_point(Vector2(-14.0, 0.0))
		host.add_child(selection_outline)


func _focus_marker_name_editor(grab_focus: bool = true) -> void:
	var marker_name_line_edit := _get_marker_name_line_edit()
	if marker_name_line_edit == null:
		return
	if grab_focus:
		marker_name_line_edit.grab_focus()
		marker_name_line_edit.select_all()
	else:
		marker_name_line_edit.release_focus()


func _focus_interaction_binding_editor_controls(grab_preset_focus: bool = false) -> void:
	if _selected_marker_id.is_empty():
		return
	call_deferred("_apply_interaction_binding_editor_focus_scroll", grab_preset_focus)


func _apply_interaction_binding_editor_focus_scroll(grab_preset_focus: bool = false) -> void:
	var property_scroll := get_node_or_null("UI/PropertyPanel/Margin") as ScrollContainer
	var editor_panel := _get_interaction_binding_editor_panel()
	if property_scroll == null or editor_panel == null:
		return
	var scrollbar := property_scroll.get_v_scroll_bar()
	var scroll_rect: Rect2 = property_scroll.get_global_rect()
	var editor_rect: Rect2 = editor_panel.get_global_rect()
	var padding: float = 18.0
	var target_scroll: int = property_scroll.scroll_vertical
	if editor_rect.position.y < scroll_rect.position.y + padding:
		target_scroll += floori(editor_rect.position.y - scroll_rect.position.y - padding)
	elif editor_rect.end.y > scroll_rect.end.y - padding:
		target_scroll += ceili(editor_rect.end.y - scroll_rect.end.y + padding)
	if scrollbar != null:
		target_scroll = clampi(target_scroll, 0, int(ceil(scrollbar.max_value)))
	property_scroll.scroll_vertical = target_scroll
	if grab_preset_focus:
		var preset_option := _get_interaction_binding_preset_option()
		if preset_option != null and preset_option.is_visible_in_tree():
			preset_option.grab_focus()


func _build_interaction_binding_focus_scroll_snapshot() -> Dictionary:
	var property_scroll := get_node_or_null("UI/PropertyPanel/Margin") as ScrollContainer
	var editor_panel := _get_interaction_binding_editor_panel()
	var preset_option := _get_interaction_binding_preset_option()
	var scroll_rect: Rect2 = property_scroll.get_global_rect() if property_scroll != null else Rect2()
	var editor_rect: Rect2 = editor_panel.get_global_rect() if editor_panel != null else Rect2()
	var visible: bool = property_scroll != null and editor_panel != null and property_scroll.is_visible_in_tree() and editor_panel.is_visible_in_tree() and scroll_rect.intersects(editor_rect)
	return {
		"schema": "sternenbuergerchen.map_editor_interaction_binding_focus_scroll.v1",
		"property_panel_scrollable": property_scroll != null and int(property_scroll.vertical_scroll_mode) != int(ScrollContainer.SCROLL_MODE_DISABLED),
		"scroll_vertical": property_scroll.scroll_vertical if property_scroll != null else 0,
		"editor_visible_footprint": visible and editor_rect.size.x > 2.0 and editor_rect.size.y > 2.0,
		"preset_has_focus": preset_option != null and preset_option.has_focus(),
		"ui_sets_gameplay_truth": false,
	}


func _set_property_controls_enabled(is_enabled: bool) -> void:
	var fixed_layout: bool = _is_fixed_authored_layout()
	is_enabled = is_enabled and not fixed_layout
	var reason: String = FIXED_AUTHORED_LAYOUT_NOTICE if fixed_layout else "Nichts gewählt."
	UI_LOCK_SCRIPT.set_locked(_get_walkable_checkbox(), not is_enabled, reason)
	UI_LOCK_SCRIPT.set_locked(_get_blocks_los_checkbox(), not is_enabled, reason)
	UI_LOCK_SCRIPT.set_locked(_get_cover_spinbox(), not is_enabled, reason)
	UI_LOCK_SCRIPT.set_locked(_get_height_spinbox(), not is_enabled, reason)
	UI_LOCK_SCRIPT.set_locked(_get_surface_option_button(), not is_enabled, reason)
	var edge_type_btn := _get_edge_type_option_button()
	if edge_type_btn != null:
		var hex_terrain: bool = _uses_explicit_hex_terrain()
		UI_LOCK_SCRIPT.set_locked(edge_type_btn, not is_enabled or hex_terrain, reason if not is_enabled else "Auf Hexkarten gibt es Plateau und Rampe statt Kanten.")


func _refresh_object_rotation_controls(tile_data) -> void:
	var row := get_node_or_null("UI/ObjectPanel/Scroll/VBox/ObjectRotationRow") as HBoxContainer
	var left_button := _get_object_rotate_left_button()
	var right_button := _get_object_rotate_right_button()
	var value_label := _get_object_rotation_value_label()
	var has_rotatable_object: bool = _tile_has_rotatable_object(tile_data) or (tile_data != null and _building_owns_grid(Vector2i(tile_data.grid_position)))
	var rotation_reason: String = "Nichts gewählt." if tile_data == null else "Dieses Objekt lässt sich nicht drehen."
	if row != null:
		row.visible = true
	if left_button != null:
		UI_LOCK_SCRIPT.set_locked(left_button, not has_rotatable_object, rotation_reason)
	if right_button != null:
		UI_LOCK_SCRIPT.set_locked(right_button, not has_rotatable_object, rotation_reason)
	for fine_button in [_get_object_rotate_fine_button(false), _get_object_rotate_fine_button(true)]:
		if fine_button != null:
			UI_LOCK_SCRIPT.set_locked(fine_button, not has_rotatable_object, rotation_reason)
	var move_row := get_node_or_null("UI/ObjectPanel/Scroll/VBox/ObjectMoveRow") as Control
	if move_row != null:
		move_row.visible = _selected_object_is_movable()
	if value_label != null:
		# Ohne drehbares Objekt bleibt das Feld leer (vorher stand dort ein abgeschnittener Strich am rechten Rand).
		value_label.text = "%d°" % int(round(_get_tile_object_rotation_degrees(tile_data))) if has_rotatable_object else ""


func _refresh_object_scale_controls(tile_data) -> void:
	var row := get_node_or_null("UI/ObjectPanel/Scroll/VBox/DetailsBox/ObjectScaleRow") as HBoxContainer
	var scale_spinbox := _get_object_scale_spinbox()
	var reset_button := _get_object_scale_reset_button()
	var has_scalable_object: bool = _tile_has_scalable_object(tile_data)
	if row != null:
		row.visible = tile_data != null
	if scale_spinbox != null:
		scale_spinbox.editable = has_scalable_object
		scale_spinbox.value = _get_tile_object_scale(tile_data)
	if reset_button != null:
		reset_button.disabled = not has_scalable_object


func _tile_has_rotatable_object(tile_data) -> bool:
	if tile_data == null:
		return false
	var object_type_id: String = String(tile_data.object_type_id).strip_edges().to_lower() if tile_data.object_type_id is String else ""
	if not object_type_id.is_empty():
		return true
	var type_id: String = String(tile_data.type_id).strip_edges().to_lower() if tile_data.type_id is String else ""
	if type_id.is_empty() or _tile_catalog == null or not _tile_catalog.has_method("is_object_layer_type"):
		return false
	if type_id == "station_floor_panel" or type_id == "modular_floor" or type_id == "modular_floor_big":
		return true
	if bool(_tile_catalog.call("is_object_layer_type", type_id)):
		return true
	if _tile_catalog.has_method("is_structure_layer_type"):
		return bool(_tile_catalog.call("is_structure_layer_type", type_id)) and (type_id.begins_with("station_") or type_id.begins_with("modular_"))
	return false


func _tile_has_scalable_object(tile_data) -> bool:
	if tile_data!=null and _building_owns_grid(Vector2i(tile_data.grid_position)): return true
	return _tile_has_rotatable_object(tile_data)


func _palette_type_uses_object_scale(type_id: String) -> bool:
	var normalized_type_id: String = type_id.strip_edges().to_lower()
	if normalized_type_id.is_empty():
		return false
	if normalized_type_id == "station_floor_panel" or normalized_type_id == "modular_floor" or normalized_type_id == "modular_floor_big":
		return true
	if _tile_catalog != null:
		if _tile_catalog.has_method("is_object_layer_type") and bool(_tile_catalog.call("is_object_layer_type", normalized_type_id)):
			return true
		if _tile_catalog.has_method("is_structure_layer_type") and bool(_tile_catalog.call("is_structure_layer_type", normalized_type_id)):
			return true
	return (
		normalized_type_id.begins_with("station_")
		or normalized_type_id.begins_with("station_set_")
		or normalized_type_id.begins_with("modular_")
		or normalized_type_id.begins_with("factory_")
		or normalized_type_id.begins_with("spacekit_")
		or normalized_type_id.begins_with("wall_")
		or normalized_type_id.begins_with("cliff_")
		or normalized_type_id.begins_with("rock_")
	)


func _palette_type_uses_object_rotation(type_id: String) -> bool:
	return _palette_type_uses_object_scale(type_id)


func _get_tile_object_rotation_degrees(tile_data) -> float:
	if tile_data == null:
		return 0.0
	var building_id:=BUILDING_AUTHORING.id_at_grid(_terrain_map_data,Vector2i(tile_data.grid_position))
	if not building_id.is_empty():
		for prop in Array(_terrain_map_data.get_place_presentation().get("props",[])):
			if String(prop.get("building_id",""))==building_id: return float(prop.get("rotation_degrees",0.0))
	return fposmod(float(tile_data.object_rotation_degrees), 360.0)


func _get_tile_object_scale(tile_data) -> float:
	if tile_data == null:
		return OBJECT_SCALE_DEFAULT
	var building_id:=BUILDING_AUTHORING.id_at_grid(_terrain_map_data,Vector2i(tile_data.grid_position))
	if not building_id.is_empty():
		for prop in Array(_terrain_map_data.get_place_presentation().get("props",[])):
			if String(prop.get("building_id",""))==building_id: return float(prop.get("scale",1.0))
	return _normalize_object_scale(float(tile_data.object_scale))


func _normalize_object_scale(value: float) -> float:
	if is_nan(value) or is_inf(value):
		return OBJECT_SCALE_DEFAULT
	return snappedf(clampf(value, OBJECT_SCALE_MIN, OBJECT_SCALE_MAX), 0.001)


func _normalize_object_rotation_degrees(value: float) -> float:
	if is_nan(value) or is_inf(value):
		return 0.0
	return fposmod(snappedf(value, ROTATION_FINE_STEP_DEGREES), 360.0)


func _rotate_selected_object(delta_degrees: float) -> bool:
	if not _building_id_at_selected().is_empty():
		return bool(request_building_operation("rotate",{"building_id":_building_id_at_selected(),"delta_degrees":delta_degrees}).get("ok",false))
	if _reject_fixed_authored_layout_edit():
		return false
	var tile_data = _get_selected_tile()
	if not _tile_has_rotatable_object(tile_data):
		return false
	var owns_undo_transaction: bool = _ensure_undo_transaction("rotate_object")
	_store_undo_state(tile_data)
	tile_data.object_rotation_degrees = fposmod(float(tile_data.object_rotation_degrees) + delta_degrees, 360.0)
	_refresh_tile_visual(tile_data)
	if owns_undo_transaction:
		commit_undo_transaction()
	_mark_dirty(true)
	_queue_editor_ui_refresh(EDITOR_UI_REFRESH_PROPERTIES)
	return true


func set_selected_object_scale(value: float) -> bool:
	var building_id := _building_id_at_selected()
	if not building_id.is_empty():
		# Gebaeude nachtraeglich skalieren (Editor S2): ueber den Gebaeudeplan, der Huelle, reservierte Felder,
		# Ueberschneidung und Untergrund prueft; ein Undo-Schritt je Aenderung. Abgelehnt -> Feld zeigt wieder den Ist-Wert.
		var normalized_building_scale: float = _normalize_object_scale(value)
		if is_equal_approx(_get_tile_object_scale(_get_selected_tile()), normalized_building_scale):
			return false
		var ok := bool(request_building_operation("scale",{"building_id":building_id,"scale":normalized_building_scale}).get("ok",false))
		if not ok:
			_queue_editor_ui_refresh(EDITOR_UI_REFRESH_PROPERTIES)
		return ok
	if _reject_fixed_authored_layout_edit():
		return false
	var tile_data = _get_selected_tile()
	if not _tile_has_scalable_object(tile_data):
		return false
	var normalized_scale: float = _normalize_object_scale(value)
	if is_equal_approx(float(tile_data.object_scale), normalized_scale):
		_refresh_object_scale_controls(tile_data)
		return false
	var owns_undo_transaction: bool = _ensure_undo_transaction("scale_object")
	_store_undo_state(tile_data)
	tile_data.object_scale = normalized_scale
	_refresh_tile_visual(tile_data)
	if owns_undo_transaction:
		commit_undo_transaction()
	_mark_dirty(true)
	_queue_editor_ui_refresh(EDITOR_UI_REFRESH_PROPERTIES)
	return true


func set_object_placement_scale(value: float) -> bool:
	return _set_object_placement_scale_internal(value, true)


func _set_object_placement_scale_internal(value: float, persist_preferences: bool) -> bool:
	var normalized_scale: float = _normalize_object_scale(value)
	var changed: bool = not is_equal_approx(_placement_object_scale, normalized_scale)
	_placement_object_scale = normalized_scale
	var placement_scale_spinbox := _get_placement_object_scale_spinbox()
	if placement_scale_spinbox != null and not is_equal_approx(float(placement_scale_spinbox.value), _placement_object_scale):
		placement_scale_spinbox.value = _placement_object_scale
	_refresh_palette_workflow_controls()
	if changed and persist_preferences:
		_save_palette_authoring_preferences()
	return changed


func set_object_placement_scale_preset(value: float) -> bool:
	return set_object_placement_scale(value)


func get_object_placement_scale() -> float:
	return _placement_object_scale


func set_object_placement_rotation_degrees(value: float) -> bool:
	return _set_object_placement_rotation_internal(value, true)


func _set_object_placement_rotation_internal(value: float, persist_preferences: bool) -> bool:
	var normalized_rotation: float = _normalize_object_rotation_degrees(value)
	var changed: bool = not is_equal_approx(_placement_object_rotation_degrees, normalized_rotation)
	_placement_object_rotation_degrees = normalized_rotation
	_refresh_palette_workflow_controls()
	if changed and persist_preferences:
		_save_palette_authoring_preferences()
	return changed


func rotate_object_placement_rotation_left_for_authoring() -> bool:
	return set_object_placement_rotation_degrees(_placement_object_rotation_degrees - 90.0)


func rotate_object_placement_rotation_right_for_authoring() -> bool:
	return set_object_placement_rotation_degrees(_placement_object_rotation_degrees + 90.0)


func get_object_placement_rotation_degrees() -> float:
	return _placement_object_rotation_degrees


func save_palette_authoring_preferences_for_test() -> bool:
	return _save_palette_authoring_preferences()


func set_palette_authoring_preferences_path_for_test(path: String) -> bool:
	var normalized_path: String = path.strip_edges()
	if normalized_path.is_empty() or not normalized_path.begins_with("user://"):
		return false
	_palette_authoring_preferences_path = normalized_path
	_palette_preferences_loaded = false
	_palette_preferences_saved = false
	_palette_preferences_last_error = ""
	return true


func load_palette_authoring_preferences_for_test() -> bool:
	var loaded: bool = _load_palette_authoring_preferences()
	_populate_tile_palette()
	_refresh_palette_filter_controls()
	_refresh_palette_workflow_controls()
	_refresh_runtime_builder_workbench_controls()
	return loaded


func clear_palette_authoring_preferences_for_test() -> bool:
	var preferences_path: String = _get_palette_authoring_preferences_path()
	if FileAccess.file_exists(preferences_path):
		var absolute_path: String = ProjectSettings.globalize_path(preferences_path)
		var remove_error: Error = DirAccess.remove_absolute(absolute_path)
		if remove_error != OK:
			_palette_preferences_last_error = "remove_failed:%s" % error_string(remove_error)
			return false
	_palette_favorite_type_ids = PackedStringArray()
	_palette_recent_type_ids = PackedStringArray()
	_palette_asset_scale_overrides = {}
	_palette_asset_rotation_overrides = {}
	_placement_object_scale = OBJECT_SCALE_DEFAULT
	_placement_object_rotation_degrees = 0.0
	_palette_preferences_loaded = false
	_palette_preferences_saved = false
	_palette_preferences_last_error = ""
	return true


func _load_palette_authoring_preferences() -> bool:
	_palette_preferences_last_error = ""
	var preferences_path: String = _get_palette_authoring_preferences_path()
	if not FileAccess.file_exists(preferences_path):
		_palette_preferences_loaded = false
		return false
	var file := FileAccess.open(preferences_path, FileAccess.READ)
	if file == null:
		_palette_preferences_last_error = "open_read_failed:%s" % error_string(FileAccess.get_open_error())
		_palette_preferences_loaded = false
		return false
	var text: String = file.get_as_text()
	file.close()
	var parsed = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		_palette_preferences_last_error = "parse_failed"
		_palette_preferences_loaded = false
		return false
	var preferences: Dictionary = Dictionary(parsed)
	var schema: String = String(preferences.get("schema", "")).strip_edges()
	if not schema.is_empty() and schema != PALETTE_AUTHORING_PREFERENCES_SCHEMA:
		_palette_preferences_last_error = "schema_mismatch:%s" % schema
		_palette_preferences_loaded = false
		return false
	_palette_favorite_type_ids = _normalize_palette_preference_type_ids(preferences.get("favorite_type_ids", []), -1)
	_palette_recent_type_ids = _normalize_palette_preference_type_ids(preferences.get("recent_type_ids", []), PALETTE_RECENT_MAX_COUNT)
	_palette_asset_scale_overrides = _normalize_palette_scale_overrides(preferences.get("asset_scale_overrides", {}))
	_palette_asset_rotation_overrides = _normalize_palette_rotation_overrides(preferences.get("asset_rotation_overrides", {}))
	if preferences.has("placement_scale"):
		_set_object_placement_scale_internal(float(preferences.get("placement_scale", OBJECT_SCALE_DEFAULT)), false)
	if preferences.has("placement_rotation_degrees"):
		_set_object_placement_rotation_internal(float(preferences.get("placement_rotation_degrees", 0.0)), false)
	_palette_preferences_loaded = true
	_palette_preferences_load_count += 1
	return true


func _save_palette_authoring_preferences() -> bool:
	_palette_preferences_last_error = ""
	var preferences: Dictionary = {
		"schema": PALETTE_AUTHORING_PREFERENCES_SCHEMA,
		"favorite_type_ids": Array(_palette_favorite_type_ids),
		"recent_type_ids": Array(_palette_recent_type_ids),
		"placement_scale": _placement_object_scale,
		"placement_rotation_degrees": _placement_object_rotation_degrees,
		"asset_scale_overrides": _palette_asset_scale_overrides.duplicate(true),
		"asset_rotation_overrides": _palette_asset_rotation_overrides.duplicate(true),
		"stores_gameplay_truth": false,
	}
	var file := FileAccess.open(_get_palette_authoring_preferences_path(), FileAccess.WRITE)
	if file == null:
		_palette_preferences_last_error = "open_write_failed:%s" % error_string(FileAccess.get_open_error())
		_palette_preferences_saved = false
		return false
	file.store_string(JSON.stringify(preferences, "\t"))
	file.close()
	_palette_preferences_saved = true
	_palette_preferences_save_count += 1
	return true


func _get_palette_authoring_preferences_path() -> String:
	var path: String = _palette_authoring_preferences_path.strip_edges()
	return path if not path.is_empty() else PALETTE_AUTHORING_PREFERENCES_PATH


func _normalize_palette_preference_type_ids(value, max_count: int = -1) -> PackedStringArray:
	var result: PackedStringArray = PackedStringArray()
	if typeof(value) != TYPE_ARRAY and typeof(value) != TYPE_PACKED_STRING_ARRAY:
		return result
	for entry in value:
		var type_id: String = String(entry).strip_edges().to_lower()
		if type_id.is_empty() or result.has(type_id):
			continue
		if _tile_catalog != null and not _tile_catalog.has_type(type_id):
			continue
		result.append(type_id)
		if max_count > 0 and result.size() >= max_count:
			break
	return result


func _normalize_palette_scale_overrides(value) -> Dictionary:
	var result: Dictionary = {}
	if typeof(value) != TYPE_DICTIONARY:
		return result
	var source: Dictionary = Dictionary(value)
	for key in source.keys():
		var type_id: String = String(key).strip_edges().to_lower()
		if type_id.is_empty() or _tile_catalog == null or not _tile_catalog.has_type(type_id):
			continue
		if not _palette_type_uses_object_scale(type_id):
			continue
		result[type_id] = _normalize_object_scale(float(source.get(key, OBJECT_SCALE_DEFAULT)))
	return result


func _normalize_palette_rotation_overrides(value) -> Dictionary:
	var result: Dictionary = {}
	if typeof(value) != TYPE_DICTIONARY:
		return result
	var source: Dictionary = Dictionary(value)
	for key in source.keys():
		var type_id: String = String(key).strip_edges().to_lower()
		if type_id.is_empty() or _tile_catalog == null or not _tile_catalog.has_type(type_id):
			continue
		if not _palette_type_uses_object_rotation(type_id):
			continue
		result[type_id] = _normalize_object_rotation_degrees(float(source.get(key, 0.0)))
	return result


func _palette_has_scale_override(type_id: String) -> bool:
	return _palette_asset_scale_overrides.has(type_id.strip_edges().to_lower())


func _get_palette_scale_override(type_id: String) -> float:
	var normalized_type_id: String = type_id.strip_edges().to_lower()
	if not _palette_asset_scale_overrides.has(normalized_type_id):
		return OBJECT_SCALE_DEFAULT
	return _normalize_object_scale(float(_palette_asset_scale_overrides.get(normalized_type_id, OBJECT_SCALE_DEFAULT)))


func _apply_palette_scale_override_for_type(type_id: String) -> bool:
	var normalized_type_id: String = type_id.strip_edges().to_lower()
	if normalized_type_id.is_empty() or not _palette_has_scale_override(normalized_type_id):
		return false
	if not _palette_type_uses_object_scale(normalized_type_id):
		return false
	return _set_object_placement_scale_internal(_get_palette_scale_override(normalized_type_id), false)


func save_palette_scale_override_for_authoring(type_id: String = "") -> bool:
	var normalized_type_id: String = type_id.strip_edges().to_lower()
	if normalized_type_id.is_empty():
		normalized_type_id = _selected_type_id.strip_edges().to_lower()
	if normalized_type_id.is_empty() or _tile_catalog == null or not _tile_catalog.has_type(normalized_type_id):
		return false
	if not _palette_type_uses_object_scale(normalized_type_id):
		return false
	var normalized_scale: float = _normalize_object_scale(_placement_object_scale)
	if _palette_asset_scale_overrides.has(normalized_type_id) and is_equal_approx(float(_palette_asset_scale_overrides.get(normalized_type_id)), normalized_scale):
		_refresh_palette_workflow_controls()
		return false
	_palette_asset_scale_overrides[normalized_type_id] = normalized_scale
	_refresh_palette_workflow_controls()
	return _save_palette_authoring_preferences()


func clear_palette_scale_override_for_authoring(type_id: String = "") -> bool:
	var normalized_type_id: String = type_id.strip_edges().to_lower()
	if normalized_type_id.is_empty():
		normalized_type_id = _selected_type_id.strip_edges().to_lower()
	if normalized_type_id.is_empty() or not _palette_asset_scale_overrides.has(normalized_type_id):
		_refresh_palette_workflow_controls()
		return false
	_palette_asset_scale_overrides.erase(normalized_type_id)
	_refresh_palette_workflow_controls()
	return _save_palette_authoring_preferences()


func _palette_has_rotation_override(type_id: String) -> bool:
	return _palette_asset_rotation_overrides.has(type_id.strip_edges().to_lower())


func _get_palette_rotation_override(type_id: String) -> float:
	var normalized_type_id: String = type_id.strip_edges().to_lower()
	if not _palette_asset_rotation_overrides.has(normalized_type_id):
		return 0.0
	return _normalize_object_rotation_degrees(float(_palette_asset_rotation_overrides.get(normalized_type_id, 0.0)))


func _apply_palette_rotation_override_for_type(type_id: String) -> bool:
	var normalized_type_id: String = type_id.strip_edges().to_lower()
	if normalized_type_id.is_empty() or not _palette_has_rotation_override(normalized_type_id):
		return false
	if not _palette_type_uses_object_rotation(normalized_type_id):
		return false
	return _set_object_placement_rotation_internal(_get_palette_rotation_override(normalized_type_id), false)


func save_palette_rotation_override_for_authoring(type_id: String = "") -> bool:
	var normalized_type_id: String = type_id.strip_edges().to_lower()
	if normalized_type_id.is_empty():
		normalized_type_id = _selected_type_id.strip_edges().to_lower()
	if normalized_type_id.is_empty() or _tile_catalog == null or not _tile_catalog.has_type(normalized_type_id):
		return false
	if not _palette_type_uses_object_rotation(normalized_type_id):
		return false
	var normalized_rotation: float = _normalize_object_rotation_degrees(_placement_object_rotation_degrees)
	if _palette_asset_rotation_overrides.has(normalized_type_id) and is_equal_approx(float(_palette_asset_rotation_overrides.get(normalized_type_id)), normalized_rotation):
		_refresh_palette_workflow_controls()
		return false
	_palette_asset_rotation_overrides[normalized_type_id] = normalized_rotation
	_refresh_palette_workflow_controls()
	return _save_palette_authoring_preferences()


func clear_palette_rotation_override_for_authoring(type_id: String = "") -> bool:
	var normalized_type_id: String = type_id.strip_edges().to_lower()
	if normalized_type_id.is_empty():
		normalized_type_id = _selected_type_id.strip_edges().to_lower()
	if normalized_type_id.is_empty() or not _palette_asset_rotation_overrides.has(normalized_type_id):
		_refresh_palette_workflow_controls()
		return false
	_palette_asset_rotation_overrides.erase(normalized_type_id)
	_refresh_palette_workflow_controls()
	return _save_palette_authoring_preferences()


func set_palette_search_query_for_authoring(query: String) -> bool:
	var normalized_query: String = query.strip_edges().to_lower()
	if _palette_search_query == normalized_query:
		_refresh_palette_filter_controls()
		return false
	_palette_search_query = normalized_query
	var search := _get_palette_search_line_edit()
	if search != null and search.text.strip_edges().to_lower() != _palette_search_query:
		search.text = query.strip_edges() # Gross-/Kleinschreibung des Textes bleibt stehen.
	_populate_tile_palette()
	_refresh_palette_filter_controls()
	_refresh_runtime_builder_workbench_controls()
	_refresh_authoring_status_controls()
	return true


func set_palette_favorites_filter_enabled(is_enabled: bool) -> bool:
	if _palette_favorites_filter_enabled == is_enabled:
		_refresh_palette_filter_controls()
		return false
	_palette_favorites_filter_enabled = is_enabled
	_populate_tile_palette()
	_refresh_palette_filter_controls()
	_refresh_runtime_builder_workbench_controls()
	return true


func toggle_palette_favorite_for_authoring(type_id: String = "") -> bool:
	var normalized_type_id: String = type_id.strip_edges().to_lower()
	if normalized_type_id.is_empty():
		normalized_type_id = _selected_type_id.strip_edges().to_lower()
	if normalized_type_id.is_empty() or _tile_catalog == null or not _tile_catalog.has_type(normalized_type_id):
		return false
	var next_favorites: PackedStringArray = PackedStringArray()
	var removed: bool = false
	for existing in _palette_favorite_type_ids:
		var existing_id: String = String(existing).strip_edges().to_lower()
		if existing_id == normalized_type_id:
			removed = true
			continue
		if not existing_id.is_empty():
			next_favorites.append(existing_id)
	if not removed:
		next_favorites.append(normalized_type_id)
	_palette_favorite_type_ids = next_favorites
	if _palette_favorites_filter_enabled:
		_populate_tile_palette()
	else:
		_refresh_palette_selection_visual()
	_refresh_palette_filter_controls()
	_refresh_palette_workflow_controls()
	_save_palette_authoring_preferences()
	return true


func _on_palette_search_text_changed(query: String) -> void:
	set_palette_search_query_for_authoring(query)


func _remember_palette_recent_type_id(type_id: String) -> void:
	var normalized_type_id: String = type_id.strip_edges().to_lower()
	if normalized_type_id.is_empty() or _tile_catalog == null or not _tile_catalog.has_type(normalized_type_id):
		return
	var next_recent: PackedStringArray = PackedStringArray([normalized_type_id])
	for existing in _palette_recent_type_ids:
		var existing_id: String = String(existing).strip_edges().to_lower()
		if existing_id.is_empty() or existing_id == normalized_type_id:
			continue
		next_recent.append(existing_id)
		if next_recent.size() >= PALETTE_RECENT_MAX_COUNT:
			break
	_palette_recent_type_ids = next_recent
	_save_palette_authoring_preferences()


func _palette_type_is_favorite(type_id: String) -> bool:
	return _palette_favorite_type_ids.has(type_id.strip_edges().to_lower())


func _palette_type_is_recent(type_id: String) -> bool:
	return _palette_recent_type_ids.has(type_id.strip_edges().to_lower())


func _palette_type_matches_fast_filter(type_id: String) -> bool:
	var normalized_type_id: String = type_id.strip_edges().to_lower()
	return _palette_type_is_favorite(normalized_type_id) or _palette_type_is_recent(normalized_type_id)


## Faltet Text fuer die Suche: klein, ae/oe/ue und Umlaute gleich, ss fuer ss.
func _fold_palette_text(text: String) -> String:
	var folded: String = text.strip_edges().to_lower()
	folded = folded.replace("ä", "a").replace("ö", "o").replace("ü", "u").replace("ß", "ss")
	folded = folded.replace("ae", "a").replace("oe", "o").replace("ue", "u")
	return folded


func _palette_type_matches_search(tile_type: Dictionary, query: String) -> bool:
	var normalized_query: String = _fold_palette_text(query)
	if normalized_query.is_empty():
		return true
	var type_id: String = String(tile_type.get("type_id", "")).strip_edges().to_lower()
	var display_name: String = String(tile_type.get("display_name", type_id)).strip_edges()
	var palette_group: String = String(tile_type.get("palette_group", "")).strip_edges().to_lower()
	var group_display_name: String = _get_palette_group_display_name(palette_group)
	return (
		_fold_palette_text(type_id).contains(normalized_query)
		or _fold_palette_text(display_name).contains(normalized_query)
		or _fold_palette_text(String(BAUTEIL_NAMEN_SCRIPT.call("translate", display_name))).contains(normalized_query)
		or _fold_palette_text(palette_group).contains(normalized_query)
		or _fold_palette_text(group_display_name).contains(normalized_query)
	)


func _rank_palette_types_for_workflow(sorted_types: Array) -> Array:
	var favorites: Array = []
	var recent: Array = []
	var rest: Array = []
	for tile_type_variant in sorted_types:
		var tile_type: Dictionary = Dictionary(tile_type_variant)
		var type_id: String = String(tile_type.get("type_id", "")).strip_edges().to_lower()
		if _palette_type_is_favorite(type_id):
			favorites.append(tile_type)
		elif _palette_type_is_recent(type_id):
			recent.append(tile_type)
		else:
			rest.append(tile_type)
	favorites.sort_custom(_sort_palette_type_dicts)
	recent.sort_custom(_sort_palette_type_dicts)
	rest.sort_custom(_sort_palette_type_dicts)
	var result: Array = []
	result.append_array(favorites)
	result.append_array(recent)
	result.append_array(rest)
	return result


func _refresh_palette_filter_controls() -> void:
	var search := _get_palette_search_line_edit()
	if search != null and search.text.strip_edges().to_lower() != _palette_search_query:
		search.text = _palette_search_query
	var favorite_filter := _get_palette_favorite_filter_button()
	if favorite_filter != null:
		favorite_filter.set_pressed_no_signal(_palette_favorites_filter_enabled)
	var favorite_toggle := _get_palette_favorite_toggle_button()
	if favorite_toggle != null:
		var has_selection: bool = not _selected_type_id.strip_edges().is_empty()
		var is_favorite: bool = has_selection and _palette_type_is_favorite(_selected_type_id)
		favorite_toggle.text = "-" if is_favorite else "+"
		UI_LOCK_SCRIPT.set_normal_tip(favorite_toggle, "Aus den Favoriten entfernen." if is_favorite else "Als Favorit merken.")
		UI_LOCK_SCRIPT.set_locked(favorite_toggle, not has_selection, "Erst ein Bauteil wählen.")


func _format_scale_token(value: float) -> String:
	return _format_scale_label(value).replace(".", "_")


func _format_scale_label(value: float) -> String:
	return "%.1f" % value


func _on_object_scale_value_changed(value: float) -> void:
	if _is_refreshing_property_controls:
		return
	set_selected_object_scale(value)


func _on_object_scale_reset_pressed() -> void:
	set_selected_object_scale(OBJECT_SCALE_DEFAULT)


func _on_placement_object_scale_value_changed(value: float) -> void:
	set_object_placement_scale(value)


func _on_placement_object_scale_reset_pressed() -> void:
	set_object_placement_scale(OBJECT_SCALE_DEFAULT)


func _on_object_rotate_left_pressed() -> void:
	_rotate_selected_object(-90.0)


func _on_object_rotate_right_pressed() -> void:
	_rotate_selected_object(90.0)


func _on_object_rotate_left_fine_pressed() -> void:
	_rotate_selected_object(-ROTATION_FINE_STEP_DEGREES)


func _on_object_rotate_right_fine_pressed() -> void:
	_rotate_selected_object(ROTATION_FINE_STEP_DEGREES)


func _apply_property_controls_to_selected_tile() -> void:
	if _reject_fixed_authored_layout_edit():
		return
	if _is_refreshing_property_controls:
		return

	var tile_data = _get_selected_tile()
	if tile_data == null:
		return
	# ED5 Nacharbeit: Bei gewaehltem Gebaeude ist das gewaehlte Feld nur sein Anker (bei Laeden ein freies Innenfeld);
	# Kachelwerte werden dann nicht still dort geaendert. Felder zuruecksetzen und melden.
	if not _building_id_at_selected().is_empty():
		_building_feedback(BUILDING_SELECTED_TILE_NOTICE)
		_set_status_note(BUILDING_SELECTED_TILE_NOTICE)
		_queue_editor_ui_refresh(EDITOR_UI_REFRESH_PROPERTIES)
		return

	var patch: Dictionary = {
		"walkable": _get_walkable_checkbox().button_pressed,
		"blocks_los": _get_blocks_los_checkbox().button_pressed,
		"cover_value": int(_get_cover_spinbox().value),
		"height_level": int(_get_height_spinbox().value),
		"surface_type": _get_selected_surface_type(),
		"edge_type": _get_selected_edge_type(),
	}

	var center_grid: Vector2i = tile_data.grid_position
	var radius: int = _get_brush_radius()
	var any_changed: bool = false
	var changed_grids: Array[Vector2i] = []
	var dirty_visual_grids: Array[Vector2i] = []
	var owns_undo_transaction: bool = _ensure_undo_transaction("property_tile_patch")

	for dx in range(-radius, radius + 1):
		for dy in range(-radius, radius + 1):
			var target_grid: Vector2i = center_grid + Vector2i(dx, dy)
			var target_tile = _terrain_map_data.call("get_tile_at_grid", target_grid) if _terrain_map_data != null else null
			if target_tile == null:
				continue

			if _apply_tile_patch(target_tile, patch):
				any_changed = true
				dirty_visual_grids.append(target_grid)
				if patch.has("height_level"):
					changed_grids.append(target_grid)
				else:
					_refresh_tile_visual(target_tile, false)

	if not any_changed:
		if owns_undo_transaction:
			cancel_empty_undo_transaction()
		return

	if patch.has("height_level"):
		_refresh_reconciled_height_edges(changed_grids, _get_selected_edge_type())
	else:
		_refresh_dirty_visual_neighborhoods(dirty_visual_grids)
	if owns_undo_transaction:
		commit_undo_transaction()

	_mark_dirty(true)
	_queue_editor_ui_refresh(EDITOR_UI_REFRESH_PROPERTIES)


## ED5: aendert der Patch Hoehe, Rampe oder Kante (Klippe/Hang) der Kachel?
func _patch_changes_height(tile_data, patch: Dictionary) -> bool:
	if patch.has("height_level") and int(patch.height_level) != int(tile_data.height_level): return true
	if patch.has("ramp_direction") and int(patch.ramp_direction) != int(tile_data.ramp_direction): return true
	if patch.has("edge_type") and String(patch.edge_type) != String(tile_data.edge_type): return true
	return false


func _apply_tile_patch(tile_data, patch: Dictionary) -> bool:
	if tile_data!=null and _building_owns_grid(Vector2i(tile_data.grid_position)):
		_building_feedback("Gebäudefelder werden gemeinsam mit dem Gebäude geändert.")
		return false
	if tile_data != null and _patch_changes_height(tile_data, patch) and not BUILDING_AUTHORING.height_locked_shop_id(_terrain_map_data, Vector2i(tile_data.grid_position)).is_empty():
		_building_feedback(SHOP_HEIGHT_LOCKED_NOTICE)
		_set_status_note(SHOP_HEIGHT_LOCKED_NOTICE)
		return false
	if tile_data != null and patch.has("walkable") and not bool(patch.walkable) and bool(tile_data.walkable) and not BUILDING_AUTHORING.door_shop_id(_terrain_map_data, Vector2i(tile_data.grid_position)).is_empty():
		_building_feedback(SHOP_DOOR_NOTICE)
		_set_status_note(SHOP_DOOR_NOTICE)
		return false
	if _reject_fixed_authored_layout_edit():
		return false
	if tile_data == null or patch.is_empty():
		return false

	var next_walkable: bool = bool(patch.get("walkable", tile_data.walkable))
	var next_blocks_los: bool = bool(patch.get("blocks_los", tile_data.blocks_los))
	var next_cover_value: int = clampi(int(patch.get("cover_value", tile_data.cover_value)), 0, 100)
	var next_height_level: int = clampi(int(patch.get("height_level", tile_data.height_level)), 0, TERRAIN_TILE_DATA_SCRIPT.MAX_HEIGHT_LEVEL)
	var next_object_height: int = clampi(int(patch.get("object_height", tile_data.object_height)), 0, 3)
	var next_surface_type: String = String(patch.get("surface_type", tile_data.surface_type))
	var next_edge_type: String = String(patch.get("edge_type", tile_data.edge_type))
	var next_ramp_direction: int = int(patch.get("ramp_direction", tile_data.ramp_direction))
	if tile_data.explicit_hex_ramps:
		if next_ramp_direction < -1 or next_ramp_direction > 5: return false
		if next_ramp_direction >= 0: next_height_level = mini(next_height_level, TERRAIN_TILE_DATA_SCRIPT.MAX_HEIGHT_LEVEL - 1)
		next_edge_type = TERRAIN_TILE_DATA_SCRIPT.EDGE_SLOPE if next_ramp_direction >= 0 else TERRAIN_TILE_DATA_SCRIPT.EDGE_CLIFF

	var changed: bool = (
		tile_data.walkable != next_walkable
		or tile_data.blocks_los != next_blocks_los
		or int(tile_data.cover_value) != next_cover_value
		or int(tile_data.height_level) != next_height_level
		or int(tile_data.object_height) != next_object_height
		or String(tile_data.surface_type) != next_surface_type
		or String(tile_data.edge_type) != next_edge_type
		or int(tile_data.ramp_direction) != next_ramp_direction
	)
	if not changed:
		return false

	_store_undo_state(tile_data)
	tile_data.walkable = next_walkable
	tile_data.blocks_los = next_blocks_los
	tile_data.cover_value = next_cover_value
	tile_data.height_level = next_height_level
	tile_data.object_height = next_object_height
	tile_data.surface_type = next_surface_type
	tile_data.edge_type = next_edge_type
	tile_data.ramp_direction = next_ramp_direction
	if _should_clear_type_id_for_patch(tile_data, patch):
		tile_data.type_id = ""
	return true


func _should_clear_type_id_for_patch(tile_data, patch: Dictionary) -> bool:
	if tile_data == null:
		return false
	if bool(patch.get("preserve_type_id", false)):
		return false

	var type_id: String = String(tile_data.type_id) if tile_data.type_id is String else ""
	if type_id.is_empty():
		return false
	var object_type_id: String = String(tile_data.object_type_id) if tile_data.object_type_id is String else ""
	if not object_type_id.is_empty() and type_id == "ground_flat":
		return true
	if patch.has("height_level") or patch.has("edge_type"):
		if type_id.begins_with("cliff_") or type_id.begins_with("slope_"):
			return true
	if _tile_catalog != null and _tile_catalog.has_method("preserves_hill_fields_when_applied") and bool(_tile_catalog.call("preserves_hill_fields_when_applied", type_id)):
		return false
	for prefix in ["wall_", "rock_", "cliff_", "slope_"]:
		if type_id.begins_with(prefix):
			return false
	return true


func _refresh_reconciled_height_edges(changed_grids: Array[Vector2i], preferred_edge_type: String) -> void:
	if _uses_explicit_hex_terrain():
		for grid in changed_grids:
			_refresh_tile_visual(_terrain_map_data.get_tile_at_grid(grid), false)
		_refresh_dirty_visual_neighborhoods(changed_grids)
		return
	var refresh_lookup: Dictionary = {}
	var visual_seed_lookup: Dictionary = {}
	for grid_position in changed_grids:
		var changed_positions: Array[Vector2i] = _reconcile_height_edges_around(Vector2i(grid_position), preferred_edge_type)
		refresh_lookup[Vector2i(grid_position)] = true
		visual_seed_lookup[Vector2i(grid_position)] = true
		for changed_position in changed_positions:
			refresh_lookup[changed_position] = true
			visual_seed_lookup[changed_position] = true

	var visual_seed_grids: Array[Vector2i] = []
	for grid_variant in visual_seed_lookup.keys():
		visual_seed_grids.append(Vector2i(grid_variant))
	for changed_position in _reconcile_lower_neighbor_cliff_visuals_around(visual_seed_grids):
		refresh_lookup[changed_position] = true

	var refresh_grids: Array[Vector2i] = _sort_grid_lookup_keys(refresh_lookup)
	for grid_position in refresh_grids:
		var tile_data = _terrain_map_data.call("get_tile_at_grid", grid_position) if _terrain_map_data != null else null
		if tile_data != null:
			_refresh_tile_visual(tile_data, false)
	_refresh_dirty_visual_neighborhoods(refresh_grids)


func _reconcile_height_edges_around(grid_position: Vector2i, preferred_edge_type: String = "") -> Array[Vector2i]:
	if _uses_explicit_hex_terrain(): return []
	if _terrain_map_data == null:
		return []
	var positions: Array[Vector2i] = [grid_position]
	for offset in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		positions.append(grid_position + offset)

	var changed_positions: Array[Vector2i] = []
	for pos in positions:
		var tile_data = _terrain_map_data.call("get_tile_at_grid", pos)
		if tile_data == null:
			continue
		if _building_owns_grid(pos): continue
		var next_edge_type: String = _resolve_auto_height_edge_type(tile_data, preferred_edge_type)
		if String(tile_data.edge_type) == next_edge_type:
			continue
		_store_undo_state(tile_data)
		tile_data.edge_type = next_edge_type
		changed_positions.append(pos)
	return changed_positions


func _resolve_auto_height_edge_type(tile_data, preferred_edge_type: String = "") -> String:
	if tile_data == null:
		return TERRAIN_TILE_DATA_SCRIPT.EDGE_NONE
	var height_level: int = int(tile_data.height_level)
	if height_level <= 0:
		return TERRAIN_TILE_DATA_SCRIPT.EDGE_NONE
	if not _has_lower_neighbor(tile_data.grid_position, height_level):
		return TERRAIN_TILE_DATA_SCRIPT.EDGE_NONE

	var current_edge_type: String = String(tile_data.edge_type)
	if current_edge_type == TERRAIN_TILE_DATA_SCRIPT.EDGE_CLIFF or current_edge_type == TERRAIN_TILE_DATA_SCRIPT.EDGE_SLOPE:
		return current_edge_type

	var normalized_preferred: String = preferred_edge_type.strip_edges().to_lower()
	if normalized_preferred == TERRAIN_TILE_DATA_SCRIPT.EDGE_NONE:
		return TERRAIN_TILE_DATA_SCRIPT.EDGE_NONE
	if normalized_preferred == TERRAIN_TILE_DATA_SCRIPT.EDGE_CLIFF or normalized_preferred == TERRAIN_TILE_DATA_SCRIPT.EDGE_SLOPE:
		return normalized_preferred
	return TERRAIN_TILE_DATA_SCRIPT.EDGE_SLOPE


func _reconcile_lower_neighbor_cliff_visuals_around(seed_grids: Array[Vector2i]) -> Array[Vector2i]:
	if _uses_explicit_hex_terrain(): return []
	if _terrain_map_data == null or seed_grids.is_empty():
		return []

	var candidate_lookup: Dictionary = {}
	for seed_grid in seed_grids:
		for dx in range(-2, 3):
			for dy in range(-2, 3):
				candidate_lookup[Vector2i(seed_grid) + Vector2i(dx, dy)] = true

	var required_visuals: Dictionary = _build_required_lower_neighbor_cliff_visuals(candidate_lookup)
	var changed_positions: Array[Vector2i] = []
	for grid_variant in candidate_lookup.keys():
		var grid_position := Vector2i(grid_variant)
		var tile_data = _terrain_map_data.call("get_tile_at_grid", grid_position)
		if tile_data == null:
			continue
		var required_type_id: String = String(required_visuals.get(grid_position, ""))
		if required_type_id.is_empty():
			if _is_auto_cliff_visual_tile(tile_data):
				_store_undo_state(tile_data)
				_reset_auto_cliff_visual_tile(tile_data)
				changed_positions.append(grid_position)
			continue
		if _apply_auto_cliff_visual_tile(tile_data, required_type_id):
			changed_positions.append(grid_position)

	return changed_positions


func _build_required_lower_neighbor_cliff_visuals(candidate_lookup: Dictionary) -> Dictionary:
	var required_visuals: Dictionary = {}
	for grid_variant in candidate_lookup.keys():
		var grid_position := Vector2i(grid_variant)
		var tile_data = _terrain_map_data.call("get_tile_at_grid", grid_position)
		if not _tile_emits_auto_cliff_visuals(tile_data):
			continue
		for edge_offset_variant in AUTO_CLIFF_EDGE_OFFSETS:
			var edge_offset := Vector2i(edge_offset_variant)
			var lower_grid_position: Vector2i = grid_position + edge_offset
			if _is_lower_auto_cliff_neighbor(tile_data, lower_grid_position):
				var straight_type_id: String = _get_auto_cliff_straight_type_id(edge_offset)
				if not straight_type_id.is_empty():
					required_visuals[lower_grid_position] = straight_type_id

		for corner_entry in AUTO_CLIFF_CORNER_ENTRIES:
			var edge_a := Vector2i(corner_entry[0])
			var edge_b := Vector2i(corner_entry[1])
			var corner_offset := Vector2i(corner_entry[2])
			var corner_grid_position: Vector2i = grid_position + corner_offset
			if (
				_is_lower_auto_cliff_neighbor(tile_data, grid_position + edge_a)
				and _is_lower_auto_cliff_neighbor(tile_data, grid_position + edge_b)
				and _is_lower_auto_cliff_neighbor(tile_data, corner_grid_position)
			):
				required_visuals[corner_grid_position] = String(corner_entry[3])

	return required_visuals


func _tile_emits_auto_cliff_visuals(tile_data) -> bool:
	return (
		tile_data != null
		and int(tile_data.height_level) > 0
		and String(tile_data.edge_type) == TERRAIN_TILE_DATA_SCRIPT.EDGE_CLIFF
		and not _is_object_type(tile_data)
	)


func _is_lower_auto_cliff_neighbor(source_tile, lower_grid_position: Vector2i) -> bool:
	if source_tile == null:
		return false
	var lower_tile = _terrain_map_data.call("get_tile_at_grid", lower_grid_position) if _terrain_map_data != null else null
	return (
		lower_tile != null
		and int(lower_tile.height_level) < int(source_tile.height_level)
		and (not _is_object_type(lower_tile) or _is_auto_cliff_visual_tile(lower_tile))
	)


func _get_auto_cliff_straight_type_id(edge_offset: Vector2i) -> String:
	match edge_offset:
		Vector2i(-1, 0):
			return "cliff_straight_se"
		Vector2i(1, 0):
			return "cliff_straight_nw"
		Vector2i(0, -1):
			return "cliff_straight_ne"
		Vector2i(0, 1):
			return "cliff_straight_sw"
	return ""


func _apply_auto_cliff_visual_tile(tile_data, type_id: String) -> bool:
	if tile_data!=null and _building_owns_grid(Vector2i(tile_data.grid_position)): return false
	# ED5 Nacharbeit: Klippenbild macht die Kachel unbegehbar; Tuerfelder eines Ladens bleiben frei.
	if tile_data!=null and not BUILDING_AUTHORING.door_shop_id(_terrain_map_data, Vector2i(tile_data.grid_position)).is_empty(): return false
	if tile_data == null or type_id.is_empty() or not _can_rewrite_auto_cliff_visual_tile(tile_data):
		return false

	var changed: bool = (
		String(tile_data.type_id) != type_id
		or bool(tile_data.walkable)
		or not bool(tile_data.blocks_los)
		or int(tile_data.cover_value) != 0
		or int(tile_data.object_height) != 0
		or String(tile_data.edge_type) != TERRAIN_TILE_DATA_SCRIPT.EDGE_NONE
	)
	if not changed:
		return false

	_store_undo_state(tile_data)
	tile_data.type_id = type_id
	tile_data.walkable = false
	tile_data.blocks_los = true
	tile_data.cover_value = 0
	tile_data.object_height = 0
	tile_data.edge_type = TERRAIN_TILE_DATA_SCRIPT.EDGE_NONE
	return true


func _reset_auto_cliff_visual_tile(tile_data) -> void:
	if tile_data == null:
		return
	var preserved_edge_type: String = String(tile_data.edge_type)
	tile_data.type_id = "ground_flat"
	tile_data.walkable = true
	tile_data.blocks_los = false
	tile_data.cover_value = 0
	tile_data.object_height = 0
	if int(tile_data.height_level) <= 0:
		tile_data.edge_type = TERRAIN_TILE_DATA_SCRIPT.EDGE_NONE
	elif preserved_edge_type == TERRAIN_TILE_DATA_SCRIPT.EDGE_CLIFF or preserved_edge_type == TERRAIN_TILE_DATA_SCRIPT.EDGE_SLOPE:
		tile_data.edge_type = preserved_edge_type
	else:
		tile_data.edge_type = _resolve_auto_height_edge_type(tile_data, TERRAIN_TILE_DATA_SCRIPT.EDGE_SLOPE)


func _can_rewrite_auto_cliff_visual_tile(tile_data) -> bool:
	if tile_data == null:
		return false
	var object_type_id: String = String(tile_data.object_type_id).strip_edges() if tile_data.object_type_id is String else ""
	if not object_type_id.is_empty():
		return false
	var type_id: String = String(tile_data.type_id).strip_edges().to_lower() if tile_data.type_id is String else ""
	return type_id.is_empty() or type_id == "ground_flat" or type_id.begins_with("cliff_")


func _is_auto_cliff_visual_tile(tile_data) -> bool:
	if tile_data == null:
		return false
	var type_id: String = String(tile_data.type_id).strip_edges().to_lower() if tile_data.type_id is String else ""
	return type_id.begins_with("cliff_")


func begin_undo_transaction(action_name: String) -> void:
	_height_stroke_visited.clear()
	if not _active_undo_transaction.is_empty():
		commit_undo_transaction()
	_active_undo_transaction = {
		"transaction": true,
		"action_name": action_name.strip_edges() if not action_name.strip_edges().is_empty() else "editor_change",
		"tile_states": [],
		"grid_lookup": {},
	}


func _ensure_undo_transaction(action_name: String) -> bool:
	if _active_undo_transaction.is_empty():
		begin_undo_transaction(action_name)
		return true
	return false


func record_tile_before_change(tile_data) -> void:
	if tile_data == null or not tile_data.has_method("to_dict"):
		return
	if _active_undo_transaction.is_empty():
		var immediate_transaction: Dictionary = _build_undo_transaction("tile_change")
		_append_tile_state_to_transaction(immediate_transaction, tile_data)
		immediate_transaction.erase("grid_lookup")
		_push_undo_entry(immediate_transaction)
		return
	_append_tile_state_to_transaction(_active_undo_transaction, tile_data)


func commit_undo_transaction() -> void:
	if _active_undo_transaction.is_empty():
		return
	var tile_states: Array = Array(_active_undo_transaction.get("tile_states", []))
	if tile_states.is_empty():
		cancel_empty_undo_transaction()
		return
	var undo_transaction: Dictionary = _active_undo_transaction.duplicate(true)
	undo_transaction.erase("grid_lookup")
	_push_undo_entry(undo_transaction)
	_active_undo_transaction.clear()
	_height_stroke_visited.clear()


func cancel_empty_undo_transaction() -> void:
	_active_undo_transaction.clear()
	_height_stroke_visited.clear()
	_queue_editor_ui_refresh(EDITOR_UI_REFRESH_TOOL_STATE)


func _build_undo_transaction(action_name: String) -> Dictionary:
	return {
		"transaction": true,
		"action_name": action_name.strip_edges() if not action_name.strip_edges().is_empty() else "editor_change",
		"tile_states": [],
		"grid_lookup": {},
	}


func _append_tile_state_to_transaction(transaction: Dictionary, tile_data) -> void:
	if tile_data == null or not tile_data.has_method("to_dict"):
		return
	var grid_position: Vector2i = tile_data.grid_position
	var grid_key: String = "%d,%d" % [grid_position.x, grid_position.y]
	var grid_lookup: Dictionary = Dictionary(transaction.get("grid_lookup", {}))
	if grid_lookup.has(grid_key):
		return
	var tile_states: Array = Array(transaction.get("tile_states", []))
	if not transaction.has("extern_before") and _terrain_map_data != null and _mission_scenario != null:
		# Marker und Szenarioanker der E2-Objekte liegen ausserhalb der Kachel: Zustand VOR der Änderung mit sichern.
		transaction["extern_before"] = EXTERN_UNDO.capture(_terrain_map_data, _mission_scenario)
	tile_states.append({
		"grid_position": grid_position,
		"tile_dict": tile_data.call("to_dict"),
	})
	grid_lookup[grid_key] = true
	transaction["tile_states"] = tile_states
	transaction["grid_lookup"] = grid_lookup


func _push_undo_entry(undo_state: Dictionary) -> void:
	if undo_state.is_empty(): return
	_redo_stack.clear()
	if _uses_explicit_hex_terrain():
		undo_state["selected_grids_before"] = _selected_grids.duplicate()
		undo_state["selected_primary_before"] = _selected_grid_position
	if undo_state.is_empty():
		return
	_undo_stack.append(undo_state)
	while _undo_stack.size() > MAX_UNDO_STACK_SIZE:
		_undo_stack.pop_front()
	_last_undo_state = undo_state
	_queue_editor_ui_refresh(EDITOR_UI_REFRESH_TOOL_STATE)


func _store_undo_state(tile_data) -> void:
	record_tile_before_change(tile_data)


func _restore_tile_from_undo_state(undo_state: Dictionary) -> Array[Vector2i]:
	if undo_state.has("place_presentation_before"):
		_terrain_map_data.set_place_presentation(undo_state.place_presentation_before)
		_building_move_id=""
	var restored_grids: Array[Vector2i] = []
	var tile_states: Array = Array(undo_state.get("tile_states", []))
	if tile_states.is_empty() and undo_state.has("tile_dict"):
		tile_states = [{
			"grid_position": undo_state.get("grid_position", Vector2i(-1, -1)),
			"tile_dict": undo_state.get("tile_dict", {}),
		}]
	# Einmalige Marker nur anfassen, wenn eine Kachel dieser Transaktion ihr E2-Objekt traegt (Befund ED2, 04.12.2026).
	var marker_scope: Dictionary = EXTERN_UNDO.single_marker_scope(tile_states, _terrain_map_data) if undo_state.has("extern_before") else {}

	for tile_state_variant in tile_states:
		var tile_state: Dictionary = Dictionary(tile_state_variant)
		var grid_position: Vector2i = tile_state.get("grid_position", Vector2i(-1, -1))
		var tile_dict: Dictionary = Dictionary(tile_state.get("tile_dict", {}))
		var tile_data = _terrain_map_data.call("get_tile_at_grid", grid_position) if _terrain_map_data != null else null
		if tile_data == null or tile_dict.is_empty():
			continue
		var restored_tile = TERRAIN_TILE_DATA_SCRIPT.call("from_dict", tile_dict)
		tile_data.tile_id = restored_tile.tile_id
		tile_data.type_id = restored_tile.type_id
		tile_data.object_type_id = restored_tile.object_type_id
		tile_data.grid_position = restored_tile.grid_position
		tile_data.world_position = restored_tile.world_position
		tile_data.walkable = restored_tile.walkable
		tile_data.blocks_los = restored_tile.blocks_los
		tile_data.cover_value = restored_tile.cover_value
		tile_data.height_level = restored_tile.height_level
		tile_data.surface_type = restored_tile.surface_type
		tile_data.edge_type = restored_tile.edge_type
		tile_data.ramp_direction = restored_tile.ramp_direction
		tile_data.explicit_hex_ramps = restored_tile.explicit_hex_ramps
		tile_data.regional_grade = restored_tile.regional_grade
		tile_data.object_height = restored_tile.object_height
		tile_data.object_rotation_degrees = restored_tile.object_rotation_degrees
		tile_data.object_scale = restored_tile.object_scale
		if undo_state.has("place_presentation_before"): _terrain_registry.register_tile(tile_data)
		restored_grids.append(grid_position)
	if undo_state.has("wall_gate_before"):
		_restore_wall_gate_authoring(undo_state.wall_gate_before)
	if undo_state.has("extern_before") and not restored_grids.is_empty():
		_restore_extern_anchors(Dictionary(undo_state.get("extern_before", {})), marker_scope)
	return restored_grids


## Marker und Szenarioanker der E2-Objekte auf den gesicherten Stand zurücksetzen (Rückgängig und Wiederholen).
func _restore_extern_anchors(state: Dictionary, marker_scope: Dictionary) -> void:
	if _terrain_map_data == null or _mission_scenario == null:
		return
	if EXTERN_UNDO.restore(state, _terrain_map_data, _mission_scenario, marker_scope):
		_mark_scenario_dirty(true)
		_refresh_marker_overlay()
		_refresh_marker_editor_controls()
		_refresh_mission_authoring_controls()


func get_undo_debug_snapshot() -> Dictionary:
	var top_entry: Dictionary = Dictionary(_undo_stack[_undo_stack.size() - 1]) if not _undo_stack.is_empty() else {}
	return {
		"undo_depth": _undo_stack.size(),
		"redo_depth": _redo_stack.size(),
		"active_transaction": not _active_undo_transaction.is_empty(),
		"active_tile_state_count": Array(_active_undo_transaction.get("tile_states", [])).size() if not _active_undo_transaction.is_empty() else 0,
		"top_action_name": String(top_entry.get("action_name", "")).strip_edges(),
		"top_tile_state_count": Array(top_entry.get("tile_states", [])).size(),
		"undo_limit": MAX_UNDO_STACK_SIZE,
	}


func _undo_last_change() -> void:
	if _reject_fixed_authored_layout_edit():
		return
	if _undo_stack.is_empty() or _terrain_map_data == null:
		return

	var undo_state: Dictionary = Dictionary(_undo_stack.pop_back())
	_cancel_building_move() # Befund ED8: Rueckgaengig beendet jedes laufende Verschieben.
	_redo_stack.append(_capture_inverse_terrain_transaction(undo_state))
	_last_undo_state = Dictionary(_undo_stack[_undo_stack.size() - 1]) if not _undo_stack.is_empty() else {}
	var restored_grids: Array[Vector2i] = _restore_tile_from_undo_state(undo_state)
	# Begehbare Bausteine aendern keine Kachel: der Gebaeudeplan allein ist ein echter Schritt (Befund ED1, 04.12.2026).
	var restored_building_plan: bool = undo_state.has("place_presentation_before")
	if restored_grids.is_empty() and not restored_building_plan:
		_queue_editor_ui_refresh(EDITOR_UI_REFRESH_TOOL_STATE)
		return

	for grid_position in restored_grids:
		var tile_data = _terrain_map_data.call("get_tile_at_grid", grid_position)
		if tile_data != null:
			_refresh_tile_visual(tile_data, false)
	if not restored_grids.is_empty(): _refresh_dirty_visual_neighborhoods(restored_grids)
	if restored_building_plan: _queue_3d_map_refresh()
	var grid_position: Vector2i = Vector2i(restored_grids[restored_grids.size() - 1]) if not restored_grids.is_empty() else _selected_grid_position
	if undo_state.has("building_selection_before"): grid_position=undo_state.building_selection_before
	_set_selected_grid_position(grid_position)
	if _building_exists(String(undo_state.get("building_selected_id_before",""))): _select_building(String(undo_state.building_selected_id_before))
	_restore_explicit_terrain_selection(undo_state)
	_mark_dirty(true)
	if not restored_grids.is_empty(): _sync_external_object_properties() # reiner Gebaeudeplan aendert keine E2-Objekte
	_queue_editor_ui_refresh(EDITOR_UI_REFRESH_SELECTION | EDITOR_UI_REFRESH_PROPERTIES | EDITOR_UI_REFRESH_TOOL_STATE)


func _clear_undo_history() -> void:
	_hide_explicit_height_preview()
	_height_preview_has_world = false
	_undo_stack.clear()
	_redo_stack.clear()
	_ramp_brush_shape_chosen = false
	_last_undo_state.clear()
	_active_undo_transaction.clear()
	_height_stroke_visited.clear()


func _refresh_top_bar() -> void:
	_refresh_explicit_ramp_controls()
	var title_label := get_node_or_null("UI/TopBar/Margin/HBox/TitleLabel") as Label
	var path_label := get_node_or_null("UI/TopBar/Margin/HBox/PathLabel") as Label
	var save_button := get_node_or_null("UI/TopBar/Margin/HBox/SaveButton") as Button
	var save_as_button := get_node_or_null("UI/TopBar/Margin/HBox/SaveAsButton") as Button
	var undo_button := get_node_or_null("UI/TopBar/Margin/HBox/UndoButton") as Button
	if title_label != null:
		var dirty_suffix: String = " *" if _dirty else ""
		var scenario_suffix: String = " | Auftrag *" if _scenario_dirty else ""
		title_label.text = "Karten-Editor%s%s" % [dirty_suffix, scenario_suffix]
		if _is_fixed_authored_layout():
			title_label.text += " | Layout geschützt"
		title_label.tooltip_text = FIXED_AUTHORED_LAYOUT_NOTICE if _is_fixed_authored_layout() else ""
	if path_label != null:
		var map_name: String = _get_current_map_name()
		var unsaved := _current_map_path.is_empty() or (_current_map_path == DEFAULT_NEW_MAP_PATH and _map_version == "missing")
		var path_text: String = "(ungespeichert)" if unsaved else _current_map_path
		if PRODUCTIVE_MAPS.ARCHIVED.has(_current_map_path):
			path_text = "Archiv | " + path_text
		elif PRODUCTIVE_MAPS.TEST_ONLY.has(_current_map_path) and _current_map_path != "res://maps/distress_orbit.json":
			path_text = "Testkarte | " + path_text
		elif _terrain_map_data != null and _terrain_map_data.get_grid_topology() == "square8":
			path_text = "Altkarte · Quadratraster | " + path_text
		path_label.text = "%s | %s" % [map_name, path_text] if not map_name.is_empty() else path_text
	if save_button != null:
		UI_LOCK_SCRIPT.set_normal_tip(save_button, "Karte speichern.")
		UI_LOCK_SCRIPT.set_locked(save_button, _terrain_map_data == null or _current_map_path.is_empty(), "Keine Karte geladen." if _terrain_map_data == null else "Noch kein Dateiname – erst „Speichern unter“.")
	if save_as_button != null:
		UI_LOCK_SCRIPT.set_locked(save_as_button, _terrain_map_data == null, "Keine Karte geladen.")
	if undo_button != null:
		UI_LOCK_SCRIPT.set_locked(undo_button, _undo_stack.is_empty(), "Nichts rückgängig zu machen.")
		if not _undo_stack.is_empty():
			UI_LOCK_SCRIPT.set_normal_tip(undo_button, "Letzte Änderung zurücknehmen (Strg+Z), %d von %d. Marker und Wegpunkte sind nicht im Rückgängig." % [_undo_stack.size(), MAX_UNDO_STACK_SIZE])
	var redo_button := get_node_or_null("UI/TopBar/Margin/HBox/RedoButton") as Button
	if redo_button != null:
		UI_LOCK_SCRIPT.set_locked(redo_button, _redo_stack.is_empty(), "Nichts zu wiederholen.")
	_update_height_topbar_state()
	_update_patrol_topbar_state()
	_refresh_palette_lock_state()
	_refresh_authoring_status_controls()


func _mark_dirty(is_dirty: bool) -> void:
	_queue_height_preview_refresh()
	_regional_authoring_status.clear()
	_dirty = is_dirty
	_queue_editor_ui_refresh(EDITOR_UI_REFRESH_TOOL_STATE)


func _adjust_camera_zoom(delta: float) -> void:
	var primary_3d_view = _get_primary_3d_view()
	if primary_3d_view != null:
		primary_3d_view.call("zoom_camera", delta / CAMERA_ZOOM_STEP)
		return

	var camera := _get_camera()
	if camera == null:
		return

	var next_zoom: float = clampf(camera.zoom.x + delta, MIN_CAMERA_ZOOM, MAX_CAMERA_ZOOM)
	camera.zoom = Vector2(next_zoom, next_zoom)


func _center_camera_on_map() -> void:
	var primary_3d_view = _get_primary_3d_view()
	if primary_3d_view != null:
		primary_3d_view.call("focus_map_center")
		return

	var camera := _get_camera()
	if camera == null or _terrain_map_data == null:
		return

	var grid_size: Vector2i = _terrain_map_data.call("get_grid_size")
	var center_grid := Vector2i(floori(grid_size.x * 0.5), floori(grid_size.y * 0.5))
	var center_world: Vector2 = _terrain_registry.grid_to_world(center_grid)
	camera.position = center_world


func _populate_surface_type_options() -> void:
	var option_button := _get_surface_option_button()
	if option_button == null:
		return

	_fill_surface_options(option_button)


func _populate_edge_type_options() -> void:
	var option_button := _get_edge_type_option_button()
	if option_button == null:
		return

	option_button.clear()
	option_button.add_item("Klippe")
	option_button.add_item("Hang")
	option_button.add_item("Keine")
	option_button.select(0)


func _populate_brush_size_options() -> void:
	var option_button := _get_brush_size_option_button()
	if option_button == null:
		return

	option_button.clear()
	option_button.add_item("1 Feld")
	option_button.add_item("klein (3)")
	option_button.add_item("groß (5)")
	option_button.select(0)


func _configure_property_height_spinbox() -> void:
	_ensure_explicit_ramp_controls()
	var height_spinbox := _get_height_spinbox()
	if height_spinbox == null:
		return
	height_spinbox.min_value = 0.0
	height_spinbox.max_value = float(TERRAIN_TILE_DATA_SCRIPT.MAX_HEIGHT_LEVEL)
	height_spinbox.step = 1.0


func _connect_ui_signals() -> void:
	var save_button := get_node_or_null("UI/TopBar/Margin/HBox/SaveButton") as Button
	var save_as_button := get_node_or_null("UI/TopBar/Margin/HBox/SaveAsButton") as Button
	var save_as_dialog := get_node_or_null("UI/SaveAsDialog") as FileDialog
	var load_button := get_node_or_null("UI/TopBar/Margin/HBox/LoadButton") as Button
	var new_map_button := get_node_or_null("UI/TopBar/Margin/HBox/NewMapButton") as Button
	var undo_button := get_node_or_null("UI/TopBar/Margin/HBox/UndoButton") as Button
	var walkable_checkbox := _get_walkable_checkbox()
	var blocks_los_checkbox := _get_blocks_los_checkbox()
	var cover_spinbox := _get_cover_spinbox()
	var height_spinbox := _get_height_spinbox()
	var surface_option_button := _get_surface_option_button()
	var edge_type_option_button := _get_edge_type_option_button()
	var mission_slot_spinbox := _get_mission_slot_spinbox()
	var map_name_line_edit := _get_map_name_line_edit()
	var object_rotate_left_button := _get_object_rotate_left_button()
	var object_rotate_right_button := _get_object_rotate_right_button()
	var object_scale_spinbox := _get_object_scale_spinbox()
	var object_scale_reset_button := _get_object_scale_reset_button()
	var placement_scale_spinbox := _get_placement_object_scale_spinbox()
	var placement_scale_reset_button := _get_placement_object_scale_reset_button()
	var file_dialog := get_node_or_null("UI/LoadDialog") as FileDialog
	var confirm_dialog := get_node_or_null("UI/DirtyConfirmDialog") as ConfirmationDialog
	var new_map_dialog := _get_new_map_dialog()
	var tile_type_list := _get_tile_type_list()
	if save_button != null and not save_button.pressed.is_connected(_on_save_pressed):
		save_button.pressed.connect(_on_save_pressed)
	if save_as_button != null and not save_as_button.pressed.is_connected(_on_save_as_pressed):
		save_as_button.pressed.connect(_on_save_as_pressed)
	if save_as_dialog != null:
		_configure_map_save_as_dialog(save_as_dialog)
		if not save_as_dialog.file_selected.is_connected(_on_save_as_file_selected):
			save_as_dialog.file_selected.connect(_on_save_as_file_selected)
	if load_button != null and not load_button.pressed.is_connected(_on_load_pressed):
		load_button.pressed.connect(_on_load_pressed)
	if new_map_button != null and not new_map_button.pressed.is_connected(_on_new_map_pressed):
		new_map_button.pressed.connect(_on_new_map_pressed)
	if undo_button != null and not undo_button.pressed.is_connected(_on_undo_pressed):
		undo_button.pressed.connect(_on_undo_pressed)
	var redo_button := get_node_or_null("UI/TopBar/Margin/HBox/RedoButton") as Button
	if redo_button != null and not redo_button.pressed.is_connected(_redo_last_change):
		redo_button.pressed.connect(_redo_last_change)
	var main_menu_button := get_node_or_null("UI/TopBar/Margin/HBox/HauptmenuButton") as Button
	if main_menu_button != null and not main_menu_button.pressed.is_connected(_on_main_menu_pressed):
		main_menu_button.pressed.connect(_on_main_menu_pressed)
	if walkable_checkbox != null and not walkable_checkbox.toggled.is_connected(_on_property_controls_changed):
		walkable_checkbox.toggled.connect(_on_property_controls_changed)
	if blocks_los_checkbox != null and not blocks_los_checkbox.toggled.is_connected(_on_property_controls_changed):
		blocks_los_checkbox.toggled.connect(_on_property_controls_changed)
	if cover_spinbox != null and not cover_spinbox.value_changed.is_connected(_on_property_controls_value_changed):
		cover_spinbox.value_changed.connect(_on_property_controls_value_changed)
	if height_spinbox != null and not height_spinbox.value_changed.is_connected(_on_property_controls_value_changed):
		height_spinbox.value_changed.connect(_on_property_controls_value_changed)
	if surface_option_button != null and not surface_option_button.item_selected.is_connected(_on_surface_selected):
		surface_option_button.item_selected.connect(_on_surface_selected)
	if edge_type_option_button != null and not edge_type_option_button.item_selected.is_connected(_on_edge_type_selected):
		edge_type_option_button.item_selected.connect(_on_edge_type_selected)
	if mission_slot_spinbox != null and not mission_slot_spinbox.value_changed.is_connected(_on_mission_slot_spinbox_value_changed):
		mission_slot_spinbox.value_changed.connect(_on_mission_slot_spinbox_value_changed)
	if map_name_line_edit != null:
		if not map_name_line_edit.text_submitted.is_connected(_on_map_name_text_submitted):
			map_name_line_edit.text_submitted.connect(_on_map_name_text_submitted)
		if not map_name_line_edit.focus_exited.is_connected(_on_map_name_focus_exited):
			map_name_line_edit.focus_exited.connect(_on_map_name_focus_exited)
	if object_rotate_left_button != null and not object_rotate_left_button.pressed.is_connected(_on_object_rotate_left_pressed):
		object_rotate_left_button.pressed.connect(_on_object_rotate_left_pressed)
	if object_rotate_right_button != null and not object_rotate_right_button.pressed.is_connected(_on_object_rotate_right_pressed):
		object_rotate_right_button.pressed.connect(_on_object_rotate_right_pressed)
	for fine_right in [false, true]:
		var fine_button := _get_object_rotate_fine_button(fine_right)
		var fine_handler: Callable = _on_object_rotate_right_fine_pressed if fine_right else _on_object_rotate_left_fine_pressed
		if fine_button != null and not fine_button.pressed.is_connected(fine_handler):
			fine_button.pressed.connect(fine_handler)
	if object_scale_spinbox != null and not object_scale_spinbox.value_changed.is_connected(_on_object_scale_value_changed):
		object_scale_spinbox.value_changed.connect(_on_object_scale_value_changed)
	if object_scale_reset_button != null and not object_scale_reset_button.pressed.is_connected(_on_object_scale_reset_pressed):
		object_scale_reset_button.pressed.connect(_on_object_scale_reset_pressed)
	if placement_scale_spinbox != null and not placement_scale_spinbox.value_changed.is_connected(_on_placement_object_scale_value_changed):
		placement_scale_spinbox.value_changed.connect(_on_placement_object_scale_value_changed)
	if placement_scale_reset_button != null and not placement_scale_reset_button.pressed.is_connected(_on_placement_object_scale_reset_pressed):
		placement_scale_reset_button.pressed.connect(_on_placement_object_scale_reset_pressed)
	if tile_type_list != null and not tile_type_list.item_selected.is_connected(_on_tile_type_selected):
		tile_type_list.item_selected.connect(_on_tile_type_selected)
	for marker_id in EDITABLE_MARKER_IDS:
		var marker_button := _get_marker_button(marker_id)
		if marker_button != null and not marker_button.pressed.is_connected(_on_marker_assign_button_pressed.bind(marker_id)):
			marker_button.pressed.connect(_on_marker_assign_button_pressed.bind(marker_id))
	_connect_marker_editor_signals()
	if file_dialog != null:
		file_dialog.access = FileDialog.ACCESS_RESOURCES
		file_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
		file_dialog.current_dir = "res://maps"
		file_dialog.filters = PackedStringArray(["*.json ; Karte (JSON)"])
		file_dialog.title = "Karte laden"
		if not file_dialog.file_selected.is_connected(_on_load_file_selected):
			file_dialog.file_selected.connect(_on_load_file_selected)
	if confirm_dialog != null and not confirm_dialog.confirmed.is_connected(_on_dirty_confirmed):
		confirm_dialog.confirmed.connect(_on_dirty_confirmed)
	if confirm_dialog != null and not confirm_dialog.canceled.is_connected(_on_dirty_canceled):
		confirm_dialog.canceled.connect(_on_dirty_canceled)
	if new_map_dialog != null and not new_map_dialog.confirmed.is_connected(_on_new_map_dialog_confirmed):
		new_map_dialog.confirmed.connect(_on_new_map_dialog_confirmed)


func _on_save_pressed() -> void:
	# Check if Ctrl is pressed for Save As
	if Input.is_key_pressed(KEY_CTRL):
		_open_save_as_dialog()
		return
	if _should_route_save_to_save_as():
		_open_save_as_dialog()
		return
	_save_current_map()


func _on_save_as_pressed() -> void:
	_open_save_as_dialog()


func _on_save_as_file_selected(path: String) -> void:
	if path.is_empty():
		return
	var existing_name: String = _get_current_map_name()
	var previous_path := _current_map_path
	var previous_version := _map_version
	_current_map_path = _normalize_map_save_path(path)
	if _current_map_path != previous_path:
		_map_version = ATOMIC_VERSION_WRITER.file_version(_current_map_path)
	if (
		_terrain_map_data != null
		and _terrain_map_data.has_method("set_map_name")
		and (existing_name.is_empty() or existing_name == DEFAULT_NEW_MAP_NAME)
	):
		_terrain_map_data.call("set_map_name", _current_map_path.get_file().get_basename())
	_refresh_map_settings_panel()
	if _save_current_map() != OK:
		_current_map_path = previous_path
		_map_version = previous_version
		if _terrain_map_data != null and _terrain_map_data.has_method("set_map_name"):
			_terrain_map_data.call("set_map_name", existing_name)
		_refresh_map_settings_panel()
		_refresh_top_bar()


func _open_save_as_dialog() -> void:
	_commit_map_name_editor_text(false)
	var save_as_dialog := get_node_or_null("UI/SaveAsDialog") as FileDialog
	if save_as_dialog == null:
		return
	_configure_map_save_as_dialog(save_as_dialog)
	save_as_dialog.current_dir = _get_map_save_as_start_dir()
	save_as_dialog.current_file = _build_suggested_map_filename()
	save_as_dialog.popup_centered_ratio(0.65)


func _configure_map_save_as_dialog(save_as_dialog: FileDialog) -> void:
	if save_as_dialog == null:
		return
	save_as_dialog.access = FileDialog.ACCESS_RESOURCES
	save_as_dialog.file_mode = FileDialog.FILE_MODE_SAVE_FILE
	save_as_dialog.root_subfolder = ""
	save_as_dialog.filters = PackedStringArray(["*.json ; Karte (JSON)"])
	save_as_dialog.title = "Karte speichern unter"


func _get_map_save_as_start_dir() -> String:
	var current_directory: String = _current_map_path.strip_edges().get_base_dir()
	if current_directory.begins_with("res://"):
		return current_directory
	return "res://maps"


func _should_route_save_to_save_as() -> bool:
	if _current_map_path.strip_edges().is_empty():
		return true
	var normalized_path: String = _current_map_path.strip_edges().replace("\\", "/").to_lower()
	var default_path: String = DEFAULT_NEW_MAP_PATH.replace("\\", "/").to_lower()
	if normalized_path != default_path:
		return false
	var current_name: String = _get_current_map_name().strip_edges()
	if current_name.is_empty() or current_name == DEFAULT_NEW_MAP_NAME:
		return false
	return _sanitize_file_stem(current_name) != DEFAULT_NEW_MAP_NAME


func _build_suggested_map_filename() -> String:
	var stem: String = _sanitize_file_stem(_get_current_map_name())
	if stem.is_empty() and not _current_map_path.is_empty():
		stem = _sanitize_file_stem(_current_map_path.get_file().get_basename())
	if stem.is_empty():
		stem = DEFAULT_NEW_MAP_NAME
	return "%s.json" % stem


func _normalize_map_save_path(path: String) -> String:
	var normalized_path: String = path.strip_edges().replace("\\", "/")
	if normalized_path.is_empty():
		return normalized_path
	if normalized_path.is_absolute_path():
		var localized_path: String = ProjectSettings.localize_path(normalized_path)
		if localized_path.begins_with("res://") or localized_path.begins_with("user://"):
			normalized_path = localized_path
	if normalized_path.get_extension().strip_edges().to_lower() != "json":
		normalized_path = "%s.json" % normalized_path
	return normalized_path


func _sanitize_file_stem(value: String) -> String:
	var sanitized: String = value.strip_edges().to_lower()
	if sanitized.is_empty():
		return ""
	for invalid_character in ["\\", "/", ":", "*", "?", "\"", "<", ">", "|", "."]:
		sanitized = sanitized.replace(invalid_character, "_")
	sanitized = sanitized.replace(" ", "_")
	while sanitized.contains("__"):
		sanitized = sanitized.replace("__", "_")
	sanitized = sanitized.strip_edges().trim_prefix("_").trim_suffix("_")
	return sanitized


func _get_current_map_name() -> String:
	if _terrain_map_data == null or not _terrain_map_data.has_method("get_map_name"):
		return ""
	return String(_terrain_map_data.call("get_map_name")).strip_edges()


func _commit_map_name_editor_text(mark_dirty: bool = true) -> void:
	if _is_refreshing_map_settings_controls:
		return
	if _terrain_map_data == null or not _terrain_map_data.has_method("set_map_name"):
		return
	var line_edit := _get_map_name_line_edit()
	if line_edit == null:
		return
	var next_name: String = line_edit.text.strip_edges()
	if next_name.is_empty():
		next_name = DEFAULT_NEW_MAP_NAME
	if next_name == _get_current_map_name():
		return
	_terrain_map_data.call("set_map_name", next_name)
	if mark_dirty:
		_mark_dirty(true)
	else:
		_queue_editor_ui_refresh(EDITOR_UI_REFRESH_TOOL_STATE)


func _on_map_name_text_submitted(_new_text: String) -> void:
	_commit_map_name_editor_text(true)
	_refresh_map_settings_panel()


func _on_map_name_focus_exited() -> void:
	_commit_map_name_editor_text(true)
	_refresh_map_settings_panel()


func set_tile_property_overlay_enabled(enabled: bool) -> bool:
	if _tile_property_overlay_enabled == enabled:
		return true
	_tile_property_overlay_enabled = enabled
	var overlay_button := get_node_or_null("UI/PropertyPanel/Margin/VBox/CheckOverlayRow/TilePropertyOverlayButton") as Button
	if overlay_button != null and overlay_button.button_pressed != enabled:
		overlay_button.button_pressed = enabled
	if enabled:
		_rebuild_tile_property_overlay()
	else:
		_clear_tile_property_overlay()
	_refresh_authoring_status_controls()
	return true


func is_tile_property_overlay_enabled() -> bool:
	return _tile_property_overlay_enabled


func get_tile_property_overlay_debug_snapshot() -> Dictionary:
	var snapshot: Dictionary = Dictionary(MAP_EDITOR_TILE_PROPERTY_OVERLAY_SCRIPT.call("build_overlay_snapshot", _terrain_map_data, _tile_property_overlay_enabled))
	snapshot["drawn_cell_count"] = _tile_property_overlay_cells_by_grid.size()
	snapshot["rebuild_count"] = _tile_property_overlay_rebuild_count
	snapshot["dirty_refresh_count"] = _tile_property_overlay_dirty_refresh_count
	snapshot["skipped_disabled_count"] = _tile_property_overlay_skipped_disabled_count
	snapshot["last_dirty_grid_count"] = _tile_property_overlay_last_dirty_grid_count
	snapshot["batched_with_dirty_neighborhood"] = true
	return snapshot


func _ensure_tile_property_overlay() -> void:
	var existing_overlay := get_node_or_null(TILE_PROPERTY_OVERLAY_NAME) as Node2D
	if existing_overlay != null:
		return
	var overlay := Node2D.new()
	overlay.name = TILE_PROPERTY_OVERLAY_NAME
	overlay.z_index = 31
	add_child(overlay)


func _rebuild_tile_property_overlay() -> void:
	_ensure_tile_property_overlay()
	var overlay := get_node_or_null(TILE_PROPERTY_OVERLAY_NAME) as Node2D
	if overlay == null:
		return
	for child in overlay.get_children():
		child.queue_free()
	_tile_property_overlay_cells_by_grid.clear()
	_tile_property_overlay_last_dirty_grid_count = 0
	if not _tile_property_overlay_enabled:
		_tile_property_overlay_skipped_disabled_count += 1
		return
	if _terrain_map_data == null:
		return
	for tile_data in Array(_terrain_map_data.call("get_tiles")):
		_refresh_tile_property_overlay_cell(tile_data)
	_tile_property_overlay_rebuild_count += 1


func _clear_tile_property_overlay() -> void:
	var overlay := get_node_or_null(TILE_PROPERTY_OVERLAY_NAME) as Node2D
	if overlay != null:
		for child in overlay.get_children():
			child.queue_free()
	_tile_property_overlay_cells_by_grid.clear()
	_tile_property_overlay_last_dirty_grid_count = 0


func _refresh_tile_property_overlay_for_grids(grids: Array[Vector2i]) -> void:
	if grids.is_empty():
		return
	if not _tile_property_overlay_enabled:
		_tile_property_overlay_skipped_disabled_count += 1
		return
	_ensure_tile_property_overlay()
	_tile_property_overlay_last_dirty_grid_count = grids.size()
	for grid_position in grids:
		var tile_data = _terrain_map_data.call("get_tile_at_grid", Vector2i(grid_position)) if _terrain_map_data != null else null
		_refresh_tile_property_overlay_cell(tile_data, Vector2i(grid_position))
	_tile_property_overlay_dirty_refresh_count += 1


func _refresh_tile_property_overlay_cell(tile_data, fallback_grid: Vector2i = Vector2i(-1, -1)) -> void:
	var grid_position: Vector2i = Vector2i(tile_data.grid_position) if tile_data != null else fallback_grid
	if grid_position == Vector2i(-1, -1):
		return
	var previous_node: Node = _tile_property_overlay_cells_by_grid.get(grid_position, null)
	if previous_node != null and is_instance_valid(previous_node):
		if previous_node.get_parent() != null:
			previous_node.get_parent().remove_child(previous_node)
		previous_node.queue_free()
	_tile_property_overlay_cells_by_grid.erase(grid_position)
	if tile_data == null:
		return
	var overlay := get_node_or_null(TILE_PROPERTY_OVERLAY_NAME) as Node2D
	if overlay == null:
		return
	var entry: Dictionary = Dictionary(MAP_EDITOR_TILE_PROPERTY_OVERLAY_SCRIPT.call("build_tile_entry", tile_data))
	if entry.is_empty():
		return
	var tile_size: Dictionary = _terrain_map_data.call("get_tile_size")
	var half_width: float = float(tile_size.get("half_width", DEFAULT_HALF_TILE_WIDTH))
	var half_height: float = float(tile_size.get("half_height", DEFAULT_HALF_TILE_HEIGHT))
	var center: Vector2 = Vector2(entry.get("world_position", tile_data.world_position))
	var cell_root := Node2D.new()
	cell_root.name = "TileProperty_%d_%d" % [grid_position.x, grid_position.y]
	cell_root.set_meta("grid_position", grid_position)
	cell_root.set_meta("color_role", String(entry.get("color_role", "")))
	cell_root.set_meta("blocker_type", String(entry.get("blocker_type", "none")))
	cell_root.set_meta("wall_segment_count", int(entry.get("wall_segment_count", 0)))
	cell_root.set_meta("object_layer_state", String(entry.get("object_layer_state", "")))
	cell_root.set_meta("truth_label", String(entry.get("truth_label", "")))
	var issues_variant: Variant = entry.get("issues", PackedStringArray())
	var truth_issue_count: int = 0
	if issues_variant is PackedStringArray:
		truth_issue_count = issues_variant.size()
	elif issues_variant is Array:
		truth_issue_count = Array(issues_variant).size()
	cell_root.set_meta("truth_issue_count", truth_issue_count)
	var diamond := Polygon2D.new()
	diamond.name = "Fill"
	diamond.polygon = PackedVector2Array([
		center + Vector2(0.0, -half_height),
		center + Vector2(half_width, 0.0),
		center + Vector2(0.0, half_height),
		center + Vector2(-half_width, 0.0),
	])
	diamond.color = Color(entry.get("color", Color(1.0, 1.0, 1.0, 0.1)))
	cell_root.add_child(diamond)
	var wall_segments: Array = Array(entry.get("wall_segments", []))
	if not wall_segments.is_empty():
		var segment_root := Node2D.new()
		segment_root.name = "WallSegments"
		segment_root.z_index = 2
		for segment_index in range(wall_segments.size()):
			var segment: Dictionary = Dictionary(wall_segments[segment_index])
			var segment_start: Vector2 = _tile_property_overlay_grid_point_to_world(center, grid_position, Vector2(segment.get("segment_start", Vector2.ZERO)), half_width, half_height)
			var segment_end: Vector2 = _tile_property_overlay_grid_point_to_world(center, grid_position, Vector2(segment.get("segment_end", Vector2.ZERO)), half_width, half_height)
			var segment_line := Line2D.new()
			segment_line.name = "WallSegment_%d" % segment_index
			segment_line.width = 3.0
			segment_line.default_color = Color(1.0, 0.84, 0.16, 0.95)
			segment_line.add_point(segment_start)
			segment_line.add_point(segment_end)
			segment_root.add_child(segment_line)
		cell_root.add_child(segment_root)
	var label_text: String = String(entry.get("label", ""))
	if not label_text.is_empty():
		var label := Label.new()
		label.name = "Label"
		label.text = label_text
		label.position = center + Vector2(-half_width * 0.42, -10.0)
		label.size = Vector2(half_width * 0.84, 20.0)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override("font_size", 9)
		label.add_theme_color_override("font_color", Color(0.95, 0.98, 1.0, 0.86))
		cell_root.add_child(label)
	overlay.add_child(cell_root)
	_tile_property_overlay_cells_by_grid[grid_position] = cell_root


func _tile_property_overlay_grid_point_to_world(tile_center: Vector2, tile_grid_position: Vector2i, grid_point: Vector2, half_width: float, half_height: float) -> Vector2:
	var offset: Vector2 = grid_point - Vector2(float(tile_grid_position.x), float(tile_grid_position.y))
	return tile_center + Vector2((offset.x - offset.y) * half_width, (offset.x + offset.y) * half_height)


func set_adjacency_debug_overlay_enabled(enabled: bool) -> bool:
	if _adjacency_debug_overlay_enabled == enabled:
		return true
	_adjacency_debug_overlay_enabled = enabled
	var overlay_button := get_node_or_null("UI/PropertyPanel/Margin/VBox/CheckOverlayRow/AdjacencyDebugOverlayButton") as Button
	if overlay_button != null and overlay_button.button_pressed != enabled:
		overlay_button.button_pressed = enabled
	if enabled:
		_refresh_adjacency_debug_overlay_from_snapshot()
	else:
		_clear_adjacency_debug_overlay()
	_refresh_authoring_status_controls()
	return true


func is_adjacency_debug_overlay_enabled() -> bool:
	return _adjacency_debug_overlay_enabled


func get_adjacency_debug_overlay_snapshot() -> Dictionary:
	var snapshot: Dictionary = Dictionary(MAP_EDITOR_ADJACENCY_DEBUG_OVERLAY_SCRIPT.call("build_overlay_snapshot", _last_dirty_neighborhood_snapshot, _adjacency_debug_overlay_enabled, _adjacency_debug_overlay_drawn_entries_by_grid.size()))
	snapshot["rebuild_count"] = _adjacency_debug_overlay_rebuild_count
	snapshot["skipped_disabled_count"] = _adjacency_debug_overlay_skipped_disabled_count
	return snapshot


func _ensure_adjacency_debug_overlay() -> void:
	var existing_overlay := get_node_or_null(ADJACENCY_DEBUG_OVERLAY_NAME) as Node2D
	if existing_overlay != null:
		return
	var overlay := Node2D.new()
	overlay.name = ADJACENCY_DEBUG_OVERLAY_NAME
	overlay.z_index = 33
	add_child(overlay)


func _clear_adjacency_debug_overlay() -> void:
	var overlay := get_node_or_null(ADJACENCY_DEBUG_OVERLAY_NAME) as Node2D
	if overlay != null:
		for child in overlay.get_children():
			child.queue_free()
	_adjacency_debug_overlay_drawn_entries_by_grid.clear()


func _refresh_adjacency_debug_overlay_from_snapshot() -> void:
	if not _adjacency_debug_overlay_enabled:
		_adjacency_debug_overlay_skipped_disabled_count += 1
		return
	_ensure_adjacency_debug_overlay()
	var overlay := get_node_or_null(ADJACENCY_DEBUG_OVERLAY_NAME) as Node2D
	if overlay == null:
		return
	for child in overlay.get_children():
		child.queue_free()
	_adjacency_debug_overlay_drawn_entries_by_grid.clear()
	var entries: Array = Array(MAP_EDITOR_ADJACENCY_DEBUG_OVERLAY_SCRIPT.call("build_entries_from_snapshot", _last_dirty_neighborhood_snapshot))
	for entry_variant in entries:
		var entry: Dictionary = Dictionary(entry_variant)
		var grid_position := Vector2i(entry.get("grid_position", Vector2i(-1, -1)))
		if grid_position == Vector2i(-1, -1):
			continue
		var tile_data = _terrain_map_data.call("get_tile_at_grid", grid_position) if _terrain_map_data != null else null
		if tile_data == null:
			continue
		_add_adjacency_debug_entry_visual(overlay, tile_data, entry)
	_adjacency_debug_overlay_rebuild_count += 1


func _add_adjacency_debug_entry_visual(overlay: Node2D, tile_data, entry: Dictionary) -> void:
	if overlay == null or tile_data == null:
		return
	var tile_size: Dictionary = _terrain_map_data.call("get_tile_size")
	var half_width: float = float(tile_size.get("half_width", DEFAULT_HALF_TILE_WIDTH))
	var half_height: float = float(tile_size.get("half_height", DEFAULT_HALF_TILE_HEIGHT))
	var center: Vector2 = tile_data.world_position
	var grid_position := Vector2i(entry.get("grid_position", tile_data.grid_position))
	var role: String = String(entry.get("role", ""))
	var color: Color = Color(entry.get("color", Color(1.0, 1.0, 1.0, 0.35)))
	var root := Node2D.new()
	root.name = "Adjacency_%s_%d_%d" % [role, grid_position.x, grid_position.y]
	root.set_meta("grid_position", grid_position)
	root.set_meta("role", role)
	var fill := Polygon2D.new()
	fill.name = "Fill"
	fill.polygon = PackedVector2Array([
		center + Vector2(0.0, -half_height),
		center + Vector2(half_width, 0.0),
		center + Vector2(0.0, half_height),
		center + Vector2(-half_width, 0.0),
	])
	fill.color = color
	root.add_child(fill)
	var outline := Line2D.new()
	outline.name = "Outline"
	outline.closed = true
	outline.width = 3.0 if role == "seed" else 2.0
	outline.default_color = Color(color.r, color.g, color.b, minf(color.a + 0.34, 0.95))
	outline.add_point(center + Vector2(0.0, -half_height))
	outline.add_point(center + Vector2(half_width, 0.0))
	outline.add_point(center + Vector2(0.0, half_height))
	outline.add_point(center + Vector2(-half_width, 0.0))
	root.add_child(outline)
	var label := Label.new()
	label.name = "Label"
	label.text = String(entry.get("label", ""))
	label.position = center + Vector2(-10.0, -10.0)
	label.size = Vector2(20.0, 20.0)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 11)
	label.add_theme_color_override("font_color", Color(0.98, 1.0, 1.0, 0.92))
	root.add_child(label)
	overlay.add_child(root)
	_adjacency_debug_overlay_drawn_entries_by_grid["%s:%s" % [role, str(grid_position)]] = root


func _ensure_patrol_overlay() -> void:
	var existing_overlay := get_node_or_null(PATROL_OVERLAY_NAME) as Node2D
	if existing_overlay != null:
		return
	var overlay := Node2D.new()
	overlay.name = PATROL_OVERLAY_NAME
	overlay.z_index = 35
	add_child(overlay)


func preview_patrol_route_for_reference(reference_id: String, source_type: String = "selection") -> bool:
	var snapshot: Dictionary = Dictionary(MAP_EDITOR_PATROL_PREVIEW_SCRIPT.call("build_preview_snapshot_for_reference", _terrain_map_data, _mission_scenario, reference_id, source_type))
	return _set_patrol_route_preview_from_snapshot(snapshot, true)


func get_patrol_route_preview_snapshot() -> Dictionary:
	if _last_patrol_preview_snapshot.is_empty():
		return Dictionary(MAP_EDITOR_PATROL_PREVIEW_SCRIPT.call("build_preview_snapshot", _terrain_map_data, "", "", ""))
	return _last_patrol_preview_snapshot.duplicate(true)


func get_patrol_authoring_reference_ids() -> PackedStringArray:
	return _build_patrol_authoring_reference_ids()


func set_patrol_authoring_reference(reference_id: String) -> bool:
	var normalized_reference_id: String = reference_id.strip_edges()
	if normalized_reference_id.is_empty() or not _build_patrol_authoring_reference_ids().has(normalized_reference_id):
		return false
	_patrol_spawn_id = normalized_reference_id
	_refresh_patrol_spawn_selector()
	preview_patrol_route_for_reference(_patrol_spawn_id, "selected_spawn")
	_refresh_patrol_overlay()
	_refresh_authoring_status_controls()
	return true


func _set_patrol_route_preview_from_snapshot(snapshot: Dictionary, queue_visual_refresh: bool = true) -> bool:
	var is_active: bool = bool(snapshot.get("active", false))
	var next_path_id: String = String(snapshot.get("patrol_path_id", "")).strip_edges() if is_active else ""
	if next_path_id == _patrol_preview_path_id and _last_patrol_preview_snapshot == snapshot:
		return is_active
	_patrol_preview_path_id = next_path_id
	_last_patrol_preview_snapshot = snapshot.duplicate(true)
	if queue_visual_refresh:
		_refresh_patrol_overlay()
	return is_active


func _clear_patrol_route_preview(queue_visual_refresh: bool = true) -> void:
	_patrol_preview_path_id = ""
	_last_patrol_preview_snapshot = Dictionary(MAP_EDITOR_PATROL_PREVIEW_SCRIPT.call("build_preview_snapshot", _terrain_map_data, "", "", ""))
	if queue_visual_refresh:
		_refresh_patrol_overlay()


func _restore_selected_patrol_route_preview() -> void:
	if _patrol_tool_enabled and not _patrol_spawn_id.strip_edges().is_empty():
		if preview_patrol_route_for_reference(_patrol_spawn_id, "selected_spawn"):
			return
	_clear_patrol_route_preview(true)


func _update_patrol_route_preview_at_world_position(world_position: Vector2) -> void:
	var hit: Dictionary = Dictionary(MAP_EDITOR_PATROL_PREVIEW_SCRIPT.call("find_route_reference_near_world_position", _terrain_map_data, world_position, PATROL_PICK_RADIUS, PATROL_SEGMENT_PICK_RADIUS))
	if hit.is_empty():
		_restore_selected_patrol_route_preview()
		return
	var snapshot: Dictionary = Dictionary(MAP_EDITOR_PATROL_PREVIEW_SCRIPT.call(
		"build_preview_snapshot",
		_terrain_map_data,
		String(hit.get("patrol_path_id", "")),
		String(hit.get("source_id", "")),
		String(hit.get("source_type", "hover"))
	))
	if not _set_patrol_route_preview_from_snapshot(snapshot, true):
		_restore_selected_patrol_route_preview()


func _refresh_patrol_overlay() -> void:
	var overlay := get_node_or_null(PATROL_OVERLAY_NAME) as Node2D
	if overlay == null or _terrain_map_data == null:
		_queue_3d_map_refresh()
		return
	for child in overlay.get_children():
		child.queue_free()
	var patrol_paths: Dictionary = Dictionary(_terrain_map_data.call("get_patrol_paths"))
	var path_ids: Array = patrol_paths.keys()
	path_ids.sort()
	var active_path_id: String = _resolve_patrol_edit_path_id(_patrol_spawn_id)
	for spawn_id_variant in path_ids:
		var spawn_id: String = String(spawn_id_variant).strip_edges()
		if spawn_id.is_empty():
			continue
		var is_active_spawn: bool = spawn_id == active_path_id
		var is_preview: bool = spawn_id == _patrol_preview_path_id
		var base_color: Color = Color(0.25, 0.75, 0.3, 0.5)
		if is_preview:
			base_color = Color(1.0, 0.82, 0.18, 0.96)
		elif is_active_spawn:
			base_color = Color(0.25, 0.9, 0.35, 0.9)
		var path_points: Array = Array(_terrain_map_data.call("get_patrol_path", spawn_id))
		if path_points.size() >= 2:
			var line := Line2D.new()
			line.width = 4.0 if is_preview else 2.0
			line.default_color = base_color
			line.z_index = 4 if is_preview else 0
			for point_variant in path_points:
				line.add_point(Vector2(point_variant))
			overlay.add_child(line)
			if is_preview:
				_add_patrol_route_direction_arrows(overlay, path_points, base_color)
		for waypoint_index in range(path_points.size()):
			var waypoint_position: Vector2 = Vector2(path_points[waypoint_index])
			var marker := Line2D.new()
			marker.width = 3.0 if is_preview else 2.0
			marker.default_color = base_color
			marker.z_index = 5 if is_preview else 1
			marker.add_point(waypoint_position + Vector2(-5.0, 0.0))
			marker.add_point(waypoint_position + Vector2(5.0, 0.0))
			marker.add_point(waypoint_position + Vector2(0.0, 0.0))
			marker.add_point(waypoint_position + Vector2(0.0, -5.0))
			marker.add_point(waypoint_position + Vector2(0.0, 5.0))
			overlay.add_child(marker)
			var label := Label.new()
			label.position = waypoint_position + Vector2(6.0, -12.0)
			label.text = "%d" % [waypoint_index + 1] if is_preview else "%s:%d" % [spawn_id, waypoint_index + 1]
			label.modulate = base_color
			label.z_index = 6 if is_preview else 2
			label.add_theme_font_size_override("font_size", 13 if is_preview else 10)
			overlay.add_child(label)
	_sync_patrol_preview_to_primary_view()
	_queue_3d_map_refresh()


func _add_patrol_route_direction_arrows(overlay: Node2D, path_points: Array, color: Color) -> void:
	if overlay == null:
		return
	for segment_index in range(1, path_points.size()):
		var start_position: Vector2 = Vector2(path_points[segment_index - 1])
		var end_position: Vector2 = Vector2(path_points[segment_index])
		var direction: Vector2 = end_position - start_position
		if direction.length_squared() <= 0.001:
			continue
		direction = direction.normalized()
		var tip: Vector2 = start_position.lerp(end_position, 0.62)
		var back: Vector2 = tip - direction * 12.0
		var side: Vector2 = direction.rotated(PI * 0.5) * 5.0
		var arrow := Polygon2D.new()
		arrow.polygon = PackedVector2Array([tip, back + side, back - side])
		arrow.color = color
		arrow.z_index = 7
		overlay.add_child(arrow)


func _sync_patrol_preview_to_primary_view() -> void:
	var primary_3d_view = _get_primary_3d_view()
	if primary_3d_view == null or not primary_3d_view.has_method("set_editor_patrol_preview_path_id"):
		return
	primary_3d_view.call("set_editor_patrol_preview_path_id", _patrol_preview_path_id)


func _refresh_patrol_spawn_selector() -> void:
	var spawn_selector := _get_patrol_spawn_option()
	if spawn_selector == null:
		return
	spawn_selector.clear()
	var reference_ids: PackedStringArray = _build_patrol_authoring_reference_ids()
	for spawn_id in reference_ids:
		spawn_selector.add_item(spawn_id)
		spawn_selector.set_item_metadata(spawn_selector.item_count - 1, spawn_id)
	var selected_index: int = -1
	for index in range(spawn_selector.item_count):
		if String(spawn_selector.get_item_metadata(index)) == _patrol_spawn_id:
			selected_index = index
			break
	if selected_index < 0 and spawn_selector.item_count > 0:
		selected_index = 0
		_patrol_spawn_id = String(spawn_selector.get_item_metadata(selected_index)).strip_edges()
	spawn_selector.select(selected_index)


func _build_patrol_authoring_reference_ids() -> PackedStringArray:
	var result: Array = []
	var seen: Dictionary = {}
	if _mission_scenario != null and _mission_scenario.has_method("get_enemy_ids"):
		for enemy_id in PackedStringArray(_mission_scenario.call("get_enemy_ids")):
			_append_unique_patrol_reference_id(result, seen, enemy_id)
		for binding_variant in Array(_mission_scenario.get("patrol_bindings")):
			if typeof(binding_variant) != TYPE_DICTIONARY:
				continue
			var binding: Dictionary = Dictionary(binding_variant)
			_append_unique_patrol_reference_id(result, seen, binding.get("target_id", ""))
			_append_unique_patrol_reference_id(result, seen, binding.get("binding_id", ""))
			_append_unique_patrol_reference_id(result, seen, binding.get("patrol_path_id", ""))
	if _terrain_map_data != null and _terrain_map_data.has_method("get_patrol_paths"):
		var patrol_paths: Dictionary = Dictionary(_terrain_map_data.call("get_patrol_paths"))
		var path_ids: Array = patrol_paths.keys()
		path_ids.sort()
		for path_id_variant in path_ids:
			_append_unique_patrol_reference_id(result, seen, path_id_variant)
	for fallback_id in PATROL_SPAWN_IDS:
		_append_unique_patrol_reference_id(result, seen, fallback_id)
	var packed := PackedStringArray()
	for reference_id_variant in result:
		packed.append(String(reference_id_variant))
	return packed


func _append_unique_patrol_reference_id(result: Array, seen: Dictionary, id_value: Variant) -> void:
	var reference_id: String = String(id_value).strip_edges()
	if reference_id.is_empty() or seen.has(reference_id):
		return
	result.append(reference_id)
	seen[reference_id] = true


func _resolve_patrol_edit_path_id(reference_id: String) -> String:
	var normalized_reference_id: String = reference_id.strip_edges()
	if normalized_reference_id.is_empty():
		return ""
	var resolved: Dictionary = Dictionary(MAP_EDITOR_PATROL_PREVIEW_SCRIPT.call("resolve_route_reference", _terrain_map_data, _mission_scenario, normalized_reference_id))
	var patrol_path_id: String = String(resolved.get("patrol_path_id", "")).strip_edges()
	return patrol_path_id if not patrol_path_id.is_empty() else normalized_reference_id


func _update_patrol_topbar_state() -> void:
	var spawn_selector := _get_patrol_spawn_option()
	var clear_button := _get_clear_patrol_button()
	if spawn_selector != null:
		UI_LOCK_SCRIPT.set_locked(spawn_selector, _terrain_map_data == null, "Keine Karte geladen.")
	if clear_button != null:
		var has_waypoints: bool = _terrain_map_data != null and _get_patrol_waypoint_count(_patrol_spawn_id) > 0
		UI_LOCK_SCRIPT.set_locked(clear_button, not has_waypoints, "Diese Gruppe hat keine Wegpunkte.")


func _handle_patrol_left_click(world_position: Vector2, remove_mode: bool) -> void:
	if _terrain_map_data == null or _patrol_spawn_id.is_empty():
		return
	var waypoint_index: int = _find_patrol_waypoint_index_at(world_position)
	if remove_mode:
		if waypoint_index >= 0:
			_remove_patrol_waypoint(waypoint_index)
		return
	if waypoint_index >= 0:
		_dragged_patrol_waypoint_index = waypoint_index
		_move_patrol_waypoint(waypoint_index, world_position)
		return
	_add_patrol_waypoint(world_position)


func _find_patrol_waypoint_index_at(world_position: Vector2) -> int:
	return int(MAP_EDITOR_PATROL_TOOL_SCRIPT.call("find_waypoint_index_at", _terrain_map_data, _resolve_patrol_edit_path_id(_patrol_spawn_id), world_position, PATROL_PICK_RADIUS))


func _add_patrol_waypoint(world_position: Vector2) -> void:
	if _reject_fixed_authored_layout_edit():
		return
	var snapped_position = _snap_world_position_to_tile_center(world_position)
	if snapped_position == null:
		return
	if not bool(MAP_EDITOR_PATROL_TOOL_SCRIPT.call("add_waypoint", _terrain_map_data, _resolve_patrol_edit_path_id(_patrol_spawn_id), Vector2(snapped_position))):
		return
	_mark_dirty(true)
	preview_patrol_route_for_reference(_patrol_spawn_id, "selected_spawn")
	_refresh_patrol_overlay()
	_queue_3d_map_refresh()


func _move_patrol_waypoint(index: int, world_position: Vector2) -> void:
	if _reject_fixed_authored_layout_edit():
		return
	var snapped_position = _snap_world_position_to_tile_center(world_position)
	if snapped_position == null:
		return
	if not bool(MAP_EDITOR_PATROL_TOOL_SCRIPT.call("move_waypoint", _terrain_map_data, _resolve_patrol_edit_path_id(_patrol_spawn_id), index, Vector2(snapped_position))):
		return
	_mark_dirty(true)
	preview_patrol_route_for_reference(_patrol_spawn_id, "selected_spawn")
	_refresh_patrol_overlay()
	_queue_3d_map_refresh()


func _remove_patrol_waypoint(index: int) -> void:
	if _reject_fixed_authored_layout_edit():
		return
	if not bool(MAP_EDITOR_PATROL_TOOL_SCRIPT.call("remove_waypoint", _terrain_map_data, _resolve_patrol_edit_path_id(_patrol_spawn_id), index)):
		return
	_mark_dirty(true)
	preview_patrol_route_for_reference(_patrol_spawn_id, "selected_spawn")
	_refresh_patrol_overlay()
	_queue_3d_map_refresh()


## Laden und Neu fragen wie das Hauptmenue auch bei ungespeichertem Auftrag (Befund ED6, Code-Review 04.12.2026).
func _on_load_pressed() -> void:
	if _dirty or _scenario_dirty:
		_open_dirty_confirmation("load")
		return

	_open_load_dialog()


func _on_new_map_pressed() -> void:
	if _dirty or _scenario_dirty:
		_open_dirty_confirmation("new")
		return

	_open_new_map_dialog()


func _on_undo_pressed() -> void:
	_undo_last_change()


## Kopfzeile: zurueck ins Hauptmenue, mit Rueckfrage bei ungespeicherter Karte.
func _on_main_menu_pressed() -> void:
	if _dirty or _scenario_dirty:
		_open_dirty_confirmation("main_menu")
		return
	_go_to_main_menu()


func _go_to_main_menu() -> void:
	_main_menu_request_count += 1
	if not _main_menu_change_enabled:
		return
	var escape_menu := get_node_or_null("/root/GlobalEscapeMenu")
	if escape_menu != null and escape_menu.has_method("return_to_main_menu"):
		escape_menu.call("return_to_main_menu", true, true)
		return
	get_tree().change_scene_to_file(MAIN_MENU_SCENE_PATH)


## Nur fuer Tests: Hauptmenue-Wechsel zaehlen, aber nicht ausfuehren.
func set_main_menu_change_enabled_for_test(enabled: bool) -> void:
	_main_menu_change_enabled = enabled


func get_main_menu_request_count() -> int:
	return _main_menu_request_count


func _on_property_controls_changed(_value: bool) -> void:
	_apply_property_controls_to_selected_tile()


func _on_property_controls_value_changed(_value: float) -> void:
	_apply_property_controls_to_selected_tile()


func _on_mission_slot_spinbox_value_changed(value: float) -> void:
	if _is_refreshing_map_settings_controls or _terrain_map_data == null:
		return
	var next_slot_count: int = clampi(int(round(value)), MIN_MISSION_SLOT_COUNT, MAX_MISSION_SLOT_COUNT)
	if int(_terrain_map_data.call("get_mission_slot_count")) == next_slot_count:
		return
	_terrain_map_data.call("set_mission_slot_count", next_slot_count)
	_mark_dirty(true)
	_refresh_map_settings_panel()


func _on_marker_assign_button_pressed(marker_id: String) -> void:
	if _reject_fixed_authored_layout_edit():
		return
	if _terrain_map_data == null:
		return
	var tile_data = _get_selected_tile()
	if tile_data == null:
		_set_marker_feedback("Erst ein Feld wählen, dann den Marker zuweisen.")
		return
	_terrain_map_data.call("set_marker_position", marker_id, tile_data.world_position)
	_set_marker_feedback("Marker dem gewählten Feld zugewiesen.")
	_mark_dirty(true)
	_refresh_map_settings_panel()


func _on_surface_selected(_index: int) -> void:
	var option_button := _get_surface_option_button()
	if option_button != null and option_button.selected >= 0:
		_last_selected_surface_type = String(option_button.get_item_metadata(option_button.selected))
	_apply_property_controls_to_selected_tile()


func _on_edge_type_selected(_index: int) -> void:
	var option_button := _get_edge_type_option_button()
	if option_button != null and option_button.selected >= 0:
		# Index 0 = "Cliff", 1 = "Hang", 2 = "Keine"
		match option_button.selected:
			0:
				_last_selected_edge_type = TERRAIN_TILE_DATA_SCRIPT.EDGE_CLIFF
			1:
				_last_selected_edge_type = TERRAIN_TILE_DATA_SCRIPT.EDGE_SLOPE
			2:
				_last_selected_edge_type = TERRAIN_TILE_DATA_SCRIPT.EDGE_NONE
	_apply_property_controls_to_selected_tile()


func _on_tile_type_selected(index: int) -> void:
	_cancel_building_move()
	var tile_type_list := _get_tile_type_list()
	if tile_type_list == null or _tile_catalog == null:
		return

	if index < 0 or index >= tile_type_list.item_count:
		_selected_type_id = ""
		_refresh_palette_selection_visual()
		_refresh_palette_workflow_controls()
		return

	_selected_type_id = String(tile_type_list.get_item_metadata(index))
	if _selected_type_id.begins_with("__group:"):
		_on_tile_type_deselected()
		return
	if _selected_type_id.is_empty():
		var type_ids: Array[String] = _tile_catalog.get_type_ids()
		if index < 0 or index >= type_ids.size():
			return
		_selected_type_id = type_ids[index]
	_remember_palette_recent_type_id(_selected_type_id)
	_apply_palette_scale_override_for_type(_selected_type_id)
	_apply_palette_rotation_override_for_type(_selected_type_id)

	# Auto-enable brush when a type is selected
	_surface_paint_enabled = false
	_type_before_surface_paint = ""
	_apply_tool_state(AUTHORING_TOOL_BRUSH)
	_refresh_palette_selection_visual()
	_refresh_palette_workflow_controls()
	_refresh_palette_filter_controls()
	_refresh_runtime_builder_workbench_controls()
	_refresh_authoring_status_controls()


func set_palette_type_for_authoring(type_id: String) -> bool:
	_cancel_building_move()
	var normalized_type_id: String = type_id.strip_edges().to_lower()
	if normalized_type_id == FIXED_AUTHORED_SOLID_TYPE:
		return false
	if normalized_type_id.is_empty() or _tile_catalog == null or not _tile_catalog.has_type(normalized_type_id):
		return false
	if not bool(Dictionary(_tile_catalog.get_type(normalized_type_id)).get("palette_visible", true)):
		return false
	_selected_type_id = normalized_type_id
	_remember_palette_recent_type_id(normalized_type_id)
	_apply_palette_scale_override_for_type(normalized_type_id)
	_apply_palette_rotation_override_for_type(normalized_type_id)
	var type_group: String = _get_palette_group_for_type(normalized_type_id)
	if not type_group.is_empty() and _active_palette_group_id != type_group:
		_active_palette_group_id = type_group
		_populate_tile_palette()
	else:
		_refresh_palette_selection_visual()
		_refresh_palette_workflow_controls()
	_surface_paint_enabled = false
	_type_before_surface_paint = ""
	_apply_tool_state(AUTHORING_TOOL_BRUSH)
	_refresh_runtime_builder_workbench_controls()
	_refresh_palette_filter_controls()
	_refresh_authoring_status_controls()
	return true


# Deselect palette item to enter select mode
func _on_tile_type_deselected() -> void:
	var tile_type_list := _get_tile_type_list()
	if tile_type_list != null:
		for i in range(tile_type_list.item_count):
			tile_type_list.deselect(i)
	_selected_type_id = ""
	_hide_hover_preview()
	_refresh_palette_selection_visual()
	_refresh_palette_workflow_controls()
	_refresh_palette_filter_controls()
	_refresh_runtime_builder_workbench_controls()
	_refresh_authoring_status_controls()


func _on_load_file_selected(path: String) -> void:
	_load_map(path)


func _on_dirty_confirmed() -> void:
	match _pending_dialog_action:
		"load":
			_open_load_dialog()
		"new":
			_open_new_map_dialog()
		"main_menu":
			_go_to_main_menu()
		"load_scenario":
			if not _pending_scenario_load.is_empty():
				_apply_prepared_mission_scenario(_pending_scenario_load)

	_pending_dialog_action = ""
	_pending_scenario_load.clear()


func _on_dirty_canceled() -> void:
	_pending_dialog_action = ""
	_pending_scenario_load.clear()


func _open_load_dialog() -> void:
	var file_dialog := get_node_or_null("UI/LoadDialog") as FileDialog
	if file_dialog == null:
		return

	file_dialog.current_dir = "res://maps"
	file_dialog.popup_centered_ratio(0.65)


func _open_new_map_dialog() -> void:
	var new_map_dialog := _get_new_map_dialog()
	var width_spinbox := _get_new_map_width_spinbox()
	var height_spinbox := _get_new_map_height_spinbox()
	if new_map_dialog == null or width_spinbox == null or height_spinbox == null:
		_create_new_map(DEFAULT_NEW_MAP_GRID_SIZE)
		return

	width_spinbox.value = DEFAULT_NEW_MAP_GRID_SIZE.x
	height_spinbox.value = DEFAULT_NEW_MAP_GRID_SIZE.y
	new_map_dialog.popup_centered()


func _on_new_map_dialog_confirmed() -> void:
	var width_spinbox := _get_new_map_width_spinbox()
	var height_spinbox := _get_new_map_height_spinbox()
	var grid_width := DEFAULT_NEW_MAP_GRID_SIZE.x
	var grid_height := DEFAULT_NEW_MAP_GRID_SIZE.y
	if width_spinbox != null:
		grid_width = clampi(int(width_spinbox.value), MIN_NEW_MAP_GRID_DIMENSION, MAX_NEW_MAP_GRID_DIMENSION)
	if height_spinbox != null:
		grid_height = clampi(int(height_spinbox.value), MIN_NEW_MAP_GRID_DIMENSION, MAX_NEW_MAP_GRID_DIMENSION)

	_create_new_map(Vector2i(grid_width, grid_height))


func _open_dirty_confirmation(action_name: String) -> void:
	var confirm_dialog := get_node_or_null("UI/DirtyConfirmDialog") as ConfirmationDialog
	if confirm_dialog == null:
		return

	_pending_dialog_action = action_name
	match action_name:
		"load":
			confirm_dialog.dialog_text = "Ungespeicherte Änderungen an Karte und Auftrag gehen verloren. Ein Auftrag, der nicht zur gewählten Karte gehört, wird geschlossen. Fortfahren?"
		"new":
			confirm_dialog.dialog_text = "Ungespeicherte Änderungen an Karte und Auftrag gehen verloren. Die neue Karte beginnt mit einem neuen Auftrag. Fortfahren?"
		_:
			confirm_dialog.dialog_text = "Ungespeicherte Änderungen an Karte und Auftrag gehen verloren. Fortfahren?"
	confirm_dialog.popup_centered()


func _show_load_issue_dialog(issue_message: String, source_path: String) -> void:
	var dialog := get_node_or_null("UI/LoadIssueDialog") as AcceptDialog
	if dialog == null:
		return
	var shown_path: String = source_path if not source_path.is_empty() else "(unbekannt)"
	dialog.dialog_text = "Das ist eine alte Datei und wird nicht mehr unterstützt.\n\nDatei: %s\n\nBitte die Karte im aktuellen Format neu bauen. Der Editor hat stattdessen eine neue leere Karte geöffnet.\n\nTechnischer Hinweis: %s" % [shown_path, issue_message]
	dialog.popup_centered()


func _ensure_3d_primary_view() -> void:
	_terrain_3d_view = MAP_EDITOR_PRIMARY_VIEW_ADAPTER_SCRIPT.call("ensure_primary_view", self, _terrain_3d_view, PRIMARY_VIEW_LEGACY_VISIBILITY_NODES, _hover_preview)


func _get_primary_3d_view():
	_terrain_3d_view = MAP_EDITOR_PRIMARY_VIEW_ADAPTER_SCRIPT.call("get_primary_view", self, _terrain_3d_view)
	return _terrain_3d_view


func _refresh_3d_map_view() -> void:
	_3d_refresh_queued = false
	var primary_3d_view = _get_primary_3d_view()
	if primary_3d_view == null:
		return
	if primary_3d_view.has_method("set_editor_patrol_preview_path_id"):
		primary_3d_view.call("set_editor_patrol_preview_path_id", _patrol_preview_path_id)
	MAP_EDITOR_PRIMARY_VIEW_ADAPTER_SCRIPT.call("refresh_map_view", primary_3d_view, _terrain_map_data, _selected_grids, _selected_grid_position)
	_sync_network_drag_preview_to_primary_view()
	_set_legacy_2d_map_visible(false)


func _queue_3d_map_refresh() -> void:
	if _get_primary_3d_view() == null:
		return
	if _3d_refresh_queued:
		return
	_3d_refresh_queued = true
	call_deferred("_refresh_3d_map_view")


func _update_3d_selection_visual() -> void:
	var primary_3d_view = _get_primary_3d_view()
	if primary_3d_view == null:
		return
	MAP_EDITOR_PRIMARY_VIEW_ADAPTER_SCRIPT.call("update_selection_visual", primary_3d_view, _selected_grids, _selected_grid_position)


func _set_legacy_2d_map_visible(is_visible: bool) -> void:
	MAP_EDITOR_PRIMARY_VIEW_ADAPTER_SCRIPT.call("set_legacy_2d_map_visible", self, PRIMARY_VIEW_LEGACY_VISIBILITY_NODES, is_visible, _hover_preview)


func _clear_legacy_2d_map_children() -> void:
	MAP_EDITOR_PRIMARY_VIEW_ADAPTER_SCRIPT.call("clear_legacy_2d_map_children", self, PRIMARY_VIEW_LEGACY_CLEAR_NODES)


func _screen_to_editor_world_position(screen_position: Vector2) -> Vector2:
	return Vector2(MAP_EDITOR_PRIMARY_VIEW_ADAPTER_SCRIPT.call("screen_to_editor_world_position", _get_primary_3d_view(), screen_position, get_global_mouse_position()))


func _get_camera() -> Camera2D:
	return get_node_or_null("Camera2D") as Camera2D


func _get_selected_tile():
	if _terrain_map_data == null:
		return null

	return _terrain_map_data.call("get_tile_at_grid", _selected_grid_position)


func _has_selected_tile() -> bool:
	return _get_selected_tile() != null


func _has_selected_type() -> bool:
	return not _selected_type_id.is_empty()


## Setzen (mit Bauteil) und Boden malen (mit Oberflaeche) duerfen auf die Karte malen.
func _brush_can_paint() -> bool:
	return _is_brush_enabled() and (_has_selected_type() or _surface_paint_enabled)


func _is_brush_enabled() -> bool:
	return _brush_tool_enabled


func _get_eraser_tool_button() -> Button:
	return _get_tool_bar_button("loeschen")


func _get_brush_tool_button() -> Button:
	return _get_tool_bar_button("setzen")


func _get_select_tool_button() -> Button:
	return _get_tool_bar_button("auswaehlen")


func _get_rotate_tool_button() -> Button:
	return _get_tool_bar_button("drehen")


func _get_surface_tool_button() -> Button:
	return _get_tool_bar_button("boden")


func _get_patrol_tool_button() -> Button:
	return get_node_or_null("UI/PropertyPanel/Margin/VBox/MarkerEditorPanel/PatrolRow/PatrolButtonRow/PatrolSetWaypointsButton") as Button


func _get_patrol_spawn_option() -> OptionButton:
	return get_node_or_null("UI/PropertyPanel/Margin/VBox/MarkerEditorPanel/PatrolRow/PatrolSourceRow/PatrolSpawnOption") as OptionButton


func _get_clear_patrol_button() -> Button:
	return get_node_or_null("UI/PropertyPanel/Margin/VBox/MarkerEditorPanel/PatrolRow/PatrolButtonRow/ClearPatrolButton") as Button


func _get_walkable_checkbox() -> CheckBox:
	return get_node_or_null("UI/ObjectPanel/Scroll/VBox/DetailsBox/WalkableCheckBox") as CheckBox


func _get_blocks_los_checkbox() -> CheckBox:
	return get_node_or_null("UI/ObjectPanel/Scroll/VBox/DetailsBox/BlocksLosCheckBox") as CheckBox


func _get_cover_spinbox() -> SpinBox:
	return get_node_or_null("UI/ObjectPanel/Scroll/VBox/DetailsBox/CoverRow/CoverSpinBox") as SpinBox


func _get_height_spinbox() -> SpinBox:
	return get_node_or_null("UI/ObjectPanel/Scroll/VBox/HeightRow/HeightSpinBox") as SpinBox


func _get_mission_slot_spinbox() -> SpinBox:
	return get_node_or_null("UI/PropertyPanel/Margin/VBox/MissionSlotRow/MissionSlotSpinBox") as SpinBox


func _get_map_name_line_edit() -> LineEdit:
	return get_node_or_null("UI/PropertyPanel/Margin/VBox/MapNameRow/MapNameLineEdit") as LineEdit


func _get_object_rotate_left_button() -> Button:
	return get_node_or_null("UI/ObjectPanel/Scroll/VBox/ObjectRotationRow/ObjectRotateLeftButton") as Button


func _get_object_rotate_right_button() -> Button:
	return get_node_or_null("UI/ObjectPanel/Scroll/VBox/ObjectRotationRow/ObjectRotateRightButton") as Button


func _get_object_rotate_fine_button(right: bool) -> Button:
	return get_node_or_null("UI/ObjectPanel/Scroll/VBox/ObjectRotationRow/" + ("ObjectRotateRightFineButton" if right else "ObjectRotateLeftFineButton")) as Button


func _get_object_rotation_value_label() -> Label:
	return get_node_or_null("UI/ObjectPanel/Scroll/VBox/ObjectRotationRow/ObjectRotationValueLabel") as Label


func _get_object_scale_spinbox() -> SpinBox:
	return get_node_or_null("UI/ObjectPanel/Scroll/VBox/DetailsBox/ObjectScaleRow/ObjectScaleSpinBox") as SpinBox


func _get_object_scale_reset_button() -> Button:
	return get_node_or_null("UI/ObjectPanel/Scroll/VBox/DetailsBox/ObjectScaleRow/ObjectScaleResetButton") as Button


func _get_placement_object_scale_spinbox() -> SpinBox:
	return get_node_or_null("UI/PalettePanel/Margin/VBox/PaletteSelectedPreviewRow/PaletteSelectedInfoBox/PalettePlacementScaleRow/PlacementObjectScaleSpinBox") as SpinBox


func _get_placement_object_scale_reset_button() -> Button:
	return get_node_or_null("UI/PalettePanel/Margin/VBox/PaletteSelectedPreviewRow/PaletteSelectedInfoBox/PalettePlacementScaleRow/PlacementObjectScaleResetButton") as Button


func _get_palette_search_line_edit() -> LineEdit:
	return get_node_or_null("UI/PalettePanel/Margin/VBox/PaletteQuickFilterRow/PaletteSearchLineEdit") as LineEdit


func _get_palette_favorite_filter_button() -> Button:
	return get_node_or_null("UI/PalettePanel/Margin/VBox/PaletteQuickFilterRow/PaletteFavoriteFilterButton") as Button


func _get_palette_favorite_toggle_button() -> Button:
	return get_node_or_null("UI/PalettePanel/Margin/VBox/PaletteQuickFilterRow/PaletteFavoriteToggleButton") as Button


func _get_palette_selected_preview_texture_rect() -> TextureRect:
	return get_node_or_null("UI/PalettePanel/Margin/VBox/PaletteSelectedPreviewRow/PaletteSelectedPreviewTextureRect") as TextureRect


func _get_palette_selected_info_label() -> Label:
	return get_node_or_null("UI/PalettePanel/Margin/VBox/PaletteSelectedPreviewRow/PaletteSelectedInfoBox/PaletteSelectedInfoLabel") as Label


func _get_add_marker_type_option_button() -> OptionButton:
	return get_node_or_null("UI/PropertyPanel/Margin/VBox/MarkerEditorPanel/MarkerToolbarRow/AddMarkerTypeOption") as OptionButton


func _get_add_marker_button() -> Button:
	return get_node_or_null("UI/PropertyPanel/Margin/VBox/MarkerEditorPanel/MarkerToolbarRow/AddMarkerButton") as Button


func _get_marker_tool_button() -> Button:
	return get_node_or_null("UI/PropertyPanel/Margin/VBox/MarkerEditorPanel/MarkerToolbarRow/MarkerToolButton") as Button


func _get_remove_marker_button() -> Button:
	return get_node_or_null("UI/PropertyPanel/Margin/VBox/MarkerEditorPanel/MarkerToolbarRow/RemoveMarkerButton") as Button


func _get_marker_list() -> ItemList:
	return get_node_or_null("UI/PropertyPanel/Margin/VBox/MarkerEditorPanel/MarkerList") as ItemList


func _get_selected_marker_type_option_button() -> OptionButton:
	return get_node_or_null("UI/PropertyPanel/Margin/VBox/MarkerEditorPanel/SelectedMarkerTypeRow/SelectedMarkerTypeOption") as OptionButton


func _get_marker_name_line_edit() -> LineEdit:
	return get_node_or_null("UI/PropertyPanel/Margin/VBox/MarkerEditorPanel/SelectedMarkerNameRow/MarkerNameLineEdit") as LineEdit


func _get_marker_color_button() -> ColorPickerButton:
	return get_node_or_null("UI/PropertyPanel/Margin/VBox/MarkerEditorPanel/SelectedMarkerColorRow/MarkerColorButton") as ColorPickerButton


func _get_marker_info_label() -> Label:
	return get_node_or_null("UI/PropertyPanel/Margin/VBox/MarkerEditorPanel/MarkerInfoLabel") as Label


func _get_interaction_binding_inspector_label() -> Label:
	return get_node_or_null("UI/PropertyPanel/Margin/VBox/MarkerEditorPanel/InteractionBindingInspectorLabel") as Label


func _get_interaction_binding_editor_panel() -> VBoxContainer:
	return get_node_or_null("UI/PropertyPanel/Margin/VBox/MarkerEditorPanel/InteractionBindingEditorPanel") as VBoxContainer


func _get_interaction_binding_id_line_edit() -> LineEdit:
	return get_node_or_null("UI/PropertyPanel/Margin/VBox/MarkerEditorPanel/InteractionBindingEditorPanel/InteractionBindingIdRow/InteractionBindingIdLineEdit") as LineEdit


func _get_interaction_binding_preset_option() -> OptionButton:
	return get_node_or_null("UI/PropertyPanel/Margin/VBox/MarkerEditorPanel/InteractionBindingEditorPanel/InteractionBindingPresetRow/InteractionBindingPresetOption") as OptionButton


func _get_interaction_binding_type_option() -> OptionButton:
	return get_node_or_null("UI/PropertyPanel/Margin/VBox/MarkerEditorPanel/InteractionBindingEditorPanel/InteractionBindingTypeOrderRow/InteractionBindingTypeOption") as OptionButton


func _get_interaction_binding_order_option() -> OptionButton:
	return get_node_or_null("UI/PropertyPanel/Margin/VBox/MarkerEditorPanel/InteractionBindingEditorPanel/InteractionBindingTypeOrderRow/InteractionBindingOrderOption") as OptionButton


func _get_interaction_binding_duration_spinbox() -> SpinBox:
	return get_node_or_null("UI/PropertyPanel/Margin/VBox/MarkerEditorPanel/InteractionBindingEditorPanel/InteractionBindingTimingRow/InteractionBindingDurationSpinBox") as SpinBox


func _get_interaction_binding_radius_spinbox() -> SpinBox:
	return get_node_or_null("UI/PropertyPanel/Margin/VBox/MarkerEditorPanel/InteractionBindingEditorPanel/InteractionBindingTimingRow/InteractionBindingRadiusSpinBox") as SpinBox


func _get_interaction_binding_team_line_edit() -> LineEdit:
	return get_node_or_null("UI/PropertyPanel/Margin/VBox/MarkerEditorPanel/InteractionBindingEditorPanel/InteractionBindingGateRow/InteractionBindingTeamLineEdit") as LineEdit


func _get_interaction_binding_step_line_edit() -> LineEdit:
	return get_node_or_null("UI/PropertyPanel/Margin/VBox/MarkerEditorPanel/InteractionBindingEditorPanel/InteractionBindingGateRow/InteractionBindingStepLineEdit") as LineEdit


func _get_interaction_binding_state_line_edit() -> LineEdit:
	return get_node_or_null("UI/PropertyPanel/Margin/VBox/MarkerEditorPanel/InteractionBindingEditorPanel/InteractionBindingStateRow/InteractionBindingStateLineEdit") as LineEdit


func _get_interaction_binding_requires_line_edit() -> LineEdit:
	return get_node_or_null("UI/PropertyPanel/Margin/VBox/MarkerEditorPanel/InteractionBindingEditorPanel/InteractionBindingStateRow/InteractionBindingRequiresLineEdit") as LineEdit


func _get_interaction_binding_apply_button() -> Button:
	return get_node_or_null("UI/PropertyPanel/Margin/VBox/MarkerEditorPanel/InteractionBindingEditorPanel/InteractionBindingActionRow/InteractionBindingApplyButton") as Button


func _get_interaction_binding_remove_button() -> Button:
	return get_node_or_null("UI/PropertyPanel/Margin/VBox/MarkerEditorPanel/InteractionBindingEditorPanel/InteractionBindingActionRow/InteractionBindingRemoveButton") as Button


func _get_interaction_binding_status_label() -> Label:
	return get_node_or_null("UI/PropertyPanel/Margin/VBox/MarkerEditorPanel/InteractionBindingEditorPanel/InteractionBindingEditorStatusLabel") as Label


func _get_edge_type_option_button() -> OptionButton:
	return get_node_or_null("UI/ObjectPanel/Scroll/VBox/DetailsBox/EdgeTypeRow/EdgeTypeOptionButton") as OptionButton


func _get_brush_size_option_button() -> OptionButton:
	return get_node_or_null("UI/ToolBar/Margin/HBox/Options/BrushSizeOptionButton") as OptionButton


func _get_height_tool_button() -> Button:
	return _get_tool_bar_button("hoehe")


func _get_height_mode_option_button() -> OptionButton:
	return get_node_or_null("UI/ToolBar/Margin/HBox/Options/HeightModeOption") as OptionButton


func _get_height_edge_option_button() -> OptionButton:
	return get_node_or_null("UI/ToolBar/Margin/HBox/Options/HeightEdgeOption") as OptionButton


func _get_new_map_dialog() -> ConfirmationDialog:
	return get_node_or_null("UI/NewMapDialog") as ConfirmationDialog


func _get_new_map_width_spinbox() -> SpinBox:
	return get_node_or_null("UI/NewMapDialog/Margin/VBox/WidthRow/WidthSpinBox") as SpinBox


func _get_new_map_height_spinbox() -> SpinBox:
	return get_node_or_null("UI/NewMapDialog/Margin/VBox/HeightRow/HeightSpinBox") as SpinBox


func _get_brush_radius() -> int:
	var option_button := _get_brush_size_option_button()
	if option_button == null or option_button.selected < 0:
		return 0

	# Index 0 = 1x1 (radius 0), Index 1 = 3x3 (radius 1), Index 2 = 5x5 (radius 2)
	return option_button.selected


func _get_surface_option_button() -> OptionButton:
	return get_node_or_null("UI/ObjectPanel/Scroll/VBox/DetailsBox/SurfaceRow/SurfaceOptionButton") as OptionButton


func _get_marker_label(marker_id: String) -> Label:
	match marker_id:
		"spawn_alpha":
			return get_node_or_null("UI/PropertyPanel/Margin/VBox/SpawnAlphaRow/SpawnAlphaLabel") as Label
		"spawn_bravo":
			return get_node_or_null("UI/PropertyPanel/Margin/VBox/SpawnBravoRow/SpawnBravoLabel") as Label
		"objective_point":
			return get_node_or_null("UI/PropertyPanel/Margin/VBox/ObjectivePointRow/ObjectivePointLabel") as Label
	return null


func _get_marker_button(marker_id: String) -> Button:
	match marker_id:
		"spawn_alpha":
			return get_node_or_null("UI/PropertyPanel/Margin/VBox/SpawnAlphaRow/SpawnAlphaButton") as Button
		"spawn_bravo":
			return get_node_or_null("UI/PropertyPanel/Margin/VBox/SpawnBravoRow/SpawnBravoButton") as Button
		"objective_point":
			return get_node_or_null("UI/PropertyPanel/Margin/VBox/ObjectivePointRow/ObjectivePointButton") as Button
	return null


func _get_selected_surface_type() -> String:
	var option_button := _get_surface_option_button()
	if option_button == null or option_button.selected < 0:
		return _last_selected_surface_type
	return String(option_button.get_item_metadata(option_button.selected))


func _get_selected_edge_type() -> String:
	var option_button := _get_edge_type_option_button()
	if option_button == null or option_button.selected < 0:
		return _last_selected_edge_type
	match option_button.selected:
		0:
			return TERRAIN_TILE_DATA_SCRIPT.EDGE_CLIFF
		1:
			return TERRAIN_TILE_DATA_SCRIPT.EDGE_SLOPE
		2:
			return TERRAIN_TILE_DATA_SCRIPT.EDGE_NONE
	return _last_selected_edge_type


func _find_surface_option_index(surface_type: String) -> int:
	var option_button := _get_surface_option_button()
	if option_button == null:
		return 0

	for index in range(option_button.item_count):
		if String(option_button.get_item_metadata(index)) == surface_type:
			return index

	return 0


func _is_pointer_over_control() -> bool:
	return get_viewport().gui_get_hovered_control() != null


func _load_tile_catalog() -> void:
	_tile_catalog = TERRAIN_TILE_CATALOG_SCRIPT.call("load_from_file")


func _populate_tile_palette() -> void:
	var tile_type_list := _get_tile_type_list()
	var palette_groups_root := _get_palette_groups_root()
	if tile_type_list == null or _tile_catalog == null:
		return
	var palette_started_usec: int = Time.get_ticks_usec()

	var types_by_group: Dictionary = {}
	var all_types: Array = []
	for tile_type in _tile_catalog.get_all_types():
		if not bool(tile_type.get("palette_visible", true)):
			continue
		if String(tile_type.get("type_id", "")) == FIXED_AUTHORED_SOLID_TYPE:
			continue # A multi-cell layout footprint has no independent visual asset.
		all_types.append(tile_type)
		var palette_group: String = String(tile_type.get("palette_group", "default")).strip_edges().to_lower()
		if palette_group.is_empty():
			palette_group = "default"
		var group_types: Array = Array(types_by_group.get(palette_group, []))
		group_types.append(tile_type)
		types_by_group[palette_group] = group_types
	types_by_group["all"] = all_types

	var available_group_ids: PackedStringArray = PackedStringArray()
	if not all_types.is_empty():
		available_group_ids.append("all")
	for group in _tile_catalog.get_palette_groups():
		var group_id: String = String(Dictionary(group).get("group_id", "")).strip_edges().to_lower()
		if group_id.is_empty() or not types_by_group.has(group_id):
			continue
		available_group_ids.append(group_id)
	if _active_palette_group_id.is_empty() or not available_group_ids.has(_active_palette_group_id):
		_active_palette_group_id = available_group_ids[0] if not available_group_ids.is_empty() else ""

	tile_type_list.clear()
	tile_type_list.visible = true
	# Bei einer Suche zeigt der Reiter "Alle"; der gemerkte Reiter (_active_palette_group_id) kommt beim Leeren zurueck.
	var searching: bool = not _fold_palette_text(_palette_search_query).is_empty()
	var highlighted_group_id: String = "all" if searching else _active_palette_group_id
	if palette_groups_root != null:
		palette_groups_root.visible = true
		for child in palette_groups_root.get_children():
			palette_groups_root.remove_child(child)
			child.queue_free()
		var tab_group := ButtonGroup.new()
		tab_group.allow_unpress = false
		if available_group_ids.has("all"):
			var all_button := _create_palette_group_button("all", "Alle", highlighted_group_id == "all", "Alle Bauteile anzeigen.", true)
			all_button.button_group = tab_group
			palette_groups_root.add_child(all_button)
		for group in _tile_catalog.get_palette_groups():
			var group_dict: Dictionary = Dictionary(group)
			var group_id: String = String(group_dict.get("group_id", "")).strip_edges().to_lower()
			if group_id.is_empty() or not types_by_group.has(group_id):
				continue
			var group_text: String = String(group_dict.get("display_name", group_id.capitalize()))
			var group_button := _create_palette_group_button(group_id, group_text, group_id == highlighted_group_id, "Gruppe zeigen: %s" % group_text, true)
			group_button.button_group = tab_group
			palette_groups_root.add_child(group_button)

	var visible_types: Array = []
	var palette_source_types: Array = all_types if (_palette_favorites_filter_enabled or searching) else Array(types_by_group.get(_active_palette_group_id, []))
	for tile_type_variant in palette_source_types:
		var tile_type: Dictionary = Dictionary(tile_type_variant)
		var type_id: String = String(tile_type.get("type_id", "")).strip_edges().to_lower()
		if _palette_favorites_filter_enabled and not _palette_type_matches_fast_filter(type_id):
			continue
		if not _palette_type_matches_search(tile_type, _palette_search_query):
			continue
		visible_types.append(tile_type)
	visible_types.sort_custom(_sort_palette_type_dicts)
	visible_types = _rank_palette_types_for_workflow(visible_types)
	var visible_type_ids: PackedStringArray = PackedStringArray()
	for tile_type in visible_types:
		var type_id := String(Dictionary(tile_type).get("type_id", ""))
		var display_name: String = BAUTEIL_NAMEN_SCRIPT.call("translate", String(Dictionary(tile_type).get("display_name", type_id)))
		tile_type_list.add_item(_wrap_palette_label(display_name, tile_type_list), _get_palette_preview_texture(type_id))
		tile_type_list.set_item_metadata(tile_type_list.item_count - 1, type_id)
		var tile_group_name: String = _get_palette_group_display_name(String(Dictionary(tile_type).get("palette_group", "")))
		tile_type_list.set_item_tooltip(tile_type_list.item_count - 1, "%s · %s" % [display_name, tile_group_name] if not tile_group_name.is_empty() else display_name)
		if not type_id.is_empty():
			visible_type_ids.append(type_id)
	if not visible_type_ids.has(_selected_type_id) and not _surface_paint_enabled:
		_selected_type_id = String(visible_type_ids[0]) if not visible_type_ids.is_empty() else ""
	var no_hits_label := get_node_or_null("UI/PalettePanel/Margin/VBox/PaletteNoHitsLabel") as Label
	if no_hits_label != null:
		no_hits_label.visible = visible_type_ids.is_empty()
	_last_palette_populate_usec = Time.get_ticks_usec() - palette_started_usec
	_refresh_palette_selection_visual()
	_refresh_palette_workflow_controls()
	_refresh_palette_filter_controls()
	_refresh_palette_lock_state()


## Kachelname fuer die Palette: Umbruch nur an Wortgrenzen (hoechstens zwei Zeilen), zu Langes wird mit "…" gekuerzt.
## Der volle Name steht im Tooltip der Kachel.
func _wrap_palette_label(text: String, list: ItemList) -> String:
	if list == null:
		return text
	var font: Font = list.get_theme_font("font")
	var font_size: int = list.get_theme_font_size("font_size")
	if font == null:
		return text
	var max_width: float = float(PALETTE_ASSET_COLUMN_WIDTH) - 10.0
	var lines: Array[String] = []
	var current: String = ""
	for word in text.split(" ", false):
		var candidate: String = word if current.is_empty() else "%s %s" % [current, word]
		if current.is_empty() or font.get_string_size(candidate, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x <= max_width:
			current = candidate
		else:
			lines.append(current)
			current = word
	if not current.is_empty():
		lines.append(current)
	if lines.size() > 2:
		var rest: Array[String] = []
		for index in range(1, lines.size()):
			rest.append(lines[index])
		lines = [lines[0], " ".join(rest)]
	for index in range(lines.size()):
		var line: String = lines[index]
		if font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > max_width:
			while line.length() > 1 and font.get_string_size(line + "…", HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > max_width:
				line = line.substr(0, line.length() - 1)
			line += "…"
		lines[index] = line
	return "\n".join(lines)


## Sperrt alle Kacheln bei festem Layout (mit Grund im Tooltip).
func _refresh_palette_lock_state() -> void:
	var tile_type_list := _get_tile_type_list()
	if tile_type_list == null:
		return
	var locked: bool = _is_fixed_authored_layout()
	if not locked and _palette_lock_applied:
		_palette_lock_applied = false
		_populate_tile_palette() # Tooltips der Kacheln wieder herstellen; ruft diese Funktion erneut.
		return
	_palette_lock_applied = locked
	for index in range(tile_type_list.item_count):
		tile_type_list.set_item_disabled(index, locked)
		if locked:
			tile_type_list.set_item_tooltip(index, "Festes Außenpostenlayout: geschützt.")


func _on_palette_group_button_pressed(group_id: String) -> void:
	_active_palette_group_id = group_id.strip_edges().to_lower()
	if not _palette_search_query.is_empty():
		# Ein Klick auf einen Reiter beendet die Suche: Text leeren, Reiter zeigen.
		_palette_search_query = ""
		var search_field := _get_palette_search_line_edit()
		if search_field != null and not search_field.text.is_empty():
			search_field.text = ""
	_populate_tile_palette()
	_refresh_palette_workflow_controls()
	_refresh_authoring_status_controls()


func _create_palette_group_button(group_id: String, label: String, selected: bool, tooltip_text: String, connect_signal: bool) -> Button:
	var button := Button.new()
	button.name = "PaletteGroup_%s" % group_id.strip_edges().to_lower()
	button.text = label
	button.toggle_mode = true
	button.button_pressed = selected
	button.tooltip_text = tooltip_text
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(0.0, PALETTE_GROUP_BUTTON_HEIGHT)
	if connect_signal:
		button.pressed.connect(_on_palette_group_button_pressed.bind(group_id))
	return button


func _sort_palette_type_dicts(a: Dictionary, b: Dictionary) -> bool:
	var a_type_id: String = String(a.get("type_id", "")).strip_edges().to_lower()
	var b_type_id: String = String(b.get("type_id", "")).strip_edges().to_lower()
	var a_name: String = String(a.get("display_name", a_type_id)).strip_edges().to_lower()
	var b_name: String = String(b.get("display_name", b_type_id)).strip_edges().to_lower()
	if a_name == b_name:
		return a_type_id < b_type_id
	return a_name < b_name


func _get_palette_type_display_name(type_id: String) -> String:
	var normalized_type_id: String = type_id.strip_edges()
	if normalized_type_id.is_empty():
		return ""
	if _tile_catalog != null and _tile_catalog.has_method("get_display_name"):
		return BAUTEIL_NAMEN_SCRIPT.call("translate", String(_tile_catalog.call("get_display_name", normalized_type_id)))
	return normalized_type_id


func _get_palette_group_for_type(type_id: String) -> String:
	var normalized_type_id: String = type_id.strip_edges().to_lower()
	if normalized_type_id.is_empty() or _tile_catalog == null or not _tile_catalog.has_method("get_type"):
		return ""
	var entry: Dictionary = Dictionary(_tile_catalog.call("get_type", normalized_type_id))
	return String(entry.get("palette_group", "")).strip_edges().to_lower()


func _get_palette_group_display_name(group_id: String) -> String:
	var normalized_group_id: String = group_id.strip_edges().to_lower()
	if normalized_group_id.is_empty():
		return ""
	if normalized_group_id == "all":
		return "Alle"
	if _tile_catalog != null:
		for group in _tile_catalog.get_palette_groups():
			var group_dict: Dictionary = Dictionary(group)
			if String(group_dict.get("group_id", "")).strip_edges().to_lower() == normalized_group_id:
				return String(group_dict.get("display_name", normalized_group_id.capitalize()))
	return normalized_group_id.capitalize()


func _refresh_palette_workflow_controls() -> void:
	var preview_rect := _get_palette_selected_preview_texture_rect()
	var info_label := _get_palette_selected_info_label()
	var placement_scale_spinbox := _get_placement_object_scale_spinbox()
	var save_override_button := get_node_or_null("UI/PalettePanel/Margin/VBox/PaletteSelectedPreviewRow/PaletteSelectedInfoBox/PalettePlacementScaleRow/PaletteSaveScaleOverrideButton") as Button
	var clear_override_button := get_node_or_null("UI/PalettePanel/Margin/VBox/PaletteSelectedPreviewRow/PaletteSelectedInfoBox/PalettePlacementScaleRow/PaletteClearScaleOverrideButton") as Button
	var rotate_left_button := get_node_or_null("UI/PalettePanel/Margin/VBox/PaletteSelectedPreviewRow/PaletteSelectedInfoBox/PalettePlacementRotationRow/PaletteRotatePlacementLeftButton") as Button
	var rotate_right_button := get_node_or_null("UI/PalettePanel/Margin/VBox/PaletteSelectedPreviewRow/PaletteSelectedInfoBox/PalettePlacementRotationRow/PaletteRotatePlacementRightButton") as Button
	var save_rotation_override_button := get_node_or_null("UI/PalettePanel/Margin/VBox/PaletteSelectedPreviewRow/PaletteSelectedInfoBox/PalettePlacementRotationRow/PaletteSaveRotationOverrideButton") as Button
	var clear_rotation_override_button := get_node_or_null("UI/PalettePanel/Margin/VBox/PaletteSelectedPreviewRow/PaletteSelectedInfoBox/PalettePlacementRotationRow/PaletteClearRotationOverrideButton") as Button
	if placement_scale_spinbox != null and not is_equal_approx(float(placement_scale_spinbox.value), _placement_object_scale):
		placement_scale_spinbox.value = _placement_object_scale
	var has_selected_type: bool = not _selected_type_id.is_empty()
	var selected_type_uses_scale: bool = has_selected_type and _palette_type_uses_object_scale(_selected_type_id)
	var selected_has_override: bool = has_selected_type and _palette_has_scale_override(_selected_type_id)
	var selected_type_uses_rotation: bool = has_selected_type and _palette_type_uses_object_rotation(_selected_type_id)
	var selected_has_rotation_override: bool = has_selected_type and _palette_has_rotation_override(_selected_type_id)
	var type_name: String = _get_palette_type_display_name(_selected_type_id)
	if save_override_button != null:
		UI_LOCK_SCRIPT.set_normal_tip(save_override_button, "Größe %s für %s merken." % [("%.2f" % _placement_object_scale).replace(".", ","), type_name])
		UI_LOCK_SCRIPT.set_locked(save_override_button, not selected_type_uses_scale, "Dieses Bauteil hat keine einstellbare Größe." if has_selected_type else "Erst ein Bauteil wählen.")
	if clear_override_button != null:
		UI_LOCK_SCRIPT.set_normal_tip(clear_override_button, "Die gemerkte Größe für dieses Bauteil entfernen.")
		UI_LOCK_SCRIPT.set_locked(clear_override_button, not selected_has_override, "Für dieses Bauteil ist keine Größe gemerkt." if has_selected_type else "Erst ein Bauteil wählen.")
	var no_rotation_reason: String = "Dieses Bauteil lässt sich nicht drehen." if has_selected_type else "Erst ein Bauteil wählen."
	if rotate_left_button != null:
		UI_LOCK_SCRIPT.set_locked(rotate_left_button, not selected_type_uses_rotation, no_rotation_reason)
	if rotate_right_button != null:
		UI_LOCK_SCRIPT.set_locked(rotate_right_button, not selected_type_uses_rotation, no_rotation_reason)
	if save_rotation_override_button != null:
		UI_LOCK_SCRIPT.set_normal_tip(save_rotation_override_button, "Drehung %d° für %s merken." % [int(round(_placement_object_rotation_degrees)), type_name])
		UI_LOCK_SCRIPT.set_locked(save_rotation_override_button, not selected_type_uses_rotation, no_rotation_reason)
	if clear_rotation_override_button != null:
		UI_LOCK_SCRIPT.set_normal_tip(clear_rotation_override_button, "Die gemerkte Drehung für dieses Bauteil entfernen.")
		UI_LOCK_SCRIPT.set_locked(clear_rotation_override_button, not selected_has_rotation_override, "Für dieses Bauteil ist keine Drehung gemerkt." if has_selected_type else "Erst ein Bauteil wählen.")
	if preview_rect == null and info_label == null:
		return
	if _selected_type_id.is_empty():
		if preview_rect != null:
			preview_rect.texture = null
		if info_label != null:
			info_label.text = "Kein Bauteil gewählt"
		return
	var type_display_name: String = _get_palette_type_display_name(_selected_type_id)
	var group_display_name: String = _get_palette_group_display_name(_get_palette_group_for_type(_selected_type_id))
	if preview_rect != null:
		preview_rect.texture = _get_palette_preview_texture(_selected_type_id)
	if info_label != null:
		var scale_status: String = "Größe %s%s" % [("%.2f" % _placement_object_scale).replace(".", ","), " gemerkt" if selected_has_override else ""]
		var rotation_status: String = "Drehung %d°%s" % [int(round(_placement_object_rotation_degrees)), " gemerkt" if selected_has_rotation_override else ""]
		info_label.text = "%s\n%s\n%s | %s" % [
			type_display_name,
			group_display_name if not group_display_name.is_empty() else "Palette",
			scale_status,
			rotation_status,
		]


func _get_palette_preview_texture(type_id: String) -> Texture2D:
	var normalized_type_id: String = type_id.strip_edges().to_lower()
	if normalized_type_id.is_empty():
		return _get_generated_palette_preview_texture("default", Color(0.45, 0.52, 0.55, 1.0))
	if _palette_preview_textures.has(normalized_type_id):
		return _palette_preview_textures[normalized_type_id] as Texture2D
	var rendered_texture: Texture2D = _load_rendered_palette_preview(normalized_type_id)
	if PALETTE_RENDERED_PREVIEW_FIRST and rendered_texture != null:
		_palette_preview_textures[normalized_type_id] = rendered_texture
		_palette_preview_sources[normalized_type_id] = "rendered"
		return rendered_texture
	if _tile_catalog != null:
		var catalog_texture: Texture2D = _tile_catalog.get_texture(normalized_type_id)
		if catalog_texture != null:
			var thumbnail: Texture2D = _get_thumbnail_palette_preview_texture(catalog_texture, normalized_type_id)
			_palette_preview_textures[normalized_type_id] = thumbnail
			_palette_preview_sources[normalized_type_id] = "catalog"
			return thumbnail
	if rendered_texture != null:
		_palette_preview_textures[normalized_type_id] = rendered_texture
		_palette_preview_sources[normalized_type_id] = "rendered"
		return rendered_texture
	var entry: Dictionary = Dictionary(_tile_catalog.call("get_type", normalized_type_id)) if _tile_catalog != null and _tile_catalog.has_method("get_type") else {}
	var color: Color = _get_palette_preview_color(normalized_type_id, entry)
	var generated_texture: Texture2D = _get_generated_palette_preview_texture(normalized_type_id, color, entry)
	_palette_preview_textures[normalized_type_id] = generated_texture
	_palette_preview_sources[normalized_type_id] = "generated"
	return generated_texture


## Quelle des Vorschaubildes: "catalog", "rendered" oder "generated" (gezeichnetes Symbol).
func get_palette_preview_source(type_id: String) -> String:
	var normalized_type_id: String = type_id.strip_edges().to_lower()
	_get_palette_preview_texture(normalized_type_id)
	return String(_palette_preview_sources.get(normalized_type_id, ""))


func get_last_palette_populate_usec() -> int:
	return _last_palette_populate_usec


## In Blender gerendertes Vorschaubild (tools/render_editor_vorschau.py); null, wenn es keins gibt.
func _load_rendered_palette_preview(type_id: String) -> Texture2D:
	var path: String = "%s%s.png" % [PALETTE_RENDERED_PREVIEW_DIR, type_id]
	if not ResourceLoader.exists(path):
		return null
	return load(path) as Texture2D


func _get_thumbnail_palette_preview_texture(source_texture: Texture2D, cache_key: String) -> Texture2D:
	var key: String = "__thumbnail:%s" % cache_key.strip_edges().to_lower()
	if _palette_preview_textures.has(key):
		return _palette_preview_textures[key] as Texture2D
	var image: Image = source_texture.get_image()
	if image == null or image.is_empty():
		return source_texture
	if image.is_compressed():
		image.decompress()
	image.convert(Image.FORMAT_RGBA8)
	var bounds: Rect2i = _get_opaque_image_bounds(image)
	if bounds.size.x <= 0 or bounds.size.y <= 0:
		return source_texture
	var cropped := Image.create(bounds.size.x, bounds.size.y, false, Image.FORMAT_RGBA8)
	cropped.fill(Color(0.0, 0.0, 0.0, 0.0))
	cropped.blit_rect(image, bounds, Vector2i.ZERO)
	var max_size: Vector2i = PALETTE_PREVIEW_ICON_SIZE - Vector2i(2, 2)
	var scale: float = minf(float(max_size.x) / float(bounds.size.x), float(max_size.y) / float(bounds.size.y))
	var target_size := Vector2i(maxi(1, roundi(float(bounds.size.x) * scale)), maxi(1, roundi(float(bounds.size.y) * scale)))
	cropped.resize(target_size.x, target_size.y, Image.INTERPOLATE_LANCZOS)
	var thumbnail := Image.create(PALETTE_PREVIEW_ICON_SIZE.x, PALETTE_PREVIEW_ICON_SIZE.y, false, Image.FORMAT_RGBA8)
	thumbnail.fill(Color(0.0, 0.0, 0.0, 0.0))
	var target_position := Vector2i(
		floori(float(PALETTE_PREVIEW_ICON_SIZE.x - target_size.x) * 0.5),
		floori(float(PALETTE_PREVIEW_ICON_SIZE.y - target_size.y) * 0.5)
	)
	thumbnail.blit_rect(cropped, Rect2i(Vector2i.ZERO, target_size), target_position)
	var texture := ImageTexture.create_from_image(thumbnail)
	_palette_preview_textures[key] = texture
	return texture


func _get_opaque_image_bounds(image: Image) -> Rect2i:
	var used: Rect2i = image.get_used_rect()
	if used.size.x <= 0 or used.size.y <= 0:
		return Rect2i(0, 0, image.get_width(), image.get_height())
	return used


func _get_generated_palette_preview_texture(cache_key: String, color: Color, entry: Dictionary = {}) -> Texture2D:
	var key: String = "__generated:%s" % cache_key.strip_edges().to_lower()
	if _palette_preview_textures.has(key):
		return _palette_preview_textures[key] as Texture2D
	var image := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	image.fill(Color(0.0, 0.0, 0.0, 0.0))
	_paint_palette_preview_icon(image, cache_key.strip_edges().to_lower(), color, entry)
	if PALETTE_PREVIEW_ICON_SIZE != Vector2i(16, 16):
		image.resize(PALETTE_PREVIEW_ICON_SIZE.x, PALETTE_PREVIEW_ICON_SIZE.y, Image.INTERPOLATE_NEAREST)
	var texture := ImageTexture.create_from_image(image)
	_palette_preview_textures[key] = texture
	return texture


func _get_palette_preview_color(type_id: String, entry: Dictionary) -> Color:
	var palette_group: String = String(entry.get("palette_group", "")).strip_edges().to_lower()
	var placement_layer: String = String(entry.get("placement_layer", "")).strip_edges().to_lower()
	if type_id.contains("sand"):
		return Color(0.66, 0.56, 0.36, 1.0)
	if type_id.contains("grass") or type_id.contains("bush"):
		return Color(0.24, 0.56, 0.28, 1.0)
	if type_id.contains("rock") or type_id.contains("cliff"):
		return Color(0.46, 0.47, 0.43, 1.0)
	if type_id.contains("cactus"):
		return Color(0.28, 0.58, 0.36, 1.0)
	if type_id.contains("logs"):
		return Color(0.48, 0.30, 0.18, 1.0)
	if bool(entry.get("visual_surface_variant", false)) or placement_layer == "terrain":
		return Color(0.36, 0.48, 0.42, 1.0)
	if palette_group == "space_station" or type_id.begins_with("station_"):
		return Color(0.42, 0.68, 0.76, 1.0)
	if palette_group == "nature_props":
		return Color(0.32, 0.54, 0.32, 1.0)
	if placement_layer == "structure" or placement_layer == "terrain_object" or type_id.begins_with("wall_"):
		return Color(0.62, 0.58, 0.50, 1.0)
	if palette_group == "technik":
		return Color(0.45, 0.58, 0.78, 1.0)
	if palette_group == "fahrzeuge":
		return Color(0.62, 0.50, 0.34, 1.0)
	return Color(0.48, 0.50, 0.54, 1.0)


func _paint_palette_preview_icon(image: Image, type_id: String, color: Color, entry: Dictionary) -> void:
	var icon_style: String = _resolve_palette_preview_icon_style(type_id, entry)
	var light: Color = color.lightened(0.30)
	var dark: Color = color.darkened(0.38)
	var accent: Color = Color(0.44, 0.92, 1.0, 1.0) if type_id.contains("computer") or type_id.contains("display") else color.lightened(0.52)
	match icon_style:
		"station_floor":
			_paint_icon_diamond(image, 8, 2, 14, 8, 8, 14, 2, 8, color.darkened(0.04))
			_paint_icon_line(image, Vector2i(8, 2), Vector2i(14, 8), light)
			_paint_icon_line(image, Vector2i(14, 8), Vector2i(8, 14), dark)
			_paint_icon_line(image, Vector2i(8, 14), Vector2i(2, 8), dark)
			_paint_icon_line(image, Vector2i(2, 8), Vector2i(8, 2), light)
			_paint_icon_line(image, Vector2i(5, 8), Vector2i(11, 8), dark.lightened(0.22))
			_paint_icon_line(image, Vector2i(8, 5), Vector2i(8, 11), light.darkened(0.12))
		"station_wall":
			_paint_icon_diamond(image, 8, 7, 14, 11, 8, 15, 2, 11, color.darkened(0.18))
			_paint_icon_rect(image, Rect2i(4, 2, 9, 9), color)
			_paint_icon_line(image, Vector2i(4, 2), Vector2i(12, 2), light)
			_paint_icon_line(image, Vector2i(12, 2), Vector2i(12, 10), dark)
			_paint_icon_line(image, Vector2i(4, 6), Vector2i(12, 6), dark.lightened(0.18))
		"station_door":
			_paint_icon_diamond(image, 8, 7, 14, 11, 8, 15, 2, 11, color.darkened(0.18))
			_paint_icon_rect(image, Rect2i(4, 2, 9, 9), color)
			_paint_icon_rect(image, Rect2i(7, 4, 3, 7), dark)
			_paint_icon_line(image, Vector2i(7, 4), Vector2i(9, 4), accent)
		"computer":
			_paint_icon_rect(image, Rect2i(3, 9, 10, 4), dark)
			_paint_icon_rect(image, Rect2i(5, 3, 7, 6), color)
			_paint_icon_rect(image, Rect2i(6, 4, 5, 3), accent)
			_paint_icon_line(image, Vector2i(5, 3), Vector2i(11, 3), light)
		"bed":
			_paint_icon_rect(image, Rect2i(3, 6, 10, 6), color)
			_paint_icon_rect(image, Rect2i(4, 7, 3, 3), light)
			_paint_icon_line(image, Vector2i(3, 12), Vector2i(12, 12), dark)
		"crate":
			_paint_icon_rect(image, Rect2i(4, 4, 9, 9), color)
			_paint_icon_line(image, Vector2i(4, 4), Vector2i(12, 12), dark)
			_paint_icon_line(image, Vector2i(12, 4), Vector2i(4, 12), light)
			_paint_icon_line(image, Vector2i(4, 4), Vector2i(12, 4), light)
		"nature_tree":
			_paint_icon_rect(image, Rect2i(7, 8, 2, 6), Color(0.42, 0.24, 0.12, 1.0))
			_paint_icon_diamond(image, 8, 2, 13, 8, 8, 12, 3, 8, color)
		"nature_bush":
			_paint_icon_diamond(image, 7, 4, 13, 8, 7, 13, 2, 8, color)
			_paint_icon_diamond(image, 10, 3, 15, 8, 10, 12, 5, 8, color.lightened(0.12))
		"nature_cactus":
			_paint_icon_rect(image, Rect2i(7, 3, 3, 11), color)
			_paint_icon_rect(image, Rect2i(4, 7, 3, 3), color.darkened(0.08))
			_paint_icon_rect(image, Rect2i(10, 5, 3, 3), color.lightened(0.08))
			_paint_icon_line(image, Vector2i(8, 3), Vector2i(8, 13), light)
		"nature_logs":
			_paint_icon_rect(image, Rect2i(3, 6, 10, 3), color)
			_paint_icon_rect(image, Rect2i(5, 10, 10, 3), color.darkened(0.08))
			_paint_icon_line(image, Vector2i(3, 6), Vector2i(12, 6), light)
			_paint_icon_line(image, Vector2i(5, 12), Vector2i(14, 12), dark)
		"rock":
			_paint_icon_diamond(image, 8, 3, 14, 8, 9, 14, 2, 9, color)
			_paint_icon_line(image, Vector2i(8, 3), Vector2i(9, 14), dark)
			_paint_icon_line(image, Vector2i(3, 9), Vector2i(13, 8), light)
		"terrain":
			_paint_icon_diamond(image, 8, 2, 14, 8, 8, 14, 2, 8, color)
			_paint_icon_line(image, Vector2i(3, 8), Vector2i(13, 8), dark)
		_:
			_paint_icon_rect(image, Rect2i(4, 4, 9, 9), color)
			_paint_icon_line(image, Vector2i(4, 4), Vector2i(12, 4), light)
			_paint_icon_line(image, Vector2i(12, 4), Vector2i(12, 12), dark)
			_paint_icon_line(image, Vector2i(4, 12), Vector2i(12, 12), dark)


func _resolve_palette_preview_icon_style(type_id: String, entry: Dictionary) -> String:
	var palette_group: String = String(entry.get("palette_group", "")).strip_edges().to_lower()
	var placement_layer: String = String(entry.get("placement_layer", "")).strip_edges().to_lower()
	if type_id == "station_floor_panel":
		return "station_floor"
	if type_id == "station_wall_door":
		return "station_door"
	if type_id == "station_wall" or type_id.begins_with("wall_"):
		return "station_wall"
	if type_id.contains("computer") or type_id.contains("display") or type_id.contains("console"):
		return "computer"
	if type_id.contains("bed"):
		return "bed"
	if type_id.contains("container") or type_id.contains("crate") or type_id.contains("cargo"):
		return "crate"
	if palette_group == "nature_props" and type_id.contains("tree"):
		return "nature_tree"
	if palette_group == "nature_props" and type_id.contains("cactus"):
		return "nature_cactus"
	if palette_group == "nature_props" and type_id.contains("rock"):
		return "rock"
	if palette_group == "nature_props" and (type_id.contains("bush") or type_id.contains("cover")):
		return "nature_bush"
	if palette_group == "nature_props" and type_id.contains("logs"):
		return "nature_logs"
	if type_id.contains("rock") or type_id.contains("felsen"):
		return "rock"
	if bool(entry.get("visual_surface_variant", false)) or placement_layer == "terrain":
		return "terrain"
	return "default"


func _paint_icon_rect(image: Image, rect: Rect2i, color: Color) -> void:
	for y in range(rect.position.y, rect.position.y + rect.size.y):
		for x in range(rect.position.x, rect.position.x + rect.size.x):
			_paint_icon_pixel(image, x, y, color)


func _paint_icon_diamond(image: Image, top_x: int, top_y: int, right_x: int, right_y: int, bottom_x: int, bottom_y: int, left_x: int, left_y: int, color: Color) -> void:
	var center_y: int = left_y
	for y in range(top_y, bottom_y + 1):
		var span: int = 0
		if y <= center_y:
			span = roundi(float(y - top_y) / maxf(float(center_y - top_y), 1.0) * float(right_x - top_x))
		else:
			span = roundi(float(bottom_y - y) / maxf(float(bottom_y - center_y), 1.0) * float(right_x - top_x))
		for x in range(top_x - span, top_x + span + 1):
			_paint_icon_pixel(image, x, y, color)
	_paint_icon_line(image, Vector2i(top_x, top_y), Vector2i(right_x, right_y), color.lightened(0.24))
	_paint_icon_line(image, Vector2i(right_x, right_y), Vector2i(bottom_x, bottom_y), color.darkened(0.30))
	_paint_icon_line(image, Vector2i(bottom_x, bottom_y), Vector2i(left_x, left_y), color.darkened(0.30))
	_paint_icon_line(image, Vector2i(left_x, left_y), Vector2i(top_x, top_y), color.lightened(0.24))


func _paint_icon_line(image: Image, start: Vector2i, end: Vector2i, color: Color) -> void:
	var x0: int = start.x
	var y0: int = start.y
	var x1: int = end.x
	var y1: int = end.y
	var dx: int = abs(x1 - x0)
	var sx: int = 1 if x0 < x1 else -1
	var dy: int = -abs(y1 - y0)
	var sy: int = 1 if y0 < y1 else -1
	var error: int = dx + dy
	while true:
		_paint_icon_pixel(image, x0, y0, color)
		if x0 == x1 and y0 == y1:
			break
		var next_error: int = 2 * error
		if next_error >= dy:
			error += dy
			x0 += sx
		if next_error <= dx:
			error += dx
			y0 += sy


func _paint_icon_pixel(image: Image, x: int, y: int, color: Color) -> void:
	if x < 0 or y < 0 or x >= image.get_width() or y >= image.get_height():
		return
	image.set_pixel(x, y, color)


func _refresh_palette_selection_visual() -> void:
	var tile_type_list := _get_tile_type_list()
	if tile_type_list == null:
		return
	var selected_index: int = -1
	for index in range(tile_type_list.item_count):
		var type_id: String = String(tile_type_list.get_item_metadata(index)).strip_edges()
		tile_type_list.deselect(index)
		if not _selected_type_id.is_empty() and type_id == _selected_type_id:
			selected_index = index
	if selected_index < 0:
		return
	tile_type_list.select(selected_index)


func _get_tile_type_list() -> ItemList:
	return get_node_or_null("UI/PalettePanel/Margin/VBox/TileTypeList") as ItemList


func _get_palette_groups_root() -> Container:
	return get_node_or_null("UI/PalettePanel/Margin/VBox/PaletteGroupTabs") as Container


func _find_matching_type_id(tile_data) -> String:
	if tile_data == null or _tile_catalog == null:
		return ""

	for type_id in _tile_catalog.get_type_ids():
		var entry: Dictionary = _tile_catalog.get_type(type_id)
		if (
			bool(entry.get("walkable", true)) == bool(tile_data.walkable)
			and bool(entry.get("blocks_los", false)) == bool(tile_data.blocks_los)
			and int(entry.get("cover_value", 0)) == int(tile_data.cover_value)
			and int(entry.get("height_level", 0)) == int(tile_data.height_level)
			and int(entry.get("object_height", 0)) == int(tile_data.object_height)
			and String(entry.get("surface_type", "ground")) == String(tile_data.surface_type)
		):
			return type_id

	return ""


func _ensure_terrain_registry() -> void:
	if _terrain_registry != null:
		return

	_terrain_registry = TERRAIN_REGISTRY_SCRIPT.new()
	_terrain_registry.name = "RuntimeTerrainRegistry"
	add_child(_terrain_registry)


func _resolve_tile_texture(tile_data) -> Texture2D:
	if _terrain_renderer == null:
		return _get_default_tile_texture()
	_terrain_renderer.set_tile_catalog(_tile_catalog)
	return _terrain_renderer.resolve_tile_texture(tile_data)


func _get_default_tile_texture() -> Texture2D:
	return TERRAIN_TEXTURE_CATALOG_SCRIPT.call("get_common_texture", "tile_default") as Texture2D


func _get_common_texture(texture_key: String) -> Texture2D:
	return TERRAIN_TEXTURE_CATALOG_SCRIPT.call("get_common_texture", texture_key) as Texture2D


func get_dirty_neighborhood_debug_snapshot() -> Dictionary:
	return _last_dirty_neighborhood_snapshot.duplicate(true)


func _refresh_dirty_visual_neighborhoods(seed_grids: Array[Vector2i]) -> void:
	if _uses_explicit_hex_terrain() and not seed_grids.is_empty() and _terrain_registry != null:
		_terrain_registry.notify_tile_data_changed(seed_grids)
	if seed_grids.is_empty():
		_last_dirty_neighborhood_snapshot = {
			"seed_count": 0,
			"seed_grids": [],
			"neighborhood_grids": [],
			"object_grids": [],
			"raw_neighborhood_candidate_count": 0,
			"cliff_wall_candidate_count": 0,
			"object_candidate_count": 0,
			"duplicate_neighborhood_candidate_count": 0,
			"cliff_refresh_count": 0,
			"wall_refresh_count": 0,
			"object_refresh_count": 0,
		}
		_refresh_adjacency_debug_overlay_from_snapshot()
		return

	var seed_lookup: Dictionary = {}
	var neighborhood_lookup: Dictionary = {}
	var object_lookup: Dictionary = {}
	var raw_neighborhood_candidate_count: int = 0
	for seed_grid in seed_grids:
		var seed := Vector2i(seed_grid)
		seed_lookup[seed] = true
		object_lookup[seed] = true
		for candidate in _build_overlay_neighborhood_candidates(seed):
			raw_neighborhood_candidate_count += 1
			neighborhood_lookup[Vector2i(candidate)] = true

	var neighborhood_grids: Array[Vector2i] = _sort_grid_lookup_keys(neighborhood_lookup)
	var object_grids: Array[Vector2i] = _sort_grid_lookup_keys(object_lookup)
	var cliff_refresh_count: int = 0
	var wall_refresh_count: int = 0
	var object_refresh_count: int = 0

	for grid_position in neighborhood_grids:
		if _refresh_cliff_overlay_at(grid_position):
			cliff_refresh_count += 1
	for grid_position in neighborhood_grids:
		if _refresh_wall_overlay_at(grid_position):
			wall_refresh_count += 1
	for grid_position in object_grids:
		if _refresh_object_overlay_at(grid_position):
			object_refresh_count += 1

	_refresh_tile_property_overlay_for_grids(_sort_grid_lookup_keys(seed_lookup))
	_last_dirty_neighborhood_snapshot = {
		"seed_count": seed_lookup.size(),
		"seed_grids": _sort_grid_lookup_keys(seed_lookup),
		"neighborhood_grids": neighborhood_grids,
		"object_grids": object_grids,
		"raw_neighborhood_candidate_count": raw_neighborhood_candidate_count,
		"cliff_wall_candidate_count": neighborhood_grids.size(),
		"object_candidate_count": object_grids.size(),
		"duplicate_neighborhood_candidate_count": raw_neighborhood_candidate_count - neighborhood_grids.size(),
		"cliff_refresh_count": cliff_refresh_count,
		"wall_refresh_count": wall_refresh_count,
		"object_refresh_count": object_refresh_count,
	}
	_refresh_adjacency_debug_overlay_from_snapshot()


func _build_overlay_neighborhood_candidates(seed_grid: Vector2i) -> Array[Vector2i]:
	return [
		seed_grid,
		seed_grid + Vector2i(1, 0),
		seed_grid + Vector2i(-1, 0),
		seed_grid + Vector2i(0, 1),
		seed_grid + Vector2i(0, -1),
	]


func _sort_grid_lookup_keys(lookup: Dictionary) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for grid_variant in lookup.keys():
		result.append(Vector2i(grid_variant))
	result.sort_custom(Callable(self, "_compare_grid_positions"))
	return result


func _compare_grid_positions(a: Vector2i, b: Vector2i) -> bool:
	if a.y == b.y:
		return a.x < b.x
	return a.y < b.y


func _rebuild_all_cliff_overlays() -> void:
	_clear_cliff_overlays()
	if _terrain_map_data == null:
		return

	for tile_data in _terrain_map_data.call("get_tiles"):
		if int(tile_data.height_level) > 0 and not _is_object_type(tile_data):
			_create_cliff_overlays_for_tile(tile_data)


func _update_cliff_overlays_around(grid_position: Vector2i) -> void:
	var positions_to_update: Array[Vector2i] = _build_overlay_neighborhood_candidates(grid_position)

	for pos in positions_to_update:
		_refresh_cliff_overlay_at(pos)


func _refresh_cliff_overlay_at(grid_position: Vector2i) -> bool:
	_remove_cliff_overlays_at(grid_position)
	if _terrain_map_data == null:
		return false
	var tile_data = _terrain_map_data.call("get_tile_at_grid", grid_position)
	if tile_data != null and int(tile_data.height_level) > 0 and not _is_object_type(tile_data):
		_create_cliff_overlays_for_tile(tile_data)
		return true
	return false


func _create_cliff_overlays_for_tile(tile_data) -> void:
	if _uses_explicit_hex_terrain(): return
	if tile_data == null or _terrain_map_data == null:
		return

	var cliff_container := get_node_or_null("CliffContainer") as Node2D
	if cliff_container == null:
		return

	var my_height: int = int(tile_data.height_level)
	var grid_pos: Vector2i = tile_data.grid_position
	var current_edge_type: String = String(tile_data.edge_type)
	if current_edge_type == TERRAIN_TILE_DATA_SCRIPT.EDGE_NONE:
		return
	var is_slope: bool = current_edge_type == TERRAIN_TILE_DATA_SCRIPT.EDGE_SLOPE
	var overlays: Array[Sprite2D] = []

	# Grid neighbor direction → cliff texture mapping:
	# (+1, 0) = SE,  (-1, 0) = NW,  (0, +1) = SW,  (0, -1) = NE
	var cliff_edge_dirs: Array[Vector2i] = []
	for offset in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var neighbor = _terrain_map_data.call("get_tile_at_grid", grid_pos + offset)
		var neighbor_height: int = int(neighbor.height_level) if neighbor != null else 0
		if neighbor_height < my_height and not _is_object_type(neighbor):
			cliff_edge_dirs.append(offset)

	# Step 1: detect corners - pairs of adjacent exposed edges
	# Corner pieces REPLACE the two straight cliff panels they connect
	# Note: Kenney names corners by inner curve direction, so we swap:
	# SE↔NW and SW↔NE (same fix as wall corners)
	var corner_map: Array = [
		[Vector2i(1, 0), Vector2i(0, 1), _get_common_texture("cliff_corner_ne")],
		[Vector2i(1, 0), Vector2i(0, -1), _get_common_texture("cliff_corner_nw")],
		[Vector2i(-1, 0), Vector2i(0, 1), _get_common_texture("cliff_corner_se")],
		[Vector2i(-1, 0), Vector2i(0, -1), _get_common_texture("cliff_corner_sw")],
	]

	var edges_consumed_by_corners: Array[Vector2i] = []

	for corner_entry in corner_map:
		var dir_a: Vector2i = corner_entry[0]
		var dir_b: Vector2i = corner_entry[1]
		var corner_texture: Texture2D = corner_entry[2]
		if cliff_edge_dirs.has(dir_a) and cliff_edge_dirs.has(dir_b):
			var corner_sprite := Sprite2D.new()
			corner_sprite.texture = corner_texture
			corner_sprite.centered = false
			corner_sprite.z_index = -14
			corner_sprite.position = tile_data.world_position - KENNEY_DIAMOND_CENTER
			cliff_container.add_child(corner_sprite)
			overlays.append(corner_sprite)
			if not edges_consumed_by_corners.has(dir_a):
				edges_consumed_by_corners.append(dir_a)
			if not edges_consumed_by_corners.has(dir_b):
				edges_consumed_by_corners.append(dir_b)

	# Step 2: render straight panels only for edges NOT consumed by corners
	# Use terrain_side_* for slopes, terrain_sideCliff_* for cliffs
	var edge_texture_map: Dictionary
	if is_slope:
		edge_texture_map = {
			Vector2i(1, 0): _get_common_texture("slope_se"),
			Vector2i(-1, 0): _get_common_texture("slope_nw"),
			Vector2i(0, 1): _get_common_texture("slope_sw"),
			Vector2i(0, -1): _get_common_texture("slope_ne"),
		}
	else:
		edge_texture_map = {
			Vector2i(1, 0): _get_common_texture("cliff_se"),
			Vector2i(-1, 0): _get_common_texture("cliff_nw"),
			Vector2i(0, 1): _get_common_texture("cliff_sw"),
			Vector2i(0, -1): _get_common_texture("cliff_ne"),
		}

	for edge_dir in cliff_edge_dirs:
		if edges_consumed_by_corners.has(edge_dir):
			continue
		var edge_texture: Texture2D = edge_texture_map[edge_dir]
		var edge_sprite := Sprite2D.new()
		edge_sprite.texture = edge_texture
		edge_sprite.centered = false
		edge_sprite.z_index = -15
		edge_sprite.position = tile_data.world_position - KENNEY_DIAMOND_CENTER
		cliff_container.add_child(edge_sprite)
		overlays.append(edge_sprite)

	if not overlays.is_empty():
		_cliff_sprites_by_grid[grid_pos] = overlays


func _remove_cliff_overlays_at(grid_position: Vector2i) -> void:
	if not _cliff_sprites_by_grid.has(grid_position):
		return

	var overlays: Array = _cliff_sprites_by_grid[grid_position]
	for sprite in overlays:
		if sprite != null and is_instance_valid(sprite):
			sprite.queue_free()

	_cliff_sprites_by_grid.erase(grid_position)


func _clear_cliff_overlays() -> void:
	var cliff_container := get_node_or_null("CliffContainer") as Node2D
	if cliff_container != null:
		for child in cliff_container.get_children():
			child.queue_free()

	_cliff_sprites_by_grid.clear()


# --- Wall Overlay System ---

func _is_object_type(tile_data) -> bool:
	if _terrain_renderer == null:
		return false
	return _terrain_renderer.is_object_type(tile_data)


func _rebuild_all_wall_overlays() -> void:
	_clear_wall_overlays()
	if _terrain_map_data == null:
		return

	for tile_data in _terrain_map_data.call("get_tiles"):
		if _is_object_type(tile_data):
			_create_wall_overlays_for_tile(tile_data)


func _update_wall_overlays_around(grid_position: Vector2i) -> void:
	var positions_to_update: Array[Vector2i] = _build_overlay_neighborhood_candidates(grid_position)

	for pos in positions_to_update:
		_refresh_wall_overlay_at(pos)


func _refresh_wall_overlay_at(grid_position: Vector2i) -> bool:
	_remove_wall_overlays_at(grid_position)
	if _terrain_map_data == null:
		return false
	var tile_data = _terrain_map_data.call("get_tile_at_grid", grid_position)
	if tile_data != null and _is_object_type(tile_data):
		_create_wall_overlays_for_tile(tile_data)
		return true
	return false


func _create_wall_overlays_for_tile(tile_data) -> void:
	if tile_data == null or _terrain_map_data == null:
		return

	var wall_container := get_node_or_null("WallContainer") as Node2D
	if wall_container == null:
		return

	var grid_pos: Vector2i = tile_data.grid_position
	var type_id: String = String(tile_data.type_id) if tile_data.type_id is String else ""

	var texture: Texture2D = null
	var pos_offset := Vector2.ZERO

	# Use type_id to determine texture and offset directly
	match type_id:
		"wall_straight_se":
			texture = _get_common_texture("wall_ne")
		"wall_straight_sw":
			texture = _get_common_texture("wall_se")
		"wall_straight_ne":
			texture = _get_common_texture("wall_nw")
		"wall_straight_nw":
			texture = _get_common_texture("wall_sw")
		"wall_corner_se":
			texture = _get_common_texture("wall_corner_nw")
		"wall_corner_sw":
			texture = _get_common_texture("wall_corner_ne")
		"wall_corner_ne":
			texture = _get_common_texture("wall_corner_sw")
		"wall_corner_nw":
			texture = _get_common_texture("wall_corner_se")
		"cliff_straight_se":
			texture = _get_common_texture("cliff_se")
			pos_offset = Vector2(33, 24)
		"cliff_straight_sw":
			texture = _get_common_texture("cliff_sw")
			pos_offset = Vector2(33, 56)
		"cliff_straight_ne":
			texture = _get_common_texture("cliff_ne")
			pos_offset = Vector2(-31, 23)
		"cliff_straight_nw":
			texture = _get_common_texture("cliff_nw")
			pos_offset = Vector2(-32, 56)
		"cliff_corner_se":
			texture = _get_common_texture("cliff_corner_ne")
			pos_offset = Vector2(-64, 40)
		"cliff_corner_sw":
			texture = _get_common_texture("cliff_corner_se")
			pos_offset = Vector2(1, 7)
		"cliff_corner_ne":
			texture = _get_common_texture("cliff_corner_nw")
			pos_offset = Vector2(0, 73)
		"cliff_corner_nw":
			texture = _get_common_texture("cliff_corner_sw")
			pos_offset = Vector2(65, 40)
		"slope_se":
			texture = _get_common_texture("ramp_se")
			pos_offset = Vector2(0, 32)
		"slope_sw":
			texture = _get_common_texture("ramp_sw")
			pos_offset = Vector2(0, 32)
		"slope_ne":
			texture = _get_common_texture("ramp_ne")
			pos_offset = Vector2(0, 32)
		"slope_nw":
			texture = _get_common_texture("ramp_nw")
			pos_offset = Vector2(0, 32)
		"rock_small":
			texture = _get_common_texture("rock_small")
		"rock_large":
			texture = _get_common_texture("rock_large")
		_:
			if type_id.begins_with("station_wall"):
				texture = _get_common_texture("wall_sw")
			else:
				return

	if texture == null:
		return

	var sprite := Sprite2D.new()
	sprite.texture = texture
	sprite.centered = false
	sprite.z_index = 0
	sprite.position = tile_data.world_position - KENNEY_DIAMOND_CENTER + pos_offset
	wall_container.add_child(sprite)
	_wall_sprites_by_grid[grid_pos] = [sprite]


func _remove_wall_overlays_at(grid_position: Vector2i) -> void:
	if not _wall_sprites_by_grid.has(grid_position):
		return

	var overlays: Array = _wall_sprites_by_grid[grid_position]
	for sprite in overlays:
		if sprite != null and is_instance_valid(sprite):
			sprite.queue_free()

	_wall_sprites_by_grid.erase(grid_position)


func _clear_wall_overlays() -> void:
	var wall_container := get_node_or_null("WallContainer") as Node2D
	if wall_container != null:
		for child in wall_container.get_children():
			child.queue_free()

	_wall_sprites_by_grid.clear()


func _update_object_overlay_at(grid_position: Vector2i) -> bool:
	return _refresh_object_overlay_at(grid_position)


func _refresh_object_overlay_at(grid_position: Vector2i) -> bool:
	_remove_object_overlay_at(grid_position)
	if _terrain_map_data == null or _terrain_renderer == null:
		return false

	var tile_data = _terrain_map_data.call("get_tile_at_grid", grid_position)
	if tile_data == null:
		return false

	_terrain_renderer.set_tile_catalog(_tile_catalog)
	var texture: Texture2D = _terrain_renderer.resolve_object_texture(tile_data)
	if texture == null:
		return false

	var object_container := get_node_or_null("ObjectContainer") as Node2D
	if object_container == null:
		object_container = Node2D.new()
		object_container.name = "ObjectContainer"
		object_container.y_sort_enabled = true
		object_container.z_index = -12
		add_child(object_container)

	var sprite := Sprite2D.new()
	sprite.texture = texture
	sprite.centered = false
	sprite.z_index = 0
	sprite.position = tile_data.world_position - KENNEY_DIAMOND_CENTER
	object_container.add_child(sprite)
	_object_sprites_by_grid[grid_position] = [sprite]
	return true


func _remove_object_overlay_at(grid_position: Vector2i) -> void:
	if not _object_sprites_by_grid.has(grid_position):
		return

	var overlays: Array = _object_sprites_by_grid[grid_position]
	for sprite in overlays:
		if sprite != null and is_instance_valid(sprite):
			sprite.queue_free()

	_object_sprites_by_grid.erase(grid_position)


func _rebuild_grid_overlay() -> void:
	var grid_overlay := get_node_or_null("GridOverlay")
	if grid_overlay == null:
		return

	for child in grid_overlay.get_children():
		child.queue_free()

	if _terrain_map_data == null:
		return

	var tile_size: Dictionary = _terrain_map_data.call("get_tile_size")
	var half_w: float = float(tile_size.get("half_width", DEFAULT_HALF_TILE_WIDTH))
	var half_h: float = float(tile_size.get("half_height", DEFAULT_HALF_TILE_HEIGHT))

	# --- Compass labels at the four diamond corners ---
	var grid_size: Vector2i = _terrain_map_data.call("get_grid_size")
	var origin: Vector2 = _terrain_map_data.call("get_grid_origin")
	var max_x: int = grid_size.x - 1
	var max_y: int = grid_size.y - 1

	var north_pos: Vector2 = Vector2(
		origin.x + float(0 - 0) * half_w,
		origin.y + float(0 + 0) * half_h
	)
	var east_pos: Vector2 = Vector2(
		origin.x + float(max_x - 0) * half_w,
		origin.y + float(max_x + 0) * half_h
	)
	var south_pos: Vector2 = Vector2(
		origin.x + float(max_x - max_y) * half_w,
		origin.y + float(max_x + max_y) * half_h
	)
	var west_pos: Vector2 = Vector2(
		origin.x + float(0 - max_y) * half_w,
		origin.y + float(0 + max_y) * half_h
	)

	var compass_data: Array = [
		["N", north_pos + Vector2(0, -half_h * 3)],
		["O", east_pos + Vector2(half_w * 3, 0)],
		["S", south_pos + Vector2(0, half_h * 3)],
		["W", west_pos + Vector2(-half_w * 3, 0)],
	]

	for entry in compass_data:
		var lbl := Label.new()
		lbl.text = entry[0]
		lbl.add_theme_font_size_override("font_size", 80)
		lbl.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 0.5))
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.size = Vector2(160, 120)
		lbl.position = entry[1] - lbl.size * 0.5
		grid_overlay.add_child(lbl)


# --- Hover Preview ---

func _update_hover_preview(world_position: Vector2) -> void:
	if _height_tool_enabled and _uses_explicit_hex_terrain() and _get_primary_3d_view() != null:
		if _hover_preview != null: _hover_preview.hide()
		_update_explicit_height_preview(world_position)
		return
	_hide_explicit_height_preview()
	if _get_primary_3d_view() != null:
		_hide_hover_preview()
		return
	if _terrain_map_data == null or _terrain_registry == null:
		_hide_hover_preview()
		return

	var grid_pos: Vector2i = _terrain_registry.world_to_grid(world_position)
	if grid_pos == _hover_grid_position:
		return

	_hover_grid_position = grid_pos
	var tile_data = _terrain_map_data.call("get_tile_at_grid", grid_pos)
	if tile_data == null:
		_hide_hover_preview()
		return

	var preview_texture: Texture2D = _get_default_tile_texture()
	if not _selected_type_id.is_empty() and _tile_catalog != null:
		var type_texture: Texture2D = _tile_catalog.get_texture(_selected_type_id)
		if type_texture != null:
			preview_texture = type_texture

	if _hover_preview == null:
		_hover_preview = Sprite2D.new()
		_hover_preview.centered = false
		_hover_preview.z_index = 30
		add_child(_hover_preview)

	_hover_preview.texture = preview_texture
	var preview_scale: float = _placement_object_scale if _palette_type_uses_object_scale(_selected_type_id) else OBJECT_SCALE_DEFAULT
	_hover_preview.scale = Vector2.ONE * preview_scale
	_hover_preview.position = tile_data.world_position - (KENNEY_DIAMOND_CENTER * preview_scale)
	_hover_preview.modulate = Color(1.0, 1.0, 1.0, 0.4)
	_hover_preview.visible = true


func _hide_hover_preview() -> void:
	_hide_explicit_height_preview()
	_hover_grid_position = Vector2i(-1, -1)
	if _hover_preview != null:
		_hover_preview.visible = false


func _uses_explicit_hex_terrain() -> bool:
	return _terrain_map_data != null and _terrain_map_data.has_method("get_terrain_height_rules") \
		and _terrain_map_data.get_terrain_height_rules() == TERRAIN_TILE_DATA_SCRIPT.EXPLICIT_HEIGHT_RULES \
		and _terrain_map_data.get_grid_topology() == HEX_GRID_SCRIPT.TOPOLOGY_ID


func _ensure_explicit_ramp_controls() -> void:
	var host := get_node_or_null(OBJECT_PANEL_VBOX) as VBoxContainer
	if host == null or host.has_node("ExplicitRampControls"): return
	var panel := VBoxContainer.new(); panel.name = "ExplicitRampControls"; host.add_child(panel)
	var row := host.get_node_or_null("HeightRow")
	if row != null: host.move_child(panel, row.get_index() + 1)
	var title := Label.new(); title.text = "Hexfeld · Plateau und Rampe"; panel.add_child(title)
	var shape := OptionButton.new(); shape.name = "Shape"; shape.add_item("Plateau"); shape.add_item("Rampe"); panel.add_child(shape)
	shape.item_selected.connect(func(index: int): _ramp_brush_shape_chosen = true; _ramp_brush_enabled = index == 1; _refresh_explicit_ramp_controls())
	var direction := OptionButton.new(); direction.name = "Direction"
	for index in range(6): direction.add_item("Aufwärts D%d · %s" % [index, str(HEX_GRID_SCRIPT.DIRECTIONS[index])])
	panel.add_child(direction)
	direction.item_selected.connect(func(index: int): _ramp_brush_shape_chosen = true; _ramp_brush_direction = index; _queue_height_preview_refresh())
	var apply := Button.new(); apply.name = "Apply"; apply.text = "Auf Auswahl anwenden"; panel.add_child(apply)
	apply.pressed.connect(_apply_explicit_terrain_selection)
	var rotations := HBoxContainer.new(); panel.add_child(rotations)
	for delta in [-1, 1]:
		var rotate := Button.new(); rotate.name = "RotateLeft" if delta < 0 else "RotateRight"; rotate.text = "Auswahl −60°" if delta < 0 else "Auswahl +60°"; rotations.add_child(rotate)
		rotate.pressed.connect(_rotate_explicit_terrain_selection.bind(delta))
	var hint := Label.new(); hint.text = "Höhe = unteres Rampenende. Der Höhenpinsel nutzt Anheben, Absenken oder H=0 bis H=8. Beim Drehen der Auswahl bleibt jede untere Höhe erhalten."; hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; panel.add_child(hint)


func _refresh_explicit_ramp_controls() -> void:
	_queue_height_preview_refresh()
	_ensure_explicit_ramp_controls()
	var panel := get_node_or_null("UI/ObjectPanel/Scroll/VBox/ExplicitRampControls") as VBoxContainer
	if panel == null: return
	panel.visible = _uses_explicit_hex_terrain()
	if not panel.visible: return
	var blocked := _is_fixed_authored_layout()
	var selected = _get_selected_tile()
	if not _ramp_brush_shape_chosen and selected != null:
		_ramp_brush_enabled = selected.ramp_direction >= 0
		if _ramp_brush_enabled: _ramp_brush_direction = selected.ramp_direction
	var blocked_reason: String = FIXED_AUTHORED_LAYOUT_NOTICE
	var shape := panel.get_node("Shape") as OptionButton; shape.select(1 if _ramp_brush_enabled else 0); UI_LOCK_SCRIPT.set_locked(shape, blocked, blocked_reason)
	var direction := panel.get_node("Direction") as OptionButton; direction.select(_ramp_brush_direction)
	UI_LOCK_SCRIPT.set_locked(direction, blocked or not _ramp_brush_enabled, blocked_reason if blocked else "Nur bei der Form Rampe wählbar.")
	UI_LOCK_SCRIPT.set_locked(panel.get_node("Apply") as Button, blocked or selected == null, blocked_reason if blocked else "Nichts gewählt.")
	for child in panel.find_children("Rotate*", "Button", true, false): UI_LOCK_SCRIPT.set_locked(child, blocked or selected == null, blocked_reason if blocked else "Nichts gewählt.")


func _explicit_terrain_selection() -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	# ED5: Bei gewaehltem Gebaeude ist _selected_grids nur dessen Hervorhebung und das gewaehlte Feld nur sein Anker (bei
	# begehbaren Laeden ein freies Innenfeld). Keine Feldauswahl: Gelaendeaenderungen treffen dann gar kein Feld.
	if not _building_id_at_selected().is_empty():
		return result
	for grid in _selected_grids:
		if _terrain_map_data.get_tile_at_grid(Vector2i(grid)) != null: result.append(Vector2i(grid))
	if result.is_empty() and _get_selected_tile() != null: result.append(_get_selected_tile().grid_position)
	return result


func _apply_explicit_terrain_selection() -> void:
	if not _uses_explicit_hex_terrain() or _reject_fixed_authored_layout_edit(): return
	if _reject_building_selected_terrain_edit(): return
	var grids := _explicit_terrain_selection()
	var height := int(_get_height_spinbox().value)
	var patch := {"height_level": height, "ramp_direction": _ramp_brush_direction if _ramp_brush_enabled else -1}
	_apply_explicit_terrain_transaction(grids, patch, 0)


func _rotate_explicit_terrain_selection(delta: int) -> void:
	if not _uses_explicit_hex_terrain() or _reject_fixed_authored_layout_edit(): return
	if _reject_building_selected_terrain_edit(): return
	_apply_explicit_terrain_transaction(_explicit_terrain_selection(), {}, delta)


func _reject_building_selected_terrain_edit() -> bool:
	if _building_id_at_selected().is_empty():
		return false
	_building_feedback(BUILDING_SELECTED_TILE_NOTICE)
	_set_status_note(BUILDING_SELECTED_TILE_NOTICE)
	return true


func _apply_explicit_terrain_transaction(grids: Array[Vector2i], patch: Dictionary, rotation_delta: int) -> void:
	var owns_undo := _ensure_undo_transaction("hex_terrain_shape")
	var changed: Array[Vector2i] = []
	for grid in grids:
		var tile = _terrain_map_data.get_tile_at_grid(grid)
		if tile == null: continue
		var next := patch.duplicate()
		if rotation_delta != 0:
			if tile.ramp_direction < 0: continue
			next["ramp_direction"] = posmod(tile.ramp_direction + rotation_delta, 6)
		if _apply_tile_patch(tile, next): changed.append(grid)
	if changed.is_empty():
		if owns_undo: cancel_empty_undo_transaction()
		return
	_refresh_reconciled_height_edges(changed, TERRAIN_TILE_DATA_SCRIPT.EDGE_CLIFF)
	if owns_undo: commit_undo_transaction()
	_mark_dirty(true)
	_queue_editor_ui_refresh(EDITOR_UI_REFRESH_PROPERTIES | EDITOR_UI_REFRESH_TOOL_STATE)


func _capture_inverse_terrain_transaction(transaction: Dictionary) -> Dictionary:
	var result := {"action_name": transaction.get("action_name", "hex_terrain"), "tile_states": [], "selected_grids_before": _selected_grids.duplicate(), "selected_primary_before": _selected_grid_position}
	if transaction.has("wall_gate_before"):
		result["wall_gate_before"] = _capture_wall_gate_authoring(String(transaction.wall_gate_before.marker_id))
	var states: Array = transaction.get("tile_states", [])
	if states.is_empty() and transaction.has("tile_dict"): states = [{"grid_position": transaction.get("grid_position", Vector2i(-1,-1))}]
	for state in states:
		var grid: Vector2i = state.grid_position
		var tile = _terrain_map_data.get_tile_at_grid(grid)
		if tile != null: result.tile_states.append({"grid_position": grid, "tile_dict": tile.to_dict()})
	if transaction.has("extern_before") and _mission_scenario != null:
		result["extern_before"] = EXTERN_UNDO.capture(_terrain_map_data, _mission_scenario)
	if transaction.has("place_presentation_before"):
		result["place_presentation_before"] = _terrain_map_data.get_place_presentation()
		result["building_selection_before"] = _selected_grid_position
		result["building_selected_id_before"] = _building_id_at_selected()
	return result


## Alter Name, drei startbare Tests rufen ihn noch.
func _redo_explicit_terrain_change() -> void:
	_redo_last_change()


func _redo_last_change() -> void:
	if _reject_fixed_authored_layout_edit() or _redo_stack.is_empty() or _terrain_map_data == null: return
	var redo: Dictionary = _redo_stack.pop_back()
	_cancel_building_move() # Befund ED8: Wiederholen beendet jedes laufende Verschieben.
	var inverse := _capture_inverse_terrain_transaction(redo)
	var restored := _restore_tile_from_undo_state(redo)
	if restored.is_empty() and not redo.has("place_presentation_before"): return
	_undo_stack.append(inverse)
	while _undo_stack.size() > MAX_UNDO_STACK_SIZE: _undo_stack.pop_front()
	_last_undo_state = inverse
	if redo.has("building_selection_before"): _set_selected_grid_position(redo.building_selection_before)
	if _building_exists(String(redo.get("building_selected_id_before",""))): _select_building(String(redo.building_selected_id_before))
	_restore_explicit_terrain_selection(redo)
	for grid in restored: _refresh_tile_visual(_terrain_map_data.get_tile_at_grid(grid), false)
	if not restored.is_empty(): _refresh_dirty_visual_neighborhoods(restored)
	if redo.has("place_presentation_before"): _queue_3d_map_refresh()
	_mark_dirty(true)
	if not restored.is_empty(): _sync_external_object_properties() # reiner Gebaeudeplan aendert keine E2-Objekte
	_queue_editor_ui_refresh(EDITOR_UI_REFRESH_SELECTION | EDITOR_UI_REFRESH_PROPERTIES | EDITOR_UI_REFRESH_TOOL_STATE)


func _restore_explicit_terrain_selection(transaction: Dictionary) -> void:
	if not _uses_explicit_hex_terrain() or not transaction.has("selected_grids_before"): return
	_selected_grids.clear()
	for grid in transaction.selected_grids_before:
		if _terrain_map_data.get_tile_at_grid(Vector2i(grid)) != null: _selected_grids.append(Vector2i(grid))
	_selected_grid_position = transaction.get("selected_primary_before", Vector2i(-1,-1))
	_selected_building_id = ""
	_field_selection_active = true


func _hide_explicit_height_preview() -> void:
	if is_instance_valid(_height_preview): _height_preview.hide()


func _queue_height_preview_refresh() -> void:
	if _height_preview_has_world and _height_tool_enabled and _uses_explicit_hex_terrain() and not _is_pointer_over_control():
		_queue_hover_preview_update(_height_preview_world)


func _update_explicit_height_preview(world_position: Vector2) -> void:
	if not _height_tool_enabled or not _uses_explicit_hex_terrain() or _is_fixed_authored_layout() or _is_pointer_over_control():
		_hide_explicit_height_preview()
		return
	var view = _get_primary_3d_view()
	var root: Node3D = view.get("_world_root") if view != null else null
	var tile = _resolve_tile_at_world_position(world_position)
	if root == null or tile == null:
		_hide_explicit_height_preview()
		return
	_height_preview_world = world_position
	_height_preview_has_world = true
	var helper = load("res://scripts/editor/map_editor_height_preview.gd")
	if not is_instance_valid(_height_preview) or _height_preview.is_queued_for_deletion() or _height_preview.get_parent() != root:
		_height_preview = helper.new()
		_height_preview.name = "EditorHeightGhost"
		root.add_child(_height_preview)
	var planned: Dictionary = helper.plan(_terrain_map_data, Vector2i(tile.grid_position), _get_brush_radius(), _height_tool_mode, _height_tool_edge_type, _ramp_brush_shape_chosen, _ramp_brush_enabled, _ramp_brush_direction, Callable(self, "_height_blocked_grid"), _height_stroke_visited)
	_height_preview.call("show_plan", view, planned)


func _input(event: InputEvent) -> void:
	# Esc in drei Stufen (E3 S2). Der Editor liegt im Baum hinter dem Spielmenue-Autoload und bekommt _input deshalb zuerst.
	if event is InputEventKey and event.pressed and not event.echo and (event.keycode == KEY_ESCAPE or (event.keycode == KEY_NONE and event.physical_keycode == KEY_ESCAPE)):
		if _handle_escape_stages():
			get_viewport().set_input_as_handled()
			return
	# Observe before STOP controls consume input; never claim the GUI event.
	if not _height_tool_enabled or not _uses_explicit_hex_terrain(): return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed and _is_painting:
		commit_undo_transaction()
		_is_painting = false
		_height_stroke_visited.clear()
		_last_painted_grid = Vector2i(-1,-1)
		_hide_explicit_height_preview()
	if event is InputEventMouseMotion and is_instance_valid(_height_preview) and _height_preview.visible:
		call_deferred("_hide_height_preview_over_ui")


func _hide_height_preview_over_ui() -> void:
	if _is_pointer_over_control(): _hide_explicit_height_preview()

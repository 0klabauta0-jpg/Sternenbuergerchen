extends SceneTree
## Editor E1: Palette nach dem Aufraeumen, kopflos auf einer kleinen Hex-Karte.
## Ersetzt die weggefallenen Pruefungen (Editor-Licht, Kompass, Klippen ohne Rampenmodelle,
## Natur-Props: Mindestgroesse und Sitz auf der Feldoberseite) und prueft die neue Palette.
const EDITOR_SCENE: PackedScene = preload("res://scenes/editor/map_editor.tscn")
const MAP_DATA: GDScript = preload("res://scripts/terrain/terrain_map_data.gd")
const VIEW_SCRIPT: GDScript = preload("res://scripts/terrain/terrain_map_3d_view.gd")
const CATALOG: GDScript = preload("res://scripts/terrain/terrain_tile_catalog.gd")

const EXPECTED_GROUPS: PackedStringArray = [
	"terrain", "gelaende", "gebaeude", "space_station", "polisa", "bodenstationen", "deckung", "kisten_fracht", "nature_props", "einheiten_gegner", "auftrag",
]
const EXPECTED_NAMES: PackedStringArray = [
	"Boden", "Gelände", "Gebäude", "Station", "Polisa", "Bodenstationen", "Deckung", "Kisten und Fracht", "Natur", "Einheiten und Gegner", "Auftrag",
]
const FIXED_SOLID: String = "frontier_scene_solid"
const PREFS_SCRATCH: String = "user://map_editor_hex_palette_verifier_prefs.json"
## Mindestskalierung der Natur-Props (wie die alte Pruefung der Natur-Props-Reparatur).
const NATURE_MIN_SCALE: Dictionary = {
	"nature_tree_blocker": 1.0,
	"nature_rock_cover": 0.9,
	"nature_bush_cover": 0.85,
	"nature_cactus_cover": 0.84,
	"nature_deco_logs": 0.72,
}
const SURFACE_TOLERANCE: float = 0.12

# Aus der Palette entfernt (Eintrag und Dateien weg).
const REMOVED_IDS: PackedStringArray = [
	"crater_small_ne", "crater_small_nw", "crater_small_se", "crater_small_sw", "deko_barrel_ne",
	"deko_barrel_nw", "deko_barrel_se", "deko_barrel_sw", "deko_barrels_se", "deko_barrels_sw",
	"factory_building_b", "factory_building_c", "factory_building_e", "factory_building_f", "factory_building_g",
	"factory_building_h", "factory_building_i", "factory_building_j", "factory_building_k", "factory_building_l",
	"factory_building_m", "factory_building_n", "factory_building_o", "factory_building_p", "factory_building_q",
	"factory_building_r", "factory_building_s", "factory_building_t", "factory_catwalk_straight", "factory_chimney_basic",
	"factory_chimney_large", "factory_chimney_small", "factory_conveyor_corner", "factory_door", "factory_indicator_arrow",
	"fahrzeug_speeder_b_ne", "fahrzeug_speeder_b_nw", "fahrzeug_speeder_b_sw", "gebaeude_hangar_small_b_ne", "gebaeude_hangar_small_b_nw",
	"gebaeude_hangar_small_b_se", "gebaeude_hangar_small_b_sw", "gebaeude_structure_closed_ne", "gebaeude_structure_closed_nw", "gebaeude_structure_closed_se",
	"gebaeude_structure_closed_sw", "pipe_straight_ne", "pipe_straight_nw", "pipe_straight_se", "pipe_straight_sw",
	"plattform_center_ne", "plattform_center_nw", "plattform_center_se", "plattform_center_sw", "rail_ne",
	"rail_nw", "rail_se", "rail_sw", "spacekit_alien", "spacekit_astronaut_a",
	"spacekit_astronaut_b", "spacekit_bones", "spacekit_chimney", "spacekit_chimney_detailed", "spacekit_corridor",
	"spacekit_corridor_corner", "spacekit_corridor_corner_round", "spacekit_corridor_corner_round_window", "spacekit_corridor_cross", "spacekit_corridor_detailed",
	"spacekit_corridor_end", "spacekit_corridor_open", "spacekit_corridor_roof", "spacekit_corridor_wall", "spacekit_corridor_wall_corner",
	"spacekit_craft_cargo_a", "spacekit_craft_cargo_b", "spacekit_craft_miner", "spacekit_craft_racer", "spacekit_craft_speeder_a",
	"spacekit_craft_speeder_b", "spacekit_craft_speeder_c", "spacekit_craft_speeder_d", "spacekit_crater", "spacekit_crater_large",
	"spacekit_gate_complex", "spacekit_gate_simple", "spacekit_hangar_large_a", "spacekit_hangar_large_b", "spacekit_hangar_round_a",
	"spacekit_hangar_round_b", "spacekit_hangar_round_glass", "spacekit_hangar_small_a", "spacekit_hangar_small_b", "spacekit_machine_generator",
	"spacekit_machine_generator_large", "spacekit_machine_wireless_cable", "spacekit_monorail_track_corner_large", "spacekit_monorail_track_corner_small", "spacekit_monorail_track_slope",
	"spacekit_monorail_track_straight", "spacekit_monorail_track_support", "spacekit_monorail_track_support_corner", "spacekit_monorail_train_cargo", "spacekit_monorail_train_end",
	"spacekit_monorail_train_flat", "spacekit_monorail_train_front", "spacekit_monorail_train_passenger", "spacekit_pipe_corner_diagonal", "spacekit_pipe_corner_round",
	"spacekit_pipe_corner_round_large", "spacekit_pipe_entrance", "spacekit_pipe_open", "spacekit_pipe_ramp_large", "spacekit_pipe_ramp_small",
	"spacekit_pipe_ring", "spacekit_pipe_ring_high", "spacekit_pipe_ring_high_end", "spacekit_pipe_ring_support", "spacekit_pipe_support_high",
	"spacekit_pipe_support_low", "spacekit_platform_center", "spacekit_platform_corner", "spacekit_platform_corner_open", "spacekit_platform_corner_round",
	"spacekit_platform_end", "spacekit_platform_high", "spacekit_platform_large", "spacekit_platform_long", "spacekit_platform_low",
	"spacekit_platform_side", "spacekit_platform_small", "spacekit_platform_small_diagonal", "spacekit_platform_straight", "spacekit_rocket_base_a",
	"spacekit_rocket_base_b", "spacekit_rocket_fins_a", "spacekit_rocket_fins_b", "spacekit_rocket_fuel_a", "spacekit_rocket_fuel_b",
	"spacekit_rocket_sides_a", "spacekit_rocket_sides_b", "spacekit_rocket_top_a", "spacekit_rocket_top_b", "spacekit_stairs",
	"spacekit_stairs_corner", "spacekit_stairs_short", "spacekit_structure", "spacekit_structure_closed", "spacekit_structure_detailed",
	"spacekit_structure_diagonal", "spacekit_supports_high", "spacekit_supports_low", "spacekit_terrain", "spacekit_terrain_ramp",
	"spacekit_terrain_ramp_large", "spacekit_terrain_ramp_large_detailed", "spacekit_terrain_side", "spacekit_terrain_side_cliff", "spacekit_terrain_side_corner",
	"spacekit_terrain_side_corner_inner", "spacekit_terrain_side_end", "spacekit_weapon_gun", "spacekit_weapon_rifle", "station_set_balcony_rail_center",
	"station_set_balcony_rail_corner", "station_set_pipe", "station_set_pipe_bend", "station_set_pipe_bend_diagonal", "station_set_pipe_end",
	"station_set_pipe_end_colored", "station_set_pipe_ring", "station_set_pipe_ring_colored", "station_set_rail", "station_set_rail_narrow",
	"station_set_skip", "station_set_stairs", "station_set_stairs_corner", "station_set_stairs_corner_inner", "station_set_stairs_handrail",
	"station_set_stairs_handrail_single", "station_set_stairs_ramp", "station_set_stairs_small_center", "station_set_stairs_small_corner", "station_set_stairs_small_corner_inner",
	"station_set_stairs_small_edge", "station_set_stairs_small_edge_handrail", "station_set_stairs_small_edges", "station_set_stairs_small_edges_handrail", "station_set_structure",
	"station_set_structure_panel", "station_set_wall_banner", "station_set_wall_corner_banner", "station_set_wall_corner_round", "station_set_wall_corner_round_banner",
	"station_set_wall_door_banner", "station_set_wall_door_edge_banner", "station_set_wall_door_wide_banner", "station_set_wall_pillar", "station_set_wall_pillar_banner",
	"station_set_wall_window_banner", "station_set_wall_window_frame", "station_set_wall_window_shutters", "technik_generator_ne", "technik_generator_nw",
	"technik_generator_se", "technik_generator_sw", "technik_satellite_large_ne", "technik_satellite_large_nw", "technik_satellite_large_se",
	"technik_satellite_large_sw",
]

# Nur versteckt (Zeichen-/Pruefcode, Karten oder Werkzeuge nennen die id noch).
const HIDDEN_IDS: PackedStringArray = [
	"cliff_corner_ne", "cliff_corner_nw", "cliff_corner_se", "cliff_corner_sw", "cliff_straight_ne",
	"cliff_straight_nw", "cliff_straight_se", "cliff_straight_sw", "deko_barrels_nw", "factory_building_a",
	"factory_building_d", "factory_chimney_medium", "factory_conveyor", "factory_crane", "factory_detail_tank",
	"modular_corridor_wide", "modular_corridor_wide_corner", "modular_room_wide", "rock_large", "rock_small",
	"slope_ne", "slope_nw", "slope_se", "slope_sw", "spacekit_corridor_split",
	"spacekit_corridor_window", "spacekit_corridor_window_closed", "spacekit_machine_wireless", "spacekit_pipe_corner", "spacekit_pipe_cross",
	"spacekit_pipe_end", "spacekit_pipe_split", "spacekit_rail", "spacekit_rail_corner", "spacekit_rail_end",
	"spacekit_rail_middle", "spacekit_rock", "spacekit_rover", "spacekit_satellite_dish_large", "spacekit_turret_double",
	"spacekit_turret_single", "station_set_balcony_floor_center", "station_set_balcony_floor_corner", "station_set_balcony_rail", "station_set_door_double",
	"station_set_door_double_half", "station_set_wall_detail", "station_set_wall_door_edge", "station_set_wall_door_wide", "station_set_wall_switch",
	"station_set_wall_window", "wall_corner_ne", "wall_corner_nw", "wall_corner_se", "wall_corner_sw",
	"wall_straight_ne", "wall_straight_nw", "wall_straight_se", "wall_straight_sw",
]

var _passed: int = 0
var _failed: int = 0


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, label: String) -> void:
	if condition:
		_passed += 1
		print("PASS: ", label)
	else:
		_failed += 1
		print("FAIL: ", label)


func _run() -> void:
	_test_catalog()
	await _test_editor_palette()
	await _test_view_features()
	_test_cliff_models()
	await _test_nature_props()
	print("MAP_EDITOR_HEX_PALETTE passed=%d failed=%d" % [_passed, _failed])
	print("PASS" if _failed == 0 else "FAIL")
	quit(0 if _failed == 0 else 1)


func _visible_ids_of_group(catalog, group_id: String) -> PackedStringArray:
	var result: PackedStringArray = PackedStringArray()
	for entry in catalog.get_all_types():
		if String(entry.get("palette_group", "")) == group_id and bool(entry.get("palette_visible", true)) and String(entry.get("type_id", "")) != FIXED_SOLID:
			result.append(String(entry.get("type_id", "")))
	return result


func _test_catalog() -> void:
	var catalog = CATALOG.call("load_from_file")
	var group_ids: PackedStringArray = PackedStringArray()
	var group_names: PackedStringArray = PackedStringArray()
	for group in catalog.get_palette_groups():
		group_ids.append(String(group.get("group_id", "")))
		group_names.append(String(group.get("display_name", "")))
	_check(group_ids == EXPECTED_GROUPS, "Gruppen in der neuen Reihenfolge: %s" % ", ".join(group_ids))
	_check(group_names == EXPECTED_NAMES, "Anzeigenamen deutsch mit Umlauten: %s" % ", ".join(group_names))
	_check(REMOVED_IDS.size() == 211, "211 Eintraege aus der Palette entfernt (Liste)")
	var removed_left: int = 0
	for removed_id in REMOVED_IDS:
		if catalog.has_type(removed_id):
			removed_left += 1
	_check(removed_left == 0, "keine entfernte id mehr im Katalog (uebrig: %d)" % removed_left)
	var hidden_ok: int = 0
	for hidden_id in HIDDEN_IDS:
		var hidden_entry: Dictionary = catalog.get_type(hidden_id)
		if not hidden_entry.is_empty() and not bool(hidden_entry.get("palette_visible", true)):
			hidden_ok += 1
	_check(hidden_ok == HIDDEN_IDS.size(), "%d von %d versteckten Eintraegen vorhanden und unsichtbar" % [hidden_ok, HIDDEN_IDS.size()])
	var visible_count: int = 0
	var unknown_group: int = 0
	for entry in catalog.get_all_types():
		if not group_ids.has(String(entry.get("palette_group", ""))):
			unknown_group += 1
		if bool(entry.get("palette_visible", true)):
			visible_count += 1
	_check(unknown_group == 0, "jeder Eintrag liegt in einer der elf Gruppen")
	_check(visible_count == 164, "164 sichtbare Eintraege (123 aus E1 + 15 aus Editor E2 + 10 aus Editor E4 + 9 Tripo-Felsen 29.11. + 7 Polisa-Bausteine 01.12.), gezaehlt: %d" % visible_count)
	var wreck: Dictionary = catalog.get_type("resource_wreck_solid")
	var deck: Dictionary = catalog.get_type("glut_bridge_deck")
	_check(not wreck.is_empty() and bool(wreck.get("palette_visible", true)), "Wrack ist sichtbar im Katalog")
	_check(not deck.is_empty() and bool(deck.get("palette_visible", true)), "Brueckendeck ist sichtbar im Katalog")
	_check(catalog.is_object_layer_type("resource_wreck_solid") and catalog.is_object_layer_type("glut_bridge_deck"), "Wrack und Brueckendeck liegen auf der Objektebene wie in den Karten")
	var map_data = MAP_DATA.call("create_empty", "e1_catalog", Vector2i(3, 1), Vector2.ZERO, 64.0, 32.0, 3, "hex_axial_v1")
	var wreck_tile = map_data.call("get_tile_at_grid", Vector2i(0, 0))
	var deck_tile = map_data.call("get_tile_at_grid", Vector2i(1, 0))
	_check(catalog.apply_type_to_tile(wreck_tile, "resource_wreck_solid") and String(wreck_tile.object_type_id) == "resource_wreck_solid" and String(wreck_tile.type_id) == "ground_flat", "Wrack setzt nur die Objektebene")
	_check(not bool(wreck_tile.walkable) and bool(wreck_tile.blocks_los) and int(wreck_tile.cover_value) == 80 and int(wreck_tile.object_height) == 3, "Wrack: nicht begehbar, blockt Sicht, Deckung 80, Hoehe 3 (wie satellite_crash_site)")
	_check(catalog.apply_type_to_tile(deck_tile, "glut_bridge_deck") and String(deck_tile.object_type_id) == "glut_bridge_deck", "Brueckendeck setzt die Objektebene")
	_check(bool(deck_tile.walkable) and not bool(deck_tile.blocks_los) and int(deck_tile.cover_value) == 0, "Brueckendeck: begehbar, keine Sichtsperre (wie fortified_outpost)")
	var group_counts: Dictionary = {}
	for group_id in EXPECTED_GROUPS:
		group_counts[group_id] = _visible_ids_of_group(catalog, group_id).size()
	print("Gruppen sichtbar: ", JSON.stringify(group_counts))
	_check(int(group_counts.get("einheiten_gegner", -1)) == 1 and int(group_counts.get("auftrag", -1)) == 9, "Einheiten und Gegner (1) / Auftrag (9) sind von E2 gefuellt")


func _group_buttons(editor) -> PackedStringArray:
	var names: PackedStringArray = PackedStringArray()
	var root_container: Container = editor.call("_get_palette_groups_root")
	if root_container == null:
		return names
	for child in root_container.get_children():
		names.append(String(child.name).trim_prefix("PaletteGroup_"))
	return names


func _list_ids(editor) -> PackedStringArray:
	var ids: PackedStringArray = PackedStringArray()
	var list: ItemList = editor.call("_get_tile_type_list")
	for index in range(list.item_count):
		ids.append(String(list.get_item_metadata(index)))
	return ids


func _test_editor_palette() -> void:
	var catalog = CATALOG.call("load_from_file")
	var editor = EDITOR_SCENE.instantiate()
	editor.set("_palette_authoring_preferences_path", PREFS_SCRATCH)
	root.add_child(editor)
	for _i in range(6):
		await process_frame
	editor.call("_create_new_map", Vector2i(8, 8))
	for _i in range(6):
		await process_frame
	var map_data = editor.get("_terrain_map_data")
	_check(map_data != null and String(map_data.get_grid_topology()) == "hex_axial_v1", "Editor startet und legt eine Hex-Karte an")
	# Alle
	editor.call("_on_palette_group_button_pressed", "all")
	await process_frame
	var all_ids: PackedStringArray = _list_ids(editor)
	var expected_all: int = 0
	for group_id in EXPECTED_GROUPS:
		expected_all += _visible_ids_of_group(catalog, group_id).size()
	_check(all_ids.size() == expected_all, "Gruppe Alle zeigt %d Eintraege (erwartet %d)" % [all_ids.size(), expected_all])
	var bad_visible: int = 0
	for type_id in all_ids:
		if REMOVED_IDS.has(type_id) or HIDDEN_IDS.has(type_id):
			bad_visible += 1
		var entry: Dictionary = catalog.get_type(type_id)
		if entry.is_empty() or not bool(entry.get("palette_visible", true)):
			bad_visible += 1
	_check(bad_visible == 0, "Palette zeigt nur im Katalog sichtbare Eintraege, keine entfernte/versteckte id")
	_check(all_ids.has("resource_wreck_solid") and all_ids.has("glut_bridge_deck"), "Wrack und Brueckendeck stehen in der Palette")
	# Knoepfe: Alle + nicht leere Gruppen in der neuen Reihenfolge, kein Knopf fuer leere Gruppen
	var expected_buttons: PackedStringArray = PackedStringArray(["all"])
	for group_id in EXPECTED_GROUPS:
		if _visible_ids_of_group(catalog, group_id).size() > 0:
			expected_buttons.append(group_id)
	var buttons: PackedStringArray = _group_buttons(editor)
	_check(buttons == expected_buttons, "Gruppenknoepfe in Reihenfolge: %s" % ", ".join(buttons))
	_check(buttons.has("einheiten_gegner") and buttons.has("auftrag"), "gefuellte E2-Gruppen haben einen Knopf")
	for group_id in expected_buttons:
		if group_id == "all":
			continue
		editor.call("_on_palette_group_button_pressed", group_id)
		await process_frame
		var shown: PackedStringArray = _list_ids(editor)
		var want: PackedStringArray = _visible_ids_of_group(catalog, group_id)
		var same: bool = shown.size() == want.size()
		for type_id in want:
			same = same and shown.has(type_id)
		_check(same and shown.size() > 0, "Gruppe %s zeigt genau ihre %d sichtbaren Eintraege" % [group_id, want.size()])
	# gespeicherte Einstellungen mit verschwundener und versteckter id
	var prefs := {
		"schema": String(Dictionary(editor.get_script().get_script_constant_map()).get("PALETTE_AUTHORING_PREFERENCES_SCHEMA", "")),
		"favorite_type_ids": ["technik_generator_se", "wall_straight_se", "glut_sandstone_04", "gibt_es_nicht", "resource_wreck_solid"],
		"recent_type_ids": ["spacekit_pipe_cross", "station_wall", "kenney_weg"],
		"asset_scale_overrides": {"technik_generator_se": 1.2, "glut_sandstone_04": 1.1},
		"asset_rotation_overrides": {"deko_barrel_se": 90.0},
	}
	var file := FileAccess.open(PREFS_SCRATCH, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(prefs))
		file.close()
	var loaded: bool = bool(editor.call("_load_palette_authoring_preferences"))
	var favorites: PackedStringArray = editor.get("_palette_favorite_type_ids")
	_check(loaded, "gespeicherte Einstellungen mit alten ids lassen sich laden")
	_check(not favorites.has("technik_generator_se") and not favorites.has("gibt_es_nicht") and favorites.has("glut_sandstone_04") and favorites.has("resource_wreck_solid"), "verschwundene ids fliegen aus den Favoriten, bekannte bleiben")
	_check(not Dictionary(editor.get("_palette_asset_scale_overrides")).has("technik_generator_se"), "Skalierungsvorgabe fuer entfernte id wird verworfen")
	editor.call("set_palette_favorites_filter_enabled", true)
	await process_frame
	var fav_ids: PackedStringArray = _list_ids(editor)
	_check(not fav_ids.has("wall_straight_se") and not fav_ids.has("spacekit_pipe_cross"), "versteckte Favoriten erscheinen nicht in der Palette")
	editor.call("set_palette_favorites_filter_enabled", false)
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PREFS_SCRATCH))
	editor.set_meta("e1_checked", true)
	editor.queue_free()
	await process_frame


func _test_view_features() -> void:
	var editor = EDITOR_SCENE.instantiate()
	editor.set("_palette_authoring_preferences_path", PREFS_SCRATCH)
	root.add_child(editor)
	for _i in range(6):
		await process_frame
	editor.call("_create_new_map", Vector2i(8, 8))
	for _i in range(10):
		await process_frame
	var view = editor.call("_get_primary_3d_view")
	_check(view != null, "Editor hat eine 3D-Hauptansicht")
	if view != null:
		var lights: Array = view.find_children("*", "DirectionalLight3D", true, false)
		var shadow_light: bool = false
		for light in lights:
			shadow_light = shadow_light or (bool(light.shadow_enabled) and float(light.light_energy) > 0.0)
		var snapshot: Dictionary = Dictionary(view.call("get_render_snapshot"))
		var light_snapshot: Dictionary = Dictionary(snapshot.get("editor_light", {}))
		_check(shadow_light, "Editor-Licht: Richtungslicht mit Schatten und Energie > 0 (%d Lichter)" % lights.size())
		_check(bool(light_snapshot.get("shadow_enabled", false)) and float(light_snapshot.get("energy", 0.0)) > 0.0 and float(light_snapshot.get("ambient_light_energy", 0.0)) > 0.0, "Editor-Licht: Schnappschuss meldet Schatten, Energie und Umgebungslicht")
	var overlay: Node = editor.get_node_or_null("GridOverlay")
	var letters: PackedStringArray = PackedStringArray()
	if overlay != null:
		for child in overlay.get_children():
			if child is Label and ["N", "O", "S", "W"].has(String(child.text)):
				letters.append(String(child.text))
	# Auf Hex-Karten zeichnet der Editor die alte 2D-Kompassschrift nicht mehr (GridOverlay bleibt leer);
	# Kompassbuchstaben kommen dort aus Markern corner_north/east/south/west. Nur Messwert, kein Urteil.
	print("MESS Kompass 2D-Overlay: %d Buchstaben (%s)" % [letters.size(), ",".join(letters)])
	# 3D-Kompassmarker auf einer eigenen Hex-Karte
	var map_data = MAP_DATA.call("create_empty", "e1_compass", Vector2i(6, 6), Vector2.ZERO, 64.0, 32.0, 3, "hex_axial_v1")
	map_data.call("set_marker", "corner_north", "rally_point", Vector2(0, -200), {"name": "N"})
	var compass_view = VIEW_SCRIPT.new()
	root.add_child(compass_view)
	compass_view.call("configure_from_map", map_data)
	for _i in range(8):
		await process_frame
	var compass_snapshot: Dictionary = Dictionary(compass_view.call("get_render_snapshot"))
	_check(int(compass_snapshot.get("compass_marker_count", 0)) >= 1, "Kompass: 3D-Ansicht zeichnet den Marker corner_north (%d)" % int(compass_snapshot.get("compass_marker_count", 0)))
	compass_view.queue_free()
	editor.queue_free()
	await process_frame


func _test_cliff_models() -> void:
	var view = VIEW_SCRIPT.new()
	var cliff_ok: bool = true
	var slope_ok: bool = true
	var checked: int = 0
	for dir in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var cliff_id: String = String(view.call("_get_height_edge_visual_type_id", "cliff", dir))
		var slope_id: String = String(view.call("_get_height_edge_visual_type_id", "slope", dir))
		var cliff_path: String = String(view.call("_get_model_path_for_type", cliff_id)).to_lower()
		var slope_path: String = String(view.call("_get_model_path_for_type", slope_id)).to_lower()
		cliff_ok = cliff_ok and not cliff_path.is_empty() and not cliff_path.contains("ramp")
		slope_ok = slope_ok and slope_path.contains("ramp")
		checked += 1
	_check(checked == 4 and cliff_ok, "Klippen nutzen keine Rampenmodelle (Modellwahl fuer alle vier Richtungen)")
	_check(slope_ok, "Rampen nutzen Rampenmodelle")
	view.free()


func _test_nature_props() -> void:
	var map_data = MAP_DATA.call("create_empty", "e1_nature", Vector2i(8, 4), Vector2.ZERO, 64.0, 32.0, 3, "hex_axial_v1")
	map_data.call("set_tactical_grid_rules", "hex_tactical_v1")
	map_data.call("enable_explicit_hex_height_authoring")
	var catalog = CATALOG.call("load_from_file")
	var ids: Array = NATURE_MIN_SCALE.keys()
	for index in range(ids.size()):
		var tile = map_data.call("get_tile_at_grid", Vector2i(index, 1))
		_check(tile != null and catalog.apply_type_to_tile(tile, String(ids[index])), "Natur-Prop gesetzt: %s" % String(ids[index]))
	var view = VIEW_SCRIPT.new()
	root.add_child(view)
	view.call("configure_from_map", map_data)
	for _i in range(12):
		await process_frame
	var snapshot: Dictionary = Dictionary(view.call("get_render_snapshot"))
	var entries: Array = Array(snapshot.get("nature_prop_visual_entries", []))
	_check(entries.size() >= ids.size(), "3D-Ansicht meldet %d Natur-Prop-Darstellungen" % entries.size())
	for prop_id in ids:
		var entry: Dictionary = {}
		for candidate in entries:
			if String(candidate.get("object_type_id", "")) == String(prop_id) or String(candidate.get("visual_type_id", "")) == String(prop_id):
				entry = candidate
				break
		_check(not entry.is_empty(), "Natur-Prop wird gezeichnet: %s" % String(prop_id))
		if entry.is_empty():
			continue
		var scale: float = float(entry.get("scale", 0.0))
		var delta: float = float(entry.get("world_y", 99.0)) - float(entry.get("surface_y", 0.0))
		print("MESS ", prop_id, " scale=", scale, " world_y=", entry.get("world_y"), " surface_y=", entry.get("surface_y"), " delta=", delta)
		_check(scale >= float(NATURE_MIN_SCALE.get(prop_id, 0.0)) - 0.001, "Mindestgroesse %s: %.2f >= %.2f" % [String(prop_id), scale, float(NATURE_MIN_SCALE.get(prop_id, 0.0))])
		_check(absf(delta) <= SURFACE_TOLERANCE, "Prop sitzt auf der Feldoberseite %s: Abweichung %.3f" % [String(prop_id), delta])
	view.queue_free()
	await process_frame

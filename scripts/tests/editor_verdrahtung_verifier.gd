extends SceneTree
## Editor-Verdrahtung E2/E4 (28.11.2026), kopflos, echt ueber die Oberflaeche (Mausklicks und Tasten per push_input):
## Reiter, Kachel, Werkzeug Setzen, Klick auf die Karte; Eigenschaftsfeld; Rueckgaengig/Wiederholen mit Marker und Szenario;
## Speichern und Neuladen; Live-Test-Szene; Gebaeude (alle sieben ueber die Palette); E4-Anzeige.
## Auswahlfelder werden ueber select() + item_selected gestellt (das Popup eines OptionButton ist kopflos nicht bedienbar).
const EDITOR_SCENE: PackedScene = preload("res://scenes/editor/map_editor.tscn")
const BUILDING_AUTHORING: GDScript = preload("res://scripts/editor/building_layout_authoring.gd")
const MISSION_SCENARIO_DATA: GDScript = preload("res://scripts/mission/mission_scenario_data.gd")
const EXTERN_UNDO: GDScript = preload("res://scripts/editor/editor_extern_undo.gd")
const PREFS_SCRATCH: String = "user://editor_verdrahtung_verifier_prefs.json"
const MAP_SCRATCH: String = "user://editor_verdrahtung_verifier_map.json"
const SCENARIO_SCRATCH: String = "user://editor_verdrahtung_verifier_scenario.json"
const SCHEMA_PATH: String = "UI/ObjectPanel/Scroll/VBox/SchemaFields"
const SEVEN_BUILDINGS: Array = [
	"basis_home_pod_4k_01", "basis_lager_werkstatt_01", "basis_treibstofftank_01", "basis_frachtaufzug_01",
	"aussenposten_muellers_farm_01", "aussenposten_shady_lab_01", "aussenposten_templer_posten_01",
]

var _passed: int = 0
var _failed: int = 0


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, label: String) -> void:
	if condition:
		_passed += 1
		print("PASS: %s" % label)
	else:
		_failed += 1
		print("FAIL: %s" % label)


func _run() -> void:
	root.size = Vector2i(1920, 1080)
	root.content_scale_size = Vector2i(1920, 1080)
	await _check_crate_flow()
	await _check_group_flow()
	await _check_eraser_undo()
	await _check_single_marker_undo()
	await _check_overpaint_keeps_e2()
	await _check_group_panel_keeps_tactics()
	await _check_group_panel_loaded_order()
	await _check_buildings()
	await _check_panel_fit(Vector2i(1920, 1080))
	await _check_panel_fit(Vector2i(1280, 720))
	root.size = Vector2i(1920, 1080)
	root.content_scale_size = Vector2i(1920, 1080)
	print("EDITOR_VERDRAHTUNG passed=%d failed=%d" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


# --- Hilfen ---------------------------------------------------------------------------------------------------------

func _settle(frames: int = 6) -> void:
	for _i in range(frames):
		await process_frame


func _open_editor(grid_size: Vector2i):
	var editor = EDITOR_SCENE.instantiate()
	editor.set("_palette_authoring_preferences_path", PREFS_SCRATCH)
	root.add_child(editor)
	await _settle(8)
	editor.call("_create_new_map", grid_size)
	await _settle(8)
	editor.set("_current_map_path", MAP_SCRATCH) # nie in den echten Kartenordner schreiben
	editor.call("open_editor_window", "bauteile")
	await _settle(4)
	return editor


func _click_at(point: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = point
	motion.global_position = point
	root.push_input(motion)
	await _settle(2)
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = point
		event.global_position = point
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
		root.push_input(event)
		await process_frame
	await _settle(3)


func _press_key(keycode: Key, ctrl: bool = false) -> void:
	root.gui_release_focus()
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = keycode
		event.physical_keycode = keycode
		event.pressed = pressed
		event.ctrl_pressed = ctrl
		root.push_input(event)
		await process_frame
	await _settle(3)


func _map(editor):
	return editor.get("_terrain_map_data")


func _scenario(editor):
	return editor.get("_mission_scenario")


func _tile(editor, grid: Vector2i):
	return _map(editor).call("get_tile_at_grid", grid)


func _screen_of_tile(editor, grid: Vector2i) -> Vector2:
	var view = editor.call("_get_primary_3d_view")
	var tile = _tile(editor, grid)
	if view == null or tile == null:
		return Vector2(-1.0, -1.0)
	return Vector2(view.call("world_to_screen_position", tile.world_position))


func _points(editor) -> Array:
	return Array(Dictionary(_scenario(editor).get("vertical_slice")).get("interaction_points", []))


func _point(editor, interaction_id: String) -> Dictionary:
	for point_variant in _points(editor):
		if String(Dictionary(point_variant).get("interaction_id", "")) == interaction_id:
			return Dictionary(point_variant)
	return {}


func _group(editor, group_id: String) -> Dictionary:
	for group_variant in Array(_scenario(editor).get("enemy_groups")):
		if String(Dictionary(group_variant).get("group_id", "")) == group_id:
			return Dictionary(group_variant)
	return {}


func _option(editor, key: String) -> OptionButton:
	return editor.get_node_or_null("%s/SchemaRow_%s/SchemaInput_%s" % [SCHEMA_PATH, key, key]) as OptionButton


func _spin(editor, key: String) -> SpinBox:
	return editor.get_node_or_null("%s/SchemaRow_%s/SchemaInput_%s" % [SCHEMA_PATH, key, key]) as SpinBox


func _option_values(option: OptionButton) -> Array:
	var values: Array = []
	for index in range(option.item_count):
		values.append(str(option.get_item_metadata(index)))
	return values


func _option_value(option: OptionButton) -> String:
	return str(option.get_item_metadata(option.selected)) if option != null and option.selected >= 0 else ""


func _choose(option: OptionButton, value: String) -> bool:
	for index in range(option.item_count):
		if str(option.get_item_metadata(index)) == value:
			option.select(index)
			option.item_selected.emit(index)
			return true
	return false


func _click_tool(editor, tool_button: String) -> void:
	var button := editor.get_node("UI/ToolBar/Margin/HBox/ToolButton_%s" % tool_button) as Button
	await _click_at(button.get_global_rect().get_center())


## Reiter anklicken, Kachel in der Liste anklicken. Gibt zurueck, ob die Kachel jetzt gewaehlt ist.
func _pick_palette_type(editor, group_id: String, type_id: String) -> bool:
	var tab := editor.get_node_or_null("UI/PalettePanel/Margin/VBox/PaletteGroupTabs/PaletteGroup_%s" % group_id) as Button
	if tab == null:
		return false
	await _click_at(tab.get_global_rect().get_center())
	var list := editor.get_node("UI/PalettePanel/Margin/VBox/TileTypeList") as ItemList
	for index in range(list.item_count):
		if String(list.get_item_metadata(index)) != type_id:
			continue
		list.ensure_current_is_visible()
		var scroll: VScrollBar = list.get_v_scroll_bar()
		var rect: Rect2 = list.get_item_rect(index, false)
		if rect.position.y < 0.0 or rect.end.y > list.size.y:
			scroll.value = scroll.value + rect.position.y - 4.0
			await _settle(3)
			rect = list.get_item_rect(index, false)
		await _click_at(list.get_global_position() + rect.get_center())
		return String(editor.get("_selected_type_id")) == type_id
	return false


func _place_with_click(editor, grid: Vector2i) -> void:
	var screen: Vector2 = _screen_of_tile(editor, grid)
	await _click_at(screen)


# --- 1: Kiste -------------------------------------------------------------------------------------------------------

func _check_crate_flow() -> void:
	var editor = await _open_editor(Vector2i(24, 24))
	var grid := Vector2i(10, 10)
	_check(editor.call("_get_primary_3d_view") != null, "Karte hat eine 3D-Ansicht fuer Klicks")
	_check(await _pick_palette_type(editor, "kisten_fracht", "e2_kiste"), "Reiter 'Kisten und Fracht', Kiste in der Liste angeklickt")
	await _click_tool(editor, "setzen")
	_check(String(editor.call("_get_active_authoring_tool")) == "terrain_brush", "Werkzeug Setzen aktiv")
	_check(_screen_of_tile(editor, grid).x > 0.0, "Zielfeld (10,10) liegt im Bild: %s" % str(_screen_of_tile(editor, grid)))
	await _place_with_click(editor, grid)
	var tile = _tile(editor, grid)
	_check(String(tile.object_type_id) == "e2_kiste", "Klick auf die Karte setzt die Kiste (%s)" % String(tile.object_type_id))
	_check(_map(editor).call("has_marker", "e2_kiste_10_10"), "Marker e2_kiste_10_10 liegt in der Karte")
	_check(not _point(editor, "e2_crate_10_10").is_empty(), "Interaktionspunkt e2_crate_10_10 liegt im Szenario")
	var art := _option(editor, "art")
	var inhalt := _option(editor, "inhalt")
	_check(art != null and inhalt != null, "Eigenschaftsfeld zeigt Art und Inhalt")
	if art == null or inhalt == null:
		editor.queue_free()
		return
	_check(_option_value(art) == "fund" and _option_value(inhalt) == "zufall", "Standard: Art %s, Inhalt %s" % [_option_value(art), _option_value(inhalt)])
	var fund_values: Array = _option_values(inhalt)
	_check(_choose(art, "munition"), "Art 'Munition' gestellt")
	await _settle(4)
	inhalt = _option(editor, "inhalt")
	var ammo_values: Array = _option_values(inhalt)
	_check(ammo_values != fund_values and ammo_values.has("ammo_rifle") and not ammo_values.has("zufall"), "Inhaltsliste wechselt mit der Art: %s" % str(ammo_values))
	_check(ammo_values.has(_option_value(inhalt)), "Inhalt ist ein gueltiger Eintrag der neuen Liste (%s)" % _option_value(inhalt))
	var written_point: Dictionary = _point(editor, "e2_crate_10_10")
	_check(String(written_point.get("crate_kind", "")) == "munition", "Szenario traegt die neue Art (%s)" % String(written_point.get("crate_kind", "")))
	_check(bool(editor.get("_scenario_dirty")) and bool(editor.get("_dirty")), "Szenario und Karte als ungespeichert markiert")
	# Rueckgaengig der Wertaenderung
	await _press_key(KEY_Z, true)
	_check(String(_point(editor, "e2_crate_10_10").get("crate_kind", "")) == "fund", "Strg+Z nimmt die Wertaenderung zurueck (Szenario)")
	_check(_option_value(_option(editor, "art")) == "fund" and _option_values(_option(editor, "inhalt")) == fund_values, "Eigenschaftsfeld zeigt wieder Art Fund mit seiner Liste")
	# Rueckgaengig des Setzens
	await _press_key(KEY_Z, true)
	_check(String(_tile(editor, grid).object_type_id).is_empty(), "Strg+Z entfernt die Kiste von der Kachel")
	_check(not _map(editor).call("has_marker", "e2_kiste_10_10"), "... samt Marker")
	_check(_point(editor, "e2_crate_10_10").is_empty(), "... samt Interaktionspunkt")
	await _press_key(KEY_Y, true)
	_check(String(_tile(editor, grid).object_type_id) == "e2_kiste" and _map(editor).call("has_marker", "e2_kiste_10_10") and not _point(editor, "e2_crate_10_10").is_empty(), "Strg+Y bringt Kiste, Marker und Interaktionspunkt zurueck")
	await _press_key(KEY_Y, true)
	_check(String(_point(editor, "e2_crate_10_10").get("crate_kind", "")) == "munition", "zweites Strg+Y stellt die Art Munition wieder her")
	editor.queue_free()
	await process_frame


# --- 2: Gegnergruppe, Speichern, Laden, Live-Test, Posten --------------------------------------------------------------

func _check_group_flow() -> void:
	var editor = await _open_editor(Vector2i(24, 24))
	var crate_grid := Vector2i(6, 6)
	var group_grid := Vector2i(12, 10)
	await _pick_palette_type(editor, "kisten_fracht", "e2_kiste")
	await _click_tool(editor, "setzen")
	await _place_with_click(editor, crate_grid)
	_check(not _point(editor, "e2_crate_6_6").is_empty(), "Kiste fuer den Live-Test gesetzt")
	_check(await _pick_palette_type(editor, "einheiten_gegner", "e2_gegnergruppe"), "Reiter 'Einheiten und Gegner', Gegnergruppe gewaehlt")
	await _click_tool(editor, "setzen")
	await _place_with_click(editor, group_grid)
	_check(String(_tile(editor, group_grid).object_type_id) == "e2_gegnergruppe", "Gegnergruppe gesetzt")
	var group_id := "e2_gegner_12_10"
	var default_count: int = Array(_group(editor, group_id).get("enemy_ids", [])).size()
	var spin := _spin(editor, "zahl")
	_check(spin != null, "Eigenschaftsfeld zeigt die Zahl")
	if spin == null:
		editor.queue_free()
		return
	spin.value = 3.0
	await _settle(4)
	var three: int = Array(_group(editor, group_id).get("enemy_ids", [])).size()
	_check(three == 3, "Zahl 3 steht im Szenario (vorher %d, jetzt %d)" % [default_count, three])
	var wave_units: int = int(Dictionary(_scenario(editor).get("wave_config")).get("units_per_wave", 0))
	_check(wave_units >= 3, "wave_config zieht die Gesamtzahl nach (%d)" % wave_units)
	await _press_key(KEY_Z, true)
	_check(Array(_group(editor, group_id).get("enemy_ids", [])).size() == default_count, "Strg+Z stellt die alte Zahl her (%d)" % default_count)
	await _press_key(KEY_Y, true)
	_check(Array(_group(editor, group_id).get("enemy_ids", [])).size() == 3, "Strg+Y stellt die Zahl 3 wieder her")
	# Speichern ueber die Funktionen des Editors (der Pfad liegt unter user://)
	editor.call("_save_current_map")
	var save_error: int = int(editor.call("save_mission_scenario_from_editor", SCENARIO_SCRATCH))
	_check(save_error == OK and FileAccess.file_exists(MAP_SCRATCH) and FileAccess.file_exists(SCENARIO_SCRATCH), "Karte und Auftrag gespeichert (Fehler %d)" % save_error)
	# Anker bewusst kaputtmachen: der Abgleich vor dem Live-Test muss sie wieder anlegen
	var slice: Dictionary = Dictionary(_scenario(editor).get("vertical_slice")).duplicate(true)
	slice["interaction_points"] = []
	_scenario(editor).set("vertical_slice", slice)
	_map(editor).call("remove_marker", "e2_kiste_6_6")
	var live_scene = editor.call("create_live_test_scene_from_current_scenario")
	_check(live_scene != null, "Live-Test-Szene erzeugt")
	var scenario_path: String = String(live_scene.get_node("MissionSetup").get("scenario_file_path")) if live_scene != null else ""
	var live_scenario = MISSION_SCENARIO_DATA.call("load_from_file", scenario_path)
	var live_points: Array = Array(Dictionary(live_scenario.get("vertical_slice")).get("interaction_points", []))
	var has_crate: bool = false
	for point_variant in live_points:
		if String(Dictionary(point_variant).get("interaction_id", "")) == "e2_crate_6_6":
			has_crate = true
	var live_group_size: int = 0
	for group_variant in Array(live_scenario.get("enemy_groups")):
		if String(Dictionary(group_variant).get("group_id", "")) == group_id:
			live_group_size = Array(Dictionary(group_variant).get("enemy_ids", [])).size()
	_check(has_crate, "Live-Test: Kiste steht im Szenario (Abgleich vor dem Live-Test hat den Anker neu angelegt)")
	_check(live_group_size == 3, "Live-Test: Gegnergruppe mit 3 Gegnern steht im Szenario (%d)" % live_group_size)
	_check(_map(editor).call("has_marker", "e2_kiste_6_6"), "Abgleich hat den Kistenmarker neu angelegt")
	if live_scene != null:
		live_scene.free()
	editor.queue_free()
	await process_frame
	# Neu laden: die Werte sind da
	var reload = await _open_editor(Vector2i(8, 8))
	reload.set("_current_scenario_path", "")
	reload.call("_load_map", MAP_SCRATCH)
	await _settle(6)
	_check(reload.call("load_mission_scenario_for_editor", SCENARIO_SCRATCH), "Auftrag geladen")
	await _settle(6)
	_check(String(_tile(reload, group_grid).object_type_id) == "e2_gegnergruppe", "nach dem Laden steht die Gegnergruppe wieder auf der Karte")
	_check(Array(_group(reload, group_id).get("enemy_ids", [])).size() == 3, "nach dem Laden: Zahl 3 im Szenario")
	await _click_tool(reload, "auswaehlen")
	await _place_with_click(reload, group_grid)
	await _settle(6)
	_check(Vector2i(reload.get("_selected_grid_position")) == group_grid, "Werkzeug Auswaehlen: Klick waehlt die Gegnergruppe (nicht ihren Marker/Anker)")
	var reloaded_spin := _spin(reload, "zahl")
	var props: GDScript = load("res://scripts/editor/editor_object_properties.gd")
	print("MESS: nach dem Laden: gewaehlt %s, Spin %s, Werte %s, gebunden an dieses Szenario %s" % [str(reload.get("_selected_grid_position")), str(reloaded_spin.value) if reloaded_spin != null else "-", str(props.call("read_values", _tile(reload, group_grid))), str(props.call("is_bound_to", _map(reload), _scenario(reload)))])
	_check(reloaded_spin != null and int(reloaded_spin.value) == 3, "nach dem Laden zeigt das Eigenschaftsfeld die Zahl 3")
	_check(not _point(reload, "e2_crate_6_6").is_empty() and _map(reload).call("has_marker", "e2_kiste_6_6"), "nach dem Laden: Kiste mit Marker und Interaktionspunkt")
	reload.queue_free()
	await process_frame


# --- 3: Loeschen und Rueckgaengig ------------------------------------------------------------------------------------

func _check_eraser_undo() -> void:
	var editor = await _open_editor(Vector2i(24, 24))
	var grid := Vector2i(10, 10)
	await _pick_palette_type(editor, "kisten_fracht", "e2_kiste")
	await _click_tool(editor, "setzen")
	await _place_with_click(editor, grid)
	await _click_tool(editor, "auswaehlen")
	editor.call("_set_selected_grid_position", Vector2i(2, 2))
	await _place_with_click(editor, grid)
	_check(Vector2i(editor.get("_selected_grid_position")) == grid and _option(editor, "art") != null and String(editor.get("_selected_marker_id")).is_empty(), "Auswaehlen: Klick auf die Kiste waehlt die Kachel und zeigt Art/Inhalt (nicht den Marker)")
	await _click_tool(editor, "loeschen")
	await _place_with_click(editor, grid)
	_check(String(_tile(editor, grid).object_type_id).is_empty() and not _map(editor).call("has_marker", "e2_kiste_10_10") and _point(editor, "e2_crate_10_10").is_empty(), "Loeschen nimmt Kiste, Marker und Interaktionspunkt")
	await _press_key(KEY_Z, true)
	_check(String(_tile(editor, grid).object_type_id) == "e2_kiste" and _map(editor).call("has_marker", "e2_kiste_10_10") and not _point(editor, "e2_crate_10_10").is_empty(), "Strg+Z nach dem Loeschen bringt alles zurueck")
	# Ueberschreiben durch ein anderes Objekt raeumt den Anker auf
	await _pick_palette_type(editor, "kisten_fracht", "e2_bodenfund")
	await _click_tool(editor, "setzen")
	var other := Vector2i(10, 10)
	editor.set("_last_painted_grid", Vector2i(-1, -1))
	await _place_with_click(editor, other)
	_check(String(_tile(editor, other).object_type_id) == "e2_bodenfund" and _point(editor, "e2_crate_10_10").is_empty() and not _point(editor, "e2_loot_10_10").is_empty(), "Ueberschreiben mit Bodenfund tauscht den Anker")
	await _press_key(KEY_Z, true)
	_check(String(_tile(editor, other).object_type_id) == "e2_kiste" and not _point(editor, "e2_crate_10_10").is_empty() and _point(editor, "e2_loot_10_10").is_empty(), "Strg+Z stellt die Kiste samt Anker wieder her")
	editor.queue_free()
	await process_frame


# --- 3b: Kachel-Undo und einmalige Marker (Befund ED2, Code-Review 04.12.2026) --------------------------------------

func _paint_object(editor, type_id: String, grid: Vector2i) -> void:
	editor.call("set_palette_type_for_authoring", type_id)
	editor.set("_last_painted_grid", Vector2i(-1, -1))
	editor.call("_apply_brush_at_world_position", _tile(editor, grid).world_position)
	editor.call("commit_undo_transaction")
	await _settle(2)


func _marker_at(editor, marker_id: String) -> Vector2:
	return Vector2(_map(editor).call("get_marker_position", marker_id, Vector2(-9999.0, -9999.0)))


func _add_marker_with_tool(editor, marker_type: String) -> bool:
	var option: OptionButton = editor.call("_get_add_marker_type_option_button")
	if option == null:
		return false
	for index in range(option.item_count):
		if String(option.get_item_metadata(index)) == marker_type:
			option.select(index)
			return bool(editor.call("_add_marker_of_selected_type"))
	return false


func _check_single_marker_undo() -> void:
	var editor = await _open_editor(Vector2i(24, 24))
	_check(_scenario(editor) != null, "Nacharbeit 6: neue Karte hat sofort ein Szenario (Anker-Sicherung beim ersten E2-Objekt moeglich)")
	if _map(editor).call("has_marker", "spawn_alpha"):
		_map(editor).call("remove_marker", "spawn_alpha")
	# a) Pinselstrich, dann Landepunkt mit dem Marker-Werkzeug anlegen, dann Strg+Z fuer den Strich
	await _paint_object(editor, "station_container_wide", Vector2i(4, 4))
	_check(String(_tile(editor, Vector2i(4, 4)).object_type_id) == "station_container_wide", "ED2: Pinselstrich setzt ein Objekt")
	_check(await _add_marker_with_tool(editor, "spawn_alpha"), "ED2: Marker-Werkzeug legt 'Landepunkt Spieler' an")
	var tool_position: Vector2 = _marker_at(editor, "spawn_alpha")
	await _press_key(KEY_Z, true)
	_check(String(_tile(editor, Vector2i(4, 4)).object_type_id).is_empty(), "ED2: Strg+Z nimmt den Pinselstrich zurueck")
	_check(_map(editor).call("has_marker", "spawn_alpha") and _marker_at(editor, "spawn_alpha") == tool_position, "ED2: Strg+Z laesst den Werkzeug-Landepunkt stehen (%s)" % str(_marker_at(editor, "spawn_alpha")))
	# b) Pinselstrich, dann vorhandenen Landepunkt ziehen, dann Strg+Z
	await _paint_object(editor, "station_container_wide", Vector2i(6, 6))
	var drag_target: Vector2 = _tile(editor, Vector2i(14, 12)).world_position
	_check(bool(editor.call("_move_marker_to_world_position", "spawn_alpha", drag_target)), "ED2: Landepunkt mit dem Marker-Werkzeug gezogen")
	await _press_key(KEY_Z, true)
	_check(String(_tile(editor, Vector2i(6, 6)).object_type_id).is_empty() and _marker_at(editor, "spawn_alpha") == drag_target, "ED2: Strg+Z fuer den Strich laesst den gezogenen Landepunkt am neuen Ort (%s)" % str(_marker_at(editor, "spawn_alpha")))
	# c) Echter E2-Anker: ueber die Palette gesetzter Landepunkt folgt seiner Kachel
	var e2_grid := Vector2i(9, 9)
	await _paint_object(editor, "e2_marker_spawn_alpha", e2_grid)
	var e2_position: Vector2 = _tile(editor, e2_grid).world_position
	_check(String(_tile(editor, e2_grid).object_type_id) == "e2_marker_spawn_alpha" and _marker_at(editor, "spawn_alpha") == e2_position, "ED2: E2-Landepunkt gesetzt, Marker steht auf seiner Kachel")
	await _press_key(KEY_Z, true)
	_check(String(_tile(editor, e2_grid).object_type_id).is_empty() and _marker_at(editor, "spawn_alpha") == drag_target, "ED2: Strg+Z nimmt den E2-Landepunkt samt Markerumzug zurueck (%s)" % str(_marker_at(editor, "spawn_alpha")))
	await _press_key(KEY_Y, true)
	_check(String(_tile(editor, e2_grid).object_type_id) == "e2_marker_spawn_alpha" and _marker_at(editor, "spawn_alpha") == e2_position, "ED2: Strg+Y setzt E2-Landepunkt und Marker wieder")
	await _press_key(KEY_Z, true)
	_map(editor).call("remove_marker", "spawn_alpha")
	await _paint_object(editor, "e2_marker_spawn_alpha", e2_grid)
	_check(_map(editor).call("has_marker", "spawn_alpha"), "ED2: E2-Landepunkt ohne Vorgaenger legt den Marker an")
	await _press_key(KEY_Z, true)
	_check(String(_tile(editor, e2_grid).object_type_id).is_empty() and not _map(editor).call("has_marker", "spawn_alpha"), "ED2: Strg+Z entfernt den neu angelegten E2-Landepunkt samt Marker")
	# Nacharbeit 2: Ankermarker eines E2-Objekts laesst sich im Marker-Werkzeug weder versetzen noch loeschen.
	await _paint_object(editor, "e2_marker_spawn_alpha", e2_grid)
	_check(not _add_marker_with_tool(editor, "spawn_alpha") and String(editor.get("_selected_marker_id")) == "spawn_alpha", "Nacharbeit 2: 'hinzufuegen' waehlt den vorhandenen Ankermarker")
	var moved: bool = bool(editor.call("_move_marker_to_world_position", "spawn_alpha", _tile(editor, Vector2i(15, 15)).world_position))
	var feedback: String = String(editor.get("_marker_feedback_text"))
	print("INFO: Ankermarker nach Versetzversuch bei %s (Kachel %s)" % [str(_marker_at(editor, "spawn_alpha")), str(e2_position)])
	_check(not moved and _marker_at(editor, "spawn_alpha") == e2_position and feedback.contains("9,9") and feedback.contains("Objekt"), "Nacharbeit 2: Versetzen des Ankermarkers wird abgelehnt (%s)" % feedback)
	_check(not bool(editor.call("_delete_selected_marker")) and _map(editor).call("has_marker", "spawn_alpha"), "Nacharbeit 2: Loeschen des Ankermarkers wird abgelehnt (%s)" % String(editor.get("_marker_feedback_text")))
	await _paint_object(editor, "station_container_wide", Vector2i(3, 12))
	await _press_key(KEY_Z, true)
	_check(_marker_at(editor, "spawn_alpha") == e2_position, "Nacharbeit 2: Ankermarker bleibt nach fremdem Strg+Z auf seiner Kachel (%s)" % str(_marker_at(editor, "spawn_alpha")))
	# Nacharbeit 3: restore verlangt den Markerumfang ausdruecklich (kein stiller Standardwert).
	var restore_defaults: int = -1
	for method in EXTERN_UNDO.get_script_method_list():
		if String(method.get("name", "")) == "restore":
			restore_defaults = Array(method.get("default_args", [])).size()
	_check(restore_defaults == 0, "Nacharbeit 3: EXTERN_UNDO.restore hat keinen Standardwert fuer den Markerumfang (%d)" % restore_defaults)
	editor.queue_free()
	await process_frame


# --- 3c: Boden uebermalen laesst E2-Objekte stehen (Befund ED4, Code-Review 04.12.2026) ------------------------------

func _check_overpaint_keeps_e2() -> void:
	var editor = await _open_editor(Vector2i(24, 24))
	var props: GDScript = load("res://scripts/editor/editor_object_properties.gd")
	var group_grid := Vector2i(10, 10)
	var crate_grid := Vector2i(11, 10)
	var deco_grid := Vector2i(9, 10)
	await _paint_object(editor, "e2_gegnergruppe", group_grid)
	await _paint_object(editor, "e2_kiste", crate_grid)
	await _paint_object(editor, "station_container_wide", deco_grid)
	props.call("write_value", _tile(editor, group_grid), "zahl", 3)
	props.call("write_value", _tile(editor, crate_grid), "art", "munition")
	var group_before: Dictionary = _group(editor, "e2_gegner_10_10").duplicate(true)
	var crate_before: Dictionary = _point(editor, "e2_crate_11_10").duplicate(true)
	_check(Array(group_before.get("enemy_ids", [])).size() == 3 and String(crate_before.get("crate_kind", "")) == "munition", "ED4: Gegnergruppe (3) und Munitionskiste neben einer Deckung gesetzt")
	var brush: OptionButton = editor.call("_get_brush_size_option_button")
	brush.select(1)
	_check(int(editor.call("_get_brush_radius")) == 1, "ED4: Pinselgroesse 3x3")
	_check(bool(editor.call("set_palette_type_for_authoring", "ground_flat")), "ED4: Boden (ground_flat) gewaehlt")
	editor.set("_last_painted_grid", Vector2i(-1, -1))
	editor.call("_apply_brush_at_world_position", _tile(editor, group_grid).world_position)
	editor.call("commit_undo_transaction")
	await _settle(2)
	_check(String(_tile(editor, deco_grid).object_type_id) == "station_container_wide", "ED4: Deckung bleibt nach dem Uebermalen stehen")
	_check(String(_tile(editor, group_grid).object_type_id) == "e2_gegnergruppe" and String(_tile(editor, crate_grid).object_type_id) == "e2_kiste", "ED4: Gegnergruppe und Kiste bleiben auf ihren Kacheln")
	_check(_group(editor, "e2_gegner_10_10") == group_before, "ED4: Szenarioeintrag der Gruppe unveraendert (Zahl %d)" % Array(_group(editor, "e2_gegner_10_10").get("enemy_ids", [])).size())
	_check(_point(editor, "e2_crate_11_10") == crate_before and _map(editor).call("has_marker", "e2_kiste_11_10"), "ED4: Kiste behaelt Art Munition und Marker (%s)" % String(_point(editor, "e2_crate_11_10").get("crate_kind", "-")))
	await _press_key(KEY_Z, true)
	_check(String(_tile(editor, group_grid).object_type_id) == "e2_gegnergruppe" and _group(editor, "e2_gegner_10_10") == group_before and _point(editor, "e2_crate_11_10") == crate_before, "ED4: Strg+Z nach dem Uebermalen: Objekte und Szenario wie vorher")
	await _press_key(KEY_Y, true)
	_check(String(_tile(editor, group_grid).type_id) == "ground_flat" and _group(editor, "e2_gegner_10_10") == group_before and _point(editor, "e2_crate_11_10") == crate_before, "ED4: Strg+Y uebermalt wieder, Szenario bleibt")
	brush.select(0)
	# Nacharbeit 3: ein Strukturpinsel (Mauer) macht das Feld als Standort ungeeignet -> E2-Objekt geht samt Anker, Undo stellt alles her
	var wall_grid := Vector2i(14, 14)
	await _paint_object(editor, "e2_gegnergruppe", wall_grid)
	props.call("write_value", _tile(editor, wall_grid), "zahl", 4)
	var wall_group_before: Dictionary = _group(editor, "e2_gegner_14_14").duplicate(true)
	_check(Array(wall_group_before.get("enemy_ids", [])).size() == 4, "Nacharbeit 3: Gegnergruppe (4) fuer den Strukturpinsel gesetzt")
	await _paint_object(editor, "station_wall", wall_grid)
	_check(String(_tile(editor, wall_grid).type_id) == "station_wall", "Nacharbeit 3: Mauer liegt auf dem Feld")
	_check(String(_tile(editor, wall_grid).object_type_id).is_empty() and _group(editor, "e2_gegner_14_14").is_empty(), "Nacharbeit 3: Mauer entfernt Gegnergruppe samt Szenarioeintrag (Objekt '%s')" % String(_tile(editor, wall_grid).object_type_id))
	await _press_key(KEY_Z, true)
	_check(String(_tile(editor, wall_grid).object_type_id) == "e2_gegnergruppe" and _group(editor, "e2_gegner_14_14") == wall_group_before, "Nacharbeit 3: Strg+Z stellt Gruppe, Feld und Szenarioeintrag her")
	await _press_key(KEY_Y, true)
	_check(String(_tile(editor, wall_grid).type_id) == "station_wall" and _group(editor, "e2_gegner_14_14").is_empty(), "Nacharbeit 3: Strg+Y setzt die Mauer wieder und entfernt die Gruppe")
	editor.queue_free()
	await process_frame


# --- 3d: Bereich Gegnergruppen behaelt eigene Taktik (Befund ED3, Code-Review 04.12.2026) -----------------------------

func _check_group_panel_keeps_tactics() -> void:
	var editor = await _open_editor(Vector2i(24, 24))
	var scenario = _scenario(editor)
	var groups: Array = Array(scenario.get("enemy_groups")).duplicate(true)
	groups.append({"group_id": "ed3_sturm", "team_id": "team_bravo", "display_name": "Sturmtrupp", "spawn_position": Vector2(96.0, 96.0),
		"enemy_ids": ["ed3_sturm_01", "ed3_sturm_02", "ed3_sturm_03", "ed3_sturm_04"], "tactics": {"profile_id": "aggressive_push"}})
	scenario.set("enemy_groups", groups)
	var bindings: Array = Array(scenario.get("patrol_bindings")).duplicate(true)
	bindings.append({"binding_id": "ed3_route", "target_id": "ed3_sturm", "patrol_path_id": "ed3_weg", "mode": "pre_contact"})
	scenario.set("patrol_bindings", bindings)
	var finite_before: bool = bool(Dictionary(scenario.get("vertical_slice")).get("finite_enemy_roster", false))
	editor.call("_refresh_mission_authoring_controls")
	await _settle(2)
	var group_option: OptionButton = editor.call("_get_scenario_option_button", "E2GroupOption")
	var behavior: OptionButton = editor.call("_get_scenario_option_button", "E2GroupBehaviorOption")
	var spin: SpinBox = editor.call("_get_scenario_spinbox", "E2GroupCountSpinBox")
	_check(group_option != null and behavior != null and spin != null and _choose(group_option, "ed3_sturm"), "ED3: Bereich Gegnergruppen zeigt die Gruppe ed3_sturm")
	if group_option == null or behavior == null or spin == null:
		editor.queue_free()
		return
	await _settle(2)
	print("INFO: ED3 Verhalten angezeigt: %s, Zahl %d, endlicher Bestand vorher %s" % [_option_value(behavior), int(spin.value), str(finite_before)])
	_check(int(spin.value) == 4 and _option_value(behavior) != "wache", "ED3: eigenes Profil wird nicht als Wache angezeigt (%s)" % _option_value(behavior))
	spin.value = 5.0
	await _settle(2)
	var group: Dictionary = _group(editor, "ed3_sturm")
	var profile: String = String(Dictionary(group.get("tactics", {})).get("profile_id", ""))
	_check(Array(group.get("enemy_ids", [])).size() == 5, "ED3: Zahl 5 steht im Szenario")
	_check(profile == "aggressive_push", "ED3: Zahl aendern behaelt das Profil aggressive_push (%s)" % profile)
	_check(not group.has("armor_id"), "ED3: Zahl aendern setzt keine Ruestung (%s)" % str(group.get("armor_id", "-")))
	_check(bool(Dictionary(scenario.get("vertical_slice")).get("finite_enemy_roster", false)) == finite_before, "ED3: endlicher Bestand unveraendert (%s)" % str(Dictionary(scenario.get("vertical_slice")).get("finite_enemy_roster", false)))
	var kept_binding: bool = false
	for binding_variant in Array(scenario.get("patrol_bindings")):
		if String(Dictionary(binding_variant).get("target_id", "")) == "ed3_sturm" and String(Dictionary(binding_variant).get("patrol_path_id", "")) == "ed3_weg":
			kept_binding = true
	_check(kept_binding, "ED3: Streifenbindung der Gruppe bleibt")
	_check(String(group.get("display_name", "")) == "Sturmtrupp", "ED3: Name bleibt")
	behavior = editor.call("_get_scenario_option_button", "E2GroupBehaviorOption")
	_check(_choose(behavior, "wache"), "ED3: Verhalten 'Wache' ausdruecklich gewaehlt")
	await _settle(2)
	profile = String(Dictionary(_group(editor, "ed3_sturm").get("tactics", {})).get("profile_id", ""))
	_check(profile == "guard_hold", "ED3: geaendertes Verhalten setzt weiter das Editorprofil (%s)" % profile)
	editor.queue_free()
	await process_frame


# --- 3e: Nacharbeit ED3 mit geladenem (normalisiertem) Auftrag ------------------------------------------------------

const ORDER_SCRATCH: String = "user://editor_verdrahtung_verifier_ed3_order.json"


func _group_tactic(editor, group_id: String, key: String) -> String:
	return str(Dictionary(_group(editor, group_id).get("tactics", {})).get(key, "<fehlt>"))


func _select_group(editor, group_id: String) -> bool:
	var group_option: OptionButton = editor.call("_get_scenario_option_button", "E2GroupOption")
	var chosen: bool = group_option != null and _choose(group_option, group_id)
	await _settle(2)
	return chosen


func _bump_group_count(editor) -> void:
	var spin: SpinBox = editor.call("_get_scenario_spinbox", "E2GroupCountSpinBox")
	spin.value = spin.value + 1.0
	await _settle(2)


func _check_group_panel_loaded_order() -> void:
	var editor = await _open_editor(Vector2i(24, 24))
	_map(editor).call("set_patrol_path", "nb_weg", [_tile(editor, Vector2i(3, 3)).world_position, _tile(editor, Vector2i(8, 3)).world_position])
	editor.call("_save_current_map")
	var data: Dictionary = editor.call("get_current_mission_scenario_dict")
	data["map_file_path"] = MAP_SCRATCH
	var template: Dictionary = Dictionary(Array(data.get("enemy_groups", []))[0]).duplicate(true)
	var groups: Array = []
	var specs: Dictionary = {
		"nb_ohne": {"profile_id": "guard_hold"},
		"nb_sani": {"profile_id": "guard_hold", "weapon_id": "medictool"},
		"nb_sturm": {"profile_id": "aggressive_push"},
	}
	for group_id in specs:
		var group: Dictionary = template.duplicate(true)
		group["group_id"] = group_id
		group["display_name"] = group_id
		group["enemy_ids"] = [group_id + "_01", group_id + "_02"]
		group["tactics"] = specs[group_id]
		group.erase("armor_id")
		groups.append(group)
	data["enemy_groups"] = groups
	data["patrol_bindings"] = [{"binding_id": "nb_sturm_route", "target_id": "nb_sturm", "patrol_path_id": "nb_weg", "mode": "pre_contact"}]
	var file := FileAccess.open(ORDER_SCRATCH, FileAccess.WRITE)
	file.store_string(JSON.stringify(data))
	file = null
	_check(bool(editor.call("load_mission_scenario_for_editor", ORDER_SCRATCH)), "Nacharbeit 1: Auftrag mit drei Gruppen geladen (normalisiert)")
	await _settle(2)
	print("INFO: Nacharbeit 1 geladen: nb_ohne weapon_id='%s' heavy=%s, nb_sani weapon_id='%s'" % [_group_tactic(editor, "nb_ohne", "weapon_id"), _group_tactic(editor, "nb_ohne", "heavy_weapon_role"), _group_tactic(editor, "nb_sani", "weapon_id")])
	var weapon_option: OptionButton = editor.call("_get_scenario_option_button", "E2GroupWeaponOption")
	# Gruppe ohne Waffe: zweimal nur die Zahl aendern
	_check(await _select_group(editor, "nb_ohne"), "Nacharbeit 1: Gruppe ohne Waffe gewaehlt")
	var heavy_before: String = _group_tactic(editor, "nb_ohne", "heavy_weapon_role")
	await _bump_group_count(editor)
	await _bump_group_count(editor)
	_check(Array(_group(editor, "nb_ohne").get("enemy_ids", [])).size() == 4, "Nacharbeit 1: zwei Zahlaenderungen stehen im Auftrag")
	_check(_group_tactic(editor, "nb_ohne", "weapon_id") == "", "Nacharbeit 1: Gruppe ohne Waffe bleibt ohne Waffe ('%s')" % _group_tactic(editor, "nb_ohne", "weapon_id"))
	_check(_group_tactic(editor, "nb_ohne", "heavy_weapon_role") == heavy_before, "Nacharbeit 1: schwere Rolle unveraendert (%s)" % _group_tactic(editor, "nb_ohne", "heavy_weapon_role"))
	_check(not _group(editor, "nb_ohne").has("armor_id"), "Nacharbeit 1: keine Ruestung nach zwei Aenderungen")
	# Gueltige Waffe ausserhalb der Liste: eigener Eintrag, bleibt
	_check(await _select_group(editor, "nb_sani"), "Nacharbeit 1: Gruppe mit Sanitaetswerkzeug gewaehlt")
	weapon_option = editor.call("_get_scenario_option_button", "E2GroupWeaponOption")
	_check(_option_value(weapon_option) == "medictool", "Nacharbeit 1: Fenster zeigt die eigene Waffe (%s)" % _option_value(weapon_option))
	await _bump_group_count(editor)
	await _bump_group_count(editor)
	_check(_group_tactic(editor, "nb_sani", "weapon_id") == "medictool", "Nacharbeit 1: eigene Waffe bleibt nach zwei Aenderungen (%s)" % _group_tactic(editor, "nb_sani", "weapon_id"))
	# Ausdrueckliche Waffenwahl wirkt weiter
	weapon_option = editor.call("_get_scenario_option_button", "E2GroupWeaponOption")
	_check(_choose(weapon_option, "smg"), "Nacharbeit 1: Maschinenpistole gewaehlt")
	await _settle(2)
	_check(_group_tactic(editor, "nb_sani", "weapon_id") == "smg", "Nacharbeit 1: ausdrueckliche Waffenwahl wird geschrieben")
	# Nacharbeit 4: Streifenweg bei eigenem Profil gesperrt, keine Scheinaenderung
	_check(await _select_group(editor, "nb_sturm"), "Nacharbeit 4: Gruppe mit eigenem Profil gewaehlt")
	var patrol_option: OptionButton = editor.call("_get_scenario_option_button", "E2GroupPatrolOption")
	_check(patrol_option.disabled and not patrol_option.tooltip_text.is_empty(), "Nacharbeit 4: Streifenweg bei eigenem Profil gesperrt mit Hinweis (%s)" % patrol_option.tooltip_text)
	editor.set("_scenario_dirty", false)
	weapon_option = editor.call("_get_scenario_option_button", "E2GroupWeaponOption")
	_choose(weapon_option, _option_value(weapon_option))
	await _settle(2)
	var feedback: String = String(editor.get("_scenario_feedback_text"))
	_check(not bool(editor.get("_scenario_dirty")) and not feedback.contains("geändert"), "Nacharbeit 4: unveraenderte Auswahl meldet keine Aenderung (%s)" % feedback)
	# Nacharbeit 5: Eigenschaftsfeld einer E2-Gruppe mit eigenem Profil
	var tile_grid := Vector2i(5, 5)
	await _paint_object(editor, "e2_gegnergruppe", tile_grid)
	var all_groups: Array = Array(_scenario(editor).get("enemy_groups")).duplicate(true)
	for index in range(all_groups.size()):
		if String(Dictionary(all_groups[index]).get("group_id", "")) == "e2_gegner_5_5":
			var tactics: Dictionary = Dictionary(Dictionary(all_groups[index]).get("tactics", {})).duplicate(true)
			tactics["profile_id"] = "aggressive_push"
			all_groups[index]["tactics"] = tactics
	_scenario(editor).set("enemy_groups", all_groups)
	await _click_tool(editor, "auswaehlen")
	editor.call("_select_grid_with_selection_tool", tile_grid, false)
	await _settle(4)
	var verhalten := _option(editor, "verhalten")
	print("INFO: Nacharbeit 5: Eigenschaftsfeld zeigt Verhalten '%s'" % _option_value(verhalten))
	_check(verhalten != null and _option_value(verhalten) == "aggressive_push", "Nacharbeit 5: Eigenschaftsfeld zeigt das eigene Profil (%s)" % _option_value(verhalten))
	var props: GDScript = load("res://scripts/editor/editor_object_properties.gd")
	props.call("write_value", _tile(editor, tile_grid), "zahl", 4)
	_check(_group_tactic(editor, "e2_gegner_5_5", "profile_id") == "aggressive_push", "Nacharbeit 5: Zahl im Eigenschaftsfeld behaelt das eigene Profil (%s)" % _group_tactic(editor, "e2_gegner_5_5", "profile_id"))
	editor.queue_free()
	await process_frame


# --- 5: Eigenschaftsfeld bleibt im Panel, Objektzeile deutsch -------------------------------------------------------

const PANEL_ENGLISH: Array = ["frontier", "ensemble", "footprint", "solid", "scene", "station", "panel", "kit", "space", "box", "map",
	"tile", "floor", "wall", "door", "pipe", "road", "rock", "water", "ground", "object", "type", "scenario", "new"]


func _overflowing_children(editor) -> PackedStringArray:
	var panel := editor.get_node("UI/ObjectPanel") as Control
	var rect: Rect2 = panel.get_global_rect()
	var bad := PackedStringArray()
	var stack: Array = [editor.get_node("UI/ObjectPanel/Scroll/VBox")]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		for child in node.get_children():
			if child is Control and (child as Control).is_visible_in_tree():
				var control := child as Control
				var r: Rect2 = control.get_global_rect()
				if r.size.x > 0.0 and (r.position.x < rect.position.x - 1.0 or r.end.x > rect.end.x + 1.0):
					bad.append("%s [%s..%s] Panel [%s..%s]" % [str(control.name), str(snappedf(r.position.x, 0.1)), str(snappedf(r.end.x, 0.1)), str(snappedf(rect.position.x, 0.1)), str(snappedf(rect.end.x, 0.1))])
			stack.append(child)
	return bad


func _check_panel_fit(size: Vector2i) -> void:
	root.size = size
	root.content_scale_size = size
	await _settle(4)
	var editor = await _open_editor(Vector2i(32, 32))
	var kiste_grid := Vector2i(8, 8)
	var posten_grid := Vector2i(20, 20)
	for entry in [["e2_kiste", kiste_grid], ["aussenposten_templer_posten_01", posten_grid]]:
		var type_id: String = String(entry[0])
		var grid: Vector2i = entry[1]
		editor.call("set_palette_type_for_authoring", type_id)
		editor.call("set_authoring_tool", "terrain_brush")
		editor.set("_last_painted_grid", Vector2i(-1, -1))
		var tile = _tile(editor, grid)
		editor.call("_apply_brush_at_world_position", tile.world_position)
		await _settle(2)
		editor.call("set_authoring_tool", "select")
		editor.call("_set_selected_grid_position", grid)
		await _settle(6)
		var bad: PackedStringArray = _overflowing_children(editor)
		for line in bad:
			print("  UEBERLAUF: %s" % line)
		_check(bad.is_empty(), "%dx%d, %s gewaehlt: jedes sichtbare Kind des Eigenschaftsfelds liegt im Panel (%d ausserhalb)" % [size.x, size.y, type_id, bad.size()])
		var type_label := editor.get_node("UI/ObjectPanel/Scroll/VBox/TypeLabel") as Label
		var text: String = type_label.text
		var found := PackedStringArray()
		for word in text.to_lower().split(" ", false):
			var clean: String = String(word).strip_edges().trim_suffix(":").trim_suffix("|")
			if PANEL_ENGLISH.has(clean):
				found.append(clean)
		_check(found.is_empty(), "%dx%d, %s: Objektzeile ohne englische Woerter ('%s' %s)" % [size.x, size.y, type_id, text, str(found)])
		if type_id == "aussenposten_templer_posten_01":
			_check(text.contains("Templer-Posten"), "Gebaeude zeigt seinen Bauteilnamen ('%s')" % text)
	editor.queue_free()
	await process_frame


# --- 4: Gebaeude und E4-Anzeige -----------------------------------------------------------------------------------------

func _label_texts(editor) -> PackedStringArray:
	var texts := PackedStringArray()
	var box: Node = editor.get_node_or_null("UI/ObjectPanel/Scroll/VBox/BauteilInfo")
	if box != null and (box as Control).visible:
		for child in box.get_children():
			texts.append((child as Label).text)
	return texts


func _check_buildings() -> void:
	var editor = await _open_editor(Vector2i(80, 40))
	var placed: int = 0
	var spacing: int = 14
	var index: int = 0
	for building_id in SEVEN_BUILDINGS:
		_check(BUILDING_AUTHORING.supported(String(building_id)), "Gebaeude %s ist setzbar (supported)" % building_id)
		var grid := Vector2i(8 + (index % 5) * spacing, 8 + (index / 5) * 16)
		index += 1
		editor.call("set_palette_type_for_authoring", String(building_id))
		editor.call("set_authoring_tool", "terrain_brush")
		editor.set("_last_painted_grid", Vector2i(-1, -1))
		var tile = _tile(editor, grid)
		if tile == null:
			continue
		editor.call("_apply_brush_at_world_position", tile.world_position)
		await _settle(2)
		if not String(BUILDING_AUTHORING.id_at_grid(_map(editor), grid)).is_empty():
			placed += 1
	_check(placed == SEVEN_BUILDINGS.size(), "alle sieben Gebaeude lassen sich setzen (%d von 7)" % placed)
	# Templer-Posten ueber echte Klicks auf einer frischen Karte: Flaeche gesperrt, Anzeige im Eigenschaftsfeld
	editor.queue_free()
	await process_frame
	var posten_editor = await _open_editor(Vector2i(32, 32))
	var posten_grid := Vector2i(16, 16)
	_check(await _pick_palette_type(posten_editor, "gebaeude", "aussenposten_templer_posten_01"), "Reiter 'Gebaeude', Templer-Posten gewaehlt")
	await _click_tool(posten_editor, "setzen")
	await _place_with_click(posten_editor, posten_grid)
	var building_id: String = String(BUILDING_AUTHORING.id_at_grid(_map(posten_editor), posten_grid))
	_check(not building_id.is_empty(), "Klick setzt den Templer-Posten (%s)" % building_id)
	var blocked: int = 0
	for tile_variant in Array(_map(posten_editor).call("get_tiles")):
		if String(tile_variant.object_type_id) == "frontier_scene_solid" and not bool(tile_variant.walkable):
			blocked += 1
	_check(blocked > 1, "Die Flaeche des Templer-Postens ist gesperrt (%d Felder nicht begehbar)" % blocked)
	await _click_tool(posten_editor, "auswaehlen")
	await _place_with_click(posten_editor, posten_grid)
	await _settle(6)
	var lines: PackedStringArray = _label_texts(posten_editor)
	var joined: String = " | ".join(lines)
	_check(joined.contains("Dreiecke: 8 370 (Soll: –)"), "Eigenschaftsfeld: Dreiecke Ist/Soll (%s)" % joined)
	_check(joined.contains("Höhe: wirkt 11,0 m hoch"), "Eigenschaftsfeld: Hoehe in Metern")
	# Seit E4b (dc002cb35) sperren die Aussenposten auch im Einsatz.
	_check(joined.contains("Sperrt die Grundfläche (Editor und Spiel)"), "Eigenschaftsfeld: Sperr-Hinweis fuer Aussenposten")
	posten_editor.queue_free()
	await process_frame

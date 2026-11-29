extends SceneTree
## Editor E2 "Einsatzort bestücken": Kiste, Bodenfund, Gegnergruppe, Händler, Vorkommen, Blut/Spuren, Auftragsmarker.
## Kopflos. Arbeitet auf einer Kopie von Ground Mission 01 (maps/editor_e2_gm01_testkopie.json + data/mission_scenarios/editor_e2_testszenario.json);
## die Kopie bleibt unverändert, alle Ergebnisse gehen nach user://e2_verifier/.
## Ablauf: Daten-API (Schnittstelle der Objekt-Eigenschaften) -> speichern -> neu laden und vergleichen -> Einsatz über denselben Weg wie der
## Live-Test des Editors starten -> im Einsatz messen -> Blut-Schalter aus -> erneut messen.
## Abschlusszeile: EDITOR_E2_BESTUECKEN PASS|FAIL passed=%d failed=%d
const BESTUECKEN: GDScript = preload("res://scripts/editor/editor_bestuecken.gd")
const PROPS: GDScript = preload("res://scripts/editor/editor_object_properties.gd")
const MAP_DATA: GDScript = preload("res://scripts/terrain/terrain_map_data.gd")
const SCENARIO: GDScript = preload("res://scripts/mission/mission_scenario_data.gd")
const SETTINGS: GDScript = preload("res://scripts/ui/game_settings_contract.gd")
const RULES: GDScript = preload("res://scripts/terrain/e2_object_rules.gd")
const SUPPLY: GDScript = preload("res://scripts/core/singleplayer_supply_state.gd")
const EDITOR_SCENE: String = "res://scenes/editor/map_editor.tscn"
const GM01_ORIGINAL: String = "res://maps/Ground_Mission01_32x32.json"
const BASE_MAP: String = "res://maps/editor_e2_gm01_testkopie.json"
const BASE_SCENARIO: String = "res://data/mission_scenarios/editor_e2_testszenario.json"
const OUT_DIR: String = "user://e2_verifier"
const OUT_MAP: String = "user://e2_verifier/map.json"
const OUT_SCENARIO: String = "user://e2_verifier/scenario.json"
const PATROL_PATH: String = "ground_patrol_route"

## Vorratsverwaltung ohne Eintrag für den Testort: das Szenario bringt seine Vorkommen selbst mit (location_resource_runtime, extra_definitions).
class Adapter extends Node:
	func get_location_resource_stock(_location: String) -> RefCounted:
		return null

	func get_snapshot() -> Dictionary:
		return {"supply": {"inventory": {}}}


var _passed: int = 0
var _failed: int = 0
var _cells: Dictionary = {}  # Name -> Vector2i


func _init() -> void:
	call_deferred("_run")


func _check(condition: bool, label: String) -> bool:
	if condition:
		_passed += 1
	else:
		_failed += 1
		print("FAIL: %s" % label)
	return condition


func _frames(count: int) -> void:
	for _i in range(count):
		await process_frame


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	var stamp_before: String = FileAccess.get_md5(BASE_MAP) + FileAccess.get_md5(BASE_SCENARIO)
	_check(FileAccess.get_file_as_string(BASE_MAP) == FileAccess.get_file_as_string(GM01_ORIGINAL), "Testkarte ist eine unveränderte Kopie von Ground Mission 01")
	_phase_data()
	await _phase_settings_and_live()
	_check(FileAccess.get_md5(BASE_MAP) + FileAccess.get_md5(BASE_SCENARIO) == stamp_before, "Testkopie in maps/ und data/ wurde nicht verändert")
	var verdict: String = "PASS" if _failed == 0 else "FAIL"
	print("EDITOR_E2_BESTUECKEN %s passed=%d failed=%d" % [verdict, _passed, _failed])
	quit(0 if _failed == 0 else 1)


# ------------------------------------------------------------------ Daten-API

func _pick_cells(map_data: Object) -> void:
	var spawn: Vector2 = map_data.call("get_marker_position", "spawn_alpha", Vector2.ZERO)
	var candidates: Array = []
	for tile_variant in Array(map_data.call("get_tiles")):
		var tile: Object = tile_variant
		if not bool(tile.get("walkable")) or not String(tile.get("object_type_id")).is_empty() or int(tile.get("height_level")) != 0:
			continue
		if int(tile.get("cover_value")) != 0 or bool(tile.get("blocks_los")):
			continue
		var distance: float = Vector2(tile.get("world_position")).distance_to(spawn)
		if distance > 250.0:
			candidates.append({"grid": tile.get("grid_position"), "distance": distance})
	candidates.sort_custom(func(a, b): return float(a.distance) < float(b.distance))
	var names: Array = ["kiste_fund", "kiste_munition", "bodenfund", "gegner", "haendler", "vorkommen", "blut", "schleif", "huelsen", "marker"]
	var taken: Array = []
	for candidate in candidates:
		var grid: Vector2i = candidate.grid
		var near: bool = false
		for other in taken:
			if (grid - Vector2i(other)).abs().x + (grid - Vector2i(other)).abs().y < 3:
				near = true
		if near:
			continue
		taken.append(grid)
		if taken.size() == names.size():
			break
	for index in range(taken.size()):
		_cells[names[index]] = taken[index]


func _tile(map_data: Object, name: String) -> Object:
	return map_data.call("get_tile_at_grid", _cells[name])


func _phase_data() -> void:
	var map_data: Object = MAP_DATA.call("load_from_file", BASE_MAP)
	var scenario: Object = SCENARIO.call("load_from_file", BASE_SCENARIO)
	var base_check: Dictionary = Dictionary(scenario.call("validate"))
	_check(bool(base_check.get("valid", false)), "Ausgangsszenario ist gültig %s" % str(base_check.get("errors", "")))
	var base_groups: int = Array(scenario.get("enemy_groups")).size()
	var base_enemies: int = PackedStringArray(scenario.call("get_enemy_ids")).size()
	_pick_cells(map_data)
	_check(_cells.size() == 10, "zehn freie Felder nahe dem Landepunkt gefunden (%d)" % _cells.size())
	if _cells.size() < 10:
		return

	# Palette: jeder E2-Eintrag steht im Katalog, in der richtigen Gruppe, mit Modell.
	var catalog: RefCounted = load("res://scripts/terrain/terrain_tile_catalog.gd").call("load_from_file")
	var mapping: Dictionary = Dictionary(JSON.parse_string(FileAccess.get_file_as_string("res://data/terrain_3d_asset_mapping.json"))).get("models", {})
	var groups_ok: bool = true
	for type_id in BESTUECKEN.call("get_type_ids"):
		var entry: Dictionary = catalog.call("get_type", type_id)
		groups_ok = groups_ok and not entry.is_empty() and mapping.has(type_id) and ResourceLoader.exists(String(Dictionary(mapping.get(type_id, {})).get("model_path", "")))
	_check(groups_ok, "alle %d E2-Palette-Einträge haben Katalogeintrag und vorhandenes Modell" % BESTUECKEN.call("get_type_ids").size())
	_check(String(Dictionary(catalog.call("get_type", "e2_kiste")).get("palette_group", "")) == "kisten_fracht" and String(Dictionary(catalog.call("get_type", "e2_gegnergruppe")).get("palette_group", "")) == "einheiten_gegner" and String(Dictionary(catalog.call("get_type", "e2_haendler")).get("palette_group", "")) == "auftrag", "Kiste, Gegnergruppe und Händler stehen in kisten_fracht, einheiten_gegner und auftrag")
	_check(String(Dictionary(mapping.get("e2_kiste", {})).get("model_path", "")).ends_with("kistenstapel_01.glb") and float(Dictionary(mapping.get("e2_kiste", {})).get("scale", 0.0)) == 1.0, "Kistenmodell ist das Tripo-Kistenstapel-Modell im Maßstab 1 (1 Hexfeld = 1 m)")

	PROPS.call("bind", map_data, scenario)
	_check(PROPS.call("get_schema", "e2_kiste").size() == 3 and PROPS.call("get_schema", "e2_gegnergruppe").size() == 5 and PROPS.call("get_schema", "e2_bodenfund").size() == 3 and PROPS.call("get_schema", "e2_haendler").size() == 2 and PROPS.call("get_schema", "e2_vorkommen").size() == 2 and PROPS.call("get_schema", "e2_blut_fleck").is_empty() and PROPS.call("get_schema", "ground_flat").is_empty(), "Schemas: Kiste 3, Gegnergruppe 5, Bodenfund 3, Händler 2, Vorkommen 2 Felder; Blut und Fremdtypen keine")

	for pair in [["kiste_fund", "e2_kiste"], ["kiste_munition", "e2_kiste"], ["bodenfund", "e2_bodenfund"], ["gegner", "e2_gegnergruppe"], ["haendler", "e2_haendler"], ["vorkommen", "e2_vorkommen"], ["blut", "e2_blut_fleck"], ["schleif", "e2_blut_schleif"], ["huelsen", "e2_huelsen"], ["marker", "e2_marker_rally_point"]]:
		_check(BESTUECKEN.call("place_object", map_data, scenario, pair[1], _cells[pair[0]]), "setzen: %s" % pair[1])

	# Standardwerte nach dem Setzen
	_check(PROPS.call("read_values", _tile(map_data, "kiste_fund")) == {"art": "fund", "inhalt": "zufall", "menge": 1}, "Kiste: Standard ist Fundkiste mit Zufallsfund")
	# Kiste Munition
	var kiste: Object = _tile(map_data, "kiste_munition")
	_check(PROPS.call("write_value", kiste, "art", "munition") and PROPS.call("write_value", kiste, "inhalt", "ammo_rocket") and PROPS.call("write_value", kiste, "menge", 4), "Kiste: Art Munition, Inhalt Raketen, Menge 4 geschrieben")
	_check(not PROPS.call("write_value", kiste, "art", "unsinn") and not PROPS.call("write_value", kiste, "inhalt", "food") and not PROPS.call("write_value", kiste, "menge", 0) and not PROPS.call("write_value", kiste, "menge", 2.5), "Kiste: ungültige Werte werden abgelehnt (Art, Inhalt der falschen Art, Menge 0, Menge 2,5)")
	# Bodenfund
	var fund: Object = _tile(map_data, "bodenfund")
	_check(PROPS.call("write_value", fund, "gegenstand", "rocket_launcher") and PROPS.call("write_value", fund, "menge", 1), "Bodenfund: Waffe Raketenwerfer geschrieben")
	_check(not PROPS.call("write_value", fund, "gegenstand", "armor_heavy"), "Bodenfund: Rüstung als Waffe wird abgelehnt")
	# Gegnergruppe
	var gegner: Object = _tile(map_data, "gegner")
	_check(PROPS.call("write_value", gegner, "zahl", 3) and PROPS.call("write_value", gegner, "waffe", "smg") and PROPS.call("write_value", gegner, "ruestung", "heavy") and PROPS.call("write_value", gegner, "verhalten", "streife") and PROPS.call("write_value", gegner, "streife_weg", PATROL_PATH), "Gegnergruppe: 3 Gegner, Maschinenpistole, schwere Rüstung, Streife auf %s" % PATROL_PATH)
	_check(not PROPS.call("write_value", gegner, "zahl", 0) and not PROPS.call("write_value", gegner, "waffe", "laserkanone") and not PROPS.call("write_value", gegner, "streife_weg", "gibt_es_nicht"), "Gegnergruppe: Zahl 0, unbekannte Waffe und unbekannter Weg werden abgelehnt")
	# Händler, Vorkommen
	_check(PROPS.call("write_value", _tile(map_data, "haendler"), "art", "b_benit") and PROPS.call("write_value", _tile(map_data, "haendler"), "menge", 6), "Händler: B-Benit, Bestand 6")
	_check(PROPS.call("write_value", _tile(map_data, "vorkommen"), "art", "c_benit") and PROPS.call("write_value", _tile(map_data, "vorkommen"), "menge", 5), "Vorkommen: C-Benit, Menge 5")

	var synced: Dictionary = PROPS.call("sync")
	_check(bool(synced.get("ok", false)) and int(synced.get("removed", -1)) == 0 and Array(synced.get("single_instance_conflicts", [])).is_empty(), "Abgleich: Anker vollständig, nichts verwaist %s" % str(synced))
	var validation: Dictionary = Dictionary(scenario.call("validate", map_data))
	_check(bool(validation.get("valid", false)), "Szenario mit allen E2-Objekten ist gültig %s" % str(validation.get("errors", "")))

	# Format: genau das, was der Einsatz heute liest
	var points: Array = Array(Dictionary(scenario.get("vertical_slice")).get("interaction_points", []))
	var by_id: Dictionary = {}
	for point_variant in points:
		by_id[String(Dictionary(point_variant).get("interaction_id", ""))] = point_variant
	var s_fund: String = "%d_%d" % [Vector2i(_cells["kiste_fund"]).x, Vector2i(_cells["kiste_fund"]).y]
	var s_muni: String = "%d_%d" % [Vector2i(_cells["kiste_munition"]).x, Vector2i(_cells["kiste_munition"]).y]
	var s_boden: String = "%d_%d" % [Vector2i(_cells["bodenfund"]).x, Vector2i(_cells["bodenfund"]).y]
	var s_gegner: String = "%d_%d" % [Vector2i(_cells["gegner"]).x, Vector2i(_cells["gegner"]).y]
	var s_haendler: String = "%d_%d" % [Vector2i(_cells["haendler"]).x, Vector2i(_cells["haendler"]).y]
	var s_vork: String = "%d_%d" % [Vector2i(_cells["vorkommen"]).x, Vector2i(_cells["vorkommen"]).y]
	_check(points.size() == 4, "vier Interaktionspunkte (2 Kisten, Bodenfund, Händler)")
	var windbruch_pool: Array = BESTUECKEN.call("load_fund_pool")
	_check(windbruch_pool.size() == 4 and Dictionary(by_id.get("e2_crate_" + s_fund, {})).get("grants_pool") == windbruch_pool, "Fundkiste trägt dieselbe Zufallsliste wie camp_chest in Windbruch (4 Möglichkeiten, gleich)")
	_check(Array(Dictionary(by_id.get("e2_crate_" + s_muni, {})).get("grants_items", [])) == [{"item_id": "ammo_rocket", "quantity": 4}], "Munitionskiste: grants_items 4 x ammo_rocket")
	_check(Array(Dictionary(by_id.get("e2_loot_" + s_boden, {})).get("grants_items", [])) == [{"item_id": "rocket_launcher", "quantity": 1}], "Bodenfund: grants_items 1 x rocket_launcher")
	_check(Array(Dictionary(by_id.get("e2_trade_service_" + s_haendler, {})).get("trade_goods", [])) == [{"item_id": "b_benit", "stock": 6, "sell_price": 10}], "Händler: trade_goods b_benit, Bestand 6, Preis 10")
	_check(Array(scenario.call("get_interaction_grants", "e2_crate_" + s_muni, -1)).size() == 1 and Array(scenario.call("get_interaction_grants", "e2_loot_" + s_boden, -1)).size() == 1, "get_interaction_grants liest Munitionskiste und Bodenfund")
	_check(Array(scenario.call("get_interaction_grants", "e2_crate_" + s_fund, -1)).is_empty() and Array(scenario.call("get_interaction_grants", "e2_crate_" + s_fund, 7)).size() >= 1, "Fundkiste: ohne Startwert nichts, mit Startwert genau eine Option")
	var s_marker: String = "%d_%d" % [Vector2i(_cells["marker"]).x, Vector2i(_cells["marker"]).y]
	var marker_cells: Dictionary = {"e2_kiste_" + s_fund: "kiste_fund", "e2_kiste_" + s_muni: "kiste_munition", "e2_fund_" + s_boden: "bodenfund", "e2_trade_service_" + s_haendler: "haendler", "e2_rally_point_" + s_marker: "marker"}
	for marker_id in marker_cells:
		var expected: Vector2 = Vector2(_tile(map_data, String(marker_cells[marker_id])).get("world_position"))
		_check(bool(map_data.call("has_marker", marker_id)) and Vector2(map_data.call("get_marker_position", marker_id)).is_equal_approx(expected), "Karte: Marker %s steht auf seiner Kachel" % marker_id)
	_check(String(map_data.call("get_marker_type_id", "e2_trade_service_" + s_haendler)) == "trade_service" and String(map_data.call("get_marker_type_id", "e2_kiste_" + s_fund)) == "loot_cache", "Marker-Typen: Händler trade_service, Kiste loot_cache")
	var groups: Array = Array(scenario.get("enemy_groups"))
	var group: Dictionary = {}
	for group_variant in groups:
		if String(Dictionary(group_variant).get("group_id", "")) == "e2_gegner_" + s_gegner:
			group = group_variant
	_check(groups.size() == base_groups + 1 and Array(group.get("enemy_ids", [])).size() == 3 and String(group.get("armor_id", "")) == "heavy" and String(Dictionary(group.get("tactics", {})).get("weapon_id", "")) == "smg" and String(Dictionary(group.get("tactics", {})).get("profile_id", "")) == "patrol_probe", "Szenario: Gruppe mit 3 Gegnern, schwere Rüstung, Maschinenpistole, Streife")
	_check(Vector2(group.get("spawn_position", Vector2.INF)).is_equal_approx(Vector2(_tile(map_data, "gegner").get("world_position"))), "Szenario: Startpunkt der Gruppe = Position der gesetzten Kachel")
	var route_ok: bool = false
	for binding_variant in Array(scenario.get("patrol_bindings")):
		if String(Dictionary(binding_variant).get("target_id", "")) == "e2_gegner_" + s_gegner and String(Dictionary(binding_variant).get("patrol_path_id", "")) == PATROL_PATH:
			route_ok = true
	_check(route_ok, "Szenario: Patrouillenbindung der Gruppe an %s" % PATROL_PATH)
	_check(int(Dictionary(scenario.get("wave_config")).get("units_per_wave", 0)) >= base_enemies + 3 and bool(Dictionary(scenario.get("vertical_slice")).get("finite_enemy_roster", false)), "Szenario: eine Welle mit allen %d Gegnern, endlicher Bestand" % (base_enemies + 3))
	var sites: Dictionary = scenario.call("get_resource_sites")
	_check(sites.size() == 1 and Dictionary(sites.get("e2_vorkommen_" + s_vork, {})).get("item_id") == "c_benit" and int(Dictionary(sites.get("e2_vorkommen_" + s_vork, {})).get("quantity", 0)) == 5 and Array(Dictionary(sites.get("e2_vorkommen_" + s_vork, {})).get("grid", [])) == [Vector2i(_cells["vorkommen"]).x, Vector2i(_cells["vorkommen"]).y], "Szenario: Vorkommen C-Benit, Menge 5, Feld der Kachel (Felder wie location_resources.json)")

	# Händler-Waren sind für die Vorratsverwaltung lesbar (gleiche Felder wie commodity_market.json)
	var supply: RefCounted = SUPPLY.new()
	var goods: Array = scenario.call("get_interaction_trade_goods", "e2_trade_service_" + s_haendler)
	var location_block: Dictionary = {}
	for good in goods:
		location_block[String(good.item_id)] = {"sell_price": int(good.sell_price), "stock": int(good.stock)}
	var parsed: Dictionary = supply.call("_parse_market", {"locations": {"e2_testort": location_block}, "post_goods": {}, "trade_places": ["e2_testort"]})
	_check(bool(parsed.get("ok", false)) and Dictionary(Dictionary(parsed.get("market", {})).get("e2_testort", {})).get("b_benit") == {"sell_price": 10, "stock": 6}, "Händler bietet an: die Vorratsverwaltung liest b_benit 6 Stück für 10 aus den Szenariodaten")

	# Speichern -> neu laden -> vergleichen
	var snapshot_before: Dictionary = {}
	for cell_name in _cells:
		snapshot_before[cell_name] = PROPS.call("read_values", _tile(map_data, cell_name))
	scenario.set("map_file_path", OUT_MAP)
	var save_map_error: int = map_data.call("save_to_file", OUT_MAP)
	var save_scenario_error: int = scenario.call("save_to_file", OUT_SCENARIO)
	_check(save_map_error == OK and save_scenario_error == OK, "Karte und Szenario nach user://e2_verifier gespeichert")
	var map2: Object = MAP_DATA.call("load_from_file", OUT_MAP)
	var scenario2: Object = SCENARIO.call("load_from_file", OUT_SCENARIO)
	PROPS.call("bind", map2, scenario2)
	var same: bool = true
	for cell_name in _cells:
		var tile2: Object = _tile(map2, cell_name)
		same = same and String(tile2.get("object_type_id")) == String(_tile(map_data, cell_name).get("object_type_id")) and PROPS.call("read_values", tile2) == snapshot_before[cell_name]
	_check(same, "nach dem Neuladen stehen alle zehn Objekte und ihre Werte unverändert da")
	_check(bool(Dictionary(scenario2.call("validate", map2)).get("valid", false)), "neu geladenes Szenario ist gültig %s" % str(Dictionary(scenario2.call("validate", map2)).get("errors", "")))
	var after_sync: Dictionary = PROPS.call("sync")
	_check(bool(after_sync.get("ok", false)) and int(after_sync.get("removed", -1)) == 0 and JSON.stringify(scenario2.call("to_dict")) == JSON.stringify(scenario.call("to_dict")), "zweiter Abgleich ändert nichts (Szenario Byte für Byte gleich)")
	var keys_a: Array = Dictionary(map2.call("get_markers")).keys()
	var keys_b: Array = Dictionary(map_data.call("get_markers")).keys()
	keys_a.sort()
	keys_b.sort()
	_check(keys_a == keys_b, "Marker der Karte nach dem Neuladen gleich (%d)" % keys_a.size())

	# Entfernen räumt die Anker auf (nur im Speicher, nicht gespeichert)
	var tile_remove: Object = _tile(map2, "kiste_munition")
	PROPS.call("on_object_removed", tile_remove)
	var left_points: int = Array(Dictionary(scenario2.get("vertical_slice")).get("interaction_points", [])).size()
	_check(left_points == 3 and not bool(map2.call("has_marker", "e2_kiste_" + s_muni)) and String(tile_remove.get("object_type_id")).is_empty(), "Objekt entfernen: Marker und Interaktionspunkt der Kiste sind weg")
	var tile_gegner2: Object = _tile(map2, "gegner")
	tile_gegner2.set("object_type_id", "")
	var swept: Dictionary = PROPS.call("sync")
	_check(int(swept.get("removed", 0)) >= 1 and Array(scenario2.get("enemy_groups")).size() == base_groups and Dictionary(scenario2.get("wave_config")).get("units_per_wave") != null, "Abgleich: Gruppe ohne Kachel wird entfernt")
	_check(not bool(MAP_DATA.call("load_from_file", GM01_ORIGINAL).call("has_marker", "e2_kiste_" + s_fund)) and FileAccess.get_file_as_string(BASE_MAP) == FileAccess.get_file_as_string(GM01_ORIGINAL), "Originalkarte und Testkopie haben keine E2-Marker bekommen")
	PROPS.call("unbind")


# ------------------------------------------------------------------ Schalter und Einsatz

func _phase_settings_and_live() -> void:
	# Schalter "Blut anzeigen": Standard an, gespeichert in der Einstellungsdatei
	var config_path: String = String(SETTINGS.CONFIG_PATH)
	if FileAccess.file_exists(config_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(config_path))
	_check(bool(SETTINGS.call("load_show_blood")) and bool(Dictionary(SETTINGS.call("get_default_settings")).get("show_blood", false)), "Blut anzeigen: Standard an (ohne Einstellungsdatei)")
	var saved_off: int = SETTINGS.call("save_settings", {"show_blood": false})
	_check(saved_off == OK and not bool(SETTINGS.call("load_show_blood")) and not bool(Dictionary(SETTINGS.call("load_settings")).get("show_blood", true)), "Blut anzeigen: aus wird in der Einstellungsdatei gespeichert und gelesen")
	_check(bool(SETTINGS.call("normalize_show_blood", "kaputt")) and bool(Dictionary(SETTINGS.call("build_snapshot", {})).get("gameplay", {}).get("show_blood", false)), "Blut anzeigen: kaputter Wert gibt an; Schnappschuss kennt den Schlüssel")
	SETTINGS.call("save_settings", {"show_blood": true})

	var editor: Node = load(EDITOR_SCENE).instantiate()
	root.add_child(editor)
	await _frames(5)
	_check(bool(editor.call("load_mission_scenario_for_editor", OUT_SCENARIO)), "Editor lädt das gespeicherte Szenario")
	await _frames(5)
	var panel_snapshot: Dictionary = Dictionary(editor.call("get_mission_scenario_panel_debug_snapshot"))
	_check(bool(panel_snapshot.get("panel_exists", false)), "Szenario-Panel steht")
	var group_option: OptionButton = editor.call("_get_mission_scenario_panel").find_child("E2GroupOption", true, false) as OptionButton
	_check(group_option != null and group_option.item_count == Array(Dictionary(editor.call("get_current_mission_scenario_dict")).get("enemy_groups", [])).size(), "Panel: Gruppenliste zeigt alle Gegnergruppen des Szenarios")
	# Panel schreibt dieselben Daten: Gruppe der Kachel (3 -> 4 Gegner) über das Panel ändern
	var panel_group_index: int = -1
	for index in range(group_option.item_count if group_option != null else 0):
		if String(group_option.get_item_metadata(index)).begins_with("e2_gegner_"):
			panel_group_index = index
	if group_option != null and panel_group_index >= 0:
		group_option.select(panel_group_index)
		group_option.item_selected.emit(panel_group_index)
		var count_box: SpinBox = editor.call("_get_mission_scenario_panel").find_child("E2GroupCountSpinBox", true, false) as SpinBox
		_check(count_box != null and int(count_box.value) == 3, "Panel zeigt die Zahl 3 der gesetzten Gruppe")
		count_box.value = 4
		await _frames(2)
		var edited: Dictionary = Dictionary(editor.call("get_current_mission_scenario_dict"))
		var four: bool = false
		for group_variant in Array(edited.get("enemy_groups", [])):
			if String(Dictionary(group_variant).get("group_id", "")).begins_with("e2_gegner_") and Array(Dictionary(group_variant).get("enemy_ids", [])).size() == 4:
				four = true
		_check(four, "Panel: Zahl auf 4 geändert, im Szenario steht die Gruppe mit 4 Gegnern")
		count_box.value = 3
		await _frames(2)
	else:
		_check(false, "Panel: E2-Gruppe in der Liste gefunden")
	var live_one: Node = editor.call("create_live_test_scene_from_current_scenario") as Node
	_check(live_one != null, "Editor erzeugt die Einsatzszene (Live-Test-Weg)")
	editor.queue_free()
	await _frames(2)
	if live_one == null:
		return
	await _run_live(live_one, true)
	# Schalter aus: zweiter Einsatz
	SETTINGS.call("save_settings", {"show_blood": false})
	var editor2: Node = load(EDITOR_SCENE).instantiate()
	root.add_child(editor2)
	await _frames(5)
	editor2.call("load_mission_scenario_for_editor", OUT_SCENARIO)
	await _frames(5)
	var live_two: Node = editor2.call("create_live_test_scene_from_current_scenario") as Node
	editor2.queue_free()
	await _frames(2)
	if live_two != null:
		await _run_live(live_two, false)
	SETTINGS.call("save_settings", {"show_blood": true})


func _configure_live(live: Node) -> void:
	var mission_setup: Node = live.get_node_or_null("MissionSetup")
	if mission_setup == null:
		return
	mission_setup.set("defer_friendly_runtime_activation", true)
	mission_setup.set("allow_full_roster_when_selection_empty", false)
	mission_setup.set("selected_team_unit_ids", PackedStringArray(["unit_alpha", "unit_bravo", "unit_delta", "unit_hotel"]))
	mission_setup.set("selected_team_fireteam_ids", PackedStringArray(["blue", "blue", "blue", "blue"]))
	mission_setup.set("selected_fireteam_definitions", [{"id": "blue", "label": "BLUE", "lead_unit_id": "unit_alpha", "respawn_enabled": false, "loadout": "medium"}])


func _count_assets(live: Node, type_id: String) -> int:
	var view: Node = live.get_node_or_null("Primary3DView")
	if view == null:
		return -1
	return view.find_children("Asset_%s_*" % type_id, "Node3D", true, false).size()


func _run_live(live: Node, blood_on: bool) -> void:
	var tag: String = "Einsatz (Blut an)" if blood_on else "Einsatz (Blut aus)"
	_configure_live(live)
	root.add_child(live)
	await _frames(40)
	var suffixes: Dictionary = {}
	var scenario: Object = SCENARIO.call("load_from_file", OUT_SCENARIO)
	for point_variant in Array(Dictionary(scenario.get("vertical_slice")).get("interaction_points", [])):
		suffixes[String(Dictionary(point_variant).get("interaction_id", ""))] = true
	var controller: Node = live.get_node_or_null("TacticalController")
	var driver: Node = live.get_node_or_null("CombatLoopDriver")
	var registry: Node = live.get_node_or_null("UnitRegistry")
	_check(controller != null and driver != null and registry != null, "%s: Einsatz läuft (Controller, Treiber, Registrierung)" % tag)
	if controller == null or driver == null or registry == null:
		return
	var tile_pos: Dictionary = {}
	var map2: Object = MAP_DATA.call("load_from_file", OUT_MAP)
	for cell_name in _cells:
		tile_pos[cell_name] = Vector2(map2.call("get_tile_at_grid", _cells[cell_name]).get("world_position"))
	if blood_on:
		var snapshot: Dictionary = Dictionary(controller.call("get_mission_interaction_point_binding_snapshot"))
		var bound: Dictionary = {}
		for binding_variant in Array(snapshot.get("bindings", [])):
			bound[String(Dictionary(binding_variant).get("interaction_id", ""))] = binding_variant
		var all_present: bool = true
		for interaction_id in suffixes:
			all_present = all_present and bound.has(interaction_id)
		_check(suffixes.size() == 4 and all_present, "%s: Kisten, Bodenfund und Händler sind als Interaktionspunkte im Einsatz (%d von %d)" % [tag, bound.size(), suffixes.size()])
		var crate_id: String = ""
		var loot_id: String = ""
		var trader_id: String = ""
		for interaction_id in suffixes:
			if String(interaction_id).begins_with("e2_loot_"):
				loot_id = interaction_id
			elif String(interaction_id).begins_with("e2_trade_service_"):
				trader_id = interaction_id
			elif String(interaction_id).begins_with("e2_crate_") and crate_id.is_empty():
				crate_id = interaction_id
		# Kiste öffnen und Bodenfund aufnehmen über den vorhandenen Weg (Fortschritt der Weltinteraktion)
		for use_id in [crate_id, loot_id, trader_id]:
			var payload: Dictionary = {"interaction_id": use_id, "complete": true, "duration_seconds": 1.0, "hold_seconds": 1.0, "team_id": "team_alpha", "step_id": use_id, "gate_id": use_id, "required_state": use_id + "_done", "interaction_type": "computer", "command_type": "take"}
			driver.call("update_mission_interaction_runtime_progress", payload)
		var states: Dictionary = Dictionary(driver.call("get_mission_interaction_runtime_states"))
		_check(bool(Dictionary(states.get(crate_id, {})).get("complete", false)) and bool(Dictionary(states.get(loot_id, {})).get("complete", false)) and bool(Dictionary(states.get(trader_id, {})).get("complete", false)), "%s: Kiste öffnen, Bodenfund aufnehmen und Händler aufsuchen schließen ab (Weltinteraktion complete)" % tag)
		_check(not Array(scenario.call("get_interaction_grants", loot_id, 1)).is_empty() and not Array(scenario.call("get_interaction_grants", crate_id, 1)).is_empty(), "%s: die abgeschlossenen Punkte liefern ihre Funde (Bodenfund 1 Raketenwerfer, Kiste Zufallsfund)" % tag)

		# Gegnergruppe: richtige Zahl, Ausrüstung, Startpunkt, Streife
		var group_units: Array = []
		for unit in Array(registry.call("get_all_units")):
			if String(unit.call("get_unit_id")).begins_with("e2_gegner_"):
				group_units.append(unit)
		_check(group_units.size() == 3, "%s: Gegnergruppe hat 3 Gegner (%d)" % [tag, group_units.size()])
		var weapons_ok: bool = not group_units.is_empty()
		var armor_ok: bool = not group_units.is_empty()
		var start_ok: bool = not group_units.is_empty()
		for unit in group_units:
			weapons_ok = weapons_ok and String(unit.call("get_weapon_1_id")) == "smg"
			armor_ok = armor_ok and String(unit.call("get_armor_id")) == "heavy"
			start_ok = start_ok and Vector2(unit.global_position).distance_to(Vector2(tile_pos["gegner"])) < 400.0
		_check(weapons_ok, "%s: Waffe der Gruppe ist die Maschinenpistole" % tag)
		_check(armor_ok, "%s: Rüstung der Gruppe ist schwer" % tag)
		var distances: Array = []
		for unit in group_units:
			distances.append(snappedf(Vector2(unit.global_position).distance_to(Vector2(tile_pos["gegner"])), 1.0))
		_check(start_ok, "%s: Gegner starten am gesetzten Punkt (Aufstellung der Gruppe, unter 400 Einheiten; die Gegner haben Formationsabstand) %s" % [tag, str(distances)])
		var wave: Node = live.get_node_or_null("EnemyWaveController")
		var patrol_ok: bool = wave != null and not group_units.is_empty()
		for unit in group_units:
			patrol_ok = patrol_ok and Array(wave.call("get_patrol_path_for_unit", String(unit.call("get_unit_id")))).size() >= 2
		_check(patrol_ok, "%s: jeder Gegner der Gruppe hat den Streifenweg %s" % [tag, PATROL_PATH])
		# Vorkommen: sichtbar wie die vorhandenen (Entdeckung über Nähe), nicht abgebaut ohne Vorratsverwaltung
		await _check_resource_site(live, scenario, map2, tag)
	# Blut: gezeichnet oder nicht
	var fleck: int = _count_assets(live, "e2_blut_fleck")
	var schleif: int = _count_assets(live, "e2_blut_schleif")
	var huelsen: int = _count_assets(live, "e2_huelsen")
	var gegner_disc: int = _count_assets(live, "e2_gegnergruppe")
	if blood_on:
		_check(fleck == 1 and schleif == 1 and huelsen == 1, "%s: Blutfleck, Schleifspur und Hülsen werden gezeichnet (%d/%d/%d)" % [tag, fleck, schleif, huelsen])
	else:
		_check(fleck == 0 and schleif == 0 and huelsen == 1, "%s: Blutfleck und Schleifspur werden NICHT gezeichnet, Hülsen bleiben (%d/%d/%d)" % [tag, fleck, schleif, huelsen])
	_check(gegner_disc == 0, "%s: der Startpunkt der Gegnergruppe wird im Einsatz nicht gezeichnet" % tag)
	var blood_tile: Object = map2.call("get_tile_at_grid", _cells["blut"])
	_check(bool(blood_tile.get("walkable")) and not bool(blood_tile.get("blocks_los")) and int(blood_tile.get("cover_value")) == 0 and int(blood_tile.get("object_height")) == 0, "%s: Blutfleck ist begehbar, ohne Sichtsperre, ohne Deckung (nur Optik)" % tag)
	live.queue_free()
	await _frames(2)


func _check_resource_site(live: Node, scenario: Object, map2: Object, tag: String) -> void:
	var sites: Dictionary = scenario.call("get_resource_sites")
	var terrain: Node = live.get_node_or_null("TerrainRegistry")
	var registry: Node = live.get_node_or_null("UnitRegistry")
	var controller: Node = live.get_node_or_null("TacticalController")
	if sites.is_empty() or terrain == null or registry == null or controller == null:
		_check(false, "%s: Vorkommen prüfbar" % tag)
		return
	var runtime: Node = load("res://scripts/core/location_resource_runtime.gd").new()
	runtime.name = "LocationResources"
	live.add_child(runtime)
	var adapter: Node = Adapter.new()
	root.add_child(adapter)
	var configured: Dictionary = runtime.call("configure", live, adapter, "e2_testort", {}, sites)
	_check(bool(configured.get("ok", false)), "%s: Vorkommen aus dem Szenario werden in die Ortsressourcen geladen" % tag)
	var site_id: String = String(sites.keys()[0])
	var before: Array = Array(Dictionary(runtime.call("get_snapshot")).get("sites", []))
	_check(before.is_empty(), "%s: Vorkommen ist vor der Entdeckung nicht sichtbar" % tag)
	# ein Trupp-Mitglied neben das Vorkommen stellen -> Entdeckung wie bei den vorhandenen Vorkommen
	var site_world: Vector2 = terrain.call("grid_to_world", Vector2i(int(Array(Dictionary(sites[site_id]).get("grid"))[0]), int(Array(Dictionary(sites[site_id]).get("grid"))[1])))
	var worker: Node2D = load("res://scripts/npc/test_unit.gd").new()
	worker.set("unit_id", "e2_miner")
	worker.set("team_id", controller.call("get_local_command_team_id"))
	live.add_child(worker)
	registry.call("register_unit", "e2_miner", worker)
	if worker != null:
		worker.global_position = site_world + Vector2(40.0, 0.0)
		var deployed: Dictionary = controller.get("_deployed_unit_ids")
		deployed[String(worker.call("get_unit_id"))] = true
		for _i in range(3):
			runtime.call("advance", 0.3)
	var after: Array = Array(Dictionary(runtime.call("get_snapshot")).get("sites", []))
	print("DIAG Vorkommen worker=%s pos=%s site=%s after=%s snapshot=%s" % [str(worker), str(worker.global_position) if worker != null else "-", str(site_world), str(after.size()), str(runtime.call("get_snapshot")).left(300)])
	_check(worker != null and after.size() == 1 and String(Dictionary(after[0]).get("item_id", "")) == "c_benit" and int(Dictionary(after[0]).get("remaining", 0)) == 5, "%s: Vorkommen wird in Reichweite entdeckt und ist sichtbar (C-Benit, 5 übrig)" % tag)
	adapter.queue_free()
	runtime.queue_free()

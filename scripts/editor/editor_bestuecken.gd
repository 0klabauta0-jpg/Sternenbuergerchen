extends RefCounted
## Editor E2 "Einsatzort bestücken" (28.11.2026): Daten-Schnittstelle für Kisten, Bodenfunde, Gegnergruppen, Händler, Vorkommen,
## Blut/Spuren und Auftragsmarker. Kein zweites Format: alles landet in Karten- und Szenariodaten, wie das Spiel sie heute liest.
##
## Ein gesetztes Objekt ist eine Kachel mit object_type_id "e2_..." (sichtbar, wählbar, löschbar wie jedes Objekt der Palette).
## Alles Weitere hängt an einem Anker, dessen Kennung aus der Kachelposition folgt (Suffix "<x>_<y>" der Kachel):
##   Kiste        Karte: Marker  e2_kiste_<s> (Typ loot_cache)        Szenario: vertical_slice.interaction_points[e2_crate_<s>]
##                (grants_pool = Zufallsliste aus Windbruch, oder grants_items; Rohfeld crate_kind merkt die Art)
##   Bodenfund    Karte: Marker  e2_fund_<s>  (Typ loot_cache)        Szenario: interaction_points[e2_loot_<s>] (grants_items, ground_kind)
##   Händler      Karte: Marker  e2_trade_service_<s> (Typ trade_service)  Szenario: interaction_points[e2_trade_service_<s>] (trade_goods)
##   Gegnergruppe Szenario: enemy_groups[e2_gegner_<s>] (spawn_position, enemy_ids, tactics, armor_id), patrol_bindings[e2_gegner_<s>_route],
##                vertical_slice.finite_enemy_roster = true, wave_config passend zur Gesamtzahl
##   Vorkommen    Szenario: vertical_slice.resource_sites[e2_vorkommen_<s>] (Felder wie ein Eintrag in location_resources.json)
##   Auftragsmarker Karte: Marker (Typ aus dem Marker-Katalog; einmalige Typen behalten ihre Kennung, z. B. spawn_alpha)
##   Blut/Spuren  nur die Kachel (Optik, keine Spielwirkung)
## Anker mit dem Kennungsanfang "e2_" gehören dieser Schnittstelle und werden bei sync() aufgeräumt, wenn die Kachel fehlt.

const MARKER_CATALOG: GDScript = preload("res://scripts/terrain/terrain_marker_catalog.gd")
const TACTICS: GDScript = preload("res://scripts/tactical/enemy_team_tactics_profile.gd")
const INVENTORY: GDScript = preload("res://scripts/mission/inventory_transfer_contract.gd")
const TILE_CATALOG: GDScript = preload("res://scripts/terrain/terrain_tile_catalog.gd")

## Die Zufallsliste der Fundkiste ist die von Windbruch: grants_pool der Weltinteraktion camp_chest.
const FUND_POOL_SCENARIO: String = "res://data/mission_scenarios/windbruch_free_camp.json"
const FUND_POOL_INTERACTION: String = "camp_chest"

const KIND_KISTE := "kiste"
const KIND_BODENFUND := "bodenfund"
const KIND_GEGNERGRUPPE := "gegnergruppe"
const KIND_HAENDLER := "haendler"
const KIND_VORKOMMEN := "vorkommen"
const KIND_SPUR := "spur"
const KIND_MARKER := "marker"

const TYPES: Dictionary = {
	"e2_kiste": {"kind": KIND_KISTE, "label": "Kiste"},
	"e2_bodenfund": {"kind": KIND_BODENFUND, "label": "Bodenfund"},
	"e2_gegnergruppe": {"kind": KIND_GEGNERGRUPPE, "label": "Gegnergruppe"},
	"e2_haendler": {"kind": KIND_HAENDLER, "label": "Händler"},
	"e2_vorkommen": {"kind": KIND_VORKOMMEN, "label": "Vorkommen"},
	"e2_benit_gruen_01": {"kind": KIND_VORKOMMEN, "label": "Benit", "fixed_item": "a_benit"},
	"e2_benit_gruen_02": {"kind": KIND_VORKOMMEN, "label": "Benit", "fixed_item": "a_benit"},
	"e2_benit_gruen_03": {"kind": KIND_VORKOMMEN, "label": "Benit", "fixed_item": "a_benit"},
	"e2_benit_gruen_04": {"kind": KIND_VORKOMMEN, "label": "Benit", "fixed_item": "a_benit"},
	"e2_benit_rot_01": {"kind": KIND_VORKOMMEN, "label": "Benit", "fixed_item": "b_benit"},
	"e2_benit_rot_02": {"kind": KIND_VORKOMMEN, "label": "Benit", "fixed_item": "b_benit"},
	"e2_benit_rot_03": {"kind": KIND_VORKOMMEN, "label": "Benit", "fixed_item": "b_benit"},
	"e2_benit_rot_04": {"kind": KIND_VORKOMMEN, "label": "Benit", "fixed_item": "b_benit"},
	"e2_benit_blau_01": {"kind": KIND_VORKOMMEN, "label": "Benit", "fixed_item": "c_benit"},
	"e2_benit_blau_02": {"kind": KIND_VORKOMMEN, "label": "Benit", "fixed_item": "c_benit"},
	"e2_benit_blau_03": {"kind": KIND_VORKOMMEN, "label": "Benit", "fixed_item": "c_benit"},
	"e2_benit_blau_04": {"kind": KIND_VORKOMMEN, "label": "Benit", "fixed_item": "c_benit"},
	"e2_blut_fleck": {"kind": KIND_SPUR, "label": "Blutfleck"},
	"e2_blut_schleif": {"kind": KIND_SPUR, "label": "Schleifspur"},
	"e2_huelsen": {"kind": KIND_SPUR, "label": "Patronenhülsen"},
	"e2_marker_spawn_alpha": {"kind": KIND_MARKER, "marker_type": "spawn_alpha", "label": "Landepunkt Spieler"},
	"e2_marker_spawn_bravo": {"kind": KIND_MARKER, "marker_type": "spawn_bravo", "label": "Startpunkt Gegner"},
	"e2_marker_objective_point": {"kind": KIND_MARKER, "marker_type": "objective_point", "label": "Einsatzziel"},
	"e2_marker_interaction_hold_zone": {"kind": KIND_MARKER, "marker_type": "interaction_hold_zone", "label": "Haltezone"},
	"e2_marker_rally_point": {"kind": KIND_MARKER, "marker_type": "rally_point", "label": "Sammelpunkt"},
	"e2_marker_danger_zone": {"kind": KIND_MARKER, "marker_type": "danger_zone", "label": "Gefahrenzone"},
	"e2_marker_recon_note": {"kind": KIND_MARKER, "marker_type": "recon_note", "label": "Erkundung"},
}

const KISTE_ARTEN: Array = [
	{"value": "fund", "label": "Fundkiste (Zufallsfund wie Windbruch)"},
	{"value": "munition", "label": "Munition"},
	{"value": "lager", "label": "Lager"},
	{"value": "fracht", "label": "Fracht"},
]
const AMMO_ITEMS: Array = [
	{"value": "ammo_light", "label": "Munition leicht"},
	{"value": "ammo_rifle", "label": "Gewehrmunition"},
	{"value": "ammo_rail", "label": "Schienenmunition"},
	{"value": "ammo_rocket", "label": "Raketen"},
]
const LAGER_ITEMS: Array = [
	{"value": "food", "label": "Nahrung"},
	{"value": "medical_supplies", "label": "Medizinische Güter"},
	{"value": "bandage", "label": "Verbandsmaterial"},
	{"value": "luxury_goods", "label": "Genussmittel"},
	{"value": "stim", "label": "Stims"},
]
const FRACHT_ITEMS: Array = [
	{"value": "cargo_crate", "label": "Frachtkiste"},
	{"value": "c_benit", "label": "C-Benit"},
	{"value": "a_benit", "label": "A-Benit"},
	{"value": "b_benit", "label": "B-Benit"},
	{"value": "salvage", "label": "Bergungsgut"},
]
const WEAPON_ITEMS: Array = [
	{"value": "pistol", "label": "Pistole"},
	{"value": "smg", "label": "Maschinenpistole"},
	{"value": "rifle", "label": "Gewehr"},
	{"value": "sniper", "label": "Scharfschützengewehr"},
	{"value": "rail_gun", "label": "Schienenkanone"},
	{"value": "rocket_launcher", "label": "Raketenwerfer"},
]
const ARMOR_ITEMS: Array = [
	{"value": "armor_light", "label": "Leichte Rüstung"},
	{"value": "armor_medium", "label": "Mittlere Rüstung"},
	{"value": "armor_heavy", "label": "Schwere Rüstung"},
]
const BODENFUND_ARTEN: Array = [
	{"value": "waffe", "label": "Waffe"},
	{"value": "ruestung", "label": "Rüstung"},
	{"value": "munition", "label": "Munition"},
]
const ENEMY_ARMOR: Array = [
	{"value": "light", "label": "Leicht"},
	{"value": "medium", "label": "Mittel"},
	{"value": "heavy", "label": "Schwer"},
]
const VERHALTEN: Array = [
	{"value": "wache", "label": "Wache"},
	{"value": "streife", "label": "Streife"},
	{"value": "halten", "label": "Halten"},
]
const BENIT_ITEMS: Array = [
	{"value": "a_benit", "label": "A-Benit"},
	{"value": "b_benit", "label": "B-Benit"},
	{"value": "c_benit", "label": "C-Benit"},
]
const VORKOMMEN_ARTEN: Array = [
	{"value": "a_benit", "label": "A-Benit"},
	{"value": "b_benit", "label": "B-Benit"},
	{"value": "c_benit", "label": "C-Benit"},
	{"value": "salvage", "label": "Wrack (Bergungsgut)"},
]
const PROFILE_BY_VERHALTEN: Dictionary = {"wache": "guard_hold", "streife": "patrol_probe", "halten": "defensive_cover"}
const MAX_GROUP_SIZE: int = 12
const DEFAULT_SELL_PRICE: int = 10

static var _tile_catalog: RefCounted = null


# ---------------------------------------------------------------- Typen

static func is_e2_type(type_id: String) -> bool:
	return TYPES.has(type_id.strip_edges().to_lower())


static func get_kind(type_id: String) -> String:
	return String(Dictionary(TYPES.get(type_id.strip_edges().to_lower(), {})).get("kind", ""))


static func fixed_vorkommen_item(type_id: String) -> String:
	return String(Dictionary(TYPES.get(type_id.strip_edges().to_lower(), {})).get("fixed_item", ""))


static func get_type_ids() -> PackedStringArray:
	return PackedStringArray(TYPES.keys())


## "<x>_<y>" der Kachel; daraus folgen alle Ankerkennungen.
static func tile_suffix(tile: Object) -> String:
	var grid: Vector2i = tile.get("grid_position")
	return "%d_%d" % [grid.x, grid.y]


static func marker_id_for(type_id: String, suffix: String) -> String:
	var type_key: String = type_id.strip_edges().to_lower()
	var info: Dictionary = Dictionary(TYPES.get(type_key, {}))
	match String(info.get("kind", "")):
		KIND_KISTE:
			return "e2_kiste_" + suffix
		KIND_BODENFUND:
			return "e2_fund_" + suffix
		KIND_HAENDLER:
			return "e2_trade_service_" + suffix
		KIND_MARKER:
			var marker_type: String = String(info.get("marker_type", ""))
			if bool(MARKER_CATALOG.call("is_single_instance", marker_type)):
				return marker_type
			return "e2_%s_%s" % [marker_type, suffix]
	return ""


static func interaction_id_for(type_id: String, suffix: String) -> String:
	match get_kind(type_id):
		KIND_KISTE:
			return "e2_crate_" + suffix
		KIND_BODENFUND:
			return "e2_loot_" + suffix
		KIND_HAENDLER:
			return "e2_trade_service_" + suffix
	return ""


static func group_id_for(suffix: String) -> String:
	return "e2_gegner_" + suffix


static func site_id_for(suffix: String) -> String:
	return "e2_vorkommen_" + suffix


# ---------------------------------------------------------------- Objekte setzen und entfernen

static func _catalog() -> RefCounted:
	if _tile_catalog == null:
		_tile_catalog = TILE_CATALOG.call("load_from_file")
	return _tile_catalog


## Setzt die Kachel auf das E2-Objekt (Katalogwerte wie beim Setzen in der Palette) und legt den Anker mit Standardwerten an.
static func place_object(map_data: Object, scenario: Object, type_id: String, grid: Vector2i) -> bool:
	var type_key: String = type_id.strip_edges().to_lower()
	if not is_e2_type(type_key) or map_data == null:
		return false
	var tile: Object = map_data.call("get_tile_at_grid", grid)
	if tile == null:
		return false
	var entry: Dictionary = Dictionary(_catalog().call("get_type", type_key))
	tile.set("object_type_id", type_key)
	if not entry.is_empty():
		tile.set("walkable", bool(entry.get("walkable", true)))
		tile.set("blocks_los", bool(entry.get("blocks_los", false)))
		tile.set("cover_value", int(entry.get("cover_value", 0)))
		tile.set("object_height", int(entry.get("object_height", 0)))
	return ensure_anchor(map_data, scenario, tile)


## Nimmt das Objekt von der Kachel und räumt seinen Anker auf.
static func remove_object(map_data: Object, scenario: Object, tile: Object) -> void:
	var type_key: String = String(tile.get("object_type_id")).strip_edges().to_lower()
	if not is_e2_type(type_key):
		return
	_remove_anchor(map_data, scenario, type_key, tile_suffix(tile))
	tile.set("object_type_id", "")
	tile.set("walkable", true)
	tile.set("object_height", 0)
	tile.set("cover_value", 0)


## Legt für ein gesetztes E2-Objekt den Anker an, falls er fehlt (mit den bisherigen oder Standardwerten).
static func ensure_anchor(map_data: Object, scenario: Object, tile: Object) -> bool:
	var type_key: String = String(tile.get("object_type_id")).strip_edges().to_lower()
	if not is_e2_type(type_key):
		return false
	var kind: String = get_kind(type_key)
	if kind == KIND_SPUR:
		return true
	return _materialize(map_data, scenario, tile, type_key, get_values(map_data, scenario, tile))


## Gleicht Karte und Szenario mit den gesetzten Objekten ab: fehlende Anker entstehen, Anker ohne Kachel werden entfernt.
## Vor Speichern und Live-Test aufrufen. Rückgabe: {"ok", "anchors", "removed", "single_instance_conflicts"}.
static func sync(map_data: Object, scenario: Object) -> Dictionary:
	var wanted_markers: Dictionary = {}
	var wanted_points: Dictionary = {}
	var wanted_groups: Dictionary = {}
	var wanted_sites: Dictionary = {}
	var anchors: int = 0
	var conflicts: Array = []
	if map_data == null or scenario == null:
		return {"ok": false, "anchors": 0, "removed": 0, "single_instance_conflicts": []}
	for tile_variant in Array(map_data.call("get_tiles")):
		var tile: Object = tile_variant
		var type_key: String = String(tile.get("object_type_id")).strip_edges().to_lower()
		if not is_e2_type(type_key):
			continue
		var kind: String = get_kind(type_key)
		var suffix: String = tile_suffix(tile)
		if kind == KIND_MARKER:
			var marker_id: String = marker_id_for(type_key, suffix)
			if wanted_markers.has(marker_id):
				conflicts.append({"type_id": type_key, "grid": tile.get("grid_position")})
				continue
			wanted_markers[marker_id] = true
		if ensure_anchor(map_data, scenario, tile):
			anchors += 1
		match kind:
			KIND_KISTE, KIND_BODENFUND, KIND_HAENDLER:
				wanted_markers[marker_id_for(type_key, suffix)] = true
				wanted_points[interaction_id_for(type_key, suffix)] = true
			KIND_GEGNERGRUPPE:
				wanted_groups[group_id_for(suffix)] = true
			KIND_VORKOMMEN:
				wanted_sites[site_id_for(suffix)] = true
	var removed: int = 0
	for marker_id_variant in PackedStringArray(map_data.call("get_marker_ids")):
		var marker_id: String = String(marker_id_variant)
		if marker_id.begins_with("e2_") and not wanted_markers.has(marker_id):
			map_data.call("remove_marker", marker_id)
			removed += 1
	var points: Array = _points(scenario)
	var kept_points: Array = []
	for point_variant in points:
		var point_id: String = String(Dictionary(point_variant).get("interaction_id", ""))
		if point_id.begins_with("e2_") and not wanted_points.has(point_id):
			removed += 1
		else:
			kept_points.append(point_variant)
	if kept_points.size() != points.size():
		_set_points(scenario, kept_points)
	var groups: Array = Array(scenario.get("enemy_groups"))
	var kept_groups: Array = []
	for group_variant in groups:
		var group_id: String = String(Dictionary(group_variant).get("group_id", ""))
		if group_id.begins_with("e2_") and not wanted_groups.has(group_id):
			removed += 1
		else:
			kept_groups.append(group_variant)
	if kept_groups.size() != groups.size():
		scenario.set("enemy_groups", kept_groups)
		_drop_patrol_bindings(scenario, wanted_groups)
		_refresh_roster(scenario)
	var sites: Array = Array(Dictionary(scenario.get("vertical_slice")).get("resource_sites", []))
	var kept_sites: Array = []
	for site_variant in sites:
		var site_id: String = String(Dictionary(site_variant).get("id", ""))
		if site_id.begins_with("e2_") and not wanted_sites.has(site_id):
			removed += 1
		else:
			kept_sites.append(site_variant)
	if kept_sites.size() != sites.size():
		_set_resource_sites(scenario, kept_sites)
	return {"ok": true, "anchors": anchors, "removed": removed, "single_instance_conflicts": conflicts}


static func _remove_anchor(map_data: Object, scenario: Object, type_key: String, suffix: String) -> void:
	var kind: String = get_kind(type_key)
	var marker_id: String = marker_id_for(type_key, suffix)
	if not marker_id.is_empty() and map_data != null and bool(map_data.call("has_marker", marker_id)):
		map_data.call("remove_marker", marker_id)
	if scenario == null:
		return
	var point_id: String = interaction_id_for(type_key, suffix)
	if not point_id.is_empty():
		var kept: Array = []
		for point_variant in _points(scenario):
			if String(Dictionary(point_variant).get("interaction_id", "")) != point_id:
				kept.append(point_variant)
		_set_points(scenario, kept)
	if kind == KIND_GEGNERGRUPPE:
		var group_id: String = group_id_for(suffix)
		var kept_groups: Array = []
		for group_variant in Array(scenario.get("enemy_groups")):
			if String(Dictionary(group_variant).get("group_id", "")) != group_id:
				kept_groups.append(group_variant)
		scenario.set("enemy_groups", kept_groups)
		var kept_bindings: Array = []
		for binding_variant in Array(scenario.get("patrol_bindings")):
			if String(Dictionary(binding_variant).get("target_id", "")) != group_id:
				kept_bindings.append(binding_variant)
		scenario.set("patrol_bindings", kept_bindings)
		_refresh_roster(scenario)
	if kind == KIND_VORKOMMEN:
		var site_id: String = site_id_for(suffix)
		var kept_sites: Array = []
		for site_variant in Array(Dictionary(scenario.get("vertical_slice")).get("resource_sites", [])):
			if String(Dictionary(site_variant).get("id", "")) != site_id:
				kept_sites.append(site_variant)
		_set_resource_sites(scenario, kept_sites)


# ---------------------------------------------------------------- Werte lesen und schreiben

## Alle Eigenschaften eines gesetzten Objekts (Standardwerte, wenn der Anker noch fehlt).
static func get_values(map_data: Object, scenario: Object, tile: Object) -> Dictionary:
	var type_key: String = String(tile.get("object_type_id")).strip_edges().to_lower()
	var suffix: String = tile_suffix(tile)
	match get_kind(type_key):
		KIND_KISTE:
			return _read_kiste(scenario, suffix)
		KIND_BODENFUND:
			return _read_bodenfund(scenario, suffix)
		KIND_GEGNERGRUPPE:
			return _read_gruppe(scenario, suffix)
		KIND_HAENDLER:
			return _read_haendler(scenario, suffix)
		KIND_VORKOMMEN:
			var values: Dictionary = _read_vorkommen(scenario, suffix)
			var fixed_item: String = fixed_vorkommen_item(type_key)
			if not fixed_item.is_empty():
				values["art"] = fixed_item
			return values
	return {}


## Schreibt eine Eigenschaft. true = der Wert war gültig und steht jetzt in Karte/Szenario.
static func set_value(map_data: Object, scenario: Object, tile: Object, key: String, value: Variant) -> bool:
	if map_data == null or scenario == null or tile == null:
		return false
	var type_key: String = String(tile.get("object_type_id")).strip_edges().to_lower()
	var kind: String = get_kind(type_key)
	if key == "art" and not fixed_vorkommen_item(type_key).is_empty():
		return false
	if kind.is_empty() or kind == KIND_SPUR or kind == KIND_MARKER:
		return false
	var values: Dictionary = get_values(map_data, scenario, tile)
	if not values.has(key):
		return false
	var checked: Variant = _check_value(kind, values, key, value, map_data)
	if checked == null:
		return false
	values[key] = checked
	_apply_dependencies(kind, values, key)
	return _materialize(map_data, scenario, tile, type_key, values)


static func _check_value(kind: String, values: Dictionary, key: String, value: Variant, map_data: Object) -> Variant:
	match kind:
		KIND_KISTE:
			if key == "art":
				return value if _option_has(KISTE_ARTEN, value) else null
			if key == "inhalt":
				var art: String = String(values.get("art", "fund"))
				if art == "fund":
					return "zufall" if String(value) == "zufall" else null
				return value if _option_has(_kiste_items(art), value) else null
			if key == "menge":
				return _whole_in_range(value, 1, 99)
		KIND_BODENFUND:
			if key == "art":
				return value if _option_has(BODENFUND_ARTEN, value) else null
			if key == "gegenstand":
				return value if _option_has(_bodenfund_items(String(values.get("art", "waffe"))), value) else null
			if key == "menge":
				return _whole_in_range(value, 1, 99)
		KIND_GEGNERGRUPPE:
			if key == "zahl":
				return _whole_in_range(value, 1, MAX_GROUP_SIZE)
			if key == "waffe":
				return value if _option_has(WEAPON_ITEMS, value) else null
			if key == "ruestung":
				return value if _option_has(ENEMY_ARMOR, value) else null
			if key == "verhalten":
				return value if _option_has(VERHALTEN, value) else null
			if key == "streife_weg":
				var path_id: String = String(value)
				if path_id.is_empty() or Dictionary(map_data.call("get_patrol_paths")).has(path_id):
					return path_id
				return null
		KIND_HAENDLER:
			if key == "art":
				return value if _option_has(BENIT_ITEMS, value) else null
			if key == "menge":
				return _whole_in_range(value, 1, 99)
		KIND_VORKOMMEN:
			if key == "art":
				return value if _option_has(VORKOMMEN_ARTEN, value) else null
			if key == "menge":
				return _whole_in_range(value, 1, 99)
	return null


static func _apply_dependencies(kind: String, values: Dictionary, key: String) -> void:
	if kind == KIND_KISTE and key == "art":
		match String(values.get("art")):
			"fund":
				values["inhalt"] = "zufall"
			"munition":
				values["inhalt"] = "ammo_rifle"
			"lager":
				values["inhalt"] = "food"
			"fracht":
				values["inhalt"] = "cargo_crate"
	if kind == KIND_BODENFUND and key == "art":
		match String(values.get("art")):
			"waffe":
				values["gegenstand"] = "rifle"
			"ruestung":
				values["gegenstand"] = "armor_medium"
			"munition":
				values["gegenstand"] = "ammo_rifle"


static func _kiste_items(art: String) -> Array:
	match art:
		"munition":
			return AMMO_ITEMS
		"lager":
			return LAGER_ITEMS
		"fracht":
			return FRACHT_ITEMS
	return []


static func _bodenfund_items(art: String) -> Array:
	match art:
		"waffe":
			return WEAPON_ITEMS
		"ruestung":
			return ARMOR_ITEMS
		"munition":
			return AMMO_ITEMS
	return []


static func _option_has(options: Array, value: Variant) -> bool:
	if typeof(value) != TYPE_STRING:
		return false
	for option_variant in options:
		if String(Dictionary(option_variant).get("value", "")) == String(value):
			return true
	return false


static func _whole_in_range(value: Variant, low: int, high: int) -> Variant:
	if typeof(value) != TYPE_INT and typeof(value) != TYPE_FLOAT:
		return null
	if not is_finite(float(value)) or float(value) != floorf(float(value)):
		return null
	var number: int = int(value)
	return number if number >= low and number <= high else null


# ---------------------------------------------------------------- Lesen je Art

static func _read_kiste(scenario: Object, suffix: String) -> Dictionary:
	var values: Dictionary = {"art": "fund", "inhalt": "zufall", "menge": 1}
	var point: Dictionary = _find_point(scenario, "e2_crate_" + suffix)
	if point.is_empty():
		return values
	var art: String = String(point.get("crate_kind", "fund"))
	values["art"] = art
	if art == "fund" or not point.has("grants_items"):
		values["inhalt"] = "zufall"
		return values
	var items: Array = Array(point.get("grants_items"))
	if not items.is_empty():
		values["inhalt"] = String(Dictionary(items[0]).get("item_id", ""))
		values["menge"] = int(Dictionary(items[0]).get("quantity", 1))
	return values


static func _read_bodenfund(scenario: Object, suffix: String) -> Dictionary:
	var values: Dictionary = {"art": "waffe", "gegenstand": "rifle", "menge": 1}
	var point: Dictionary = _find_point(scenario, "e2_loot_" + suffix)
	if point.is_empty():
		return values
	values["art"] = String(point.get("ground_kind", "waffe"))
	var items: Array = Array(point.get("grants_items", []))
	if not items.is_empty():
		values["gegenstand"] = String(Dictionary(items[0]).get("item_id", ""))
		values["menge"] = int(Dictionary(items[0]).get("quantity", 1))
	return values


static func _read_gruppe(scenario: Object, suffix: String) -> Dictionary:
	return read_group(scenario, group_id_for(suffix))


## Werte einer Gegnergruppe des Szenarios (auch einer, die nicht aus einer Kachel stammt); Standardwerte, wenn es sie nicht gibt.
static func read_group(scenario: Object, group_id: String) -> Dictionary:
	var values: Dictionary = {"zahl": 2, "waffe": "rifle", "ruestung": "medium", "verhalten": "wache", "streife_weg": ""}
	for group_variant in Array(scenario.get("enemy_groups")):
		var group: Dictionary = Dictionary(group_variant)
		if String(group.get("group_id", "")) != group_id:
			continue
		values["zahl"] = Array(group.get("enemy_ids", [])).size()
		var tactics: Dictionary = Dictionary(group.get("tactics", {}))
		# Nacharbeit ED3: vorhandene Gruppen melden Waffe und Ruestung so, wie sie sind; "" = keine Vorgabe
		# (normalize_config schreibt weapon_id immer, notfalls leer). Werte ausserhalb der Listen bleiben ihre Kennung.
		values["waffe"] = String(tactics.get("weapon_id", ""))
		values["ruestung"] = String(group.get("armor_id", ""))
		var profile_id: String = String(tactics.get("profile_id", ""))
		# ED3: ein Profil ausserhalb der drei Editorprofile meldet sich mit seiner Kennung (nicht als "wache").
		if not profile_id.is_empty():
			values["verhalten"] = profile_id
		for verhalten in PROFILE_BY_VERHALTEN:
			if String(PROFILE_BY_VERHALTEN[verhalten]) == profile_id:
				values["verhalten"] = String(verhalten)
		for binding_variant in Array(scenario.get("patrol_bindings")):
			if String(Dictionary(binding_variant).get("target_id", "")) == group_id:
				values["streife_weg"] = String(Dictionary(binding_variant).get("patrol_path_id", ""))
		break
	return values


static func _read_haendler(scenario: Object, suffix: String) -> Dictionary:
	var values: Dictionary = {"art": "a_benit", "menge": 8}
	var point: Dictionary = _find_point(scenario, "e2_trade_service_" + suffix)
	var goods: Array = Array(point.get("trade_goods", []))
	if not goods.is_empty():
		values["art"] = String(Dictionary(goods[0]).get("item_id", "a_benit"))
		values["menge"] = int(Dictionary(goods[0]).get("stock", 8))
	return values


static func _read_vorkommen(scenario: Object, suffix: String) -> Dictionary:
	var values: Dictionary = {"art": "a_benit", "menge": 8}
	var site_id: String = site_id_for(suffix)
	for site_variant in Array(Dictionary(scenario.get("vertical_slice")).get("resource_sites", [])):
		var site: Dictionary = Dictionary(site_variant)
		if String(site.get("id", "")) == site_id:
			values["art"] = String(site.get("item_id", "a_benit"))
			values["menge"] = int(site.get("quantity", 8))
	return values


# ---------------------------------------------------------------- Schreiben je Art

static func _materialize(map_data: Object, scenario: Object, tile: Object, type_key: String, values: Dictionary) -> bool:
	if map_data == null or scenario == null:
		return false
	var suffix: String = tile_suffix(tile)
	var position: Vector2 = tile.get("world_position")
	match get_kind(type_key):
		KIND_KISTE:
			var art: String = String(values.get("art", "fund"))
			var point: Dictionary = _base_point("e2_crate_" + suffix, "e2_kiste_" + suffix, _kiste_name(art))
			point["crate_kind"] = art
			if art == "fund":
				point["grants_pool"] = load_fund_pool()
			else:
				point["grants_items"] = [{"item_id": String(values.get("inhalt", "")), "quantity": int(values.get("menge", 1))}]
			map_data.call("set_marker", "e2_kiste_" + suffix, "loot_cache", position, {"name": "Kiste"})
			_upsert_point(scenario, point)
		KIND_BODENFUND:
			var item_id: String = String(values.get("gegenstand", "rifle"))
			var found: Dictionary = _base_point("e2_loot_" + suffix, "e2_fund_" + suffix, "%s bergen" % _label_of(_all_items(), item_id))
			found["duration_seconds"] = 1.5
			found["ground_kind"] = String(values.get("art", "waffe"))
			found["grants_items"] = [{"item_id": item_id, "quantity": int(values.get("menge", 1))}]
			map_data.call("set_marker", "e2_fund_" + suffix, "loot_cache", position, {"name": "Bodenfund"})
			_upsert_point(scenario, found)
		KIND_HAENDLER:
			var trader: Dictionary = _base_point("e2_trade_service_" + suffix, "e2_trade_service_" + suffix, "Händler")
			trader["duration_seconds"] = 1.0
			trader["asset_hint"] = "station_computer"
			trader["trade_goods"] = [{"item_id": String(values.get("art", "a_benit")), "stock": int(values.get("menge", 8)), "sell_price": DEFAULT_SELL_PRICE}]
			map_data.call("set_marker", "e2_trade_service_" + suffix, "trade_service", position, {"name": "Händler"})
			_upsert_point(scenario, trader)
		KIND_GEGNERGRUPPE:
			_write_group(map_data, scenario, suffix, position, values)
		KIND_VORKOMMEN:
			_write_site(scenario, tile, suffix, values)
		KIND_MARKER:
			var marker_type: String = String(Dictionary(TYPES[type_key]).get("marker_type", ""))
			var marker_id: String = marker_id_for(type_key, suffix)
			if not bool(map_data.call("has_marker", marker_id)):
				map_data.call("set_marker", marker_id, marker_type, position, {})
			else:
				map_data.call("set_marker_position", marker_id, position)
		KIND_SPUR:
			pass
		_:
			return false
	return true


static func _base_point(interaction_id: String, marker_id: String, display_name: String) -> Dictionary:
	return {
		"interaction_id": interaction_id,
		"marker_id": marker_id,
		"display_name": display_name,
		"interaction_type": "computer",
		"required_order": "take",
		"radius_world": 96.0,
		"duration_seconds": 3.0,
		"gate_id": interaction_id,
		"step_id": interaction_id,
		"required_state": interaction_id + "_done",
		"required_team": "team_alpha",
	}


static func _kiste_name(art: String) -> String:
	match art:
		"munition":
			return "Munitionskiste bergen"
		"lager":
			return "Lagerkiste bergen"
		"fracht":
			return "Frachtkiste bergen"
	return "Fundkiste öffnen"


static func _all_items() -> Array:
	var all: Array = []
	all.append_array(WEAPON_ITEMS)
	all.append_array(ARMOR_ITEMS)
	all.append_array(AMMO_ITEMS)
	return all


static func _label_of(options: Array, value: String) -> String:
	for option_variant in options:
		if String(Dictionary(option_variant).get("value", "")) == value:
			return String(Dictionary(option_variant).get("label", value))
	return value


static func _write_group(map_data: Object, scenario: Object, suffix: String, position: Vector2, values: Dictionary) -> void:
	write_group(map_data, scenario, group_id_for(suffix), position, values)


## Schreibt eine Gegnergruppe ins Szenario (enemy_groups, patrol_bindings, wave_config). Werte wie get_schema("e2_gegnergruppe"):
## zahl, waffe, ruestung, verhalten, streife_weg. Für das Szenario-Panel: dort haben Gruppen eigene Kennungen (nicht "e2_...").
static func write_group(map_data: Object, scenario: Object, group_id: String, position: Vector2, values: Dictionary) -> void:
	var count: int = int(values.get("zahl", 2))
	var groups: Array = Array(scenario.get("enemy_groups")).duplicate(true)
	var existing: Dictionary = {}
	var existing_index: int = -1
	for index in range(groups.size()):
		if String(Dictionary(groups[index]).get("group_id", "")) == group_id:
			existing = Dictionary(groups[index]).duplicate(true)
			existing_index = index
	# Eine vorhandene Gruppe wird ergänzt, nicht ersetzt: Startmarker, Name, Treffsicherheit und Notizen bleiben.
	var enemy_ids: Array = []
	for id_variant in Array(existing.get("enemy_ids", [])):
		if enemy_ids.size() < count:
			enemy_ids.append(String(id_variant))
	var serial: int = 1
	while enemy_ids.size() < count:
		var candidate: String = "%s_%02d" % [group_id, serial]
		if not enemy_ids.has(candidate) and not Array(scenario.call("get_enemy_ids")).has(candidate):
			enemy_ids.append(candidate)
		serial += 1
	var verhalten: String = String(values.get("verhalten", "wache"))
	var path_id: String = String(values.get("streife_weg", ""))
	if verhalten == "streife" and path_id.is_empty():
		var paths: Array = Dictionary(map_data.call("get_patrol_paths")).keys()
		paths.sort()
		if not paths.is_empty():
			path_id = String(paths[0])
	var tactic_input: Dictionary = Dictionary(existing.get("tactics", {})).duplicate(true)
	# ED3: eine vorhandene Gruppe behaelt, was der Bereich nicht ausdruecklich aendert. read_group liefert den Ausgangsstand;
	# ein Verhalten ausserhalb der Editorprofile ist das eigene Profil der Gruppe und bleibt samt Streifenbindung.
	var shown: Dictionary = read_group(scenario, group_id) if not existing.is_empty() else {}
	var own_profile: bool = not existing.is_empty() and not PROFILE_BY_VERHALTEN.has(verhalten)
	var wanted_profile: String = String(tactic_input.get("profile_id", "")) if own_profile else String(PROFILE_BY_VERHALTEN.get(verhalten, "guard_hold"))
	if existing.is_empty() or String(tactic_input.get("profile_id", "")) != wanted_profile:
		# Anderes Verhalten: die Werte des neuen Profils gelten (Sicherungsart, Vorrücken, Haltung), die Absprachen und die
		# Waffe bleiben.
		var kept: Dictionary = {}
		for keep_key in ["facing", "communication_intensity", "air_asset_risk_profile", "lz_threat_zone_id", "heavy_weapon_role", "weapon_id"]:
			if tactic_input.has(keep_key):
				kept[keep_key] = tactic_input[keep_key]
		tactic_input = kept
		tactic_input["profile_id"] = wanted_profile
	# Waffe nur bei neuen Gruppen oder ausdruecklich anderer Wahl schreiben; "" = keine Vorgabe (Nacharbeit ED3).
	var weapon: String = String(values.get("waffe", "rifle"))
	if existing.is_empty() or weapon != String(shown.get("waffe", "")):
		tactic_input["weapon_id"] = weapon
		tactic_input.erase("anti_armor_threat")  # folgt aus der Waffe (Raketenwerfer/Schienenkanone = Panzerabwehr)
		if not ["rocket_launcher", "rail_gun"].has(weapon):
			tactic_input["heavy_weapon_role"] = "none"
	var group: Dictionary = existing.duplicate(true)
	group["group_id"] = group_id
	group["team_id"] = String(existing.get("team_id", "team_bravo"))
	if not group.has("display_name"):
		group["display_name"] = "Gegnergruppe (%d)" % count
	if not group.has("spawn_marker_id"):
		group["spawn_position"] = position
	group["enemy_ids"] = enemy_ids
	# Ruestung (und damit endlicher Bestand, siehe _refresh_roster) nur fuer neue Gruppen oder bei ausdruecklich anderer
	# Wahl; eine vorhandene Ruestung bleibt sonst stehen, "" = keine Vorgabe.
	var armor: String = String(values.get("ruestung", "medium"))
	if not armor.is_empty() and (existing.is_empty() or armor != String(shown.get("ruestung", ""))):
		group["armor_id"] = armor
	group["tactics"] = TACTICS.call("serialize_config", tactic_input, Vector2i.ZERO)
	if existing_index >= 0:
		groups[existing_index] = group
	else:
		groups.append(group)
	scenario.set("enemy_groups", groups)
	if own_profile:
		_refresh_roster(scenario)
		return
	var bindings: Array = []
	for binding_variant in Array(scenario.get("patrol_bindings")):
		if String(Dictionary(binding_variant).get("target_id", "")) != group_id:
			bindings.append(binding_variant)
	if verhalten == "streife" and not path_id.is_empty():
		bindings.append({"binding_id": group_id + "_route", "target_id": group_id, "patrol_path_id": path_id, "mode": "pre_contact"})
	scenario.set("patrol_bindings", bindings)
	_refresh_roster(scenario)


static func _write_site(scenario: Object, tile: Object, suffix: String, values: Dictionary) -> void:
	var art: String = String(values.get("art", "a_benit"))
	var grid: Vector2i = tile.get("grid_position")
	var wreck: bool = art == "salvage"
	var site: Dictionary = {
		"id": site_id_for(suffix),
		"name": "Transporterwrack bergen" if wreck else "%s abbauen" % _label_of(VORKOMMEN_ARTEN, art),
		"item_id": art,
		"quantity": int(values.get("menge", 8)),
		"required_tool": "salvage_tool" if wreck else "mining_tool",
		"duration_seconds": 6.0 if wreck else 4.0,
		"radius_world": 96.0,
		"discovery_radius_world": 384.0,
		"grid": [grid.x, grid.y],
		"kind": "wreck" if wreck else "ore",
	}
	var visual_type: String = String(tile.get("object_type_id"))
	if not fixed_vorkommen_item(visual_type).is_empty():
		site["visual_type_id"] = visual_type
		site["visual_rotation_degrees"] = float(tile.get("object_rotation_degrees"))
		site["visual_scale"] = float(tile.get("object_scale"))
	var sites: Array = Array(Dictionary(scenario.get("vertical_slice")).get("resource_sites", [])).duplicate(true)
	var replaced: bool = false
	for index in range(sites.size()):
		if String(Dictionary(sites[index]).get("id", "")) == String(site.get("id")):
			sites[index] = site
			replaced = true
	if not replaced:
		sites.append(site)
	_set_resource_sites(scenario, sites)


## Gesamtzahl der E2-Gegner: eine Welle mit allen; endlicher Bestand, damit Ausrüstung gilt und nichts nachkommt.
static func _refresh_roster(scenario: Object) -> void:
	var has_e2_group: bool = false
	var total: int = 0
	for group_variant in Array(scenario.get("enemy_groups")):
		var group: Dictionary = Dictionary(group_variant)
		total += Array(group.get("enemy_ids", [])).size()
		if String(group.get("group_id", "")).begins_with("e2_") or group.has("armor_id"):
			has_e2_group = true
	if not has_e2_group:
		return
	var wave: Dictionary = Dictionary(scenario.get("wave_config")).duplicate(true)
	wave["wave_count"] = maxi(int(wave.get("wave_count", 1)), 1)
	wave["units_per_wave"] = maxi(int(wave.get("units_per_wave", 1)), total)
	scenario.set("wave_config", wave)
	var slice: Dictionary = Dictionary(scenario.get("vertical_slice")).duplicate(true)
	slice["finite_enemy_roster"] = true
	scenario.set("vertical_slice", slice)


static func _drop_patrol_bindings(scenario: Object, wanted_groups: Dictionary) -> void:
	var kept: Array = []
	for binding_variant in Array(scenario.get("patrol_bindings")):
		var target: String = String(Dictionary(binding_variant).get("target_id", ""))
		if target.begins_with("e2_gegner_") and not wanted_groups.has(target):
			continue
		kept.append(binding_variant)
	scenario.set("patrol_bindings", kept)


# ---------------------------------------------------------------- Zufallsliste der Fundkiste (Windbruch)

## grants_pool von camp_chest aus der Windbruch-Szenariodatei; leer, wenn die Datei nicht lesbar ist.
static func load_fund_pool() -> Array:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(FUND_POOL_SCENARIO))
	if typeof(parsed) != TYPE_DICTIONARY:
		return []
	for point_variant in Array(Dictionary(Dictionary(parsed).get("vertical_slice", {})).get("interaction_points", [])):
		var point: Dictionary = Dictionary(point_variant)
		if String(point.get("interaction_id", "")) == FUND_POOL_INTERACTION:
			return Array(point.get("grants_pool", [])).duplicate(true)
	return []


# ---------------------------------------------------------------- Szenario-Zugriff

static func _points(scenario: Object) -> Array:
	return Array(Dictionary(scenario.get("vertical_slice")).get("interaction_points", []))


static func _set_points(scenario: Object, points: Array) -> void:
	var slice: Dictionary = Dictionary(scenario.get("vertical_slice")).duplicate(true)
	slice["interaction_points"] = points
	scenario.set("vertical_slice", slice)


static func _set_resource_sites(scenario: Object, sites: Array) -> void:
	var slice: Dictionary = Dictionary(scenario.get("vertical_slice")).duplicate(true)
	if sites.is_empty():
		slice.erase("resource_sites")
	else:
		slice["resource_sites"] = sites
	scenario.set("vertical_slice", slice)


static func _find_point(scenario: Object, interaction_id: String) -> Dictionary:
	if scenario == null:
		return {}
	for point_variant in _points(scenario):
		if String(Dictionary(point_variant).get("interaction_id", "")) == interaction_id:
			return Dictionary(point_variant).duplicate(true)
	return {}


static func _upsert_point(scenario: Object, point: Dictionary) -> void:
	var points: Array = _points(scenario).duplicate(true)
	var replaced: bool = false
	for index in range(points.size()):
		if String(Dictionary(points[index]).get("interaction_id", "")) == String(point.get("interaction_id", "")):
			points[index] = point
			replaced = true
	if not replaced:
		points.append(point)
	_set_points(scenario, points)

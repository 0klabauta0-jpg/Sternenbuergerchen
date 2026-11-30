extends VBoxContainer
## Leute und Material (Paket O7), Mitte unter der Figur: Gewichtsbalken, Tragebalken und Waffenbalken nah / mittel / fern.
## Nur Anzeige aus vorhandenen Daten, nichts wird als Regel neu gerechnet:
## - Gewicht: loadout_modifier_resolver (Gewicht je Teil, Summe = calculate_loadout_weight). Eine Traggrenze gibt es nicht;
##   der Balken zeigt den Anteil am schwersten Satz derselben Tabellen (schwerste Ruestung + zwei schwerste Waffen).
## - Tragen: Rucksack-Plaetze und Ruestungsfach aus dem Lager-Schnappschuss der Person (capacity, armor_chip_capacity).
## - Waffen: weapon_data (Grundtreffer der Waffe + Zonenaufschlag range_band_hit_modifier, Zonen bis 6 / bis 18 / darueber,
##   Reichweite effective_tile_range). Schuetze, Deckung und Hoehe kommen erst im Einsatz dazu (steht im Tooltip).
## Neuaufbau nur bei geaenderter Signatur.

const RESOLVER_SCRIPT: GDScript = preload("res://scripts/command/loadout_modifier_resolver.gd")
const WEAPONS: GDScript = preload("res://scripts/core/weapon_data.gd")
const ITEMS: GDScript = preload("res://scripts/mission/inventory_transfer_contract.gd")
const BAR_HEIGHT: float = 10.0
const ZONES: Array = [["near", "nah"], ["mid", "mittel"], ["far", "fern"]]


## Balken aus Abschnitten [[Anteil, Farbe], ...] auf dunklem Grund, gezeichnet in _draw.
class StatBar extends Control:
	var parts: Array = []
	func _init() -> void:
		custom_minimum_size = Vector2(0, 10)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_PASS
	func set_parts(next: Array) -> void:
		parts = next
		queue_redraw()
	## Gefuellter Anteil insgesamt (fuer Pruefer).
	func filled() -> float:
		var total := 0.0
		for part: Array in parts:
			total += float(part[0])
		return clampf(total, 0.0, 1.0)
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), UiTokens.SURFACE_3)
		var x := 0.0
		for part: Array in parts:
			var width: float = clampf(float(part[0]), 0.0, 1.0) * size.x
			if width <= 0.0:
				continue
			draw_rect(Rect2(x, 0.0, minf(width, size.x - x), size.y), part[1])
			x += width


var _signature: String = ""
var _resolver: RefCounted = RESOLVER_SCRIPT.new()
var _heaviest: float = 0.0


func _ready() -> void:
	name = "LoadoutStats"
	add_theme_constant_override("separation", UiTokens.SPACE_8)
	_heaviest = _heaviest_set()


## unit: Eintrag der Person mit loadout; carried: Lager-Eintrag "unit:<id>:backpack" (oder leer).
func update_stats(unit: Dictionary, carried: Dictionary) -> void:
	var loadout: Dictionary = Dictionary(unit.get("loadout", {}))
	var signature: String = JSON.stringify([unit.get("id", ""), loadout, carried])
	if signature == _signature:
		return
	_signature = signature
	for child in get_children():
		remove_child(child)
		child.queue_free()
	if unit.is_empty():
		return
	_add_weight(loadout)
	_add_carry(carried)
	for spec: Array in [["weapon_1", "Primär"], ["weapon_2", "Sekundär"]]:
		_add_weapon(String(spec[0]), String(spec[1]), String(loadout.get(spec[0], "none")))


func _add_weight(loadout: Dictionary) -> void:
	var data: Dictionary = {"armor": String(loadout.get("armor", "suit")), "weapon_1": String(loadout.get("weapon_1", "none")), "weapon_2": String(loadout.get("weapon_2", "none"))}
	var modifiers: Variant = _resolver.call("resolve_for_unit", "anzeige", data)
	var parts: Dictionary = {}
	if modifiers != null and modifiers.has_method("to_dict"):
		parts = Dictionary(Dictionary(Dictionary(modifiers.call("to_dict")).get("metadata", {})).get("weight_breakdown", {}))
	var total: float = float(_resolver.call("calculate_loadout_weight", data))
	var row: Control = _head("WeightRow", "Gewicht der Ausrüstung", "%s kg" % _comma(total))
	var bar := StatBar.new()
	bar.name = "WeightBar"
	var scale: float = maxf(_heaviest, 0.001)
	bar.set_parts([[float(parts.get("armor", 0.0)) / scale, UiTokens.TEXT_MUTED], [float(parts.get("weapon_1", 0.0)) / scale, UiTokens.TEAL],
		[float(parts.get("weapon_2", 0.0)) / scale, Color(UiTokens.TEAL, 0.55)]])
	bar.tooltip_text = "Rüstung %s kg · Primär %s kg · Sekundär %s kg.\nBalken: Anteil am schwersten möglichen Satz (%s kg). Eine Traggrenze gibt es nicht." % [
		_comma(float(parts.get("armor", 0.0))), _comma(float(parts.get("weapon_1", 0.0))), _comma(float(parts.get("weapon_2", 0.0))), _comma(_heaviest)]
	row.tooltip_text = bar.tooltip_text
	add_child(bar)


func _add_carry(carried: Dictionary) -> void:
	if carried.is_empty():
		return
	var capacity: int = int(carried.get("capacity", 0))
	if capacity > 0:
		var used: int = ITEMS.backpack_slots_used(carried)
		_head("BackpackRow", "Rucksack", "%d / %d Plätze" % [used, capacity])
		var bar := StatBar.new()
		bar.name = "BackpackBar"
		bar.set_parts([[float(used) / float(capacity), UiTokens.TEAL]])
		bar.tooltip_text = "Belegte Rucksackplätze"
		add_child(bar)
	else:
		_head("BackpackRow", "Rucksack", "keiner")
		var none_bar := StatBar.new()
		none_bar.name = "BackpackBar"
		none_bar.tooltip_text = "Kein Rucksack angelegt"
		add_child(none_bar)
	if carried.has("armor_chip_capacity"):
		var slots: int = int(carried.get("armor_chip_capacity", 0))
		if slots > 0:
			var in_use: int = ITEMS.compartment_used(carried)
			_head("CompartmentRow", "Rüstungsfach", "%d / %d" % [in_use, slots])
			var fach := StatBar.new()
			fach.name = "CompartmentBar"
			fach.set_parts([[float(in_use) / float(slots), UiTokens.TEAL]])
			fach.tooltip_text = "Belegte Plätze im Rüstungsfach (Magazine)"
			add_child(fach)


## Je Waffe drei Balken nebeneinander. Ohne Waffe kein Block; Werkzeug ohne Trefferwerte nur als Zeile.
func _add_weapon(key: String, slot_label: String, weapon_id: String) -> void:
	if weapon_id.is_empty() or weapon_id == "none":
		return
	var weapon: Dictionary = WEAPONS.get_weapon(weapon_id)
	var name_text: String = String(weapon.get("display_name", weapon_id))
	if not WEAPONS.is_attack_weapon_id(weapon_id):
		var tool_row: Control = _head("WeaponRow_" + key, slot_label, name_text)
		tool_row.tooltip_text = "%s hat keine Trefferwerte." % name_text
		return
	_head("WeaponRow_" + key, slot_label, name_text)
	var zones := HBoxContainer.new()
	zones.name = "WeaponZones_" + key
	zones.add_theme_constant_override("separation", UiTokens.SPACE_12)
	add_child(zones)
	var base: float = float(weapon.get("base_hit_chance", 0.0))
	var reach: int = int(weapon.get("effective_tile_range", 0))
	var bounds: Dictionary = {"near": [0, WEAPONS.RANGE_BAND_NEAR_MAX_TILES], "mid": [WEAPONS.RANGE_BAND_NEAR_MAX_TILES, WEAPONS.RANGE_BAND_MID_MAX_TILES], "far": [WEAPONS.RANGE_BAND_MID_MAX_TILES, -1]}
	for zone: Array in ZONES:
		var zone_id: String = String(zone[0])
		var cell := VBoxContainer.new()
		cell.name = "Zone_" + zone_id
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.add_theme_constant_override("separation", UiTokens.SPACE_4)
		zones.add_child(cell)
		var start: int = int(bounds[zone_id][0])
		var in_reach: bool = reach > start
		var label := Label.new()
		label.text = String(zone[1])
		label.add_theme_font_size_override("font_size", UiTokens.FONT_14)
		label.add_theme_color_override("font_color", UiTokens.TEXT_MUTED if in_reach else UiTokens.TEXT_DISABLED)
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cell.add_child(label)
		var bar := StatBar.new()
		bar.name = "ZoneBar_" + zone_id
		var modifier: float = float(Dictionary(weapon.get("range_band_hit_modifier", {})).get(zone_id, 0.0))
		var share: float = clampf(base + modifier, 0.0, 1.0) if in_reach else 0.0
		# Wert am Ende der Beschriftung (Korrektur 1): "nah 50 %" bzw. "fern: zu weit".
		label.text = "%s %d %%" % [String(zone[1]), roundi(share * 100.0)] if in_reach else "%s: zu weit" % String(zone[1])
		bar.set_parts([[share, UiTokens.TEAL]])
		var end_text: String = "bis %d Felder" % int(bounds[zone_id][1]) if int(bounds[zone_id][1]) > 0 else "über %d Felder" % start
		if in_reach:
			bar.tooltip_text = "%s · %s (%s): Waffenwert %d %% (Grundwert %d %%, Zone %+d).\nSchütze, Deckung und Höhe kommen im Einsatz dazu." % [
				name_text, String(zone[1]).capitalize(), end_text, roundi(share * 100.0), roundi(base * 100.0), roundi(modifier * 100.0)]
		else:
			bar.tooltip_text = "%s · %s (%s): außer Reichweite (%d Felder)." % [name_text, String(zone[1]).capitalize(), end_text, reach]
		cell.tooltip_text = bar.tooltip_text
		cell.add_child(bar)


## Kopfzeile: Name links (14, gedaempft), Wert rechts (16).
func _head(node_name: String, title: String, value: String) -> Control:
	var row := HBoxContainer.new()
	row.name = node_name
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	row.add_theme_constant_override("separation", UiTokens.SPACE_8)
	add_child(row)
	var left := Label.new()
	left.text = title
	left.add_theme_font_size_override("font_size", UiTokens.FONT_14)
	left.add_theme_color_override("font_color", UiTokens.TEXT_MUTED)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(left)
	var right := Label.new()
	right.name = "Value"
	right.text = value
	right.add_theme_font_size_override("font_size", UiTokens.FONT_16)
	right.add_theme_color_override("font_color", UiTokens.TEXT)
	right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(right)
	return row


func _heaviest_set() -> float:
	var armor_max := 0.0
	for id in RESOLVER_SCRIPT.ARMOR_FORMULAS:
		armor_max = maxf(armor_max, float(Dictionary(RESOLVER_SCRIPT.ARMOR_FORMULAS[id]).get("weight", 0.0)))
	var weapon_max := 0.0
	for id in RESOLVER_SCRIPT.WEAPON_FORMULAS:
		weapon_max = maxf(weapon_max, float(Dictionary(RESOLVER_SCRIPT.WEAPON_FORMULAS[id]).get("weight", 0.0)))
	return armor_max + weapon_max * 2.0


static func _comma(value: float) -> String:
	return ("%.1f" % value).replace(".", ",")

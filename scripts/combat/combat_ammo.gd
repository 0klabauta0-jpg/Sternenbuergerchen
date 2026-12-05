extends RefCounted
## Munition im Bodengefecht (M4a). Merkt je Person und Waffe das eingelegte Magazin und das Nachladen; die Regeln selbst
## (Schuss, leer, Nachladen) stehen in ammo_rules.gd, die Zahlen in den Waffendaten und in data/combat/ammo_rules.json.
## Ein Schuss = eine Patrone. Ist das Magazin leer, wird das naechste Reservemagazin der Person abgezogen und es wird
## reload_ticks x reload_scale Ticks nachgeladen (ohne Schuss); ohne Reservemagazin bleibt die Einheit ohne Munition.
## "unlimited" (nur ohne Simulationswurzel oder bei Mitspielern, die nicht selbst rechnen) laedt ohne Abzug nach. Der Zustand gehoert dem Einsatz: nichts davon steht im Speicherstand.
## Kein Zufall, nur Tickzaehler: gleiche Tickfolge ergibt gleichen Verbrauch.

const AMMO_RULES = preload("res://scripts/core/ammo_rules.gd")
const WEAPON_DATA = preload("res://scripts/core/weapon_data.gd")

## Lesezugriff auf die Reserve einer Person: (unit_id: String, ammo_class: String) -> int.
var reserve_count: Callable = Callable()
## Abzug eines Reservemagazins: (unit_id: String, ammo_class: String) -> bool.
var take_reserve: Callable = Callable()
## Waffeneintrag: (weapon_id: String) -> Dictionary mit ammo_class, magazine_size, reload_ticks; leer = Waffendaten.
var weapon_lookup: Callable = Callable()

var _reload_scale: int = AMMO_RULES.DEFAULT_RELOAD_SCALE
var _rules: Dictionary = {}
# A keep-state script reload of the old flat-key implementation leaves this
# newly added field unset. Never reinterpret or silently clear that live data.
var _storage_version: int = 2
## unit_id -> weapon_id -> {"state": {rounds, reload_ticks_left}, "last": Tick der letzten Fortschreibung}
var _entries: Dictionary = {}
## unit_id -> weapon_id -> abgegebene Schuesse (nur Zaehler, kein Einfluss auf die Regeln)
var _shots: Dictionary = {}


func _init() -> void:
	_rules = AMMO_RULES.load_rules()
	_reload_scale = AMMO_RULES.reload_scale(_rules)


## Wurde im Einsatz schon geschossen (Zaehler je Einheit und Waffe)?
func has_shots() -> bool:
	return not _shots.is_empty()


func reset() -> void:
	_entries.clear()
	_shots.clear()
	_storage_version = 2


## Feuerpause (GEFECHTS_SAVE_FEUERPAUSE_2026_12_05): laeuft bei irgendwem noch ein Nachladen? Nur lesen, legt nichts an.
func has_reload_in_progress(tick: int) -> bool:
	for unit_id in _entries:
		var weapons: Dictionary = _entries[unit_id]
		for weapon_id in weapons:
			var entry: Dictionary = weapons[weapon_id]
			var state: Dictionary = Dictionary(entry.get("state", {}))
			if int(state.get("reload_ticks_left", 0)) <= 0:
				continue
			if int(state.get("reload_ticks_left", 0)) > maxi(0, tick - int(entry.get("last", tick))):
				return true
	return false


## Kampfgedaechtnis-Block: eingelegte Magazine (mit Tick der letzten Fortschreibung) und Schusszaehler. Kein Nachladen laeuft beim Speichern.
func export_checkpoint() -> Dictionary:
	return {"entries": _entries.duplicate(true), "shots": _shots.duplicate(true)}


static func validate_checkpoint(data: Variant) -> bool:
	if not data is Dictionary or data.size() != 2 or not data.get("entries") is Dictionary or not data.get("shots") is Dictionary or data.entries.size() > 256 or data.shots.size() > 256:
		return false
	for unit_id in data.entries:
		var weapons: Variant = data.entries[unit_id]
		if not unit_id is String or String(unit_id).is_empty() or not weapons is Dictionary or weapons.size() > 8:
			return false
		for weapon_id in weapons:
			var entry: Variant = weapons[weapon_id]
			if not weapon_id is String or not entry is Dictionary or entry.size() != 2 or not entry.get("state") is Dictionary or typeof(entry.get("last")) != TYPE_INT or int(entry.last) < 0:
				return false
			var state: Dictionary = entry.state
			if state.size() != 2 or typeof(state.get("rounds")) != TYPE_INT or typeof(state.get("reload_ticks_left")) != TYPE_INT or int(state.rounds) < 0 or int(state.reload_ticks_left) < 0:
				return false
	for unit_id in data.shots:
		var weapons: Variant = data.shots[unit_id]
		if not unit_id is String or String(unit_id).is_empty() or not weapons is Dictionary or weapons.size() > 8:
			return false
		for weapon_id in weapons:
			if not weapon_id is String or typeof(weapons[weapon_id]) != TYPE_INT or int(weapons[weapon_id]) < 0:
				return false
	return true


func restore_checkpoint(data: Dictionary) -> void:
	reset()
	_entries = Dictionary(data.entries).duplicate(true)
	_shots = Dictionary(data.shots).duplicate(true)


## M6a (Nachbesserung): Eine wiederbelebte Einheit kommt als frische Verstaerkung zurueck: alle Magazine dieser Einheit werden
## vergessen (beim naechsten Bedarf ist das eingelegte Magazin voll, ein laufendes Nachladen ist abgebrochen), ihre Schusszaehler auch.
func reset_unit(unit_id: String) -> void:
	if _storage_version != 2: return
	_entries.erase(unit_id)
	_shots.erase(unit_id)


func weapon_info(weapon_id: String) -> Dictionary:
	# Keine Angriffswaffe (leere Kennung, z. B. Medictool): kein Munitionsbedarf; die Waffendaten wuerden hier auf die Pistole zurueckfallen.
	var weapon: Dictionary = {}
	if weapon_id != "":
		weapon = Dictionary(weapon_lookup.call(weapon_id)) if weapon_lookup.is_valid() else WEAPON_DATA.get_weapon(weapon_id)
	var ammo_class: String = String(weapon.get("ammo_class", ""))
	# Wirksame Groesse im Gefecht (M4b): Waffendaten x magazine_scale.
	var magazine_size: int = AMMO_RULES.effective_magazine_size(int(weapon.get("magazine_size", 0)), _rules)
	return {
		"ammo_class": ammo_class,
		"magazine_size": magazine_size,
		"reload_ticks": maxi(1, int(weapon.get("reload_ticks", 0))) * _reload_scale,
		"needs_ammo": ammo_class != "" and magazine_size > 0,
	}


func needs_ammo(weapon_id: String) -> bool:
	return bool(weapon_info(weapon_id).needs_ammo)


## Darf die Einheit jetzt schiessen? Schreibt die Zeit fort und beginnt bei Bedarf das Nachladen (zieht dann die Reserve ab).
func can_fire(unit_id: String, weapon_id: String, tick: int, unlimited: bool) -> bool:
	if _storage_version != 2: return false
	var info: Dictionary = weapon_info(weapon_id)
	if not bool(info.needs_ammo):
		return true
	return AMMO_RULES.can_fire(_update(unit_id, weapon_id, tick, unlimited, info), true)


## Bucht einen abgegebenen Schuss (Normalschuss oder Ueberwachung): eine Patrone weniger; wird das Magazin leer, beginnt das Nachladen.
## Gibt "empty" zurueck, wenn die Einheit mit diesem Schuss ganz ohne Munition dasteht (leer, keine Reserve), sonst "".
## Ein Schuss einer Einheit, die gar nicht schiessen darf (laedt nach, leer), ist ein Fehlerfall: "not_firing" und eine Warnung
## mit Einheit und Waffe; gebucht wird er nicht. Die Aufrufer fragen vorher can_fire.
func note_shot(unit_id: String, weapon_id: String, tick: int, unlimited: bool) -> String:
	if _storage_version != 2: return "not_firing"
	var info: Dictionary = weapon_info(weapon_id)
	if not bool(info.needs_ammo):
		return ""
	var state: Dictionary = _update(unit_id, weapon_id, tick, unlimited, info)
	if not AMMO_RULES.can_fire(state, true):
		push_warning("CombatAmmo: Schuss gebucht, obwohl die Einheit nicht schiessen darf (unit=%s weapon=%s tick=%d)" % [unit_id, weapon_id, tick])
		return "not_firing"
	state = AMMO_RULES.after_shot(state)
	var result := ""
	if AMMO_RULES.needs_reload(state):
		state = _begin_reload_if_possible(unit_id, state, unlimited, info)
		if AMMO_RULES.needs_reload(state):
			result = "empty"
	_entries[unit_id][weapon_id]["state"] = state
	var unit_shots: Dictionary = _shots.get(unit_id, {})
	unit_shots[weapon_id] = int(unit_shots.get(weapon_id, 0)) + 1
	_shots[unit_id] = unit_shots
	return result


## Schuesse, die die Einheit mit dieser Waffe in diesem Einsatz abgegeben hat.
func shots_fired(unit_id: String, weapon_id: String) -> int:
	if _storage_version != 2: return -1
	return int(Dictionary(_shots.get(unit_id, {})).get(weapon_id, 0))


## Nur lesen (Anzeige, Tests): {"state": none|ready|reloading|empty, rounds, magazine_size, reserve (-1 = unbegrenzt), reload_ticks_left}.
func status(unit_id: String, weapon_id: String, tick: int, unlimited: bool) -> Dictionary:
	if _storage_version != 2:
		return {"state": "unavailable", "rounds": 0, "magazine_size": 0, "reserve": 0, "reload_ticks_left": 0}
	var info: Dictionary = weapon_info(weapon_id)
	if not bool(info.needs_ammo):
		return {"state": "none", "rounds": 0, "magazine_size": 0, "reserve": -1, "reload_ticks_left": 0}
	var magazine_size: int = int(info.magazine_size)
	var entry: Dictionary = Dictionary(Dictionary(_entries.get(unit_id, {})).get(weapon_id, {}))
	var state: Dictionary = Dictionary(entry.get("state", AMMO_RULES.new_weapon_state(magazine_size))).duplicate(true)
	if not entry.is_empty():
		state = AMMO_RULES.advance_reload(state, maxi(0, tick - int(entry.get("last", tick))), magazine_size)
	var reserve: int = -1 if unlimited else _reserve(unit_id, String(info.ammo_class))
	var kind := "ready"
	if int(state.get("reload_ticks_left", 0)) > 0:
		kind = "reloading"
	elif int(state.get("rounds", 0)) <= 0:
		# Leer ohne laufendes Nachladen: mit Reserve beginnt es beim naechsten Schritt, sonst ist die Einheit ohne Munition.
		kind = "reloading" if (unlimited or reserve > 0) else "empty"
	return {"state": kind, "rounds": int(state.get("rounds", 0)), "magazine_size": magazine_size, "reserve": reserve, "reload_ticks_left": int(state.get("reload_ticks_left", 0))}


## Kurzer Anzeigetext: "Mun. 9/12 +2", "lädt nach", "Keine Munition"; leer, wenn die Waffe keine Munition braucht.
func status_text(unit_id: String, weapon_id: String, tick: int, unlimited: bool) -> String:
	var st: Dictionary = status(unit_id, weapon_id, tick, unlimited)
	match String(st.state):
		"ready":
			var text: String = "Mun. %d/%d" % [int(st.rounds), int(st.magazine_size)]
			return text if int(st.reserve) < 0 else "%s +%d" % [text, int(st.reserve)]
		"reloading":
			return "lädt nach"
		"empty":
			return "Keine Munition"
		"unavailable":
			return "Munition nicht verfügbar"
	return ""


func _reserve(unit_id: String, ammo_class: String) -> int:
	return maxi(0, int(reserve_count.call(unit_id, ammo_class))) if reserve_count.is_valid() else 0


func _begin_reload_if_possible(unit_id: String, state: Dictionary, unlimited: bool, info: Dictionary) -> Dictionary:
	if unlimited or (take_reserve.is_valid() and bool(take_reserve.call(unit_id, String(info.ammo_class)))):
		return AMMO_RULES.begin_reload(state, int(info.reload_ticks))
	return state


## Zeit fortschreiben (laufendes Nachladen zaehlt herunter, am Ende ist das Magazin voll); ein leeres Magazin ohne laufendes
## Nachladen versucht, ein Reservemagazin zu ziehen. Legt den Eintrag an: zu Einsatzbeginn ist das Magazin voll.
func _update(unit_id: String, weapon_id: String, tick: int, unlimited: bool, info: Dictionary) -> Dictionary:
	var unit_entries: Dictionary = _entries.get(unit_id, {})
	var magazine_size: int = int(info.magazine_size)
	var entry: Dictionary = Dictionary(unit_entries.get(weapon_id, {}))
	var state: Dictionary = Dictionary(entry.get("state", AMMO_RULES.new_weapon_state(magazine_size)))
	if not entry.is_empty():
		state = AMMO_RULES.advance_reload(state, maxi(0, tick - int(entry.get("last", tick))), magazine_size)
	if AMMO_RULES.needs_reload(state):
		state = _begin_reload_if_possible(unit_id, state, unlimited, info)
	# The reserve callback may synchronously reset or update this unit. Re-read
	# its current row so a stale alias cannot bring back unrelated weapons.
	unit_entries = _entries.get(unit_id, {})
	unit_entries[weapon_id] = {"state": state, "last": tick}
	_entries[unit_id] = unit_entries
	return state

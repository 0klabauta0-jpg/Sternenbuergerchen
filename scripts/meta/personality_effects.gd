class_name PersonalityEffects
extends RefCounted
## Wirkung der Persoenlichkeit im Handeln (Funk Paket 4). Alle Staerken stehen in data/comms/persoenlichkeit_wirkung.json.
## Rein rechnend: feste Faktoren, kein Zufall, keine Uhr. Gleiche Eingabe ergibt gleiches Ergebnis.
## Eine Person ohne Persoenlichkeit (leeres Feld) bleibt neutral (Faktor 1,0, Zuschlag 0,0).
## Truppwert: der Truppfuehrer zaehlt zur Haelfte, die uebrigen lebenden Mitglieder teilen sich die andere Haelfte.

const DATA_PATH: String = "res://data/comms/persoenlichkeit_wirkung.json"
const PERSONALITY_CATALOG_SCRIPT: GDScript = preload("res://scripts/meta/personality_catalog.gd")
const DEFAULT_LEADER_SHARE: float = 0.5

## Befehlsarten, bei denen die Person vorrueckt (Tempo-Wirkung). Deckung und Rueckzug zaehlen nie als Vorruecken.
const ADVANCE_COMMAND_TYPES: PackedStringArray = ["move_to_position", "engage_area"]
const NON_ADVANCE_COMMAND_TYPES: PackedStringArray = ["retreat", "seek_cover", "fall_back", "disengage", "enemy_limbo_cover"]

static var _cache: Dictionary = {}
static var _loaded: bool = false


static func load_data() -> Dictionary:
	if _loaded:
		return _cache
	_loaded = true
	if not FileAccess.file_exists(DATA_PATH):
		return _cache
	var file := FileAccess.open(DATA_PATH, FileAccess.READ)
	if file == null:
		return _cache
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	_cache = Dictionary(parsed) if typeof(parsed) == TYPE_DICTIONARY else {}
	return _cache


static func clear_cache() -> void:
	_cache = {}
	_loaded = false


static func leader_share() -> float:
	return clampf(float(Dictionary(load_data().get("truppwert", {})).get("fuehrer_anteil", DEFAULT_LEADER_SHARE)), 0.0, 1.0)


## Gueltiger Typschluessel oder "" (leer oder unbekannt = neutral, ohne Standardtyp).
static func clean_personality(personality: Variant) -> String:
	var value: String = String(personality if personality != null else "").strip_edges().to_lower()
	return value if not value.is_empty() and PERSONALITY_CATALOG_SCRIPT.type_ids().has(value) else ""


static func _type_value(personality: String, key: String, neutral: float) -> float:
	var type_id: String = clean_personality(personality)
	if type_id.is_empty():
		return neutral
	var entry: Dictionary = Dictionary(Dictionary(load_data().get("typen", {})).get(type_id, {}))
	var raw: Variant = entry.get(key, neutral)
	return float(raw) if typeof(raw) == TYPE_FLOAT or typeof(raw) == TYPE_INT else neutral


## Malnehmer einer Persoenlichkeit (1,0 = keine Aenderung).
static func factor(personality: Variant, key: String) -> float:
	return _type_value(String(personality if personality != null else ""), key, 1.0)


## Zuschlag einer Persoenlichkeit (0,0 = keine Aenderung).
static func additive(personality: Variant, key: String) -> float:
	return _type_value(String(personality if personality != null else ""), key, 0.0)


## Persoenlichkeit einer Einheit: Feld "personality" (get_personality). Ist es leer und die Einheit gehoert nicht zum eigenen
## Team (own_team_id gegeben), bekommt sie ihren festen Typ aus der Kennung, wie bei den Funksaetzen. Sonst "" (neutral).
static func unit_personality(unit: Variant, own_team_id: String = "") -> String:
	if unit == null or not is_instance_valid(unit):
		return ""
	var value: String = ""
	if unit.has_method("get_personality"):
		value = clean_personality(unit.call("get_personality"))
	elif unit is Object:
		value = clean_personality(unit.get("personality"))
	if not value.is_empty():
		return value
	if own_team_id.is_empty() or not unit.has_method("get_team_id") or not unit.has_method("get_unit_id"):
		return ""
	var team: String = String(unit.call("get_team_id")).strip_edges()
	var unit_id: String = String(unit.call("get_unit_id")).strip_edges()
	if team.is_empty() or team == own_team_id or unit_id.is_empty():
		return ""
	return PERSONALITY_CATALOG_SCRIPT.from_id(unit_id)


static func unit_factor(unit: Variant, key: String, own_team_id: String = "") -> float:
	return factor(unit_personality(unit, own_team_id), key)


static func _is_living(unit: Variant) -> bool:
	if unit == null or not is_instance_valid(unit):
		return false
	if unit.has_method("get_vital_state"):
		# Lebend und im Spiel: nur "fit" (liegende, verblutende, gefallene Mitglieder zaehlen nicht mit).
		var state: String = String(unit.call("get_vital_state"))
		return state == "fit" or state.is_empty()
	return true


## Gewichte der Eintraege {personality, is_leader}: Fuehrer zur Haelfte (leader_share), die uebrigen teilen den Rest.
## Ohne Fuehrer teilen alle gleich; ist nur der Fuehrer da, zaehlt er ganz.
static func squad_weights(entries: Array) -> Array:
	var weights: Array = []
	var leader_count: int = 0
	for entry in entries:
		if bool(Dictionary(entry).get("is_leader", false)):
			leader_count += 1
	var total: int = entries.size()
	if total == 0:
		return weights
	var others: int = total - leader_count
	for entry in entries:
		var is_leader: bool = bool(Dictionary(entry).get("is_leader", false))
		if leader_count == 0:
			weights.append(1.0 / float(total))
		elif others == 0:
			weights.append(1.0 / float(leader_count))
		elif is_leader:
			weights.append(leader_share() / float(leader_count))
		else:
			weights.append((1.0 - leader_share()) / float(others))
	return weights


## Truppwert aus Eintraegen {personality, is_leader}. additive_key: Zuschlag statt Malnehmer.
static func squad_value_from_entries(entries: Array, key: String, as_additive: bool = false) -> float:
	var neutral: float = 0.0 if as_additive else 1.0
	if entries.is_empty():
		return neutral
	var weights: Array = squad_weights(entries)
	var total: float = 0.0
	for index in range(entries.size()):
		var personality: String = String(Dictionary(entries[index]).get("personality", ""))
		var value: float = additive(personality, key) if as_additive else factor(personality, key)
		total += value * float(weights[index])
	return total


## Eintraege der lebenden Mitglieder; leader = Truppfuehrer (kann null sein oder nicht mehr leben).
static func squad_entries(members: Array, leader: Variant = null, own_team_id: String = "") -> Array:
	var entries: Array = []
	for member in members:
		if not _is_living(member):
			continue
		entries.append({
			"personality": unit_personality(member, own_team_id),
			"is_leader": leader != null and member == leader,
		})
	return entries


## Truppwert (Malnehmer oder Zuschlag) der lebenden Mitglieder.
static func squad_value(members: Array, leader: Variant, key: String, as_additive: bool = false, own_team_id: String = "") -> float:
	return squad_value_from_entries(squad_entries(members, leader, own_team_id), key, as_additive)


## Tempo-Malnehmer fuer einen Befehl: wirkt nur bei Marsch- und Angriffsbefehlen, nie bei Deckung oder Rueckzug.
static func advance_speed_factor(unit: Variant, command: Dictionary, own_team_id: String = "") -> float:
	var command_type: String = String(command.get("command_type", "")).strip_edges().to_lower()
	var source_type: String = String(command.get("source_command_type", "")).strip_edges().to_lower()
	if not ADVANCE_COMMAND_TYPES.has(command_type):
		return 1.0
	if NON_ADVANCE_COMMAND_TYPES.has(source_type) or String(command.get("contact_cover_decision", "")).strip_edges().to_lower() == "take_cover":
		return 1.0
	return unit_factor(unit, "vorruecken_tempo", own_team_id)


## Aenderung der Moral/Frustration nach einem Einsatz: Frust steigt schneller/langsamer, Moral faellt langsamer, Moral-Zuschlag.
static func scale_frustration_delta(personality: Variant, delta: float) -> float:
	return delta * factor(personality, "frust_anstieg") if delta > 0.0 else delta


static func scale_morale_delta(personality: Variant, delta: float) -> float:
	return delta * factor(personality, "moral_abfall") if delta < 0.0 else delta

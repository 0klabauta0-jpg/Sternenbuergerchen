extends RefCounted
## Gegnerstufen der Raumbegegnungen aus data/space/space_tiers.json (Weltraum P2).
## Nur lesen, pruefen, normalisieren. Die Laufzeitwahrheit der Begegnung bleibt bei campaign_space_encounter am SimulationRoot.
const DATA_PATH := "res://data/space/space_tiers.json"
const SPACE_COMPONENTS = preload("res://scripts/mission/space_component_catalog.gd")
## Ein Verband traegt hoechstens so viele Schiffe wie space_wing_state.MAX_MEMBERS.
const MAX_HOSTILES := 6
const MAX_NEUTRALS := 2
const DISPLAY_NAMES := {"cutlass": "Pallasch", "buccaneer": "Sturmvogel"}
## Ersatzrumpf nur fuer den alten Zweig ohne gebundenen Kampfbesitzer (Werte von Mission 5).
const FALLBACK_HULL := {"cutlass": 180.0, "buccaneer": 150.0}
const HOSTILE_FACTION := "pirates"
const DEFAULT_TIER := "notruf"

static var _cache: Dictionary = {}
static var _loaded := false

static func tier_ids() -> Array:
	_ensure_loaded()
	var ids: Array = _cache.keys()
	ids.sort()
	return ids

static func tier(tier_id: String) -> Dictionary:
	_ensure_loaded()
	return Dictionary(_cache.get(tier_id, {})).duplicate(true)

static func clear_cache() -> void:
	_cache.clear()
	_loaded = false

static func _ensure_loaded() -> void:
	if _loaded: return
	_loaded = true
	var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH)) if FileAccess.file_exists(DATA_PATH) else null
	var parsed := parse(raw)
	if not parsed.get("ok", false):
		push_error("space_tiers.json ungueltig: %s" % String(parsed.get("reason", "")))
		return
	_cache = parsed.tiers

## Prueft die ganze Datei. Ein einziger kaputter Eintrag macht die Datei ungueltig (keine halbe Stufenliste).
static func parse(raw: Variant) -> Dictionary:
	if not raw is Dictionary or String(raw.get("schema", "")) != "space_tiers.v1" or not raw.get("space_tiers") is Dictionary: return {"ok":false, "reason":"invalid_schema"}
	var tiers := {}
	for key in raw.space_tiers:
		var checked := validate_tier(String(key), raw.space_tiers[key])
		if not checked.get("ok", false): return {"ok":false, "reason":"%s:%s" % [key, checked.reason]}
		tiers[String(key)] = checked.tier
	if not tiers.has(DEFAULT_TIER): return {"ok":false, "reason":"missing_default_tier"}
	return {"ok":true, "tiers":tiers}

static func validate_tier(tier_id: String, raw: Variant) -> Dictionary:
	if tier_id.strip_edges().is_empty() or not raw is Dictionary: return {"ok":false, "reason":"invalid_tier"}
	if String(raw.get("stufe", "")) != tier_id: return {"ok":false, "reason":"stufe_mismatch"}
	var hostiles := _ships(raw.get("flieger"), MAX_HOSTILES, false)
	if not hostiles.ok: return {"ok":false, "reason":"flieger_" + String(hostiles.reason)}
	var neutrals := _ships(raw.get("neutral", []), MAX_NEUTRALS, true)
	if not neutrals.ok: return {"ok":false, "reason":"neutral_" + String(neutrals.reason)}
	var reward: Variant = raw.get("reward", {})
	if not reward is Dictionary or typeof(reward.get("credits", 0)) not in [TYPE_INT, TYPE_FLOAT] or int(reward.get("credits", 0)) < 0: return {"ok":false, "reason":"invalid_reward"}
	if reward.has("items"):
		if not reward.items is Array: return {"ok":false, "reason":"invalid_reward"}
		for item in reward.items:
			if not item is Dictionary or String(item.get("item_id", "")).is_empty() or int(item.get("quantity", 0)) <= 0: return {"ok":false, "reason":"invalid_reward"}
	var steps: Array = []
	for step in Array(raw.get("steps", [])):
		if typeof(step) != TYPE_STRING or String(step).is_empty() or steps.has(step): return {"ok":false, "reason":"invalid_steps"}
		steps.append(String(step))
	var crew: Variant = raw.get("besatzung", {})
	if not crew is Dictionary or int(crew.get("anzahl", 0)) < 0: return {"ok":false, "reason":"invalid_besatzung"}
	var normalized: Dictionary = Dictionary(raw).duplicate(true)
	normalized["flieger"] = hostiles.ships
	normalized["neutral"] = neutrals.ships
	normalized["steps"] = steps
	normalized["contacts"] = _contacts(hostiles.ships, neutrals.ships)
	return {"ok":true, "tier":normalized}

static func _ships(raw: Variant, limit: int, allow_empty: bool) -> Dictionary:
	if not raw is Array: return {"ok":false, "reason":"invalid_list"}
	if raw.is_empty() and not allow_empty: return {"ok":false, "reason":"empty"}
	var ships: Array = []
	var total := 0
	for entry in raw:
		if not entry is Dictionary: return {"ok":false, "reason":"invalid_entry"}
		var model := String(entry.get("typ", ""))
		var count: Variant = entry.get("anzahl", 0)
		if not DISPLAY_NAMES.has(model) or not SPACE_COMPONENTS.definition().get("models", {}).has(model): return {"ok":false, "reason":"unknown_type"}
		if typeof(count) not in [TYPE_INT, TYPE_FLOAT] or float(count) != floorf(float(count)) or int(count) <= 0: return {"ok":false, "reason":"invalid_count"}
		total += int(count)
		ships.append({"typ":model, "anzahl":int(count)})
	if total > limit: return {"ok":false, "reason":"too_many"}
	return {"ok":true, "ships":ships}

## Feste, deterministische Kontaktkennungen: erster Flieger eines Typs "hostile_<typ>", weitere "hostile_<typ>_2" ...
## So behaelt Mission 5 genau "hostile_cutlass" und "neutral_buccaneer".
static func _contacts(hostiles: Array, neutrals: Array) -> Array:
	var result: Array = []
	for pair in [["hostile", hostiles], ["neutral", neutrals]]:
		var role: String = pair[0]
		var seen := {}
		for entry: Dictionary in pair[1]:
			for n in range(int(entry.anzahl)):
				var model := String(entry.typ)
				var index := int(seen.get(model, 0)) + 1
				seen[model] = index
				var id := "%s_%s" % [role, model] if index == 1 else "%s_%s_%d" % [role, model, index]
				var display: String = DISPLAY_NAMES[model] if index == 1 else "%s %d" % [DISPLAY_NAMES[model], index]
				result.append({"id":id, "model":model, "role":role, "domain":"enemy" if role == "hostile" else "neutral", "faction":HOSTILE_FACTION if role == "hostile" else "neutral", "display_name":display, "fallback_hull":float(FALLBACK_HULL[model])})
	return result

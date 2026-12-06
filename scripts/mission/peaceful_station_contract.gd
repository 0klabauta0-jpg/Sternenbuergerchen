extends RefCounted
## Weltraum P4: friedlicher Stationsbesuch als Szenariofeld `peaceful_station` statt einer ID-Liste.
## Reine Lesefunktion über die Szenariodaten (data/mission_scenarios/<id>.json); HUD und
## Tastensperre lesen denselben Wert. Ergebnis je Kennung zwischengespeichert, kein Dateizugriff
## im wiederholten HUD-Durchgang.
const SCENARIO_DIR := "res://data/mission_scenarios/"
static var _cache: Dictionary = {}

static func is_peaceful(scenario_id: String) -> bool:
	var id := scenario_id.strip_edges()
	if id.is_empty() or not id.is_valid_filename() or id.contains("/") or id.contains("\\"):
		return false
	if _cache.has(id):
		return bool(_cache[id])
	var path := SCENARIO_DIR + id + ".json"
	var peaceful := false
	if FileAccess.file_exists(path):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		peaceful = parsed is Dictionary and String(parsed.get("scenario_id", "")) == id and parsed.get("peaceful_station", false) == true
	_cache[id] = peaceful
	return peaceful

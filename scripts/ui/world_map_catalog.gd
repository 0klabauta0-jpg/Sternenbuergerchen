extends RefCounted
## Welten/Einsatzkarten der Sternkarte (I2). Nur Anzeige-Zuordnung Ort -> Karte aus data/singleplayer/world_maps.json;
## die Spielregeln (locations.json, Reisen, Auftraege) lesen diese Datei nicht.
const PATH := "res://data/singleplayer/world_maps.json"
static var _maps: Array = []
static var _loaded := false

static func maps() -> Array:
	if not _loaded:
		_loaded = true
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		if parsed is Dictionary and parsed.get("maps") is Array:
			for entry: Variant in parsed.maps:
				if entry is Dictionary and not String(entry.get("id", "")).is_empty() and entry.get("locations") is Array and not entry.locations.is_empty():
					_maps.append(entry)
	return _maps

## Karten fuer die vorhandenen Orte (Reihenfolge der Datei, danach Orte ohne Eintrag je als eigene Karte).
## Jeder Eintrag: {id, name, entry (Einstiegsort), locations (vorhandene Orte der Karte), place_names, implicit}. implicit = Ort ohne Eintrag
## (eigene Kataloge): im Baum steht er direkt unter dem Koerper, ohne Kartenebene.
## names: location_id -> Anzeigename des Ortes, genutzt fuer Orte ohne Karteneintrag.
static func entries_for(present: Array, names: Dictionary = {}) -> Array:
	var result: Array = []
	var used := {}
	for map: Dictionary in maps():
		var members: Array = []
		for id: Variant in map.locations:
			if present.has(String(id)) and not used.has(String(id)):
				members.append(String(id))
				used[String(id)] = true
		if members.is_empty(): continue
		result.append({"id": String(map.id), "name": String(map.get("name", map.id)), "entry": String(members[0]), "locations": members, "place_names": Dictionary(map.get("place_names", {})), "implicit": false, "body_id": String(map.get("body_id", "")), "flat": bool(map.get("flat", false))})
	var rest: Array = []
	for id: Variant in present:
		if not used.has(String(id)): rest.append(String(id))
	rest.sort()
	for id: String in rest:
		result.append({"id": id, "name": String(names.get(id, id)), "entry": id, "locations": [id], "place_names": {}, "implicit": true, "body_id": "", "flat": false})
	return result

## Karte, zu der ein Ort gehoert ({} ohne Eintrag).
static func entry_of(location_id: String, entries: Array) -> Dictionary:
	for entry: Dictionary in entries:
		if Array(entry.locations).has(location_id): return entry
	return {}

## Koerper, auf dem oder an dem der Ort liegt (Oberflaechenort eines Koerpers, sonst Koerper seines Orbits); "" wenn unbekannt.
static func body_of_location(id: String, travel: Dictionary) -> String:
	var bodies: Dictionary = travel.get("bodies", {})
	for key: String in bodies:
		if String(bodies[key].get("surface_location_id", "")) == id: return key
	var orbit_id := String(Dictionary(travel.get("location_orbits", {})).get(id, ""))
	return String(Dictionary(Dictionary(travel.get("orbits", {})).get(orbit_id, {})).get("body_id", ""))

## Koerper einer Karte: ausdrueckliches body_id der Datei (wenn der Koerper existiert), sonst der Koerper des Einstiegsortes.
static func body_of_entry(entry: Dictionary, travel: Dictionary) -> String:
	var wanted := String(entry.get("body_id", ""))
	if not wanted.is_empty() and Dictionary(travel.get("bodies", {})).has(wanted): return wanted
	return body_of_location(String(entry.entry), travel)

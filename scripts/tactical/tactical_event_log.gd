class_name TacticalEventLog
extends RefCounted

const TACTICAL_COMMUNICATION_EVENT_SCRIPT: GDScript = preload("res://scripts/tactical/tactical_communication_event.gd")

const DEFAULT_MAX_ENTRIES: int = 100

var max_entries: int = DEFAULT_MAX_ENTRIES

var _entries: Array = []
var _dedupe_keys: Dictionary = {}
var _revision: int = 0
var _projection_index_revision: int = -1
var _projection_index: Array = []
var _projection_entries_by_id: Dictionary = {}
var _projection_authoritative_by_id: Dictionary = {}
const PROJECTION_DELTA_HISTORY_LIMIT := 64
var _projection_delta_history: Array = []


func configure(options: Dictionary = {}) -> void:
	var previous_ids := _projection_current_ids()
	var previous_count := _entries.size()
	max_entries = maxi(int(options.get("max_entries", max_entries)), 1)
	_trim_to_max_entries()
	if _entries.size() != previous_count:
		_revision += 1
		_record_projection_delta(previous_ids)


func reset() -> void:
	var previous_ids := _projection_current_ids()
	if not _entries.is_empty():
		_revision += 1
		_entries.clear()
		_dedupe_keys.clear()
		_record_projection_delta(previous_ids)
	else:
		_dedupe_keys.clear()


func ingest_events(events: Array, options: Dictionary = {}) -> Array:
	return ingest_tactical_communication_events(events, options)


func ingest_tactical_communication_events(events: Array, options: Dictionary = {}) -> Array:
	var added_entries: Array = []
	if options.has("max_entries"):
		configure({"max_entries": int(options.get("max_entries", max_entries))})
	var previous_ids := _projection_current_ids()
	for event_variant in events:
		var entry: Dictionary = normalize_tactical_communication_event(event_variant)
		if entry.is_empty():
			continue
		var dedupe_key: String = _dedupe_key_for_entry(entry)
		if dedupe_key.is_empty() or _dedupe_keys.has(dedupe_key):
			continue
		_entries.append(entry)
		_dedupe_keys[dedupe_key] = true
		added_entries.append(entry.duplicate(true))
	_sort_entries()
	_trim_to_max_entries()
	if not added_entries.is_empty():
		_revision += 1
		_record_projection_delta(previous_ids)
	return added_entries


func get_snapshot(options: Dictionary = {}) -> Array:
	var result: Array = []
	var newest_first: bool = bool(options.get("newest_first", true))
	var limit: int = maxi(int(options.get("limit", _entries.size())), 0)
	if not newest_first:
		for entry: Dictionary in _entries:
			result.append(entry.duplicate(true))
			if limit > 0 and result.size() >= limit: break
		return result
	# Die Quelle ist aufsteigend sortiert. Zeitgruppen rueckwaerts besuchen,
	# innerhalb gleicher Zeit aber die etablierte aufsteigende ID-Reihenfolge erhalten.
	var last: int = _entries.size() - 1
	while last >= 0:
		var first := last
		var timestamp: int = int(Dictionary(_entries[last]).get("created_msec", 0))
		while first > 0 and int(Dictionary(_entries[first - 1]).get("created_msec", 0)) == timestamp:
			first -= 1
		for index in range(first, last + 1):
			result.append(Dictionary(_entries[index]).duplicate(true))
			if limit > 0 and result.size() >= limit: return result
		last = first - 1
	return result


func _projection_current_ids() -> Dictionary:
	var ids: Dictionary = {}
	for entry: Dictionary in _entries: ids[String(entry.get("event_id", ""))] = true
	return ids


func _projection_metadata(entry: Dictionary) -> Dictionary:
	return {
		"event_id": String(entry.get("event_id", "")), "event_type": String(entry.get("event_type", "")),
		"severity": String(entry.get("severity", "")), "created_msec": int(entry.get("created_msec", 0)),
		"fireteam_id": String(entry.get("fireteam_id", "")), "unit_id": String(entry.get("unit_id", "")),
		"short_text": String(entry.get("short_text", "")), "map_label": String(entry.get("map_label", "")),
	}


func _record_projection_delta(previous_ids: Dictionary) -> void:
	var current_ids := _projection_current_ids()
	var removed: Array = []
	var upserts: Array = []
	for id in previous_ids:
		if not current_ids.has(id):
			removed.append(id)
			_projection_authoritative_by_id.erase(id)
	for entry: Dictionary in _entries:
		if not previous_ids.has(String(entry.event_id)):
			_projection_authoritative_by_id[String(entry.event_id)] = entry
			upserts.append(String(entry.event_id))
	_projection_delta_history.append({"revision":_revision, "removed_ids":removed, "upserts":upserts})
	if _projection_delta_history.size() > PROJECTION_DELTA_HISTORY_LIMIT: _projection_delta_history.pop_front()


## Gekapselter Blick auf die bestehenden Ownerdaten. IDs sind Werte; fuer
## einzelne Felder werden ausschliesslich unveraenderliche Skalare ausgegeben.
func get_projection_ids() -> Array:
	return _projection_authoritative_by_id.keys()


func get_projection_value(id: String, key: String, expected_revision: int) -> Variant:
	if expected_revision != _revision or key not in ["event_id", "event_type", "severity", "created_msec", "fireteam_id", "unit_id", "short_text", "map_label"]: return null
	var entry: Variant = _projection_authoritative_by_id.get(id)
	if not entry is Dictionary: return null
	var result: Variant = entry.get(key)
	if result is String or result is StringName or result is int or result is float or result is bool or result == null: return result
	return null


func get_projection_id_delta(previous_revision: int) -> Dictionary:
	if previous_revision == _revision:
		return {"revision":_revision, "reset":false, "removed_ids":[], "upsert_ids":[]}
	if previous_revision < 0 or previous_revision > _revision or _projection_delta_history.is_empty() or previous_revision < int(_projection_delta_history[0].revision) - 1:
		return {"revision":_revision, "reset":true, "ids":get_projection_ids()}
	var removed: Dictionary = {}
	var upserts: Dictionary = {}
	for change: Dictionary in _projection_delta_history:
		if int(change.revision) <= previous_revision: continue
		for id: Variant in change.removed_ids:
			upserts.erase(String(id))
			removed[String(id)] = true
		for upsert_id: Variant in change.upserts:
			var id := String(upsert_id)
			removed.erase(id)
			upserts[id] = true
	return {"revision":_revision, "reset":false, "removed_ids":removed.keys(), "upsert_ids":upserts.keys()}


## Nur geaenderte IDs und ihre skalaren Indexdaten; nach verlorenem Verlauf
## wird explizit ein vollstaendiger, isolierter Index als Fallback geliefert.
func get_projection_delta(previous_revision: int) -> Dictionary:
	if previous_revision == _revision:
		return {"revision":_revision, "reset":false, "removed_ids":[], "upserts":[]}
	if previous_revision < 0 or previous_revision > _revision or _projection_delta_history.is_empty() or previous_revision < int(_projection_delta_history[0].revision) - 1:
		return {"revision":_revision, "reset":true, "entries":get_projection_index()}
	var removed: Dictionary = {}
	var upserts: Dictionary = {}
	for change: Dictionary in _projection_delta_history:
		if int(change.revision) <= previous_revision: continue
		for id: Variant in change.removed_ids:
			upserts.erase(String(id))
			removed[String(id)] = true
		for upsert_id: Variant in change.upserts:
			var id := String(upsert_id)
			removed.erase(id)
			upserts[id] = true
	var metadata: Array = []
	for id in upserts:
		var entry: Variant = _projection_authoritative_by_id.get(id)
		if entry is Dictionary: metadata.append(_projection_metadata(entry))
	return {"revision":_revision, "reset":false, "removed_ids":removed.keys(), "upserts":metadata}


## Leichter, ableitbarer Index fuer Filterung und Kontaktgruppen. Er enthaelt
## ausschliesslich unveraenderliche skalare Darstellungsmerkmale; vollstaendige
## Ereignisse werden erst ueber explizit angeforderte IDs kopiert.
func get_projection_index() -> Array:
	_ensure_projection_index()
	return _projection_index.duplicate(true)


func get_entries_by_ids(ids: Array) -> Array:
	var result: Array = []
	for id in ids:
		var entry: Variant = _projection_authoritative_by_id.get(String(id))
		if entry is Dictionary:
			result.append(entry.duplicate(true))
	return result


## Gleiche Kontaktketten wie die bisherige Darstellung, aber nur auf dem
## skalaren Index. Der Abruf der eigentlichen Eintraege bleibt separat.
func build_projection_groups(index: Array, window_msec: int) -> Dictionary:
	var result: Array = []
	var groups: Dictionary = {}
	var collapsed := 0
	var count := 0
	for raw: Variant in index:
		if not raw is Dictionary: continue
		var entry: Dictionary = raw.duplicate()
		if String(entry.get("event_type", "")).strip_edges().to_lower() != "contact_report":
			result.append(entry)
			continue
		var created := int(entry.get("created_msec", 0))
		var key := "%s|%s|%s" % [String(entry.get("fireteam_id", "")).strip_edges().to_lower(), String(entry.get("unit_id", "")).strip_edges(), "contact_report"]
		var group: Dictionary = groups.get(key, {})
		var previous := int(group.get("result_index", -1))
		if previous < 0 or previous >= result.size() or absi(created - int(group.get("last_seen_msec", 0))) > window_msec:
			entry["repeat_count"] = 1
			entry["collapsed_event_ids"] = [String(entry.get("event_id", ""))]
			groups[key] = {"result_index":result.size(), "last_seen_msec":created}
			result.append(entry)
			count += 1
			continue
		var retained: Dictionary = result[previous]
		var ids: Array = retained.collapsed_event_ids.duplicate()
		ids.append(String(entry.get("event_id", "")))
		if created > int(retained.get("created_msec", 0)): retained = entry
		retained["repeat_count"] = ids.size()
		retained["collapsed_event_ids"] = ids
		result[previous] = retained
		group["last_seen_msec"] = created
		groups[key] = group
		collapsed += 1
	return {"entries":result, "contact_group_count":count, "collapsed_repeat_count":collapsed}

## Materialisiert nur die angeforderten Gruppenvertreter. Gruppierungsdaten
## werden separat kopiert; keine Referenz auf den Owner oder den Index entweicht.
func get_projection_window(groups: Array, offset: int, limit: int, expected_revision: int) -> Array:
	if expected_revision != _revision: return []
	var result: Array = []
	var start := clampi(offset, 0, groups.size())
	var end := mini(groups.size(), start + maxi(limit, 0))
	for index in range(start, end):
		var group: Variant = groups[index]
		if not group is Dictionary: continue
		var source: Variant = _projection_authoritative_by_id.get(String(group.get("event_id", "")))
		if not source is Dictionary: continue
		var entry: Dictionary = source.duplicate(true)
		if group.has("repeat_count"):
			entry["repeat_count"] = int(group.repeat_count)
			entry["collapsed_event_ids"] = Array(group.get("collapsed_event_ids", [])).duplicate()
		result.append(entry)
	return result


func _ensure_projection_index() -> void:
	if _projection_index_revision == _revision: return
	_projection_index.clear()
	_projection_entries_by_id.clear()
	# Gleiche Zeitstempel wie get_snapshot(newest_first=true): IDs aufsteigend.
	var last := _entries.size() - 1
	while last >= 0:
		var first := last
		var timestamp: int = int(_entries[last].get("created_msec", 0))
		while first > 0 and int(_entries[first - 1].get("created_msec", 0)) == timestamp:
			first -= 1
		for index in range(first, last + 1):
			var entry: Dictionary = _entries[index]
			var id := String(entry.get("event_id", ""))
			_projection_entries_by_id[id] = entry
			_projection_index.append(_projection_metadata(entry))
		last = first - 1
	_projection_index_revision = _revision

func get_revision() -> int:
	return _revision


func get_snapshot_if_changed(previous_revision: int, options: Dictionary = {}) -> Dictionary:
	if previous_revision == _revision:
		return {"revision": _revision, "changed": false, "entries": []}
	return {"revision": _revision, "changed": true, "entries": get_snapshot(options)}


func get_entry_count() -> int:
	return _entries.size()


func get_contract_snapshot() -> Dictionary:
	return {
		"max_entries": max_entries,
		"entry_count": _entries.size(),
		"dedupe_key_count": _dedupe_keys.size(),
		"read_only_adapter": true,
		"source": TACTICAL_COMMUNICATION_EVENT_SCRIPT.SOURCE_ID,
	}


static func normalize_tactical_communication_event(event_variant) -> Dictionary:
	var event_dict: Dictionary = _coerce_event_dictionary(event_variant)
	if event_dict.is_empty():
		return {}
	var event = TACTICAL_COMMUNICATION_EVENT_SCRIPT.call("from_dict", event_dict)
	if event == null or not event.has_method("to_snapshot"):
		return {}
	var snapshot: Dictionary = Dictionary(event.call("to_snapshot"))
	if String(snapshot.get("event_id", "")).strip_edges().is_empty():
		return {}
	var priority: int = clampi(int(snapshot.get("priority", 0)), TACTICAL_COMMUNICATION_EVENT_SCRIPT.PRIORITY_LOW, TACTICAL_COMMUNICATION_EVENT_SCRIPT.PRIORITY_CRITICAL)
	var created_msec: int = maxi(int(snapshot.get("created_msec", 0)), 0)
	var event_type: String = String(snapshot.get("event_type", "")).strip_edges().to_lower()
	var entry: Dictionary = {
		"event_id": String(snapshot.get("event_id", "")).strip_edges(),
		"event_type": event_type,
		"category": _category_for_event_type(event_type),
		"severity": _severity_for_priority(priority),
		"priority": priority,
		"created_msec": created_msec,
		"timestamp_seconds": float(created_msec) / 1000.0,
		"fireteam_id": String(snapshot.get("fireteam_id", "")).strip_edges().to_lower(),
		"unit_id": String(snapshot.get("unit_id", "")).strip_edges(),
		"short_text": String(snapshot.get("short_text", snapshot.get("map_label", ""))).strip_edges(),
		"detail_text": String(snapshot.get("detail_text", "")).strip_edges(),
		"map_label": String(snapshot.get("map_label", "")).strip_edges(),
		"phase": maxi(int(snapshot.get("phase", 0)), 0),
		"channels": PackedStringArray(snapshot.get("channels", PackedStringArray())),
		"cooldown_key": String(snapshot.get("cooldown_key", "")).strip_edges(),
		"source": String(snapshot.get("source", TACTICAL_COMMUNICATION_EVENT_SCRIPT.SOURCE_ID)).strip_edges(),
		"visual_only": bool(snapshot.get("visual_only", true)),
	}
	if typeof(snapshot.get("anchor_position", null)) == TYPE_VECTOR2:
		entry["anchor_position"] = Vector2(snapshot.get("anchor_position"))
	if typeof(snapshot.get("target_position", null)) == TYPE_VECTOR2:
		entry["target_position"] = Vector2(snapshot.get("target_position"))
	return entry


static func _coerce_event_dictionary(event_variant) -> Dictionary:
	if typeof(event_variant) == TYPE_DICTIONARY:
		return Dictionary(event_variant).duplicate(true)
	if event_variant is Object and event_variant.has_method("to_dict"):
		return Dictionary(event_variant.call("to_dict")).duplicate(true)
	if event_variant is Object and event_variant.has_method("to_snapshot"):
		return Dictionary(event_variant.call("to_snapshot")).duplicate(true)
	return {}


static func _severity_for_priority(priority: int) -> String:
	if priority >= TACTICAL_COMMUNICATION_EVENT_SCRIPT.PRIORITY_CRITICAL:
		return "critical"
	if priority >= TACTICAL_COMMUNICATION_EVENT_SCRIPT.PRIORITY_HIGH:
		return "warning"
	if priority >= TACTICAL_COMMUNICATION_EVENT_SCRIPT.PRIORITY_NORMAL:
		return "info"
	return "low"


static func _category_for_event_type(event_type: String) -> String:
	match TACTICAL_COMMUNICATION_EVENT_SCRIPT.call("normalize_event_type", event_type):
		TACTICAL_COMMUNICATION_EVENT_SCRIPT.EVENT_CONTACT_REPORT, TACTICAL_COMMUNICATION_EVENT_SCRIPT.EVENT_FRIENDLY_FIRE:
			return "contact"
		TACTICAL_COMMUNICATION_EVENT_SCRIPT.EVENT_CANNOT_EXECUTE, TACTICAL_COMMUNICATION_EVENT_SCRIPT.EVENT_NEEDS_ORDERS:
			return "command"
		TACTICAL_COMMUNICATION_EVENT_SCRIPT.EVENT_OBJECTIVE_PROGRESS, TACTICAL_COMMUNICATION_EVENT_SCRIPT.EVENT_OBJECTIVE_COMPLETE:
			return "objective"
		TACTICAL_COMMUNICATION_EVENT_SCRIPT.EVENT_AIR_ASSET_THREATENED, TACTICAL_COMMUNICATION_EVENT_SCRIPT.EVENT_AIR_ASSET_DESTROYED:
			return "air_asset"
		TACTICAL_COMMUNICATION_EVENT_SCRIPT.EVENT_BOUNDING_ROTATION, TACTICAL_COMMUNICATION_EVENT_SCRIPT.EVENT_BREAKOUT_ADAPTATION:
			return "movement"
		TACTICAL_COMMUNICATION_EVENT_SCRIPT.EVENT_PLAN_ROLE_ASSIGNED, TACTICAL_COMMUNICATION_EVENT_SCRIPT.EVENT_PHASE_STARTED, TACTICAL_COMMUNICATION_EVENT_SCRIPT.EVENT_PHASE_COMPLETED:
			return "plan"
		_:
			return "status"


func _dedupe_key_for_entry(entry: Dictionary) -> String:
	var event_id: String = String(entry.get("event_id", "")).strip_edges()
	if not event_id.is_empty():
		return "event_id:%s" % event_id
	var cooldown_key: String = String(entry.get("cooldown_key", "")).strip_edges()
	if not cooldown_key.is_empty():
		return "cooldown:%s" % cooldown_key
	return ""


func _sort_entries() -> void:
	_entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var a_time: int = int(a.get("created_msec", 0))
		var b_time: int = int(b.get("created_msec", 0))
		if a_time == b_time:
			return String(a.get("event_id", "")) < String(b.get("event_id", ""))
		return a_time < b_time
	)


func _trim_to_max_entries() -> void:
	_sort_entries()
	while _entries.size() > max_entries:
		var removed: Dictionary = Dictionary(_entries.pop_front())
		var dedupe_key: String = _dedupe_key_for_entry(removed)
		if not dedupe_key.is_empty():
			_dedupe_keys.erase(dedupe_key)

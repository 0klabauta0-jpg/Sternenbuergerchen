extends RefCounted
## Read-only presentation index. Stores IDs and scalar summaries; materializes
## full event dictionaries only when an explicit visible range is requested.
var _owner: RefCounted
var _revision := -1
var _rows: Array = []
var _synthetic: Array = []
var _text_cache: Dictionary = {}
var _format_build_count := 0
var _generation := 0
const PRESENTER: GDScript = preload("res://scripts/ui/tactical_hud_language_presenter.gd")
const TEAM_COLORS: GDScript = preload("res://scripts/tactical/trupp_farben.gd")

func configure(owner: RefCounted, revision: int, known_ids: Dictionary, window_msec: int = 5000) -> void:
	if _owner != owner: _text_cache.clear()
	_owner = owner
	_revision = revision
	_generation += 1
	_synthetic.clear()
	_rows.clear()
	var input := known_ids.keys()
	input.sort_custom(func(a: Variant, b: Variant) -> bool:
		var left := int(_owner.call("get_projection_value", String(a), "created_msec", _revision))
		var right := int(_owner.call("get_projection_value", String(b), "created_msec", _revision))
		return String(a) < String(b) if left == right else left > right
	)
	var groups: Dictionary = {}
	for id_value: Variant in input:
		var id := String(id_value)
		var event_type := String(_owner.call("get_projection_value", id, "event_type", _revision)).strip_edges().to_lower()
		if event_type != "contact_report":
			_rows.append({"id":id})
			continue
		var time := int(_owner.call("get_projection_value", id, "created_msec", _revision))
		var team := String(_owner.call("get_projection_value", id, "fireteam_id", _revision)).strip_edges().to_lower()
		var unit := String(_owner.call("get_projection_value", id, "unit_id", _revision)).strip_edges()
		var key := "%s|%s|contact_report" % [team, unit]
		var previous: Dictionary = groups.get(key, {})
		var position := int(previous.get("index", -1))
		if position < 0 or absi(time - int(previous.get("last", 0))) > window_msec:
			groups[key] = {"index":_rows.size(), "last":time}
			_rows.append({"id":id, "ids":[id]})
			continue
		var row: Dictionary = _rows[position]
		row.ids.append(id)
		if time > int(_owner.call("get_projection_value", String(row.id), "created_msec", _revision)): row.id = id
		previous.last = time
		groups[key] = previous

	var valid_keys: Dictionary = {}
	for row: Dictionary in _rows: valid_keys["owner:" + String(row.id)] = true
	for key: Variant in _text_cache.keys():
		if not valid_keys.has(String(key)): _text_cache.erase(key)

func add_synthetic(entry: Dictionary) -> void:
	if entry.is_empty() or not bool(PRESENTER.call("event_applies", entry)): return
	var position := _synthetic.size()
	_synthetic.append(entry.duplicate(true))
	_rows.append({"id":String(entry.get("event_id", "")), "synthetic_index":position})
	_generation += 1

func remove_event_id(id: String) -> void:
	for index in range(_rows.size() - 1, -1, -1):
		if String(_rows[index].id) == id: _rows.remove_at(index)
	_generation += 1

func generation() -> int: return _generation
func row_count() -> int: return _rows.size()
func row_key(index: int) -> String:
	if index < 0 or index >= _rows.size(): return ""
	var row: Dictionary = _rows[index]
	return ("synthetic:%d:" % int(row.synthetic_index) if row.has("synthetic_index") else "owner:") + String(row.id)

func value(index: int, key: String) -> Variant:
	if index < 0 or index >= _rows.size(): return null
	var row: Dictionary = _rows[index]
	if key == "event_id": return String(row.id)
	if key == "repeat_count": return Array(row.get("ids", [])).size() if row.has("ids") else 0
	var result: Variant = Dictionary(_synthetic[int(row.synthetic_index)]).get(key) if row.has("synthetic_index") else _owner.call("get_projection_value", String(row.id), key, _revision)
	# Only scalar metadata can cross this boundary.
	if result is String or result is StringName or result is int or result is float or result is bool or result == null: return result
	return null
# Formatted text stays in the projection owner. Unchanged rows reuse their
# previous immutable String even when another event changes the revision.
func formatted_text(index: int, labels: Dictionary) -> String:
	if index < 0 or index >= _rows.size(): return ""
	var row: Dictionary = _rows[index]
	var id := String(row.id)
	var team_id := String(value(index, "fireteam_id")).strip_edges().to_lower()
	var team := team_id.to_upper()
	var label := String(labels.get(team_id, "")).strip_edges()
	if not label.is_empty(): team = label
	if not team.is_empty(): team = String(TEAM_COLORS.call("display_name", team_id, team))
	var raw := String(value(index, "short_text")).strip_edges()
	if raw.is_empty(): raw = String(value(index, "event_type")).strip_edges().replace("_", " ").to_upper()
	var repeats := maxi(int(value(index, "repeat_count")), 1)
	var signature := [raw, team, repeats]
	var cache_key := ("synthetic:" if row.has("synthetic_index") else "owner:") + id
	var cached: Dictionary = _text_cache.get(cache_key, {})
	if cached.get("signature") == signature: return String(cached.text)
	_format_build_count += 1
	var text := String(Dictionary(PRESENTER.call("event_text_snapshot", raw)).get("display_text", raw))
	if repeats > 1: text = "%s x%d" % [text, repeats]
	if not team.is_empty(): text = "%s %s" % [team, text]
	_text_cache[cache_key] = {"signature":signature, "text":text}
	return text

func materialize(indices: Array) -> Array:
	if _owner == null or int(_owner.call("get_revision")) != _revision: return []
	var groups: Array = []
	for index: int in indices:
		if index < 0 or index >= _rows.size(): continue
		var row: Dictionary = _rows[index]
		if row.has("synthetic_index"): continue
		var group := {"event_id":String(row.id)}
		if row.has("ids"):
			group["repeat_count"] = row.ids.size()
			group["collapsed_event_ids"] = row.ids.duplicate()
		groups.append(group)
	var entries: Array = _owner.call("get_projection_window", groups, 0, groups.size(), _revision)
	var by_id: Dictionary = {}
	for entry: Dictionary in entries: by_id[String(entry.event_id)] = entry
	var result: Array = []
	for index: int in indices:
		if index < 0 or index >= _rows.size(): continue
		var row: Dictionary = _rows[index]
		if row.has("synthetic_index"): result.append(Dictionary(_synthetic[int(row.synthetic_index)]).duplicate(true))
		elif by_id.has(String(row.id)): result.append(by_id[String(row.id)])
	return result

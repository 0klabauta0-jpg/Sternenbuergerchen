extends RefCounted
## Rückgängig/Wiederholen für alles, was ein E2-Objekt ausserhalb seiner Kachel schreibt (Editor-Verdrahtung 28.11.2026).
## Ein Rückgängig-Eintrag des Editors trägt unter "extern_before" einen Schnappschuss der E2-eigenen Anker:
##   Karte:    Marker mit Kennung "e2_..." und die einmaligen E2-Markertypen (spawn_alpha usw.)
##   Szenario: interaction_points "e2_...", enemy_groups "e2_...", patrol_bindings auf "e2_gegner_...", resource_sites "e2_..."
##             und, falls sich die E2-Gruppen geändert haben, wave_config und vertical_slice.finite_enemy_roster.
## Alles andere (fremde Marker, andere Gruppen, andere Szenariofelder) bleibt beim Rückgängig unberührt.
## Einmalige Marker teilen ihre Kennung mit dem Marker-Werkzeug (spawn_alpha usw.). Beim Wiederherstellen fasst restore sie
## deshalb nur an, wenn eine Kachel der Transaktion das passende E2-Markerobjekt trägt (single_marker_scope, Befund ED2 04.12.2026).

const BESTUECKEN: GDScript = preload("res://scripts/editor/editor_bestuecken.gd")
const MARKER_CATALOG: GDScript = preload("res://scripts/terrain/terrain_marker_catalog.gd")


static func _is_owned_marker(marker_id: String) -> bool:
	if marker_id.begins_with("e2_"):
		return true
	for type_id_variant in BESTUECKEN.TYPES.keys():
		var info: Dictionary = Dictionary(BESTUECKEN.TYPES[type_id_variant])
		if String(info.get("kind", "")) == BESTUECKEN.KIND_MARKER and String(info.get("marker_type", "")) == marker_id \
				and bool(MARKER_CATALOG.call("is_single_instance", marker_id)):
			return true
	return false


## Gehört dieser Marker zu einem gesetzten E2-Objekt (Anker)? Solche Marker werden auf der Karte nicht einzeln angeklickt:
## Auswählen, Löschen und Ziehen meinen das Objekt auf der Kachel, nicht seinen Marker.
static func is_anchor_marker(map_data: Object, marker_id: String) -> bool:
	if map_data == null:
		return false
	if marker_id.begins_with("e2_"):
		return true
	if not _is_owned_marker(marker_id):
		return false
	for type_id_variant in BESTUECKEN.TYPES.keys():
		var info: Dictionary = Dictionary(BESTUECKEN.TYPES[type_id_variant])
		if String(info.get("marker_type", "")) != marker_id:
			continue
		for tile_variant in Array(map_data.call("get_tiles")):
			if String(tile_variant.get("object_type_id")).strip_edges().to_lower() == String(type_id_variant):
				return true
	return false


## Einmalige Markertypen, deren E2-Markerobjekt auf einer Kachel der Transaktion liegt: im gesicherten Stand (tile_dict)
## oder im aktuellen Stand derselben Kachel. Vor dem Zurückschreiben der Kacheln aufrufen.
static func single_marker_scope(tile_states: Array, map_data: Object) -> Dictionary:
	var scope: Dictionary = {}
	for state_variant in tile_states:
		var state: Dictionary = Dictionary(state_variant)
		var type_ids: Array = [Dictionary(state.get("tile_dict", {})).get("object_type_id", "")]
		var tile = map_data.call("get_tile_at_grid", state.get("grid_position", Vector2i(-1, -1))) if map_data != null else null
		if tile != null:
			type_ids.append(tile.get("object_type_id"))
		for type_id_variant in type_ids:
			var info: Dictionary = Dictionary(BESTUECKEN.TYPES.get(String(type_id_variant).strip_edges().to_lower(), {}))
			var marker_type: String = String(info.get("marker_type", ""))
			if String(info.get("kind", "")) == BESTUECKEN.KIND_MARKER and bool(MARKER_CATALOG.call("is_single_instance", marker_type)):
				scope[marker_type] = true
	return scope


static func _in_scope(marker_id: String, single_scope: Dictionary) -> bool:
	return marker_id.begins_with("e2_") or single_scope.has(marker_id)


## Feld des E2-Objekts, zu dem dieser Ankermarker gehört; (-1, -1), wenn keine Kachel ihn trägt.
static func anchor_tile_grid(map_data: Object, marker_id: String) -> Vector2i:
	if map_data == null:
		return Vector2i(-1, -1)
	for tile_variant in Array(map_data.call("get_tiles")):
		var type_key: String = String(tile_variant.get("object_type_id")).strip_edges().to_lower()
		if BESTUECKEN.TYPES.has(type_key) and BESTUECKEN.marker_id_for(type_key, BESTUECKEN.tile_suffix(tile_variant)) == marker_id:
			return Vector2i(tile_variant.get("grid_position"))
	return Vector2i(-1, -1)


static func _filter(items: Array, field: String, prefix: String) -> Array:
	var result: Array = []
	for item_variant in items:
		if typeof(item_variant) == TYPE_DICTIONARY and String(Dictionary(item_variant).get(field, "")).begins_with(prefix):
			result.append(Dictionary(item_variant).duplicate(true))
	return result


static func _others(items: Array, field: String, prefix: String) -> Array:
	var result: Array = []
	for item_variant in items:
		if typeof(item_variant) != TYPE_DICTIONARY or not String(Dictionary(item_variant).get(field, "")).begins_with(prefix):
			result.append(item_variant)
	return result


static func capture(map_data: Object, scenario: Object) -> Dictionary:
	var state: Dictionary = {"markers": {}, "points": [], "groups": [], "bindings": [], "sites": [], "wave": {}, "finite": null}
	var markers: Dictionary = {}
	if map_data != null:
		for marker_id_variant in PackedStringArray(map_data.call("get_marker_ids")):
			var marker_id: String = String(marker_id_variant)
			if _is_owned_marker(marker_id):
				markers[marker_id] = map_data.call("get_marker_record", marker_id)
		state["markers"] = markers
	if scenario != null:
		var slice: Dictionary = Dictionary(scenario.get("vertical_slice"))
		state["points"] = _filter(Array(slice.get("interaction_points", [])), "interaction_id", "e2_")
		state["groups"] = _filter(Array(scenario.get("enemy_groups")), "group_id", "e2_")
		state["bindings"] = _filter(Array(scenario.get("patrol_bindings")), "target_id", "e2_gegner_")
		state["sites"] = _filter(Array(slice.get("resource_sites", [])), "id", "e2_")
		state["wave"] = Dictionary(scenario.get("wave_config")).duplicate(true)
		state["finite"] = slice.get("finite_enemy_roster", null)
	return state


## Stellt den Schnappschuss wieder her. Gibt true zurück, wenn sich etwas geändert hat.
## single_scope: einmalige Markertypen, die diese Transaktion besitzt (single_marker_scope); alle anderen bleiben stehen.
static func restore(state: Dictionary, map_data: Object, scenario: Object, single_scope: Dictionary) -> bool:
	if state.is_empty():
		return false
	var changed: bool = false
	if map_data != null:
		var wanted_markers: Dictionary = Dictionary(state.get("markers", {}))
		for marker_id_variant in PackedStringArray(map_data.call("get_marker_ids")):
			var marker_id: String = String(marker_id_variant)
			if _is_owned_marker(marker_id) and _in_scope(marker_id, single_scope) and not wanted_markers.has(marker_id):
				map_data.call("remove_marker", marker_id)
				changed = true
		for marker_id_variant in wanted_markers.keys():
			if not _in_scope(String(marker_id_variant), single_scope):
				continue
			var record: Dictionary = Dictionary(wanted_markers[marker_id_variant])
			if Dictionary(map_data.call("get_marker_record", String(marker_id_variant))) != record:
				map_data.call("restore_marker_record", String(marker_id_variant), record)
				changed = true
	if scenario != null:
		var slice: Dictionary = Dictionary(scenario.get("vertical_slice")).duplicate(true)
		var points_now: Array = Array(slice.get("interaction_points", []))
		var points_new: Array = _others(points_now, "interaction_id", "e2_")
		points_new.append_array(Array(state.get("points", [])).duplicate(true))
		if points_now != points_new:
			slice["interaction_points"] = points_new
			changed = true
		var sites_now: Array = Array(slice.get("resource_sites", []))
		var sites_new: Array = _others(sites_now, "id", "e2_")
		sites_new.append_array(Array(state.get("sites", [])).duplicate(true))
		if sites_now != sites_new:
			if sites_new.is_empty():
				slice.erase("resource_sites")
			else:
				slice["resource_sites"] = sites_new
			changed = true
		var groups_now: Array = Array(scenario.get("enemy_groups"))
		var e2_groups_before: Array = _filter(groups_now, "group_id", "e2_")
		var groups_new: Array = _others(groups_now, "group_id", "e2_")
		groups_new.append_array(Array(state.get("groups", [])).duplicate(true))
		var groups_changed: bool = e2_groups_before != Array(state.get("groups", []))
		if groups_changed:
			scenario.set("enemy_groups", groups_new)
			changed = true
		var bindings_now: Array = Array(scenario.get("patrol_bindings"))
		var bindings_new: Array = _others(bindings_now, "target_id", "e2_gegner_")
		bindings_new.append_array(Array(state.get("bindings", [])).duplicate(true))
		if bindings_now != bindings_new:
			scenario.set("patrol_bindings", bindings_new)
			changed = true
		if groups_changed:
			scenario.set("wave_config", Dictionary(state.get("wave", {})).duplicate(true))
			if state.get("finite") == null:
				slice.erase("finite_enemy_roster")
			else:
				slice["finite_enemy_roster"] = state.get("finite")
		scenario.set("vertical_slice", slice)
	return changed

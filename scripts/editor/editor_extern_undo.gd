extends RefCounted
## Rückgängig/Wiederholen für alles, was ein E2-Objekt ausserhalb seiner Kachel schreibt (Editor-Verdrahtung 28.11.2026).
## Ein Rückgängig-Eintrag des Editors trägt unter "extern_before" einen Schnappschuss der E2-eigenen Anker:
##   Karte:    Marker mit Kennung "e2_..." und die einmaligen E2-Markertypen (spawn_alpha usw.)
##   Szenario: interaction_points "e2_...", enemy_groups "e2_...", patrol_bindings auf "e2_gegner_...", resource_sites "e2_..."
##             und, falls sich die E2-Gruppen geändert haben, wave_config und vertical_slice.finite_enemy_roster.
## Alles andere (fremde Marker, andere Gruppen, andere Szenariofelder) bleibt beim Rückgängig unberührt.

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
static func restore(state: Dictionary, map_data: Object, scenario: Object) -> bool:
	if state.is_empty():
		return false
	var changed: bool = false
	if map_data != null:
		var wanted_markers: Dictionary = Dictionary(state.get("markers", {}))
		for marker_id_variant in PackedStringArray(map_data.call("get_marker_ids")):
			var marker_id: String = String(marker_id_variant)
			if _is_owned_marker(marker_id) and not wanted_markers.has(marker_id):
				map_data.call("remove_marker", marker_id)
				changed = true
		for marker_id_variant in wanted_markers.keys():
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

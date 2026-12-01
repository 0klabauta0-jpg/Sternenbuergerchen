# Missionscontroller-Aufteilung R2a · Umstellliste Controller → MissionTransportState (01.12.2026)

Basis: `0927262e4`, Controller `scripts/tests/mission_tactical_sandbox_controller.gd`. Owner: `scripts/mission/mission_transport_state.gd`.
Maschinenlesbar daneben: `MISSIONSCONTROLLER_AUFTEILUNG_R2A_PATCHPLAN_2026_12_01.json` (Array aus {method, kind, base_lines, old, new}).

**Anwenden:** Einträge in Listenreihenfolge, jeweils `text.replace(old, new, 1)`. Datei mit LF lesen/schreiben (`newline=""`).
**Geprüft (Generator, gegen Basis):** jeder `old` kommt im Basiscontroller genau einmal vor, auch während der sequentiellen Anwendung; Zeilenbereiche überlappen nicht; nach Anwendung bleibt **keine** direkte Schreibstelle (Zuweisung, `+=`/`-=`, Index-Zuweisung, `.erase/.clear/.merge`) auf die zehn G4-Felder ausserhalb der Property-Blöcke.
Kein Godot-Lauf (Baseline läuft parallel).

Umfang: 48 Einträge = 5 Deklarationen, 42 Schreiber, 1 Hotpath (dort zugleich 2 Schreiber). Lesestellen bleiben über die Referenz-Properties.

Hinweise für den Integrator
- `_transport_state` ist als `RefCounted` typisiert: Rückgaben sind Variant, daher keine `:=`-Inferenz (Eintrag Abholung nutzt `var craft_id: String =`).
- `_next_drop_choice` zeigt auf `_transport_state.next_drop_choice`; die Property `_pilot_stays_aboard_by_craft` aus Runde 1 bleibt unverändert.
- Reihenfolgeänderung ohne Wirkung: In `_deploy_next_embarked_unit_for_sequence`/`_deploy_next_embarked_unit` wird `mark_deployed` erst nach Berechnung der Absetzposition gerufen (dazwischen keine Lesezugriffe auf G4).
- `begin_polisa_service_return_landing` nutzt `note_embarked` (nur embarked setzen, deployed/Position bleiben – wie bisher), nicht `mark_embarked`.
- `_advance_selected_team_boarding`: Owner schreibt elapsed/poll aller Aufträge fort und liefert die fälligen Trupps; Prüfung, Texte und Beenden bleiben im Controller (request_campaign_crew_boarding schreibt keine Boarding-Aufträge, daher gleiche Reihenfolge der Wirkungen).
- Hotpath `_apply_drop_presence_state_to_units`: Referenzen einmal lokal; Voraussetzung (gilt heute): innerhalb der Schleife ersetzt niemand die Dicts (nur `set_deployed_position` in dieselbe Referenz).

Nicht abgedeckte Schreibstellen: keine im Controller. Außerhalb (bewusst unverändert): `transport_checkpoint.publish` (`owner.set` → Property-Setter, ohne Kopie), Testcode über `set(...)`/Referenz (56 Dateien).


## 1. Deklaration Pilotwahl/Transport-Owner · declaration (Basiszeilen 724-725)

alt:
```gdscript
const TRANSPORT_NEXT_DROP_CHOICE = preload("res://scripts/mission/transport_next_drop_choice.gd")
var _next_drop_choice: RefCounted = TRANSPORT_NEXT_DROP_CHOICE.new()
```
neu:
```gdscript
const TRANSPORT_NEXT_DROP_CHOICE = preload("res://scripts/mission/transport_next_drop_choice.gd")
const MISSION_TRANSPORT_STATE = preload("res://scripts/mission/mission_transport_state.gd")
# MCA-R2a: Transportbesatzung/Praesenz (Planung) liegt allein in _transport_state; die Felder unten sind Referenz-Properties.
var _transport_state: RefCounted = MISSION_TRANSPORT_STATE.new()
var _next_drop_choice: RefCounted = _transport_state.next_drop_choice
```

## 2. Deklaration Praesenz/Trupp-Flags · declaration (Basiszeilen 731-735)

alt:
```gdscript
var _embarked_unit_ids: Dictionary = {}
var _deployed_unit_ids: Dictionary = {}
var _deployed_unit_positions: Dictionary = {}
var _runtime_activation_pending_fireteam_ids: Dictionary = {}
var _post_drop_security_pending_fireteam_ids: Dictionary = {}
```
neu:
```gdscript
var _embarked_unit_ids: Dictionary:
	get:
		return _transport_state.embarked_raw()
	set(value):
		_transport_state.replace_presence(value, null, null)
var _deployed_unit_ids: Dictionary:
	get:
		return _transport_state.deployed_raw()
	set(value):
		_transport_state.replace_presence(null, value, null)
var _deployed_unit_positions: Dictionary:
	get:
		return _transport_state.positions_raw()
	set(value):
		_transport_state.replace_presence(null, null, value)
var _runtime_activation_pending_fireteam_ids: Dictionary:
	get:
		return _transport_state.activation_raw()
	set(value):
		_transport_state.replace_activation(value)
var _post_drop_security_pending_fireteam_ids: Dictionary:
	get:
		return _transport_state.security_raw()
	set(value):
		_transport_state.replace_security(value)
```

## 3. Deklaration Kampagnen-Abholung · declaration (Basiszeilen 39648-39650)

alt:
```gdscript
var _campaign_extraction_craft_id: String = ""
var _campaign_extraction_poll: float = 0.0
var _campaign_extraction_elapsed: float = 0.0
```
neu:
```gdscript
var _campaign_extraction_craft_id: String:
	get:
		return _transport_state.extraction_craft_id()
	set(value):
		_transport_state.set_extraction_craft_id(value)
var _campaign_extraction_poll: float:
	get:
		return _transport_state.extraction_poll()
	set(value):
		_transport_state.set_extraction_timing(value, _transport_state.extraction_elapsed())
var _campaign_extraction_elapsed: float:
	get:
		return _transport_state.extraction_elapsed()
	set(value):
		_transport_state.set_extraction_timing(_transport_state.extraction_poll(), value)
```

## 4. Deklaration Trupp-Boarding · declaration (Basiszeilen 39875-39875)

alt:
```gdscript
var _selected_team_boarding_requests:Dictionary={}
```
neu:
```gdscript
var _selected_team_boarding_requests: Dictionary:
	get:
		return _transport_state.team_boarding_raw()
	set(value):
		_transport_state.replace_team_boarding(value)
```

## 5. Deklaration Landungen · declaration (Basiszeilen 40220-40220)

alt:
```gdscript
var _field_landing_by_craft: Dictionary = {}
```
neu:
```gdscript
var _field_landing_by_craft: Dictionary:
	get:
		return _transport_state.landings_raw()
	set(value):
		_transport_state.replace_landings(value)
```

## 6. set_planning_state · writer (Basiszeilen 1384-1389)

alt:
```gdscript
	if planning_state.has("embarked_unit_ids"):
		_embarked_unit_ids = _build_drop_unit_state_dict(Array(planning_state.get("embarked_unit_ids", [])))
	if planning_state.has("deployed_unit_ids"):
		_deployed_unit_ids = _build_drop_unit_state_dict(Array(planning_state.get("deployed_unit_ids", [])))
	if planning_state.has("deployed_unit_positions"):
		_deployed_unit_positions = _sanitize_deployed_unit_positions(Dictionary(planning_state.get("deployed_unit_positions", {})))
```
neu:
```gdscript
	if planning_state.has("embarked_unit_ids"):
		_transport_state.replace_presence(_build_drop_unit_state_dict(Array(planning_state.get("embarked_unit_ids", []))), null, null)
	if planning_state.has("deployed_unit_ids"):
		_transport_state.replace_presence(null, _build_drop_unit_state_dict(Array(planning_state.get("deployed_unit_ids", []))), null)
	if planning_state.has("deployed_unit_positions"):
		_transport_state.replace_presence(null, null, _sanitize_deployed_unit_positions(Dictionary(planning_state.get("deployed_unit_positions", {}))))
```

## 7. apply_meta_transport_planning_delta · writer (Basiszeilen 1503-1504)

alt:
```gdscript
	if delta.has("embarked_unit_ids"):
		_embarked_unit_ids = _build_drop_unit_state_dict(Array(delta["embarked_unit_ids"]))
```
neu:
```gdscript
	if delta.has("embarked_unit_ids"):
		_transport_state.replace_presence(_build_drop_unit_state_dict(Array(delta["embarked_unit_ids"])), null, null)
```

## 8. apply_authoritative_mission_dropship_snapshot · writer (Basiszeilen 2600-2601)

alt:
```gdscript
	_deployed_unit_ids = _build_drop_unit_state_dict(Array(dropship_snapshot.get("deployed_unit_ids", [])))
	_embarked_unit_ids = _build_drop_unit_state_dict(Array(dropship_snapshot.get("embarked_unit_ids", [])))
```
neu:
```gdscript
	# Host-Snapshot ersetzt nur deployed/embarked; Positionen bleiben (wie bisher).
	_transport_state.replace_presence(_build_drop_unit_state_dict(Array(dropship_snapshot.get("embarked_unit_ids", []))), _build_drop_unit_state_dict(Array(dropship_snapshot.get("deployed_unit_ids", []))), null)
```

## 9. _sync_selected_mission_dropship_payload_presence_from_card · writer (Basiszeilen 12868-12874)

alt:
```gdscript
	var active_payload_ids: Array = []
	for unit_id_variant in payload_ids:
		var unit_id: String = String(unit_id_variant).strip_edges()
		if unit_id.is_empty() or _deployed_unit_ids.has(unit_id):
			continue
		active_payload_ids.append(unit_id)
	_embarked_unit_ids = _build_drop_unit_state_dict(active_payload_ids)
```
neu:
```gdscript
	var active_payload_ids: Array = _transport_state.rebuild_embarked_from_payload(payload_ids)
```

## 10. _apply_mission_dropship_card_selection · writer (Basiszeilen 12976-12982)

alt:
```gdscript
		var active_payload_ids: Array = []
		for unit_id_variant in payload_ids:
			var unit_id: String = String(unit_id_variant).strip_edges()
			if unit_id.is_empty() or _deployed_unit_ids.has(unit_id):
				continue
			active_payload_ids.append(unit_id)
		_embarked_unit_ids = _build_drop_unit_state_dict(active_payload_ids)
```
neu:
```gdscript
		var active_payload_ids: Array = _transport_state.rebuild_embarked_from_payload(payload_ids)
```

## 11. _apply_authoritative_fireteam_intent · writer (Basiszeilen 2901-2902)

alt:
```gdscript
	var target_position := Vector2(target_variant)
	_post_drop_security_pending_fireteam_ids.erase(fireteam_id)
```
neu:
```gdscript
	var target_position := Vector2(target_variant)
	_transport_state.clear_security(fireteam_id)
```

## 12. register_polisa_recruit_person · writer (Basiszeilen 14471-14473)

alt:
```gdscript
	get_parent().set_meta("singleplayer_visit_identities", visits)
	_deployed_unit_ids[unit_id] = true
	_deployed_unit_positions[unit_id] = (actor as Node2D).global_position
```
neu:
```gdscript
	get_parent().set_meta("singleplayer_visit_identities", visits)
	_transport_state.register_ground(unit_id, (actor as Node2D).global_position)
```

## 13. cancel_polisa_service_transfer (Landung) · writer (Basiszeilen 14581-14581)

alt:
```gdscript
	_parallel_drop_sequences_by_craft.erase(target_id); _field_landing_by_craft.erase(target_id)
```
neu:
```gdscript
	_parallel_drop_sequences_by_craft.erase(target_id); _transport_state.forget_landing(target_id)
```

## 14. cancel_polisa_service_transfer (Praesenz) · writer (Basiszeilen 14584-14584)

alt:
```gdscript
	_deployed_unit_ids[person_id] = true; _deployed_unit_ids.erase(pilot_id)
```
neu:
```gdscript
	_transport_state.register_ground(person_id); _transport_state.forget_deployed(pilot_id)
```

## 15. register_polisa_resident · writer (Basiszeilen 20297-20299)

alt:
```gdscript
	get_parent().set_meta("singleplayer_station_personnel", residents)
	_deployed_unit_ids[unit_id] = true
	_deployed_unit_positions[unit_id] = (actor as Node2D).global_position
```
neu:
```gdscript
	get_parent().set_meta("singleplayer_station_personnel", residents)
	_transport_state.register_ground(unit_id, (actor as Node2D).global_position)
```

## 16. claim_polisa_resident · writer (Basiszeilen 20324-20325)

alt:
```gdscript
	get_parent().set_meta("singleplayer_station_personnel", residents)
	_deployed_unit_positions[unit_id] = (actor as Node2D).global_position
```
neu:
```gdscript
	get_parent().set_meta("singleplayer_station_personnel", residents)
	_transport_state.set_deployed_position(unit_id, (actor as Node2D).global_position)
```

## 17. _sync_initial_runtime_active_units · writer (Basiszeilen 22671-22672)

alt:
```gdscript
		if is_registered:
			_deployed_unit_ids[unit_id] = true
```
neu:
```gdscript
		if is_registered:
			_transport_state.register_ground(unit_id)
```

## 18. request_campaign_crew_boarding · writer (Basiszeilen 14766-14768)

alt:
```gdscript
		_deployed_unit_ids.erase(id)
		_deployed_unit_positions.erase(id)
		_embarked_unit_ids[id] = true
```
neu:
```gdscript
		_transport_state.mark_embarked(id)
```

## 19. _embark_units_for_drop · writer (Basiszeilen 38280-38282)

alt:
```gdscript
		_embarked_unit_ids[unit_id] = true
		_deployed_unit_ids.erase(unit_id)
		_deployed_unit_positions.erase(unit_id)
```
neu:
```gdscript
		_transport_state.mark_embarked(unit_id)
```

## 20. begin_polisa_service_return_landing · writer (Basiszeilen 40747-40749)

alt:
```gdscript
	_field_landing_by_craft[craft_id] = {"ok":true,"requested_lz_position":admission.position,"resolved_lz_position":admission.position,"station_pad_id":String(admission.pad_id),"ground_body_profile":Dictionary(admission.get("ground_body_profile", {})).duplicate(true)}
	_embarked_unit_ids[pilot_id] = true
	_embarked_unit_ids[person_id] = true
```
neu:
```gdscript
	_transport_state.set_landing(craft_id, {"ok":true,"requested_lz_position":admission.position,"resolved_lz_position":admission.position,"station_pad_id":String(admission.pad_id),"ground_body_profile":Dictionary(admission.get("ground_body_profile", {})).duplicate(true)})
	_transport_state.note_embarked(pilot_id)
	_transport_state.note_embarked(person_id)
```

## 21. apply_air_crash · writer (Basiszeilen 20755-20766)

alt:
```gdscript
			_embarked_unit_ids.erase(id)
			if active_sequence:
				_drop_sequence_embarked_unit_ids.erase(id)
			elif _parallel_drop_sequences_by_craft.has(craft_id):
				Dictionary(_parallel_drop_sequences_by_craft[craft_id].get("embarked_unit_ids", {})).erase(id)
			_deployed_unit_ids[id] = true
			_deployed_unit_positions[id] = positions.get(id, Vector2.ZERO)
			var unit: Node = units[id]
			var fireteam_id: String = String(unit.call("get_fireteam_id")).strip_edges().to_lower() if unit.has_method("get_fireteam_id") else ""
			if not fireteam_id.is_empty():
				_post_drop_security_pending_fireteam_ids[fireteam_id] = true
				_runtime_activation_pending_fireteam_ids[fireteam_id] = true
```
neu:
```gdscript
			_transport_state.forget_embarked(id)
			if active_sequence:
				_drop_sequence_embarked_unit_ids.erase(id)
			elif _parallel_drop_sequences_by_craft.has(craft_id):
				Dictionary(_parallel_drop_sequences_by_craft[craft_id].get("embarked_unit_ids", {})).erase(id)
			_transport_state.mark_deployed(id, positions.get(id, Vector2.ZERO))
			var unit: Node = units[id]
			var fireteam_id: String = String(unit.call("get_fireteam_id")).strip_edges().to_lower() if unit.has_method("get_fireteam_id") else ""
			if not fireteam_id.is_empty():
				_transport_state.mark_fireteam_landed(fireteam_id)
```

## 22. _leave_lost_craft_without_cell · writer (Basiszeilen 20797-20798)

alt:
```gdscript
	unit.set_meta("dropship_embarked", false)
	_embarked_unit_ids.erase(id)
```
neu:
```gdscript
	unit.set_meta("dropship_embarked", false)
	_transport_state.forget_embarked(id)
```

## 23. _advance_hex_drop_unit (Praesenz) · writer (Basiszeilen 38743-38745)

alt:
```gdscript
	_embarked_unit_ids.erase(id)
	_deployed_unit_ids[id]=true
	_deployed_unit_positions[id]=result.position_world
```
neu:
```gdscript
	_transport_state.mark_deployed(id, result.position_world)
```

## 24. _advance_hex_drop_unit (Flags) · writer (Basiszeilen 38749-38751)

alt:
```gdscript
	if not fireteam_id.is_empty():
		_post_drop_security_pending_fireteam_ids[fireteam_id]=true
		_runtime_activation_pending_fireteam_ids[fireteam_id]=true
```
neu:
```gdscript
	if not fireteam_id.is_empty():
		_transport_state.mark_fireteam_landed(fireteam_id)
```

## 25. _deploy_next_embarked_unit_for_sequence (Praesenz) · writer (Basiszeilen 38774-38779)

alt:
```gdscript
	_embarked_unit_ids.erase(unit_id)
	_deployed_unit_ids[unit_id] = true
	var lz_position: Vector2 = _coerce_vector2_value(sequence.get("lz_position", Vector2.ZERO), Vector2.ZERO)
	var approach_angle: String = _sanitize_approach_angle_name(String(sequence.get("approach_angle", "NW")))
	var deploy_position: Vector2 = lz_position + _get_unload_offset(unload_index, approach_angle)
	_deployed_unit_positions[unit_id] = deploy_position
```
neu:
```gdscript
	var lz_position: Vector2 = _coerce_vector2_value(sequence.get("lz_position", Vector2.ZERO), Vector2.ZERO)
	var approach_angle: String = _sanitize_approach_angle_name(String(sequence.get("approach_angle", "NW")))
	var deploy_position: Vector2 = lz_position + _get_unload_offset(unload_index, approach_angle)
	_transport_state.mark_deployed(unit_id, deploy_position)
```

## 26. _deploy_next_embarked_unit_for_sequence (Flags) · writer (Basiszeilen 38796-38801)

alt:
```gdscript
		_post_drop_security_pending_fireteam_ids[fireteam_id] = true
		if preview_mode:
			_maybe_start_active_phase_for_fireteam(fireteam_id)
		else:
			_runtime_activation_pending_fireteam_ids[fireteam_id] = true
	_last_command_text = "AB %d/%d" % [int(sequence.get("unit_index", 0)), units.size()]
```
neu:
```gdscript
		_transport_state.mark_security_pending(fireteam_id)
		if preview_mode:
			_maybe_start_active_phase_for_fireteam(fireteam_id)
		else:
			_transport_state.mark_activation_pending(fireteam_id)
	_last_command_text = "AB %d/%d" % [int(sequence.get("unit_index", 0)), units.size()]
```

## 27. _deploy_next_embarked_unit (Praesenz) · writer (Basiszeilen 38912-38916)

alt:
```gdscript
	_drop_sequence_embarked_unit_ids.erase(unit_id)
	_embarked_unit_ids.erase(unit_id)
	_deployed_unit_ids[unit_id] = true
	var deploy_position: Vector2 = _drop_sequence_lz_position + _get_unload_offset(unload_index, _get_drop_sequence_approach_angle_name())
	_deployed_unit_positions[unit_id] = deploy_position
```
neu:
```gdscript
	_drop_sequence_embarked_unit_ids.erase(unit_id)
	var deploy_position: Vector2 = _drop_sequence_lz_position + _get_unload_offset(unload_index, _get_drop_sequence_approach_angle_name())
	_transport_state.mark_deployed(unit_id, deploy_position)
```

## 28. _deploy_next_embarked_unit (Flags) · writer (Basiszeilen 38933-38938)

alt:
```gdscript
		_post_drop_security_pending_fireteam_ids[fireteam_id] = true
		if preview_mode:
			_maybe_start_active_phase_for_fireteam(fireteam_id)
		else:
			_runtime_activation_pending_fireteam_ids[fireteam_id] = true
	_last_command_text = "AB %d/%d" % [_drop_sequence_unit_index, _drop_sequence_units.size()]
```
neu:
```gdscript
		_transport_state.mark_security_pending(fireteam_id)
		if preview_mode:
			_maybe_start_active_phase_for_fireteam(fireteam_id)
		else:
			_transport_state.mark_activation_pending(fireteam_id)
	_last_command_text = "AB %d/%d" % [_drop_sequence_unit_index, _drop_sequence_units.size()]
```

## 29. _try_start_drop_sequence (Landung vorab) · writer (Basiszeilen 38224-38224)

alt:
```gdscript
		if not pending_landing.is_empty():_field_landing_by_craft[_mission_drop_craft_id]=pending_landing
```
neu:
```gdscript
		if not pending_landing.is_empty():_transport_state.set_landing(_mission_drop_craft_id,pending_landing)
```

## 30. _try_start_drop_sequence (Landung aufgeloest) · writer (Basiszeilen 38252-38252)

alt:
```gdscript
	if landing.has("resolved_lz_position"):_field_landing_by_craft[_mission_drop_craft_id]=landing
```
neu:
```gdscript
	if landing.has("resolved_lz_position"):_transport_state.set_landing(_mission_drop_craft_id,landing)
```

## 31. retire_location_craft_visit (Praesenz) · writer (Basiszeilen 40480-40480)

alt:
```gdscript
		_deployed_unit_ids.erase(id); _deployed_unit_positions.erase(id); _embarked_unit_ids.erase(id)
```
neu:
```gdscript
		_transport_state.forget_unit(id)
```

## 32. retire_location_craft_visit (Landung) · writer (Basiszeilen 40493-40495)

alt:
```gdscript
	_parallel_drop_sequences_by_craft.erase(craft_id)
	_field_landing_by_craft.erase(craft_id)
	if _drop_sequence_craft_id==craft_id: _clear_drop_sequence_context()
```
neu:
```gdscript
	_parallel_drop_sequences_by_craft.erase(craft_id)
	_transport_state.forget_landing(craft_id)
	if _drop_sequence_craft_id==craft_id: _clear_drop_sequence_context()
```

## 33. retire_polisa_service_ship (Landung) · writer (Basiszeilen 40646-40649)

alt:
```gdscript
	get_parent().set_meta("singleplayer_station_personnel", residents)
	get_parent().set_meta("singleplayer_visit_identities", visits)
	_parallel_drop_sequences_by_craft.erase(craft_id)
	_field_landing_by_craft.erase(craft_id)
```
neu:
```gdscript
	get_parent().set_meta("singleplayer_station_personnel", residents)
	get_parent().set_meta("singleplayer_visit_identities", visits)
	_parallel_drop_sequences_by_craft.erase(craft_id)
	_transport_state.forget_landing(craft_id)
```

## 34. retire_polisa_service_after_home · writer (Basiszeilen 40700-40702)

alt:
```gdscript
	_field_landing_by_craft.erase(craft_id)
	_embarked_unit_ids.erase(person_id); _embarked_unit_ids.erase(String(pending.pilot_id))
	_deployed_unit_ids.erase(person_id); _deployed_unit_ids.erase(String(pending.pilot_id))
```
neu:
```gdscript
	_transport_state.forget_landing(craft_id)
	_transport_state.forget_embarked(person_id); _transport_state.forget_embarked(String(pending.pilot_id))
	_transport_state.forget_deployed(person_id); _transport_state.forget_deployed(String(pending.pilot_id))
```

## 35. admit_station_craft · writer (Basiszeilen 40818-40818)

alt:
```gdscript
	_field_landing_by_craft[id] = {"ok":true,"requested_lz_position":admission.position,"resolved_lz_position":admission.position,"station_pad_id":pad_id,"ground_body_profile":admission.ground_body_profile.duplicate(true)}
```
neu:
```gdscript
	_transport_state.set_landing(id, {"ok":true,"requested_lz_position":admission.position,"resolved_lz_position":admission.position,"station_pad_id":pad_id,"ground_body_profile":admission.ground_body_profile.duplicate(true)})
```

## 36. _prune_deployed_unit_positions · writer (Basiszeilen 39407-39411)

alt:
```gdscript
func _prune_deployed_unit_positions() -> void:
	for unit_id_variant in _deployed_unit_positions.keys():
		var unit_id: String = String(unit_id_variant).strip_edges()
		if unit_id.is_empty() or not _deployed_unit_ids.has(unit_id):
			_deployed_unit_positions.erase(unit_id_variant)
```
neu:
```gdscript
func _prune_deployed_unit_positions() -> void:
	_transport_state.prune_positions()
```

## 37. _flush_pending_drop_runtime_phase_starts · writer (Basiszeilen 39565-39565)

alt:
```gdscript
			_runtime_activation_pending_fireteam_ids.erase(fireteam_id_variant)
```
neu:
```gdscript
			_transport_state.clear_activation(fireteam_id_variant)
```

## 38. _maybe_start_active_phase_for_fireteam (Sicherung fertig) · writer (Basiszeilen 39630-39631)

alt:
```gdscript
			_post_drop_security_pending_fireteam_ids.erase(fireteam_id)
		return applied_post_drop_security
```
neu:
```gdscript
			_transport_state.clear_security(fireteam_id)
		return applied_post_drop_security
```

## 39. _maybe_start_active_phase_for_fireteam (Plan aktiviert) · writer (Basiszeilen 39642-39643)

alt:
```gdscript
		_post_drop_security_pending_fireteam_ids.erase(fireteam_id)
		return true
```
neu:
```gdscript
		_transport_state.clear_security(fireteam_id)
		return true
```

## 40. request_campaign_extraction · writer (Basiszeilen 39769-39771)

alt:
```gdscript
	_campaign_extraction_craft_id = craft_id
	_campaign_extraction_poll = 0.0
	_campaign_extraction_elapsed = 0.0
```
neu:
```gdscript
	_transport_state.begin_extraction(craft_id)
```

## 41. _advance_campaign_extraction (Takt) · writer (Basiszeilen 39852-39857)

alt:
```gdscript
	if _campaign_extraction_craft_id.is_empty(): return
	_campaign_extraction_elapsed += delta
	_campaign_extraction_poll -= delta
	if _campaign_extraction_poll > 0.0: return
	_campaign_extraction_poll = 0.25
	var craft_id := _campaign_extraction_craft_id
```
neu:
```gdscript
	var craft_id: String = _transport_state.advance_extraction(delta)
	if craft_id.is_empty(): return
```

## 42. _advance_campaign_extraction (Erfolg) · writer (Basiszeilen 39861-39862)

alt:
```gdscript
		_campaign_extraction_craft_id = ""
		var casualty_text := _campaign_casualty_aboard_text(craft_id, PackedStringArray(result.get("casualty_unit_ids", PackedStringArray())))
```
neu:
```gdscript
		_transport_state.end_extraction()
		var casualty_text := _campaign_casualty_aboard_text(craft_id, PackedStringArray(result.get("casualty_unit_ids", PackedStringArray())))
```

## 43. _advance_campaign_extraction (Abbruch) · writer (Basiszeilen 39871-39872)

alt:
```gdscript
		_campaign_extraction_craft_id = ""
		_set_mission_dropship_card_feedback(craft_id, String(result.get("message", "Rueckweg unterbrochen")))
```
neu:
```gdscript
		_transport_state.end_extraction()
		_set_mission_dropship_card_feedback(craft_id, String(result.get("message", "Rueckweg unterbrochen")))
```

## 44. request_selected_team_boarding · writer (Basiszeilen 39914-39914)

alt:
```gdscript
	_selected_team_boarding_requests[String(state.fireteam_id)]={"craft_id":String(state.craft_id),"elapsed":0.0,"poll":0.0}
```
neu:
```gdscript
	_transport_state.begin_team_boarding(String(state.fireteam_id), String(state.craft_id))
```

## 45. _advance_selected_team_boarding (Takt) · writer (Basiszeilen 39920-39924)

alt:
```gdscript
	for team:String in _selected_team_boarding_requests.keys():
		var request:Dictionary=_selected_team_boarding_requests[team]
		request.elapsed+=delta;request.poll-=delta
		if float(request.poll)>0:continue
		request.poll=.25
```
neu:
```gdscript
	for team:String in _transport_state.advance_team_boarding(delta):
		var request:Dictionary=_transport_state.get_team_boarding(team)
```

## 46. _advance_selected_team_boarding (Erfolg) · writer (Basiszeilen 39928-39929)

alt:
```gdscript
			_selected_team_boarding_requests.erase(team)
			_last_command_text=team.to_upper()+" an Bord"
```
neu:
```gdscript
			_transport_state.end_team_boarding(team)
			_last_command_text=team.to_upper()+" an Bord"
```

## 47. _advance_selected_team_boarding (Abbruch) · writer (Basiszeilen 39935-39936)

alt:
```gdscript
			_selected_team_boarding_requests.erase(team)
			_last_command_text=String(result.get("message","Aufsitzen unterbrochen"))
```
neu:
```gdscript
			_transport_state.end_team_boarding(team)
			_last_command_text=String(result.get("message","Aufsitzen unterbrochen"))
```

## 48. _apply_drop_presence_state_to_units (Hotpath + Schreiber) · hotpath (Basiszeilen 39414-39460)

alt:
```gdscript
func _apply_drop_presence_state_to_units() -> void:
	var mission_setup = get_node_or_null("../MissionSetup")
	var uses_deferred_activation: bool = mission_setup != null and bool(mission_setup.get("defer_friendly_runtime_activation"))
	var network_snapshot_client: bool = _is_connected_network_snapshot_client()
	if not uses_deferred_activation and _embarked_unit_ids.is_empty() and _deployed_unit_ids.is_empty():
		return
	var deployed_index: int = 0
	for unit in _get_all_friendly_units(true):
		if unit == null or not unit.has_method("get_unit_id") or not (unit is CanvasItem):
			continue
		var unit_id: String = String(unit.call("get_unit_id")).strip_edges()
		var desired_visible: bool = true
		var should_apply_presence: bool = true
		if _embarked_unit_ids.has(unit_id):
			desired_visible = false
		elif _deployed_unit_ids.has(unit_id):
			desired_visible = true
		elif uses_deferred_activation:
			desired_visible = false
		else:
			should_apply_presence = false
		if not should_apply_presence:
			continue
		if preview_mode:
			(unit as CanvasItem).visible = desired_visible
		elif network_snapshot_client:
			# Remote snapshots already carry authoritative unit state. The client only mirrors visibility here.
			(unit as CanvasItem).visible = desired_visible
		else:
			if _deployed_unit_ids.has(unit_id):
				if not _is_unit_runtime_registered(unit_id):
					var deploy_position: Vector2 = Vector2.ZERO
					if _deployed_unit_positions.has(unit_id):
						deploy_position = Vector2(_deployed_unit_positions[unit_id])
					else:
						var deploy_lz_position: Vector2 = _drop_sequence_lz_position if _is_drop_sequence_active() else _lz_position
						var deploy_approach_angle: String = _get_drop_sequence_approach_angle_name() if _is_drop_sequence_active() else _get_approach_angle_name()
						deploy_position = deploy_lz_position + _get_unload_offset(deployed_index, deploy_approach_angle)
						_deployed_unit_positions[unit_id] = deploy_position
					_enqueue_dropship_deploy_effect(unit, unit_id, deploy_position)
					_runtime_activation_pending_fireteam_ids[String(unit.call("get_fireteam_id")).strip_edges().to_lower()] = true
				elif unit is CanvasItem and not (unit as CanvasItem).visible:
					_enqueue_dropship_presence_effect(unit, unit_id, true)
				deployed_index += 1
			else:
				_enqueue_dropship_presence_effect(unit, unit_id, desired_visible)
	_suppress_primary_view_legacy_unit_visuals()
```
neu:
```gdscript
func _apply_drop_presence_state_to_units() -> void:
	var mission_setup = get_node_or_null("../MissionSetup")
	var uses_deferred_activation: bool = mission_setup != null and bool(mission_setup.get("defer_friendly_runtime_activation"))
	var network_snapshot_client: bool = _is_connected_network_snapshot_client()
	# MCA-R2a Hotpath: Referenzen einmal holen statt Property-Getter je Einheit.
	var embarked_ids: Dictionary = _transport_state.embarked_raw()
	var deployed_ids: Dictionary = _transport_state.deployed_raw()
	var deployed_positions: Dictionary = _transport_state.positions_raw()
	if not uses_deferred_activation and embarked_ids.is_empty() and deployed_ids.is_empty():
		return
	var deployed_index: int = 0
	for unit in _get_all_friendly_units(true):
		if unit == null or not unit.has_method("get_unit_id") or not (unit is CanvasItem):
			continue
		var unit_id: String = String(unit.call("get_unit_id")).strip_edges()
		var desired_visible: bool = true
		var should_apply_presence: bool = true
		if embarked_ids.has(unit_id):
			desired_visible = false
		elif deployed_ids.has(unit_id):
			desired_visible = true
		elif uses_deferred_activation:
			desired_visible = false
		else:
			should_apply_presence = false
		if not should_apply_presence:
			continue
		if preview_mode:
			(unit as CanvasItem).visible = desired_visible
		elif network_snapshot_client:
			# Remote snapshots already carry authoritative unit state. The client only mirrors visibility here.
			(unit as CanvasItem).visible = desired_visible
		else:
			if deployed_ids.has(unit_id):
				if not _is_unit_runtime_registered(unit_id):
					var deploy_position: Vector2 = Vector2.ZERO
					if deployed_positions.has(unit_id):
						deploy_position = Vector2(deployed_positions[unit_id])
					else:
						var deploy_lz_position: Vector2 = _drop_sequence_lz_position if _is_drop_sequence_active() else _lz_position
						var deploy_approach_angle: String = _get_drop_sequence_approach_angle_name() if _is_drop_sequence_active() else _get_approach_angle_name()
						deploy_position = deploy_lz_position + _get_unload_offset(deployed_index, deploy_approach_angle)
						_transport_state.set_deployed_position(unit_id, deploy_position)
					_enqueue_dropship_deploy_effect(unit, unit_id, deploy_position)
					_transport_state.mark_activation_pending(String(unit.call("get_fireteam_id")).strip_edges().to_lower())
				elif unit is CanvasItem and not (unit as CanvasItem).visible:
					_enqueue_dropship_presence_effect(unit, unit_id, true)
				deployed_index += 1
			else:
				_enqueue_dropship_presence_effect(unit, unit_id, desired_visible)
	_suppress_primary_view_legacy_unit_visuals()
```

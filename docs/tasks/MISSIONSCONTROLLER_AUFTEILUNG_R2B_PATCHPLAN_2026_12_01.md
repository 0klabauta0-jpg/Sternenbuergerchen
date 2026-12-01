# Missionscontroller-Aufteilung R2b · Umstellliste Controller → MissionDropSequenceState (01.12.2026)

Basis: `94096c922`. Owner: `scripts/mission/mission_drop_sequence_state.gd`. Maschinenlesbar: `MISSIONSCONTROLLER_AUFTEILUNG_R2B_PATCHPLAN_2026_12_01.json` (Array aus {method, kind, base_lines, old, new}).
Simulation der Anwendung: Scratchpad `applied_r2b.gd` (Generator `r2b_patchplan_gen.py`, Kennzahlen `stats_r2b.json`).

**Anwenden:** in Listenreihenfolge `text.replace(old, new, 1)`, LF (`newline=""`). Einträge sind ganze Funktionen (bzw. der Deklarationsblock 691-717); dadurch eindeutig und ohne Überlappung.
**Geprüft gegen Basis:** jeder `old` genau einmal (auch sequentiell); keine Überlappung; nach Anwendung **keine** Schreibstelle mehr auf `_drop_sequence_<feld>`/`_parallel_drop_sequences_by_craft` (-verankertes Muster nur mit den 20 Feldnamen, inkl. Index-Zuweisung, `+=/-=`, `.erase/.clear/.append/...` und der versteckten Form `Dictionary(_parallel…[id].get(…)).erase(…)`). Direkte Feldschreibungen über die Owner-Referenz nur in der erlaubten Tickrechnung (`position` move_toward ×2, `timer` +=/-= ×4, `last_presented` ×2).

Umfang: 44 Einträge = 1 Deklarationsblock, 4 vollständig ersetzte Funktionen, 20 Tickpfad-Funktionen (lokale typisierte Referenz `dseq`), 19 weitere Schreiber (über `_drop_seq.`).
Restliche Lesestellen über Properties: 41 Zugriffe in 21 Funktionen (HUD/Signaturen/Ereignisse, nicht im Tick).

Hinweise für den Integrator
- `_drop_seq` ist mit der Preload-Konstante typisiert (`var _drop_seq: MISSION_DROP_SEQUENCE_STATE`), damit `dseq.<feld>` statisch aufgelöst wird; Tickfunktionen holen `var dseq: MISSION_DROP_SEQUENCE_STATE = _drop_seq` einmal.
- Kompatibilitäts-Properties für alle 20 Felder und `_parallel_drop_sequences_by_craft` (Setter ohne Kopie) – nötig für `transport_checkpoint` (`owner.set("_drop_sequence_"+key)`, `owner.get("_parallel_…")`) und 37 Testdateien.
- `_capture_active_drop_sequence`, `_is_drop_sequence_active`, `_is_active_drop_sequence_for_craft`, `_prepare_drop_sequence_context` bleiben als dünne Controllermethoden (per `call` von Checkpoint/Tests genutzt) und delegieren.
- Reihenfolge unverändert bis auf: `start(...)` wertet `_get_drop_sequence_staging_position()` vor dem Setzen von units/phase aus (liest nur lz/approach aus `prepare`), `_drop_ship_staged = true` steht vor `start` (G6, unabhängig).
- `_clear_drop_sequence_context`: der Hex-Abbruch (SimulationRoot) bleibt im Controller, danach `clear()`; embarked wird wie bisher in place geleert.


## 1. Deklaration Absetzfolge · declaration (Basiszeilen 691-717)

alt:
```gdscript
var _drop_sequence_phase: String = ""
var _drop_sequence_units: Array = []
var _drop_sequence_unit_index: int = 0
var _drop_sequence_hex_admission:Dictionary={}
var _hex_ship_footprint_cache:Dictionary={}
var _hex_ship_body_cells_cache:Dictionary={}
var _hex_ship_footprint_raster_jobs:=0
var _hex_ship_footprint_cache_hits:=0
var _drop_sequence_timer: float = 0.0
var _drop_sequence_position: Vector2 = Vector2.ZERO
# G5d: Darstellung des Absetzschiffs zwischen den Ticks. Die Regel-Lage (_drop_sequence_position) wird je Tick fortgeschrieben;
# fuer die Anzeige wird zwischen dem Stand VOR dem letzten Tick und dem Stand danach interpoliert. Regeln lesen nie diese Lage.
var _drop_sequence_prev_position: Vector2 = Vector2.ZERO
var _drop_sequence_tick_position: Vector2 = Vector2.INF
var _drop_sequence_step_limit: float = 0.0
var _drop_sequence_last_presented: Vector2 = Vector2.INF
var _drop_sequence_fireteam_name: String = "ALL"
var _drop_sequence_visual_only: bool = false
var _drop_sequence_circle_reason: String = "" # root refusal reason behind the sentence below (kept for diagnosis and tests)
var _drop_sequence_circle_note: String = "" # sentence "Kreisen nicht möglich: ..." shown instead of "Touchdown" after a refused circling arrival
var _drop_sequence_arrival_mode: String = "land" # fixed when the sequence starts (task LB); "circle" = stay airborne at the end of inbound
var _drop_sequence_craft_id: String = ""
var _drop_sequence_display_name: String = ""
var _drop_sequence_lz_position: Vector2 = Vector2.ZERO
var _drop_sequence_approach_angle: String = "NW"
var _drop_sequence_embarked_unit_ids: Dictionary = {}
var _parallel_drop_sequences_by_craft: Dictionary = {}
```
neu:
```gdscript
const MISSION_DROP_SEQUENCE_STATE = preload("res://scripts/mission/mission_drop_sequence_state.gd")
# MCA-R2b: Absetzfolge liegt allein in _drop_seq; die Felder unten sind Kompatibilitaets-Properties (Checkpoint/Tests).
var _drop_seq: MISSION_DROP_SEQUENCE_STATE = MISSION_DROP_SEQUENCE_STATE.new()
var _drop_sequence_phase: String:
	get:
		return _drop_seq.phase
	set(value):
		_drop_seq.phase = value
var _drop_sequence_units: Array:
	get:
		return _drop_seq.units
	set(value):
		_drop_seq.units = value
var _drop_sequence_unit_index: int:
	get:
		return _drop_seq.unit_index
	set(value):
		_drop_seq.unit_index = value
var _drop_sequence_hex_admission: Dictionary:
	get:
		return _drop_seq.hex_admission
	set(value):
		_drop_seq.hex_admission = value
var _hex_ship_footprint_cache:Dictionary={}
var _hex_ship_body_cells_cache:Dictionary={}
var _hex_ship_footprint_raster_jobs:=0
var _hex_ship_footprint_cache_hits:=0
var _drop_sequence_timer: float:
	get:
		return _drop_seq.timer
	set(value):
		_drop_seq.timer = value
var _drop_sequence_position: Vector2:
	get:
		return _drop_seq.position
	set(value):
		_drop_seq.position = value
# G5d: Darstellung des Absetzschiffs zwischen den Ticks. Die Regel-Lage (_drop_sequence_position) wird je Tick fortgeschrieben;
# fuer die Anzeige wird zwischen dem Stand VOR dem letzten Tick und dem Stand danach interpoliert. Regeln lesen nie diese Lage.
var _drop_sequence_prev_position: Vector2:
	get:
		return _drop_seq.prev_position
	set(value):
		_drop_seq.prev_position = value
var _drop_sequence_tick_position: Vector2:
	get:
		return _drop_seq.tick_position
	set(value):
		_drop_seq.tick_position = value
var _drop_sequence_step_limit: float:
	get:
		return _drop_seq.step_limit
	set(value):
		_drop_seq.step_limit = value
var _drop_sequence_last_presented: Vector2:
	get:
		return _drop_seq.last_presented
	set(value):
		_drop_seq.last_presented = value
var _drop_sequence_fireteam_name: String:
	get:
		return _drop_seq.fireteam_name
	set(value):
		_drop_seq.fireteam_name = value
var _drop_sequence_visual_only: bool:
	get:
		return _drop_seq.visual_only
	set(value):
		_drop_seq.visual_only = value
# root refusal reason behind the sentence below (kept for diagnosis and tests)
var _drop_sequence_circle_reason: String:
	get:
		return _drop_seq.circle_reason
	set(value):
		_drop_seq.circle_reason = value
# sentence "Kreisen nicht möglich: ..." shown instead of "Touchdown" after a refused circling arrival
var _drop_sequence_circle_note: String:
	get:
		return _drop_seq.circle_note
	set(value):
		_drop_seq.circle_note = value
# fixed when the sequence starts (task LB); "circle" = stay airborne at the end of inbound
var _drop_sequence_arrival_mode: String:
	get:
		return _drop_seq.arrival_mode
	set(value):
		_drop_seq.arrival_mode = value
var _drop_sequence_craft_id: String:
	get:
		return _drop_seq.craft_id
	set(value):
		_drop_seq.craft_id = value
var _drop_sequence_display_name: String:
	get:
		return _drop_seq.display_name
	set(value):
		_drop_seq.display_name = value
var _drop_sequence_lz_position: Vector2:
	get:
		return _drop_seq.lz_position
	set(value):
		_drop_seq.lz_position = value
var _drop_sequence_approach_angle: String:
	get:
		return _drop_seq.approach_angle
	set(value):
		_drop_seq.approach_angle = value
var _drop_sequence_embarked_unit_ids: Dictionary:
	get:
		return _drop_seq.embarked_unit_ids
	set(value):
		_drop_seq.embarked_unit_ids = value
var _parallel_drop_sequences_by_craft: Dictionary:
	get:
		return _drop_seq.parallel_by_craft
	set(value):
		_drop_seq.replace_parallel(value)
```

## 2. _is_drop_sequence_active · whole (Basiszeilen 38945-38946)

alt:
```gdscript
func _is_drop_sequence_active() -> bool:
	return _drop_sequence_phase == DROP_SEQUENCE_INBOUND or _drop_sequence_phase == DROP_SEQUENCE_LANDED or _drop_sequence_phase == DROP_SEQUENCE_UNLOADING or _drop_sequence_phase == DROP_SEQUENCE_COMPLETE or _drop_sequence_phase == DROP_SEQUENCE_OUTBOUND
```
neu:
```gdscript
func _is_drop_sequence_active() -> bool:
	return _drop_seq.is_active()
```

## 3. _is_active_drop_sequence_for_craft · whole (Basiszeilen 38949-38951)

alt:
```gdscript
func _is_active_drop_sequence_for_craft(craft_id: String) -> bool:
	var normalized_craft_id: String = craft_id.strip_edges()
	return _is_drop_sequence_active() and not normalized_craft_id.is_empty() and normalized_craft_id == _drop_sequence_craft_id.strip_edges()
```
neu:
```gdscript
func _is_active_drop_sequence_for_craft(craft_id: String) -> bool:
	return _drop_seq.is_active_for_craft(craft_id)
```

## 4. _capture_active_drop_sequence · whole (Basiszeilen 38971-38988)

alt:
```gdscript
func _capture_active_drop_sequence() -> Dictionary:
	return {
		"phase": _drop_sequence_phase,
		"units": _drop_sequence_units.duplicate(),
		"unit_index": _drop_sequence_unit_index,
		"hex_admission":_drop_sequence_hex_admission.duplicate(true),
		"timer": _drop_sequence_timer,
		"position": _drop_sequence_position,
		"fireteam_name": _drop_sequence_fireteam_name,
		"visual_only": _drop_sequence_visual_only,
		"arrival_mode": _drop_sequence_arrival_mode,
		"craft_id": _drop_sequence_craft_id,
		"display_name": _drop_sequence_display_name,
		"lz_position": _drop_sequence_lz_position,
		"approach_angle": _drop_sequence_approach_angle,
		"embarked_unit_ids": _drop_sequence_embarked_unit_ids.duplicate(true),
		"card_feedback_text": _get_mission_dropship_card_feedback_text(_find_raw_mission_dropship_card_entry(_drop_sequence_craft_id)),
	}
```
neu:
```gdscript
func _capture_active_drop_sequence() -> Dictionary:
	return _drop_seq.capture(_get_mission_dropship_card_feedback_text(_find_raw_mission_dropship_card_entry(_drop_seq.craft_id)))
```

## 5. _prepare_drop_sequence_context · whole (Basiszeilen 39003-39011)

alt:
```gdscript
func _prepare_drop_sequence_context() -> void:
	_drop_sequence_craft_id = _mission_drop_craft_id.strip_edges()
	if _drop_sequence_craft_id.is_empty():
		_drop_sequence_craft_id = "mission_drop_sequence"
	_drop_sequence_display_name = _mission_drop_display_name if not _mission_drop_display_name.is_empty() else "Dropship"
	_drop_sequence_lz_position = Vector2(Dictionary(_field_landing_by_craft.get(_mission_drop_craft_id, {})).get("resolved_lz_position", _lz_position))
	_drop_sequence_approach_angle = _get_approach_angle_name()
	_drop_sequence_arrival_mode = _effective_arrival_mode()
	_drop_sequence_embarked_unit_ids = _build_drop_unit_state_dict(_build_sorted_drop_unit_id_array(_embarked_unit_ids))
```
neu:
```gdscript
func _prepare_drop_sequence_context() -> void:
	_drop_seq.prepare(_mission_drop_craft_id, _mission_drop_display_name if not _mission_drop_display_name.is_empty() else "Dropship", Vector2(Dictionary(_field_landing_by_craft.get(_mission_drop_craft_id, {})).get("resolved_lz_position", _lz_position)), _get_approach_angle_name(), _effective_arrival_mode(), _build_drop_unit_state_dict(_build_sorted_drop_unit_id_array(_embarked_unit_ids)))
```

## 6. _update_drop_sequence · hotpath (Basiszeilen 38296-38304)

alt:
```gdscript
func _update_drop_sequence(delta: float) -> void:
	_advance_mission_dropship_runtime_feedback_timer(delta)
	# G5d: Stand vor diesem Schritt merken (Anzeige interpoliert von hier zum Stand danach). Waehrend des Schritts gilt die
	# Anzeige-Lage als "nicht fortgeschrieben" (_drop_sequence_tick_position ungleich Regel-Lage) und zeigt direkt die Regel-Lage.
	_drop_sequence_prev_position = _drop_sequence_position
	_update_primary_drop_sequence(delta)
	_drop_sequence_tick_position = _drop_sequence_position
	_drop_sequence_step_limit = DROP_SHIP_SPEED * delta * 1.05 + 0.5
	_update_parallel_drop_sequences(delta)
```
neu:
```gdscript
func _update_drop_sequence(delta: float) -> void:
	var dseq: MISSION_DROP_SEQUENCE_STATE = _drop_seq
	_advance_mission_dropship_runtime_feedback_timer(delta)
	# G5d: Stand vor diesem Schritt merken (Anzeige interpoliert von hier zum Stand danach). Waehrend des Schritts gilt die
	# Anzeige-Lage als "nicht fortgeschrieben" (_drop_sequence_tick_position ungleich Regel-Lage) und zeigt direkt die Regel-Lage.
	dseq.mark_tick_start()
	_update_primary_drop_sequence(delta)
	dseq.mark_tick_end(DROP_SHIP_SPEED * delta * 1.05 + 0.5)
	_update_parallel_drop_sequences(delta)
```

## 7. _update_primary_drop_sequence · hotpath (Basiszeilen 38333-38449)

alt:
```gdscript
func _update_primary_drop_sequence(delta: float) -> void:
	match _drop_sequence_phase:
		DROP_SEQUENCE_INBOUND:
			var arrival_speed: float = FLIGHT_MOTION.normal_arrival_speed(_drop_sequence_position.distance_to(_drop_sequence_lz_position)) if _should_keep_campaign_dropship_landed() else DROP_SHIP_SPEED
			_drop_sequence_position = _drop_sequence_position.move_toward(_drop_sequence_lz_position, arrival_speed * delta)
			if _should_keep_campaign_dropship_landed() and _drop_sequence_position.distance_to(_drop_sequence_lz_position) <= 2.0:
				_drop_sequence_timer += delta
			if _is_active_drop_sequence_for_craft(_mission_drop_craft_id):
				_mission_drop_progress = _build_active_drop_sequence_progress_value()
			_store_active_drop_sequence_card()
			if _drop_sequence_arrival_mode == AIR_DEFENSE_PLAN.ARRIVAL_CIRCLE and not _drop_sequence_visual_only and _drop_sequence_position.distance_to(_drop_sequence_lz_position) <= 2.0 and _drop_sequence_timer >= 1.25:
				# Task LB: arrive in the air. No landed/unloading phase, the troop stays aboard.
				var circle: Dictionary = _begin_circling_arrival(_drop_sequence_craft_id, _drop_sequence_lz_position)
				if bool(circle.get("ok", false)):
					_drop_sequence_position = _drop_sequence_lz_position
					_drop_sequence_phase = DROP_SEQUENCE_COMPLETE
					_drop_sequence_timer = 0.0
					_mission_drop_progress = 100.0
					_last_command_text = "Schiff kreist über der Landezone"
					_set_mission_dropship_card_feedback(_drop_sequence_craft_id, "Kreist über der Landezone")
					_store_active_drop_sequence_card()
					_store_selected_mission_dropship_plan()
					_emit_planning_state_changed()
					_update_ui()
					_refresh_world_overlays()
					return
				_drop_sequence_arrival_mode = AIR_DEFENSE_PLAN.ARRIVAL_LAND
				_drop_sequence_circle_reason = String(circle.get("reason", ""))
				_drop_sequence_circle_note = _circle_refusal_message(_drop_sequence_circle_reason)
				_last_command_text = _drop_sequence_circle_note
				_set_mission_dropship_card_feedback(_drop_sequence_craft_id, _drop_sequence_circle_note)
			if _drop_sequence_position.distance_to(_drop_sequence_lz_position) <= 2.0 and (not _should_keep_campaign_dropship_landed() or _drop_sequence_timer >= 1.25) and _ground_ship_touchdown_ready(_drop_sequence_craft_id,_drop_sequence_lz_position,_drop_sequence_visual_only):
				_drop_sequence_position = _drop_sequence_lz_position
				_drop_sequence_phase = DROP_SEQUENCE_LANDED
				_drop_sequence_timer = 0.0
				_last_command_text = "DROPSHIP LANDED" if _drop_sequence_visual_only else "TOUCHDOWN %s" % _drop_sequence_fireteam_name
				if not _drop_sequence_visual_only:
					# A refused circling arrival keeps its sentence on the card instead of the plain "Touchdown".
					if not _drop_sequence_circle_note.is_empty():
						_last_command_text = _drop_sequence_circle_note
					_set_mission_dropship_card_feedback(_drop_sequence_craft_id, _drop_sequence_circle_note if not _drop_sequence_circle_note.is_empty() else "Touchdown")
					_drop_sequence_circle_note = ""
				_store_active_drop_sequence_card()
				_update_ui()
			_refresh_world_overlays()
		DROP_SEQUENCE_LANDED:
			if _drop_sequence_visual_only:
				_refresh_world_overlays()
				return
			_drop_sequence_timer += delta
			if _drop_sequence_timer >= DROP_LANDING_HOLD_SECONDS:
				_drop_sequence_phase = DROP_SEQUENCE_UNLOADING
				_drop_sequence_timer = 0.0
				_mission_drop_progress = _build_active_drop_sequence_progress_value()
				_store_active_drop_sequence_card()
				_update_ui()
		DROP_SEQUENCE_UNLOADING:
			if _advance_primary_drop_sequence_unloading(delta):
				_drop_sequence_phase = DROP_SEQUENCE_COMPLETE
				_drop_sequence_timer = 0.0
				_mission_drop_progress = 100.0
				_last_command_text = "Trupp ab"
				_set_mission_dropship_card_feedback(_drop_sequence_craft_id, "Trupp ab")
				_store_active_drop_sequence_card()
				_store_selected_mission_dropship_plan()
				_emit_planning_state_changed()
				_update_ui()
		DROP_SEQUENCE_COMPLETE:
			if not _should_keep_campaign_dropship_landed():
				_begin_drop_sequence_outbound()
		DROP_SEQUENCE_OUTBOUND:
			var exit_position: Vector2 = _get_drop_sequence_exit_position()
			_drop_sequence_position = _drop_sequence_position.move_toward(exit_position, DROP_SHIP_SPEED * delta)
			if _is_active_drop_sequence_for_craft(_mission_drop_craft_id):
				_mission_drop_progress = _build_active_drop_sequence_progress_value()
			_store_active_drop_sequence_card()
			if _drop_sequence_position.distance_to(exit_position) <= 2.0:
				_drop_ship_cooldown_remaining = DROP_SHIP_RECALL_COOLDOWN_SECONDS
				var completed_craft_id: String = _drop_sequence_craft_id.strip_edges()
				# Keep the actual per-ship embark binding through the synchronous
				# return callback. The cleared sequence must not erase pilot proof
				# before Flow asks the travel owner to commit the departure.
				var return_binding: Dictionary = _capture_active_drop_sequence()
				record_polisa_service_departure(return_binding)
				return_binding["phase"] = ""
				var hold_binding := not completed_craft_id.is_empty() and not _parallel_drop_sequences_by_craft.has(completed_craft_id)
				if hold_binding:
					_parallel_drop_sequences_by_craft[completed_craft_id] = return_binding
				var completed_selected: bool = _is_active_drop_sequence_for_craft(_mission_drop_craft_id)
				var return_state: String = _get_mission_drop_return_state(completed_craft_id)
				if completed_selected:
					_drop_ship_requested = false
					_drop_ship_staged = false
					_mission_drop_state = return_state
					_mission_drop_progress = 0.0
					_mission_drop_return_requested = false
				elif not completed_craft_id.is_empty():
					_update_mission_dropship_card_fields(
						completed_craft_id,
						{
							"state": return_state,
							"progress": 0.0,
							"drop_ship_requested": false,
							"drop_ship_staged": false,
						}
					)
				_drop_sequence_position = Vector2.ZERO
				_clear_drop_sequence_context()
				_live_drop_bootstrap_consumed = false
				_last_command_text = "DROPSHIP CLEARED"
				_store_selected_mission_dropship_plan()
				_emit_planning_state_changed()
				if hold_binding and is_same(_parallel_drop_sequences_by_craft.get(completed_craft_id), return_binding):
					_parallel_drop_sequences_by_craft.erase(completed_craft_id)
				_update_ui()
				_refresh_world_overlays()
			_refresh_world_overlays()
```
neu:
```gdscript
func _update_primary_drop_sequence(delta: float) -> void:
	var dseq: MISSION_DROP_SEQUENCE_STATE = _drop_seq
	match dseq.phase:
		DROP_SEQUENCE_INBOUND:
			var arrival_speed: float = FLIGHT_MOTION.normal_arrival_speed(dseq.position.distance_to(dseq.lz_position)) if _should_keep_campaign_dropship_landed() else DROP_SHIP_SPEED
			dseq.position = dseq.position.move_toward(dseq.lz_position, arrival_speed * delta)
			if _should_keep_campaign_dropship_landed() and dseq.position.distance_to(dseq.lz_position) <= 2.0:
				dseq.timer += delta
			if _is_active_drop_sequence_for_craft(_mission_drop_craft_id):
				_mission_drop_progress = _build_active_drop_sequence_progress_value()
			_store_active_drop_sequence_card()
			if dseq.arrival_mode == AIR_DEFENSE_PLAN.ARRIVAL_CIRCLE and not dseq.visual_only and dseq.position.distance_to(dseq.lz_position) <= 2.0 and dseq.timer >= 1.25:
				# Task LB: arrive in the air. No landed/unloading phase, the troop stays aboard.
				var circle: Dictionary = _begin_circling_arrival(dseq.craft_id, dseq.lz_position)
				if bool(circle.get("ok", false)):
					dseq.set_position(dseq.lz_position)
					dseq.set_phase(DROP_SEQUENCE_COMPLETE)
					_mission_drop_progress = 100.0
					_last_command_text = "Schiff kreist über der Landezone"
					_set_mission_dropship_card_feedback(dseq.craft_id, "Kreist über der Landezone")
					_store_active_drop_sequence_card()
					_store_selected_mission_dropship_plan()
					_emit_planning_state_changed()
					_update_ui()
					_refresh_world_overlays()
					return
				var circle_reason: String = String(circle.get("reason", ""))
				dseq.refuse_circle(circle_reason, _circle_refusal_message(circle_reason))
				_last_command_text = dseq.circle_note
				_set_mission_dropship_card_feedback(dseq.craft_id, dseq.circle_note)
			if dseq.position.distance_to(dseq.lz_position) <= 2.0 and (not _should_keep_campaign_dropship_landed() or dseq.timer >= 1.25) and _ground_ship_touchdown_ready(dseq.craft_id,dseq.lz_position,dseq.visual_only):
				dseq.set_position(dseq.lz_position)
				dseq.set_phase(DROP_SEQUENCE_LANDED)
				_last_command_text = "DROPSHIP LANDED" if dseq.visual_only else "TOUCHDOWN %s" % dseq.fireteam_name
				if not dseq.visual_only:
					# A refused circling arrival keeps its sentence on the card instead of the plain "Touchdown".
					if not dseq.circle_note.is_empty():
						_last_command_text = dseq.circle_note
					_set_mission_dropship_card_feedback(dseq.craft_id, dseq.circle_note if not dseq.circle_note.is_empty() else "Touchdown")
					dseq.clear_circle_note()
				_store_active_drop_sequence_card()
				_update_ui()
			_refresh_world_overlays()
		DROP_SEQUENCE_LANDED:
			if dseq.visual_only:
				_refresh_world_overlays()
				return
			dseq.timer += delta
			if dseq.timer >= DROP_LANDING_HOLD_SECONDS:
				dseq.set_phase(DROP_SEQUENCE_UNLOADING)
				_mission_drop_progress = _build_active_drop_sequence_progress_value()
				_store_active_drop_sequence_card()
				_update_ui()
		DROP_SEQUENCE_UNLOADING:
			if _advance_primary_drop_sequence_unloading(delta):
				dseq.set_phase(DROP_SEQUENCE_COMPLETE)
				_mission_drop_progress = 100.0
				_last_command_text = "Trupp ab"
				_set_mission_dropship_card_feedback(dseq.craft_id, "Trupp ab")
				_store_active_drop_sequence_card()
				_store_selected_mission_dropship_plan()
				_emit_planning_state_changed()
				_update_ui()
		DROP_SEQUENCE_COMPLETE:
			if not _should_keep_campaign_dropship_landed():
				_begin_drop_sequence_outbound()
		DROP_SEQUENCE_OUTBOUND:
			var exit_position: Vector2 = _get_drop_sequence_exit_position()
			dseq.position = dseq.position.move_toward(exit_position, DROP_SHIP_SPEED * delta)
			if _is_active_drop_sequence_for_craft(_mission_drop_craft_id):
				_mission_drop_progress = _build_active_drop_sequence_progress_value()
			_store_active_drop_sequence_card()
			if dseq.position.distance_to(exit_position) <= 2.0:
				_drop_ship_cooldown_remaining = DROP_SHIP_RECALL_COOLDOWN_SECONDS
				var completed_craft_id: String = dseq.craft_id.strip_edges()
				# Keep the actual per-ship embark binding through the synchronous
				# return callback. The cleared sequence must not erase pilot proof
				# before Flow asks the travel owner to commit the departure.
				var return_binding: Dictionary = _capture_active_drop_sequence()
				record_polisa_service_departure(return_binding)
				return_binding["phase"] = ""
				var hold_binding := not completed_craft_id.is_empty() and not dseq.parallel_by_craft.has(completed_craft_id)
				if hold_binding:
					dseq.set_parallel(completed_craft_id, return_binding)
				var completed_selected: bool = _is_active_drop_sequence_for_craft(_mission_drop_craft_id)
				var return_state: String = _get_mission_drop_return_state(completed_craft_id)
				if completed_selected:
					_drop_ship_requested = false
					_drop_ship_staged = false
					_mission_drop_state = return_state
					_mission_drop_progress = 0.0
					_mission_drop_return_requested = false
				elif not completed_craft_id.is_empty():
					_update_mission_dropship_card_fields(
						completed_craft_id,
						{
							"state": return_state,
							"progress": 0.0,
							"drop_ship_requested": false,
							"drop_ship_staged": false,
						}
					)
				dseq.set_position(Vector2.ZERO)
				_clear_drop_sequence_context()
				_live_drop_bootstrap_consumed = false
				_last_command_text = "DROPSHIP CLEARED"
				_store_selected_mission_dropship_plan()
				_emit_planning_state_changed()
				if hold_binding and is_same(dseq.parallel_by_craft.get(completed_craft_id), return_binding):
					dseq.forget_parallel(completed_craft_id)
				_update_ui()
				_refresh_world_overlays()
			_refresh_world_overlays()
```

## 8. _update_parallel_drop_sequences · hotpath (Basiszeilen 38452-38493)

alt:
```gdscript
func _update_parallel_drop_sequences(delta: float) -> void:
	if _parallel_drop_sequences_by_craft.is_empty():
		return
	var completed_craft_ids: Array = []
	var changed: bool = false
	var force_feedback_flush: bool = false
	for craft_id_variant in _parallel_drop_sequences_by_craft.keys():
		var craft_id: String = String(craft_id_variant).strip_edges()
		if craft_id.is_empty():
			completed_craft_ids.append(craft_id_variant)
			continue
		var sequence_variant = _parallel_drop_sequences_by_craft.get(craft_id_variant, {})
		if typeof(sequence_variant) != TYPE_DICTIONARY:
			completed_craft_ids.append(craft_id_variant)
			continue
		var sequence: Dictionary = Dictionary(sequence_variant).duplicate(true)
		if not _is_drop_sequence_dict_active(sequence):
			completed_craft_ids.append(craft_id_variant)
			continue
		var previous_phase: String = String(sequence.get("phase", "")).strip_edges().to_lower()
		var previous_unit_index: int = int(sequence.get("unit_index", 0))
		if _update_drop_sequence_dict(sequence, delta):
			changed = true
			var next_phase: String = String(sequence.get("phase", "")).strip_edges().to_lower()
			var next_unit_index: int = int(sequence.get("unit_index", 0))
			if next_phase != previous_phase or next_unit_index != previous_unit_index:
				force_feedback_flush = true
		if _is_drop_sequence_dict_active(sequence):
			_parallel_drop_sequences_by_craft[craft_id] = sequence
			_update_mission_dropship_card_fields(craft_id, _build_drop_sequence_card_fields(sequence))
		else:
			completed_craft_ids.append(craft_id)
	for completed_craft_id in completed_craft_ids:
		_parallel_drop_sequences_by_craft.erase(completed_craft_id)
	if changed:
		if force_feedback_flush:
			_flush_mission_dropship_runtime_feedback(true, true)
		else:
			_refresh_world_overlays()
			if _mission_dropship_runtime_ui_refresh_remaining <= 0.0:
				_mission_dropship_runtime_ui_refresh_remaining = MISSION_DROPSHIP_RUNTIME_UI_REFRESH_SECONDS
				_refresh_mission_dropship_panel()
```
neu:
```gdscript
func _update_parallel_drop_sequences(delta: float) -> void:
	var dseq: MISSION_DROP_SEQUENCE_STATE = _drop_seq
	if dseq.parallel_by_craft.is_empty():
		return
	var completed_craft_ids: Array = []
	var changed: bool = false
	var force_feedback_flush: bool = false
	for craft_id_variant in dseq.parallel_by_craft.keys():
		var craft_id: String = String(craft_id_variant).strip_edges()
		if craft_id.is_empty():
			completed_craft_ids.append(craft_id_variant)
			continue
		var sequence_variant = dseq.parallel_by_craft.get(craft_id_variant, {})
		if typeof(sequence_variant) != TYPE_DICTIONARY:
			completed_craft_ids.append(craft_id_variant)
			continue
		var sequence: Dictionary = Dictionary(sequence_variant).duplicate(true)
		if not _is_drop_sequence_dict_active(sequence):
			completed_craft_ids.append(craft_id_variant)
			continue
		var previous_phase: String = String(sequence.get("phase", "")).strip_edges().to_lower()
		var previous_unit_index: int = int(sequence.get("unit_index", 0))
		if _update_drop_sequence_dict(sequence, delta):
			changed = true
			var next_phase: String = String(sequence.get("phase", "")).strip_edges().to_lower()
			var next_unit_index: int = int(sequence.get("unit_index", 0))
			if next_phase != previous_phase or next_unit_index != previous_unit_index:
				force_feedback_flush = true
		if _is_drop_sequence_dict_active(sequence):
			dseq.set_parallel(craft_id, sequence)
			_update_mission_dropship_card_fields(craft_id, _build_drop_sequence_card_fields(sequence))
		else:
			completed_craft_ids.append(craft_id)
	for completed_craft_id in completed_craft_ids:
		dseq.forget_parallel(completed_craft_id)
	if changed:
		if force_feedback_flush:
			_flush_mission_dropship_runtime_feedback(true, true)
		else:
			_refresh_world_overlays()
			if _mission_dropship_runtime_ui_refresh_remaining <= 0.0:
				_mission_dropship_runtime_ui_refresh_remaining = MISSION_DROPSHIP_RUNTIME_UI_REFRESH_SECONDS
				_refresh_mission_dropship_panel()
```

## 9. _present_drop_sequence_interpolated · hotpath (Basiszeilen 38322-38330)

alt:
```gdscript
func _present_drop_sequence_interpolated() -> void:
	if _drop_sequence_phase != DROP_SEQUENCE_INBOUND and _drop_sequence_phase != DROP_SEQUENCE_OUTBOUND:
		_drop_sequence_last_presented = Vector2.INF
		return
	var shown: Vector2 = get_drop_sequence_display_position(Engine.get_physics_interpolation_fraction())
	if shown.is_equal_approx(_drop_sequence_last_presented):
		return
	_drop_sequence_last_presented = shown
	_refresh_world_overlays()
```
neu:
```gdscript
func _present_drop_sequence_interpolated() -> void:
	var dseq: MISSION_DROP_SEQUENCE_STATE = _drop_seq
	if dseq.phase != DROP_SEQUENCE_INBOUND and dseq.phase != DROP_SEQUENCE_OUTBOUND:
		dseq.last_presented = Vector2.INF
		return
	var shown: Vector2 = get_drop_sequence_display_position(Engine.get_physics_interpolation_fraction())
	if shown.is_equal_approx(dseq.last_presented):
		return
	dseq.last_presented = shown
	_refresh_world_overlays()
```

## 10. get_drop_sequence_display_position · hotpath (Basiszeilen 38311-38318)

alt:
```gdscript
func get_drop_sequence_display_position(fraction: float) -> Vector2:
	if not _orders_run_on_simulation_tick():
		return _drop_sequence_position
	if not _drop_sequence_tick_position.is_finite() or not _drop_sequence_position.is_equal_approx(_drop_sequence_tick_position):
		return _drop_sequence_position
	if _drop_sequence_prev_position.distance_to(_drop_sequence_position) > _drop_sequence_step_limit:
		return _drop_sequence_position
	return _drop_sequence_prev_position.lerp(_drop_sequence_position, clampf(fraction, 0.0, 1.0))
```
neu:
```gdscript
func get_drop_sequence_display_position(fraction: float) -> Vector2:
	var dseq: MISSION_DROP_SEQUENCE_STATE = _drop_seq
	if not _orders_run_on_simulation_tick():
		return dseq.position
	if not dseq.tick_position.is_finite() or not dseq.position.is_equal_approx(dseq.tick_position):
		return dseq.position
	if dseq.prev_position.distance_to(dseq.position) > dseq.step_limit:
		return dseq.position
	return dseq.prev_position.lerp(dseq.position, clampf(fraction, 0.0, 1.0))
```

## 11. _advance_primary_drop_sequence_unloading · hotpath (Basiszeilen 38574-38594)

alt:
```gdscript
func _advance_primary_drop_sequence_unloading(delta: float) -> bool:
	if _drop_sequence_units.is_empty():
		return true
	_drop_sequence_timer += maxf(delta, 0.0)
	var previous_unit_index: int = _drop_sequence_unit_index
	var hex_active:bool=_has_live_hex_deployment_owner()
	if hex_active and not String(_drop_sequence_hex_admission.get("pending_unit_id","")).is_empty():_deploy_next_embarked_unit()
	while _drop_sequence_timer >= DROP_UNLOAD_INTERVAL_SECONDS and _drop_sequence_unit_index < _drop_sequence_units.size() and (not hex_active or String(_drop_sequence_hex_admission.get("pending_unit_id","")).is_empty()):
		_drop_sequence_timer -= DROP_UNLOAD_INTERVAL_SECONDS
		var before_index:int=_drop_sequence_unit_index
		_deploy_next_embarked_unit()
		if _drop_sequence_unit_index==before_index:break
	var deployed_this_tick: bool = _drop_sequence_unit_index != previous_unit_index
	if _is_active_drop_sequence_for_craft(_mission_drop_craft_id):
		_mission_drop_passenger_count = _embarked_unit_ids.size()
		_mission_drop_progress = _build_active_drop_sequence_progress_value()
	_store_active_drop_sequence_card()
	var did_flush_feedback: bool = _flush_mission_dropship_runtime_feedback(deployed_this_tick, false)
	if deployed_this_tick and not did_flush_feedback:
		_refresh_world_overlays()
	return _drop_sequence_unit_index >= _drop_sequence_units.size()
```
neu:
```gdscript
func _advance_primary_drop_sequence_unloading(delta: float) -> bool:
	var dseq: MISSION_DROP_SEQUENCE_STATE = _drop_seq
	if dseq.units.is_empty():
		return true
	dseq.timer += maxf(delta, 0.0)
	var previous_unit_index: int = dseq.unit_index
	var hex_active:bool=_has_live_hex_deployment_owner()
	if hex_active and not String(dseq.hex_admission.get("pending_unit_id","")).is_empty():_deploy_next_embarked_unit()
	while dseq.timer >= DROP_UNLOAD_INTERVAL_SECONDS and dseq.unit_index < dseq.units.size() and (not hex_active or String(dseq.hex_admission.get("pending_unit_id","")).is_empty()):
		dseq.timer -= DROP_UNLOAD_INTERVAL_SECONDS
		var before_index:int=dseq.unit_index
		_deploy_next_embarked_unit()
		if dseq.unit_index==before_index:break
	var deployed_this_tick: bool = dseq.unit_index != previous_unit_index
	if _is_active_drop_sequence_for_craft(_mission_drop_craft_id):
		_mission_drop_passenger_count = _embarked_unit_ids.size()
		_mission_drop_progress = _build_active_drop_sequence_progress_value()
	_store_active_drop_sequence_card()
	var did_flush_feedback: bool = _flush_mission_dropship_runtime_feedback(deployed_this_tick, false)
	if deployed_this_tick and not did_flush_feedback:
		_refresh_world_overlays()
	return dseq.unit_index >= dseq.units.size()
```

## 12. _deploy_next_embarked_unit · hotpath (Basiszeilen 38891-38935)

alt:
```gdscript
func _deploy_next_embarked_unit() -> void:
	if _requires_hex_deployment_owner():
		if not _has_live_hex_deployment_owner():
			_last_command_text="Ausstieg wartet"
			return
		var sequence:Dictionary={"units":_drop_sequence_units,"unit_index":_drop_sequence_unit_index,"embarked_unit_ids":_drop_sequence_embarked_unit_ids,"lz_position":_drop_sequence_lz_position,"approach_angle":_drop_sequence_approach_angle,"hex_admission":_drop_sequence_hex_admission,"craft_id":_drop_sequence_craft_id}
		_advance_hex_drop_unit(sequence)
		_drop_sequence_unit_index=int(sequence.unit_index)
		_drop_sequence_embarked_unit_ids=sequence.embarked_unit_ids
		_drop_sequence_hex_admission=sequence.get("hex_admission",{})
		return
	if _drop_sequence_unit_index >= _drop_sequence_units.size():
		return
	var unit = _drop_sequence_units[_drop_sequence_unit_index]
	var unload_index: int = _drop_sequence_unit_index
	_drop_sequence_unit_index += 1
	if unit == null or not unit.has_method("get_unit_id"):
		return
	var unit_id: String = String(unit.call("get_unit_id"))
	_drop_sequence_embarked_unit_ids.erase(unit_id)
	var deploy_position: Vector2 = _drop_sequence_lz_position + _get_unload_offset(unload_index, _get_drop_sequence_approach_angle_name())
	_transport_state.mark_deployed(unit_id, deploy_position)
	if preview_mode:
		if unit is Node2D:
			(unit as Node2D).global_position = deploy_position
		if unit is CanvasItem:
			(unit as CanvasItem).visible = true
		if unit.has_method("set_runtime_status"):
			unit.call("set_runtime_status", "idle")
		if unit.has_method("refresh_terrain_readability"):
			unit.call("refresh_terrain_readability")
	else:
		_enqueue_dropship_deploy_effect(unit, unit_id, deploy_position)
		_fireteam_runtime_ui_refresh_frames_remaining = 6
	if unit.has_method("show_event_text"):
		unit.call("show_event_text", "AB", Color(0.55, 1.0, 0.72, 1.0), 1.5)
	var fireteam_id: String = String(unit.call("get_fireteam_id")).strip_edges().to_lower() if unit.has_method("get_fireteam_id") else ""
	if not fireteam_id.is_empty():
		_transport_state.mark_security_pending(fireteam_id)
		if preview_mode:
			_maybe_start_active_phase_for_fireteam(fireteam_id)
		else:
			_transport_state.mark_activation_pending(fireteam_id)
	_last_command_text = "AB %d/%d" % [_drop_sequence_unit_index, _drop_sequence_units.size()]
	_update_ui()
```
neu:
```gdscript
func _deploy_next_embarked_unit() -> void:
	var dseq: MISSION_DROP_SEQUENCE_STATE = _drop_seq
	if _requires_hex_deployment_owner():
		if not _has_live_hex_deployment_owner():
			_last_command_text="Ausstieg wartet"
			return
		var sequence:Dictionary={"units":dseq.units,"unit_index":dseq.unit_index,"embarked_unit_ids":dseq.embarked_unit_ids,"lz_position":dseq.lz_position,"approach_angle":dseq.approach_angle,"hex_admission":dseq.hex_admission,"craft_id":dseq.craft_id}
		_advance_hex_drop_unit(sequence)
		dseq.apply_hex_progress(int(sequence.unit_index), sequence.embarked_unit_ids, sequence.get("hex_admission",{}))
		return
	if dseq.unit_index >= dseq.units.size():
		return
	var unit = dseq.units[dseq.unit_index]
	var unload_index: int = dseq.advance_unit_index()
	if unit == null or not unit.has_method("get_unit_id"):
		return
	var unit_id: String = String(unit.call("get_unit_id"))
	dseq.remove_embarked(unit_id)
	var deploy_position: Vector2 = dseq.lz_position + _get_unload_offset(unload_index, _get_drop_sequence_approach_angle_name())
	_transport_state.mark_deployed(unit_id, deploy_position)
	if preview_mode:
		if unit is Node2D:
			(unit as Node2D).global_position = deploy_position
		if unit is CanvasItem:
			(unit as CanvasItem).visible = true
		if unit.has_method("set_runtime_status"):
			unit.call("set_runtime_status", "idle")
		if unit.has_method("refresh_terrain_readability"):
			unit.call("refresh_terrain_readability")
	else:
		_enqueue_dropship_deploy_effect(unit, unit_id, deploy_position)
		_fireteam_runtime_ui_refresh_frames_remaining = 6
	if unit.has_method("show_event_text"):
		unit.call("show_event_text", "AB", Color(0.55, 1.0, 0.72, 1.0), 1.5)
	var fireteam_id: String = String(unit.call("get_fireteam_id")).strip_edges().to_lower() if unit.has_method("get_fireteam_id") else ""
	if not fireteam_id.is_empty():
		_transport_state.mark_security_pending(fireteam_id)
		if preview_mode:
			_maybe_start_active_phase_for_fireteam(fireteam_id)
		else:
			_transport_state.mark_activation_pending(fireteam_id)
	_last_command_text = "AB %d/%d" % [dseq.unit_index, dseq.units.size()]
	_update_ui()
```

## 13. _store_active_drop_sequence_card · hotpath (Basiszeilen 12575-12578)

alt:
```gdscript
func _store_active_drop_sequence_card() -> void:
	if not _is_drop_sequence_active() or _drop_sequence_craft_id.strip_edges().is_empty():
		return
	_mission_drop_cards = _sanitize_mission_dropship_cards(_merge_active_drop_sequence_into_cards(_sanitize_mission_dropship_cards(_mission_drop_cards)))
```
neu:
```gdscript
func _store_active_drop_sequence_card() -> void:
	var dseq: MISSION_DROP_SEQUENCE_STATE = _drop_seq
	if not _is_drop_sequence_active() or dseq.craft_id.strip_edges().is_empty():
		return
	_mission_drop_cards = _sanitize_mission_dropship_cards(_merge_active_drop_sequence_into_cards(_sanitize_mission_dropship_cards(_mission_drop_cards)))
```

## 14. _merge_active_drop_sequence_into_cards · hotpath (Basiszeilen 12581-12608)

alt:
```gdscript
func _merge_active_drop_sequence_into_cards(cards: Array) -> Array:
	var active_sequences: Array = []
	if _is_drop_sequence_active() and not _drop_sequence_craft_id.strip_edges().is_empty():
		active_sequences.append(_capture_active_drop_sequence())
	for sequence_variant in _parallel_drop_sequences_by_craft.values():
		if typeof(sequence_variant) != TYPE_DICTIONARY:
			continue
		var sequence: Dictionary = Dictionary(sequence_variant)
		if _is_drop_sequence_dict_active(sequence) and not String(sequence.get("craft_id", "")).strip_edges().is_empty():
			active_sequences.append(sequence)
	for sequence_variant in active_sequences:
		var active_card_fields: Dictionary = _build_drop_sequence_card_fields(Dictionary(sequence_variant))
		var active_craft_id: String = String(active_card_fields.get("craft_id", "")).strip_edges()
		if active_craft_id.is_empty():
			continue
		var did_merge_active_card: bool = false
		for index in range(cards.size()):
			var card: Dictionary = Dictionary(cards[index]).duplicate(true)
			if String(card.get("craft_id", "")).strip_edges() != active_craft_id:
				continue
			for key in active_card_fields.keys():
				card[key] = active_card_fields[key]
			cards[index] = card
			did_merge_active_card = true
			break
		if not did_merge_active_card:
			cards.append(active_card_fields)
	return cards
```
neu:
```gdscript
func _merge_active_drop_sequence_into_cards(cards: Array) -> Array:
	var dseq: MISSION_DROP_SEQUENCE_STATE = _drop_seq
	var active_sequences: Array = []
	if _is_drop_sequence_active() and not dseq.craft_id.strip_edges().is_empty():
		active_sequences.append(_capture_active_drop_sequence())
	for sequence_variant in dseq.parallel_by_craft.values():
		if typeof(sequence_variant) != TYPE_DICTIONARY:
			continue
		var sequence: Dictionary = Dictionary(sequence_variant)
		if _is_drop_sequence_dict_active(sequence) and not String(sequence.get("craft_id", "")).strip_edges().is_empty():
			active_sequences.append(sequence)
	for sequence_variant in active_sequences:
		var active_card_fields: Dictionary = _build_drop_sequence_card_fields(Dictionary(sequence_variant))
		var active_craft_id: String = String(active_card_fields.get("craft_id", "")).strip_edges()
		if active_craft_id.is_empty():
			continue
		var did_merge_active_card: bool = false
		for index in range(cards.size()):
			var card: Dictionary = Dictionary(cards[index]).duplicate(true)
			if String(card.get("craft_id", "")).strip_edges() != active_craft_id:
				continue
			for key in active_card_fields.keys():
				card[key] = active_card_fields[key]
			cards[index] = card
			did_merge_active_card = true
			break
		if not did_merge_active_card:
			cards.append(active_card_fields)
	return cards
```

## 15. _build_active_drop_sequence_progress_value · hotpath (Basiszeilen 15801-15818)

alt:
```gdscript
func _build_active_drop_sequence_progress_value() -> float:
	if _drop_sequence_phase == DROP_SEQUENCE_INBOUND:
		var staging_position: Vector2 = _get_drop_sequence_staging_position()
		var total_distance: float = staging_position.distance_to(_drop_sequence_lz_position)
		if total_distance > 0.001:
			var covered_distance: float = total_distance - _drop_sequence_position.distance_to(_drop_sequence_lz_position)
			return clampf((covered_distance / total_distance) * 100.0, 0.0, 100.0)
		return 0.0
	if _drop_sequence_phase == DROP_SEQUENCE_OUTBOUND:
		var exit_position: Vector2 = _get_drop_sequence_exit_position()
		var total_return_distance: float = _drop_sequence_lz_position.distance_to(exit_position)
		if total_return_distance > 0.001:
			var covered_return_distance: float = total_return_distance - _drop_sequence_position.distance_to(exit_position)
			return clampf((covered_return_distance / total_return_distance) * 100.0, 0.0, 100.0)
		return 0.0
	if _drop_sequence_phase == DROP_SEQUENCE_UNLOADING:
		return _build_drop_unload_progress_value(_drop_sequence_unit_index, _drop_sequence_units.size(), _drop_sequence_timer)
	return _mission_drop_progress
```
neu:
```gdscript
func _build_active_drop_sequence_progress_value() -> float:
	var dseq: MISSION_DROP_SEQUENCE_STATE = _drop_seq
	if dseq.phase == DROP_SEQUENCE_INBOUND:
		var staging_position: Vector2 = _get_drop_sequence_staging_position()
		var total_distance: float = staging_position.distance_to(dseq.lz_position)
		if total_distance > 0.001:
			var covered_distance: float = total_distance - dseq.position.distance_to(dseq.lz_position)
			return clampf((covered_distance / total_distance) * 100.0, 0.0, 100.0)
		return 0.0
	if dseq.phase == DROP_SEQUENCE_OUTBOUND:
		var exit_position: Vector2 = _get_drop_sequence_exit_position()
		var total_return_distance: float = dseq.lz_position.distance_to(exit_position)
		if total_return_distance > 0.001:
			var covered_return_distance: float = total_return_distance - dseq.position.distance_to(exit_position)
			return clampf((covered_return_distance / total_return_distance) * 100.0, 0.0, 100.0)
		return 0.0
	if dseq.phase == DROP_SEQUENCE_UNLOADING:
		return _build_drop_unload_progress_value(dseq.unit_index, dseq.units.size(), dseq.timer)
	return _mission_drop_progress
```

## 16. _get_drop_sequence_approach_angle_name · hotpath (Basiszeilen 39086-39087)

alt:
```gdscript
func _get_drop_sequence_approach_angle_name() -> String:
	return _sanitize_approach_angle_name(_drop_sequence_approach_angle, _get_approach_angle_name())
```
neu:
```gdscript
func _get_drop_sequence_approach_angle_name() -> String:
	var dseq: MISSION_DROP_SEQUENCE_STATE = _drop_seq
	return _sanitize_approach_angle_name(dseq.approach_angle, _get_approach_angle_name())
```

## 17. _get_drop_sequence_staging_position · hotpath (Basiszeilen 39101-39105)

alt:
```gdscript
func _get_drop_sequence_staging_position() -> Vector2:
	var offset: Vector2 = Vector2(APPROACH_OFFSETS.get(_get_drop_sequence_approach_angle_name(), Vector2(180.0, -112.0)))
	if offset.length_squared() <= 0.001:
		offset = Vector2(180.0, -112.0)
	return _drop_sequence_lz_position + offset.normalized() * _get_drop_offmap_distance()
```
neu:
```gdscript
func _get_drop_sequence_staging_position() -> Vector2:
	var dseq: MISSION_DROP_SEQUENCE_STATE = _drop_seq
	var offset: Vector2 = Vector2(APPROACH_OFFSETS.get(_get_drop_sequence_approach_angle_name(), Vector2(180.0, -112.0)))
	if offset.length_squared() <= 0.001:
		offset = Vector2(180.0, -112.0)
	return dseq.lz_position + offset.normalized() * _get_drop_offmap_distance()
```

## 18. _get_primary_dropship_target_position · hotpath (Basiszeilen 39114-39119)

alt:
```gdscript
func _get_primary_dropship_target_position(current_dropship_position: Vector2) -> Vector2:
	if _drop_sequence_phase == DROP_SEQUENCE_OUTBOUND or _mission_drop_state == "to_fob" or _mission_drop_state == "to_homebase":
		return _get_drop_exit_position()
	if _has_lz_position:
		return _lz_position
	return current_dropship_position
```
neu:
```gdscript
func _get_primary_dropship_target_position(current_dropship_position: Vector2) -> Vector2:
	var dseq: MISSION_DROP_SEQUENCE_STATE = _drop_seq
	if dseq.phase == DROP_SEQUENCE_OUTBOUND or _mission_drop_state == "to_fob" or _mission_drop_state == "to_homebase":
		return _get_drop_exit_position()
	if _has_lz_position:
		return _lz_position
	return current_dropship_position
```

## 19. _refresh_world_overlays · hotpath (Basiszeilen 16869-16955)

alt:
```gdscript
func _refresh_world_overlays() -> void:
	var primary_has_live_drop_state: bool = not _mission_drop_state.is_empty()
	var primary_has_live_drop_sequence: bool = not _drop_sequence_phase.is_empty()
	var dropship_position: Vector2 = _drop_sequence_position if primary_has_live_drop_sequence else _get_drop_staging_position()
	# G5d: Bild und Marke zeigen die zwischen den Ticks interpolierte Lage; Schnappschuss/Netz und Regeln bleiben bei der Tick-Lage.
	var shown_dropship_position: Vector2 = get_drop_sequence_display_position(Engine.get_physics_interpolation_fraction()) if primary_has_live_drop_sequence else dropship_position
	var dropship_visuals: Array = _build_mission_dropship_visual_entries(primary_has_live_drop_state or primary_has_live_drop_sequence, shown_dropship_position)
	var dropship_visible: bool = not dropship_visuals.is_empty()
	var primary_dropship_position: Vector2 = dropship_position
	var primary_dropship_target: Vector2 = _get_primary_dropship_target_position(primary_dropship_position)
	if not dropship_visuals.is_empty() and not (primary_has_live_drop_state or primary_has_live_drop_sequence):
		var first_visual: Dictionary = Dictionary(dropship_visuals[0])
		primary_dropship_position = Vector2(first_visual.get("dropship_position", primary_dropship_position))
		primary_dropship_target = Vector2(first_visual.get("dropship_target_position", primary_dropship_target))
	_publish_dropship_snapshot_context(
		{
			"visible": dropship_visible,
			"state": _drop_sequence_phase if primary_has_live_drop_sequence else _mission_drop_state,
			"has_lz": _has_lz_position,
			"show_lz_marker": _has_lz_position and _should_show_lz_marker_for_state(_drop_sequence_phase if primary_has_live_drop_sequence else _mission_drop_state),
			"lz_position": _lz_position,
			"position": primary_dropship_position,
			"target_position": primary_dropship_target,
			# Texture-bearing visual entries belong only to the local view below.
			# The wire contract reconstructs ships from the existing drop cards.
			"progress": _build_mission_dropship_progress_value(),
			"air_asset_status": get_air_asset_status_snapshot(),
			"mission_drop_cards": _build_mission_drop_cards_snapshot(),
			"embarked_unit_ids": _build_sorted_drop_unit_id_array(_build_hud_embarked_unit_state()),
			"deployed_unit_ids": _build_sorted_drop_unit_id_array(_deployed_unit_ids),
		}
	)

	var primary_3d_view = _get_primary_3d_view()
	if primary_3d_view != null:
		if _primary_view_bridge.call(
			"sync_mission_drop_visual_state",
			get_parent(),
			{
				"has_lz_position": _has_lz_position,
				"show_lz_marker": _has_lz_position and _should_show_lz_marker_for_state(_drop_sequence_phase if primary_has_live_drop_sequence else _mission_drop_state),
				"lz_position": _lz_position,
				"lz_label": _build_mission_dropship_lz_name(_mission_drop_craft_id, _mission_drop_display_name, _get_mission_dropship_card_order_number(_mission_drop_craft_id)) if _has_lz_position else "",
				"dropship_visible": dropship_visible,
				"dropship_position": shown_dropship_position if primary_has_live_drop_sequence else primary_dropship_position,
				"dropship_target_position": primary_dropship_target,
				"dropship_visuals": dropship_visuals,
				"dropship_texture": _get_mission_dropship_texture(),
			}
		):
			_refresh_meta_transfer_route_overlay()
			return

	var lz_marker := get_node_or_null("../LZMarker") as Node2D
	var show_primary_lz_marker: bool = _has_lz_position and _should_show_lz_marker_for_state(_drop_sequence_phase if primary_has_live_drop_sequence else _mission_drop_state)
	if lz_marker != null:
		lz_marker.visible = show_primary_lz_marker
		if show_primary_lz_marker:
			lz_marker.global_position = _lz_position

	var dropship_marker := get_node_or_null("../DropshipPlanMarker") as Node2D
	if dropship_marker != null:
		var has_live_drop_state: bool = not _mission_drop_state.is_empty()
		var has_live_drop_sequence: bool = not _drop_sequence_phase.is_empty()
		if not has_live_drop_state and not has_live_drop_sequence:
			dropship_marker.visible = false
		else:
			var sprite := dropship_marker.get_node_or_null("Sprite") as Sprite2D
			dropship_marker.visible = true
			if has_live_drop_sequence and (_drop_sequence_phase == DROP_SEQUENCE_INBOUND or _drop_sequence_phase == DROP_SEQUENCE_LANDED or _drop_sequence_phase == DROP_SEQUENCE_UNLOADING or _drop_sequence_phase == DROP_SEQUENCE_COMPLETE or _drop_sequence_phase == DROP_SEQUENCE_OUTBOUND):
				dropship_marker.global_position = shown_dropship_position
			elif not _has_lz_position:
				dropship_marker.global_position = _get_drop_staging_position()
			else:
				dropship_marker.global_position = _get_drop_staging_position()
			if not _is_mission_dropship_position_inside_map_airspace(dropship_marker.global_position):
				dropship_marker.visible = false
			if sprite != null:
				sprite.texture = _get_mission_dropship_texture()
			var approach_line := dropship_marker.get_node_or_null("ApproachLine") as Line2D
			if approach_line != null:
				approach_line.clear_points()
				var line_delta: Vector2 = _lz_position - dropship_marker.global_position if show_primary_lz_marker else Vector2.ZERO
				if show_primary_lz_marker and line_delta.length_squared() > 4.0:
					approach_line.add_point(Vector2.ZERO)
					approach_line.add_point(line_delta)
	_refresh_meta_transfer_route_overlay()
```
neu:
```gdscript
func _refresh_world_overlays() -> void:
	var dseq: MISSION_DROP_SEQUENCE_STATE = _drop_seq
	var primary_has_live_drop_state: bool = not _mission_drop_state.is_empty()
	var primary_has_live_drop_sequence: bool = not dseq.phase.is_empty()
	var dropship_position: Vector2 = dseq.position if primary_has_live_drop_sequence else _get_drop_staging_position()
	# G5d: Bild und Marke zeigen die zwischen den Ticks interpolierte Lage; Schnappschuss/Netz und Regeln bleiben bei der Tick-Lage.
	var shown_dropship_position: Vector2 = get_drop_sequence_display_position(Engine.get_physics_interpolation_fraction()) if primary_has_live_drop_sequence else dropship_position
	var dropship_visuals: Array = _build_mission_dropship_visual_entries(primary_has_live_drop_state or primary_has_live_drop_sequence, shown_dropship_position)
	var dropship_visible: bool = not dropship_visuals.is_empty()
	var primary_dropship_position: Vector2 = dropship_position
	var primary_dropship_target: Vector2 = _get_primary_dropship_target_position(primary_dropship_position)
	if not dropship_visuals.is_empty() and not (primary_has_live_drop_state or primary_has_live_drop_sequence):
		var first_visual: Dictionary = Dictionary(dropship_visuals[0])
		primary_dropship_position = Vector2(first_visual.get("dropship_position", primary_dropship_position))
		primary_dropship_target = Vector2(first_visual.get("dropship_target_position", primary_dropship_target))
	_publish_dropship_snapshot_context(
		{
			"visible": dropship_visible,
			"state": dseq.phase if primary_has_live_drop_sequence else _mission_drop_state,
			"has_lz": _has_lz_position,
			"show_lz_marker": _has_lz_position and _should_show_lz_marker_for_state(dseq.phase if primary_has_live_drop_sequence else _mission_drop_state),
			"lz_position": _lz_position,
			"position": primary_dropship_position,
			"target_position": primary_dropship_target,
			# Texture-bearing visual entries belong only to the local view below.
			# The wire contract reconstructs ships from the existing drop cards.
			"progress": _build_mission_dropship_progress_value(),
			"air_asset_status": get_air_asset_status_snapshot(),
			"mission_drop_cards": _build_mission_drop_cards_snapshot(),
			"embarked_unit_ids": _build_sorted_drop_unit_id_array(_build_hud_embarked_unit_state()),
			"deployed_unit_ids": _build_sorted_drop_unit_id_array(_deployed_unit_ids),
		}
	)

	var primary_3d_view = _get_primary_3d_view()
	if primary_3d_view != null:
		if _primary_view_bridge.call(
			"sync_mission_drop_visual_state",
			get_parent(),
			{
				"has_lz_position": _has_lz_position,
				"show_lz_marker": _has_lz_position and _should_show_lz_marker_for_state(dseq.phase if primary_has_live_drop_sequence else _mission_drop_state),
				"lz_position": _lz_position,
				"lz_label": _build_mission_dropship_lz_name(_mission_drop_craft_id, _mission_drop_display_name, _get_mission_dropship_card_order_number(_mission_drop_craft_id)) if _has_lz_position else "",
				"dropship_visible": dropship_visible,
				"dropship_position": shown_dropship_position if primary_has_live_drop_sequence else primary_dropship_position,
				"dropship_target_position": primary_dropship_target,
				"dropship_visuals": dropship_visuals,
				"dropship_texture": _get_mission_dropship_texture(),
			}
		):
			_refresh_meta_transfer_route_overlay()
			return

	var lz_marker := get_node_or_null("../LZMarker") as Node2D
	var show_primary_lz_marker: bool = _has_lz_position and _should_show_lz_marker_for_state(dseq.phase if primary_has_live_drop_sequence else _mission_drop_state)
	if lz_marker != null:
		lz_marker.visible = show_primary_lz_marker
		if show_primary_lz_marker:
			lz_marker.global_position = _lz_position

	var dropship_marker := get_node_or_null("../DropshipPlanMarker") as Node2D
	if dropship_marker != null:
		var has_live_drop_state: bool = not _mission_drop_state.is_empty()
		var has_live_drop_sequence: bool = not dseq.phase.is_empty()
		if not has_live_drop_state and not has_live_drop_sequence:
			dropship_marker.visible = false
		else:
			var sprite := dropship_marker.get_node_or_null("Sprite") as Sprite2D
			dropship_marker.visible = true
			if has_live_drop_sequence and (dseq.phase == DROP_SEQUENCE_INBOUND or dseq.phase == DROP_SEQUENCE_LANDED or dseq.phase == DROP_SEQUENCE_UNLOADING or dseq.phase == DROP_SEQUENCE_COMPLETE or dseq.phase == DROP_SEQUENCE_OUTBOUND):
				dropship_marker.global_position = shown_dropship_position
			elif not _has_lz_position:
				dropship_marker.global_position = _get_drop_staging_position()
			else:
				dropship_marker.global_position = _get_drop_staging_position()
			if not _is_mission_dropship_position_inside_map_airspace(dropship_marker.global_position):
				dropship_marker.visible = false
			if sprite != null:
				sprite.texture = _get_mission_dropship_texture()
			var approach_line := dropship_marker.get_node_or_null("ApproachLine") as Line2D
			if approach_line != null:
				approach_line.clear_points()
				var line_delta: Vector2 = _lz_position - dropship_marker.global_position if show_primary_lz_marker else Vector2.ZERO
				if show_primary_lz_marker and line_delta.length_squared() > 4.0:
					approach_line.add_point(Vector2.ZERO)
					approach_line.add_point(line_delta)
	_refresh_meta_transfer_route_overlay()
```

## 20. _build_mission_dropship_visual_entries · hotpath (Basiszeilen 16961-17021)

alt:
```gdscript
func _build_mission_dropship_visual_entries(primary_visible: bool, primary_position: Vector2) -> Array:
	var entries: Array = []
	var seen_craft_ids: Dictionary = {}
	var selected_craft_id: String = _mission_drop_craft_id.strip_edges()
	var cards: Array = _get_mission_dropship_card_entries()
	var contact_focus_active: bool = _is_mission_contact_focus_active()
	cards = _build_contact_focused_mission_dropship_card_entries(cards, contact_focus_active)
	for index in range(cards.size()):
		var card: Dictionary = Dictionary(cards[index])
		var craft_id: String = String(card.get("craft_id", "")).strip_edges()
		if craft_id.is_empty():
			craft_id = "mission_drop_%d" % index
		if seen_craft_ids.has(craft_id):
			continue
		var entry: Dictionary = _build_mission_dropship_visual_entry(card, index, primary_visible, primary_position, craft_id == selected_craft_id, craft_id == _drop_sequence_craft_id.strip_edges(), cards.size())
		if entry.is_empty():
			continue
		seen_craft_ids[craft_id] = true
		entries.append(entry)
	if entries.is_empty() and primary_visible and _is_mission_dropship_position_inside_map_airspace(primary_position):
		var target_position: Vector2 = _get_primary_dropship_target_position(primary_position)
		entries.append(
			{
				"craft_id": selected_craft_id if not selected_craft_id.is_empty() else "mission_drop_sequence",
				"display_name": _mission_drop_display_name if not _mission_drop_display_name.is_empty() else "Dropship",
				"state": _drop_sequence_phase if not _drop_sequence_phase.is_empty() else _mission_drop_state,
				"dropship_visible": true,
				"dropship_position": primary_position,
				"dropship_target_position": target_position,
				"flight_heading_origin": _get_drop_sequence_staging_position() if _has_lz_position and _drop_sequence_phase != DROP_SEQUENCE_OUTBOUND else primary_position,
				"has_lz_position": _has_lz_position,
				"show_lz_marker": _has_lz_position and _should_show_lz_marker_for_state(_drop_sequence_phase if not _drop_sequence_phase.is_empty() else _mission_drop_state),
				"lz_position": _lz_position,
				"lz_label": _build_mission_dropship_lz_name(selected_craft_id, _mission_drop_display_name, _get_mission_dropship_card_order_number(selected_craft_id)),
				"dropship_texture": _get_mission_dropship_texture(),
				"approach_vector_shape": "wide_arrow",
				"team_id": get_local_command_team_id(),
				"selected": true,
			}
		)
	var cargo_entry: Dictionary = _build_mission_cargo_touchdown_visual_entry(entries.size())
	if not cargo_entry.is_empty():
		entries.append(cargo_entry)
	var simulation: Node = get_node_or_null("../SimulationRoot")
	var radar_seen := {}
	if Time.get_ticks_msec() >= _air_radar_projection_expires_ms:
		_air_radar_projection_cache.clear()
		_air_radar_projection_expires_ms = Time.get_ticks_msec() + 500
	if simulation != null:
		for card: Dictionary in cards:
			var craft_id := String(card.get("craft_id", ""))
			if not _air_radar_projection_cache.has(craft_id):
				_air_radar_projection_cache[craft_id] = simulation.get_air_support_radar_contacts(craft_id)
			var radar: Dictionary = _air_radar_projection_cache[craft_id]
			if not radar.get("ok", false): continue
			for contact: Dictionary in radar.get("projections", []):
				var id := String(contact.get("craft_id", ""))
				if id.is_empty() or radar_seen.has(id): continue
				radar_seen[id] = true
				entries.append({"craft_id":"radar:" + id, "radar_contact":true, "dropship_visible":true, "dropship_position":contact.position, "show_lz_marker":false, "show_approach_vector":false, "team_id":get_local_command_team_id()})
	return entries
```
neu:
```gdscript
func _build_mission_dropship_visual_entries(primary_visible: bool, primary_position: Vector2) -> Array:
	var dseq: MISSION_DROP_SEQUENCE_STATE = _drop_seq
	var entries: Array = []
	var seen_craft_ids: Dictionary = {}
	var selected_craft_id: String = _mission_drop_craft_id.strip_edges()
	var cards: Array = _get_mission_dropship_card_entries()
	var contact_focus_active: bool = _is_mission_contact_focus_active()
	cards = _build_contact_focused_mission_dropship_card_entries(cards, contact_focus_active)
	for index in range(cards.size()):
		var card: Dictionary = Dictionary(cards[index])
		var craft_id: String = String(card.get("craft_id", "")).strip_edges()
		if craft_id.is_empty():
			craft_id = "mission_drop_%d" % index
		if seen_craft_ids.has(craft_id):
			continue
		var entry: Dictionary = _build_mission_dropship_visual_entry(card, index, primary_visible, primary_position, craft_id == selected_craft_id, craft_id == dseq.craft_id.strip_edges(), cards.size())
		if entry.is_empty():
			continue
		seen_craft_ids[craft_id] = true
		entries.append(entry)
	if entries.is_empty() and primary_visible and _is_mission_dropship_position_inside_map_airspace(primary_position):
		var target_position: Vector2 = _get_primary_dropship_target_position(primary_position)
		entries.append(
			{
				"craft_id": selected_craft_id if not selected_craft_id.is_empty() else "mission_drop_sequence",
				"display_name": _mission_drop_display_name if not _mission_drop_display_name.is_empty() else "Dropship",
				"state": dseq.phase if not dseq.phase.is_empty() else _mission_drop_state,
				"dropship_visible": true,
				"dropship_position": primary_position,
				"dropship_target_position": target_position,
				"flight_heading_origin": _get_drop_sequence_staging_position() if _has_lz_position and dseq.phase != DROP_SEQUENCE_OUTBOUND else primary_position,
				"has_lz_position": _has_lz_position,
				"show_lz_marker": _has_lz_position and _should_show_lz_marker_for_state(dseq.phase if not dseq.phase.is_empty() else _mission_drop_state),
				"lz_position": _lz_position,
				"lz_label": _build_mission_dropship_lz_name(selected_craft_id, _mission_drop_display_name, _get_mission_dropship_card_order_number(selected_craft_id)),
				"dropship_texture": _get_mission_dropship_texture(),
				"approach_vector_shape": "wide_arrow",
				"team_id": get_local_command_team_id(),
				"selected": true,
			}
		)
	var cargo_entry: Dictionary = _build_mission_cargo_touchdown_visual_entry(entries.size())
	if not cargo_entry.is_empty():
		entries.append(cargo_entry)
	var simulation: Node = get_node_or_null("../SimulationRoot")
	var radar_seen := {}
	if Time.get_ticks_msec() >= _air_radar_projection_expires_ms:
		_air_radar_projection_cache.clear()
		_air_radar_projection_expires_ms = Time.get_ticks_msec() + 500
	if simulation != null:
		for card: Dictionary in cards:
			var craft_id := String(card.get("craft_id", ""))
			if not _air_radar_projection_cache.has(craft_id):
				_air_radar_projection_cache[craft_id] = simulation.get_air_support_radar_contacts(craft_id)
			var radar: Dictionary = _air_radar_projection_cache[craft_id]
			if not radar.get("ok", false): continue
			for contact: Dictionary in radar.get("projections", []):
				var id := String(contact.get("craft_id", ""))
				if id.is_empty() or radar_seen.has(id): continue
				radar_seen[id] = true
				entries.append({"craft_id":"radar:" + id, "radar_contact":true, "dropship_visible":true, "dropship_position":contact.position, "show_lz_marker":false, "show_approach_vector":false, "team_id":get_local_command_team_id()})
	return entries
```

## 21. _build_mission_dropship_visual_entry · hotpath (Basiszeilen 17164-17242)

alt:
```gdscript
func _build_mission_dropship_visual_entry(card: Dictionary, index: int, primary_visible: bool, primary_position: Vector2, is_selected: bool, is_active_sequence_card: bool, card_count: int = 1) -> Dictionary:
	var state: String = String(card.get("state", "")).strip_edges().to_lower()
	if is_active_sequence_card and _is_drop_sequence_active():
		state = _drop_sequence_phase
	if state.is_empty() and not (is_active_sequence_card and primary_visible):
		return {}
	if not _is_mission_dropship_state_visible_on_map(state) and not (is_active_sequence_card and primary_visible):
		return {}
	var craft_id: String = String(card.get("craft_id", "")).strip_edges()
	if craft_id.is_empty():
		craft_id = "mission_drop_%d" % index
	var display_name: String = String(card.get("display_name", "Dropship")).strip_edges()
	var ship_position: Vector2 = _get_mission_dropship_card_position(card, index, state)
	if is_active_sequence_card and _is_drop_sequence_active():
		ship_position = primary_position
	elif card.has("drop_sequence_position"):
		ship_position = _coerce_vector2_value(card.get("drop_sequence_position", ship_position), ship_position)
	elif card.has("dropship_position"):
		ship_position = _coerce_vector2_value(card.get("dropship_position", ship_position), ship_position)
	var simulation: Node = get_node_or_null("../SimulationRoot")
	var air_pose: Dictionary = simulation.get_air_support_world_pose(craft_id) if simulation != null and simulation.has_method("get_air_support_world_pose") else {}
	if not air_pose.is_empty():
		ship_position = air_pose.position
		state = DROP_SEQUENCE_INBOUND
	var target_position: Vector2 = _get_mission_dropship_card_target_position(card, index, state, ship_position)
	var has_lz: bool = bool(card.get("has_lz_position", false))
	var lz_position: Vector2 = _coerce_vector2_value(card.get("lz_position", _lz_position if is_selected else Vector2.ZERO), _lz_position if is_selected else Vector2.ZERO)
	var lz_label: String = String(card.get("lz_label", card.get("lz_name", ""))).strip_edges()
	if lz_label.is_empty() and has_lz:
		lz_label = _build_mission_dropship_lz_name(craft_id, display_name, index + 1)
	elif has_lz:
		lz_label = _build_mission_dropship_lz_name(craft_id, display_name, index + 1)
	var body_visible: bool = _should_show_mission_dropship_body_for_state(state) and _is_mission_dropship_position_inside_player_area(ship_position)
	if not body_visible and not has_lz:
		return {}
	var approach_origin_position: Vector2 = _get_mission_dropship_approach_origin_position(card, index, state, ship_position, has_lz, lz_position, is_selected)
	var heading_origin := ship_position
	if has_lz and state in [DROP_SEQUENCE_INBOUND, DROP_SEQUENCE_LANDED, DROP_SEQUENCE_UNLOADING, DROP_SEQUENCE_COMPLETE]:
		var angle := String(card.get("approach_angle", _get_approach_angle_name()))
		heading_origin = _get_drop_sequence_staging_position() if is_active_sequence_card else _get_drop_staging_position_for_lz(lz_position, angle)
	elif has_lz and state == DROP_SEQUENCE_OUTBOUND:
		heading_origin = lz_position
	var show_lz_marker: bool = has_lz and bool(card.get("show_lz_marker", _should_show_lz_marker_for_state(state)))
	var result := {
		"craft_id": craft_id,
		"model_id": String(card.get("model_id", "")),
		"craft_type": String(card.get("craft_type", "")),
		"visual_asset_id": String(card.get("visual_asset_id", "")),
		"display_name": display_name,
		"state": state,
		"dropship_visible": body_visible,
		"dropship_position": ship_position,
		"touchdown_progress": clampf(_drop_sequence_timer / 1.25, 0.0, 1.0) if _is_active_drop_sequence_for_craft(craft_id) else clampf(float(Dictionary(_parallel_drop_sequences_by_craft.get(craft_id, {})).get("timer", 0.0)) / 1.25, 0.0, 1.0),
		"requested_lz_position": Dictionary(_field_landing_by_craft.get(craft_id, {})).get("requested_lz_position", lz_position),
		"resolved_lz_position": Dictionary(_field_landing_by_craft.get(craft_id, {})).get("resolved_lz_position", lz_position),
		"dropship_target_position": target_position,
		"flight_heading_origin": heading_origin,
		"approach_origin_position": approach_origin_position,
		"approach_vector_origin_position": approach_origin_position,
		"approach_vector_target_position": lz_position if has_lz else target_position,
		"approach_vector_shape": "wide_arrow",
		"approach_angle": _sanitize_approach_angle_name(String(card.get("approach_angle", _get_approach_angle_name()))),
		"show_approach_vector": show_lz_marker,
		"has_lz_position": has_lz,
		"show_lz_marker": show_lz_marker,
		"lz_position": lz_position,
		"lz_label": lz_label,
		"dropship_texture": _get_mission_dropship_texture(card),
		"passenger_count": maxi(int(card.get("passenger_count", 0)), Array(card.get("embarked_unit_ids", [])).size()),
		"team_id": get_local_command_team_id(),
		"selected": is_selected,
	}

	if state in [DROP_SEQUENCE_LANDED,DROP_SEQUENCE_UNLOADING,DROP_SEQUENCE_COMPLETE]:
		var profile_contract = preload("res://scripts/mission/polisa_ground_body_profile.gd")
		var landing: Dictionary = _field_landing_by_craft.get(craft_id,{})
		var bound: Dictionary = profile_contract.read_bound(card,landing.get("ground_body_profile"))
		if bound.get("ok",false): result["ground_body_profile"] = bound.profile
	return result
```
neu:
```gdscript
func _build_mission_dropship_visual_entry(card: Dictionary, index: int, primary_visible: bool, primary_position: Vector2, is_selected: bool, is_active_sequence_card: bool, card_count: int = 1) -> Dictionary:
	var dseq: MISSION_DROP_SEQUENCE_STATE = _drop_seq
	var state: String = String(card.get("state", "")).strip_edges().to_lower()
	if is_active_sequence_card and _is_drop_sequence_active():
		state = dseq.phase
	if state.is_empty() and not (is_active_sequence_card and primary_visible):
		return {}
	if not _is_mission_dropship_state_visible_on_map(state) and not (is_active_sequence_card and primary_visible):
		return {}
	var craft_id: String = String(card.get("craft_id", "")).strip_edges()
	if craft_id.is_empty():
		craft_id = "mission_drop_%d" % index
	var display_name: String = String(card.get("display_name", "Dropship")).strip_edges()
	var ship_position: Vector2 = _get_mission_dropship_card_position(card, index, state)
	if is_active_sequence_card and _is_drop_sequence_active():
		ship_position = primary_position
	elif card.has("drop_sequence_position"):
		ship_position = _coerce_vector2_value(card.get("drop_sequence_position", ship_position), ship_position)
	elif card.has("dropship_position"):
		ship_position = _coerce_vector2_value(card.get("dropship_position", ship_position), ship_position)
	var simulation: Node = get_node_or_null("../SimulationRoot")
	var air_pose: Dictionary = simulation.get_air_support_world_pose(craft_id) if simulation != null and simulation.has_method("get_air_support_world_pose") else {}
	if not air_pose.is_empty():
		ship_position = air_pose.position
		state = DROP_SEQUENCE_INBOUND
	var target_position: Vector2 = _get_mission_dropship_card_target_position(card, index, state, ship_position)
	var has_lz: bool = bool(card.get("has_lz_position", false))
	var lz_position: Vector2 = _coerce_vector2_value(card.get("lz_position", _lz_position if is_selected else Vector2.ZERO), _lz_position if is_selected else Vector2.ZERO)
	var lz_label: String = String(card.get("lz_label", card.get("lz_name", ""))).strip_edges()
	if lz_label.is_empty() and has_lz:
		lz_label = _build_mission_dropship_lz_name(craft_id, display_name, index + 1)
	elif has_lz:
		lz_label = _build_mission_dropship_lz_name(craft_id, display_name, index + 1)
	var body_visible: bool = _should_show_mission_dropship_body_for_state(state) and _is_mission_dropship_position_inside_player_area(ship_position)
	if not body_visible and not has_lz:
		return {}
	var approach_origin_position: Vector2 = _get_mission_dropship_approach_origin_position(card, index, state, ship_position, has_lz, lz_position, is_selected)
	var heading_origin := ship_position
	if has_lz and state in [DROP_SEQUENCE_INBOUND, DROP_SEQUENCE_LANDED, DROP_SEQUENCE_UNLOADING, DROP_SEQUENCE_COMPLETE]:
		var angle := String(card.get("approach_angle", _get_approach_angle_name()))
		heading_origin = _get_drop_sequence_staging_position() if is_active_sequence_card else _get_drop_staging_position_for_lz(lz_position, angle)
	elif has_lz and state == DROP_SEQUENCE_OUTBOUND:
		heading_origin = lz_position
	var show_lz_marker: bool = has_lz and bool(card.get("show_lz_marker", _should_show_lz_marker_for_state(state)))
	var result := {
		"craft_id": craft_id,
		"model_id": String(card.get("model_id", "")),
		"craft_type": String(card.get("craft_type", "")),
		"visual_asset_id": String(card.get("visual_asset_id", "")),
		"display_name": display_name,
		"state": state,
		"dropship_visible": body_visible,
		"dropship_position": ship_position,
		"touchdown_progress": clampf(dseq.timer / 1.25, 0.0, 1.0) if _is_active_drop_sequence_for_craft(craft_id) else clampf(float(Dictionary(dseq.parallel_by_craft.get(craft_id, {})).get("timer", 0.0)) / 1.25, 0.0, 1.0),
		"requested_lz_position": Dictionary(_field_landing_by_craft.get(craft_id, {})).get("requested_lz_position", lz_position),
		"resolved_lz_position": Dictionary(_field_landing_by_craft.get(craft_id, {})).get("resolved_lz_position", lz_position),
		"dropship_target_position": target_position,
		"flight_heading_origin": heading_origin,
		"approach_origin_position": approach_origin_position,
		"approach_vector_origin_position": approach_origin_position,
		"approach_vector_target_position": lz_position if has_lz else target_position,
		"approach_vector_shape": "wide_arrow",
		"approach_angle": _sanitize_approach_angle_name(String(card.get("approach_angle", _get_approach_angle_name()))),
		"show_approach_vector": show_lz_marker,
		"has_lz_position": has_lz,
		"show_lz_marker": show_lz_marker,
		"lz_position": lz_position,
		"lz_label": lz_label,
		"dropship_texture": _get_mission_dropship_texture(card),
		"passenger_count": maxi(int(card.get("passenger_count", 0)), Array(card.get("embarked_unit_ids", [])).size()),
		"team_id": get_local_command_team_id(),
		"selected": is_selected,
	}

	if state in [DROP_SEQUENCE_LANDED,DROP_SEQUENCE_UNLOADING,DROP_SEQUENCE_COMPLETE]:
		var profile_contract = preload("res://scripts/mission/polisa_ground_body_profile.gd")
		var landing: Dictionary = _field_landing_by_craft.get(craft_id,{})
		var bound: Dictionary = profile_contract.read_bound(card,landing.get("ground_body_profile"))
		if bound.get("ok",false): result["ground_body_profile"] = bound.profile
	return result
```

## 22. _get_air_asset_position · hotpath (Basiszeilen 21135-21140)

alt:
```gdscript
func _get_air_asset_position() -> Vector2:
	if _drop_sequence_phase == DROP_SEQUENCE_INBOUND or _drop_sequence_phase == DROP_SEQUENCE_LANDED or _drop_sequence_phase == DROP_SEQUENCE_UNLOADING or _drop_sequence_phase == DROP_SEQUENCE_COMPLETE or _drop_sequence_phase == DROP_SEQUENCE_OUTBOUND:
		return _drop_sequence_position
	if _has_lz_position:
		return _lz_position
	return _get_drop_staging_position()
```
neu:
```gdscript
func _get_air_asset_position() -> Vector2:
	var dseq: MISSION_DROP_SEQUENCE_STATE = _drop_seq
	if dseq.phase == DROP_SEQUENCE_INBOUND or dseq.phase == DROP_SEQUENCE_LANDED or dseq.phase == DROP_SEQUENCE_UNLOADING or dseq.phase == DROP_SEQUENCE_COMPLETE or dseq.phase == DROP_SEQUENCE_OUTBOUND:
		return dseq.position
	if _has_lz_position:
		return _lz_position
	return _get_drop_staging_position()
```

## 23. _get_dropship_marker_texture · hotpath (Basiszeilen 39185-39190)

alt:
```gdscript
func _get_dropship_marker_texture() -> Texture2D:
	match _drop_sequence_phase:
		DROP_SEQUENCE_OUTBOUND:
			return _get_dropship_texture_for_angle(_get_drop_sequence_approach_angle_name())
		_:
			return _get_dropship_texture_for_angle(_get_opposite_approach_angle_name(_get_drop_sequence_approach_angle_name()))
```
neu:
```gdscript
func _get_dropship_marker_texture() -> Texture2D:
	var dseq: MISSION_DROP_SEQUENCE_STATE = _drop_seq
	match dseq.phase:
		DROP_SEQUENCE_OUTBOUND:
			return _get_dropship_texture_for_angle(_get_drop_sequence_approach_angle_name())
		_:
			return _get_dropship_texture_for_angle(_get_opposite_approach_angle_name(_get_drop_sequence_approach_angle_name()))
```

## 24. _build_hud_embarked_unit_state · hotpath (Basiszeilen 5448-5467)

alt:
```gdscript
func _build_hud_embarked_unit_state() -> Dictionary:
	var result: Dictionary = _embarked_unit_ids.duplicate(true)
	for card_variant in _mission_drop_cards:
		if typeof(card_variant) != TYPE_DICTIONARY:
			continue
		for unit_id_variant in Array(Dictionary(card_variant).get("embarked_unit_ids", [])):
			var unit_id: String = String(unit_id_variant).strip_edges()
			if not unit_id.is_empty():
				result[unit_id] = true
	if _is_drop_sequence_active():
		for unit_id_variant in _drop_sequence_embarked_unit_ids.keys():
			result[String(unit_id_variant)] = true
	for sequence_variant in _parallel_drop_sequences_by_craft.values():
		if typeof(sequence_variant) != TYPE_DICTIONARY:
			continue
		for unit_id_variant in Dictionary(Dictionary(sequence_variant).get("embarked_unit_ids", {})).keys():
			result[String(unit_id_variant)] = true
	for deployed_unit_id_variant in _deployed_unit_ids.keys():
		result.erase(String(deployed_unit_id_variant))
	return result
```
neu:
```gdscript
func _build_hud_embarked_unit_state() -> Dictionary:
	var dseq: MISSION_DROP_SEQUENCE_STATE = _drop_seq
	var result: Dictionary = _embarked_unit_ids.duplicate(true)
	for card_variant in _mission_drop_cards:
		if typeof(card_variant) != TYPE_DICTIONARY:
			continue
		for unit_id_variant in Array(Dictionary(card_variant).get("embarked_unit_ids", [])):
			var unit_id: String = String(unit_id_variant).strip_edges()
			if not unit_id.is_empty():
				result[unit_id] = true
	if _is_drop_sequence_active():
		for unit_id_variant in dseq.embarked_unit_ids.keys():
			result[String(unit_id_variant)] = true
	for sequence_variant in dseq.parallel_by_craft.values():
		if typeof(sequence_variant) != TYPE_DICTIONARY:
			continue
		for unit_id_variant in Dictionary(Dictionary(sequence_variant).get("embarked_unit_ids", {})).keys():
			result[String(unit_id_variant)] = true
	for deployed_unit_id_variant in _deployed_unit_ids.keys():
		result.erase(String(deployed_unit_id_variant))
	return result
```

## 25. _has_live_drop_sequence_for_craft · hotpath (Basiszeilen 38954-38963)

alt:
```gdscript
func _has_live_drop_sequence_for_craft(craft_id: String) -> bool:
	var normalized_craft_id: String = craft_id.strip_edges()
	if normalized_craft_id.is_empty():
		return false
	if _is_active_drop_sequence_for_craft(normalized_craft_id):
		return true
	if not _parallel_drop_sequences_by_craft.has(normalized_craft_id):
		return false
	var sequence_variant = _parallel_drop_sequences_by_craft.get(normalized_craft_id, {})
	return typeof(sequence_variant) == TYPE_DICTIONARY and _is_drop_sequence_dict_active(Dictionary(sequence_variant))
```
neu:
```gdscript
func _has_live_drop_sequence_for_craft(craft_id: String) -> bool:
	var dseq: MISSION_DROP_SEQUENCE_STATE = _drop_seq
	var normalized_craft_id: String = craft_id.strip_edges()
	if normalized_craft_id.is_empty():
		return false
	if _is_active_drop_sequence_for_craft(normalized_craft_id):
		return true
	if not dseq.parallel_by_craft.has(normalized_craft_id):
		return false
	var sequence_variant = dseq.parallel_by_craft.get(normalized_craft_id, {})
	return typeof(sequence_variant) == TYPE_DICTIONARY and _is_drop_sequence_dict_active(Dictionary(sequence_variant))
```

## 26. _publish_polisa_service_transfer · writer (Basiszeilen 14509-14526)

alt:
```gdscript
func _publish_polisa_service_transfer(source_craft_id: String, target_craft_id: String, unit_id: String, pilot_id: String) -> void:
	var visits: Dictionary = Dictionary(get_parent().get_meta("singleplayer_visit_identities", {})).duplicate(true)
	var source: Dictionary = visits[source_craft_id]
	var source_ids: Array = Array(source.get("unit_ids", [])).duplicate()
	source_ids.erase(unit_id)
	source["unit_ids"] = source_ids
	visits[source_craft_id] = source
	visits[target_craft_id] = {"craft_id":target_craft_id,"location_id":"polisa","scenario_id":"polisa_visit","job_id":"","origin_kind":"station_service","unit_ids":[pilot_id,unit_id],"fireteam_ids":[]}
	get_parent().set_meta("singleplayer_visit_identities", visits)
	var actor := _get_campaign_sortie_unit(unit_id)
	var pilot := _get_campaign_sortie_unit(pilot_id)
	if _is_active_drop_sequence_for_craft(source_craft_id): _drop_sequence_units.erase(actor)
	elif _parallel_drop_sequences_by_craft.has(source_craft_id):
		var old: Array = Array(_parallel_drop_sequences_by_craft[source_craft_id].get("units", [])).duplicate()
		old.erase(actor)
		_parallel_drop_sequences_by_craft[source_craft_id]["units"] = old
	_parallel_drop_sequences_by_craft[target_craft_id]["units"] = [pilot,actor]
	_update_mission_dropship_card_fields(target_craft_id, {"pilot_unit_id":pilot_id,"service_shuttle":true})
```
neu:
```gdscript
func _publish_polisa_service_transfer(source_craft_id: String, target_craft_id: String, unit_id: String, pilot_id: String) -> void:
	var visits: Dictionary = Dictionary(get_parent().get_meta("singleplayer_visit_identities", {})).duplicate(true)
	var source: Dictionary = visits[source_craft_id]
	var source_ids: Array = Array(source.get("unit_ids", [])).duplicate()
	source_ids.erase(unit_id)
	source["unit_ids"] = source_ids
	visits[source_craft_id] = source
	visits[target_craft_id] = {"craft_id":target_craft_id,"location_id":"polisa","scenario_id":"polisa_visit","job_id":"","origin_kind":"station_service","unit_ids":[pilot_id,unit_id],"fireteam_ids":[]}
	get_parent().set_meta("singleplayer_visit_identities", visits)
	var actor := _get_campaign_sortie_unit(unit_id)
	var pilot := _get_campaign_sortie_unit(pilot_id)
	if _is_active_drop_sequence_for_craft(source_craft_id): _drop_seq.remove_unit(actor)
	elif _drop_seq.parallel_by_craft.has(source_craft_id):
		var old: Array = Array(_drop_seq.parallel_by_craft[source_craft_id].get("units", [])).duplicate()
		old.erase(actor)
		_drop_seq.set_parallel_field(source_craft_id, "units", old)
	_drop_seq.set_parallel_field(target_craft_id, "units", [pilot,actor])
	_update_mission_dropship_card_fields(target_craft_id, {"pilot_unit_id":pilot_id,"service_shuttle":true})
```

## 27. cancel_polisa_service_transfer · writer (Basiszeilen 14550-14599)

alt:
```gdscript
func cancel_polisa_service_transfer(source_id: String, target_id: String, person_id: String, pilot_id: String) -> Dictionary:
	var prior: Dictionary = _station_ledger().get_receipt("cancel", target_id)
	if not prior.is_empty():
		return prior.duplicate(true) if prior.get("source_id") == source_id and prior.get("person_id") == person_id and prior.get("pilot_id") == pilot_id else {"ok":false,"reason":"service_cancel_conflict"}
	var simulation: Node = get_node_or_null("../SimulationRoot")
	var setup: Node = get_node_or_null("../MissionSetup")
	if simulation == null or setup == null or not simulation.has_method("get_hex_unit_state") or not simulation.has_method("_discard_pending_move_commands_for_unit") or not setup.has_method("retire_polisa_service_actors"): return {"ok":false,"reason":"service_cleanup_unavailable"}
	var visits: Dictionary = Dictionary(get_parent().get_meta("singleplayer_visit_identities", {})).duplicate(true)
	var source: Dictionary = visits.get(source_id, {})
	var target: Dictionary = visits.get(target_id, {})
	if String(get_parent().get_meta("location_id", "")) != "polisa" or not _is_parked_campaign_dropship(source_id) or not _is_parked_campaign_dropship(target_id) or String(target.get("origin_kind", "")) != "station_service" or not Array(target.get("unit_ids", [])).has(person_id) or not Array(target.get("unit_ids", [])).has(pilot_id) or Array(source.get("unit_ids", [])).has(person_id): return {"ok":false,"reason":"service_rollback_unavailable"}
	var person: Node = _get_campaign_sortie_unit(person_id)
	if not is_instance_valid(person) or bool(person.get_meta("dropship_embarked", false)) or Dictionary(simulation.call("get_hex_unit_state", person_id)).is_empty(): return {"ok":false,"reason":"service_person_not_on_ground"}
	var pending: Dictionary = _station_ledger().get_pending("cancel", target_id)
	if pending.is_empty():
		var pilot: Node = _get_campaign_sortie_unit(pilot_id)
		if not is_instance_valid(pilot) or bool(pilot.get_meta("dropship_embarked", false)) or Dictionary(simulation.call("get_hex_unit_state", pilot_id)).is_empty(): return {"ok":false,"reason":"service_pilot_not_on_ground"}
		var effects: Variant = simulation.get("effects_queue")
		if typeof(effects) == TYPE_ARRAY:
			for effect: Dictionary in effects:
				if String(effect.get("unit_id", "")) in [person_id,pilot_id] and String(effect.get("effect_type", "")) in ["dropship_embark_unit", "dropship_deploy_unit"]: return {"ok":false,"reason":"service_boarding_pending"}
		pending = {"source_id":source_id,"person_id":person_id,"pilot_id":pilot_id,"actor_id":person.get_instance_id()}
		_station_ledger().set_pending("cancel", target_id, pending)
	elif pending.source_id != source_id or pending.person_id != person_id or pending.pilot_id != pilot_id or int(pending.actor_id) != person.get_instance_id(): return {"ok":false,"reason":"service_cancel_conflict"}
	var removed: Dictionary = setup.call("retire_polisa_service_actors", PackedStringArray([pilot_id]))
	if not removed.get("ok", false): return removed
	if is_instance_valid(_get_campaign_sortie_unit(pilot_id)) or not Dictionary(simulation.call("get_hex_unit_state", pilot_id)).is_empty(): return {"ok":false,"reason":"service_pilot_cleanup_pending"}
	if not is_instance_valid(person) or person.get_instance_id() != int(pending.actor_id) or bool(person.get_meta("dropship_embarked", false)) or Dictionary(simulation.call("get_hex_unit_state", person_id)).is_empty() or not _is_parked_campaign_dropship(source_id) or not _is_parked_campaign_dropship(target_id): return {"ok":false,"reason":"service_cancel_context_changed"}
	visits = Dictionary(get_parent().get_meta("singleplayer_visit_identities", {})).duplicate(true)
	source = visits.get(source_id, {}); target = visits.get(target_id, {})
	if String(target.get("origin_kind", "")) != "station_service" or not Array(target.get("unit_ids", [])).has(person_id) or Array(source.get("unit_ids", [])).has(person_id): return {"ok":false,"reason":"service_cancel_context_changed"}
	simulation.call("_discard_pending_move_commands_for_unit", person_id)
	var ids: Array = Array(source.get("unit_ids", [])).duplicate(); ids.append(person_id)
	source["unit_ids"] = ids; visits[source_id] = source; visits.erase(target_id)
	get_parent().set_meta("singleplayer_visit_identities", visits)
	if _is_active_drop_sequence_for_craft(source_id):
		if not _drop_sequence_units.has(person): _drop_sequence_units.append(person)
	elif _parallel_drop_sequences_by_craft.has(source_id):
		var units: Array = Array(_parallel_drop_sequences_by_craft[source_id].get("units", [])).duplicate()
		if not units.has(person): units.append(person)
		_parallel_drop_sequences_by_craft[source_id]["units"] = units
	_parallel_drop_sequences_by_craft.erase(target_id); _transport_state.forget_landing(target_id)
	if _drop_sequence_craft_id == target_id: _clear_drop_sequence_context()
	_mission_drop_cards = _mission_drop_cards.filter(func(card): return String(Dictionary(card).get("craft_id", "")) != target_id)
	_transport_state.register_ground(person_id); _transport_state.forget_deployed(pilot_id)
	var result := {"ok":true,"source_id":source_id,"person_id":person_id,"pilot_id":pilot_id}
	_station_ledger().put_receipt("cancel", target_id, result.duplicate(true))
	_station_ledger().clear_pending("cancel", target_id)
	finalize_station_craft_update()
	return result
```
neu:
```gdscript
func cancel_polisa_service_transfer(source_id: String, target_id: String, person_id: String, pilot_id: String) -> Dictionary:
	var prior: Dictionary = _station_ledger().get_receipt("cancel", target_id)
	if not prior.is_empty():
		return prior.duplicate(true) if prior.get("source_id") == source_id and prior.get("person_id") == person_id and prior.get("pilot_id") == pilot_id else {"ok":false,"reason":"service_cancel_conflict"}
	var simulation: Node = get_node_or_null("../SimulationRoot")
	var setup: Node = get_node_or_null("../MissionSetup")
	if simulation == null or setup == null or not simulation.has_method("get_hex_unit_state") or not simulation.has_method("_discard_pending_move_commands_for_unit") or not setup.has_method("retire_polisa_service_actors"): return {"ok":false,"reason":"service_cleanup_unavailable"}
	var visits: Dictionary = Dictionary(get_parent().get_meta("singleplayer_visit_identities", {})).duplicate(true)
	var source: Dictionary = visits.get(source_id, {})
	var target: Dictionary = visits.get(target_id, {})
	if String(get_parent().get_meta("location_id", "")) != "polisa" or not _is_parked_campaign_dropship(source_id) or not _is_parked_campaign_dropship(target_id) or String(target.get("origin_kind", "")) != "station_service" or not Array(target.get("unit_ids", [])).has(person_id) or not Array(target.get("unit_ids", [])).has(pilot_id) or Array(source.get("unit_ids", [])).has(person_id): return {"ok":false,"reason":"service_rollback_unavailable"}
	var person: Node = _get_campaign_sortie_unit(person_id)
	if not is_instance_valid(person) or bool(person.get_meta("dropship_embarked", false)) or Dictionary(simulation.call("get_hex_unit_state", person_id)).is_empty(): return {"ok":false,"reason":"service_person_not_on_ground"}
	var pending: Dictionary = _station_ledger().get_pending("cancel", target_id)
	if pending.is_empty():
		var pilot: Node = _get_campaign_sortie_unit(pilot_id)
		if not is_instance_valid(pilot) or bool(pilot.get_meta("dropship_embarked", false)) or Dictionary(simulation.call("get_hex_unit_state", pilot_id)).is_empty(): return {"ok":false,"reason":"service_pilot_not_on_ground"}
		var effects: Variant = simulation.get("effects_queue")
		if typeof(effects) == TYPE_ARRAY:
			for effect: Dictionary in effects:
				if String(effect.get("unit_id", "")) in [person_id,pilot_id] and String(effect.get("effect_type", "")) in ["dropship_embark_unit", "dropship_deploy_unit"]: return {"ok":false,"reason":"service_boarding_pending"}
		pending = {"source_id":source_id,"person_id":person_id,"pilot_id":pilot_id,"actor_id":person.get_instance_id()}
		_station_ledger().set_pending("cancel", target_id, pending)
	elif pending.source_id != source_id or pending.person_id != person_id or pending.pilot_id != pilot_id or int(pending.actor_id) != person.get_instance_id(): return {"ok":false,"reason":"service_cancel_conflict"}
	var removed: Dictionary = setup.call("retire_polisa_service_actors", PackedStringArray([pilot_id]))
	if not removed.get("ok", false): return removed
	if is_instance_valid(_get_campaign_sortie_unit(pilot_id)) or not Dictionary(simulation.call("get_hex_unit_state", pilot_id)).is_empty(): return {"ok":false,"reason":"service_pilot_cleanup_pending"}
	if not is_instance_valid(person) or person.get_instance_id() != int(pending.actor_id) or bool(person.get_meta("dropship_embarked", false)) or Dictionary(simulation.call("get_hex_unit_state", person_id)).is_empty() or not _is_parked_campaign_dropship(source_id) or not _is_parked_campaign_dropship(target_id): return {"ok":false,"reason":"service_cancel_context_changed"}
	visits = Dictionary(get_parent().get_meta("singleplayer_visit_identities", {})).duplicate(true)
	source = visits.get(source_id, {}); target = visits.get(target_id, {})
	if String(target.get("origin_kind", "")) != "station_service" or not Array(target.get("unit_ids", [])).has(person_id) or Array(source.get("unit_ids", [])).has(person_id): return {"ok":false,"reason":"service_cancel_context_changed"}
	simulation.call("_discard_pending_move_commands_for_unit", person_id)
	var ids: Array = Array(source.get("unit_ids", [])).duplicate(); ids.append(person_id)
	source["unit_ids"] = ids; visits[source_id] = source; visits.erase(target_id)
	get_parent().set_meta("singleplayer_visit_identities", visits)
	if _is_active_drop_sequence_for_craft(source_id):
		_drop_seq.add_unit(person)
	elif _drop_seq.parallel_by_craft.has(source_id):
		var units: Array = Array(_drop_seq.parallel_by_craft[source_id].get("units", [])).duplicate()
		if not units.has(person): units.append(person)
		_drop_seq.set_parallel_field(source_id, "units", units)
	_drop_seq.forget_parallel(target_id); _transport_state.forget_landing(target_id)
	if _drop_seq.craft_id == target_id: _clear_drop_sequence_context()
	_mission_drop_cards = _mission_drop_cards.filter(func(card): return String(Dictionary(card).get("craft_id", "")) != target_id)
	_transport_state.register_ground(person_id); _transport_state.forget_deployed(pilot_id)
	var result := {"ok":true,"source_id":source_id,"person_id":person_id,"pilot_id":pilot_id}
	_station_ledger().put_receipt("cancel", target_id, result.duplicate(true))
	_station_ledger().clear_pending("cancel", target_id)
	finalize_station_craft_update()
	return result
```

## 28. request_campaign_crew_boarding · writer (Basiszeilen 14703-14803)

alt:
```gdscript
func request_campaign_crew_boarding(craft_id: String, boarding_fireteam_id: String = "", boarding_pilot_id: String = "") -> Dictionary:
	if _is_air_craft_crashed(craft_id):return {"ok":false,"reason":"craft_lost","message":"Schiff verloren: Einsteigen ist nicht mehr möglich"}
	var visit:Dictionary=Dictionary(get_parent().get_meta("singleplayer_visit_identities",{})).get(craft_id,{})
	var live_polisa_visit:bool=String(get_parent().get_meta("location_id",""))=="polisa" and String(visit.get("craft_id",""))==craft_id and not craft_id.is_empty()
	if not get_parent().has_meta("campaign_ground_pilot_id") and not _requires_exact_station_crew(craft_id) and not live_polisa_visit:return {"ok":true}
	var crew_scope:Dictionary=_validate_campaign_craft_crew_scope(craft_id)
	if not crew_scope.ok:return crew_scope
	var hex_required:bool=_requires_hex_deployment_owner()
	if hex_required and not _has_live_hex_deployment_owner():return {"ok":false,"reason":"hex_ground_unavailable"}
	var simulation:Node=get_node_or_null("../SimulationRoot")
	var pilot_id: String = String(_find_mission_dropship_card_entry(craft_id).get("pilot_unit_id", ""))
	if not boarding_pilot_id.is_empty() and (boarding_pilot_id != pilot_id or not boarding_fireteam_id.is_empty()): return {"ok":false, "reason":"invalid_pilot_boarding"}
	var flight_guard: Dictionary = get_campaign_pilot_flight_guard(craft_id)
	if String(flight_guard.get("reason", "")) == "pilot_unavailable": return flight_guard
	var relevant_crew:Array=_campaign_craft_crew(craft_id)
	if not boarding_pilot_id.is_empty():
		relevant_crew=relevant_crew.filter(func(unit:Node):return String(unit.call("get_unit_id"))==boarding_pilot_id)
		if relevant_crew.is_empty(): return {"ok":false, "reason":"pilot_unavailable"}
	if not boarding_fireteam_id.is_empty():
		relevant_crew=relevant_crew.filter(func(unit:Node):return String(unit.call("get_fireteam_id"))==boarding_fireteam_id)
		if relevant_crew.is_empty():return {"ok":false,"reason":"unknown_team","message":"Trupp gehÃƒÂ¶rt nicht zu diesem Schiff"}
	var has_ground_crew := false
	for unit in relevant_crew:
		var id:String=String(unit.call("get_unit_id"))
		has_ground_crew = has_ground_crew or _deployed_unit_ids.has(id) or (hex_required and not simulation.get_hex_unit_state(id).is_empty())
	if not has_ground_crew and (not boarding_fireteam_id.is_empty() or not boarding_pilot_id.is_empty()):
		if relevant_crew.all(func(unit:Node):return _embarked_unit_ids.has(String(unit.call("get_unit_id")))):
			return {"ok":true,"message":"Trupp an Bord"}
		return {"ok":false,"reason":"crew_unavailable","message":"Trupp ist nicht am Schiff verfÃƒÂ¼gbar"}
	if bool(flight_guard.get("ok", false)) and not has_ground_crew: return flight_guard
	if not _is_parked_campaign_dropship(craft_id):
		return {"ok": false, "reason": "craft_not_landed", "message": "Schiff muss zum Einsteigen gelandet sein"}
	var ship_position: Vector2 = _drop_sequence_position if _is_active_drop_sequence_for_craft(craft_id) else _coerce_vector2_value(Dictionary(_parallel_drop_sequences_by_craft.get(craft_id, {})).get("position", Vector2.INF), Vector2.INF)
	var crew: Array = []
	var rules_on: bool = _campaign_casualty_rules_active()
	var casualties := PackedStringArray()
	var ground_casualty := false
	var fit_seen := false
	for unit in relevant_crew:
		if unit == null or not unit.has_method("get_unit_id"): continue
		var id: String = String(unit.call("get_unit_id"))
		if rules_on and unit.has_method("get_vital_state") and String(unit.call("get_vital_state")) != "fit":
			casualties.append(id)
			ground_casualty = ground_casualty or _deployed_unit_ids.has(id) or (hex_required and not simulation.get_hex_unit_state(id).is_empty())
			continue
		fit_seen = true
		if not _deployed_unit_ids.has(id) and not (hex_required and not simulation.get_hex_unit_state(id).is_empty()):continue
		if not unit is Node2D or int(unit.call("get_health")) <= 0:
			return {"ok": false, "reason": "crew_unavailable", "message": "Das Bodenteam kann noch nicht einsteigen"}
		var unit_position:Vector2=(unit as Node2D).global_position
		if hex_required:
			var ground:Dictionary=simulation.get_hex_unit_state(id)
			if ground.is_empty():return {"ok":false,"reason":"crew_ground_unavailable"}
			unit_position=simulation.get_hex_ground_terrain_registry().grid_to_world(ground.grid)
		if not _campaign_unit_near_boarding_ship(craft_id, unit_position, ship_position):
			var level_text:String=_campaign_level_mismatch_text(get_campaign_ground_ship_access(craft_id),[unit]) if hex_required else ""
			return {"ok": false, "reason": "pilot_not_at_ship" if id == pilot_id else "crew_not_at_ship", "message": level_text if not level_text.is_empty() else "Alle Bodenpersonen muessen zuerst zum Schiff zuruecklaufen"}
		crew.append(unit)
	if crew.is_empty():
		if ground_casualty and not fit_seen: return {"ok": false, "reason": "crew_unavailable", "message": "Kein Bodenteam einsatzfähig", "casualty_unit_ids": casualties}
		if rules_on: flight_guard["casualty_unit_ids"] = casualties
		return flight_guard
	var boarding_scope:String=_campaign_boarding_scope_signature(craft_id)
	# Validate the whole group before any mutation. SimulationRoot commits presence.
	var embarked:Dictionary={}
	if hex_required:
		var ids:=PackedStringArray()
		for unit in crew:ids.append(String(unit.call("get_unit_id")))
		embarked=simulation.embark_hex_ground_actor_group(ids,false)
		if not embarked.ok:return embarked
	for unit in crew:
		var id: String = String(unit.call("get_unit_id"))
		if not hex_required:_enqueue_dropship_embark_effect(unit,id,ship_position)
		_transport_state.mark_embarked(id)
		report_member_funk_event(unit, "eingestiegen")
		if _is_active_drop_sequence_for_craft(craft_id):
			_drop_sequence_embarked_unit_ids[id] = true
		elif _parallel_drop_sequences_by_craft.has(craft_id):
			_parallel_drop_sequences_by_craft[craft_id]["embarked_unit_ids"][id] = true
	if _parallel_drop_sequences_by_craft.has(craft_id): _update_mission_dropship_card_fields(craft_id, _build_drop_sequence_card_fields(_parallel_drop_sequences_by_craft[craft_id]))
	if craft_id == _mission_drop_craft_id: _mission_drop_passenger_count = _campaign_craft_crew_ids(craft_id).size()
	_store_active_drop_sequence_card()
	_store_selected_mission_dropship_plan()
	if hex_required:
		var owner_ref:WeakRef=weakref(self)
		var root_ref:WeakRef=weakref(simulation)
		simulation.call("_publish_hex_embarked_actors",embarked)
		var owner=owner_ref.get_ref()
		var bound_root=root_ref.get_ref()
		if not is_instance_valid(owner) or owner.is_queued_for_deletion() or not is_instance_valid(bound_root) or owner.get_node_or_null("../SimulationRoot")!=bound_root or not bound_root.call("_hex_embark_receipt_current",embarked) or owner._campaign_boarding_scope_signature(craft_id)!=boarding_scope:return {"ok":false,"reason":"boarding_context_changed"}
		owner._emit_planning_state_changed()
		bound_root=root_ref.get_ref()
		owner=owner_ref.get_ref()
		if not is_instance_valid(owner) or owner.is_queued_for_deletion() or not is_instance_valid(bound_root) or owner.get_node_or_null("../SimulationRoot")!=bound_root or not bound_root.call("_hex_embark_receipt_current",embarked) or owner._campaign_boarding_scope_signature(craft_id)!=boarding_scope:return {"ok":false,"reason":"boarding_context_changed"}
		var done_hex:Dictionary={"ok":true,"message":"Trupp an Bord"}
		if rules_on:done_hex["casualty_unit_ids"]=casualties
		return done_hex
	_emit_planning_state_changed()
	var pending:Dictionary={"ok": false, "reason": "pilot_boarding_pending", "message": "Team steigt ein; Pilot uebernimmt seinen Posten"}
	if rules_on:pending["casualty_unit_ids"]=casualties
	return pending
```
neu:
```gdscript
func request_campaign_crew_boarding(craft_id: String, boarding_fireteam_id: String = "", boarding_pilot_id: String = "") -> Dictionary:
	if _is_air_craft_crashed(craft_id):return {"ok":false,"reason":"craft_lost","message":"Schiff verloren: Einsteigen ist nicht mehr möglich"}
	var visit:Dictionary=Dictionary(get_parent().get_meta("singleplayer_visit_identities",{})).get(craft_id,{})
	var live_polisa_visit:bool=String(get_parent().get_meta("location_id",""))=="polisa" and String(visit.get("craft_id",""))==craft_id and not craft_id.is_empty()
	if not get_parent().has_meta("campaign_ground_pilot_id") and not _requires_exact_station_crew(craft_id) and not live_polisa_visit:return {"ok":true}
	var crew_scope:Dictionary=_validate_campaign_craft_crew_scope(craft_id)
	if not crew_scope.ok:return crew_scope
	var hex_required:bool=_requires_hex_deployment_owner()
	if hex_required and not _has_live_hex_deployment_owner():return {"ok":false,"reason":"hex_ground_unavailable"}
	var simulation:Node=get_node_or_null("../SimulationRoot")
	var pilot_id: String = String(_find_mission_dropship_card_entry(craft_id).get("pilot_unit_id", ""))
	if not boarding_pilot_id.is_empty() and (boarding_pilot_id != pilot_id or not boarding_fireteam_id.is_empty()): return {"ok":false, "reason":"invalid_pilot_boarding"}
	var flight_guard: Dictionary = get_campaign_pilot_flight_guard(craft_id)
	if String(flight_guard.get("reason", "")) == "pilot_unavailable": return flight_guard
	var relevant_crew:Array=_campaign_craft_crew(craft_id)
	if not boarding_pilot_id.is_empty():
		relevant_crew=relevant_crew.filter(func(unit:Node):return String(unit.call("get_unit_id"))==boarding_pilot_id)
		if relevant_crew.is_empty(): return {"ok":false, "reason":"pilot_unavailable"}
	if not boarding_fireteam_id.is_empty():
		relevant_crew=relevant_crew.filter(func(unit:Node):return String(unit.call("get_fireteam_id"))==boarding_fireteam_id)
		if relevant_crew.is_empty():return {"ok":false,"reason":"unknown_team","message":"Trupp gehÃƒÂ¶rt nicht zu diesem Schiff"}
	var has_ground_crew := false
	for unit in relevant_crew:
		var id:String=String(unit.call("get_unit_id"))
		has_ground_crew = has_ground_crew or _deployed_unit_ids.has(id) or (hex_required and not simulation.get_hex_unit_state(id).is_empty())
	if not has_ground_crew and (not boarding_fireteam_id.is_empty() or not boarding_pilot_id.is_empty()):
		if relevant_crew.all(func(unit:Node):return _embarked_unit_ids.has(String(unit.call("get_unit_id")))):
			return {"ok":true,"message":"Trupp an Bord"}
		return {"ok":false,"reason":"crew_unavailable","message":"Trupp ist nicht am Schiff verfÃƒÂ¼gbar"}
	if bool(flight_guard.get("ok", false)) and not has_ground_crew: return flight_guard
	if not _is_parked_campaign_dropship(craft_id):
		return {"ok": false, "reason": "craft_not_landed", "message": "Schiff muss zum Einsteigen gelandet sein"}
	var ship_position: Vector2 = _drop_seq.position if _is_active_drop_sequence_for_craft(craft_id) else _coerce_vector2_value(Dictionary(_drop_seq.parallel_by_craft.get(craft_id, {})).get("position", Vector2.INF), Vector2.INF)
	var crew: Array = []
	var rules_on: bool = _campaign_casualty_rules_active()
	var casualties := PackedStringArray()
	var ground_casualty := false
	var fit_seen := false
	for unit in relevant_crew:
		if unit == null or not unit.has_method("get_unit_id"): continue
		var id: String = String(unit.call("get_unit_id"))
		if rules_on and unit.has_method("get_vital_state") and String(unit.call("get_vital_state")) != "fit":
			casualties.append(id)
			ground_casualty = ground_casualty or _deployed_unit_ids.has(id) or (hex_required and not simulation.get_hex_unit_state(id).is_empty())
			continue
		fit_seen = true
		if not _deployed_unit_ids.has(id) and not (hex_required and not simulation.get_hex_unit_state(id).is_empty()):continue
		if not unit is Node2D or int(unit.call("get_health")) <= 0:
			return {"ok": false, "reason": "crew_unavailable", "message": "Das Bodenteam kann noch nicht einsteigen"}
		var unit_position:Vector2=(unit as Node2D).global_position
		if hex_required:
			var ground:Dictionary=simulation.get_hex_unit_state(id)
			if ground.is_empty():return {"ok":false,"reason":"crew_ground_unavailable"}
			unit_position=simulation.get_hex_ground_terrain_registry().grid_to_world(ground.grid)
		if not _campaign_unit_near_boarding_ship(craft_id, unit_position, ship_position):
			var level_text:String=_campaign_level_mismatch_text(get_campaign_ground_ship_access(craft_id),[unit]) if hex_required else ""
			return {"ok": false, "reason": "pilot_not_at_ship" if id == pilot_id else "crew_not_at_ship", "message": level_text if not level_text.is_empty() else "Alle Bodenpersonen muessen zuerst zum Schiff zuruecklaufen"}
		crew.append(unit)
	if crew.is_empty():
		if ground_casualty and not fit_seen: return {"ok": false, "reason": "crew_unavailable", "message": "Kein Bodenteam einsatzfähig", "casualty_unit_ids": casualties}
		if rules_on: flight_guard["casualty_unit_ids"] = casualties
		return flight_guard
	var boarding_scope:String=_campaign_boarding_scope_signature(craft_id)
	# Validate the whole group before any mutation. SimulationRoot commits presence.
	var embarked:Dictionary={}
	if hex_required:
		var ids:=PackedStringArray()
		for unit in crew:ids.append(String(unit.call("get_unit_id")))
		embarked=simulation.embark_hex_ground_actor_group(ids,false)
		if not embarked.ok:return embarked
	for unit in crew:
		var id: String = String(unit.call("get_unit_id"))
		if not hex_required:_enqueue_dropship_embark_effect(unit,id,ship_position)
		_transport_state.mark_embarked(id)
		report_member_funk_event(unit, "eingestiegen")
		if _is_active_drop_sequence_for_craft(craft_id):
			_drop_seq.add_embarked(id)
		elif _drop_seq.parallel_by_craft.has(craft_id):
			_drop_seq.add_parallel_embarked(craft_id, id)
	if _drop_seq.parallel_by_craft.has(craft_id): _update_mission_dropship_card_fields(craft_id, _build_drop_sequence_card_fields(_drop_seq.parallel_by_craft[craft_id]))
	if craft_id == _mission_drop_craft_id: _mission_drop_passenger_count = _campaign_craft_crew_ids(craft_id).size()
	_store_active_drop_sequence_card()
	_store_selected_mission_dropship_plan()
	if hex_required:
		var owner_ref:WeakRef=weakref(self)
		var root_ref:WeakRef=weakref(simulation)
		simulation.call("_publish_hex_embarked_actors",embarked)
		var owner=owner_ref.get_ref()
		var bound_root=root_ref.get_ref()
		if not is_instance_valid(owner) or owner.is_queued_for_deletion() or not is_instance_valid(bound_root) or owner.get_node_or_null("../SimulationRoot")!=bound_root or not bound_root.call("_hex_embark_receipt_current",embarked) or owner._campaign_boarding_scope_signature(craft_id)!=boarding_scope:return {"ok":false,"reason":"boarding_context_changed"}
		owner._emit_planning_state_changed()
		bound_root=root_ref.get_ref()
		owner=owner_ref.get_ref()
		if not is_instance_valid(owner) or owner.is_queued_for_deletion() or not is_instance_valid(bound_root) or owner.get_node_or_null("../SimulationRoot")!=bound_root or not bound_root.call("_hex_embark_receipt_current",embarked) or owner._campaign_boarding_scope_signature(craft_id)!=boarding_scope:return {"ok":false,"reason":"boarding_context_changed"}
		var done_hex:Dictionary={"ok":true,"message":"Trupp an Bord"}
		if rules_on:done_hex["casualty_unit_ids"]=casualties
		return done_hex
	_emit_planning_state_changed()
	var pending:Dictionary={"ok": false, "reason": "pilot_boarding_pending", "message": "Team steigt ein; Pilot uebernimmt seinen Posten"}
	if rules_on:pending["casualty_unit_ids"]=casualties
	return pending
```

## 29. request_campaign_crew_deployment · writer (Basiszeilen 14851-14878)

alt:
```gdscript
func request_campaign_crew_deployment(craft_id: String) -> Dictionary:
	if not _can_deploy_parked_campaign_crew(craft_id):
		return {"ok":false,"reason":"deployment_unavailable","message":"Absetzen braucht ein gelandetes Schiff mit Kräften an Bord"}
	var crew:Array=[]
	var embarked:Dictionary={}
	for unit in _campaign_craft_crew(craft_id):
		if unit == null or not _embarked_unit_ids.has(String(unit.call("get_unit_id"))) or int(unit.call("get_health")) <= 0: continue
		if _is_pilot_kept_aboard(craft_id, String(unit.call("get_unit_id"))): continue
		crew.append(unit); embarked[String(unit.call("get_unit_id"))]=true
	if crew.is_empty(): return {"ok":false,"reason":"only_pilot_aboard","message":"Kein Trupp zum Absetzen, nur der Pilot ist an Bord"}
	var card:=_find_mission_dropship_card_entry(craft_id)
	var sequence:Dictionary={"units":crew,"unit_index":0,"embarked_unit_ids":embarked,"lz_position":_campaign_landed_craft_position(craft_id),"approach_angle":String(card.get("approach_angle","NW"))}
	if _requires_hex_deployment_owner():
		if not _has_live_hex_deployment_owner():return {"ok":false,"reason":"hex_ground_unavailable","message":"Ausstieg ist noch nicht bereit"}
		return _begin_hex_campaign_crew_deployment(craft_id,sequence)
	# Use the existing SimulationRoot deploy effects and presence bookkeeping.
	for i in crew.size(): _deploy_next_embarked_unit_for_sequence(sequence)
	if _is_active_drop_sequence_for_craft(craft_id):
		for unit in crew: _drop_sequence_embarked_unit_ids.erase(String(unit.call("get_unit_id")))
		_store_active_drop_sequence_card()
	elif _parallel_drop_sequences_by_craft.has(craft_id):
		var remaining:Dictionary=Dictionary(_parallel_drop_sequences_by_craft[craft_id].get("embarked_unit_ids",{}))
		for unit in crew: remaining.erase(String(unit.call("get_unit_id")))
		_parallel_drop_sequences_by_craft[craft_id]["embarked_unit_ids"]=remaining
	_mission_drop_passenger_count=_embarked_unit_ids.size()
	_store_selected_mission_dropship_plan()
	_emit_planning_state_changed()
	return {"ok":true,"message":"Trupp abgesetzt"}
```
neu:
```gdscript
func request_campaign_crew_deployment(craft_id: String) -> Dictionary:
	if not _can_deploy_parked_campaign_crew(craft_id):
		return {"ok":false,"reason":"deployment_unavailable","message":"Absetzen braucht ein gelandetes Schiff mit Kräften an Bord"}
	var crew:Array=[]
	var embarked:Dictionary={}
	for unit in _campaign_craft_crew(craft_id):
		if unit == null or not _embarked_unit_ids.has(String(unit.call("get_unit_id"))) or int(unit.call("get_health")) <= 0: continue
		if _is_pilot_kept_aboard(craft_id, String(unit.call("get_unit_id"))): continue
		crew.append(unit); embarked[String(unit.call("get_unit_id"))]=true
	if crew.is_empty(): return {"ok":false,"reason":"only_pilot_aboard","message":"Kein Trupp zum Absetzen, nur der Pilot ist an Bord"}
	var card:=_find_mission_dropship_card_entry(craft_id)
	var sequence:Dictionary={"units":crew,"unit_index":0,"embarked_unit_ids":embarked,"lz_position":_campaign_landed_craft_position(craft_id),"approach_angle":String(card.get("approach_angle","NW"))}
	if _requires_hex_deployment_owner():
		if not _has_live_hex_deployment_owner():return {"ok":false,"reason":"hex_ground_unavailable","message":"Ausstieg ist noch nicht bereit"}
		return _begin_hex_campaign_crew_deployment(craft_id,sequence)
	# Use the existing SimulationRoot deploy effects and presence bookkeeping.
	for i in crew.size(): _deploy_next_embarked_unit_for_sequence(sequence)
	if _is_active_drop_sequence_for_craft(craft_id):
		for unit in crew: _drop_seq.remove_embarked(String(unit.call("get_unit_id")))
		_store_active_drop_sequence_card()
	elif _drop_seq.parallel_by_craft.has(craft_id):
		var remaining:Dictionary=Dictionary(_drop_seq.parallel_by_craft[craft_id].get("embarked_unit_ids",{}))
		for unit in crew: remaining.erase(String(unit.call("get_unit_id")))
		_drop_seq.set_parallel_field(craft_id, "embarked_unit_ids", remaining)
	_mission_drop_passenger_count=_embarked_unit_ids.size()
	_store_selected_mission_dropship_plan()
	_emit_planning_state_changed()
	return {"ok":true,"message":"Trupp abgesetzt"}
```

## 30. _apply_selected_mission_dropship_return · writer (Basiszeilen 15528-15584)

alt:
```gdscript
func _apply_selected_mission_dropship_return(craft_id: String) -> bool:
	var normalized_craft_id: String = craft_id.strip_edges()
	var boarding: Dictionary = request_campaign_crew_boarding(normalized_craft_id)
	if not bool(boarding.get("ok", false)):
		_last_command_text = String(boarding.get("message", "Pilot fehlt"))
		_set_mission_dropship_card_feedback(normalized_craft_id, _last_command_text)
		return false
	var selected_card: Dictionary = _find_mission_dropship_card_entry(normalized_craft_id)
	if selected_card.is_empty() or not _can_request_mission_dropship_return(selected_card):
		return false
	# Alle an Bord und nur noch der Rueckkehr-Schritt offen: der Auftrag ist erfuellt. Der Driver loest als Sieg auf, der Flow bucht und fliegt ab.
	var fuel_block: Dictionary = _campaign_departure_fuel_block_for(normalized_craft_id)
	if _campaign_complete_return_step_on_departure(normalized_craft_id):
		_last_command_text = _campaign_return_step_done_text(normalized_craft_id, fuel_block)
		_set_mission_dropship_card_feedback(normalized_craft_id, _last_command_text)
		return true
	if not _return_step_refusal.is_empty():
		# K2: der Treiber hat das Setzen abgelehnt: nur die Meldung mit dem Grund, kein stiller Rueckzug.
		_last_command_text = _return_step_refusal
		_set_mission_dropship_card_feedback(normalized_craft_id, _last_command_text)
		return false
	if _campaign_departure_gate.is_valid():
		var gate_result: Variant = _campaign_departure_gate.call(normalized_craft_id)
		if typeof(gate_result) == TYPE_DICTIONARY and bool(gate_result.get("handled", false)):
			var gate_message: String = String(gate_result.get("message", "")).strip_edges()
			if not gate_message.is_empty():
				_last_command_text = gate_message
				_set_mission_dropship_card_feedback(normalized_craft_id, gate_message)
			return false
	if _is_parked_campaign_dropship(normalized_craft_id):
		_select_mission_dropship_craft(normalized_craft_id, false)
		if _is_active_drop_sequence_for_craft(normalized_craft_id):
			_begin_drop_sequence_outbound()
		else:
			var sequence: Dictionary = Dictionary(_parallel_drop_sequences_by_craft[normalized_craft_id]).duplicate(true)
			_begin_drop_sequence_outbound_for_sequence(sequence)
			_parallel_drop_sequences_by_craft[normalized_craft_id] = sequence
			_update_mission_dropship_card_fields(normalized_craft_id, _build_drop_sequence_card_fields(sequence))
			_store_selected_mission_dropship_plan()
			_emit_planning_state_changed()
			_update_ui()
			_refresh_world_overlays()
		return true
	_select_mission_dropship_craft(normalized_craft_id, false)
	_drop_ship_requested = false
	_drop_ship_staged = false
	_mission_drop_state = _get_mission_drop_return_state(normalized_craft_id)
	_mission_drop_progress = 0.0
	_mission_drop_eta_seconds = 0
	_mission_drop_return_requested = true
	_last_command_text = "%s RTB HOMEBASE" % _mission_drop_display_name if _mission_drop_state == "to_homebase" else "%s RTB FOB" % _mission_drop_display_name
	_store_selected_mission_dropship_plan()
	_emit_planning_state_changed()
	_refresh_button_state()
	_update_ui()
	_refresh_world_overlays()
	return true
```
neu:
```gdscript
func _apply_selected_mission_dropship_return(craft_id: String) -> bool:
	var normalized_craft_id: String = craft_id.strip_edges()
	var boarding: Dictionary = request_campaign_crew_boarding(normalized_craft_id)
	if not bool(boarding.get("ok", false)):
		_last_command_text = String(boarding.get("message", "Pilot fehlt"))
		_set_mission_dropship_card_feedback(normalized_craft_id, _last_command_text)
		return false
	var selected_card: Dictionary = _find_mission_dropship_card_entry(normalized_craft_id)
	if selected_card.is_empty() or not _can_request_mission_dropship_return(selected_card):
		return false
	# Alle an Bord und nur noch der Rueckkehr-Schritt offen: der Auftrag ist erfuellt. Der Driver loest als Sieg auf, der Flow bucht und fliegt ab.
	var fuel_block: Dictionary = _campaign_departure_fuel_block_for(normalized_craft_id)
	if _campaign_complete_return_step_on_departure(normalized_craft_id):
		_last_command_text = _campaign_return_step_done_text(normalized_craft_id, fuel_block)
		_set_mission_dropship_card_feedback(normalized_craft_id, _last_command_text)
		return true
	if not _return_step_refusal.is_empty():
		# K2: der Treiber hat das Setzen abgelehnt: nur die Meldung mit dem Grund, kein stiller Rueckzug.
		_last_command_text = _return_step_refusal
		_set_mission_dropship_card_feedback(normalized_craft_id, _last_command_text)
		return false
	if _campaign_departure_gate.is_valid():
		var gate_result: Variant = _campaign_departure_gate.call(normalized_craft_id)
		if typeof(gate_result) == TYPE_DICTIONARY and bool(gate_result.get("handled", false)):
			var gate_message: String = String(gate_result.get("message", "")).strip_edges()
			if not gate_message.is_empty():
				_last_command_text = gate_message
				_set_mission_dropship_card_feedback(normalized_craft_id, gate_message)
			return false
	if _is_parked_campaign_dropship(normalized_craft_id):
		_select_mission_dropship_craft(normalized_craft_id, false)
		if _is_active_drop_sequence_for_craft(normalized_craft_id):
			_begin_drop_sequence_outbound()
		else:
			var sequence: Dictionary = Dictionary(_drop_seq.parallel_by_craft[normalized_craft_id]).duplicate(true)
			_begin_drop_sequence_outbound_for_sequence(sequence)
			_drop_seq.set_parallel(normalized_craft_id, sequence)
			_update_mission_dropship_card_fields(normalized_craft_id, _build_drop_sequence_card_fields(sequence))
			_store_selected_mission_dropship_plan()
			_emit_planning_state_changed()
			_update_ui()
			_refresh_world_overlays()
		return true
	_select_mission_dropship_craft(normalized_craft_id, false)
	_drop_ship_requested = false
	_drop_ship_staged = false
	_mission_drop_state = _get_mission_drop_return_state(normalized_craft_id)
	_mission_drop_progress = 0.0
	_mission_drop_eta_seconds = 0
	_mission_drop_return_requested = true
	_last_command_text = "%s RTB HOMEBASE" % _mission_drop_display_name if _mission_drop_state == "to_homebase" else "%s RTB FOB" % _mission_drop_display_name
	_store_selected_mission_dropship_plan()
	_emit_planning_state_changed()
	_refresh_button_state()
	_update_ui()
	_refresh_world_overlays()
	return true
```

## 31. apply_air_crash · writer (Basiszeilen 20703-20797)

alt:
```gdscript
func apply_air_crash(craft_id: String, site: Dictionary, results: Dictionary, order: Array) -> Dictionary:
	var simulation: Node = get_node_or_null("../SimulationRoot")
	var units: Dictionary = {}
	var ids := PackedStringArray()
	for id_variant in order:
		var id: String = String(id_variant)
		var unit = _get_campaign_sortie_unit(id)
		if unit == null or units.has(id):
			continue
		units[id] = unit
		ids.append(id)
		var state: String = String(Dictionary(results.get(id, {})).get("state", "unhurt"))
		unit.set_meta("crashed_aboard", true)
		unit.set_meta("air_crash_state", state)
		if state == "dead":
			unit.set_meta("killed_in_crash", true)
	if ids.is_empty() or simulation == null:
		return {"ok": true, "placed": PackedStringArray()}
	var grid: Vector2i = site.get("grid", Vector2i.ZERO)
	var positions: Dictionary = {}
	var placed := false
	var reason := ""
	var no_cell: Dictionary = {}
	if _requires_hex_deployment_owner():
		if _has_live_hex_deployment_owner():
			# Eingeschiffte Personen sind noch "staged": darum die Setup-Aufnahme mit allow_staged (wie die Absetz-Pruefung des
			# Adapters), alle am selben Ankerfeld; der Planer verteilt Kollisionen auf freie Nachbarfelder.
			var admitted: Dictionary = _air_crash_admit_people(simulation, ids, grid)
			placed = bool(admitted.get("ok", false)) or not Array(admitted.get("placements", [])).is_empty()
			reason = String(admitted.get("reason", ""))
			var registry: Node = simulation.get_hex_ground_terrain_registry()
			for entry in Array(admitted.get("placements", [])):
				positions[String(entry.unit_id)] = registry.grid_to_world(entry.grid)
			# LC2d A5: Die Suche reicht ueber die ganze Karte; wer trotzdem kein freies Feld findet (praktisch nur bei vollstaendig belegter Karte),
			# wird NICHT "tot gebucht", sondern verlaesst das verlorene Schiff ohne Feld: er behaelt sein Schicksal (Verletzung) und wird mit der
			# Notrettung heimgebracht (Einsatzende rettet alle Lebenden).
			for id in Array(admitted.get("unplaced", [])):
				_leave_lost_craft_without_cell(units[id], id)
				no_cell[id] = true
			if not Array(admitted.get("unplaced", [])).is_empty():
				_last_command_text = "Absturz: %d Person(en) fanden kein freies Feld" % Array(admitted.get("unplaced", [])).size()
		else:
			reason = "hex_ground_unavailable"
			# Ohne lebenden Feld-Besitzer bleibt niemand an Bord des verlorenen Schiffs zurueck.
			for id in ids:
				_leave_lost_craft_without_cell(units[id], id)
	else:
		var registry: Node = _get_terrain_registry()
		var base: Vector2 = registry.call("grid_to_world", grid) if registry != null else Vector2.ZERO
		for index in range(ids.size()):
			var position: Vector2 = base + _get_unload_offset(index, "NW")
			_enqueue_dropship_deploy_effect(units[ids[index]], ids[index], position)
			positions[ids[index]] = position
		placed = true
	if placed:
		var active_sequence: bool = _is_active_drop_sequence_for_craft(craft_id)
		for id in ids:
			if no_cell.has(id):
				continue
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
			if unit.has_method("show_event_text"):
				unit.call("show_event_text", "ABSTURZ", Color(1.0, 0.55, 0.35, 1.0), 1.5)
			# W2: wie beim normalen Absetzen (_advance_hex_drop_unit): Ausruestungs-Modifikatoren der Person einreihen.
			_enqueue_initial_loadout_effect_for_unit(id)
		_fireteam_runtime_ui_refresh_frames_remaining = 6
		_mission_drop_passenger_count = _embarked_unit_ids.size()
		_store_active_drop_sequence_card()
		_store_selected_mission_dropship_plan()
		_emit_planning_state_changed()
	# Schicksal: unabhaengig davon, ob das Absetzen gelang, damit Tote nie "an Bord" gerettet werden.
	for id in ids:
		var unit: Node = units[id]
		var entry: Dictionary = Dictionary(results.get(id, {}))
		var state: String = String(entry.get("state", "unhurt"))
		if state == "severe" or state == "dead":
			unit.call("apply_damage", maxi(int(unit.call("get_health")), 1), {"source": "air_crash", "craft_id": craft_id})
			# W3: Wer beim Absturz stirbt, ist wirklich tot: der Zustand "bleedout" (der, in den ein Verbluteter uebergeht) laesst keine Behandlung zu.
			if state == "dead" and unit.has_method("advance_bleedout"):
				unit.call("advance_bleedout")
		elif state == "light":
			var max_health: int = int(unit.call("get_max_health_points")) if unit.has_method("get_max_health_points") else 100
			var loss: int = mini(roundi(float(entry.get("health_loss_fraction", 0.0)) * float(max_health)), int(unit.call("get_health")) - 1)
			if loss > 0:
				unit.call("apply_damage", loss, {"source": "air_crash", "craft_id": craft_id})
			_mark_unit_was_downed(id)
	return {"ok": placed, "reason": reason, "placed": ids if placed else PackedStringArray()}
```
neu:
```gdscript
func apply_air_crash(craft_id: String, site: Dictionary, results: Dictionary, order: Array) -> Dictionary:
	var simulation: Node = get_node_or_null("../SimulationRoot")
	var units: Dictionary = {}
	var ids := PackedStringArray()
	for id_variant in order:
		var id: String = String(id_variant)
		var unit = _get_campaign_sortie_unit(id)
		if unit == null or units.has(id):
			continue
		units[id] = unit
		ids.append(id)
		var state: String = String(Dictionary(results.get(id, {})).get("state", "unhurt"))
		unit.set_meta("crashed_aboard", true)
		unit.set_meta("air_crash_state", state)
		if state == "dead":
			unit.set_meta("killed_in_crash", true)
	if ids.is_empty() or simulation == null:
		return {"ok": true, "placed": PackedStringArray()}
	var grid: Vector2i = site.get("grid", Vector2i.ZERO)
	var positions: Dictionary = {}
	var placed := false
	var reason := ""
	var no_cell: Dictionary = {}
	if _requires_hex_deployment_owner():
		if _has_live_hex_deployment_owner():
			# Eingeschiffte Personen sind noch "staged": darum die Setup-Aufnahme mit allow_staged (wie die Absetz-Pruefung des
			# Adapters), alle am selben Ankerfeld; der Planer verteilt Kollisionen auf freie Nachbarfelder.
			var admitted: Dictionary = _air_crash_admit_people(simulation, ids, grid)
			placed = bool(admitted.get("ok", false)) or not Array(admitted.get("placements", [])).is_empty()
			reason = String(admitted.get("reason", ""))
			var registry: Node = simulation.get_hex_ground_terrain_registry()
			for entry in Array(admitted.get("placements", [])):
				positions[String(entry.unit_id)] = registry.grid_to_world(entry.grid)
			# LC2d A5: Die Suche reicht ueber die ganze Karte; wer trotzdem kein freies Feld findet (praktisch nur bei vollstaendig belegter Karte),
			# wird NICHT "tot gebucht", sondern verlaesst das verlorene Schiff ohne Feld: er behaelt sein Schicksal (Verletzung) und wird mit der
			# Notrettung heimgebracht (Einsatzende rettet alle Lebenden).
			for id in Array(admitted.get("unplaced", [])):
				_leave_lost_craft_without_cell(units[id], id)
				no_cell[id] = true
			if not Array(admitted.get("unplaced", [])).is_empty():
				_last_command_text = "Absturz: %d Person(en) fanden kein freies Feld" % Array(admitted.get("unplaced", [])).size()
		else:
			reason = "hex_ground_unavailable"
			# Ohne lebenden Feld-Besitzer bleibt niemand an Bord des verlorenen Schiffs zurueck.
			for id in ids:
				_leave_lost_craft_without_cell(units[id], id)
	else:
		var registry: Node = _get_terrain_registry()
		var base: Vector2 = registry.call("grid_to_world", grid) if registry != null else Vector2.ZERO
		for index in range(ids.size()):
			var position: Vector2 = base + _get_unload_offset(index, "NW")
			_enqueue_dropship_deploy_effect(units[ids[index]], ids[index], position)
			positions[ids[index]] = position
		placed = true
	if placed:
		var active_sequence: bool = _is_active_drop_sequence_for_craft(craft_id)
		for id in ids:
			if no_cell.has(id):
				continue
			_transport_state.forget_embarked(id)
			if active_sequence:
				_drop_seq.remove_embarked(id)
			elif _drop_seq.parallel_by_craft.has(craft_id):
				_drop_seq.remove_parallel_embarked(craft_id, id)
			_transport_state.mark_deployed(id, positions.get(id, Vector2.ZERO))
			var unit: Node = units[id]
			var fireteam_id: String = String(unit.call("get_fireteam_id")).strip_edges().to_lower() if unit.has_method("get_fireteam_id") else ""
			if not fireteam_id.is_empty():
				_transport_state.mark_fireteam_landed(fireteam_id)
			if unit.has_method("show_event_text"):
				unit.call("show_event_text", "ABSTURZ", Color(1.0, 0.55, 0.35, 1.0), 1.5)
			# W2: wie beim normalen Absetzen (_advance_hex_drop_unit): Ausruestungs-Modifikatoren der Person einreihen.
			_enqueue_initial_loadout_effect_for_unit(id)
		_fireteam_runtime_ui_refresh_frames_remaining = 6
		_mission_drop_passenger_count = _embarked_unit_ids.size()
		_store_active_drop_sequence_card()
		_store_selected_mission_dropship_plan()
		_emit_planning_state_changed()
	# Schicksal: unabhaengig davon, ob das Absetzen gelang, damit Tote nie "an Bord" gerettet werden.
	for id in ids:
		var unit: Node = units[id]
		var entry: Dictionary = Dictionary(results.get(id, {}))
		var state: String = String(entry.get("state", "unhurt"))
		if state == "severe" or state == "dead":
			unit.call("apply_damage", maxi(int(unit.call("get_health")), 1), {"source": "air_crash", "craft_id": craft_id})
			# W3: Wer beim Absturz stirbt, ist wirklich tot: der Zustand "bleedout" (der, in den ein Verbluteter uebergeht) laesst keine Behandlung zu.
			if state == "dead" and unit.has_method("advance_bleedout"):
				unit.call("advance_bleedout")
		elif state == "light":
			var max_health: int = int(unit.call("get_max_health_points")) if unit.has_method("get_max_health_points") else 100
			var loss: int = mini(roundi(float(entry.get("health_loss_fraction", 0.0)) * float(max_health)), int(unit.call("get_health")) - 1)
			if loss > 0:
				unit.call("apply_damage", loss, {"source": "air_crash", "craft_id": craft_id})
			_mark_unit_was_downed(id)
	return {"ok": placed, "reason": reason, "placed": ids if placed else PackedStringArray()}
```

## 32. _try_start_drop_sequence · writer (Basiszeilen 38193-38275)

alt:
```gdscript
func _try_start_drop_sequence(ignore_global_cooldown: bool = false) -> bool:
	_air_defense_feedback_text = ""
	_drop_refusal_text = ""
	_clear_own_drop_refusal_card_feedback()
	var pending_landing:Dictionary={}
	if _should_keep_campaign_dropship_landed():
		if not _has_lz_position: return false
		var validation: Dictionary = _resolve_campaign_field_lz()
		if not bool(validation.ok):
			_last_command_text = String(validation.get("message", "Landeflaeche ist nicht frei"))
			_drop_refusal_text = _last_command_text
			return false
		pending_landing=validation
	if _drop_sequence_phase == DROP_SEQUENCE_OUTBOUND:
		_handoff_active_drop_sequence_to_card()
	if _has_live_drop_sequence_for_craft(_mission_drop_craft_id):
		return false
	if _is_drop_sequence_active():
		_store_primary_drop_sequence_as_parallel()
	if not _has_lz_position:
		return false
	if not ignore_global_cooldown and not preview_mode and _drop_ship_cooldown_remaining > 0.0:
		return false
	if not preview_mode and _live_drop_bootstrap_consumed and _drop_sequence_phase == DROP_SEQUENCE_COMPLETE:
		return false
	var pending_units: Array = []
	for unit in _get_units_for_drop_operation():
		var unit_id: String = String(unit.call("get_unit_id"))
		if _deployed_unit_ids.has(unit_id):
			continue
		pending_units.append(unit)
	if preview_mode:
		if _mission_drop_state != "waiting":
			return false
		if pending_units.is_empty():
			return false
		if not pending_landing.is_empty():_transport_state.set_landing(_mission_drop_craft_id,pending_landing)
		_prepare_drop_sequence_context()
		_embark_units_for_drop(pending_units)
		_drop_sequence_units = _drop_units_without_kept_pilot(pending_units)
		_drop_sequence_fireteam_name = _get_drop_fireteam_name_for_units(pending_units)
		_drop_sequence_unit_index = 0
		_drop_sequence_timer = 0.0
		_drop_sequence_phase = DROP_SEQUENCE_INBOUND
		_drop_ship_staged = true
		_drop_sequence_visual_only = false
		_drop_sequence_embarked_unit_ids = _build_drop_unit_state_dict(_build_sorted_drop_unit_id_array(_embarked_unit_ids))
		_drop_sequence_position = _get_drop_sequence_staging_position()
		_mission_drop_progress = _build_active_drop_sequence_progress_value()
		_store_selected_mission_dropship_plan()
		_store_active_drop_sequence_card()
		_emit_planning_state_changed()
		_refresh_world_overlays()
		_update_ui()
		return true
	if pending_units.is_empty():
		return false
	var landing:Dictionary=_prepare_ground_ship_landing(_mission_drop_craft_id,pending_landing)
	if not bool(landing.get("ok",false)):
		_last_command_text=String(landing.get("message","Landeplatz ist noch nicht bereit"))
		_drop_refusal_text=_last_command_text
		return false
	if not _resolve_air_defense_on_approach(Vector2(landing.get("resolved_lz_position", Dictionary(_field_landing_by_craft.get(_mission_drop_craft_id, {})).get("resolved_lz_position", _lz_position)))):
		return false
	if landing.has("resolved_lz_position"):_transport_state.set_landing(_mission_drop_craft_id,landing)
	_prepare_drop_sequence_context()
	_embark_units_for_drop(pending_units)
	_drop_sequence_units = _drop_units_without_kept_pilot(pending_units)
	_drop_sequence_fireteam_name = _get_drop_fireteam_name_for_units(pending_units)
	_drop_sequence_unit_index = 0
	_drop_sequence_timer = 0.0
	_drop_sequence_phase = DROP_SEQUENCE_INBOUND
	_drop_ship_staged = true
	_drop_sequence_visual_only = false
	_drop_sequence_embarked_unit_ids = _build_drop_unit_state_dict(_build_sorted_drop_unit_id_array(_embarked_unit_ids))
	_drop_sequence_position = _get_drop_sequence_staging_position()
	_live_drop_bootstrap_consumed = true
	_mission_drop_progress = _build_active_drop_sequence_progress_value()
	_store_selected_mission_dropship_plan()
	_store_active_drop_sequence_card()
	_refresh_world_overlays()
	_update_ui()
	return true
```
neu:
```gdscript
func _try_start_drop_sequence(ignore_global_cooldown: bool = false) -> bool:
	_air_defense_feedback_text = ""
	_drop_refusal_text = ""
	_clear_own_drop_refusal_card_feedback()
	var pending_landing:Dictionary={}
	if _should_keep_campaign_dropship_landed():
		if not _has_lz_position: return false
		var validation: Dictionary = _resolve_campaign_field_lz()
		if not bool(validation.ok):
			_last_command_text = String(validation.get("message", "Landeflaeche ist nicht frei"))
			_drop_refusal_text = _last_command_text
			return false
		pending_landing=validation
	if _drop_seq.phase == DROP_SEQUENCE_OUTBOUND:
		_handoff_active_drop_sequence_to_card()
	if _has_live_drop_sequence_for_craft(_mission_drop_craft_id):
		return false
	if _is_drop_sequence_active():
		_store_primary_drop_sequence_as_parallel()
	if not _has_lz_position:
		return false
	if not ignore_global_cooldown and not preview_mode and _drop_ship_cooldown_remaining > 0.0:
		return false
	if not preview_mode and _live_drop_bootstrap_consumed and _drop_seq.phase == DROP_SEQUENCE_COMPLETE:
		return false
	var pending_units: Array = []
	for unit in _get_units_for_drop_operation():
		var unit_id: String = String(unit.call("get_unit_id"))
		if _deployed_unit_ids.has(unit_id):
			continue
		pending_units.append(unit)
	if preview_mode:
		if _mission_drop_state != "waiting":
			return false
		if pending_units.is_empty():
			return false
		if not pending_landing.is_empty():_transport_state.set_landing(_mission_drop_craft_id,pending_landing)
		_prepare_drop_sequence_context()
		_embark_units_for_drop(pending_units)
		_drop_ship_staged = true
		_drop_seq.start(_drop_units_without_kept_pilot(pending_units), _get_drop_fireteam_name_for_units(pending_units), _build_drop_unit_state_dict(_build_sorted_drop_unit_id_array(_embarked_unit_ids)), _get_drop_sequence_staging_position())
		_mission_drop_progress = _build_active_drop_sequence_progress_value()
		_store_selected_mission_dropship_plan()
		_store_active_drop_sequence_card()
		_emit_planning_state_changed()
		_refresh_world_overlays()
		_update_ui()
		return true
	if pending_units.is_empty():
		return false
	var landing:Dictionary=_prepare_ground_ship_landing(_mission_drop_craft_id,pending_landing)
	if not bool(landing.get("ok",false)):
		_last_command_text=String(landing.get("message","Landeplatz ist noch nicht bereit"))
		_drop_refusal_text=_last_command_text
		return false
	if not _resolve_air_defense_on_approach(Vector2(landing.get("resolved_lz_position", Dictionary(_field_landing_by_craft.get(_mission_drop_craft_id, {})).get("resolved_lz_position", _lz_position)))):
		return false
	if landing.has("resolved_lz_position"):_transport_state.set_landing(_mission_drop_craft_id,landing)
	_prepare_drop_sequence_context()
	_embark_units_for_drop(pending_units)
	_drop_ship_staged = true
	_drop_seq.start(_drop_units_without_kept_pilot(pending_units), _get_drop_fireteam_name_for_units(pending_units), _build_drop_unit_state_dict(_build_sorted_drop_unit_id_array(_embarked_unit_ids)), _get_drop_sequence_staging_position())
	_live_drop_bootstrap_consumed = true
	_mission_drop_progress = _build_active_drop_sequence_progress_value()
	_store_selected_mission_dropship_plan()
	_store_active_drop_sequence_card()
	_refresh_world_overlays()
	_update_ui()
	return true
```

## 33. _begin_hex_campaign_crew_deployment · writer (Basiszeilen 38676-38702)

alt:
```gdscript
func _begin_hex_campaign_crew_deployment(craft_id:String,sequence:Dictionary)->Dictionary:
	if _is_active_drop_sequence_for_craft(craft_id) and _drop_sequence_phase==DROP_SEQUENCE_UNLOADING:
		return {"ok":true,"pending":true,"message":"Trupp steigt aus"}
	var previous:Dictionary=_parallel_drop_sequences_by_craft.get(craft_id,{})
	if String(previous.get("phase",""))==DROP_SEQUENCE_UNLOADING:
		return {"ok":true,"pending":true,"message":"Trupp steigt aus"}
	var ids:=PackedStringArray()
	for unit in sequence.units:ids.append(String(unit.call("get_unit_id")))
	var checked:Dictionary=get_node_or_null("../SimulationRoot").call("_validate_hex_ground_actor_group",ids,true)
	if not checked.ok:return checked
	if _is_active_drop_sequence_for_craft(craft_id):
		_drop_sequence_units=sequence.units
		_drop_sequence_unit_index=0
		_drop_sequence_embarked_unit_ids=sequence.embarked_unit_ids
		_drop_sequence_hex_admission={}
		_drop_sequence_phase=DROP_SEQUENCE_UNLOADING
		_drop_sequence_timer=0.0
		_drop_sequence_visual_only=false
	else:
		var next:Dictionary=previous.duplicate(false)
		next.merge(sequence,true)
		next.merge({"craft_id":craft_id,"phase":DROP_SEQUENCE_UNLOADING,"timer":0.0,"visual_only":false,"hex_admission":{}},true)
		_parallel_drop_sequences_by_craft[craft_id]=next
	_mission_drop_passenger_count=_embarked_unit_ids.size()
	_store_selected_mission_dropship_plan()
	_emit_planning_state_changed()
	return {"ok":true,"pending":true,"message":"Trupp steigt aus"}
```
neu:
```gdscript
func _begin_hex_campaign_crew_deployment(craft_id:String,sequence:Dictionary)->Dictionary:
	if _is_active_drop_sequence_for_craft(craft_id) and _drop_seq.phase==DROP_SEQUENCE_UNLOADING:
		return {"ok":true,"pending":true,"message":"Trupp steigt aus"}
	var previous:Dictionary=_drop_seq.parallel_by_craft.get(craft_id,{})
	if String(previous.get("phase",""))==DROP_SEQUENCE_UNLOADING:
		return {"ok":true,"pending":true,"message":"Trupp steigt aus"}
	var ids:=PackedStringArray()
	for unit in sequence.units:ids.append(String(unit.call("get_unit_id")))
	var checked:Dictionary=get_node_or_null("../SimulationRoot").call("_validate_hex_ground_actor_group",ids,true)
	if not checked.ok:return checked
	if _is_active_drop_sequence_for_craft(craft_id):
		_drop_seq.begin_unloading(sequence.units, sequence.embarked_unit_ids)
	else:
		var next:Dictionary=previous.duplicate(false)
		next.merge(sequence,true)
		next.merge({"craft_id":craft_id,"phase":DROP_SEQUENCE_UNLOADING,"timer":0.0,"visual_only":false,"hex_admission":{}},true)
		_drop_seq.set_parallel(craft_id, next)
	_mission_drop_passenger_count=_embarked_unit_ids.size()
	_store_selected_mission_dropship_plan()
	_emit_planning_state_changed()
	return {"ok":true,"pending":true,"message":"Trupp steigt aus"}
```

## 34. _complete_drop_sequence_deployment · writer (Basiszeilen 38823-38837)

alt:
```gdscript
func _complete_drop_sequence_deployment() -> void:
	if _drop_sequence_visual_only:
		return
	if _drop_sequence_phase != DROP_SEQUENCE_UNLOADING:
		_drop_sequence_phase = DROP_SEQUENCE_UNLOADING
		_drop_sequence_timer = 0.0
		_last_command_text = "TOUCHDOWN %s" % _drop_sequence_fireteam_name
		_set_mission_dropship_card_feedback(_drop_sequence_craft_id, "Touchdown")
		_update_ui()
	if _is_active_drop_sequence_for_craft(_mission_drop_craft_id):
		_mission_drop_passenger_count = _embarked_unit_ids.size()
	_drop_sequence_position = _drop_sequence_lz_position
	_store_active_drop_sequence_card()
	_store_selected_mission_dropship_plan()
	_emit_planning_state_changed()
```
neu:
```gdscript
func _complete_drop_sequence_deployment() -> void:
	if _drop_seq.visual_only:
		return
	if _drop_seq.phase != DROP_SEQUENCE_UNLOADING:
		_drop_seq.set_phase(DROP_SEQUENCE_UNLOADING)
		_last_command_text = "TOUCHDOWN %s" % _drop_seq.fireteam_name
		_set_mission_dropship_card_feedback(_drop_seq.craft_id, "Touchdown")
		_update_ui()
	if _is_active_drop_sequence_for_craft(_mission_drop_craft_id):
		_mission_drop_passenger_count = _embarked_unit_ids.size()
	_drop_seq.set_position(_drop_seq.lz_position)
	_store_active_drop_sequence_card()
	_store_selected_mission_dropship_plan()
	_emit_planning_state_changed()
```

## 35. _begin_drop_sequence_outbound · writer (Basiszeilen 38840-38856)

alt:
```gdscript
func _begin_drop_sequence_outbound() -> void:
	if _drop_sequence_visual_only:
		return
	if _is_active_drop_sequence_for_craft(_mission_drop_craft_id):
		_mission_drop_state = _get_mission_drop_return_state(_drop_sequence_craft_id)
		_mission_drop_passenger_count = _embarked_unit_ids.size()
		_mission_drop_return_requested = false
	_drop_sequence_phase = DROP_SEQUENCE_OUTBOUND
	_drop_sequence_timer = 0.0
	if _is_active_drop_sequence_for_craft(_mission_drop_craft_id):
		_mission_drop_progress = _build_active_drop_sequence_progress_value()
	_last_command_text = "%s AB | DROPSHIP RTB" % _drop_sequence_fireteam_name
	_store_active_drop_sequence_card()
	_store_selected_mission_dropship_plan()
	_emit_planning_state_changed()
	_update_ui()
	_refresh_world_overlays()
```
neu:
```gdscript
func _begin_drop_sequence_outbound() -> void:
	if _drop_seq.visual_only:
		return
	if _is_active_drop_sequence_for_craft(_mission_drop_craft_id):
		_mission_drop_state = _get_mission_drop_return_state(_drop_seq.craft_id)
		_mission_drop_passenger_count = _embarked_unit_ids.size()
		_mission_drop_return_requested = false
	_drop_seq.set_phase(DROP_SEQUENCE_OUTBOUND)
	if _is_active_drop_sequence_for_craft(_mission_drop_craft_id):
		_mission_drop_progress = _build_active_drop_sequence_progress_value()
	_last_command_text = "%s AB | DROPSHIP RTB" % _drop_seq.fireteam_name
	_store_active_drop_sequence_card()
	_store_selected_mission_dropship_plan()
	_emit_planning_state_changed()
	_update_ui()
	_refresh_world_overlays()
```

## 36. _handoff_active_drop_sequence_to_card · writer (Basiszeilen 38859-38888)

alt:
```gdscript
func _handoff_active_drop_sequence_to_card() -> void:
	if not _is_drop_sequence_active():
		return
	var was_outbound: bool = _drop_sequence_phase == DROP_SEQUENCE_OUTBOUND
	if _is_active_drop_sequence_for_craft(_mission_drop_craft_id):
		_mission_drop_progress = _build_active_drop_sequence_progress_value()
		if was_outbound:
			_mission_drop_state = _get_mission_drop_return_state(_drop_sequence_craft_id)
	_store_active_drop_sequence_card()
	if was_outbound and not _drop_sequence_craft_id.strip_edges().is_empty():
		var return_state: String = _get_mission_drop_return_state(_drop_sequence_craft_id)
		_update_mission_dropship_card_fields(
			_drop_sequence_craft_id,
			{
				"state": return_state,
				"progress": _build_active_drop_sequence_progress_value(),
				"drop_ship_requested": false,
				"drop_ship_staged": false,
			}
		)
	_drop_sequence_position = Vector2.ZERO
	_clear_drop_sequence_context()
	_live_drop_bootstrap_consumed = false
	if was_outbound or _mission_drop_state == "to_fob" or _mission_drop_state == "to_homebase":
		_drop_ship_requested = false
		_drop_ship_staged = false
	_store_selected_mission_dropship_plan()
	_emit_planning_state_changed()
	_update_ui()
	_refresh_world_overlays()
```
neu:
```gdscript
func _handoff_active_drop_sequence_to_card() -> void:
	if not _is_drop_sequence_active():
		return
	var was_outbound: bool = _drop_seq.phase == DROP_SEQUENCE_OUTBOUND
	if _is_active_drop_sequence_for_craft(_mission_drop_craft_id):
		_mission_drop_progress = _build_active_drop_sequence_progress_value()
		if was_outbound:
			_mission_drop_state = _get_mission_drop_return_state(_drop_seq.craft_id)
	_store_active_drop_sequence_card()
	if was_outbound and not _drop_seq.craft_id.strip_edges().is_empty():
		var return_state: String = _get_mission_drop_return_state(_drop_seq.craft_id)
		_update_mission_dropship_card_fields(
			_drop_seq.craft_id,
			{
				"state": return_state,
				"progress": _build_active_drop_sequence_progress_value(),
				"drop_ship_requested": false,
				"drop_ship_staged": false,
			}
		)
	_drop_seq.set_position(Vector2.ZERO)
	_clear_drop_sequence_context()
	_live_drop_bootstrap_consumed = false
	if was_outbound or _mission_drop_state == "to_fob" or _mission_drop_state == "to_homebase":
		_drop_ship_requested = false
		_drop_ship_staged = false
	_store_selected_mission_dropship_plan()
	_emit_planning_state_changed()
	_update_ui()
	_refresh_world_overlays()
```

## 37. _store_primary_drop_sequence_as_parallel · writer (Basiszeilen 38991-39000)

alt:
```gdscript
func _store_primary_drop_sequence_as_parallel() -> bool:
	if not _is_drop_sequence_active() or _drop_sequence_craft_id.strip_edges().is_empty():
		return false
	var sequence: Dictionary = _capture_active_drop_sequence()
	var craft_id: String = String(sequence.get("craft_id", "")).strip_edges()
	_parallel_drop_sequences_by_craft[craft_id] = sequence
	_update_mission_dropship_card_fields(craft_id, _build_drop_sequence_card_fields(sequence))
	_clear_drop_sequence_context(true)
	_live_drop_bootstrap_consumed = false
	return true
```
neu:
```gdscript
func _store_primary_drop_sequence_as_parallel() -> bool:
	if not _is_drop_sequence_active() or _drop_seq.craft_id.strip_edges().is_empty():
		return false
	var sequence: Dictionary = _capture_active_drop_sequence()
	var craft_id: String = String(sequence.get("craft_id", "")).strip_edges()
	_drop_seq.set_parallel(craft_id, sequence)
	_update_mission_dropship_card_fields(craft_id, _build_drop_sequence_card_fields(sequence))
	_clear_drop_sequence_context(true)
	_live_drop_bootstrap_consumed = false
	return true
```

## 38. _clear_drop_sequence_context · writer (Basiszeilen 39066-39083)

alt:
```gdscript
func _clear_drop_sequence_context(preserve_hex_admission:bool=false) -> void:
	if not preserve_hex_admission and not _drop_sequence_hex_admission.is_empty() and _has_live_hex_deployment_owner():
		HEX_DEPLOYMENT_ADAPTER_SCRIPT.new().cancel(get_node_or_null("../SimulationRoot"),{"hex_admission":_drop_sequence_hex_admission},"transport_context_cleared")
	_drop_sequence_hex_admission={}
	_drop_sequence_phase = ""
	_drop_sequence_units = []
	_drop_sequence_unit_index = 0
	_drop_sequence_timer = 0.0
	_drop_sequence_fireteam_name = "ALL"
	_drop_sequence_visual_only = false
	_drop_sequence_arrival_mode = AIR_DEFENSE_PLAN.ARRIVAL_LAND
	_drop_sequence_circle_note = ""
	_drop_sequence_circle_reason = ""
	_drop_sequence_craft_id = ""
	_drop_sequence_display_name = ""
	_drop_sequence_lz_position = Vector2.ZERO
	_drop_sequence_approach_angle = "NW"
	_drop_sequence_embarked_unit_ids.clear()
```
neu:
```gdscript
func _clear_drop_sequence_context(preserve_hex_admission:bool=false) -> void:
	if not preserve_hex_admission and not _drop_seq.hex_admission.is_empty() and _has_live_hex_deployment_owner():
		HEX_DEPLOYMENT_ADAPTER_SCRIPT.new().cancel(get_node_or_null("../SimulationRoot"),{"hex_admission":_drop_seq.hex_admission},"transport_context_cleared")
	_drop_seq.clear()
```

## 39. retire_location_craft_visit · writer (Basiszeilen 40456-40521)

alt:
```gdscript
func retire_location_craft_visit(craft_id: String, unit_ids: PackedStringArray,retirement_binding:Dictionary={}) -> Dictionary:
	# Called only after the travel owner commits this craft's surface exit.
	# Reuse embark effects so departed actors cannot keep simulating in place.
	var position:=_campaign_landed_craft_position(craft_id)
	if not position.is_finite(): position=Vector2.ZERO
	var hex_required:bool=_requires_hex_deployment_owner()
	var simulation:Node=get_node_or_null("../SimulationRoot")
	var binding:Dictionary={}
	var embarked:Dictionary={}
	if hex_required:
		binding=_location_craft_retirement_binding(craft_id,unit_ids)
		if not retirement_binding.is_empty() and retirement_binding!=binding:return {"ok":false,"status":"stale","reason":"stale_retirement_binding","retirement_binding":retirement_binding.duplicate(true)}
		if not _has_live_hex_deployment_owner():return {"ok":false,"status":"waiting","reason":"hex_ground_unavailable","retirement_binding":binding}
		var crew_scope:Dictionary=_validate_campaign_craft_crew_scope(craft_id)
		if not crew_scope.ok:return {"ok":false,"status":"stale","reason":crew_scope.reason,"retirement_binding":binding}
		var owned:PackedStringArray=_campaign_craft_crew_ids(craft_id)
		var ids:=PackedStringArray()
		for id in unit_ids:
			if not owned.has(id):return {"ok":false,"status":"stale","reason":"foreign_visit_member","retirement_binding":binding}
			var actor=simulation.call("_resolve_known_unit_for_contract",id)
			if not simulation.get_hex_unit_state(id).is_empty() or _deployed_unit_ids.has(id) or (is_instance_valid(actor) and not bool(actor.get_meta("dropship_embarked",false))):
				if not ids.has(id):ids.append(id)
		if not ids.is_empty():
			embarked=simulation.embark_hex_ground_actor_group(ids,false)
			if not embarked.ok:return {"ok":false,"status":"waiting","reason":embarked.get("reason","retirement_pending"),"retirement_binding":binding}
	var teams: PackedStringArray=[]
	for id in unit_ids:
		var unit: Node=simulation.call("_resolve_known_unit_for_contract",id) if hex_required else _find_friendly_unit_by_id(id)
		if unit!=null:
			var team:=String(unit.call("get_fireteam_id"))
			if not teams.has(team): teams.append(team)
			if not hex_required and _deployed_unit_ids.has(id):_enqueue_dropship_embark_effect(unit,id,position)
		_transport_state.forget_unit(id)
	for team in teams:
		var local_team_remains := false
		for member in _get_campaign_sortie_units():
			var member_id := String(member.call("get_unit_id"))
			if not unit_ids.has(member_id) and String(member.call("get_fireteam_id")) == team and (_deployed_unit_ids.has(member_id) or _embarked_unit_ids.has(member_id)):
				local_team_remains = true
				break
		if local_team_remains: continue
		_clear_fireteam_runtime_execution_for_post_drop(team)
		for key in _order_plans_by_key.keys():
			if String(key).begins_with(team+"|"): _order_plans_by_key.erase(key)
	_cancel_hex_deployment_sequence(Dictionary(_parallel_drop_sequences_by_craft.get(craft_id,{})),"visit_retired")
	_parallel_drop_sequences_by_craft.erase(craft_id)
	_transport_state.forget_landing(craft_id)
	if _drop_sequence_craft_id==craft_id: _clear_drop_sequence_context()
	for card: Dictionary in _mission_drop_cards:
		if String(card.get("craft_id",""))==craft_id:
			card.state="ready"; card.has_lz_position=false; card.drop_ship_requested=false
			card.embarked_unit_ids=[]; card.boarded_fireteam_ids=[]; card.queued_fireteam_ids=[]
	if _mission_drop_craft_id==craft_id:
		_mission_drop_state="ready"; _has_lz_position=false; _drop_ship_requested=false; _mission_drop_passenger_count=0
	var post_binding:Dictionary=_location_craft_retirement_binding(craft_id,unit_ids) if hex_required else {}
	var owner_ref:WeakRef=weakref(self)
	if not embarked.is_empty():
		simulation.call("_publish_hex_embarked_actors",embarked)
		var owner=owner_ref.get_ref()
		if not is_instance_valid(owner) or owner.is_queued_for_deletion():return {"ok":false,"status":"stale","reason":"retirement_view_removed","historical_committed":true,"retirement_binding":binding}
		if not owner._location_craft_retirement_current(craft_id,unit_ids,post_binding):return {"ok":false,"status":"stale","reason":"retirement_context_changed","historical_committed":true,"retirement_binding":binding}
		owner._refresh_world_overlays()
	else:_refresh_world_overlays()
	var owner=owner_ref.get_ref()
	if hex_required and (not is_instance_valid(owner) or owner.is_queued_for_deletion() or not owner._location_craft_retirement_current(craft_id,unit_ids,post_binding)):return {"ok":false,"status":"stale","reason":"retirement_context_changed","historical_committed":true,"retirement_binding":binding}
	return {"ok":true,"status":"committed"}
```
neu:
```gdscript
func retire_location_craft_visit(craft_id: String, unit_ids: PackedStringArray,retirement_binding:Dictionary={}) -> Dictionary:
	# Called only after the travel owner commits this craft's surface exit.
	# Reuse embark effects so departed actors cannot keep simulating in place.
	var position:=_campaign_landed_craft_position(craft_id)
	if not position.is_finite(): position=Vector2.ZERO
	var hex_required:bool=_requires_hex_deployment_owner()
	var simulation:Node=get_node_or_null("../SimulationRoot")
	var binding:Dictionary={}
	var embarked:Dictionary={}
	if hex_required:
		binding=_location_craft_retirement_binding(craft_id,unit_ids)
		if not retirement_binding.is_empty() and retirement_binding!=binding:return {"ok":false,"status":"stale","reason":"stale_retirement_binding","retirement_binding":retirement_binding.duplicate(true)}
		if not _has_live_hex_deployment_owner():return {"ok":false,"status":"waiting","reason":"hex_ground_unavailable","retirement_binding":binding}
		var crew_scope:Dictionary=_validate_campaign_craft_crew_scope(craft_id)
		if not crew_scope.ok:return {"ok":false,"status":"stale","reason":crew_scope.reason,"retirement_binding":binding}
		var owned:PackedStringArray=_campaign_craft_crew_ids(craft_id)
		var ids:=PackedStringArray()
		for id in unit_ids:
			if not owned.has(id):return {"ok":false,"status":"stale","reason":"foreign_visit_member","retirement_binding":binding}
			var actor=simulation.call("_resolve_known_unit_for_contract",id)
			if not simulation.get_hex_unit_state(id).is_empty() or _deployed_unit_ids.has(id) or (is_instance_valid(actor) and not bool(actor.get_meta("dropship_embarked",false))):
				if not ids.has(id):ids.append(id)
		if not ids.is_empty():
			embarked=simulation.embark_hex_ground_actor_group(ids,false)
			if not embarked.ok:return {"ok":false,"status":"waiting","reason":embarked.get("reason","retirement_pending"),"retirement_binding":binding}
	var teams: PackedStringArray=[]
	for id in unit_ids:
		var unit: Node=simulation.call("_resolve_known_unit_for_contract",id) if hex_required else _find_friendly_unit_by_id(id)
		if unit!=null:
			var team:=String(unit.call("get_fireteam_id"))
			if not teams.has(team): teams.append(team)
			if not hex_required and _deployed_unit_ids.has(id):_enqueue_dropship_embark_effect(unit,id,position)
		_transport_state.forget_unit(id)
	for team in teams:
		var local_team_remains := false
		for member in _get_campaign_sortie_units():
			var member_id := String(member.call("get_unit_id"))
			if not unit_ids.has(member_id) and String(member.call("get_fireteam_id")) == team and (_deployed_unit_ids.has(member_id) or _embarked_unit_ids.has(member_id)):
				local_team_remains = true
				break
		if local_team_remains: continue
		_clear_fireteam_runtime_execution_for_post_drop(team)
		for key in _order_plans_by_key.keys():
			if String(key).begins_with(team+"|"): _order_plans_by_key.erase(key)
	_cancel_hex_deployment_sequence(Dictionary(_drop_seq.parallel_by_craft.get(craft_id,{})),"visit_retired")
	_drop_seq.forget_parallel(craft_id)
	_transport_state.forget_landing(craft_id)
	if _drop_seq.craft_id==craft_id: _clear_drop_sequence_context()
	for card: Dictionary in _mission_drop_cards:
		if String(card.get("craft_id",""))==craft_id:
			card.state="ready"; card.has_lz_position=false; card.drop_ship_requested=false
			card.embarked_unit_ids=[]; card.boarded_fireteam_ids=[]; card.queued_fireteam_ids=[]
	if _mission_drop_craft_id==craft_id:
		_mission_drop_state="ready"; _has_lz_position=false; _drop_ship_requested=false; _mission_drop_passenger_count=0
	var post_binding:Dictionary=_location_craft_retirement_binding(craft_id,unit_ids) if hex_required else {}
	var owner_ref:WeakRef=weakref(self)
	if not embarked.is_empty():
		simulation.call("_publish_hex_embarked_actors",embarked)
		var owner=owner_ref.get_ref()
		if not is_instance_valid(owner) or owner.is_queued_for_deletion():return {"ok":false,"status":"stale","reason":"retirement_view_removed","historical_committed":true,"retirement_binding":binding}
		if not owner._location_craft_retirement_current(craft_id,unit_ids,post_binding):return {"ok":false,"status":"stale","reason":"retirement_context_changed","historical_committed":true,"retirement_binding":binding}
		owner._refresh_world_overlays()
	else:_refresh_world_overlays()
	var owner=owner_ref.get_ref()
	if hex_required and (not is_instance_valid(owner) or owner.is_queued_for_deletion() or not owner._location_craft_retirement_current(craft_id,unit_ids,post_binding)):return {"ok":false,"status":"stale","reason":"retirement_context_changed","historical_committed":true,"retirement_binding":binding}
	return {"ok":true,"status":"committed"}
```

## 40. retire_polisa_service_ship · writer (Basiszeilen 40623-40668)

alt:
```gdscript
func retire_polisa_service_ship(craft_id: String, person_id: String, disembark_receipt: Dictionary) -> Dictionary:
	var previous: Dictionary = _station_ledger().get_receipt("retirement", craft_id)
	if not previous.is_empty():
		return previous.duplicate(true) if verify_polisa_service_retirement(person_id, craft_id, previous) else {"ok":false,"reason":"service_retirement_stale"}
	var simulation: Node = get_node_or_null("../SimulationRoot")
	var setup: Node = get_node_or_null("../MissionSetup")
	if simulation == null or not simulation.has_method("get_hex_unit_state") or setup == null or not setup.has_method("retire_polisa_service_actors"): return {"ok":false,"reason":"service_ground_unavailable"}
	var pending: Dictionary = _station_ledger().get_pending("retirement", craft_id)
	if pending.is_empty():
		if not verify_polisa_service_arrival("disembark_polisa", person_id, craft_id, disembark_receipt): return {"ok":false,"reason":"service_disembark_unverified"}
		var pilot_id := ""
		for id in disembark_receipt.actor_ids:
			var actor: Node = _get_campaign_sortie_unit(String(id))
			if not is_instance_valid(actor) or bool(actor.get_meta("dropship_embarked", false)) or Dictionary(simulation.call("get_hex_unit_state", id)).is_empty(): return {"ok":false,"reason":"service_crew_not_on_station"}
			if String(id).begins_with("station_shuttle_pilot_"): pilot_id = String(id)
		if pilot_id.is_empty(): return {"ok":false,"reason":"service_pilot_missing"}
		pending = {"person_id":person_id,"pilot_id":pilot_id,"person_actor_id":int(disembark_receipt.actor_ids.get(person_id, 0)),"disembark_receipt":disembark_receipt.duplicate(true)}
		_station_ledger().set_pending("retirement", craft_id, pending)
	elif pending.person_id != person_id or pending.disembark_receipt != disembark_receipt:
		return {"ok":false,"reason":"service_retirement_conflict"}
	var person: Node = _get_campaign_sortie_unit(person_id)
	if not is_instance_valid(person) or person.get_instance_id() != int(pending.person_actor_id) or bool(person.get_meta("dropship_embarked", false)) or Dictionary(simulation.call("get_hex_unit_state", person_id)).is_empty(): return {"ok":false,"reason":"service_person_changed"}
	var removed: Dictionary = setup.call("retire_polisa_service_actors", PackedStringArray([String(pending.pilot_id)]))
	if not removed.get("ok", false): return removed
	if is_instance_valid(_get_campaign_sortie_unit(String(pending.pilot_id))) or not Dictionary(simulation.call("get_hex_unit_state", pending.pilot_id)).is_empty(): return {"ok":false,"reason":"service_pilot_cleanup_pending"}
	var visits: Dictionary = Dictionary(get_parent().get_meta("singleplayer_visit_identities", {})).duplicate(true)
	var visit: Dictionary = visits.get(craft_id, {})
	if String(visit.get("origin_kind", "")) != "station_service" or not Array(visit.get("unit_ids", [])).has(person_id): return {"ok":false,"reason":"invalid_service_visit"}
	var residents: Dictionary = Dictionary(get_parent().get_meta("singleplayer_station_personnel", {})).duplicate()
	residents[person_id] = true
	visits.erase(craft_id)
	get_parent().set_meta("singleplayer_station_personnel", residents)
	get_parent().set_meta("singleplayer_visit_identities", visits)
	_parallel_drop_sequences_by_craft.erase(craft_id)
	_transport_state.forget_landing(craft_id)
	if _drop_sequence_craft_id == craft_id: _clear_drop_sequence_context()
	_mission_drop_cards = _mission_drop_cards.filter(func(card): return String(Dictionary(card).get("craft_id", "")) != craft_id)
	if _mission_drop_craft_id == craft_id:
		_mission_drop_craft_id = ""
		_mission_drop_state = "ready"
		_has_lz_position = false
	var receipt := {"ok":true,"kind":"shuttle_retired_polisa","craft_id":craft_id,"person_id":person_id,"controller_id":get_instance_id(),"actor_ids":{person_id:int(pending.person_actor_id)}}
	_station_ledger().put_receipt("retirement", craft_id, receipt.duplicate(true))
	_station_ledger().clear_pending("retirement", craft_id)
	finalize_station_craft_update()
	return receipt
```
neu:
```gdscript
func retire_polisa_service_ship(craft_id: String, person_id: String, disembark_receipt: Dictionary) -> Dictionary:
	var previous: Dictionary = _station_ledger().get_receipt("retirement", craft_id)
	if not previous.is_empty():
		return previous.duplicate(true) if verify_polisa_service_retirement(person_id, craft_id, previous) else {"ok":false,"reason":"service_retirement_stale"}
	var simulation: Node = get_node_or_null("../SimulationRoot")
	var setup: Node = get_node_or_null("../MissionSetup")
	if simulation == null or not simulation.has_method("get_hex_unit_state") or setup == null or not setup.has_method("retire_polisa_service_actors"): return {"ok":false,"reason":"service_ground_unavailable"}
	var pending: Dictionary = _station_ledger().get_pending("retirement", craft_id)
	if pending.is_empty():
		if not verify_polisa_service_arrival("disembark_polisa", person_id, craft_id, disembark_receipt): return {"ok":false,"reason":"service_disembark_unverified"}
		var pilot_id := ""
		for id in disembark_receipt.actor_ids:
			var actor: Node = _get_campaign_sortie_unit(String(id))
			if not is_instance_valid(actor) or bool(actor.get_meta("dropship_embarked", false)) or Dictionary(simulation.call("get_hex_unit_state", id)).is_empty(): return {"ok":false,"reason":"service_crew_not_on_station"}
			if String(id).begins_with("station_shuttle_pilot_"): pilot_id = String(id)
		if pilot_id.is_empty(): return {"ok":false,"reason":"service_pilot_missing"}
		pending = {"person_id":person_id,"pilot_id":pilot_id,"person_actor_id":int(disembark_receipt.actor_ids.get(person_id, 0)),"disembark_receipt":disembark_receipt.duplicate(true)}
		_station_ledger().set_pending("retirement", craft_id, pending)
	elif pending.person_id != person_id or pending.disembark_receipt != disembark_receipt:
		return {"ok":false,"reason":"service_retirement_conflict"}
	var person: Node = _get_campaign_sortie_unit(person_id)
	if not is_instance_valid(person) or person.get_instance_id() != int(pending.person_actor_id) or bool(person.get_meta("dropship_embarked", false)) or Dictionary(simulation.call("get_hex_unit_state", person_id)).is_empty(): return {"ok":false,"reason":"service_person_changed"}
	var removed: Dictionary = setup.call("retire_polisa_service_actors", PackedStringArray([String(pending.pilot_id)]))
	if not removed.get("ok", false): return removed
	if is_instance_valid(_get_campaign_sortie_unit(String(pending.pilot_id))) or not Dictionary(simulation.call("get_hex_unit_state", pending.pilot_id)).is_empty(): return {"ok":false,"reason":"service_pilot_cleanup_pending"}
	var visits: Dictionary = Dictionary(get_parent().get_meta("singleplayer_visit_identities", {})).duplicate(true)
	var visit: Dictionary = visits.get(craft_id, {})
	if String(visit.get("origin_kind", "")) != "station_service" or not Array(visit.get("unit_ids", [])).has(person_id): return {"ok":false,"reason":"invalid_service_visit"}
	var residents: Dictionary = Dictionary(get_parent().get_meta("singleplayer_station_personnel", {})).duplicate()
	residents[person_id] = true
	visits.erase(craft_id)
	get_parent().set_meta("singleplayer_station_personnel", residents)
	get_parent().set_meta("singleplayer_visit_identities", visits)
	_drop_seq.forget_parallel(craft_id)
	_transport_state.forget_landing(craft_id)
	if _drop_seq.craft_id == craft_id: _clear_drop_sequence_context()
	_mission_drop_cards = _mission_drop_cards.filter(func(card): return String(Dictionary(card).get("craft_id", "")) != craft_id)
	if _mission_drop_craft_id == craft_id:
		_mission_drop_craft_id = ""
		_mission_drop_state = "ready"
		_has_lz_position = false
	var receipt := {"ok":true,"kind":"shuttle_retired_polisa","craft_id":craft_id,"person_id":person_id,"controller_id":get_instance_id(),"actor_ids":{person_id:int(pending.person_actor_id)}}
	_station_ledger().put_receipt("retirement", craft_id, receipt.duplicate(true))
	_station_ledger().clear_pending("retirement", craft_id)
	finalize_station_craft_update()
	return receipt
```

## 41. retire_polisa_service_after_home · writer (Basiszeilen 40681-40719)

alt:
```gdscript
func retire_polisa_service_after_home(craft_id: String, person_id: String, owner: RefCounted, base: Node) -> Dictionary:
	var previous: Dictionary = _station_ledger().get_receipt("home_cleanup", craft_id)
	if not previous.is_empty(): return previous.duplicate(true) if verify_polisa_service_home_cleanup(person_id, craft_id, previous) else {"ok":false,"reason":"service_cleanup_stale"}
	if owner == null or not owner.has_method("get_snapshot") or not is_instance_valid(base) or not base.has_method("get_shuttle_person_status"): return {"ok":false,"reason":"service_home_owner_unavailable"}
	var state: Dictionary = owner.call("get_snapshot")
	var home_status: Dictionary = base.call("get_shuttle_person_status", person_id)
	if state.get("phase") != "settled" or state.get("craft_id") != craft_id or state.get("person_id") != person_id or home_status.get("ok") != true: return {"ok":false,"reason":"service_home_not_confirmed"}
	var setup: Node = get_node_or_null("../MissionSetup")
	var simulation: Node = get_node_or_null("../SimulationRoot")
	if setup == null or simulation == null or not setup.has_method("retire_polisa_service_actors") or not simulation.has_method("get_hex_unit_state"): return {"ok":false,"reason":"service_cleanup_unavailable"}
	var pending: Dictionary = _station_ledger().get_pending("home_cleanup", craft_id)
	if pending.is_empty():
		var departure: Dictionary = get_polisa_service_departure(craft_id)
		if not verify_polisa_service_departure(person_id, craft_id, departure): return {"ok":false,"reason":"service_departure_unverified"}
		pending = {"person_id":person_id,"pilot_id":String(departure.get("pilot_id", ""))}
		if String(pending.pilot_id).is_empty(): return {"ok":false,"reason":"service_pilot_missing"}
		_station_ledger().set_pending("home_cleanup", craft_id, pending)
	elif pending.person_id != person_id: return {"ok":false,"reason":"service_cleanup_conflict"}
	var ids := PackedStringArray([person_id, String(pending.pilot_id)])
	var removed: Dictionary = setup.call("retire_polisa_service_actors", ids)
	if not removed.get("ok", false): return removed
	for id: String in ids:
		if is_instance_valid(_get_campaign_sortie_unit(id)) or not Dictionary(simulation.call("get_hex_unit_state", id)).is_empty(): return {"ok":false,"reason":"service_cleanup_pending"}
	var visits: Dictionary = Dictionary(get_parent().get_meta("singleplayer_visit_identities", {})).duplicate(true)
	visits.erase(craft_id)
	get_parent().set_meta("singleplayer_visit_identities", visits)
	_parallel_drop_sequences_by_craft.erase(craft_id)
	_transport_state.forget_landing(craft_id)
	_transport_state.forget_embarked(person_id); _transport_state.forget_embarked(String(pending.pilot_id))
	_transport_state.forget_deployed(person_id); _transport_state.forget_deployed(String(pending.pilot_id))
	if _drop_sequence_craft_id == craft_id: _clear_drop_sequence_context()
	_mission_drop_cards = _mission_drop_cards.filter(func(card): return String(Dictionary(card).get("craft_id", "")) != craft_id)
	if _mission_drop_craft_id == craft_id:
		_mission_drop_craft_id = ""; _mission_drop_state = "ready"; _has_lz_position = false
	var result := {"ok":true,"kind":"service_home_cleanup","craft_id":craft_id,"person_id":person_id,"pilot_id":String(pending.pilot_id),"controller_id":get_instance_id()}
	_station_ledger().put_receipt("home_cleanup", craft_id, result.duplicate(true))
	_station_ledger().clear_pending("home_cleanup", craft_id)
	finalize_station_craft_update()
	return result
```
neu:
```gdscript
func retire_polisa_service_after_home(craft_id: String, person_id: String, owner: RefCounted, base: Node) -> Dictionary:
	var previous: Dictionary = _station_ledger().get_receipt("home_cleanup", craft_id)
	if not previous.is_empty(): return previous.duplicate(true) if verify_polisa_service_home_cleanup(person_id, craft_id, previous) else {"ok":false,"reason":"service_cleanup_stale"}
	if owner == null or not owner.has_method("get_snapshot") or not is_instance_valid(base) or not base.has_method("get_shuttle_person_status"): return {"ok":false,"reason":"service_home_owner_unavailable"}
	var state: Dictionary = owner.call("get_snapshot")
	var home_status: Dictionary = base.call("get_shuttle_person_status", person_id)
	if state.get("phase") != "settled" or state.get("craft_id") != craft_id or state.get("person_id") != person_id or home_status.get("ok") != true: return {"ok":false,"reason":"service_home_not_confirmed"}
	var setup: Node = get_node_or_null("../MissionSetup")
	var simulation: Node = get_node_or_null("../SimulationRoot")
	if setup == null or simulation == null or not setup.has_method("retire_polisa_service_actors") or not simulation.has_method("get_hex_unit_state"): return {"ok":false,"reason":"service_cleanup_unavailable"}
	var pending: Dictionary = _station_ledger().get_pending("home_cleanup", craft_id)
	if pending.is_empty():
		var departure: Dictionary = get_polisa_service_departure(craft_id)
		if not verify_polisa_service_departure(person_id, craft_id, departure): return {"ok":false,"reason":"service_departure_unverified"}
		pending = {"person_id":person_id,"pilot_id":String(departure.get("pilot_id", ""))}
		if String(pending.pilot_id).is_empty(): return {"ok":false,"reason":"service_pilot_missing"}
		_station_ledger().set_pending("home_cleanup", craft_id, pending)
	elif pending.person_id != person_id: return {"ok":false,"reason":"service_cleanup_conflict"}
	var ids := PackedStringArray([person_id, String(pending.pilot_id)])
	var removed: Dictionary = setup.call("retire_polisa_service_actors", ids)
	if not removed.get("ok", false): return removed
	for id: String in ids:
		if is_instance_valid(_get_campaign_sortie_unit(id)) or not Dictionary(simulation.call("get_hex_unit_state", id)).is_empty(): return {"ok":false,"reason":"service_cleanup_pending"}
	var visits: Dictionary = Dictionary(get_parent().get_meta("singleplayer_visit_identities", {})).duplicate(true)
	visits.erase(craft_id)
	get_parent().set_meta("singleplayer_visit_identities", visits)
	_drop_seq.forget_parallel(craft_id)
	_transport_state.forget_landing(craft_id)
	_transport_state.forget_embarked(person_id); _transport_state.forget_embarked(String(pending.pilot_id))
	_transport_state.forget_deployed(person_id); _transport_state.forget_deployed(String(pending.pilot_id))
	if _drop_seq.craft_id == craft_id: _clear_drop_sequence_context()
	_mission_drop_cards = _mission_drop_cards.filter(func(card): return String(Dictionary(card).get("craft_id", "")) != craft_id)
	if _mission_drop_craft_id == craft_id:
		_mission_drop_craft_id = ""; _mission_drop_state = "ready"; _has_lz_position = false
	var result := {"ok":true,"kind":"service_home_cleanup","craft_id":craft_id,"person_id":person_id,"pilot_id":String(pending.pilot_id),"controller_id":get_instance_id()}
	_station_ledger().put_receipt("home_cleanup", craft_id, result.duplicate(true))
	_station_ledger().clear_pending("home_cleanup", craft_id)
	finalize_station_craft_update()
	return result
```

## 42. begin_polisa_service_return_landing · writer (Basiszeilen 40729-40762)

alt:
```gdscript
func begin_polisa_service_return_landing(craft_id: String, person_id: String, owner: RefCounted) -> Dictionary:
	if owner == null or not owner.has_method("get_snapshot"): return {"ok":false,"reason":"service_owner_unavailable"}
	var travel: Dictionary = owner.call("get_snapshot")
	if travel.get("phase") != "station_landing_required" or travel.get("craft_id") != craft_id or travel.get("person_id") != person_id: return {"ok":false,"reason":"service_not_at_station_orbit"}
	var departure: Dictionary = get_polisa_service_departure(craft_id)
	if not verify_polisa_service_departure(person_id, craft_id, departure): return {"ok":false,"reason":"service_crew_binding_changed"}
	var existing: Dictionary = _parallel_drop_sequences_by_craft.get(craft_id, {})
	if not existing.is_empty() and _is_drop_sequence_dict_active(existing):
		return {"ok":true,"pending":true,"replayed":true} if bool(existing.get("service_reentry", false)) else {"ok":false,"reason":"station_craft_already_present"}
	var visit: Dictionary = Dictionary(get_parent().get_meta("singleplayer_visit_identities", {})).get(craft_id, {})
	var crew := PackedStringArray(visit.get("unit_ids", []))
	if String(visit.get("origin_kind", "")) != "station_service" or crew.size() != 2 or not crew.has(person_id): return {"ok":false,"reason":"invalid_service_visit"}
	var pilot_id := String(departure.get("pilot_id", ""))
	var pilot: Node = _get_campaign_sortie_unit(pilot_id)
	var person: Node = _get_campaign_sortie_unit(person_id)
	if not is_instance_valid(pilot) or not is_instance_valid(person): return {"ok":false,"reason":"service_crew_unavailable"}
	var craft := {"craft_id":craft_id,"model_id":"cutlass","craft_type":"dropship","display_name":"Polisa Shuttle","crew_capacity":8,"seat_capacity":8}
	var admission: Dictionary = preview_station_craft_admission(craft, "", true)
	if not admission.get("ok", false): return admission
	var sequence: Dictionary = POLISA_CRAFT.parked_sequence(craft, admission)
	sequence["phase"] = DROP_SEQUENCE_INBOUND
	sequence["position"] = _get_drop_staging_position_for_lz(admission.position, "NW")
	sequence["units"] = [pilot, person]
	sequence["embarked_unit_ids"] = {pilot_id:true, person_id:true}
	sequence["service_reentry"] = true
	_parallel_drop_sequences_by_craft[craft_id] = sequence
	_transport_state.set_landing(craft_id, {"ok":true,"requested_lz_position":admission.position,"resolved_lz_position":admission.position,"station_pad_id":String(admission.pad_id),"ground_body_profile":Dictionary(admission.get("ground_body_profile", {})).duplicate(true)})
	_transport_state.note_embarked(pilot_id)
	_transport_state.note_embarked(person_id)
	_update_mission_dropship_card_fields(craft_id, _build_drop_sequence_card_fields(sequence))
	_store_selected_mission_dropship_plan()
	_emit_planning_state_changed()
	_refresh_world_overlays()
	return {"ok":true,"pending":true,"pad_id":String(admission.pad_id)}
```
neu:
```gdscript
func begin_polisa_service_return_landing(craft_id: String, person_id: String, owner: RefCounted) -> Dictionary:
	if owner == null or not owner.has_method("get_snapshot"): return {"ok":false,"reason":"service_owner_unavailable"}
	var travel: Dictionary = owner.call("get_snapshot")
	if travel.get("phase") != "station_landing_required" or travel.get("craft_id") != craft_id or travel.get("person_id") != person_id: return {"ok":false,"reason":"service_not_at_station_orbit"}
	var departure: Dictionary = get_polisa_service_departure(craft_id)
	if not verify_polisa_service_departure(person_id, craft_id, departure): return {"ok":false,"reason":"service_crew_binding_changed"}
	var existing: Dictionary = _drop_seq.parallel_by_craft.get(craft_id, {})
	if not existing.is_empty() and _is_drop_sequence_dict_active(existing):
		return {"ok":true,"pending":true,"replayed":true} if bool(existing.get("service_reentry", false)) else {"ok":false,"reason":"station_craft_already_present"}
	var visit: Dictionary = Dictionary(get_parent().get_meta("singleplayer_visit_identities", {})).get(craft_id, {})
	var crew := PackedStringArray(visit.get("unit_ids", []))
	if String(visit.get("origin_kind", "")) != "station_service" or crew.size() != 2 or not crew.has(person_id): return {"ok":false,"reason":"invalid_service_visit"}
	var pilot_id := String(departure.get("pilot_id", ""))
	var pilot: Node = _get_campaign_sortie_unit(pilot_id)
	var person: Node = _get_campaign_sortie_unit(person_id)
	if not is_instance_valid(pilot) or not is_instance_valid(person): return {"ok":false,"reason":"service_crew_unavailable"}
	var craft := {"craft_id":craft_id,"model_id":"cutlass","craft_type":"dropship","display_name":"Polisa Shuttle","crew_capacity":8,"seat_capacity":8}
	var admission: Dictionary = preview_station_craft_admission(craft, "", true)
	if not admission.get("ok", false): return admission
	var sequence: Dictionary = POLISA_CRAFT.parked_sequence(craft, admission)
	sequence["phase"] = DROP_SEQUENCE_INBOUND
	sequence["position"] = _get_drop_staging_position_for_lz(admission.position, "NW")
	sequence["units"] = [pilot, person]
	sequence["embarked_unit_ids"] = {pilot_id:true, person_id:true}
	sequence["service_reentry"] = true
	_drop_seq.set_parallel(craft_id, sequence)
	_transport_state.set_landing(craft_id, {"ok":true,"requested_lz_position":admission.position,"resolved_lz_position":admission.position,"station_pad_id":String(admission.pad_id),"ground_body_profile":Dictionary(admission.get("ground_body_profile", {})).duplicate(true)})
	_transport_state.note_embarked(pilot_id)
	_transport_state.note_embarked(person_id)
	_update_mission_dropship_card_fields(craft_id, _build_drop_sequence_card_fields(sequence))
	_store_selected_mission_dropship_plan()
	_emit_planning_state_changed()
	_refresh_world_overlays()
	return {"ok":true,"pending":true,"pad_id":String(admission.pad_id)}
```

## 43. admit_station_craft · writer (Basiszeilen 40814-40833)

alt:
```gdscript
func admit_station_craft(craft: Dictionary, pad_id: String, request_id: String) -> Dictionary:
	if request_id.is_empty(): return {"ok":false,"reason":"request_id_required"}
	var signature := JSON.stringify({"craft":craft,"pad_id":pad_id}, "", true)
	var prior_request: Dictionary = _station_ledger().lookup_request("craft", request_id, signature)
	if prior_request.state == "conflict": return {"ok":false,"reason":"request_id_conflict"}
	if prior_request.state == "replay": return prior_request.result
	var admission := preview_station_craft_admission(craft, pad_id)
	if not bool(admission.get("ok", false)): return admission
	# Everything above is read-only. No signals/await until Flow/Travel/Supply publish.
	var id := String(craft.craft_id)
	var sequence: Dictionary = POLISA_CRAFT.parked_sequence(craft, admission)
	_parallel_drop_sequences_by_craft[id] = sequence
	_transport_state.set_landing(id, {"ok":true,"requested_lz_position":admission.position,"resolved_lz_position":admission.position,"station_pad_id":pad_id,"ground_body_profile":admission.ground_body_profile.duplicate(true)})
	var fields := _build_drop_sequence_card_fields(sequence)
	fields.merge({"model_id":String(craft.model_id),"craft_type":String(craft.get("craft_type", "")),
		"station_pad_id":pad_id,"crew_capacity":int(craft.crew_capacity),"pilot_unit_id":"","payload_source":"homebase_direct"},true)
	_update_mission_dropship_card_fields(id, fields)
	var result := {"ok":true,"craft_id":id,"pad_id":pad_id,"position":admission.position}
	_station_ledger().store_request("craft", request_id, signature, result)
	return result
```
neu:
```gdscript
func admit_station_craft(craft: Dictionary, pad_id: String, request_id: String) -> Dictionary:
	if request_id.is_empty(): return {"ok":false,"reason":"request_id_required"}
	var signature := JSON.stringify({"craft":craft,"pad_id":pad_id}, "", true)
	var prior_request: Dictionary = _station_ledger().lookup_request("craft", request_id, signature)
	if prior_request.state == "conflict": return {"ok":false,"reason":"request_id_conflict"}
	if prior_request.state == "replay": return prior_request.result
	var admission := preview_station_craft_admission(craft, pad_id)
	if not bool(admission.get("ok", false)): return admission
	# Everything above is read-only. No signals/await until Flow/Travel/Supply publish.
	var id := String(craft.craft_id)
	var sequence: Dictionary = POLISA_CRAFT.parked_sequence(craft, admission)
	_drop_seq.set_parallel(id, sequence)
	_transport_state.set_landing(id, {"ok":true,"requested_lz_position":admission.position,"resolved_lz_position":admission.position,"station_pad_id":pad_id,"ground_body_profile":admission.ground_body_profile.duplicate(true)})
	var fields := _build_drop_sequence_card_fields(sequence)
	fields.merge({"model_id":String(craft.model_id),"craft_type":String(craft.get("craft_type", "")),
		"station_pad_id":pad_id,"crew_capacity":int(craft.crew_capacity),"pilot_unit_id":"","payload_source":"homebase_direct"},true)
	_update_mission_dropship_card_fields(id, fields)
	var result := {"ok":true,"craft_id":id,"pad_id":pad_id,"position":admission.position}
	_station_ledger().store_request("craft", request_id, signature, result)
	return result
```

## 44. commit_station_crew_handoff · writer (Basiszeilen 40898-40929)

alt:
```gdscript
func commit_station_crew_handoff(source: String, target: String, unit_ids: PackedStringArray, pilot_id: String, trusted_membership: Dictionary, request_id: String) -> Dictionary:
	if request_id.is_empty(): return {"ok":false,"reason":"request_id_required"}
	var signature := JSON.stringify({"source":source,"target":target,"unit_ids":Array(unit_ids),"pilot_id":pilot_id}, "", true)
	var prior_request: Dictionary = _station_ledger().lookup_request("handoff", request_id, signature)
	if prior_request.state == "conflict": return {"ok":false,"reason":"request_id_conflict"}
	if prior_request.state == "replay": return prior_request.result
	var result := preview_station_crew_handoff(source,target,unit_ids,pilot_id,trusted_membership)
	if not bool(result.get("ok",false)): return result
	# Local membership only. Flow commits visits/global pilot mapping before finalize.
	for id in [source,target]:
		var card := _find_raw_mission_dropship_card_entry(id)
		var ids := PackedStringArray(trusted_membership.get(id, []))
		for unit_id in unit_ids:
			if id == source: ids.erase(unit_id)
			elif not ids.has(unit_id): ids.append(unit_id)
		var actors: Array = []
		for unit_id in ids:
			var actor = _get_campaign_sortie_unit(unit_id)
			if actor != null: actors.append(actor)
		if _is_active_drop_sequence_for_craft(id): _drop_sequence_units = actors
		elif _parallel_drop_sequences_by_craft.has(id): _parallel_drop_sequences_by_craft[id]["units"] = actors
		var old_pilot := String(card.get("pilot_unit_id", ""))
		var new_pilot := pilot_id if id == target else ("" if unit_ids.has(old_pilot) else old_pilot)
		var pilot = _get_campaign_sortie_unit(new_pilot)
		_update_mission_dropship_card_fields(id,{"pilot_unit_id":new_pilot,"pilot_display_name":String(pilot.call("get_display_name")) if pilot != null else "","pilot_portrait_path":String(pilot.call("get_portrait_path")) if pilot != null else "","pilot_text":"Pilot: " + String(pilot.call("get_display_name")) if pilot != null else "Pilot fehlt"})
		if id == _mission_drop_craft_id:
			_mission_drop_pilot_unit_id = new_pilot
			_mission_drop_pilot_display_name = String(pilot.call("get_display_name")) if pilot != null else ""
			_mission_drop_pilot_portrait_path = String(pilot.call("get_portrait_path")) if pilot != null else ""
			_mission_drop_pilot_text = "Pilot: " + _mission_drop_pilot_display_name if pilot != null else "Pilot fehlt"
	_station_ledger().store_request("handoff", request_id, signature, result)
	return result
```
neu:
```gdscript
func commit_station_crew_handoff(source: String, target: String, unit_ids: PackedStringArray, pilot_id: String, trusted_membership: Dictionary, request_id: String) -> Dictionary:
	if request_id.is_empty(): return {"ok":false,"reason":"request_id_required"}
	var signature := JSON.stringify({"source":source,"target":target,"unit_ids":Array(unit_ids),"pilot_id":pilot_id}, "", true)
	var prior_request: Dictionary = _station_ledger().lookup_request("handoff", request_id, signature)
	if prior_request.state == "conflict": return {"ok":false,"reason":"request_id_conflict"}
	if prior_request.state == "replay": return prior_request.result
	var result := preview_station_crew_handoff(source,target,unit_ids,pilot_id,trusted_membership)
	if not bool(result.get("ok",false)): return result
	# Local membership only. Flow commits visits/global pilot mapping before finalize.
	for id in [source,target]:
		var card := _find_raw_mission_dropship_card_entry(id)
		var ids := PackedStringArray(trusted_membership.get(id, []))
		for unit_id in unit_ids:
			if id == source: ids.erase(unit_id)
			elif not ids.has(unit_id): ids.append(unit_id)
		var actors: Array = []
		for unit_id in ids:
			var actor = _get_campaign_sortie_unit(unit_id)
			if actor != null: actors.append(actor)
		if _is_active_drop_sequence_for_craft(id): _drop_seq.set_units(actors)
		elif _drop_seq.parallel_by_craft.has(id): _drop_seq.set_parallel_field(id, "units", actors)
		var old_pilot := String(card.get("pilot_unit_id", ""))
		var new_pilot := pilot_id if id == target else ("" if unit_ids.has(old_pilot) else old_pilot)
		var pilot = _get_campaign_sortie_unit(new_pilot)
		_update_mission_dropship_card_fields(id,{"pilot_unit_id":new_pilot,"pilot_display_name":String(pilot.call("get_display_name")) if pilot != null else "","pilot_portrait_path":String(pilot.call("get_portrait_path")) if pilot != null else "","pilot_text":"Pilot: " + String(pilot.call("get_display_name")) if pilot != null else "Pilot fehlt"})
		if id == _mission_drop_craft_id:
			_mission_drop_pilot_unit_id = new_pilot
			_mission_drop_pilot_display_name = String(pilot.call("get_display_name")) if pilot != null else ""
			_mission_drop_pilot_portrait_path = String(pilot.call("get_portrait_path")) if pilot != null else ""
			_mission_drop_pilot_text = "Pilot: " + _mission_drop_pilot_display_name if pilot != null else "Pilot fehlt"
	_station_ledger().store_request("handoff", request_id, signature, result)
	return result
```

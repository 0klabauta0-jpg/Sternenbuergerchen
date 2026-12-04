extends RefCounted
## Gegner vor dem ersten Feindkontakt (docs/tasks/GEFECHTS_SAVE_FORTSETZEN_2026_12_04.md).
## Lesende Pruefung ohne eigenen Zustand; sie besitzt nichts und schreibt nichts. Ein Einsatz mit szenariogebundenen
## Gegnern ist nur speicherbar, solange eine frische Einsatzszene aus demselben Szenario genau dieselben Gegner aufbaut
## und alles Weitere aus den vorhandenen Bloecken kommt:
## - Wellen: genau eine Welle ohne Startverzoegerung, bereits gestartet. Der EnemyWaveController startet sie dann schon
##   beim Aufbau (initialize_enemy_units), also auch in der verdeckten Szene des Fortsetzens. Vorlagen-Gegner der Szene
##   jenseits dieser Welle (z. B. enemy_echo bei units_per_wave 1) aktiviert wave_count nie; sie bleiben unregistriert.
## - Kampfgedaechtnis des CombatLoopDriver, Munition und Akteurskontakt im Anfangszustand: kein Schuss, keine
##   Erkennung, kein Kontakt. Was eine frische Szene ebenfalls leer beginnt, muss hier leer sein.
## - Lage, Gesundheit, Zustand und Befehl der Gegner kommen wie bei der Crew aus Akteur- und Bodenblock.
## Sicherheits- und Taktiklagen der Gegnergruppen (_enemy_security_states_by_group_id,
## _enemy_team_tactics_states_by_group_id) sind Projektionen aus Lage, Taktik und Gelaende und werden im naechsten
## Takt neu gebildet; sie sind keine eigene Wahrheit und werden nicht gespeichert.
const SCHEMA := "mission_enemy_precontact.v1"
## Felder des CombatLoopDriver, die nur durch Erkennung, Kontakt, Schuss, Treffer oder Ausfall gefuellt werden.
const MEMORY_FIELDS := [
	"_detection_progress", "_last_contact", "_last_contact_pair", "_attack_contact_ids", "_recent_fire_events",
	"_combat_outcome_by_fire_event_id", "_recent_hit_tick_by_shooter_and_group", "_recent_shot_tick_by_shooter_and_group",
	"_recent_incoming_fire_tick_by_fireteam", "_enemy_reposition_ready_at_tick", "_enemy_limbo_cover_ready_at_tick",
	"_enemy_limbo_behavior_decisions", "_enemy_patrol_contact_locked", "_ammo_switch_ready_tick", "_ammo_fully_empty_ids",
	"_ammo_slot2_ids", "_suppression_overwatch_slot_by_unit_id", "_suppression_ignored_by_key", "_bounty_out", "_was_downed_unit_ids",
	"_queued_bleedout_by_unit_id",
]
## Nicht darunter: _suppression_slot_count_by_unit_id zaehlt jede faellige Schussgelegenheit ab Einsatzbeginn, auch ohne
## Kontakt. Er wirkt nur bei aktiver Unterdrueckung (suppression_math.fire_slot_allowed mit Stufe 0 ist immer frei) und
## wird wie bei jedem Zwischenstand beim Wiederherstellen geleert (reset_suppression). Verlangt wird deshalb, dass
## keine Unterdrueckung aktiv ist.

## Ergebnis {"ok":true,"enemy_ids":[...],"team_id":...}; ohne fremde Akteure sind enemy_ids leer und es wird nichts
## weiter geprueft (der bisherige gegnerfreie Einsatz bleibt unveraendert). Ablehnungsgruende:
## mission_combat_unsupported (Akteur ohne Szenariobindung), mission_enemy_unsupported (Wellen nicht beim Aufbau
## reproduzierbar), mission_enemy_contact_unsupported (Kontakt, Erkennung oder Schuss hat stattgefunden).
static func classify(sim: Node, driver: Node) -> Dictionary:
	if not is_instance_valid(sim) or not is_instance_valid(driver) or not sim.has_method("get_unit_registry"): return _reject("mission_combat_unsupported")
	var registry: Node = sim.get_unit_registry()
	var friendly: Variant = driver.get("friendly_team_id")
	if not is_instance_valid(registry): return _reject("mission_combat_unsupported")
	var extra: Array = []
	for actor in registry.get_all_units():
		if not is_instance_valid(actor) or not actor is Node or actor.is_queued_for_deletion() or not actor.has_method("get_team_id"): return _reject("mission_combat_unsupported")
		if String(actor.call("get_team_id")) != String(friendly): extra.append(actor)
	if extra.is_empty(): return {"ok":true, "enemy_ids":[], "team_id":""}
	if not friendly is String or String(friendly).is_empty(): return _reject("mission_combat_unsupported")
	if not driver.has_method("_get_enemy_wave_controller"): return _reject("mission_combat_unsupported")
	var waves: Variant = driver.call("_get_enemy_wave_controller")
	if not is_instance_valid(waves) or not waves is Node or waves.is_queued_for_deletion(): return _reject("mission_combat_unsupported")
	var enemies: Variant = waves.get("_enemy_units")
	if not enemies is Array or enemies.is_empty(): return _reject("mission_combat_unsupported")
	var team := ""
	for actor in extra:
		var actor_team := String(actor.call("get_team_id"))
		if not enemies.has(actor) or actor_team.is_empty() or actor_team != actor_team.strip_edges() or (not team.is_empty() and actor_team != team): return _reject("mission_combat_unsupported")
		team = actor_team
	if bool(waves.get("preview_mode")) or int(waves.call("get_total_wave_count")) != 1 or not bool(waves.call("are_all_waves_started")) or float(waves.get("first_wave_delay_seconds")) > 0.0: return _reject("mission_enemy_unsupported")
	# Die einzige Welle umfasst die ersten units_per_wave Eintraege. Weitere Eintraege sind Vorlagen-Gegner der Szene, die
	# wave_count nie aktiviert: Sie bleiben unregistriert und unsichtbar und entstehen in der frischen Szene genauso.
	var started: int = mini(maxi(int(waves.get("units_per_wave")), 1), enemies.size())
	var ids: Array = []
	var seen: Array = []
	for index in range(enemies.size()):
		var enemy: Variant = enemies[index]
		if not is_instance_valid(enemy) or not enemy is Node or enemy.is_queued_for_deletion() or not enemy.has_method("get_unit_id") or not enemy.has_method("get_team_id"): return _reject("mission_enemy_unsupported")
		var id: Variant = enemy.call("get_unit_id")
		if not id is String or String(id).is_empty() or seen.has(id): return _reject("mission_enemy_unsupported")
		seen.append(id)
		if index >= started:
			if registry.has_unit(id) or extra.has(enemy): return _reject("mission_enemy_unsupported")
			continue
		if registry.get_unit(id) != enemy or String(enemy.call("get_team_id")) != team: return _reject("mission_enemy_unsupported")
		ids.append(id)
	if ids.size() != extra.size(): return _reject("mission_enemy_unsupported")
	if int(driver.get("_next_fire_event_sequence")) != 1: return _reject("mission_enemy_contact_unsupported")
	for field in MEMORY_FIELDS:
		var value: Variant = driver.get(field)
		if not (value is Dictionary or value is Array) or not value.is_empty(): return _reject("mission_enemy_contact_unsupported")
	var suppression: Variant = driver.get("_suppression_tracker")
	if suppression != null and (not suppression is Object or not suppression.has_method("any_active") or bool(suppression.call("any_active"))): return _reject("mission_enemy_contact_unsupported")
	var ammo: Variant = driver.get("_ammo_state")
	if ammo != null:
		var shots: Variant = ammo.get("_shots")
		if not shots is Dictionary or not shots.is_empty(): return _reject("mission_enemy_contact_unsupported")
	for actor in registry.get_all_units():
		if bool(actor.get("_contact_active")) or not String(actor.get("_contact_target_id")).is_empty(): return _reject("mission_enemy_contact_unsupported")
	ids.sort()
	return {"ok":true, "enemy_ids":ids, "team_id":team}

## Gegnerblock des Einsatzstands. Er nennt nur Identitaet und Team; Lage und Zustand stehen im Akteur- und Bodenblock.
static func export_block(gate: Dictionary, scenario_id: String) -> Dictionary:
	return {"schema":SCHEMA, "scenario_id":scenario_id, "team_id":String(gate.team_id), "unit_ids":Array(gate.enemy_ids).duplicate()}

## Pruefung des gespeicherten Blocks gegen die frisch aufgebaute Szene (gleiche Gegner, gleiches Team, weiter vor dem Kontakt).
static func validate_block(block: Variant, scenario_id: String, crew_ids: Array, sim: Node, driver: Node) -> Dictionary:
	if not block is Dictionary or block.size() != 4 or block.get("schema") != SCHEMA or block.get("scenario_id") != scenario_id or not block.get("team_id") is String or String(block.team_id).is_empty() or not block.get("unit_ids") is Array or block.unit_ids.is_empty() or block.unit_ids.size() > 64: return _reject("invalid_enemy_checkpoint")
	var sorted: Array = []
	for id in block.unit_ids:
		if not id is String or String(id).is_empty() or sorted.has(id) or crew_ids.has(id): return _reject("invalid_enemy_checkpoint")
		sorted.append(id)
	sorted.sort()
	if sorted != block.unit_ids: return _reject("invalid_enemy_checkpoint")
	var gate := classify(sim, driver)
	if not gate.get("ok", false): return gate
	if gate.enemy_ids != block.unit_ids or gate.team_id != block.team_id: return _reject("mission_scene_enemy_mismatch")
	return {"ok":true}

static func _reject(reason: String) -> Dictionary:
	return {"ok":false, "reason":reason}

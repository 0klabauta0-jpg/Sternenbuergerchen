extends RefCounted
## Gegner vor dem ersten Feindkontakt (docs/tasks/GEFECHTS_SAVE_FORTSETZEN_2026_12_04.md).
## Lesende Pruefung ohne eigenen Zustand; sie besitzt nichts und schreibt nichts. Ein Einsatz mit szenariogebundenen
## Gegnern ist nur speicherbar, solange eine frische Einsatzszene aus demselben Szenario genau dieselben Gegner aufbaut
## und alles Weitere aus den vorhandenen Bloecken kommt:
## - Wellen: genau eine Welle ohne Startverzoegerung, bereits gestartet. Der EnemyWaveController startet sie dann schon
##   beim Aufbau (initialize_enemy_units), also auch in der verdeckten Szene des Fortsetzens. Vorlagen-Gegner der Szene
##   jenseits dieser Welle (z. B. enemy_echo bei units_per_wave 1) aktiviert wave_count nie; sie bleiben unregistriert.
## - Feuerpause (GEFECHTS_SAVE_FEUERPAUSE_2026_12_05): Der CombatLoopDriver besitzt das Kampfgedaechtnis und beantwortet die
##   Frage selbst (get_checkpoint_fire_pause_blocker). Was in der Pause besteht (Kontaktspeicher, Munition, Sperren, Ausweichmerker),
##   traegt der Kampfgedaechtnis-Block (mission_combat_memory_checkpoint.gd); Kontaktmarken der Akteure traegt der Akteurblock.
## - Lage, Gesundheit, Zustand und Befehl der Gegner kommen wie bei der Crew aus Akteur- und Bodenblock.
## Sicherheits- und Taktiklagen der Gegnergruppen (_enemy_security_states_by_group_id,
## _enemy_team_tactics_states_by_group_id) sind Projektionen aus Lage, Taktik und Gelaende und werden im naechsten
## Takt neu gebildet; sie sind keine eigene Wahrheit und werden nicht gespeichert.
const SCHEMA := "mission_enemy_precontact.v1"

## Ergebnis {"ok":true,"enemy_ids":[...],"team_id":...}; ohne fremde Akteure sind enemy_ids leer und es wird nichts
## weiter geprueft (der bisherige gegnerfreie Einsatz bleibt unveraendert). Ablehnungsgruende:
## mission_combat_unsupported (Akteur ohne Szenariobindung), mission_enemy_unsupported (Wellen nicht beim Aufbau
## reproduzierbar), mission_fire_pause_required (Schusswechsel laeuft oder Gegner in Sicht), mission_bleedout_pending (eingereihtes
## Verbluten) und mission_enemy_contact_unsupported (alarmierte Streife), die letzten drei vom Driver.
## require_initial_memory = false nur fuer die frisch aufgebaute Szene beim Fortsetzen: Dort zaehlen Identitaet, Team und Wellen;
## Kampfgedaechtnis aus dem verdeckten Aufbau verwirft der Lebenszyklus-Block beim Veroeffentlichen (reset_checkpoint_combat_memory),
## danach setzt der Kampfgedaechtnis-Block den gespeicherten Stand.
static func classify(sim: Node, driver: Node, require_initial_memory: bool = true) -> Dictionary:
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
	if not driver.has_method("get_checkpoint_fire_pause_blocker") or not driver.has_method("reset_checkpoint_combat_memory") or not driver.has_method("export_checkpoint_combat_memory"): return _reject("mission_combat_unsupported")
	if require_initial_memory:
		var blocker: Variant = driver.call("get_checkpoint_fire_pause_blocker")
		if not blocker is Dictionary or not blocker.get("reason") is String: return _reject("mission_combat_unsupported")
		if not String(blocker.reason).is_empty(): return {"ok":false, "reason":String(blocker.reason), "detail":String(blocker.get("detail", ""))}
	ids.sort()
	return {"ok":true, "enemy_ids":ids, "team_id":team}

## Gegnerblock des Einsatzstands. Er nennt nur Identitaet und Team; Lage und Zustand stehen im Akteur- und Bodenblock.
static func export_block(gate: Dictionary, scenario_id: String) -> Dictionary:
	return {"schema":SCHEMA, "scenario_id":scenario_id, "team_id":String(gate.team_id), "unit_ids":Array(gate.enemy_ids).duplicate()}

## Pruefung des gespeicherten Blocks gegen die frisch aufgebaute Szene (gleiche Gegner, gleiches Team, gleiche Wellen).
static func validate_block(block: Variant, scenario_id: String, crew_ids: Array, sim: Node, driver: Node) -> Dictionary:
	if not block is Dictionary or block.size() != 4 or block.get("schema") != SCHEMA or block.get("scenario_id") != scenario_id or not block.get("team_id") is String or String(block.team_id).is_empty() or not block.get("unit_ids") is Array or block.unit_ids.is_empty() or block.unit_ids.size() > 64: return _reject("invalid_enemy_checkpoint")
	var sorted: Array = []
	for id in block.unit_ids:
		if not id is String or String(id).is_empty() or sorted.has(id) or crew_ids.has(id): return _reject("invalid_enemy_checkpoint")
		sorted.append(id)
	sorted.sort()
	if sorted != block.unit_ids: return _reject("invalid_enemy_checkpoint")
	var gate := classify(sim, driver, false)
	if not gate.get("ok", false): return gate
	if gate.enemy_ids != block.unit_ids or gate.team_id != block.team_id: return _reject("mission_scene_enemy_mismatch")
	return {"ok":true}

static func _reject(reason: String) -> Dictionary:
	return {"ok":false, "reason":reason}

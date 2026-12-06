extends RefCounted
## Bounded orbital encounter, commanded only through SimulationRoot.
## Weltraum P2: Kontaktliste aus der Gegnerstufe (space_tier_catalog) statt fester drei Rollen. Die alten Schluessel
## cutlass_hull/buccaneer_hull/player_hull/enemy/neutral bleiben als abgeleitete Werte im Snapshot (Mission 5, Anzeige).
const TIERS = preload("res://scripts/mission/space_tier_catalog.gd")
var _state: Dictionary = {}
var _combat_owner: RefCounted
var _combat_ids: Dictionary = {}

## ids: {"player": String, "hostile": String|Array, "neutral": String|Array}. Anzahl je Rolle muss der Stufe entsprechen;
## die gebundenen Kennungen ersetzen in Reihenfolge die Kennungen der Kontaktliste.
func bind_combat_owner(owner: RefCounted, ids: Dictionary) -> Dictionary:
	# Called by SimulationRoot after it has admitted the actual encounter ships.
	# No health or faction values are accepted from the UI.
	if _state.is_empty() or _state.phase not in ["combat", "entering"] or _combat_owner != null or owner == null or not ids.has_all(["player", "hostile", "neutral"]): return {"ok":false, "reason":"invalid_encounter"}
	var normalized := normalize_ids(ids)
	if normalized.is_empty() or String(normalized.player) != String(_state.craft_id): return {"ok":false, "reason":"invalid_encounter_actors"}
	if normalized.hostile.size() != get_contact_ids("hostile").size() or normalized.neutral.size() != get_contact_ids("neutral").size() or normalized.hostile.is_empty(): return {"ok":false, "reason":"invalid_encounter_actors"}
	var area := ""
	var roles := [["player", [normalized.player]], ["hostile", normalized.hostile], ["neutral", normalized.neutral]]
	for pair in roles:
		var role: String = pair[0]
		for id: String in pair[1]:
			var actor: RefCounted = owner.get_actor(id)
			var metadata: Dictionary = owner.get_metadata(id)
			var systems: Dictionary = owner.get_ship_systems(id)
			if actor == null or systems.is_empty() or metadata.get("control_domain") != ("enemy" if role == "hostile" else role): return {"ok":false, "reason":"encounter_actor_unavailable"}
			var pose: Dictionary = actor.get_snapshot()
			if pose.get("coordinate_frame") != "local" or pose.get("motion_mode") != "tactical" or String(pose.get("space_area_id", "")).is_empty(): return {"ok":false, "reason":"invalid_encounter_area"}
			if area.is_empty(): area = String(pose.space_area_id)
			elif area != String(pose.space_area_id): return {"ok":false, "reason":"different_area"}
	var player_faction: Variant = owner.get_metadata(String(normalized.player)).get("faction_id")
	for id: String in normalized.hostile:
		if owner.get_metadata(id).get("faction_id") == player_faction: return {"ok":false, "reason":"invalid_factions"}
	_combat_owner = owner
	_combat_ids = normalized
	var hostile_index := 0
	var neutral_index := 0
	for contact: Dictionary in _state.contacts:
		if contact.role == "hostile": contact.id = normalized.hostile[hostile_index]; hostile_index += 1
		else: contact.id = normalized.neutral[neutral_index]; neutral_index += 1
	if not normalized.hostile.has(String(_state.get("target_id", ""))): _state.target_id = normalized.hostile[0]
	_state.phase = "combat"
	return {"ok":true}

## Einheitliche Form {"player":String, "hostile":Array, "neutral":Array}; leer bei doppelten oder leeren Kennungen.
static func normalize_ids(ids: Dictionary) -> Dictionary:
	var result := {"player":String(ids.get("player", "")), "hostile":[], "neutral":[]}
	var seen := {result.player:true}
	if result.player.is_empty(): return {}
	for role in ["hostile", "neutral"]:
		var raw: Variant = ids.get(role)
		var list: Array = [raw] if typeof(raw) == TYPE_STRING else (raw if raw is Array else [])
		for id in list:
			if typeof(id) != TYPE_STRING or String(id).is_empty() or seen.has(id): return {}
			seen[id] = true
			result[role].append(String(id))
	return result

## options: tier_id (Standard notruf = Mission 5), scenario_id (Standard buccaneer_rescue bei notruf).
func start_encounter(craft_id: String, prepare_combat: bool = false, options: Dictionary = {}) -> Dictionary:
	if craft_id.is_empty(): return {"ok":false,"reason":"unknown_craft"}
	if not _state.is_empty() and String(_state.get("phase","")) not in ["aborted","defeat"]:
		return {"ok":false,"reason":"encounter_already_started"}
	var tier_id := String(options.get("tier_id", TIERS.DEFAULT_TIER))
	var tier: Dictionary = TIERS.tier(tier_id)
	if tier.is_empty(): return {"ok":false, "reason":"unknown_tier"}
	_combat_owner = null
	_combat_ids.clear()
	var contacts: Array = []
	for spec: Dictionary in tier.contacts:
		contacts.append({"id":spec.id, "model":spec.model, "role":spec.role, "domain":spec.domain, "faction":spec.faction, "display_name":spec.display_name, "hull":float(spec.fallback_hull), "hull_max":float(spec.fallback_hull), "destroyed":false})
	var scenario := String(options.get("scenario_id", "buccaneer_rescue" if tier_id == TIERS.DEFAULT_TIER else "space_tier_" + tier_id))
	_state = {"phase":"combat", "craft_id":craft_id, "tier_id":tier_id, "scenario_id":scenario, "title":String(tier.get("titel", "")), "steps":Array(tier.steps).duplicate(), "ai":"statisch" if tier_id == TIERS.DEFAULT_TIER else "verfolgen", "contacts":contacts, "target_id":"", "player_hull":240.0, "engaging":false, "seconds":0.0, "resolved":false, "revision":1}
	var hostiles := get_contact_ids("hostile")
	_state.target_id = hostiles[0] if not hostiles.is_empty() else ""
	_refresh_legacy_fields()
	if prepare_combat: _state.phase = "entering"
	return {"ok":true}

func get_snapshot() -> Dictionary:
	return _state.duplicate(true)

func get_contact_ids(role: String) -> Array:
	var ids: Array = []
	for contact: Dictionary in _state.get("contacts", []):
		if contact.role == role: ids.append(String(contact.id))
	return ids

## Nur SimulationRoot: Ziel nach seinem Angriffsbefehl (sichtbarer, lebender Feind) festhalten.
func select_target(target_id: String) -> bool:
	if not _alive_hostile_ids().has(target_id): return false
	_state.target_id = target_id
	return true

func get_contact_specs() -> Array:
	return Array(_state.get("contacts", [])).duplicate(true)

func apply_command(command: Dictionary, context: Dictionary={}) -> Dictionary:
	if String(command.get("contract_category",""))!="campaign_space" or _state.is_empty(): return {"ok":false,"reason":"no_encounter"}
	var op:=String(command.get("operation",""))
	if op=="engage":
		if String(_state.phase)!="combat": return {"ok":false,"reason":"invalid_hostile_target"}
		var requested := String(Dictionary(command.get("payload",{})).get("target_id",""))
		# Ohne Angabe bleibt das vom SimulationRoot gewaehlte lebende Ziel.
		var target := String(_state.target_id) if requested.is_empty() and _alive_hostile_ids().has(String(_state.get("target_id", ""))) else _resolve_target(requested)
		if target.is_empty(): return {"ok":false,"reason":"invalid_hostile_target"}
		_state.target_id = target
		_state.engaging=true
	elif op=="advance":
		if not bool(context.get("runtime_authorized",false)): return {"ok":false,"reason":"untrusted_tick"}
		var dt: Variant=Dictionary(command.get("payload",{})).get("delta_seconds",0)
		if typeof(dt) not in [TYPE_FLOAT,TYPE_INT] or not is_finite(float(dt)) or float(dt)<=0 or float(dt)>1: return {"ok":false,"reason":"invalid_delta"}
		if String(_state.phase)!="combat": return {"ok":true,"changed":false}
		if _combat_owner != null:
			return _advance_bound_combat(float(dt))
		_advance_unbound(float(dt))
	elif op=="rescue":
		if String(_state.phase)!="rescue_ready": return {"ok":false,"reason":"enemy_still_active"}
		_state.phase="victory"
	elif op=="retreat":
		if String(_state.phase) in ["victory","defeat","aborted"]: return {"ok":false,"reason":"encounter_closed"}
		_state.phase="aborted"
	else: return {"ok":false,"reason":"unknown_operation"}
	_state.revision+=1
	return {"ok":true,"snapshot":get_snapshot()}

## Leer = erster lebender Feind. Sonst Kennung eines Feindes oder sein Typ ("cutlass" wie bisher bei Mission 5).
func _resolve_target(requested: String) -> String:
	for contact: Dictionary in _state.contacts:
		if contact.role != "hostile" or bool(contact.destroyed): continue
		if requested.is_empty() or requested == String(contact.id) or requested == String(contact.model): return String(contact.id)
	return ""

## Alter Zweig ohne Kampfbesitzer: deterministischer Schaden. Mit einem Feind und einem Neutralen exakt die Werte von Mission 5.
func _advance_unbound(dt: float) -> void:
	_state.seconds+=dt
	var first := true
	var alive := 0
	for contact: Dictionary in _state.contacts:
		if contact.role == "hostile":
			if float(contact.hull) <= 0.0: continue
			alive += 1
			contact.hull = maxf(0.0, float(contact.hull) - ((26.0 if _state.engaging else 3.0) if first else 3.0) * dt)
			first = false
		else:
			# The neutral is never a player target.
			contact.hull = maxf(0.0, float(contact.hull) - (3.0 if _state.engaging else 9.0) * dt)
	if _state.engaging: _state.player_hull = maxf(0, float(_state.player_hull) - 7.0 * float(alive) * dt)
	_evaluate_phase()

func _advance_bound_combat(delta: float) -> Dictionary:
	var area := ""
	var values := {}
	for id: String in [String(_combat_ids.player)] + Array(_combat_ids.hostile) + Array(_combat_ids.neutral):
		var actor: RefCounted = _combat_owner.get_actor(id)
		var systems: Dictionary = _combat_owner.get_ship_systems(id)
		if actor == null or systems.is_empty() or not systems.get("state", {}).has("hull"): return {"ok":false, "reason":"encounter_actor_unavailable"}
		var pose: Dictionary = actor.get_snapshot()
		if pose.get("coordinate_frame") != "local" or pose.get("motion_mode") != "tactical" or String(pose.get("space_area_id", "")).is_empty(): return {"ok":false, "reason":"invalid_encounter_area"}
		if area.is_empty(): area = String(pose.space_area_id)
		elif area != String(pose.space_area_id): return {"ok":false, "reason":"different_area"}
		values[id] = [float(systems.state.hull), float(systems.state.get("hull_capacity", systems.state.hull))]
	_state.seconds += delta
	_state.player_hull = values[String(_combat_ids.player)][0]
	_state.player_hull_max = values[String(_combat_ids.player)][1]
	for contact: Dictionary in _state.contacts:
		contact.hull = values[String(contact.id)][0]
		contact.hull_max = values[String(contact.id)][1]
	_evaluate_phase()
	_state.revision += 1
	return {"ok":true, "snapshot":get_snapshot()}

func _evaluate_phase() -> void:
	var hostiles_alive := 0
	var neutral_lost := false
	var has_neutral := false
	for contact: Dictionary in _state.contacts:
		contact.destroyed = float(contact.hull) <= 0.0
		if contact.role == "hostile" and not contact.destroyed: hostiles_alive += 1
		if contact.role == "neutral":
			has_neutral = true
			if contact.destroyed: neutral_lost = true
	if hostiles_alive > 0 and String(_state.get("target_id", "")) not in _alive_hostile_ids(): _state.target_id = _resolve_target("")
	_refresh_legacy_fields()
	if neutral_lost or float(_state.player_hull) <= 0.0: _state.phase = "defeat"
	elif hostiles_alive == 0: _state.phase = "rescue_ready" if has_neutral else "victory"

func _alive_hostile_ids() -> Array:
	var ids: Array = []
	for contact: Dictionary in _state.contacts:
		if contact.role == "hostile" and float(contact.hull) > 0.0: ids.append(String(contact.id))
	return ids

## Abgeleitete Altwerte: Rumpfsumme der Feinde/Neutralen und die Anzeigenamen des ersten Kontakts je Rolle.
func _refresh_legacy_fields() -> void:
	var hostile_hull := 0.0
	var neutral_hull := 0.0
	_state.enemy = ""
	_state.neutral = ""
	for contact: Dictionary in _state.contacts:
		if contact.role == "hostile":
			hostile_hull += float(contact.hull)
			if String(_state.enemy).is_empty(): _state.enemy = String(contact.display_name)
		else:
			neutral_hull += float(contact.hull)
			if String(_state.neutral).is_empty(): _state.neutral = String(contact.display_name)
	_state.cutlass_hull = hostile_hull
	_state.buccaneer_hull = neutral_hull

func peek_completed_result() -> Dictionary:
	if _state.is_empty() or bool(_state.resolved) or String(_state.phase) not in ["victory","defeat","aborted"]: return {}
	var victory:=String(_state.phase)=="victory"
	return {"result":String(_state.phase),"scenario_id":String(_state.get("scenario_id","buccaneer_rescue")),"craft_id":String(_state.craft_id),"mission_scenario_runtime_gates":{"all_gates_complete":victory,"completed_step_ids":Array(_state.get("steps", [])).duplicate() if victory else []},"space_encounter":get_snapshot()}

func get_completed_result() -> Dictionary:
	var result := peek_completed_result()
	if result.is_empty(): return {}
	_state.resolved = true
	result.space_encounter = get_snapshot()
	return result

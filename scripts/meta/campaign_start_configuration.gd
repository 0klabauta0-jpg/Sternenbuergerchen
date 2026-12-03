extends RefCounted
## Campaign entry/checkpoint adapter. No writes to the Skirmish roster store.

## Detached handle only; the future writer must keep the campaign lease and
## file versions pinned until after it validates and publishes this candidate.
class PreparedHomeSystems extends RefCounted:
	pass
var _home_systems_preparations:Dictionary={}

const PRESETS = preload("res://scripts/npc/unit_roster_presets.gd")
const STORE = preload("res://scripts/meta/campaign_checkpoint_store.gd")
const ACTIVE_STORE = preload("res://scripts/meta/campaign_active_checkpoint_store.gd")
const CHECKPOINT_LOCK = preload("res://scripts/meta/campaign_checkpoint_lock.gd")
const ATOMIC_WRITER = preload("res://scripts/core/atomic_file_writer.gd")
const PERSONALITIES = preload("res://scripts/meta/personality_catalog.gd")
const BASE_MAP :="res://maps/campaign_intro_base.json"
const HEX_AUTOSAVE_INTERVAL_MSEC := 5 * 60 * 1000
const HEX_AUTOSAVE_RETRY_MSEC := 1000
var entry: Dictionary = {}
var checkpoint: Dictionary = {}
var last_save_signature := ""
var error_message := ""
var campaign_run_id := ""
var active_pending: Dictionary = {}
var active_restore_in_progress := false
var _hex_export_scope := ""
var _hex_export_msec: int = -1
var _hex_failed_scope := ""
var _hex_failed_msec: int = -1
var _hex_failed_result: Dictionary = {}
var _retired_active_sha256 := ""
var _retire_active_on_home_save := false
var _home_checkpoint_version: String = ATOMIC_WRITER.file_version(STORE.DEFAULT_PATH)
var _active_checkpoint_version: String = ATOMIC_WRITER.file_version(ACTIVE_STORE.DEFAULT_PATH)
var _pending_total_loss_version: String = ATOMIC_WRITER.file_version(STORE.PENDING_TOTAL_LOSS_PATH)
var _system_version: int = 2
var _v4_home_version: String = "missing"
var _v4_pending_version: String = "missing"
var _v4_active_version: String = "missing"
var _v4_active_binding: Dictionary = {}
var _v4_home_systems_candidate: Dictionary = {}

func get_system_version() -> int:
	return _system_version

func is_experimental_v4_solo() -> bool:
	return _system_version == 4

func is_home3_active_restore() -> bool:
	return is_experimental_v4_solo() and entry.get("action") == preload("res://scripts/meta/game_start_contract.gd").HOME3_ACTIVE_CONTINUE

func configure(flow: Node, request: Dictionary) -> void:
	entry = request.duplicate(true)
	var action := String(request.get("action", "new"))
	var prepared: Dictionary
	if request.get("system_version") == 4:
		_system_version = 4
		prepared = _prepare_experimental_v4_entry(action)
	else:
		var lease: Dictionary = CHECKPOINT_LOCK.acquire([STORE.DEFAULT_PATH, ACTIVE_STORE.DEFAULT_PATH, STORE.PENDING_TOTAL_LOSS_PATH])
		if not lease.get("ok", false):
			error_message = "Kampagnenstand wird gerade verwendet oder ist gesperrt. Zurück zum Menü."
			return
		prepared = _prepare_checkpoint_entry_locked(flow, action)
		if not prepared.get("retain_lock", false) and not CHECKPOINT_LOCK.release(lease):
			prepared = {"ok":false,"message":"Kampagnen-Sperre konnte nicht freigegeben werden. Zurück zum Menü."}
	if not prepared.get("ok", false):
		error_message = String(prepared.get("message", "Kampagnenstand konnte nicht geladen werden. Zurück zum Menü."))
		return
	campaign_run_id = String(prepared.run_id)
	var roster: Array = Array(checkpoint.get("roster", _initial_roster())).duplicate(true)
	flow.set("_all_team_units", roster)
	flow.set("_available_team_units", roster.duplicate(true))
	flow.set_meta("player_roster_source", "campaign_checkpoint" if not checkpoint.is_empty() else "campaign_new")
	flow.set_meta("player_roster_profile_id", "campaign_introduction")
	flow.set_meta("player_roster_store_path", load("res://scripts/meta/campaign_v4_solo_slot.gd").HOME_PATH if _system_version == 4 else STORE.DEFAULT_PATH)
	var craft_state: Dictionary = Dictionary(checkpoint.get("craft", {}))
	var definition: Dictionary = Dictionary(craft_state.get("definition", flow.call("_build_homebase_aircraft_definition", "dropship", 1))).duplicate(true)
	if checkpoint.is_empty():
		definition["model_id"] = "cutlass" # Authored starter; existing ship identities remain unchanged.
	var craft_id: String = String(definition.get("craft_id", ""))
	var pilot: String = String(craft_state.get("pilot_id", roster[1].unit_id))
	var leader: String = String(roster[0].unit_id)
	var staged_units := PackedStringArray(craft_state.get("staged_unit_ids", [leader]))
	var staged_teams := PackedStringArray(craft_state.get("staged_fireteam_ids", ["ft1"]))
	var fleet: Array = Array(checkpoint.get("fleet",[{"definition":definition,"pilot_id":pilot,"location":"homebase"}])).duplicate(true)
	var fleet_definitions: Array = []
	var pilots: Dictionary = {}
	var locations: Dictionary = {}
	for ship: Dictionary in fleet:
		var ship_id := String(ship.definition.craft_id)
		fleet_definitions.append(ship.definition)
		pilots[ship_id] = String(ship.get("pilot_id",""))
		locations[ship_id] = String(ship.get("location","homebase"))
	# The hidden Active-Continue bootstrap reconstructs the independently saved
	# away-base owner before any scene/world publication or user input is allowed.
	if active_restore_in_progress and active_pending.has("home_hex_tactical"):
		locations[String(active_pending.identity.craft_id)] = "mission"
	flow.set("_homebase_aircraft_definitions", fleet_definitions)
	# LC2e B1: Verlustbelege verlorener Schiffe (alte Staende haben den Schluessel nicht); bei leerer Flotte gibt es kein Bootstrap-Schiff.
	flow.set("_lost_craft_records", Array(checkpoint.get("lost_craft", [])).duplicate(true))
	if fleet_definitions.is_empty(): craft_id = ""
	flow.set("_assigned_aircraft_pilot_by_craft", pilots)
	flow.set("_aircraft_location_by_craft", locations)
	flow.set("_homebase_staged_unit_ids", staged_units)
	flow.set("_homebase_staged_fireteam_ids", staged_teams)
	flow.set("_selected_unit_ids", staged_units.duplicate())
	flow.set("_selected_fireteam_ids", staged_teams.duplicate())
	flow.set("_selected_aircraft_cargo_by_craft", Dictionary(craft_state.get("selected_cargo", {})).duplicate(true))
	flow.set("_loaded_aircraft_cargo_by_craft", Dictionary(craft_state.get("loaded_cargo", {})).duplicate(true))
	flow.set_meta("singleplayer_bootstrap_craft_id", craft_id)
	flow.set_meta("singleplayer_bootstrap_fireteam_id", String(staged_teams[0]) if not staged_teams.is_empty() else "")
	flow.set_meta("singleplayer_bootstrap_enabled", true)
	var fob: Node = flow.call("_get_fob_screen")
	var default_armor := "suit" if checkpoint.is_empty() else "light"
	# Neue Kampagne: nur Raumanzug, keine Waffen (der Spieler rüstet selbst aus dem Basislager aus). Alte Stände behalten ihren Standard.
	var default_weapon_1 := "none" if checkpoint.is_empty() else "pistol"
	var default_weapon_2 := "none" if checkpoint.is_empty() else "medictool"
	var definitions: Array = Array(craft_state.get("fireteam_definitions", [{"id": "ft1", "lead_unit_id": leader, "name": "Pioniertrupp", "loadout_id": "light", "member_unit_ids":[leader], "member_loadouts":{leader:{"armor":default_armor,"weapon_1":default_weapon_1,"weapon_2":default_weapon_2}}}])).duplicate(true)
	fob.call("set_team", staged_units, staged_teams, definitions)
	flow.set("_selected_mission_id", "satellite_recovery")
	flow.set("_selected_mission_map_path", "res://maps/satellite_crash_site.json")
	flow.call("_ensure_singleplayer_release_homebase_direct_drop_source")
	flow.get_node("HomebaseScreen").set_meta("campaign_base_map_path", BASE_MAP)
	var loadouts: Dictionary = Dictionary(craft_state.get("member_loadouts", {})).duplicate(true)
	if checkpoint.is_empty():
		for person: Dictionary in roster:
			loadouts[String(person.unit_id)] = {"armor":"suit","weapon_1":"none","weapon_2":"none"}
	flow.get_node("HomebaseScreen").call("restore_personnel_loadouts", loadouts)

func _prepare_experimental_v4_entry(action: String) -> Dictionary:
	var slot = load("res://scripts/meta/campaign_v4_solo_slot.gd")
	var prepared: Dictionary
	if action == "new": prepared = slot.prepare_new()
	elif action == "continue": prepared = slot.load_candidate()
	elif is_home3_active_restore(): prepared = slot.load_home3_active_candidate()
	else: return {"ok":false,"reason":"invalid_start"}
	if not prepared.get("ok",false): return {"ok":false,"message":"Blankenstein-Spielstand ist nicht sicher verfügbar. Zurück zum Menü."}
	_v4_home_version = String(prepared.get("written_version", "unreadable"))
	_v4_pending_version = String(prepared.get("pending_version", "missing"))
	_v4_active_version = String(prepared.get("active_version", "missing"))
	if action != "new":
		checkpoint = prepared.candidate.payload.duplicate(true)
		if prepared.has("active_payload"):
			_v4_active_binding = prepared.active_payload.system_binding.duplicate(true)
			active_pending = prepared.active_payload.components.duplicate(true)
			active_restore_in_progress = true
			checkpoint["base_personnel"] = active_pending.base_personnel.duplicate(true)
			if active_pending.has("home_hex_tactical"): checkpoint["hex_tactical"] = active_pending.home_hex_tactical.duplicate(true)
		else:
			_v4_home_systems_candidate = Dictionary(prepared.candidate.get("ship_systems", {})).duplicate(true)
	var run: Dictionary = resolve_checkpoint_run_id(checkpoint, action == "new")
	if not run.get("ok",false): return {"ok":false,"message":"Kampagnenkennung ist ungültig. Zurück zum Menü."}
	return {"ok":true,"run_id":run.id}

# Existing campaigns without a run ID receive a deterministic migration ID;
# new campaigns use fresh entropy so an earlier active save cannot reappear.
static func resolve_checkpoint_run_id(payload: Dictionary, fresh: bool) -> Dictionary:
	if fresh:
		var bytes := Crypto.new().generate_random_bytes(32)
		if bytes.size() != 32: return {"ok":false, "reason":"run_identity_unavailable"}
		return {"ok":true,"id":bytes.hex_encode()}
	if payload.has("campaign_run_id"):
		var value: Variant = payload.campaign_run_id
		if typeof(value) != TYPE_STRING or value.length() != 64: return {"ok":false,"reason":"invalid_run_identity"}
		for letter in value:
			if not String(letter) in "0123456789abcdef": return {"ok":false,"reason":"invalid_run_identity"}
		return {"ok":true,"id":value}
	if payload.is_empty(): return {"ok":false,"reason":"invalid_run_identity"}
	return {"ok":true,"id":("legacy:" + JSON.stringify(payload, "", true, true)).sha256_text()}

static func _migrate_known_main_starter(payload: Dictionary) -> bool:
	# Exactly the historically authored Main starter, whose role already resolves
	# to the Cutlass GLB. Never infer a model for other legacy ships.
	var known := {"cargo_options":[], "craft_id":"dropship_1", "craft_type":"dropship", "display_name":"Entermesser 1", "summary":"Single-pilot shuttle for the FOB corridor.", "supports_cargo":false, "texture_path":"res://Assets/kenney_space-kit/Isometric/craft_speederB_SE.png"}
	var craft: Variant = payload.get("craft")
	var fleet: Variant = payload.get("fleet")
	if not craft is Dictionary or not fleet is Array or fleet.is_empty() or not fleet[0] is Dictionary: return false
	if not craft.get("definition") is Dictionary or not fleet[0].get("definition") is Dictionary: return false
	if craft.definition != fleet[0].definition: return false
	var historic: Dictionary = known.duplicate(true)
	historic["display_name"] = "Dropship 1"
	if craft.definition != known and craft.definition != historic: return false
	craft.definition["model_id"] = "cutlass"
	fleet[0].definition["model_id"] = "cutlass"
	return true

func _initial_roster() -> Array:
	var presets: Array = PRESETS.get_homebase_roster()
	var leader: Dictionary = Dictionary(presets[0]).duplicate(true)
	leader.merge({"unit_id": "campaign_leader", "display_name": "Anja Voss", "roster_role_category": "operator", "role_name": "Fireteam Leader", "fireteam_id": "ft1", "armor":"suit", "armor_id":"suit", "weapon_1":"none", "weapon_1_id":"none", "weapon_2":"none", "weapon_2_id":"none"}, true)
	# The dedicated pilot preset already carries the canonical piloting values.
	var pilot: Dictionary = {}
	for unit: Dictionary in presets:
		if String(unit.get("roster_role_category", "")).contains("pilot") or String(unit.get("role_name", "")).to_lower().contains("pilot"):
			pilot = unit.duplicate(true)
			break
	if pilot.is_empty():
		pilot = Dictionary(presets.back()).duplicate(true)
	pilot.merge({"unit_id": "campaign_pilot", "roster_role_category": "pilot", "role_name": "Dropship Pilot", "dropship_piloting": 0.7, "fireteam_id": "", "armor":"suit", "armor_id":"suit", "weapon_1":"none", "weapon_1_id":"none", "weapon_2":"none", "weapon_2_id":"none"}, true)
	# Persoenlichkeit der zwei Startleute steht in data/comms/persoenlichkeiten.json (Truppfuehrer profi, zweite Person spassvogel).
	leader["personality"] = PERSONALITIES.normalize(PERSONALITIES.start_value("campaign_leader"))
	pilot["personality"] = PERSONALITIES.normalize(PERSONALITIES.start_value("campaign_pilot"))
	return [leader, pilot]

func _hex_save_throttled(scope: String, now: int, force: bool) -> bool:
	return not force and scope == _hex_export_scope and now - _hex_export_msec < HEX_AUTOSAVE_INTERVAL_MSEC

## Fix-Runde 1 (W2): "flight", wenn irgendein Schiff wirklich fliegt (Reisephase quantum, stopped, orbit oder approach, oder auf der Sternkarte),
## sonst "place" (ein Schiff steht an einem anderen Ort, etwa gelandet bei einem Besuch). Gelesen wird der Zustand der Schiffe.
func _away_detail(flow: Node, runtime: Node) -> String:
	var flight_phases := ["quantum", "stopped", "orbit", "approach"]
	var travel: Dictionary = runtime.call("get_space_travel_snapshot") if runtime != null and runtime.has_method("get_space_travel_snapshot") else {}
	if String(travel.get("phase", "grounded")) in flight_phases: return "flight"
	var routes: Variant = travel.get("routes", {})
	if routes is Dictionary:
		for route in Dictionary(routes).values():
			if route is Dictionary and String(Dictionary(route).get("phase", "grounded")) in flight_phases: return "flight"
	var craft_locations: Variant = flow.get("_aircraft_location_by_craft")
	if craft_locations is Dictionary:
		for location in Dictionary(craft_locations).values():
			if String(location) == "starmap": return "flight"
	return "place"

func get_home_checkpoint_guard(flow: Node, runtime: Node) -> Dictionary:
	if active_restore_in_progress: return {"ok":false,"reason":"active_restore_pending"}
	# Abschnitt P: pleite = es wird nie mehr gespeichert (auch nicht der regelmaessige Speicherpunkt).
	if flow != null and flow.has_method("is_campaign_bankrupt") and bool(flow.call("is_campaign_bankrupt")): return {"ok":false,"reason":"campaign_bankrupt"}
	if not error_message.is_empty():
		return {"ok": false, "reason": "campaign_load_failed"}
	var guard: Dictionary=runtime.call("get_world_checkpoint_guard")
	if not bool(guard.get("ok",false)):
		# Fix-Runde 1 (W2): im echten Flug und am Ort meldet der Welt-Schutz world_active. Der Zustand der Schiffe (nicht ein Text) sagt, welcher
		# der beiden Faelle es ist; "detail" dient nur der Anzeige, die Schutzpruefung selbst bleibt unveraendert.
		if String(guard.get("reason", "")) == "world_active" and not guard.has("detail"):
			guard = guard.duplicate()
			guard["detail"] = _away_detail(flow, runtime)
		return guard
	# Speichern, erster Teil / 21.11.: "detail" trennt "Schiff im Flug" (flight) von "Schiff an einem anderen Ort" (place), nur fuer die Anzeige;
	# der Grund bleibt away_from_checkpoint, die Schutzpruefung selbst ist unveraendert.
	var travel: Dictionary = runtime.call("get_space_travel_snapshot") if runtime != null and runtime.has_method("get_space_travel_snapshot") else {}
	if flow.get("_active_mission") != null or not Array(flow.get("_pending_mission_craft_transfers")).is_empty():
		return {"ok": false, "reason": "away_from_checkpoint", "detail": _away_detail(flow, runtime)}
	if String(travel.get("phase", "grounded")) != "grounded":
		return {"ok": false, "reason": "away_from_checkpoint", "detail": "flight"}
	for field in ["_pending_homebase_team_transfers", "_pending_homebase_pilot_transfers", "_pending_homebase_cargo_loads"]:
		if not Array(flow.get(field)).is_empty():
			return {"ok": false, "reason": "preparation_in_progress"}
	var crafts: Array = flow.get("_homebase_aircraft_definitions")
	# LC2e B1: Eine leere Flotte ist nur nach einem Schiffsverlust erlaubt (Verlustbeleg vorhanden).
	if crafts.is_empty() and _lost_records(flow).is_empty():
		return {"ok": false, "reason": "campaign_craft_count"}
	for ship: Dictionary in crafts:
		var ship_location := String(Dictionary(flow.get("_aircraft_location_by_craft")).get(String(ship.craft_id),""))
		if ship_location not in ["homebase","waiting_pad"]:
			return {"ok":false,"reason":"away_from_checkpoint","detail":"flight" if ship_location == "starmap" else "place"}
	return {"ok":true}

## LC2e B1: Verlustbelege verlorener Schiffe aus der Meta-Szene ([] ohne den Schluessel, etwa bei Pruefattrappen).
func _lost_records(flow: Node) -> Array:
	var value: Variant = flow.get("_lost_craft_records")
	return Array(value) if value is Array else []

## The legacy Home format cannot restore combat systems. Empty systems can
## also represent old files that already lost their damage and are not proof
## of a previously intact hull.
func _guard_unpersisted_space_hull(flow: Node, simulation: Node, combat: RefCounted) -> Dictionary:
	if not is_instance_valid(combat) or simulation.get("_space_combat_state") != combat or combat.get_script() == null or combat.get_script().resource_path != "res://scripts/core/space_combat_state.gd" or not combat.has_method("get_home_hull_guard"):
		return {"ok":false,"reason":"home_ship_systems_unavailable"}
	var ids: Array = []
	for definition in Array(flow.get("_homebase_aircraft_definitions")):
		if not definition is Dictionary or not definition.get("craft_id") is String:
			return {"ok":false,"reason":"home_ship_systems_unavailable"}
		ids.append(definition.craft_id)
	return combat.call("get_home_hull_guard", ids)

func capture_home_checkpoint(flow: Node, runtime: Node) -> Dictionary:
	var guard := get_home_checkpoint_guard(flow, runtime)
	if not guard.get("ok", false): return guard
	var simulation: Variant = runtime.get("_simulation")
	if not is_instance_valid(simulation) or simulation.get_parent() != runtime or flow.get("_singleplayer_runtime") != runtime:
		return {"ok":false,"reason":"home_owner_mismatch"}
	var combat: Variant = simulation.get("_space_combat_state")
	if not is_instance_valid(combat) or combat.get_script() == null or combat.get_script().resource_path != "res://scripts/core/space_combat_state.gd":
		return {"ok":false,"reason":"home_ship_systems_unavailable"}
	guard = _guard_unpersisted_space_hull(flow, simulation, combat)
	if not guard.get("ok", false): return guard
	var payload: Dictionary = runtime.call("export_campaign_checkpoint")
	if payload.is_empty():
		return {"ok": false, "reason": "runtime_unavailable"}
	var assembled := _assemble_home_checkpoint(flow, runtime, payload)
	if not assembled.get("ok", false): return assembled
	if not is_instance_valid(simulation) or runtime.get("_simulation") != simulation or simulation.get_parent() != runtime or flow.get("_singleplayer_runtime") != runtime:
		return {"ok":false,"reason":"home_owner_changed"}
	guard = _guard_unpersisted_space_hull(flow, simulation, combat)
	return assembled if guard.get("ok", false) else guard

## Build only a private candidate; file writing and team authorization are not
## provided by this method. The real runtime and its SimulationRoot must still
## own the same V4 fleet, campaign and supply at this synchronous capture point.
func capture_bound_home_candidate(flow: Node, runtime: Node) -> Dictionary:
	if not is_instance_valid(flow) or not is_instance_valid(runtime) or flow.get("_campaign_start") != self or flow.get("_singleplayer_runtime") != runtime:
		return {"ok":false,"reason":"home_owner_mismatch"}
	if runtime.get_script() == null or runtime.get_script().resource_path != "res://scripts/meta/singleplayer_runtime_adapter.gd" or runtime.get("_flow") != flow:
		return {"ok":false,"reason":"home_owner_mismatch"}
	var simulation: Variant = runtime.get("_simulation")
	var fleet: Variant = runtime.get("_travel")
	if not is_instance_valid(simulation) or simulation.get_parent() != runtime or not is_instance_valid(fleet) or simulation.get("_singleplayer_space_travel_owner") != fleet or simulation.get("_singleplayer_campaign_owner") != runtime.get("_campaign") or simulation.get("_singleplayer_supply_owner") != runtime.get("_supply") or simulation.get("_campaign_onboarding_owner") != runtime.get("_onboarding") or simulation.get("_ship_equipment_owner") != runtime.get("_ship_equipment") or simulation.get("_base_personnel_owner") != runtime.get("_base_personnel"):
		return {"ok":false,"reason":"home_owner_mismatch"}
	if not fleet.has_method("get_system_version") or fleet.get_system_version() != 4:
		return {"ok":false,"reason":"home_system_mismatch"}
	var combat:Variant = simulation.get("_space_combat_state")
	if not is_instance_valid(combat) or combat.get_script()==null or combat.get_script().resource_path!="res://scripts/core/space_combat_state.gd":
		return {"ok":false,"reason":"home_ship_systems_unavailable"}
	var guard := get_home_checkpoint_guard(flow, runtime)
	if not guard.get("ok",false): return guard
	guard = _guard_unpersisted_space_hull(flow, simulation, combat)
	if not guard.get("ok",false): return guard
	var payload: Dictionary = runtime.call("_export_grounded_campaign_checkpoint_components")
	if payload.is_empty(): return {"ok":false,"reason":"runtime_unavailable"}
	var completed := _assemble_home_checkpoint(flow, runtime, payload)
	if not completed.get("ok",false): return completed
	var fleet_state: Dictionary = fleet.export_checkpoint_state()
	var bound: Dictionary = load("res://scripts/meta/campaign_system_binding.gd").prepare_home(completed.payload, fleet_state)
	if not bound.get("ok",false): return bound
	# The validators may execute synchronous callbacks. Recheck all concrete
	# owner identities and the fleet snapshot before returning a candidate.
	if not is_instance_valid(flow) or not is_instance_valid(runtime) or not is_instance_valid(simulation) or flow.get("_campaign_start") != self or flow.get("_singleplayer_runtime") != runtime or runtime.get("_flow") != flow or runtime.get("_simulation") != simulation or simulation.get_parent() != runtime or runtime.get("_travel") != fleet or simulation.get("_singleplayer_space_travel_owner") != fleet or simulation.get("_singleplayer_campaign_owner") != runtime.get("_campaign") or simulation.get("_singleplayer_supply_owner") != runtime.get("_supply") or simulation.get("_campaign_onboarding_owner") != runtime.get("_onboarding") or simulation.get("_ship_equipment_owner") != runtime.get("_ship_equipment") or simulation.get("_base_personnel_owner") != runtime.get("_base_personnel"):
		return {"ok":false,"reason":"home_owner_changed"}
	if fleet.export_checkpoint_state() != fleet_state: return {"ok":false,"reason":"home_fleet_changed"}
	var final_guard := get_home_checkpoint_guard(flow, runtime)
	if not final_guard.get("ok",false): return final_guard
	final_guard = _guard_unpersisted_space_hull(flow, simulation, combat)
	if not final_guard.get("ok",false): return final_guard
	return bound

## Candidate-only schema-3 capture. Nothing publishes this to a save slot yet;
## the caller must retain and validate the Home/Active/Loss lease and versions.
func capture_bound_home_systems_candidate(flow:Node,runtime:Node)->Dictionary:
	if not is_instance_valid(flow) or flow.get("_campaign_start")!=self:return {"ok":false,"reason":"home_owner_mismatch"}
	var start_stamp: Array = [campaign_run_id,_retired_active_sha256,_system_version]
	var owner:Dictionary=load("res://scripts/meta/campaign_v4_solo_slot.gd").validate_loss_owner(flow,runtime)
	if not owner.get("ok",false):return owner
	var guard:=get_home_checkpoint_guard(flow,runtime)
	if not guard.get("ok",false):return guard
	var simulation:Node=runtime.get("_simulation")
	var combat:Variant=simulation.get("_space_combat_state")
	var fleet:Variant=runtime.get("_travel")
	var equipment:Variant=runtime.get("_ship_equipment")
	if not is_instance_valid(combat) or combat.get_script()==null or combat.get_script().resource_path!="res://scripts/core/space_combat_state.gd":return {"ok":false,"reason":"home_ship_systems_unavailable"}
	var fleet_state:Dictionary=fleet.export_checkpoint_state()
	if not fleet_state.get("crafts") is Dictionary:return {"ok":false,"reason":"home_fleet_changed"}
	var exported:Dictionary=combat.export_systems_for_candidate(fleet_state.crafts.keys())
	if not exported.get("ok",false):return exported
	var api=load("res://scripts/core/campaign_grounded_systems_candidate.gd")
	var prepared:Dictionary=api.prepare(combat,fleet,equipment,exported.block)
	if not prepared.get("ok",false):return prepared
	var result:Dictionary=_capture_home_systems_prepared(flow,runtime,simulation,combat,fleet,equipment,fleet_state,prepared.prepared,start_stamp)
	if not api.release(prepared.prepared):return {"ok":false,"reason":"grounded_candidate_unknown"}
	return result

func prepare_bound_home_systems_write(flow:Node,runtime:Node)->Dictionary:
	for key in _home_systems_preparations.keys():
		var stale:Dictionary=_home_systems_preparations[key]
		if stale.handle.get_ref()==null:
			load("res://scripts/core/campaign_grounded_systems_candidate.gd").release(stale.systems)
			_home_systems_preparations.erase(key)
	if _home_systems_preparations.size()>=16:return {"ok":false,"reason":"home_candidate_capacity"}
	var captured:=capture_bound_home_systems_candidate(flow,runtime)
	if not captured.get("ok",false):return captured
	var simulation:Node=runtime.get("_simulation")
	var combat:RefCounted=simulation.get("_space_combat_state")
	var fleet:RefCounted=runtime.get("_travel")
	var equipment:RefCounted=runtime.get("_ship_equipment")
	var fleet_state:Dictionary=fleet.export_checkpoint_state()
	if not fleet_state.get("crafts") is Dictionary:return {"ok":false,"reason":"home_fleet_changed"}
	var exported:Dictionary=combat.export_systems_for_candidate(fleet_state.crafts.keys())
	if not exported.get("ok",false):return exported
	var api=load("res://scripts/core/campaign_grounded_systems_candidate.gd")
	var systems:Dictionary=api.prepare(combat,fleet,equipment,exported.block)
	if not systems.get("ok",false):return systems
	var confirm:=capture_bound_home_systems_candidate(flow,runtime)
	if not confirm.get("ok",false) or not is_instance_valid(flow) or not is_instance_valid(runtime) or not is_instance_valid(simulation) or flow.get("_campaign_start")!=self or runtime.get("_simulation")!=simulation or simulation.get("_space_combat_state")!=combat or runtime.get("_travel")!=fleet or runtime.get("_ship_equipment")!=equipment or JSON.stringify(confirm.payload,"",true,true)!=JSON.stringify(captured.payload,"",true,true) or not api.validate(systems.prepared).get("ok",false):
		api.release(systems.prepared)
		return {"ok":false,"reason":"home_candidate_changed"}
	var handle:=PreparedHomeSystems.new()
	_home_systems_preparations[handle.get_instance_id()]={"handle":weakref(handle),"flow":weakref(flow),"runtime":weakref(runtime),"simulation":weakref(simulation),"combat":weakref(combat),"fleet":weakref(fleet),"equipment":weakref(equipment),"systems":systems.prepared,"payload":captured.payload.duplicate(true),"start_stamp":[campaign_run_id,_retired_active_sha256,_system_version]}
	return {"ok":true,"prepared":handle}

func validate_bound_home_systems_write(handle:RefCounted,flow:Node,runtime:Node)->Dictionary:
	if handle==null or not _home_systems_preparations.has(handle.get_instance_id()):return {"ok":false,"reason":"home_candidate_unknown"}
	var saved:Dictionary=_home_systems_preparations[handle.get_instance_id()]
	if saved.handle.get_ref()!=handle or not is_instance_valid(flow) or not is_instance_valid(runtime) or saved.flow.get_ref()!=flow or saved.runtime.get_ref()!=runtime or flow.get("_campaign_start")!=self:return {"ok":false,"reason":"home_owner_changed"}
	var simulation:Variant=saved.simulation.get_ref()
	var combat:Variant=saved.combat.get_ref()
	var fleet:Variant=saved.fleet.get_ref()
	var equipment:Variant=saved.equipment.get_ref()
	var api=load("res://scripts/core/campaign_grounded_systems_candidate.gd")
	if not is_instance_valid(simulation) or not is_instance_valid(combat) or not is_instance_valid(fleet) or not is_instance_valid(equipment) or runtime.get("_simulation")!=simulation or simulation.get("_space_combat_state")!=combat or runtime.get("_travel")!=fleet or runtime.get("_ship_equipment")!=equipment or saved.start_stamp!=[campaign_run_id,_retired_active_sha256,_system_version] or not api.validate(saved.systems).get("ok",false):return {"ok":false,"reason":"home_owner_changed"}
	var current:=capture_bound_home_systems_candidate(flow,runtime)
	if not current.get("ok",false):return current
	if JSON.stringify(current.payload,"",true,true)!=JSON.stringify(saved.payload,"",true,true):return {"ok":false,"reason":"home_candidate_changed"}
	if not is_instance_valid(flow) or not is_instance_valid(runtime) or not is_instance_valid(simulation) or flow.get("_campaign_start")!=self or runtime.get("_simulation")!=simulation or simulation.get("_space_combat_state")!=combat or runtime.get("_travel")!=fleet or runtime.get("_ship_equipment")!=equipment or saved.start_stamp!=[campaign_run_id,_retired_active_sha256,_system_version] or not api.validate(saved.systems).get("ok",false):return {"ok":false,"reason":"home_owner_changed"}
	return {"ok":true,"payload":saved.payload.duplicate(true)}

func release_bound_home_systems_write(handle:RefCounted)->bool:
	if handle==null or not _home_systems_preparations.has(handle.get_instance_id()):return false
	var saved:Dictionary=_home_systems_preparations[handle.get_instance_id()]
	if saved.handle.get_ref()!=handle:return false
	if not load("res://scripts/core/campaign_grounded_systems_candidate.gd").release(saved.systems):return false
	_home_systems_preparations.erase(handle.get_instance_id())
	return true

func _capture_home_systems_prepared(flow:Node,runtime:Node,simulation:Node,combat:RefCounted,fleet:RefCounted,equipment:RefCounted,fleet_state:Dictionary,handle:RefCounted,start_stamp:Array)->Dictionary:
	var components:Dictionary=runtime.call("_export_grounded_campaign_checkpoint_components")
	if components.is_empty():return {"ok":false,"reason":"runtime_unavailable"}
	if not is_instance_valid(flow) or flow.get("_campaign_start")!=self or not is_instance_valid(runtime) or not is_instance_valid(simulation) or runtime.get("_simulation")!=simulation or simulation.get("_space_combat_state")!=combat or runtime.get("_travel")!=fleet or runtime.get("_ship_equipment")!=equipment:return {"ok":false,"reason":"home_owner_changed"}
	var assembled:=_assemble_home_checkpoint(flow,runtime,components)
	if not assembled.get("ok",false):return assembled
	if not is_instance_valid(flow) or flow.get("_campaign_start")!=self or not is_instance_valid(runtime) or not is_instance_valid(simulation) or runtime.get("_simulation")!=simulation or simulation.get("_space_combat_state")!=combat or runtime.get("_travel")!=fleet or runtime.get("_ship_equipment")!=equipment:return {"ok":false,"reason":"home_owner_changed"}
	var assembled_snapshot:Dictionary=assembled.payload.duplicate(true)
	var v2:Dictionary=load("res://scripts/meta/campaign_system_binding.gd").prepare_home(assembled.payload,fleet_state)
	if not v2.get("ok",false):return v2
	var api=load("res://scripts/core/campaign_grounded_systems_candidate.gd")
	var systems:Dictionary=api.read_for(handle,combat,fleet,equipment)
	if not systems.get("ok",false):return systems
	var v3:Dictionary=load("res://scripts/meta/campaign_home_systems_binding.gd").prepare(v2.payload,fleet_state,equipment,systems.block)
	if not v3.get("ok",false):return v3
	var owner:Dictionary=load("res://scripts/meta/campaign_v4_solo_slot.gd").validate_loss_owner(flow,runtime)
	if not owner.get("ok",false) or not is_instance_valid(flow) or flow.get("_campaign_start")!=self or not is_instance_valid(runtime) or not is_instance_valid(simulation) or runtime.get("_simulation")!=simulation or simulation.get("_space_combat_state")!=combat or runtime.get("_travel")!=fleet or runtime.get("_ship_equipment")!=equipment:return {"ok":false,"reason":"home_owner_changed"}
	var guard:=get_home_checkpoint_guard(flow,runtime)
	if not guard.get("ok",false):return guard
	if not api.validate(handle).get("ok",false) or fleet.export_checkpoint_state()!=fleet_state:return {"ok":false,"reason":"home_fleet_changed"}
	if not is_instance_valid(flow) or flow.get("_campaign_start")!=self or not is_instance_valid(runtime) or not is_instance_valid(simulation) or runtime.get("_simulation")!=simulation or simulation.get("_space_combat_state")!=combat or runtime.get("_travel")!=fleet or runtime.get("_ship_equipment")!=equipment:return {"ok":false,"reason":"home_owner_changed"}
	var confirm_components:Dictionary=runtime.call("_export_grounded_campaign_checkpoint_components")
	if confirm_components.is_empty():return {"ok":false,"reason":"runtime_unavailable"}
	if not is_instance_valid(flow) or flow.get("_campaign_start")!=self or not is_instance_valid(runtime) or not is_instance_valid(simulation) or runtime.get("_simulation")!=simulation or simulation.get("_space_combat_state")!=combat or runtime.get("_travel")!=fleet or runtime.get("_ship_equipment")!=equipment:return {"ok":false,"reason":"home_owner_changed"}
	var confirmed:=_assemble_home_checkpoint(flow,runtime,confirm_components)
	if not confirmed.get("ok",false):return confirmed
	# Home's existing on-disk contract is JSON (and can contain packed arrays),
	# so compare exactly the canonical form that a future writer would persist.
	if JSON.stringify(confirmed.payload,"",true,true)!=JSON.stringify(assembled_snapshot,"",true,true):return {"ok":false,"reason":"home_candidate_changed"}
	owner=load("res://scripts/meta/campaign_v4_solo_slot.gd").validate_loss_owner(flow,runtime)
	if not owner.get("ok",false) or not is_instance_valid(flow) or flow.get("_campaign_start")!=self or not is_instance_valid(runtime) or not is_instance_valid(simulation) or runtime.get("_simulation")!=simulation or simulation.get("_space_combat_state")!=combat or runtime.get("_travel")!=fleet or runtime.get("_ship_equipment")!=equipment or not api.validate(handle).get("ok",false):return {"ok":false,"reason":"home_owner_changed"}
	guard=get_home_checkpoint_guard(flow,runtime)
	if not guard.get("ok",false):return guard
	owner=load("res://scripts/meta/campaign_v4_solo_slot.gd").validate_loss_owner(flow,runtime)
	if not owner.get("ok",false) or start_stamp!=[campaign_run_id,_retired_active_sha256,_system_version] or not is_instance_valid(flow) or flow.get("_campaign_start")!=self or not is_instance_valid(runtime) or not is_instance_valid(simulation) or runtime.get("_simulation")!=simulation or simulation.get("_space_combat_state")!=combat or runtime.get("_travel")!=fleet or runtime.get("_ship_equipment")!=equipment or not api.validate(handle).get("ok",false):return {"ok":false,"reason":"home_owner_changed"}
	return v3

func _assemble_home_checkpoint(flow: Node, runtime: Node, payload: Dictionary) -> Dictionary:
	var crafts: Array = flow.get("_homebase_aircraft_definitions")
	var lost_records: Array = _lost_records(flow)
	var primary: Dictionary = Dictionary(crafts[0]) if not crafts.is_empty() else Dictionary(Dictionary(lost_records[lost_records.size() - 1]).get("definition", {}))
	var id: String = String(primary.get("craft_id", ""))
	payload["campaign_run_id"] = campaign_run_id
	payload["roster"] = Array(flow.get("_all_team_units")).duplicate(true)
	if not lost_records.is_empty(): payload["lost_craft"] = lost_records.duplicate(true)
	payload["craft"] = {
		"definition": primary.duplicate(true),
		"pilot_id": String(Dictionary(flow.get("_assigned_aircraft_pilot_by_craft")).get(id, "")),
		"staged_unit_ids": Array(flow.get("_homebase_staged_unit_ids")),
		"staged_fireteam_ids": Array(flow.get("_homebase_staged_fireteam_ids")),
		"fireteam_definitions": flow.get_node("HomebaseScreen").call("_get_fireteam_definitions_snapshot"),
		"member_loadouts": runtime.get("_simulation").call("get_personnel_loadout_state").call("get_snapshot"),
		"selected_cargo": flow.get("_selected_aircraft_cargo_by_craft"),
		"loaded_cargo": flow.get("_loaded_aircraft_cargo_by_craft")
	}
	payload["fleet"] = []
	for ship: Dictionary in crafts:
		payload.fleet.append({"definition":ship.duplicate(true),"pilot_id":String(Dictionary(flow.get("_assigned_aircraft_pilot_by_craft")).get(String(ship.craft_id),"")),"location":String(Dictionary(flow.get("_aircraft_location_by_craft")).get(String(ship.craft_id),"homebase"))})
	if not _retired_active_sha256.is_empty(): payload["retired_active_checkpoint_sha256"] = _retired_active_sha256
	return {"ok":true,"payload":payload}

func save_home_checkpoint(flow: Node, runtime: Node, force: bool = false) -> Dictionary:
	if _system_version == 4:
		var slot = load("res://scripts/meta/campaign_v4_solo_slot.gd")
		if not is_instance_valid(flow) or flow.get("_campaign_start") != self:
			return {"ok":false,"reason":"home_owner_mismatch"}
		var owner: Dictionary = slot.validate_loss_owner(flow,runtime)
		if not owner.get("ok",false): return owner
		var guard := get_home_checkpoint_guard(flow,runtime)
		if not guard.get("ok",false): return guard
		var simulation: Node = runtime.get("_simulation")
		var hex_export: bool = is_instance_valid(simulation) and simulation.is_hex_ground_runtime_required()
		var scope := ""
		if hex_export:
			var now := Time.get_ticks_msec()
			scope = "%s:%s:%s" % [runtime.get_instance_id(),simulation.get_instance_id(),simulation.get_hex_ground_context_revision()]
			# A newly arrived companion must be reconciled, never hidden by a
			# previously successful home interval.
			var companion := FileAccess.file_exists(slot.ACTIVE_PATH) or FileAccess.file_exists(slot.LOSS_PATH)
			var lease_dir := ProjectSettings.globalize_path(slot.HOME_PATH).get_base_dir().path_join(".campaign-checkpoint.lock")
			companion = companion or DirAccess.dir_exists_absolute(lease_dir)
			for path: String in [slot.HOME_PATH,slot.ACTIVE_PATH,slot.LOSS_PATH]:
				companion = companion or DirAccess.dir_exists_absolute(ATOMIC_WRITER.lock_path_for(path))
			if not companion and _hex_save_throttled(scope,now,force) and _v4_active_version=="missing" and _v4_pending_version=="missing" and flow.get("_total_loss_penalty_unsaved")!=true and FileAccess.file_exists(slot.HOME_PATH):
				# This is a deferral, not a claim about the current file bytes.
				# The next actual or explicit save revalidates the full lease and
				# file versions; no file contents are hashed every frame.
				return {"ok":false,"deferred":true,"reason":"checkpoint_deferred","throttled":true}
			if not force and scope == _hex_failed_scope and now - _hex_failed_msec < HEX_AUTOSAVE_RETRY_MSEC:
				var retry := _hex_failed_result.duplicate(true)
				retry["retry_pending"] = true
				return retry
		var result: Dictionary = slot.save_from_live(flow, runtime, _v4_home_version)
		if result.get("ok",false):
			_v4_home_version = String(result.get("written_version", "unreadable"))
			if hex_export: _remember_hex_save_success(scope)
		elif hex_export: return _remember_hex_save_failure(scope,result)
		return result
	var guard := get_home_checkpoint_guard(flow, runtime)
	if not guard.get("ok", false): return guard
	# Safety gates always run first; explicit saves bypass the interval only.
	var simulation: Node = runtime.get("_simulation")
	if not is_instance_valid(simulation) or simulation.get_parent() != runtime or flow.get("_singleplayer_runtime") != runtime:
		return {"ok":false,"reason":"home_owner_mismatch"}
	var combat: Variant = simulation.get("_space_combat_state")
	if not is_instance_valid(combat) or combat.get_script() == null or combat.get_script().resource_path != "res://scripts/core/space_combat_state.gd":
		return {"ok":false,"reason":"home_ship_systems_unavailable"}
	var hull_guard: Dictionary = _guard_unpersisted_space_hull(flow, simulation, combat)
	if not hull_guard.get("ok", false): return hull_guard
	var hex_export: bool = is_instance_valid(simulation) and simulation.is_hex_ground_runtime_required()
	var scope := ""
	if hex_export:
		var now := Time.get_ticks_msec()
		scope = "%s:%s:%s" % [runtime.get_instance_id(), simulation.get_instance_id(), simulation.get_hex_ground_context_revision()]
		if _hex_save_throttled(scope, now, force) and FileAccess.file_exists(STORE.DEFAULT_PATH): return {"ok":true,"unchanged":true,"throttled":true}
		if not force and scope == _hex_failed_scope and now - _hex_failed_msec < HEX_AUTOSAVE_RETRY_MSEC:
			var retry := _hex_failed_result.duplicate(true)
			retry["retry_pending"] = true
			return retry
	var captured := capture_home_checkpoint(flow, runtime)
	if not captured.get("ok", false): return _remember_hex_save_failure(scope,captured) if hex_export else captured
	var payload: Dictionary = captured.payload
	var lease: Dictionary = CHECKPOINT_LOCK.acquire([STORE.DEFAULT_PATH, ACTIVE_STORE.DEFAULT_PATH])
	if not lease.ok: return _remember_hex_save_failure(scope,lease) if hex_export else lease
	var result := _commit_home_checkpoint_locked(flow, payload, hex_export, scope)
	if result.get("retain_lock", false): return _remember_hex_save_failure(scope,result) if hex_export else result
	if not CHECKPOINT_LOCK.release(lease):
		result = {"ok":false,"reason":"checkpoint_lock_release_failed"}
	return _remember_hex_save_failure(scope,result) if hex_export and not result.get("ok",false) else result

func _commit_home_checkpoint_locked(flow: Node, payload: Dictionary, hex_export: bool, scope: String) -> Dictionary:
	if _home_checkpoint_version == "unreadable" or ATOMIC_WRITER.file_version(STORE.DEFAULT_PATH) != _home_checkpoint_version:
		return {"ok":false,"reason":"checkpoint_changed"}
	if flow.get("_pending_new_campaign_clear_failed") == true:
		return {"ok":false,"reason":"pending_changed"}
	if DirAccess.dir_exists_absolute(ATOMIC_WRITER.lock_path_for(STORE.PENDING_TOTAL_LOSS_PATH)):
		return {"ok":false,"reason":"checkpoint_write_locked","retain_lock":true}
	if FileAccess.file_exists(STORE.PENDING_TOTAL_LOSS_PATH):
		var pending: Dictionary = STORE.load_pending_total_loss()
		if not pending.get("ok", false): return {"ok":false,"reason":"pending_invalid"}
		var applied_sha: Variant = flow.get("_pending_total_loss_applied_sha256")
		if flow.get("_total_loss_penalty_unsaved") == true and (not applied_sha is String or applied_sha.is_empty() or FileAccess.get_sha256(STORE.PENDING_TOTAL_LOSS_PATH) != applied_sha):
			return {"ok":false,"reason":"pending_changed"}
		if pending.get("matches_checkpoint", false):
			if flow.get("_total_loss_penalty_unsaved") != true:
				var staged_sha: Variant = flow.get("_pending_total_loss_staged_sha256")
				if not staged_sha is String or staged_sha.is_empty() or FileAccess.get_sha256(STORE.PENDING_TOTAL_LOSS_PATH) != staged_sha:
					return {"ok":false,"reason":"pending_total_loss_unapplied"}
	elif flow.get("_total_loss_penalty_unsaved") == true:
		return {"ok":false,"reason":"pending_changed"}
	# Commit the exact superseded file identity WITH the new home checkpoint.
	# If archiving fails or the process exits after the atomic home rename,
	# Continue can still ignore only that retired artifact without parsing it.
	if _retire_active_on_home_save and DirAccess.dir_exists_absolute(ATOMIC_WRITER.lock_path_for(ACTIVE_STORE.DEFAULT_PATH)):
		return {"ok":false,"reason":"checkpoint_write_locked","retain_lock":true}
	if _retire_active_on_home_save and (_active_checkpoint_version == "unreadable" or ATOMIC_WRITER.file_version(ACTIVE_STORE.DEFAULT_PATH) != _active_checkpoint_version):
		return {"ok":false,"reason":"active_checkpoint_changed"}
	var active_exists := _retire_active_on_home_save and FileAccess.file_exists(ACTIVE_STORE.DEFAULT_PATH)
	var active_sha := FileAccess.get_sha256(ACTIVE_STORE.DEFAULT_PATH) if active_exists else ""
	if active_exists and active_sha.is_empty(): return {"ok":false,"reason":"checkpoint_unreadable"}
	if not active_sha.is_empty(): _retired_active_sha256 = active_sha
	if not _retired_active_sha256.is_empty(): payload["retired_active_checkpoint_sha256"] = _retired_active_sha256
	var signature: String = JSON.stringify(payload, "", true).sha256_text()
	if signature == last_save_signature and FileAccess.file_exists(STORE.DEFAULT_PATH):
		if hex_export: _remember_hex_save_success(scope)
		var unchanged := {"ok": true, "unchanged": true}
		if not active_sha.is_empty():
			var archived: Dictionary = ACTIVE_STORE._archive_checkpoint_locked(active_sha, ACTIVE_STORE.DEFAULT_PATH)
			if archived.get("retain_lock", false): return {"ok":false,"reason":"checkpoint_write_locked","retain_lock":true,"home_saved":true}
			unchanged["active_archive"] = archived
			if archived.get("ok", false):
				_retire_active_on_home_save = false
				_active_checkpoint_version = ATOMIC_WRITER.file_version(ACTIVE_STORE.DEFAULT_PATH)
				flow.set_meta("campaign_active_archive", archived)
		else:
			_retire_active_on_home_save = false
		return unchanged
	var result: Dictionary = STORE._save_checkpoint_locked(payload, STORE.DEFAULT_PATH, _home_checkpoint_version)
	if result.get("ok", false):
		_home_checkpoint_version = ATOMIC_WRITER.file_version(STORE.DEFAULT_PATH)
		if hex_export: _remember_hex_save_success(scope)
		last_save_signature = signature
		_retire_active_on_home_save = active_sha != ""
		if not active_sha.is_empty():
			var archived: Dictionary = ACTIVE_STORE._archive_checkpoint_locked(active_sha, ACTIVE_STORE.DEFAULT_PATH)
			if archived.get("retain_lock", false): return {"ok":false,"reason":"checkpoint_write_locked","retain_lock":true,"home_saved":true}
			result["active_archive"] = archived
			if archived.get("ok", false):
				_retire_active_on_home_save = false
				_active_checkpoint_version = ATOMIC_WRITER.file_version(ACTIVE_STORE.DEFAULT_PATH)
				flow.set_meta("campaign_active_archive", archived)
	return result

## Read home and active snapshots and optionally retire the observed active file
## while the same campaign lock excludes a concurrent writer.
func _prepare_checkpoint_entry_locked(flow: Node, action: String) -> Dictionary:
	_home_checkpoint_version = ATOMIC_WRITER.file_version(STORE.DEFAULT_PATH)
	_active_checkpoint_version = ATOMIC_WRITER.file_version(ACTIVE_STORE.DEFAULT_PATH)
	_pending_total_loss_version = ATOMIC_WRITER.file_version(STORE.PENDING_TOTAL_LOSS_PATH)
	if _home_checkpoint_version == "unreadable" or _active_checkpoint_version == "unreadable":
		return {"ok":false,"message":"Kampagnenstand ist nicht lesbar. Zurück zum Menü."}
	if DirAccess.dir_exists_absolute(ATOMIC_WRITER.lock_path_for(STORE.DEFAULT_PATH)) or DirAccess.dir_exists_absolute(ATOMIC_WRITER.lock_path_for(ACTIVE_STORE.DEFAULT_PATH)):
		return {"ok":false,"retain_lock":true,"message":"Kampagnenstand ist nach einem Schreibfehler gesperrt. Zurück zum Menü."}
	var run_source: Dictionary = {}
	_retire_active_on_home_save = action == "new"
	if action in ["continue", "continue_home"]:
		var loaded: Dictionary = STORE.load_checkpoint()
		if not loaded.get("ok", false):
			return {"ok":false,"message":"Kampagnenstand konnte nicht geladen werden. Zurück zum Menü."}
		if loaded.payload.has("hex_tactical"):
			var adapter = load("res://scripts/meta/singleplayer_runtime_adapter.gd")
			var preflight: Dictionary = adapter.preflight_campaign_hex_checkpoint(flow, loaded.payload)
			if not preflight.get("ok", false):
				return {"ok":false,"message":"Hex-Kampagnenstand passt nicht zur aktuellen Heimatbasis: " + String(preflight.get("reason", "checkpoint_invalid"))}
		var notices: Array = Array(loaded.get("notices", []))
		for notice in notices: print("Kampagnenstand: ", notice)
		if not notices.is_empty(): flow.set_meta("campaign_load_notices", notices.duplicate())
		checkpoint = Dictionary(loaded.payload).duplicate(true)
		_migrate_known_main_starter(checkpoint)
		run_source = checkpoint.duplicate(true)
		_retired_active_sha256 = String(checkpoint.get("retired_active_checkpoint_sha256", ""))
		if action == "continue" and _active_checkpoint_version.begins_with("sha256:") and _active_checkpoint_version.substr(7) != _retired_active_sha256:
			var bootstrap = load("res://scripts/mission/campaign_active_bootstrap_validation.gd")
			var active: Dictionary = ACTIVE_STORE.load_checkpoint(bootstrap.validate)
			if not active.get("ok",false):
				if active.get("reason") != "active_home_mismatch":
					return {"ok":false,"message":"Einsatzstand ist ungültig. Im Kampagnenmenü kannst du ausdrücklich den letzten Basisstand laden; der Einsatzstand wird dabei als Datei gesichert."}
			else:
				active_pending = active.payload.components
				active_restore_in_progress = true
				checkpoint["base_personnel"] = active_pending.base_personnel.duplicate(true)
				if active_pending.has("home_hex_tactical"): checkpoint["hex_tactical"] = active_pending.home_hex_tactical.duplicate(true)
	if ATOMIC_WRITER.file_version(STORE.DEFAULT_PATH) != _home_checkpoint_version or ATOMIC_WRITER.file_version(ACTIVE_STORE.DEFAULT_PATH) != _active_checkpoint_version:
		return {"ok":false,"message":"Kampagnenstand wurde gleichzeitig geändert. Zurück zum Menü."}
	var run: Dictionary = resolve_checkpoint_run_id(run_source if not run_source.is_empty() else checkpoint, action == "new")
	if not run.get("ok", false): return {"ok":false,"message":"Kampagnenkennung ist ungültig. Zurück zum Menü."}
	if action == "continue_home" and _active_checkpoint_version.begins_with("sha256:"):
		var archived: Dictionary = ACTIVE_STORE._archive_checkpoint_locked(_active_checkpoint_version.substr(7), ACTIVE_STORE.DEFAULT_PATH)
		if not archived.get("ok", false):
			return {"ok":false,"retain_lock":archived.get("retain_lock", false),"message":"Einsatzstand konnte nicht gesichert werden. Beide Speicherstände bleiben erhalten."}
		_active_checkpoint_version = ATOMIC_WRITER.file_version(ACTIVE_STORE.DEFAULT_PATH)
		flow.set_meta("campaign_active_archive", archived)
	return {"ok":true,"run_id":run.id}


func _remember_hex_save_success(scope: String) -> void:
	_hex_export_scope = scope
	_hex_export_msec = Time.get_ticks_msec()
	_hex_failed_scope = ""
	_hex_failed_result.clear()

func _remember_hex_save_failure(scope: String, result: Dictionary) -> Dictionary:
	# A newer failed explicit attempt supersedes an older successful interval.
	if scope == _hex_export_scope:
		_hex_export_scope = ""
		_hex_export_msec = -1
	_hex_failed_scope = scope
	_hex_failed_msec = Time.get_ticks_msec()
	_hex_failed_result = result.duplicate(true)
	return result


func save_active_checkpoint(flow: Node, runtime: Node, _force: bool = false) -> Dictionary:
	if _system_version == 4:
		var slot=load("res://scripts/meta/campaign_v4_solo_slot.gd")
		var result:Dictionary=slot.save_active_from_live(flow,runtime,_v4_home_version,_v4_active_version)
		if result.get("ok",false): _v4_active_version=String(result.get("written_version","unreadable"))
		return result
	var lease: Dictionary = CHECKPOINT_LOCK.acquire_guarded([STORE.DEFAULT_PATH, ACTIVE_STORE.DEFAULT_PATH])
	if not lease.get("ok",false): return lease
	# RF-M2: Der Heimstand ist waehrend dieses einen synchronen Speichervorgangs unveraendert; Capture und beide Pruefungen
	# lesen ihn ueber den Lesebereich nur einmal von der Platte (Gleichheit je Zugriff ueber die SHA-256 der Datei gesichert).
	STORE.begin_read_scope()
	var result: Variant = _save_active_checkpoint_scoped(flow, runtime, lease.handle)
	STORE.end_read_scope()
	if not result is Dictionary:
		if not CHECKPOINT_LOCK.release_guarded(lease.handle): return {"ok":false,"reason":"checkpoint_lock_release_failed"}
		return {"ok":false,"reason":"checkpoint_capture_failed"}
	if result.get("retain_lock",false): return result
	if not CHECKPOINT_LOCK.release_guarded(lease.handle): return {"ok":false,"reason":"checkpoint_lock_release_failed"}
	return result

func _save_active_checkpoint_scoped(flow: Node, runtime: Node, lease: Variant) -> Dictionary:
	var capture = load("res://scripts/mission/campaign_active_mission_capture.gd")
	var collected: Dictionary = capture.capture_components(flow,runtime)
	if not collected.get("ok",false): return collected
	var normalizer = load("res://scripts/mission/campaign_active_json_normalizer.gd")
	var normalized: Dictionary = normalizer.normalize(collected.components)
	if not normalized.get("ok",false): return normalized
	var payload := {"schema":"campaign_active_checkpoint.v1", "components":normalized.value}
	# Validate in the exact persisted numeric domain on the first and second
	# store pass; all values were already explicitly checked as JSON-native.
	var wire: Variant = JSON.parse_string(JSON.stringify(payload,"",true,true))
	if not wire is Dictionary: return {"ok":false,"reason":"active_json_roundtrip_failed"}
	payload = wire
	var validator = load("res://scripts/mission/campaign_active_checkpoint_validation.gd")
	var store = load("res://scripts/meta/campaign_active_checkpoint_store.gd")
	# The previous snapshot represents an earlier simulation tick; validating it
	# against today's live scene would reject legitimate movement and boarding.
	var prior_validator = load("res://scripts/mission/campaign_active_bootstrap_validation.gd")
	var validate_new := func(value: Dictionary) -> Dictionary:
		if ATOMIC_WRITER.file_version(STORE.DEFAULT_PATH) != _home_checkpoint_version: return {"ok":false,"reason":"checkpoint_changed"}
		return validator.validate_live(value,flow,runtime)
	var saved: Dictionary = store._save_checkpoint_prelocked(payload, validate_new, store.DEFAULT_PATH, prior_validator.validate, _active_checkpoint_version, lease)
	if saved.get("ok", false): _active_checkpoint_version = String(saved.get("written_version", "unreadable"))
	return saved


func get_save_projection(flow: Node, runtime: Node) -> Dictionary:
	var projection = load("res://scripts/meta/campaign_save_projection.gd")
	var saved: Dictionary = projection.inspect_v4_saved() if is_experimental_v4_solo() else projection.inspect_saved()
	var result: Dictionary = saved.projection
	var captured: Dictionary
	var active := is_instance_valid(flow.get("_active_mission"))
	if active_restore_in_progress:
		captured = {"ok":false,"reason":"active_restore_pending"}
	elif active:
		var capture = load("res://scripts/mission/campaign_active_mission_capture.gd")
		captured = capture.capture_components(flow, runtime)
		if captured.get("ok", false):
			var normalizer = load("res://scripts/mission/campaign_active_json_normalizer.gd")
			var normalized: Dictionary = normalizer.normalize(captured.components)
			captured = {"ok":true,"payload":{"schema":"campaign_active_checkpoint.v1","components":normalized.value}} if normalized.get("ok", false) else normalized
	else:
		captured = capture_bound_home_systems_candidate(flow, runtime) if is_experimental_v4_solo() else capture_home_checkpoint(flow, runtime)
	if is_experimental_v4_solo() and active and saved.get("home",{}).get("payload",{}).get("schema_version")==3:
		captured = {"ok":false,"reason":"home3_active_unsupported"}
	if is_experimental_v4_solo() and captured.get("ok",false):
		for property:Dictionary in flow.get_property_list():
			if String(property.name)=="_team_home_context" and flow.get("_team_home_context")!=null:
				captured = {"ok":false,"reason":"team_scope_required"}
				break
	if is_experimental_v4_solo() and captured.get("ok",false):
		var slot = load("res://scripts/meta/campaign_v4_solo_slot.gd")
		var loss_version := ATOMIC_WRITER.file_version(slot.LOSS_PATH)
		var active_version := ATOMIC_WRITER.file_version(slot.ACTIVE_PATH)
		var home_version:String = slot.file_version()
		if loss_version!=_v4_pending_version or (flow.get("_total_loss_penalty_unsaved")==true and loss_version=="missing"):
			captured = {"ok":false,"reason":"pending_changed"}
		elif loss_version!="missing":
			captured = {"ok":false,"reason":"pending_total_loss_unapplied"}
		elif not home_version.begins_with("sha256:") or home_version!=_v4_home_version:
			captured = {"ok":false,"reason":"checkpoint_changed"}
		elif active_version!=_v4_active_version or active_version=="unreadable":
			captured = {"ok":false,"reason":"active_checkpoint_changed"}
		elif not active and active_version!="missing":
			captured = {"ok":false,"reason":"v4_companion_pending"}
	result.can_save = bool(captured.get("ok", false))
	result.save_blocked_reason = String(captured.get("reason", ""))
	var blocked_detail := String(captured.get("detail", "") if captured.has("detail") else ("" if active else "home"))
	if active and result.save_blocked_reason == "mission_lifecycle_unsupported" and blocked_detail.is_empty() and flow.has_method("crash_save_detail"): blocked_detail = String(flow.call("crash_save_detail"))
	result.save_blocked_text = projection.blocked_text(result.save_blocked_reason, blocked_detail)
	var expected_kind := "mission" if active else "home"
	var stored: Dictionary = saved.active if active else saved.home
	result.has_unsaved_progress = not result.can_save or result.kind != expected_kind or not projection.equivalent(Dictionary(captured.get("payload", {})), Dictionary(stored.get("payload", {})), active)
	return result

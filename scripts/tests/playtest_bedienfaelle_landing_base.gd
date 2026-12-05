extends "res://scripts/tests/pilot_stays_aboard_20261127_verifier.gd"
## Gemeinsamer Unterbau der Playtest-Pruefer vom 04.12.2026 (docs/tasks/PLAYTEST_BEDIENFAELLE_2026_12_04.md):
## echter Kampagnenweg Basis -> Orbit -> Quantum -> Anflug -> satellite_crash_site -> LZ-Klick -> Absetzen.
## Der LZ-Klick geht wie in aschental_pumpstation_campaign_verifier neben das Standard-Landedeck (25,-22); der Controller
## fuehrt ihn zur Deckmitte. Seit 05.12.2026 liegt auch der Marker spawn_alpha an dieser Deckmitte (vorher (7,11) am Hang,
## footprint_blocked; docs/tasks/ASCHENTAL_SPAWN_ALPHA_LANDBAR_2026_12_05.md). Der Klick neben das Deck bleibt bewusst ein Klick abseits der Mitte.
## Kampagnenstaende entstehen nur in einem Wegwerfprofil (review2_isolated_user_guard).

const GUARD = preload("res://scripts/tests/review2_isolated_user_guard.gd")
const MAP_PATH := "res://maps/satellite_crash_site.json"
const STANDARD_DECK := Vector2i(25, -22)

func _landing_target(map) -> Vector2:
	super._landing_target(map) # geerbte Pilot-Schalterpruefungen vor dem Absetzen
	return map.get_tile_at_grid(STANDARD_DECK + Vector2i(2, -2)).world_position

## Gemeinsamer Vorlauf: Profil pruefen, Basis vorbereiten, Auftrag annehmen. Danach ruft der Pruefer _launch_and_land.
func _prepare_campaign() -> bool:
	if not GUARD.require_isolated_user_data():
		return false
	Engine.time_scale = 4.0
	_configure_entry()
	START.request_start(self, "campaign", "new")
	_flow = FLOW.instantiate(); root.add_child(_flow)
	await process_frame
	_screen = _flow.get_node("HomebaseScreen"); _runtime = _flow.get("_singleplayer_runtime")
	if not await _prepare_initial_base(): return false
	var craft: Dictionary = _screen.call("get_operations_snapshot").selected_craft
	_craft_id = String(craft.id); _pilot_id = String(craft.pilot_id)
	_team_id = String(Array(craft.payload_fireteam_ids)[0])
	for team: Dictionary in Array(_screen.call("get_operations_snapshot").fireteams):
		if String(team.id) == _team_id:
			for unit: Dictionary in Array(team.members): _crew_ids.append(String(unit.id))
	_check(_screen.call("request_operation", "accept_job", {"job_id": "satellite_recovery"}).get("ok", false), "Auftrag angenommen")
	_check(_screen.call("request_operation", "select_destination", {"location_id": "satellite_crash", "job_id": "satellite_recovery"}).get("ok", false), "Ziel gewaehlt")
	return true

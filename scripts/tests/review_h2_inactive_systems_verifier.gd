extends SceneTree
## A landed craft is retained as an inactive flight owner; its ship systems
## must restore against that same owner and reject replacement before commit.
const COMBAT = preload("res://scripts/core/space_combat_state.gd")
const FLIGHT = preload("res://scripts/core/space_flight_state.gd")
const HEX = preload("res://scripts/terrain/hex_grid.gd")
const CATALOG = preload("res://scripts/mission/space_component_catalog.gd")
var checks := 0
var failures := 0

func _init() -> void: call_deferred("run")

func check(ok: bool, label: String) -> bool:
	checks += 1
	if not ok: failures += 1
	print("PASS: " if ok else "FAIL: ", label)
	return ok

func fixture(id: String = "space_fixture_ship") -> Dictionary:
	var combat = COMBAT.new()
	var flight = FLIGHT.new()
	var pose := {"position_plane":HEX.axial_to_plane(Vector2(48,4)), "space_area_id":"orbit_approach:fixture", "coordinate_frame":"local", "motion_mode":"inactive"}
	var configured: Dictionary = flight.configure(id, pose)
	if not configured.ok: print("FIXTURE configure ", configured); return {}
	var admitted: Dictionary = combat.admit_actor({"craft_id":id, "start_hex":Vector2i(48,4), "faction_id":"blue", "control_domain":"player", "footprint_hexes":[Vector2i.ZERO]}, flight, true)
	if not admitted.ok: print("FIXTURE admit ", admitted); return {}
	var stats: Dictionary = CATALOG.effective_stats("buccaneer", CATALOG.default_loadout("buccaneer"))
	var bound: Dictionary = combat.bind_ship_systems(id, stats, 50.0)
	if not bound.ok: print("FIXTURE bind ", bound); return {}
	var inactive: Dictionary = combat.deactivate_actor(id)
	if not inactive.ok: print("FIXTURE deactivate ", inactive); return {}
	return {"combat":combat, "flight":flight}

func run() -> void:
	var source := fixture()
	var target := fixture()
	if not check(not source.is_empty() and not target.is_empty(), "inactive real owners constructed"):
		quit(1); return
	var saved: Dictionary = JSON.parse_string(JSON.stringify(source.combat.export_systems_checkpoint(), "", true, true))
	var before: Dictionary = target.combat.get_ship_systems("space_fixture_ship")
	var original: RefCounted = target.combat.get_inactive_actor("space_fixture_ship")
	var metadata: Dictionary = target.combat.get("_metadata")["space_fixture_ship"].duplicate(true)
	target.combat.get("_metadata").erase("space_fixture_ship")
	check(not target.combat.prepare_systems_checkpoint_restore(saved).get("ok", true), "inactive owner without combat membership rejects")
	target.combat.get("_metadata")["space_fixture_ship"] = metadata.duplicate(true)
	var wrong := fixture("space_fixture_foreign")
	if not check(not wrong.is_empty(), "foreign inactive owner constructed"):
		quit(1); return
	target.combat.get("_inactive_actors")["space_fixture_ship"] = wrong.flight
	check(not target.combat.prepare_systems_checkpoint_restore(saved).get("ok", true), "mismatching craft identity rejects")
	target.combat.get("_inactive_actors").erase("space_fixture_ship")
	check(not target.combat.prepare_systems_checkpoint_restore(saved).get("ok", true), "missing owner rejects")
	target.combat.get("_inactive_actors")["space_fixture_ship"] = original
	var registry: RefCounted = target.combat.get("_registry")
	check(registry.register_actor("space_fixture_ship", original), "duplicate-position fixture constructed")
	check(not target.combat.prepare_systems_checkpoint_restore(saved).get("ok", true), "actor simultaneously active and inactive rejects")
	registry.unregister_actor("space_fixture_ship")
	var prepared: Dictionary = target.combat.prepare_systems_checkpoint_restore(saved)
	if check(prepared.get("ok", false), "landed inactive owner can prepare ship systems"):
		check(target.combat.get_ship_systems("space_fixture_ship") == before, "prepare has no live mutation")
		check(target.combat.validate_systems_checkpoint_restore(prepared.prepared).get("ok", false), "unchanged inactive owner validates")
		target.combat.get("_metadata").erase("space_fixture_ship")
		check(not target.combat.validate_systems_checkpoint_restore(prepared.prepared).get("ok", true), "removed combat membership rejects stale candidate")
		target.combat.get("_metadata")["space_fixture_ship"] = metadata.duplicate(true)
		target.combat.get("_metadata")["space_fixture_ship"]["faction_id"] = "foreign"
		check(not target.combat.validate_systems_checkpoint_restore(prepared.prepared).get("ok", true), "changed combat membership rejects stale candidate")
		target.combat.get("_metadata")["space_fixture_ship"] = metadata.duplicate(true)
		target.combat.get("_inactive_actors")["space_fixture_ship"] = source.flight
		check(not target.combat.validate_systems_checkpoint_restore(prepared.prepared).get("ok", true), "changed inactive owner rejects stale candidate")
		target.combat.get("_inactive_actors")["space_fixture_ship"] = original
		check(target.combat.commit_systems_checkpoint_restore(prepared.prepared).get("ok", false), "same inactive owner commits")
		check(target.combat.get_inactive_actor("space_fixture_ship") == original and target.combat.get_actor("space_fixture_ship") == null, "restore does not reactivate actor")
	print("H2_INACTIVE_SYSTEMS checks=%d failures=%d" % [checks, failures])
	quit(1 if failures else 0)

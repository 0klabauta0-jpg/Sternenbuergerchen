extends SceneTree
## Real satellite terrain + editor-authored scenario + real resource/supply owners.
## Adapter is the existing test fixture, and restore is in-process; this is not campaign Continue.
const GUARD = preload("res://scripts/tests/review2_isolated_user_guard.gd")
const FIX = preload("res://scripts/tests/benit_live_kampagne_20261202_verifier.gd")
const MAP = preload("res://scripts/terrain/terrain_map_data.gd")
const SCENARIO = preload("res://scripts/mission/mission_scenario_data.gd")
const EDITOR = preload("res://scripts/editor/editor_bestuecken.gd")
const OWNER = preload("res://scripts/core/location_resource_runtime.gd")
const REGISTRY = preload("res://scripts/registries/unit_registry.gd")
const TERRAIN = preload("res://scripts/terrain/terrain_registry.gd")
const UNIT = preload("res://scripts/npc/test_unit.gd")
const SUPPLY = preload("res://scripts/core/singleplayer_supply_state.gd")
var checks := 0
var failures := 0
func check(ok: bool, label: String) -> void:
 checks += 1
 if not ok: failures += 1
 print("PASS: " if ok else "FAIL: ", label)
func _init() -> void: call_deferred("run")
func run() -> void:
 if not GUARD.verdict_from_environment().get("ok", false): quit(2); return
 var map = MAP.load_from_file("res://maps/satellite_crash_site.json")
 var scenario = SCENARIO.load_from_file("res://data/mission_scenarios/editor_e2_testszenario.json")
 var grid := Vector2i(31, 25)
 var id := "e2_vorkommen_31_25"
 check(EDITOR.place_object(map, scenario, "e2_benit_rot_01", grid), "place editor vein on real satellite map")
 var tile = map.get_tile_at_grid(grid)
 check(EDITOR.set_value(map, scenario, tile, "menge", 5), "edit vein quantity through editor")
 check(EDITOR.sync(map, scenario).get("ok", false), "sync actual editor anchors")
 check(scenario.save_to_file("user://p6_scenario.json") == OK, "save edited scenario")
 var reloaded = SCENARIO.load_from_file("user://p6_scenario.json")
 var sites: Dictionary = reloaded.get_resource_sites()
 check(int(sites.get(id, {}).get("quantity", -1)) == 5, "saved editor quantity reloads")
 var mission := Node.new(); root.add_child(mission)
 var sim := Node.new(); sim.name = "SimulationRoot"; mission.add_child(sim)
 var controller = FIX.Controller.new(); controller.name = "TacticalController"; mission.add_child(controller)
 var registry = REGISTRY.new(); registry.name = "UnitRegistry"; mission.add_child(registry)
 var terrain = TERRAIN.new(); terrain.name = "TerrainRegistry"; mission.add_child(terrain)
 terrain.configure_iso_grid(map.get_grid_origin(), 64, 32, "hex_axial_v1")
 for entry in map.get_tiles(): terrain.register_tile(entry)
 var unit = UNIT.new(); unit.unit_id = "miner"; unit.team_id = "team_alpha"; mission.add_child(unit)
 registry.register_unit("miner", unit); controller._deployed_unit_ids["miner"] = true
 var adapter = FIX.Adapter.new(); root.add_child(adapter)
 adapter.supply.configure([]); adapter.supply.configure_inventory(["miner"], [])
 var owner = OWNER.new(); sim.add_child(owner)
 check(owner.configure(mission, adapter, "satellite_crash", {}, sites).get("ok", false), "real owners register standard and edited sources")
 owner.set_process(false); unit.position = terrain.grid_to_world(grid); owner.advance(.2)
 check(not owner.apply_operation("start_use", {"site_id":id,"unit_id":"miner"}).get("ok", true), "missing tool blocks edited vein")
 adapter.supply.apply_command({"contract_category":"singleplayer_supply","operation":"campaign_cargo","request_id":"tool","payload":{"container_id":"unit:miner:backpack","item_id":"mining_tool","amount":1}},{"campaign_authorized":true})
 check(owner.apply_operation("start_use", {"site_id":id,"unit_id":"miner"}).get("ok", false), "tool permits edited vein")
 owner.advance(4.0)
 check(int(adapter.supply.get_location_resources("satellite_crash").get_site_snapshot(id).get("remaining", -1)) == 0, "edited vein depleted")
 check(int(adapter.supply.get_supply_snapshot().inventory["unit:miner:backpack"].items.get("b_benit", 0)) == 5, "edited yield reaches supply")
 var saved: Dictionary = adapter.supply.export_state()
 var restored = SUPPLY.new()
 check(restored.restore_state(saved).get("ok", false), "real supply owner restores exported state")
 check(int(restored.get_location_resources("satellite_crash").get_site_snapshot(id).get("remaining", -1)) == 0, "restored stock remains depleted")
 check(not restored.get_location_resources("satellite_crash").get_site_snapshot("iron_ridge_01").is_empty(), "standard stock remains present")
 mission.free(); adapter.free()
 print("P6_EDITED_SATELLITE checks=",checks," failures=",failures)
 quit(1 if failures else 0)

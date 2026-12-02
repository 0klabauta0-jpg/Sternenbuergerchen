extends SceneTree

const SUPPLY = preload("res://scripts/core/singleplayer_supply_state.gd")
const OWNER = preload("res://scripts/core/location_resource_runtime.gd")
const TERRAIN = preload("res://scripts/terrain/terrain_registry.gd")
const GUARD = preload("res://scripts/tests/review2_isolated_user_guard.gd")

class Adapter:
	extends Node
	var supply = SUPPLY.new()
	func get_location_resource_stock(location: String) -> RefCounted: return supply.get_location_resources(location)
	func register_editor_resource_sites(location: String, defs: Dictionary) -> Dictionary: return supply.register_editor_resource_sites(location, defs)

class ScenarioSetup:
	extends Node
	var sites: Dictionary = {}
	func get_editor_resource_sites() -> Dictionary: return sites.duplicate(true)

func _init() -> void:
	call_deferred("_run")

func _site(x: int, amount: int) -> Dictionary:
	var id := "e2_vorkommen_%d_25" % x
	return {"id": id, "name": "Rot-Benit abbauen", "item_id": "b_benit", "quantity": amount, "required_tool": "mining_tool", "duration_seconds": 4.0, "radius_world": 96.0, "discovery_radius_world": 384.0, "grid": [x, 25], "kind": "ore", "visual_type_id": "e2_benit_rot_01", "visual_rotation_degrees": 0.0, "visual_scale": 1.0}

func _run() -> void:
	var isolation: Dictionary = GUARD.verdict_from_environment()
	if not isolation.get("ok", false):
		print("REVIEW_RESOURCE_CONFLICT refused: ", isolation.get("reason", ""))
		quit(2)
		return
	var mission := Node.new()
	root.add_child(mission)
	for child_name in ["TacticalController", "UnitRegistry", "SimulationRoot"]:
		var child := Node.new()
		child.name = child_name
		mission.add_child(child)
	var terrain = TERRAIN.new()
	terrain.name = "TerrainRegistry"
	mission.add_child(terrain)
	terrain.configure_iso_grid(Vector2.ZERO, 64, 32, "hex_axial_v1")
	var adapter := Adapter.new()
	root.add_child(adapter)
	adapter.supply.configure([])
	var old := _site(31, 5)
	adapter.supply.register_editor_resource_sites("satellite_crash", {old.id: old})
	var stock: RefCounted = adapter.supply.get_location_resources("satellite_crash")
	stock.discover(old.id)
	var restored_state := {"version": 1, "location_id": "satellite_crash", "sites": stock.export_state()}
	stock.consume(old.id)
	var before: Dictionary = stock.get_site_snapshot(old.id)
	var changed := _site(31, 9)
	var additional := _site(32, 5)
	var owner = OWNER.new()
	mission.add_child(owner)
	var result: Dictionary = owner.configure(mission, adapter, "satellite_crash", {}, {changed.id: changed, additional.id: additional})
	var preserved: bool = stock.get_site_snapshot(old.id) == before
	var standard: bool = not stock.get_site_snapshot("iron_ridge_01").is_empty()
	var extra: bool = not stock.get_site_snapshot(additional.id).is_empty()
	var warned: bool = not String(result.get("warning", "")).is_empty()
	var restored_owner = OWNER.new()
	mission.add_child(restored_owner)
	var restored: Dictionary = restored_owner.configure(mission, adapter, "satellite_crash", restored_state, {changed.id: changed, additional.id: additional})
	var continued: bool = restored.get("ok", false) and stock.get_site_snapshot(old.id) == before
	var setup := ScenarioSetup.new()
	setup.name = "MissionSetup"
	setup.sites = {changed.id: changed, additional.id: additional}
	mission.add_child(setup)
	var actual_adapter: Node = load("res://scripts/meta/singleplayer_runtime_adapter.gd").new()
	actual_adapter.set("_supply", adapter.supply)
	actual_adapter.call("register_location_resources", mission, "satellite_crash")
	var owners: Dictionary = actual_adapter.get("_resource_owners")
	var actual_owner: Node = owners.get("satellite_crash")
	var adapter_keeps_owner: bool = is_instance_valid(actual_owner) and not String(actual_owner.get_snapshot().message).is_empty()
	var ok: bool = result.get("ok", false) and preserved and standard and extra and warned and continued and adapter_keeps_owner
	print("REVIEW_RESOURCE_CONFLICT result=%s preserved=%s standard=%s extra=%s warned=%s continued=%s adapter_owner=%s %s" % [str(result), str(preserved), str(standard), str(extra), str(warned), str(continued), str(adapter_keeps_owner), "PASS" if ok else "FAIL"])
	actual_adapter.free()
	mission.free()
	adapter.free()
	quit(0 if ok else 1)

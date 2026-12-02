extends SceneTree
## Measures the real resource owner and supply stock after loading the campaign map.
const FIX = preload("res://scripts/tests/benit_live_kampagne_20261202_verifier.gd")
const MAP = preload("res://scripts/terrain/terrain_map_data.gd")
const TERRAIN = preload("res://scripts/terrain/terrain_registry.gd")
const REGISTRY = preload("res://scripts/registries/unit_registry.gd")
const OWNER = preload("res://scripts/core/location_resource_runtime.gd")
const GUARD = preload("res://scripts/tests/review2_isolated_user_guard.gd")

func _init() -> void: call_deferred("_run")

## The pre-change projection, with its repeated _sites getter, against the same real owner.
func _old_projection(owner: Node) -> Dictionary:
	var visible: Array = []
	for id in owner.get("_sites"):
		if not bool(owner.get("_sites")[id].discovered): continue
		var entry: Dictionary = owner.get("_definitions")[id].duplicate(true)
		entry.merge({"site_id":String(id),"remaining":int(owner.get("_sites")[id].remaining),"world_position":owner.get("_positions")[id]}, true)
		visible.append(entry)
	return {"location_id":owner.get("_location_id"),"sites":visible,"active_use":owner.get("_active").duplicate(true),"message":owner.get("_message"),"revision":owner.get("_revision")}

func _run() -> void:
	if not GUARD.verdict_from_environment().get("ok", false):
		print("REAL_RESOURCE refused: isolated profile required"); quit(2); return
	var mission := Node.new(); root.add_child(mission)
	var simulation := Node.new(); simulation.name = "SimulationRoot"; mission.add_child(simulation)
	var controller = FIX.Controller.new(); controller.name = "TacticalController"; mission.add_child(controller)
	var registry = REGISTRY.new(); registry.name = "UnitRegistry"; mission.add_child(registry)
	var terrain = TERRAIN.new(); terrain.name = "TerrainRegistry"; mission.add_child(terrain)
	var map = MAP.load_from_file("res://maps/satellite_crash_site.json")
	terrain.configure_iso_grid(map.get_grid_origin(), 64, 32, "hex_axial_v1")
	for tile in map.get_tiles(): terrain.register_tile(tile)
	var failures := 0
	for count in [0, 100]:
		var adapter = FIX.Adapter.new(); root.add_child(adapter); adapter.supply.configure([])
		var extras := {}
		for i in count:
			var x: int = 100 + int(i) % 10
			var y: int = 100 + int(int(i) / 10.0)
			var id := "e2_vorkommen_%d_%d" % [x, y]
			extras[id] = {"id":id,"name":"Rot-Benit abbauen","item_id":"b_benit","quantity":5,"required_tool":"mining_tool","duration_seconds":4.0,"radius_world":96.0,"discovery_radius_world":384.0,"grid":[x,y],"kind":"ore","visual_type_id":"e2_benit_rot_01","visual_rotation_degrees":0.0,"visual_scale":1.0}
		var owner = OWNER.new(); simulation.add_child(owner)
		var configured: Dictionary = owner.configure(mission, adapter, "satellite_crash", {}, extras)
		if not configured.get("ok", false):
			print("REAL_RESOURCE configuration failed: ", configured); failures += 1
		else:
			owner.set_process(false)
			var stock: RefCounted = owner.get("_stock")
			var definitions: Dictionary = owner.get("_definitions")
			for id in definitions: stock.discover(id)
			var samples: Array[int] = []
			var old_samples: Array[int] = []
			owner.get_snapshot()
			_old_projection(owner)
			var valid := true
			for sample in 30:
				var old_started := Time.get_ticks_usec()
				var old_result := _old_projection(owner)
				old_samples.append(Time.get_ticks_usec() - old_started)
				var started := Time.get_ticks_usec()
				var result: Dictionary = owner.get_snapshot()
				samples.append(Time.get_ticks_usec() - started)
				valid = valid and result.sites.size() == definitions.size() and old_result == result
			samples.sort()
			old_samples.sort()
			valid = valid and definitions.size() == count + 3
			print("REAL_RESOURCE campaign_map=satellite_crash editor_added=%d visible=%d old_median_us=%.1f old_p95_us=%d old_samples=%s new_median_us=%.1f new_p95_us=%d new_samples=%s %s" % [count, definitions.size(), float(old_samples[14] + old_samples[15]) / 2.0, old_samples[28], str(old_samples), float(samples[14] + samples[15]) / 2.0, samples[28], str(samples), "PASS" if valid else "FAIL"])
			if not valid: failures += 1
		owner.free(); adapter.free()
	mission.free()
	print("REAL_RESOURCE failures=", failures)
	quit(1 if failures else 0)

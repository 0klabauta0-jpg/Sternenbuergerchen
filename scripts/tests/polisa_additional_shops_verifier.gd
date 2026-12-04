extends "res://scripts/tests/polisa_verwaltung_verifier.gd"

const DESTINATIONS := [
	{"id": "engineering", "outside": Vector2i(57,-81), "inside": Vector2i(60,-87), "door": Vector2(16,-2), "along_x": false},
	{"id": "supplies", "outside": Vector2i(18,-69), "inside": Vector2i(13,-69), "door": Vector2(-18,10), "along_x": true},
	{"id": "freight", "outside": Vector2i(51,-69), "inside": Vector2i(57,-69), "door": Vector2(18,10), "along_x": true},
]

func _run() -> void:
	if not ISOLATION.require_isolated_user_data(): return
	if not await _open_polisa_campaign():
		await _finish()
		return
	var rig := await _land_at_polisa("administration_terminal")
	if rig.is_empty():
		await _finish()
		return
	var controller: Node = rig.controller
	var terrain: Node = rig.terrain
	var expected_revision := OS.get_environment("SB_POLISAR_EXPECT_REVISION")
	if expected_revision.is_empty():
		expected_revision = CLINIC_FITOUT_REVISION
	var actual_revision: String = Dictionary(rig.map.get("_extension_metadata")).get("place_world", {}).get("layout_revision", "")
	if not _check(actual_revision == expected_revision, "Normal Polisar entry loads the expected map revision"):
		await _finish()
		return
	if not _check(await _wait(func(): return bool(controller.call("get_polisa_administration_access",_craft_id).get("can_walk",false)), TIMEOUT_MS), "Landed crew can start a ground walk"):
		await _finish()
		return
	var access: Dictionary = controller.call("get_polisa_administration_access", _craft_id)
	var unit_id := String(access.get("approach_unit_id", ""))
	var actor: Node = rig.simulation.call("_resolve_known_unit", unit_id)
	if _check(is_instance_valid(actor), "Find regular crew member in simulation registry"):
		for original: Dictionary in DESTINATIONS:
			var shop := _network_shop_geometry(rig, original)
			for phase: String in ["outside", "inside"]:
				var goal: Vector2i = shop[phase]
				if not _check(bool(terrain.call("is_walkable", goal)), shop.id + " " + phase + " walkable"):
					continue
				if not _check(bool(controller.call("_send_direct_unit_command", actor, "move", terrain.call("grid_to_world", goal))), shop.id + " " + phase + " accepts regular move"):
					continue
				await _trace_shop(rig, unit_id, goal, shop, phase == "inside")
	await _finish()

func _trace_shop(rig: Dictionary, unit_id: String, goal: Vector2i, shop: Dictionary, must_cross: bool) -> void:
	var seen := {}
	var gate := Vector2i(999,999)
	var ok := false
	var deadline := Time.get_ticks_msec() + 90000
	while Time.get_ticks_msec() < deadline:
		var state: Dictionary = rig.simulation.call("get_hex_unit_state", unit_id)
		if not state.is_empty():
			var grid: Vector2i = state.grid
			seen[grid] = true
			var relative: Vector2 = STATION.iso_to_plane(rig.terrain.call("grid_to_world", grid)) - STATION_ORIGIN - shop.door
			var door_relative := Vector2(relative.y, relative.x) if shop.along_x else relative
			if absf(door_relative.x) <= 2.05 and absf(door_relative.y) <= 0.8:
				gate = grid
			if grid == goal:
				ok = true
				break
		await process_frame
	print("POLISAR_SHOPS_EXTRA goal ", shop.id, " ", goal, " travel_cells=", seen.size(), " threshold=", gate)
	_check(ok and (not must_cross or gate.x != 999), shop.id + " reaches regular " + ("inside through opening" if must_cross else "lobby approach"))

extends "res://scripts/tests/fireteam_formation_ship_mask_verifier.gd"
## Controlled owner fixture; separate from the natural Kestrel playthrough.

class ArrivedOwner extends Node:
	var terrain: Node
	var mask := {"ok": true, "blocked_cells": []}
	func _get_hex_respawn_ship_mask() -> Dictionary: return mask
	func get_hex_ground_terrain_registry() -> Node: return terrain
	func is_hex_ground_runtime_active() -> bool: return true
	func has_hex_position_arrived(_id: String, _position: Vector2, _token: String) -> bool: return true

class EmptyRegistry extends Node:
	func get_all_units() -> Array: return []

class GuardSim extends Node:
	var is_processing_tick := false
	var tick_notification_busy := false
	var command_queue := []
	var effects_queue := []
	var tick_counter := 0
	var registry: Node
	func get_unit_registry() -> Node: return registry
	func is_hex_ground_runtime_active() -> bool: return false
	func is_checkpoint_tick_notification_busy() -> bool: return tick_notification_busy

class GuardDriver extends Node:
	var enemy_wave_controller_path := NodePath()
	func _get_enemy_wave_controller() -> Node: return null
	var _combat_finished := false
	var _current_tick := 0
	var _objective_owned_since_tick := -1
	var _queued_bleedout_by_unit_id := {}
	var _detection_progress := {}
	var _enemy_patrol_paths_by_unit_id := {}
	var _enemy_security_states_by_group_id := {}
	var _enemy_team_tactics_states_by_group_id := {}
	var _mission_interaction_runtime_states := {}
	var _mission_scenario_runtime_step_states := {}
	var _combat_outcome_by_fire_event_id := {}

class GuardController extends Node:
	var _order_plans_by_key := {}
	var _area_orders_by_id := {}
	var _fireteam_movement_controller

func _run() -> void:
	var target_grid := Vector2i(6, 3)
	var hull := _rings(target_grid, 1)
	var rig := _make_rig(hull)
	var fmc := FMC.new()
	var actors := [rig.units.get_unit("fa_a"), rig.units.get_unit("fa_b")]
	var started: Dictionary = fmc.start_execution("ft1", "move", 0, rig.terrain.grid_to_world(target_grid), null, actors, actors[0], rig.sim, rig.terrain)
	var state: Dictionary = fmc._execution_by_fireteam.get("ft1", {})
	var escaped := PackedStringArray(state.get("current_hull_escape_unit_ids", []))
	_check(started.get("started", false) and not escaped.is_empty(), "actual two-person stage records its hull escape")
	if not escaped.is_empty():
		var records: Array = fmc._build_member_records(actors, actors[0])
		var id := String(escaped[0])
		var original := Vector2(state.current_target_positions[id])
		var producer = rig.scene.get_node("TacticalController")
		producer.cells = hull.duplicate()
		producer.cells.append(rig.terrain.world_to_grid(original))
		fmc._reissue_current_stage(state, records, rig.sim, rig.terrain)
		_check(Vector2(state.current_target_positions[id]) == original, "newly blocked escape does not publish an invented replacement")
		_check(not fmc._are_current_targets_reached(state, records, rig.sim), "newly blocked escape cannot complete its stage")
		producer.registry_id = 0
		fmc._reissue_current_stage(state, records, rig.sim, rig.terrain)
		_check(not fmc._are_current_targets_reached(state, records, rig.sim), "invalid mask cannot complete its stage")
		producer.registry_id = rig.terrain.get_instance_id()
		producer.cells = hull
		fmc._reissue_current_stage(state, records, rig.sim, rig.terrain)
		_check(not producer.cells.has(rig.terrain.world_to_grid(Vector2(state.current_target_positions[id]))), "restored mask keeps the escape goal outside the hull")
		# Force only the arrival owner's answer in this isolated contract fixture:
		# it proves mask validation runs even when arrival already reports true.
		var owner := ArrivedOwner.new()
		owner.terrain = rig.terrain
		_check(fmc._are_current_targets_reached(state, records, owner), "arrival owner true permits a free escape goal")
		owner.mask = {"ok": true, "blocked_cells": [rig.terrain.world_to_grid(Vector2(state.current_target_positions[id]))]}
		_check(not fmc._are_current_targets_reached(state, records, owner), "blocked mask overrides an already-true arrival")
		owner.mask = {"ok": false}
		_check(not fmc._are_current_targets_reached(state, records, owner), "invalid mask overrides an already-true arrival")
		owner.free()
		# Isolate the shared V1/V4 lifecycle gate: no enemies, active actor
		# commands or other pending work can mask the actual stage owner.
		var guard_scene := Node.new()
		var guard_sim := GuardSim.new()
		var registry := EmptyRegistry.new()
		var driver := GuardDriver.new()
		var guard_controller := GuardController.new()
		guard_controller.name = "TacticalController"
		guard_controller._fireteam_movement_controller = fmc
		guard_sim.registry = registry
		guard_scene.add_child(guard_sim)
		guard_scene.add_child(registry)
		guard_scene.add_child(driver)
		guard_scene.add_child(guard_controller)
		var lifecycle = load("res://scripts/mission/stable_mission_lifecycle_checkpoint.gd").new()
		var blocked: Dictionary = lifecycle._guard(guard_sim, driver)
		_check(String(blocked.get("reason", "")) == "mission_movement_pending", "shared no-enemy lifecycle gate rejects the actual marked stage owner")
		guard_controller._fireteam_movement_controller = FMC.new()
		_check(lifecycle._guard(guard_sim, driver).get("ok", false), "same lifecycle fixture permits an empty movement owner")
		guard_sim.tick_notification_busy = true
		_check(lifecycle._guard(guard_sim, driver).get("reason", "") == "mission_lifecycle_busy", "same lifecycle fixture rejects busy tick notification")
		guard_scene.free()
	rig.scene.free()
	print("KESTREL_DYNAMIC_MASK passed=%d failed=%d" % [passed, failed])
	quit(1 if failed else 0)

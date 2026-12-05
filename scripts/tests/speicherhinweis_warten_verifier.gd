extends SceneTree
## S5: Speicherhinweis nennt das Warten; Bewegungs-Sperre loest sich nach Ankunft; Gegenprobe haengender Befehl.
const PROJECTION = preload("res://scripts/meta/campaign_save_projection.gd")
const MOVE = preload("res://scripts/core/hex_movement_command_runtime.gd")
const GROUND = preload("res://scripts/core/hex_ground_runtime.gd")
const REGISTRY = preload("res://scripts/terrain/terrain_registry.gd")
const TILE = preload("res://scripts/terrain/terrain_tile_data.gd")
const UNITS = preload("res://scripts/registries/unit_registry.gd")
const BASE = preload("res://scripts/core/base_personnel_actor.gd")

var _passed := 0
var _failed := 0

class Owner extends Node:
	const MOVE_SPEED_PER_SECOND = 80.0
	var tick_counter := 0
	var context := 1
	var navigation_budget_enabled := false
	var navigation_max_new_path_queries_per_tick := 4
	var units
	var ground
	var known: Dictionary = {}
	func _get_hex_respawn_ship_mask() -> Dictionary: return {"ok": true, "blocked_cells": [], "source_signature": "[]"}
	func get_hex_ground_context_revision() -> int: return context
	func _get_unit_registry(): return units
	func _resolve_known_unit_for_contract(id: String):
		var actor = known.get(id)
		return actor if is_instance_valid(actor) else units.get_unit(id)
	func _extract_move_speed_factor(command: Dictionary, _actor) -> float: return float(command.get("move_speed_factor", 1.0))
	func _build_navigation_cost_options(_command: Dictionary, _registry) -> Dictionary: return {}
	func create_regional_navigation_search(from_grid: Vector2i, to_grid: Vector2i, registry, options: Dictionary = {}):
		return preload("res://scripts/terrain/terrain_pathfinder.gd").RegionalHexSearch.new(from_grid, to_grid, registry.get_revision(), options, registry)
	func _note_regional_navigation_backend(_search) -> String: return "gdscript"
	func _commit_hex_movement_facing(id: String, direction: int) -> void: ground.commit_facing(id, direction)
	func commit_hex_ground_plan(plan: Dictionary, revision: int) -> Dictionary: return ground.commit_plan(plan, revision)
	func stop_hex_ground_units(ids: PackedStringArray, reason: String) -> Dictionary: return ground.stop_units(ids, reason)

func _init() -> void:
	call_deferred("_run")

func _check(ok: bool, label: String) -> void:
	if ok: _passed += 1
	else: _failed += 1
	print("PASS: " if ok else "FAIL: ", label)

## Baut eine Zeile Felder 0..5; der Befehl geht fuer Einheit "a" von (0,0) nach goal_cell. isolated_goal: Zielfeld ohne Anschluss.
func _rig(goal_cell: Vector2i, isolated_goal: bool) -> Dictionary:
	var owner := Owner.new()
	root.add_child(owner)
	var terrain = REGISTRY.new()
	owner.add_child(terrain)
	terrain.configure_iso_grid(Vector2.ZERO, 64, 32, "hex_axial_v1")
	for q in range(4):
		terrain.register_tile(TILE.new({"tile_id": "%d_0" % q, "grid_position": Vector2i(q, 0), "walkable": true}))
	if isolated_goal:
		terrain.register_tile(TILE.new({"tile_id": "far", "grid_position": goal_cell, "walkable": true}))
	var units = UNITS.new()
	owner.add_child(units)
	owner.units = units
	var ground = GROUND.new()
	ground.configure(terrain, "save-wait", 0)
	owner.ground = ground
	var actor = BASE.new()
	actor.unit_id = "a"
	owner.add_child(actor)
	units.register_unit("a", actor)
	owner.known["a"] = actor
	var placements: Array[Dictionary] = [{"unit_id": "a", "grid": Vector2i.ZERO}]
	ground.admit_units(placements)
	var movement = MOVE.new()
	movement.configure(owner, terrain, ground)
	var goal: Vector2 = terrain.grid_to_world(goal_cell) + Vector2(0.125, 0.0625)
	var staged: Dictionary = movement.stage_move({"type": "move_to_position", "unit_id": "a", "team_id": "blue", "target_position": goal, "priority": 5, "command_token": "src-a", "move_speed_factor": 1.0, "movement_posture": "tactical", "fire_rule": "return", "requeue_until_target": true}, units.get_unit("a"))
	return {"owner": owner, "movement": movement, "ground": ground, "staged": staged}

func _step(r: Dictionary) -> void:
	r.owner.tick_counter += 1
	var events: Array = r.ground.advance_tick(r.owner.tick_counter)
	r.movement.notify_ground_events(events)
	r.movement.tick(0.1)

## Dieselbe Bedingung wie hex_checkpoint_transaction.gd (mission_movement_pending): offener Befehl oder laufendes Wegstueck.
func _movement_pending(r: Dictionary) -> bool:
	for intent in r.movement.export_state().get("accepted_intents", []):
		if not String(intent.status) in ["arrived", "canceled"]: return true
	return not Array(r.ground.export_state().get("active_segments", [])).is_empty()

func _run() -> void:
	# (a) Texte nennen das Warten
	var move_text: String = PROJECTION.blocked_text("mission_movement_pending")
	var contact_text: String = PROJECTION.blocked_text("mission_enemy_contact_unsupported")
	var waves_text: String = PROJECTION.blocked_text("mission_enemy_unsupported")
	var pause_text: String = PROJECTION.blocked_text("mission_fire_pause_required")
	_check(move_text.contains("Bewegung abwarten"), "Bewegung: Text nennt das Abwarten: " + move_text)
	_check(contact_text.contains("warten, bis") and contact_text.contains("streife"), "Streife: Text nennt, worauf zu warten ist: " + contact_text)
	_check(waves_text.contains("warten, bis") and waves_text.contains("Gegnerwellen"), "Wellen: Text nennt, worauf zu warten ist: " + waves_text)
	_check(pause_text.contains("Feuerpause") and pause_text.contains("10 Sekunden"), "Feuerpause: Text nennt Feuerpause und Dauer")
	# (b) Bewegung sperrt, nach Ankunft nicht mehr
	var r: Dictionary = _rig(Vector2i(3, 0), false)
	_check(r.staged.get("ok", false), "Bewegungsbefehl angenommen")
	_step(r)
	_check(_movement_pending(r), "Nach dem Befehl: Speichern gesperrt (Bewegung offen)")
	var arrived := false
	for i in range(600):
		_step(r)
		if r.movement.has_arrived("a", String(r.movement.get_readout("a").get("command_id", ""))):
			arrived = true
			break
	for i in range(20): _step(r)
	_check(arrived, "Einheit erreicht das Ziel")
	_check(not _movement_pending(r), "Nach Ankunft: Sperre mission_movement_pending loest sich")
	r.owner.free()
	# (c) Gegenprobe: Ziel ohne Anschluss
	var h: Dictionary = _rig(Vector2i(5, 0), true)
	for i in range(400): _step(h)
	var readout: Dictionary = h.movement.get_readout("a") if h.staged.get("ok", false) else {}
	print("INFO Gegenprobe staged_ok=", h.staged.get("ok", false), " readout=", readout, " pending=", _movement_pending(h) if h.staged.get("ok", false) else "n/a")
	if h.staged.get("ok", false):
		var sticky: bool = _movement_pending(h)
		print("BEFUND: haengender Befehl (%s/%s) sperrt Speichern %s" % [readout.get("status", ""), readout.get("reason", ""), "DAUERHAFT" if sticky else "nicht"])
	else:
		print("BEFUND: Befehl zu unerreichbarem Ziel wird gar nicht angenommen (", h.staged.get("reason", ""), "); keine dauerhafte Sperre")
	h.owner.free()
	print("=== RESULTS: %d passed, %d failed ===" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)

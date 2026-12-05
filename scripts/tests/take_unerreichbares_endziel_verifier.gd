extends "res://scripts/tests/hex_ground_lifecycle_verifier.gd"
## Windbruch (SPIELFEHLER_EINSATZ_2026_12_05): Ist das ENDziel eines Nehmen-Befehls
## fuer die Hex-Bewegung unerreichbar, laeuft der Trupp auf das naechste erreichbare
## Feld und der Befehl schliesst dort ab, statt still stehen zu bleiben.
const ACTOR=preload("res://scripts/npc/test_unit.gd")
const MOVEMENT=preload("res://scripts/tactical/fireteam_movement_controller.gd")

func _run()->void:
	_test_unreachable_final_take_goal()
	print("=== RESULTS: %d passed, %d failed ==="%[passed,failed])
	quit(0 if failed==0 and passed>0 else 1)

func _rig(cells:Array)->Dictionary:
	var scene=Node.new()
	root.add_child(scene)
	var terrain=REGISTRY.new()
	scene.add_child(terrain)
	terrain.configure_iso_grid(Vector2.ZERO,64,32,"hex_axial_v1")
	for cell in cells:
		terrain.register_tile(TILE.new({"grid_position":cell,"tile_id":str(cell),"explicit_hex_ramps":true}))
	var units=UNITS.new()
	scene.add_child(units)
	var sim=SIM.new()
	scene.add_child(sim)
	sim.unit_registry_path=sim.get_path_to(units)
	sim.terrain_registry_path=sim.get_path_to(terrain)
	var map=MAP.create_empty("take_endziel",Vector2i(12,3),Vector2.ZERO,64,32,3,"hex_axial_v1")
	map.set_tactical_grid_rules("hex_tactical_v1")
	sim.configure_hex_ground_runtime(map,terrain)
	sim.set_physics_process(false)
	return {"scene":scene,"terrain":terrain,"units":units,"sim":sim}

func _test_unreachable_final_take_goal()->void:
	# Ein Gang (0..6,0) und ein abgeschnittenes Feld (8,0): begehbar, aber ohne Weg.
	var cells:Array=[]
	for x in range(7):cells.append(Vector2i(x,0))
	cells.append(Vector2i(8,0))
	var rig:=_rig(cells)
	var actor:=ACTOR.new()
	actor.unit_id="take_member"
	actor.team_id="team_alpha"
	actor.fireteam_id="ft1"
	actor.is_fireteam_lead=true
	rig.scene.add_child(actor)
	actor.set_physics_process(false)
	rig.units.register_unit(actor.unit_id,actor)
	rig.sim.register_known_unit(actor.unit_id,actor)
	_check(rig.sim.admit_hex_ground_actor_group(PackedStringArray([actor.unit_id]),Vector2i.ZERO).ok,"Truppfuehrer steht auf (0,0)")
	var movement=MOVEMENT.new()
	var final_goal:Vector2=rig.terrain.grid_to_world(Vector2i(8,0))
	var started:Dictionary=movement.start_execution("ft1","take",0,final_goal,null,[actor],actor,rig.sim,rig.terrain)
	_check(started.get("started",false),"Nehmen startet eine Bewegung")
	var state:Dictionary=movement._execution_by_fireteam["ft1"]
	# Letzte Etappe: Anker liegt auf dem Endziel.
	state.final_target_position=final_goal
	state.current_anchor_target_position=final_goal
	state.current_target_positions[actor.unit_id]=final_goal
	movement._reissue_current_stage(state,movement._build_member_records([actor],actor),rig.sim,rig.terrain)
	for tick in range(8):rig.sim._physics_process(0.1)
	var before:Dictionary=rig.sim.get_hex_movement_readout(actor.unit_id)
	_check(before.get("reason")=="unreachable_target","Hex-Bewegung meldet das Endziel als unerreichbar")
	var repaired=movement._repair_unreachable_take_goal(state,rig.sim,rig.terrain,actor.unit_id,final_goal)
	_check(repaired is Vector2,"Unerreichbares Endziel bekommt einen Ausweichplatz")
	_check(repaired is Vector2 and rig.terrain.world_to_grid(repaired)==Vector2i(6,0),
		"Ausweichplatz ist das erreichbare Feld am naechsten am Endziel, auch weiter als vier Schritte (war %s)"%[str(rig.terrain.world_to_grid(repaired)) if repaired is Vector2 else "null"])
	state.erase("unreachable_take_attempts")
	var finished:=false
	for round in range(12):
		var result:Dictionary=movement.update_execution("ft1",[actor],actor,rig.sim,rig.terrain)
		if result.get("finished",false):
			finished=true
			break
		for tick in range(20):rig.sim._physics_process(0.1)
	_check(rig.sim.get_hex_unit_state(actor.unit_id).grid==Vector2i(6,0),"Trupp laeuft wirklich bis (6,0) (steht auf %s)"%[str(rig.sim.get_hex_unit_state(actor.unit_id).grid)])
	_check(finished,"Nehmen schliesst am Ausweichplatz ab statt still zu warten")
	rig.scene.free()

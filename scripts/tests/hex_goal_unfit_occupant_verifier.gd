extends SceneTree
## Stillstand-Befund 1e-B: Ein Bewegungsziel, das ein NICHT fitter Besetzer
## (niedergestreckt/tot) haelt, wird von der Bewegungs-Laufzeit auf eine freie
## Nachbarzelle umgelenkt. Fitte Besetzer bleiben ein Grund zu warten.
const SIM=preload("res://scripts/core/simulation_root.gd")
const MAP=preload("res://scripts/terrain/terrain_map_data.gd")
const REGISTRY=preload("res://scripts/terrain/terrain_registry.gd")
const UNITS=preload("res://scripts/registries/unit_registry.gd")
const TILE=preload("res://scripts/terrain/terrain_tile_data.gd")
const HEX=preload("res://scripts/terrain/hex_grid.gd")
var passed:=0
var failed:=0
class CMD extends RefCounted:
	var command_type:="move_to_position"
	var target_position:Vector2
	var command_token:=""
class Actor extends Node2D:
	var unit_id:String
	var current_command:RefCounted
	var target_position:Vector2
	var vital_state:="fit"
	var health:=100
	func get_unit_id():return unit_id
	func get_team_id():return "blue"
	func get_vital_state():return vital_state
	func get_current_unit_command():return current_command
	func assign_unit_command(value):current_command=value
	func set_target_position(value):target_position=value
	func get_target_position():return target_position
	func get_move_speed_factor():return 1.0
	func get_combat_speed_multiplier():return 1.0
	func refresh_terrain_readability():pass
	func get_health():return health
	func apply_damage(_amount:int,_context:Dictionary={}):return true
func _init()->void:call_deferred("_run")
func _check(value:bool,label:String)->void:
	if value:passed+=1
	else:failed+=1
	print("PASS: " if value else "FAIL: ",label)
func _command(id:String,target:Vector2,token:String)->Dictionary:
	return {"type":"move_to_position","unit_id":id,"team_id":"blue","target_position":target,"move_speed_factor":1.0,"command_token":token,"requeue_until_target":true}
# tiles: Array of Vector2i; units: Array of {id,grid,vital}
func _rig(size:Vector2i,tiles:Array,units:Array)->Dictionary:
	var terrain=REGISTRY.new()
	root.add_child(terrain)
	terrain.configure_iso_grid(Vector2.ZERO,64,32,"hex_axial_v1")
	for grid in tiles:terrain.register_tile(TILE.new({"tile_id":"%d_%d"%[grid.x,grid.y],"grid_position":grid}))
	var registry=UNITS.new()
	root.add_child(registry)
	var sim=SIM.new()
	root.add_child(sim)
	sim.unit_registry_path=sim.get_path_to(registry)
	sim.terrain_registry_path=sim.get_path_to(terrain)
	sim.local_avoidance_enabled=true
	sim.unit_minimum_spacing_enabled=true
	sim.bottleneck_reservation_enabled=true
	var map=MAP.create_empty("goal_unfit",size,Vector2.ZERO,64,32,3,"hex_axial_v1")
	map.set_tactical_grid_rules("hex_tactical_v1")
	sim.configure_hex_ground_runtime(map,terrain)
	var actors:Dictionary={}
	var batch:Array[Dictionary]=[]
	for record in units:
		var actor=Actor.new()
		actor.unit_id=record.id
		root.add_child(actor)
		actor.global_position=terrain.grid_to_world(record.grid)
		registry.register_unit(record.id,actor)
		sim.register_known_unit(record.id,actor)
		actors[record.id]=actor
		batch.append({"unit_id":record.id,"grid":record.grid})
	sim.admit_hex_ground_units(batch)
	for record in units:actors[record.id].vital_state=String(record.get("vital","fit"))
	return {"sim":sim,"terrain":terrain,"registry":registry,"actors":actors}
func _free_rig(rig:Dictionary)->void:
	for actor in rig.actors.values():actor.free()
	rig.sim.free()
	rig.registry.free()
	rig.terrain.free()
func _tiles(width:int,height:int)->Array:
	var tiles:Array=[]
	for x in range(width):
		for y in range(height):tiles.append(Vector2i(x,y))
	return tiles
func _run_ticks(rig:Dictionary,count:int,token:String="")->void:
	for i in range(count):
		rig.sim._physics_process(0.25)
		if token!="" and rig.sim.has_hex_destination_arrived("a",token):break
func _run()->void:
	_test_unfit_goal_redirected()
	_test_fit_occupant_still_waits()
	_test_chain_behind_stuck_waiter()
	_test_chain_behind_stuck_waiter(false)
	_test_no_free_neighbour_keeps_waiting()
	_test_two_units_one_fallen_goal_take_different_cells()
	_test_redirect_tries_next_neighbour()
	_test_redirect_retries_bounded()
	_finish()

## K1: Alle Zellen im Umkreis von 2 um das Ziel sind von Fitten belegt: es gibt keine Ausweichzelle. Die Einheit wartet weiter auf das
## Ziel (target_occupied), das Ziel bleibt das befohlene (kein Umlenken, kein Pendeln), und nichts stuerzt ab.
func _test_no_free_neighbour_keeps_waiting()->void:
	var rig:Dictionary=_rig(Vector2i(5,1),_tiles(5,1),[{"id":"a","grid":Vector2i(0,0)},{"id":"g","grid":Vector2i(2,0)},{"id":"f","grid":Vector2i(3,0)},{"id":"d","grid":Vector2i(4,0),"vital":"down"}])
	var sim=rig.sim
	sim.enqueue_command(_command("a",rig.terrain.grid_to_world(Vector2i(4,0)),"move_a"))
	var goals:Array=[]
	for round in range(8):
		_run_ticks(rig,15)
		goals.append(sim.get_hex_movement_readout("a").get("goal_grid"))
	var readout:Dictionary=sim.get_hex_movement_readout("a")
	print("INFO K1 readout=",readout," grid=",sim.get_hex_unit_state("a").grid," goals=",goals)
	_check(String(readout.get("status",""))=="waiting_reservation" and String(readout.get("reason",""))=="target_occupied","K1: with no free neighbour the unit keeps waiting on target_occupied")
	_check(sim.get_hex_unit_state("a").grid==Vector2i(0,0),"K1: the waiting unit does not move")
	var steady:=true
	for goal in goals:steady=steady and goal==Vector2i(4,0)
	_check(steady,"K1: the goal stays the commanded cell (no redirect to nowhere, no oscillation)")
	_check(not sim.has_hex_position_arrived("a",rig.terrain.grid_to_world(Vector2i(4,0)),"move_a"),"K1: a waiting unit is not reported as arrived")
	_free_rig(rig)

## K2: Zwei Einheiten schicken sich auf dieselbe Zelle, auf der ein Gefallener liegt. Sie duerfen nicht dieselbe Ausweichzelle waehlen
## (die zweite wuerde sonst ewig auf die erste warten): beide kommen an, auf verschiedenen Zellen neben dem Gefallenen.
func _test_two_units_one_fallen_goal_take_different_cells()->void:
	var rig:Dictionary=_rig(Vector2i(6,3),_tiles(6,3),[{"id":"a","grid":Vector2i(0,1)},{"id":"b","grid":Vector2i(0,0)},{"id":"d","grid":Vector2i(3,1),"vital":"down"}])
	var sim=rig.sim
	var target:Vector2=rig.terrain.grid_to_world(Vector2i(3,1))
	sim.enqueue_command(_command("a",target,"move_a"))
	sim.enqueue_command(_command("b",target,"move_b"))
	for i in range(240):
		sim._physics_process(0.25)
		if sim.has_hex_destination_arrived("a","move_a") and sim.has_hex_destination_arrived("b","move_b"):break
	var grid_a:Vector2i=sim.get_hex_unit_state("a").grid
	var grid_b:Vector2i=sim.get_hex_unit_state("b").grid
	print("INFO K2 a=",grid_a," b=",grid_b," readout a=",sim.get_hex_movement_readout("a")," b=",sim.get_hex_movement_readout("b"))
	_check(sim.has_hex_destination_arrived("a","move_a") and sim.has_hex_destination_arrived("b","move_b"),"K2: both units arrive")
	_check(grid_a!=grid_b,"K2: they stand on different cells")
	_check(HEX.distance(grid_a,Vector2i(3,1))<=2 and HEX.distance(grid_b,Vector2i(3,1))<=2 and grid_a!=Vector2i(3,1) and grid_b!=Vector2i(3,1),"K2: both stand close to the fallen, neither on it")
	_check(sim.has_hex_position_arrived("a",target,"move_a") and sim.has_hex_position_arrived("b",target,"move_b"),"K2: both count as arrived for the commanded cell")
	_free_rig(rig)

func _test_unfit_goal_redirected()->void:
	var rig:Dictionary=_rig(Vector2i(6,2),_tiles(6,2),[{"id":"a","grid":Vector2i(0,0)},{"id":"d","grid":Vector2i(3,0),"vital":"down"}])
	var sim=rig.sim
	sim.enqueue_command(_command("a",rig.terrain.grid_to_world(Vector2i(3,0)),"move_a"))
	_run_ticks(rig,160,"move_a")
	var readout:Dictionary=sim.get_hex_movement_readout("a")
	print("INFO redirect readout=",readout," grid=",sim.get_hex_unit_state("a").grid)
	_check(String(readout.get("reason",""))!="target_occupied","goal on a downed unit is not left waiting on target_occupied")
	_check(String(readout.get("status",""))=="arrived" and sim.has_hex_destination_arrived("a","move_a"),"unit arrives on a free neighbour of the fallen")
	var grid:Vector2i=sim.get_hex_unit_state("a").grid
	_check(grid!=Vector2i(3,0) and HEX.distance(grid,Vector2i(3,0))==1,"unit stops directly next to the fallen unit")
	_check(sim.get_hex_unit_state("d").grid==Vector2i(3,0),"the fallen unit keeps its own cell")
	# W1: die Ausweichzelle ist das wirksame Ziel. Die Fragen "angekommen?" (Speicherpruefung, Einzelsteuerung) nennen die
	# BEFOHLENE Zelle und muessen trotzdem mit "ja" antworten.
	var original_target:Vector2=rig.terrain.grid_to_world(Vector2i(3,0))
	_check(sim.has_hex_position_arrived("a",original_target,"move_a"),"W1: arrival at the redirect cell counts as arrived for the commanded target")
	var command=CMD.new()
	command.target_position=original_target
	command.command_token="move_a"
	var checkpoint=load("res://scripts/mission/stable_mission_lifecycle_checkpoint.gd").new()
	_check(checkpoint._command_is_stable(sim,rig.actors.a,command),"W1: the save check sees the redirected move as finished (no mission_movement_pending)")
	_check(not sim.has_hex_position_arrived("a",rig.terrain.grid_to_world(Vector2i(5,1)),"move_a"),"W1: an unrelated target is still not arrived")
	var movement=sim.get("_hex_movement_runtime")
	var saved:Dictionary=movement.export_state()
	var prepared:Dictionary=movement.prepare_restore_state(JSON.parse_string(JSON.stringify(saved)))
	_check(prepared.get("ok",false),"a redirected goal still passes real movement save validation")
	# A4: den geladenen Zustand wirklich uebernehmen; danach muss die befohlene Zelle weiter auf die Ausweichzelle zeigen.
	if prepared.get("ok",false):
		var published:Dictionary=movement.publish_prepared_restore(prepared.prepared)
		_check(published.get("ok",false),"A4: the prepared restore of a redirected move publishes")
		_check(movement.effective_goal_for("a","move_a",Vector2i(3,0))==grid,"A4: after load the commanded cell still maps to the redirect cell")
		_check(sim.has_hex_position_arrived("a",original_target,"move_a"),"A4: after load the redirected move counts as arrived for the commanded target")
		_check(checkpoint._command_is_stable(sim,rig.actors.a,command),"A4: after load the next save sees the move as finished (no mission_movement_pending)")
		var actor_command=rig.actors.a.get_current_unit_command()
		_check(actor_command==null or checkpoint._command_is_stable(sim,rig.actors.a,actor_command),"A4: after load the actor's own current command is stable")
		var resaved:Dictionary=movement.export_state()
		var carried:=false
		for intent in resaved.get("accepted_intents",[]):
			if intent.get("unit_id")=="a":carried=intent.get("redirected_from")==[3,0]
		_check(carried,"A4: the next save still carries the commanded cell (redirected_from)")
		var before_id:String=String(sim.get_hex_movement_readout("a").get("command_id",""))
		sim.enqueue_command(_command("a",original_target,"move_a"))
		_run_ticks(rig,4)
		_check(String(sim.get_hex_movement_readout("a").get("command_id",""))==before_id and sim.get_hex_unit_state("a").grid==grid,"A4: re-sending the same command after load keeps the same order and cell")
	_free_rig(rig)

## A5: Die erste Ausweichzelle ist nicht erreichbar (Sackgasse hinter dem Gefallenen). Die Umleitung versucht das naechste Nachbarfeld
## (hoechstens MAX_REDIRECT_RETRIES Mal), ohne je Bild neu zu suchen. Vorlage: Codex review_alternative.gd.
func _test_redirect_tries_next_neighbour()->void:
	var cells:=[Vector2i(0,1),Vector2i(0,2),Vector2i(1,0),Vector2i(2,0),Vector2i(2,1)]
	var rig:Dictionary=_rig(Vector2i(3,3),cells,[{"id":"a","grid":Vector2i(2,1)},{"id":"d","grid":Vector2i(0,1),"vital":"down"}])
	var sim=rig.sim
	var movement=sim.get("_hex_movement_runtime")
	sim.enqueue_command(_command("a",rig.terrain.grid_to_world(Vector2i(0,1)),"move_a"))
	var jobs:=0
	for i in range(160):
		sim._physics_process(0.25)
		jobs+=int(movement.get_audit().get("navigation_jobs_created",0))
		if sim.has_hex_destination_arrived("a","move_a"):break
	var readout:Dictionary=sim.get_hex_movement_readout("a")
	print("INFO A5 readout=",readout," grid=",sim.get_hex_unit_state("a").grid," jobs=",jobs)
	_check(sim.has_hex_destination_arrived("a","move_a") and sim.get_hex_unit_state("a").grid==Vector2i(1,0),"A5: after the dead-end neighbour fails the redirect reaches the next usable neighbour")
	_check(sim.has_hex_position_arrived("a",rig.terrain.grid_to_world(Vector2i(0,1)),"move_a"),"A5: the second redirect cell counts as arrived for the commanded cell")
	_check(jobs<=4,"A5: navigation jobs stay bounded (<=4, got %d)"%jobs)
	_free_rig(rig)

## A5: Keine Ausweichzelle ist erreichbar (Tasche hinter dem Gefallenen, der Zugang steht voll). Nach hoechstens drei weiteren Versuchen
## bleibt der Befehl bei unreachable_target stehen; danach entsteht keine neue Wegsuche mehr (kein Neuversuch je Bild).
func _test_redirect_retries_bounded()->void:
	# Fuenf freie Nachbarn des Gefallenen (2,2) liegen in einer Tasche, die nur ueber ihn oder den fitten f (3,2) erreichbar ist.
	var cells:=[Vector2i(1,2),Vector2i(1,3),Vector2i(2,3),Vector2i(2,1),Vector2i(3,1),Vector2i(2,2),Vector2i(3,2),Vector2i(4,2),Vector2i(5,2)]
	var rig:Dictionary=_rig(Vector2i(6,4),cells,[{"id":"a","grid":Vector2i(5,2)},{"id":"f","grid":Vector2i(3,2)},{"id":"d","grid":Vector2i(2,2),"vital":"down"}])
	var sim=rig.sim
	var movement=sim.get("_hex_movement_runtime")
	sim.enqueue_command(_command("a",rig.terrain.grid_to_world(Vector2i(2,2)),"move_a"))
	var jobs:=0
	var late_jobs:=0
	for i in range(120):
		sim._physics_process(0.25)
		var created:int=int(movement.get_audit().get("navigation_jobs_created",0))
		jobs+=created
		if i>=80:late_jobs+=created
	var readout:Dictionary=sim.get_hex_movement_readout("a")
	print("INFO A5 bounded readout=",readout," grid=",sim.get_hex_unit_state("a").grid," jobs=",jobs," late_jobs=",late_jobs)
	_check(sim.get_hex_unit_state("a").grid==Vector2i(5,2),"A5 bound: the unit does not move when no redirect cell is reachable")
	_check(jobs==1+3,"A5 bound: exactly one initial plus three retry searches (got %d)"%jobs)
	_check(String(readout.get("status",""))=="blocked" and String(readout.get("reason",""))=="unreachable_target","A5 bound: once the retries are spent the order stays on unreachable_target")
	_check(late_jobs==0,"A5 bound: no new search per frame once the retries are spent")
	_check(not sim.has_hex_destination_arrived("a","move_a"),"A5 bound: the order is not reported as arrived")
	_free_rig(rig)

func _test_fit_occupant_still_waits()->void:
	var rig:Dictionary=_rig(Vector2i(6,2),_tiles(6,2),[{"id":"a","grid":Vector2i(0,0)},{"id":"d","grid":Vector2i(3,0)}])
	var sim=rig.sim
	sim.enqueue_command(_command("a",rig.terrain.grid_to_world(Vector2i(3,0)),"move_a"))
	_run_ticks(rig,40)
	var readout:Dictionary=sim.get_hex_movement_readout("a")
	_check(String(readout.get("status",""))=="waiting_reservation" and String(readout.get("reason",""))=="target_occupied","a fit stationary occupant still makes the goal wait")
	_check(sim.get_hex_unit_state("a").grid==Vector2i(0,0),"the waiting unit does not move onto or past a fit occupant")
	_free_rig(rig)

## Kette (Ergaenzung D): c wartet mit target_occupied auf einen fitten, haltenden d.
## a soll hinter c vorbei; die kuerzeste Strecke fuehrt durch c, ein laengerer Umweg existiert.
## c blockiert dauerhaft, also muss die Wegsuche c wie eine ruhende Einheit behandeln.
func _test_chain_behind_stuck_waiter(switch_on:bool=true)->void:
	var rig:Dictionary=_rig(Vector2i(5,3),_tiles(5,3),[{"id":"a","grid":Vector2i(0,1)},{"id":"c","grid":Vector2i(1,1)},{"id":"d","grid":Vector2i(1,2)}])
	var sim=rig.sim
	sim.hex_waiting_units_block=switch_on
	if not switch_on:
		# W2: ohne Schalter (Heimatbasis) gilt das alte Verhalten: der Wartende ist kein Hindernis, a plant durch ihn.
		sim.enqueue_command(_command("c",rig.terrain.grid_to_world(Vector2i(1,2)),"move_c"))
		_run_ticks(rig,8)
		sim.enqueue_command(_command("a",rig.terrain.grid_to_world(Vector2i(3,1)),"move_a"))
		_run_ticks(rig,200,"move_a")
		var off_readout:Dictionary=sim.get_hex_movement_readout("a")
		print("INFO switch off readout a=",off_readout," grid=",sim.get_hex_unit_state("a").grid)
		_check(not sim.has_hex_destination_arrived("a","move_a"),"W2: with the switch off a waiting unit is NOT an obstacle (old behaviour: a does not take the detour)")
		_free_rig(rig)
		return
	sim.enqueue_command(_command("c",rig.terrain.grid_to_world(Vector2i(1,2)),"move_c"))
	_run_ticks(rig,8)
	_check(String(sim.get_hex_movement_readout("c").get("reason",""))=="target_occupied","chain: c waits on the fit holder d")
	sim.enqueue_command(_command("a",rig.terrain.grid_to_world(Vector2i(3,1)),"move_a"))
	_run_ticks(rig,200,"move_a")
	var readout:Dictionary=sim.get_hex_movement_readout("a")
	print("INFO chain readout a=",readout," grid=",sim.get_hex_unit_state("a").grid)
	_check(String(readout.get("reason",""))!="backoff_required","chain: a does not wait on a stuck waiter")
	_check(sim.has_hex_destination_arrived("a","move_a") and sim.get_hex_unit_state("a").grid==Vector2i(3,1),"chain: a takes the detour and arrives")
	_check(sim.get_hex_unit_state("c").grid==Vector2i(1,1),"chain: the waiting unit stays where it is")
	_free_rig(rig)

func _finish()->void:
	print("HEX_GOAL_UNFIT_OCCUPANT passed=%d failed=%d"%[passed,failed])
	quit(0 if failed==0 else 1)

extends SceneTree
## Candidate-only validation, using logged genuine owner output and a copied
## genuine two-ship home. Negative cases change only detached dictionaries;
## no world, source save or live gameplay HP is modified.
const GUARD=preload("res://scripts/tests/review2_isolated_user_guard.gd")
const EQUIPMENT=preload("res://scripts/core/singleplayer_ship_equipment_state.gd")
const CANDIDATE=preload("res://scripts/core/campaign_ship_systems_checkpoint.gd")
const SYSTEMS=preload("res://scripts/tactical/space_component_systems.gd")
const PREPARED=preload("res://scripts/core/campaign_grounded_systems_candidate.gd")
const COMBAT=preload("res://scripts/core/space_combat_state.gd")
const FLEET=preload("res://scripts/core/singleplayer_fleet_travel_state.gd")
const FLIGHT=preload("res://scripts/core/space_flight_state.gd")
var passed:=0
var failed:=0

func _init()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	if ok:passed+=1
	else:failed+=1
	print("PASS " if ok else "FAIL ",label)

func run()->void:
	if not GUARD.verdict_from_environment().get("ok",false):quit(2);return
	var home_path:=OS.get_environment("SB_V4_SCHEMA_SOURCE")
	var log_path:=OS.get_environment("SB_V4_DAMAGE_LOG")
	if not FileAccess.file_exists(home_path) or not FileAccess.file_exists(log_path):quit(2);return
	var home_sha:=FileAccess.get_sha256(home_path)
	var log_sha:=FileAccess.get_sha256(log_path)
	var home:Variant=JSON.parse_string(FileAccess.get_file_as_string(home_path))
	if not home is Dictionary or not home.get("fleet") is Array or home.fleet.size()!=2:quit(2);return
	var marker:="RESCUE_DAMAGE_OWNER home_before_save systems="
	var log:=FileAccess.get_file_as_string(log_path)
	var start:=log.find(marker)
	if start<0:quit(2);return
	start+=marker.length()
	var stop:=log.find(" air_status=",start)
	if stop<0:quit(2);return
	var actual:Variant=JSON.parse_string(log.substr(start,stop-start))
	if not actual is Dictionary or actual.get("state",{}).get("hull")!=1.0:quit(2);return
	var definitions:Array=[]
	var ids:Array=[]
	for ship:Dictionary in home.fleet:
		definitions.append(ship.definition)
		ids.append(ship.definition.craft_id)
	var equipment=EQUIPMENT.new()
	if not equipment.restore_state(home.ship_equipment,definitions,home.supply.requests,home.supply.get("inventory",{})).get("ok",false):quit(2);return
	var known:=String(actual.stats.craft_id)
	# The Godot text log rounds nested floating-point stats. Reconstruct only
	# those stats from the actual equipment owner; retain the logged state and
	# cooldowns. A live full-precision capture is a separate required gate.
	var rebuilt:Dictionary=equipment.get_space_combat_stats(known)
	if not rebuilt.get("ok",false) or rebuilt.get("model_id")!=actual.stats.get("model_id") or rebuilt.get("hull_capacity")!=actual.state.get("hull_capacity"):quit(2);return
	actual.stats=rebuilt
	var unknown:Array=ids.duplicate();unknown.erase(known)
	var block:Dictionary={"version":1,"ships":{known:actual},"unknown_craft_ids":unknown}
	var original_block:=JSON.stringify(block,"",true,true)
	var original_equipment:=equipment.export_state()
	check(CANDIDATE.validate(block,equipment,ids).get("ok",false),"real 1/100 and second unknown fleet ship validate together")
	var second:=String(unknown[0])
	var second_stats:Dictionary=equipment.get_space_combat_stats(second)
	var second_initial:Dictionary=SYSTEMS.initial(second_stats,float(second_stats.hull_capacity))
	if not second_initial.get("ok",false):quit(2);return
	var both:=block.duplicate(true)
	both.unknown_craft_ids=[]
	both.ships[second]={"stats":second_stats,"state":second_initial.state,"cooldowns":{}}
	check(CANDIDATE.validate(both,equipment,ids).get("ok",false),"two known fleet entries validate without active actor registration")
	var bad:=block.duplicate(true);bad.ships[known].state.hull=0.0
	check(not CANDIDATE.validate(bad,equipment,ids).get("ok",false),"destroyed ship cannot be restored as a grounded ship")
	bad=block.duplicate(true);bad.ships[known].state.hull_capacity=101.0
	check(not CANDIDATE.validate(bad,equipment,ids).get("ok",false),"foreign hull capacity rejected")
	bad=block.duplicate(true);bad.ships[known].state.hull_capacity=100.00001
	check(not CANDIDATE.validate(bad,equipment,ids).get("ok",false),"small hull capacity deviation rejected")
	bad=block.duplicate(true);bad.ships[known].stats.model_id="foreign"
	check(not CANDIDATE.validate(bad,equipment,ids).get("ok",false),"foreign equipment rejected")
	bad=block.duplicate(true);bad.ships[known].cooldowns["unknown_slot"]=0.0
	check(not CANDIDATE.validate(bad,equipment,ids).get("ok",false),"unknown weapon slot rejected")
	bad=block.duplicate(true);bad.ships[known].state.shield=100000.0
	check(not CANDIDATE.validate(bad,equipment,ids).get("ok",false),"shield over equipment capacity rejected")
	bad=block.duplicate(true);bad.ships[known].state.hull=-1.0
	check(not CANDIDATE.validate(bad,equipment,ids).get("ok",false),"negative hull rejected")
	bad=block.duplicate(true);bad.ships[known].state.hull=INF
	check(not CANDIDATE.validate(bad,equipment,ids).get("ok",false),"nonfinite hull rejected")
	bad=block.duplicate(true);bad.ships[known].cooldowns["weapon_1"]=-1.0
	check(not CANDIDATE.validate(bad,equipment,ids).get("ok",false),"negative cooldown rejected")
	bad=block.duplicate(true);bad.ships[known].stats.erase("equipment_revision")
	check(not CANDIDATE.validate(bad,equipment,ids).get("ok",false),"missing equipment revision rejected")
	bad=block.duplicate(true);bad.ships[known].stats.equipment_revision=-1
	check(not CANDIDATE.validate(bad,equipment,ids).get("ok",false),"negative equipment revision rejected")
	bad=block.duplicate(true);bad.ships[known].stats.equipment_revision="foreign"
	check(not CANDIDATE.validate(bad,equipment,ids).get("ok",false),"nonnumeric equipment revision rejected")
	bad=block.duplicate(true);bad.ships[known].stats.equipment_revision=0.5
	check(not CANDIDATE.validate(bad,equipment,ids).get("ok",false),"fractional equipment revision rejected")
	bad=block.duplicate(true);bad.unknown_craft_ids=[known]
	check(not CANDIDATE.validate(bad,equipment,ids).get("ok",false),"duplicate known and unknown ship rejected")
	bad=block.duplicate(true);bad.unknown_craft_ids=[]
	check(not CANDIDATE.validate(bad,equipment,ids).get("ok",false),"missing fleet ship rejected")
	bad=block.duplicate(true);bad.unknown_craft_ids=["foreign_ship"]
	check(not CANDIDATE.validate(bad,equipment,ids).get("ok",false),"foreign fleet ship rejected")
	check(not CANDIDATE.validate(block,equipment,[known,known]).get("ok",false),"duplicate authoritative fleet id rejected")
	check(JSON.stringify(block,"",true,true)==original_block and equipment.export_state()==original_equipment,"candidate and equipment owner remain unchanged")
	var combat=COMBAT.new()
	var fleet=FLEET.new()
	if not fleet.configure(4).get("ok",false):quit(2);return
	for id in ids:fleet.register_craft(id)
	var prepared:Dictionary=PREPARED.prepare(combat,fleet,equipment,block)
	check(prepared.get("ok",false),"prepare with real fleet and combat owners")
	if prepared.get("ok",false):
		var first:Dictionary=PREPARED.read(prepared.prepared)
		check(first.get("ok",false) and first.block==block,"prepared owner-bound candidate is readable")
		check(PREPARED.read_for(prepared.prepared,combat,fleet,equipment).get("ok",false),"prospective publication checks all original owner identities")
		check(PREPARED.read_for(prepared.prepared,COMBAT.new(),fleet,equipment).get("reason","")=="grounded_owner_changed","replacement combat owner rejected")
		check(PREPARED.read_for(prepared.prepared,combat,FLEET.new(),equipment).get("reason","")=="grounded_owner_changed","replacement fleet owner rejected")
		check(PREPARED.read_for(prepared.prepared,combat,fleet,EQUIPMENT.new()).get("reason","")=="grounded_owner_changed","replacement equipment owner rejected")
		if first.get("ok",false):
			first.block.ships[known].state.hull=2.0
			check(PREPARED.read(prepared.prepared).block.ships[known].state.hull==1.0,"returned block cannot mutate prepared state")
		fleet.unregister_craft(second)
		check(PREPARED.read(prepared.prepared).get("reason","")=="grounded_candidate_stale","changed fleet blocks stale candidate")
		fleet.register_craft(second)
	var equipment_candidate:Dictionary=PREPARED.prepare(combat,fleet,equipment,block)
	if not equipment_candidate.get("ok",false):quit(2);return
	equipment.register_craft({"craft_id":"other","model_id":"cutlass"})
	check(PREPARED.read(equipment_candidate.prepared).get("reason","")=="grounded_candidate_stale","changed equipment blocks stale candidate")
	if not equipment.restore_state(home.ship_equipment,definitions,home.supply.requests,home.supply.get("inventory",{})).get("ok",false):quit(2);return
	var combat_candidate:Dictionary=PREPARED.prepare(combat,fleet,equipment,block)
	if not combat_candidate.get("ok",false):quit(2);return
	var flight=FLIGHT.new()
	if not flight.configure(known,{"position_plane":Vector2.ZERO,"motion_mode":"tactical"}).get("ok",false):quit(2);return
	if not combat.admit_actor({"craft_id":known,"start_hex":Vector2i.ZERO,"faction_id":"blue","control_domain":"enemy","footprint_hexes":[Vector2i.ZERO]},flight).get("ok",false):quit(2);return
	if not combat.bind_ship_systems(known,equipment.get_space_combat_stats(known),100.0).get("ok",false):quit(2);return
	check(PREPARED.read(combat_candidate.prepared).get("reason","")=="grounded_candidate_stale","changed combat systems block stale candidate")
	var exported:Dictionary=combat.export_systems_for_candidate(ids)
	check(exported.get("ok",false) and exported.block.ships.has(known) and exported.block.unknown_craft_ids==[second],"owner exports scoped known and unknown ships")
	if exported.get("ok",false):
		exported.block.ships[known].state.hull=2.0
		check(combat.get_ship_systems(known).state.hull==100.0,"exported ship state is detached")
	check(not combat.export_systems_for_candidate([known,known]).get("ok",false),"owner export rejects duplicate identities")
	check(not combat.export_systems_for_candidate([""]).get("ok",false),"owner export rejects an empty identity")
	var orphan_fleet:RefCounted=FLEET.new()
	if not orphan_fleet.configure(4).get("ok",false):quit(2);return
	for id in ids:orphan_fleet.register_craft(id)
	var orphan_combat=COMBAT.new()
	var orphan:Dictionary=PREPARED.prepare(orphan_combat,orphan_fleet,equipment,block)
	if not orphan.get("ok",false):quit(2);return
	check(PREPARED.read(orphan.prepared).get("ok",false),"candidate valid while all owners live")
	# No detached candidate may extend the lifetime of a replaced owner.
	orphan_fleet=null
	check(PREPARED.read(orphan.prepared).get("reason","")=="grounded_owner_unavailable","freed owner invalidates candidate")
	var released_id:int=orphan.prepared.get_instance_id()
	check(PREPARED.release(orphan.prepared) and not PREPARED._prepared.has(released_id) and PREPARED.read(orphan.prepared).get("reason","")=="grounded_candidate_unknown","release removes stored snapshots and invalidates handle")
	check(not PREPARED.release(orphan.prepared),"released handle cannot be released twice")
	check(FileAccess.get_sha256(home_path)==home_sha and FileAccess.get_sha256(log_path)==log_sha,"source home and log unchanged")
	print("HOME_SHIP_SYSTEMS_CANDIDATE %d/%d"%[passed,failed]);quit(1 if failed else 0)

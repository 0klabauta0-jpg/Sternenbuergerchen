extends SceneTree
## Candidate-only validation, using logged genuine owner output and a copied
## genuine two-ship home. Negative cases change only detached dictionaries;
## no world, source save or live gameplay HP is modified.
const GUARD=preload("res://scripts/tests/review2_isolated_user_guard.gd")
const EQUIPMENT=preload("res://scripts/core/singleplayer_ship_equipment_state.gd")
const CANDIDATE=preload("res://scripts/core/campaign_ship_systems_checkpoint.gd")
const SYSTEMS=preload("res://scripts/tactical/space_component_systems.gd")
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
	check(FileAccess.get_sha256(home_path)==home_sha and FileAccess.get_sha256(log_path)==log_sha,"source home and log unchanged")
	print("HOME_SHIP_SYSTEMS_CANDIDATE %d/%d"%[passed,failed]);quit(1 if failed else 0)

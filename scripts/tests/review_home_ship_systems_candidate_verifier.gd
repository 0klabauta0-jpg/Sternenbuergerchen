extends SceneTree
## Candidate-only validation, using logged genuine owner output and a copied
## genuine two-ship home. Negative cases change only detached dictionaries;
## no world, source save or live gameplay HP is modified.
const GUARD=preload("res://scripts/tests/review2_isolated_user_guard.gd")
const EQUIPMENT=preload("res://scripts/core/singleplayer_ship_equipment_state.gd")
const CANDIDATE=preload("res://scripts/core/campaign_ship_systems_checkpoint.gd")
const ACTIVE_PARTITION=preload("res://scripts/mission/campaign_active_systems_partition.gd")
const ACTIVE_CANDIDATE=preload("res://scripts/mission/campaign_active_grounded_candidate.gd")
const ACTIVE_RESTORE=preload("res://scripts/mission/campaign_active_dormant_restore.gd")
const SYSTEMS=preload("res://scripts/tactical/space_component_systems.gd")
const PREPARED=preload("res://scripts/core/campaign_grounded_systems_candidate.gd")
const COMBAT=preload("res://scripts/core/space_combat_state.gd")
const FLEET=preload("res://scripts/core/singleplayer_fleet_travel_state.gd")
const FLIGHT=preload("res://scripts/core/space_flight_state.gd")
const HEX=preload("res://scripts/terrain/hex_grid.gd")
const SIM=preload("res://scripts/core/simulation_root.gd")
const HOME3=preload("res://scripts/meta/campaign_home_systems_binding.gd")
const OLD_BINDING=preload("res://scripts/meta/campaign_system_binding.gd")
class ServiceAdapter extends Node:
	var verified:=false
	func preview_departure(_args:Variant=null)->Dictionary:return {}
	func _built_home_pad_ids()->Array:return []
	func get_ground_repair_context(_id:String)->Dictionary:return {"ground_service_verified":verified,"services":["repair"]}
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
	# Detached data only: existing Active owns the one bound craft, while
	# the remaining fleet must be fully represented in the dormant block.
	var partition_dormant:Dictionary={"version":1,"ships":{},"unknown_craft_ids":[second]}
	var partition_bound:Dictionary={known:actual.duplicate(true)}
	check(ACTIVE_PARTITION.validate(partition_dormant,partition_bound,equipment,ids,known).get("ok",false),"active craft and unknown second ship form complete disjoint partition")
	var partition_dormant_known:Dictionary={"version":1,"ships":{known:actual.duplicate(true)},"unknown_craft_ids":[]}
	check(ACTIVE_PARTITION.validate(partition_dormant_known,{second:both.ships[second]},equipment,ids,second).get("ok",false),"second craft active preserves first craft damaged dormant state")
	check(ACTIVE_PARTITION.validate(block,{},equipment,ids,known).get("ok",false),"unbound active craft remains explicitly in partition_dormant block")
	check(not ACTIVE_PARTITION.validate(block,partition_bound,equipment,ids,known).get("ok",false),"same craft in both partitions rejected")
	check(not ACTIVE_PARTITION.validate({"version":1,"ships":{},"unknown_craft_ids":[]},partition_bound,equipment,ids,known).get("ok",false),"missing second craft rejected")
	check(not ACTIVE_PARTITION.validate(partition_dormant,{second:both.ships[second]},equipment,ids,known).get("ok",false),"bound foreign active craft rejected")
	check(not ACTIVE_PARTITION.validate(partition_dormant,{known:actual,second:both.ships[second]},equipment,ids,known).get("ok",false),"multiple bound ships rejected by existing active contract")
	check(not ACTIVE_PARTITION.validate(partition_dormant,partition_bound,equipment,[known,known],known).get("ok",false),"duplicate authoritative fleet id rejected in partition")
	check(not ACTIVE_PARTITION.validate(partition_dormant,partition_bound,equipment,ids,"foreign_ship").get("ok",false),"active craft absent from fleet rejected")
	check(ACTIVE_PARTITION.validate_known_continuity([known],partition_dormant,partition_bound).get("ok",false),"previously known damage remains represented by active owner")
	check(ACTIVE_PARTITION.validate_known_continuity([known],partition_dormant_known,{second:both.ships[second]}).get("ok",false),"previously known damage remains represented in dormant owner")
	check(not ACTIVE_PARTITION.validate_known_continuity([known],{"ships":{},"unknown_craft_ids":[known,second]},{}).get("ok",false),"known craft cannot silently become unknown")
	check(not ACTIVE_PARTITION.validate_known_continuity([known,known],partition_dormant,partition_bound).get("ok",false),"duplicate previous known identity rejected")
	# Detached owner fixture: seed the grounded owner via its validated API,
	# then construct a separate surface/grounded fleet with regular commands.
	var partition_combat=COMBAT.new()
	var ground_fleet=FLEET.new();ground_fleet.configure(4)
	for id in ids: ground_fleet.register_craft(id)
	var dormant_prepared:Dictionary=PREPARED.prepare(partition_combat,ground_fleet,equipment,block)
	check(dormant_prepared.get("ok",false),"detached grounded owner candidate prepares")
	if dormant_prepared.get("ok",false):
		check(partition_combat._install_grounded_systems_candidate(dormant_prepared.prepared,ground_fleet,equipment).get("ok",false),"detached grounded owner installs known and unknown states")
		PREPARED.release(dormant_prepared.prepared)
	var active_fleet=FLEET.new();active_fleet.configure(4)
	var command:Dictionary={"contract_category":"singleplayer_space_travel","operation":"initialize_surface","payload":{"craft_id":known,"location_id":"polisa"},"request_id":"partition-fixture"}
	check(active_fleet.apply_command(command,{"runtime_authorized":true}).get("ok",false),"detached fleet accepts normal surface initialization")
	active_fleet.register_craft(second)
	check(not ACTIVE_CANDIDATE.prepare(partition_combat,active_fleet,equipment,second,[known]).get("ok",false),"wrong active craft phase rejected")
	check(not ACTIVE_CANDIDATE.prepare(partition_combat,active_fleet,equipment,known,["foreign_ship"]).get("ok",false),"missing previously known craft rejected")
	partition_combat.get("_grounded_fleet_systems").unknown_craft_ids.append("foreign_ship")
	check(not ACTIVE_CANDIDATE.prepare(partition_combat,active_fleet,equipment,known,[known]).get("ok",false),"orphan dormant owner entry cannot be silently filtered")
	partition_combat.get("_grounded_fleet_systems").unknown_craft_ids.erase("foreign_ship")
	var active_prepared:Dictionary=ACTIVE_CANDIDATE.prepare(partition_combat,active_fleet,equipment,known,[known])
	check(active_prepared.get("ok",false),"live-owner candidate prepares surface plus grounded fleet")
	if active_prepared.get("ok",false):
		var active_handle:RefCounted=active_prepared.prepared
		var read:Dictionary=ACTIVE_CANDIDATE.read_for(active_handle,partition_combat,active_fleet,equipment)
		check(read.get("ok",false) and read.block.ships[known].state.hull==1.0 and read.block.unknown_craft_ids.has(second),"prepared copy retains known damage and unknown second ship")
		var foreign_combat=COMBAT.new()
		check(not ACTIVE_CANDIDATE.read_for(active_handle,foreign_combat,active_fleet,equipment).get("ok",false),"foreign combat owner rejected")
		read.block.ships[known].state.hull=2.0
		check(ACTIVE_CANDIDATE.read_for(active_handle,partition_combat,active_fleet,equipment).block.ships[known].state.hull==1.0,"returned block is detached")
		check(partition_combat.repair_ship_systems(known).get("ok",false),"detached owner repair fixture changes the dormant state")
		check(not ACTIVE_CANDIDATE.read_for(active_handle,partition_combat,active_fleet,equipment).get("ok",false),"dormant change invalidates prepared owner candidate")
		check(ACTIVE_CANDIDATE.release(active_handle),"stale active candidate releases snapshots")
		active_prepared=ACTIVE_CANDIDATE.prepare(partition_combat,active_fleet,equipment,known,[known])
		if not active_prepared.get("ok",false):quit(2);return
		active_handle=active_prepared.prepared
		active_fleet.unregister_craft(second)
		check(not ACTIVE_CANDIDATE.read_for(active_handle,partition_combat,active_fleet,equipment).get("ok",false),"fleet change invalidates prepared owner candidate")
		check(ACTIVE_CANDIDATE.release(active_handle) and not ACTIVE_CANDIDATE.release(active_handle),"active candidate explicitly releases snapshots")
		check(not ACTIVE_CANDIDATE.read_for(active_handle,partition_combat,active_fleet,equipment).get("ok",false),"released candidate cannot be read")
	# A second owner fixture exercises a genuinely bound space actor. These
	# detached test objects are not part of a live mission or a saved game.
	active_fleet.register_craft(second)
	var partition_flight=FLIGHT.new()
	check(partition_flight.configure(known,{"position_plane":Vector2.ZERO,"motion_mode":"tactical"}).get("ok",false),"detached active flight configures")
	check(partition_combat.admit_actor({"craft_id":known,"start_hex":Vector2i.ZERO,"faction_id":"blue","control_domain":"enemy","footprint_hexes":[Vector2i.ZERO]},partition_flight).get("ok",false),"detached active actor registers")
	var active_stats:Dictionary=equipment.get_space_combat_stats(known)
	check(partition_combat.bind_ship_systems(known,active_stats,float(active_stats.hull_capacity)).get("ok",false),"active actor binds prior grounded state")
	var bound_prepared:Dictionary=ACTIVE_CANDIDATE.prepare(partition_combat,active_fleet,equipment,known,[known])
	check(bound_prepared.get("ok",false),"candidate accepts a genuinely bound active systems owner")
	if bound_prepared.get("ok",false):
		var bound_handle:RefCounted=bound_prepared.prepared
		var bound_read:Dictionary=ACTIVE_CANDIDATE.read_for(bound_handle,partition_combat,active_fleet,equipment)
		check(bound_read.get("ok",false) and not bound_read.block.ships.has(known) and bound_read.block.unknown_craft_ids==[second] and partition_combat.export_bound_systems_stamp().systems.has(known),"active entry stays exclusively bound and second ship stays dormant")
		check(not partition_combat.export_systems_checkpoint().get("ok",true),"legacy systems export still refuses dormant entries")
		var split:Dictionary=ACTIVE_CANDIDATE.read_split_for(bound_handle,partition_combat,active_fleet,equipment)
		var split_data:Dictionary=preload("res://scripts/mission/checkpoint_value_codec.gd").decode_value(split.get("systems",{}).get("payload"))
		check(split.get("ok",false) and split.get("systems",{}).get("schema")=="space_systems_checkpoint.v1" and split_data.get("ok",false) and split_data.value.systems.has(known) and split.dormant.unknown_craft_ids==[second],"bound and dormant checkpoint blocks preserve both ships separately")
		partition_combat.get("_ship_systems")[known].state.hull=99.0
		check(not ACTIVE_CANDIDATE.read_for(bound_handle,partition_combat,active_fleet,equipment).get("ok",false),"changed bound systems invalidate owner candidate")
		check(not ACTIVE_CANDIDATE.read_split_for(bound_handle,partition_combat,active_fleet,equipment).get("ok",false),"stale split export rejected")
		check(ACTIVE_CANDIDATE.release(bound_handle),"bound owner candidate releases snapshots")
	var restore_combat=COMBAT.new();var restore_flight=FLIGHT.new()
	check(restore_flight.configure(known,{"position_plane":Vector2.ZERO,"motion_mode":"tactical"}).get("ok",false),"detached restore flight configures")
	check(restore_combat.admit_actor({"craft_id":known,"start_hex":Vector2i.ZERO,"faction_id":"blue","control_domain":"enemy","footprint_hexes":[Vector2i.ZERO]},restore_flight).get("ok",false) and restore_combat.bind_ship_systems(known,active_stats,float(active_stats.hull_capacity)).get("ok",false),"detached restore owner has actual bound actor")
	var restore_candidate:Dictionary=ACTIVE_RESTORE.prepare(restore_combat,active_fleet,equipment,known,[known],partition_dormant)
	check(restore_candidate.get("ok",false),"active restore prepares separate dormant block")
	if restore_candidate.get("ok",false):
		var restore_handle:RefCounted=restore_candidate.prepared
		check(not ACTIVE_RESTORE.read_for(restore_handle,partition_combat,active_fleet,equipment).get("ok",false),"active restore rejects foreign combat owner")
		var restore_copy:Dictionary=ACTIVE_RESTORE.read_for(restore_handle,restore_combat,active_fleet,equipment)
		restore_copy.block.unknown_craft_ids.clear()
		check(ACTIVE_RESTORE.read_for(restore_handle,restore_combat,active_fleet,equipment).block.unknown_craft_ids==[second],"restore candidate protects detached block copy")
		partition_dormant.unknown_craft_ids.clear()
		check(ACTIVE_RESTORE.read_for(restore_handle,restore_combat,active_fleet,equipment).block.unknown_craft_ids==[second],"restore candidate protects its input block snapshot")
		partition_dormant.unknown_craft_ids.append(second)
		check(restore_combat._install_active_dormant_candidate(restore_handle,active_fleet,equipment).get("ok",false),"detached restore owner installs dormant candidate")
		check(restore_combat.export_grounded_systems_stamp().unknown_craft_ids==[second] and restore_combat.get_ship_systems(known).has("state"),"active and dormant systems coexist without replacement")
		check(not restore_combat._install_active_dormant_candidate(restore_handle,active_fleet,equipment).get("ok",false),"repeat dormant publication rejected")
		check(ACTIVE_RESTORE.release(restore_handle) and not ACTIVE_RESTORE.release(restore_handle),"restore handle releases snapshots once")
	var second_fleet=FLEET.new();second_fleet.configure(4)
	var second_command:Dictionary={"contract_category":"singleplayer_space_travel","operation":"initialize_surface","payload":{"craft_id":second,"location_id":"polisa"},"request_id":"restore-second-fixture"}
	check(second_fleet.apply_command(second_command,{"runtime_authorized":true}).get("ok",false),"second craft surface fixture starts")
	second_fleet.register_craft(known)
	var second_owner=COMBAT.new();var second_flight=FLIGHT.new()
	second_flight.configure(second,{"position_plane":Vector2.ZERO,"motion_mode":"tactical"})
	check(second_owner.admit_actor({"craft_id":second,"start_hex":Vector2i.ZERO,"faction_id":"blue","control_domain":"enemy","footprint_hexes":[Vector2i.ZERO]},second_flight).get("ok",false) and second_owner.bind_ship_systems(second,second_stats,float(second_stats.hull_capacity)).get("ok",false),"second craft has bound actor in detached restore owner")
	var damaged_restore:Dictionary=ACTIVE_RESTORE.prepare(second_owner,second_fleet,equipment,second,[known],partition_dormant_known)
	check(damaged_restore.get("ok",false),"detached restore prepares known 1/100 dormant ship")
	if damaged_restore.get("ok",false):
		check(second_owner._install_active_dormant_candidate(damaged_restore.prepared,second_fleet,equipment).get("ok",false) and second_owner.get_ground_ship_systems(known).state.hull==1.0,"detached restore retains other ship's 1/100 hull")
		ACTIVE_RESTORE.release(damaged_restore.prepared)
	var conflict_owner=COMBAT.new();var conflict_active=FLIGHT.new();var conflict_dormant=FLIGHT.new()
	conflict_active.configure(second,{"position_plane":Vector2.ZERO,"motion_mode":"tactical"})
	conflict_dormant.configure(known,{"position_plane":Vector2(3,0),"motion_mode":"tactical"})
	conflict_owner.admit_actor({"craft_id":second,"start_hex":Vector2i.ZERO,"faction_id":"blue","control_domain":"enemy","footprint_hexes":[Vector2i.ZERO]},conflict_active)
	conflict_owner.bind_ship_systems(second,second_stats,float(second_stats.hull_capacity))
	var stale_restore:Dictionary=ACTIVE_RESTORE.prepare(conflict_owner,second_fleet,equipment,second,[known],partition_dormant_known)
	check(stale_restore.get("ok",false),"detached restore candidate prepared before actor admission")
	check(conflict_owner.admit_actor({"craft_id":known,"start_hex":Vector2i(2,0),"faction_id":"blue","control_domain":"enemy","footprint_hexes":[Vector2i.ZERO]},conflict_dormant).get("ok",false),"previously dormant craft registers as actor in negative fixture")
	if stale_restore.get("ok",false):
		check(not conflict_owner._install_active_dormant_candidate(stale_restore.prepared,second_fleet,equipment).get("ok",false) and conflict_owner.export_grounded_systems_stamp().is_empty(),"later actor blocks stale dormant publication")
		ACTIVE_RESTORE.release(stale_restore.prepared)
	check(not ACTIVE_RESTORE.prepare(conflict_owner,second_fleet,equipment,second,[known],partition_dormant_known).get("ok",false),"existing dormant actor without systems rejected")
	var foreign_flight=FLIGHT.new()
	check(foreign_flight.configure(second,{"position_plane":Vector2(3,0),"motion_mode":"tactical"}).get("ok",false),"detached second flight configures")
	var second_admit:Dictionary=partition_combat.admit_actor({"craft_id":second,"start_hex":Vector2i(2,0),"faction_id":"blue","control_domain":"enemy","footprint_hexes":[Vector2i.ZERO]},foreign_flight)
	print("SECOND_PARTITION_ADMISSION ",second_admit)
	check(second_admit.get("ok",false),"detached second actor registers")
	check(partition_combat.bind_ship_systems(second,second_stats,float(second_stats.hull_capacity)).get("ok",false),"second actor binds its own equipment")
	check(not ACTIVE_CANDIDATE.prepare(partition_combat,active_fleet,equipment,known,[known]).get("ok",false),"unexpected second bound craft rejected")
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
	var schema3:Dictionary=HOME3.prepare(home,fleet.export_checkpoint_state(),equipment,block)
	check(schema3.get("ok",false),"real schema-2 home forms detached schema-3 candidate")
	if schema3.get("ok",false):
		check(HOME3.validate(schema3.payload,fleet.export_checkpoint_state(),equipment).get("ok",false),"new schema candidate retains valid V4 and system bindings")
		var wire:Variant=JSON.parse_string(JSON.stringify(schema3.payload,"",true,true))
		check(wire is Dictionary and HOME3.validate(wire,fleet.export_checkpoint_state(),equipment).get("ok",false),"schema-3 candidate survives JSON roundtrip")
		var rebuilt_home:Dictionary=HOME3.prepare_persisted(wire)
		check(rebuilt_home.get("ok",false) and rebuilt_home.fleet.all_grounded() and rebuilt_home.ship_systems.ships[known].state.hull==1.0,"fresh detached fleet and equipment restore the roundtripped damaged candidate")
		if rebuilt_home.get("ok",false):
			var rebuilt_combat=COMBAT.new()
			var rebuilt_candidate:Dictionary=PREPARED.prepare(rebuilt_combat,rebuilt_home.fleet,rebuilt_home.equipment,rebuilt_home.ship_systems)
			check(rebuilt_candidate.get("ok",false) and rebuilt_combat._install_grounded_systems_candidate(rebuilt_candidate.prepared,rebuilt_home.fleet,rebuilt_home.equipment).get("ok",false) and rebuilt_combat.get_ground_ship_systems(known).state.hull==1.0,"fresh detached combat owner accepts restored damage")
			if rebuilt_candidate.get("ok",false):PREPARED.release(rebuilt_candidate.prepared)
		var current_reader:Dictionary=OLD_BINDING.prepare_persisted_home(schema3.payload)
		check(current_reader.get("ok",false) and current_reader.get("ship_systems",{}).get("ships",{}).get(known,{}).get("state",{}).get("hull")==1.0,"schema-3 reader retains detached systems block")
		var damaged_schema:Dictionary=schema3.payload.duplicate(true)
		damaged_schema.campaign_ship_systems.ships[known].state.hull_capacity=101.0
		check(not HOME3.validate(damaged_schema,fleet.export_checkpoint_state(),equipment).get("ok",false),"new schema rejects mismatched ship capacity")
		check(not HOME3.prepare_persisted(damaged_schema).get("ok",false),"fresh-owner preparation rejects mismatched ship capacity")
		damaged_schema=schema3.payload.duplicate(true)
		damaged_schema.system_binding.fingerprint="foreign"
		check(not HOME3.validate(damaged_schema,fleet.export_checkpoint_state(),equipment).get("ok",false),"new schema retains V4 fingerprint protection")
		var foreign_equipment=EQUIPMENT.new()
		if not foreign_equipment.restore_state(home.ship_equipment,definitions,home.supply.requests,home.supply.get("inventory",{})).get("ok",false):quit(2);return
		foreign_equipment.register_craft({"craft_id":"foreign","model_id":"cutlass"})
		check(HOME3.validate(schema3.payload,fleet.export_checkpoint_state(),foreign_equipment).get("reason","")=="home_ship_equipment_mismatch","foreign equipment owner cannot bind saved home")
		damaged_schema=schema3.payload.duplicate(true);damaged_schema.erase("ship_equipment")
		check(not HOME3.validate(damaged_schema,fleet.export_checkpoint_state(),equipment).get("ok",false),"new schema rejects absent equipment block")
		check(not HOME3.prepare_persisted(damaged_schema).get("ok",false),"fresh-owner preparation rejects absent equipment block")
		check(home.schema_version==2 and not home.has("campaign_ship_systems"),"preparing schema 3 does not mutate prior home")
	var dormant=COMBAT.new()
	var ready:Dictionary=PREPARED.prepare(dormant,fleet,equipment,block)
	if not ready.get("ok",false):quit(2);return
	var detached:Dictionary=PREPARED.read_for(ready.prepared,dormant,fleet,equipment)
	if not detached.get("ok",false):quit(2);return
	check(dormant._install_grounded_systems_candidate(ready.prepared,fleet,equipment).get("ok",false),"detached fresh owner accepts prevalidated grounded block")
	PREPARED.release(ready.prepared)
	check(dormant.get_home_hull_guard(ids).get("reason","")=="home_ship_damage_unpersisted","home guard sees dormant damage")
	check(dormant.export_systems_for_candidate(ids).block==block,"read-only export retains dormant known and unknown entries")
	check(dormant.export_systems_checkpoint().get("reason","")=="grounded_systems_checkpoint_unsupported","active checkpoint refuses to discard dormant systems")
	check(dormant.get_ship_systems(known).is_empty() and dormant.get_ground_ship_systems(known).state.hull==1.0,"grounded damage exists without a fake space actor")
	var shipflight=FLIGHT.new()
	if not shipflight.configure(known,{"position_plane":Vector2.ZERO,"motion_mode":"tactical"}).get("ok",false):quit(2);return
	if not dormant.admit_actor({"craft_id":known,"start_hex":Vector2i.ZERO,"faction_id":"blue","control_domain":"enemy","footprint_hexes":[Vector2i.ZERO]},shipflight).get("ok",false):quit(2);return
	check(dormant.bind_ship_systems(known,second_stats,100.0).get("reason","")=="systems_refit_required" and dormant.get_ground_ship_systems(known).state.hull==1.0,"foreign refit cannot consume dormant damage")
	var revised_stats:Dictionary=equipment.get_space_combat_stats(known)
	revised_stats.equipment_revision=int(revised_stats.equipment_revision)+1
	var rebound:Dictionary=dormant.bind_ship_systems(known,revised_stats,100.0)
	var rebound_state:Dictionary=dormant.get_ship_systems(known)
	check(rebound.get("ok",false) and rebound_state.state==actual.state and rebound_state.cooldowns==actual.cooldowns and rebound_state.stats.equipment_revision==revised_stats.equipment_revision,"actor admission retains all systems across noncombat revision")
	check(dormant.export_systems_checkpoint().get("reason","")=="grounded_systems_checkpoint_unsupported","active checkpoint also preserves remaining unknown ship")
	var secondflight=FLIGHT.new()
	if not secondflight.configure(second,{"position_plane":HEX.axial_to_plane(Vector2(3,0)),"motion_mode":"tactical"}).get("ok",false):quit(2);return
	if not dormant.admit_actor({"craft_id":second,"start_hex":Vector2i(3,0),"faction_id":"blue","control_domain":"enemy","footprint_hexes":[Vector2i.ZERO]},secondflight).get("ok",false):quit(2);return
	if not dormant.bind_ship_systems(second,second_stats,float(second_stats.hull_capacity)).get("ok",false):quit(2);return
	check(dormant.export_systems_checkpoint().get("schema","")=="space_systems_checkpoint.v1" and dormant.get_ship_systems(known).state.hull==1.0,"systems exporter resumes once all ships are bound; multi-ship Active remains unsupported")
	var occupied_owner=COMBAT.new()
	var occupied_flight=FLIGHT.new()
	if not occupied_flight.configure(known,{"position_plane":Vector2.ZERO,"motion_mode":"tactical"}).get("ok",false):quit(2);return
	if not occupied_owner.admit_actor({"craft_id":known,"start_hex":Vector2i.ZERO,"faction_id":"blue","control_domain":"enemy","footprint_hexes":[Vector2i.ZERO]},occupied_flight).get("ok",false):quit(2);return
	var occupied_ready:Dictionary=PREPARED.prepare(occupied_owner,fleet,equipment,block)
	if not occupied_ready.get("ok",false):quit(2);return
	check(occupied_owner._install_grounded_systems_candidate(occupied_ready.prepared,fleet,equipment).get("reason","")=="systems_already_bound" and occupied_owner.get_ground_ship_systems(known).is_empty(),"existing actor without systems blocks grounded publication")
	PREPARED.release(occupied_ready.prepared)
	var later_owner=COMBAT.new()
	var later_ready:Dictionary=PREPARED.prepare(later_owner,fleet,equipment,block)
	if not later_ready.get("ok",false):quit(2);return
	var later_flight=FLIGHT.new()
	if not later_flight.configure(second,{"position_plane":Vector2.ZERO,"motion_mode":"tactical"}).get("ok",false):quit(2);return
	if not later_owner.admit_actor({"craft_id":second,"start_hex":Vector2i.ZERO,"faction_id":"blue","control_domain":"enemy","footprint_hexes":[Vector2i.ZERO]},later_flight).get("ok",false):quit(2);return
	check(later_owner._install_grounded_systems_candidate(later_ready.prepared,fleet,equipment).get("reason","")=="grounded_candidate_stale" and later_owner.export_grounded_systems_stamp().is_empty(),"unknown ship actor admitted after preparation blocks entire installation")
	PREPARED.release(later_ready.prepared)
	var repair_owner=COMBAT.new()
	var repair_ready:Dictionary=PREPARED.prepare(repair_owner,fleet,equipment,block)
	if not repair_ready.get("ok",false):quit(2);return
	var repair_block:Dictionary=PREPARED.read_for(repair_ready.prepared,repair_owner,fleet,equipment)
	if not repair_block.get("ok",false) or not repair_owner._install_grounded_systems_candidate(repair_ready.prepared,fleet,equipment).get("ok",false):quit(2);return
	PREPARED.release(repair_ready.prepared)
	var repair_before:Dictionary=repair_owner.get_ground_ship_systems(known)
	var repair_stale:Dictionary=PREPARED.prepare(repair_owner,fleet,equipment,block)
	if not repair_stale.get("ok",false):quit(2);return
	var root_owner:Node=SIM.new()
	var adapter:=ServiceAdapter.new()
	if not root_owner.configure_departure_adapter(adapter).get("ok",false):quit(2);return
	root_owner.set("_space_combat_state",repair_owner)
	check(root_owner._repair_ground_ship_at_service(known).get("reason","")=="repair_service_required" and repair_owner.get_ground_ship_systems(known).state.hull==1.0,"unverified service cannot repair grounded hull")
	adapter.verified=true
	var repaired:Dictionary=root_owner._repair_ground_ship_at_service(known)
	var repair_after:Dictionary=repair_owner.get_ground_ship_systems(known)
	check(repaired.get("ok",false) and repair_after.state.hull==100.0 and repair_after.state.shield==repair_before.state.shield and repair_after.cooldowns==repair_before.cooldowns,"verified service repairs dormant hull while preserving shield and cooldowns")
	root_owner.free();adapter.free()
	check(PREPARED.read(repair_stale.prepared).get("reason","")=="grounded_candidate_stale","dormant repair invalidates older prepared candidate")
	PREPARED.release(repair_stale.prepared)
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

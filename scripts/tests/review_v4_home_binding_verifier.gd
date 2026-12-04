extends SceneTree
const STORE=preload("res://scripts/meta/campaign_checkpoint_store.gd")
const FLEET=preload("res://scripts/core/singleplayer_fleet_travel_state.gd")
const FIXTURE="res://scripts/tests/fixtures/main_639a49d65_checkpoint.json"
var passed:=0
var failed:=0
func check(ok:bool,label:String)->void:
 if ok:passed+=1
 else:failed+=1
 print("PASS " if ok else "FAIL ",label)
func _init()->void:call_deferred("run")
func run()->void:
 var path="res://scripts/meta/campaign_system_binding.gd"
 if not ResourceLoader.exists(path):check(false,"home system binding exists");print("V4_HOME_BINDING %d/%d"%[passed,failed]);quit(1);return
 var helper=load(path)
 var legacy:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(FIXTURE))
 check(STORE.validate_payload(legacy).get("ok",false),"real legacy home fixture validates")
 var fleet=FLEET.new();fleet.configure(4);fleet.register_craft("dropship_1")
 var fleet_state:Dictionary=fleet.export_checkpoint_state()
 var before:=JSON.stringify(legacy,"",true);var built:Dictionary=helper.prepare_home(legacy,fleet_state)
 check(built.get("ok",false),"versioned home prepared from V4 fleet and real home")
 if not built.get("ok",false):print("BUILD_FAIL ",built);quit(1);return
 var home:Dictionary=built.payload
 check(JSON.stringify(legacy,"",true)==before,"legacy input unchanged")
 check(home.schema_version==2 and home.system_binding.version==4,"home schema carries V4")
 check(not STORE.validate_payload(home).get("ok",false),"current legacy home reader refuses new schema")
 check(helper.validate_home(home,fleet_state).get("ok",false),"paired V4 home and fleet validate")
 var dynamic_store=load("res://scripts/meta/campaign_checkpoint_store.gd")
 var store_path:="user://campaigns/review_bound_home.json"
 if not dynamic_store.has_method("save_checkpoint_bound") or not dynamic_store.has_method("load_checkpoint_bound"):
  check(false,"explicit versioned atomic home store API exists")
 else:
  check(not dynamic_store.call("save_checkpoint_bound",home,fleet_state).get("ok",false),"default slot requires coordinated outer owner")
  var default_alias:=String(STORE.DEFAULT_PATH).replace("campaigns/","campaigns/./")
  check(not dynamic_store.call("save_checkpoint_bound",home,fleet_state,default_alias).get("ok",false),"default slot alias also requires outer owner")
  var foreign_team_path:="user://campaigns/introduction/teams/team-bravo/checkpoint_v1.json"
  check(not dynamic_store.call("save_checkpoint_bound",home,fleet_state,foreign_team_path).get("ok",false),"unscoped writer refuses a team home path")
  check(dynamic_store.call("load_checkpoint_bound",foreign_team_path).get("reason","")=="bound_owner_required","unscoped reader refuses a team home path")
  check(dynamic_store.call("load_checkpoint_bound",default_alias).get("reason","")=="bound_owner_required","unscoped reader refuses default alias")
  var private_default:Dictionary=dynamic_store.call("_save_checkpoint_locked",home,default_alias,"",fleet_state)
  check(not private_default.get("ok",false),"unscoped internal writer also refuses default slot")
  var private_team:Dictionary=dynamic_store.call("_save_checkpoint_locked",home,foreign_team_path,"",fleet_state)
  check(not private_team.get("ok",false),"unscoped internal writer also refuses team slot")
  check(dynamic_store.call("_load_checkpoint_from_disk",foreign_team_path,true).get("reason","")=="bound_owner_required","unscoped internal reader also refuses team slot")




  var write:Dictionary=dynamic_store.call("save_checkpoint_bound",home,fleet_state,store_path)
  check(write.get("ok",false),"versioned home atomically saved")
  var loaded:Dictionary=dynamic_store.call("load_checkpoint_bound",store_path)
  check(loaded.get("ok",false) and loaded.candidate.version==4 and loaded.candidate.fleet.get_craft_snapshot("dropship_1").system_version==4,"versioned home atomically loaded into private fleet")
  check(not STORE.load_checkpoint(store_path).get("ok",false),"ordinary V2 loader rejects V4 home")
  var old_hash:=FileAccess.get_sha256(store_path);var bad_fleet:=fleet_state.duplicate(true);bad_fleet["system_fingerprint"]="foreign"
  check(not dynamic_store.call("save_checkpoint_bound",home,bad_fleet,store_path).get("ok",false) and FileAccess.get_sha256(store_path)==old_hash,"foreign fleet cannot overwrite home")
  check(not STORE.save_checkpoint(legacy,store_path).get("ok",false) and FileAccess.get_sha256(store_path)==old_hash,"V2 save cannot overwrite V4 home")
  var old_path:="user://campaigns/review_old_home.json"
  check(STORE.save_checkpoint(legacy,old_path).get("ok",false),"legacy home atomically saved")
  var legacy_hash:=FileAccess.get_sha256(old_path)
  check(not dynamic_store.call("save_checkpoint_bound",home,fleet_state,old_path).get("ok",false) and FileAccess.get_sha256(old_path)==legacy_hash,"V4 does not silently migrate old home")
  var legacy_loaded:Dictionary=dynamic_store.call("load_checkpoint_bound",old_path)
  check(legacy_loaded.get("ok",false) and legacy_loaded.candidate.version==2,"explicit store prepares old home as V2")
  var method:Array=dynamic_store.get_script_method_list().filter(func(x):return x.name=="save_checkpoint_bound")
  if method.is_empty() or method[0].args.size()<4:check(false,"versioned store supports expected file version")
  else:
   var stale:Dictionary=dynamic_store.call("save_checkpoint_bound",home,fleet_state,store_path,"sha256:"+"0".repeat(64))
   check(not stale.get("ok",false) and FileAccess.get_sha256(store_path)==old_hash,"stale file version cannot overwrite V4 home")
  var lease:Dictionary=load("res://scripts/meta/campaign_checkpoint_lock.gd").acquire([store_path])
  var locked:Dictionary=dynamic_store.call("save_checkpoint_bound",home,fleet_state,store_path)
  check(lease.get("ok",false) and not locked.get("ok",false) and FileAccess.get_sha256(store_path)==old_hash,"campaign lock prevents concurrent overwrite")
  check(load("res://scripts/meta/campaign_checkpoint_lock.gd").release(lease),"campaign lease released")
  var invalid_path:="user://campaigns/review_corrupt_home.json"
  var invalid_file:=FileAccess.open(invalid_path,FileAccess.WRITE);invalid_file.store_string("not json");invalid_file.close()
  var invalid_hash:=FileAccess.get_sha256(invalid_path)
  check(not dynamic_store.call("save_checkpoint_bound",home,fleet_state,invalid_path).get("ok",false) and FileAccess.get_sha256(invalid_path)==invalid_hash,"corrupt prior checkpoint preserved")



 var file:=FileAccess.open("user://home_binding_roundtrip.json",FileAccess.WRITE)
 file.store_string(JSON.stringify(home));file.close()
 var reloaded:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("user://home_binding_roundtrip.json"))
 if not helper.has_method("prepare_persisted_home"):check(false,"persisted home restore candidate API exists")
 else:
  var candidate:Dictionary=helper.prepare_persisted_home(reloaded)
  check(candidate.get("ok",false) and candidate.get("version")==4 and candidate.fleet.get_craft_snapshot("dropship_1").system_version==4,"V4 home restores private fleet candidate from JSON")
  check(candidate.get("ok",false) and candidate.payload.schema_version==1 and not candidate.payload.has("system_binding"),"candidate exposes validated legacy payload without mutating saved schema")
  var old_candidate:Dictionary=helper.prepare_persisted_home(legacy)
  check(old_candidate.get("ok",false) and old_candidate.get("version")==2 and old_candidate.fleet.get_craft_snapshot("dropship_1").system_version==2,"historical home explicitly prepares V2 fleet")
  var corrupt:=reloaded.duplicate(true);corrupt["system_binding"]["fingerprint"]="foreign"
  check(not helper.prepare_persisted_home(corrupt).get("ok",false),"persisted foreign binding rejected")
  corrupt=reloaded.duplicate(true);corrupt["schema_version"]=99
  check(not helper.prepare_persisted_home(corrupt).get("ok",false),"unknown home schema rejected")
  corrupt=legacy.duplicate(true);corrupt["system_binding"]={"version":4,"fingerprint":"foreign"}
  check(not helper.prepare_persisted_home(corrupt).get("ok",false),"legacy schema cannot conceal new binding")
  corrupt=reloaded.duplicate(true);corrupt["campaign"]["locations"]["homebase"]["services"]=["personnel"]
  check(not helper.prepare_persisted_home(corrupt).get("ok",false),"invalid saved campaign body rejected")


 var bad:=home.duplicate(true);bad["system_binding"]["fingerprint"]="foreign"
 check(not helper.validate_home(bad,fleet_state).get("ok",false),"foreign home fingerprint rejected")
 bad=home.duplicate(true);bad.erase("system_binding")
 check(not helper.validate_home(bad,fleet_state).get("ok",false),"missing binding rejected")
 var old=FLEET.new();old.configure();old.register_craft("dropship_1")
 check(not helper.validate_home(home,old.export_checkpoint_state()).get("ok",false),"V2 fleet mismatching V4 home rejected")
 var altered:=fleet_state.duplicate(true);altered["crafts"]["dropship_1"]["system_fingerprint"]="foreign"
 check(not helper.validate_home(home,altered).get("ok",false),"foreign ship fingerprint rejected")
 var inflight=FLEET.new();inflight.configure(4);inflight.register_craft("dropship_1")
 var command={"contract_category":"singleplayer_space_travel","operation":"launch_to_orbit","payload":{"craft_id":"dropship_1"},"request_id":"launch"}
 check(inflight.apply_command(command,{"runtime_authorized":true}).get("ok",false),"fixture ship launched")
 check(not helper.prepare_home(legacy,inflight.export_checkpoint_state()).get("ok",false),"home binding rejects non-grounded ship")
 var missing:=FLEET.new();missing.configure(4)
 check(not helper.prepare_home(legacy,missing.export_checkpoint_state()).get("ok",false),"fleet missing home ship rejected")
 check(STORE.validate_payload(legacy).get("ok",false),"legacy fixture remains supported")
 print("V4_HOME_BINDING %d/%d"%[passed,failed]);quit(1 if failed else 0)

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

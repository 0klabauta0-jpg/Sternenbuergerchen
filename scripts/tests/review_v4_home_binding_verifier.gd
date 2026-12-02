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

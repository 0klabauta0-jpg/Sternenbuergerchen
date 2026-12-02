extends SceneTree
const START=preload("res://scripts/meta/campaign_start_configuration.gd")
const FIXTURE="res://scripts/tests/fixtures/main_639a49d65_checkpoint.json"
var passed:=0
var failed:=0
func check(ok:bool,label:String)->void:
 if ok:passed+=1
 else:failed+=1
 print("PASS " if ok else "FAIL ",label)
func _init()->void:call_deferred("run")
func run()->void:
 var original:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(FIXTURE))
 var payload:=original.duplicate(true)
 check(START._migrate_known_main_starter(payload),"real historical Dropship 1 accepted")
 check(payload.craft.definition.get("model_id")=="cutlass" and payload.fleet[0].definition.get("model_id")=="cutlass","both authoritative identities migrated")
 check(original.craft.definition.get("model_id","").is_empty(),"fixture input preserved")
 var renamed:=original.duplicate(true);renamed.craft.definition["display_name"]="Entermesser 1";renamed.fleet[0].definition["display_name"]="Entermesser 1"
 check(START._migrate_known_main_starter(renamed),"renamed known starter remains accepted")
 var bad:=original.duplicate(true);bad.craft.definition["display_name"]="Foreign";bad.fleet[0].definition["display_name"]="Foreign";var before:=JSON.stringify(bad,"",true)
 check(not START._migrate_known_main_starter(bad) and JSON.stringify(bad,"",true)==before,"foreign name rejected without mutation")
 bad=original.duplicate(true);bad.fleet[0].definition["display_name"]="Entermesser 1";before=JSON.stringify(bad,"",true)
 check(not START._migrate_known_main_starter(bad) and JSON.stringify(bad,"",true)==before,"disagreeing definitions rejected without mutation")
 bad=original.duplicate(true);bad.craft.definition["craft_type"]="fighter";bad.fleet[0].definition["craft_type"]="fighter";before=JSON.stringify(bad,"",true)
 check(not START._migrate_known_main_starter(bad) and JSON.stringify(bad,"",true)==before,"other ship rejected without mutation")
 print("LEGACY_STARTER %d/%d"%[passed,failed]);quit(1 if failed else 0)

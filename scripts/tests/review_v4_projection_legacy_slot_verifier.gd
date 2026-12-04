extends SceneTree
## Only a disposable profile: a legacy-format file placed in the V4 slot.
const GUARD=preload("res://scripts/tests/review2_isolated_user_guard.gd")
const SLOT=preload("res://scripts/meta/campaign_v4_solo_slot.gd")
const VIEW=preload("res://scripts/meta/campaign_save_projection.gd")
const HOME=preload("res://scripts/meta/campaign_checkpoint_store.gd")
const LEGACY="res://scripts/tests/fixtures/main_639a49d65_checkpoint.json"
var passed:=0
var failed:=0
func check(ok:bool,label:String)->void:
 if ok:passed+=1
 else:failed+=1
 print("PASS " if ok else "FAIL ",label)
func _init()->void:call_deferred("run")
func run()->void:
 if not GUARD.verdict_from_environment().get("ok",false) or OS.get_environment("SB_V4_HOME_COPY")!="1":quit(2);return
 if FileAccess.file_exists(SLOT.ACTIVE_PATH) or FileAccess.file_exists(SLOT.LOSS_PATH):quit(2);return
 var old_intro:=FileAccess.get_sha256("user://campaigns/introduction/checkpoint_v1.json")
 var source:=FileAccess.get_file_as_bytes(LEGACY)
 if source.is_empty():quit(2);return
 var file:=FileAccess.open(SLOT.HOME_PATH,FileAccess.WRITE)
 if file==null:quit(2);return
 file.store_buffer(source);file.close()
 var home_hash:=FileAccess.get_sha256(SLOT.HOME_PATH)
 var valid:Dictionary=HOME.load_checkpoint_bound(SLOT.HOME_PATH)
 check(valid.get("ok",false) and valid.get("candidate",{}).get("version")==2,"fixture is a valid legacy home in the isolated V4 slot")
 var visible:Dictionary=VIEW.inspect_v4_saved()
 check(not visible.projection.get("continue_available",true) and visible.projection.get("kind","")=="none","legacy home cannot masquerade as V4")
 check(FileAccess.get_sha256(SLOT.HOME_PATH)==home_hash and FileAccess.get_sha256("user://campaigns/introduction/checkpoint_v1.json")==old_intro,"inspection preserves both files")
 print("V4_PROJECTION_LEGACY_SLOT %d/%d"%[passed,failed]);quit(1 if failed else 0)

extends SceneTree
## Only a disposable copy of a real V4 Active/Home pair may be changed here.
const GUARD=preload("res://scripts/tests/review2_isolated_user_guard.gd")
const SLOT=preload("res://scripts/meta/campaign_v4_solo_slot.gd")
const VIEW=preload("res://scripts/meta/campaign_save_projection.gd")
var passed:=0
var failed:=0
func check(ok:bool,label:String)->void:
 if ok:passed+=1
 else:failed+=1
 print("PASS " if ok else "FAIL ",label)
func _init()->void:call_deferred("run")
func run()->void:
 if not GUARD.verdict_from_environment().get("ok",false) or OS.get_environment("SB_V4_ACTIVE_COPY")!="1":quit(2);return
 if not FileAccess.file_exists(SLOT.ACTIVE_PATH) or FileAccess.file_exists(SLOT.LOSS_PATH):quit(2);return
 var home_hash:=FileAccess.get_sha256(SLOT.HOME_PATH)
 var paths:=["user://campaigns/introduction/checkpoint_v1.json","user://campaigns/introduction/active_checkpoint_v1.json","user://campaigns/introduction/pending_total_loss_v1.json"]
 var old:Array=[]
 for p in paths:old.append(FileAccess.get_sha256(p))
 var view:Dictionary=VIEW.inspect_v4_saved()
 check(view.get("active",{}).get("ok",false) and view.projection.get("kind","")=="mission" and view.projection.get("continue_available",false),"actual V4 Active pair projects as mission")
 var active:Variant=JSON.parse_string(FileAccess.get_file_as_string(SLOT.ACTIVE_PATH))
 if not active is Dictionary or not active.get("components") is Dictionary:quit(2);return
 active.components.home_sha256="0".repeat(64)
 var file:=FileAccess.open(SLOT.ACTIVE_PATH,FileAccess.WRITE)
 if file==null:quit(2);return
 file.store_string(JSON.stringify(active,"",true,true));file.close()
 var before_active:=FileAccess.get_sha256(SLOT.ACTIVE_PATH)
 view=VIEW.inspect_v4_saved()
 check(not view.projection.get("continue_available",true) and view.projection.get("kind","")=="none","foreign home hash cannot silently fall back to V4 Home")
 check(FileAccess.get_sha256(SLOT.ACTIVE_PATH)==before_active and FileAccess.get_sha256(SLOT.HOME_PATH)==home_hash,"foreign Active and Home bytes remain intact")
 var after:Array=[]
 for p in paths:after.append(FileAccess.get_sha256(p))
 check(after==old,"Introduction bytes unchanged")
 print("V4_PROJECTION_ACTIVE %d/%d"%[passed,failed]);quit(1 if failed else 0)

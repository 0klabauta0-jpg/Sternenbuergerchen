extends SceneTree
const GUARD=preload("res://scripts/tests/review2_isolated_user_guard.gd")
const SLOT=preload("res://scripts/meta/campaign_v4_solo_slot.gd")
const ACTIVE=preload("res://scripts/meta/campaign_active_checkpoint_store.gd")
const HOME=preload("res://scripts/meta/campaign_checkpoint_store.gd")
const LOCK=preload("res://scripts/meta/campaign_checkpoint_lock.gd")
var passed:=0
var failed:=0
func check(ok:bool,label:String)->void:
 if ok:passed+=1
 else:failed+=1
 print("PASS " if ok else "FAIL ",label)
func _init()->void:call_deferred("run")
func run()->void:
 if not GUARD.verdict_from_environment().get("ok",false):quit(2);return
 DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SLOT.HOME_PATH).get_base_dir())
 for path in [SLOT.HOME_PATH,SLOT.ACTIVE_PATH,SLOT.LOSS_PATH]:
  var f:=FileAccess.open(path,FileAccess.WRITE);f.store_string("protected-"+path);f.close()
 var before:Array=[]
 for path in [SLOT.HOME_PATH,SLOT.ACTIVE_PATH,SLOT.LOSS_PATH]:before.append(FileAccess.get_sha256(path))
 var validator:=func(_payload:Dictionary)->Dictionary:return {"ok":true}
 var extra:="user://campaigns/blankenstein_v4/probe.json"
 var legacy:Variant=JSON.parse_string(FileAccess.get_file_as_string("res://scripts/tests/fixtures/main_639a49d65_checkpoint.json"))
 check(not HOME.save_checkpoint(legacy,extra).get("ok",false) and not FileAccess.file_exists(extra),"generic V1 home writer refuses V4 scope")
 check(HOME.save_checkpoint_bound({"schema_version":2},{},SLOT.HOME_PATH).get("reason","")=="bound_owner_required","generic bound home writer requires V4 owner")
 var pending_probe:="user://campaigns/blankenstein_v4/probe_pending.json"
 check(not HOME.save_pending_total_loss({"loss_id":"probe","penalty":{}},pending_probe,SLOT.HOME_PATH).get("ok",false) and not FileAccess.file_exists(pending_probe),"generic pending writer refuses V4 scope")
 check(not HOME.clear_pending_total_loss(SLOT.LOSS_PATH).get("ok",false),"generic pending clear refuses V4 scope")
 for path in [SLOT.HOME_PATH,SLOT.ACTIVE_PATH,SLOT.LOSS_PATH]:
  check(not ACTIVE.save_checkpoint({"test":true},validator,path).get("ok",false),"generic active write refuses "+path)
  check(not ACTIVE.archive_checkpoint(FileAccess.get_sha256(path),path).get("ok",false),"generic archive refuses "+path)
  check(not ACTIVE.load_checkpoint(validator,path).get("ok",false),"generic active read refuses "+path)
 var after:Array=[]
 for path in [SLOT.HOME_PATH,SLOT.ACTIVE_PATH,SLOT.LOSS_PATH]:after.append(FileAccess.get_sha256(path))
 check(after==before,"all V4 files remain byte-identical")
 print("V4_ACTIVE_STORE_GUARD %d/%d"%[passed,failed]);quit(1 if failed else 0)

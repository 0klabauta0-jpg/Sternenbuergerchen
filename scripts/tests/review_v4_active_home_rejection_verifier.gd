extends SceneTree
## Corruptions apply only to a disposable copy of a physically returned V4 home.
const GUARD=preload("res://scripts/tests/review2_isolated_user_guard.gd")
const SLOT=preload("res://scripts/meta/campaign_v4_solo_slot.gd")
const STORE=preload("res://scripts/meta/campaign_checkpoint_store.gd")
const OLD=["user://campaigns/introduction/checkpoint_v1.json","user://campaigns/introduction/active_checkpoint_v1.json","user://campaigns/introduction/pending_total_loss_v1.json"]
var passed:=0
var failed:=0
func check(ok:bool,label:String)->void:
 if ok:passed+=1
 else:failed+=1
 print("PASS " if ok else "FAIL ",label)
func _init()->void:call_deferred("run")
func run()->void:
 if not GUARD.verdict_from_environment().get("ok",false) or OS.get_environment("SB_V4_HOME_COPY")!="1":quit(2);return
 var home:Dictionary=STORE.load_checkpoint_bound(SLOT.HOME_PATH)
 if not home.get("ok",false) or FileAccess.file_exists(SLOT.ACTIVE_PATH):quit(2);return
 var digest:String=String(home.payload.get("retired_active_checkpoint_sha256",""))
 var archive:=SLOT.ACTIVE_PATH.trim_suffix(".json")+".retired-"+digest+".json"
 var original:=FileAccess.get_file_as_bytes(archive)
 if original.is_empty() or FileAccess.get_sha256(archive)!=digest:quit(2);return
 var home_hash:=FileAccess.get_sha256(SLOT.HOME_PATH);var old:Array=[]
 for p in OLD:old.append(FileAccess.get_sha256(p))
 var mode:=OS.get_environment("SB_V4_HOME_REJECTION")
 var active:=FileAccess.open(SLOT.ACTIVE_PATH,FileAccess.WRITE);active.store_buffer(original)
 if mode=="foreign":active.store_string(" ")
 active.close()
 if mode=="archive_conflict":
  var existing:=FileAccess.open(archive,FileAccess.WRITE);existing.store_string("different archived evidence");existing.close()
 var active_before:=FileAccess.get_sha256(SLOT.ACTIVE_PATH);var archive_before:=FileAccess.get_sha256(archive)
 var result:Dictionary=SLOT.load_candidate()
 check(not result.get("ok",false),"foreign or conflicting active archive is rejected")
 check(FileAccess.get_sha256(SLOT.ACTIVE_PATH)==active_before and FileAccess.get_sha256(archive)==archive_before and FileAccess.get_sha256(SLOT.HOME_PATH)==home_hash,"active, archive and home bytes are preserved")
 var after:Array=[]
 for p in OLD:after.append(FileAccess.get_sha256(p))
 check(after==old,"introduction files remain unchanged")
 print("V4_HOME_REJECTION ",mode," %d/%d"%[passed,failed]);quit(1 if failed else 0)

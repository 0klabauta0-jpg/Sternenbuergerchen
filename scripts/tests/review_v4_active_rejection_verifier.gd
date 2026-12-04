extends SceneTree
## Destructive mutations apply only to an explicitly isolated COPY of a real live-save profile.
const GUARD=preload("res://scripts/tests/review2_isolated_user_guard.gd")
const SLOT=preload("res://scripts/meta/campaign_v4_solo_slot.gd")
const OLD=["user://campaigns/introduction/checkpoint_v1.json","user://campaigns/introduction/active_checkpoint_v1.json","user://campaigns/introduction/pending_total_loss_v1.json"]
var passed:=0
var failed:=0
func check(ok:bool,label:String)->void:
 if ok:passed+=1
 else:failed+=1
 print("PASS " if ok else "FAIL ",label)
func _init()->void:call_deferred("run")
func run()->void:
 if not GUARD.verdict_from_environment().get("ok",false):quit(2);return
 if OS.get_environment("SB_V4_REJECTION_COPY")!="1":printerr("explicit disposable copy required");quit(2);return
 var original:=FileAccess.get_file_as_bytes(SLOT.ACTIVE_PATH)
 var parsed:Variant=JSON.parse_string(original.get_string_from_utf8())
 if not parsed is Dictionary or not parsed.get("system_binding") is Dictionary or FileAccess.file_exists(SLOT.LOSS_PATH):quit(2);return
 var home_hash:=FileAccess.get_sha256(SLOT.HOME_PATH)
 var old:Array=[]
 for path in OLD:old.append(FileAccess.get_sha256(path))
 parsed.system_binding.fingerprint="0".repeat(64)
 var file:=FileAccess.open(SLOT.ACTIVE_PATH,FileAccess.WRITE);file.store_string(JSON.stringify(parsed));file.close()
 var foreign_hash:=FileAccess.get_sha256(SLOT.ACTIVE_PATH)
 check(not SLOT.load_candidate().get("ok",false) and FileAccess.get_sha256(SLOT.ACTIVE_PATH)==foreign_hash,"foreign active catalog rejected without modifying file")
 file=FileAccess.open(SLOT.ACTIVE_PATH,FileAccess.WRITE);file.store_buffer(original);file.close()
 var active_hash:=FileAccess.get_sha256(SLOT.ACTIVE_PATH)
 var pending:Dictionary={"loss_id":"test-conflict","checkpoint_sha256":home_hash,"penalty":{"rescue_fee":1,"morale_delta":0,"wounded":[],"morale_unit_ids":[]}}
 file=FileAccess.open(SLOT.LOSS_PATH,FileAccess.WRITE);file.store_string(JSON.stringify(pending));file.close()
 var loss_hash:=FileAccess.get_sha256(SLOT.LOSS_PATH)
 check(SLOT.load_candidate().get("reason","")=="active_loss_conflict","simultaneous unrelated active and loss rejected")
 check(FileAccess.get_sha256(SLOT.ACTIVE_PATH)==active_hash and FileAccess.get_sha256(SLOT.LOSS_PATH)==loss_hash and FileAccess.get_sha256(SLOT.HOME_PATH)==home_hash,"conflicting files remain byte-identical")
 var after:Array=[]
 for path in OLD:after.append(FileAccess.get_sha256(path))
 check(after==old,"introduction files remain byte-identical")
 print("V4_ACTIVE_REJECTION %d/%d"%[passed,failed]);quit(1 if failed else 0)

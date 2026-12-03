extends SceneTree
## Isolated copied profile: synthetic receipt based on an actual V4 active save.
const GUARD=preload("res://scripts/tests/review2_isolated_user_guard.gd")
const SLOT=preload("res://scripts/meta/campaign_v4_solo_slot.gd")
const STORE=preload("res://scripts/meta/campaign_checkpoint_store.gd")
const START=preload("res://scripts/meta/game_start_contract.gd")
const FLOW=preload("res://scenes/meta/meta_layer_test.tscn")
const OLD=["user://campaigns/introduction/checkpoint_v1.json","user://campaigns/introduction/active_checkpoint_v1.json","user://campaigns/introduction/pending_total_loss_v1.json"]
var passed:=0
var failed:=0
func check(ok:bool,label:String)->void:
 if ok:passed+=1
 else:failed+=1
 print("PASS " if ok else "FAIL ",label)
func _init()->void:call_deferred("run")
func run()->void:
 if not GUARD.verdict_from_environment().get("ok",false) or OS.get_environment("SB_V4_LOSS_COPY")!="1":quit(2);return
 var expected:Variant=JSON.parse_string(FileAccess.get_file_as_string("user://v4_active_loss_expected.json"))
 if not expected is Dictionary or not FileAccess.file_exists(SLOT.LOSS_PATH) or FileAccess.file_exists(SLOT.ACTIVE_PATH):quit(2);return
 if OS.get_environment("SB_LOSS_ARCHIVE_REPLAY")=="1":
  var artifact:=FileAccess.get_file_as_bytes(String(expected.archived))
  if artifact.is_empty() or FileAccess.get_sha256(String(expected.archived))!=expected.active_hash:quit(2);return
  var replay:=FileAccess.open(SLOT.ACTIVE_PATH,FileAccess.WRITE);replay.store_buffer(artifact);replay.close()
 check(START.request_v4_solo_experimental(self,"continue").get("ok",false),"V4 loss continue requested")
 var flow:Node=FLOW.instantiate();root.add_child(flow);current_scene=flow;await process_frame
 var config:Variant=flow.get("_campaign_start")
 check(config!=null and String(config.get("error_message")).is_empty(),"loss resumes V4 home")
 var loaded:Dictionary=STORE.load_checkpoint_bound(SLOT.HOME_PATH)
 check(loaded.get("ok",false) and int(loaded.payload.supply.credits)==int(expected.credits)-int(expected.fee),"rescue fee persisted exactly once")
 if loaded.get("ok",false):
  var wounded:=false
  for unit in loaded.payload.roster:
   if unit.get("unit_id")=="campaign_leader":wounded=unit.get("availability_status")=="wounded"
  check(wounded,"loss wound persisted")
 check(not FileAccess.file_exists(SLOT.LOSS_PATH) and not FileAccess.file_exists(SLOT.ACTIVE_PATH),"applied loss and active entry retired")
 check(FileAccess.file_exists(expected.archived) and FileAccess.get_sha256(expected.archived)==expected.active_hash,"original active archive remains byte-identical")
 var after:Array=[]
 for p in OLD:after.append(FileAccess.get_sha256(p))
 check(after==expected.old,"introduction files remain byte-identical")
 if is_instance_valid(flow):flow.process_mode=Node.PROCESS_MODE_DISABLED;flow.queue_free();await process_frame;await process_frame
 print("V4_ACTIVE_LOSS_CONTINUE %d/%d"%[passed,failed]);quit(1 if failed else 0)

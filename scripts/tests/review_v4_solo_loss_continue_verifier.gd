extends SceneTree
const GUARD=preload("res://scripts/tests/review2_isolated_user_guard.gd")
const START=preload("res://scripts/meta/game_start_contract.gd")
const FLOW=preload("res://scenes/meta/meta_layer_test.tscn")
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
 if not GUARD.verdict_from_environment().get("ok",false):quit(2);return
 var expected:Variant=JSON.parse_string(FileAccess.get_file_as_string("user://v4_loss_expected.json"))
 if not expected is Dictionary:quit(2);return
 if OS.get_environment("SB_LOSS_REPLAY")=="1":
  var receipt:=FileAccess.get_file_as_bytes("user://v4_loss_receipt_backup")
  var replay:=FileAccess.open(SLOT.LOSS_PATH,FileAccess.WRITE);replay.store_buffer(receipt);replay.close()
 check(START.request_v4_solo_experimental(self,"continue").get("ok",false),"continue requested")
 var flow:Node=FLOW.instantiate();root.add_child(flow);await process_frame
 var config:Variant=flow.get("_campaign_start")
 check(config!=null and String(config.get("error_message")).is_empty(),"V4 loss continue initialized")
 var loaded:Dictionary=STORE.load_checkpoint_bound(SLOT.HOME_PATH)
 check(loaded.get("ok",false),"restored home remains valid V4")
 if loaded.get("ok",false):
  check(int(loaded.payload.get("supply",{}).get("credits",0))==int(expected.credits)-int(expected.fee),"rescue fee persisted exactly once")
  var wounded:=false
  for unit in loaded.payload.get("roster",[]):
   if unit.get("unit_id")=="campaign_leader":wounded=unit.get("availability_status")=="wounded"
  check(wounded,"loss wound persisted")
 check(not FileAccess.file_exists(SLOT.LOSS_PATH),"applied loss retired")
 var after:Array=[]
 for p in OLD:after.append(FileAccess.get_sha256(p))
 check(after==expected.old,"old introduction slots remain unchanged")
 flow.queue_free();await process_frame;await process_frame
 print("V4_LOSS_CONTINUE %d/%d"%[passed,failed]);quit(1 if failed else 0)

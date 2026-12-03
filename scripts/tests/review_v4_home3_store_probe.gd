extends SceneTree
## Disposable copied V4 profile only. Tests the actual locked store on a
## healthy Home; no game values or live source files are altered.
const ISO=preload("res://scripts/tests/review2_isolated_user_guard.gd")
const START=preload("res://scripts/meta/game_start_contract.gd")
const FLOW=preload("res://scenes/meta/meta_layer_test.tscn")
const SLOT=preload("res://scripts/meta/campaign_v4_solo_slot.gd")
const STORE=preload("res://scripts/meta/campaign_checkpoint_store.gd")
const LOCK=preload("res://scripts/meta/campaign_checkpoint_lock.gd")
const TX=preload("res://scripts/meta/campaign_v4_home3_transaction.gd")
const ATOMIC=preload("res://scripts/core/atomic_file_writer.gd")
var passed:=0
var failed:=0
func _init()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
 if ok:passed+=1
 else:failed+=1
 print("PASS " if ok else "FAIL ",label)
func run()->void:
 if not ISO.verdict_from_environment().get("ok",false) or OS.get_environment("SB_RESCUE_REAL_COPY")!="1":quit(2);return
 var intro:=FileAccess.get_sha256("user://campaigns/introduction/checkpoint_v1.json")
 if not START.request_v4_solo_experimental(self,"continue").get("ok",false):quit(2);return
 var flow:Node=FLOW.instantiate();root.add_child(flow);await process_frame
 var runtime:Node=flow.get("_singleplayer_runtime")
 var start:RefCounted=flow.get("_campaign_start")
 var paths:=[SLOT.HOME_PATH,SLOT.ACTIVE_PATH,SLOT.LOSS_PATH]
 var before:=FileAccess.get_sha256(SLOT.HOME_PATH)
 var old_payload:Variant=JSON.parse_string(FileAccess.get_file_as_string(SLOT.HOME_PATH))
 var version:String=start.get("_v4_home_version")
 var lease:Dictionary=LOCK.acquire_guarded(paths)
 if not lease.get("ok",false):quit(2);return
 var prepared:Dictionary=TX.prepare_held(flow,runtime,version,lease.handle)
 check(prepared.get("ok",false),"real V4 owners prepare under real lease")
 if prepared.get("ok",false):
  var snapshot:Dictionary=TX.validate_held(prepared.prepared,lease.handle)
  var fleet:RefCounted=runtime.get("_travel")
  if snapshot.get("ok",false):
   var fake:Dictionary=STORE._save_solo_v4_prelocked(snapshot.payload,fleet.export_checkpoint_state(),version,lease.handle,"","",RefCounted.new())
   check(not fake.get("ok",false) and FileAccess.get_sha256(SLOT.HOME_PATH)==before,"fabricated owner token cannot write")
   var written:Dictionary=STORE._save_solo_v4_prelocked(snapshot.payload,fleet.export_checkpoint_state(),version,lease.handle,"","",prepared.prepared)
   check(written.get("ok",false),"normal locked store migrates copied schema 2 to schema 3 (%s)"%String(written.get("reason","ok")))
   var loaded:Dictionary=STORE.load_checkpoint_bound(SLOT.HOME_PATH)
   check(loaded.get("ok",false) and loaded.payload.get("schema_version")==3 and loaded.candidate.has("ship_systems"),"schema-3 file reloads with systems candidate")
   if written.get("ok",false) and old_payload is Dictionary:
    var upgraded_hash:=FileAccess.get_sha256(SLOT.HOME_PATH)
    var downgrade:Dictionary=STORE._save_solo_v4_prelocked(old_payload,fleet.export_checkpoint_state(),ATOMIC.file_version(SLOT.HOME_PATH),lease.handle)
    check(not downgrade.get("ok",false) and downgrade.get("reason","")=="previous_checkpoint_version_mismatch" and FileAccess.get_sha256(SLOT.HOME_PATH)==upgraded_hash,"old-schema writer cannot overwrite upgraded home")
  else:check(false,"held candidate validates")
  check(TX.release(prepared.prepared),"owner candidate releases")
 check(LOCK.release_guarded(lease.handle),"lease releases")
 check(FileAccess.get_sha256("user://campaigns/introduction/checkpoint_v1.json")==intro,"Introduction file is unchanged")
 flow.queue_free();await process_frame
 print("V4_HOME3_STORE %d/%d"%[passed,failed]);quit(1 if failed else 0)

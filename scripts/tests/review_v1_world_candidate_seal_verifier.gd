extends SceneTree
## Real saved V1 preflight; controlled in-memory tampering, no save publication.
const ISOLATION=preload("res://scripts/tests/review2_isolated_user_guard.gd")
const START=preload("res://scripts/meta/game_start_contract.gd")
const SCENE=preload("res://scripts/mission/campaign_active_scene_preflight.gd")
const WORLD=preload("res://scripts/mission/campaign_active_world_transaction.gd")
var checks:=0
var failures:=0
func _check(ok:bool,label:String)->void:
 checks+=1
 if not ok: failures+=1
 print("PASS: " if ok else "FAIL: ",label)
func _initialize()->void: call_deferred("_run")
func _run()->void:
 if not ISOLATION.verdict_from_environment().ok: print("ISOLATION REFUSED"); quit(2); return
 START.request_start(self,"campaign","continue")
 var flow:Node=load("res://scenes/meta/meta_layer_test.tscn").instantiate()
 root.add_child(flow)
 flow.set_process(false)
 var start:Variant=flow.get("_campaign_start")
 if not is_instance_valid(start) or not start.get("active_restore_in_progress"): print("FLOW FIXTURE REFUSED"); flow.queue_free(); await process_frame; quit(2); return
 start.set("active_restore_in_progress",false)
 var data:Dictionary=start.get("active_pending")
 var made:Dictionary=SCENE.instantiate_scene(data,start.get("checkpoint"))
 _check(made.get("ok",false),"real saved mission instantiates")
 if not made.get("ok",false): print(made); flow.queue_free(); await process_frame; quit(1); return
 var scene:Node=made.scene
 scene.hide()
 scene.get_node("SimulationRoot").process_mode=Node.PROCESS_MODE_ALWAYS
 scene.get_node("CombatLoopDriver").process_mode=Node.PROCESS_MODE_ALWAYS
 flow.call("_get_mission_host").add_child(scene)
 for i in 5: await physics_frame
 scene.get_node("SimulationRoot").process_mode=Node.PROCESS_MODE_DISABLED
 scene.get_node("CombatLoopDriver").process_mode=Node.PROCESS_MODE_DISABLED
 start.set("active_restore_in_progress",true)
 var candidate:Dictionary=WORLD.prepare(data,flow.get("_singleplayer_runtime"),scene)
 _check(candidate.get("ok",false),"actual world and scene prepare")
 if candidate.get("ok",false):
  var seal:Variant=candidate.get("route_seal")
  candidate["route_seal"]=RefCounted.new()
  _check(not WORLD.validate(candidate).get("ok",false),"forged route seal rejected")
  if seal==null: candidate.erase("route_seal")
  else: candidate["route_seal"]=seal
  var saved_hash:String=candidate.data_sha256
  candidate.data_sha256="forged"
  _check(not WORLD.validate(candidate).get("ok",false),"changed data binding rejected")
  candidate.data_sha256=saved_hash
  var original_start:Variant=flow.get("_campaign_start")
  flow.set("_campaign_start",load("res://scripts/meta/campaign_start_configuration.gd").new())
  _check(not WORLD.validate(candidate).get("ok",false),"foreign start owner rejected")
  flow.set("_campaign_start",original_start)
  var foreign_scene:=Node.new()
  candidate.scene.scene=foreign_scene
  _check(not WORLD.validate(candidate).get("ok",false),"foreign scene owner rejected")
  candidate.scene.scene=scene
  foreign_scene.free()
  var old_pad:String=candidate.world.route_bindings.pad
  candidate.world.route_bindings["pad"]="forged_pad"
  _check(not WORLD.validate(candidate).get("ok",false),"changed route binding rejected")
  var live_root:Node=flow.get("_singleplayer_runtime").get("_simulation")
  var old_campaign:Variant=live_root.get("_singleplayer_campaign_owner")
  var old_supply:Variant=live_root.get("_singleplayer_supply_owner")
  var home_path:String=load("res://scripts/meta/campaign_checkpoint_store.gd").DEFAULT_PATH
  var active_path:String=load("res://scripts/meta/campaign_active_checkpoint_store.gd").DEFAULT_PATH
  var home_hash:=FileAccess.get_sha256(home_path)
  var active_hash:=FileAccess.get_sha256(active_path)
  var refused:Dictionary=WORLD.commit(candidate,data)
  print("ROUTE_TAMPER_COMMIT result=",refused," old_owner_retained=",live_root.get("_singleplayer_campaign_owner")==old_campaign," live_pad_map=",flow.get("_singleplayer_runtime").get("_pad_by_craft"))
  _check(not refused.get("ok",false) and refused.get("reason","")=="active_route_binding_changed","real guarded commit rejects changed pad")
  _check(live_root.get("_singleplayer_campaign_owner")==old_campaign and live_root.get("_singleplayer_supply_owner")==old_supply and flow.get("_active_mission")==null and flow.get("_location_registry").location_ids().is_empty(),"refused commit retains live owners and registry")
  _check(home_hash==FileAccess.get_sha256(home_path) and active_hash==FileAccess.get_sha256(active_path),"refused commit retains both file hashes")
  _check(not DirAccess.dir_exists_absolute(ProjectSettings.globalize_path("user://campaigns/introduction/.campaign-checkpoint.lock")),"refused commit releases campaign lease")
  old_campaign=null;old_supply=null
  candidate.world.route_bindings["pad"]=old_pad
  var old_token:String=candidate.world.route_bindings.departure_token
  candidate.world.route_bindings["departure_token"]="forged_token"
  _check(not WORLD.validate(candidate).get("ok",false),"changed departure token rejected")
  candidate.world.route_bindings["departure_token"]=old_token
  var requests:Dictionary=candidate.world.space_requests.duplicate(true)
  candidate.world.space_requests["forged_request"]={"test":true}
  _check(not WORLD.validate(candidate).get("ok",false),"changed request map rejected")
  candidate.world.space_requests.clear()
  candidate.world.space_requests.merge(requests,true)
  var original:Variant=candidate.world.supply
  var impostor=load("res://scripts/core/singleplayer_supply_state.gd").new()
  var copied:Dictionary=impostor.restore_state(original.export_state())
  _check(copied.get("ok",false),"same-value foreign owner fixture created")
  candidate.world.supply=impostor
  _check(not WORLD.validate(candidate).get("ok",false),"same-value foreign supply owner rejected")
  candidate.world.supply=original
  original=null;impostor=null
  var recheck:Dictionary=WORLD.validate(candidate)
  print("RESTORED_CANDIDATE ",recheck)
  _check(recheck.get("ok",false),"restored exact candidate remains usable")
  seal=null
 candidate.clear();made.clear();data.clear();start=null
 flow.queue_free()
 await process_frame
 print("WORLD_CANDIDATE_SEAL checks=",checks," failures=",failures)
 quit(0 if failures==0 else 1)

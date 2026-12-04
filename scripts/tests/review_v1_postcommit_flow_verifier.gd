extends "res://scripts/tests/review_active_inbound_restart_verifier.gd"
## Controlled post-publication interruption, not a corrupted-checkpoint fixture.
const HOME_STORE=preload("res://scripts/meta/campaign_checkpoint_store.gd")
var scene:Node
var injected:=false
var manual:Dictionary={}
var before_home:=""
var before_active:=""
var captured_error:Dictionary={}
var home_guard:Dictionary={}
var home_physics_enabled:=true
var mission_can_process:=true
func _run()->void:
 before_home=FileAccess.get_sha256(HOME_STORE.DEFAULT_PATH)
 before_active=FileAccess.get_sha256(ACTIVE_STORE.DEFAULT_PATH)
 node_added.connect(_observe)
 await super._run()
func _observe(node:Node)->void:
 if node.get_parent()!=null and node.get_parent().name=="MissionHost" and node.has_meta("singleplayer_mission_identity"): scene=node
 if node.has_signal("runtime_status_changed"): node.runtime_status_changed.connect(_status.bind(node))
func _status(_status_value:Variant,actor:Node)->void:
 if injected or not is_instance_valid(scene) or not scene.is_ancestor_of(actor) or not is_instance_valid(_flow) or _flow.get("_active_mission")!=scene: return
 var start:Variant=_flow.get("_campaign_start")
 if not is_instance_valid(start) or not start.get("active_restore_in_progress"): return
 var lock_path:=ProjectSettings.globalize_path("user://campaigns/introduction/.campaign-checkpoint.lock")
 if not DirAccess.dir_exists_absolute(lock_path): return
 injected=true
 scene.get_node("SimulationRoot").tick_counter+=1
 call_deferred("_capture_after_commit")
func _capture_after_commit()->void:
 if not is_instance_valid(_flow): return
 captured_error=_flow.get_meta("campaign_active_restore_error",{}).duplicate(true)
 var start:Variant=_flow.get("_campaign_start")
 var runtime:Variant=_flow.get("_singleplayer_runtime")
 home_guard=start.get_home_checkpoint_guard(_flow,runtime) if is_instance_valid(start) else {}
 var home_sim:Variant=runtime.get("_simulation") if is_instance_valid(runtime) else null
 if is_instance_valid(home_sim): home_physics_enabled=home_sim.is_physics_processing()
 var mission_sim:Variant=scene.get_node_or_null("SimulationRoot") if is_instance_valid(scene) else null
 if is_instance_valid(mission_sim): mission_can_process=mission_sim.can_process()
 manual=_flow.request_campaign_save()
func _check(value:bool,label:String)->bool:
 if label=="fresh process restores mission" and injected and not value:
  print("EXPECTED: restore interrupted by controlled callback")
  return false
 return super._check(value,label)
func _finish()->void:
 for i in 180:
  if current_scene!=null and current_scene.scene_file_path=="res://scenes/ui/main_menu.tscn": break
  await process_frame
 var error:Dictionary=captured_error
 var status:Label=current_scene.get("_status_label") if current_scene!=null else null
 var message:String=status.text if status!=null else ""
 var menu_ok:=current_scene!=null and current_scene.scene_file_path=="res://scenes/ui/main_menu.tscn"
 var hashes_ok:=before_home==FileAccess.get_sha256(HOME_STORE.DEFAULT_PATH) and before_active==FileAccess.get_sha256(ACTIVE_STORE.DEFAULT_PATH)
 var ok:bool=injected and error.get("publication_may_have_occurred",false) and manual.get("reason","")=="active_restore_pending" and home_guard.get("reason","")=="active_restore_pending" and not home_physics_enabled and not mission_can_process and menu_ok and hashes_ok and message.to_lower().contains("unterbrochen") and not message.to_lower().contains("ungültig") and not message.to_lower().contains("ungueltig")
 print("POSTCOMMIT_FLOW injected=",injected," error=",error," manual=",manual," home_guard=",home_guard," home_physics=",home_physics_enabled," mission_can_process=",mission_can_process," menu=",menu_ok," hashes=",hashes_ok," message=",message," PASS=",ok)
 if is_instance_valid(_flow): _flow.queue_free()
 await process_frame
 quit(0 if ok else 1)

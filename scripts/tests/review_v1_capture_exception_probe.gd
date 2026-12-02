extends SceneTree
## Intentionally produces one SCRIPT ERROR in a child process. The marker is
## a cleanup probe, not a clean engine-log gate.
const GUARD=preload("res://scripts/tests/review2_isolated_user_guard.gd")
const START=preload("res://scripts/meta/campaign_start_configuration.gd")
const HOME=preload("res://scripts/meta/campaign_checkpoint_store.gd")
const ACTIVE=preload("res://scripts/meta/campaign_active_checkpoint_store.gd")
const LOCK=preload("res://scripts/meta/campaign_checkpoint_lock.gd")
class FaultFlow extends Node:
	func is_campaign_start()->bool:
		assert(false,"controlled_capture_assertion")
		return true
func _initialize()->void: call_deferred("_run")
func _run()->void:
	if not GUARD.verdict_from_environment().get("ok",false): quit(2); return
	var flow:=FaultFlow.new(); var runtime:=Node.new(); var start=START.new()
	var result:Variant=start.save_active_checkpoint(flow,runtime)
	var retry:Dictionary=LOCK.acquire([HOME.DEFAULT_PATH,ACTIVE.DEFAULT_PATH])
	var ok:bool=retry.get("ok",false) and (not result is Dictionary or not result.get("ok",true))
	if retry.get("ok",false): ok=LOCK.release(retry) and ok
	flow.free(); runtime.free()
	print("INJECTED_CAPTURE_ERROR_LOCK_RELEASE ","PASS" if ok else "FAIL")
	quit(0 if ok else 1)

extends "res://scripts/tests/review_active_inbound_restart_verifier.gd"
## Observe the real restored scene becoming visible while its commit is still
## executing; a second process attempts a cooperative home write there.
var _commit_lock_observed:=false
var _commit_child_ok:=false
func _run()->void:
	node_added.connect(_observe_node)
	await super._run()
func _observe_node(node:Node)->void:
	if node is CanvasItem and node.get_parent()!=null and node.get_parent().name=="MissionHost":
		node.visibility_changed.connect(_observe_visibility.bind(node))
func _observe_visibility(scene:CanvasItem)->void:
	if _commit_lock_observed or not is_instance_valid(_flow) or _flow.get("_active_mission")!=scene: return
	var start:Variant=_flow.get("_campaign_start")
	if not is_instance_valid(start) or not start.get("active_restore_in_progress"): return
	_commit_lock_observed=true
	var output:=[]
	var code:=OS.execute(OS.get_executable_path(),["--headless","--path",ProjectSettings.globalize_path("res://"),"--script","res://scripts/tests/review_v1_capture_lock_child.gd"],output,true)
	print("LIVE_RESTORE_COMMIT_CHILD ",output)
	_commit_child_ok=code==0 and not str(output).contains("ERROR:")
func _finish()->void:
	_check(_commit_lock_observed and _commit_child_ok,"real scene publication excludes a concurrent home writer")
	await super._finish()

extends SceneTree
const GUARD=preload("res://scripts/tests/review2_isolated_user_guard.gd")
const K: GDScript=preload("res://scripts/terrain/landscape_kulisse.gd")
func _init() -> void:
	if GUARD.require_isolated_user_data(): call_deferred("run")
func run() -> void:
	var client:=Node.new(); root.add_child(client)
	K.call("acquire_preload_client",client)
	var pending:int=K.call("get_pending_preload_count")
	K.call("release_preload_client",client,true)
	print("REVIEW_P2_IMMEDIATE_EXIT pending=%d" % pending)
	quit(0 if pending>0 else 1)

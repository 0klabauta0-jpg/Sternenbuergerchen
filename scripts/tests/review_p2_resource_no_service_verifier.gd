extends SceneTree
const GUARD=preload("res://scripts/tests/review2_isolated_user_guard.gd")
const K: GDScript=preload("res://scripts/terrain/landscape_kulisse.gd")
const VIEW=preload("res://scripts/terrain/terrain_map_3d_view.gd")
func _init() -> void:
	if GUARD.require_isolated_user_data(): call_deferred("run")
func run() -> void:
	var service := root.get_node_or_null("SceneLoadingService")
	if service != null: service.queue_free()
	await process_frame
	var client:=Node.new(); root.add_child(client)
	K.call("acquire_preload_client",client)
	var started: int=K.call("get_pending_preload_count")
	VIEW.drain_orphan_pool_tasks(true)
	var passed: bool=not bool(K.call("has_preload_maintenance_owner")) and started>0 and int(K.call("get_pending_preload_count"))==0
	K.call("release_preload_client",client,true)
	client.queue_free(); await process_frame
	print("REVIEW_P2_NO_SERVICE passed=%d failed=%d" % [1 if passed else 0,0 if passed else 1]); quit(0 if passed else 1)

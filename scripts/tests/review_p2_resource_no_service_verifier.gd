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
	K.call("acquire_preload_client",client)
	K.call("release_preload_client",client,true)
	VIEW.drain_orphan_pool_tasks(true)
	var cancelled_clean: bool=int(K.call("get_pending_preload_count"))==0 and int(K.call("get_ready_preload_count"))==0
	K.call("acquire_preload_client",client)
	var deadline := Time.get_ticks_msec()+30000
	while int(K.call("get_pending_preload_count"))>0 and Time.get_ticks_msec()<deadline:
		for key: Variant in K.TYPES: K.call("scene_ready",String(key))
		await process_frame
	var view_drives_queue: bool=int(K.call("get_pending_preload_count"))==0 and int(K.call("get_ready_preload_count"))>0
	K.call("release_preload_client",client,true)
	client.queue_free(); await process_frame
	var total: int=int(passed)+int(cancelled_clean)+int(view_drives_queue)
	print("REVIEW_P2_NO_SERVICE passed=%d failed=%d" % [total,3-total]); quit(0 if total==3 else 1)

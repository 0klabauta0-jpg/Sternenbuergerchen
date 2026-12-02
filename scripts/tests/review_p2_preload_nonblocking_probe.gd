extends SceneTree
const GUARD=preload("res://scripts/tests/review2_isolated_user_guard.gd")
const K: GDScript=preload("res://scripts/terrain/landscape_kulisse.gd")
const FLOW=preload("res://scripts/meta/meta_layer_flow.gd")
func _init() -> void:
	if GUARD.require_isolated_user_data(): call_deferred("run")
func memory() -> Dictionary:
	var output:=[]
	var expression := "$p=Get-Process -Id %d; [Console]::WriteLine(('{0},{1}' -f $p.PrivateMemorySize64,$p.WorkingSet64))" % OS.get_process_id()
	var code := OS.execute("powershell.exe",["-NoProfile","-NonInteractive","-Command",expression],output,true)
	var parts := String(output[0]).strip_edges().split(",") if code==0 and not output.is_empty() else PackedStringArray()
	return {"private_bytes":int(parts[0]) if parts.size()==2 else -1,"working_set_bytes":int(parts[1]) if parts.size()==2 else -1,"godot_static_bytes":int(Performance.get_monitor(Performance.MEMORY_STATIC))}
func run() -> void:
	var flow=FLOW.new()
	var client:=Node.new(); root.add_child(client)
	var before:=memory()
	K.call("acquire_preload_client",client)
	var start:=Time.get_ticks_usec()
	K.call("release_preload_client",client,true)
	var cancel_usec:=Time.get_ticks_usec()-start
	start=Time.get_ticks_usec()
	flow.call("_exit_tree")
	var exit_usec:=Time.get_ticks_usec()-start
	var pending_after_exit:int=K.call("get_pending_preload_count")
	start=Time.get_ticks_usec()
	var deadline:=Time.get_ticks_msec()+30000
	while int(K.call("get_pending_preload_count"))>0 and Time.get_ticks_msec()<deadline: await process_frame
	var background_usec:=Time.get_ticks_usec()-start
	var after:=memory()
	var ready:int=K.call("get_ready_preload_count")
	var used:int=Dictionary(K.get("_scenes")).size()
	flow.free(); client.queue_free(); await process_frame
	print("P2_RESOURCE_NONBLOCKING ",JSON.stringify({"engine":Engine.get_version_info(),"display":DisplayServer.get_name(),"before":before,"after_cleanup":after,"cancel_usec":cancel_usec,"flow_exit_usec":exit_usec,"background_finish_usec":background_usec,"pending_after_exit":pending_after_exit,"pending_after_cleanup":K.call("get_pending_preload_count"),"ready_unused":ready,"used_scenes":used,"gpu_memory":"not measured"}))
	if pending_after_exit<=0 or int(K.call("get_pending_preload_count"))!=0 or ready!=0 or used!=0 or int(before.private_bytes)<0 or int(after.private_bytes)<0: quit(1); return
	quit(0)

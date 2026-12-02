extends SceneTree
const GUARD = preload("res://scripts/tests/review2_isolated_user_guard.gd")
const K: GDScript = preload("res://scripts/terrain/landscape_kulisse.gd")
const VIEW = preload("res://scripts/terrain/terrain_map_3d_view.gd")
const FLOW = preload("res://scripts/meta/meta_layer_flow.gd")
func _init() -> void:
	if GUARD.require_isolated_user_data(): call_deferred("run")
func memory() -> Dictionary:
	var output := []
	var expression := "$p=Get-Process -Id %d; [Console]::WriteLine(('{0},{1}' -f $p.PrivateMemorySize64,$p.WorkingSet64))" % OS.get_process_id()
	var exit_code := OS.execute("powershell.exe", ["-NoProfile", "-NonInteractive", "-Command", expression], output, true)
	var parts := String(output[0]).strip_edges().split(",") if exit_code == 0 and not output.is_empty() else PackedStringArray()
	return {"private_bytes":int(parts[0]) if parts.size()==2 else -1, "working_set_bytes":int(parts[1]) if parts.size()==2 else -1, "godot_static_bytes":int(Performance.get_monitor(Performance.MEMORY_STATIC))}
func run() -> void:
	var flow = FLOW.new()
	var before := memory()
	K.call("preload_scenes")
	var started := Time.get_ticks_usec()
	flow.call("_exit_tree")
	var cold_usec := Time.get_ticks_usec() - started
	var after := memory()
	var scenes: Variant = K.get("_scenes")
	if not scenes is Dictionary:
		push_error("preload cache is not observable in this probe"); quit(1); return
	var count: int = scenes.size()
	var warm_started := Time.get_ticks_usec()
	flow.call("_exit_tree")
	var warm_usec := Time.get_ticks_usec() - warm_started
	flow.free()
	scenes.clear()
	for frame in 5: await process_frame
	var released := memory()
	print("P2_RESOURCE_MEASURE ", JSON.stringify({"engine":Engine.get_version_info(), "display":DisplayServer.get_name(), "before":before,"after":after,"after_cache_clear":released,"scene_count":count,"pending":K.call("get_pending_preload_count"),"cold_flow_exit_usec":cold_usec,"warm_flow_exit_usec":warm_usec,"gpu_memory":"not measured"}))
	if count != K.TYPES.size() or int(before.private_bytes)<0 or int(after.private_bytes)<0 or int(released.private_bytes)<0: quit(1); return
	quit(0)

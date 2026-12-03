extends SceneTree
## Tests the real View's suspended setup step; no map or gameplay state is changed.
const VIEW = preload("res://scripts/terrain/terrain_map_3d_view.gd")
var passed := 0
var failed := 0
func check(ok: bool, label: String) -> void:
 if ok: passed += 1
 else: failed += 1
 print("PASS " if ok else "FAIL ",label)
func _init() -> void: call_deferred("run")
func observe(view: Node, generation: int, state: Dictionary) -> void:
 state.result = await view._prefill_step(generation,"field")
 state.resumptions += 1
func run() -> void:
 var view: Node = VIEW.new()
 root.add_child(view)
 view.set_process(false)
 view.set("_terrain_resource_prefill_only",true)
 view.set("_terrain_resource_status","preparing_resources")
 view.set("_prefill_setup_pending",true)
 var generation: int = view.get("_prefill_generation")
 var first := {"resumptions":0,"result":true}
 var second := {"resumptions":0,"result":true}
 var reentry := {"calls":0,"before":"","after":""}
 view._prefill_setup_tick.connect(func() -> void:
  reentry.calls += 1
  reentry.before = String(view.get("_terrain_resource_status"))
  view.cancel_terrain_resource_prefill()
  view.configure_terrain_resource_prefill(null)
  reentry.after = String(view.get("_terrain_resource_status"))
 )
 observe(view,generation,first)
 observe(view,generation,second)
 check(first.resumptions==0 and second.resumptions==0,"two setup steps wait before exit")
 view.queue_free()
 await process_frame
 check(first.resumptions==1 and not first.result,"first step resumes once and rejects old generation")
 check(second.resumptions==1 and not second.result,"second step resumes once and rejects old generation")
 check(reentry.calls==1 and reentry.before==reentry.after,"synchronous callback cannot cancel or start a new preparation during exit")
 for i in 2: await process_frame
 check(first.resumptions==1 and second.resumptions==1,"exit does not resume a step twice")
 var reused: Node = VIEW.new()
 root.add_child(reused)
 root.remove_child(reused)
 root.add_child(reused)
 reused.set("_terrain_resource_status","preparing_resources")
 reused.cancel_terrain_resource_prefill()
 check(reused.get("_terrain_resource_status")=="cancelled","a re-entered view accepts normal cancellation again")
 reused.queue_free()
 await process_frame
 VIEW.drain_orphan_pool_tasks(true)
 print("P8_PREFILL_EXIT_WAKE %d/%d" % [passed,failed])
 quit(1 if failed else 0)

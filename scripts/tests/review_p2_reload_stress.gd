extends SceneTree
const K=preload("res://scripts/terrain/landscape_kulisse.gd")
func _init(): call_deferred("run")
func run():
 var n=Node.new(); root.add_child(n)
 var count:=int(OS.get_environment("SB_STRESS_COUNT")) if not OS.get_environment("SB_STRESS_COUNT").is_empty() else 100
 var delay:=float(OS.get_environment("SB_STRESS_DELAY"))
 for i in count:
  K.acquire_preload_client(n)
  K.collect_preloaded_scenes(true)
  print("STRESS ", i, " ready=",K.get_ready_preload_count())
  K.release_preload_client(n,true)
  if delay>0.0: await create_timer(delay).timeout
 n.queue_free(); await process_frame; quit()

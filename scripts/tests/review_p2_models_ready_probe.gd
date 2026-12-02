extends SceneTree
const K: GDScript=preload("res://scripts/terrain/landscape_kulisse.gd")
func _init(): call_deferred("run")
func run():
 var n=Node.new(); root.add_child(n)
 var start=Time.get_ticks_usec()
 K.acquire_preload_client(n)
 var first=-1; var times={}; var deadline=Time.get_ticks_msec()+30000
 while times.size()<K.TYPES.size() and Time.get_ticks_msec()<deadline:
  for key in K.TYPES:
   if not times.has(key) and K.scene_ready(key):
    times[key]=Time.get_ticks_usec()-start
    if first<0: first=times[key]
  await process_frame
 var all=Time.get_ticks_usec()-start
 var completed:=times.size()==K.TYPES.size()
 print("P2_MODELS_READY ",JSON.stringify({"first_usec":first,"all_usec":all,"times_usec":times,"ready":K.get_ready_preload_count(),"pending":K.get_pending_preload_count()}))
 K.release_preload_client(n,true)
 n.queue_free(); await process_frame
 if not completed or K.get_ready_preload_count()!=0:
  push_error("model readiness probe incomplete or retained unused scenes")
  quit(1); return
 quit()

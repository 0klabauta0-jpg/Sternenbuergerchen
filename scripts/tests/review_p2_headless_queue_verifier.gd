extends SceneTree
const K: GDScript = preload("res://scripts/terrain/landscape_kulisse.gd")
var passed := 0
var failed := 0
func _init() -> void: call_deferred("run")
func check(ok: bool, label: String) -> void:
 if ok: passed += 1
 else: failed += 1
 print("PASS " if ok else "FAIL ", label)
func run() -> void:
 if DisplayServer.get_name() != "headless": push_error("headless only"); quit(1); return
 var client:=Node.new(); root.add_child(client)
 K.acquire_preload_client(client)
 var count:=0
 for key in K.TYPES:
  var status:=ResourceLoader.load_threaded_get_status(K.DIR+String(K.TYPES[key]["file"]))
  if status in [ResourceLoader.THREAD_LOAD_IN_PROGRESS, ResourceLoader.THREAD_LOAD_LOADED]: count+=1
 check(count==1, "nur ein ResourceLoader-Auftrag gleichzeitig gestartet")
 check(K.get_pending_preload_count()==K.TYPES.size(), "alle sieben Modelle vorgemerkt")
 K.release_preload_client(client,true)
 K.collect_preloaded_scenes(false)
 check(K.get_pending_preload_count()<=1, "Abbruch verwirft nicht gestartete Auftraege")
 var deadline:=Time.get_ticks_msec()+30000
 while K.get_pending_preload_count()>0 and Time.get_ticks_msec()<deadline: await process_frame
 check(K.get_pending_preload_count()==0 and K.get_ready_preload_count()==0, "letzte Anfrage ohne bleibenden Szenencache abgeholt")
 client.queue_free(); await process_frame
 print("P2_HEADLESS_QUEUE %d/%d" % [passed, failed]); quit(1 if failed else 0)

extends SceneTree
const GUARD=preload("res://scripts/tests/review2_isolated_user_guard.gd")
const K: GDScript=preload("res://scripts/terrain/landscape_kulisse.gd")
var passed:=0
var failed:=0
func _init() -> void:
	if GUARD.require_isolated_user_data(): call_deferred("run")
func check(ok:bool,label:String) -> void:
	if ok: passed+=1
	else: failed+=1
	print("PASS " if ok else "FAIL ",label)
func run() -> void:
	if not K.has_method("acquire_preload_client"):
		check(false,"kulissen-vorladung hat explizite schwache View-Besitzer")
		print("REVIEW_P2_RESOURCE_LIFETIME passed=%d failed=%d"%[passed,failed]); quit(1); return
	var a:=Node.new(); var b:=Node.new(); root.add_child(a); root.add_child(b)
	K.call("acquire_preload_client",a); K.call("acquire_preload_client",b)
	check(int(K.call("get_preload_client_count"))==2 and int(K.call("get_pending_preload_count"))>0,"zwei aktive Views teilen eigene Vorladeanfragen")
	K.call("release_preload_client",a,true)
	check(int(K.call("get_preload_client_count"))==1,"Abbruch eines Nutzers laesst zweiten Nutzer bestehen")
	var key: String=String(K.TYPES.keys()[0]); var used: PackedScene=K.call("_scene",key)
	check(used!=null,"verbleibender Nutzer kann Modell beziehen")
	K.call("release_preload_client",b,true)
	var deadline:=Time.get_ticks_msec()+30000
	while int(K.call("get_pending_preload_count"))>0 and Time.get_ticks_msec()<deadline: await process_frame
	check(int(K.call("get_pending_preload_count"))==0 and int(K.call("get_ready_preload_count"))==0,"nach letztem Abbruch automatisch abgeholt und ungenutzte Modelle freigegeben")
	check(K.call("_scene",key)==used,"bereits verwendete Szene behaelt ihre Identitaet")
	K.call("acquire_preload_client",a)
	K.call("release_preload_client",a,false)
	K.call("collect_preloaded_scenes",true)
	var handoff: int=K.call("get_ready_preload_count")
	check(handoff>0,"erfolgreicher Abbau behaelt begrenztes Handoff-Fenster")
	K.call("acquire_preload_client",b)
	check(int(K.call("get_preload_client_count"))==1 and int(K.call("get_ready_preload_count"))==handoff,"neuer Nutzer uebernimmt vorbereitete Szenen")
	K.call("release_preload_client",b,true)
	check(int(K.call("get_ready_preload_count"))==0,"letzter Abbruch raeumt Handoff-Szenen weg")
	K.call("acquire_preload_client",a)
	K.call("release_preload_client",a,false)
	K.call("collect_preloaded_scenes",true)
	check(int(K.call("get_ready_preload_count"))>0,"Handoff-Cache vor Fristablauf vorhanden")
	K.set("_preload_handoff_until_msec", Time.get_ticks_msec()-1)
	K.call("service_preload_cleanup",false)
	check(int(K.call("get_ready_preload_count"))==0,"ungenutzter Handoff-Cache wird nach Frist freigegeben")
	var vanished := Node.new(); root.add_child(vanished)
	K.call("acquire_preload_client", vanished)
	K.call("collect_preloaded_scenes", true)
	check(int(K.call("get_ready_preload_count")) > 0, "schwacher Nutzer hat vorbereitete Szenen")
	vanished.queue_free()
	deadline = Time.get_ticks_msec() + 5000
	while int(K.call("get_ready_preload_count")) > 0 and Time.get_ticks_msec() < deadline: await process_frame
	check(int(K.call("get_ready_preload_count")) == 0 and int(K.call("get_preload_client_count")) == 0, "verschwundener schwacher Nutzer wird automatisch bereinigt")
	a.queue_free(); b.queue_free(); await process_frame
	print("REVIEW_P2_RESOURCE_LIFETIME passed=%d failed=%d"%[passed,failed]); quit(1 if failed else 0)

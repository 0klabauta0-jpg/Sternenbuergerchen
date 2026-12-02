extends SceneTree
const GUARD=preload("res://scripts/tests/review2_isolated_user_guard.gd")
const K: GDScript=preload("res://scripts/terrain/landscape_kulisse.gd")
const VIEW=preload("res://scripts/terrain/terrain_map_3d_view.gd")
const MAP=preload("res://scripts/terrain/terrain_map_data.gd")
var passed:=0
var failed:=0
func _init() -> void:
	if GUARD.require_isolated_user_data(): call_deferred("run")
func check(ok:bool,label:String) -> void:
	if ok: passed+=1
	else: failed+=1
	print("PASS " if ok else "FAIL ",label)
func run() -> void:
	var map=MAP.load_from_file("res://maps/satellite_crash_site.json")
	var a=VIEW.new(); var b=VIEW.new()
	root.add_child(a); root.add_child(b); a.hide(); b.hide()
	a.set_authoring_markers_visible(false); b.set_authoring_markers_visible(false)
	await process_frame
	a.configure_terrain_resource_prefill(map); b.configure_terrain_resource_prefill(map)
	var deadline:=Time.get_ticks_msec()+120000
	while int(K.call("get_preload_client_count"))<2 and Time.get_ticks_msec()<deadline: await process_frame
	check(int(K.call("get_preload_client_count"))==2, "zwei echte Vorbereitungsansichten registrieren sich")
	a.cancel_terrain_resource_prefill(); a.queue_free(); await process_frame
	check(int(K.call("get_preload_client_count"))==1 and b.get_terrain_resource_preparation_snapshot().status!="cancelled", "Abbruch der ersten Ansicht laesst zweite Ansicht aktiv")
	var key: String = String(K.TYPES.keys()[0])
	var used_scene: PackedScene = K.call("_scene", key)
	check(used_scene != null, "zweite echte Ansicht kann trotz fremdem Abbruch eine Kulisse beziehen")
	b.cancel_terrain_resource_prefill(); b.queue_free(); await process_frame
	check(int(K.call("get_preload_client_count"))==0, "letzter Abbruch loest eigenen Besitzer")
	deadline=Time.get_ticks_msec()+30000
	while (int(K.call("get_pending_preload_count"))>0 or not VIEW._orphan_pool_tasks.is_empty()) and Time.get_ticks_msec()<deadline:
		VIEW.drain_orphan_pool_tasks(false); await process_frame
	check(int(K.call("get_pending_preload_count"))==0 and int(K.call("get_ready_preload_count"))==0 and VIEW._orphan_pool_tasks.is_empty(), "gemeinsame Aufgaben und ungenutzte Kulissen vollstaendig abgeholt")
	check(K.call("_scene",key)==used_scene, "verwendete Szene behaelt nach letztem Abbruch ihre Identitaet")
	print("REVIEW_P2_TWO_VIEWS passed=%d failed=%d"%[passed,failed]); quit(1 if failed else 0)

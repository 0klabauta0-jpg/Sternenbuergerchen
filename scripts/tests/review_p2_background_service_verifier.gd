extends SceneTree
const SERVICE=preload("res://scripts/ui/scene_loading_service.gd")
var passed:=0
var failed:=0
var state := {"polls":0,"finals":0}
func _init() -> void: call_deferred("run")
func check(ok:bool,label:String) -> void:
	if ok: passed+=1
	else: failed+=1
	print("PASS " if ok else "FAIL ",label)
func work(final:bool) -> bool:
	if final: state.finals+=1; return false
	state.polls+=1
	return true
func run() -> void:
	var service=SERVICE.new(); root.add_child(service)
	await process_frame
	service.register_background_cleanup(work)
	service.register_background_cleanup(work)
	check(service.get("_background_cleanups").size()==1,"identische Cleanup-Registrierung wird nicht verdoppelt")
	var deadline:=Time.get_ticks_msec()+2000
	while state.polls==0 and Time.get_ticks_msec()<deadline: await process_frame
	check(state.polls>0,"Dienst bearbeitet Cleanup auch ohne aktiven Szenenwechsel")
	service.call("_finish", OK)
	check(service.is_processing(),"Ende eines Szenenwechsels laesst offenen Cleanup aktiv")
	service.queue_free(); await process_frame
	check(state.finals==1,"erst echter Dienstabbau fuehrt abschliessenden Cleanup aus")
	print("REVIEW_P2_BACKGROUND_SERVICE passed=%d failed=%d"%[passed,failed]); quit(1 if failed else 0)

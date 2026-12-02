extends SceneTree
const SCREEN=preload("res://scripts/ui/star_map_screen.gd")
var accepted:=false
var calls:=0
var state:={"space_travel":{"phase":"orbit","craft_id":"ship"},"campaign":{"selected_location_id":"satellite_crash"},"map_preparation":{"status":"cancelled"}}
var passed:=0
var failed:=0
func _init(): call_deferred("run")
func check(ok:bool,label:String):
 if ok: passed+=1
 else: failed+=1
 print("PASS " if ok else "FAIL ",label)
func command(op:String,payload:Dictionary) -> Dictionary:
 calls+=1
 if accepted: return {"ok":true}
 return {"ok":false,"reason":"orbit_direction_conflict","message":"Während des Ausflugs ist kein Anflug vorgemerkt"}
func run():
 var screen=SCREEN.new(); root.add_child(screen)
 screen.configure(func(): return state,Callable(self,"command"))
 screen.call("_begin_approach")
 var error:String=screen.call("get_ui_snapshot").error
 check(calls==1 and "Ausflugs" in error,"abgelehnter Sternkartenknopf zeigt den Grund")
 for i in 3: screen.call("refresh")
 check(String(screen.call("get_ui_snapshot").error)==error and not error.is_empty(),"wiederholtes Refresh behaelt Fehlermeldung")
 accepted=true; screen.call("_begin_approach")
 check(calls==2 and String(screen.call("get_ui_snapshot").error).is_empty(),"erfolgreicher erneuter Anflug loescht Fehlermeldung")
 accepted=false; screen.call("_begin_approach")
 state.map_preparation.status="preparing"; screen.call("refresh")
 state.map_preparation.status="cancelled"; screen.call("refresh")
 check(String(screen.call("get_ui_snapshot").error).is_empty(),"neuer Abbruchzustand raeumt alten Fehler einmalig")
 screen.queue_free(); await process_frame
 print("P2_UI_FEEDBACK %d/%d" % [passed,failed]); quit(1 if failed else 0)

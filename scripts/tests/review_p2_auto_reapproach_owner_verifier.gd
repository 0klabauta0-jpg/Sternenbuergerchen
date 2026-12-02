extends SceneTree
const ADAPTER=preload("res://scripts/meta/singleplayer_runtime_adapter.gd")
class FakeSim extends Node:
 var confirmed:=true
 var starts:=0
 var start_result:={"ok":true}
 func has_confirmed_cancelled_departure(_a:Node,_craft:String,_token:String)->bool: return confirmed
 func start_singleplayer_orbit_transit(_a:Node,_craft:String,_location:String,_direction:String,_id:String)->Dictionary:
  starts+=1
  return start_result.duplicate(true)
class TestAdapter extends ADAPTER:
 var preview_result:={"ok":true}
 func preview_reapproach(_craft:String)->Dictionary: return preview_result.duplicate(true)
var passed:=0
var failed:=0
func _init(): call_deferred("run")
func check(ok:bool,label:String):
 if ok: passed+=1
 else: failed+=1
 print("PASS " if ok else "FAIL ",label)
func run():
 var sim:=FakeSim.new(); var adapter:=TestAdapter.new(); root.add_child(sim); root.add_child(adapter)
 if not adapter.has_method("_start_cancelled_reapproach_transit"):
  check(false,"Owner bietet sicheren automatischen Wiederanflug"); adapter.free(); sim.free(); quit(1); return
 adapter._simulation=sim; adapter._departure_token_by_craft={"ship":"paid"}
 sim.confirmed=false
 var result:Dictionary=adapter.call("_start_cancelled_reapproach_transit","ship","satellite_crash","one","sig")
 check(not result.get("ok",false) and sim.starts==0,"fremder oder fehlender Abbruchbeleg startet keinen Transit")
 sim.confirmed=true; adapter.preview_result={"ok":false,"reason":"departure_changed"}
 result=adapter.call("_start_cancelled_reapproach_transit","ship","satellite_crash","two","sig")
 check(not result.get("ok",false) and sim.starts==0,"ungueltige Abflugvorschau startet keinen Transit")
 adapter.preview_result={"ok":true,"departure":{"craft_id":"other","destination_location_id":"satellite_crash"}}
 result=adapter.call("_start_cancelled_reapproach_transit","ship","satellite_crash","wrong-ship","sig")
 check(not result.get("ok",false) and sim.starts==0,"Beleg eines anderen Schiffs startet keinen Transit")
 adapter.preview_result={"ok":true,"departure":{"craft_id":"ship","destination_location_id":"other"}}
 result=adapter.call("_start_cancelled_reapproach_transit","ship","satellite_crash","wrong-target","sig")
 check(not result.get("ok",false) and sim.starts==0,"Beleg fuer anderes Ziel startet keinen Transit")
 adapter.preview_result={"ok":true,"departure":{"craft_id":"ship","destination_location_id":"satellite_crash"}}; sim.start_result={"ok":false,"reason":"contact_detected"}
 result=adapter.call("_start_cancelled_reapproach_transit","ship","satellite_crash","three","sig")
 check(not result.get("ok",false) and not adapter._surface_orbit_intents.has("ship"),"Simulationsablehnung veraendert keinen Transitvorsatz")
 sim.start_result={"ok":true}
 result=adapter.call("_start_cancelled_reapproach_transit","ship","satellite_crash","four","sig")
 var intent:Dictionary=adapter._surface_orbit_intents.get("ship",{})
 check(result.get("ok",false) and result.get("pending",false) and intent.get("direction")=="inbound" and intent.get("status")=="flying" and Dictionary(intent.get("pending_approach",{})).get("request_id")=="four","bestaetigter Beleg startet Einflug und merkt Originalanfrage vor")
 adapter.free(); sim.free(); print("P2_AUTO_REAPPROACH %d/%d"%[passed,failed]); quit(1 if failed else 0)

extends SceneTree
const GUARD=preload("res://scripts/tests/review2_isolated_user_guard.gd")
const START=preload("res://scripts/meta/game_start_contract.gd")
const FLOW=preload("res://scenes/meta/meta_layer_test.tscn")
const FLEET=preload("res://scripts/core/singleplayer_fleet_travel_state.gd")
const BIND=preload("res://scripts/meta/campaign_system_binding.gd")
var passed:=0
var failed:=0
func check(ok:bool,label:String)->void:
 if ok:passed+=1
 else:failed+=1
 print("PASS " if ok else "FAIL ",label)
func _init()->void:call_deferred("run")
func run()->void:
 if not GUARD.verdict_from_environment().get("ok",false):quit(2);return
 var request:Dictionary=START.request_start(self,"campaign","new")
 check(request.get("ok",false),"real new campaign request")
 var flow:Node=FLOW.instantiate();root.add_child(flow);await process_frame
 var runtime:Node=flow.get("_singleplayer_runtime")
 var start:Variant=flow.get("_campaign_start")
 check(is_instance_valid(runtime) and start!=null,"real runtime and campaign start owners exist")
 if not is_instance_valid(runtime) or start==null:
  flow.queue_free();await process_frame;quit(1);return
 var before:Dictionary=start.capture_home_checkpoint(flow,runtime)
 check(before.get("ok",false) and before.get("payload",{}).get("schema_version")==1,"existing V2 real capture remains schema 1")
 if not start.has_method("capture_bound_home_candidate"):
  check(false,"explicit nonpublishing V4 home capture exists")
  print("V4_LIVE_HOME_CAPTURE %d/%d"%[passed,failed]);flow.queue_free();await process_frame;quit(1);return
 var fleet=FLEET.new();check(fleet.configure(4).get("ok",false),"V4 fleet configures")
 var ships:Array=flow.get("_homebase_aircraft_definitions")
 for ship:Dictionary in ships:fleet.register_craft(String(ship.craft_id))
 var sim:Node=runtime.get("_simulation")
 runtime.set("_travel",fleet)
 sim.configure_singleplayer_owners(runtime.get("_campaign"),runtime.get("_supply"),runtime.get("_onboarding"),fleet)
 var files:=["user://campaigns/introduction/checkpoint_v1.json","user://campaigns/introduction/active_checkpoint_v1.json","user://campaigns/introduction/pending_total_loss_v1.json"]
 var versions:Array=[]
 for p in files:versions.append(FileAccess.get_sha256(p) if FileAccess.file_exists(p) else "missing")
 check(not start.capture_home_checkpoint(flow,runtime).get("ok",false),"legacy capture refuses V4")
 var result:Dictionary=start.call("capture_bound_home_candidate",flow,runtime)
 check(result.get("ok",false),"real grounded V4 owners produce bound candidate")
 if result.get("ok",false):
  var home:Dictionary=result.payload
  check(home.get("schema_version")==2 and home.get("system_binding",{}).get("version")==4,"candidate carries version 4 in schema 2")
  check(BIND.validate_home(home,fleet.export_checkpoint_state()).get("ok",false),"candidate validates against exact real fleet")
  var v2:Dictionary=before.payload.duplicate(true);var actual:Dictionary=home.duplicate(true);actual["schema_version"]=1;actual.erase("system_binding")
  check(actual==v2,"all non-system home data equals original owner projection")
 var foreign=FLEET.new();foreign.configure(4)
 for ship:Dictionary in ships:foreign.register_craft(String(ship.craft_id))
 runtime.set("_travel",foreign)
 check(not start.call("capture_bound_home_candidate",flow,runtime).get("ok",false),"fleet not bound to simulation is refused")
 runtime.set("_travel",fleet)
 flow.set("_singleplayer_runtime",null)
 check(not start.call("capture_bound_home_candidate",flow,runtime).get("ok",false),"runtime not bound to flow is refused")
 flow.set("_singleplayer_runtime",runtime)
 var prior_supply=sim.get("_singleplayer_supply_owner")
 sim.set("_singleplayer_supply_owner",null)
 check(not start.call("capture_bound_home_candidate",flow,runtime).get("ok",false),"foreign supply owner is refused")
 sim.set("_singleplayer_supply_owner",prior_supply)
 var craft_id:=String(ships[0].craft_id)
 var cmd:Dictionary={"contract_category":"singleplayer_space_travel","operation":"launch_to_orbit","payload":{"craft_id":craft_id},"request_id":"test_v4_away"}
 check(fleet.apply_command(cmd,{"runtime_authorized":true}).get("ok",false),"real V4 craft departs")
 check(not start.call("capture_bound_home_candidate",flow,runtime).get("ok",false),"in-flight V4 fleet is refused")
 var after:Array=[]
 for p in files:after.append(FileAccess.get_sha256(p) if FileAccess.file_exists(p) else "missing")
 check(after==versions,"capture never mutates home, active or loss files")
 flow.queue_free();await process_frame;await process_frame
 print("V4_LIVE_HOME_CAPTURE %d/%d"%[passed,failed]);quit(1 if failed else 0)

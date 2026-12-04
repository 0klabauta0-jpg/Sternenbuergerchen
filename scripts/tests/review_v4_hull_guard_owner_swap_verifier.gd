extends SceneTree
const GUARD=preload("res://scripts/tests/review2_isolated_user_guard.gd")
const START=preload("res://scripts/meta/game_start_contract.gd")
const FLOW=preload("res://scenes/meta/meta_layer_test.tscn")
const FLEET=preload("res://scripts/core/singleplayer_fleet_travel_state.gd")
const BIND=preload("res://scripts/meta/campaign_system_binding.gd")
class ProbeStart extends "res://scripts/meta/campaign_start_configuration.gd":
 var child_code := -1
 var child_output: Array = []
 func capture_bound_home_candidate(flow: Node, runtime: Node) -> Dictionary:
  child_code=OS.execute(OS.get_executable_path(),["--headless","--path",ProjectSettings.globalize_path("res://"),"--script","res://scripts/tests/review_v4_solo_slot_contender.gd"],child_output,true)
  return super.capture_bound_home_candidate(flow,runtime)
class SwapStart extends "res://scripts/meta/campaign_start_configuration.gd":
 var calls:=0
 var replacement:RefCounted
 func get_home_checkpoint_guard(flow:Node,runtime:Node)->Dictionary:
  var result:Dictionary=super.get_home_checkpoint_guard(flow,runtime)
  calls+=1
  if calls==2 and result.get("ok",false):runtime.get("_simulation").set("_space_combat_state",replacement)
  return result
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
  print("V4_HULL_GUARD_OWNER_SWAP %d/%d"%[passed,failed]);flow.queue_free();await process_frame;quit(1);return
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
  var slot_path:="res://scripts/meta/campaign_v4_solo_slot.gd"
  if not ResourceLoader.exists(slot_path):
   check(false,"separate guarded V4 home slot exists")
  else:
   var slot=load(slot_path)
   var fake:=RefCounted.new()
   var store=load("res://scripts/meta/campaign_checkpoint_store.gd")
   check(store._save_solo_v4_prelocked(home,fleet.export_checkpoint_state(),"missing",fake).get("reason")=="checkpoint_lock_scope_invalid","fabricated capability cannot publish a home")
   var probe=ProbeStart.new();probe.entry=start.entry.duplicate(true);probe.campaign_run_id=start.campaign_run_id
   flow.set("_campaign_start",probe)
   var written:Dictionary=slot.save_from_live(flow,runtime,"missing")
   flow.set("_campaign_start",start)
   check(written.get("ok",false),"real bound V4 home saves to separate slot")
   check(probe.child_code==0 and str(probe.child_output).contains("V4_SOLO_CONTENDER checkpoint_write_locked"),"separate process is excluded throughout real capture")
   var loaded:Dictionary=slot.load_candidate()
   check(loaded.get("ok",false) and loaded.get("candidate",{}).get("version")==4,"saved V4 home builds validated grounded V4 fleet")
   var home_hash:=FileAccess.get_sha256(slot.HOME_PATH)
   check(not home_hash.is_empty(),"V4 home exists in separate slot")
   # Controlled owner swap: no actor, position, health or damage is fabricated.
   # It exercises the synchronous callback boundary of the real slot transaction.
   var owner_before=sim.get("_space_combat_state")
   var versions_before:Array=[]
   for path in [slot.HOME_PATH,slot.ACTIVE_PATH,slot.LOSS_PATH]:versions_before.append(FileAccess.get_sha256(path) if FileAccess.file_exists(path) else "missing")
   var swap:=SwapStart.new();swap.entry=start.entry.duplicate(true);swap.campaign_run_id=start.campaign_run_id
   swap.replacement=load("res://scripts/core/space_combat_state.gd").new()
   flow.set("_campaign_start",swap)
   var swapped:Dictionary=slot.save_from_live(flow,runtime,slot.file_version())
   sim.set("_space_combat_state",owner_before);flow.set("_campaign_start",start)
   var versions_after:Array=[]
   for path in [slot.HOME_PATH,slot.ACTIVE_PATH,slot.LOSS_PATH]:versions_after.append(FileAccess.get_sha256(path) if FileAccess.file_exists(path) else "missing")
   check(swap.calls>=2 and not swapped.get("ok",false) and String(swapped.get("reason",""))=="home_ship_systems_unavailable" and versions_before==versions_after,"reentrant real combat-owner replacement refuses publication and preserves Home/Active/Loss")
   sim.set("_space_combat_state",RefCounted.new())
   var fake_owner:Dictionary=start.capture_bound_home_candidate(flow,runtime)
   sim.set("_space_combat_state",owner_before)
   check(not fake_owner.get("ok",false) and String(fake_owner.get("reason",""))=="home_ship_systems_unavailable","foreign initial combat-owner type is refused")
   var expected_file:=FileAccess.open("user://v4_solo_expected.json",FileAccess.WRITE)
   expected_file.store_string(JSON.stringify({"hash":home_hash,"ship":String(ships[0].craft_id),"fingerprint":String(home.system_binding.fingerprint)}));expected_file.close()
   var stale:Dictionary=slot.save_from_live(flow,runtime,"missing")
   check(not stale.get("ok",false) and FileAccess.get_sha256(slot.HOME_PATH)==home_hash,"stale save is rejected without changing V4 home")
   var lock=load("res://scripts/meta/campaign_checkpoint_lock.gd")
   var lease:Dictionary=lock.acquire([slot.HOME_PATH,slot.ACTIVE_PATH,slot.LOSS_PATH])
   var contested:Dictionary=slot.save_from_live(flow,runtime,slot.file_version())
   check(lease.get("ok",false) and contested.get("reason")=="checkpoint_write_locked" and FileAccess.get_sha256(slot.HOME_PATH)==home_hash,"competing campaign lease blocks capture and preserves V4 home")
   if lease.get("ok",false):check(lock.release(lease),"competing lease releases")
   var sentinel:=FileAccess.open(slot.ACTIVE_PATH,FileAccess.WRITE)
   sentinel.store_string("active-fixture");sentinel.close()
   var active:Dictionary=slot.save_from_live(flow,runtime,slot.file_version())
   check(not active.get("ok",false) and FileAccess.get_sha256(slot.HOME_PATH)==home_hash,"unowned active state blocks home save")
   check(not slot.load_candidate().get("ok",false),"invalid active state also blocks home load")
   DirAccess.remove_absolute(ProjectSettings.globalize_path(slot.ACTIVE_PATH))
   sentinel=FileAccess.open(slot.LOSS_PATH,FileAccess.WRITE)
   sentinel.store_string("loss-fixture");sentinel.close()
   var loss:Dictionary=slot.save_from_live(flow,runtime,slot.file_version())
   check(not loss.get("ok",false) and FileAccess.get_sha256(slot.HOME_PATH)==home_hash,"invalid loss state blocks home save")
   check(not slot.load_candidate().get("ok",false),"invalid loss state also blocks home load")
   DirAccess.remove_absolute(ProjectSettings.globalize_path(slot.LOSS_PATH))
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
 print("V4_HULL_GUARD_OWNER_SWAP %d/%d"%[passed,failed]);quit(1 if failed else 0)

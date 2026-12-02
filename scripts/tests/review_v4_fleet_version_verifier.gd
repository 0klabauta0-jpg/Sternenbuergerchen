extends SceneTree
const FLEET=preload("res://scripts/core/singleplayer_fleet_travel_state.gd")
var passed:=0
var failed:=0
func check(ok:bool,label:String)->void:
 if ok:passed+=1
 else:failed+=1
 print("PASS " if ok else "FAIL ",label)
func command(owner,operation:String,payload:Dictionary,id:String,trusted:bool=false)->Dictionary:
 return owner.apply_command({"contract_category":"singleplayer_space_travel","operation":operation,"payload":payload,"request_id":id},{"runtime_authorized":trusted})
func _init()->void:call_deferred("run")
func run()->void:
 var fleet=FLEET.new()
 if fleet.get_method_list().filter(func(x):return x.name=="configure")[0].args.is_empty():check(false,"explicit fleet version exists");print("V4_FLEET %d/%d"%[passed,failed]);quit(1);return
 check(fleet.call("configure",4).get("ok",false),"V4 fleet configures")
 fleet.register_craft("a");fleet.register_craft("b")
 check(fleet.get_craft_snapshot("a").system_version==4 and fleet.get_craft_snapshot("b").system_version==4,"all owners use V4")
 check(command(fleet,"launch_to_orbit",{"craft_id":"a"},"launch",true).get("ok",false),"ship launches")
 check(command(fleet,"start_quantum",{"craft_id":"a","target_orbit_id":"dyros_orbit"},"jump").get("ok",false),"ship starts quantum")
 check(command(fleet,"advance",{"delta_seconds":1.0},"advance",true).get("ok",false),"flight advances")
 var saved:Dictionary=JSON.parse_string(JSON.stringify(fleet.export_checkpoint_state()))
 check(saved.get("schema")=="space_fleet_checkpoint.v2" and saved.get("system_version")==4 and saved.get("system_fingerprint","")==saved.crafts.a.system_fingerprint,"V4 fleet checkpoint binds version and fingerprint")
 var target=FLEET.new();target.call("configure",4)
 var restored:Dictionary=target.prepare_checkpoint_restore(saved,["a","b"])
 check(restored.get("ok",false) and restored.candidate.get_craft_snapshot("a").phase=="quantum" and restored.candidate.get_craft_snapshot("b").system_version==4,"whole fleet including inflight ship restores")
 var legacy=FLEET.new();check(legacy.configure().get("ok",false),"default fleet is V2");legacy.register_craft("a");legacy.register_craft("b")
 var old:Dictionary=legacy.export_checkpoint_state()
 check(old.schema=="space_fleet_checkpoint.v1" and target.prepare_checkpoint_restore(old,["a","b"]).get("ok",false)==false,"V4 fleet rejects legacy checkpoint")
 check(not legacy.prepare_checkpoint_restore(saved,["a","b"]).get("ok",false),"V2 fleet rejects V4")
 check(legacy.prepare_checkpoint_restore(old,["a","b"]).get("ok",false),"legacy fleet still restores")
 var bad:=saved.duplicate(true);bad["crafts"]["a"]["system_fingerprint"]="foreign"
 check(not target.prepare_checkpoint_restore(bad,["a","b"]).get("ok",false),"foreign craft fingerprint rejects whole fleet")
 bad=saved.duplicate(true);bad["crafts"]["a"]=old.crafts.a
 check(not target.prepare_checkpoint_restore(bad,["a","b"]).get("ok",false),"mixed catalog fleet rejects")
 bad=saved.duplicate(true);bad["system_fingerprint"]="foreign"
 check(not target.prepare_checkpoint_restore(bad,["a","b"]).get("ok",false),"foreign fleet fingerprint rejects")
 bad=saved.duplicate(true);bad.erase("system_version")
 check(not target.prepare_checkpoint_restore(bad,["a","b"]).get("ok",false),"missing fleet version rejects")
 bad=saved.duplicate(true);bad["system_version"]=99
 check(not target.prepare_checkpoint_restore(bad,["a","b"]).get("ok",false),"unknown fleet version rejects")
 var altered=FLEET.new();altered.call("configure",4);altered.register_craft("a");altered.register_craft("b")
 altered.get("_owners")["b"].configure("b",2)
 check(not altered.export_checkpoint_state().get("schema", "").begins_with("space_fleet_checkpoint."),"mixed live owners cannot be exported")
 var surface=FLEET.new();surface.call("configure",4)
 var registration:Dictionary=surface.prepare_surface_registration("c","polisa","register")
 check(registration.get("ok",false) and registration.candidate.get_snapshot().system_version==4,"new surface craft inherits fleet version")
 var runtime=load("res://scripts/meta/singleplayer_runtime_adapter.gd").new()
 runtime.set("_campaign_mode",true);runtime.set("_travel",surface)
 check(runtime.export_campaign_checkpoint().is_empty(),"legacy home schema refuses V4 fleet")
 runtime.free()
 print("V4_FLEET %d/%d"%[passed,failed]);quit(1 if failed else 0)

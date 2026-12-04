extends RefCounted
## Read-only fixed home-scope selection. A selection does not authorize writes.
## The V4 runtime must be the same real solo owner used by the home transaction.
const HOME=preload("res://scripts/meta/campaign_checkpoint_store.gd")
const SLOT=preload("res://scripts/meta/campaign_v4_solo_slot.gd")
const START_SCRIPT="res://scripts/meta/campaign_start_configuration.gd"

static func for_runtime(flow:Node,runtime:Node)->Dictionary:
 if not is_instance_valid(flow) or not is_instance_valid(runtime) or flow.get("_singleplayer_runtime")!=runtime or runtime.get("_flow")!=flow:return {"ok":false,"reason":"home_owner_mismatch"}
 var start:Variant=flow.get("_campaign_start")
 if not is_instance_valid(start) or start.get_script()==null or start.get_script().resource_path!=START_SCRIPT:return {"ok":false,"reason":"home_owner_mismatch"}
 if not start.get("entry") is Dictionary or start.entry.get("mode")!="campaign":return {"ok":false,"reason":"home_owner_mismatch"}
 if start.is_experimental_v4_solo():
  var valid:Dictionary=SLOT.validate_loss_owner(flow,runtime)
  if not valid.get("ok",false):return valid
  return {"ok":true,"version":4,"home_path":SLOT.HOME_PATH}
 return {"ok":true,"version":2,"home_path":HOME.DEFAULT_PATH}

static func load_home(scope:Dictionary)->Dictionary:
 if not scope.get("ok",false):return {"ok":false,"reason":"home_owner_mismatch"}
 if scope.get("version")==4 and scope.get("home_path")==SLOT.HOME_PATH:return HOME.load_checkpoint_bound(SLOT.HOME_PATH)
 if scope.get("version")==2 and scope.get("home_path")==HOME.DEFAULT_PATH:return HOME.load_checkpoint()
 return {"ok":false,"reason":"home_scope_invalid"}

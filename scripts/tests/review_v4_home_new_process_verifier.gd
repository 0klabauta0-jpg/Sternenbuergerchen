extends SceneTree
const STORE=preload("res://scripts/meta/campaign_checkpoint_store.gd")
const PATH="user://campaigns/review_bound_home.json"
func _init()->void:call_deferred("run")
func run()->void:
 var result:Dictionary=STORE.load_checkpoint_bound(PATH)
 var ok:bool=result.get("ok",false) and result.candidate.get("version")==4 and result.candidate.fleet.get_craft_snapshot("dropship_1").get("system_version")==4 and result.candidate.fleet.get_craft_snapshot("dropship_1").get("phase")=="grounded" and not STORE.load_checkpoint(PATH).get("ok",false)
 print("V4_HOME_NEW_PROCESS ","PASS" if ok else "FAIL")
 quit(0 if ok else 1)

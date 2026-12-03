extends "res://scripts/tests/review_v4_buccaneer_home_continue_probe.gd"
## Fresh process Continue from the actually saved natural rescue profile.
func check(ok:bool,label:String)->void:
 super.check(ok,label)
 if label!="fresh runtime restores both actual spacecraft":return
 var flow:Node=current_scene
 var runtime:Node=flow.get("_singleplayer_runtime")
 var simulation:Node=runtime.get("_simulation")
 var combat:RefCounted=simulation.get("_space_combat_state")
 var actual:Dictionary=combat.get_ground_ship_systems("dropship_1")
 super.check(actual.get("state",{}).get("hull")==1.0,"fresh runtime retains actual 1/100 hull")
 super.check(actual.get("state",{}).get("shield")==0.0 and actual.get("cooldowns",{}).has("weapon_1"),"fresh runtime retains shield and weapon cooldowns")
 super.check(combat.get_ship_systems("dropship_1").is_empty(),"grounded systems do not fabricate a space actor")
 var fleet:RefCounted=runtime.get("_travel")
 var block:Dictionary=combat.export_systems_for_candidate(fleet.export_checkpoint_state().crafts.keys())
 super.check(block.get("ok",false) and block.block.unknown_craft_ids==["campaign_buccaneer_01"],"fresh runtime keeps rescued ship explicitly unknown")
 var start:RefCounted=flow.get("_campaign_start")
 var projection:Dictionary=start.get_save_projection(flow,runtime)
 super.check(projection.get("can_save",false),"home exit projection allows a genuinely saveable damaged ship")

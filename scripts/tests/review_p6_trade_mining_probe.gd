extends "res://scripts/tests/campaign_intro_loop_smoke.gd"
## Continue the naturally purchased backpack checkpoint and buy mining equipment at the real post.
const ISOLATION = preload("res://scripts/tests/review2_isolated_user_guard.gd")
func _run() -> void:
 if not ISOLATION.require_isolated_user_data(): return
 if not _check(STORE.load_checkpoint().get("ok",false),"actual purchased backpack checkpoint available"): await _finish(); return
 START.request_start(self,"campaign","continue")
 _flow=FLOW.instantiate(); root.add_child(_flow); await process_frame
 _screen=_flow.get_node_or_null("HomebaseScreen"); _runtime=_flow.get("_singleplayer_runtime")
 if not _check(is_instance_valid(_screen) and is_instance_valid(_runtime),"real home continued"): await _finish(); return
 var ops: Dictionary=_screen.call("get_operations_snapshot"); var craft: Dictionary=ops.selected_craft
 _craft_id=String(craft.id); _pilot_id=String(craft.pilot_id)
 for team: Dictionary in ops.fireteams:
  if not Array(team.get("members",[])).is_empty():
   _team_id=String(team.id)
   for person: Dictionary in team.members: _crew_ids.append(String(person.id))
   break
 if not _check(int(Dictionary(_supply().inventory.get("unit:campaign_leader:backpack",{})).get("capacity",0))>0,"actual previously purchased backpack still worn"): await _finish(); return
 var selected: Dictionary=_screen.call("request_operation","select_destination",{"location_id":"trade_outpost","job_id":""})
 if not _check(selected.get("ok",false),"free visit to actual trade outpost selected"): print("P6_TRADE_SELECT ",selected); await _finish(); return
 if not await _launch_and_land("trade_outpost_open_visit","res://maps/trade_outpost.json"): await _finish(); return
 var mission: Node=_flow.get("_active_mission"); var controller: Node=mission.get_node("TacticalController")
 controller.call("_set_selected_fireteams",PackedStringArray([_team_id]),false)
 if not await _move_and_use(mission,"trade_service","service_visit","res://maps/trade_outpost.json"): await _finish(); return
 var before: Dictionary=_supply()
 var bought: Dictionary=_runtime.call("request_operation","buy",{"craft_id":_craft_id,"service_location_id":"trade_outpost","offer_id":"mining_tool_supply","quantity":1})
 print("P6_TRADE_BUY ",bought)
 var after: Dictionary=_supply();var lift: Dictionary=Dictionary(after.inventory.get("station:trade_outpost:lift",{})).get("items",{})
 _check(not bought.get("ok",true) and bought.get("reason","")=="blueprint_locked" and int(after.credits)==int(before.credits) and int(lift.get("mining_tool",0))==0,"real trader rejects locked mining tool without charging")
 print("P6_TRADE inventory=",lift," credits_before=",before.credits," credits_after=",after.credits)
 await _finish()
func _finish() -> void:
 print("P6_TRADE passed=",_passed," failed=",_failed)
 if is_instance_valid(_flow): _flow.queue_free()
 await process_frame
 quit(1 if _failed else 0)

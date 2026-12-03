extends "res://scripts/tests/campaign_intro_loop_smoke.gd"
## Real boarding, travel, landing and purchase; no teleports or injected equipment.
const ISOLATION = preload("res://scripts/tests/review2_isolated_user_guard.gd")
func _run() -> void:
 if not ISOLATION.require_isolated_user_data(): return
 _configure_entry(); START.request_start(self,"campaign","new")
 _flow=FLOW.instantiate(); root.add_child(_flow); await process_frame
 _screen=_flow.get_node_or_null("HomebaseScreen"); _runtime=_flow.get("_singleplayer_runtime")
 if not _check(is_instance_valid(_screen) and is_instance_valid(_runtime),"new actual home available"): await _finish(); return
 var ops: Dictionary=_screen.call("get_operations_snapshot")
 _craft_id=String(ops.selected_craft.id)
 for team: Dictionary in ops.fireteams:
  if not Array(team.get("members",[])).is_empty(): _team_id=String(team.id); break
 if not await _board_actual_base_crew(): await _finish(); return
 if not _check(_screen.call("request_operation","select_destination",{"location_id":"polisa","job_id":""}).get("ok",false),"choose real Polisa visit"): await _finish(); return
 if not _check(_screen.call("request_operation","start",{"craft_id":_craft_id}).get("ok",false),"depart actual home"): await _finish(); return
 if not _check(_screen.call("request_operation","space_start_quantum",{"craft_id":_craft_id,"target_orbit_id":"polisa_orbit"}).get("ok",false),"depart for Polisa orbit"): await _finish(); return
 if not await _wait(func():return _space().get("orbit_id","")=="polisa_orbit",30000,"reach actual Polisa orbit"): await _finish(); return
 if not _check(_screen.call("request_operation","space_begin_approach",{"craft_id":_craft_id,"location_id":"polisa"}).get("ok",false),"approach Polisa"): await _finish(); return
 if not await _wait(func():return is_instance_valid(_flow.get("_active_mission")),90000,"load actual Polisa scene"): await _finish(); return
 _flow.call("_show_mission")
 var mission: Node=_flow.get("_active_mission"); var controller: Node=mission.get_node("TacticalController")
 if not await _wait(func():return controller.call("_find_mission_dropship_card_entry",_craft_id).get("state","")=="waiting",90000,"actual approach reaches pad selection"): await _finish(); return
 var map=MAP.load_from_file("res://maps/polisa_station.json"); var view: Node=mission.get_node("Primary3DView"); var pad: Vector2=map.get_marker_position("polisa_pad_01")
 view.call("focus_world_position",pad); controller.call("_on_mission_dropship_card_set_lz_pressed",_craft_id)
 if not _check(controller.call("_place_lz_from_screen_position",view.call("world_to_screen_position",pad)),"choose real station pad"): await _finish(); return
 controller.call("_on_mission_dropship_card_drop_pressed",_craft_id)
 if not await _wait(func():return controller.call("_is_parked_campaign_dropship",_craft_id),90000,"ship physically lands at Polisa"): await _finish(); return
 _flow.call("select_location_view_craft","polisa",_craft_id); _flow.call("_refresh_singleplayer_services")
 var station: Node=_flow.get("_polisa_station_screen")
 if not _check(is_instance_valid(station),"actual station screen available"): await _finish(); return
 var before: Dictionary=_supply(); station.call("_request","buy",{"offer_id":"polisa_backpack","quantity":1})
 var after: Dictionary=_supply(); var lift: Dictionary=Dictionary(after.inventory.get("station:polisa:lift",{})).get("items",{})
 var prior: Dictionary=Dictionary(before.inventory.get("station:polisa:lift",{})).get("items",{})
 _check(int(lift.get("backpack",0))==int(prior.get("backpack",0))+1 and int(after.credits)==int(before.credits)-40,"buy actual backpack at station lift")
 print("P6_POLISA result_lift=",lift," credits_before=",before.credits," credits_after=",after.credits)
 var transfer: Dictionary=_runtime.call("request_operation","cargo_transfer_all",{"source_container_id":"station:polisa:lift","destination_container_id":"craft:"+_craft_id,"request_id":"p6-backpack-cargo"})
 if not _check(transfer.get("ok",false),"start real lift to ship transfer"): print("P6_TRANSFER ",transfer); await _finish(); return
 if not await _wait(func():return String(_runtime.get("_cargo_transfer").get_snapshot().get("phase",""))=="complete",60000,"actual cargo transfer completes"): await _finish(); return
 var ship_items: Dictionary=Dictionary(_supply().inventory.get("craft:"+_craft_id,{})).get("items",{})
 if not _check(int(ship_items.get("backpack",0))==1,"purchased backpack reaches ship"): await _finish(); return
 var board: Dictionary=_runtime.call("request_operation","station_board_crew",{"craft_id":_craft_id,"service_location_id":"polisa"})
 print("P6_BOARD ",board)
 if not await _wait(func():return bool(controller.call("get_campaign_pilot_flight_guard",_craft_id).get("ok",false)),90000,"actual pilot boards station ship"): await _finish(); return
 var home: Dictionary=_runtime.call("request_operation","return_homebase",{"craft_id":_craft_id,"service_location_id":"polisa"})
 if not _check(home.get("ok",false),"depart Polisa for home"): print("P6_RETURN ",home); await _finish(); return
 if not await _wait(func():return _space().get("phase","")=="orbit" and _space().get("orbit_id","")=="polisa_orbit",90000,"ship exits to station orbit"): await _finish(); return
 if not _check(_screen.call("request_operation","space_start_quantum",{"craft_id":_craft_id,"target_orbit_id":"moon_orbit"}).get("ok",false),"start actual homeward quantum"): await _finish(); return
 if not await _wait(func():return _space().get("orbit_id","")=="moon_orbit",30000,"reach home orbit"): await _finish(); return
 if not _check(_screen.call("request_operation","space_land_homebase",{"craft_id":_craft_id}).get("ok",false),"request home landing"): await _finish(); return
 if not await _wait(func():
  for craft: Dictionary in _runtime.call("get_snapshot").crafts:
   if craft.get("craft_id","")==_craft_id:return craft.get("location_id","")=="homebase" and not craft.get("busy",true)
  return false,90000,"actual ship returns to base"): await _finish(); return
 _check(int(Dictionary(Dictionary(_supply().inventory.get("craft:"+_craft_id,{})).get("items",{})).get("backpack",0))==1,"purchased backpack arrives at home")
 var equip: Dictionary=_screen.call("request_operation","inventory_equip",{"unit_id":"campaign_leader","craft_id":_craft_id,"source_container_id":"craft:"+_craft_id,"slot":"backpack","item_id":"backpack"})
 print("P6_EQUIP ",equip)
 _check(equip.get("ok",false) and int(Dictionary(_supply().inventory.get("unit:campaign_leader:backpack",{})).get("capacity",0))>0,"purchased backpack equips on actual person")
 var saved: Dictionary=_flow.get("_campaign_start").call("save_home_checkpoint",_flow,_runtime,true)
 print("P6_SAVE ok=",saved.get("ok",false)," reason=",saved.get("reason",""))
 _check(saved.get("ok",false),"actual home checkpoint saves purchased equipment")
 await _finish()
func _finish() -> void:
 print("P6_POLISA passed=",_passed," failed=",_failed)
 if is_instance_valid(_flow): _flow.queue_free()
 await process_frame
 quit(1 if _failed else 0)

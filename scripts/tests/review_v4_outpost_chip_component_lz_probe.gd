extends "res://scripts/tests/review_v4_outpost_chip_natural_probe.gd"
## Inspect actual terrain and ship-owner landing guards, then do one normal click.
const COMPONENT = preload("res://scripts/terrain/terrain_connectivity.gd")
const FIELD = preload("res://scripts/mission/field_landing_contract.gd")
const AIR = preload("res://scripts/mission/air_defense_approach_plan.gd")
func _probe_component_lz(controller:Node, mission:Node)->Dictionary:
 var sim:Node=mission.get_node("SimulationRoot")
 var terrain:Node=sim.call("get_hex_ground_terrain_registry")
 if not is_instance_valid(terrain):return {"ok":false,"reason":"terrain_unavailable"}
 var table=COMPONENT.for_registry(terrain)
 if table==null or not table.supported:return {"ok":false,"reason":"connectivity_unavailable"}
 var enemy_grid:=Vector2i(33,33)
 var enemy_position:Vector2=terrain.call("grid_to_world",enemy_grid)
 var candidates:Array=[]
 for x in range(31,76):
  for y in range(4,38):
   var cell:=Vector2i(x,y)
   if table.connected(cell,enemy_grid)==1:
    var pos:Vector2=terrain.call("grid_to_world",cell)
    candidates.append({"cell":cell,"position":pos,"distance":pos.distance_to(enemy_position)})
 candidates.sort_custom(func(a,b):
  if not is_equal_approx(a.distance,b.distance):return a.distance>b.distance
  if a.cell.x!=b.cell.x:return a.cell.x<b.cell.x
  return a.cell.y<b.cell.y)
 var counts:Dictionary={}
 var tested:=0
 var cards=controller.get("_cards")
 var occupied:Array=controller.call("_campaign_occupied_landing_positions")
 for item:Dictionary in candidates:
  tested+=1
  var pos:Vector2=item.position
  var center:Dictionary=controller.call("_validate_campaign_field_lz",pos)
  if not center.get("ok",false):
   var reason:=String(center.get("reason","unknown"));counts[reason]=int(counts.get(reason,0))+1;continue
  var resolved:Dictionary=FIELD.resolve(terrain,pos,_craft_id+str(pos),controller.call("_mission_drop_pilot_skill"),0.5,occupied,AIR.lz_radius_factor_for_style(cards.approach_style))
  if not resolved.get("ok",false):
   var reason:=String(resolved.get("reason","resolve"));counts[reason]=int(counts.get(reason,0))+1;continue
  var actual:Vector2=resolved.resolved_lz_position
  if table.connected(terrain.call("world_to_grid",actual),enemy_grid)!=1:
   counts["resolved_other_component"]=int(counts.get("resolved_other_component",0))+1;continue
  var hull:Dictionary=controller.call("_prepare_ground_ship_landing",_craft_id,resolved)
  if not hull.get("ok",false):
   var reason:=String(hull.get("reason","hull"));counts[reason]=int(counts.get(reason,0))+1;continue
  return {"ok":true,"position":pos,"cell":item.cell,"actual":actual,"distance_to_enemy":item.distance,"component_candidates":candidates.size(),"tested":tested,"refusals":counts}
 return {"ok":false,"reason":"no_accepted_candidate","component_candidates":candidates.size(),"tested":tested,"refusals":counts}

func _launch_and_land(scenario_id: String, map_path: String) -> bool:
    _screen.call("request_operation", "craft", {"craft_id": _craft_id})
    _screen.call("request_operation", "focus_fireteam", {"fireteam_id": _team_id})
    var craft: Dictionary = Dictionary(_screen.call("get_operations_snapshot").get("selected_craft", {}))
    if String(craft.get("pilot_id", "")).is_empty():
        _screen.call("request_operation", "pilot", {"craft_id": _craft_id, "unit_id": _pilot_id})
    if not Array(craft.get("payload_fireteam_ids", [])).has(_team_id):
        var board: Dictionary = _screen.call("request_operation", "board", {"craft_id": _craft_id, "fireteam_id": _team_id})
        if not _check(bool(board.get("ok", false)), scenario_id + " real boarding accepts"):
            print("BOARD_RESULT:", board)
            _dump("boarding")
            return false
    if _screen.call("get_base_personnel_runtime") != null:
        if not await _prepare_sortie_base():
            return false
    else:
        _screen.call("_debug_advance_homebase_direct_boarding", 30.0)
    var before_launch_job_status: String = String(Dictionary(_campaign().get("jobs", {})).get("satellite_recovery", {}).get("status", ""))
    var before_launch_fuel: Dictionary = Dictionary(_supply().get("fuel_by_craft_id", {})).duplicate(true)
    var launch: Dictionary = _screen.call("request_operation", "start", {"craft_id": _craft_id})
    if not _check(bool(launch.get("ok", false)), scenario_id + " launches actual boarded craft"):
        print("LAUNCH_RESULT:", launch)
        _dump("launch")
        return false
    if not _check(_flow.get("_active_mission") == null and int(_flow.get("_active_mission_started_at_msec")) == 0, scenario_id + " takeoff loads no mission and starts no mission timer"):
        return false
    _check(String(Dictionary(_campaign().get("jobs", {})).get("satellite_recovery", {}).get("status", "")) == before_launch_job_status, "Takeoff alone activates no campaign job")
    # Regel 8 / Auftrag 21.11.: das Abheben bucht seinen eigenen Etappenanteil (aus den Versorgungsdaten), aber keinen Zielanteil.
    _check(is_equal_approx(float(Dictionary(_supply().get("fuel_by_craft_id", {})).get(_craft_id, -1.0)), float(before_launch_fuel.get(_craft_id, 0.0)) - float(_runtime.get("_supply").call("get_leg_fuel_cost", "homebase", "", "launch"))), "Takeoff alone debits only its own leg share, no destination fuel")
    if not _check(String(_space().get("phase", "")) == "orbit" and String(_space().get("orbit_id", "")) == "moon_orbit", scenario_id + " actual takeoff reaches moon orbit"):
        _dump("moon_orbit")
        return false
    if String(_runtime.call("get_snapshot").get("mode", "")) == "campaign":
        var away_save: Dictionary = _flow.get("_campaign_start").call("save_home_checkpoint", _flow, _runtime)
        _check(not bool(away_save.get("ok", false)), "Moon orbit cannot be saved as a home checkpoint")
    var destination := String(_campaign().get("selected_location_id", ""))
    var destination_orbit := String(Dictionary(_space().get("location_orbits", {})).get(destination, ""))
    if not _check(not destination_orbit.is_empty(), "Selected destination has an orbit"): return false
    var premature: Dictionary = _screen.call("request_operation", "space_begin_approach", {"craft_id": _craft_id, "location_id": destination})
    _check(not bool(premature.get("ok", false)) and _flow.get("_active_mission") == null, "Planet map approach is blocked from moon orbit")
    var jump: Dictionary = _screen.call("request_operation", "space_start_quantum", {"craft_id": _craft_id, "target_orbit_id": destination_orbit, "request_id": "loop:jump:" + scenario_id + _launch_tag})
    if not _check(bool(jump.get("ok", false)), scenario_id + " actual target click begins quantum"):
        print("JUMP_RESULT:", jump)
        _dump("quantum_start")
        return false
    if not await _wait(func(): return float(_space().get("progress", 0.0)) > 0.05, 1500, "Quantum visibly progresses through normal runtime ticks"):
        return false
    var moving_position: Array = Array(_space().get("position", [])).duplicate()
    var abort: Dictionary = _screen.call("request_operation", "space_abort_quantum", {"craft_id": _craft_id, "request_id": "loop:abort:" + scenario_id + _launch_tag})
    _check(bool(abort.get("ok", false)) and String(_space().get("phase", "")) == "stopped" and Array(_space().get("position", [])) == moving_position, "Actual abort holds the reached midpoint without teleport")
    var stopped_position: Array = Array(_space().get("position", [])).duplicate()
    await physics_frame
    _check(Array(_space().get("position", [])) == stopped_position, "Aborted runtime trip remains still on subsequent tick")
    var restart: Dictionary = _screen.call("request_operation", "space_start_quantum", {"craft_id": _craft_id, "target_orbit_id": destination_orbit, "request_id": "loop:restart:" + scenario_id + _launch_tag})
    if not _check(bool(restart.get("ok", false)) and Array(_space().get("origin_position", [])) == stopped_position, "Restart begins at the actual stopped position"):
        return false
    if not await _wait(func(): return String(_space().get("phase", "")) == "orbit" and String(_space().get("orbit_id", "")) == destination_orbit, 5000, scenario_id + " short real quantum reaches destination orbit"):
        _dump("planet_orbit")
        return false
    _check(_flow.get("_active_mission") == null and int(_flow.get("_active_mission_started_at_msec")) == 0, "Quantum arrival still loads no mission and starts no timer")
    _check(String(Dictionary(_campaign().get("jobs", {})).get("satellite_recovery", {}).get("status", "")) == before_launch_job_status, "Quantum, abort and restart activate no job")
    # Regel 8 / Auftrag 21.11.: Abheben und der eine Sprung dieser Strecke sind bezahlt; Abbruch und Neustart aus "stopped" kosten nichts dazu.
    var paid_so_far: float = float(_runtime.get("_supply").call("get_leg_fuel_cost", "homebase", "", "launch")) + float(_runtime.get("_supply").call("get_leg_fuel_cost", "homebase", destination, "jump"))
    _check(is_equal_approx(float(Dictionary(_supply().get("fuel_by_craft_id", {})).get(_craft_id, -1.0)), float(before_launch_fuel.get(_craft_id, 0.0)) - paid_so_far), "Quantum, abort and restart debit exactly the takeoff and one jump leg (%s), no approach fuel" % str(paid_so_far))
    var approach: Dictionary = await _begin_orbit_approach(scenario_id, destination)
    if not _check(bool(approach.get("ok", false)), scenario_id + " explicit approach accepts from planet orbit"):
        print("APPROACH_RESULT:", approach)
        _dump("approach")
        return false
    var approach_phase := String(_space().get("phase", ""))
    var transit: Dictionary = Dictionary(_space().get("orbit_transit", {}))
    _check(_flow.get("_active_mission") == null and (approach_phase == "approach" or (approach.get("pending", false) and approach_phase == "orbit" and transit.get("status") == "flying")), "Explicit approach waits for orbit transit or begins before map instantiation")
    # 180 s: the newly built crash site needs terrain preparation; measured 16-20 s headless (below normal priority, other Godot runs in parallel), the old 12 s was too tight.
    if not await _wait(func(): return _flow.get("_active_mission") != null, 180000, scenario_id + " actual mission instance exists"):
        _dump("mission_creation")
        return false
    _flow.call("_show_mission")
    var mission: Node = _flow.get("_active_mission")
    var controller: Node = mission.get_node("TacticalController")
    if not await _wait(func(): return String(Dictionary(controller.call("_find_mission_dropship_card_entry", _craft_id)).get("state", "")) == "waiting", 30000, scenario_id + " actual outbound transit reaches waiting craft"):
        _dump("outbound_transit")
        return false
    # Seit 28.11. (Paket I) ist die Vorgabe "Pilot bleibt an Bord". Diese Ablaeufe pruefen den Weg "Pilot steigt mit dem Trupp aus" und stellen ihn wie der Spieler ueber den Schalter ein.
    if _pilot_disembarks_in_fixture() and not bool(controller.call("_is_pilot_disembark_selected", _craft_id)):
        controller.call("request_campaign_pilot_disembark_toggle", _craft_id)
    var map = MAP.load_from_file(map_path)
    var view: Node = mission.get_node("Primary3DView")
    var probe:Dictionary = _probe_component_lz(controller, mission)
    if not probe.get("ok",false):
     print("CHIP_LZ_NO_CANDIDATE ",probe)
     return false
    var lz: Vector2 = probe.position
    print("CHIP_LZ_SELECTED ",probe)
    view.call("focus_world_position", lz)
    await process_frame
    await process_frame
    controller.call("_on_mission_dropship_card_set_lz_pressed", _craft_id)
    var screen:Vector2=view.call("world_to_screen_position",lz)
    var container:Control=view.get("_viewport_container")
    var sub:SubViewport=view.get("_subviewport")
    var global_screen:Vector2=screen
    if is_instance_valid(container) and is_instance_valid(sub):
        global_screen=container.get_global_transform_with_canvas()*(screen*container.size/Vector2(sub.size))
    var deadline:=Time.get_ticks_msec()+20000
    while Time.get_ticks_msec()<deadline:
        if view.call("screen_to_grid_position",global_screen)==probe.cell:break
        await process_frame
    print("CHIP_LZ_SCREEN_BEFORE ",{"world":lz,"raw_projection":screen,"global_screen":global_screen,"viewport_size":sub.size if is_instance_valid(sub) else Vector2i.ZERO,"container_size":container.size if is_instance_valid(container) else Vector2.ZERO,"focus":view.call("get_camera_focus_grid_position"),"raw_grid":view.call("screen_to_grid_position",screen),"picked_grid":view.call("screen_to_grid_position",global_screen),"roundtrip":view.call("screen_to_world_position",global_screen),"tile_context":controller.call("_build_tile_context_from_screen_position",global_screen),"pending_chunks":Array(view.get("_regional_pending_chunks")).size(),"active_chunks":Dictionary(view.get("_visual_streaming_active_chunks")).size()})
    screen=global_screen
    var placed: bool = bool(controller.call("_place_lz_from_screen_position", screen))
    print("CHIP_LZ_SCREEN_AFTER ",{"accepted":placed,"last_command":controller.get("_last_command_text"),"card":controller.call("_find_mission_dropship_card_entry",_craft_id)})
    if not _check(placed, scenario_id + " actual map click places selected safe LZ"):
        _dump("lz_pick")
        return false
    controller.call("_on_mission_dropship_card_drop_pressed", _craft_id)
    if not await _wait(func(): return _all_crew_deployed(controller) and int(mission.get_node("SimulationRoot").call("get_tick")) > 0, 30000, scenario_id + " real landing unloads all original crew into authoritative simulation"):
        _dump("actual_landing")
        return false
    _on_actual_landed(controller)
    _check(String(mission.get_node("MissionSetup").get("scenario_file_path")).get_file().get_basename() == scenario_id, "Selected location loads exact intended scenario " + scenario_id)
    return true

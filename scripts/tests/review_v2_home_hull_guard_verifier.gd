extends SceneTree
## Focused guard fixture: direct owner-state setup is not a playthrough.
const ISOLATION = preload("res://scripts/tests/review2_isolated_user_guard.gd")
const START = preload("res://scripts/meta/game_start_contract.gd")
const FLOW = preload("res://scenes/meta/meta_layer_test.tscn")
const HOME = "user://campaigns/introduction/checkpoint_v1.json"
const ACTIVE = "user://campaigns/introduction/active_checkpoint_v1.json"
const LOSS = "user://campaigns/introduction/pending_total_loss_v1.json"
var passed := 0
var failed := 0

func check(condition: bool, label: String) -> void:
 if condition: passed += 1
 else: failed += 1
 print("PASS " if condition else "FAIL ", label)

func versions() -> Array:
 var result := []
 for path in [HOME, ACTIVE, LOSS]:
  result.append(FileAccess.get_sha256(path) if FileAccess.file_exists(path) else "missing")
 return result

func _init() -> void: call_deferred("run")
func run() -> void:
 if not ISOLATION.verdict_from_environment().get("ok", false): quit(2); return
 check(START.request_start(self,"campaign","new").get("ok",false),"new introduction request")
 var flow: Node = FLOW.instantiate()
 root.add_child(flow)
 await process_frame
 var runtime: Node = flow.get("_singleplayer_runtime")
 var start: Variant = flow.get("_campaign_start")
 if not is_instance_valid(runtime) or not is_instance_valid(start):
  check(false,"real flow/runtime/start exist"); quit(1); return
 var sim: Node = runtime.get("_simulation")
 var combat: Variant = sim.get("_space_combat_state")
 var crafts: Array = flow.get("_homebase_aircraft_definitions")
 if crafts.is_empty(): check(false,"real fleet exists"); quit(1); return
 var id := String(crafts[0].craft_id)
 var initial: Dictionary = start.save_home_checkpoint(flow,runtime,true)
 check(initial.get("ok",false),"healthy/uninitialized home saves")
 var scope := "%s:%s:%s" % [runtime.get_instance_id(),sim.get_instance_id(),sim.get_hex_ground_context_revision()]
 check(sim.is_hex_ground_runtime_required() and start._hex_save_throttled(scope,Time.get_ticks_msec(),false),"successful real home save opens autosave throttle")
 # Opaque bytes represent companion artifacts only in this throwaway profile.
 for path in [ACTIVE, LOSS]:
  var file := FileAccess.open(path,FileAccess.WRITE)
  file.store_string("isolated-preservation-sentinel")
  file.close()
 var before := versions()
 # Synthetic owner state exercises the guard only; no natural combat is claimed.
 var old: Dictionary = combat.get("_ship_systems").duplicate(true)
 var states := old.duplicate(true)
 states[id] = {"state":{"hull":1.0,"hull_capacity":100.0}}
 combat.set("_ship_systems",states)
 var manual: Dictionary = start.save_home_checkpoint(flow,runtime,true)
 check(manual.get("reason")=="home_ship_damage_unpersisted","manual save rejects known damage")
 check(versions()==before,"manual rejection preserves all files")
 var automatic: Dictionary = start.save_home_checkpoint(flow,runtime,false)
 check(automatic.get("reason")=="home_ship_damage_unpersisted","automatic save rejects known damage")
 check(versions()==before,"automatic rejection preserves all files")
 states[id].state.hull = 0.0
 combat.set("_ship_systems",states)
 var destroyed: Dictionary = start.save_home_checkpoint(flow,runtime,true)
 check(destroyed.get("reason")=="home_ship_loss_unpersisted","destroyed hull has distinct reason")
 check(versions()==before,"destroyed rejection preserves all files")
 var projection = load("res://scripts/meta/campaign_save_projection.gd")
 check(projection.blocked_text("home_ship_damage_unpersisted").contains("Repariere"),"damaged hull has actionable message")
 check(not projection.blocked_text("home_ship_loss_unpersisted").contains("Repariere"),"destroyed hull is not presented as repairable")
 var alternate = load("res://scripts/core/space_combat_state.gd").new()
 sim.set("_space_combat_state",alternate)
 check(start._guard_unpersisted_space_hull(flow,sim,combat).get("reason")=="home_ship_systems_unavailable","replaced live combat owner fails the guard")
 sim.set("_space_combat_state",combat)
 for path in [ACTIVE, LOSS]: DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
 combat.set("_ship_systems",old)
 check(start.save_home_checkpoint(flow,runtime,true).get("ok",false),"uninitialized state remains compatible after fixture cleanup")
 flow.queue_free()
 await process_frame
 print("V2_HOME_HULL_GUARD %d/%d" % [passed,failed])
 quit(1 if failed else 0)

extends RefCounted
## Read-only, live single-transport evidence for a future crew handoff.
## This is not a transaction, lease, persistent identity, checkpoint or owner mutation.
## A caller must bind and revalidate the participating owners at its own commit.
const VERSION := 1

static func validate(flow:Node, mission:Node, craft_id:String, unit_id:String, admission_id:String)->Dictionary:
 if not _id(craft_id) or not _id(unit_id) or not _id(admission_id):return _reject("invalid_identity")
 if not _live(flow) or not _live(mission) or not flow.has_method("get_active_mission") or flow.call("get_active_mission")!=mission or not flow.is_ancestor_of(mission):return _reject("mission_unbound")
 var runtime:Node=flow.get("_singleplayer_runtime")
 if not _live(runtime) or runtime.get_parent()!=flow or not runtime.has_method("get_base_personnel_runtime"):return _reject("runtime_unbound")
 var base:Node=runtime.call("get_base_personnel_runtime")
 var home_sim:Node=runtime.get("_simulation")
 if not _live(base) or not _live(home_sim) or base.get("_flow")!=flow or base.get("_sim")!=home_sim or home_sim.get_parent()!=runtime:return _reject("home_owner_unbound")
 var screen:Node=base.get("_screen")
 if not _live(screen) or not screen.has_method("_get_assigned_pilot_id"):return _reject("screen_unbound")
 if String(screen.call("_get_assigned_pilot_id",craft_id))==unit_id:return _reject("pilot_not_ground_passenger")
 var state:Variant=base.get("_states")
 if not state is Dictionary or not state.has(unit_id) or not state[unit_id] is Dictionary:return _reject("person_unbound")
 var home_state:Dictionary=state[unit_id].duplicate(true)
 if String(home_state.get("status",""))!="aboard" or String(home_state.get("craft_id",""))!=craft_id:return _reject("home_crew_mismatch")
 var root:Node=mission.get_node_or_null("SimulationRoot")
 var registry:Node=mission.get_node_or_null("UnitRegistry")
 var controller:Node=mission.get_node_or_null("TacticalController")
 var setup:Node=mission.get_node_or_null("MissionSetup")
 if not _live(root) or not _live(registry) or not _live(controller) or not _live(setup) or not root.has_method("get_unit_registry") or root.call("get_unit_registry")!=registry or not registry.has_method("get_unit") or not root.has_method("get_hex_ground_deployment_receipt") or not root.has_method("get_hex_actor_execution_binding"):return _reject("mission_owner_unbound")
 var actor:Node=registry.call("get_unit",unit_id)
 if not _live(actor) or not actor.has_method("get_unit_id") or String(actor.call("get_unit_id"))!=unit_id or bool(actor.get_meta("dropship_embarked",false)):return _reject("actor_unbound")
 var actor_binding:Dictionary=root.call("get_hex_actor_execution_binding",unit_id)
 if actor_binding.is_empty() or int(actor_binding.get("root_id",0))!=root.get_instance_id() or int(actor_binding.get("actor",0))!=actor.get_instance_id():return _reject("actor_root_mismatch")
 var selected:PackedStringArray=PackedStringArray(setup.get("selected_team_unit_ids"))
 if not selected.has(unit_id):return _reject("mission_crew_mismatch")
 # The current cut is deliberately limited to the primary, sole direct craft.
 # Parallel visits and post-restore rebinding need a stronger identity contract.
 var cards_owner:Variant=controller.get("_cards")
 if not is_instance_valid(cards_owner):return _reject("transport_unbound")
 var cards:Variant=cards_owner.get("cards")
 if not cards is Array or cards.size()!=1 or not cards[0] is Dictionary:return _reject("transport_not_single")
 var card:Dictionary=cards[0].duplicate(true)
 if String(cards_owner.get("source"))!="homebase_direct" or String(cards_owner.get("craft_id"))!=craft_id or String(card.get("craft_id",""))!=craft_id:return _reject("craft_mismatch")
 var deployed:Variant=controller.get("_deployed_unit_ids")
 var embarked:Variant=controller.get("_embarked_unit_ids")
 if not deployed is Dictionary or not embarked is Dictionary or not deployed.has(unit_id) or embarked.has(unit_id):return _reject("transport_presence_mismatch")
 if not controller.has_method("get_confirmed_craft_ground_transfer"):return _reject("craft_ground_transfer_unavailable")
 var transfer:Dictionary=controller.call("get_confirmed_craft_ground_transfer",craft_id,unit_id)
 if transfer.get("admission_id")!=admission_id or transfer.get("actor_binding")!=actor_binding:return _reject("craft_ground_transfer_mismatch")
 var receipt:Dictionary=root.call("get_hex_ground_deployment_receipt",admission_id,unit_id)
 if not receipt.get("ok",false) or String(receipt.get("unit_id",""))!=unit_id or String(receipt.get("admission_id",""))!=admission_id:return _reject("ground_receipt_mismatch")
 # Recheck the live bindings and values after all calls. This detects ordinary
 # changes, not arbitrary ABA or concurrent mutation by uncooperative scripts.
 if not _live(flow) or not _live(mission) or flow.call("get_active_mission")!=mission or flow.get("_singleplayer_runtime")!=runtime or not _live(base) or runtime.call("get_base_personnel_runtime")!=base or base.get("_flow")!=flow or base.get("_sim")!=home_sim or not _live(root) or not _live(registry) or root.call("get_unit_registry")!=registry or registry.call("get_unit",unit_id)!=actor:return _reject("owner_changed")
 if not _live(controller) or controller.get("_cards")!=cards_owner or cards_owner.get("cards")!=[card] or String(cards_owner.get("craft_id"))!=craft_id or String(cards_owner.get("source"))!="homebase_direct" or base.get("_states").get(unit_id,{})!=home_state:return _reject("state_changed")
 if String(screen.call("_get_assigned_pilot_id",craft_id))==unit_id or PackedStringArray(setup.get("selected_team_unit_ids"))!=selected or not Dictionary(controller.get("_deployed_unit_ids")).has(unit_id) or Dictionary(controller.get("_embarked_unit_ids")).has(unit_id) or root.call("get_hex_ground_deployment_receipt",admission_id,unit_id)!=receipt or root.call("get_hex_actor_execution_binding",unit_id)!=actor_binding or controller.call("get_confirmed_craft_ground_transfer",craft_id,unit_id)!=transfer:return _reject("state_changed")
 return {"ok":true,"version":VERSION,"mission_instance_id":mission.get_instance_id(),"root_instance_id":root.get_instance_id(),"actor_instance_id":actor.get_instance_id(),"actor_binding":actor_binding.duplicate(true),"craft_id":craft_id,"unit_id":unit_id,"admission_id":admission_id,"grid":receipt.get("grid")}

static func _live(value:Variant)->bool:
 return is_instance_valid(value) and value is Node and value.is_inside_tree() and not value.is_queued_for_deletion()

static func _id(value:String)->bool:
 return not value.is_empty() and value==value.strip_edges() and value.length()<=256

static func _reject(reason:String)->Dictionary:
 return {"ok":false,"reason":reason}

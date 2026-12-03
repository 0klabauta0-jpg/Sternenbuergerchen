extends "res://scripts/tests/review_p2_arrival_measure.gd"
## Compare actual live satellite road geometry across pinned owners; not timing.
func _arrival(rep:int,drop_handoff:bool=false)->float:
 var observed:float=await super._arrival(rep,drop_handoff)
 var mission:Node=_flow.get("_active_mission")
 if not is_instance_valid(mission):printerr("ROAD_LIVE_MISSION_MISSING");return observed
 var view:Node=mission.get_node_or_null("Primary3DView")
 var deck:MeshInstance3D=view.get("_built_road_deck") if view!=null else null
 if deck==null or deck.mesh==null:printerr("ROAD_LIVE_DECK_MISSING");return observed
 var arrays:Array=[]
 for index in deck.mesh.get_surface_count():arrays.append(deck.mesh.surface_get_arrays(index))
 var context:=HashingContext.new();context.start(HashingContext.HASH_SHA256);context.update(var_to_bytes(arrays));var mesh:=context.finish().hex_encode()
 context=HashingContext.new();context.start(HashingContext.HASH_SHA256);context.update(var_to_bytes(deck.get_meta("road_surface_lift_by_cell",{})));var supports:=context.finish().hex_encode()
 print("ROAD_LIVE_SATELLITE mesh=",mesh," supports=",supports," surfaces=",deck.mesh.get_surface_count()," cells=",deck.get_meta("road_surface_lift_by_cell",{}).size())
 return observed

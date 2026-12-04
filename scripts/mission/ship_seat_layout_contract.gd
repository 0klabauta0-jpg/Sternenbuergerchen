extends RefCounted
## Shared, read-only seat layout. Pilot is separate; gunner seat stays reserved.
const GUNNER_SEATS := {"cutlass":1}
const MAX_PASSENGERS := 12
static func layout(craft:Dictionary)->Dictionary:
 var capacity:int=maxi(int(craft.get("crew_capacity",0))-1,0)
 var gunner:int=mini(int(GUNNER_SEATS.get(String(craft.get("model_id","")),0)),capacity)
 return {"gunner":gunner,"passengers":clampi(capacity-gunner,0,MAX_PASSENGERS)}
static func home_layout(craft:Dictionary)->Dictionary:
 var normalized:=craft.duplicate()
 var model:=String(normalized.get("model_id",""))
 if int(normalized.get("crew_capacity",0))<=0 and model in ["","cutlass"] and String(normalized.get("craft_type",""))=="dropship":
  normalized["model_id"]="cutlass"
  normalized["crew_capacity"]=8
 return layout(normalized)

extends RefCounted
## Detached value contract only. The caller must separately authenticate and
## bind campaign/session owners, location, roster, scene and the file transaction.
## A valid manifest neither proves physical presence nor grants a handoff.
## V1 is restricted to job-bound identities; jobless locations (including
## Polisa) require a separately evidenced identity/restore contract.
const SCHEMA := "campaign_ground_crew_manifest.v1"
const IDENTITY_KEYS := ["craft_id", "location_id", "scenario_id", "job_id", "departure_token"]
const MAX_PEOPLE := 64

static func validate(value:Variant,expected_identity:Variant,roster:PackedStringArray,pilot_id:String)->Dictionary:
 if not value is Dictionary or not _keys(value,["schema","identity","unit_ids"]) or value.get("schema")!=SCHEMA:return _reject("invalid_manifest")
 if not value.get("identity") is Dictionary or not _keys(value.identity,IDENTITY_KEYS) or not expected_identity is Dictionary:return _reject("invalid_identity")
 for key:String in IDENTITY_KEYS:
  if not _id(value.identity.get(key)) or not _id(expected_identity.get(key)) or value.identity[key]!=expected_identity[key]:return _reject("identity_mismatch")
 if not _id(pilot_id) or roster.is_empty() or roster.size()>MAX_PEOPLE:return _reject("invalid_roster")
 var known:Dictionary={}
 for id:String in roster:
  if not _id(id) or known.has(id):return _reject("invalid_roster")
  known[id]=true
 if not known.has(pilot_id):return _reject("invalid_roster")
 var ids:Variant=value.get("unit_ids")
 if not ids is Array or ids.is_empty() or ids.size()>MAX_PEOPLE:return _reject("invalid_members")
 var previous:String=""
 for id:Variant in ids:
  if not _id(id) or not known.has(id) or id==pilot_id or (not previous.is_empty() and String(id)<=previous):return _reject("invalid_members")
  previous=String(id)
 return {"ok":true,"manifest":value.duplicate(true)}

static func _keys(value:Dictionary,keys:Array)->bool:
 if value.size()!=keys.size():return false
 for key in keys:
  if not value.has(key):return false
 return true

static func _id(value:Variant)->bool:
 return typeof(value)==TYPE_STRING and not value.is_empty() and value==value.strip_edges() and value.length()<=256

static func _reject(reason:String)->Dictionary:
 return {"ok":false,"reason":reason}

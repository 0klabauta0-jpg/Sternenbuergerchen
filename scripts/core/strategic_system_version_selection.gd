extends RefCounted
## Catalog selection only: never treats a checkpoint as restored or authenticated.
## Runtime/fleet and the outer save schemas do not yet use this experimental API.
const V4 = preload("res://scripts/mission/blankenstein_system_v4_catalog.gd")
const LEGACY_PATH := "res://data/singleplayer/star_system.json"
const V4_PATH := "res://data/singleplayer/star_system_v4.json"

static func resolve(version: int) -> Dictionary:
 if version not in [2, 4]: return {"ok":false,"reason":"unsupported_system_version"}
 var source := LEGACY_PATH if version == 2 else V4_PATH
 var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(source))
 if not raw is Dictionary: return {"ok":false,"reason":"invalid_system_catalog"}
 var definition: Dictionary = raw
 var validation: Dictionary = V4.LEGACY._validate_definition(definition,2) if version == 2 else V4.validate(definition)
 if not validation.get("ok",false): return {"ok":false,"reason":"invalid_system_catalog"}
 return {"ok":true,"version":version,"definition":definition.duplicate(true),"fingerprint":JSON.stringify(definition,"",true).sha256_text()}

static func select_for_checkpoint_header(checkpoint: Dictionary) -> Dictionary:
 var schema: Variant = checkpoint.get("schema")
 if schema == "space_travel_checkpoint.v1":
  if checkpoint.size()!=5 or not checkpoint.has_all(["schema","craft_id","system_fingerprint","travel","flight"]) or not checkpoint.system_fingerprint is String:
   return {"ok":false,"reason":"invalid_checkpoint_header"}
  # Historical additive-location fingerprints are accepted only by the actual V2 owner.
  return {"ok":true,"version":2,"requires_owner_validation":true}
 if schema != "space_travel_checkpoint.v2": return {"ok":false,"reason":"unsupported_checkpoint_schema"}
 var version: Variant = checkpoint.get("system_version")
 if typeof(version) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(float(version)) or float(version)!=4.0:
  return {"ok":false,"reason":"invalid_checkpoint_version"}
 var selected: Dictionary = resolve(4)
 if not selected.get("ok",false): return selected
 if not checkpoint.get("system_fingerprint") is String or checkpoint.system_fingerprint != selected.fingerprint:
  return {"ok":false,"reason":"system_fingerprint_mismatch"}
 return {"ok":true,"version":4,"requires_owner_validation":true}

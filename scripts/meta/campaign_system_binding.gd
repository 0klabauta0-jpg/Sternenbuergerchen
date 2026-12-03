extends RefCounted
## Candidate-only binding. It does not publish, write, or restore a home save.
## Runtime capture remains blocked for V4 until the outer owner adopts this contract.
const STORE=preload("res://scripts/meta/campaign_checkpoint_store.gd")
const FLEET=preload("res://scripts/core/singleplayer_fleet_travel_state.gd")
const SYSTEM=preload("res://scripts/core/strategic_system_version_selection.gd")

static func prepare_home(legacy:Dictionary,fleet_state:Dictionary)->Dictionary:
 if legacy.get("schema_version") != 1 or legacy.has("system_binding") or not STORE.validate_payload(legacy).get("ok",false):return {"ok":false,"reason":"invalid_legacy_home"}
 var selected:Dictionary=SYSTEM.resolve(4)
 if not selected.get("ok",false):return selected
 var candidate:=legacy.duplicate(true)
 candidate["schema_version"]=2
 candidate["system_binding"]={"version":4,"fingerprint":selected.fingerprint}
 var checked:=validate_home(candidate,fleet_state)
 if not checked.get("ok",false):return checked
 return {"ok":true,"payload":candidate}

static func validate_home(home:Dictionary,fleet_state:Dictionary)->Dictionary:
 if not _valid_retired_loss(home):return {"ok":false,"reason":"invalid_loss_retirement"}
 if home.get("schema_version")!=2 or not home.get("system_binding") is Dictionary:return {"ok":false,"reason":"invalid_home_binding"}
 var binding:Dictionary=home.system_binding
 if binding.size()!=2 or binding.get("version")!=4 or not binding.get("fingerprint") is String:return {"ok":false,"reason":"invalid_home_binding"}
 var selected:Dictionary=SYSTEM.resolve(4)
 if not selected.get("ok",false) or binding.fingerprint!=selected.get("fingerprint"):return {"ok":false,"reason":"invalid_home_fingerprint"}
 var legacy:=home.duplicate(true);legacy["schema_version"]=1;legacy.erase("system_binding")
 var validated:Dictionary=STORE.validate_payload(legacy)
 if not validated.get("ok",false):return validated
 var ships:Variant=legacy.get("fleet",[{"definition":legacy.craft.definition}])
 if not ships is Array:return {"ok":false,"reason":"invalid_home_fleet"}
 var ids:Array=[]
 for ship in ships:
  if not ship is Dictionary or not ship.get("definition") is Dictionary:return {"ok":false,"reason":"invalid_home_fleet"}
  ids.append(String(ship.definition.get("craft_id","")))
 var fleet=FLEET.new();var configured:Dictionary=fleet.configure(4)
 if not configured.get("ok",false):return configured
 var restored:Dictionary=fleet.prepare_checkpoint_restore(fleet_state,ids)
 if not restored.get("ok",false):return restored
 if not restored.candidate.all_grounded():return {"ok":false,"reason":"home_fleet_not_grounded"}
 return {"ok":true,"version":4,"fingerprint":binding.fingerprint}

## Build private, grounded owners from a parsed home payload. Publication remains
## the outer campaign owner's responsibility; no file is written or replaced.
static func prepare_persisted_home(home: Dictionary)->Dictionary:
 var schema: Variant = home.get("schema_version")
 if typeof(schema) in [TYPE_INT, TYPE_FLOAT] and float(schema)==3.0:
  return load("res://scripts/meta/campaign_home_systems_binding.gd").prepare_persisted(home)
 if typeof(schema) not in [TYPE_INT, TYPE_FLOAT] or float(schema) not in [1.0, 2.0]:return {"ok":false,"reason":"unsupported_home_schema"}
 var version:=2 if float(schema)==1.0 else 4
 if version==2 and home.has("system_binding"):return {"ok":false,"reason":"legacy_home_has_system_binding"}
 var legacy:=home.duplicate(true)
 if version==4:
  if not _valid_retired_loss(home):return {"ok":false,"reason":"invalid_loss_retirement"}
  var binding:Variant=home.get("system_binding")
  if not binding is Dictionary or binding.size()!=2 or binding.get("version")!=4 or not binding.get("fingerprint") is String:return {"ok":false,"reason":"invalid_home_binding"}
  var selected:Dictionary=SYSTEM.resolve(4)
  if not selected.get("ok",false) or binding.fingerprint!=selected.get("fingerprint"):return {"ok":false,"reason":"invalid_home_fingerprint"}
  legacy["schema_version"]=1;legacy.erase("system_binding")
 var validated:Dictionary=STORE.validate_payload(legacy)
 if not validated.get("ok",false):return validated
 var ships:Variant=legacy.get("fleet",[{"definition":legacy.craft.definition}])
 if not ships is Array:return {"ok":false,"reason":"invalid_home_fleet"}
 var fleet=FLEET.new();var configured:Dictionary=fleet.configure(version)
 if not configured.get("ok",false):return configured
 for ship in ships:
  if not ship is Dictionary or not ship.get("definition") is Dictionary:return {"ok":false,"reason":"invalid_home_fleet"}
  var id:=String(ship.definition.get("craft_id",""))
  fleet.register_craft(id)
  if fleet.get_craft_snapshot(id).get("system_version")!=version:return {"ok":false,"reason":"home_fleet_configure_failed"}
 if version==4:
  var paired:=validate_home(home,fleet.export_checkpoint_state())
  if not paired.get("ok",false):return paired
 return {"ok":true,"version":version,"payload":legacy,"fleet":fleet}

static func _valid_retired_loss(home:Dictionary)->bool:
 if not home.has("retired_loss_checkpoint_sha256"):return true
 var digest:Variant=home.retired_loss_checkpoint_sha256
 if not digest is String or digest.length()!=64:return false
 for letter in digest:
  if not String(letter) in "0123456789abcdef":return false
 return true

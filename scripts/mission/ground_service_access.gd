extends RefCounted
## Read-only local service gate. Caller supplies actual parked craft and owner
## permission; this helper never trusts a requested pad ID or UI location.
const HEX=preload("res://scripts/terrain/hex_grid.gd")
const FIELD_LANDING=preload("res://scripts/mission/field_landing_contract.gd")
static func at_position(map, registry:Node, position:Vector2, authorized:bool)->Dictionary:
 if not authorized or map==null or registry==null or not position.is_finite():return {}
 var grid:Vector2=registry.call("world_to_grid_float",position)
 var plane:Vector2=HEX.axial_to_plane(grid)
 for service:Dictionary in map.get_place_presentation().get("ground_services",[]):
  if service.get("enabled",false)!=true or service.get("public_access",false)!=true:continue
  var bounds:=service_bounds(map,service)
  if not bounds.has_area() or not bounds.has_point(plane):continue
  return {"pad_id":String(service.get("id","")),"services":Array(service.get("services",[])).duplicate(),"cargo_lift_container_id":String(service.get("cargo_lift_container_id","")),"ground_service_verified":true}
 return {}

## Flaeche einer Versorgungsstelle in Planenkoordinaten. Traegt ein Landedeck dieselbe ID, gilt dessen Flaeche: Die Versorgung
## haengt am Deck, und eine zweite Rechteckangabe veraltet, sobald das Deck verschoben wird (05.12.2026, trade_pad_01/02).
static func service_bounds(map, service:Dictionary)->Rect2:
 var source:Dictionary=service
 var id:=String(service.get("id",""))
 for deck:Dictionary in FIELD_LANDING.authored_decks(map):
  if not id.is_empty() and String(deck.get("id",""))==id:source=deck;break
 var center:Array=source.get("center",[]);var size:Array=source.get("size",[])
 if center.size()!=2 or size.size()!=2:return Rect2()
 var dimensions:=Vector2(float(size[0]),float(size[1]))
 return Rect2(Vector2(float(center[0]),float(center[1]))-dimensions*0.5,dimensions)

extends RefCounted
## Explicit, UNWIRED V2 -> V4 catalog preparation. No gameplay or save mutation.
const GRID=preload("res://scripts/core/strategic_hex_grid.gd")
const LEGACY=preload("res://scripts/mission/orbit_destination_catalog.gd")
const EXTRA=GRID.V4_EXTRA_ORBITS
const NEW_MOONS=["dyros","vada","tarin"]
const LEGACY_LOCATIONS={"homebase":"moon_orbit","satellite_crash":"glut_1a_orbit","trade_outpost":"glut_1b_orbit","fortified_outpost":"planet_orbit","distress_orbit":"planet_orbit","polisa":"polisa_orbit","relay_ridge":"planet_orbit","muellers_farm":"glut_1b_orbit","shady_lab":"planet_orbit","templanon":"planet_orbit"}
static func _reject(reason:String)->Dictionary:return {"ok":false,"reason":reason}
static func _record(cell:Vector2i)->Dictionary:
 var p:Vector2=GRID.normalized(cell)
 return {"hex":[cell.x,cell.y],"position":[p.x,p.y]}
static func _pair(a:Variant)->Vector2i:
 if not a is Array or a.size()!=2:return Vector2i(-2147483648,-2147483648)
 if typeof(a[0]) not in [TYPE_INT,TYPE_FLOAT] or typeof(a[1]) not in [TYPE_INT,TYPE_FLOAT]:return Vector2i(-2147483648,-2147483648)
 if not is_finite(float(a[0])) or not is_finite(float(a[1])) or float(a[0])!=floor(float(a[0])) or float(a[1])!=floor(float(a[1])):return Vector2i(-2147483648,-2147483648)
 if absf(float(a[0]))>1000000.0 or absf(float(a[1]))>1000000.0:return Vector2i(-2147483648,-2147483648)
 return Vector2i(int(a[0]),int(a[1]))
static func _set_cell(record:Dictionary,cell:Vector2i)->void:
 var point:=_record(cell);record["hex"]=point.hex;record["position"]=point.position
static func build(legacy:Dictionary,layout:Dictionary)->Dictionary:
 if not LEGACY._validate_definition(legacy,2).get("ok",false):return _reject("invalid_legacy_catalog")
 if not layout.get("parent") is Dictionary or not layout.get("team_homes") is Array or layout.team_homes.size()!=4 or not layout.get("preview_only_relocations") is Dictionary:return _reject("invalid_layout")
 var output:=legacy.duplicate(true);output["version"]=4
 for id in layout.preview_only_relocations:
  if id not in ["planet","glut_1a","glut_1b","glut_2","polisa"] or not output.bodies.has(id):return _reject("invalid_relocation")
  var cell:=_pair(layout.preview_only_relocations[id])
  if not GRID.contains(cell):return _reject("body_out_of_bounds")
  _set_cell(output.bodies[id],cell)
 var center:=_pair(layout.parent.get("hex",[]))
 if not GRID.contains(center):return _reject("body_out_of_bounds")
 var planet:Dictionary=legacy.bodies.planet.duplicate(true)
 planet["id"]="blankenstein";planet["name"]="Blankenstein";planet["parent_id"]="sun";planet["surface_location_id"]="";planet["orbit_id"]="blankenstein_orbit";planet["color"]="7f9ab0";_set_cell(planet,center)
 output.bodies["blankenstein"]=planet
 var names:Dictionary={1:"moon",2:"dyros",3:"vada",4:"tarin"};var seen_teams:Dictionary={}
 for h in layout.team_homes:
  if not h is Dictionary or typeof(h.get("team")) not in [TYPE_INT,TYPE_FLOAT] or float(h.team)!=floor(float(h.team)):return _reject("invalid_home")
  var team:=int(h.team)
  if not names.has(team) or seen_teams.has(team):return _reject("invalid_home")
  seen_teams[team]=true
  var body_id:String=names[team];var position:=_pair(h.get("hex",[]))
  if not GRID.contains(position):return _reject("body_out_of_bounds")
  if team==1:
   if h.get("existing_body_id")!="moon" or h.get("existing_location_id")!="homebase":return _reject("legacy_home_identity_mismatch")
   output.bodies.moon["parent_id"]="blankenstein";_set_cell(output.bodies.moon,position)
  else:
   var body:Dictionary=legacy.bodies.moon.duplicate(true)
   body["id"]=body_id;body["name"]=String(h.get("name","")).strip_edges();body["parent_id"]="blankenstein";body["surface_location_id"]="";body["orbit_id"]=body_id+"_orbit";_set_cell(body,position)
   var expected_name:Dictionary={"dyros":"Dyros","vada":"Vada","tarin":"Tarin"}
   if body.name!=expected_name[body_id]:return _reject("invalid_home_name")
   output.bodies[body_id]=body
 # Weltraum P1: Asteroidenfelder als eigene Koerper an der Sonne (nur Orbit, keine Oberflaeche), aus der Geometrie-Eingabe.
 var fields:Variant=layout.get("asteroid_fields",[])
 if not fields is Array:return _reject("invalid_layout")
 for field in fields:
  if not field is Dictionary or typeof(field.get("id"))!=TYPE_STRING or not EXTRA.has(String(field.id)+"_orbit") or EXTRA[String(field.id)+"_orbit"]!=field.id or output.bodies.has(field.id):return _reject("invalid_asteroid_field")
  var field_cell:=_pair(field.get("hex",[]))
  if not GRID.contains(field_cell):return _reject("body_out_of_bounds")
  var field_body:Dictionary={"id":field.id,"name":String(field.get("name","")).strip_edges(),"kind":"asteroid_field","parent_id":"sun","surface_location_id":"","orbit_id":String(field.id)+"_orbit","color":String(field.get("color","8a8478")),"description":String(field.get("description","")),"radius":float(field.get("radius",2.0)),"ring_radius":float(field.get("ring_radius",3.0))}
  if field_body.name.is_empty():return _reject("invalid_asteroid_field")
  _set_cell(field_body,field_cell);output.bodies[field.id]=field_body
 var mapping:Dictionary=GRID.ORBITS.duplicate(true);mapping.merge(EXTRA)
 var used:Dictionary={}
 for orbit_id in mapping:
  var body_id:String=mapping[orbit_id];var body:Dictionary=output.bodies[body_id]
  var old:Dictionary=Dictionary(legacy.orbits.get(orbit_id,{}));var orbit:Dictionary=old.duplicate(true)
  if orbit.is_empty():orbit={"id":orbit_id,"name":String(body.name)+" · Orbit","body_id":body_id}
  var radius:=int(body.ring_radius);var cells:Array[Vector2i]=[]
  # Keep legacy marker directions where valid; move only in this separate catalog.
  if not old.is_empty():
   var old_body:Dictionary=legacy.bodies[body_id];var old_center:=GRID.cell_from_record(old_body)
   for marker:Dictionary in old.markers:
    var wanted:=GRID.cell_from_record(body)+(GRID.cell_from_record(marker)-old_center)
    if GRID.contains(wanted) and not used.has(wanted) and not cells.has(wanted):cells.append(wanted)
  for direction in GRID.HEX.DIRECTIONS:
   if cells.size()>=3:break
   var candidate:=GRID.cell_from_record(body)+direction*radius
   if GRID.contains(candidate) and not used.has(candidate) and not cells.has(candidate):cells.append(candidate)
  if cells.size()!=3:return _reject("marker_capacity")
  var markers:Array=[]
  for index in 3:
   var item:=_record(cells[index]);item["id"]="orbit_%d"%(index+1);markers.append(item);used[cells[index]]=true
  orbit["id"]=orbit_id;orbit["body_id"]=body_id;orbit["markers"]=markers;_set_cell(orbit,cells[0]);output.orbits[orbit_id]=orbit
 var valid:=validate(output)
 return {"ok":true,"definition":output} if valid.get("ok",false) else valid
static func validate(data:Dictionary)->Dictionary:
 if not LEGACY._plain_data(data):return _reject("invalid_plain_data")
 if data.get("version")!=4:return _reject("invalid_version")
 if not LEGACY._size_pair(data.get("grid_size"), GRID.SIZE):return _reject("invalid_grid_size")
 if not data.get("bodies") is Dictionary or not data.get("orbits") is Dictionary or not data.get("location_orbits") is Dictionary:return _reject("invalid_header")
 if typeof(data.get("id"))!=TYPE_STRING or String(data.id).strip_edges().is_empty():return _reject("invalid_header")
 var duration:Variant=data.get("jump_duration_seconds")
 if typeof(duration) not in [TYPE_INT,TYPE_FLOAT] or float(duration)<=0.0 or float(duration)>60.0:return _reject("invalid_header")
 if data.location_orbits!=LEGACY_LOCATIONS:return _reject("legacy_location_mismatch")
 var mapping:Dictionary=GRID.ORBITS.duplicate(true);mapping.merge(EXTRA)
 if data.orbits.size()!=mapping.size() or data.bodies.size()!=mapping.size()+2:return _reject("invalid_count")
 var used:Dictionary={};var bodies_used:Dictionary={}
 for id in data.bodies:
  var body:Variant=data.bodies[id]
  if not body is Dictionary or body.get("id")!=id or typeof(body.get("name"))!=TYPE_STRING or String(body.name).strip_edges().is_empty() or not _valid_record(body):return _reject("invalid_body")
  if typeof(body.get("radius")) not in [TYPE_INT,TYPE_FLOAT] or float(body.radius)<=0.0 or float(body.radius)>256.0:return _reject("invalid_body_radius")
  var cell:=GRID.cell_from_record(body)
  if bodies_used.has(cell):return _reject("body_collision")
  bodies_used[cell]=true
  var parent:String=String(body.get("parent_id",""))
  if id!="sun" and (parent.is_empty() or not data.bodies.has(parent) or parent==id):return _reject("invalid_parent")
 if not data.bodies.has("sun") or not data.bodies.has("blankenstein") or not data.bodies.has("polisa"):return _reject("missing_body")
 for id in ["moon","dyros","vada","tarin"]:
  if not data.bodies.has(id) or data.bodies[id].get("parent_id")!="blankenstein":return _reject("home_parent_mismatch")
 if data.bodies.blankenstein.get("parent_id")!="sun" or data.location_orbits.get("homebase")!="moon_orbit":return _reject("legacy_home_mismatch")
 if data.bodies.polisa.get("kind")!="station" or data.bodies.polisa.get("parent_id")!="glut_2" or not String(data.bodies.polisa.get("orbit_id","")).is_empty():return _reject("invalid_station")
 for id in NEW_MOONS+["blankenstein"]:
  if not String(data.bodies[id].get("surface_location_id","")).is_empty():return _reject("unimplemented_surface")
 for orbit_id in mapping:
  var body_id:String=mapping[orbit_id];var orbit:Variant=data.orbits.get(orbit_id)
  if not data.bodies.has(body_id) or not data.bodies[body_id] is Dictionary:return _reject("missing_body")
  var body:Dictionary=data.bodies[body_id]
  if not orbit is Dictionary or orbit.get("id")!=orbit_id or orbit.get("body_id")!=body_id or String(body.get("kind",""))=="station" or String(body.get("orbit_id",""))!=orbit_id or not _valid_record(orbit):return _reject("invalid_orbit")
  var markers:Variant=orbit.get("markers")
  if not markers is Array or markers.size()!=3:return _reject("invalid_marker_count")
  var raw_radius:Variant=body.get("ring_radius",0)
  if typeof(raw_radius) not in [TYPE_INT,TYPE_FLOAT] or float(raw_radius)!=floor(float(raw_radius)) or float(raw_radius)<=0 or float(raw_radius)>256:return _reject("invalid_radius")
  var radius:=int(raw_radius)
  for i in 3:
   var marker:Variant=markers[i]
   if not marker is Dictionary or marker.get("id")!="orbit_%d"%(i+1) or not _valid_record(marker):return _reject("invalid_marker")
   var cell:=GRID.cell_from_record(marker)
   var allowed:=false
   for direction in GRID.HEX.DIRECTIONS:
    if cell==GRID.cell_from_record(body)+direction*radius:allowed=true;break
   if not allowed or used.has(cell) or bodies_used.has(cell):return _reject("marker_collision_or_radius")
   used[cell]=true
  if GRID.cell_from_record(markers[0])!=GRID.cell_from_record(orbit):return _reject("orbit_anchor_mismatch")
  var surface:String=String(body.get("surface_location_id",""))
  if not surface.is_empty() and data.location_orbits.get(surface)!=orbit_id:return _reject("surface_orbit_mismatch")
 for id in data.bodies:
  var visited:Dictionary={};var current:String=id
  while not current.is_empty():
   if visited.has(current) or not data.bodies.has(current):return _reject("parent_cycle")
   visited[current]=true;current=String(data.bodies[current].get("parent_id",""))
  if not visited.has("sun"):return _reject("disconnected_body")
 for location in data.location_orbits:
  var id:Variant=data.location_orbits[location]
  if not location is String or String(location).is_empty() or not id is String or not mapping.has(id) or EXTRA.has(id):return _reject("invalid_location_orbit")
 return {"ok":true}
static func _valid_record(record:Dictionary)->bool:
 var cell:=_pair(record.get("hex",[]));var pos:Variant=record.get("position")
 if not GRID.contains(cell) or not pos is Array or pos.size()!=2:return false
 if typeof(pos[0]) not in [TYPE_INT,TYPE_FLOAT] or typeof(pos[1]) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(float(pos[0])) or not is_finite(float(pos[1])):return false
 return GRID.normalized(cell).is_equal_approx(Vector2(float(pos[0]),float(pos[1])))

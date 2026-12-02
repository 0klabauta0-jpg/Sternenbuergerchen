extends SceneTree
const GRID=preload("res://scripts/core/strategic_hex_grid.gd")
const TRAVEL=preload("res://scripts/core/singleplayer_space_travel_state.gd")
const SOURCE="res://data/singleplayer/star_system.json"
const LAYOUT="res://docs/design/blankenstein_product_geometry_input_2026_12_02.json"
var passed:=0
var failed:=0
func _init():call_deferred("run")
func check(ok:bool,label:String):
 if ok:passed+=1
 else:failed+=1
 print("PASS " if ok else "FAIL ",label)
func run():
 var path:="res://scripts/mission/blankenstein_system_v4_catalog.gd"
 if not ResourceLoader.exists(path):check(false,"versionierter Produktkatalog vorhanden");print("BLANKENSTEIN_V4 %d/%d"%[passed,failed]);quit(1);return
 var compiler=load(path);var legacy:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(SOURCE));var before:=JSON.stringify(legacy,"",true)
 var layout:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(LAYOUT));var built:Dictionary=compiler.build(legacy,layout)
 check(built.get("ok",false),"V4-Katalog wird aus Legacy und Geometrie erstellt")
 if not built.get("ok",false):print("BUILD_FAIL ",built);quit(1);return
 var v4:Dictionary=built.definition
 var fixed:Variant=JSON.parse_string(FileAccess.get_file_as_string("res://data/singleplayer/star_system_v4.json"))
 check(fixed is Dictionary and JSON.stringify(fixed,"",true)==JSON.stringify(JSON.parse_string(JSON.stringify(v4)),"",true),"exportierbare V4-Datei entspricht nach JSON-Rundlauf dem Generator")
 check(JSON.stringify(legacy,"",true)==before,"Legacy-Katalog bleibt unveraendert")
 check(v4.version==4 and v4.bodies.moon.id=="moon" and v4.bodies.moon.parent_id=="blankenstein" and v4.location_orbits.homebase=="moon_orbit","Asterholm behält bestehende Identitaeten")
 var ids:Dictionary={"blankenstein_orbit":"blankenstein","dyros_orbit":"dyros","vada_orbit":"vada","tarin_orbit":"tarin"};var unique:Dictionary={}
 for orbit in v4.orbits.values():
  for marker in orbit.markers:
   var cell:=GRID.cell_from_record(marker)
   if unique.has(cell):unique[cell]=false
   else:unique[cell]=true
 for orbit_id in ids:
  var orbit:Dictionary=v4.orbits.get(orbit_id,{});var markers:Array=orbit.get("markers",[])
  check(orbit.get("body_id","")==ids[orbit_id] and markers.size()==3 and GRID.contains(GRID.cell_from_record(markers[0])) and bool(unique.get(GRID.cell_from_record(markers[0]),false)),orbit_id+" hat echte eindeutige strategische Marker")
  check(String(v4.bodies[ids[orbit_id]].get("surface_location_id",""))=="",orbit_id+" erfindet keine Oberflaechenkarte")
 var routes:Array=[]
 for team in [[1,"moon_orbit"],[2,"dyros_orbit"],[3,"vada_orbit"],[4,"tarin_orbit"]]:
  for target in ["planet_orbit","polisa_orbit"]:
   var start:Vector2=GRID.normalized(GRID.cell_from_record(v4.orbits[team[1]].markers[0]))
   var end:Vector2=GRID.normalized(GRID.cell_from_record(v4.orbits[target].markers[0]))
   var there:Array=GRID.route(start,GRID.route_control(start,end),end)
   var back:Array=GRID.route(end,GRID.route_control(end,start),start)
   check(there.size()>1 and back.size()>1 and there[0]==GRID.cell_at(start) and there[-1]==GRID.cell_at(end),str(team[1])+" hat berechnete Route zu "+target)
   routes.append({"team":team[0],"target":target,"there":there.size()-1,"back":back.size()-1})
 print("V4_MARKER_ROUTES ",JSON.stringify(routes))
 check(v4.location_orbits==legacy.location_orbits,"bestehende reale Ortsbindungen bleiben erhalten; keine neuen Kartenorte erfunden")
 check(compiler.validate(v4).get("ok",false),"kompletter V4-Katalog wird streng validiert")
 var bad:=v4.duplicate(true);bad["orbits"]["dyros_orbit"]["markers"][0]["hex"]=bad["orbits"]["vada_orbit"]["markers"][0]["hex"].duplicate();check(not compiler.validate(bad).get("ok",false),"kollidierender Marker wird abgewiesen")
 bad=v4.duplicate(true);bad["bodies"]["moon"]["parent_id"]="missing";check(not compiler.validate(bad).get("ok",false),"falscher Asterholm-Elternplanet wird abgewiesen")
 bad=v4.duplicate(true);bad.bodies.erase("blankenstein");check(not compiler.validate(bad).get("ok",false),"fehlender Koerper wird sauber abgewiesen")
 bad=v4.duplicate(true);bad.location_orbits["invented_home"]="dyros_orbit";check(not compiler.validate(bad).get("ok",false),"erfundener Heimatort wird abgewiesen")
 bad=v4.duplicate(true);bad.location_orbits["invented_map"]="planet_orbit";check(not compiler.validate(bad).get("ok",false),"erfundener Kartenort auf altem Orbit wird abgewiesen")
 bad=v4.duplicate(true);bad["jump_duration_seconds"]=-1;check(not compiler.validate(bad).get("ok",false),"ungueltige Sprungdauer wird abgewiesen")
 bad=v4.duplicate(true);bad["orbits"]["dyros_orbit"]["markers"][0]["hex"]=[999,999];check(not compiler.validate(bad).get("ok",false),"Marker ausserhalb des Rasters wird abgewiesen")
 bad=v4.duplicate(true);bad["bodies"]["dyros"]["parent_id"]="dyros";check(not compiler.validate(bad).get("ok",false),"zyklischer Koerperelternpfad wird abgewiesen")
 check(not compiler.build({},layout).get("ok",false),"fremder Ausgangskatalog wird abgewiesen")
 var bad_layout:=layout.duplicate(true);bad_layout["team_homes"][0]["existing_body_id"]="wrong";check(not compiler.build(legacy,bad_layout).get("ok",false),"alte Heimatidentitaet darf nicht ersetzt werden")
 var travel=TRAVEL.new();check(travel.configure("legacy_probe").get("ok",false) and int(travel.get_snapshot().system_version)==2,"bestehender Produktstart nutzt weiterhin V2")
 check(bool(travel.call("_valid_definition",v4)),"V4 wird vom Reiseowner explizit validiert")
 check(JSON.stringify(legacy,"",true).sha256_text()!=JSON.stringify(v4,"",true).sha256_text(),"V2- und V4-Systemfingerprints bleiben verschieden")
 print("BLANKENSTEIN_V4 %d/%d"%[passed,failed]);quit(1 if failed else 0)

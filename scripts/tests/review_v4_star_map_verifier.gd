extends SceneTree
const CANVAS=preload("res://scripts/ui/star_map_canvas.gd")
const TRAVEL=preload("res://scripts/core/singleplayer_space_travel_state.gd")
var passed:=0
var failed:=0
var previews:Array=[]
var body_selections:Array=[]
func check(ok:bool,label:String)->void:
 if ok:passed+=1
 else:failed+=1
 print("PASS " if ok else "FAIL ",label)
func rect_hits_polygon(rect:Rect2,poly:PackedVector2Array)->bool:
 var corners:=[rect.position,Vector2(rect.end.x,rect.position.y),rect.end,Vector2(rect.position.x,rect.end.y)]
 for point in corners:
  if Geometry2D.is_point_in_polygon(point,poly):return true
 for point in poly:
  if rect.has_point(point):return true
 for i in 4:
  for j in poly.size():
   if Geometry2D.segment_intersects_segment(corners[i],corners[(i+1)%4],poly[j],poly[(j+1)%poly.size()])!=null:return true
 return false
func _init()->void:call_deferred("run")
func run()->void:
 root.size=Vector2i(1280,720);root.content_scale_size=Vector2i(1280,720)
 var owner=TRAVEL.new();check(owner.configure("ship",4).get("ok",false),"real V4 owner configures")
 check(owner.apply_command({"contract_category":"singleplayer_space_travel","operation":"launch_to_orbit","payload":{"craft_id":"ship"},"request_id":"launch"},{"runtime_authorized":true}).get("ok",false),"real V4 ship launches")
 var canvas=CANVAS.new();root.add_child(canvas);canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 canvas.orbit_previewed.connect(func(id,marker):previews.append([id,marker]))
 canvas.body_selected.connect(func(id):body_selections.append(id))
 canvas.set_travel_snapshot(owner.get_snapshot())
 canvas.set_location_snapshot({"satellite_crash":{"available":true,"name":"Aschental"},"trade_outpost":{"available":true,"name":"Kestrel"},"polisa":{"available":true,"name":"Polisar"}})
 for n in 4:await process_frame
 check(canvas.get_orbit_definitions().size()==9,"canvas accepts all nine V4 orbits")
 var bodies:Dictionary=owner.get_snapshot().bodies
 for id in ["blankenstein","dyros","vada","tarin"]:
  check(String(bodies[id].get("surface_location_id",""))=="",id+" has no invented playable surface")
 var places:Dictionary=canvas.get("_locations")
 check(places.size()==3 and places.has_all(["satellite_crash","trade_outpost","polisa"]),"only provided real map locations are shown")
 var labels:Dictionary=canvas.get_location_labels()
 for id in ["satellite_crash","trade_outpost"]:
  check(labels.has(id) and labels[id].get("visible",false),id+" real location label is visible")
  if labels.has(id):
   var label:Dictionary=labels[id]
   check(Vector2(label.get("anchor",Vector2.INF)).distance_to(canvas.call("_location_anchor",id))<0.1,id+" label line targets real marker")
   check(not Rect2(label.get("rect",Rect2())).has_point(Vector2(label.get("anchor",Vector2.INF))),id+" label does not cover its marker")

 var mare_hex:PackedVector2Array=canvas.orbit_hex_polygon("planet_orbit")
 var neralis_hex:PackedVector2Array=canvas.orbit_hex_polygon("glut_1a_orbit")
 var gap:=INF
 if mare_hex.size()==6 and neralis_hex.size()==6:
  for i in 6:
   for j in 6:
    gap=minf(gap,mare_hex[i].distance_to(Geometry2D.get_closest_point_to_segment(mare_hex[i],neralis_hex[j],neralis_hex[(j+1)%6])))
    gap=minf(gap,neralis_hex[i].distance_to(Geometry2D.get_closest_point_to_segment(neralis_hex[i],mare_hex[j],mare_hex[(j+1)%6])))
 print("MARE_NERALIS_HEX_GAP_PX ",gap)
 check(mare_hex.size()==6 and neralis_hex.size()==6 and Geometry2D.intersect_polygons(mare_hex,neralis_hex).is_empty() and gap>=20.0,"Mare Nostrum and Neralis hexes have visible separation")
 for item:Array in [["planet_orbit",mare_hex],["glut_1a_orbit",neralis_hex]]:
  var poly:PackedVector2Array=item[1]
  check(poly.size()==6 and canvas.orbit_hex_at((poly[0]+poly[3])*0.5).get("orbit_id","")==item[0],String(item[0])+" remains separately selectable")
 var planet_pills:Array=canvas.get_body_pills().filter(func(x):return x.get("id","")=="planet")
 check(planet_pills.size()==1,"Mare Nostrum has its own body pill without invented maps")
 if planet_pills.size()==1:
  var pill:Dictionary=planet_pills[0];var polygon:PackedVector2Array=canvas.orbit_hex_polygon("planet_orbit")
  check(not rect_hits_polygon(pill.rect,polygon),"Mare pill does not overlap its hex")
  check(Vector2(pill.anchor).distance_to((polygon[0]+polygon[3])*0.5)<0.1,"Mare pill line targets its body hex")
 var polisa:Dictionary=labels.get("polisa",{})
 var station:PackedVector2Array=canvas.station_hex_polygon("polisa")
 check(polisa.get("visible",false) and station.size()==6 and Vector2(polisa.get("anchor",Vector2.INF)).distance_to((station[0]+station[3])*0.5)<0.1 and Vector2(polisa.get("anchor",Vector2.ZERO)).distance_to(Vector2(polisa.get("attach",Vector2.ZERO)))>1.0,"Polisar label has visible line to station point")
 var world=canvas.get("_world")
 var blankenstein: MeshInstance3D=world.get("_spheres")["blankenstein"]
 var sand: Color=blankenstein.material_override.get_shader_parameter("surface_color")
 check(sand.r>sand.g and sand.g>sand.b,"Blankenstein material represents warm desert terrain")
 check(canvas.get("_bodies")==bodies and owner.get_snapshot().bodies==bodies,"visual palette does not change catalog bodies")
 for id in ["moon","dyros","vada","tarin"]:
  check(float(world.get("_spheres")[id].scale.x)>=float(bodies[id].radius)*2.5,id+" body visibly enlarged")
 check(canvas.has_method("home_marker_label") and canvas.call("home_marker_label")=="Basis","V4 home uses short Basis label")

 for id in ["moon_orbit","dyros_orbit","vada_orbit","tarin_orbit","blankenstein_orbit"]:
  var poly:PackedVector2Array=canvas.orbit_hex_polygon(id)
  if poly.size()!=6:check(false,id+" hex exists");continue
  var center:Vector2=(poly[0]+poly[3])*0.5
  check(canvas.orbit_hex_at(center).get("orbit_id","")==id,id+" is selectable")
  var viewport:=Rect2(Vector2.ZERO,canvas.size)
  var visible:=true
  for corner in poly:
   if not viewport.has_point(corner):visible=false
  check(visible,id+" initial overview hex fits viewport")
  var event:=InputEventMouseButton.new();event.button_index=MOUSE_BUTTON_LEFT;event.pressed=true;event.position=center+(poly[0]-center)*0.7;event.global_position=event.position
  var before:=previews.size();var before_body:=body_selections.size();canvas.call("_gui_input",event)
  if id=="moon_orbit":check(body_selections.size()==before_body+1 and body_selections.back()=="moon" and previews.size()==before,"current home orbit selects body without redundant jump")
  else:check(previews.size()==before+1 and previews.back()==[id,"orbit_1"],id+" click previews exact orbit")
 canvas.zoom_at(canvas.size*0.5,2.0);await process_frame
 for id in ["moon_orbit","dyros_orbit","vada_orbit","tarin_orbit"]:
  var poly:PackedVector2Array=canvas.orbit_hex_polygon(id)
  if poly.size()!=6:check(false,id+" zoom hex exists");continue
  check(canvas.orbit_hex_at((poly[0]+poly[3])*0.5).get("orbit_id","")==id,id+" remains selectable when zoomed")
 canvas.zoom_to_body("planet",2.0,false);await process_frame
 canvas.get_location_labels()
 var zoom_pills:Array=canvas.get_body_pills().filter(func(x):return x.get("id","")=="planet")
 check(zoom_pills.size()==1 and not rect_hits_polygon(zoom_pills[0].rect,canvas.orbit_hex_polygon("planet_orbit")),"Mare pill remains outside hex when zoomed")
 canvas.zoom_to_body("glut_2",2.0,false);await process_frame
 var zoom_labels:Dictionary=canvas.get_location_labels();var zoom_polisa:Dictionary=zoom_labels.get("polisa",{})
 var zoom_station:PackedVector2Array=canvas.station_hex_polygon("polisa")
 check(zoom_polisa.get("visible",false) and zoom_station.size()==6 and Vector2(zoom_polisa.get("anchor",Vector2.INF)).distance_to((zoom_station[0]+zoom_station[3])*0.5)<0.1 and Vector2(zoom_polisa.get("anchor",Vector2.ZERO)).distance_to(Vector2(zoom_polisa.get("attach",Vector2.ZERO)))>1.0,"Polisar line remains bound to station when zoomed")
 var old=TRAVEL.new();old.configure("ship")
 var old_canvas=CANVAS.new();root.add_child(old_canvas);old_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 old_canvas.set_travel_snapshot(old.get_snapshot());await process_frame
 check(old_canvas.get_orbit_definitions().size()==5,"legacy V2 keeps five orbit markers")
 old_canvas.zoom_at(old_canvas.size*0.5,2.0);await process_frame
 var camera_before:Dictionary=old_canvas.get_camera_snapshot();var changed:Dictionary=old.get_snapshot();changed["revision"]=17
 old_canvas.set_travel_snapshot(changed);await process_frame
 var camera_after:Dictionary=old_canvas.get_camera_snapshot()
 check(camera_before.zoom==camera_after.zoom and camera_before.pan==camera_after.pan,"V2 ordinary snapshot preserves camera")
 old_canvas.queue_free();await process_frame
 canvas.queue_free();await process_frame
 print("V4_STAR_MAP %d/%d"%[passed,failed]);quit(1 if failed else 0)

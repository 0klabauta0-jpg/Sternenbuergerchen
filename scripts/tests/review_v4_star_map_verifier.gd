extends SceneTree
const CANVAS=preload("res://scripts/ui/star_map_canvas.gd")
const GRID=preload("res://scripts/core/strategic_hex_grid.gd")
const TRAVEL=preload("res://scripts/core/singleplayer_space_travel_state.gd")
var passed:=0
var failed:=0
var previews:Array=[]
var body_selections:Array=[]
var sites:Array=[]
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
func pointer_click(point: Vector2) -> void:
 for pressed in [true, false]:
  var event := InputEventMouseButton.new()
  event.button_index = MOUSE_BUTTON_LEFT
  event.position = point
  event.global_position = point
  event.pressed = pressed
  root.push_input(event,true)
func _init()->void:call_deferred("run")
func run()->void:
 root.size=Vector2i(1280,720);root.content_scale_size=Vector2i(1280,720)
 var owner=TRAVEL.new();check(owner.configure("ship",4).get("ok",false),"real V4 owner configures")
 check(owner.apply_command({"contract_category":"singleplayer_space_travel","operation":"launch_to_orbit","payload":{"craft_id":"ship"},"request_id":"launch"},{"runtime_authorized":true}).get("ok",false),"real V4 ship launches")
 var canvas=CANVAS.new();root.add_child(canvas);canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 canvas.orbit_previewed.connect(func(id,marker):previews.append([id,marker]))
 canvas.body_selected.connect(func(id):body_selections.append(id))
 canvas.location_selected.connect(func(id):sites.append(id))
 canvas.set_travel_snapshot(owner.get_snapshot())
 canvas.set_location_snapshot({"satellite_crash":{"available":true,"name":"Aschental"},"trade_outpost":{"available":true,"name":"Kestrel"},"polisa":{"available":true,"name":"Polisar"}})
 for n in 4:await process_frame
 check(canvas.get_orbit_definitions().size()==10,"canvas accepts all ten V4 orbits (incl. Truemmerguertel)")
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

 var body_pills: Array = canvas.get_body_pills()
 var missing_body_pills: Array = []
 var pill_overlaps: Array = []
 for orbit_id: String in canvas.get_orbit_definitions():
  var body_id: String = canvas.get_orbit_definitions()[orbit_id].body_id
  var pills: Array = body_pills.filter(func(pill): return pill.id == body_id)
  if pills.size() != 1:
   missing_body_pills.append(body_id)
  elif rect_hits_polygon(pills[0].rect, canvas.orbit_hex_polygon(orbit_id)):
   pill_overlaps.append(body_id)
 check(missing_body_pills.is_empty(),"every V4 planet and moon has one consistent pill: %s" % str(missing_body_pills))
 check(pill_overlaps.is_empty(),"V4 body pills stay outside their own hexes: %s" % str(pill_overlaps))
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

 canvas.set_view_rect(Rect2(472,82,490,622))
 canvas.set_location_snapshot({"satellite_crash":{"available":true,"name":"Aschental"},"trade_outpost":{"available":true,"name":"Kestrel"},"polisa":{"available":true,"name":"Polisa"}})
 canvas.show_overview(false)
 await process_frame
 var compact_ids: Array = canvas.get_orbit_definitions().keys()
 var compact_separate := true
 var collisions: Array = []
 for i in compact_ids.size():
  var first: PackedVector2Array = canvas.orbit_hex_polygon(compact_ids[i])
  for j in range(i+1, compact_ids.size()):
   var second: PackedVector2Array = canvas.orbit_hex_polygon(compact_ids[j])
   if not Geometry2D.intersect_polygons(first, second).is_empty():
    compact_separate = false
    collisions.append([compact_ids[i], compact_ids[j]])
 check(compact_separate, "compact framed overview keeps separate orbit hexes: %s" % str(collisions))
 check(canvas.get_location_labels().get("polisa", {}).get("text")=="Polisar","V4 station shows Polisar from the real catalog name")
 var vesper: PackedVector2Array = canvas.orbit_hex_polygon("glut_1b_orbit")
 var kestrel: Vector2 = canvas.call("_location_anchor","trade_outpost")
 check(Geometry2D.is_point_in_polygon(kestrel,vesper),"compact Kestrel point stays within the Vesper hex")
 var vesper_body: MeshInstance3D = world.get("_spheres")["glut_1b"]
 var body_radius_px: float = vesper_body.scale.x * canvas.call("_pixels_per_unit")
 check(kestrel.distance_to((vesper[0]+vesper[3])*0.5) < body_radius_px,"compact Kestrel point lies on the drawn body")

 var site_before := sites.size()
 pointer_click(kestrel)
 check(sites.size()==site_before+1 and sites.back()=="trade_outpost","compact Kestrel point selects its location via GUI input")
 var orbit_before := previews.size()
 pointer_click((vesper[0]+vesper[3])*0.5)
 check(previews.size()==orbit_before+1 and previews.back()==["glut_1b_orbit","orbit_1"],"compact Vesper center selects its orbit via GUI input")
 var station_button: Button = canvas.get("_location_buttons").polisa
 check(station_button.tooltip_text.begins_with("Polisar\n"),"compact station hover uses the same displayed name")
 var compact_locations: Dictionary = canvas.get("_locations").duplicate(true)
 compact_locations.polisa["available"] = false
 compact_locations.polisa["course_target"] = true
 canvas.set_location_snapshot(compact_locations)
 check(canvas.call("_get_tooltip",canvas.call("_location_anchor","polisa")).begins_with("Polisar\n"),"disabled station hover also shows Polisar")


 canvas.set_view_rect(Rect2(472,82,792,473))
 canvas.set_location_snapshot({
  "homebase":{"available":true,"name":"Heimathafen"},
  "satellite_crash":{"available":true,"name":"Aschental","goods":["jobs","gut_waren"]},
  "trade_outpost":{"available":true,"name":"Kestrel","goods":["jobs","gut_waren"]},
  "polisa":{"available":true,"name":"Polisa","goods":["jobs","gut_waren","treibstoff"]},
  "fortified_outpost":{"available":true,"name":"Windbruch"},
  "relay_ridge":{"available":true,"name":"Relaisgrat"},
  "distress_orbit":{"available":true,"name":"Fernwacht"}})
 canvas.show_overview(false)
 await process_frame

 var framed_sun: Vector2 = canvas.map_to_screen(GRID.pair(bodies.sun.position))
 var framed_mare: Vector2 = canvas.map_to_screen(GRID.pair(bodies.planet.position))
 var framed_blank: Vector2 = canvas.map_to_screen(GRID.pair(bodies.blankenstein.position))
 var plane_sun: Vector2 = canvas.display_point(GRID.pair(bodies.sun.position)) * GRID.EXTENT
 var plane_mare: Vector2 = canvas.display_point(GRID.pair(bodies.planet.position)) * GRID.EXTENT
 var outer_mare_moon_radius := 0.0
 for id in ["glut_1a", "glut_1b"]:
  var moon: Vector2 = canvas.display_point(GRID.pair(bodies[id].position)) * GRID.EXTENT
  outer_mare_moon_radius = maxf(outer_mare_moon_radius, plane_mare.distance_to(moon))
 check(plane_mare.distance_to(plane_sun) > outer_mare_moon_radius + float(bodies.sun.radius) + 7.0,
  "both Mare Nostrum moon rings clear the sun and its disc")
 var map_frame: Rect2 = canvas.get_view_rect()
 check(framed_sun.y > framed_mare.y + 100.0 and framed_blank.x > map_frame.position.x + map_frame.size.x * 0.70,
  "Börner sits low and Blankenstein reaches the right side")

 var plane_blank: Vector2 = canvas.display_point(GRID.pair(bodies.blankenstein.position)) * GRID.EXTENT
 var geometry: Dictionary = canvas.call("_orbit_geometry", plane_sun / GRID.EXTENT, plane_sun.distance_to(plane_blank))
 var outer_arc_is_cut := false
 var visible_geometry_is_inside: bool = not geometry.arcs.is_empty()
 for point: Vector2 in geometry.points:
  if not map_frame.has_point(point): outer_arc_is_cut = true
 for arc: PackedVector2Array in geometry.arcs:
  for point: Vector2 in arc:
   if not map_frame.grow(0.1).has_point(point): visible_geometry_is_inside = false
 check(outer_arc_is_cut and visible_geometry_is_inside, "visible outer orbit arcs stop at the free map area")

 var pill_rects: Array[Rect2] = []
 var below: Array = []
 for pill: Dictionary in canvas.get_body_pills():
  var hex: PackedVector2Array = canvas.orbit_hex_polygon(bodies[pill.id].orbit_id)
  if absf(pill.rect.get_center().x - pill.anchor.x) > 1.0 or pill.rect.position.y < hex[1].y + 4.0:
   below.append(pill.id)
  pill_rects.append(pill.rect)
 check(below.is_empty(), "V4 body names center below the hex tips: %s" % str(below))
 check(pill_rects.size() == 10, "1280 framed layout retains all ten uniform body pills")
 var framed_labels: Dictionary = canvas.get_location_labels()
 for id in ["satellite_crash", "trade_outpost", "polisa"]:
  var label: Dictionary = framed_labels.get(id, {})
  check(label.get("visible", false) and Vector2(label.anchor).distance_to(Vector2(label.attach)) <= 96.0,
   "1280 framed layout reads %s beside its map point" % id)
 for label: Dictionary in framed_labels.values():
  if label.get("visible", false): pill_rects.append(label.rect)
 var pill_collision := false
 for first in pill_rects.size():
  for second in range(first + 1, pill_rects.size()):
   if pill_rects[first].intersects(pill_rects[second]): pill_collision = true
 check(not pill_collision, "body and location names have disjoint rectangles")

 var round_trips := true
 for x in [-0.20, 0.32, 0.50, 0.61, 0.70, 0.836, 0.92, 1.30]:
  for y in [-0.32, 0.168, 0.35, 0.48, 0.56, 0.75, 1.11]:
   var point := Vector2(x, y)
   var hit: Vector2 = canvas.screen_to_map(canvas.map_to_screen(point))
   if hit.distance_to(point) > 0.0001: round_trips = false
 check(round_trips, "V4 projection round-trips both sides, the transition, and points outside the map")
 var zoom_cursor := map_frame.get_center() + Vector2(-135, 47)
 var cursor_data: Vector2 = canvas.screen_to_map(zoom_cursor)
 canvas.zoom_at(zoom_cursor, 1.65)
 var zoomed_data: Vector2 = canvas.screen_to_map(zoom_cursor)
 check(cursor_data.distance_to(zoomed_data) < 0.0001, "V4 zoom holds the projected point under the cursor")

 canvas.set_view_rect(Rect2(224, 126, 720, 266))
 canvas.show_overview(false)
 await process_frame
 var short_frame_pills: Array = canvas.get_body_pills()
 check(short_frame_pills.size() == 10, "960 layout keeps all ten body names")
 var overview_button: Button = canvas.get_node("RecenterMap")
 var covered_by_button := false
 for pill: Dictionary in short_frame_pills:
  if Rect2(pill.rect).intersects(overview_button.get_rect()): covered_by_button = true
 check(not covered_by_button, "960 layout keeps body names clear of the overview button")
 var short_frame_labels: Dictionary = canvas.get_location_labels()
 for id in ["satellite_crash", "trade_outpost", "polisa"]:
  var label: Dictionary = short_frame_labels.get(id, {})
  check(label.get("visible", false) and Vector2(label.anchor).distance_to(Vector2(label.attach)) <= 64.0,
   "960 layout keeps %s beside its map point" % id)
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

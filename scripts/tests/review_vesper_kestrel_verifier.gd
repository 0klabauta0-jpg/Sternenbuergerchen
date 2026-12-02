extends SceneTree
const CANVAS = preload("res://scripts/ui/star_map_canvas.gd")
var passed:=0
var failed:=0
var sites:Array=[]
var orbits:Array=[]
func _init(): call_deferred("run")
func check(ok:bool,label:String):
 if ok: passed+=1
 else: failed+=1
 print("PASS " if ok else "FAIL ",label)
func pointer(point:Vector2):
 var e:=InputEventMouseButton.new();e.button_index=MOUSE_BUTTON_LEFT;e.position=point;e.global_position=point;e.pressed=true;root.push_input(e,true)
 e=InputEventMouseButton.new();e.button_index=MOUSE_BUTTON_LEFT;e.position=point;e.global_position=point;e.pressed=false;root.push_input(e,true)
func run():
 root.size=Vector2i(1280,720);root.content_scale_size=Vector2i(1280,720)
 var data:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/singleplayer/star_system.json"))
 var canvas=CANVAS.new();root.add_child(canvas);canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 canvas.location_selected.connect(func(id):sites.append(id));canvas.orbit_previewed.connect(func(id,marker):orbits.append([id,marker]))
 canvas.set_travel_snapshot({"phase":"stopped","craft_id":"ship","position":[0.18,0.70],"orbits":data.orbits,"bodies":data.bodies})
 canvas.set_location_snapshot({"trade_outpost":{"available":true,"name":"Kestrel"}})
 for i in 5:await process_frame
 for zoom in [false,true]:
  if zoom: canvas.zoom_to_body("glut_1b",2.0,false);await process_frame
  var hex:PackedVector2Array=canvas.orbit_hex_polygon("glut_1b_orbit")
  var center:Vector2=(hex[0]+hex[3])*0.5
  var anchor:Vector2=canvas.call("_location_anchor","trade_outpost")
  var button:Button=canvas.get("_location_buttons").trade_outpost
  check(center.distance_to(anchor)>=18.0,"Kestrel liegt abgesetzt neben der sichtbaren Vesper-Mitte, zoom="+str(zoom))
  check(Geometry2D.is_point_in_polygon(anchor,hex),"Kestrel-Punkt bleibt im Vesper-OM-Hex")
  check(not button.get_global_rect().has_point(center),"Vesper-Mitte ist kein Kestrel-Button")
  var count:=sites.size();pointer(anchor);await process_frame
  check(sites.size()==count+1 and sites.back()=="trade_outpost","Kestrel-Punkt bleibt bedienbar")
  count=orbits.size();pointer(center);await process_frame
  check(orbits.size()==count+1 and orbits.back()[0]=="glut_1b_orbit","Vesper-Mitte waehlt alten Orbit")
 check(canvas.get("_bodies").glut_1b.position==data.bodies.glut_1b.position,"autoritative Vesper-Position unveraendert")
 canvas.queue_free();await process_frame
 print("VESPER_KESTREL %d/%d"%[passed,failed]);quit(1 if failed else 0)

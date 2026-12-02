extends SceneTree
const CANVAS=preload("res://scripts/ui/star_map_canvas.gd")
var passed:=0
var failed:=0
var previews:Array=[]
func _init(): call_deferred("run")
func check(ok:bool,label:String):
 if ok: passed+=1
 else: failed+=1
 print("PASS " if ok else "FAIL ",label)
func run():
 root.size=Vector2i(1280,720);root.content_scale_size=Vector2i(1280,720)
 var data:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/singleplayer/star_system.json"))
 var canvas=CANVAS.new();root.add_child(canvas);canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 canvas.orbit_previewed.connect(func(id,marker): previews.append([id,marker]))
 canvas.set_travel_snapshot({"phase":"stopped","craft_id":"ship","position":[0.18,0.70],"orbits":data.orbits,"bodies":data.bodies})
 for i in 5: await process_frame
 var world=canvas.get("_world")
 for pair in [["planet","planet_orbit"],["glut_1a","glut_1a_orbit"],["moon","moon_orbit"]]:
  var body:Dictionary=data.bodies[pair[0]];var node:Node3D=world.get("_spheres")[pair[0]]
  var polygon:PackedVector2Array=canvas.orbit_hex_polygon(pair[1]);var center:Vector2=(polygon[0]+polygon[3])*0.5
  check(node.scale.x>float(body.radius)*1.15,str(pair[0])+" wird visuell groesser dargestellt")
  check(center.distance_to(polygon[0])>=29.9,str(pair[0])+" hat groesseres Orbithex")
  check(String(canvas.orbit_hex_at(center).get("orbit_id",""))==String(pair[1]),str(pair[0])+" behaelt sein Orbitziel")
  var outer:Vector2=center+(polygon[0]-center)*0.82
  check(String(canvas.orbit_hex_at(outer).get("orbit_id",""))==String(pair[1]),str(pair[0])+" trifft auch im vergroesserten Randbereich")
  var event:=InputEventMouseButton.new();event.button_index=MOUSE_BUTTON_LEFT;event.pressed=true;event.position=center;event.global_position=center
  var before:=previews.size();canvas.call("_gui_input",event)
  check(previews.size()==before+1 and previews.back()[0]==pair[1],str(pair[0])+" sendet beim Klick dieselbe Orbitvorauswahl")
  check(float(Dictionary(canvas.get("_bodies")[pair[0]]).radius)==float(body.radius),str(pair[0])+" behaelt autoritativen Datenradius")
 canvas.queue_free();await process_frame
 print("ASTERHOLM_EXISTING_SIZE %d/%d"%[passed,failed]);quit(1 if failed else 0)

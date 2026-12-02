extends SceneTree
const CANVAS = preload("res://scripts/ui/star_map_canvas.gd")
var passed:=0
var failed:=0
var sites:Array=[]
var activated:Array=[]
var orbits:Array=[]
var crafts:Array=[]
func _init(): call_deferred("run")
func check(ok:bool,label:String):
 if ok: passed+=1
 else: failed+=1
 print("PASS " if ok else "FAIL ",label)
func pointer(point:Vector2, double:=false):
 var e:=InputEventMouseButton.new(); e.button_index=MOUSE_BUTTON_LEFT; e.position=point; e.global_position=point; e.pressed=true; e.double_click=double; root.push_input(e,true)
 e=InputEventMouseButton.new(); e.button_index=MOUSE_BUTTON_LEFT; e.position=point; e.global_position=point; e.pressed=false; root.push_input(e,true)
func center(p:PackedVector2Array)->Vector2: return (p[0]+p[3])*0.5
func GRID_POSITION(pair:Array)->Vector2: return Vector2(float(pair[0]),float(pair[1]))
func run():
 root.size=Vector2i(1280,720); root.content_scale_size=Vector2i(1280,720)
 var data:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/singleplayer/star_system.json"))
 var canvas=CANVAS.new(); root.add_child(canvas); canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 canvas.location_selected.connect(func(id): sites.append(id)); canvas.location_activated.connect(func(id): activated.append(id)); canvas.orbit_previewed.connect(func(id,marker): orbits.append([id,marker])); canvas.craft_selected.connect(func(id): crafts.append(id))
 canvas.set_travel_snapshot({"phase":"stopped","craft_id":"ship","position":[0.18,0.70],"orbits":data.orbits,"bodies":data.bodies})
 canvas.set_location_snapshot({"polisa":{"available":true,"name":"Polisa","selected":false}})
 for i in 5: await process_frame
 if not canvas.has_method("station_hex_polygon"):
  check(false,"Polisa besitzt eigenes angedocktes Stationshex"); canvas.queue_free(); await process_frame; quit(1); return
 var small:PackedVector2Array=canvas.station_hex_polygon("polisa")
 var large:PackedVector2Array=canvas.orbit_hex_polygon("polisa_orbit")
 check(small.size()==6 and large.size()==6,"Station und Planet haben je ein Hex")
 var sc:=center(small); var lc:=center(large)
 check(sc.x>lc.x and absf(sc.y-lc.y)<0.01 and not Geometry2D.is_point_in_polygon(sc,large),"Stationshex sitzt rechts ausserhalb des Planeten")
 check(sc.distance_to(canvas.call("_location_anchor","polisa"))<0.01,"Polisa-Punkt liegt in Stationshex")
 var label:Dictionary=canvas.get_location_labels().get("polisa",{})
 check(bool(label.get("visible",false)) and Rect2(label.rect).position.x >= small[0].x and Vector2(label.anchor).distance_to(sc)<0.1 and Vector2(label.attach).distance_to(sc)>1.0,"Polisa-Beschriftung rechts mit Verbindung zum Stationspunkt")
 var world=canvas.get("_world"); var mesh:Node3D=world.get("_spheres").polisa
 var camera:Camera3D=world.get("_camera")
 check(Geometry2D.is_point_in_polygon(camera.unproject_position(mesh.global_position),small),"native Stationsdarstellung liegt im selben Feld")
 check(world.get("_body_points").polisa==GRID_POSITION(data.bodies.polisa.position),"autoritative Datenposition bleibt unveraendert")
 var button:Button=canvas.get("_location_buttons").polisa
 check(button.get_global_rect().has_point(sc) and button._has_point(sc-button.global_position),"Stationshex nutzt echten Button-Hitbereich")
 check(not button._has_point(Vector2(0,0)),"rechteckige Ecke ausserhalb des Hex ist kein Treffer")
 pointer(sc); await process_frame
 check(sites==["polisa"] and orbits.is_empty(),"echter Klick waehlt Polisa statt Planetenorbit")
 pointer(lc); await process_frame
 check(orbits.size()==1 and orbits[0][0]=="polisa_orbit" and sites.size()==1,"Planetenklick behaelt sein Orbitziel")
 var overlap_map:Vector2=canvas.screen_to_map(sc)
 canvas.set_travel_snapshot({"phase":"orbit","craft_id":"ship","position":[overlap_map.x,overlap_map.y],"orbits":data.orbits,"bodies":data.bodies})
 canvas.set("_ship_display",{"ship":overlap_map}); await process_frame
 pointer(sc); await process_frame
 check(crafts==["ship"] and sites.size()==1,"ueberlappendes Schiff behaelt Klickvorrang")
 canvas.set_travel_snapshot({"phase":"stopped","craft_id":"ship","position":[0.18,0.70],"orbits":data.orbits,"bodies":data.bodies}); await process_frame
 check("Polisa" in button.tooltip_text, "Stations-Hover benennt Polisa")
 canvas.set_location_snapshot({"polisa":{"available":false,"course_target":true,"name":"Polisa"}}); await process_frame
 check(canvas.course_site_at(sc)=="polisa" and "Doppelklick" in canvas.call("_get_tooltip",sc),"fernes gesperrtes Polisa zeigt bestehenden Kurshinweis")
 pointer(sc,true); await process_frame
 check(activated==["polisa"],"Doppelklick auf gesperrtes Stationshex aktiviert den bestehenden Kursweg")
 canvas.set_location_snapshot({"polisa":{"available":true,"name":"Polisa","selected":false}}); canvas.show_overview(false); await process_frame
 sc=center(canvas.station_hex_polygon("polisa"))
 var old_center:=sc; canvas.pan_by(Vector2(90,40)); await process_frame
 check(center(canvas.station_hex_polygon("polisa")).distance_to(old_center+Vector2(90,40))<0.1,"Stationshex folgt Kameraschwenk")
 canvas.zoom_at(Vector2(640,360),3.0); await process_frame
 small=canvas.station_hex_polygon("polisa"); large=canvas.orbit_hex_polygon("polisa_orbit"); sc=center(small); lc=center(large)
 check(not Geometry2D.is_point_in_polygon(sc,large) and sc.distance_to(canvas.call("_location_anchor","polisa"))<0.1,"Stationshex bleibt nach Zoom separat")
 check(Geometry2D.is_point_in_polygon(camera.unproject_position(mesh.global_position),small),"native Stationsdarstellung folgt Zoom und Schwenk")
 label=canvas.get_location_labels().get("polisa",{})
 check(bool(label.get("visible",false)) and Rect2(label.rect).position.x >= small[0].x and Vector2(label.anchor).distance_to(sc)<0.1,"Polisa-Beschriftung bleibt auch im Zoom rechts")
 canvas.set_location_snapshot({}); await process_frame
 var original_plane:Vector2=world.shown_plane(world.get("_body_points").polisa)
 check(canvas.station_hex_polygon("polisa").is_empty() and Vector2(mesh.position.x,mesh.position.z).distance_to(original_plane)<0.01,"ohne Ortseintrag wird visuelle Ueberlagerung sauber entfernt")
 canvas.queue_free(); await process_frame
 print("POLISA_STATION_HEX %d/%d"%[passed,failed]); quit(1 if failed else 0)

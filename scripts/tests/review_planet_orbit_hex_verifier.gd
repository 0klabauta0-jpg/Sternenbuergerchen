extends SceneTree
const CANVAS = preload("res://scripts/ui/star_map_canvas.gd")
const GRID = preload("res://scripts/core/strategic_hex_grid.gd")
var passed:=0
var failed:=0
var previews: Array=[]
var bodies: Array=[]
var crafts: Array=[]
func _init() -> void: call_deferred("run")
func check(ok:bool,label:String) -> void:
	if ok: passed+=1
	else: failed+=1
	print("PASS " if ok else "FAIL ",label)
func click(canvas:Control, point:Vector2, button:int=MOUSE_BUTTON_LEFT, double:bool=false) -> void:
	var event:=InputEventMouseButton.new(); event.button_index=button; event.pressed=true; event.double_click=double; event.position=point; event.global_position=point
	if button==MOUSE_BUTTON_RIGHT:
		canvas.call("_input",event)
		event.pressed=false
		canvas.call("_input",event)
	else: canvas.call("_gui_input",event)
func run() -> void:
	root.size=Vector2i(1280,720); root.content_scale_size=Vector2i(1280,720)
	var definitions: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/singleplayer/star_system.json"))
	var canvas=CANVAS.new(); root.add_child(canvas); canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	canvas.orbit_previewed.connect(func(orbit,marker): previews.append([orbit,marker]))
	canvas.body_selected.connect(func(body): bodies.append(body))
	canvas.craft_selected.connect(func(craft): crafts.append(craft))
	canvas.set_travel_snapshot({"phase":"stopped","craft_id":"ship","position":[0.18,0.70],"orbits":definitions.orbits,"bodies":definitions.bodies})
	for frame in 4: await process_frame
	var tested:=0
	var old_points:=0
	for orbit_id in definitions.orbits:
		var orbit: Dictionary=definitions.orbits[orbit_id]
		var polygon: PackedVector2Array=canvas.orbit_hex_polygon(String(orbit_id))
		if polygon.is_empty(): continue
		var point: Vector2=(polygon[0]+polygon[3])*0.5
		var target: Dictionary=canvas.orbit_marker_at(point)
		check(String(target.get("orbit_id",""))==String(orbit_id), "grosses Hex trifft Orbit %s"%orbit_id)
		var old_cell:Vector2i=GRID.cell_from_record(orbit.markers[0]); var old_point:Vector2=canvas.map_to_screen(GRID.normalized(old_cell))
		if canvas.orbit_hex_at(old_point).is_empty():
			check(canvas.orbit_marker_at(old_point).is_empty(),"alter separater OM-Punkt ist kein Trefferziel %s"%orbit_id); old_points+=1
		tested+=1
	check(tested>=3 and old_points>=1,"mehrere Koerper und separater Altpunkt abgedeckt")
	var planet:PackedVector2Array=canvas.orbit_hex_polygon("planet_orbit")
	var point:Vector2=(planet[0]+planet[3])*0.5
	var expected:Dictionary=canvas.orbit_hex_at(point)
	var before:=previews.size(); click(canvas,point)
	check(previews.size()==before+1 and previews.back()==[expected.orbit_id,expected.marker_id] and not bodies.is_empty(),"Linksklick auf grosses Hex waehlt Koerper und bisheriges Orbitziel")
	before=previews.size(); click(canvas,point,MOUSE_BUTTON_RIGHT)
	check(previews.size()==before+1 and previews.back()==[expected.orbit_id,expected.marker_id],"Rechtsklick auf grosses Hex merkt dasselbe Orbitziel vor")
	before=previews.size()
	var press:=InputEventMouseButton.new(); press.button_index=MOUSE_BUTTON_RIGHT; press.pressed=true; press.position=point; press.global_position=point
	canvas.call("_input",press)
	var move:=InputEventMouseMotion.new(); move.position=point+Vector2(35,0); move.global_position=move.position
	canvas.call("_input",move)
	press.pressed=false; press.position=move.position; press.global_position=move.position; canvas.call("_input",press)
	check(previews.size()==before and Vector2(canvas.get("_camera_pan")).length()>1.0,"Rechtsziehen ueber dem Koerper verschiebt Karte ohne Vorauswahl")
	canvas.reset_camera(); await process_frame
	var ship_state: Dictionary={"phase":"orbit","craft_id":"ship","position":definitions.bodies.planet.position,"orbits":definitions.orbits,"bodies":definitions.bodies}
	canvas.set_travel_snapshot(ship_state)
	canvas.set("_ship_display", {"ship":GRID.pair(definitions.bodies.planet.position)})
	await process_frame
	var marks: Array=canvas.get_ship_marks()
	if not marks.is_empty():
		var ship_point: Vector2=canvas.map_to_screen(GRID.pair(definitions.bodies.planet.position))
		before=previews.size(); var craft_before:=crafts.size(); click(canvas,ship_point)
		check(not canvas.orbit_hex_at(ship_point).is_empty() and crafts.size()==craft_before+1 and previews.size()==before,"ueberlappende Schiffsmarke behaelt Vorrang vor Koerper-Hex")
	else: check(false,"Schiffsmarke fuer Ueberlappungsprobe vorhanden")
	var blocked: Dictionary={"phase":"grounded","craft_id":"ship","position":[0.18,0.70],"orbits":definitions.orbits,"bodies":definitions.bodies}
	canvas.set_travel_snapshot(blocked); await process_frame
	var polisa: PackedVector2Array=canvas.orbit_hex_polygon("polisa_orbit")
	var blocked_point: Vector2=(polisa[0]+polisa[3])*0.5
	before=previews.size(); var body_before:=bodies.size(); click(canvas,blocked_point)
	check(previews.size()==before and bodies.size()==body_before+1,"gesperrter Orbit waehlt nur den Koerper und startet keine Vorauswahl")
	canvas.set_travel_snapshot({"phase":"stopped","craft_id":"ship","position":[0.18,0.70],"orbits":definitions.orbits,"bodies":definitions.bodies})
	canvas.show_overview(false); await process_frame
	polisa=canvas.orbit_hex_polygon("polisa_orbit"); var double_point:Vector2=(polisa[0]+polisa[3])*0.5
	var old_zoom:float=canvas.get("_camera_zoom"); before=previews.size(); click(canvas,double_point,MOUSE_BUTTON_LEFT,true)
	for frame in 20: await process_frame
	check(float(canvas.get("_camera_zoom"))>old_zoom and previews.size()==before,"Doppelklick zoomt den Koerper ohne zusaetzliche Reisevorauswahl")
	canvas.queue_free(); await process_frame
	print("REVIEW_PLANET_ORBIT_HEX passed=%d failed=%d"%[passed,failed]); quit(1 if failed else 0)

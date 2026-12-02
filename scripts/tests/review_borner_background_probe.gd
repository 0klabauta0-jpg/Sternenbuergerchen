extends SceneTree
const CANVAS = preload("res://scripts/ui/star_map_canvas.gd")
const GRID = preload("res://scripts/core/strategic_hex_grid.gd")
func _init() -> void: call_deferred("run")
func capture(path:String) -> bool:
	await process_frame
	RenderingServer.force_draw()
	return root.get_texture().get_image().save_png(path)==OK
func run() -> void:
	root.size=Vector2i(1280,720); root.content_scale_size=Vector2i(1280,720)
	UiMotion.set_reduced(true)
	var def:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/singleplayer/star_system.json"))
	var canvas=CANVAS.new(); root.add_child(canvas); canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	canvas.set_travel_snapshot({"phase":"stopped","craft_id":"ship","position":[0.18,0.70],"orbits":def.orbits,"bodies":def.bodies})
	canvas.set_location_snapshot({"satellite_crash":{"available":true,"name":"Aschental","selected":true},"trade_outpost":{"available":false,"name":"Kestrel"}})
	for frame in 20: await process_frame
	if OS.get_environment("SB_BG_ZOOM")=="1": canvas.zoom_to_location("satellite_crash",4.0,false)
	if OS.get_environment("SB_BG_ZOOM")=="min": canvas.zoom_at(Vector2(640,360),0.55)
	for frame in 5: await process_frame
	canvas.set_process(false); canvas.queue_redraw()
	var texture:Texture2D=canvas.get_background_texture()
	var rect:Rect2=canvas.get_background_rect()
	var sun:Vector2=canvas.map_to_screen(GRID.pair(def.bodies.sun.position))
	var base:=OS.get_environment("SB_BG_OUTPUT")
	if texture==null or base.is_empty() or not await capture(base+"_shown.png"): push_error("background capture failed"); quit(1); return
	canvas.set("_background_texture",null); canvas.set("_background_tried",true); canvas.queue_redraw()
	if not await capture(base+"_hidden.png"): push_error("hidden capture failed"); quit(1); return
	print("BORNER_BACKGROUND_PROBE ",JSON.stringify({"sun_x":sun.x,"sun_y":sun.y,"rect_x":rect.position.x,"rect_y":rect.position.y,"rect_w":rect.size.x,"rect_h":rect.size.y,"texture_width":texture.get_width(),"texture_height":texture.get_height(),"zoom":float(canvas.get("_camera_zoom")),"opacity":float(canvas.BACKGROUND_OPACITY),"viewport":str(root.size)}))
	canvas.queue_free(); await process_frame; quit(0)

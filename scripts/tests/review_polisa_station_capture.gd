extends SceneTree
const CANVAS = preload("res://scripts/ui/star_map_canvas.gd")
func _init(): call_deferred("run")
func run():
 root.size=Vector2i(1280,720); root.content_scale_size=Vector2i(1280,720); UiMotion.set_reduced(true)
 var data:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/singleplayer/star_system.json"))
 var canvas=CANVAS.new(); root.add_child(canvas); canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 canvas.set_travel_snapshot({"phase":"stopped","craft_id":"ship","position":[0.18,0.70],"orbits":data.orbits,"bodies":data.bodies})
 canvas.set_location_snapshot({"polisa":{"available":true,"name":"Polisa","selected":true},"satellite_crash":{"available":true,"name":"Aschental"},"trade_outpost":{"available":false,"name":"Kestrel"}})
 for i in 20: await process_frame
 if OS.get_environment("SB_POLISA_ZOOM")=="1": canvas.zoom_to_body("glut_2",4.0,false)
 for i in 6: await process_frame
 RenderingServer.force_draw()
 var path:=OS.get_environment("SB_POLISA_OUTPUT")
 var err:=root.get_texture().get_image().save_png(path)
 print("POLISA_CAPTURE ",path," err=",err," station=",canvas.station_hex_polygon("polisa"))
 canvas.queue_free(); await process_frame; quit(0 if err==OK else 1)

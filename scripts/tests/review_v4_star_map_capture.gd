extends SceneTree
const CANVAS=preload("res://scripts/ui/star_map_canvas.gd")
const TRAVEL=preload("res://scripts/core/singleplayer_space_travel_state.gd")
func _init()->void:call_deferred("run")
func run()->void:
 root.size=Vector2i(1280,720);root.content_scale_size=Vector2i(1280,720)
 var owner=TRAVEL.new();owner.configure("ship",4)
 var canvas=CANVAS.new();root.add_child(canvas);canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 canvas.set_travel_snapshot(owner.get_snapshot())
 canvas.set_location_snapshot({"satellite_crash":{"available":true,"name":"Aschental"},"trade_outpost":{"available":true,"name":"Kestrel"},"polisa":{"available":true,"name":"Polisar"}})
 for n in 30:await process_frame
 var focus:=OS.get_environment("SB_V4_FOCUS")
 if OS.get_environment("SB_V4_ZOOM")=="1":
  canvas.zoom_to_body(focus if not focus.is_empty() else "glut_1b",2.0,false)
  for n in 8:await process_frame
 var image:Image=root.get_texture().get_image();var filename:="sb_v4_product_canvas.png"
 if OS.get_environment("SB_V4_ZOOM")=="1":filename="sb_v4_product_canvas_polisar.png" if focus=="glut_2" else "sb_v4_product_canvas_zoom.png"
 var path:=OS.get_environment("TEMP").path_join(filename)
 var err:=image.save_png(path);print("V4_CANVAS_IMAGE ",path," ",err)
 canvas.queue_free();await process_frame;quit(0 if err==OK else 1)

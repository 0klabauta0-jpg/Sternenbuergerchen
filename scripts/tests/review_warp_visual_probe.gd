extends SceneTree
const CANVAS = preload("res://scripts/ui/star_map_canvas.gd")
const TRAVEL = preload("res://scripts/core/singleplayer_space_travel_state.gd")
var travel: RefCounted
var sequence := 0
func _init() -> void: call_deferred("run")
func command(operation: String, payload: Dictionary = {}) -> Dictionary:
	sequence += 1
	payload = payload.duplicate(true); payload["craft_id"] = "ship"
	return travel.apply_command({"contract_category":"singleplayer_space_travel","operation":operation,"payload":payload,"request_id":"warp-visual:%d" % sequence},{"runtime_authorized":true})
func run() -> void:
	root.size = Vector2i(1280,720)
	UiMotion.set_reduced(OS.get_environment("WARP_REDUCED") == "1")
	travel = TRAVEL.new()
	if not travel.configure("ship").get("ok",false) or not command("launch_to_orbit").get("ok",false) or not command("start_quantum",{"target_orbit_id":"glut_1a_orbit"}).get("ok",false): quit(1); return
	var snapshot: Dictionary = travel.get_snapshot()
	snapshot["progress"] = 0.5
	var canvas = CANVAS.new(); root.add_child(canvas)
	canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	canvas.set_travel_snapshot(snapshot)
	canvas.set_location_snapshot({"satellite_crash":{"available":true,"name":"Aschental","selected":true}})
	if OS.get_environment("WARP_ZOOM") == "1":
		var bubbles: Array = canvas.get_warp_bubbles()
		if not bubbles.is_empty(): canvas.zoom_at(bubbles[0].ship, 3.0)
	for frame in 30: await process_frame
	canvas.set_process(false); canvas.queue_redraw(); await process_frame
	RenderingServer.force_draw()
	var image := root.get_texture().get_image()
	var path := OS.get_environment("WARP_IMAGE_PATH")
	var bubbles: Array = canvas.get_warp_bubbles()
	print("WARP_VISUAL reduced=",UiMotion.is_reduced()," bubbles=",bubbles.size()," progress=",bubbles[0].progress if not bubbles.is_empty() else -1)
	if bubbles.is_empty() or path.is_empty() or image.save_png(path) != OK: quit(1); return
	canvas.queue_free(); await process_frame; quit(0)

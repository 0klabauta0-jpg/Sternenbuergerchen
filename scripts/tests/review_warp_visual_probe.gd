extends SceneTree
## Native Bildprobe fuer den Warp am Schiff (nicht headless starten). Umgebungsvariablen:
## WARP_IMAGE_PATH (Pflicht, PNG; bei WARP_FRAMES > 1 wird _NN vor .png eingefuegt), WARP_PROGRESS (Standard 0.5),
## WARP_REDUCED=1, WARP_ZOOM=1 (3x auf das Schiff), WARP_ARRIVAL=1 (Ankunftsblitz nach Sprungende),
## WARP_FRAMES / WARP_FRAME_MS (Bildfolge fuer die Bewegung).
const CANVAS = preload("res://scripts/ui/star_map_canvas.gd")
const TRAVEL = preload("res://scripts/core/singleplayer_space_travel_state.gd")
var travel: RefCounted
var sequence := 0
func _init() -> void: call_deferred("run")
func command(operation: String, payload: Dictionary = {}) -> Dictionary:
	sequence += 1
	payload = payload.duplicate(true); payload["craft_id"] = "ship"
	return travel.apply_command({"contract_category":"singleplayer_space_travel","operation":operation,"payload":payload,"request_id":"warp-visual:%d" % sequence},{"runtime_authorized":true})
func env_float(name: String, fallback: float) -> float:
	var text := OS.get_environment(name)
	return float(text) if text.is_valid_float() else fallback
func save_frame(path: String) -> bool:
	RenderingServer.force_draw()
	var image := root.get_texture().get_image()
	return image != null and image.save_png(path) == OK
func run() -> void:
	root.size = Vector2i(1280,720)
	UiMotion.set_reduced(OS.get_environment("WARP_REDUCED") == "1")
	travel = TRAVEL.new()
	if not travel.configure("ship").get("ok",false) or not command("launch_to_orbit").get("ok",false) or not command("start_quantum",{"target_orbit_id":"glut_1a_orbit"}).get("ok",false): quit(1); return
	# Reise wirklich bis zum Fortschritt vorspulen, damit das Schiff auf der Route steht (nicht am Startort unter Schildern).
	var wanted := env_float("WARP_PROGRESS", 0.5)
	var duration := float(travel.get_quantum_progress().get("duration_seconds", 0.0))
	if duration > 0.0 and wanted > 0.0 and wanted < 1.0 and not command("advance", {"delta_seconds": duration * wanted}).get("ok", false): quit(1); return
	var snapshot: Dictionary = travel.get_snapshot()
	snapshot["progress"] = wanted
	var canvas = CANVAS.new(); root.add_child(canvas)
	canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	canvas.set_travel_snapshot(snapshot)
	canvas.set_location_snapshot({"satellite_crash":{"available":true,"name":"Aschental","selected":true}})
	if OS.get_environment("WARP_ZOOM") == "1":
		var bubbles: Array = canvas.get_warp_bubbles()
		if not bubbles.is_empty(): canvas.zoom_at(bubbles[0].ship, 3.0)
	for frame in 30: await process_frame
	var arrival := OS.get_environment("WARP_ARRIVAL") == "1"
	if arrival:
		var landed := snapshot.duplicate(true)
		landed["phase"] = "orbit"
		canvas.set_travel_snapshot(landed)
		await process_frame
	var path := OS.get_environment("WARP_IMAGE_PATH")
	var frames := maxi(1, int(env_float("WARP_FRAMES", 1.0)))
	var step_ms := int(env_float("WARP_FRAME_MS", 80.0))
	var bubbles: Array = canvas.get_warp_bubbles()
	var flash: Dictionary = canvas.get_warp_flash()
	print("WARP_VISUAL reduced=",UiMotion.is_reduced()," bubbles=",bubbles.size()," stage=",bubbles[0].stage if not bubbles.is_empty() else "-"," progress=",bubbles[0].progress if not bubbles.is_empty() else -1," flash=",flash.get("active", false)," ship=",bubbles[0].ship if not bubbles.is_empty() else flash.get("center", Vector2.ZERO))
	if path.is_empty() or (bubbles.is_empty() and not arrival) or (arrival and not UiMotion.is_reduced() and not bool(flash.get("active", false))): quit(1); return
	if frames == 1:
		if not arrival: canvas.set_process(false)
		canvas.queue_redraw(); await process_frame
		if not save_frame(path): quit(1); return
		var saved: Array = canvas.get_warp_bubbles()
		print("WARP_SAVED ship=", saved[0].ship if not saved.is_empty() else canvas.get_warp_flash().get("center", Vector2.ZERO))
	else:
		for index in frames:
			var started := Time.get_ticks_msec()
			canvas.queue_redraw(); await process_frame
			if not save_frame(path.replace(".png", "_%02d.png" % index)): quit(1); return
			while Time.get_ticks_msec() - started < step_ms: await process_frame
	canvas.queue_free(); await process_frame; quit(0)

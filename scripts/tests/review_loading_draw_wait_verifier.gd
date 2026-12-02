extends SceneTree

class ProbeService extends "res://scripts/ui/scene_loading_service.gd":
	var recorded := false
	func ladezeit(_label: String) -> void:
		recorded = true

var finished := false
var drawn := false

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var service := ProbeService.new()
	root.add_child(service)
	RenderingServer.frame_post_draw.connect(func(): drawn = true)
	_wait(service)
	await create_timer(3.0).timeout
	var headless := DisplayServer.get_name() == "headless"
	var ok := finished and (not service.recorded if headless else service.recorded and drawn)
	print("LOADING_DRAW_WAIT headless=", headless, " finished=", finished, " recorded=", service.recorded, " drawn=", drawn)
	service.queue_free()
	await process_frame
	quit(0 if ok else 1)

func _wait(service: ProbeService) -> void:
	await service.ladezeit_after_next_draw("probe")
	finished = true

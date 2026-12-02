extends SceneTree
## Isolates loading the actual terrain shader from mission/worker teardown.
func _init() -> void: call_deferred("_run")
func _run() -> void:
	var shader = load("res://shaders/terrain/frontier_ground.gdshader")
	if shader == null: quit(1); return
	shader = null
	await process_frame
	print("REVIEW_GROUND_SHADER_TEARDOWN loaded")
	quit(0)

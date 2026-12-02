extends SceneTree
const CANVAS = preload("res://scripts/ui/star_map_canvas.gd")
var failures := 0
func _init() -> void: call_deferred("run")
func check(ok: bool, label: String) -> void:
	if not ok: failures += 1
	print("PASS " if ok else "FAIL ", label)
func run() -> void:
	var canvas = CANVAS.new()
	var ship := Vector2(30, 20)
	var right: PackedVector2Array = canvas.call("_warp_wake_polygon", ship, Vector2.RIGHT, 40.0)
	var down: PackedVector2Array = canvas.call("_warp_wake_polygon", ship, Vector2.DOWN, 40.0)
	check(right.size() == 25 and down.size() == 25, "bounded tapered geometry")
	check(right[0].x > ship.x and right[12].x < ship.x, "nose points forward and wake trails ship")
	var rotated := true
	for index in right.size():
		var relative: Vector2 = right[index] - ship
		rotated = rotated and down[index].is_equal_approx(ship + Vector2(-relative.y, relative.x))
	check(rotated, "geometry rotates exactly with flight direction")
	check(right == PackedVector2Array(canvas.call("_warp_wake_polygon", ship, Vector2.RIGHT, 40.0)), "still geometry is deterministic")
	var moving_a: PackedVector2Array = canvas.call("_warp_stream_segment", ship, Vector2.RIGHT, 40.0, 0, 0.0, true)
	var moving_b: PackedVector2Array = canvas.call("_warp_stream_segment", ship, Vector2.RIGHT, 40.0, 0, 0.5, true)
	var still_a: PackedVector2Array = canvas.call("_warp_stream_segment", ship, Vector2.RIGHT, 40.0, 0, 0.0, false)
	var still_b: PackedVector2Array = canvas.call("_warp_stream_segment", ship, Vector2.RIGHT, 40.0, 0, 0.5, false)
	check(moving_a != moving_b, "animated streams move over time")
	check(still_a == still_b, "reduced motion is independent of time")
	canvas.free()
	print("WARP_WAKE failures=", failures)
	quit(1 if failures else 0)

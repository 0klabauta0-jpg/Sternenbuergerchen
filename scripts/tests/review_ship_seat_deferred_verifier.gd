extends SceneTree
const PANEL = preload("res://scripts/ui/components/ship_detail_panel.gd")

func _init() -> void: call_deferred("_run")

func _run() -> void:
	var panel = PANEL.new()
	root.add_child(panel)
	var seat := Control.new()
	panel.add_child(seat)
	panel._snap_in.call_deferred(seat)
	seat.free()
	await process_frame
	await process_frame
	var live := Control.new()
	panel.add_child(live)
	panel._snap_in.call_deferred(live)
	await process_frame
	await process_frame
	var ok := is_instance_valid(live) and live.is_inside_tree()
	panel.free()
	print("REVIEW_SHIP_SEAT_DEFERRED ", "PASS" if ok else "FAIL")
	quit(0 if ok else 1)

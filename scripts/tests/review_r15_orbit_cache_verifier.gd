extends SceneTree
const CANVAS = preload("res://scripts/ui/star_map_canvas.gd")
const GRID = preload("res://scripts/core/strategic_hex_grid.gd")
var passed := 0
var failed := 0
func _init() -> void: call_deferred("run")
func check(value: bool, label: String) -> void:
	if value: passed += 1
	else: failed += 1
	print("PASS " if value else "FAIL ", label)
func reference(canvas: Control, center: Vector2, radius: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in range(193):
		var angle := TAU * float(i) / 192.0
		points.append(canvas.call("_shown_to_screen", center + Vector2.from_angle(angle) * radius / GRID.EXTENT))
	return points
func run() -> void:
	var canvas = CANVAS.new()
	canvas.size = Vector2(1280,720)
	root.add_child(canvas)
	await process_frame
	if not canvas.has_method("_orbit_geometry_points"):
		check(false, "Bahngeometrie bietet vergleichbaren Cachezugriff")
		canvas.free(); print("REVIEW_R15_ORBIT_CACHE passed=%d failed=%d" % [passed, failed]); quit(1); return
	var center := Vector2(0.35,0.42)
	var radius := 125.0
	var first: PackedVector2Array = canvas.call("_orbit_geometry_points", center, radius)
	check(first == reference(canvas,center,radius), "Bahn entspricht unveraenderter Referenz Punkt fuer Punkt")
	var builds: int = canvas.get("_orbit_geometry_build_count")
	check(PackedVector2Array(canvas.call("_orbit_geometry_points",center,radius)) == first and int(canvas.get("_orbit_geometry_build_count")) == builds, "unveraenderte Bahn wird wiederverwendet")
	canvas.set("_camera_pan", Vector2(23,-11))
	check(PackedVector2Array(canvas.call("_orbit_geometry_points",center,radius)) == reference(canvas,center,radius) and int(canvas.get("_orbit_geometry_build_count")) == builds + 1, "Verschieben erneuert die exakten Punkte")
	builds += 1
	canvas.set("_camera_zoom", 2.0)
	check(PackedVector2Array(canvas.call("_orbit_geometry_points",center,radius)) == reference(canvas,center,radius) and int(canvas.get("_orbit_geometry_build_count")) == builds + 1, "Zoom erneuert die exakten Punkte")
	builds += 1
	canvas.size = Vector2(1024,600)
	check(PackedVector2Array(canvas.call("_orbit_geometry_points",center,radius)) == reference(canvas,center,radius) and int(canvas.get("_orbit_geometry_build_count")) == builds + 1, "Fenstergroesse erneuert die exakten Punkte")
	builds += 1
	var moved := center + Vector2(0.03,0.01)
	check(PackedVector2Array(canvas.call("_orbit_geometry_points",moved,radius)) == reference(canvas,moved,radius) and int(canvas.get("_orbit_geometry_build_count")) == builds + 1, "geanderte Bahnmitte erneuert die Punkte")
	builds += 1
	check(PackedVector2Array(canvas.call("_orbit_geometry_points",moved,radius + 5.0)) == reference(canvas,moved,radius + 5.0) and int(canvas.get("_orbit_geometry_build_count")) == builds + 1, "geaenderter Bahnradius erneuert die Punkte")
	for i in 100: canvas.call("_orbit_geometry_points",Vector2(float(i),0),radius)
	check(Array(canvas.get("_orbit_geometry_cache")).size() <= 64, "Bahncache bleibt begrenzt")
	canvas.free()
	print("REVIEW_R15_ORBIT_CACHE passed=%d failed=%d" % [passed, failed]); quit(1 if failed else 0)

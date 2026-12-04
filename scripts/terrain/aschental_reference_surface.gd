extends RefCounted
## The restored reference is a visual surface over already published hex cells.
## All movement admission, collision, elevation steps and cover stay in MapData.

const SAMPLE_COUNT := 1641
const SAMPLE_ORIGIN := Vector2(-205.0, -205.0)
const SAMPLE_SPACING := 0.25
const REFERENCE_FOCUS := Vector3(-0.2, 0.3, 2.8)
const REFERENCE_CAMERA := Vector3(95.27843, 95.13006, 98.27843)
const REFERENCE_CAMERA_SIZE := 108.940849304

var scene: PackedScene
var center := Vector2.ZERO
var elevation := 0.0
var metres_to_world := 1.0
var plane_bounds := Rect2()
var _heights: PackedByteArray
var _pick_top := 8.0


func configure(spec: Dictionary) -> bool:
	var point: Array = spec.get("center", [])
	var bounds: Array = spec.get("local_bounds", [])
	if point.size() != 2 or bounds.size() != 4:
		return false
	center = Vector2(float(point[0]), float(point[1]))
	elevation = float(spec.get("elevation", 0.0))
	_pick_top = float(spec.get("pick_top", 8.0))
	metres_to_world = float(spec.get("scale", 1.0))
	var local_bounds := Rect2(float(bounds[0]), float(bounds[1]), float(bounds[2]), float(bounds[3]))
	var source_bounds := Rect2(SAMPLE_ORIGIN, Vector2.ONE * (SAMPLE_COUNT - 1) * SAMPLE_SPACING)
	if not center.is_finite() or not is_finite(elevation) or not is_finite(metres_to_world) or metres_to_world <= 0.0:
		return false
	if not local_bounds.has_area() or not source_bounds.encloses(local_bounds):
		return false
	plane_bounds = Rect2(center + local_bounds.position * metres_to_world, local_bounds.size * metres_to_world)
	var path := String(spec.get("scene", ""))
	if not ResourceLoader.exists(path, "PackedScene"):
		return false
	_heights = FileAccess.get_file_as_bytes(String(spec.get("heightmap", "")))
	if _heights.size() != SAMPLE_COUNT * SAMPLE_COUNT * 4:
		return false
	scene = load(path) as PackedScene
	return scene != null


func world_position(local_position: Vector3) -> Vector3:
	return Vector3(center.x, elevation, center.y) + local_position * metres_to_world


func height_at(point: Vector2) -> float:
	var coords := ((point - center) / metres_to_world - SAMPLE_ORIGIN) / SAMPLE_SPACING
	var ix := clampi(floori(coords.x), 0, SAMPLE_COUNT - 2)
	var iz := clampi(floori(coords.y), 0, SAMPLE_COUNT - 2)
	var fx := clampf(coords.x - float(ix), 0.0, 1.0)
	var fz := clampf(coords.y - float(iz), 0.0, 1.0)
	var i00 := (iz * SAMPLE_COUNT + ix) * 4
	var i01 := i00 + SAMPLE_COUNT * 4
	var top := lerpf(_heights.decode_float(i00), _heights.decode_float(i00 + 4), fx)
	var bottom := lerpf(_heights.decode_float(i01), _heights.decode_float(i01 + 4), fx)
	return elevation + metres_to_world * lerpf(top, bottom, fz)


## The nearest covered terrain point, used to map a click back to an existing hex.
func pick(ray_origin: Vector3, ray_direction: Vector3) -> Vector3:
	if ray_direction.y >= -0.00001:
		return Vector3.INF
	# Authored relief provides an upper bound in metres above the source zero.
	# Crossing that small vertical band avoids scanning the full view depth.
	var start := maxf((world_position(Vector3(0, _pick_top, 0)).y - ray_origin.y) / ray_direction.y, 0.0)
	var end := (world_position(Vector3(0, -4, 0)).y - ray_origin.y) / ray_direction.y
	var prior := start
	var step := SAMPLE_SPACING * metres_to_world
	var below_surface := false
	for offset in range(ceili((end - start) / step) + 1):
		var distance := minf(start + float(offset) * step, end)
		var point := ray_origin + ray_direction * distance
		var plane := Vector2(point.x, point.z)
		if plane_bounds.has_point(plane) and point.y <= height_at(plane):
			if offset == 0:
				return point
			for i in range(5):
				var mid := (prior + distance) * 0.5
				point = ray_origin + ray_direction * mid
				plane = Vector2(point.x, point.z)
				below_surface = plane_bounds.has_point(plane) and point.y <= height_at(plane)
				if below_surface:
					distance = mid
				else:
					prior = mid
			return ray_origin + ray_direction * distance
		prior = distance
	return Vector3.INF

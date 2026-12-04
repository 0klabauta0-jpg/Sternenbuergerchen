extends RefCounted
## Test-only per-process-frame observation; it does not control the camera.
var initial: Dictionary = {}
var samples := 0
var first_change_frame := -1
var first_change_reason := ""
var first_changed_fields: Array[String] = []

func observe(camera: Camera3D, frame: int) -> void:
 var snapshot := _snapshot(camera)
 samples += 1
 if samples == 1:
  initial = snapshot
  if snapshot.is_empty():
   first_change_frame = frame
   first_change_reason = "camera_unavailable"
  return
 if first_change_frame >= 0: return
 if snapshot.is_empty():
  first_change_frame = frame
  first_change_reason = "camera_unavailable"
 elif snapshot != initial:
  first_change_frame = frame
  first_change_reason = "camera_changed"
  for key: String in initial:
   if initial[key] != snapshot.get(key): first_changed_fields.append(key)

func stable() -> bool:
 return samples > 0 and not initial.is_empty() and first_change_frame < 0

static func _snapshot(camera: Camera3D) -> Dictionary:
 if not is_instance_valid(camera) or not camera.is_inside_tree() or camera.is_queued_for_deletion() or not camera.is_current(): return {}
 return {"id":camera.get_instance_id(), "transform":camera.global_transform, "size":camera.size,
  "fov":camera.fov, "near":camera.near, "far":camera.far, "projection":camera.projection,
  "keep_aspect":camera.keep_aspect, "h_offset":camera.h_offset, "v_offset":camera.v_offset,
  "frustum_offset":camera.frustum_offset, "current":camera.is_current(),
  "viewport_size":camera.get_viewport().get_visible_rect().size}

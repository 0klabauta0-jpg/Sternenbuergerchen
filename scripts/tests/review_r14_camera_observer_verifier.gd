extends SceneTree
const OBSERVER = preload("res://scripts/tests/review_r14_camera_observer.gd")
var passed := 0
var failed := 0
func check(ok: bool, label: String) -> void:
 if ok: passed += 1
 else: failed += 1
 print("PASS " if ok else "FAIL ",label)
func _init() -> void: call_deferred("run")
func run() -> void:
 var camera := Camera3D.new()
 root.add_child(camera)
 var stable = OBSERVER.new()
 stable.observe(camera,1); stable.observe(camera,2)
 check(stable.stable() and stable.samples==2,"unchanged camera is stable")
 var moved = OBSERVER.new()
 moved.observe(camera,10)
 camera.position.x = 1.0; moved.observe(camera,11)
 camera.position.x = 0.0; moved.observe(camera,12)
 check(not moved.stable() and moved.first_change_frame==11,"roundtrip movement is detected despite equal endpoints")
 var fov = OBSERVER.new()
 fov.observe(camera,20); camera.fov += 1.0; fov.observe(camera,21)
 check(not fov.stable() and fov.first_changed_fields.has("fov"),"projection changes are detected and named")
 var hit_window = OBSERVER.new()
 hit_window.observe(camera,22); hit_window.observe(camera,23)
 check(hit_window.stable() and not fov.stable(),"earlier camera movement remains distinct from a stable hit window")
 camera.position.y = 1.0; hit_window.observe(camera,24)
 check(not hit_window.stable(),"movement within hit window invalidates it")
 camera.position.y = 0.0
 var missing = OBSERVER.new()
 missing.observe(camera,30); camera.queue_free(); missing.observe(camera,31)
 check(not missing.stable() and missing.first_change_reason=="camera_unavailable","queued camera is rejected")
 await process_frame
 var replacement := Camera3D.new(); root.add_child(replacement)
 var swapped = OBSERVER.new()
 swapped.observe(replacement,40)
 var other := Camera3D.new(); root.add_child(other)
 swapped.observe(other,41)
 check(not swapped.stable(),"replacement camera is rejected")
 replacement.queue_free(); other.queue_free(); await process_frame
 print("R14_CAMERA_OBSERVER %d/%d" % [passed,failed]); quit(1 if failed else 0)

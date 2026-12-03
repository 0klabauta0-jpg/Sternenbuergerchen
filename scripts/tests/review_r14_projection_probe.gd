extends SceneTree
## Focused projection probe; manual positions are not a real combat benchmark.
const GUARD = preload("res://scripts/tests/review2_isolated_user_guard.gd")
const MAP = preload("res://scripts/terrain/terrain_map_data.gd")
const VIEW = preload("res://scripts/tests/review_r14_timed_terrain_view.gd")
const UNIT = preload("res://scripts/npc/test_unit.gd")

func _init() -> void:
	if GUARD.require_isolated_user_data(): call_deferred("run")

func run() -> void:
	root.size = Vector2i(1280, 720)
	for count in [24, 96]:
		var map_data = MAP.create_empty("review_r14", Vector2i(32, 32), Vector2.ZERO, 64.0, 32.0, 2)
		var view = VIEW.new()
		root.add_child(view)
		view.configure_from_map(map_data)
		var units: Array = []
		for index in count:
			var unit = UNIT.new()
			unit.name = "r14_%d" % index
			unit.unit_id = unit.name
			unit.team_id = "team_alpha" if index < count / 2 else "team_bravo"
			unit.fireteam_id = "r14"
			unit.weapon_1_id = "rifle"
			unit.position = Vector2(96.0 + float(index % 12) * 56.0, 96.0 + float(index / 12) * 56.0)
			root.add_child(unit)
			units.append(unit)
		view.set_unit_nodes(units)
		for index in 20: await process_frame
		for moving in [false, true]:
			view.samples.clear()
			for index in 120:
				if moving:
					for unit in units: unit.position += Vector2(0.5, 0.0)
				view.capture = true
				view._sync_unit_proxies(false, 1.0 / 60.0)
				view.capture = false
				await process_frame
			view.capture = false
			var samples: Array = view.samples.duplicate(true)
			var calls := 0
			for sample: Dictionary in samples: calls += int(sample.input_calls)
			print("R14_PROJECTION_CPU ", JSON.stringify({"engine":Engine.get_version_info(), "os":OS.get_name(), "cpu":OS.get_processor_name(), "renderer":RenderingServer.get_current_rendering_method(), "rendering_driver":RenderingServer.get_current_rendering_driver_name(), "display_driver":DisplayServer.get_name(), "adapter":RenderingServer.get_video_adapter_name(), "viewport":"1280x720", "count":count, "moving":moving, "fixture":"TestUnit; manual projection sync and synthetic position changes; no combat", "samples":samples, "gpu_timing":"unavailable"}))
			if samples.size() != 120 or calls < count * 120:
				push_error("R14: missing projection samples or units")
				quit(1); return
		view.queue_free()
		for unit in units: unit.queue_free()
		for index in 3: await process_frame
	quit(0)

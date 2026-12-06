extends "res://scripts/tests/playtest_20261109_singleplayer_loop_smoke.gd"
## Messprobe (06.12.2026, Task KARTENANSICHT_EINSATZ_2026_12_06): dunkle Flecken beim Zoomen im Einsatz „Satellitenbergung“.
## Weg wie anflug_doppelklick_verifier bis zur Landung, dann Mausrad-Zoom heraus/hinein und je Frame:
## Kameragröße, SSAO, Schattenreichweite, Übersicht/Streaming, Update-Modus des Unterviewports, Helligkeit der Bildmitte.
## Nur ohne --headless sinnvoll. Bilder nach SB_CAPTURE_DIR (Vorgabe user://karten_zoom).
## SB_ZOOM_PHASE=vorher|nachher nur als Namenszusatz der Bilder.
## Abschluss: KARTEN_ZOOM_PROBE passed=%d failed=%d

var _capture_dir := ""
var _phase := "probe"


func _shot(name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if image == null:
		return
	var path := _capture_dir.path_join("%s_%s.png" % [_phase, name])
	image.save_png(path)
	print("CAPTURE ", path)


func _state(view: Node, tag: String, with_image: bool = false) -> Dictionary:
	var env_node := view.get("_environment") as WorldEnvironment
	var world_root := view.get("_world_root") as Node
	var light: DirectionalLight3D = null
	if world_root != null:
		light = world_root.get_node_or_null(String(view.get("LIGHT_NAME"))) as DirectionalLight3D
	var sub := view.get("_subviewport") as SubViewport
	var overview_root := view.get("_regional_overview_root") as Node3D
	var image := root.get_texture().get_image() if with_image and DisplayServer.get_name() != "headless" else null
	var lum := -1.0
	var dark := -1
	if image != null:
		var size := image.get_size()
		var sum := 0.0
		var count := 0
		dark = 0
		for y in range(int(size.y * 0.25), int(size.y * 0.75), 6):
			for x in range(int(size.x * 0.25), int(size.x * 0.75), 6):
				var c := image.get_pixel(x, y)
				var l := c.r * 0.299 + c.g * 0.587 + c.b * 0.114
				sum += l
				count += 1
				if l < 0.22:
					dark += 1
		lum = sum / maxf(float(count), 1.0)
	var state := {
		"tag": tag, "msec": Time.get_ticks_msec(),
		"size": snappedf(float(view.call("get_camera_size")), 0.1),
		"limit": snappedf(float(view.call("get_camera_zoom_limit")), 0.1),
		"ssao": env_node.environment.ssao_enabled if env_node != null and env_node.environment != null else null,
		"shadow_dist": light.directional_shadow_max_distance if light != null else -1.0,
		"shadow_on": light.shadow_enabled if light != null else false,
		"overview": overview_root.visible if overview_root != null else false,
		"stream_refresh": int(view.get("_visual_streaming_refresh_count")),
		"pending_chunks": Array(view.get("_regional_pending_chunks")).size(),
		"update_mode": sub.render_target_update_mode if sub != null else -1,
		"lum": snappedf(lum, 0.001), "dark": dark,
		"fow": view.call("get_fow_overlay_rebuild_snapshot") if view.has_method("get_fow_overlay_rebuild_snapshot") else {},
	}
	print("ZOOM_STATE ", JSON.stringify(state))
	return state


func _wheel_once(steps: int, zoom_in: bool) -> void:
	var map_center := Vector2(root.size) * Vector2(0.5, 0.45)
	for _i in range(steps):
		for pressed in [true, false]:
			var wheel := InputEventMouseButton.new()
			wheel.button_index = MOUSE_BUTTON_WHEEL_UP if zoom_in else MOUSE_BUTTON_WHEEL_DOWN
			wheel.pressed = pressed
			wheel.factor = 1.0
			wheel.position = map_center
			wheel.global_position = map_center
			Input.warp_mouse(map_center)
			root.push_input(wheel)


func _watch_after_zoom(view: Node, label: String, shots: bool) -> Array:
	var states: Array = []
	var start := Time.get_ticks_msec()
	var shot_marks := [0, 100, 300, 600, 1000, 1600]
	var next_shot := 0
	var frames := 0
	while Time.get_ticks_msec() - start < 2200:
		await process_frame
		frames += 1
		var elapsed := Time.get_ticks_msec() - start
		var mark := shots and next_shot < shot_marks.size() and elapsed >= int(shot_marks[next_shot])
		states.append(_state(view, "%s+%d" % [label, elapsed], mark))
		if mark:
			await _shot("%s_t%04d" % [label, int(shot_marks[next_shot])])
			next_shot += 1
	print("ZOOM_FRAMES %s %d" % [label, frames])
	return states


## Kartenrand: Ecken und Seitenmitten der Kartenebene bei der weitesten Zoomstufe.
func _capture_edges(view: Node) -> void:
	var bounds: Rect2 = view.get("_map_plane_bounds")
	if not bounds.has_area():
		print("ZOOM_RAND keine Kartenebene")
		return
	var hex = view.get("HEX_GRID_SCRIPT")
	var points := {
		"nw": bounds.position, "n": Vector2(bounds.get_center().x, bounds.position.y), "no": Vector2(bounds.end.x, bounds.position.y),
		"o": Vector2(bounds.end.x, bounds.get_center().y), "so": bounds.end, "s": Vector2(bounds.get_center().x, bounds.end.y),
		"sw": Vector2(bounds.position.x, bounds.end.y), "w": Vector2(bounds.position.x, bounds.get_center().y),
	}
	print("ZOOM_RAND bounds=", bounds)
	for key: String in points:
		view.set("_focus_grid_position", hex.plane_to_axial(points[key]))
		view.call("zoom_camera_by_factor_steps", -30.0)
		await create_timer(4.0).timeout
		await _shot("rand_" + key)


## Punkte 4–6: Laufbefehl (gekipptes Zielfeld), Minimap unten rechts, Bildrate-Anzeige per F3-Schalter.
## Im Vorher-Stand fehlen Minimap und Anzeige; die Aufrufe sind deshalb mit has_method geschützt.
func _hud_shots(mission: Node) -> void:
	var controller: Node = mission.get_node_or_null("TacticalController")
	var menu := root.get_node_or_null("GlobalEscapeMenu")
	if menu != null and menu.has_method("set_performance_overlay_visible"):
		menu.call("set_performance_overlay_visible", true)
	if controller != null and controller.has_method("issue_right_click_command_for_test"):
		var team_id := _team_id
		var anchor := controller.call("_get_selection_anchor_for_fireteam", team_id) as Node2D
		if anchor != null:
			var ordered = controller.call("issue_right_click_command_for_test", anchor.global_position + Vector2(192.0, 64.0), "move")
			print("ZOOM_HUD Laufbefehl ", ordered)
	await create_timer(0.6).timeout
	await _shot("hud_ziel")
	var hud := mission.find_child("MissionShellHud", true, false)
	var minimap: Node = hud.call("minimap") if hud != null and hud.has_method("minimap") else null
	var waited := 0
	while minimap != null and not bool(minimap.call("snapshot").image_ready) and waited < 150:
		await create_timer(0.1).timeout
		waited += 1
	if minimap != null:
		print("ZOOM_HUD Minimap ", minimap.call("snapshot"))
	await _shot("hud_minimap")
	if menu != null and menu.has_method("set_performance_overlay_visible"):
		menu.call("set_performance_overlay_visible", false)


## ---- Zeitmessung (SB_ZOOM_TIMING=1): ohne Bilder, je Frame Frame-Zeit, Skriptzeit, GPU-Zeit der Kartenansicht.
## Varianten nacheinander in derselben Mission (SB_ZOOM_VARIANTS, Vorgabe "ist"):
##   ist      Schatten wie im Spiel (eine Kaskade, Reichweite nach Zoomstufe)
##   aus      Schatten aus (Kostenanteil der Schatten)
##   fest4    vier Kaskaden, feste Reichweite 250 (ändert sich beim Zoomen nicht)
##   fest1    eine Kaskade, feste Reichweite 250
## Messmarken: erste und letzte Stelle im Process- und Physikdurchlauf (Prioritäten), je Frame aufsummiert.
class FrameMarker extends Node:
	var is_end := false
	var stats: Dictionary
	func _process(_d: float) -> void:
		var now := Time.get_ticks_usec()
		if is_end:
			stats["proc_usec"] = now - int(stats.get("proc_start", now))
		else:
			stats["proc_start"] = now
	func _physics_process(_d: float) -> void:
		var now := Time.get_ticks_usec()
		if is_end:
			stats["phys_usec"] = int(stats.get("phys_usec", 0)) + now - int(stats.get("phys_start", now))
			stats["phys_ticks"] = int(stats.get("phys_ticks", 0)) + 1
		else:
			stats["phys_start"] = now

var _frame_stats: Dictionary = {}


func _install_frame_markers() -> void:
	var first := FrameMarker.new()
	first.stats = _frame_stats
	first.process_priority = -1000000
	first.process_physics_priority = -1000000
	first.process_mode = Node.PROCESS_MODE_ALWAYS
	var last := FrameMarker.new()
	last.is_end = true
	last.stats = _frame_stats
	last.process_priority = 1000000
	last.process_physics_priority = 1000000
	last.process_mode = Node.PROCESS_MODE_ALWAYS
	root.add_child(first)
	root.add_child(last)
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)


var _timing_light: DirectionalLight3D = null
var _timing_fixed_distance: float = -1.0


func _timing_frame(view: Node, sub: SubViewport, samples: Array, last_usec: int) -> int:
	await process_frame
	if _timing_light != null and _timing_fixed_distance > 0.0 and not is_equal_approx(_timing_light.directional_shadow_max_distance, _timing_fixed_distance):
		_timing_light.directional_shadow_max_distance = _timing_fixed_distance
	var now := Time.get_ticks_usec()
	var fow: Dictionary = view.call("get_fow_overlay_rebuild_snapshot") if view.has_method("get_fow_overlay_rebuild_snapshot") else {}
	var prof: Dictionary = view.call("get_runtime_frame_timing_debug_snapshot")
	var view_ms := float(prof.get("total_usec", 0)) / 1000.0 if int(prof.get("process_frame", -1)) >= Engine.get_process_frames() - 1 else 0.0
	var scopes: Dictionary = prof.get("scopes_usec", {}) if view_ms > 0.0 else {}
	samples.append({
		"view_ms": view_ms,
		"scopes": scopes,
		"frame_ms": float(now - last_usec) / 1000.0,
		"process_ms": Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
		"gpu_ms": RenderingServer.viewport_get_measured_render_time_gpu(sub.get_viewport_rid()) if sub != null else -1.0,
		"cpu_render_ms": RenderingServer.viewport_get_measured_render_time_cpu(sub.get_viewport_rid()) if sub != null else -1.0,
		"draws": int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		"prims": int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)),
		"size": float(view.call("get_camera_size")),
		"fow_pending": bool(fow.get("pending", false)),
		"fow_visible": bool(fow.get("overlay_visible", true)),
	})
	var pipe_now := 0
	for monitor in [Performance.PIPELINE_COMPILATIONS_CANVAS, Performance.PIPELINE_COMPILATIONS_MESH, Performance.PIPELINE_COMPILATIONS_SURFACE, Performance.PIPELINE_COMPILATIONS_DRAW, Performance.PIPELINE_COMPILATIONS_SPECIALIZATION]:
		pipe_now += int(Performance.get_monitor(monitor))
	var pipe_delta: int = pipe_now - int(_frame_stats.get("pipe_last", pipe_now))
	_frame_stats["pipe_last"] = pipe_now
	var proc_ms := float(_frame_stats.get("proc_usec", 0)) / 1000.0
	var phys_ms := float(_frame_stats.get("phys_usec", 0)) / 1000.0
	var phys_ticks := int(_frame_stats.get("phys_ticks", 0))
	_frame_stats["phys_usec"] = 0
	_frame_stats["phys_ticks"] = 0
	if float(samples[-1].frame_ms) > 60.0:
		print("ZOOM_SPIKE ", JSON.stringify({"frame_ms": snappedf(float(samples[-1].frame_ms), 0.1), "view_ms": snappedf(view_ms, 0.1),
			"proc_ms": snappedf(proc_ms, 0.1), "phys_ms": snappedf(phys_ms, 0.1), "phys_ticks": phys_ticks,
			"render_cpu_root": snappedf(RenderingServer.viewport_get_measured_render_time_cpu(root.get_viewport_rid()), 0.1),
			"render_cpu_sub": snappedf(float(samples[-1].cpu_render_ms), 0.1), "gpu_sub": snappedf(float(samples[-1].gpu_ms), 0.1),
			"pf": int(prof.get("process_frame", -1)), "now_pf": Engine.get_process_frames(), "scopes": scopes, "fow": fow.get("cursor", -1),
			"fow_work_usec": Dictionary(prof.get("conditional_scopes_usec", {})).get("fow_work_usec", -1), "size": snappedf(float(samples[-1].size), 0.1),
			"pipelines": pipe_delta, "publish": view.get("_rc_publish_parts") if int(Dictionary(view.get("_rc_publish_parts")).get("frame", -9)) >= Engine.get_process_frames() - 1 else {}, "objects": int(Performance.get_monitor(Performance.OBJECT_COUNT)), "nodes": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))}))
	return now


static func _pct(values: Array, q: float) -> float:
	if values.is_empty():
		return 0.0
	var sorted := values.duplicate()
	sorted.sort()
	return float(sorted[mini(sorted.size() - 1, int(floor(q * float(sorted.size() - 1) + 0.5)))])


func _timing_summary(variant: String, phase: String, samples: Array) -> void:
	var frames: Array = samples.map(func(x): return float(x.frame_ms))
	var gpu: Array = samples.map(func(x): return float(x.gpu_ms))
	var proc: Array = samples.map(func(x): return float(x.process_ms))
	var draws: Array = samples.map(func(x): return float(x.draws))
	var prims: Array = samples.map(func(x): return float(x.prims))
	var views: Array = samples.map(func(x): return float(x.view_ms))
	# Lange Frames (> 40 ms): welche Kartenansicht-Bereiche trugen dazu bei (Summe je Bereich in ms).
	var long_scope: Dictionary = {}
	var long_view := 0.0
	var long_total := 0.0
	for x in samples:
		if float(x.frame_ms) > 40.0:
			long_total += float(x.frame_ms)
			long_view += float(x.view_ms)
			for key in Dictionary(x.scopes):
				long_scope[key] = snappedf(float(long_scope.get(key, 0.0)) + float(x.scopes[key]) / 1000.0, 0.1)
	var hidden := samples.filter(func(x): return not bool(x.fow_visible)).size()
	var pending := samples.filter(func(x): return bool(x.fow_pending)).size()
	var long_frames := frames.filter(func(v): return float(v) > 25.0).size()
	var sum := 0.0
	for v in frames: sum += float(v)
	var mean := sum / maxf(float(frames.size()), 1.0)
	var line := {"variant": variant, "phase": phase, "n": frames.size(), "frame_mean": snappedf(mean, 0.01),
		"frame_p50": snappedf(_pct(frames, 0.5), 0.01), "frame_p95": snappedf(_pct(frames, 0.95), 0.01), "frame_max": snappedf(_pct(frames, 1.0), 0.01),
		"frames_over_25ms": long_frames, "gpu_p50": snappedf(_pct(gpu, 0.5), 0.01), "gpu_p95": snappedf(_pct(gpu, 0.95), 0.01),
		"process_p50": snappedf(_pct(proc, 0.5), 0.01), "process_p95": snappedf(_pct(proc, 0.95), 0.01),
		"draws_p50": int(_pct(draws, 0.5)), "prims_p50": int(_pct(prims, 0.5)),
		"view_p50": snappedf(_pct(views, 0.5), 0.01), "view_p95": snappedf(_pct(views, 0.95), 0.01), "view_max": snappedf(_pct(views, 1.0), 0.01),
		"long_total_ms": snappedf(long_total, 0.1), "long_view_ms": snappedf(long_view, 0.1), "long_scopes": long_scope,
		"fow_hidden_frames": hidden, "fow_pending_frames": pending,
		"size_end": snappedf(float(samples[-1].size) if not samples.is_empty() else 0.0, 0.1)}
	print("ZOOM_TIMING ", JSON.stringify(line))


func _timing_phase(view: Node, sub: SubViewport, variant: String, phase: String, seconds: float, action: Callable) -> void:
	var samples: Array = []
	var last := Time.get_ticks_usec()
	var start := Time.get_ticks_msec()
	var step := 0
	while Time.get_ticks_msec() - start < int(seconds * 1000.0):
		action.call(step, Time.get_ticks_msec() - start)
		step += 1
		last = await _timing_frame(view, sub, samples, last)
	_timing_summary(variant, phase, samples)


func _apply_shadow_variant(view: Node, variant: String) -> void:
	_timing_fixed_distance = -1.0
	# Nebel-Decal (Task NEBEL_DECAL_2026_12_06): alt = MultiMesh-Weg, decal = Projektion; Schatten wie im Spiel.
	if variant in ["alt", "decal"] and "fow_known_decal_enabled" in view:
		_set_fow_path(view, variant == "decal")
	if _timing_light == null:
		return
	match variant:
		"aus":
			_timing_light.shadow_enabled = false
		"fest4":
			_timing_light.shadow_enabled = true
			_timing_light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
			_timing_fixed_distance = 250.0
		"fest1":
			_timing_light.shadow_enabled = true
			_timing_light.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
			_timing_fixed_distance = 250.0
		_:
			_timing_light.shadow_enabled = true
			_timing_light.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	print("ZOOM_VARIANT %s shadow=%s mode=%d dist=%.0f size=%.1f" % [variant, str(_timing_light.shadow_enabled), _timing_light.directional_shadow_mode, _timing_light.directional_shadow_max_distance, float(view.call("get_camera_size"))])


## ---- Schatten mit Tiefe (SB_ZOOM_SCHATTEN=1, Task SCHATTEN_TIEFE_2026_12_06): wer wirft Schatten, Bild an/aus.
func _schatten_census(view: Node) -> void:
	var world_root := view.get("_world_root") as Node
	var groups := {}
	for node in world_root.find_children("*", "GeometryInstance3D", true, false):
		var gi := node as GeometryInstance3D
		if not gi.is_visible_in_tree():
			continue
		var key := String(gi.name).rstrip("0123456789_").left(28)
		var parent_name := String(gi.get_parent().name).rstrip("0123456789_").left(20) if gi.get_parent() != null else ""
		key = "%s<%s" % [key, parent_name]
		var entry: Array = groups.get(key, [0, 0, 0, 0])
		entry[gi.cast_shadow] += 1
		groups[key] = entry
	var keys := groups.keys()
	keys.sort_custom(func(a, b): return Array(groups[a])[1] + Array(groups[a])[3] > Array(groups[b])[1] + Array(groups[b])[3])
	var lines := []
	for key in keys.slice(0, 30):
		var e: Array = groups[key]
		lines.append("%s aus=%d an=%d zwei=%d nur=%d" % [key, e[0], e[1], e[2], e[3]])
	print("SCHATTEN_WERFER ", " | ".join(lines))
	var off_lines := []
	for key in keys:
		var e: Array = groups[key]
		if int(e[0]) > 0:
			off_lines.append("%s aus=%d an=%d" % [key, e[0], e[1]])
	print("SCHATTEN_NICHTWERFER ", " | ".join(off_lines))


func _schatten_run(view: Node) -> void:
	var world_root := view.get("_world_root") as Node
	var light := world_root.get_node_or_null(String(view.get("LIGHT_NAME"))) as DirectionalLight3D
	var start_focus: Vector2 = view.get("_focus_grid_position")
	for size in [34.0, 80.0]:
		view.set("_camera_size", size)
		view.set("_focus_grid_position", start_focus)
		view.call("_update_camera_transform")
		await create_timer(3.0).timeout
		await _wait_fow_settled(view)
		print("SCHATTEN_LICHT size=%.0f mode=%d dist=%.0f blend=%s opacity=%.2f blur=%.2f bias=%.2f nbias=%.2f pancake=%.1f fade=%.2f splits=%.2f/%.2f/%.2f" % [size, light.directional_shadow_mode, light.directional_shadow_max_distance, str(light.directional_shadow_blend_splits), light.shadow_opacity, light.shadow_blur, light.shadow_bias, light.shadow_normal_bias, light.directional_shadow_pancake_size, light.directional_shadow_fade_start, light.directional_shadow_split_1, light.directional_shadow_split_2, light.directional_shadow_split_3])
		var cam := view.get("_camera") as Camera3D
		var focus3: Vector3 = view.call("_grid_to_3d_position", Vector2(view.get("_focus_grid_position")), 0.0)
		var fwd := -cam.global_transform.basis.z
		var to_focus := focus3 - cam.global_position
		var depths := []
		for y in [0.05, 0.25, 0.5, 0.75, 0.95]:
			var o := cam.project_ray_origin(Vector2(960, 1080 * y))
			var d := cam.project_ray_normal(Vector2(960, 1080 * y))
			if absf(d.y) > 0.001:
				var hit := o + d * ((focus3.y - o.y) / d.y)
				depths.append("%.2f:%.1f" % [y, (hit - cam.global_position).dot(fwd)])
		print("SCHATTEN_KAMERA size=%.0f proj=%d near=%.1f far=%.1f cam=%s focus_tiefe=%.1f focus_abstand=%.1f bodentiefe(y:tiefe)=%s" % [size, cam.projection, cam.near, cam.far, str(cam.global_position), to_focus.dot(fwd), to_focus.length(), " ".join(depths)])
		if size == 34.0:
			_schatten_census(view)
		await _shot("schatten_ist_%d" % int(size))
		if OS.get_environment("SB_SCHATTEN_VARIANTEN") == "1" and size == 34.0:
			var keep := {"e": light.light_energy, "nb": light.shadow_normal_bias, "b": light.shadow_bias, "d": light.directional_shadow_max_distance, "m": light.directional_shadow_mode, "p": light.directional_shadow_pancake_size, "s1": light.directional_shadow_split_1, "s2": light.directional_shadow_split_2, "s3": light.directional_shadow_split_3}
			var ground_layers := {}
			for node in world_root.find_children("*", "GeometryInstance3D", true, false):
				var gi := node as GeometryInstance3D
				if gi.is_visible_in_tree():
					ground_layers[gi.layers] = int(ground_layers.get(gi.layers, 0)) + 1
			for node in root.find_children("*", "Light3D", true, false):
				var l := node as Light3D
				print("SCHATTEN_LICHTER %s %s vp=%s sichtbar=%s energie=%.2f schatten=%s welt=%s" % [l.get_path(), l.get_class(), l.get_viewport().get_path(), str(l.is_visible_in_tree()), l.light_energy, str(l.shadow_enabled), str(l.get_world_3d().get_instance_id())])
			var cam2 := view.get("_camera") as Camera3D
			print("SCHATTEN_KAMERA_WELT vp=%s welt=%s aktuell=%s" % [cam2.get_viewport().get_path(), str(cam2.get_world_3d().get_instance_id()), str(cam2.current)])
			print("SCHATTEN_MASKEN licht_cull=%d caster=%d sky_mode=%d sichtbar=%s energie=%.2f kamera_cull=%d schichten=%s atlas=%d sub_atlas=%d" % [light.light_cull_mask, light.shadow_caster_mask, int(light.sky_mode), str(light.is_visible_in_tree()), light.light_energy, cam2.cull_mask, str(ground_layers), int(ProjectSettings.get_setting("rendering/lights_and_shadows/directional_shadow/size", -1)), (view.get("_subviewport") as SubViewport).positional_shadow_atlas_size])
			var sub := view.get("_subviewport") as SubViewport
			# _ensure_nodes setzt das Licht mehrmals je Bild neu (_apply_editor_light_settings): Varianten kurz vor dem Zeichnen setzen.
			var variants := {
				"aus": {"shadow_enabled": false},
				"kand_a": {"shadow_normal_bias": 0.6, "shadow_bias": 0.03},
				"kand_b": {"shadow_normal_bias": 0.6, "shadow_bias": 0.03, "directional_shadow_blend_splits": true},
				"kand_c": {"shadow_normal_bias": 0.8, "shadow_bias": 0.05, "directional_shadow_blend_splits": true, "directional_shadow_split_1": 0.08, "directional_shadow_split_2": 0.22, "directional_shadow_split_3": 0.5},
				"kand_b_waende": {"shadow_normal_bias": 0.6, "shadow_bias": 0.03, "directional_shadow_blend_splits": true, "_waende": true},
			}
			var current := {"v": {}}
			var hook := func() -> void:
				var v: Dictionary = current.v
				for k in v:
					if not String(k).begins_with("_"):
						light.set(k, v[k])
			RenderingServer.frame_pre_draw.connect(hook)
			var walls_on: Array = []
			for name in variants:
				current.v = variants[name]
				if Dictionary(variants[name]).has("_waende"):
					for node in world_root.find_children("*", "GeometryInstance3D", true, false):
						var gi := node as GeometryInstance3D
						if gi.is_visible_in_tree() and gi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and not (gi is MeshInstance3D and gi.material_override is ShaderMaterial and String((gi.material_override as ShaderMaterial).shader.code).contains("unshaded")):
							walls_on.append(gi)
							gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
					print("SCHATTEN_WAENDE an=%d" % walls_on.size())
				await create_timer(0.6).timeout
				await _shot("schatten_var_%s" % name)
				if not walls_on.is_empty():
					view.set("_camera_size", 80.0)
					view.call("_update_camera_transform")
					await create_timer(2.0).timeout
					await _shot("schatten_var_%s_80" % name)
					for gi in walls_on: gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					view.set("_camera_size", 34.0)
					view.call("_update_camera_transform")
					await create_timer(2.0).timeout
					walls_on.clear()
				elif name == "kand_b" or name == "kand_c":
					view.set("_camera_size", 80.0)
					view.call("_update_camera_transform")
					await create_timer(2.0).timeout
					await _shot("schatten_var_%s_80" % name)
					view.set("_camera_size", 34.0)
					view.call("_update_camera_transform")
					await create_timer(2.0).timeout
			current.v = {}
			RenderingServer.frame_pre_draw.disconnect(hook)
			await create_timer(0.4).timeout
		var off := func() -> void: light.shadow_enabled = false
		RenderingServer.frame_pre_draw.connect(off)
		await create_timer(0.6).timeout
		await _shot("schatten_aus_%d" % int(size))
		RenderingServer.frame_pre_draw.disconnect(off)
		await create_timer(0.4).timeout


func _timing_run(view: Node) -> void:
	var sub := view.get("_subviewport") as SubViewport
	if sub != null:
		RenderingServer.viewport_set_measure_render_time(sub.get_viewport_rid(), true)
	var world_root := view.get("_world_root") as Node
	if world_root != null:
		_timing_light = world_root.get_node_or_null(String(view.get("LIGHT_NAME"))) as DirectionalLight3D
	if view.has_method("set_runtime_frame_timing_debug_enabled"):
		view.call("set_runtime_frame_timing_debug_enabled", true)
	_install_frame_markers()
	var variants := OS.get_environment("SB_ZOOM_VARIANTS").split(",", false)
	if variants.is_empty():
		variants = PackedStringArray(["ist"])
	print("ZOOM_TIMING_START size=%.1f" % float(view.call("get_camera_size")))
	var start_focus: Vector2 = view.get("_focus_grid_position")
	var noop := func(_s: int, _t: int) -> void: pass
	# Eine Raste alle 250 ms, wie zügiges Mausradrollen. Die Zahl der Rasten hängt nur an der Zeit, nicht an der
	# Bildrate (vorher fielen bei langsamen Bildern Rasten aus, und schnellere Läufe zoomten weiter).
	var notches := [0]
	var wheel_out := func(s: int, t: int) -> void:
		if s == 0: notches[0] = 0
		while notches[0] <= t / 250:
			notches[0] += 1
			_wheel_once(1, false)
	var wheel_in := func(s: int, t: int) -> void:
		if s == 0: notches[0] = 0
		while notches[0] <= t / 250:
			notches[0] += 1
			_wheel_once(1, true)
	# Aufwärmen: einmal heraus und zurück, damit Erststreaming nach der Landung nicht in die erste Variante fällt.
	for _i in range(4): _wheel_once(1, false)
	await create_timer(3.0).timeout
	for _i in range(4): _wheel_once(1, true)
	await create_timer(4.0).timeout
	for variant in variants:
		# Gleiche Ausgangslage je Variante: Kameragröße 34 (Standard), gleicher Fokus.
		view.set("_camera_size", 34.0)
		view.set("_focus_grid_position", start_focus)
		view.call("_update_camera_transform")
		_apply_shadow_variant(view, variant)
		await create_timer(2.0).timeout
		await _wait_fow_settled(view)
		await _timing_phase(view, sub, variant, "ruhe", 2.0, noop)
		await _timing_phase(view, sub, variant, "zoom_heraus", 2.5, wheel_out)
		await _timing_phase(view, sub, variant, "nach_heraus", 1.5, noop)
		await _timing_phase(view, sub, variant, "zoom_hinein", 2.5, wheel_in)
		await _timing_phase(view, sub, variant, "nach_hinein", 1.5, noop)
		Input.action_press("tactical_camera_pan_right")
		await _timing_phase(view, sub, variant, "scroll_rechts", 2.5, noop)
		Input.action_release("tactical_camera_pan_right")
		Input.action_press("tactical_camera_pan_left")
		await _timing_phase(view, sub, variant, "scroll_links", 2.5, noop)
		Input.action_release("tactical_camera_pan_left")
		for _i in range(6): _wheel_once(1, false)
		await create_timer(1.5).timeout
		Input.action_press("tactical_camera_pan_up")
		await _timing_phase(view, sub, variant, "scroll_weit", 2.5, noop)
		Input.action_release("tactical_camera_pan_up")
		for _i in range(6): _wheel_once(1, true)
		await create_timer(1.5).timeout
	_apply_shadow_variant(view, "ist")


## ---- Nebel an Felsen (SB_ZOOM_NEBEL=1, Frage des Nutzers 06.12.2026): Bildvergleich ohne Änderung am Spielcode.
## ist      Overlay wie im Spiel (Feldmitte der Landschaft + Profil ±1 Höhenstufe, Zuschlag 0,10)
## lift     ganze Nebelebene 0,40 höher (entspricht höherem L3_FOW_LANDSCAPE_LIFT)
## profil2  Profil ±2 Höhenstufen (eigene Packung Basis 17 und eigener Shader im Prüfskript)
## decal    Abdunklung als Decal von oben (Maske je Feld), Overlay ausgeblendet
const NEBEL_PROFILE2_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, shadows_disabled;
uniform float height_step = 0.75;
varying vec4 fog_color;
void vertex() {
	int sample_index = int(UV.x);
	if (sample_index < 12) {
		int values = int(round(INSTANCE_CUSTOM[sample_index / 3] * 4912.0));
		int component = sample_index % 3;
		int place = component == 0 ? 1 : (component == 1 ? 17 : 289);
		VERTEX.y += height_step * 0.25 * float((values / place) % 17 - 8);
	}
	fog_color = COLOR;
}
void fragment() { ALBEDO = fog_color.rgb; ALPHA = fog_color.a; }
"""


func _nebel_profile(view: Node, tile, clamp_steps: float) -> PackedFloat32Array:
	var cell: Vector2i = tile.grid_position
	var cell_size: float = view.call("_get_3d_cell_size")
	var centre3: Vector3 = view.call("_grid_to_3d_position", Vector2(cell), 0.0)
	var base_h: float = view.call("_landscape_height_at_3d", centre3.x, centre3.z)
	var step: float = view.call("_get_3d_height_step")
	var ring: PackedVector2Array = view.get("REGIONAL_SURFACE").ring
	var result := PackedFloat32Array()
	result.resize(12)
	for index in range(12):
		var point: Vector2 = ring[index]
		var rel: float = (float(view.call("_landscape_height_at_3d", centre3.x + point.x * cell_size, centre3.z + point.y * cell_size)) - base_h) / step
		result[index] = clampf(roundf(rel * 4.0) * 0.25, -clamp_steps, clamp_steps)
	return result


func _nebel_known_ids(view: Node) -> Array:
	var states: Dictionary = view.get("_fow_overlay_tile_states_by_id")
	var ids: Array = []
	for tile_id in states:
		if String(states[tile_id]) == "known" or String(states[tile_id]) == "explored":
			ids.append(tile_id)
	return ids


func _nebel_run(view: Node) -> void:
	var waited := 0
	while bool(view.call("get_fow_overlay_rebuild_snapshot").pending) and waited < 600:
		await create_timer(0.1).timeout
		waited += 1
	var best_id := _nebel_pick_spot(view)
	if best_id.is_empty():
		return
	await _nebel_shots_at(view, best_id)


## Felsstelle nahe der Startansicht: zuerst größtes abgeschnittenes Relief, sonst nächstes nicht begehbares bekanntes Feld.
## Liest die Feldzustände des MultiMesh-Wegs (bei Decal-Vergleich vorher auf den alten Weg schalten).
func _nebel_pick_spot(view: Node) -> String:
	var tiles: Dictionary = view.get("_fow_overlay_tile_by_id")
	var known := _nebel_known_ids(view)
	print("NEBEL known=%d tiles=%d" % [known.size(), tiles.size()])
	# Stelle mit dem größten abgeschnittenen Relief (Profil über ±1 Stufe) nahe der Startansicht suchen.
	var focus0: Vector2 = view.get("_focus_grid_position")
	var best_id := ""
	var best_cut := 0.0
	var cut_cells := 0
	for tile_id in known:
		var tile = tiles[tile_id]
		if Vector2(tile.grid_position).distance_to(focus0) > 45.0 or bool(tile.walkable) and false:
			continue
		var wide := _nebel_profile(view, tile, 8.0)
		var cut := 0.0
		for v in wide:
			cut = maxf(cut, absf(v) - 1.0)
		if cut > 0.0:
			cut_cells += 1
		if cut > best_cut:
			best_cut = cut
			best_id = String(tile_id)
	print("NEBEL abgeschnitten: %d Felder im Umkreis 45, stärkstes %s um %.2f Stufen" % [cut_cells, best_id, best_cut])
	if best_id.is_empty():
		# Kein Relief über ±1 Stufe: Felsmodelle sind die Ursache. Nächstes nicht begehbares bekanntes Feld im Abstand 8–30.
		var best_d := INF
		for tile_id in known:
			var tile = tiles[tile_id]
			var d := Vector2(tile.grid_position).distance_to(focus0)
			if not bool(tile.walkable) and d >= 8.0 and d <= 30.0 and d < best_d:
				best_d = d
				best_id = String(tile_id)
		print("NEBEL Felsfeld ", best_id, " Abstand ", best_d)
	return best_id


func _nebel_shots_at(view: Node, best_id: String) -> void:
	var tiles: Dictionary = view.get("_fow_overlay_tile_by_id")
	var known := _nebel_known_ids(view)
	view.set("_camera_size", 22.0)
	view.set("_focus_grid_position", Vector2(tiles[best_id].grid_position))
	view.call("_update_camera_transform")
	view.call("_request_viewport_redraw", true, 3000)
	await create_timer(3.0).timeout
	await _shot("nebel_ist")
	var fow_root := view.get("_fow_root") as Node3D
	# lift
	fow_root.position.y += 0.40
	view.call("_request_viewport_redraw", true, 1500)
	await create_timer(1.0).timeout
	await _shot("nebel_lift040")
	fow_root.position.y -= 0.40
	# profil2: eigener Shader, Profil ±2 Stufen in Basis 17 für die bekannten Felder
	var instance := view.get("_fow_overlay_multimesh_instance") as MultiMeshInstance3D
	var mm := view.get("_fow_overlay_multimesh") as MultiMesh
	var slots: Dictionary = view.get("_fow_overlay_slot_by_tile_id")
	var old_material := instance.material_override
	var old_custom: Dictionary = {}
	var shader := Shader.new()
	shader.code = NEBEL_PROFILE2_SHADER
	var material := ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter("height_step", float(view.get("_regional_height_step")))
	for tile_id in known:
		if not slots.has(tile_id):
			continue
		var slot := int(slots[tile_id])
		old_custom[slot] = mm.get_instance_custom_data(slot)
		var profile := _nebel_profile(view, tiles[tile_id], 2.0)
		var data := Color(0.5, 0.5, 0.5, 0.5)
		var flat := true
		for v in profile: flat = flat and is_zero_approx(v)
		if not flat:
			for channel in range(4):
				var a := channel * 3
				var samples := Vector3(profile[a], profile[a + 1], profile[a + 2]) * 4.0 + Vector3(8, 8, 8)
				data[channel] = samples.dot(Vector3(1, 17, 289)) / 4912.0
		else:
			data = Color(float(8 + 8 * 17 + 8 * 289) / 4912.0, float(8 + 8 * 17 + 8 * 289) / 4912.0, float(8 + 8 * 17 + 8 * 289) / 4912.0, float(8 + 8 * 17 + 8 * 289) / 4912.0)
		mm.set_instance_custom_data(slot, data)
	instance.material_override = material
	view.call("_request_viewport_redraw", true, 1500)
	await create_timer(1.0).timeout
	await _shot("nebel_profil2")
	instance.material_override = old_material
	for slot in old_custom:
		mm.set_instance_custom_data(int(slot), old_custom[slot])
	# decal: Maske je Feld (Scheibe), Overlay aus
	var min3 := Vector3(INF, 0, INF)
	var max3 := Vector3(-INF, 0, -INF)
	for tile_id in tiles:
		var p3: Vector3 = view.call("_grid_to_3d_position", Vector2(tiles[tile_id].grid_position), 0.0)
		min3 = Vector3(minf(min3.x, p3.x), 0, minf(min3.z, p3.z))
		max3 = Vector3(maxf(max3.x, p3.x), 0, maxf(max3.z, p3.z))
	var cell_size: float = view.call("_get_3d_cell_size")
	min3 -= Vector3(cell_size, 0, cell_size)
	max3 += Vector3(cell_size, 0, cell_size)
	var px_per_unit := 6.0 / cell_size
	var image_size := Vector2i(ceili((max3.x - min3.x) * px_per_unit), ceili((max3.z - min3.z) * px_per_unit))
	var started := Time.get_ticks_usec()
	var mask := Image.create(image_size.x, image_size.y, false, Image.FORMAT_RGBA8)
	mask.fill(Color(0, 0, 0, 0))
	var dim: Color = view.get("FOW_KNOWN_DIM_COLOR")
	var block := Vector2i(7, 7)
	for tile_id in known:
		var p3: Vector3 = view.call("_grid_to_3d_position", Vector2(tiles[tile_id].grid_position), 0.0)
		var px := Vector2i(roundi((p3.x - min3.x) * px_per_unit) - 3, roundi((p3.z - min3.z) * px_per_unit) - 3)
		mask.fill_rect(Rect2i(px, block), dim)
	var texture := ImageTexture.create_from_image(mask)
	print("NEBEL decal Maske %s in %.1f ms" % [str(image_size), float(Time.get_ticks_usec() - started) / 1000.0])
	var decal := Decal.new()
	decal.name = "NebelDecalProbe"
	decal.texture_albedo = texture
	decal.size = Vector3(max3.x - min3.x, 400.0, max3.z - min3.z)
	decal.position = Vector3((min3.x + max3.x) * 0.5, 0.0, (min3.z + max3.z) * 0.5)
	decal.upper_fade = 0.0
	decal.lower_fade = 0.0
	decal.normal_fade = 0.0
	(view.get("_world_root") as Node3D).add_child(decal)
	instance.visible = false
	view.call("_request_viewport_redraw", true, 1500)
	await create_timer(1.0).timeout
	await _shot("nebel_decal")
	decal.queue_free()
	instance.visible = true
	view.call("_request_viewport_redraw", true, 1500)
	await create_timer(0.5).timeout


## ---- Nebel als Decal (SB_ZOOM_NEBEL=2, Task NEBEL_DECAL_2026_12_06): alt (MultiMesh) gegen decal in derselben Mission.
## Gleiche Felsstelle, gleiche Kamera: Bilder nebel_alt / nebel_decal. Danach je Variante Zoom heraus und hinein mit
## Bildmitten-Helligkeit je Bild (Sprung zwischen Nachbarbildern) und Bildern zu festen Zeiten.
func _set_fow_path(view: Node, decal: bool) -> void:
	view.set("fow_known_decal_enabled", decal)
	view.call("_rebuild_fog_of_war_visuals")
	view.call("_request_viewport_redraw", true, 3000)


func _wait_fow_settled(view: Node) -> void:
	var waited := 0
	while bool(view.call("get_fow_overlay_rebuild_snapshot").pending) and waited < 600:
		await process_frame
		waited += 1
	await create_timer(0.5).timeout


func _centre_lum() -> float:
	var image := root.get_texture().get_image()
	if image == null:
		return -1.0
	var size := image.get_size()
	var sum := 0.0
	var count := 0
	for y in range(int(size.y * 0.3), int(size.y * 0.7), 12):
		for x in range(int(size.x * 0.3), int(size.x * 0.7), 12):
			var c := image.get_pixel(x, y)
			sum += c.r * 0.299 + c.g * 0.587 + c.b * 0.114
			count += 1
	return sum / maxf(float(count), 1.0)


func _nebel_zoom_series(view: Node, variant: String, steps: int, zoom_in: bool, with_shots: bool) -> void:
	var lums: Array = []
	var hidden := 0
	var shot_marks := [0, 150, 400, 900]
	var next_shot := 0
	var label := "%s_%s" % [variant, "hinein" if zoom_in else "heraus"]
	_wheel_once(steps, zoom_in)
	var start := Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < 1800:
		await RenderingServer.frame_post_draw
		var snap: Dictionary = view.call("get_fow_overlay_rebuild_snapshot")
		# Alter Weg: das gehaltene fertige Overlay zählt als sichtbar (Fix der Einsatzkarte).
		if not bool(snap.get("overlay_visible", false)) and not bool(snap.get("retained", false)):
			hidden += 1
		var elapsed := Time.get_ticks_msec() - start
		if with_shots:
			if next_shot < shot_marks.size() and elapsed >= int(shot_marks[next_shot]):
				await _shot("nebel_zoom_%s_t%04d" % [label, int(shot_marks[next_shot])])
				next_shot += 1
		else:
			lums.append(_centre_lum())
	if with_shots:
		return
	var jump := 0.0
	for i in range(1, lums.size()):
		jump = maxf(jump, absf(float(lums[i]) - float(lums[i - 1])))
	print("NEBEL_ZOOM ", JSON.stringify({"variant": variant, "dir": "hinein" if zoom_in else "heraus", "frames": lums.size(),
		"overlay_hidden_frames": hidden, "lum_min": snappedf(lums.min(), 0.001), "lum_max": snappedf(lums.max(), 0.001),
		"lum_first": snappedf(float(lums[0]), 0.001), "lum_last": snappedf(float(lums[-1]), 0.001), "max_frame_jump": snappedf(jump, 0.001),
		"size": snappedf(float(view.call("get_camera_size")), 0.1)}))


func _nebel_decal_run(view: Node) -> void:
	_set_fow_path(view, false)
	await _wait_fow_settled(view)
	var best_id := _nebel_pick_spot(view)
	if best_id.is_empty():
		print("NEBEL_DECAL keine Felsstelle")
		return
	var tiles: Dictionary = view.get("_fow_overlay_tile_by_id")
	var focus := Vector2(tiles[best_id].grid_position)
	print("NEBEL_DECAL Stelle ", best_id, " Fokus ", focus)
	for variant in ["alt", "decal"]:
		_set_fow_path(view, variant == "decal")
		view.set("_camera_size", 22.0)
		view.set("_focus_grid_position", focus)
		view.call("_update_camera_transform")
		view.call("_request_viewport_redraw", true, 3000)
		await _wait_fow_settled(view)
		await create_timer(2.5).timeout
		await _shot("nebel_" + variant)
		print("NEBEL_DECAL ", variant, " ", JSON.stringify(view.call("get_fow_known_decal_snapshot")))
		# Zoom heraus und hinein von der gleichen Stelle (Kameragröße 22 → 3 Rasten heraus → 3 hinein).
		for with_shots in [false, true]:
			await _nebel_zoom_series(view, variant, 3, false, with_shots)
			await create_timer(0.6).timeout
			await _nebel_zoom_series(view, variant, 3, true, with_shots)
			await create_timer(0.6).timeout
	_set_fow_path(view, true)


## ---- Eingrenzung der Ruhespitzen (SB_ZOOM_BISECT=1): je 4 s ein Knoten ohne _process, Spitzen > 50 ms zählen.
func _bisect_count(seconds: float) -> Array:
	var count := 0
	var worst := 0.0
	var frames := 0
	var last := Time.get_ticks_usec()
	var start := Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < int(seconds * 1000.0):
		await process_frame
		var now := Time.get_ticks_usec()
		var ms := float(now - last) / 1000.0
		last = now
		frames += 1
		if ms > 50.0:
			count += 1
			if _bisect_controller != null:
				var vis: Dictionary = _bisect_controller.call("get_mission_visible_frame_timing_debug_snapshot")
				var ui: Dictionary = _bisect_controller.call("get_mission_ui_refresh_timing_debug_snapshot")
				print("HUDPROF frame=%.1f vis=%s ui=%s" % [ms, JSON.stringify(_numeric_only(vis)), JSON.stringify(_numeric_only(ui))])
				var spike_frame := Engine.get_process_frames() - 1
				var queue: Dictionary = _bisect_controller.call("get_periodic_hud_projection_queue_debug_snapshot")
				var jobs: Array = []
				for sample: Dictionary in Array(queue.get("phase_samples", [])):
					if int(sample.get("engine_frame", -1)) >= spike_frame - 1:
						jobs.append("%s@%d=%.1fms" % [sample.key, int(sample.engine_frame), float(int(sample.finish_usec) - int(sample.start_usec)) / 1000.0])
				var surf: Dictionary = _bisect_controller.call("get_mission_runtime_surface_timing_debug_snapshot")
				print("HUDJOBS frame=%d proc=%.1fms jobs=%s surf=%s" % [spike_frame, Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, str(jobs), JSON.stringify(_numeric_only(surf))])
		worst = maxf(worst, ms)
	return [count, snappedf(worst, 0.1), frames]


func _bisect_candidates(base: Node, depth: int, out: Array) -> void:
	for child in base.get_children():
		if child.is_processing() or child.is_physics_processing():
			out.append(child)
		if depth > 0:
			_bisect_candidates(child, depth - 1, out)


var _bisect_controller: Node = null


static func _numeric_only(d: Dictionary) -> Dictionary:
	var out := {}
	for k in d:
		var v = d[k]
		if v is int or v is float:
			if float(v) >= 1000.0 or not String(k).ends_with("usec"):
				out[k] = v
		elif v is Dictionary:
			var inner := _numeric_only(v)
			if not inner.is_empty():
				out[k] = inner
	return out


## ---- HUD-Durchgänge in Ruhe (SB_ZOOM_BISECT=1 SB_ZOOM_HUDPROF=2): jede Projektion mit Teilzeiten,
## getrennt nach leichtem Durchgang (alle 0,35 s) und primary_secondary (schwerer Auftrag).
func _hud_pass_profile(controller: Node, seconds: float) -> void:
	controller.call("set_mission_visible_frame_timing_debug_enabled", true)
	var last_count := -1
	var passes := {"leicht": [], "primary_secondary": []}
	var start := Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < int(seconds * 1000.0):
		await process_frame
		var ui: Dictionary = controller.call("get_mission_ui_refresh_timing_debug_snapshot")
		var count := int(ui.get("invocation_count", -1))
		if count == last_count or count < 0:
			continue
		last_count = count
		var scopes: Dictionary = Dictionary(ui.get("scopes_usec", {}))
		var kind := "primary_secondary" if scopes.has("secondary_strategic_text_usec") else "leicht"
		var entry := {"total": int(ui.get("total_usec", 0)), "scopes": scopes, "proj": Dictionary(ui.get("projection_scopes_usec", {})), "calls": Dictionary(ui.get("projection_build_calls", {}))}
		passes[kind].append(entry)
	controller.call("set_mission_visible_frame_timing_debug_enabled", false)
	# Einzelne Bausteine je 20-mal direkt (nur Darstellung): Mittel in ms.
	var bench := []
	for fn in ["_refresh_tactical_stance_panel", "_apply_fireteam_panel_action_button_contract", "_ensure_fireteam_status_panel", "_ensure_fireteam_phase_panel",
			"_refresh_fireteam_status_panel", "_refresh_fireteam_phase_panel", "_build_fireteam_status_text", "_refresh_mission_dropship_panel",
			"_build_visible_door_authority_command_line", "_build_station_route_run_readout_snapshot", "_get_review_session_identity_snapshot",
			"build_station_scenario_identity_body_snapshot", "_build_native_player_readout_context", "_build_mission_combat_hud_detail_tooltip_text",
			"_build_selected_fireteam_live_decision_detail_tooltip", "_build_mission_combat_hud_density_snapshot", "_refresh_mission_identity_session_badge",
			"_refresh_mission_team_chip_label", "_refresh_tactical_event_log_panel", "_apply_block_labels", "_sync_unit_tactical_stance_badges"]:
		if not controller.has_method(fn):
			bench.append("%s=fehlt" % fn)
			continue
		var t0 := Time.get_ticks_usec()
		for i in range(20):
			controller.call(fn)
		bench.append("%s=%.2f" % [fn, float(Time.get_ticks_usec() - t0) / 20000.0])
	print("HUDBENCH ", ", ".join(bench))
	var vis := []
	for path in [String(controller.get("command_feedback_label_path")), controller.get("FIRETEAM_STATUS_LABEL_PATH"), controller.get("STRATEGIC_STATUS_LABEL_PATH"),
			controller.get("MISSION_IDENTITY_HEADER_LABEL_PATH"), controller.get("MISSION_IDENTITY_BODY_LABEL_PATH"), controller.get("FIRETEAM_INFO_VBOX_PATH"),
			"../TacticalUI/BottomDock", "../TacticalUI/MissionIdentityPanel"]:
		var node := controller.get_node_or_null(NodePath(String(path))) as CanvasItem
		vis.append("%s=%s" % [String(path).get_file(), "fehlt" if node == null else str(node.is_visible_in_tree())])
	var stance: Node = controller.call("_ensure_tactical_stance_panel")
	vis.append("TacticalStancePanel=%s" % (str((stance as CanvasItem).is_visible_in_tree()) if stance is CanvasItem else "fehlt"))
	print("HUDVIS ", ", ".join(vis))
	for kind in passes:
		var list: Array = passes[kind]
		if list.is_empty():
			print("HUDPASS %s keine" % kind)
			continue
		var totals: Array = list.map(func(e): return int(e.total))
		totals.sort()
		var sums := {}
		var maxes := {}
		for e: Dictionary in list:
			for src in [e.scopes, e.proj]:
				for k in src:
					var v = src[k]
					if v is int or v is float:
						sums[k] = int(sums.get(k, 0)) + int(v)
						maxes[k] = maxi(int(maxes.get(k, 0)), int(v))
		var keys: Array = sums.keys()
		keys.sort_custom(func(a, b): return int(sums[a]) > int(sums[b]))
		var top := []
		for k in keys.slice(0, 18):
			top.append("%s=%.1f/%.1f" % [k, float(sums[k]) / list.size() / 1000.0, float(maxes[k]) / 1000.0])
		print("HUDPASS %s n=%d p50=%.1fms max=%.1fms mittel/max: %s" % [kind, list.size(), float(totals[totals.size() / 2]) / 1000.0, float(totals[-1]) / 1000.0, ", ".join(top)])
		print("HUDPASS_CALLS %s %s" % [kind, JSON.stringify(list[-1].calls)])


func _bisect_run(mission: Node) -> void:
	await create_timer(4.0).timeout
	if OS.get_environment("SB_ZOOM_HUDPROF") == "2":
		await _hud_pass_profile(mission.get_node_or_null("TacticalController"), 12.0)
		return
	if OS.get_environment("SB_ZOOM_HUDPROF") == "1":
		_bisect_controller = mission.get_node_or_null("TacticalController")
		_bisect_controller.call("set_mission_visible_frame_timing_debug_enabled", true)
		var r: Array = await _bisect_count(8.0)
		print("HUDPROF spitzen=%d max=%.1f frames=%d" % r)
		return
	var base: Array = await _bisect_count(6.0)
	print("BISECT basis spitzen=%d max=%.1f frames=%d" % base)
	var candidates: Array = []
	_bisect_candidates(mission, 2, candidates)
	_bisect_candidates(root, 0, candidates)
	for node: Node in candidates:
		if not is_instance_valid(node) or node == _flow or node == mission:
			continue
		var proc := node.is_processing()
		var phys := node.is_physics_processing()
		node.set_process(false)
		node.set_physics_process(false)
		var r: Array = await _bisect_count(4.0)
		node.set_process(proc)
		node.set_physics_process(phys)
		print("BISECT ohne %s (%s) spitzen=%d max=%.1f frames=%d" % [String(node.get_path()), node.get_class(), r[0], r[1], r[2]])
		await create_timer(0.5).timeout


func _run() -> void:
	_capture_dir = OS.get_environment("SB_CAPTURE_DIR")
	if _capture_dir.is_empty():
		_capture_dir = ProjectSettings.globalize_path("user://karten_zoom")
	DirAccess.make_dir_recursive_absolute(_capture_dir)
	var phase_env := OS.get_environment("SB_ZOOM_PHASE")
	if not phase_env.is_empty():
		_phase = phase_env
	print("ZOOM_DRIVER ", RenderingServer.get_current_rendering_driver_name(), " ", RenderingServer.get_video_adapter_name())
	Engine.time_scale = 4.0
	_configure_entry()
	_flow = FLOW.instantiate(); root.add_child(_flow)
	await process_frame
	_screen = _flow.get_node("HomebaseScreen"); _runtime = _flow.get("_singleplayer_runtime")
	if not await _prepare_initial_base(): await _end(); return
	var operations: Dictionary = _screen.call("get_operations_snapshot")
	var craft: Dictionary = operations.selected_craft
	_craft_id = String(craft.id); _pilot_id = String(craft.pilot_id)
	_team_id = String(Array(craft.payload_fireteam_ids)[0])
	for team: Dictionary in Array(operations.fireteams):
		if String(team.id) == _team_id:
			for unit: Dictionary in Array(team.members): _crew_ids.append(String(unit.id))
	_check(_screen.call("request_operation", "accept_job", {"job_id": "satellite_recovery"}).get("ok", false), "Auftrag 1 annehmen")
	_check(_screen.call("request_operation", "select_destination", {"location_id": "satellite_crash", "job_id": "satellite_recovery"}).get("ok", false), "Ziel Absturzstelle waehlen")
	if not await _launch_and_land("satellite_recovery", "res://maps/satellite_crash_site.json"): await _end(); return
	Engine.time_scale = 1.0
	var mission: Node = _flow.get("_active_mission")
	var view: Node = mission.get_node_or_null("Primary3DView")
	await create_timer(2.5).timeout
	var fps_start := Engine.get_frames_drawn()
	var fps_t := Time.get_ticks_msec()
	await create_timer(2.0).timeout
	print("ZOOM_FPS_RUHE frames=%d in %d ms, fps=%.1f process_ms=%.1f" % [Engine.get_frames_drawn() - fps_start, Time.get_ticks_msec() - fps_t, Engine.get_frames_per_second(), Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0])
	if OS.get_environment("SB_ZOOM_BISECT") == "1":
		await _bisect_run(mission)
		await _end()
		return
	if OS.get_environment("SB_ZOOM_NEBEL") == "2":
		await _nebel_decal_run(view)
		await _end()
		return
	if OS.get_environment("SB_ZOOM_NEBEL") == "1":
		await _nebel_run(view)
		await _end()
		return
	if OS.get_environment("SB_ZOOM_SCHATTEN") == "1":
		await _schatten_run(view)
		await _end()
		return
	if OS.get_environment("SB_ZOOM_TIMING") == "1":
		await _timing_run(view)
		await _end()
		return
	_state(view, "ruhe", true)
	await _shot("ruhe")
	await _hud_shots(mission)
	# Zwei Rasten heraus, dann zwei hinein, dann weit heraus bis zur Grenze.
	_wheel_once(1, false)
	var out1_states := await _watch_after_zoom(view, "heraus1", true)
	await create_timer(0.8).timeout
	_wheel_once(1, true)
	var in1_states := await _watch_after_zoom(view, "hinein1", true)
	await create_timer(0.8).timeout
	_wheel_once(2, false)
	var out_states := await _watch_after_zoom(view, "heraus2", true)
	await create_timer(0.8).timeout
	_wheel_once(2, true)
	var in_states := await _watch_after_zoom(view, "hinein2", true)
	await create_timer(0.8).timeout
	_wheel_once(30, false)
	var far_states := await _watch_after_zoom(view, "ganz_heraus", true)
	var far_size := float(view.call("get_camera_size"))
	var limit := float(view.call("get_camera_zoom_limit"))
	print("ZOOM_LIMIT size=%.1f limit=%.1f" % [far_size, limit])
	_check(is_finite(limit) and far_size <= limit + 0.01, "Herauszoomen endet an einer endlichen Grenze")
	if OS.get_environment("SB_ZOOM_RAND") != "0":
		await _capture_edges(view)
	for list: Array in [out1_states, in1_states, out_states, in_states, far_states]:
		if list.size() > 2:
			var lums: Array = list.filter(func(s): return float(s.lum) >= 0.0).map(func(s): return float(s.lum))
			if lums.is_empty():
				continue
			print("ZOOM_LUM_RANGE %s min=%.3f max=%.3f first=%.3f last=%.3f" % [String(list[0].tag), lums.min(), lums.max(), float(lums[0]), float(lums[-1])])
	print("KARTEN_ZOOM_PROBE passed=%d failed=%d" % [_passed, _failed])
	if is_instance_valid(_flow):
		_flow.queue_free()
	await process_frame
	quit(1 if _failed else 0)


func _end() -> void:
	print("KARTEN_ZOOM_PROBE passed=%d failed=%d" % [_passed, _failed])
	if is_instance_valid(_flow):
		_flow.queue_free()
	await process_frame
	quit(1 if _failed else 0)

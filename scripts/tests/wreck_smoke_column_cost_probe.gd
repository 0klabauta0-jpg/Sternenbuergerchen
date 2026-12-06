extends SceneTree
## Messsonde (Playtest 06.12.2026, Punkt 14): Kosten der Rauchsaeule ueber dem Satellitenwrack.
## Fenster (nicht headless), feste Aufloesung. Abwechselnd Bloecke ohne/mit Saeule (A/B/A/B...), damit fremde Last beide gleich trifft.
## Misst je Block: GPU-Renderzeit des Viewports (RenderingServer), CPU-Prozesszeit, Draw Calls, Teilchenzahl.
## Zwei Blickfaelle: "fern" (Saeule klein am Horizont) und "nah" (Saeule fuellt grosse Bildteile = schlimmste Ueberzeichnung).
## Ausgabe: SMOKE_COST <preset> <blick> ohne_gpu_ms=.. mit_gpu_ms=.. delta_gpu_ms=.. ... und eine Ergebniszeile.

const SMOKE := preload("res://scripts/terrain/wreck_smoke.gd")
const WARMUP_FRAMES := 60
const BLOCK_FRAMES := 240
const BLOCK_PAIRS := 4

var _passed := 0
var _failed := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	await process_frame
	var world := Node3D.new(); root.add_child(world)
	var env := WorldEnvironment.new(); env.environment = Environment.new(); env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.55, 0.5, 0.45); world.add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-50, 30, 0); sun.shadow_enabled = true; world.add_child(sun)
	var ground := MeshInstance3D.new(); var plane := PlaneMesh.new(); plane.size = Vector2(400, 400); ground.mesh = plane; world.add_child(ground)
	var wreck := MeshInstance3D.new(); var box := BoxMesh.new(); box.size = Vector3(2.0, 1.0, 1.5); wreck.mesh = box; wreck.position.y = 0.5; world.add_child(wreck)
	var camera := Camera3D.new(); camera.fov = 50.0; world.add_child(camera)
	var vp_rid: RID = root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp_rid, true)
	var rules: Dictionary = SMOKE.load_rules()
	var presets: Array = []
	for id in ["grey", "column"]:
		if Dictionary(rules.get("presets", {})).has(id): presets.append(id)
	_check(presets.has("grey"), "Preset 'grey' (bestehender Wrackrauch) vorhanden")
	var views := {"fern": [Vector3(0, 38, 60), Vector3(0, 4, 0)], "nah": [Vector3(0, 6, 9), Vector3(0, 6, 0)]}
	for preset_id in presets:
		var smoke: Node3D = SMOKE.build(preset_id, rules)
		smoke.position = Vector3(0, 0.9, 0)
		var parts := smoke.get_node("Particles") as CPUParticles3D
		print("SMOKE_PRESET %s amount=%d lifetime=%.1f steighoehe_ca=%.1f Felder" % [preset_id, parts.amount, parts.lifetime, float(rules.presets[preset_id].speed) * parts.lifetime])
		for view_id in views:
			camera.position = views[view_id][0]; camera.look_at(views[view_id][1])
			var off := {"gpu": 0.0, "cpu": 0.0, "draws": 0.0}; var on := {"gpu": 0.0, "cpu": 0.0, "draws": 0.0}
			for pair in BLOCK_PAIRS:
				if smoke.get_parent() != null: world.remove_child(smoke)
				_acc(off, await _measure_block(vp_rid))
				world.add_child(smoke)
				_acc(on, await _measure_block(vp_rid))
			if smoke.get_parent() != null: world.remove_child(smoke)
			for d in [off, on]:
				for k in d: d[k] = d[k] / BLOCK_PAIRS
			print("SMOKE_COST %s %s ohne_gpu_ms=%.3f mit_gpu_ms=%.3f delta_gpu_ms=%.3f ohne_cpu_ms=%.3f mit_cpu_ms=%.3f delta_cpu_ms=%.3f draws_ohne=%.0f draws_mit=%.0f" % [
				preset_id, view_id, off.gpu, on.gpu, on.gpu - off.gpu, off.cpu, on.cpu, on.cpu - off.cpu, off.draws, on.draws])
			_check(on.gpu - off.gpu < 0.5, "%s/%s: Mehrkosten GPU unter 0,5 ms (%.3f ms)" % [preset_id, view_id, on.gpu - off.gpu])
			_check(on.draws - off.draws <= 2.0, "%s/%s: hoechstens 2 zusaetzliche Draw Calls (%.0f)" % [preset_id, view_id, on.draws - off.draws])
		smoke.free()
	print("=== RESULTS: %d passed, %d failed ===" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _measure_block(vp_rid: RID) -> Dictionary:
	for i in WARMUP_FRAMES: await process_frame
	var gpu := 0.0; var cpu := 0.0; var draws := 0.0
	for i in BLOCK_FRAMES:
		await process_frame
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(vp_rid)
		cpu += RenderingServer.viewport_get_measured_render_time_cpu(vp_rid) + Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
		draws += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
	return {"gpu": gpu / BLOCK_FRAMES, "cpu": cpu / BLOCK_FRAMES, "draws": draws / BLOCK_FRAMES}


func _acc(target: Dictionary, sample: Dictionary) -> void:
	for k in sample: target[k] += float(sample[k])


func _check(ok: bool, message: String) -> void:
	if ok: _passed += 1; print("PASS: " + message)
	else: _failed += 1; print("FAIL: " + message)

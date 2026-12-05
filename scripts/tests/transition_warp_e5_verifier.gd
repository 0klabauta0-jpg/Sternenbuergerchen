extends SceneTree
## Prüfer für den Warp-Übergang (Paket E5). Läuft in wenigen Sekunden.
##   godot --headless --path . -s res://scripts/tests/transition_warp_e5_verifier.gd
## Mit Standbildern (ohne --headless, Vulkan):
##   godot --path . --resolution 1920x1080 -s res://scripts/tests/transition_warp_e5_verifier.gd -- --shots=<ordner>

const SCENE_PATH: String = "res://scenes/ui/transition_warp.tscn"

var _passed: int = 0
var _failed: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	if ok:
		_passed += 1
		print("PASS: ", label)
	else:
		_failed += 1
		print("FAIL: ", label)


func _spawn(free_on_finish: bool = true) -> TransitionWarp:
	var packed: PackedScene = load(SCENE_PATH) as PackedScene
	var node: TransitionWarp = packed.instantiate() as TransitionWarp
	node.free_on_finish = free_on_finish
	root.add_child(node)
	node.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return node


func _run() -> void:
	await process_frame
	var shots_dir: String = ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			shots_dir = arg.substr(8)

	# 1) Laden
	var packed: PackedScene = load(SCENE_PATH) as PackedScene
	_check(packed != null, "Szene lädt")
	var probe: TransitionWarp = _spawn(false)
	await process_frame
	_check(probe != null, "Wurzel ist TransitionWarp")
	for child in ["Background", "Streaks", "WarpPoint", "Ship", "Engines", "Flash"]:
		_check(probe.has_node(child), "Knoten vorhanden: " + child)
	_check(probe.background_texture != null, "Hintergrundebene gesetzt")
	_check(probe.duration >= TransitionWarp.DURATION_MIN and probe.duration <= TransitionWarp.DURATION_MAX, "Dauer im Rahmen 1,5–2,5 s (%.2f)" % probe.duration)

	# Parallaxe: Schiff legt mehr Weg zurück als der Hintergrund.
	probe.progress = 0.0
	var bg0: Vector2 = (probe.get_node("Background") as Control).position
	var ship0: Vector2 = probe.ship_position
	probe.progress = 0.6
	var bg1: Vector2 = (probe.get_node("Background") as Control).position
	var ship1: Vector2 = probe.ship_position
	_check(bg0 != bg1, "Hintergrund bewegt sich")
	_check(ship0.distance_to(ship1) > bg0.distance_to(bg1) * 3.0, "Schiff bewegt sich deutlich stärker (Parallaxe)")
	# Silhouette: klein und weit weg, beschleunigt, streckt sich, Triebwerke werden heller, Warplinien erst beim Eintritt.
	probe.progress = 0.0
	_check(probe.ship_length > 0.0 and probe.ship_length < probe.size.x * 0.1, "Silhouette klein (%.0f px)" % probe.ship_length)
	var idle_a: float = probe.engine_intensity(0.10)
	var idle_b: float = probe.engine_intensity(0.13)
	var accel: float = probe.engine_intensity(TransitionWarp.WARP_ENTRY)
	_check(absf(idle_a - idle_b) > 0.01, "Triebwerke flackern (%.2f / %.2f)" % [idle_a, idle_b])
	_check(accel > idle_a * 1.8, "Triebwerke werden beim Beschleunigen heller (%.2f > %.2f)" % [accel, idle_a])
	_check(is_equal_approx(probe.ship_stretch(0.1), 1.0) and probe.ship_stretch(TransitionWarp.WARP_ENTRY) > 1.3, "Silhouette streckt sich beim Beschleunigen")
	_check(probe.warplet_strength(0.3) < 0.01 and probe.warplet_strength(0.75) > 0.9, "Warplinien erst ab Warp-Eintritt")
	probe.progress = 0.10
	var pos_a: Vector2 = probe.ship_position
	probe.progress = 0.15
	var slow: float = pos_a.distance_to(probe.ship_position)
	probe.progress = 0.50
	var pos_b: Vector2 = probe.ship_position
	probe.progress = 0.55
	_check(pos_b.distance_to(probe.ship_position) > slow * 1.8, "Silhouette beschleunigt")
	probe.progress = TransitionWarp.FLASH_PEAK
	_check((probe.get_node("Flash") as ColorRect).color.a > 0.9, "Warpblitz am Höhepunkt")
	probe.progress = 0.2
	_check((probe.get_node("Flash") as ColorRect).color.a < 0.01, "Kein Blitz zu Beginn")

	if shots_dir != "":
		DirAccess.make_dir_recursive_absolute(shots_dir)
		for step in [[0.0, "anfang"], [0.50, "beschleunigen"], [0.74, "warp_eintritt"], [0.87, "aufblitzen"], [0.90, "blitz"]]:
			probe.progress = float(step[0])
			await process_frame
			await process_frame
			await RenderingServer.frame_post_draw
			var img: Image = root.get_texture().get_image()
			var path: String = shots_dir.path_join("transition_warp_%s.png" % String(step[1]))
			_check(img != null and img.save_png(path) == OK, "Standbild gespeichert: " + path)
	probe.queue_free()

	# 2) Reduzierte Bewegung: endet sofort
	UiMotion.set_reduced(true)
	var reduced: TransitionWarp = _spawn(true)
	await process_frame
	var reduced_result: Array = []
	reduced.finished.connect(func(skipped: bool) -> void: reduced_result.append(skipped))
	reduced.play()
	_check(reduced_result == [true], "Reduzierte Bewegung: finished(true) sofort im play()-Aufruf")
	_check(reduced.is_done() and not reduced.is_playing(), "Reduzierte Bewegung: kein Abspielen")
	await process_frame
	_check(not is_instance_valid(reduced), "Reduzierte Bewegung: Übergang hat sich entfernt")
	UiMotion.set_reduced(false)

	# 3) Esc überspringt und wird verbraucht
	var esc_node: TransitionWarp = _spawn(false)
	await process_frame
	var esc_result: Array = []
	esc_node.finished.connect(func(skipped: bool) -> void: esc_result.append(skipped))
	esc_node.play()
	_check(esc_node.is_playing(), "Esc-Fall: läuft nach play()")
	await process_frame
	var key := InputEventKey.new()
	key.keycode = KEY_ESCAPE
	key.physical_keycode = KEY_ESCAPE
	key.pressed = true
	root.push_input(key)
	await process_frame
	_check(esc_result == [true], "Esc überspringt: finished(true)")
	_check(esc_node.is_done() and esc_node.progress == 1.0, "Esc: Endzustand gesetzt")
	esc_node.queue_free()

	# 4) Klick überspringt
	var click_node: TransitionWarp = _spawn(true)
	await process_frame
	var click_result: Array = []
	click_node.finished.connect(func(skipped: bool) -> void: click_result.append(skipped))
	click_node.play()
	await process_frame
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = root.get_visible_rect().size * 0.5
	click.global_position = click.position
	root.push_input(click)
	await process_frame
	_check(click_result == [true], "Klick überspringt: finished(true)")
	await process_frame
	_check(not is_instance_valid(click_node), "Klick: Übergang hat sich entfernt")

	# 5) Volllauf endet von selbst (Kurzdauer 1,5 s)
	var full: TransitionWarp = _spawn(false)
	full.duration = TransitionWarp.DURATION_MIN
	await process_frame
	var full_result: Array = []
	full.finished.connect(func(skipped: bool) -> void: full_result.append(skipped))
	var started_ms: int = Time.get_ticks_msec()
	full.play()
	while full_result.is_empty() and Time.get_ticks_msec() - started_ms < 4000:
		await process_frame
	var took: float = float(Time.get_ticks_msec() - started_ms) / 1000.0
	_check(full_result == [false], "Volllauf: finished(false)")
	_check(took >= 1.4 and took <= 2.6, "Volllauf: Dauer %.2f s im Rahmen" % took)
	_check(full.modulate.a < 0.01, "Volllauf: am Ende ausgeblendet")
	full.queue_free()

	print("=== RESULTS: %d passed, %d failed ===" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)

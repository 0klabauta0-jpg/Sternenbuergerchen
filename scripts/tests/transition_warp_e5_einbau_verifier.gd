extends SceneTree
## E5-Einbau (05.12.2026), kurzer Kriterienpruefer (unter 60 s) fuer den Warpblitz am Ende des Ladebildschirms:
## - Der Blitz kommt erst, wenn die Zielszene steht (nie waehrend is_loading), und startet im Verlauf ab 0.8.
## - Das Laden wird nicht laenger: loading_finished kommt im selben Bild wie ohne Uebergang; ist die Uebergangsszene noch
##   nicht im Hintergrund geladen, entfaellt der Blitz ohne Warten.
## - Er endet von selbst nach hoechstens 2,5 s, Klick ueberspringt ihn, bei reduzierter Bewegung entfaellt er.
## Das Abheben an der Basis prueft boarding_liftoff_d12_verifier (+ _reduced).
## Aufruf: godot --headless --path . -s res://scripts/tests/transition_warp_e5_einbau_verifier.gd
## Bilder (ohne --headless): godot --path . --resolution 1920x1080 -s res://scripts/tests/transition_warp_e5_einbau_verifier.gd -- --shots=<ordner>
const TARGET_PATH: String = "user://transition_warp_e5_einbau_target.tscn"
const WARP_SCENE: String = "res://scenes/ui/transition_warp.tscn"
const MAX_FRAMES: int = 2000
var passed := 0
var failed := 0
var _finished_frame: int = -1
var _frame: int = 0
var _shots_dir: String = ""
var _shot_marks: Array = []


func _init() -> void:
	call_deferred("_run")


func _check(ok: bool, label: String) -> void:
	if ok:
		passed += 1
		print("PASS: ", label)
	else:
		failed += 1
		print("FAIL: ", label)


func _on_loading_finished(_path: String, _error: int) -> void:
	_finished_frame = _frame


func _run() -> void:
	root.size = Vector2i(1920, 1080)
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			_shots_dir = arg.trim_prefix("--shots=")
			DirAccess.make_dir_recursive_absolute(_shots_dir)
	await process_frame
	var service: Node = root.get_node_or_null("SceneLoadingService")
	_check(service != null and service.has_method("is_finish_warp_active"), "Ladedienst kennt den Warpblitz am Ende")
	if service == null:
		_done()
		return
	service.connect("loading_finished", _on_loading_finished)
	# Zielszene: sichtbare Flaeche mit Beschriftung, damit im Bild erkennbar ist, was unter dem Blitz erscheint.
	var target := ColorRect.new()
	target.name = "WarpEinbauTarget"
	target.color = Color("#24343A")
	target.size = Vector2(1920, 1080)
	var label := Label.new()
	label.name = "Hinweis"
	label.text = "Zielszene steht (Prüfbild)"
	label.position = Vector2(80, 80)
	label.add_theme_font_size_override("font_size", 40)
	target.add_child(label)
	label.owner = target
	var packed := PackedScene.new()
	packed.pack(target)
	ResourceSaver.save(packed, TARGET_PATH)
	target.free()
	UiMotion.set_reduced(false)

	# 1) Kalt: Die Uebergangsszene laedt erst mit diesem Ladevorgang an. Nie ein Blitz waehrend des Ladens, kein Warten.
	var cold: Dictionary = await _load_and_watch(service, false)
	_check(bool(cold.ok), "kalt: Laden endet")
	_check(not bool(cold.warp_while_loading), "kalt: kein Warpblitz waehrend des Ladens")
	_check(int(cold.finish_lag) == 0, "kalt: loading_finished kommt im Bild, in dem das Laden endet (Abstand %d)" % int(cold.finish_lag))
	print("E5_EINBAU kalt: Blitz=%s" % str(cold.warp_seen))

	# Uebergangsszene im Hintergrund fertig werden lassen (wie bei einem echten mehrsekuendigen Laden).
	var t_wait := Time.get_ticks_msec()
	while not ResourceLoader.has_cached(WARP_SCENE) and ResourceLoader.load_threaded_get_status(WARP_SCENE) == ResourceLoader.THREAD_LOAD_IN_PROGRESS and Time.get_ticks_msec() - t_wait < 10000:
		await process_frame

	# 2) Warm: Blitz erscheint genau beim Ende des Ladens, startet ab 0.8, erreicht den Blitz und endet selbst.
	if not _shots_dir.is_empty():
		_shot_marks = [[0.0, "ladeende_0_ladebildschirm"], [0.84, "ladeende_1_warplinien"], [0.895, "ladeende_2_blitz"], [0.95, "ladeende_3_ausblenden"], [2.0, "ladeende_4_zielszene"]]
	var warm: Dictionary = await _load_and_watch(service, false)
	_shot_marks = []
	_check(bool(warm.ok), "warm: Laden endet")
	_check(bool(warm.warp_seen), "warm: Warpblitz erscheint am Ende des Ladebildschirms")
	_check(not bool(warm.warp_while_loading), "warm: Warpblitz erst nach Bereitschaft der Szene (nie waehrend is_loading)")
	_check(int(warm.first_warp_frame) == int(warm.finished_frame), "warm: Blitz startet im Bild von loading_finished (Bild %d / %d)" % [int(warm.first_warp_frame), int(warm.finished_frame)])
	_check(int(warm.finish_lag) == 0, "warm: Laden wird nicht laenger (Abstand %d)" % int(warm.finish_lag))
	_check(float(warm.first_progress) >= 0.79, "warm: Verlauf startet ab 0.8 (%.2f)" % float(warm.first_progress))
	_check(float(warm.max_flash) > 0.85, "warm: knochenweisser Blitz erreicht (Deckung %.2f)" % float(warm.max_flash))
	_check(bool(warm.ended) and float(warm.lifetime_ms) <= 2500.0, "warm: endet von selbst nach hoechstens 2,5 s (%.0f ms)" % float(warm.lifetime_ms))
	_check(not bool(warm.skipped), "warm: Volllauf meldet finished(false)")
	_check(not bool(service.call("is_finish_warp_active")), "warm: Uebergang ist danach entfernt")

	# 3) Klick ueberspringt.
	var skip: Dictionary = await _load_and_watch(service, true)
	_check(bool(skip.warp_seen) and bool(skip.ended) and bool(skip.skipped), "Klick ueberspringt den Warpblitz (finished(true))")
	_check(float(skip.lifetime_ms) < 200.0, "Ueberspringen beendet sofort (%.0f ms)" % float(skip.lifetime_ms))

	# 4) Reduzierte Bewegung: kein Warpblitz.
	UiMotion.set_reduced(true)
	var reduced: Dictionary = await _load_and_watch(service, false)
	UiMotion.set_reduced(false)
	_check(bool(reduced.ok) and not bool(reduced.warp_seen), "reduzierte Bewegung: kein Warpblitz")
	_done()


## Laedt die kleine Zielszene mit sichtbarem Ladebildschirm und beobachtet Bild fuer Bild Ladezustand und Uebergang.
func _load_and_watch(service: Node, click_to_skip: bool) -> Dictionary:
	var out := {"ok": false, "warp_seen": false, "warp_while_loading": false, "first_warp_frame": -1, "finished_frame": -1,
		"finish_lag": -1, "first_progress": -1.0, "max_flash": 0.0, "ended": false, "lifetime_ms": 0.0, "skipped": false}
	_finished_frame = -1
	_frame = 0
	var err: int = int(service.call("change_scene", TARGET_PATH, {"force_threaded": true, "show_immediately": true}))
	if err != OK:
		return out
	var load_end_frame: int = -1
	var warp: Control = null
	var warp_start_ms: int = 0
	var signal_result: Array = []
	for i in MAX_FRAMES:
		var loading: bool = bool(service.call("is_loading"))
		await _maybe_shot(service, loading)
		if not loading and load_end_frame < 0:
			load_end_frame = _frame
		var active: Control = service.call("get_finish_warp")
		if active != null:
			if loading:
				out.warp_while_loading = true
			if warp == null:
				warp = active
				warp_start_ms = Time.get_ticks_msec()
				out.warp_seen = true
				out.first_warp_frame = _frame
				out.first_progress = float(warp.get("progress"))
				warp.connect("finished", func(skipped: bool) -> void: signal_result.append(skipped))
				if click_to_skip:
					var click := InputEventMouseButton.new()
					click.button_index = MOUSE_BUTTON_LEFT
					click.pressed = true
					click.position = Vector2(960, 540)
					root.push_input(click)
			var flash: ColorRect = warp.get_node_or_null("Flash") as ColorRect if is_instance_valid(warp) else null
			if flash != null:
				out.max_flash = maxf(float(out.max_flash), flash.color.a)
		if not signal_result.is_empty() and not bool(out.ended):
			out.ended = true
			out.skipped = bool(signal_result[0])
			out.lifetime_ms = float(Time.get_ticks_msec() - warp_start_ms)
		if load_end_frame >= 0 and (warp == null and _frame - load_end_frame > 30 or bool(out.ended) and not bool(service.call("is_finish_warp_active"))):
			break
		await process_frame
		_frame += 1
	out.ok = load_end_frame >= 0 and _finished_frame >= 0
	out.finished_frame = _finished_frame
	# _finish setzt is_loading und meldet loading_finished in einem Aufruf; beobachtet wird ab dem naechsten Bild.
	out.finish_lag = load_end_frame - _finished_frame - 1 if out.ok else -1
	if int(out.first_warp_frame) >= 0:
		out.first_warp_frame = int(out.first_warp_frame) - 1
	return out


## Bildbeleg (nur mit --shots): Ladebildschirm, dann der Warpblitz an festen Verlaufsstellen, dann die Zielszene.
func _maybe_shot(service: Node, loading: bool) -> void:
	if _shot_marks.is_empty() or DisplayServer.get_name() == "headless":
		return
	var mark: Array = _shot_marks[0]
	var warp: Control = service.call("get_finish_warp")
	var due: bool = false
	if float(mark[0]) == 0.0:
		due = loading and bool(service.call("is_overlay_visible"))
	elif float(mark[0]) > 1.0:
		due = not loading and warp == null
	else:
		due = warp != null and float(warp.get("progress")) >= float(mark[0])
	if not due:
		return
	_shot_marks.pop_front()
	await RenderingServer.frame_post_draw
	var path: String = _shots_dir.path_join(String(mark[1]) + ".jpg")
	root.get_texture().get_image().save_jpg(path, 0.85)
	print("SHOT ", path, " progress=", float(warp.get("progress")) if is_instance_valid(warp) else -1.0)


func _done() -> void:
	print("=== RESULTS: %d passed, %d failed ===" % [passed, failed])
	quit(1 if failed > 0 else 0)

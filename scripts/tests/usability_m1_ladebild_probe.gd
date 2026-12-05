extends SceneTree
## Usability M1 Paket D, D6 (05.12.2026): Ladebildschirm beim Wechsel ins Spiel (wie Hauptmenü „Kampagne“: meta_layer_test.tscn).
## Misst sichtbar (ohne --headless, --resolution 1920x1080): angezeigte Prozente über die Zeit, längste Bildlücke (Einfrieren) und
## die [ladezeit]-Abschnitte des Dienstes; prüft Palette (UiTokens) und dass sich die Anzeige während des Ladens bewegt.
## Bild nach SB_CAPTURE_DIR. Abschluss: === RESULTS: N passed, M failed ===

const TARGET := "res://scenes/meta/meta_layer_test.tscn"

var _checks := 0
var _failed: PackedStringArray = []


func _initialize() -> void:
	call_deferred("_run")


func _check(passed: bool, message: String) -> void:
	_checks += 1
	if passed:
		print("PASS: ", message)
	else:
		_failed.append(message)


func _run() -> void:
	await process_frame
	await process_frame
	var capture_dir := OS.get_environment("SB_CAPTURE_DIR")
	if capture_dir.is_empty():
		capture_dir = ProjectSettings.globalize_path("user://usability_d")
	DirAccess.make_dir_recursive_absolute(capture_dir)
	var service: Node = root.get_node_or_null("SceneLoadingService")
	_check(service != null, "D6: Ladedienst vorhanden")
	if service == null:
		_end()
		return
	var error: int = int(service.call("change_scene", TARGET, {"tip_context": "campaign", "show_immediately": true, "force_threaded": true}))
	_check(error == OK, "D6: Wechsel angenommen (%d)" % error)
	var started := Time.get_ticks_msec()
	var last := started
	var longest_gap := 0
	var longest_gap_at := 0
	var shown_values: Array[String] = []
	var captured := false
	var overlay: CanvasLayer = null
	var percent_label: Label = null
	var bar: Range = null
	while bool(service.call("is_loading")) and Time.get_ticks_msec() - started < 120000:
		await process_frame
		var now := Time.get_ticks_msec()
		if now - last > longest_gap:
			longest_gap = now - last
			longest_gap_at = now - started
		last = now
		overlay = service.get("_overlay") as CanvasLayer
		percent_label = service.get("_percent_label") as Label
		bar = service.get("_bar") as Range
		if percent_label != null and overlay != null and overlay.visible:
			var shown := "%s/%.1f" % [percent_label.text, bar.value if bar != null else -1.0]
			if shown_values.is_empty() or shown_values[shown_values.size() - 1] != shown:
				shown_values.append(shown)
				if shown_values.size() == 1 or shown_values[shown_values.size() - 2].get_slice("/", 0) != percent_label.text:
					print("D6_SHOWN +%d ms %s" % [now - started, shown])
			if not captured and now - started >= 1500:
				captured = true
				await RenderingServer.frame_post_draw
				var image := root.get_texture().get_image()
				if image != null:
					var path := capture_dir.path_join("d6_ladebild_1920.png")
					image.save_png(path)
					print("CAPTURE ", path, " ", image.get_size())
				# Palette: Hintergrund und Schrift aus UiTokens (Petrol / Creme), nicht Schwarzblau mit Standardtheme.
				var background := overlay.get_node_or_null("Background") as ColorRect
				_check(background != null and background.color == UiTokens.INK, "D6: Hintergrund in Spielpalette (%s)" % (background.color.to_html(false) if background != null else "-"))
				var title := service.get("_title_label") as Label
				_check(title != null and title.has_theme_font_override("font") and title.get_theme_color("font_color") == UiTokens.TEXT, "D6: Titel mit Spielschrift und Creme-Farbe")
	var total := Time.get_ticks_msec() - started
	print("D6_SUMMARY gesamt=%d ms laengste_bildluecke=%d ms bei +%d ms anzeigen=%d" % [total, longest_gap, longest_gap_at, shown_values.size()])
	# Die Anzeige bewegt sich während des Ladens: mindestens drei verschiedene Werte, bevor 90 % erreicht sind.
	var moving := 0
	for entry in shown_values:
		var value := float(entry.get_slice("/", 1))
		if value < 90.0:
			moving += 1
	_check(moving >= 3, "D6: Fortschritt bewegt sich vor dem Szenenwechsel (%d Werte unter 90 %%: %s)" % [moving, ", ".join(shown_values.slice(0, 8))])
	_end()


func _end() -> void:
	for failure in _failed:
		print("FAIL: ", failure)
	print("=== RESULTS: %d passed, %d failed ===" % [_checks - _failed.size(), _failed.size()])
	quit(0 if _failed.is_empty() and _checks > 0 else 1)

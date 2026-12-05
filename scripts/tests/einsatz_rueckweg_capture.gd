extends "res://scripts/tests/playtest_bedienfaelle_landing_base.gd"
## Bildbeleg zu docs/tasks/EINSATZ_RUECKWEG_STERNKARTE_2026_12_05.md. Nur ohne --headless sinnvoll:
##   <godot> --path . --rendering-method forward_plus --rendering-driver vulkan --resolution 1280x720 -s res://scripts/tests/einsatz_rueckweg_capture.gd
## Echter Kampagnenweg bis zur Landung auf satellite_crash_site, dann Einsatzleiste "Heimatbasis" (Aufnahme 1: Basisleiste mit
## "Zum Einsatz") und Basisleiste "Sternkarte" (Aufnahme 2: Marker am Einsatzort und Ortspanel). Wegwerfprofil Pflicht.

const OUT_DIR := "res://docs/qa/einsatz_rueckweg_20261205/"

func _shot(file_name: String) -> void:
	for i in 4: await process_frame
	await RenderingServer.frame_post_draw
	var image: Image = root.get_texture().get_image()
	var path := ProjectSettings.globalize_path(OUT_DIR + file_name)
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var error := image.save_png(path)
	_check(error == OK and image.get_width() > 0, "Aufnahme %s (%dx%d)" % [file_name, image.get_width(), image.get_height()])
	print("AUFNAHME ", path)

func _run() -> void:
	if DisplayServer.get_name() == "headless":
		_check(false, "Bildbeleg braucht ein echtes Fenster (ohne --headless)")
		await _finish(); return
	if not await _prepare_campaign():
		await _finish(); return
	if not _check(await _launch_and_land("satellite_recovery", "res://maps/satellite_crash_site.json"), "Echte Landung"):
		await _finish(); return
	Engine.time_scale = 1.0
	var mission: Node = _flow.get("_active_mission")
	var base_entry: Button = mission.find_child("EinsatzLeiste", true, false).call("entry_button", "base")
	base_entry.pressed.emit()
	await create_timer(1.5, true, false, true).timeout
	var presenter: Node = _screen.get("_operations_presenter")
	if presenter != null: presenter.call("set_nav_collapsed", false)
	await create_timer(1.0, true, false, true).timeout
	var entry: Button = _screen.find_child("ReturnToMission", true, false) as Button
	_check(entry != null and entry.is_visible_in_tree(), "Basisleiste zeigt 'Zum Einsatz'")
	# Grundlage fuer Kriterium 11: Platz des Namens in der ausgeklappten Leiste gegen "Zum Einsatz: <Ort>".
	var name_label: Label = entry.find_child("Name", true, false) as Label if entry != null else null
	if name_label != null:
		var font: Font = name_label.get_theme_font("font")
		var font_size: int = name_label.get_theme_font_size("font_size")
		for text: String in ["Zum Einsatz", "Zum Einsatz: Aschental", "Zum Ort: Handelsposten", "Zum Einsatz: Rebellenlager", "Zum Ort: Shady Research Lab", "Zum Einsatz: Shady Research Lab"]:
			print("LEISTE_NAME platz=%d text='%s' breite=%d" % [int(name_label.size.x), text, int(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x)])
	await _shot("01_basisleiste_zum_einsatz_1280x720.png")
	(_screen.find_child("Navigate_map", true, false) as BaseButton).pressed.emit()
	await create_timer(2.0, true, false, true).timeout
	var map_screen: Node = _screen.find_child("RegionMap", true, false).find_child("StarMapScreen", true, false)
	_check(map_screen != null and not Dictionary(map_screen.call("get_presence_snapshot")).is_empty(), "Sternkarte hat Lage")
	var block: Control = map_screen.find_child("Presence_satellite_crash", true, false) as Control
	_check(block != null and block.is_visible_in_tree(), "Ortspanel mit Rueckweg sichtbar")
	await _shot("02_sternkarte_marker_1280x720.png")
	await _finish()

extends SceneTree
## Aufnahmeprobe UI-Schaukasten (Paket O2): startet nur den Schaukasten, kein Spielstart.
## Start (Fenster, nicht kopflos), APPDATA auf einen Wegwerf-Ordner umbiegen:
##   godot.exe --path . -s res://scripts/tests/ui_schaukasten_capture_probe.gd
## Umgebungsvariable SB_UI_OUT = Zielordner der PNG (schaukasten_1920.png, schaukasten_1280.png).
const SIZES: Array[Vector2i] = [Vector2i(1920, 1080), Vector2i(1280, 720)]
const DEFAULT_OUT := "C:/dev/SternenBuergerchen-builds/oberflaeche-2026-11-29/o2_runde_1"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var out_dir := DEFAULT_OUT
	var env_out := OS.get_environment("SB_UI_OUT")
	if not env_out.is_empty():
		out_dir = env_out.replace("\\", "/")
	DirAccess.make_dir_recursive_absolute(out_dir)
	root.mode = Window.MODE_WINDOWED
	root.borderless = true
	root.position = Vector2i(0, 0)
	var shot := (load("res://scripts/ui/ui_schaukasten.gd") as GDScript).new() as Control
	root.add_child(shot)
	var good := 0
	for size: Vector2i in SIZES:
		root.size = size
		for i in 12:
			await process_frame
		await create_timer(0.4, true, false, true).timeout
		await RenderingServer.frame_post_draw
		var image: Image = root.get_texture().get_image()
		var path := "%s/schaukasten_%d.png" % [out_dir, size.x]
		var ok := image != null and not image.is_empty() and image.get_width() == size.x and image.get_height() == size.y
		if ok:
			image.save_png(path)
			good += 1
		print("UI_SCHAUKASTEN_SHOT %s ok=%s visible=%s" % [path.get_file(), ok, str(root.get_visible_rect().size)])
	print("UI_SCHAUKASTEN_DONE shots=%d von %d, Ordner %s" % [good, SIZES.size(), out_dir])
	quit(0 if good == SIZES.size() else 1)

extends SceneTree
## Aufnahmeprobe UI-Schaukasten (Paket O2): startet nur den Schaukasten, kein Spielstart.
## Start (Fenster, nicht kopflos), APPDATA auf einen Wegwerf-Ordner umbiegen:
##   godot.exe --path . -s res://scripts/tests/ui_schaukasten_capture_probe.gd
## Umgebungsvariable SB_UI_OUT = Zielordner der PNG (schaukasten_1920.png, schaukasten_1280.png).
## Paket O3: SB_UI_PHASE=motion nimmt stattdessen die Bewegungstafel auf (bewegung_1920.png); ohne Wert bleibt alles wie in O2.
## Paket O5a-2: SB_UI_PHASE=shell nimmt die Rahmen-Tafel nach Entwurf E1 auf: shell_e1a_1920.png, shell_e1a_1280.png (Leiste zu, nichts
## gewählt) und shell_e1b_1920.png, shell_e1b_1280.png (Smart Mobile als Gerät, Person gewählt, Band).
const SIZES: Array[Vector2i] = [Vector2i(1920, 1080), Vector2i(1280, 720)]
const MOTION_SIZES: Array[Vector2i] = [Vector2i(1920, 1080)]
const DEFAULT_OUT := "C:/dev/SternenBuergerchen-builds/oberflaeche-2026-11-29/o2_runde_1"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var out_dir := DEFAULT_OUT
	var env_out := OS.get_environment("SB_UI_OUT")
	if not env_out.is_empty():
		out_dir = env_out.replace("\\", "/")
	var phase: String = OS.get_environment("SB_UI_PHASE").strip_edges().to_lower()
	var motion: bool = phase == "motion"
	var shell: bool = phase == "shell"
	var sizes: Array[Vector2i] = MOTION_SIZES if motion else SIZES
	var prefix: String = "bewegung" if motion else ("shell" if shell else "schaukasten")
	DirAccess.make_dir_recursive_absolute(out_dir)
	root.mode = Window.MODE_WINDOWED
	root.borderless = true
	root.position = Vector2i(0, 0)
	var shot := (load("res://scripts/ui/ui_schaukasten.gd") as GDScript).new() as Control
	if motion:
		shot.set("motion_only", true)
	if shell:
		shot.set("shell_only", true)
	root.add_child(shot)
	var good := 0
	# Phase shell: je Größe zwei Zustände (E1a, E1b) = shell_e1a_1920.png, shell_e1a_1280.png, shell_e1b_1920.png, shell_e1b_1280.png.
	var states: Array[String] = [""]
	if shell:
		states = ["e1a", "e1b"]
	var total: int = sizes.size() * states.size()
	for state: String in states:
		for size: Vector2i in sizes:
			root.size = size
			if shell:
				shot.call("shell_apply_state", state)
			for i in 12:
				await process_frame
			await create_timer(0.4, true, false, true).timeout
			await RenderingServer.frame_post_draw
			var image: Image = root.get_texture().get_image()
			var path := "%s/%s_%d.png" % [out_dir, prefix, size.x]
			if shell:
				path = "%s/shell_%s_%d.png" % [out_dir, state, size.x]
			var ok := image != null and not image.is_empty() and image.get_width() == size.x and image.get_height() == size.y
			if ok:
				image.save_png(path)
				good += 1
			print("UI_SCHAUKASTEN_SHOT %s ok=%s visible=%s" % [path.get_file(), ok, str(root.get_visible_rect().size)])
	print("UI_SCHAUKASTEN_DONE shots=%d von %d, Ordner %s" % [good, total, out_dir])
	quit(0 if good == total else 1)

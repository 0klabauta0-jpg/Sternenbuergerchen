extends SceneTree
## Diagnoseprobe (PRUEFFEHLER_KLAERUNG_2026_12_04, Fall 3): laedt die Kulissen-GLBs ohne
## Kulissenbesitzer. SB_PROBE_MODE = threaded (Request + blockierendes Get), poll (bis LOADED
## warten, dann Get) oder sync (load). Mit --verbose im Wegwerfprofil mehrfach starten und
## "Leaked instance" beim Beenden zaehlen. Keine Pruefung mit PASS/FAIL, nur Messung.
const GUARD = preload("res://scripts/tests/review2_isolated_user_guard.gd")
const K: GDScript = preload("res://scripts/terrain/landscape_kulisse.gd")

func _initialize() -> void:
	if GUARD.require_isolated_user_data(): call_deferred("_run")

func _run() -> void:
	var mode := OS.get_environment("SB_PROBE_MODE")
	var held: Array = []
	for key in K.TYPES:
		var path: String = K.DIR + String(K.TYPES[key]["file"])
		if not ResourceLoader.exists(path): continue
		if mode == "sync":
			held.append(load(path))
			continue
		if ResourceLoader.load_threaded_request(path) != OK:
			print("REQUEST_FAILED ", path)
			continue
		if mode == "poll":
			while ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				OS.delay_msec(5)
		held.append(ResourceLoader.load_threaded_get(path))
	print("LOADER_PROBE mode=%s loaded=%d" % [mode, held.size()])
	held.clear()
	await process_frame
	quit(0)

extends SceneTree
## D6 Messprobe (05.12.2026): neue Kampagne kopflos wie der Ladedienst im Fenster: Startanfrage, Vorabbau anstossen (falls vorhanden),
## Szene laden, instanzieren, in den Baum haengen (_ready) und zehn Bilder. Gibt je Durchgang eine Zeile "MESSUNG ..." aus.
## SB_D6_DURCHGAENGE=2 misst einen zweiten Basisaufbau in derselben Sitzung (Fortsetzen aus dem Menue, Neuladen).
## Aufruf: godot --headless --path . -s res://scripts/tests/basis_ladezeit_d6_probe.gd (mit eigenem APPDATA: die Probe speichert den Startstand).
const SCENE := "res://scenes/meta/meta_layer_test.tscn"
const BASE_NAV := "res://scripts/meta/base_interior_navigation.gd"
const SCREEN := "res://scripts/meta/homebase_screen.gd"


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	root.size = Vector2i(1920, 1080)
	await process_frame
	var runs: int = maxi(1, int(OS.get_environment("SB_D6_DURCHGAENGE"))) if not OS.get_environment("SB_D6_DURCHGAENGE").is_empty() else 1
	for run in runs:
		await _measure(run + 1)
	quit(0)


func _measure(run: int) -> void:
	load("res://scripts/meta/game_start_contract.gd").request_start(self, "campaign", "new")
	var t0 := Time.get_ticks_usec()
	var nav: GDScript = load(BASE_NAV)
	var screen_script: GDScript = load(SCREEN)
	var sha_before := int(screen_script.get("source_sha256_compute_count")) if screen_script.get("source_sha256_compute_count") != null else -1
	var prefetch := false
	if nav.has_method("request_prefetch_for_start"):
		prefetch = bool(nav.call("request_prefetch_for_start", self))
	var packed: PackedScene = load(SCENE)
	var t1 := Time.get_ticks_usec()
	var flow: Node = packed.instantiate()
	var t2 := Time.get_ticks_usec()
	root.add_child(flow)
	var t3 := Time.get_ticks_usec()
	var frame_ms: Array = []
	for i in 10:
		var f0 := Time.get_ticks_usec()
		await process_frame
		frame_ms.append(snappedf(float(Time.get_ticks_usec() - f0) / 1000.0, 0.1))
	var map_ms: Variant = nav.get("last_load_map_usec")
	var sha_after: Variant = screen_script.get("source_sha256_compute_count")
	print("KARTE durchgang=%d load_map_ms=%s treffer=%s pruefsummen=%s" % [run, str(float(map_ms) / 1000.0) if map_ms != null else "-",
		str(nav.get("prefetch_hit_count")), str(int(sha_after) - sha_before) if sha_after != null and sha_before >= 0 else "-"])
	print("MESSUNG durchgang=%d vorabbau=%s laden_ms=%.1f instanz_ms=%.1f ready_ms=%.1f bilder_ms=%s" % [run, prefetch, (t1 - t0) / 1000.0, (t2 - t1) / 1000.0, (t3 - t2) / 1000.0, str(frame_ms)])
	var screen: Node = flow.get_node_or_null("HomebaseScreen")
	if screen != null and OS.get_environment("SB_D6_DETAIL") == "1":
		var mp: Control = screen.get_node_or_null("Panel/Margin/VBox/MissionPanel")
		print("DETAIL karte=", screen.get("_selected_mission_map_path"), " missionpanel_sichtbar=", mp.is_visible_in_tree() if mp else null)
	flow.queue_free()
	for i in 3:
		await process_frame

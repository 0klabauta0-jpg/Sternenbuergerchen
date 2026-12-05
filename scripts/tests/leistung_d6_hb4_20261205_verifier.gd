extends SceneTree
## Leistung D6/HB4 (05.12.2026), kurzer Kriterienpruefer (eine neue Kampagnen-Basis, unter 60 s):
## D6: Der Ladedienst stoesst den Bau der feinen Basiskarte im Hintergrund an; der Basisaufbau uebernimmt ihn ohne Wartezeit,
##     die Briefing-Pruefsummen werden je Datei nur einmal gerechnet, ein erneuter Briefing-Aufbau nutzt den Schnappschuss-Cache,
##     und _ready bleibt im Zeitbudget (kopflos; vorher 28-35 s gemessen).
## HB4: Bei eingeschalteten, unveraenderten Hinweisen werden die Ausweichflaechen nicht mehr periodisch gerechnet;
##     ein Anlass (Fenstergroesse, Hinweise aus) rechnet sie neu.
## Mit eigenem APPDATA starten: die neue Kampagne speichert ihren Startstand.
const SCENE := "res://scenes/meta/meta_layer_test.tscn"
const BASE_NAV: GDScript = preload("res://scripts/meta/base_interior_navigation.gd")
const SCREEN_SCRIPT: GDScript = preload("res://scripts/meta/homebase_screen.gd")
const READY_BUDGET_MSEC := 26000.0
const MAIN_THREAD_MAP_BUDGET_MSEC := 50.0

var passed := 0
var failed := 0


func check(ok: bool, label: String) -> bool:
	if ok:
		passed += 1
		print("PASS: ", label)
	else:
		failed += 1
		print("FAIL: ", label)
	return ok


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	root.size = Vector2i(1920, 1080)
	await process_frame
	load("res://scripts/meta/game_start_contract.gd").request_start(self, "campaign", "new")
	# Wie SceneLoadingService.change_scene: Vorabbau anstossen, dann die Szene laden (im Fenster laeuft das im Hintergrund).
	check(BASE_NAV.request_prefetch_for_start(self), "D6 Kampagnenstart stoesst den Vorabbau der Basiskarte an")
	var packed: PackedScene = load(SCENE)
	# Ladebildschirm-Zeit nachbilden: hoechstens 15 s auf den Vorabbau warten (gemessen rund 4 s).
	var wait_start := Time.get_ticks_msec()
	while not BASE_NAV.is_prefetch_ready() and Time.get_ticks_msec() - wait_start < 15000:
		await process_frame
	check(BASE_NAV.is_prefetch_ready(), "D6 Vorabbau ist waehrend der Ladezeit fertig")
	var hits_before: int = BASE_NAV.prefetch_hit_count
	var sha_before: int = SCREEN_SCRIPT.source_sha256_compute_count
	var flow: Node = packed.instantiate()
	var t0 := Time.get_ticks_usec()
	root.add_child(flow)
	var ready_ms := float(Time.get_ticks_usec() - t0) / 1000.0
	var map_ms := float(BASE_NAV.last_load_map_usec) / 1000.0
	var sha_count: int = SCREEN_SCRIPT.source_sha256_compute_count - sha_before
	print("D6_MESSUNG ready_ms=%.1f load_map_ms=%.1f treffer=%d pruefsummen=%d" % [ready_ms, map_ms, BASE_NAV.prefetch_hit_count - hits_before, sha_count])
	check(BASE_NAV.prefetch_hit_count == hits_before + 1, "D6 Basisaufbau uebernimmt die vorab gebaute Karte")
	check(map_ms <= MAIN_THREAD_MAP_BUDGET_MSEC, "D6 load_map auf dem Hauptfaden <= %d ms (%.1f ms)" % [int(MAIN_THREAD_MAP_BUDGET_MSEC), map_ms])
	check(not BASE_NAV.has_pending_prefetch(), "D6 Vorabbau ist abgeholt (kein offener Auftrag)")
	check(sha_count > 0 and sha_count <= 8, "D6 Briefing-Pruefsummen je Quelldatei einmal (%d)" % sha_count)
	check(ready_ms <= READY_BUDGET_MSEC, "D6 Basis-_ready im Budget <= %d ms (%.1f ms)" % [int(READY_BUDGET_MSEC), ready_ms])
	for i in 20:
		await process_frame
	var screen: Node = flow.get_node_or_null("HomebaseScreen")
	if check(screen != null, "Kampagnen-Basis mit Bildschirm steht"):
		_check_briefing_cache(screen)
	await _check_hb4(flow)
	flow.queue_free()
	for i in 3:
		await process_frame
	print("=== RESULTS: %d passed, %d failed ===" % [passed, failed])
	quit(1 if failed > 0 else 0)


func _check_briefing_cache(screen: Node) -> void:
	var before: Dictionary = Dictionary(screen.get("_mission_briefing_panel_snapshot")).duplicate(true)
	var sha_before: int = SCREEN_SCRIPT.source_sha256_compute_count
	screen.set("_mission_briefing_source_signature", "")
	screen.set("_mission_briefing_panel_snapshot", {})
	var t0 := Time.get_ticks_usec()
	screen.call("_update_mission_briefing_panel")
	var ms := float(Time.get_ticks_usec() - t0) / 1000.0
	var after: Dictionary = screen.get("_mission_briefing_panel_snapshot")
	print("D6_BRIEFING erneut_ms=%.1f" % ms)
	check(not before.is_empty() and after == before, "D6 erneuter Briefing-Aufbau liefert denselben Schnappschuss")
	check(ms < 1000.0, "D6 erneuter Briefing-Aufbau aus dem Cache < 1000 ms (%.1f ms)" % ms)
	check(SCREEN_SCRIPT.source_sha256_compute_count == sha_before, "D6 unveraenderte Quelldateien werden nicht neu gehasht")


func _check_hb4(flow: Node) -> void:
	var tutorial: Node = flow.get("_campaign_tutorial")
	if not check(is_instance_valid(tutorial), "HB4 Kampagnen-Hilfe ist da"):
		return
	var hints: Object = tutorial.get("_hint_arrows")
	check(bool(hints.call("is_enabled")), "HB4 Hinweise sind eingeschaltet")
	# Einschwingen (erster Schritt, Kartenplatz), dann 2,5 s ohne Aenderung: die alte Drossel haette rund 5 Mal gerechnet.
	var settle := Time.get_ticks_msec()
	while Time.get_ticks_msec() - settle < 1000:
		await process_frame
	var count_before: int = int(tutorial.get("_avoid_compute_count"))
	var idle := Time.get_ticks_msec()
	var frames := 0
	while Time.get_ticks_msec() - idle < 2500:
		await process_frame
		frames += 1
	var idle_computes: int = int(tutorial.get("_avoid_compute_count")) - count_before
	print("HB4_LEERLAUF rechnungen=%d bilder=%d" % [idle_computes, frames])
	check(frames > 10 and idle_computes == 0, "HB4 unveraenderte Hinweise: keine Rechnung in 2,5 s (%d)" % idle_computes)
	# Anlass Fenstergroesse: einmal neu rechnen.
	root.size = Vector2i(1600, 900)
	for i in 6:
		await process_frame
	var resized: int = int(tutorial.get("_avoid_compute_count")) - count_before - idle_computes
	print("HB4_ANLASS groesse rechnungen=%d" % resized)
	check(resized >= 1, "HB4 Fenstergroesse rechnet die Ausweichflaechen neu")
	root.size = Vector2i(1920, 1080)
	for i in 3:
		await process_frame
	# Anlass Hinweise aus: Ausweichflaechen leer.
	var arrow: Object = tutorial.get("_hint_arrow")
	hints.call("set_enabled", false)
	arrow.set("avoid_rects", [Rect2(1, 1, 5, 5)] as Array[Rect2])
	tutorial.call("_refresh_arrow_avoid")
	check(Array(arrow.get("avoid_rects")).is_empty(), "HB4 Hinweise aus: Ausweichflaechen werden sofort leer gerechnet")
	hints.call("set_enabled", true)

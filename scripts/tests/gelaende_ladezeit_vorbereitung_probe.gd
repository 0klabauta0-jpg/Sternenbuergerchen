extends SceneTree
## Ladezeit Landschaft (29.11.2026): misst die Kartenvorbereitung (configure_terrain_resource_prefill, wie meta_layer_flow beim Anflug)
## auf der Satelliten-Karte. Kopflos, aendert nichts. Umgebung: SB_GELAENDE_LANDSCHAFT=0|1, SB_GELAENDE_FAEDEN=0|1.
## Ausgabe: VORBEREITUNG status=.. stuecke=a/b ms=.. bilder=.. je_stueck_ms=.. (Grenze im Spiel: TERRAIN_PREPARATION_TIMEOUT_MSEC 180000).
const VIEW = preload("res://scripts/terrain/terrain_map_3d_view.gd")
const MAP := "res://maps/satellite_crash_site.json"
const MAX_MSEC := 400000


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var map = load("res://scripts/terrain/terrain_map_data.gd").load_from_file(MAP)
	var view = VIEW.new()
	root.add_child(view)
	var t0 := Time.get_ticks_msec()
	view.configure_terrain_resource_prefill(map)
	var configure_ms := Time.get_ticks_msec() - t0
	var frames := 0
	var snap: Dictionary = {}
	var marks := {}
	while Time.get_ticks_msec() - t0 < MAX_MSEC:
		await process_frame
		frames += 1
		snap = view.get_terrain_resource_preparation_snapshot()
		var prepared := int(snap.get("prepared_chunks", 0))
		for mark in [500, 1000, 1500, 2000]:
			if prepared >= mark and not marks.has(mark):
				marks[mark] = Time.get_ticks_msec() - t0
		if String(snap.get("status", "")) in ["ready", "failed", "cancelled"]:
			break
	var total_ms := Time.get_ticks_msec() - t0
	var prepared := int(snap.get("prepared_chunks", 0))
	print("VORBEREITUNG landschaft=%s faeden=%s status=%s stuecke=%d/%d ms=%d configure_ms=%d bilder=%d je_stueck_ms=%.1f marken=%s grund=%s" % [
		OS.get_environment("SB_GELAENDE_LANDSCHAFT"), OS.get_environment("SB_GELAENDE_FAEDEN"), str(snap.get("status", "")), prepared,
		int(snap.get("expected_chunks", 0)), total_ms, configure_ms, frames, float(total_ms - configure_ms) / maxf(float(prepared), 1.0), str(marks),
		str(snap.get("reason", ""))])
	if view.has_method("get_load_profile"):
		print("PROFIL vorbereitung ", view.call("get_load_profile"))
	var field = view.get("_landscape_field")
	if field != null:
		print("PROFIL feld regionen=%d regionen_ms=%.1f backen_ms=%.1f" % [int(field.region_build_count), float(field.region_build_usec) / 1000.0, float(field.bake_msec)])
	view.queue_free()
	await process_frame
	print("VORBEREITUNG_PROBE_DONE")
	quit(0)

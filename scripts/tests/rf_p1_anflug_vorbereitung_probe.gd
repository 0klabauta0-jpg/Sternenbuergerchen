extends SceneTree
## Reviewfix P1 (30.11.2026): Anflugvorbereitung wie meta_layer_flow._begin_space_approach/_finish_space_approach, kopflos.
## Ablauf: Karte im Thread parsen (TERRAIN_MAP_DATA.load_from_file), dann versteckte Ansicht + configure_terrain_resource_prefill,
## jedes Bild den Vorbereitungsstand abfragen bis ready/failed.
## Misst getrennt: Parsen (Faden, Wandzeit), Hauptthread-Bilder waehrend des Parsens, synchroner Anteil des configure-Aufrufs,
## Zeit bis Einrichtung fertig (Phase "Stuecke"), Gesamtdauer, Hauptthread-Bildzeiten ab Anflugbeginn (Anzahl, p50, p95, max),
## Teilzeiten aus get_load_profile(), Pruefsumme des fertigen Ressourcen-Zwischenspeichers.
## Umgebung: SB_GELAENDE_LANDSCHAFT, SB_GELAENDE_FAEDEN wie die A4-Proben. Aendert nichts.
## Ausgabe: RF_P1_ANFLUG ... (eine Zeile), PROFIL ..., RF_P1_ANFLUG_DONE
const VIEW = preload("res://scripts/terrain/terrain_map_3d_view.gd")
const MAP_DATA = preload("res://scripts/terrain/terrain_map_data.gd")
const MAP := "res://maps/satellite_crash_site.json"
const MAX_MSEC := 400000


func _init() -> void:
	call_deferred("_run")


static func _percentile(values: Array, p: float) -> float:
	if values.is_empty():
		return 0.0
	var sorted := values.duplicate()
	sorted.sort()
	return float(sorted[clampi(int(ceil(p * float(sorted.size()))) - 1, 0, sorted.size() - 1)])


func _run() -> void:
	var reps := 3
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--wdh="):
			reps = maxi(1, int(arg.trim_prefix("--wdh=")))
	var rows: Array = []
	for rep in reps:
		rows.append(await _one(rep + 1))
	for key in ["gesamt_ms", "vorbereitung_ms", "configure_aufruf_ms", "p95_ms", "max_ms"]:
		var values: Array = []
		for row: Dictionary in rows:
			values.append(float(row[key]))
		print("RF_P1_ANFLUG_ZUSAMMEN %s median=%.1f max=%.1f werte=%s" % [key, _percentile(values, 0.5), _percentile(values, 1.0), str(values)])
	print("RF_P1_ANFLUG_DONE")
	quit(0)


func _one(rep: int) -> Dictionary:
	# Freigaben der vorigen Wiederholung (Ansicht, Karte) liegen ausserhalb der Messung.
	for i in 10:
		await process_frame
	var approach_t0 := Time.get_ticks_usec()
	var frames_all: Array = []
	var frames_parse: Array = []
	var frames_prep: Array = []
	# 1. Parsen im Faden (wie meta_layer_flow).
	var worker := Thread.new()
	worker.start(Callable(MAP_DATA, "load_from_file").bind(MAP))
	var last := Time.get_ticks_usec()
	while worker.is_alive():
		await process_frame
		var now := Time.get_ticks_usec()
		frames_all.append(float(now - last) / 1000.0)
		frames_parse.append(float(now - last) / 1000.0)
		if now - last > 50000:
			print("RF_P1_PARSEN_LANGES_BILD wdh=%d bild=%d ab_start_ms=%.0f dauer_ms=%.1f" % [rep, frames_parse.size(), float(now - approach_t0) / 1000.0, float(now - last) / 1000.0])
		last = now
	var map = worker.wait_to_finish()
	var parse_ms := float(Time.get_ticks_usec() - approach_t0) / 1000.0
	# 2. Versteckte Ansicht wie meta_layer_flow.
	var prep_t0 := Time.get_ticks_usec()
	var view = VIEW.new()
	view.name = "TerrainResourcePreparation_probe"
	view.hide()
	root.add_child(view)
	view.call("set_authoring_markers_visible", false)
	view.call("configure_terrain_resource_prefill", map)
	var configure_call_ms := float(Time.get_ticks_usec() - prep_t0) / 1000.0
	var setup_done_ms := -1.0
	var snap: Dictionary = {}
	last = Time.get_ticks_usec()
	while Time.get_ticks_usec() - prep_t0 < MAX_MSEC * 1000:
		await process_frame
		var now := Time.get_ticks_usec()
		var dt := float(now - last) / 1000.0
		frames_all.append(dt)
		frames_prep.append(dt)
		if dt > 50.0:
			print("RF_P1_VORB_LANGES_BILD wdh=%d bild=%d ab_vorb_ms=%.0f dauer_ms=%.1f phase=%s" % [rep, frames_prep.size(), float(now - prep_t0) / 1000.0, dt, str(snap.get("setup_phase", "")) if not snap.is_empty() else "-"])
		last = now
		snap = view.call("get_terrain_resource_preparation_snapshot")
		if setup_done_ms < 0.0 and bool(snap.get("setup_complete", true)):
			setup_done_ms = float(now - prep_t0) / 1000.0
		if String(snap.get("status", "")) in ["ready", "failed", "cancelled"]:
			break
	var total_ms := float(Time.get_ticks_usec() - approach_t0) / 1000.0
	var prep_ms := float(Time.get_ticks_usec() - prep_t0) / 1000.0
	# Der synchrone configure-Anteil liegt zwischen dem letzten Parse-Bild und dem ersten Vorbereitungsbild: als eigenes Bild zaehlen.
	frames_all.append(configure_call_ms)
	frames_prep.append(configure_call_ms)
	var checksum := _cache_checksum(view.call("get_prepared_terrain_resource_cache"))
	print("RF_P1_ANFLUG wdh=%d landschaft=%s faeden=%s status=%s stuecke=%d/%d gesamt_ms=%.0f parsen_ms=%.0f vorbereitung_ms=%.0f configure_aufruf_ms=%.1f einrichtung_fertig_ms=%.0f bilder=%d bilder_parsen=%d bilder_vorb=%d p50_ms=%.2f p95_ms=%.2f max_ms=%.1f vorb_p95_ms=%.2f vorb_max_ms=%.1f parsen_max_ms=%.1f pruefsumme=%s kontext=%s grund=%s" % [
		rep, OS.get_environment("SB_GELAENDE_LANDSCHAFT"), OS.get_environment("SB_GELAENDE_FAEDEN"), str(snap.get("status", "")),
		int(snap.get("prepared_chunks", 0)), int(snap.get("expected_chunks", 0)), total_ms, parse_ms, prep_ms, configure_call_ms, setup_done_ms,
		frames_all.size(), frames_parse.size(), frames_prep.size(), _percentile(frames_all, 0.5), _percentile(frames_all, 0.95),
		_percentile(frames_all, 1.0), _percentile(frames_prep, 0.95), _percentile(frames_prep, 1.0), _percentile(frames_parse, 1.0),
		checksum.sum, checksum.context, str(snap.get("reason", ""))])
	var prof: Dictionary = view.call("get_load_profile")
	var keys := prof.keys()
	keys.sort()
	var parts: Array = []
	for key in keys:
		var value = prof[key]
		parts.append("%s=%s" % [key, ("%.1fms" % (float(value) / 1000.0)) if String(key).ends_with("_usec") else str(value)])
	print("PROFIL wdh=%d " % rep, " ".join(parts))
	var field = view.get("_landscape_field")
	if field != null:
		print("PROFIL feld backen_ms=%.1f teile=%s regionen=%d" % [float(field.bake_msec), str(field.bake_parts), int(field.region_build_count)])
	# Lange Bilder (> 50 ms) der Vorbereitung als Verteilung.
	var long_frames := 0
	for value in frames_prep:
		if float(value) > 50.0:
			long_frames += 1
	print("RF_P1_ANFLUG_LANGE_BILDER ueber_50ms=%d" % long_frames)
	view.queue_free()
	await process_frame
	await process_frame
	return {"gesamt_ms": total_ms, "vorbereitung_ms": prep_ms, "configure_aufruf_ms": configure_call_ms,
		"p95_ms": _percentile(frames_all, 0.95), "max_ms": _percentile(frames_all, 1.0)}


## Pruefsumme des Zwischenspeichers: je Stueck (sortiert) die Beschreibung, Ressourcen durch ihren Inhalt ersetzt.
func _cache_checksum(cache) -> Dictionary:
	if cache == null:
		return {"sum": "-", "context": "-"}
	var snap: Dictionary = cache.get_debug_snapshot()
	var chunks: Array = Dictionary(cache.get("_chunks")).keys()
	chunks.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.x < b.x or (a.x == b.x and a.y < b.y))
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	var memo := {}
	for chunk: Vector2i in chunks:
		ctx.update(var_to_bytes(chunk))
		ctx.update(var_to_bytes(_content(cache.get_chunk_descriptor(chunk), memo)))
		ctx.update(var_to_bytes(cache.get_chunk_render_counts(chunk)))
	return {"sum": ctx.finish().hex_encode().substr(0, 16), "context": String(snap.get("context_fingerprint", "")).substr(0, 16)}


func _content(value: Variant, memo: Dictionary) -> Variant:
	if value is Resource:
		var id: int = value.get_instance_id()
		if memo.has(id):
			return memo[id]
		var out: Variant = [value.get_class(), value.resource_path]
		if value is ArrayMesh:
			var parts: Array = [value.get_class()]
			for surface in value.get_surface_count():
				parts.append(var_to_bytes(value.surface_get_arrays(surface)).hex_encode().sha256_text())
				parts.append(_content(value.surface_get_material(surface), memo))
			out = parts
		elif value is MultiMesh:
			var transforms: Array = []
			for index in value.instance_count:
				transforms.append(value.get_instance_transform(index) if value.transform_format == MultiMesh.TRANSFORM_3D else Transform3D())
			out = ["MultiMesh", value.instance_count, _content(value.mesh, memo), var_to_bytes(transforms).hex_encode().sha256_text()]
		memo[id] = out
		return out
	if value is Dictionary:
		var keys: Array = value.keys()
		keys.sort()
		var result: Array = []
		for key in keys:
			result.append([key, _content(value[key], memo)])
		return result
	if value is Array:
		var result: Array = []
		for item in value:
			result.append(_content(item, memo))
		return result
	return value

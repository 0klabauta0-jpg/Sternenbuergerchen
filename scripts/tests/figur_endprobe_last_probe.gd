extends SceneTree
## Lastmessung zur Endprobe (Figuren-Umstellung, 28.11.2026), kopflos.
## Die Oberflaechen-Vorbereitung baut je Bild hoechstens 2 Kartenteile (terrain_map_3d_view.gd,
## _process_terrain_resource_prefill); satellite_crash_site hat 2161 Teile. Die Wanduhr-Grenze ist 180 s
## (meta_layer_flow.gd TERRAIN_PREPARATION_TIMEOUT_MSEC). Was je Bild sonst laeuft, verlaengert sie also direkt.
## Zeilen: KATALOG (Validierung, Bibliotheken), PREFILL modus=... figuren=... bilder=.. ms=.. ms_je_bild=..
## SB_LAST_FIGUREN=12 (Zahl animierter Kampf-Figuren neben der Vorbereitung), SB_LAST_MODI=kenney,tripo,tripo_gewehr

const VIEW := preload("res://scripts/terrain/terrain_map_3d_view.gd")
const CAT := preload("res://scripts/terrain/personnel_model_catalog.gd")
const MAP := preload("res://scripts/terrain/terrain_map_data.gd")
const TEST_UNIT := preload("res://scripts/npc/test_unit.gd")
const MAP_PATH := "res://maps/satellite_crash_site.json"


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var t0 := Time.get_ticks_usec()
	CAT.reset_cache()
	CAT.override_enabled = 1
	var ok := CAT.is_enabled()
	print("KATALOG validierung_ms=%.1f an=%s" % [float(Time.get_ticks_usec() - t0) / 1000.0, str(ok)])
	var data := CAT.load_config()
	for group in ["animation_libraries", "rifle_animation_libraries"]:
		for key in Dictionary(data.get(group, {})).keys():
			var t1 := Time.get_ticks_usec()
			CAT._libraries.erase(key)
			var lib = CAT._get_library(String(key))
			print("KATALOG bibliothek=%s laden_ms=%.1f clips=%d" % [key, float(Time.get_ticks_usec() - t1) / 1000.0, lib.get_animation_list().size() if lib != null else -1])
	var figures := int(OS.get_environment("SB_LAST_FIGUREN")) if OS.get_environment("SB_LAST_FIGUREN").is_valid_int() else 12
	var modes := OS.get_environment("SB_LAST_MODI").split(",", false)
	if modes.is_empty():
		modes = PackedStringArray(["ohne", "kenney", "tripo", "tripo_gewehr"])
	var map = MAP.load_from_file(MAP_PATH)
	for mode in modes:
		await _prefill(map, String(mode), 0 if mode == "ohne" else figures)
	CAT.override_enabled = -1
	CAT.rifle_override = -1
	quit()


func _prefill(map, mode: String, figures: int) -> void:
	CAT.override_enabled = 0 if mode == "kenney" else 1
	CAT.rifle_override = 1 if mode == "tripo_gewehr" else 0
	var resolver: Node = VIEW.new()
	var proxies: Array = []
	var players: Array = []
	var holder := Node3D.new()
	root.add_child(holder)
	var t_build := Time.get_ticks_usec()
	for i in figures:
		var actor: Node2D = TEST_UNIT.new()
		actor.unit_id = "last_%d" % i
		actor.team_id = "team_alpha" if i % 2 == 0 else "team_bravo"
		actor.armor_id = ["suit", "light", "medium", "heavy"][i % 4]
		var proxy: Node3D = resolver.call("_create_unit_proxy", actor)
		proxy.set_meta("unit_id", actor.unit_id)
		holder.add_child(proxy)
		proxies.append(proxy)
		actor.free()
	var build_ms := float(Time.get_ticks_usec() - t_build) / 1000.0
	var view = VIEW.new()
	root.add_child(view)
	view.hide()
	view.set_authoring_markers_visible(false)
	await process_frame
	var started := Time.get_ticks_usec()
	view.configure_terrain_resource_prefill(map)
	var frames := 0
	var anim_usec := 0
	var state: Dictionary = view.get_terrain_resource_preparation_snapshot()
	var deadline := Time.get_ticks_msec() + 240000
	while state.status == "preparing_resources" and Time.get_ticks_msec() < deadline:
		var a0 := Time.get_ticks_usec()
		for proxy in proxies:
			resolver.call("_update_unit_visual_animation", proxy, true, false, 0.016, "lowered", "tactical")
		anim_usec += Time.get_ticks_usec() - a0
		await process_frame
		frames += 1
		state = view.get_terrain_resource_preparation_snapshot()
	var ms := float(Time.get_ticks_usec() - started) / 1000.0
	print("PREFILL modus=%s figuren=%d aufbau_ms=%.0f bilder=%d ms=%.0f ms_je_bild=%.2f figuren_ms_je_bild=%.3f status=%s teile=%d/%d" % [mode, figures, build_ms, frames, ms, ms / maxf(float(frames), 1.0), float(anim_usec) / 1000.0 / maxf(float(frames), 1.0), String(state.status), int(state.get("prepared_chunks", 0)), int(state.get("expected_chunks", 0))])
	view.cancel_terrain_resource_prefill()
	view.queue_free()
	holder.queue_free()
	resolver.free()
	await process_frame
	await process_frame

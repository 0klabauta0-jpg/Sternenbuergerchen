extends SceneTree
## Bildbeleg (Playtest 06.12.2026, Punkt 14): Rauchsaeule ueber dem Satellitenwrack in der echten 3D-Kartenansicht des Satellitenorts.
## "fern": Blick vom Landepad, Landepad und Satellit im Bild (wie der Spieler nach dem Absetzen); "nah": am Satelliten.
## --variant=before tauscht die Saeule gegen die alte kleine Wolke "grey" (Stand vor der Aenderung), --variant=after zeigt die Saeule.
## --preset=<id> --keep_scale=0|1 zeigt ein anderes Preset an derselben Stelle (Bildvergleich grey/black); Dateiname traegt den variant-Text.
## godot --rendering-method forward_plus --path . -s res://scripts/tests/wreck_smoke_column_capture_probe.gd -- --out=<ordner> --variant=after
## Kein HUD, keine Einheiten; Ablauf und Beschriftungen prueft satellite_direct_polisa_verifier.

const VIEW = preload("res://scripts/terrain/terrain_map_3d_view.gd")
const MAP = preload("res://scripts/terrain/terrain_map_data.gd")
const SMOKE = preload("res://scripts/terrain/wreck_smoke.gd")
const SIZE := Vector2i(1280, 720)
const MAP_PATH := "res://maps/satellite_crash_site.json"


func _initialize() -> void:
	create_timer(240.0).timeout.connect(func(): quit(97))
	call_deferred("_run")


func _run() -> void:
	var output := ""; var variant := "after"; var preset := ""; var keep_scale := -1
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="): output = arg.trim_prefix("--out=")
		if arg.begins_with("--variant="): variant = arg.trim_prefix("--variant=")
		if arg.begins_with("--preset="): preset = arg.trim_prefix("--preset=")
		if arg.begins_with("--keep_scale="): keep_scale = int(arg.trim_prefix("--keep_scale="))
	if output.is_empty() or DisplayServer.get_name() == "headless":
		push_error("Fenster und --out=<ordner> noetig."); quit(2); return
	DirAccess.make_dir_recursive_absolute(output)
	root.size = SIZE; root.content_scale_size = SIZE
	var map = MAP.load_from_file(MAP_PATH)
	if map == null: quit(2); return
	var pad: Vector2 = map.get_marker_position("spawn_alpha"); var satellite: Vector2 = map.get_marker_position("satellite_data")
	var view := VIEW.new(); root.add_child(view)
	view.set_mission_atmosphere_enabled(true)
	view.configure_from_map(map)
	view.set_authoring_markers_visible(false)
	await _settle(view, 240)
	var smoke := view.find_child("WreckSmoke_column", true, false) as Node3D
	var grey_count := _count(view, "WreckSmoke_grey")
	print("SMOKE_CAPTURE variant=%s column=%s grey=%d pad=%s satellite=%s" % [variant, str(smoke != null), grey_count, pad, satellite])
	if smoke == null: push_error("Keine Rauchsaeule am Satelliten (Modell nicht geladen?)"); quit(3); return
	print("SMOKE_CAPTURE scale=%s global_pos=%s camera_unit_px=%.1f" % [smoke.global_transform.basis.get_scale(), smoke.global_position, 720.0 / maxf((view.get("_camera") as Camera3D).size, 0.001)])
	# --preset=<id> [--keep_scale=0|1]: an derselben Stelle ein anderes Preset zeigen (Vergleich grey/black alt und neu).
	if variant == "before" and preset.is_empty(): preset = "grey"
	if not preset.is_empty():
		var rules: Dictionary = SMOKE.load_rules()
		if keep_scale >= 0: rules.presets[preset]["keep_scale"] = keep_scale == 1
		var other := SMOKE.build(preset, rules); other.transform = smoke.transform
		smoke.get_parent().add_child(other); smoke.free()
	view.frame_world_positions([pad, satellite], 6.0, 18.0, 1.0e9)
	await _settle(view, 200)
	var ok := _save(view, output.path_join("rauch_fern_%s.png" % variant))
	view.frame_world_positions([satellite], 6.0, 44.0)
	await _settle(view, 200)
	ok = _save(view, output.path_join("rauch_nah_%s.png" % variant)) and ok
	view.free()
	await process_frame
	quit(0 if ok else 2)


func _settle(view: Node, frames: int) -> void:
	for i in frames:
		view.call("_request_viewport_redraw", true)
		await process_frame


func _count(node: Node, node_name: String) -> int:
	var n := 1 if String(node.name) == node_name else 0
	for c in node.get_children(): n += _count(c, node_name)
	return n


func _save(view: Node, target: String) -> bool:
	var camera: Camera3D = view.get("_camera")
	var viewport := camera.get_viewport()
	var image := viewport.get_texture().get_image()
	var ok := image != null and image.save_png(target) == OK
	print("SMOKE_CAPTURE_FILE %s %s camera_size=%.1f" % [target, "OK" if ok else "FEHLER", camera.size])
	return ok

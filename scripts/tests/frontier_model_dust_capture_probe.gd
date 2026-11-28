extends SceneTree
## Aufnahme-Probe Grafik S1 (28.11.2026): Staub der Tripo-Modelle. Nur vorhandener Spielcode, keine Abhaengigkeit von den
## Staub-Dateien: dieselbe Probe laeuft auf dem Stand mit und ohne Staub (Vorher-/Nachher-Bilder).
## Startet MIT Fenster (ohne --headless), beendet sich selbst; harte Obergrenze 480 Sekunden ueber einen Timer.
##
## Umgebungsvariablen:
##   SB_CAPTURE_OUT   (Pflicht) Ausgabeordner fuer die PNG (1280 x 720) und frametime.txt
##   SB_DUST_OVERRIDE (freiwillig, 0|1) schaltet den Staub aus/an (wirkt nur auf dem Stand mit Staub-Code)
##
## Bilder je Motiv bei _camera_size 5.5, 34 und 120: heimatbasis, muellers_farm, shady_lab, templer_posten, requisiten
## (Paket 01, auf die Karte trade_outpost gesetzt: die Requisiten stehen noch auf keiner echten Karte).
## Dazu Bildzeit (10 s, Uebersicht _camera_size 120) auf der groessten Karte und auf der Karte mit Shady Lab;
## Zeile "FRAMETIME map=... mean_ms=... p95_ms=... frames=..." auf stdout und in frametime.txt.
const VIEW = preload("res://scripts/terrain/terrain_map_3d_view.gd")
const MAP = preload("res://scripts/terrain/terrain_map_data.gd")
const SIZE := Vector2i(1280, 720)
const CAMERA_SIZES := [5.5, 34.0, 120.0]
const OUTPOSTS := [
	{"name": "muellers_farm", "id": "muellers_farm", "map": "res://maps/trade_outpost.json", "marker": "spawn_bravo"},
	{"name": "shady_lab", "id": "shady_lab", "map": "res://maps/Ground_Mission02_128x128.json", "marker": "spawn_bravo"},
	{"name": "templer_posten", "id": "templanon", "map": "res://maps/windbruch_outpost.json", "marker": "recon_altfeld"},
]
const PROP_TYPES := [
	"aussenposten_frachtcontainer_01", "aussenposten_fass_01", "aussenposten_kistenstapel_01", "aussenposten_flutlichtmast_01",
	"aussenposten_funkmast_01", "aussenposten_drucktank_01", "aussenposten_barriere_01", "aussenposten_schrotthaufen_01",
	"aussenposten_generator_01",
]
const FRAMETIME_MAPS := [
	"res://maps/station_outpost_192x192.json",
	"res://maps/Ground_Mission02_128x128.json",
]
var _out: String = ""
var _frametime_lines: PackedStringArray = []


func _init() -> void:
	create_timer(480.0).timeout.connect(func() -> void:
		print("CAPTURE_TIMEOUT")
		quit(2))
	call_deferred("_run")


func _grid_of_plane(x: float, z: float) -> Array:
	var gy: int = roundi(z * 4.0 / (sqrt(3.0) * 0.5))
	return [roundi(x * 4.0 - float(gy) * 0.5), gy]


func _save(image: Image, file: String) -> void:
	if image == null or image.is_empty():
		print("CAPTURE_FAIL ", file)
		return
	if image.get_size() != SIZE:
		image.resize(SIZE.x, SIZE.y, Image.INTERPOLATE_LANCZOS)
	var err: int = image.save_png(_out.path_join(file))
	print("CAPTURE ", file, " err=", err, " size=", image.get_size())


func _size_tag(size: float) -> String:
	return "s" + str(size).replace(".", "p")


## Heimatbasis: Aufbau wie structure_models_capture_probe.
func _shot_home(base: Control, motif: String, plane: Vector2, size: float, yaw: float) -> void:
	var view: Node = base.get("_view")
	view.set("_camera_size", size)
	view.set("_camera_yaw_degrees", yaw)
	view.call("focus_world_position", base.call("_world_at_grid", _grid_of_plane(plane.x, plane.y)))
	var vp: SubViewport = base.get("_viewport")
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	for i in 14:
		view.call("_request_viewport_redraw")
		await process_frame
	_save(vp.get_texture().get_image(), "%s_%s.png" % [motif, _size_tag(size)])


func _settle(view: Node) -> void:
	for i in 10:
		await process_frame
	for i in 600:
		if Array(view.get("_regional_pending_chunks")).is_empty():
			break
		await process_frame
	view.call("_request_viewport_redraw", true)
	for i in 4:
		await process_frame


func _shot_map(view: Node, motif: String, focus: Vector2, size: float) -> void:
	view.set("_camera_size", size)
	view.call("focus_world_position", focus)
	view.call("_update_camera_transform")
	var vp: SubViewport = view.get("_subviewport")
	if vp == null:
		print("CAPTURE_FAIL kein Viewport ", motif)
		return
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	for i in 24:
		view.call("_request_viewport_redraw")
		await process_frame
	_save(vp.get_texture().get_image(), "%s_%s.png" % [motif, _size_tag(size)])


func _new_view(map) -> Node:
	var view = VIEW.new()
	root.add_child(view)
	view.set_mission_atmosphere_enabled(true)
	view.configure_from_map(map)
	view.set_authoring_markers_visible(false)
	return view


func _outpost_focus(view: Node, outpost_id: String, map, marker: String) -> Vector2:
	for node in view.find_children("*", "Node3D", true, false):
		if node.has_meta("outpost_structure_id") and String(node.get_meta("outpost_structure_id")) == outpost_id:
			return view.call("_position_3d_to_world", (node as Node3D).global_position)
	print("INFO kein Aussenposten-Modell fuer ", outpost_id, ", nehme Marke ", marker)
	return map.get_marker_position(marker)


func _run() -> void:
	_out = OS.get_environment("SB_CAPTURE_OUT").strip_edges()
	if _out.is_empty():
		print("CAPTURE_FAIL SB_CAPTURE_OUT fehlt")
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(_out)
	root.size = SIZE
	root.content_scale_size = SIZE
	print("INFO SB_DUST_OVERRIDE=", OS.get_environment("SB_DUST_OVERRIDE"))
	await _run_home()
	await _run_outposts()
	await _run_props()
	await _run_frametime()
	var file := FileAccess.open(_out.path_join("frametime.txt"), FileAccess.WRITE)
	if file != null:
		file.store_string("\n".join(_frametime_lines) + "\n")
		file.close()
	print("CAPTURE_DONE")
	quit(0)


func _run_home() -> void:
	load("res://scripts/meta/game_start_contract.gd").request_start(self, "campaign", "new")
	var flow: Node = load("res://scenes/meta/meta_layer_test.tscn").instantiate()
	root.add_child(flow)
	for i in 8:
		await process_frame
	var screen: Node = flow.get_node("HomebaseScreen")
	screen.call("request_operation", "navigate", {"mode": "base"})
	for i in 60:
		await process_frame
	var presenter: Control = screen.get("_operations_presenter")
	var base: Control = presenter.get("_base")
	if base == null or base.get("_view") == null:
		print("CAPTURE_FAIL keine Basisansicht")
	else:
		for size in CAMERA_SIZES:
			await _shot_home(base, "heimatbasis", Vector2(12.2, 6.3), float(size), 24.0)
	flow.queue_free()
	for i in 6:
		await process_frame


func _run_outposts() -> void:
	var by_map: Dictionary = {}
	for shot in OUTPOSTS:
		var list: Array = by_map.get(String(shot.map), [])
		list.append(shot)
		by_map[String(shot.map)] = list
	for map_path in by_map.keys():
		var map = MAP.load_from_file(String(map_path))
		if map == null:
			print("CAPTURE_FAIL Karte ", map_path)
			continue
		var view: Node = _new_view(map)
		await _settle(view)
		for shot in by_map[map_path]:
			var focus: Vector2 = _outpost_focus(view, String(shot.id), map, String(shot.marker))
			for size in CAMERA_SIZES:
				await _shot_map(view, String(shot.name), focus, float(size))
		view.queue_free()
		for i in 6:
			await process_frame


## Requisiten Paket 01: auf trade_outpost in einer Reihe nahe spawn_alpha auf die Kacheln gesetzt (nur diese Probe, nichts gespeichert).
func _run_props() -> void:
	var map = MAP.load_from_file("res://maps/trade_outpost.json")
	var catalog = load("res://scripts/terrain/terrain_tile_catalog.gd").load_from_file()
	if map == null or catalog == null:
		print("CAPTURE_FAIL Karte/Katalog fuer Requisiten")
		return
	var anchor_world: Vector2 = map.get_marker_position("spawn_alpha")
	var anchor := Vector2i.ZERO
	var best: float = INF
	for tile_variant in map.get_tiles():
		var d: float = Vector2(tile_variant.world_position).distance_squared_to(anchor_world)
		if d < best:
			best = d
			anchor = tile_variant.grid_position
	var placed := 0
	var first_world := Vector2.ZERO
	var center_world := Vector2.ZERO
	for i in PROP_TYPES.size():
		var cell := Vector2i(anchor.x + (i % 3) * 8, anchor.y + int(i / 3) * 6)
		var tile = map.get_tile_at_grid(cell)
		if tile == null:
			continue
		if catalog.apply_type_to_tile(tile, String(PROP_TYPES[i])):
			placed += 1
			if placed == 1:
				first_world = tile.world_position
			if i == 4:
				center_world = tile.world_position
	print("INFO Requisiten gesetzt: ", placed, " von ", PROP_TYPES.size())
	if placed == 0:
		return
	if center_world == Vector2.ZERO:
		center_world = first_world
	var view: Node = _new_view(map)
	await _settle(view)
	await _shot_map(view, "requisiten", first_world, 5.5)
	await _shot_map(view, "requisiten", center_world, 34.0)
	await _shot_map(view, "requisiten", center_world, 120.0)
	view.queue_free()
	for i in 6:
		await process_frame


func _run_frametime() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	for map_path in FRAMETIME_MAPS:
		var map = MAP.load_from_file(String(map_path))
		if map == null:
			continue
		var view: Node = _new_view(map)
		await _settle(view)
		var focus: Vector2 = map.get_marker_position("objective_point", map.get_marker_position("spawn_alpha"))
		view.set("_camera_size", 120.0)
		view.call("focus_world_position", focus)
		view.call("_update_camera_transform")
		var vp: SubViewport = view.get("_subviewport")
		if vp != null:
			vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		for i in 30:
			view.call("_request_viewport_redraw", true)
			await process_frame
		var times: Array = []
		var start: int = Time.get_ticks_usec()
		var last: int = start
		while Time.get_ticks_usec() - start < 10000000:
			view.call("_request_viewport_redraw", true)
			await RenderingServer.frame_post_draw
			var now: int = Time.get_ticks_usec()
			times.append(float(now - last) / 1000.0)
			last = now
		times.sort()
		var sum := 0.0
		for t in times:
			sum += float(t)
		var count: int = times.size()
		var mean: float = sum / maxf(float(count), 1.0)
		var p95: float = float(times[int(floor(0.95 * float(count - 1)))]) if count > 0 else 0.0
		var line := "FRAMETIME map=%s dust=%s camera_size=120 mean_ms=%.2f p95_ms=%.2f frames=%d" % [String(map_path).get_file(), OS.get_environment("SB_DUST_OVERRIDE") if OS.get_environment("SB_DUST_OVERRIDE") != "" else "json", mean, p95, count]
		print(line)
		_frametime_lines.append(line)
		view.queue_free()
		for i in 6:
			await process_frame

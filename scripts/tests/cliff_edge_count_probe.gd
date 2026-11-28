extends SceneTree
## Paket K3 (gebrochene Klippen-Oberkante): Dreieckszahl der Klippennetze je Karte, aus (Override 0) und an (Override 1).
## Kopflos startbar: godot_console.exe --headless --path . --script res://scripts/tests/cliff_edge_count_probe.gd
## Zeile je Karte: EDGE_COUNT map=... tris_off=... tris_on=... extra=... load_s=... Ende: EDGE_COUNT_DONE
const VIEW: GDScript = preload("res://scripts/terrain/terrain_map_3d_view.gd")
const MAP: GDScript = preload("res://scripts/terrain/terrain_map_data.gd")
const ENV_NAME := "SB_CLIFF_EDGE_OVERRIDE"
const MAPS := ["res://maps/Ground_Mission01_32x32.json", "res://maps/windbruch_outpost.json", "res://maps/satellite_crash_site.json",
	"res://maps/trade_outpost.json", "res://maps/polisa_station.json"]


func _init() -> void:
	call_deferred("_run")


func _triangles(view: Node) -> int:
	var total := 0
	for node in view.find_children("RegionalCliffFaces*", "MeshInstance3D", true, false):
		var mesh: Mesh = (node as MeshInstance3D).mesh
		if mesh == null:
			continue
		for surface in range(mesh.get_surface_count()):
			var arrays: Array = mesh.surface_get_arrays(surface)
			var indices = arrays[Mesh.ARRAY_INDEX]
			if indices != null and indices.size() > 0:
				total += indices.size() / 3
			else:
				total += arrays[Mesh.ARRAY_VERTEX].size() / 3
	return total


func _build(map, override: String) -> Dictionary:
	OS.set_environment(ENV_NAME, override)
	var started := Time.get_ticks_msec()
	var view = VIEW.new()
	root.add_child(view)
	view.hide()
	view.set_authoring_markers_visible(false)
	await process_frame
	view.configure_from_map(map)
	view.set_process(false)
	var seconds := float(Time.get_ticks_msec() - started) / 1000.0
	var tris := _triangles(view)
	(view as Node).free()
	OS.unset_environment(ENV_NAME)
	return {"tris": tris, "seconds": seconds}


func _run() -> void:
	for map_path in MAPS:
		var map = MAP.load_from_file(String(map_path))
		if map == null:
			print("EDGE_COUNT map=", String(map_path).get_file(), " LOAD_FAIL")
			continue
		var off: Dictionary = await _build(map, "0")
		var on: Dictionary = await _build(map, "1")
		print("EDGE_COUNT map=%s tris_off=%d tris_on=%d extra=%d load_off_s=%.1f load_on_s=%.1f" % [String(map_path).get_file(),
			int(off["tris"]), int(on["tris"]), int(on["tris"]) - int(off["tris"]), float(off["seconds"]), float(on["seconds"])])
	print("EDGE_COUNT_DONE")
	quit(0)

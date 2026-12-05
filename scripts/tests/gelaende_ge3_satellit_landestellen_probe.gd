extends SceneTree
## Review 04.12.2026, GE3: Messprobe fuer die Satellitenkarte (maps/satellite_crash_site.json). Kopflos, aendert keine Projektdatei.
## Je Landepad, Marker (alle Auftragsziele der Satellitenauftraege sind Marker) und Patrouillenpunkt: Massiv-Art, Plateau, Landemitte,
## begehbar, vom Pad zu Fuss erreichbar und landbar (FIELD_LANDING.validate + Plateau-Regel des Einsatzes: auf Randfeld/Oberseite nur
## mit Landemitte). Mit SB_GE3_PROBE_OUT=<Datei> schreibt sie zusaetzlich alle Massivfelder, Landemitten und landbaren Felder als JSON
## (fuer den Vorher/Nachher-Vergleich ausserhalb des Projekts).
## Ausgabe: GE3_SATELLIT_PROBE massifs=.. cells=.. land=.. landable=..
const HEX = preload("res://scripts/terrain/hex_grid.gd")
const TILE = preload("res://scripts/terrain/terrain_tile_data.gd")
const LAYOUT = preload("res://scripts/terrain/massif_layout.gd")
const REG = preload("res://scripts/terrain/terrain_registry.gd")
const FIELD_LANDING = preload("res://scripts/mission/field_landing_contract.gd")
const MAP := "res://maps/satellite_crash_site.json"


func _init() -> void:
	create_timer(600.0).timeout.connect(func() -> void:
		print("GE3_SATELLIT_PROBE_TIMEOUT")
		quit(2))
	call_deferred("_run")


func _xy(v) -> Vector2:
	if typeof(v) == TYPE_DICTIONARY:
		return Vector2(float(v.get("x", 0.0)), float(v.get("y", 0.0)))
	return Vector2(v) if typeof(v) == TYPE_VECTOR2 else Vector2.ZERO


## Landbar wie im Einsatz (_validate_campaign_field_lz ohne Schiffslage): freie ebene Flaeche; auf einem Plateau nur mit Landemitte.
func _landable(registry, lay, cell: Vector2i) -> bool:
	if not bool(FIELD_LANDING.validate(registry, cell, []).get("ok", false)):
		return false
	return not lay.is_top_field(cell) or lay.land_at(cell) == 1


func _run() -> void:
	var map = load("res://scripts/terrain/terrain_map_data.gd").load_from_file(MAP)
	var tiles: Array = Array(map.get_tiles())
	var by_cell := {}
	for tile in tiles:
		by_cell[tile.grid_position] = tile
	var lay = LAYOUT.compute(tiles)
	var registry: Node = REG.new()
	var size: Dictionary = map.get_tile_size()
	registry.configure_iso_grid(map.get_grid_origin(), size.half_width, size.half_height, map.get_grid_topology())
	for tile in tiles:
		registry.register_tile(tile)
	var pad := Vector2i(7, 11)
	var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(MAP))
	var pads: Array = Dictionary(Dictionary(raw).get("singleplayer_site", {})).get("landing_pads", []) if raw is Dictionary else []
	if not pads.is_empty():
		var g: Array = pads[0].get("grid", [7, 11])
		pad = Vector2i(int(g[0]), int(g[1]))
	var seen := {pad: true}
	var queue: Array[Vector2i] = [pad]
	var head := 0
	while head < queue.size():
		var c: Vector2i = queue[head]
		head += 1
		for d in HEX.DIRECTIONS:
			var n: Vector2i = c + d
			if not seen.has(n) and by_cell.has(n) and TILE.allows_step(by_cell[c], by_cell[n]):
				seen[n] = true
				queue.append(n)
	var points := {"landepad satellite_pad_01": pad}
	var presentation: Dictionary = map.get_place_presentation()
	for deck: Dictionary in Array(presentation.get("pads", [])):
		var centre: Array = deck.get("center", [])
		if centre.size() == 2:
			points["deck " + String(deck.get("id", ""))] = HEX.round_axial(HEX.plane_to_axial(Vector2(float(centre[0]), float(centre[1]))))
	var markers: Dictionary = map.get_markers()
	for name in markers.keys():
		# Markerdaten liegen normalisiert unter "position" (get_marker_position), nicht als x/y im Eintrag.
		points["marker " + String(name)] = registry.world_to_grid(map.get_marker_position(String(name)))
	var patrol: Dictionary = map.get_patrol_paths()
	for name in patrol.keys():
		var idx := 0
		for p in patrol[name]:
			points["patrouille %s %d" % [String(name), idx]] = registry.world_to_grid(_xy(p))
			idx += 1
	var names: Array = points.keys()
	names.sort()
	for name in names:
		var c: Vector2i = points[name]
		var tile = by_cell.get(c)
		print("PUNKT %s %s art=%d massiv=%d plateau=%s landemitte=%d begehbar=%s erreichbar=%s landbar=%s" % [String(name), str(c),
			lay.kind_at(c), lay.massif_at(c), str(lay.is_top_field(c)), lay.land_at(c), str(tile != null and bool(tile.walkable)),
			str(seen.has(c)), str(_landable(registry, lay, c))])
	var landable: Array = []
	for tile in tiles:
		if bool(tile.walkable) and _landable(registry, lay, tile.grid_position):
			landable.append([tile.grid_position.x, tile.grid_position.y])
	var landing := 0
	for m: Dictionary in lay.massifs:
		landing += 0 if bool(m["kulisse"]) else 1
	print("GE3_SATELLIT_PROBE massifs=%d landing_massifs=%d cells=%d land=%d landable=%d reachable=%d" % [lay.massifs.size(), landing, lay.cells.size(), lay.land_cells.size(), landable.size(), seen.size()])
	var out_path := OS.get_environment("SB_GE3_PROBE_OUT")
	if not out_path.is_empty():
		var cells: Array = []
		for cell: Vector2i in lay.cells:
			cells.append([cell.x, cell.y, lay.kind_at(cell), lay.massif_at(cell), lay.land_at(cell), 1 if seen.has(cell) else 0])
		var file := FileAccess.open(out_path, FileAccess.WRITE)
		if file != null:
			file.store_string(JSON.stringify({"cells": cells, "landable": landable}))
			file.close()
			print("INFO geschrieben: %s" % out_path)
	registry.free()
	quit(0)

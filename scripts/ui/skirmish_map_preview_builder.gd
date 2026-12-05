extends RefCounted
## Gefecht-Feld im Hauptmenue: liest Karten-, Einsatz- und Katalogdaten (nur lesen) und zeichnet eine Draufsicht.
## Die Draufsicht nutzt dieselbe Weltprojektion wie TerrainRegistry.grid_to_world (Kamera 45°): Ein Rechteck in
## versetzten Zeilen (odd-r) erscheint als Parallelogramm mit Kanten parallel zu den Gebaeudekanten.
## build_preview() ist fuer einen Hintergrund-Thread gedacht (Karten bis 25 MB) und beruehrt keinen Szenenbaum.
## Task: docs/tasks/GEFECHT_KARTENVORSCHAU_STARTKNOPF_2026_12_05.md

const HEX_GRID = preload("res://scripts/terrain/hex_grid.gd")
const CACHE_DIR := "user://cache/skirmish_map_previews"
const CACHE_VERSION := 2
const MAX_IMAGE_SIZE := Vector2i(520, 270)

const SURFACE_COLORS: Dictionary = {
	"ground": Color8(150, 128, 92),
	"rock": Color8(132, 126, 116),
	"sand": Color8(204, 178, 124),
	"road": Color8(96, 94, 90),
	"grass": Color8(118, 138, 84),
	"water": Color8(64, 112, 138),
}
const DEFAULT_SURFACE_COLOR := Color8(140, 124, 98)
const OWN_MARKER_COLOR := Color8(41, 225, 231)
const ENEMY_MARKER_COLOR := Color8(232, 72, 60)
const OBJECTIVE_MARKER_COLOR := Color8(255, 211, 72)
const OUTLINE_COLOR := Color8(7, 31, 41)


## Kleine Angaben ohne Kartendatei: Gegner aus dem Einsatz, Zeitlimit aus dem Katalog.
static func read_summary(entry: Dictionary) -> Dictionary:
	var scenario: Dictionary = _read_dictionary(String(entry.get("scenario", "")))
	var enemy_count := 0
	var group_count := 0
	var enemy_markers: PackedStringArray = []
	for group_variant in Array(scenario.get("enemy_groups", [])):
		if not group_variant is Dictionary:
			continue
		var group: Dictionary = group_variant
		var ids: int = Array(group.get("enemy_ids", [])).size()
		if ids <= 0:
			continue
		enemy_count += ids
		group_count += 1
		var marker := String(group.get("spawn_marker_id", ""))
		if not marker.is_empty() and not enemy_markers.has(marker):
			enemy_markers.append(marker)
	return {
		"title": String(entry.get("title", "")),
		"map_path": String(entry.get("path", "")),
		"enemy_count": enemy_count,
		"enemy_group_count": group_count,
		"enemy_markers": enemy_markers,
		"time_limit_minutes": int(round(float(entry.get("time_limit", 0.0)) / 60.0)),
	}


static func enemy_text(summary: Dictionary) -> String:
	var count := int(summary.get("enemy_count", 0))
	if count <= 0:
		return "Gegner: keine Gegner"
	var groups := int(summary.get("enemy_group_count", 0))
	return "Gegner: %d in %d %s" % [count, groups, "Trupp" if groups == 1 else "Trupps"]


static func size_text(columns: int, rows: int) -> String:
	return "Größe: %d × %d Felder" % [columns, rows]


static func time_text(summary: Dictionary) -> String:
	var minutes := int(summary.get("time_limit_minutes", 0))
	return "Zeitlimit: %d min" % minutes if minutes > 0 else "Zeitlimit: keines"


## Schluessel fuer den Dateicache: Pfad, Groesse und Aenderungszeit der Kartendatei.
static func cache_key(map_path: String) -> String:
	if not FileAccess.file_exists(map_path):
		return ""
	var length := 0
	var file := FileAccess.open(map_path, FileAccess.READ)
	if file != null:
		length = file.get_length()
		file.close()
	return "%s_%d_%d_v%d" % [map_path.get_file().get_basename(), length, FileAccess.get_modified_time(map_path), CACHE_VERSION]


static func load_cached(key: String) -> Dictionary:
	if key.is_empty():
		return {}
	var meta: Dictionary = _read_dictionary("%s/%s.json" % [CACHE_DIR, key])
	var png_path := "%s/%s.png" % [CACHE_DIR, key]
	if meta.is_empty() or not FileAccess.file_exists(png_path):
		return {}
	var image := Image.load_from_file(ProjectSettings.globalize_path(png_path))
	if image == null or image.is_empty():
		return {}
	return {"ok": true, "image": image, "columns": int(meta.get("columns", 0)), "rows": int(meta.get("rows", 0)),
		"tile_count": int(meta.get("tile_count", 0))}


static func store_cached(key: String, result: Dictionary) -> void:
	if key.is_empty() or not bool(result.get("ok", false)):
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(CACHE_DIR))
	var image: Image = result.get("image")
	if image == null or image.save_png("%s/%s.png" % [CACHE_DIR, key]) != OK:
		return
	var file := FileAccess.open("%s/%s.json" % [CACHE_DIR, key], FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify({"columns": result.columns, "rows": result.rows, "tile_count": result.tile_count}))
		file.close()


## Liest die Kartendatei und zeichnet die Draufsicht. Laeuft im Hintergrund-Thread.
static func build_preview(map_path: String, enemy_markers: PackedStringArray) -> Dictionary:
	var data: Dictionary = _read_dictionary(map_path)
	var tiles: Array = Array(data.get("tiles", []))
	if tiles.is_empty():
		return {"ok": false, "reason": "keine Felder"}
	var origin_data: Dictionary = data.get("grid_origin", {})
	var tile_size: Dictionary = data.get("tile_size", {})
	var origin := Vector2(float(origin_data.get("x", 0.0)), float(origin_data.get("y", 0.0)))
	var half := Vector2(float(tile_size.get("half_width", 64.0)), float(tile_size.get("half_height", 32.0)))
	var count := tiles.size()
	var points := PackedVector2Array()
	points.resize(count)
	var colors := PackedColorArray()
	colors.resize(count)
	var bounds := Rect2()
	var min_c := 1 << 30
	var max_c := -(1 << 30)
	var min_r := 1 << 30
	var max_r := -(1 << 30)
	for i in range(count):
		var tile: Dictionary = tiles[i]
		var grid: Dictionary = tile.get("grid_position", {})
		var q := int(grid.get("x", 0))
		var r := int(grid.get("y", 0))
		var column := q + (r >> 1)
		min_c = mini(min_c, column)
		max_c = maxi(max_c, column)
		min_r = mini(min_r, r)
		max_r = maxi(max_r, r)
		var world := grid_to_world(Vector2i(q, r), origin, half)
		points[i] = world
		bounds = Rect2(world, Vector2.ZERO) if i == 0 else bounds.expand(world)
		colors[i] = _tile_color(tile)
	bounds = bounds.grow_individual(half.x, half.y, half.x, half.y)
	var scale: float = minf(float(MAX_IMAGE_SIZE.x) / bounds.size.x, float(MAX_IMAGE_SIZE.y) / bounds.size.y)
	var image_size := Vector2i(maxi(8, ceili(bounds.size.x * scale)), maxi(8, ceili(bounds.size.y * scale)))
	var image := Image.create_empty(image_size.x, image_size.y, false, Image.FORMAT_RGBA8)
	image.fill(Color(0, 0, 0, 0))
	# Jedes Feld als Raute seiner Weltflaeche; kleine Karten bekommen so geschlossene Flaechen ohne Luecken.
	var radius := Vector2(maxf(half.x * scale, 0.6), maxf(half.y * scale, 0.6))
	for i in range(count):
		_fill_diamond(image, (points[i] - bounds.position) * scale, radius, colors[i])
	_draw_markers(image, Dictionary(data.get("markers", {})), enemy_markers, bounds, scale)
	return {"ok": true, "image": image, "columns": max_c - min_c + 1, "rows": max_r - min_r + 1, "tile_count": count}


## Gleiche Rechnung wie TerrainRegistry.grid_to_world fuer Hex-Karten.
static func grid_to_world(grid: Vector2i, origin: Vector2, half: Vector2) -> Vector2:
	var plane: Vector2 = HEX_GRID.axial_to_plane(Vector2(grid))
	return Vector2(origin.x + (plane.x - plane.y) * half.x, origin.y + (plane.x + plane.y) * half.y)


static func _tile_color(tile: Dictionary) -> Color:
	var color: Color = SURFACE_COLORS.get(String(tile.get("surface_type", "")), DEFAULT_SURFACE_COLOR)
	var height := float(tile.get("height_level", 0))
	color = color.darkened(0.28).lerp(color.lightened(0.18), clampf(height / 6.0, 0.0, 1.0))
	if not String(tile.get("object_type_id", "")).is_empty() or not bool(tile.get("walkable", true)):
		color = color.darkened(0.45)
	elif String(tile.get("edge_type", "none")) == "cliff":
		color = color.darkened(0.12)
	return color


static func _fill_diamond(image: Image, centre: Vector2, radius: Vector2, color: Color) -> void:
	var width := image.get_width()
	var height := image.get_height()
	var x0 := maxi(0, floori(centre.x - radius.x))
	var x1 := mini(width - 1, ceili(centre.x + radius.x))
	var y0 := maxi(0, floori(centre.y - radius.y))
	var y1 := mini(height - 1, ceili(centre.y + radius.y))
	if x1 - x0 <= 1 and y1 - y0 <= 1:
		image.set_pixel(clampi(roundi(centre.x), 0, width - 1), clampi(roundi(centre.y), 0, height - 1), color)
		return
	for y in range(y0, y1 + 1):
		var dy := absf(float(y) + 0.5 - centre.y) / radius.y
		if dy > 1.0:
			continue
		for x in range(x0, x1 + 1):
			if absf(float(x) + 0.5 - centre.x) / radius.x + dy <= 1.05:
				image.set_pixel(x, y, color)


static func _draw_markers(image: Image, markers: Dictionary, enemy_markers: PackedStringArray, bounds: Rect2, scale: float) -> void:
	var order: Array = []
	for marker_id: String in markers.keys():
		var color := Color(0, 0, 0, 0)
		if enemy_markers.has(marker_id):
			color = ENEMY_MARKER_COLOR
		elif marker_id == "spawn_alpha":
			color = OWN_MARKER_COLOR
		elif marker_id == "objective_point":
			color = OBJECTIVE_MARKER_COLOR
		if color.a > 0.0 and markers[marker_id] is Dictionary:
			order.append([Dictionary(markers[marker_id]), color])
	for item: Array in order:
		var marker: Dictionary = item[0]
		var centre := (Vector2(float(marker.get("x", 0.0)), float(marker.get("y", 0.0))) - bounds.position) * scale
		_fill_disc(image, centre, 5.0, OUTLINE_COLOR)
		_fill_disc(image, centre, 3.5, item[1])


static func _fill_disc(image: Image, centre: Vector2, radius: float, color: Color) -> void:
	for y in range(floori(centre.y - radius), ceili(centre.y + radius) + 1):
		for x in range(floori(centre.x - radius), ceili(centre.x + radius) + 1):
			if x >= 0 and y >= 0 and x < image.get_width() and y < image.get_height() \
					and Vector2(float(x) + 0.5, float(y) + 0.5).distance_to(centre) <= radius:
				image.set_pixel(x, y, color)


static func _read_dictionary(path: String) -> Dictionary:
	if path.is_empty() or not FileAccess.file_exists(path):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return Dictionary(parsed) if parsed is Dictionary else {}

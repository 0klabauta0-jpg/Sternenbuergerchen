extends SceneTree
## Review 04.12.2026, GE3: massif_layout.gd bricht eine Flutung nach POCKET_MAX_FIELDS Feldern ab und wertet sie als offenes Land.
## Die schon gesehenen Felder bleiben "gesehen"; eine spaetere Flutung behandelt sie wie Wand. Ein Tal, das nur ueber diese Felder mit
## dem offenen Land verbunden ist, wird dann als geschlossene Tasche (Massiv-Oberseite) eingestuft.
## Kuenstliche Karte (nur im Speicher, keine Datei): Rechteck 260 x 260 Felder auf Stufe 1, begehbar. Ein einzelnes Sperrfeld in
## der Ecke startet die erste Flutung. Ein Tal (Wandring aus Sperrfeldern, Stufe 3) mit einer Oeffnung zur Ecke liegt so, dass die
## Obergrenze mitten durch das Tal schneidet. Das Tal ist mit dem offenen Land verbunden und darf nicht als Tasche gelten.
## Gegenprobe: dieselbe Anordnung kleiner (ganze Karte unter der Obergrenze) ergibt keine Tasche.
## Ausgabe: GE3_FLUTUNG_OBERGRENZE passed=N failed=M
## Stand 04.12.2026: bleibt rot, bis die Regel entschieden ist (siehe docs/tasks/GELAENDE_REVIEW_BEFUNDE_2026_12_04.md).
const LAYOUT = preload("res://scripts/terrain/massif_layout.gd")
const TILE = preload("res://scripts/terrain/terrain_tile_data.gd")

var _passed := 0
var _failed := 0


func _init() -> void:
	call_deferred("_run")


func _check(ok: bool, text: String) -> void:
	if ok:
		_passed += 1
	else:
		_failed += 1
	print("%s: %s" % ["PASS" if ok else "FAIL", text])


## size = Kantenlaenge (Felder); v0/v1 = Talrechteck innen (axial q und r von v0 bis v1); Oeffnung auf der Westwand nahe der Ecke.
func _build(size: int, v0: int, v1: int) -> Dictionary:
	var tiles: Array = []
	var valley: Array = []
	for r in size:
		for q in size:
			var tile = TILE.new()
			tile.grid_position = Vector2i(q, r)
			tile.object_type_id = ""
			var wall: bool = (q == v0 - 1 or q == v1 + 1) and r >= v0 - 1 and r <= v1 + 1 \
				or (r == v0 - 1 or r == v1 + 1) and q >= v0 - 1 and q <= v1 + 1
			var opening: bool = q == v0 - 1 and r >= v0 and r <= v0 + 4
			var corner_block: bool = q == 2 and r == 2
			if (wall and not opening) or corner_block:
				tile.walkable = false
				tile.blocks_los = true
				tile.height_level = 3
			else:
				tile.walkable = true
				tile.blocks_los = false
				tile.height_level = 1
			if q >= v0 and q <= v1 and r >= v0 and r <= v1:
				valley.append(Vector2i(q, r))
			tiles.append(tile)
	return {"tiles": tiles, "valley": valley}


func _pocket_cells(layout, cells: Array) -> int:
	var count := 0
	for cell: Vector2i in cells:
		if int(layout.kind_at(cell)) in [LAYOUT.K_TOP, LAYOUT.K_EDGE]:
			count += 1
	return count


func _run() -> void:
	# Gegenprobe unter der Obergrenze: 120 x 120 = 14 400 Felder, Tal mittig, gleiche Oeffnung.
	var small := _build(120, 60, 100)
	var small_layout = LAYOUT.compute(small.tiles)
	var small_pockets := _pocket_cells(small_layout, small.valley)
	_check(small_pockets == 0, "Gegenprobe (14 400 Felder, unter der Obergrenze): offenes Tal ist keine Tasche (%d Taschenfelder)" % small_pockets)
	# Ueber der Obergrenze: 260 x 260 = 67 600 Felder, Tal q/r 150..230 (Abstand zur Ecke 296 bis 456, Obergrenze bei etwa 346).
	var big := _build(260, 150, 230)
	var started := Time.get_ticks_msec()
	var big_layout = LAYOUT.compute(big.tiles)
	var big_pockets := _pocket_cells(big_layout, big.valley)
	print("INFO grosse Karte: %d Felder, Obergrenze %d, Talfelder %d, davon als Tasche %d, Rechnung %d ms" % [big.tiles.size(), LAYOUT.POCKET_MAX_FIELDS, big.valley.size(), big_pockets, Time.get_ticks_msec() - started])
	_check(big.tiles.size() > LAYOUT.POCKET_MAX_FIELDS, "Karte ist groesser als die Flutungs-Obergrenze (%d > %d)" % [big.tiles.size(), LAYOUT.POCKET_MAX_FIELDS])
	_check(big_pockets == 0, "ueber der Obergrenze: mit dem offenen Land verbundenes Tal ist keine Tasche (%d von %d Talfeldern als Tasche)" % [big_pockets, big.valley.size()])
	_check(big_layout.land_cells.is_empty(), "ueber der Obergrenze: keine Landeflaeche im offenen Tal (%d Landemitten)" % big_layout.land_cells.size())
	if _failed > 0:
		print("ERWARTET_ROT: Entscheidung GE3 offen, siehe docs/tasks/GELAENDE_REVIEW_BEFUNDE_2026_12_04.md")
	print("=== RESULTS: %d passed, %d failed ===" % [_passed, _failed])
	print("GE3_FLUTUNG_OBERGRENZE passed=%d failed=%d" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)

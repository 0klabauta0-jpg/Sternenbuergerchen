extends SceneTree
## Review 04.12.2026, GE8: der Regionen-Cache des Hoehenfelds (REGION_CACHE Regionen) darf eine laufend abgefragte Region nicht
## nach Alter verdraengen. Ablauf: eine Einheit steht in Stueck A (Hoehenabfrage je Schritt), die Kamera laesst mehr als
## REGION_CACHE neue Regionen rechnen. Zaehlung: region_build_count bei den Abfragen in A (erwartet 0 Neubauten nach dem ersten).
## Zusaetzlich: Werte einer neu gebauten Region gleich denen der zwischengespeicherten (Cache aendert keine Hoehe).
## Kopflos, liest maps/schaukasten_gelaende.json nur. Ausgabe: GE8_REGIONEN_CACHE passed=N failed=M
const FIELD = preload("res://scripts/terrain/landscape_height_field.gd")
const MAP_DATA = preload("res://scripts/terrain/terrain_map_data.gd")
const MAP := "res://maps/schaukasten_gelaende.json"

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


func _run() -> void:
	var map = MAP_DATA.load_from_file(MAP)
	if map == null:
		_check(false, "Karte laedt")
		_finish()
		return
	var field = FIELD.new()
	field.configure(Array(map.get_tiles()), float(map.get_regional_height_step()), 1.0, {}, String(map.get_map_name()))
	var unit_chunk := Vector2i(2, 2)
	# Punkt in der Mitte von Stueck A (Ebenen-Koordinaten in Feldern).
	var q := float(unit_chunk.x * FIELD.CHUNK + FIELD.CHUNK / 2)
	var r := float(unit_chunk.y * FIELD.CHUNK + FIELD.CHUNK / 2)
	var px := q + r * 0.5
	var pz := r * FIELD.ROW
	_check(field.chunk_of_plane(px, pz) == unit_chunk, "Pruefpunkt liegt in Stueck A %s" % str(unit_chunk))
	var height_first: float = field.height_at(px, pz)
	var builds_in_a := 0
	var other := 0
	var total_new: int = FIELD.REGION_CACHE + 64
	for k in total_new:
		# Kamera: jede Abfrage ein neues Stueck (Raster neben der Karte zaehlt mit, wie die Uebersicht).
		field.region(Vector2i(100 + k % 40, 100 + k / 40))
		other += 1
		if k % 8 == 0:
			var before: int = field.region_build_count
			field.height_at(px, pz)
			builds_in_a += field.region_build_count - before
	print("INFO %d neue Regionen, Abfragen in A: %d Neubauten von A" % [other, builds_in_a])
	_check(builds_in_a == 0, "laufend abgefragte Region A wird nicht verdraengt (%d Neubauten bei %d neuen Regionen, Cache %d)" % [builds_in_a, other, FIELD.REGION_CACHE])
	_check(int(field._regions.size()) <= FIELD.REGION_CACHE, "Cache bleibt begrenzt (%d Regionen, Grenze %d)" % [int(field._regions.size()), FIELD.REGION_CACHE])
	# Eine lange nicht genutzte Region faellt weiterhin heraus.
	var before_old: int = field.region_build_count
	field.region(Vector2i(100, 100))
	_check(field.region_build_count - before_old == 1, "lange ungenutzte Region wird verdraengt und neu gebaut (%d Neubau)" % (field.region_build_count - before_old))
	field.clear_regions()
	_check(is_equal_approx(field.height_at(px, pz), height_first), "neu gebaute Region liefert dieselbe Hoehe (%.5f)" % height_first)
	_finish()


func _finish() -> void:
	print("=== RESULTS: %d passed, %d failed ===" % [_passed, _failed])
	print("GE8_REGIONEN_CACHE passed=%d failed=%d" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)

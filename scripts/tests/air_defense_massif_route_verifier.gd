extends SceneTree
## A4 Schritt 5: Tiefflug umfliegt Massive (scripts/mission/air_defense_approach_plan.gd: approach_route, approach_route_for_layout,
## build_volleys mit ship_ground_at). Kopflos, aendert nichts.
## 1. Ohne Hindernis genau die alten Messpunkte (approach_samples); ohne massif_layout / ohne Datenschalter / bei Normal und Steil alles wie vorher.
## 2. Erfundener Berg (Kreis, Flugverbot): Weg um das Hindernis, kein Messpunkt und keine Strecke im Flugverbot, alle 4 Felder ein Punkt, letzter = LZ,
##    gleiche Eingabe = gleicher Weg; Rueckfall bei zu grossem Umweg und bei keinem Weg (Ueberflug wie heute).
## 3. LZ oben: letzte Strecke ueber dem eigenen Massiv, dort ungedeckt (Flughoehe Terrassenhoehe + 1), ohne die Anhebung waere sie gedeckt.
## 4. Satelliten-Karte (maps/satellite_crash_site.json, echte Massive aus massif_layout.gd): Weg um ein Massiv, LZ auf einer Terrasse, Rueckfall.
## Mit SB_A4_5_DUMP=<Datei> schreibt der Pruefer die Beispielwege als JSON (fuer das Bild im Bericht).
## Ausgabe: MASSIF_ROUTE passed=N failed=M
const PLAN = preload("res://scripts/mission/air_defense_approach_plan.gd")
const HEX = preload("res://scripts/terrain/hex_grid.gd")
const LAYOUT = preload("res://scripts/terrain/massif_layout.gd")
const MAP := "res://maps/satellite_crash_site.json"

var _passed := 0
var _failed := 0
var _heights: Dictionary = {}
var _dump: Dictionary = {"examples": []}


## Erfundener Berg: Kreis Radius 6 um (0,0) ist ein Massiv (Nr. 0), Hoehen von der Mitte nach aussen 9/9/9/9/6/3/2.
class FakeMountain:
	extends RefCounted
	func massif_at(cell: Vector2i) -> int:
		return 0 if HEX.distance(cell, Vector2i.ZERO) <= 6 else -1
	static func height(cell: Vector2i) -> int:
		var d: int = HEX.distance(cell, Vector2i.ZERO)
		if d <= 3:
			return 9
		return {4: 6, 5: 3, 6: 2}.get(d, 0)


func _init() -> void:
	create_timer(500.0).timeout.connect(func() -> void:
		print("MASSIF_ROUTE_TIMEOUT")
		quit(2))
	call_deferred("_run")


func _check(ok: bool, text: String) -> bool:
	if ok:
		_passed += 1
	else:
		_failed += 1
		print("FAIL ", text)
	return ok


func _plane(cell: Vector2i) -> Vector2:
	return HEX.axial_to_plane(Vector2(cell))


func _height_real(cell: Vector2i) -> int:
	return int(_heights.get(cell, 0))


func _height_fake(cell: Vector2i) -> int:
	return FakeMountain.height(cell)


## Alle Felder, die die Strecke streift (fein abgetastet), im Flugverbot? allowed = Massiv, das ueberflogen werden darf (-1 keins).
func _polyline_violations(points: Array, layout, allowed: int) -> int:
	var bad := 0
	for index in range(1, points.size()):
		var a: Vector2 = points[index - 1]
		var b: Vector2 = points[index]
		var count: int = int(ceil(a.distance_to(b) / 0.05))
		for step in range(count + 1):
			var cell: Vector2i = PLAN.plane_to_cell(a.lerp(b, float(step) / float(maxi(count, 1))))
			var m: int = int(layout.massif_at(cell))
			if m >= 0 and m != allowed:
				bad += 1
	return bad


func _sample_violations(samples: Array, layout, allowed: int) -> int:
	var bad := 0
	for sample in samples:
		var m: int = int(layout.massif_at(PLAN.plane_to_cell(Vector2(sample))))
		if m >= 0 and m != allowed:
			bad += 1
	return bad


func _spacing_ok(samples: Array, step: float) -> bool:
	for index in range(1, samples.size()):
		if Vector2(samples[index - 1]).distance_to(Vector2(samples[index])) > step + 0.001:
			return false
	return true


func _same_samples(a: Array, b: Array) -> bool:
	if a.size() != b.size():
		return false
	for index in range(a.size()):
		if Vector2(a[index]) != Vector2(b[index]):
			return false
	return true


func _vehicle(cell: Vector2i, level: int, unit_id: String = "hagel") -> Dictionary:
	return {"instance_id": "%s@%d,%d" % [unit_id, cell.x, cell.y], "unit_id": unit_id, "cell": cell, "ground_level": level}


func _volley_signature(volleys: Array) -> String:
	return JSON.stringify(volleys)


func _run() -> void:
	_part_old_behaviour()
	_part_fake_mountain()
	_part_satellite()
	var dump_path: String = OS.get_environment("SB_A4_5_DUMP")
	if not dump_path.is_empty():
		var file := FileAccess.open(dump_path, FileAccess.WRITE)
		if file != null:
			file.store_string(JSON.stringify(_dump))
			file.close()
	print("MASSIF_ROUTE passed=%d failed=%d" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


# ---------------------------------------------------------------- 1. alter Zustand
func _part_old_behaviour() -> void:
	var never := func(_cell: Vector2i) -> bool: return false
	var pairs: Array = [[Vector2(-60.0, 7.5), Vector2(40.0, -13.0)], [Vector2(3.0, 3.0), Vector2(3.0, 3.0)], [Vector2(0.0, 0.0), Vector2(3.9, 0.0)], [Vector2(100.0, 80.0), Vector2(-5.5, 12.25)]]
	var same := true
	for pair in pairs:
		var route: Dictionary = PLAN.approach_route(pair[0], pair[1], never)
		same = same and _same_samples(route.samples, PLAN.approach_samples(pair[0], pair[1])) and String(route.mode) == PLAN.ROUTE_STRAIGHT and String(route.label).is_empty()
	_check(same, "ohne Flugverbot: genau die alten Messpunkte (approach_samples), Weg gerade, kein Anzeigetext")
	var step_route: Dictionary = PLAN.approach_route(Vector2(-60.0, 7.5), Vector2(40.0, -13.0), never, Callable(), {"step": 2.5})
	_check(_same_samples(step_route.samples, PLAN.approach_samples(Vector2(-60.0, 7.5), Vector2(40.0, -13.0), 2.5)), "andere Schrittweite: ebenfalls wie approach_samples")

	var mountain := FakeMountain.new()
	var start := Vector2(-60.0, 0.0)
	var lz := _plane(Vector2i(30, 0))
	var vehicles: Array = [_vehicle(Vector2i(12, 10), 0), _vehicle(Vector2i(-3, -14), 0, "donnerkeil")]
	var base_ctx := {"vehicles": vehicles, "start_plane": start, "lz_plane": lz, "height_at": _height_fake, "crew_ready": true, "approach_path": "tief", "seed": "a4-5"}
	var without: Dictionary = PLAN.approach_volleys(base_ctx)
	var with_layout: Dictionary = PLAN.approach_volleys(base_ctx.merged({"massif_layout": mountain}, true))
	_check(Dictionary(without.route).is_empty(), "ohne massif_layout: keine Wegberechnung, Messpunkte wie bisher")
	_check(_same_samples(without.samples, PLAN.approach_samples(start, lz, 4.0)), "ohne massif_layout: Messpunkte = approach_samples")
	_check(not _same_samples(with_layout.samples, without.samples) and String(with_layout.route.mode) == PLAN.ROUTE_DETOUR, "mit massif_layout und Datenschalter: Tiefflug weicht dem Berg aus")
	var rules_off := {"approach_paths": {"paths": {"tief": {"profile": "low", "terrain_masking": true, "sample_step_hex": 4.0}}}}
	var no_flag: Dictionary = PLAN.approach_volleys(base_ctx.merged({"massif_layout": mountain, "rules": rules_off}, true))
	_check(_same_samples(no_flag.samples, without.samples) and Dictionary(no_flag.route).is_empty() and _volley_signature(no_flag.volleys) == _volley_signature(without.volleys), "Daten ohne avoid_massifs: altes Verhalten, auch mit massif_layout")
	for path_id in ["normal", "steil"]:
		var ctx: Dictionary = base_ctx.merged({"approach_path": path_id}, true)
		var plain: Dictionary = PLAN.approach_volleys(ctx)
		var with_l: Dictionary = PLAN.approach_volleys(ctx.merged({"massif_layout": mountain}, true))
		_check(Dictionary(with_l.route).is_empty() and _volley_signature(plain.volleys) == _volley_signature(with_l.volleys), "Pfad %s: unveraendert, auch mit massif_layout" % path_id)
	# Gleiche Messpunkte, wenn das Massiv nicht im Weg liegt: gleiche Salven wie ohne massif_layout.
	var clear_ctx: Dictionary = base_ctx.merged({"start_plane": Vector2(-60.0, 40.0), "lz_plane": _plane(Vector2i(30, 40))}, true)
	var clear_a: Dictionary = PLAN.approach_volleys(clear_ctx)
	var clear_b: Dictionary = PLAN.approach_volleys(clear_ctx.merged({"massif_layout": mountain}, true))
	_check(_volley_signature(clear_a.volleys) == _volley_signature(clear_b.volleys) and String(clear_b.route.mode) == PLAN.ROUTE_STRAIGHT, "Massiv nicht im Weg: dieselben Messpunkte und Salven wie ohne massif_layout")
	var data_tief: Dictionary = PLAN.path_rules("tief")
	_check(bool(data_tief.get("avoid_massifs", false)) and is_equal_approx(float(data_tief.get("max_detour_factor", 0.0)), 1.6), "Daten: tief hat avoid_massifs true und max_detour_factor 1,6")
	_check(not PLAN.path_rules("steil").has("avoid_massifs") and PLAN.path_rules("normal").is_empty(), "Daten: steil und normal ohne avoid_massifs")
	var plan_plain: Dictionary = PLAN.resolve(base_ctx)
	var plan_layout: Dictionary = PLAN.resolve(base_ctx.merged({"massif_layout": mountain}, true))
	_check(not plan_plain.has("approach_route") and plan_layout.has("approach_route") and String(plan_layout.approach_route.label).begins_with("umflogen (+"), "resolve: Feld approach_route nur mit massif_layout, Text \"umflogen (+N Felder)\": %s" % String(plan_layout.get("approach_route", {}).get("label", "")))


# ---------------------------------------------------------------- 2. erfundener Berg
func _part_fake_mountain() -> void:
	var mountain := FakeMountain.new()
	var no_fly := func(cell: Vector2i) -> bool: return mountain.massif_at(cell) >= 0
	var start := Vector2(-60.0, 0.0)
	var lz := _plane(Vector2i(50, 0))
	_check(not PLAN._segment_clear(start, lz, no_fly), "Vorbedingung: die gerade Linie quert den Berg")
	var route: Dictionary = PLAN.approach_route(start, lz, no_fly)
	var samples: Array = route.samples
	_check(String(route.mode) == PLAN.ROUTE_DETOUR and int(route.detour_fields) >= 1 and String(route.label) == "umflogen (+%d Felder)" % int(route.detour_fields), "Berg im Weg: umflogen, Text %s" % String(route.label))
	_check(_sample_violations(samples, mountain, -1) == 0 and _polyline_violations(route.waypoints, mountain, -1) == 0, "kein Messpunkt und keine Strecke im Flugverbot")
	_check(Vector2(samples[0]) == start and Vector2(samples[-1]) == lz, "erster Punkt = Start, letzter = LZ")
	_check(_spacing_ok(samples, 4.0), "alle 4 Felder ein Messpunkt (Abstand nie ueber 4)")
	var expected_count: int = int(floor(float(route.length) / 4.0)) + 1
	_check(absi(samples.size() - expected_count) <= 1, "Zahl der Messpunkte passt zur Weglaenge (%d Punkte, Laenge %.1f)" % [samples.size(), float(route.length)])
	_check(float(route.length) <= float(route.straight_length) * 1.6 and float(route.length) > float(route.straight_length), "Weg laenger als die Gerade, aber nicht ueber 1,6-fach")
	var again: Dictionary = PLAN.approach_route(start, lz, no_fly)
	_check(_same_samples(route.samples, again.samples) and _same_samples(route.waypoints, again.waypoints), "gleiche Eingabe, gleicher Weg (fest, ohne Zufall)")
	var mirrored: Dictionary = PLAN.approach_route(Vector2(start.x, -start.y), Vector2(lz.x, -lz.y), no_fly)
	_check(String(mirrored.mode) == PLAN.ROUTE_DETOUR, "anderer Anflug (gespiegelt) wird auch umflogen")
	# Mehr Messpunkte als die Gerade: mehr Salven (Preis des Umwegs).
	_check(samples.size() >= PLAN.approach_samples(start, lz).size() and float(route.length) > float(route.straight_length), "Umweg bringt nie weniger Messpunkte als die Gerade (%d gegen %d)" % [samples.size(), PLAN.approach_samples(start, lz).size()])
	# Rueckfall zu grosser Umweg
	var short_start := _plane(Vector2i(-9, 0))
	var short_lz := _plane(Vector2i(9, 0))
	var natural: Dictionary = PLAN.approach_route(short_start, short_lz, no_fly)
	var strict: Dictionary = PLAN.approach_route(short_start, short_lz, no_fly, Callable(), {"max_detour_factor": 1.0})
	_check(String(strict.mode) == PLAN.ROUTE_OVERFLOWN and String(strict.reason) == "detour_too_long" and String(strict.label) == "Massiv überflogen" and _same_samples(strict.samples, PLAN.approach_samples(short_start, short_lz)),
		"Umweg ueber der Grenze: Rueckfall auf Ueberflug, alte Messpunkte (natuerlich: %s, %.2f-fach)" % [String(natural.mode), float(natural.length) / maxf(float(natural.straight_length), 0.001)])
	var tight: Dictionary = PLAN.approach_route(short_start, short_lz, no_fly, Callable(), {"max_detour_factor": 1.6})
	_check(String(tight.mode) in [PLAN.ROUTE_DETOUR, PLAN.ROUTE_OVERFLOWN], "enger Fall rechnet ohne Fehler")
	# Kein Weg: LZ in einem Ring aus Flugverbot
	var ring := func(cell: Vector2i) -> bool: return HEX.distance(cell, Vector2i(80, 0)) == 3
	var sealed: Dictionary = PLAN.approach_route(start, _plane(Vector2i(80, 0)), ring)
	_check(String(sealed.mode) == PLAN.ROUTE_OVERFLOWN and String(sealed.reason) == "no_route" and _same_samples(sealed.samples, PLAN.approach_samples(start, _plane(Vector2i(80, 0)))), "kein Weg (LZ im Ring): Rueckfall auf Ueberflug, alte Messpunkte")
	# Ausnahme allowed: eigenes Massiv darf ueberflogen werden
	var allowed := func(cell: Vector2i) -> bool: return mountain.massif_at(cell) == 0
	var over: Dictionary = PLAN.approach_route(start, lz, no_fly, allowed)
	_check(String(over.mode) == PLAN.ROUTE_STRAIGHT and _same_samples(over.samples, PLAN.approach_samples(start, lz)), "allowed = das Massiv: gerade Linie bleibt")
	# Start im Flugverbot (weit aussen ist frei; Start im Berg gilt als kein Weg)
	var inside: Dictionary = PLAN.approach_route(_plane(Vector2i(0, 0)), _plane(Vector2i(40, 0)), no_fly)
	_check(String(inside.mode) in [PLAN.ROUTE_OVERFLOWN, PLAN.ROUTE_DETOUR], "Start im Berg: rechnet ohne Fehler (%s)" % String(inside.mode))
	# Zeit
	var t0 := Time.get_ticks_msec()
	for _i in range(5):
		PLAN.approach_route(Vector2(-200.0, 3.0), Vector2(150.0, -2.0), no_fly)
	var ms: float = float(Time.get_ticks_msec() - t0) / 5.0
	print("INFO Weg um den Berg (350 Felder): %.1f ms je Aufruf" % ms)
	_check(ms < 1500.0, "Wegberechnung schnell genug (%.1f ms je Aufruf)" % ms)

	# Abdeckung: Berg zwischen Stellung und Schiff deckt; mit LZ auf dem Berg fliegt das Schiff in Terrassenhoehe (Anhebung)
	var battery := _vehicle(Vector2i(14, 0), 0)
	var top_lz := _plane(Vector2i(0, 0))
	var ctx := {"vehicles": [battery], "start_plane": Vector2(-60.0, 0.0), "lz_plane": top_lz, "height_at": _height_fake, "crew_ready": true, "approach_path": "tief", "seed": "top"}
	var old: Dictionary = PLAN.approach_volleys(ctx)
	var lifted: Dictionary = PLAN.approach_volleys(ctx.merged({"massif_layout": mountain}, true))
	var id: String = String(battery.instance_id)
	var masked_old := 0
	var masked_new := 0
	var over_massif := 0
	var delta_ok := true
	for index in range(lifted.samples.size()):
		var cell: Vector2i = PLAN.plane_to_cell(Vector2(lifted.samples[index]))
		if mountain.massif_at(cell) != 0:
			continue
		over_massif += 1
		if not bool(Dictionary(Dictionary(old.volleys[index]).contacts[id]).has_line_of_sight):
			masked_old += 1
		if not bool(Dictionary(Dictionary(lifted.volleys[index]).contacts[id]).has_line_of_sight):
			masked_new += 1
		# Flughoehe: Terrassenhoehe 9 + Freiraum 1 - (Stellung 0 + Lafette 1)
		delta_ok = delta_ok and int(Dictionary(Dictionary(lifted.volleys[index]).contacts[id]).height_delta_levels) == 9 + 1 - 1
	_check(over_massif >= 2, "LZ oben: mehrere Messpunkte ueber dem eigenen Massiv (%d)" % over_massif)
	_check(masked_old >= 1, "Gegenprobe: ohne Anhebung deckt der Berg einen Teil der Strecke (%d verdeckt)" % masked_old)
	# Sichtlinie seit FLUGABWEHR_DECKUNG_ANFLUG_2026_12_05 als gerade Linie Lafette -> Schiff: das Schiff kommt von
	# Westen ueber das Plateau (Terrasse 9, Flughoehe 10), die Stellung steht am Ostfuss (Lafette 1). Der Ostrand des
	# Plateaus (Hoehe 9) liegt ueber der Linie und deckt das Schiff ueber dem Massiv (frueher: Plateau-Regel, nie gedeckt).
	print("INFO LZ oben: verdeckt ohne Anhebung %d, mit Anhebung %d von %d Messpunkten ueber dem Massiv" % [masked_old, masked_new, over_massif])
	_check(masked_new == over_massif, "LZ oben: der Plateaurand deckt das tief fliegende Schiff vor der Stellung am Fuss (verdeckt %d von %d)" % [masked_new, over_massif])
	_check(delta_ok, "LZ oben: Flughoehe = Terrassenhoehe + 1 ueber dem ganzen Massiv")
	_check(String(lifted.route.mode) == PLAN.ROUTE_STRAIGHT and bool(lifted.route.over_lz_massif) and String(lifted.route.label) == "Massiv überflogen", "LZ oben: Weg gerade, Text \"Massiv überflogen\"")
	# Ausserhalb des Massivs bleibt die echte Hoehe
	var outside_same := true
	for index in range(lifted.samples.size()):
		var cell2: Vector2i = PLAN.plane_to_cell(Vector2(lifted.samples[index]))
		if mountain.massif_at(cell2) != 0:
			outside_same = outside_same and int(Dictionary(Dictionary(lifted.volleys[index]).contacts[id]).height_delta_levels) == int(Dictionary(Dictionary(old.volleys[index]).contacts[id]).height_delta_levels)
	_check(outside_same, "ausserhalb des LZ-Massivs: Flughoehe wie vorher")


# ---------------------------------------------------------------- 3. + 4. Satelliten-Karte
func _load_satellite() -> Dictionary:
	var map = load("res://scripts/terrain/terrain_map_data.gd").load_from_file(MAP)
	if map == null or map.has_load_issue():
		return {}
	var tiles: Array = Array(map.get_tiles())
	for tile in tiles:
		_heights[tile.grid_position] = int(tile.height_level)
	var t0 := Time.get_ticks_msec()
	var layout = LAYOUT.compute(tiles)
	print("INFO Satelliten-Karte: %d Massive, Einteilung %d ms" % [layout.massifs.size(), Time.get_ticks_msec() - t0])
	return {"layout": layout, "tiles": tiles}


## Je Massiv: Schwerpunkt (Ebene), groesster Abstand davon, Feldzahl.
func _massif_stats(layout) -> Array:
	var sums: Array = []
	for m in layout.massifs:
		sums.append({"sum": Vector2.ZERO, "count": 0, "cells": []})
	for cell: Vector2i in layout.cells:
		var i: int = layout.massif_at(cell)
		if i < 0:
			continue
		sums[i].sum += _plane(cell)
		sums[i].count += 1
		sums[i].cells.append(cell)
	var out: Array = []
	for i in range(sums.size()):
		var centre: Vector2 = Vector2(sums[i].sum) / float(maxi(int(sums[i].count), 1))
		var radius := 0.0
		for cell: Vector2i in sums[i].cells:
			radius = maxf(radius, _plane(cell).distance_to(centre))
		out.append({"index": i, "centre": centre, "radius": radius, "count": int(sums[i].count), "cells": sums[i].cells})
	return out


func _part_satellite() -> void:
	var loaded: Dictionary = _load_satellite()
	if not _check(not loaded.is_empty(), "Satelliten-Karte laedt"):
		return
	var layout = loaded.layout
	if not OS.get_environment("SB_A4_5_DUMP").is_empty():
		var dump_cells: Array = []
		for cell: Vector2i in layout.cells:
			dump_cells.append([cell.x, cell.y, layout.massif_at(cell), layout.kind_at(cell)])
		_dump["cells"] = dump_cells
	var stats: Array = _massif_stats(layout)
	var order: Array = stats.duplicate()
	order.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.count) > int(b.count) or (int(a.count) == int(b.count) and int(a.index) < int(b.index)))

	# --- Weg um ein Massiv: erste Treffer ueber die groessten Massive
	var examples: Array = []
	for entry: Dictionary in order:
		if examples.size() >= 3:
			break
		if bool(layout.massifs[int(entry.index)]["kulisse"]):
			continue
		for angle in range(0, 360, 15):
			var dir := Vector2.RIGHT.rotated(deg_to_rad(float(angle)))
			var reach: float = float(entry.radius) + 30.0
			var start: Vector2 = Vector2(entry.centre) + dir * reach
			var lz: Vector2 = Vector2(entry.centre) - dir * reach
			if int(layout.massif_at(PLAN.plane_to_cell(start))) >= 0 or int(layout.massif_at(PLAN.plane_to_cell(lz))) >= 0:
				continue
			var route: Dictionary = PLAN.approach_route_for_layout(start, lz, layout)
			if String(route.mode) != PLAN.ROUTE_DETOUR:
				continue
			examples.append({"massif": int(entry.index), "angle": angle, "start": start, "lz": lz, "route": route})
			break
	_check(examples.size() >= 2, "Satelliten-Karte: mindestens zwei Faelle mit Weg um ein Massiv (%d)" % examples.size())
	for example in examples:
		var route: Dictionary = example.route
		var tag := "Massiv %d, Anflug %d Grad" % [int(example.massif), int(example.angle)]
		var bad_samples: int = _sample_violations(route.samples, layout, -1)
		var bad_line: int = _polyline_violations(route.waypoints, layout, -1)
		_check(bad_samples == 0 and bad_line == 0, "%s: Weg und alle Messpunkte ausserhalb jedes Massivs (%s; Messpunkte im Verbot %d, Streckenproben im Verbot %d)" % [tag, String(route.label), bad_samples, bad_line])
		_check(Vector2(route.samples[0]) == Vector2(example.start) and Vector2(route.samples[-1]) == Vector2(example.lz) and _spacing_ok(route.samples, 4.0), "%s: erster Punkt Start, letzter LZ, Abstand hoechstens 4" % tag)
		_check(float(route.length) <= float(route.straight_length) * 1.6, "%s: Umweg %.2f-fach (Grenze 1,6)" % [tag, float(route.length) / float(route.straight_length)])
		var again: Dictionary = PLAN.approach_route_for_layout(example.start, example.lz, layout)
		_check(_same_samples(route.samples, again.samples), "%s: zweiter Lauf gleicher Weg" % tag)
		_dump.examples.append({"kind": "umflogen", "massif": int(example.massif), "start": _vec(example.start), "lz": _vec(example.lz), "label": String(route.label), "waypoints": _vecs(route.waypoints), "samples": _vecs(route.samples)})
	# Rueckfall auf der echten Karte: gleiche Faelle mit Grenze 1,0
	if not examples.is_empty():
		var first: Dictionary = examples[0]
		var strict: Dictionary = PLAN.approach_route_for_layout(first.start, first.lz, layout, {"max_detour_factor": 1.0})
		_check(String(strict.mode) == PLAN.ROUTE_OVERFLOWN and String(strict.reason) == "detour_too_long" and _same_samples(strict.samples, PLAN.approach_samples(first.start, first.lz)), "Satelliten-Karte: Umweg ueber der Grenze -> Ueberflug wie heute (alte Messpunkte)")
		_dump.examples.append({"kind": "ueberflogen", "massif": int(first.massif), "start": _vec(first.start), "lz": _vec(first.lz), "label": String(strict.label), "waypoints": _vecs(strict.waypoints), "samples": _vecs(strict.samples)})

	# --- LZ oben: Landemitten der Massive mit Landeflaeche (Hauptplateau und Terrasse)
	var tested_top := 0
	var terrace_tested := false
	for entry: Dictionary in order:
		if tested_top >= 3:
			break
		var m: Dictionary = layout.massifs[int(entry.index)]
		if bool(m["kulisse"]) or int(m["land_centers"]) <= 0:
			continue
		var centres: Array = []
		for c: Vector2i in layout.land_cells:
			if layout.massif_at(c) == int(entry.index):
				centres.append(c)
		centres.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.x < b.x or (a.x == b.x and a.y < b.y))
		var pick_levels: Array = []
		for c: Vector2i in centres:
			var level: int = _height_real(c)
			if not pick_levels.has(level):
				pick_levels.append(level)
				var done := false
				for angle in range(0, 360, 30):
					var dir := Vector2.RIGHT.rotated(deg_to_rad(float(angle)))
					var start: Vector2 = Vector2(entry.centre) + dir * (float(entry.radius) + 30.0)
					if int(layout.massif_at(PLAN.plane_to_cell(start))) >= 0:
						continue
					var route: Dictionary = PLAN.approach_route_for_layout(start, _plane(c), layout)
					if String(route.mode) == PLAN.ROUTE_OVERFLOWN:
						continue
					done = _check_lz_top(entry, c, level, start, route, layout)
					break
				_check(done, "Massiv %d: LZ auf Stufe %d: Anflug von aussen gefunden" % [int(entry.index), level])
				terrace_tested = terrace_tested or level < int(m["top_level"])
		tested_top += 1
	_check(tested_top >= 2, "mindestens zwei Massive mit Landeflaeche geprueft (%d)" % tested_top)
	_check(terrace_tested, "mindestens eine LZ auf einer niedrigeren Terrasse geprueft")


func _check_lz_top(entry: Dictionary, lz_cell: Vector2i, level: int, start: Vector2, route: Dictionary, layout) -> bool:
	var tag := "Massiv %d LZ %s Stufe %d" % [int(entry.index), str(lz_cell), level]
	var own: int = int(entry.index)
	_check(int(route.lz_massif) == own and bool(route.over_lz_massif), "%s: eigenes Massiv erkannt, Ueberflug gemeldet (%s)" % [tag, String(route.label)])
	_check(_sample_violations(route.samples, layout, own) == 0 and _polyline_violations(route.waypoints, layout, own) == 0, "%s: ausser dem eigenen Massiv kein Flugverbot beruehrt" % tag)
	# Letzte Strecke: ab dem ersten Messpunkt im eigenen Massiv bleibt der Weg dort (keine Rueckkehr nach aussen)
	var inside_from := -1
	var returned := false
	for index in range(route.samples.size()):
		var in_own: bool = int(layout.massif_at(PLAN.plane_to_cell(Vector2(route.samples[index])))) == own
		if in_own and inside_from < 0:
			inside_from = index
		if not in_own and inside_from >= 0:
			returned = true
	_check(inside_from >= 0 and not returned, "%s: die letzte Strecke liegt ganz ueber dem eigenen Massiv (ab Punkt %d von %d)" % [tag, inside_from, route.samples.size()])
	# Ungedeckt: eine Stellung im Boden vor dem Massiv, Flughoehe Terrassenhoehe + 1
	var lz_plane: Vector2 = _plane(lz_cell)
	var heights_lifted: Callable = PLAN.lifted_ground(_height_real, layout, own, level)
	var ok_height := true
	for index in range(route.samples.size()):
		var cell: Vector2i = PLAN.plane_to_cell(Vector2(route.samples[index]))
		if int(layout.massif_at(cell)) == own:
			ok_height = ok_height and int(heights_lifted.call(cell)) >= level
	_check(ok_height, "%s: ueber dem eigenen Massiv fliegt das Schiff mindestens in Terrassenhoehe" % tag)
	_dump.examples.append({"kind": "lz_oben", "massif": own, "level": level, "start": _vec(start), "lz": _vec(lz_plane), "label": String(route.label), "waypoints": _vecs(route.waypoints), "samples": _vecs(route.samples)})
	return true


func _vec(v: Vector2) -> Array:
	return [snappedf(v.x, 0.01), snappedf(v.y, 0.01)]


func _vecs(list: Array) -> Array:
	var out: Array = []
	for v in list:
		out.append(_vec(Vector2(v)))
	return out

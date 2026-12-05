extends SceneTree
## Warp am Schiff (Sternkarte): Huelle in Vorlagenproportion, Schiff im vorderen Viertel, Richtung entlang der Kurslinie,
## Phasen bauen den Schweif auf, Bewegung nur ueber UVs, reduzierte Bewegung zeitunabhaengig; Schiffsmarke als
## Draufsicht je Schiffstyp. Kurzer Pruefer ohne Fenster (< 10 s).
const CANVAS = preload("res://scripts/ui/star_map_canvas.gd")
const GRID = preload("res://scripts/core/strategic_hex_grid.gd")
var failures := 0
var passes := 0
func _init() -> void: call_deferred("run")
func check(ok: bool, label: String) -> void:
	if ok: passes += 1
	else: failures += 1
	print("PASS: " if ok else "FAIL: ", label)
func hull_points(pieces: Array) -> PackedVector2Array:
	var points := PackedVector2Array()
	for piece: Dictionary in pieces: points.append_array(PackedVector2Array(piece.points))
	return points
func rotated_equal(a: PackedVector2Array, b: PackedVector2Array, ship: Vector2) -> bool:
	if a.size() != b.size() or a.is_empty(): return false
	for index in a.size():
		var relative: Vector2 = a[index] - ship
		if not b[index].is_equal_approx(ship + Vector2(-relative.y, relative.x)): return false
	return true
func run() -> void:
	var canvas = CANVAS.new()
	var ship := Vector2(300, 200)
	var tail := 200.0
	var half_ship: float = CANVAS.SHIP_SPRITE_HEIGHT * 0.5
	var right: Array = canvas.call("_warp_hull_pieces", ship, Vector2.RIGHT, tail, 1.0)
	var down: Array = canvas.call("_warp_hull_pieces", ship, Vector2.DOWN, tail, 1.0)
	var points := hull_points(right)
	check(right.size() == 3 and points.size() == 12, "Huelle: drei Vierecke (Schweifende, Schweif, Bug)")
	var max_x := -INF
	var min_x := INF
	var max_off := 0.0
	for point in points:
		max_x = maxf(max_x, point.x)
		min_x = minf(min_x, point.x)
		max_off = maxf(max_off, absf(point.y - ship.y))
	var front_share := (max_x - ship.x) / (max_x - min_x)
	check(front_share > 0.18 and front_share <= 0.25 and max_x > ship.x + half_ship, "Schiff sitzt im vorderen Viertel der Blase, Spitze vor der Nase (Anteil vor der Mitte %.2f)" % front_share)
	check(is_equal_approx(max_off, CANVAS.warp_half_width_px(tail)) and absf(max_off * 2.0 / (max_x - min_x) - CANVAS.WARP_HULL_ASPECT * CANVAS.WARP_HULL_WIDEN) < 0.001, "Breite folgt der Vorlagenproportion (halbe Breite %.1f px)" % max_off)
	check(is_equal_approx(ship.x - min_x, tail), "Schweif reicht genau tail hinter die Mitte (%.1f px)" % (ship.x - min_x))
	check(rotated_equal(points, hull_points(down), ship), "Huelle dreht exakt mit der Flugrichtung")
	var front_uvs: PackedVector2Array = right[2].uvs
	check(is_equal_approx(front_uvs[1].x, 1.0) and is_equal_approx(front_uvs[0].x, CANVAS.WARP_SHIP_U), "Bug zeigt den Bug der Vorlage ab der Schiffsmitte")
	# Richtung entlang der gezeichneten Kurslinie (inklusive Spreizung und Neigung), nicht nur aus dem Kurswinkel
	var route := {"phase": "quantum", "progress": 0.4, "heading": 0.0, "origin_position": [0.2, 0.3], "route_control": [0.55, 0.15], "route_destination": [0.8, 0.6]}
	var along: Vector2 = canvas.call("route_screen_direction", route)
	var chord: Vector2 = canvas.call("map_to_screen", GRID.route_point(Vector2(0.2, 0.3), Vector2(0.55, 0.15), Vector2(0.8, 0.6), 0.45)) - canvas.call("map_to_screen", GRID.route_point(Vector2(0.2, 0.3), Vector2(0.55, 0.15), Vector2(0.8, 0.6), 0.35))
	check(along.is_normalized() and absf(along.angle_to(chord)) < 0.05, "Quantumflug: Richtung folgt der Kurslinie auf dem Bildschirm (Abweichung %.3f rad)" % absf(along.angle_to(chord)))
	var parked: Vector2 = canvas.call("route_screen_direction", {"phase": "orbit", "heading": PI * 0.5})
	check(parked.is_equal_approx(Vector2.DOWN), "Ohne Route: Richtung aus dem Kurswinkel")
	var strip_r: Dictionary = canvas.call("_warp_strip", ship, Vector2.RIGHT, tail, 1.0, 1.0, 0.0)
	var strip_d: Dictionary = canvas.call("_warp_strip", ship, Vector2.DOWN, tail, 1.0, 1.0, 0.0)
	check(PackedVector2Array(strip_r.points).size() == PackedVector2Array(strip_r.uvs).size() and PackedVector2Array(strip_r.points).size() == PackedColorArray(strip_r.colors).size() and PackedVector2Array(strip_r.points).size() <= 32, "Stroemungsband: begrenzte Punktzahl, UVs und Farben passend")
	check(rotated_equal(strip_r.points, strip_d.points, ship), "Stroemungsband dreht exakt mit der Flugrichtung")
	var strip_later: Dictionary = canvas.call("_warp_strip", ship, Vector2.RIGHT, tail, 1.0, 1.0, 0.4)
	check(PackedVector2Array(strip_later.points) == PackedVector2Array(strip_r.points) and PackedVector2Array(strip_later.uvs) != PackedVector2Array(strip_r.uvs), "Fluss verschiebt nur UVs, Geometrie bleibt")
	check(PackedVector2Array(strip_later.uvs)[0].x > PackedVector2Array(strip_r.uvs)[0].x, "UV-Fluss laeuft nach hinten (Muster wandert gegen die Flugrichtung)")
	# Phasen
	var charge_a: Dictionary = CANVAS.warp_visual_state("quantum", 0.02, false)
	var charge_b: Dictionary = CANVAS.warp_visual_state("quantum", 0.12, false)
	var jump: Dictionary = CANVAS.warp_visual_state("quantum", 0.5, false)
	check(charge_a.stage == "charge" and float(charge_a.reveal) < float(charge_b.reveal) and float(charge_b.reveal) < 1.0, "Quantum vorbereiten: Schweif baut sich mit dem Fortschritt auf (%.2f -> %.2f)" % [float(charge_a.reveal), float(charge_b.reveal)])
	check(float(charge_a.pulse) > float(jump.pulse), "Aufladen pulsiert staerker als der Sprung")
	check(jump.stage == "jump" and is_equal_approx(float(jump.reveal), 1.0) and float(jump.flow) > float(charge_b.flow), "Sprung: volle Laenge, schnellerer Fluss")
	var short: Array = canvas.call("_warp_hull_pieces", ship, Vector2.RIGHT, tail, float(charge_a.reveal))
	var short_min := INF
	for point in hull_points(short): short_min = minf(short_min, point.x)
	check(short_min > min_x and PackedVector2Array(short[2].points) == PackedVector2Array(right[2].points), "Aufbau kuerzt nur den Schweif, der Bug bleibt am Schiff")
	check(PackedColorArray(short[0].colors)[0].a == 0.0 and PackedColorArray(short[1].colors)[0].a == 1.0, "Aufbau: Schnitt am Schweifende blendet weich ein")
	# Reduzierte Bewegung
	var reduced_early: Dictionary = CANVAS.warp_visual_state("quantum", 0.02, true)
	var reduced_jump: Dictionary = CANVAS.warp_visual_state("quantum", 0.6, true)
	check(is_equal_approx(float(reduced_early.reveal), 1.0) and float(reduced_early.flow) == 0.0 and float(reduced_early.pulse) == 0.0 and float(reduced_jump.flow) == 0.0, "Reduziert: vollstaendiges, stehendes Bild")
	var sparks_a: PackedVector2Array = canvas.call("_warp_sparks", ship, Vector2.RIGHT, tail, 1.0, 0.0, 0.0)
	var sparks_b: PackedVector2Array = canvas.call("_warp_sparks", ship, Vector2.RIGHT, tail, 1.0, 5.0, 0.0)
	var sparks_c: PackedVector2Array = canvas.call("_warp_sparks", ship, Vector2.RIGHT, tail, 1.0, 5.0, 1.6)
	check(sparks_a == sparks_b, "Reduziert (Fluss 0): Funken stehen unabhaengig von der Zeit")
	check(sparks_c != sparks_a, "Animiert: Funken treiben ueber die Zeit")
	var behind := true
	for spark in sparks_c: behind = behind and spark.x < ship.x
	check(behind, "Funken liegen hinter dem Schiff")
	canvas.set("_warp_afterglow", 0.3)
	var was_reduced: bool = UiMotion.is_reduced()
	UiMotion.set_reduced(true)
	check(not bool(Dictionary(canvas.call("get_warp_flash")).get("active", true)), "Reduziert: kein Ankunftsblitz")
	UiMotion.set_reduced(was_reduced)
	canvas.set("_warp_afterglow", 0.0)
	check(not bool(Dictionary(canvas.call("get_warp_flash")).get("active", true)), "Ohne Ankunft kein Blitz")
	# Texturen vorhanden
	for file in ["warp_huelle.png", "warp_schweif_cyan.png", "warp_schweif_gold.png", "warp_glut.png"]:
		check(canvas.call("_warp_texture", file, file.begins_with("warp_schweif")) != null, "Textur %s ladbar" % file)
	var repeat_texture = canvas.call("_warp_texture", "warp_schweif_cyan.png", true)
	check(repeat_texture is CanvasTexture and repeat_texture.texture_repeat == CanvasItem.TEXTURE_REPEAT_ENABLED, "Schweiftextur wiederholt sich fuer den UV-Fluss")
	# Schiffsmarke: Draufsicht je Typ
	var cutlass: Texture2D = canvas.call("ship_top_sprite", "cutlass")
	check(cutlass != null and cutlass.get_height() > cutlass.get_width(), "Entermesser-Draufsicht ladbar, hochkant (Nase oben)")
	canvas.call("set_ship_models", {"ship": "cutlass", "other": "unbekannt"})
	check(canvas.call("ship_model_id", "ship") == "cutlass" and canvas.call("ship_model_id", "other") == CANVAS.SHIP_DEFAULT_MODEL and canvas.call("ship_model_id", "ohne") == CANVAS.SHIP_DEFAULT_MODEL, "Typ -> Bild: bekannter Typ, unbekannter und fehlender Typ fallen auf das Entermesser")
	canvas.free()
	print("=== RESULTS: %d passed, %d failed ===" % [passes, failures])
	quit(1 if failures else 0)

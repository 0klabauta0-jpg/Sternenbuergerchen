extends SceneTree
## Warp am Schiff (Sternkarte): Huelle eng ums Schiff mit knappem Bug und kurzem Schweif, dreht mit der Flugrichtung,
## Phasen bauen den Schweif auf, Bewegung nur ueber UVs, reduzierte Bewegung zeitunabhaengig; Schiffsmarke als
## Draufsicht je Schiffstyp. Kurzer Pruefer ohne Fenster (< 10 s).
const CANVAS = preload("res://scripts/ui/star_map_canvas.gd")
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
	var tail: float = CANVAS.WARP_TAIL_PX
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
	check(max_x > ship.x + half_ship and max_x <= ship.x + half_ship + 8.0, "Bug umschliesst die Schiffsnase knapp (%.1f px vor der Mitte, Nase bei %.1f)" % [max_x - ship.x, half_ship])
	check(max_off <= 28.0 and max_off > half_ship * 0.75, "Huelle liegt eng ums Schiff, breiter als der Rumpf (halbe Breite %.1f px)" % max_off)
	check(ship.x - min_x <= 140.0 and ship.x - min_x >= 80.0, "Schweif kurz (%.1f px hinter der Mitte)" % (ship.x - min_x))
	check(rotated_equal(points, hull_points(down), ship), "Huelle dreht exakt mit der Flugrichtung")
	var front_uvs: PackedVector2Array = right[2].uvs
	check(is_equal_approx(front_uvs[1].x, 1.0) and is_equal_approx(front_uvs[0].x, CANVAS.WARP_SHIP_U), "Bug der Vorlage wird auf den knappen Bug gestaucht")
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

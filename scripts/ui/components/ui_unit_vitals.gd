class_name UiUnitVitals
extends Control
## Zustand einer Person auf ihrem Bild in der Truppkarte (Paket O10): Gesundheitsring, Magazinpunkte, Verblutungsring.
## Zeigt nur, was der Einsatz schon weiß (set_state); rechnet keine Regel nach. Gezeichnet in _draw, fängt keine Maus ab.
##   health      Anteil 0..1 (Lebenspunkte / Höchstwert der Einheit), < 0 = unbekannt (kein Ring).
##               Runde 2: Ring um das ganze Bild (3 px, läuft oben in der Mitte los im Uhrzeigersinn), Rest in LINE.
##               Über der Hälfte GREEN, ab einem Viertel TEXT_MUTED, darunter RED (Amber bleibt Handeln und Auswahl).
##   magazines   Punkte: geladenes Magazin + Reservemagazine (Munitionsstand der Einheit); -1 = Waffe ohne Munition (keine Punkte).
##               Runde 2: Kreise 8 px in einer Reihe, Abstand 4, unten am Bild auf dunkler Leiste.
##   loaded      ob im geladenen Magazin noch Schuss ist (sonst ist der erste Punkt hohl).
##   bleed       Anteil der Zeit bis zur letzten Verblutungsstufe, der noch bleibt (1 = gerade gefallen, 0 = letzte Stufe);
##               < 0 = liegt nicht (kein Ring). marks = Lage der Stufen (0..1 der Gesamtzeit), aus der Regel.

const NODE_NAME: String = "O10Vitals"
const FRAME: float = 3.0
const DOT: float = 8.0
const DOT_GAP: float = 4.0
const MAX_DOTS: int = 6
const BLEED_STROKE: float = 4.0
const SEGMENTS: int = 40

var health: float = -1.0
var magazines: int = -1
var loaded: bool = true
var down: bool = false
var bleed: float = -1.0
var marks: PackedFloat32Array = PackedFloat32Array()
var _signature: String = ""


func _init() -> void:
	name = NODE_NAME
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## Neuer Stand; zeichnet nur neu, wenn sich etwas sichtbar ändert (Gesundheit/Verbluten auf 1/100 gerundet).
func set_state(next_health: float, next_magazines: int, next_loaded: bool, next_down: bool, next_bleed: float, next_marks: PackedFloat32Array) -> void:
	var signature: String = "%d|%d|%s|%s|%d|%s" % [roundi(next_health * 100.0), next_magazines, next_loaded, next_down, roundi(next_bleed * 100.0), str(next_marks)]
	if signature == _signature:
		return
	_signature = signature
	health = next_health
	magazines = next_magazines
	loaded = next_loaded
	down = next_down
	bleed = next_bleed
	marks = next_marks
	queue_redraw()


## Farbe des Gesundheitsrings (für Prüfer lesbar).
func health_color() -> Color:
	if health > 0.5:
		return UiTokens.GREEN
	if health >= 0.25:
		return UiTokens.TEXT_MUTED
	return UiTokens.RED


func dot_count() -> int:
	return mini(magazines, MAX_DOTS) if magazines >= 0 else 0


## Umriss des Bildes als Linienzug, oben in der Mitte beginnend im Uhrzeigersinn (für den Ring nach Anteil).
func _frame_points() -> PackedVector2Array:
	var inset: float = FRAME * 0.5
	var left := inset
	var top := inset
	var right := size.x - inset
	var bottom := size.y - inset
	var mid := size.x * 0.5
	return PackedVector2Array([Vector2(mid, top), Vector2(right, top), Vector2(right, bottom), Vector2(left, bottom), Vector2(left, top), Vector2(mid, top)])


func _partial(points: PackedVector2Array, fraction: float) -> PackedVector2Array:
	var total := 0.0
	for index in range(1, points.size()):
		total += points[index - 1].distance_to(points[index])
	var remaining := total * clampf(fraction, 0.0, 1.0)
	var result := PackedVector2Array([points[0]])
	for index in range(1, points.size()):
		var length := points[index - 1].distance_to(points[index])
		if remaining >= length:
			result.append(points[index])
			remaining -= length
		else:
			result.append(points[index - 1].lerp(points[index], remaining / maxf(length, 0.001)))
			break
	return result


func _draw() -> void:
	if size.x < 24.0 or size.y < 24.0:
		return
	if down:
		# Liegt: Bild abdunkeln, damit der Ring lesbar bleibt.
		draw_rect(Rect2(Vector2.ZERO, size), Color(UiTokens.INK, 0.55))
	if health >= 0.0:
		var frame := _frame_points()
		draw_polyline(frame, UiTokens.LINE, FRAME)
		if health > 0.0:
			draw_polyline(_partial(frame, health), health_color(), FRAME)
	if bleed >= 0.0:
		var center: Vector2 = size * 0.5
		var radius: float = minf(size.x, size.y) * 0.3
		draw_arc(center, radius, 0.0, TAU, SEGMENTS, UiTokens.LINE, BLEED_STROKE, true)
		if bleed > 0.0:
			draw_arc(center, radius, -PI * 0.5, -PI * 0.5 + TAU * clampf(bleed, 0.0, 1.0), SEGMENTS, UiTokens.RED, BLEED_STROKE, true)
		# Stufen der Regel als kurze Striche auf dem Ring (Lage = verbleibender Anteil beim Erreichen der Stufe).
		for mark in marks:
			var angle: float = -PI * 0.5 + TAU * clampf(1.0 - mark, 0.0, 1.0)
			var direction := Vector2(cos(angle), sin(angle))
			draw_line(center + direction * (radius - BLEED_STROKE), center + direction * (radius + BLEED_STROKE), UiTokens.TEXT, 1.5, true)
	var count: int = dot_count()
	if count > 0:
		var row_width: float = float(count) * DOT + float(count - 1) * DOT_GAP
		var plate := Rect2(FRAME + 2.0, size.y - FRAME - DOT - 6.0, row_width + 6.0, DOT + 4.0)
		draw_rect(plate, Color(UiTokens.INK, 0.85))
		for index in range(count):
			var center := Vector2(plate.position.x + 3.0 + DOT * 0.5 + float(index) * (DOT + DOT_GAP), plate.position.y + 2.0 + DOT * 0.5)
			if index == 0 and not loaded:
				draw_arc(center, DOT * 0.5 - 0.75, 0.0, TAU, 16, UiTokens.TEXT_MUTED, 1.5, true)
			else:
				draw_circle(center, DOT * 0.5, UiTokens.TEAL)

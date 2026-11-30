class_name UiUnitVitals
extends Control
## Zustand einer Person auf ihrem Bild in der Truppkarte (Paket O10): Gesundheit, Magazine, Verbluten, Auswahl.
## Zeigt nur, was der Einsatz schon weiß (set_state); rechnet keine Regel nach. Gezeichnet in _draw, fängt keine Maus ab.
## Runde 3 (Bildkritik): kein Rahmen um das Bild mehr. Unten auf dunkler Leiste:
##   Magazinpunkte  Reihe 8-px-Punkte (geladenes Magazin + Reservemagazine aus dem Munitionsstand), gefüllt TEXT; ist das geladene
##                  Magazin leer, ist der erste Punkt Color(TEXT, 0.25). -1 = Waffe ohne Munition (keine Punkte).
##   Gesundheit     Balken 6 px über die Bildbreite, Füllung nach Anteil: über der Hälfte GREEN, ab einem Viertel TEXT_MUTED, darunter RED.
## Gewählte Person: Rand AMBER 2 px am Bild. Liegt: Bild höchstens 40 % abgedunkelt, Verblutungsring = roter Lauf-Rand um das Bild
## (Rest bis zur letzten Stufe der Regel), Stufen als kurze Striche.

const NODE_NAME: String = "O10Vitals"
const BAR: float = 6.0
const DOT: float = 8.0
const DOT_GAP: float = 4.0
const PAD: float = 4.0
const MAX_DOTS: int = 6
const BLEED_STROKE: float = 3.0
const BLEED_INSET: float = 4.0
const SELECT_STROKE: float = 2.0
const DOWN_DIM: float = 0.4

var health: float = -1.0
var magazines: int = -1
var loaded: bool = true
var down: bool = false
var bleed: float = -1.0
var marks: PackedFloat32Array = PackedFloat32Array()
var selected: bool = false
var _signature: String = ""


func _init() -> void:
	name = NODE_NAME
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## Neuer Stand; zeichnet nur neu, wenn sich etwas sichtbar ändert (Gesundheit/Verbluten auf 1/100 gerundet).
func set_state(next_health: float, next_magazines: int, next_loaded: bool, next_down: bool, next_bleed: float, next_marks: PackedFloat32Array, next_selected: bool = false) -> void:
	var signature: String = "%d|%d|%s|%s|%d|%s|%s" % [roundi(next_health * 100.0), next_magazines, next_loaded, next_down, roundi(next_bleed * 100.0), str(next_marks), next_selected]
	if signature == _signature:
		return
	_signature = signature
	health = next_health
	magazines = next_magazines
	loaded = next_loaded
	down = next_down
	bleed = next_bleed
	marks = next_marks
	selected = next_selected
	queue_redraw()


## Farbe der Gesundheitsfüllung (für Prüfer lesbar).
func health_color() -> Color:
	if health > 0.5:
		return UiTokens.GREEN
	if health >= 0.25:
		return UiTokens.TEXT_MUTED
	return UiTokens.RED


func dot_count() -> int:
	return mini(magazines, MAX_DOTS) if magazines >= 0 else 0


## Rechteck des Gesundheitsbalkens (für Prüfer).
func health_bar_rect() -> Rect2:
	return Rect2(PAD, size.y - PAD - BAR, size.x - PAD * 2.0, BAR)


## Mittelpunkt des Magazinpunkts Nummer index (für Prüfer).
func dot_center(index: int) -> Vector2:
	var bar := health_bar_rect()
	return Vector2(PAD + DOT * 0.5 + float(index) * (DOT + DOT_GAP), bar.position.y - DOT_GAP - DOT * 0.5)


## Leiste der Verblutungszeit (innen unten, über der Punktreihe).
func bleed_track_rect() -> Rect2:
	var top: float = dot_center(0).y - DOT * 0.5 - DOT_GAP - 4.0 - 6.0
	return Rect2(BLEED_INSET + BLEED_STROKE + 2.0, top, size.x - (BLEED_INSET + BLEED_STROKE + 2.0) * 2.0, 4.0)


func _frame_points(inset: float) -> PackedVector2Array:
	var mid := size.x * 0.5
	return PackedVector2Array([Vector2(mid, inset), Vector2(size.x - inset, inset), Vector2(size.x - inset, size.y - inset), Vector2(inset, size.y - inset), Vector2(inset, inset), Vector2(mid, inset)])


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


func _point_at(points: PackedVector2Array, fraction: float) -> Vector2:
	var part := _partial(points, fraction)
	return part[part.size() - 1]


func _draw() -> void:
	if size.x < 24.0 or size.y < 32.0:
		return
	if down:
		draw_rect(Rect2(Vector2.ZERO, size), Color(UiTokens.INK, DOWN_DIM))
	var count: int = dot_count()
	var has_bar: bool = health >= 0.0
	if has_bar or count > 0:
		var plate_top: float = size.y - PAD - BAR - (DOT_GAP + DOT if count > 0 else 0.0) - PAD
		draw_rect(Rect2(0.0, plate_top, size.x, size.y - plate_top), Color(UiTokens.INK, 0.7))
	if has_bar:
		var bar := health_bar_rect()
		draw_rect(bar, UiTokens.SURFACE_2)
		if health > 0.0:
			draw_rect(Rect2(bar.position, Vector2(bar.size.x * clampf(health, 0.0, 1.0), bar.size.y)), health_color())
	for index in range(count):
		var color: Color = UiTokens.TEXT
		if index == 0 and not loaded:
			color = Color(UiTokens.TEXT, 0.25)
		draw_circle(dot_center(index), DOT * 0.5, color)
	if bleed >= 0.0:
		# Runde 5: gleichmäßiger roter Rand 3 px (4 px vom Bildrand); die verbleibende Zeit als dünne rote Leiste innen unten
		# über den Punkten, die Stufen der Regel als kleine Striche darauf.
		var inset := BLEED_INSET + BLEED_STROKE * 0.5
		draw_rect(Rect2(Vector2(inset, inset), size - Vector2(inset, inset) * 2.0), UiTokens.RED, false, BLEED_STROKE)
		var track := bleed_track_rect()
		draw_rect(track.grow(4.0), Color(UiTokens.INK, 0.75))
		draw_rect(track, UiTokens.LINE)
		draw_rect(Rect2(track.position, Vector2(track.size.x * clampf(bleed, 0.0, 1.0), track.size.y)), UiTokens.RED)
		for mark in marks:
			var x := track.position.x + track.size.x * clampf(1.0 - mark, 0.0, 1.0)
			draw_line(Vector2(x, track.position.y - 3.0), Vector2(x, track.end.y + 3.0), UiTokens.TEXT, 1.5)
	elif selected:
		draw_rect(Rect2(Vector2.ONE * SELECT_STROKE * 0.5, size - Vector2.ONE * SELECT_STROKE), UiTokens.AMBER, false, SELECT_STROKE)

class_name UiUnitVitals
extends Control
## Zustand einer Person auf ihrem Bild in der Truppkarte (Paket O10): Gesundheitsring, Magazinpunkte, Verblutungsring.
## Zeigt nur, was der Einsatz schon weiß (set_state); rechnet keine Regel nach. Gezeichnet in _draw, fängt keine Maus ab.
##   health      Anteil 0..1 (Lebenspunkte / Höchstwert der Einheit), < 0 = unbekannt (kein Ring).
##   magazines   Punkte: geladenes Magazin + Reservemagazine (Munitionsstand der Einheit); -1 = Waffe ohne Munition (keine Punkte).
##   loaded      ob im geladenen Magazin noch Schuss ist (sonst ist der erste Punkt hohl).
##   bleed       Anteil der Zeit bis zur letzten Verblutungsstufe, der noch bleibt (1 = gerade gefallen, 0 = letzte Stufe);
##               < 0 = liegt nicht (kein Ring). marks = Lage der Stufen (0..1 der Gesamtzeit), aus der Regel.

const NODE_NAME: String = "O10Vitals"
const HEALTH_RADIUS: float = 8.0
const HEALTH_STROKE: float = 3.0
const DOT_RADIUS: float = 3.0
const DOT_GAP: float = 3.0
const MAX_DOTS: int = 6
const BLEED_STROKE: float = 4.0
const SEGMENTS: int = 40
const EDGE: float = 4.0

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


## Farbe des Gesundheitsrings (für Prüfer lesbar): über der Hälfte GREEN, ab einem Viertel AMBER, darunter RED.
func health_color() -> Color:
	if health > 0.5:
		return UiTokens.GREEN
	if health > 0.25:
		return UiTokens.AMBER
	return UiTokens.RED


func dot_count() -> int:
	return mini(magazines, MAX_DOTS) if magazines >= 0 else 0


func _draw() -> void:
	if size.x < 24.0 or size.y < 24.0:
		return
	if down:
		# Liegt: Bild abdunkeln, damit der Ring lesbar bleibt.
		draw_rect(Rect2(Vector2.ZERO, size), Color(UiTokens.INK, 0.55))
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
	var base := Vector2(EDGE + HEALTH_RADIUS, size.y - EDGE - HEALTH_RADIUS)
	if health >= 0.0:
		draw_circle(base, HEALTH_RADIUS + 1.0, Color(UiTokens.INK, 0.85))
		draw_arc(base, HEALTH_RADIUS - HEALTH_STROKE * 0.5, 0.0, TAU, SEGMENTS, UiTokens.LINE, HEALTH_STROKE, true)
		if health > 0.0:
			draw_arc(base, HEALTH_RADIUS - HEALTH_STROKE * 0.5, -PI * 0.5, -PI * 0.5 + TAU * clampf(health, 0.0, 1.0), SEGMENTS, health_color(), HEALTH_STROKE, true)
	var count: int = dot_count()
	if count > 0:
		var x: float = base.x + HEALTH_RADIUS + DOT_GAP * 2.0 + DOT_RADIUS
		var y: float = base.y
		var plate := Rect2(x - DOT_RADIUS - 2.0, y - DOT_RADIUS - 2.0, float(count) * (DOT_RADIUS * 2.0 + DOT_GAP) - DOT_GAP + 4.0, DOT_RADIUS * 2.0 + 4.0)
		draw_rect(plate, Color(UiTokens.INK, 0.85))
		for index in range(count):
			var center := Vector2(x + float(index) * (DOT_RADIUS * 2.0 + DOT_GAP), y)
			if index == 0 and not loaded:
				draw_arc(center, DOT_RADIUS - 0.5, 0.0, TAU, 16, UiTokens.TEXT_MUTED, 1.0, true)
			else:
				draw_circle(center, DOT_RADIUS, UiTokens.TEAL)

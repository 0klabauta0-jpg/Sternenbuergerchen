class_name UiShellRing
extends Control
## Ablaufring (Paket O6): kleiner Ring rechts an einer Auftragskarte. Die Füllung ist der verbleibende Anteil der Frist
## (1 = voll, 0 = abgelaufen), gezeichnet in _draw ohne Bilder. Farbe TEXT_MUTED, unter 25 % AMBER. Der Tooltip nennt die Restzeit.
## Benutzung: UiShellRing.new(), set_fraction(anteil), tooltip_text setzen. Ohne Frist wird der Ring gar nicht erst angelegt
## bzw. unsichtbar gemacht (kein Ring ohne Frist).

## Kantenlänge des Zeichens (Zeichengröße 20) und Strichstärke.
const SIZE_PX: float = 20.0
const STROKE: float = 2.0
## Unterhalb dieses Anteils wird der Ring gelb.
const WARN_BELOW: float = 0.25
const SEGMENTS: int = 48

var fraction: float = 1.0


func _init() -> void:
	name = "ExpiryRing"
	custom_minimum_size = Vector2(SIZE_PX, SIZE_PX)
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	# PASS: der Tooltip erscheint, ein Klick reicht trotzdem an die Karte darunter durch.
	mouse_filter = Control.MOUSE_FILTER_PASS
	focus_mode = Control.FOCUS_NONE


func set_fraction(value: float) -> void:
	var next: float = clampf(value, 0.0, 1.0)
	if is_equal_approx(next, fraction):
		return
	fraction = next
	queue_redraw()


## Farbe der Füllung zum aktuellen Anteil (für Prüfer lesbar).
func fill_color() -> Color:
	return UiTokens.AMBER if fraction < WARN_BELOW else UiTokens.TEXT_MUTED


func _draw() -> void:
	var center: Vector2 = size * 0.5
	var radius: float = maxf(minf(size.x, size.y) * 0.5 - STROKE, 1.0)
	draw_arc(center, radius, 0.0, TAU, SEGMENTS, UiTokens.LINE, STROKE, true)
	if fraction > 0.0:
		draw_arc(center, radius, -PI * 0.5, -PI * 0.5 + TAU * fraction, SEGMENTS, fill_color(), STROKE, true)

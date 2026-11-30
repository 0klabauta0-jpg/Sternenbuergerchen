extends Control
## Wert als Punkte (Paket O7, Charakterblatt): 0 bis 5 gefuellte Kreise, gezeichnet in _draw, keine Schriftzeichen.
## Der Wert (0..1) kommt unveraendert aus dem Profil; die Punktzahl ist nur die Anzeige (gerundet auf Fuenftel).
## Der genaue Wert steht im Tooltip.

const COUNT: int = 5
const DIAMETER: float = 10.0
const GAP: float = 5.0
const STROKE: float = 1.4

var value: float = 0.0


func _init() -> void:
	custom_minimum_size = Vector2(COUNT * DIAMETER + (COUNT - 1) * GAP + 2.0, DIAMETER + 6.0)
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mouse_filter = Control.MOUSE_FILTER_PASS
	focus_mode = Control.FOCUS_NONE


func set_value(next: float) -> void:
	var clamped: float = clampf(next, 0.0, 1.0)
	if is_equal_approx(clamped, value):
		return
	value = clamped
	queue_redraw()


## Anzahl gefuellter Punkte (fuer Pruefer lesbar).
func filled_count() -> int:
	return clampi(roundi(value * float(COUNT)), 0, COUNT)


func _draw() -> void:
	var radius: float = DIAMETER * 0.5
	var y: float = size.y * 0.5
	var filled: int = filled_count()
	for index in COUNT:
		var center := Vector2(1.0 + radius + index * (DIAMETER + GAP), y)
		# Korrektur 2: gefuellt = TEXT, leer = TEXT mit 20 % Deckkraft (Teal ist Auskunft/eigene Kraefte, nicht Wert).
		draw_circle(center, radius, UiTokens.TEXT if index < filled else Color(UiTokens.TEXT, 0.2), true, -1.0, true)

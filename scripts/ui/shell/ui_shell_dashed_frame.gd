class_name UiShellDashedFrame
extends Control
## Gestrichelter Rand (O6, Korrektur 1): liegt als Kind ueber einer gesperrten Auftragskarte und zeichnet in _draw einen Rahmen aus
## Strichen in der Farbe LINE (Entwurf E1b). Fängt keine Maus.

const STROKE: float = 1.0
const DASH: float = 4.0


func _init() -> void:
	name = "DashedFrame"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _draw() -> void:
	var r: Rect2 = Rect2(Vector2(STROKE, STROKE), size - Vector2(STROKE * 2.0, STROKE * 2.0))
	if r.size.x <= 0.0 or r.size.y <= 0.0:
		return
	var a: Vector2 = r.position
	var b: Vector2 = Vector2(r.end.x, r.position.y)
	var c: Vector2 = r.end
	var d: Vector2 = Vector2(r.position.x, r.end.y)
	for pair: Array in [[a, b], [b, c], [c, d], [d, a]]:
		draw_dashed_line(pair[0], pair[1], UiTokens.LINE, STROKE, DASH, false)


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		queue_redraw()

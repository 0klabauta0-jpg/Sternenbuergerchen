class_name UiSelectionCorners
extends Control
## Auswahlmarke: vier Eckwinkel um ein beliebiges Ziel-Control (statt Vollrahmen).
## Benutzung: UiSelectionCorners.new().attach(ziel). Folgt Lage und Größe des Ziels, fängt keine Mausereignisse ab.
## Farbe aus UiTokens (AMBER), Linienstärke und Schenkellänge einstellbar.

var target: Control
var corner_color: Color = UiTokens.AMBER
var line_width: int = 2
var arm_length: int = 12
## Abstand der Winkel nach außen vom Rand des Ziels.
var outset: int = 2

var _last_rect: Rect2 = Rect2()
## Naechste Scroll-Liste ueber dem Ziel: top_level schneidet sie nicht ab, also selbst ausblenden (Review HU4).
var _clip: ScrollContainer = null


## Maße einstellen (vor attach). Entwurf E1: configure(10, 2, 3). Ohne Aufruf bleiben 12 / 2 / 2 (O2).
func configure(arm: int, width: int, out: int) -> UiSelectionCorners:
	arm_length = arm
	line_width = width
	outset = out
	return self


func _init() -> void:
	name = "SelectionCorners"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE


## Hängt die Marke als Kind an das Ziel und folgt ihm.
func attach(next_target: Control) -> UiSelectionCorners:
	target = next_target
	top_level = true
	z_index = 10
	target.add_child(self)
	_clip = null
	var parent: Node = target.get_parent()
	while parent != null:
		if parent is ScrollContainer:
			_clip = parent
			break
		parent = parent.get_parent()
	_sync()
	set_process(true)
	return self


## Als Hinweisziel (Tutor): einmal kurz einblenden (UiTokens.T_300), danach ruhig stehen. Keine Schleife, kein Pulsieren.
func appear_once() -> UiSelectionCorners:
	UiMotion.fade_in(self, 0.0, UiTokens.T_300)
	return self


func _process(_delta: float) -> void:
	if target == null or not is_instance_valid(target):
		queue_free()
		return
	_sync()


func _sync() -> void:
	var target_rect: Rect2 = target.get_global_rect()
	var inside: bool = _clip == null or not is_instance_valid(_clip) or _clip.get_global_rect().grow(1.0).encloses(target_rect)
	visible = target.is_visible_in_tree() and inside
	var rect: Rect2 = target_rect.grow(float(outset))
	if rect == _last_rect:
		return
	_last_rect = rect
	global_position = rect.position
	size = rect.size
	queue_redraw()


func _draw() -> void:
	var w: float = float(line_width)
	var a: float = float(arm_length)
	var right: float = size.x
	var bottom: float = size.y
	# oben links
	draw_rect(Rect2(0.0, 0.0, a, w), corner_color)
	draw_rect(Rect2(0.0, 0.0, w, a), corner_color)
	# oben rechts
	draw_rect(Rect2(right - a, 0.0, a, w), corner_color)
	draw_rect(Rect2(right - w, 0.0, w, a), corner_color)
	# unten links
	draw_rect(Rect2(0.0, bottom - w, a, w), corner_color)
	draw_rect(Rect2(0.0, bottom - a, w, a), corner_color)
	# unten rechts
	draw_rect(Rect2(right - a, bottom - w, a, w), corner_color)
	draw_rect(Rect2(right - w, bottom - a, w, a), corner_color)

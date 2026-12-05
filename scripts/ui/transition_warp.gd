class_name TransitionWarp
extends Control
## Übergang „Schiff geht in den Warp“ (Paket E5, 05.12.2026).
## Zwei gemalte Ebenen mit leichter Parallaxe: Sternfeld hinten (driftet wenig), Entermesser vorne
## (fliegt schneller in die Tiefe zum Warppunkt). Am Ende blitzt der Warppunkt in Knochenweiß auf.
##
## Nur Anzeige: kein Spielzustand, keine Szenenwechsel, keine Ladesteuerung. Der Aufrufer verbindet
## `finished` VOR `play()` und entscheidet selbst, was danach kommt.
## - Klick oder Esc (bzw. `ui_cancel`) überspringt; das Ereignis wird verbraucht, damit das Spielmenü
##   nicht aufgeht.
## - Bei „Bewegungen reduzieren“ (`UiMotion.is_reduced()`) entfällt der Übergang: `play()` setzt sofort
##   den Endzustand und meldet `finished(true)`.
## - Eine einzige Tween-Spur treibt `progress` (0..1); alles Sichtbare leitet sich daraus ab. Kein _process.

signal finished(skipped: bool)

## Dauer des ganzen Übergangs (Vorgabe 1,5–2,5 s).
const DURATION_MIN: float = 1.5
const DURATION_MAX: float = 2.5
## Farben laut STILGUIDE.md
const COLOR_BONE: Color = Color("#DBCAAA")
const COLOR_CYAN: Color = Color("#55DBDC")
const COLOR_NIGHT: Color = Color("#111A1D")
## Lage des Warppunkts im Hintergrundbild (Anteil von Breite/Höhe; im Bild gemalt).
const WARP_POINT_UV: Vector2 = Vector2(0.60, 0.40)
## Abschnitte im Verlauf
const SHIP_END: float = 0.86
const STREAK_START: float = 0.30
const FLASH_PEAK: float = 0.90
const STREAK_COUNT: int = 56

@export var background_texture: Texture2D
@export var ship_texture: Texture2D
@export_range(1.5, 2.5, 0.05) var duration: float = 2.0
## true: Übergang blendet nach dem Blitz aus und gibt den Blick auf das Darunterliegende frei.
## false: endet auf dem knochenweißen Blitz (der Aufrufer tauscht darunter die Ansicht und entfernt den Übergang).
@export var fade_out_at_end: bool = true
## true: entfernt sich nach `finished` selbst.
@export var free_on_finish: bool = true

var progress: float = 0.0:
	set(value):
		progress = clampf(value, 0.0, 1.0)
		_apply_progress()

var _tween: Tween = null
var _playing: bool = false
var _done: bool = false
var _was_skipped: bool = false
var _streak_angles: PackedFloat32Array = PackedFloat32Array()
var _streak_offsets: PackedFloat32Array = PackedFloat32Array()

@onready var _background: TextureRect = $Background
@onready var _streaks: Control = $Streaks
@onready var _ship: TextureRect = $Ship
@onready var _warp_point: TextureRect = $WarpPoint
@onready var _flash: ColorRect = $Flash


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	if background_texture != null:
		_background.texture = background_texture
	if ship_texture != null:
		_ship.texture = ship_texture
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261205
	for i in STREAK_COUNT:
		_streak_angles.append(rng.randf() * TAU)
		_streak_offsets.append(rng.randf())
	_streaks.draw.connect(_draw_streaks)
	resized.connect(_apply_progress)
	_apply_progress()


func is_playing() -> bool:
	return _playing


func is_done() -> bool:
	return _done


func was_skipped() -> bool:
	return _was_skipped


## Startet den Übergang. Bei reduzierter Bewegung endet er sofort.
func play() -> void:
	if _done or _playing:
		return
	if UiMotion.is_reduced():
		_finish(true)
		return
	_playing = true
	progress = 0.0
	_tween = create_tween()
	_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_tween.tween_property(self, "progress", 1.0, clampf(duration, DURATION_MIN, DURATION_MAX))
	_tween.finished.connect(_finish.bind(false))


## Überspringt: sofort Endzustand und `finished(true)`.
func skip() -> void:
	if _done:
		return
	_finish(true)


func _input(event: InputEvent) -> void:
	if not _playing or not is_visible_in_tree():
		return
	var key := event as InputEventKey
	var is_escape := key != null and key.pressed and not key.echo and key.keycode == KEY_ESCAPE
	var mouse := event as InputEventMouseButton
	var is_click := mouse != null and mouse.pressed
	# Der Übergang deckt den ganzen Bildschirm; jeder Klick überspringt (in _input, damit nichts darunter ihn erhält).
	if is_escape or is_click or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		skip()


func _finish(skipped: bool) -> void:
	if _done:
		return
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = null
	_playing = false
	_done = true
	_was_skipped = skipped
	progress = 1.0
	finished.emit(skipped)
	if free_on_finish:
		queue_free()


func _apply_progress() -> void:
	if not is_node_ready():
		return
	var view: Vector2 = size
	if view.x <= 0.0 or view.y <= 0.0:
		return
	var p: float = progress

	# Hintergrund: deckt den Bildschirm mit Rand für die Drift; driftet langsam (hintere Ebene).
	var tex_size: Vector2 = _background.texture.get_size() if _background.texture != null else view
	var cover: float = maxf(view.x / tex_size.x, view.y / tex_size.y) * (1.06 + 0.03 * p)
	var bg_size: Vector2 = tex_size * cover
	var drift: Vector2 = Vector2(-0.018, 0.010) * view.x * p
	_background.size = bg_size
	_background.position = (view - bg_size) * 0.5 + drift
	var warp_point: Vector2 = _background.position + bg_size * WARP_POINT_UV

	# Schiff: vordere Ebene, fliegt beschleunigt vom Betrachter weg in den Warppunkt.
	var ship_t: float = pow(clampf(p / SHIP_END, 0.0, 1.0), 2.2)
	var start_center: Vector2 = Vector2(0.43, 0.66) * view + Vector2(0.03, 0.0) * view.x * p
	var center: Vector2 = start_center.lerp(warp_point, ship_t)
	var ship_aspect: float = 0.64
	if _ship.texture != null:
		ship_aspect = _ship.texture.get_size().y / maxf(1.0, _ship.texture.get_size().x)
	var ship_w: float = view.x * 0.40 * lerpf(1.0, 0.012, ship_t)
	_ship.size = Vector2(ship_w, ship_w * ship_aspect)
	_ship.position = center - _ship.size * 0.5
	_ship.modulate.a = 1.0 - smoothstep(SHIP_END - 0.06, SHIP_END, p)

	# Warppunkt: kleiner Schein, der zum Blitz anschwillt.
	var glow: float = smoothstep(0.15, FLASH_PEAK, p)
	var flare: float = _peak(p, FLASH_PEAK, 0.10)
	var point_size: float = view.y * (0.05 + 0.10 * glow + 0.9 * flare)
	_warp_point.size = Vector2(point_size, point_size)
	_warp_point.position = warp_point - _warp_point.size * 0.5
	_warp_point.modulate.a = clampf(0.35 + 0.65 * glow, 0.0, 1.0)

	# Bildschirmblitz in Knochenweiß
	var flash_alpha: float = _peak(p, FLASH_PEAK, 0.06)
	if not fade_out_at_end and p >= FLASH_PEAK:
		flash_alpha = 1.0
	_flash.color = Color(COLOR_BONE, flash_alpha)

	# Ausblenden nach dem Blitz
	modulate.a = 1.0 - smoothstep(FLASH_PEAK + 0.02, 1.0, p) if fade_out_at_end else 1.0

	_streaks.set_meta("warp_point", warp_point)
	_streaks.queue_redraw()


## Dreieckige Spitze um `center` mit halber Breite `half`, weich gerundet.
func _peak(p: float, center: float, half: float) -> float:
	var d: float = absf(p - center) / half
	return smoothstep(1.0, 0.0, d)


func _draw_streaks() -> void:
	var s: float = smoothstep(STREAK_START, FLASH_PEAK, progress) * (1.0 - smoothstep(FLASH_PEAK, 1.0, progress))
	if s <= 0.001:
		return
	var origin: Vector2 = _streaks.get_meta("warp_point", size * 0.5)
	var reach: float = size.length() * 0.75
	for i in STREAK_COUNT:
		var dir := Vector2.from_angle(_streak_angles[i])
		var offset: float = fposmod(_streak_offsets[i] + progress * 1.7, 1.0)
		var inner: float = reach * (0.06 + 0.7 * offset)
		var length: float = reach * (0.04 + 0.22 * s) * (0.5 + offset)
		var color: Color = COLOR_CYAN if i % 7 == 0 else COLOR_BONE
		color.a = 0.55 * s * (0.4 + offset * 0.6)
		_streaks.draw_line(origin + dir * inner, origin + dir * (inner + length), color, 1.0 + 1.5 * offset * s, true)

class_name TransitionWarp
extends Control
## Übergang „Schiff geht in den Warp“ (Paket E5, 05.12.2026).
## Ein gemaltes Sternfeld trägt das Bild und driftet leicht (Parallaxe der hinteren Ebene). Davor zieht eine
## kleine, undefinierbare Schiffssilhouette seitlich und weit entfernt vorbei:
##   Gleiten -> Beschleunigen (Triebwerksglühen heller, Rumpf streckt sich) -> Warp-Eintritt (Warplinien ziehen
##   sich zum Schiff, das Schiff schießt in den Warppunkt) -> heller Warpblitz in Knochenweiß.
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
const COLOR_SAND: Color = Color("#E5B77D")
const COLOR_HULL: Color = Color("#161F22")
## Strahlfarben wie beim Abgasstrahl im Einsatz (ENTERMESSER_ABGASSTRAHL_2026_12_02).
const JET_CORE: Color = Color(0.70, 0.91, 1.0)
const JET_OUTER: Color = Color(0.16, 0.50, 0.92)
## Lage des Warppunkts im Hintergrundbild (Anteil von Breite/Höhe; im Bild gemalt).
const WARP_POINT_UV: Vector2 = Vector2(0.60, 0.40)
## Abschnitte im Verlauf
const ACCEL_START: float = 0.30
const WARP_ENTRY: float = 0.62
const SHIP_END: float = 0.86
const FLASH_PEAK: float = 0.90
const WARPLET_COUNT: int = 44
## Silhouette (Bug zeigt nach +x, Länge 1): schlanker Rumpf, Finne oben, Triebwerksblock hinten.
const HULL: PackedVector2Array = [
	Vector2(0.00, -0.09), Vector2(0.10, -0.13), Vector2(0.30, -0.12), Vector2(0.36, -0.26), Vector2(0.48, -0.26),
	Vector2(0.52, -0.12), Vector2(0.78, -0.08), Vector2(1.00, 0.00), Vector2(0.80, 0.07), Vector2(0.46, 0.11),
	Vector2(0.14, 0.12), Vector2(0.00, 0.08),
]
## Länge der Silhouette in Anteil der Bildbreite (klein, weit weg).
const SHIP_LENGTH: float = 0.062

@export var background_texture: Texture2D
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
var _warplet_lanes: PackedFloat32Array = PackedFloat32Array()
var _warplet_offsets: PackedFloat32Array = PackedFloat32Array()
var _jet_texture: GradientTexture2D = null
## Aktuelle Lage der Silhouette (für Zeichnung und Prüfer).
var ship_position: Vector2 = Vector2.ZERO
var ship_length: float = 0.0
var ship_alpha: float = 1.0
var warp_point: Vector2 = Vector2.ZERO

@onready var _background: TextureRect = $Background
@onready var _streaks: Control = $Streaks
@onready var _ship: Control = $Ship
@onready var _warp_point: TextureRect = $WarpPoint
@onready var _engines: Control = $Engines
@onready var _flash: ColorRect = $Flash


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	if background_texture != null:
		_background.texture = background_texture
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261205
	for i in WARPLET_COUNT:
		_warplet_lanes.append(rng.randf_range(-1.0, 1.0))
		_warplet_offsets.append(rng.randf())
	_jet_texture = _make_jet_texture()
	var additive := CanvasItemMaterial.new()
	additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_engines.material = additive
	_streaks.material = additive
	_streaks.draw.connect(_draw_warplets)
	_ship.draw.connect(_draw_ship)
	_engines.draw.connect(_draw_engines)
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
	play_from(0.0)


## Startet den Übergang mitten im Verlauf (z. B. 0.8: nur Warp-Eintritt und Blitz, für das Ende eines Ladebildschirms).
## Die Restdauer ist der passende Anteil von `duration` (bei 0.8 und 2 s also 0,4 s). Bei reduzierter Bewegung endet er sofort.
func play_from(start_progress: float) -> void:
	if _done or _playing:
		return
	if UiMotion.is_reduced():
		_finish(true)
		return
	var start: float = clampf(start_progress, 0.0, 0.99)
	_playing = true
	progress = start
	_tween = create_tween()
	_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_tween.tween_property(self, "progress", 1.0, clampf(duration, DURATION_MIN, DURATION_MAX) * (1.0 - start))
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


## Triebwerksglühen: ruhig beim Gleiten, heller beim Beschleunigen, voll beim Warp-Eintritt; leichtes Flackern.
func engine_intensity(p: float) -> float:
	var flicker: float = 0.06 * sin(p * TAU * 11.0) + 0.04 * sin(p * TAU * 23.0 + 1.3)
	return clampf(0.45 + 0.7 * smoothstep(ACCEL_START, WARP_ENTRY, p) + 0.8 * smoothstep(WARP_ENTRY, SHIP_END - 0.04, p) + flicker, 0.0, 2.2)


## Streckung der Silhouette in Flugrichtung (1 = ruhig).
func ship_stretch(p: float) -> float:
	return 1.0 + 0.45 * smoothstep(ACCEL_START, WARP_ENTRY, p) + 2.5 * smoothstep(WARP_ENTRY + 0.12, SHIP_END, p)


## Stärke der Warplinien (0..1).
func warplet_strength(p: float) -> float:
	return smoothstep(WARP_ENTRY - 0.08, WARP_ENTRY + 0.10, p) * (1.0 - smoothstep(FLASH_PEAK, 1.0, p))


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
	var drift: Vector2 = Vector2(-0.018, 0.006) * view.x * p
	_background.size = bg_size
	_background.position = (view - bg_size) * 0.5 + drift
	warp_point = _background.position + bg_size * WARP_POINT_UV

	# Silhouette: seitlich, weit weg. Gleitet von links heran, beschleunigt, schießt dann in den Warppunkt.
	var start: Vector2 = Vector2(warp_point.x - view.x * 0.40, warp_point.y + view.y * 0.035)
	var entry: Vector2 = start.lerp(warp_point, 0.55)
	if p < WARP_ENTRY:
		# Gleiten und Beschleunigen: Weg wächst quadratisch (Tempo steigt).
		var t: float = p / WARP_ENTRY
		ship_position = start.lerp(entry, 0.35 * t + 0.65 * t * t)
	else:
		var t2: float = pow(clampf((p - WARP_ENTRY) / (SHIP_END - WARP_ENTRY), 0.0, 1.0), 1.8)
		ship_position = entry.lerp(warp_point, t2)
	ship_length = view.x * SHIP_LENGTH * lerpf(1.0, 0.35, smoothstep(WARP_ENTRY + 0.10, SHIP_END, p))
	ship_alpha = 1.0 - smoothstep(SHIP_END - 0.05, SHIP_END, p)

	# Warppunkt: kleiner Schein, der beim Eintritt wächst und zum Blitz anschwillt.
	var glow: float = smoothstep(0.10, FLASH_PEAK, p)
	var flare: float = _peak(p, FLASH_PEAK, 0.10)
	var point_size: float = view.y * (0.04 + 0.10 * glow + 0.9 * flare)
	_warp_point.size = Vector2(point_size, point_size)
	_warp_point.position = warp_point - _warp_point.size * 0.5
	_warp_point.modulate.a = clampf(0.30 + 0.70 * glow, 0.0, 1.0)

	# Bildschirmblitz in Knochenweiß
	var flash_alpha: float = _peak(p, FLASH_PEAK, 0.06)
	if not fade_out_at_end and p >= FLASH_PEAK:
		flash_alpha = 1.0
	_flash.color = Color(COLOR_BONE, flash_alpha)

	# Ausblenden nach dem Blitz
	modulate.a = 1.0 - smoothstep(FLASH_PEAK + 0.02, 1.0, p) if fade_out_at_end else 1.0

	_streaks.queue_redraw()
	_ship.queue_redraw()
	_engines.queue_redraw()


## Weiche Spitze um `center` mit halber Breite `half`.
func _peak(p: float, center: float, half: float) -> float:
	var d: float = absf(p - center) / half
	return smoothstep(1.0, 0.0, d)


## Flugrichtung (Einheitsvektor) der Silhouette.
func _heading() -> Vector2:
	var start: Vector2 = Vector2(warp_point.x - size.x * 0.40, warp_point.y + size.y * 0.035)
	return (warp_point - start).normalized()


func _hull_point(local: Vector2, stretch: float) -> Vector2:
	var forward: Vector2 = _heading()
	var up: Vector2 = Vector2(forward.y, -forward.x)
	# Rumpf hinten verankert, Bug wird gestreckt; Mitte der Silhouette liegt auf ship_position.
	var along: float = (local.x - 0.5) * ship_length * stretch
	return ship_position + forward * along - up * local.y * ship_length


func _draw_ship() -> void:
	if ship_alpha <= 0.01 or ship_length <= 0.0:
		return
	var stretch: float = ship_stretch(progress)
	var points := PackedVector2Array()
	for local in HULL:
		points.append(_hull_point(local, stretch))
	_ship.draw_colored_polygon(points, Color(COLOR_HULL, ship_alpha))
	# Schmale warme Lichtkante oben (Abendlicht wie im Hauptmenübild)
	var rim := PackedVector2Array()
	for i in range(0, 8):
		rim.append(_hull_point(HULL[i], stretch))
	_ship.draw_polyline(rim, Color(COLOR_SAND, 0.55 * ship_alpha), maxf(1.0, ship_length * 0.018), true)


func _draw_engines() -> void:
	if _jet_texture == null or ship_alpha <= 0.01 or ship_length <= 0.0:
		return
	var p: float = progress
	var intensity: float = engine_intensity(p)
	var stretch: float = ship_stretch(p)
	var nozzle: Vector2 = _hull_point(Vector2(0.0, 0.0), stretch)
	var back: Vector2 = -_heading()
	# Abgasschweif: gestreckter Schein nach hinten, länger mit dem Tempo.
	var trail_len: float = ship_length * (0.25 + 1.6 * smoothstep(ACCEL_START, SHIP_END, p))
	var trail_w: float = ship_length * 0.13
	# Dicht überlappende Scheine ergeben einen durchgehenden Strahl (keine einzelnen Blasen).
	var steps: int = maxi(8, int(trail_len / maxf(1.0, trail_w * 0.35)))
	for i in steps:
		var f: float = float(i) / float(steps)
		var c: Vector2 = nozzle + back * trail_len * f
		var r: float = trail_w * (1.0 - f * 0.75)
		_engines.draw_texture_rect(_jet_texture, Rect2(c - Vector2(r, r), Vector2(r, r) * 2.0), false,
			Color(JET_OUTER, clampf(0.16 * intensity * (1.0 - f), 0.0, 0.5) * ship_alpha))
	# Halo und heller Kern an der Düse
	var halo: float = ship_length * (0.18 + 0.20 * intensity)
	_engines.draw_texture_rect(_jet_texture, Rect2(nozzle - Vector2(halo, halo), Vector2(halo, halo) * 2.0), false,
		Color(JET_OUTER, clampf(0.45 * intensity, 0.0, 0.9) * ship_alpha))
	var core: float = ship_length * (0.06 + 0.05 * intensity)
	_engines.draw_texture_rect(_jet_texture, Rect2(nozzle - Vector2(core, core), Vector2(core, core) * 2.0), false,
		Color(JET_CORE, clampf(0.8 * intensity, 0.0, 1.0) * ship_alpha))


## Warplinien: dünne Lichtstreifen, die von vorn am Schiff vorbei nach hinten ziehen und dabei zur Schiffslinie
## hin zusammenlaufen.
func _draw_warplets() -> void:
	var s: float = warplet_strength(progress)
	if s <= 0.001:
		return
	var forward: Vector2 = _heading()
	var up: Vector2 = Vector2(forward.y, -forward.x)
	var spread: float = size.y * 0.30
	var center: Vector2 = ship_position if ship_alpha > 0.01 else warp_point
	for i in WARPLET_COUNT:
		var phase: float = fposmod(_warplet_offsets[i] + progress * 3.2, 1.0)
		# Von weit vorn (phase 0) nach hinten (phase 1); seitlicher Abstand schrumpft zur Schiffslinie.
		var lateral: float = _warplet_lanes[i] * spread * lerpf(1.0, 0.12, phase * s)
		var along: float = lerpf(size.x * 0.55, -size.x * 0.65, phase)
		var head: Vector2 = center + forward * along + up * lateral
		var length: float = size.x * (0.03 + 0.20 * s) * (0.4 + 0.6 * phase)
		var tail: Vector2 = head + forward * length
		var color: Color = COLOR_CYAN if i % 5 == 0 else COLOR_BONE
		color.a = 0.55 * s * sin(phase * PI)
		_streaks.draw_line(tail, head, color, 1.0 + 1.2 * s, true)


func _make_jet_texture() -> GradientTexture2D:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
	gradient.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.45), Color(1, 1, 1, 0)])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 128
	texture.height = 128
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	return texture

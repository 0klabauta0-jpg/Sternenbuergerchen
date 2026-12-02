class_name UiMotion
extends RefCounted
## Bewegungen der Oberfläche (Paket O3): nur statische Funktionen, kein _process, nur Tweens am Control.
## - Jeder Aufruf beendet zuerst eine laufende Bewegung desselben Controls (Merker im Meta-Feld "ui_motion_tween")
##   und stellt dessen Ausgangslage wieder her. Danach hängt höchstens ein Tween am Control.
## - Mit set_reduced(true) setzt jede Funktion sofort den Endzustand (Einstellung "Bewegungen reduzieren").
## - Zeiten nur aus UiTokens (T_*). UiMotion spielt keine Töne (dafür UiSound).
## - Lagen (position) werden nur während der Bewegung verändert; der Endzustand ist die ursprüngliche Lage.

const META_TWEEN: String = "ui_motion_tween"
const META_REST: String = "ui_motion_rest"
const META_KIND: String = "ui_motion_kind"
const META_LIFT_REST: String = "ui_motion_lift_rest_scale"

## Paket O7: Abheben beim Ziehen 1,05 (vorher 1,04; Auftrag O7 „Objekt hebt sich leicht, scale 1.05“).
const LIFT_SCALE: Vector2 = Vector2(1.05, 1.05)
## Press: 1 px nach unten und zurück.
const PRESS_PIXELS: float = 1.0
## Pulsieren: Deckkraft sinkt auf diesen Anteil und kehrt zurück; eine Hälfte dauert 3 x T_300 (ruhig).
const PULSE_LOW: float = 0.6
const PULSE_HALF: float = UiTokens.T_300 * 3.0

static var _reduced: bool = false


static func set_reduced(enabled: bool) -> void:
	_reduced = enabled


static func is_reduced() -> bool:
	return _reduced


## Läuft gerade eine Bewegung an diesem Control?
static func is_moving(control: Control) -> bool:
	if control == null or not is_instance_valid(control):
		return false
	var tween: Tween = tween_of(control)
	return tween != null and tween.is_valid()


## Der Tween, der gerade an diesem Control hängt (null, wenn keiner).
static func tween_of(control: Control) -> Tween:
	if control == null or not is_instance_valid(control) or not control.has_meta(META_TWEEN):
		return null
	return control.get_meta(META_TWEEN) as Tween


static func appear(control: Control, from_offset: Vector2 = Vector2.ZERO, duration: float = UiTokens.T_150) -> void:
	if control == null or not is_instance_valid(control):
		return
	_stop(control)
	var rest_position: Vector2 = control.position
	var rest_modulate: Color = control.modulate
	rest_modulate.a = 1.0
	control.visible = true
	if _instant(control):
		control.modulate = rest_modulate
		return
	control.modulate.a = 0.0
	control.position = rest_position + from_offset
	var tween: Tween = control.create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(control, "modulate:a", 1.0, duration)
	tween.tween_property(control, "position", rest_position, duration)
	_track(control, tween, {"position": rest_position, "modulate": rest_modulate}, "appear")


## Blendet aus und setzt danach visible = false; Lage und Deckkraft stehen danach wieder wie vorher (für das nächste appear).
static func disappear(control: Control, to_offset: Vector2 = Vector2.ZERO, duration: float = UiTokens.T_100) -> void:
	if control == null or not is_instance_valid(control):
		return
	_stop(control)
	var rest_position: Vector2 = control.position
	var rest_modulate: Color = control.modulate
	if _instant(control):
		control.visible = false
		return
	var tween: Tween = control.create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tween.tween_property(control, "modulate:a", 0.0, duration)
	tween.tween_property(control, "position", rest_position + to_offset, duration)
	tween.chain().tween_callback(func() -> void:
		control.position = rest_position
		control.modulate = rest_modulate
		control.visible = false)
	_track(control, tween, {"position": rest_position, "modulate": rest_modulate}, "disappear")


## Nur Deckkraft: nach delay Sekunden von 0 auf 1 (O11, Einsatzbericht baut sich zeilenweise auf). Lage und Sichtbarkeit bleiben unberührt.
## Mit "Bewegungen reduzieren" (oder ausserhalb des Baums) steht sofort der Endzustand (Deckkraft 1).
static func fade_in(control: Control, delay: float = 0.0, duration: float = UiTokens.T_150) -> void:
	if control == null or not is_instance_valid(control):
		return
	_stop(control)
	var rest_modulate: Color = control.modulate
	rest_modulate.a = 1.0
	if _instant(control):
		control.modulate = rest_modulate
		return
	control.modulate.a = 0.0
	var tween: Tween = control.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if delay > 0.0:
		tween.tween_interval(delay)
	tween.tween_property(control, "modulate:a", 1.0, duration)
	_track(control, tween, {"modulate": rest_modulate}, "fade_in")


## 1 px nach unten und zurück (zusammen T_100).
static func press(control: Control) -> void:
	if control == null or not is_instance_valid(control):
		return
	_stop(control)
	if _instant(control):
		return
	var rest_position: Vector2 = control.position
	var tween: Tween = control.create_tween().set_trans(Tween.TRANS_SINE)
	tween.tween_property(control, "position", rest_position + Vector2(0.0, PRESS_PIXELS), UiTokens.T_100 * 0.5).set_ease(Tween.EASE_OUT)
	tween.tween_property(control, "position", rest_position, UiTokens.T_100 * 0.5).set_ease(Tween.EASE_IN)
	_track(control, tween, {"position": rest_position}, "press")


## Zahl zählt von from nach to; format ist ein Formattext mit einem Platzhalter, z. B. "%d Cr" oder "%.1f".
static func count_to(label: Label, from: float, to: float, format: String, duration: float = UiTokens.T_300) -> void:
	if label == null or not is_instance_valid(label):
		return
	_stop(label)
	var end_text: String = format % to
	if _instant(label):
		label.text = end_text
		return
	label.text = format % from
	var tween: Tween = label.create_tween()
	tween.tween_method(func(value: float) -> void: label.text = format % value, from, to, duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_callback(func() -> void: label.text = end_text)
	_track(label, tween, {}, "count_to")


static func fill_to(bar: Range, to: float, duration: float = UiTokens.T_200) -> void:
	if bar == null or not is_instance_valid(bar):
		return
	_stop(bar)
	if _instant(bar):
		bar.value = to
		return
	var tween: Tween = bar.create_tween()
	tween.tween_property(bar, "value", to, duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_track(bar, tween, {}, "fill_to")


## Beim Ziehen: etwas größer (Faktor 1,05), bleibt so, bis settle oder fly_back aufgerufen wird.
## tilt_degrees: kleine Drehung des angehobenen Gegenstands (Paket O7, Korrektur 1: gezogene Kachel ~4°). Ausnahme von der
## Regel "nur Position, Größe, Deckkraft": nur beim Ziehen, settle und fly_back drehen zurück auf 0.
static func lift(control: Control, tilt_degrees: float = 0.0) -> void:
	if control == null or not is_instance_valid(control):
		return
	_stop(control)
	control.pivot_offset = control.size * 0.5
	if not control.has_meta(META_LIFT_REST):
		control.set_meta(META_LIFT_REST, control.scale)
	if _instant(control):
		control.scale = LIFT_SCALE
		control.rotation_degrees = tilt_degrees
		return
	var tween: Tween = control.create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(control, "scale", LIFT_SCALE, UiTokens.T_100)
	if not is_zero_approx(tilt_degrees):
		tween.tween_property(control, "rotation_degrees", tilt_degrees, UiTokens.T_100)
	_track(control, tween, {}, "lift")


## Einrasten: zurück auf die Größe vor lift (Standard 1) mit kleinem Nachfedern.
static func settle(control: Control) -> void:
	if control == null or not is_instance_valid(control):
		return
	_stop(control)
	control.pivot_offset = control.size * 0.5
	var rest_scale: Vector2 = _take_rest_scale(control)
	if _instant(control):
		control.scale = rest_scale
		control.rotation_degrees = 0.0
		return
	var tween: Tween = control.create_tween().set_parallel(true)
	tween.tween_property(control, "scale", rest_scale, UiTokens.T_150).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if not is_zero_approx(control.rotation_degrees):
		tween.tween_property(control, "rotation_degrees", 0.0, UiTokens.T_150)
	_track(control, tween, {}, "settle")


## Zurückfliegen zur Ausgangslage (globale Lage), dabei wieder auf die Größe vor lift.
static func fly_back(control: Control, to_global: Vector2) -> void:
	if control == null or not is_instance_valid(control):
		return
	_stop(control)
	control.pivot_offset = control.size * 0.5
	var rest_scale: Vector2 = _take_rest_scale(control)
	if _instant(control):
		control.scale = rest_scale
		control.rotation_degrees = 0.0
		control.position = _local_of(control, to_global)
		return
	# Über "position" fliegen (nicht über global_position): die Größe ändert sich dabei, und global_position würde den Drehpunkt mitrechnen.
	var tween: Tween = control.create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(control, "position", _local_of(control, to_global), UiTokens.T_200)
	tween.tween_property(control, "scale", rest_scale, UiTokens.T_200)
	if not is_zero_approx(control.rotation_degrees):
		tween.tween_property(control, "rotation_degrees", 0.0, UiTokens.T_200)
	_track(control, tween, {}, "fly_back")


## Ruhiges Pulsieren der Deckkraft, bis pulse_stop. Reduziert: bleibt ruhig stehen.
static func pulse_start(control: Control) -> void:
	if control == null or not is_instance_valid(control):
		return
	_stop(control)
	if _instant(control):
		return
	var base: Color = control.modulate
	var tween: Tween = control.create_tween().set_loops().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(control, "modulate:a", base.a * PULSE_LOW, PULSE_HALF)
	tween.tween_property(control, "modulate:a", base.a, PULSE_HALF)
	_track(control, tween, {"modulate": base}, "pulse")


## Beendet das Pulsieren und stellt die Deckkraft von vorher wieder her. Andere Bewegungen bleiben unberührt.
static func pulse_stop(control: Control) -> void:
	if control == null or not is_instance_valid(control):
		return
	if not control.has_meta(META_KIND) or String(control.get_meta(META_KIND)) != "pulse":
		return
	_stop(control)


## Kurzes Aufleuchten: modulate geht zur Farbe und zurück auf den vorherigen Wert.
static func flash(control: Control, color: Color) -> void:
	if control == null or not is_instance_valid(control):
		return
	_stop(control)
	if _instant(control):
		return
	var base: Color = control.modulate
	var tween: Tween = control.create_tween().set_trans(Tween.TRANS_SINE)
	tween.tween_property(control, "modulate", color, UiTokens.T_100).set_ease(Tween.EASE_OUT)
	tween.tween_property(control, "modulate", base, UiTokens.T_200).set_ease(Tween.EASE_IN)
	_track(control, tween, {"modulate": base}, "flash")


# ---------------------------------------------------------------- intern

static func _instant(control: Control) -> bool:
	return _reduced or not control.is_inside_tree()


## Beendet eine laufende Bewegung und stellt gemerkte Ausgangswerte (Lage, Deckkraft) wieder her.
static func _stop(control: Control) -> void:
	var running: Tween = tween_of(control)
	if running != null and running.is_valid():
		running.kill()
	if control.has_meta(META_TWEEN):
		control.remove_meta(META_TWEEN)
	if control.has_meta(META_KIND):
		control.remove_meta(META_KIND)
	if control.has_meta(META_REST):
		var rest: Dictionary = control.get_meta(META_REST)
		for key: Variant in rest.keys():
			control.set(String(key), rest[key])
		control.remove_meta(META_REST)


static func _track(control: Control, tween: Tween, rest: Dictionary, kind: String) -> void:
	control.set_meta(META_TWEEN, tween)
	control.set_meta(META_KIND, kind)
	if not rest.is_empty():
		control.set_meta(META_REST, rest)
	# A Tween owns its signal callbacks. Capturing the Tween itself here would
	# retain it after the control is freed or the animation is killed.
	var control_ref: WeakRef = weakref(control)
	var tween_ref: WeakRef = weakref(tween)
	tween.finished.connect(func() -> void:
		var finished_control := control_ref.get_ref() as Control
		var finished_tween := tween_ref.get_ref() as Tween
		if finished_control != null and finished_tween != null:
			_release(finished_control, finished_tween))


## Nach Ablauf hängt nichts mehr am Control.
static func _release(control: Control, tween: Tween) -> void:
	if not is_instance_valid(control):
		return
	if tween_of(control) != tween:
		return
	control.remove_meta(META_TWEEN)
	if control.has_meta(META_KIND):
		control.remove_meta(META_KIND)
	if control.has_meta(META_REST):
		control.remove_meta(META_REST)


## Lage im Elternknoten, die der globalen Lage entspricht (ohne Größe und Drehpunkt des Controls selbst).
static func _local_of(control: Control, global_point: Vector2) -> Vector2:
	var parent := control.get_parent() as CanvasItem
	if parent == null:
		return global_point
	return parent.get_global_transform().affine_inverse() * global_point


static func _take_rest_scale(control: Control) -> Vector2:
	var rest_scale: Vector2 = control.get_meta(META_LIFT_REST, Vector2.ONE)
	if control.has_meta(META_LIFT_REST):
		control.remove_meta(META_LIFT_REST)
	return rest_scale

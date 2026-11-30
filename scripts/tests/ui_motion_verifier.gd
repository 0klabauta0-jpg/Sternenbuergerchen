extends SceneTree
## Prüfer UiMotion (Paket O3), kopflos: Endzustand je Bewegung, reduziert = sofort Endzustand, kein Tween bleibt hängen,
## Doppelaufruf hinterlässt genau einen Tween, Einstellung "reduce_motion", Zuordnung der sechs Bedientöne.
## Schreibt nichts (liest nur die Einstellungsdatei des Wegwerfprofils).
## Start: godot_console.exe --headless --path . -s scripts/tests/ui_motion_verifier.gd  (über nachlauf.ps1)
const MOTION: GDScript = preload("res://scripts/ui/ui_motion.gd")
const SOUND: GDScript = preload("res://scripts/ui/ui_sound.gd")
const CONTRACT: GDScript = preload("res://scripts/ui/game_settings_contract.gd")

var passed: int = 0
var failed: int = 0
var _stage: Control = null


func _init() -> void:
	_run.call_deferred()


func check(ok: bool, label: String) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
	print("PASS: " if ok else "FAIL: ", label)


func _near(a: float, b: float, eps: float = 0.01) -> bool:
	return absf(a - b) <= eps


func _near_v(a: Vector2, b: Vector2, eps: float = 0.01) -> bool:
	return a.distance_to(b) <= eps


func _wait(seconds: float) -> void:
	await create_timer(seconds, true, false, true).timeout


func _panel(pos: Vector2 = Vector2(20, 30)) -> Panel:
	var panel := Panel.new()
	panel.position = pos
	panel.size = Vector2(100, 40)
	_stage.add_child(panel)
	return panel


func _has_tween(control: Control) -> bool:
	return control.has_meta("ui_motion_tween")


func _run() -> void:
	MOTION.set_reduced(false)
	_stage = Control.new()
	_stage.position = Vector2.ZERO
	_stage.size = Vector2(800, 600)
	root.add_child(_stage)
	# Anlauf: die ersten Bilder nach dem Start können lang sein; ein Tween macht im ersten Bild noch keinen Schritt.
	await process_frame
	await _wait(0.3)
	for i in 5:
		await process_frame

	await _test_end_states()
	await _test_interrupt()
	await _test_pulse()
	await _test_reduced()
	_test_settings_contract()
	await _test_escape_menu_switch()
	_test_sounds()

	MOTION.set_reduced(false)
	print("UI_MOTION_RESULT passed=%d failed=%d" % [passed, failed])
	quit(0 if failed == 0 else 1)


# ---------------------------------------------------------------- Endzustände

func _test_end_states() -> void:
	var dur: float = UiTokens.T_300 + 0.15
	# appear: Start unsichtbar und versetzt, Ende sichtbar auf der alten Lage.
	var a := _panel()
	a.visible = false
	MOTION.appear(a, Vector2(0, 12))
	check(a.visible and _near(a.modulate.a, 0.0) and _near_v(a.position, Vector2(20, 42)), "appear: Anfang sichtbar, Deckkraft 0, um 12 px versetzt")
	check(_has_tween(a), "appear: Tween hängt während der Bewegung am Control")
	await _wait(UiTokens.T_150 + 0.15)
	check(a.visible and _near(a.modulate.a, 1.0) and _near_v(a.position, Vector2(20, 30)), "appear: Ende Deckkraft 1, Lage wie vorher")
	check(not _has_tween(a), "appear: nach Ablauf hängt nichts mehr am Control")

	# disappear: danach unsichtbar, Lage und Deckkraft wie vorher.
	var d := _panel()
	MOTION.disappear(d, Vector2(0, 12))
	check(d.visible, "disappear: Anfang noch sichtbar")
	await _wait(UiTokens.T_100 + 0.15)
	check(not d.visible and _near_v(d.position, Vector2(20, 30)) and _near(d.modulate.a, 1.0), "disappear: Ende visible = false, Lage und Deckkraft wie vorher")
	check(not _has_tween(d), "disappear: nach Ablauf hängt nichts mehr am Control")
	MOTION.appear(d)
	await _wait(UiTokens.T_150 + 0.15)
	check(d.visible and _near(d.modulate.a, 1.0), "disappear dann appear: wieder sichtbar, Deckkraft 1")

	# press: 1 px nach unten, danach zurück.
	var p := _panel()
	MOTION.press(p)
	await _wait(UiTokens.T_100 * 0.5)
	check(p.position.y >= 30.0 and p.position.y <= 31.001, "press: höchstens 1 px nach unten")
	await _wait(UiTokens.T_100 + 0.1)
	check(_near_v(p.position, Vector2(20, 30)) and not _has_tween(p), "press: Ende Lage wie vorher, kein Tween")

	# count_to
	var label := Label.new()
	_stage.add_child(label)
	MOTION.count_to(label, 0.0, 1250.0, "%d Cr")
	check(label.text == "0 Cr", "count_to: Anfang 0 Cr")
	await _wait(dur)
	check(label.text == "1250 Cr" and not _has_tween(label), "count_to: Ende 1250 Cr, kein Tween")
	MOTION.count_to(label, 1.0, 2.5, "%.1f x")
	await _wait(dur)
	check(label.text == "2.5 x", "count_to: Kommazahl mit Format %.1f")

	# fill_to
	var bar := ProgressBar.new()
	bar.min_value = 0.0
	bar.max_value = 1.0
	bar.step = 0.001
	bar.value = 0.1
	_stage.add_child(bar)
	MOTION.fill_to(bar, 0.8)
	await _wait(UiTokens.T_200 + 0.15)
	check(_near(bar.value, 0.8, 0.002) and not _has_tween(bar), "fill_to: Ende Wert 0,8, kein Tween")

	# lift / settle
	var l := _panel()
	MOTION.lift(l)
	check(_near_v(l.pivot_offset, l.size * 0.5), "lift: Drehpunkt in der Mitte")
	await _wait(UiTokens.T_100 + 0.15)
	# O7: Abheben 1,05 (Auftrag O7), vorher 1,04.
	check(_near_v(l.scale, MOTION.LIFT_SCALE, 0.001) and is_equal_approx(MOTION.LIFT_SCALE.x, 1.05) and not _has_tween(l), "lift: Ende Größe 1,05, kein Tween")
	check(_near_v(l.position, Vector2(20, 30)), "lift: Lage unverändert")
	MOTION.settle(l)
	await _wait(UiTokens.T_150 + 0.15)
	check(_near_v(l.scale, Vector2.ONE, 0.001) and not _has_tween(l), "settle: Ende Größe 1, kein Tween")

	# fly_back
	var f := _panel(Vector2(300, 200))
	MOTION.lift(f)
	await _wait(UiTokens.T_100 + 0.1)
	MOTION.fly_back(f, Vector2(50, 60))
	await _wait(UiTokens.T_200 + 0.15)
	check(_near_v(f.global_position, Vector2(50, 60)) and _near_v(f.scale, Vector2.ONE, 0.001) and not _has_tween(f), "fly_back: Ende an der Zielposition, Größe 1, kein Tween")

	# flash
	var fl := _panel()
	fl.modulate = Color(0.9, 0.9, 0.9, 1.0)
	MOTION.flash(fl, Color(1.0, 0.7, 0.2, 1.0))
	await _wait(UiTokens.T_100)
	check(not _near(fl.modulate.b, 0.9, 0.05), "flash: nach T_100 ist die Farbe verändert")
	await _wait(UiTokens.T_200 + 0.15)
	check(fl.modulate.is_equal_approx(Color(0.9, 0.9, 0.9, 1.0)) and not _has_tween(fl), "flash: Ende modulate wie vorher, kein Tween")


# ---------------------------------------------------------------- Unterbrechen

func _test_interrupt() -> void:
	var a := _panel()
	a.visible = false
	MOTION.appear(a, Vector2(0, 12))
	var first: Tween = MOTION.tween_of(a)
	await _wait(0.05)
	MOTION.appear(a, Vector2(0, 12))
	var second: Tween = MOTION.tween_of(a)
	check(first is Tween and second is Tween and first != second, "Doppelaufruf: zwei verschiedene Tween-Objekte")
	check(not (first as Tween).is_valid() and (second as Tween).is_valid() and (second as Tween).is_running(), "Doppelaufruf: der erste ist beendet, genau einer läuft")
	await _wait(UiTokens.T_150 + 0.15)
	check(_near_v(a.position, Vector2(20, 30)) and _near(a.modulate.a, 1.0), "Doppelaufruf: Ende Lage und Deckkraft wie vorher (Ausgangslage nicht verschoben)")

	# Andere Bewegung dazwischen: appear, dann disappear, ein Tween.
	var b := _panel()
	MOTION.press(b)
	await _wait(0.02)
	MOTION.disappear(b, Vector2(0, 8))
	var t: Tween = MOTION.tween_of(b)
	check(t is Tween and (t as Tween).is_valid(), "press dann disappear: ein gültiger Tween")
	await _wait(UiTokens.T_100 + 0.15)
	check(not b.visible and _near_v(b.position, Vector2(20, 30)), "press dann disappear: Ende unsichtbar, Lage wie vorher (kein 1-px-Rest)")

	# Control wird mitten in der Bewegung freigegeben: nichts bricht.
	var c := _panel()
	MOTION.appear(c, Vector2(0, 12))
	c.queue_free()
	await _wait(UiTokens.T_150 + 0.1)
	check(true, "freigegebenes Control mitten in der Bewegung: kein Absturz")


func _test_pulse() -> void:
	var p := _panel()
	MOTION.pulse_start(p)
	var first: Tween = MOTION.tween_of(p)
	MOTION.pulse_start(p)
	var second: Tween = MOTION.tween_of(p)
	check(first is Tween and second is Tween and not (first as Tween).is_valid() and (second as Tween).is_valid(), "pulse_start zweimal: genau ein laufender Tween")
	await _wait(0.5)
	check(p.modulate.a < 0.99 and p.modulate.a >= MOTION.PULSE_LOW - 0.01, "pulse: Deckkraft pulsiert zwischen 0,6 und 1")
	MOTION.pulse_stop(p)
	check(_near(p.modulate.a, 1.0) and not _has_tween(p) and not (second as Tween).is_valid(), "pulse_stop: Deckkraft 1, kein Tween")
	# pulse_stop berührt andere Bewegungen nicht
	MOTION.appear(p, Vector2(0, 8))
	MOTION.pulse_stop(p)
	check(_has_tween(p), "pulse_stop: lässt eine andere Bewegung (appear) laufen")
	await _wait(UiTokens.T_150 + 0.15)


# ---------------------------------------------------------------- reduziert

func _test_reduced() -> void:
	MOTION.set_reduced(true)
	check(MOTION.is_reduced(), "set_reduced(true) gesetzt")
	var a := _panel()
	a.visible = false
	MOTION.appear(a, Vector2(0, 12))
	check(a.visible and _near(a.modulate.a, 1.0) and _near_v(a.position, Vector2(20, 30)) and not _has_tween(a), "reduziert appear: sofort Endzustand, kein Tween")
	MOTION.disappear(a, Vector2(0, 12))
	check(not a.visible and _near_v(a.position, Vector2(20, 30)) and not _has_tween(a), "reduziert disappear: sofort unsichtbar, kein Tween")
	var p := _panel()
	MOTION.press(p)
	check(_near_v(p.position, Vector2(20, 30)) and not _has_tween(p), "reduziert press: Lage unverändert, kein Tween")
	var label := Label.new()
	_stage.add_child(label)
	MOTION.count_to(label, 0.0, 1250.0, "%d Cr")
	check(label.text == "1250 Cr" and not _has_tween(label), "reduziert count_to: sofort 1250 Cr")
	var bar := ProgressBar.new()
	bar.min_value = 0.0
	bar.max_value = 1.0
	bar.step = 0.001
	_stage.add_child(bar)
	MOTION.fill_to(bar, 0.8)
	check(_near(bar.value, 0.8, 0.002) and not _has_tween(bar), "reduziert fill_to: sofort 0,8")
	var l := _panel()
	MOTION.lift(l)
	check(_near_v(l.scale, MOTION.LIFT_SCALE, 0.001) and not _has_tween(l), "reduziert lift: sofort 1,05")
	MOTION.settle(l)
	check(_near_v(l.scale, Vector2.ONE, 0.001) and not _has_tween(l), "reduziert settle: sofort 1")
	var f := _panel(Vector2(300, 200))
	MOTION.fly_back(f, Vector2(50, 60))
	check(_near_v(f.global_position, Vector2(50, 60)) and not _has_tween(f), "reduziert fly_back: sofort am Ziel")
	var q := _panel()
	MOTION.pulse_start(q)
	check(_near(q.modulate.a, 1.0) and not _has_tween(q), "reduziert pulse_start: Deckkraft 1, kein Tween")
	var fl := _panel()
	MOTION.flash(fl, Color(1.0, 0.7, 0.2, 1.0))
	check(fl.modulate.is_equal_approx(Color.WHITE) and not _has_tween(fl), "reduziert flash: modulate unverändert, kein Tween")
	MOTION.set_reduced(false)
	check(not MOTION.is_reduced(), "set_reduced(false) gesetzt")


# ---------------------------------------------------------------- Einstellung

func _test_settings_contract() -> void:
	var defaults: Dictionary = CONTRACT.get_default_settings()
	check(defaults.has("reduce_motion") and defaults["reduce_motion"] == false, "Einstellung reduce_motion: Standard aus")
	check(CONTRACT.normalize_settings({"reduce_motion": true})["reduce_motion"] == true, "Einstellung reduce_motion: true bleibt true")
	check(CONTRACT.normalize_settings({"reduce_motion": "ja"})["reduce_motion"] == false, "Einstellung reduce_motion: kaputter Wert gibt aus")
	check(CONTRACT.normalize_settings({})["reduce_motion"] == false, "Einstellung reduce_motion: fehlender Schlüssel gibt aus")
	check(CONTRACT.load_reduce_motion("user://sb_o3_gibt_es_nicht.cfg") == false, "Einstellung reduce_motion: fehlende Datei gibt aus")
	var snap: Dictionary = CONTRACT.build_snapshot({"reduce_motion": true})
	check(bool(snap.get("reduce_motion", false)) and bool(Dictionary(snap.get("display", {})).get("reduce_motion", false)), "Einstellung reduce_motion: Schnappschuss führt den Schalter")
	check(CONTRACT._section_for_key("reduce_motion") == "display", "Einstellung reduce_motion: gehört in den Abschnitt display (Einstellung, nicht Spielstand)")


func _test_escape_menu_switch() -> void:
	var menu: Node = root.get_node_or_null("GlobalEscapeMenu")
	check(menu != null, "Esc-Menü (Autoload) ist da")
	if menu == null:
		return
	var box := menu.find_child("ReduceMotionCheckBox", true, false) as CheckBox
	check(box != null and box.text == "Bewegungen reduzieren", "Esc-Menü: Schalter 'Bewegungen reduzieren' vorhanden")
	if box == null:
		return
	check(menu.find_child("ShowBloodCheckBox", true, false) != null and menu.find_child("WindowModeOptionButton", true, false) != null, "Esc-Menü: bestehende Einstellungsknoten unverändert benannt")
	box.button_pressed = true
	check(MOTION.is_reduced(), "Esc-Menü: Umschalten an ruft UiMotion.set_reduced(true)")
	box.button_pressed = false
	check(not MOTION.is_reduced(), "Esc-Menü: Umschalten aus ruft UiMotion.set_reduced(false)")


# ---------------------------------------------------------------- Töne

func _test_sounds() -> void:
	check(SOUND.ALL_KINDS.size() == 6, "Töne: sechs benannte Bedientöne")
	var seen: Dictionary = {}
	for kind: String in SOUND.ALL_KINDS:
		seen[SOUND.EVENT_IDS[kind]] = true
	check(seen.size() == 6, "Töne: sechs verschiedene Ereignisse (jeder Name hat seinen eigenen Ton)")
	var bus: Node = SOUND.find_bus(_stage)
	check(bus != null, "Töne: vorhandener Ereignisdienst (AudioEventBus) wird gefunden")
	if bus == null:
		return
	for kind: String in SOUND.ALL_KINDS:
		var result: Dictionary = SOUND.play(kind, _stage, "verifier_%s" % kind)
		check(String(result.get("event_id", "")) == String(SOUND.EVENT_IDS[kind]), "Töne: %s -> %s (über emit_ui_action)" % [kind, SOUND.EVENT_IDS[kind]])
	check(SOUND.play(SOUND.KLICK, null).is_empty(), "Töne: ohne Knoten bleibt es still")

extends SceneTree
## Playtest 06.12.2026 "Flackern in Leute und Material / Flugdeck": Bei offenem Fenster lag der Kampagnenhinweis in einer
## Schleife (Pfeil unterdrueckt -> Rueckfall "nur Karte" verliert das Ziel -> Unterdrueckung und Eckwinkel aus -> Pfeil ragt
## ins Fenster -> wieder unterdrueckt ...), rund 19 Wechsel je Sekunde. Erwartet: nach dem Oeffnen steht der Hinweis ruhig.
## Start: godot_console.exe --headless --path . -s scripts/tests/hint_arrow_no_flicker_verifier.gd

const WATCH_MSEC := 3000
const MAX_CHANGES := 2

var passed := 0
var failed := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, label: String) -> void:
	if ok:
		passed += 1
		print("PASS: ", label)
	else:
		failed += 1
		print("FAIL: ", label)


func _settle(frames: int) -> void:
	for i in frames:
		await process_frame


func _arrow_state(arrow: Control, ops: Control) -> String:
	return "suppress=%s target=%s card=%s highlight=%s" % [str(arrow.get("suppress_pointer")), str(arrow.call("get_target_rect").position.round()),
		str(arrow.call("get_card_rect").position.round()), str((ops.call("get_hint_highlight_rect") as Rect2).position.round())]


func _run() -> void:
	root.size = Vector2i(1920, 1080)
	load("res://scripts/meta/game_start_contract.gd").request_start(self, "campaign", "new")
	var flow: Node = load("res://scenes/meta/meta_layer_test.tscn").instantiate()
	root.add_child(flow)
	await _settle(30)
	var presenter: Control = flow.get_node("HomebaseScreen").get("_operations_presenter")
	var rail: Control = presenter.get("_shell_rail")
	var arrows: Array = root.find_children("*", "", true, false).filter(func(n: Node) -> bool: return n.has_method("get_card_rect") and n.has_method("show_at"))
	_check(arrows.size() == 1, "genau ein Kampagnenhinweis im Baum (%d)" % arrows.size())
	if arrows.size() != 1:
		print("=== RESULTS: %d passed, %d failed ===" % [passed, failed])
		quit(1)
		return
	var arrow: Control = arrows[0]
	for entry: String in ["personnel", "mission"]:
		(rail.call("entry_button", entry) as Button).pressed.emit()
		# Einschwingen: Fenster gleitet ein, erster Hinweisschritt.
		var settle_end: int = Time.get_ticks_msec() + 800
		while Time.get_ticks_msec() < settle_end:
			await process_frame
		var last: String = _arrow_state(arrow, presenter)
		var changes: int = 0
		var samples: Array[String] = []
		var end: int = Time.get_ticks_msec() + WATCH_MSEC
		while Time.get_ticks_msec() < end:
			await process_frame
			var now: String = _arrow_state(arrow, presenter)
			if now != last:
				changes += 1
				if samples.size() < 4:
					samples.append(now)
				last = now
		_check(arrow.is_visible_in_tree() and (arrow.call("get_card_rect") as Rect2).has_area(), "%s: Hinweiskarte sichtbar" % entry)
		_check(changes <= MAX_CHANGES, "%s: Hinweis ruhig, %d Wechsel in %d ms (hoechstens %d) %s" % [entry, changes, WATCH_MSEC, MAX_CHANGES, str(samples)])
	flow.queue_free()
	await process_frame
	print("=== RESULTS: %d passed, %d failed ===" % [passed, failed])
	quit(1 if failed else 0)

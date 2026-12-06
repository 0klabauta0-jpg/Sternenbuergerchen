extends SceneTree
## Playtest 06.12.2026: Ein zweiter Klick auf den offenen Leisteneintrag schliesst sein Fenster (wie "Schliessen"),
## fuer Smart Mobile, Bauen, Werkstatt, Leute & Material, Flugdeck, RRR-Service und Sternkarte.
## Unsichtbare Ziele der Hinweispfeile (Trupp, Lager) schalten nicht um, sondern oeffnen weiter.
## Start: godot_console.exe --headless --path . -s scripts/tests/rail_second_click_closes_verifier.gd

const TOGGLE_IDS: Array[String] = ["jobs", "build", "workshop", "personnel", "mission", "service", "map"]

var passed := 0
var failed := 0
var flow: Node
var screen: Control
var presenter: Control
var rail: Control
var drawer: Control


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, label: String) -> void:
	if ok:
		passed += 1
		print("PASS: ", label)
	else:
		failed += 1
		print("FAIL: ", label)


func _settle(frames: int = 8) -> void:
	for i in frames:
		await process_frame


func _press(id: String) -> void:
	(rail.call("entry_button", id) as Button).pressed.emit()
	await _settle(12)


func _state() -> String:
	return "mode=%s rail=%s fenster=%s" % [String(presenter.get("_mode")), String(rail.call("active_id")), String(drawer.call("current_id"))]


func _is_base() -> bool:
	return String(presenter.get("_mode")) == "base" and String(drawer.call("current_id")).is_empty() and String(rail.call("active_id")) == "base"


func _run() -> void:
	root.size = Vector2i(1920, 1080)
	load("res://scripts/meta/game_start_contract.gd").request_start(self, "campaign", "new")
	flow = load("res://scenes/meta/meta_layer_test.tscn").instantiate()
	root.add_child(flow)
	await _settle(30)
	screen = flow.get_node("HomebaseScreen")
	presenter = screen.get("_operations_presenter")
	rail = presenter.get("_shell_rail")
	drawer = presenter.get("_shell_drawer")
	for id: String in TOGGLE_IDS:
		screen.call("request_operation", "navigate", {"mode": "base"})
		await _settle(6)
		await _press(id)
		_check(String(rail.call("active_id")) == id and not _is_base(), "%s: erster Klick oeffnet (%s)" % [id, _state()])
		await _press(id)
		_check(_is_base(), "%s: zweiter Klick schliesst zur Basis (%s)" % [id, _state()])
	# Wechsel zwischen zwei Eintraegen schliesst nicht, sondern wechselt.
	screen.call("request_operation", "navigate", {"mode": "base"})
	await _settle(6)
	await _press("build")
	await _press("workshop")
	_check(String(rail.call("active_id")) == "workshop" and not _is_base(), "Bauen -> Werkstatt wechselt (%s)" % _state())
	# Hinweisziele: Lager bei offenem Leute & Material bleibt offen.
	await _press("personnel")
	await _press("inventory")
	_check(String(drawer.call("current_id")) == "people", "Lager (Hinweisziel) bei offenem Leute & Material bleibt offen (%s)" % _state())
	await _press("inventory")
	_check(String(drawer.call("current_id")) == "people", "Lager (Hinweisziel) zweimal bleibt offen (%s)" % _state())
	flow.queue_free()
	await process_frame
	print("=== RESULTS: %d passed, %d failed ===" % [passed, failed])
	quit(1 if failed else 0)

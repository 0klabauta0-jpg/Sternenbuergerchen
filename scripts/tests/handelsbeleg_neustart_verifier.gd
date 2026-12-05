extends SceneTree
## A1 (Codex-Review 05.12.): Verkauf, Marktkauf, Kauf, Tanken und Bodendienst im Versorgungsfenster
## (singleplayer_services_presenter.gd) bauen ihre Belegnummer je Programmlauf eindeutig. Zwei frische Presenter
## (= zwei Programmlaeufe) mit gleichem Zaehler ergeben verschiedene Nummern; ein Verkauf nach Speichern und Laden
## bucht wirklich; eine Wiederholung derselben Nummer bucht nur einmal und wird nicht als neuer Verkauf gemeldet.
const SUPPLY := "res://scripts/core/singleplayer_supply_state.gd"
const CTX := {"location_id":"muellers_farm","craft_busy":false,"craft_id":"a"}
var passed := 0
var failed := 0
var supply = null
var seen: Array = []

## Presenter ohne Aufbau: refresh() zeichnet nichts, damit die gesetzten Felder bleiben; im Baum fuer get_tree().
class Presenter extends "res://scripts/meta/singleplayer_services_presenter.gd":
	func refresh(_snapshot_in: Dictionary = {}) -> void: pass

func check(condition: bool, text: String) -> void:
	if condition: passed += 1
	else:
		failed += 1
		print("FAIL: " + text)

func _init() -> void: call_deferred("_run")

func _forward(operation: String, payload: Dictionary) -> Dictionary:
	seen.append(String(payload.get("request_id", "")))
	if supply == null: return {"ok":true}
	var data: Dictionary = payload.duplicate()
	var id := String(data.get("request_id", ""))
	data.erase("request_id")
	return supply.apply_command({"contract_category":"singleplayer_supply","operation":operation,"request_id":id,"payload":data}, CTX)

## Presenter ohne Baum, wie im Codex-Beleg: nur die Felder, die die Absendewege lesen.
func _presenter() -> Control:
	var ui: Control = Presenter.new()
	ui.set("_built", true)
	root.add_child(ui)
	var sell := Button.new()
	sell.set_meta("item", "duenger")
	ui.set("_sell", sell)
	ui.set("_feedback", Label.new())
	ui.set("_buy", Button.new())
	ui.set("_refuel", Button.new())
	ui.set("_return", Button.new())
	var amount := SpinBox.new()
	amount.max_value = 100.0
	amount.value = 5.0
	ui.set("_amount", amount)
	ui.set("_market_buttons", {"duenger": Button.new()})
	ui.set("_selected_craft_id", "a")
	ui.set("_command_handler", Callable(self, "_forward"))
	ui.set("_snapshot", {"service_contexts_by_craft_id":{"a":{"location_id":"muellers_farm"}}, "supply": {} if supply == null else supply.get_supply_snapshot()})
	return ui

func _drop(ui: Control) -> void:
	for field in ["_sell", "_feedback", "_buy", "_refuel", "_return", "_amount"]:
		var node: Node = ui.get(field)
		if node != null: node.free()
	for button in Dictionary(ui.get("_market_buttons")).values(): button.free()
	ui.free()

## Je Absendeweg eine Nummer aus einem frischen Presenter (Zaehler 1).
func _ids() -> Dictionary:
	var ui := _presenter()
	var out := {"session": String(ui.get("_request_session")), "instance": ui.get_instance_id()}
	for path in ["sell", "market", "buy", "refuel", "ground"]:
		ui.set("_sequence", 0)
		ui.set("_pending", {})
		seen.clear()
		match path:
			"sell": ui.call("_submit_sell")
			"market": ui.call("_submit_market", "duenger")
			"buy": ui.call("_submit", "buy")
			"refuel": ui.call("_submit", "refuel")
			"ground": ui.call("_ground_request", "repair", {})
		out[path] = String(seen[0]) if seen.size() == 1 else ""
	_drop(ui)
	return out

func _fresh_supply():
	var owner = load(SUPPLY).new()
	owner.configure([{"craft_id":"a"}])
	owner.configure_inventory([], ["a"])
	owner._inventory["craft:a"].items["duenger"] = 3
	return owner

func _run() -> void:
	# 1) Nummern: zwei Laeufe, gleicher Zaehler -> verschieden, auch ohne die Instanz-Id.
	var run_a := _ids()
	var run_b := _ids()
	for path in ["sell", "market", "buy", "refuel", "ground"]:
		var a := String(run_a[path])
		var b := String(run_b[path])
		check(not a.is_empty() and not b.is_empty(), "%s: Presenter sendet eine Belegnummer" % path)
		check(a.contains(String(run_a.session)), "%s: Nummer traegt das Sitzungskennzeichen (%s)" % [path, a])
		check(a.replace(str(run_a.instance), "X") != b.replace(str(run_b.instance), "X"), "%s: gleiche Instanz und gleicher Zaehler in zwei Laeufen -> verschiedene Nummern (%s | %s)" % [path, a, b])
	# 2) Verkauf, Speichern, Neustart (frischer Besitzer und frischer Presenter), zweiter Verkauf: Guthaben steigt.
	supply = _fresh_supply()
	var ui := _presenter()
	var before: int = int(supply.get_credits())
	ui.call("_submit_sell")
	var after_first: int = int(supply.get_credits())
	check(after_first > before, "erster Verkauf bucht (%d -> %d)" % [before, after_first])
	var saved: Dictionary = supply.export_state()
	_drop(ui)
	supply = load(SUPPLY).new()
	check(supply.restore_state(JSON.parse_string(JSON.stringify(saved))).get("ok", false), "Neustart: Stand geladen")
	check(int(supply.get_credits()) == after_first, "Neustart: Guthaben uebernommen")
	ui = _presenter()
	seen.clear()
	ui.call("_submit_sell")
	var after_second: int = int(supply.get_credits())
	check(after_second > after_first, "Verkauf nach Neustart bucht wirklich (%d -> %d, Nummer %s)" % [after_first, after_second, seen])
	# 3) Dieselbe Nummer noch einmal (doppelter Klick mit gleicher Nummer): nur einmal gebucht, nicht als Verkauf gemeldet.
	var feedback: Label = ui.get("_feedback")
	feedback.text = ""
	var sequence: int = int(ui.get("_sequence"))
	ui.set("_sequence", sequence - 1)
	ui.call("_submit_sell")
	check(int(supply.get_credits()) == after_second, "gleiche Nummer bucht nicht doppelt")
	check(feedback.text != "Waren verkauft" and not feedback.text.is_empty(), "Wiederholung wird nicht als neuer Verkauf gemeldet (\"%s\")" % feedback.text)
	# 4) Offene Anfrage im selben Lauf: zweiter Klick auf Tanken sendet nichts.
	seen.clear()
	ui.set("_pending", {})
	ui.call("_submit", "refuel")
	ui.call("_submit", "refuel")
	check(seen.size() == 1, "Tanken: zweiter Klick waehrend offener Anfrage sendet nichts (%d)" % seen.size())
	_drop(ui)
	print("=== RESULTS: %d passed, %d failed ===" % [passed, failed])
	quit(1 if failed > 0 else 0)

extends SceneTree
## Paket F: Volltanken (docs/tasks/PAKET_F_VOLLTANKEN_2026_12_05.md). Kurzer Prüfer ohne Spielstart:
## Versorgungszustand (Befehl refuel mit fill), Versorgungsfenster (Knopf RefuelFull), Polisa, Hinweisschritte.
## Abschlusszeile: === RESULTS: N passed, M failed ===

const SUPPLY: GDScript = preload("res://scripts/core/singleplayer_supply_state.gd")
const SERVICES: GDScript = preload("res://scripts/meta/singleplayer_services_presenter.gd")
const POLISA: GDScript = preload("res://scripts/ui/polisa_station_screen.gd")
const HINTS: GDScript = preload("res://scripts/meta/campaign_hint_arrows.gd")
const HINT_PATH := "res://data/campaign_hint_arrows.json"
const CRAFT := "craft_1"
const HOME := {"location_id": "homebase", "craft_busy": false}

var _passed := 0
var _failed := 0


class ArrowStub extends Control:
	var showing := false
	func set_card(_overline: String, _explain: String, _dismissable: bool) -> void: pass
	func show_at(_rect: Rect2, _text: String) -> void: showing = true
	func show_card(_text: String) -> void: showing = true
	func is_showing() -> bool: return showing
	func has_content() -> bool: return showing
	func hide_arrow() -> void: showing = false


func _init() -> void:
	call_deferred("_run")


func _check(ok: bool, label: String) -> bool:
	if ok:
		_passed += 1
		print("PASS: ", label)
	else:
		_failed += 1
		print("FAIL: ", label)
	return ok


func _run() -> void:
	root.size = Vector2i(1920, 1080)
	await process_frame
	_state()
	await _services()
	_polisa()
	await _hints()
	print("=== RESULTS: %d passed, %d failed ===" % [_passed, _failed])
	quit(1 if _failed else 0)


func _supply(credits: int, fuel: float) -> RefCounted:
	var definitions: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/singleplayer/trade_offers.json"))
	definitions.initial_credits = credits
	var state: RefCounted = SUPPLY.new()
	state.call("configure", [], definitions)
	state.call("register_craft", CRAFT, fuel)
	return state


func _fill(state: RefCounted, request_id: String) -> Dictionary:
	return state.call("apply_command", {"contract_category": "singleplayer_supply", "operation": "refuel", "payload": {"craft_id": CRAFT, "fill": true}, "request_id": request_id}, HOME)


# --- Versorgungszustand -----------------------------------------------------------------------------------------------

func _state() -> void:
	var state := _supply(500, 60.0)
	var price: float = float(state.call("get_fuel_price_per_unit"))
	var result := _fill(state, "fill-1")
	var snap: Dictionary = state.call("get_supply_snapshot")
	_check(bool(result.get("ok", false)), "Volltanken wird gebucht (%s)" % result.get("message", result.get("reason", "")))
	_check(is_equal_approx(float(snap.fuel_by_craft_id[CRAFT]), 100.0), "Tank danach genau voll (%s)" % snap.fuel_by_craft_id[CRAFT])
	_check(int(snap.credits) == 500 - int(ceil(40.0 * price)), "Credits sinken um den Preis von 40 Einheiten (%d)" % snap.credits)
	_check(String(result.get("request_id", "")) == "fill-1" and int(result.get("cost", -1)) == int(ceil(40.0 * price)) and is_equal_approx(float(result.get("amount", 0.0)), 40.0), "Beleg nennt Kennung, Menge und Preis")
	_check(bool(_fill(state, "fill-1").get("replayed", false)) and int(Dictionary(state.call("get_supply_snapshot")).credits) == int(snap.credits), "Doppelklick mit derselben Kennung bucht nicht doppelt")
	var full := _fill(state, "fill-2")
	_check(not bool(full.get("ok", true)) and String(full.get("message", "")) == "Tank ist voll.", "Voller Tank: abgelehnt mit 'Tank ist voll.' ('%s')" % full.get("message", ""))
	# Wenig Credits: 15 Credits bei Preis 2 → 7 Einheiten fuer 14 Credits.
	var poor := _supply(15, 60.0)
	var limited := _fill(poor, "poor-1")
	var poor_snap: Dictionary = poor.call("get_supply_snapshot")
	var units: int = int(floor(15.0 / price))
	_check(bool(limited.get("ok", false)) and bool(limited.get("limited", false)), "Wenig Credits: Kauf gelingt begrenzt")
	_check(is_equal_approx(float(poor_snap.fuel_by_craft_id[CRAFT]), 60.0 + units) and int(poor_snap.credits) == 15 - int(ceil(units * price)), "Wenig Credits: %d Einheiten, Rest %d Credits" % [units, poor_snap.credits])
	_check(String(limited.get("message", "")).contains("Credits reichen nur"), "Wenig Credits: Meldung sagt es ('%s')" % limited.get("message", ""))
	var broke := _supply(1, 60.0)
	var none := _fill(broke, "broke-1")
	_check(not bool(none.get("ok", true)) and String(none.get("message", "")) == "Keine Credits" and is_equal_approx(float(Dictionary(broke.call("get_supply_snapshot")).fuel_by_craft_id[CRAFT]), 60.0), "Ohne Credits: abgelehnt mit 'Keine Credits', nichts gebucht")
	# Vorschau = Buchung (eine Preisstelle).
	var quote: Dictionary = SUPPLY.full_refuel_quote(72.5, 100.0, 2.0, 500)
	_check(is_equal_approx(float(quote.amount), 27.5) and int(quote.cost) == 55 and String(quote.reason).is_empty(), "Vorschau: 27,5 Einheiten für 55 Credits")


# --- Versorgungsfenster ------------------------------------------------------------------------------------------------

func _services_snapshot(fuel: float, credits: int) -> Dictionary:
	return {"singleplayer": {
		"mode": "campaign",
		"location_view": {"location_id": "homebase", "craft_id": CRAFT},
		"crafts": [{"craft_id": CRAFT, "display_name": "Dropship 1", "craft_type": "dropship", "location_id": "homebase", "busy": false}],
		"supply": {"credits": credits, "fuel_by_craft_id": {CRAFT: fuel}, "fuel_capacity": 100.0, "fuel_price_per_unit": 2.0, "revision": 1},
		"service_contexts_by_craft_id": {CRAFT: {"location_id": "homebase", "craft_busy": false, "services": ["refuel", "trade"]}},
	}}


func _services() -> void:
	var state := {"fuel": 70.0, "credits": 500}
	var requests: Array = []
	var provider := func() -> Dictionary: return _services_snapshot(float(state.fuel), int(state.credits))
	var handler := func(operation: String, payload: Dictionary = {}) -> Dictionary:
		requests.append([operation, payload])
		return {"ok": true, "message": "Vollgetankt"}
	var services: Control = SERVICES.new()
	services.size = Vector2(900, 700)
	root.add_child(services)
	await process_frame
	services.call("configure", provider, handler)
	services.call("refresh")
	for i in 3:
		await process_frame
	services.call("refresh")
	var button: Button = services.find_child("RefuelFull", true, false)
	if not _check(button != null, "Fenster hat den Knopf 'RefuelFull'"):
		services.queue_free()
		return
	_check(button.text == "Volltanken", "Knopf heißt 'Volltanken' ('%s')" % button.text)
	_check(not button.disabled and button.tooltip_text == "30 Treibstoff für 60 Credits", "Tooltip nennt Menge und Preis ('%s')" % button.tooltip_text)
	button.pressed.emit()
	var fills: Array = requests.filter(func(entry: Array) -> bool: return String(entry[0]) == "refuel" and bool(Dictionary(entry[1]).get("fill", false)))
	_check(fills.size() == 1 and not Dictionary(fills[0][1]).has("amount") and String(Dictionary(fills[0][1]).get("craft_id", "")) == CRAFT, "Klick sendet genau einen Befehl refuel mit fill (ohne Menge)")
	services.set("_pending", {})
	state.fuel = 100.0
	services.call("refresh")
	_check(button.disabled and button.tooltip_text == "Tank ist voll.", "Voller Tank: gesperrt, 'Tank ist voll.' ('%s')" % button.tooltip_text)
	state.fuel = 70.0
	state.credits = 1
	services.call("refresh")
	_check(button.disabled and button.tooltip_text == "Keine Credits", "Ohne Credits: gesperrt, 'Keine Credits' ('%s')" % button.tooltip_text)
	state.credits = 15
	services.call("refresh")
	_check(not button.disabled and button.tooltip_text.begins_with("7 Treibstoff für 14 Credits"), "Wenig Credits: Tooltip nennt die begrenzte Menge ('%s')" % button.tooltip_text)
	services.queue_free()
	await process_frame


# --- Polisa ------------------------------------------------------------------------------------------------------------

func _polisa() -> void:
	var quote: Dictionary = POLISA.full_refuel_quote({"service_ready": true, "fuel_registered": true, "craft_id": CRAFT, "fuel": 70.0, "fuel_capacity": 100.0, "fuel_price_per_unit": 2.0, "credits": 500})
	_check(bool(quote.get("allowed", false)) and is_equal_approx(float(quote.amount), 30.0) and int(quote.cost) == 60, "Polisa: Volltanken-Vorschau 30 für 60 Credits")
	var full: Dictionary = POLISA.full_refuel_quote({"service_ready": true, "fuel_registered": true, "craft_id": CRAFT, "fuel": 100.0, "fuel_capacity": 100.0, "fuel_price_per_unit": 2.0, "credits": 500})
	_check(not bool(full.get("allowed", true)) and String(full.reason) == "Tank ist voll.", "Polisa: voller Tank gesperrt")


# --- Hinweisschritte ---------------------------------------------------------------------------------------------------

func _hints() -> void:
	var all_hints: Array = Array(Dictionary(JSON.parse_string(FileAccess.get_file_as_string(HINT_PATH))).get("hints", []))
	for id: String in ["refuel_ship", "m2_refuel", "m3_refuel"]:
		var hint: Dictionary = {}
		for entry: Variant in all_hints:
			if entry is Dictionary and String(entry.get("id", "")) == id: hint = entry
		var first: Dictionary = Dictionary(Array(hint.get("target", [{}]))[0])
		_check(String(hint.get("text", "")).contains("Volltanken") and String(first.get("node", "")) == "RefuelFull", "%s zeigt auf 'Volltanken' ('%s')" % [id, hint.get("text", "")])
	HINTS.reset_session_memory()
	var arrow := ArrowStub.new()
	root.add_child(arrow)
	var ui := Control.new()
	ui.size = Vector2(1920, 1080)
	root.add_child(ui)
	var box := Control.new(); box.name = "BaseServices"; box.size = Vector2(800, 600); ui.add_child(box)
	var button := Button.new(); button.name = "RefuelFull"; button.text = "Volltanken"; button.size = Vector2(120, 32); box.add_child(button)
	var engine: RefCounted = HINTS.new()
	engine.set("settings_path", "user://paket_f_missing_settings.cfg")
	engine.set("poll_interval_msec", 0)
	engine.set("target_research_msec", 0)
	engine.call("attach_arrow", arrow)
	var step: Dictionary = {}
	for entry: Variant in all_hints:
		if entry is Dictionary and String(entry.get("id", "")) == "refuel_ship": step = entry
	engine.call("configure", [step])
	engine.call("refresh", ui, _facts(70.0))
	_check(engine.call("get_active_hint_id") == "refuel_ship" and engine.call("get_active_target") == button, "Hinweis 'refuel_ship' zeigt auf den Knopf Volltanken")
	engine.call("refresh", ui, _facts(100.0))
	_check(engine.call("get_active_hint_id") != "refuel_ship", "Nach dem Volltanken endet der Hinweisschritt")
	ui.queue_free(); arrow.queue_free()
	await process_frame


func _facts(fuel: float) -> Dictionary:
	return {
		"stage": 1,
		"runtime": {"campaign": {"jobs": {"satellite_recovery": {"status": "accepted"}}}, "supply": {"fuel_by_craft_id": {CRAFT: fuel}, "fuel_capacity": 100.0}, "space_travel": {}},
		"operations": {"selected_craft": {"id": CRAFT, "busy": false, "pilot_id": "p", "has_payload": true, "pilot_aboard": true, "passenger_count": 1, "aboard_count": 1, "can_start": true},
			"fireteams": [{"members": [{"id": "u"}]}], "roster": [{"loadout": {"weapon_1": "pistol"}}]},
	}

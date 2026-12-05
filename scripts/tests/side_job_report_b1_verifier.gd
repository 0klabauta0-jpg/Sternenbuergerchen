extends SceneTree
## RF-B1 (30.11.2026): Meldung des Nebenauftrags aus dem BUCHUNGSERGEBNIS, ueber den echten Missionsabschluss
## (record_mission_result -> complete_job -> apply_reward des Adapters) mit leerem, teilweise gefuelltem und vollem Basislager.
## Aufbau und Hilfen wie side_jobs_campaign_flow_verifier. Geprueft: Menge im Basislager, ausstehender Bestand, Meldungstext.
## Abschlusszeile: SIDE_JOB_REPORT_B1 passed=%d failed=%d
const START = preload("res://scripts/meta/game_start_contract.gd")
const STORE = preload("res://scripts/meta/campaign_checkpoint_store.gd")
const FLOW: PackedScene = preload("res://scenes/meta/meta_layer_test.tscn")
var passed := 0
var failed := 0
var _seq := 0
var _flow: Node
var _screen: Node
var _runtime: Node
var _craft := ""

func _check(value: bool, label: String) -> bool:
	if value: passed += 1
	else: failed += 1
	print(("PASS " if value else "FAIL ") + label)
	return value

# ---------------------------------------------------------------- Hilfen

func _open(mode: String) -> bool:
	root.size = Vector2i(1280, 720)
	START.request_start(self, "campaign", mode)
	_flow = FLOW.instantiate()
	root.add_child(_flow)
	current_scene = _flow
	for i in 24:
		await process_frame
	_screen = _flow.get_node_or_null("HomebaseScreen")
	_runtime = _flow.get("_singleplayer_runtime")
	var crafts: Array = Array(_flow.get("_homebase_aircraft_definitions"))
	_craft = String(Dictionary(crafts[0]).get("craft_id", "")) if not crafts.is_empty() else ""
	return _check(_screen != null and _runtime != null and not _craft.is_empty() and _runtime.get("_campaign") != null, "Kampagne '%s': Meta-Szene, Adapter, Kampagnenstand und Schiff stehen" % mode)

func _close() -> void:
	if _flow != null and is_instance_valid(_flow):
		_flow.queue_free()
	current_scene = null
	for i in 4:
		await process_frame

func _campaign() -> RefCounted:
	return _runtime.get("_campaign")

func _snap() -> Dictionary:
	return Dictionary(_runtime.call("get_snapshot")).get("campaign", {})

func _job(id: String) -> Dictionary:
	return Dictionary(Dictionary(_snap().get("jobs", {})).get(id, {}))

func _avail(id: String) -> Dictionary:
	return Dictionary(Dictionary(_snap().get("job_availability", {})).get(id, {}))

func _status(id: String) -> String:
	return String(_job(id).get("status", ""))

func _rep(faction: String) -> int:
	return int(Dictionary(_snap().get("reputation", {})).get(faction, 0))

func _credits() -> int:
	return int(_runtime.call("get_campaign_credits"))

func _base_items(item_id: String) -> int:
	var supply: RefCounted = _runtime.get("_supply")
	var inventory: Dictionary = Dictionary(supply.get_supply_snapshot().get("inventory", {}))
	return int(Dictionary(Dictionary(inventory.get("base:homebase", {})).get("items", {})).get(item_id, 0))

func _roster_count(unit_id: String) -> int:
	var count := 0
	for unit: Variant in Array(_flow.get("_all_team_units")):
		if String(Dictionary(unit).get("unit_id", "")) == unit_id: count += 1
	return count

func _roster_unit(unit_id: String) -> Dictionary:
	for unit: Variant in Array(_flow.get("_all_team_units")):
		if String(Dictionary(unit).get("unit_id", "")) == unit_id: return Dictionary(unit)
	return {}

func _cmd(operation: String, payload: Dictionary, context: Dictionary = {}) -> Dictionary:
	_seq += 1
	return _runtime.call("_commit", "singleplayer_campaign", operation, payload, "sjf:%d" % _seq, context)

func _landing() -> Dictionary:
	return Dictionary(_runtime.call("record_home_landing"))

## Annehmen (ueber den Bildschirm wie die Spieloberflaeche), Ziel waehlen, Abflug binden, aktivieren. Neue Abflugkennung je Lauf.
func _start(id: String) -> bool:
	var job: Dictionary = _job(id)
	var accepted: Dictionary = _screen.call("request_operation", "accept_job", {"job_id": id})
	var ok: bool = _check(bool(accepted.get("ok", false)), "%s: annehmen ueber den Bildschirm (%s)" % [id, str(accepted.get("reason", ""))])
	var selected: Dictionary = _screen.call("request_operation", "select_destination", {"location_id": String(job.get("location_id", "")), "job_id": id})
	ok = _check(bool(selected.get("ok", false)) and String(_flow.get("_selected_mission_id")) == String(job.get("scenario_id", "?")), "%s: Ziel gewaehlt, geladen wird das Szenario des Nebenauftrags (%s)" % [id, str(_flow.get("_selected_mission_id"))]) and ok
	var tokens: Dictionary = _runtime.get("_departure_token_by_craft")
	tokens[_craft] = "sjf-token-%d" % (_seq + 1)
	var departure := {"craft_id": _craft, "origin_location_id": "homebase", "destination_location_id": String(job.get("location_id", "")), "landing_pad_id": "homebase_pad_01", "job_id": id}
	var bound: Dictionary = _cmd("bind_departure", departure, {"departure_authorized": true})
	var active: Dictionary = _cmd("activate_job", {"job_id": id, "craft_id": _craft}, {"departure_authorized": true})
	return _check(bool(bound.get("ok", false)) and bool(active.get("ok", false)) and _status(id) == "active", "%s: Abflug gebunden und aktiv (%s %s)" % [id, str(bound.get("reason", "")), str(active.get("reason", ""))]) and ok

## Einsatzende mit Sieg und allen Pflichtschritten ueber den Adapter. Gibt das Ergebnis zurueck (traegt side_job_message).
func _finish_mission(id: String, steps: Array = []) -> Dictionary:
	var job: Dictionary = _job(id)
	var done: Array = steps if not steps.is_empty() else Array(job.get("required_step_ids", []))
	var result := {"result": "victory", "mission_scenario_runtime_gates": {"all_gates_complete": true, "completed_step_ids": done}}
	_runtime.call("record_mission_result", result, {"craft_id": _craft, "job_id": id, "scenario_id": String(job.get("scenario_id", ""))})
	return result

func _start_campaign_job(id: String) -> bool:
	var job: Dictionary = _job(id)
	var accepted: Dictionary = _screen.call("request_operation", "accept_job", {"job_id": id})
	var selected: Dictionary = _screen.call("request_operation", "select_destination", {"location_id": String(job.get("location_id", "")), "job_id": id})
	var tokens: Dictionary = _runtime.get("_departure_token_by_craft")
	tokens[_craft] = "sjf-token-campaign-%s" % id
	var departure := {"craft_id": _craft, "origin_location_id": "homebase", "destination_location_id": String(job.get("location_id", "")), "landing_pad_id": "homebase_pad_01", "job_id": id}
	var bound: Dictionary = _cmd("bind_departure", departure, {"departure_authorized": true})
	var active: Dictionary = _cmd("activate_job", {"job_id": id, "craft_id": _craft}, {"departure_authorized": true})
	return bool(accepted.get("ok", false)) and bool(selected.get("ok", false)) and bool(bound.get("ok", false)) and bool(active.get("ok", false)) and _status(id) == "active"

const LAB := "side_lab_cold_samples"
const VOLUNTEER := "side_templer_volunteer"

func _init() -> void:
	call_deferred("_run")

func _supply() -> RefCounted:
	return _runtime.get("_supply")

func _base_container() -> Dictionary:
	return Dictionary(_supply().get("_inventory")).get("base:homebase", {})

## Basislager so fuellen, dass genau `free` Plaetze frei sind (Fuellgut "ore").
func _set_free(free: int) -> void:
	var base: Dictionary = _base_container()
	var items: Dictionary = base.items
	items.erase("ore")
	var used := 0
	for key: Variant in items:
		used += int(items[key])
	items["ore"] = int(base.capacity) - used - free

func _pending_of(completion_id: String) -> Dictionary:
	var out := {}
	for entry: Variant in _supply().get_pending_side_items():
		if String(Dictionary(entry).get("completion_id", "")) == completion_id:
			out[String(Dictionary(entry).item_id)] = int(Dictionary(entry).quantity)
	return out

func _ready_job(id: String) -> void:
	for i in 14:
		if bool(_avail(id).get("can_accept", false)): return
		_landing()

## Ein Kampagnenauftrag ueber die Befehle des Adapters (ohne Flug): annehmen, Abflug binden, aktivieren, abschliessen, Belohnung buchen.
func _campaign_job_by_commands(id: String, extra: Callable = Callable()) -> bool:
	var job: Dictionary = _job(id)
	var tokens: Dictionary = _runtime.get("_departure_token_by_craft")
	tokens[_craft] = "b1-token-%s" % id
	var accepted: Dictionary = _cmd("accept_job", {"job_id": id})
	var departure := {"craft_id": _craft, "origin_location_id": "homebase", "destination_location_id": String(job.get("location_id", "")), "landing_pad_id": "homebase_pad_01", "job_id": id}
	var bound: Dictionary = _cmd("bind_departure", departure, {"departure_authorized": true})
	var active: Dictionary = _cmd("activate_job", {"job_id": id, "craft_id": _craft}, {"departure_authorized": true})
	if extra.is_valid(): extra.call()
	var done: Dictionary = _cmd("complete_job", {"job_id": id, "craft_id": _craft}, {"runtime_evidence": {"scenario_id": String(job.get("scenario_id", "")), "result": "victory", "mission_scenario_runtime_gates": {"all_gates_complete": true, "completed_step_ids": Array(job.get("required_step_ids", []))}}})
	var receipt: Dictionary = Dictionary(done.get("completion_receipt", {}))
	var reward: Dictionary = {}
	if not receipt.is_empty():
		reward = _runtime.call("_commit", "singleplayer_supply", "apply_reward", {"completion_id": String(receipt.completion_id)}, "reward:" + String(receipt.completion_id), {"completion_receipt": receipt})
	return _check(bool(accepted.get("ok", false)) and bool(bound.get("ok", false)) and bool(active.get("ok", false)) and bool(done.get("ok", false)) and bool(reward.get("ok", false)) and _status(id) == "completed", "Kampagnenauftrag %s ueber Adapterbefehle abgeschlossen (%s %s %s %s)" % [id, str(accepted.get("reason", "")), str(active.get("reason", "")), str(done.get("reason", "")), str(reward.get("reason", ""))])

## Seit 01.12.2026 (Commit ae5f84214) laedt nur die Polisa-Verwaltung Missionsdaten hoch; am Heimatterminal lehnt campaign_upload mit upload_requires_station ab.
## Polisa-Zweig des Adapters (singleplayer_runtime_adapter.gd, campaign_upload) ohne Flug: Chip aus dem Schiffslager buchen, upload_job mit Stationskontext, Belohnung buchen.
func _upload_chip_at_polisa(runtime: Node, craft_id: String, job_id: String) -> Dictionary:
	var item_id: String = "satellite_chip" if job_id == "satellite_recovery" else "outpost_chip"
	var container: String = String(runtime.call("_station_chip_container", item_id, craft_id))
	if container.is_empty():
		return {"ok": false, "reason": "missing_cargo"}
	var cargo: Dictionary = runtime.call("_commit", "singleplayer_supply", "campaign_cargo", {"container_id": container, "item_id": item_id, "amount": -1}, "campaign-cargo:upload:" + job_id, {"campaign_authorized": true})
	if not bool(cargo.get("ok", false)):
		return cargo
	var result: Dictionary = runtime.call("_commit", "singleplayer_campaign", "upload_job", {"job_id": job_id}, "upload:" + job_id, {"at_station": true, "chip_at_home": true})
	if bool(result.get("ok", false)):
		runtime.call("_book_job_reward", Dictionary(result.get("completion_receipt", {})))
		runtime.call("observe_campaign_progress")
	return result

func _prepare() -> bool:
	var sat: bool = _start_campaign_job("satellite_recovery")
	var grant: Dictionary = _runtime.call("_commit", "singleplayer_supply", "campaign_cargo", {"container_id": "craft:" + _craft, "item_id": "satellite_chip", "amount": 1}, "b1:chip", {"campaign_authorized": true})
	var upload: Dictionary = _upload_chip_at_polisa(_runtime, _craft, "satellite_recovery")
	var ok: bool = _check(sat and bool(grant.get("ok", false)) and bool(upload.get("ok", false)) and _status("satellite_recovery") == "completed", "Vorbereitung: satellite_recovery abgeschlossen")
	ok = _campaign_job_by_commands("outpost_recovery") and ok
	_cmd("claim_recruit", {"kind": "outpost"}, {"runtime_authorized": true})
	_cmd("load_crate", {}, {"runtime_authorized": true})
	ok = _campaign_job_by_commands("benit_delivery", func() -> void: _cmd("deliver_crate", {}, {"runtime_authorized": true})) and ok
	return _check(ok and bool(_avail(LAB).get("can_accept", false)), "Vorbereitung: Proben annehmbar (%s)" % str(_avail(LAB)))

## Ein Durchlauf des Laborauftrags mit `free` freien Lagerplaetzen.
func _lab_run(number: int, free: int, label: String, want_stock: Dictionary, want_pending: Dictionary, want_message: String) -> void:
	_ready_job(LAB)
	_set_free(free)
	var cid := "%s:completed:%d" % [LAB, number]
	var credits_before := _credits()
	var before := {"rocket_launcher": _base_items("rocket_launcher"), "ammo_rocket": _base_items("ammo_rocket")}
	if not _start(LAB): return
	var result: Dictionary = _finish_mission(LAB)
	_check(not Dictionary(Dictionary(_snap().get("completion_receipts", {})).get(cid, {})).is_empty() and _credits() == credits_before + 120, "%s: Beleg %s, Credits +120" % [label, cid])
	for item_id: String in want_stock:
		_check(_base_items(item_id) == int(before[item_id]) + int(want_stock[item_id]), "%s: Lager %s +%d (vorher %d, jetzt %d)" % [label, item_id, int(want_stock[item_id]), int(before[item_id]), _base_items(item_id)])
	var pending: Dictionary = _pending_of(cid)
	_check(pending == want_pending, "%s: ausstehend %s (erwartet %s)" % [label, str(pending), str(want_pending)])
	var message := String(result.get("side_job_message", ""))
	_check(message == want_message, "%s: Meldung '%s' (erwartet '%s')" % [label, message, want_message])
	# Wiederholte Abschlussquittung: weder erneut buchen noch doppelt melden.
	var receipt: Dictionary = Dictionary(Dictionary(_snap().get("completion_receipts", {})).get(cid, {}))
	var launcher_now := _base_items("rocket_launcher")
	var ammo_now := _base_items("ammo_rocket")
	var pending_now: Array = _supply().get_pending_side_items()
	var again: Dictionary = _runtime.call("_commit", "singleplayer_supply", "apply_reward", {"completion_id": cid}, "reward-again:" + cid, {"completion_receipt": receipt})
	_check(bool(again.get("already_rewarded", false)) and not again.has("side_items_booked") and _credits() == credits_before + 120 and launcher_now == _base_items("rocket_launcher") and ammo_now == _base_items("ammo_rocket") and _supply().get_pending_side_items() == pending_now, "%s: erneute Quittung bucht nichts und meldet nichts" % label)
	var repeat: Dictionary = _finish_mission(LAB)
	_check(not repeat.has("side_job_message") and _credits() == credits_before + 120 and _pending_of(cid) == want_pending, "%s: zweites Einsatzende ohne neue Meldung und Buchung" % label)

func _run() -> void:
	if not await _open("new"):
		await _finish()
		return
	if _prepare():
		_case_recruit()
		var faction := "Ruf Shady Lab +5 · Ruf Templer −3"
		var head := "Nebenauftrag erledigt: +120 Cr"
		_lab_run(1, 100, "leeres Lager", {"rocket_launcher": 1, "ammo_rocket": 2}, {}, head + " · Raketenwerfer · 2× Rakete · " + faction)
		_lab_run(2, 2, "teilweise gefuelltes Lager", {"rocket_launcher": 1, "ammo_rocket": 1}, {"ammo_rocket": 1}, head + " · Raketenwerfer · Rakete · Lager voll – Rakete liegt bereit · " + faction)
		_lab_run(3, 0, "volles Lager", {"rocket_launcher": 0, "ammo_rocket": 0}, {"rocket_launcher": 1, "ammo_rocket": 2}, head + " · Lager voll – Raketenwerfer liegt bereit · Lager voll – 2× Rakete liegt bereit · " + faction)
	await _finish()

## Der gemeldete Name ist der Name der wirklich aufgenommenen Person.
func _case_recruit() -> void:
	var before: int = Array(_flow.get("_all_team_units")).size()
	_ready_job(VOLUNTEER)
	if not _start(VOLUNTEER): return
	var result: Dictionary = _finish_mission(VOLUNTEER)
	var message := String(result.get("side_job_message", ""))
	_flow.call("_finish_space_home_landing", _craft)
	var unit: Dictionary = _roster_unit("side_templer_volunteer_1_1")
	var person := String(unit.get("display_name", ""))
	_check(not person.is_empty() and Array(_flow.get("_all_team_units")).size() == before + 1, "Freiwilliger: Person steht nach der Heimlandung im Kader (%s)" % person)
	_check(message.begins_with("Nebenauftrag erledigt: +60 Cr") and message.contains(person + " trifft bei der Heimlandung ein") and message.contains("Ruf Templer +5") and message.contains("Ruf Shady Lab −2"), "Freiwilliger: Meldung nennt den aufgenommenen Namen '%s': '%s'" % [person, message])

func _finish() -> void:
	await _close()
	print("SIDE_JOB_REPORT_B1 passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 else 0)

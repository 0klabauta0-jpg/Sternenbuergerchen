extends SceneTree
## L1 Feldlandung (Bjoern, 21.11.): "Mit dem Jaeger soll man an der Basis im Zweifel auch ohne Pad landen koennen - dann aber kein
## Auftanken und keine Reparatur." Regel, Zustand und Spielstand ueber die echten Besitzer (Adapter, Basislayout, Checkpoint-Speicher);
## die Darstellung folgt in L2.
## Aufbau wie campaign_pilot_swap_two_craft_verifier: ein Stand mit zwei Schiffen wird ueber die echten Besitzer gebaut, gespeichert und
## ueber "Fortsetzen" geladen. Das zweite Schiff (campaign_buccaneer_01, Jaeger) steht je nach Fall ohne Pad, auf dem zweiten Pad oder
## auf einer Feldstelle.
## a) Jaeger ohne Pad, Feldstelle frei: Heimlandung angenommen, Schiff auf Feldstelle 1, kein Pad.
## b) Landefaehre ohne Pad: abgelehnt wie bisher (pad_unavailable).
## c) Drei Feldstellen belegt, weiterer Jaeger: Ablehnung mit dem Satz aus E3.
## d) Feldschiff: Servicekontext leer; Tanken, Reparatur, Handel abgelehnt; Grund woertlich.
## e) Abflug vom Feld: mit Treibstoff angenommen (Feldstelle danach frei), ohne Treibstoff abgelehnt (Schiff bleibt).
## f) Umparken: mit freiem Pad angenommen; ohne freies Pad und bei Pad vom Stationsshuttle abgelehnt.
## g) Der wartende zweite Jaeger (waiting_pad) bleibt unveraendert: kein Start, keine Feldstelle, Pad 2 beim Bau.
## h) Speichern und Laden mit Feldschiff (gleiche Feldstelle); Stand ohne Feldstellen laedt; Kapazitaetsregel des Speicherstands (E10).
## i) Jaeger mit verfuegbarem Pad: landet auf dem Pad, keine Feldstelle.
## Abschlusszeile: HOME_FIELD_LANDING passed=%d failed=%d
## Einzeln: Kommandozeilenargument nach "--" (zum Beispiel "-- V4").
## LUECKEN (kein oeffentlicher Weg im kopflosen Test): Der echte Flug in den Mondorbit und die Landung durch SimulationRoot werden nicht
## gefahren; geprueft wird die Entscheidung (preview_space_home_landing, die Schranke, die SimulationRoot vor dem Buchen fragt) und die
## Buchung danach (claim_home_landing_site, die der Landebefehl aufruft). Fuer c) werden die Feldstellen 1 bis 3 durch Eintraege fuer
## Platzhalter-Ids in _field_spot_by_craft belegt (privates Feld, kein oeffentlicher Weg zu mehr als einem Feldschiff ohne Kauf).
const GUARD = preload("res://scripts/tests/review2_isolated_user_guard.gd")
const START = preload("res://scripts/meta/game_start_contract.gd")
const STORE = preload("res://scripts/meta/campaign_checkpoint_store.gd")
const LAYOUT = preload("res://scripts/meta/base_capacity_layout.gd")
const CAMPAIGN_CONTRACT = preload("res://scripts/mission/singleplayer_campaign_command_contract.gd")
const SUPPLY_CONTRACT = preload("res://scripts/mission/singleplayer_supply_command_contract.gd")
const SHIP1 := "dropship_1"
const SHIP2 := "campaign_buccaneer_01"
const NO_ROOM := "Kein Platz an der Basis: alle Landepads und Feldstellen sind belegt."
const NO_SERVICE := "Kein Landepad: Auftanken und Reparatur nicht möglich."
const NO_FREE_PAD := "Kein freies Landepad."
var _passed := 0
var _failed := 0
var _sequence := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(value: bool, label: String) -> bool:
	if value: _passed += 1
	else: _failed += 1
	print("PASS: " if value else "FAIL: ", label)
	return value

func _command(owner: RefCounted, operation: String, payload: Dictionary, context: Dictionary = {}) -> Dictionary:
	_sequence += 1
	return owner.apply_command(CAMPAIGN_CONTRACT.build_command(operation, payload, "fieldland:%d" % _sequence), context)

func _run() -> void:
	if not GUARD.require_isolated_user_data(): return
	var selected: Array = []
	for arg: String in OS.get_cmdline_user_args():
		if not arg.strip_edges().is_empty(): selected.append(arg.strip_edges().to_upper())
	for scenario: String in ["V1", "V2", "V3", "V4", "V5", "V6", "V7", "E10"]:
		if not selected.is_empty() and not selected.has(scenario): continue
		print("--- ", scenario)
		await call("_" + scenario.to_lower())
	print("HOME_FIELD_LANDING passed=%d failed=%d" % [_passed, _failed])
	quit(1 if _failed else 0)

# ---------- Aufbau ----------

## Zwei-Schiff-Stand ueber die echten Besitzer. Optionen: pad2 (zweites Pad gebaut), type (craft_type des zweiten Schiffs),
## location (homebase | waiting_pad), field (Zeile mit field_spot), fuel (Anfangstreibstoff des zweiten Schiffs, -1 = voll).
func _fixture(flow: Node, o: Dictionary) -> Dictionary:
	var campaign = load("res://scripts/core/singleplayer_campaign_state.gd").new()
	var supply = load("res://scripts/core/singleplayer_supply_state.gd").new()
	var onboarding = load("res://scripts/core/campaign_onboarding_state.gd").new()
	campaign.configure(); supply.configure(["dropship_1"])
	supply.configure_inventory(["campaign_leader","campaign_pilot","campaign_outpost_recruit","campaign_rescue_pilot"],[SHIP1,SHIP2])
	supply.configure_start_inventory("campaign")
	onboarding.configure()
	for id in ["satellite_recovery","outpost_recovery","benit_delivery","outpost_chip_recovery","buccaneer_rescue"]:
		var job: Dictionary = campaign.get_campaign_snapshot().jobs[id]
		_command(campaign,"accept_job",{"job_id":id})
		_command(campaign,"bind_departure",{"craft_id":"dropship_1","origin_location_id":"homebase","destination_location_id":job.location_id,"landing_pad_id":"homebase_pad_01","job_id":id},{"departure_authorized":true})
		_command(campaign,"activate_job",{"job_id":id,"craft_id":"dropship_1"},{"departure_authorized":true})
		if id == "benit_delivery": _command(campaign,"deliver_crate",{},{"runtime_authorized":true})
		var done := _command(campaign,"complete_job",{"job_id":id,"craft_id":"dropship_1"},{"runtime_evidence":{"scenario_id":job.scenario_id,"result":"victory","mission_scenario_runtime_gates":{"all_gates_complete":true,"completed_step_ids":job.required_step_ids}}})
		if bool(job.home_upload): done = _command(campaign,"upload_job",{"job_id":id},{"at_home":true})
		var receipt: Dictionary = done.get("completion_receipt",{})
		supply.apply_command(SUPPLY_CONTRACT.build_command("apply_reward",{"completion_id":receipt.completion_id},"reward:"+id),{"completion_receipt":receipt})
		if id == "outpost_recovery":
			_command(campaign,"claim_recruit",{"kind":"outpost"},{"runtime_authorized":true})
			_command(campaign,"load_crate",{},{"runtime_authorized":true})
		if id == "buccaneer_rescue":
			_command(campaign,"claim_recruit",{"kind":"pilot"},{"runtime_authorized":true})
			if bool(o.get("pad2", false)): _command(campaign,"build_pad",{},{"runtime_authorized":true,"at_home":true})
	onboarding.apply_command({"contract_category":"campaign_onboarding","operation":"observe","payload":{}},{"runtime_evidence":{"base_ready":true,"satellite_uploaded":true,"outpost_completed":true,"outpost_recruited":true,"crate_loaded":true,"delivery_completed":true,"outpost_chip_uploaded":true,"rescue_completed":true,"pilot_recruited":true,"second_pad_built":bool(o.get("pad2", false))}})
	var roster: Array = flow.get("_all_team_units").duplicate(true)
	for index in 2:
		var person: Dictionary = roster[index].duplicate(true)
		person.unit_id = "campaign_outpost_recruit" if index == 0 else "campaign_rescue_pilot"
		person.fireteam_id = "ft2" if index == 0 else ""
		roster.append(person)
	var first: Dictionary = flow.call("_build_homebase_aircraft_definition","dropship",1)
	var second: Dictionary = flow.call("_build_homebase_aircraft_definition","fighter",1)
	second.merge({"craft_id":SHIP2,"display_name":"Buccaneer","model_id":"buccaneer","craft_type":String(o.get("type","fighter"))},true)
	supply.register_craft(SHIP2, float(o.get("fuel", -1.0)))
	var state: Dictionary = campaign.export_state()
	state.departures_by_craft_id = {}; state.selected_location_id = "homebase"; state.selected_job_id = ""
	var staged_units := ["campaign_leader","campaign_outpost_recruit"]; var staged_teams := ["ft1","ft2"]
	var definitions := [{"id":"ft1","lead_unit_id":"campaign_leader","member_unit_ids":["campaign_leader"]},{"id":"ft2","lead_unit_id":"campaign_outpost_recruit","member_unit_ids":["campaign_outpost_recruit"]}]
	var craft := {"definition":first,"pilot_id":"campaign_pilot","staged_unit_ids":staged_units,"staged_fireteam_ids":staged_teams,"fireteam_definitions":definitions}
	var second_row := {"definition":second,"pilot_id":"campaign_rescue_pilot","location":String(o.get("location","homebase"))}
	if bool(o.get("field", false)): second_row["field_spot"] = "homebase_field_01"
	var payload := {"schema_version":1,"roster":roster,"craft":craft,"fleet":[{"definition":first,"pilot_id":"campaign_pilot","location":"homebase"},second_row],"campaign":state,"supply":supply.export_state(),"onboarding":onboarding.export_state()}
	payload.base_personnel = {"version":1,"units":{}}
	var aboard := {"campaign_leader":SHIP1,"campaign_pilot":SHIP1,"campaign_rescue_pilot":SHIP2,"campaign_outpost_recruit":SHIP2}
	for person: Dictionary in roster:
		var craft_id := String(aboard.get(person.unit_id,""))
		payload.base_personnel.units[person.unit_id] = {"position":[0,0],"status":"outside" if craft_id.is_empty() else "aboard","craft_id":craft_id,"bed_id":""}
	return payload

func _open(action: String) -> Node:
	START.request_start(self,"campaign",action)
	var flow: Node = load("res://scenes/meta/meta_layer_test.tscn").instantiate()
	root.add_child(flow)
	return flow

## Baut den Stand, speichert ihn und laedt ihn ueber "Fortsetzen". Rueckgabe: der geladene Flow oder null.
func _boot(label: String, o: Dictionary) -> Node:
	var flow := _open("new"); await process_frame
	flow.set_process(false)
	var payload := _fixture(flow, o)
	flow.queue_free(); await process_frame
	var saved: Dictionary = STORE.save_checkpoint(payload)
	if not _check(bool(saved.get("ok", false)), label + ": der Aufbaustand laesst sich speichern (%s)" % saved.get("reason", "ok")): return null
	flow = _open("continue"); await process_frame
	flow.set_process(false)
	var adapter: Node = flow.get("_singleplayer_runtime")
	adapter.call("get_base_personnel_runtime").call("get_simulation_root").set_physics_process(false)
	return flow

func _drop(flow: Node) -> void:
	if is_instance_valid(flow): flow.queue_free()
	await process_frame

func _location(flow: Node, craft_id: String) -> String:
	return String(Dictionary(flow.get("_aircraft_location_by_craft")).get(craft_id, ""))

func _craft_row(adapter: Node, craft_id: String) -> Dictionary:
	for row: Dictionary in Array(Dictionary(adapter.call("get_snapshot")).get("crafts", [])):
		if String(row.get("craft_id", "")) == craft_id: return row
	return {}

# ---------- V1: Jaeger ohne Pad (zweites Pad nicht gebaut), am Boden an der Basis ----------

func _v1() -> void:
	var flow := await _boot("V1", {"pad2": false, "type": "fighter", "location": "homebase", "field": false})
	if flow == null: return
	var adapter: Node = flow.get("_singleplayer_runtime")
	var base: Node = adapter.call("get_base_personnel_runtime")
	var spots: Array = Array(Dictionary(base.call("get_snapshot")).get("layout", {}).get("field_spots", []))
	var spot_ids: Array = []
	for spot: Dictionary in spots: spot_ids.append(String(spot.id))
	_check(spot_ids == Array(LAYOUT.FIELD_SPOT_IDS), "V1: das Basislayout nennt genau die drei Feldstellen (%s)" % [spot_ids])
	_check(adapter.call("_home_pad_for", SHIP2) == "" and adapter.call("get_home_field_spot", SHIP2) == "" and _location(flow, SHIP2) == "homebase", "V1: Ausgang: der Jaeger steht ohne Pad und ohne Feldstelle an der Basis (Ort %s)" % _location(flow, SHIP2))
	# a) Annahme und Zuteilung
	var preview: Dictionary = adapter.call("preview_space_home_landing", SHIP2)
	_check(bool(preview.get("ok", false)) and String(preview.get("site_kind", "")) == "field" and String(preview.get("site_id", "")) == "homebase_field_01", "V1 a: Heimlandung ohne Pad wird angenommen, Ziel Feldstelle 1 (%s)" % [preview])
	var claimed: Dictionary = adapter.call("claim_home_landing_site", SHIP2)
	_check(bool(claimed.get("ok", false)) and adapter.call("get_home_field_spot", SHIP2) == "homebase_field_01" and adapter.call("_home_pad_for", SHIP2) == "", "V1 a: das Schiff steht auf Feldstelle 1 und hat kein Pad (%s)" % [claimed])
	_check(adapter.call("claim_home_landing_site", SHIP2).get("site_id", "") == "homebase_field_01" and adapter.call("get_home_field_spot", SHIP2) == "homebase_field_01", "V1 a: eine zweite Buchung aendert nichts (dieselbe Feldstelle)")
	var row := _craft_row(adapter, SHIP2)
	_check(String(row.get("field_spot_id", "")) == "homebase_field_01" and String(row.get("landing_pad_id", "x")) == "" and not bool(row.get("visible_on_pad", true)), "V1 a: die Flottenzeile nennt die Feldstelle und kein Pad (%s)" % [row.get("field_spot_id", "")])
	# Personenwege / Blocker: die Feldstelle blockiert wie ein Pad
	var layout_spot: Dictionary = base.call("_find_craft_site", "homebase_field_01")
	var arrival: Dictionary = base.call("preview_home_craft_arrival", Dictionary(flow.call("_find_homebase_aircraft_definition", SHIP2)), "homebase_field_01")
	_check(not layout_spot.is_empty() and arrival.has("ok"), "V1 a: die Ankunftsprobe kennt die Feldstelle (%s)" % [arrival])
	_check(base.get("_home_craft_blocker_rectangles").size() >= 2, "V1 a: Blocker fuer das Pad-Schiff und das Feldschiff (%d Rechtecke)" % base.get("_home_craft_blocker_rectangles").size())
	# d) kein Dienst ohne Pad
	_check(Dictionary(adapter.call("get_ground_repair_context", SHIP2)).is_empty() and not Dictionary(adapter.call("get_snapshot")).service_contexts_by_craft_id.has(SHIP2), "V1 d: der Servicekontext des Feldschiffs ist leer")
	for op: String in ["refuel", "repair", "sell"]:
		var refused: Dictionary = adapter.call("request_operation", op, {"craft_id": SHIP2, "offer_id": "x", "item_id": "x", "amount": 1, "request_id": "fieldland-" + op})
		_check(not bool(refused.get("ok", true)) and String(refused.get("message", "")) == NO_SERVICE, "V1 d: %s ist gesperrt, Grund woertlich (%s / %s)" % [op, refused.get("reason", ""), refused.get("message", "")])
	_check(String(_craft_row(adapter, SHIP2).get("service_block_reason", "")) == NO_SERVICE, "V1 d: die Flottenzeile traegt den Grund im Klartext")
	_check(String(_craft_row(adapter, SHIP1).get("service_block_reason", "x")) == "", "V1 d: das Pad-Schiff traegt keinen Grund")
	# h) Speichern und Laden
	var payload: Dictionary = Dictionary(flow.get("_campaign_start").call("capture_home_checkpoint", flow, adapter))
	_check(bool(payload.get("ok", true)) or payload.has("fleet"), "V1 h: der Heim-Stand laesst sich erfassen")
	var captured: Dictionary = Dictionary(payload.get("payload", {})) if payload.has("payload") else payload
	var field_rows := 0
	for fleet_row: Dictionary in Array(captured.get("fleet", [])):
		if fleet_row.has("field_spot"): field_rows += 1
		if String(fleet_row.definition.craft_id) == SHIP2: _check(String(fleet_row.get("field_spot", "")) == "homebase_field_01" and String(fleet_row.location) == "homebase", "V1 h: die Flottenzeile des Feldschiffs traegt field_spot und Ort homebase")
	_check(field_rows == 1, "V1 h: genau eine Flottenzeile traegt field_spot (%d)" % field_rows)
	var verdict: Dictionary = STORE.validate_payload(captured)
	_check(bool(verdict.get("ok", false)), "V1 h: validate_payload nimmt den Stand mit Feldschiff an (%s)" % verdict.get("reason", "ok"))
	var saved: Dictionary = flow.get("_campaign_start").call("save_home_checkpoint", flow, adapter, true)
	_check(bool(saved.get("ok", false)), "V1 h: Speichern mit Feldschiff gelingt (%s)" % saved.get("reason", "ok"))
	await _drop(flow)
	flow = _open("continue"); await process_frame
	flow.set_process(false)
	adapter = flow.get("_singleplayer_runtime")
	_check(adapter.call("get_home_field_spot", SHIP2) == "homebase_field_01" and adapter.call("_home_pad_for", SHIP2) == "" and _location(flow, SHIP2) == "homebase", "V1 h: nach dem Laden steht das Schiff auf derselben Feldstelle, ohne Pad (Stelle %s, Ort %s)" % [adapter.call("get_home_field_spot", SHIP2), _location(flow, SHIP2)])
	_check(adapter.call("_home_pad_for", SHIP1) == "homebase_pad_01", "V1 h: das Pad-Schiff behaelt sein Pad")
	adapter.call("sync_crafts")
	_check(adapter.call("get_home_field_spot", SHIP2) == "homebase_field_01", "V1 E8: ein weiteres sync_crafts laesst das Feldschiff auf der Feldstelle")
	await _drop(flow)

# ---------- V2: Landefaehre ohne Pad und volle Feldstellen ----------

func _v2() -> void:
	var flow := await _boot("V2", {"pad2": false, "type": "dropship", "location": "homebase", "field": false})
	if flow == null: return
	var adapter: Node = flow.get("_singleplayer_runtime")
	var refused: Dictionary = adapter.call("preview_space_home_landing", SHIP2)
	_check(not bool(refused.get("ok", true)) and String(refused.get("reason", "")) == "pad_unavailable", "V2 b: die Landefaehre ohne Pad wird wie bisher abgelehnt (%s)" % [refused])
	_check(adapter.call("claim_home_landing_site", SHIP2).get("reason", "") == "pad_unavailable" and adapter.call("get_home_field_spot", SHIP2) == "", "V2 b: sie bekommt auch keine Feldstelle")
	await _drop(flow)
	# c) alle Feldstellen belegt
	flow = await _boot("V2c", {"pad2": false, "type": "fighter", "location": "homebase", "field": false})
	if flow == null: return
	adapter = flow.get("_singleplayer_runtime")
	var held: Dictionary = adapter.get("_field_spot_by_craft")
	held["platzhalter_a"] = "homebase_field_01"; held["platzhalter_b"] = "homebase_field_02"; held["platzhalter_c"] = "homebase_field_03"
	var full: Dictionary = adapter.call("preview_space_home_landing", SHIP2)
	_check(not bool(full.get("ok", true)) and String(full.get("message", "")) == NO_ROOM, "V2 c: bei drei belegten Feldstellen lehnt der vierte Jaeger mit dem Satz aus E3 ab (%s / %s)" % [full.get("reason", ""), full.get("message", "")])
	_check(adapter.call("claim_home_landing_site", SHIP2).get("reason", "") == "field_full" and adapter.call("get_home_field_spot", SHIP2) == "", "V2 c: er bekommt keine Feldstelle")
	held.erase("platzhalter_a")
	var second: Dictionary = adapter.call("preview_space_home_landing", SHIP2)
	_check(bool(second.get("ok", false)) and String(second.get("site_id", "")) == "homebase_field_01", "V2 c: wird Feldstelle 1 frei, nimmt er sie")
	await _drop(flow)

# ---------- V3: Jaeger MIT Pad ----------

func _v3() -> void:
	var flow := await _boot("V3", {"pad2": true, "type": "fighter", "location": "homebase", "field": false})
	if flow == null: return
	var adapter: Node = flow.get("_singleplayer_runtime")
	_check(adapter.call("_home_pad_for", SHIP2) == "homebase_pad_02", "V3: Ausgang: der Jaeger hat Pad 2 (%s)" % adapter.call("_home_pad_for", SHIP2))
	var preview: Dictionary = adapter.call("preview_space_home_landing", SHIP2)
	_check(bool(preview.get("ok", false)) and String(preview.get("site_kind", "")) == "pad" and String(preview.get("site_id", "")) == "homebase_pad_02", "V3 i: der Jaeger landet auf seinem Pad (%s)" % [preview])
	adapter.call("claim_home_landing_site", SHIP2)
	_check(adapter.call("get_home_field_spot", SHIP2) == "" and adapter.call("_home_pad_for", SHIP2) == "homebase_pad_02", "V3 i: keine Feldstelle, Pad bleibt")
	_check(not Dictionary(adapter.call("get_ground_repair_context", SHIP2)).is_empty(), "V3 i: Dienste gehen wie bisher")
	# Pad vom Stationsshuttle blockiert: der Jaeger weicht auf das Feld aus, die Landefaehre nicht
	# Beide Pads sind vergeben; die Reservierung wird deshalb direkt gesetzt (privat): so steht sie, wenn der Shuttle ein Pad
	# eines abwesenden Schiffs geliehen hat und dessen Besitzer heimkehrt.
	adapter.set("_service_pad_reservation", {"craft_id": "shuttle_probe", "pad_id": "homebase_pad_02"})
	_check(bool(adapter.call("_service_pad_blocks_craft", SHIP2)), "V3 E3: Fixture: das Pad des Jaegers ist vom Stationsshuttle belegt")
	var fighter_plan: Dictionary = adapter.call("preview_space_home_landing", SHIP2)
	_check(bool(fighter_plan.get("ok", false)) and String(fighter_plan.get("site_kind", "")) == "field" and String(fighter_plan.get("site_id", "")) == "homebase_field_01", "V3 E3: ist sein Pad vom Shuttle belegt, nimmt der Jaeger die Feldstelle (%s)" % [fighter_plan])
	adapter.call("claim_home_landing_site", SHIP2)
	_check(adapter.call("get_home_field_spot", SHIP2) == "homebase_field_01" and adapter.call("_home_pad_for", SHIP2) == "", "V3 E3: nach der Landung steht er auf der Feldstelle und hat sein Pad abgegeben (nie beides)")
	var dropship_plan: Dictionary = adapter.call("preview_space_home_landing", SHIP1)
	_check(bool(dropship_plan.get("ok", false)) and String(dropship_plan.get("site_kind", "")) == "pad", "V3 E3: Gegenprobe: die Landefaehre auf Pad 1 landet auf ihrem Pad")
	adapter.set("_service_pad_reservation", {"craft_id": "shuttle_probe", "pad_id": "homebase_pad_01"})
	var blocked_dropship: Dictionary = adapter.call("preview_space_home_landing", SHIP1)
	_check(not bool(blocked_dropship.get("ok", true)) and String(blocked_dropship.get("reason", "")) == "pad_busy", "V3 E3: Gegenprobe: ist das Pad der Landefaehre vom Shuttle belegt, bleibt es bei pad_busy (%s)" % [blocked_dropship.get("reason", "")])
	await _drop(flow)

# ---------- V4: Feldschiff mit freiem zweiten Pad: Umparken ----------

func _v4() -> void:
	var flow := await _boot("V4", {"pad2": true, "type": "fighter", "location": "homebase", "field": true})
	if flow == null: return
	var adapter: Node = flow.get("_singleplayer_runtime")
	_check(adapter.call("get_home_field_spot", SHIP2) == "homebase_field_01" and adapter.call("_home_pad_for", SHIP2) == "", "V4 E8: der geladene Stand haelt das Feldschiff auf der Feldstelle, obwohl Pad 2 frei ist (Stelle %s, Pad %s)" % [adapter.call("get_home_field_spot", SHIP2), adapter.call("_home_pad_for", SHIP2)])
	adapter.call("sync_crafts")
	_check(adapter.call("_home_pad_for", SHIP2) == "" and adapter.call("get_home_field_spot", SHIP2) == "homebase_field_01", "V4 E8: auch ein weiteres sync_crafts setzt es nicht auf Pad 2")
	_check(Dictionary(adapter.call("get_ground_repair_context", SHIP2)).is_empty(), "V4: Feldschiff ohne Dienst")
	# Pad vom Stationsshuttle reserviert -> abgelehnt
	var reserved: Dictionary = adapter.call("_reserve_service_home_pad", "shuttle_probe")
	_check(bool(reserved.get("ok", false)) and String(reserved.get("pad_id", "")) == "homebase_pad_02", "V4 f: Fixture: der Shuttle reserviert das freie Pad 2 (%s)" % [reserved])
	var blocked: Dictionary = adapter.call("request_operation", "home_repark", {"craft_id": SHIP2})
	_check(not bool(blocked.get("ok", true)) and String(blocked.get("message", "")) == NO_FREE_PAD and adapter.call("get_home_field_spot", SHIP2) == "homebase_field_01", "V4 f: Pad vom Shuttle reserviert -> Umparken abgelehnt (%s)" % [blocked])
	adapter.call("_release_service_home_pad", "shuttle_probe", "homebase_pad_02")
	var moved: Dictionary = adapter.call("request_operation", "home_repark", {"craft_id": SHIP2})
	_check(bool(moved.get("ok", false)) and adapter.call("_home_pad_for", SHIP2) == "homebase_pad_02" and adapter.call("get_home_field_spot", SHIP2) == "", "V4 f: Umparken mit freiem Pad klappt: Pad 2, Feldstelle frei (%s)" % [moved])
	var service: Dictionary = adapter.call("get_ground_repair_context", SHIP2)
	_check(not service.is_empty() and Array(service.get("services", [])).has("refuel") and Array(service.get("services", [])).has("repair"), "V4 f: danach gehen Tanken, Reparatur und Handel (%s)" % [service.get("services", [])])
	var again: Dictionary = adapter.call("request_operation", "home_repark", {"craft_id": SHIP2})
	_check(not bool(again.get("ok", true)) and String(again.get("reason", "")) == "not_on_field", "V4 f: ein Schiff auf einem Pad wird nicht umgeparkt (%s)" % [again.get("reason", "")])
	await _drop(flow)
	# ohne freies Pad (zweites Pad nicht gebaut)
	flow = await _boot("V4b", {"pad2": false, "type": "fighter", "location": "homebase", "field": true})
	if flow == null: return
	adapter = flow.get("_singleplayer_runtime")
	var none: Dictionary = adapter.call("request_operation", "home_repark", {"craft_id": SHIP2})
	_check(not bool(none.get("ok", true)) and String(none.get("message", "")) == NO_FREE_PAD and adapter.call("get_home_field_spot", SHIP2) == "homebase_field_01", "V4 f: ohne freies Pad abgelehnt mit dem Satz aus E7 (%s)" % [none])
	await _drop(flow)

# ---------- V5 / V6: Abflug vom Feld ----------

func _prepare_launch(flow: Node, adapter: Node, label: String) -> bool:
	# Nutzlast-Truppe des zweiten Schiffs (ft2, an Bord) wie in campaign_pilot_swap_two_craft_verifier privat gesetzt: kein oeffentlicher Weg ohne Laufweg.
	flow.get_node("HomebaseScreen").set("_homebase_dropship_staged_fireteam_ids_by_craft", {SHIP1: PackedStringArray(["ft1"]), SHIP2: PackedStringArray(["ft2"])})
	var selected: Dictionary = adapter.call("request_operation", "select_destination", {"location_id": "polisa", "job_id": ""})
	return _check(bool(selected.get("ok", false)), label + ": Ziel Polisa als Besuch ohne Auftrag gewaehlt (%s)" % [selected])

func _v5() -> void:
	var flow := await _boot("V5", {"pad2": false, "type": "fighter", "location": "homebase", "field": true})
	if flow == null: return
	var adapter: Node = flow.get("_singleplayer_runtime")
	if not await _prepare_launch(flow, adapter, "V5"): await _drop(flow); return
	# Befund: ein Jaeger besteht die Startpruefung auch von einem Pad nicht (Nutzlasttor: craft_type != dropship -> not_dropship,
	# aircraft_manager.gd:402). Darum gilt hier: das Feldschiff scheitert an genau derselben Stelle wie das Padschiff,
	# nicht frueher (kein craft_unavailable / pad_unavailable wegen der Feldstelle).
	var on_field: Dictionary = adapter.call("validate_space_launch", SHIP2, false)
	var on_field_gate: Dictionary = adapter.call("preview_departure", SHIP2)
	var on_field_auth: Dictionary = adapter.call("authorize_departure", SHIP2)
	await _drop(flow)
	var pad_flow := await _boot("V5p", {"pad2": true, "type": "fighter", "location": "homebase", "field": false})
	if pad_flow == null: return
	var pad_adapter: Node = pad_flow.get("_singleplayer_runtime")
	if not await _prepare_launch(pad_flow, pad_adapter, "V5p"): await _drop(pad_flow); return
	var on_pad: Dictionary = pad_adapter.call("validate_space_launch", SHIP2, false)
	var on_pad_gate: Dictionary = pad_adapter.call("preview_departure", SHIP2)
	_check(String(on_field.get("reason", "")) == String(on_pad.get("reason", "?")) and not String(on_field.get("reason", "")).is_empty(), "V5 e: Startpruefung vom Feld = vom Pad (%s / %s)" % [on_field.get("reason", ""), on_pad.get("reason", "")])
	_check(String(on_field_gate.get("reason", "")) == String(on_pad_gate.get("reason", "?")), "V5 e: Abflugpruefung vom Feld = vom Pad (%s / %s)" % [on_field_gate.get("reason", ""), on_pad_gate.get("reason", "")])
	var early := ["craft_unavailable", "pad_unavailable", "unknown_craft"]
	_check(not early.has(String(on_field_gate.get("reason", ""))) and not early.has(String(on_field_auth.get("reason", ""))), "V5 e: das Feldschiff wird nicht wegen der Feldstelle frueher abgewiesen (%s / %s)" % [on_field_gate.get("reason", ""), on_field_auth.get("reason", "")])
	await _drop(pad_flow)

func _v6() -> void:
	var flow := await _boot("V6", {"pad2": false, "type": "fighter", "location": "homebase", "field": true, "fuel": 0.0})
	if flow == null: return
	var adapter: Node = flow.get("_singleplayer_runtime")
	if not await _prepare_launch(flow, adapter, "V6"): await _drop(flow); return
	var gate: Dictionary = adapter.call("preview_departure", SHIP2)
	# Luecke: der Treibstoffpruefer liegt hinter dem Nutzlasttor, das ein Jaeger nie passiert; hier wird nur belegt, dass ein
	# abgelehnter Abflug das Feldschiff auf seiner Stelle laesst.
	_check(not bool(gate.get("ok", true)), "V6 e: die Abflugpruefung lehnt ab (%s)" % [gate.get("reason", "")])
	var refused: Dictionary = adapter.call("authorize_departure", SHIP2)
	_check(not bool(refused.get("ok", true)) and adapter.call("get_home_field_spot", SHIP2) == "homebase_field_01" and _location(flow, SHIP2) == "homebase", "V6 e: der Abflug wird abgelehnt (%s), das Schiff bleibt auf der Feldstelle" % [refused.get("reason", "")])
	await _drop(flow)

# ---------- V7: der wartende zweite Jaeger bleibt unveraendert ----------

func _v7() -> void:
	var flow := await _boot("V7", {"pad2": false, "type": "fighter", "location": "waiting_pad", "field": false})
	if flow == null: return
	var adapter: Node = flow.get("_singleplayer_runtime")
	_check(_location(flow, SHIP2) == "waiting_pad" and adapter.call("_home_pad_for", SHIP2) == "" and adapter.call("get_home_field_spot", SHIP2) == "", "V7 g: der wartende Jaeger wartet ohne Pad und ohne Feldstelle (Ort %s)" % _location(flow, SHIP2))
	adapter.call("sync_crafts")
	_check(adapter.call("get_home_field_spot", SHIP2) == "" and _location(flow, SHIP2) == "waiting_pad", "V7 g: sync_crafts gibt ihm keine Feldstelle")
	var launch: Dictionary = adapter.call("validate_space_launch", SHIP2, false)
	_check(not bool(launch.get("ok", true)), "V7 g: er kann nicht starten (%s)" % [launch.get("reason", "")])
	var built: Dictionary = adapter.call("request_operation", "campaign_build_pad", {})
	_check(bool(built.get("ok", false)), "V7 g: Pad 2 wird gebaut (%s)" % [built])
	_check(_location(flow, SHIP2) == "homebase" and adapter.call("_home_pad_for", SHIP2) == "homebase_pad_02" and adapter.call("get_home_field_spot", SHIP2) == "", "V7 g: der wartende Jaeger bekommt Pad 2 beim Bau, keine Feldstelle (Ort %s, Pad %s)" % [_location(flow, SHIP2), adapter.call("_home_pad_for", SHIP2)])
	await _drop(flow)

# ---------- E10: Kapazitaetsregel des Spielstands ----------

func _row(craft_id: String, craft_type: String, spot: String = "") -> Dictionary:
	var row := {"definition":{"craft_id":craft_id,"craft_type":craft_type,"model_id":"buccaneer"},"pilot_id":"","location":"homebase"}
	if not spot.is_empty(): row["field_spot"] = spot
	return row

func _gate(fleet: Array, capacity: int) -> bool:
	return STORE._fleet_exceeds_capacity(fleet, capacity)

func _e10() -> void:
	# Die Regel selbst, an den Faellen aus der Entscheidung (Kapazitaet 2 = zwei Pads).
	_check(not _gate([_row("a", "dropship"), _row("b", "fighter")], 2), "E10: alter Stand ohne Feldstellen: Flotte 2 bei Kapazitaet 2 ist gueltig")
	_check(_gate([_row("a", "dropship"), _row("b", "fighter"), _row("c", "fighter")], 2), "E10: Flotte 3 > Kapazitaet 2 OHNE Feldstellen bleibt ungueltig (wortgleich die alte Regel)")
	_check(not _gate([_row("a", "dropship"), _row("b", "fighter"), _row("c", "fighter", "homebase_field_01")], 2), "E10: Flotte 3 mit einem Feldschiff ist bei Kapazitaet 2 gueltig")
	_check(_gate([_row("a", "dropship"), _row("b", "fighter"), _row("c", "fighter"), _row("d", "fighter", "homebase_field_01")], 2), "E10: ein Feldschiff entschuldigt kein zweites Schiff ohne Pad (Flotte 4, ein Feldschiff)")
	_check(not _gate([_row("a", "dropship"), _row("b", "fighter", "homebase_field_01"), _row("c", "fighter", "homebase_field_02"), _row("d", "fighter", "homebase_field_03")], 1), "E10: drei Feldschiffe sind erlaubt (Kapazitaet 1, Flotte 4)")
	_check(_gate([_row("a", "dropship"), _row("b", "fighter", "homebase_field_01"), _row("c", "fighter", "homebase_field_02"), _row("d", "fighter", "homebase_field_03"), _row("e", "fighter", "homebase_field_04")], 2), "E10: vier Feldschiffe (vierte Stelle gibt es nicht) sind ungueltig")
	_check(_gate([_row("a", "dropship"), _row("b", "fighter", "homebase_field_01"), _row("c", "fighter", "homebase_field_02"), _row("d", "fighter", "homebase_field_03"), _row("e", "fighter", "homebase_field_01")], 2), "E10: eine doppelt vergebene Feldstelle ist ungueltig")
	_check(_gate([_row("a", "dropship", "homebase_field_01"), _row("b", "fighter")], 2), "E10: eine Landefaehre auf einer Feldstelle ist ungueltig")
	var waiting := _row("c", "fighter", "homebase_field_01"); waiting["location"] = "waiting_pad"
	_check(_gate([_row("a", "dropship"), waiting], 2), "E10: ein wartendes Schiff auf einer Feldstelle ist ungueltig")
	_check(_gate([_row("a", "dropship"), _row("b", "fighter", "irgendwo")], 2), "E10: eine Feldstelle ausserhalb der Layout-Liste ist ungueltig")
	_check(not _gate([_row("a", "dropship"), _row("b", "fighter", "")], 2), "E10: ein leeres field_spot zaehlt nicht als Feldschiff")
	# Am echten Speicherstand: validate_payload meldet fuer die Faelle invalid_campaign_fleet, fuer gueltige Faelle nicht.
	var flow := await _boot("E10", {"pad2": false, "type": "fighter", "location": "homebase", "field": true})
	if flow == null: return
	var adapter: Node = flow.get("_singleplayer_runtime")
	var captured: Dictionary = Dictionary(flow.get("_campaign_start").call("capture_home_checkpoint", flow, adapter)).get("payload", {})
	_check(bool(STORE.validate_payload(captured).get("ok", false)), "E10: Ausgangsstand mit Feldschiff ist gueltig (%s)" % STORE.validate_payload(captured).get("reason", "ok"))
	var base_fleet: Array = Array(captured.fleet)
	var variants := {
		"zwei weitere Jaeger ohne Feldstelle (Flotte 4, ein Feldschiff)": [[_row("x1", "fighter"), _row("x2", "fighter")], true],
		"vier Feldschiffe": [[_row("x1", "fighter", "homebase_field_02"), _row("x2", "fighter", "homebase_field_03"), _row("x3", "fighter", "homebase_field_04")], true],
		"Feldstelle doppelt": [[_row("x1", "fighter", "homebase_field_01")], true],
		"Landefaehre auf Feldstelle": [[_row("x1", "dropship", "homebase_field_02")], true],
		"ein weiteres Feldschiff (Flotte 3, zwei Feldschiffe)": [[_row("x1", "fighter", "homebase_field_02")], false],
	}
	for label: String in variants:
		var copy: Dictionary = captured.duplicate(true)
		var fleet: Array = base_fleet.duplicate(true)
		fleet.append_array(variants[label][0])
		copy.fleet = fleet
		var reason := String(STORE.validate_payload(copy).get("reason", "ok"))
		if bool(variants[label][1]): _check(reason == "invalid_campaign_fleet", "E10: %s: abgelehnt mit invalid_campaign_fleet (ist %s)" % [label, reason])
		else: _check(reason != "invalid_campaign_fleet", "E10: %s: kommt an der Flottenregel vorbei (naechster Befund: %s)" % [label, reason])
	var no_spot: Dictionary = captured.duplicate(true)
	var fleet_no_spot: Array = []
	for fleet_row: Dictionary in base_fleet:
		var stripped: Dictionary = fleet_row.duplicate(true); stripped.erase("field_spot"); fleet_no_spot.append(stripped)
	fleet_no_spot.append(_row("x1", "fighter")); fleet_no_spot.append(_row("x2", "fighter"))
	no_spot.fleet = fleet_no_spot
	_check(String(STORE.validate_payload(no_spot).get("reason", "ok")) == "invalid_campaign_fleet", "E10: Flotte 4 > Kapazitaet 2 OHNE Feldstellen: weiter invalid_campaign_fleet (%s)" % STORE.validate_payload(no_spot).get("reason", "ok"))
	await _drop(flow)

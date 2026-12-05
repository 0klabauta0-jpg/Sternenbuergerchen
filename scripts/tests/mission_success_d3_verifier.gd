extends SceneTree
## Paket D3 (30.11.2026): Erfolgsfenster nach Auftragsabschluss + Belohnungspruefung.
## 1. Hochladen am Datenterminal (Mission 1): das Fenster erscheint genau einmal, zeigt nur Gebuchtes (Lohn = jobs.json, Bauplan = jobs.json,
##    Freischaltung = der naechste Auftrag), "Weiter" schliesst es, es folgt kein zweites Fenster und kein zweites Geld.
## 2. Belohnungslogik fuer alle sechs Kampagnenauftraege: gebuchter Lohn und Bauplan = Auftragsdaten (data/singleplayer/jobs.json), doppelte
##    Buchung desselben Belegs ergibt weder Geld noch Fenster. Das Fenster wartet, solange die Basis nicht offen ist.
const C = preload("res://scripts/mission/singleplayer_campaign_command_contract.gd")
var checks := 0
var failed := 0


func check(value: bool, label: String) -> void:
	checks += 1
	if value:
		print("PASS: ", label)
	else:
		failed += 1
		printerr("FAIL: ", label)


func _initialize() -> void:
	call_deferred("run")


func _credits(runtime: Node) -> int:
	return int(runtime.get("_supply").get_supply_snapshot().get("credits", -1))


func _row(snapshot: Dictionary, caption: String) -> String:
	for row: Dictionary in Array(snapshot.get("rows", [])):
		if String(row.caption) == caption or String(row.caption).begins_with(caption):
			return String(row.value)
	return ""


func run() -> void:
	UiMotion.set_reduced(true)
	root.size = Vector2i(1280, 720)
	var jobs_data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/singleplayer/jobs.json"))
	load("res://scripts/meta/game_start_contract.gd").request_start(self, "campaign", "new")
	var flow: Node = load("res://scenes/meta/meta_layer_test.tscn").instantiate()
	root.add_child(flow)
	current_scene = flow
	for i in 24:
		await process_frame
	var screen: Node = flow.get_node("HomebaseScreen")
	var runtime: Node = flow.get("_singleplayer_runtime")
	var campaign: RefCounted = runtime.get("_campaign")
	var presenter: Node = screen.get("_operations_presenter")
	var craft_id := String(Array(flow.get("_homebase_aircraft_definitions"))[0].craft_id)
	check(bool(screen.call("request_operation", "accept_job", {"job_id": "satellite_recovery"}).get("ok", false)), "Mission 1 angenommen")
	var departure := {"craft_id": craft_id, "origin_location_id": "homebase", "destination_location_id": "satellite_crash", "landing_pad_id": "homebase_pad_01", "job_id": "satellite_recovery"}
	campaign.apply_command(C.build_command("bind_departure", departure, "d3:bind"), {"departure_authorized": true})
	campaign.apply_command(C.build_command("activate_job", {"job_id": "satellite_recovery", "craft_id": craft_id}, "d3:activate"), {"departure_authorized": true})
	var grant: Dictionary = runtime.call("_commit", "singleplayer_supply", "campaign_cargo", {"container_id": "base:homebase", "item_id": "satellite_chip", "amount": 1}, "d3:chip", {"campaign_authorized": true})
	check(bool(grant.get("ok", false)), "Chip liegt im Basislager")
	check(runtime.call("get_job_success_window") == null, "vor dem Hochladen gibt es kein Erfolgsfenster")
	var credits_before := _credits(runtime)
	var blueprints_before: Array = Array(runtime.get("_supply").get_supply_snapshot().get("blueprints", []))
	# Seit Polisa-Verwaltung (01.12.2026) wird nicht mehr an der Heimatbasis hochgeladen: dort abgewiesen.
	# Das echte Hochladen in Polisa prueft polisa_verwaltung_verifier; hier wird der Abschlussbeleg gebucht wie nach dem Hochladen.
	var at_home: Dictionary = runtime.call("request_operation", "campaign_upload", {"craft_id": craft_id, "job_id": "satellite_recovery"})
	check(not bool(at_home.get("ok", true)) and _credits(runtime) == credits_before and runtime.call("get_job_success_window") == null, "Heimatbasis: Hochladen abgewiesen, kein Geld, kein Fenster (%s)" % String(at_home.get("reason", "")))
	# Gleicher Kampagnenschritt wie beim Hochladen in der Polisa-Verwaltung (Zustand at_station), dann Beleg buchen.
	var uploaded: Dictionary = runtime.call("_commit", "singleplayer_campaign", "upload_job", {"job_id": "satellite_recovery"}, "upload:satellite_recovery", {"at_station": true, "chip_at_home": true})
	check(bool(uploaded.get("ok", false)), "Mission 1: Auftrag wie in Polisa hochgeladen (%s)" % String(uploaded.get("reason", "")))
	var m1_receipt: Dictionary = Dictionary(uploaded.get("completion_receipt", {}))
	check(bool(Dictionary(runtime.call("_book_job_reward", m1_receipt)).get("ok", false)), "Mission 1: Abschlussbeleg gebucht")
	runtime.call("show_pending_job_success")
	await create_timer(0.4).timeout
	var window: CanvasLayer = runtime.call("get_job_success_window")
	check(window != null and bool(window.call("is_open")), "Fenster erscheint nach dem Abschluss")
	if window == null:
		print("MISSION_SUCCESS_D3 checks=%d failed=%d" % [checks, failed + 1])
		quit(1)
		return
	var shown: Dictionary = window.call("get_snapshot") if window != null else {}
	var reward: Dictionary = Dictionary(jobs_data.satellite_recovery.reward)
	var booked := _credits(runtime) - credits_before
	check(booked == int(reward.credits), "gebuchter Lohn %d = jobs.json %d" % [booked, int(reward.credits)])
	check(_row(shown, "Lohn") == "+%d Credits" % booked, "Fenster zeigt den gebuchten Lohn (%s)" % _row(shown, "Lohn"))
	var blueprints_after: Array = Array(runtime.get("_supply").get_supply_snapshot().get("blueprints", []))
	check(not blueprints_before.has(String(reward.blueprint_id)) and blueprints_after.has(String(reward.blueprint_id)), "Bauplan %s aus jobs.json ist neu gebucht" % String(reward.blueprint_id))
	check(_row(shown, "Neuer Bauplan") == "Leichte Rüstung", "Fenster nennt den Bauplan (%s)" % _row(shown, "Neuer Bauplan"))
	check(String(shown.get("title", "")) == "Auftrag erfüllt" and String(shown.get("job", "")) == String(jobs_data.satellite_recovery.title), "Titel und Auftragsname")
	check(_row(shown, "Freigeschaltet").contains(String(jobs_data.outpost_recovery.title)), "Freischaltung: naechster Auftrag (%s)" % _row(shown, "Freigeschaltet"))
	check(String(shown.get("button", "")) == "Weiter" and bool(shown.get("button_visible", false)), "ein Knopf Weiter ist sichtbar")
	var money_while_open := _credits(runtime)
	check(not bool(runtime.call("show_pending_job_success")), "offenes Fenster wird nicht doppelt gezeigt")
	var button: Button = window.get("_button")
	for label_node: Node in window.find_children("*", "Label", true, false):
		check((label_node as Label).get_theme_font_size("font_size") >= UiTokens.FONT_14, "Schrift >= 14: " + String((label_node as Label).text).left(24))
	button.pressed.emit()
	await process_frame
	check(not bool(window.call("is_open")) and not (window.get_child(0) as Control).visible, "Weiter schliesst das Fenster")
	check(_credits(runtime) == money_while_open, "Schliessen aendert kein Geld")
	check(not bool(runtime.call("show_pending_job_success")), "danach wartet keine weitere Meldung")
	check(not bool(runtime.call("request_operation", "campaign_upload", {"job_id": "satellite_recovery"}).get("ok", false)) and _credits(runtime) == money_while_open and not bool(window.call("is_open")), "zweites Hochladen: kein Geld, kein Fenster")

	# Belohnungslogik: alle sechs Auftraege, Buchung gegen Auftragsdaten.
	var snapshot_jobs: Dictionary = campaign.get_campaign_snapshot().jobs
	for id: String in jobs_data:
		var state_reward: Dictionary = snapshot_jobs[id].reward
		var data_reward: Dictionary = jobs_data[id].reward
		check(int(state_reward.credits) == int(data_reward.credits) and String(state_reward.get("blueprint_id", "")) == String(data_reward.get("blueprint_id", "")), "Auftragsstand %s traegt die Belohnung aus jobs.json" % id)
	flow.set("_current_meta_view", "star_map")
	for id: String in ["outpost_recovery", "benit_delivery", "outpost_chip_recovery", "buccaneer_rescue", "wreck_crater_salvage"]:
		var data_reward: Dictionary = Dictionary(jobs_data[id].reward)
		var receipt := {"completion_id": id + ":completed", "job_id": id, "scenario_id": String(jobs_data[id].scenario_id), "craft_id": "", "reward": data_reward.duplicate(true), "runtime_verified": true}
		var money := _credits(runtime)
		var owned: Array = Array(runtime.get("_supply").get_supply_snapshot().get("blueprints", []))
		var queued_before: int = Array(runtime.get("_job_success_queue")).size()
		var first: Dictionary = runtime.call("_book_job_reward", receipt)
		check(bool(first.get("ok", false)) and _credits(runtime) - money == int(data_reward.credits), "%s: gebucht %d Cr = jobs.json %d" % [id, _credits(runtime) - money, int(data_reward.credits)])
		var wants_blueprint := String(data_reward.get("blueprint_id", ""))
		var owned_after: Array = Array(runtime.get("_supply").get_supply_snapshot().get("blueprints", []))
		check(wants_blueprint.is_empty() or owned_after.has(wants_blueprint), "%s: Bauplan '%s' %s" % [id, wants_blueprint, "gebucht" if not wants_blueprint.is_empty() else "keiner vorgesehen"])
		check(wants_blueprint.is_empty() == (owned_after.size() == owned.size()), "%s: keine ungeplanten Baupaene dazugekommen" % id)
		var money_after := _credits(runtime)
		var again: Dictionary = runtime.call("_book_job_reward", receipt)
		check((bool(again.get("already_rewarded", false)) or bool(again.get("replayed", false))) and _credits(runtime) == money_after, "%s: zweite Buchung desselben Belegs gibt kein Geld" % id)
		check(Array(runtime.get("_job_success_queue")).size() == queued_before + 1, "%s: genau eine Meldung eingereiht" % id)
	check(not bool(runtime.call("show_pending_job_success")), "Basis nicht offen: Fenster wartet")
	flow.set("_current_meta_view", "homebase")
	check(bool(runtime.call("show_pending_job_success")) and bool(window.call("is_open")), "Basis offen: erste wartende Meldung erscheint")
	var shown_ids := 0
	var guard := 0
	while bool(window.call("is_open")) and guard < 10:
		shown_ids += 1
		window.call("close")
		guard += 1
		await process_frame
	check(shown_ids == 5, "alle fuenf wartenden Meldungen kommen nacheinander, je einmal (%d)" % shown_ids)
	flow.queue_free()
	current_scene = null
	for i in 4:
		await process_frame
	print("MISSION_SUCCESS_D3 checks=%d failed=%d" % [checks, failed])
	quit(1 if failed else 0)

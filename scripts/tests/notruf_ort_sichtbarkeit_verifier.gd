extends SceneTree
## Notruf-Ort (distress_orbit, Karte "Fernwacht" mit dem Ort "Notruf") gibt es fuer den Spieler erst nach der Annahme des
## Notruf-Auftrags (buccaneer_rescue). Vorher: weder Sternkarten-Schild noch Systembaum-Zeile, nicht als Ziel waehlbar, auch wenn der
## Auftrag schon annehmbar ist. Nach der Annahme: Schild, Baumzeile und Zielwahl da. Echte Kampagnen- und Reise-Besitzer, echte Sternkarte.
## Kopflos: Struktur. Mit Fenster (--resolution 1920x1080): zusaetzlich Bilder nach docs/qa/notruf_sichtbarkeit_20261206/<tag>_*.png,
## <tag> aus der Umgebungsvariable NOTRUF_BILD_TAG (Vorgabe "nachher").
const CAMPAIGN = preload("res://scripts/core/singleplayer_campaign_state.gd")
const TRAVEL = preload("res://scripts/core/singleplayer_space_travel_state.gd")
const COMMAND = preload("res://scripts/mission/singleplayer_campaign_command_contract.gd")
const STAR = preload("res://scripts/ui/star_map_screen.gd")
const PLACE := "distress_orbit"
const JOB := "buccaneer_rescue"
const IMAGE_DIR := "res://docs/qa/notruf_sichtbarkeit_20261206"
var passed := 0
var failed := 0
var sequence := 0
var owner: RefCounted
var travel_owner: RefCounted
var view: Control

func _init() -> void:
	call_deferred("_run")

func _check(value: bool, label: String) -> void:
	if value: passed += 1
	else: failed += 1
	print(("PASS " if value else "FAIL ") + label)

func _command(operation: String, payload: Dictionary, context: Dictionary = {}) -> Dictionary:
	sequence += 1
	return owner.apply_command(COMMAND.build_command(operation, payload, "notruf-sicht:%d" % sequence), context)

func _finish_job(id: String) -> void:
	var job: Dictionary = owner.get_campaign_snapshot().jobs[id]
	var steps: Array = [
		["accept_job", {"job_id":id}, {}],
		["bind_departure", {"craft_id":"ship", "origin_location_id":"homebase", "destination_location_id":job.location_id, "landing_pad_id":"homebase_pad_01", "job_id":id}, {"departure_authorized":true}],
		["activate_job", {"craft_id":"ship", "job_id":id}, {"departure_authorized":true}],
		["complete_job", {"craft_id":"ship", "job_id":id}, {"runtime_evidence":{"scenario_id":job.scenario_id, "result":"victory", "mission_scenario_runtime_gates":{"all_gates_complete":true, "completed_step_ids":job.required_step_ids}}}]]
	if id == "benit_delivery": steps.insert(3, ["deliver_crate", {}, {"runtime_authorized":true}])
	if bool(job.home_upload): steps.append(["upload_job", {"job_id":id}, {"at_home":true}])
	var failure := ""
	for step: Array in steps:
		var result: Dictionary = _command(String(step[0]), step[1], step[2])
		if not bool(result.get("ok", false)):
			failure = "%s: %s" % [String(step[0]), str(result)]
			break
	_check(failure.is_empty(), "echter Abschluss %s %s" % [id, failure])

func _provider() -> Dictionary:
	# Dieselbe Projektion wie SingleplayerRuntimeAdapter.get_snapshot (campaign + job_availability + location_availability).
	var campaign: Dictionary = owner.get_campaign_snapshot()
	campaign["job_availability"] = owner.get_job_availability(true)
	var places := {}
	for id: String in campaign.locations: places[id] = owner.validate_location_visit(id, true)
	campaign["location_availability"] = places
	return {"mode":"campaign", "campaign":campaign, "space_travel":travel_owner.get_snapshot()}

func _tree_items() -> Dictionary:
	return Dictionary(view.get("_navigation").get("_items"))

func _canvas_markers() -> Dictionary:
	return Dictionary(view.get("_canvas").get("_locations"))

func _tree_texts() -> Array:
	var texts: Array = []
	for key: String in _tree_items():
		var item: TreeItem = _tree_items()[key]
		if item != null: texts.append(item.get_text(0))
	return texts

func _refresh() -> void:
	view.refresh()
	await process_frame
	await process_frame

## Struktur der Sternkarte: Systembaum, Kartenschilder und Ziele.
func _expect_on_map(expected: bool, phase_label: String) -> void:
	var items := _tree_items()
	var markers := _canvas_markers()
	var ids: PackedStringArray = view.get("_destination_ids")
	var texts := _tree_texts()
	if expected:
		_check(items.has("location:" + PLACE) and items.has("map:fernwacht"), "%s: Systembaum hat Karte Fernwacht und Ort Notruf (Zeilen %s)" % [phase_label, str(texts)])
		_check(markers.has(PLACE), "%s: Sternkarte zeigt das Kartenschild Fernwacht (Schilder %s)" % [phase_label, str(markers.keys())])
		_check(ids.has(PLACE), "%s: Notruf ist Ziel der Sternkarte" % phase_label)
	else:
		_check(not items.has("location:" + PLACE) and not items.has("map:fernwacht"), "%s: Systembaum ohne Karte Fernwacht und ohne Ort Notruf (Zeilen %s)" % [phase_label, str(texts)])
		_check(not texts.has("Notruf") and not texts.has("Fernwacht"), "%s: kein Baumtext Notruf/Fernwacht" % phase_label)
		_check(not markers.has(PLACE), "%s: Sternkarte ohne Kartenschild Fernwacht (Schilder %s)" % [phase_label, str(markers.keys())])
		_check(not ids.has(PLACE), "%s: Notruf ist kein Ziel der Sternkarte (Ziele %s)" % [phase_label, str(ids)])

func _expect_owner_hidden(expected_hidden: bool, phase_label: String) -> void:
	var visit: Dictionary = owner.validate_location_visit(PLACE, true)
	if expected_hidden:
		_check(not bool(visit.get("ok", true)) and bool(visit.get("hidden", false)) and String(visit.get("reason", "")) == "job_not_accepted", "%s: Kampagnenstand meldet den Ort verborgen (%s)" % [phase_label, str(visit)])
		# Die Zielwahl laeuft im Spiel durch SingleplayerRuntimeAdapter._campaign_operation_gate = validate_location_visit (oben abgelehnt).
		var gate_source := FileAccess.get_file_as_string("res://scripts/meta/singleplayer_runtime_adapter.gd")
		_check(gate_source.contains("if operation == \"select_destination\":
		return _campaign.validate_location_visit("), "%s: Zielwahl im Spiel nutzt dieselbe Ortspruefung" % phase_label)
	else:
		_check(bool(visit.get("ok", false)) and not bool(visit.get("hidden", false)), "%s: Kampagnenstand gibt den Ort frei (%s)" % [phase_label, str(visit)])

func _capture(name: String) -> void:
	if DisplayServer.get_name() == "headless": return
	for _i in 4: await process_frame
	var tag := OS.get_environment("NOTRUF_BILD_TAG")
	if tag.is_empty(): tag = "nachher"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(IMAGE_DIR))
	var image := root.get_texture().get_image()
	var path := ProjectSettings.globalize_path("%s/%s_%s.png" % [IMAGE_DIR, tag, name])
	_check(image != null and image.get_width() == 1920 and image.get_height() == 1080 and image.save_png(path) == OK, "Bild %s in 1920x1080 gespeichert" % path.get_file())

func _expand_planet() -> void:
	# Fuer das Bild: Planetenzweig im Systembaum aufklappen, damit seine Karten sichtbar sind.
	for key: String in _tree_items():
		if key.begins_with("body:") or key.begins_with("map:"): _tree_items()[key].collapsed = false

func _run() -> void:
	if DisplayServer.get_name() != "headless":
		root.size = Vector2i(1920, 1080)
		DisplayServer.window_set_size(Vector2i(1920, 1080))
	owner = CAMPAIGN.new()
	travel_owner = TRAVEL.new()
	_check(owner.configure().get("ok", false) and travel_owner.configure("ship").get("ok", false), "echte Kampagne und Reise konfiguriert")
	view = STAR.new()
	root.add_child(view)
	view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	view.configure(_provider, func(_op: String, _payload: Dictionary = {}) -> Dictionary: return {"ok":true})
	view.set_process(false)
	# 1) Kampagnenbeginn
	_expect_owner_hidden(true, "Beginn")
	await _refresh()
	_expect_on_map(false, "Beginn")
	_expand_planet()
	await _capture("beginn")
	# 2) Auftraege 1 bis 4 fertig: der Notruf-Auftrag ist annehmbar, aber noch nicht angenommen.
	_finish_job("satellite_recovery")
	_finish_job("outpost_recovery")
	_check(bool(_command("claim_recruit", {"kind":"outpost"}, {"runtime_authorized":true}).get("ok", false)) and bool(_command("load_crate", {}, {"runtime_authorized":true}).get("ok", false)), "Person aufgenommen und Kiste geladen")
	_finish_job("benit_delivery")
	_finish_job("outpost_chip_recovery")
	var offer: Dictionary = owner.get_job_availability(true)[JOB]
	_check(bool(offer.visible) and bool(offer.can_accept), "Notruf-Auftrag steht auf der Tafel und ist annehmbar (%s)" % str(offer))
	_expect_owner_hidden(true, "Angeboten")
	await _refresh()
	_expect_on_map(false, "Angeboten")
	_expand_planet()
	await _refresh()
	await _capture("angeboten")
	# 3) Angenommen: der Ort ist da und waehlbar.
	_check(bool(_command("accept_job", {"job_id":JOB}).get("ok", false)), "Notruf-Auftrag angenommen")
	_expect_owner_hidden(false, "Angenommen")
	await _refresh()
	_expect_on_map(true, "Angenommen")
	var row: TreeItem = _tree_items().get("location:" + PLACE)
	_check(row != null and bool(Dictionary(row.get_metadata(0)).get("can_select_destination", false)), "Angenommen: Baumzeile Notruf ist als Ziel waehlbar")
	_check(bool(_command("select_destination", {"location_id":PLACE, "job_id":JOB}).get("ok", false)), "Angenommen: Zielwahl Notruf gelingt")
	await _refresh()
	_expand_planet()
	await _refresh()
	await _capture("angenommen")
	# 4) Freies Spiel (keine Kampagnenreihenfolge) bleibt unveraendert: dort gibt es keine Auftragskette.
	var free := CAMPAIGN.new()
	_check(free.configure({}, {}, false).get("ok", false) and bool(free.validate_location_visit(PLACE).get("ok", false)), "Freies Spiel: Notruf-Ort unveraendert anfliegbar")
	view.queue_free()
	await process_frame
	print("NOTRUF_ORT_SICHTBARKEIT passed=%d failed=%d" % [passed, failed])
	quit(1 if failed else 0)

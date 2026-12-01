extends "res://scripts/tests/campaign_first_sortie_player_path_probe.gd"
## Aufnahmeprobe UI-Runde 0 (nur Beobachtung): nimmt die heutige Oberflaeche in 1920x1080 und 1280x720 auf.
## Menue -> Basis (Leiste zu/auf, Smart Mobile, Trupp, Personal, Flugdeck) -> Start -> Sternkarte (Mondorbit) -> OM-Karte (Planetenorbit)
## -> Einsatz (gewaehlter Trupp, Schiffskarte mit Details, Esc-Menue) -> Nachbesprechung (Fixture-Daten, echter Bildschirm).
## Start (Fenster, nicht kopflos), APPDATA auf einen Wegwerf-Ordner umbiegen:
##   godot.exe --path . -s res://scripts/tests/ui_runde0_capture_probe.gd
## Umgebungsvariable SB_UI_OUT = Zielordner der PNG (Vorgabe C:/dev/SternenBuergerchen-builds/oberflaeche-2026-11-29/runde_0).
## Umgebungsvariable SB_UI_PHASE = "menu_base" (nur Menue und Basis) | "o5b" (nur die drei Basis-Zustaende nach E1, Dateien
## o5b_e1a/o5b_e1b/o5b_angenommen_<breite>.png, ohne Hauptmenue) | "o6" (Smart Mobile mit den neuen Auftragskarten:
## o6_offen/o6_angenommen/o6_laufend_<breite>.png, ohne Hauptmenue) | "o7" (Leute und Material: o7_leer/o7_person/o7_lager/
## o7_ziehen/o7_blatt_<breite>.png, ohne Hauptmenue) | "o10" (Einsatz: Start, Landung, dann die Zustaende aus
## _o10_shots, ohne Hauptmenue und Basisbilder) | "all" (Vorgabe).
const SIZES: Array[Vector2i] = [Vector2i(1920, 1080), Vector2i(1280, 720)]
const DEFAULT_OUT := "C:/dev/SternenBuergerchen-builds/oberflaeche-2026-11-29/runde_0"
const BAD_SHOTS_PREFIX := "UI_SHOT"
var _out_dir := DEFAULT_OUT
var _shot_count := 0
var _shot_bad := 0
var _missing: Array[String] = []

func _shoot(number: int, shot_name: String) -> void:
	Input.warp_mouse(Vector2(2, 2))
	for size: Vector2i in SIZES:
		root.size = size
		for i in 10: await process_frame
		await create_timer(0.35, true, false, true).timeout
		await RenderingServer.frame_post_draw
		var image: Image = root.get_texture().get_image()
		print("UI_SCALE mode=%d aspect=%d content=%s size=%s visible=%s" % [root.content_scale_mode, root.content_scale_aspect, str(root.content_scale_size), str(root.size), str(root.get_visible_rect().size)])
		var path := "%s/%02d_%s_%d.png" % [_out_dir, number, shot_name, size.x]
		var ok := image != null and not image.is_empty() and image.get_width() == size.x and image.get_height() == size.y
		var varied := false
		if image != null and not image.is_empty():
			var first := image.get_pixel(0, 0)
			for y in range(0, image.get_height(), maxi(1, image.get_height() / 24)):
				for x in range(0, image.get_width(), maxi(1, image.get_width() / 24)):
					if not image.get_pixel(x, y).is_equal_approx(first): varied = true
			image.save_png(path)
		_shot_count += 1
		if not (ok and varied): _shot_bad += 1
		print("%s %s size_ok=%s varied=%s image=%s" % [BAD_SHOTS_PREFIX, path.get_file(), ok, varied, "%dx%d" % [image.get_width(), image.get_height()] if image != null else "-"])
	root.size = SIZES[0]
	for i in 6: await process_frame

## Wie _shoot, aber Dateiname ohne Nummer: <name>_<breite>.png (Paket O5b).
func _shoot_named(shot_name: String, prepare: Callable = Callable()) -> void:
	for size: Vector2i in SIZES:
		root.size = size
		if prepare.is_valid(): prepare.call()
		# Maus auf eine neutrale Stelle: leere Mitte der Kopfzeile (kein Knopf, kein Tooltip, kein Ueberfahr-Schild der Karte).
		Input.warp_mouse(Vector2(size.x * 0.45, 16))
		for i in 10: await process_frame
		await create_timer(0.35, true, false, true).timeout
		await RenderingServer.frame_post_draw
		var image: Image = root.get_texture().get_image()
		var path := "%s/%s_%d.png" % [_out_dir, shot_name, size.x]
		var ok := image != null and not image.is_empty() and image.get_width() == size.x and image.get_height() == size.y
		if ok: image.save_png(path)
		_shot_count += 1
		if not ok: _shot_bad += 1
		print("%s %s size_ok=%s" % [BAD_SHOTS_PREFIX, path.get_file(), ok])
	root.size = SIZES[0]
	for i in 6: await process_frame

## SB_UI_PHASE=o5b: die drei Zustaende des Entwurfs E1 im echten Spiel. E1a Leiste zu, nichts gewaehlt; E1b Leiste auf,
## Smart Mobile offen, Person gewaehlt; "angenommen" wie E1b mit angenommenem Kampagnenauftrag.
func _o5b_shots() -> void:
	var presenter: Control = _screen.get("_operations_presenter")
	if presenter == null:
		_missing_shot("o5b", "kein _operations_presenter")
		return
	var base: Control = presenter.get("_base")
	await _nav("base")
	base.call("clear_world_selection")
	presenter.call("set_nav_collapsed", true)
	for i in 12: await process_frame
	await _shoot_named("o5b_e1a")
	presenter.call("set_nav_collapsed", false)
	base.call("_select_person", "campaign_leader")
	await _nav("jobs")
	var board: Control = presenter.get("_job_board")
	board.set("_job_id", "satellite_recovery")
	board.set("_details_expanded", true)
	board.call("refresh")
	for i in 12: await process_frame
	await _shoot_named("o5b_e1b")
	var accepted: Dictionary = _screen.call("request_operation", "accept_job", {"job_id": "satellite_recovery"})
	print("UI_ACCEPT_JOB ", var_to_str(accepted).replace("\n", " "))
	await _nav("jobs")
	board.set("_signature", "")
	board.call("refresh")
	for i in 12: await process_frame
	await _shoot_named("o5b_angenommen")
	await _nav("base")

## SB_UI_PHASE=o6: Smart Mobile im Rahmen (E1b) mit den neuen Auftragskarten. o6_offen = Kampagnenauftrag nicht angenommen;
## o6_angenommen = Kampagnenauftrag angenommen; o6_laufend = zusaetzlich der Kopfgeld-Dauerauftrag angenommen (LAEUFT GERADE mit
## "Abgeben", darunter die Dauerauftraege, darunter ein gesperrter mit Sperrgrund). Dateien o6_<zustand>_<breite>.png.
func _o6_shots() -> void:
	var presenter: Control = _screen.get("_operations_presenter")
	if presenter == null:
		_missing_shot("o6", "kein _operations_presenter")
		return
	var base: Control = presenter.get("_base")
	await _nav("base")
	presenter.call("set_nav_collapsed", false)
	base.call("_select_person", "campaign_leader")
	await _nav("jobs")
	var board: Control = presenter.get("_job_board")
	board.set("_job_id", "satellite_recovery")
	board.set("_details_expanded", true)
	board.call("refresh")
	for i in 12: await process_frame
	await _shoot_named("o6_offen")
	var accepted: Dictionary = _screen.call("request_operation", "accept_job", {"job_id": "satellite_recovery"})
	print("UI_ACCEPT_JOB ", var_to_str(accepted).replace("\n", " "))
	await _nav("jobs")
	board.set("_signature", "")
	board.call("refresh")
	for i in 12: await process_frame
	await _shoot_named("o6_angenommen")
	var bounty: Dictionary = _screen.call("request_operation", "standing_accept", {"order_id": "bounty:rebels"})
	print("UI_ACCEPT_BOUNTY ", var_to_str(bounty).replace("\n", " "))
	await _nav("jobs")
	board.set("_signature", "")
	board.call("refresh")
	for i in 12: await process_frame
	await _shoot_named("o6_laufend")
	await _nav("base")

## SB_UI_PHASE=d3 (Paket D3): Erfolgsfenster nach Abschluss von Mission 1. Testaufbau ueber den Regelweg: Auftrag annehmen, Abflug binden und
## aktivieren, geborgenen Chip ins Basislager legen, Datenterminal oeffnen, Hochladen druecken. Dateien d3_terminal / d3_erfolg / d3_nach_weiter_<breite>.png.
func _d3_shots() -> void:
	var contract: GDScript = load("res://scripts/mission/singleplayer_campaign_command_contract.gd")
	var campaign: RefCounted = _runtime.get("_campaign")
	var presenter: Control = _screen.get("_operations_presenter")
	_check(bool(_screen.call("request_operation", "accept_job", {"job_id": "satellite_recovery"}).get("ok", false)), "D3: Mission 1 angenommen")
	var departure := {"craft_id": _craft_id, "origin_location_id": "homebase", "destination_location_id": "satellite_crash", "landing_pad_id": "homebase_pad_01", "job_id": "satellite_recovery"}
	campaign.apply_command(contract.build_command("bind_departure", departure, "d3:bind"), {"departure_authorized": true})
	campaign.apply_command(contract.build_command("activate_job", {"job_id": "satellite_recovery", "craft_id": _craft_id}, "d3:activate"), {"departure_authorized": true})
	var grant: Dictionary = _runtime.call("_commit", "singleplayer_supply", "campaign_cargo", {"container_id": "base:homebase", "item_id": "satellite_chip", "amount": 1}, "d3:chip", {"campaign_authorized": true})
	_check(bool(grant.get("ok", false)), "D3: Chip im Basislager")
	await _nav("base")
	presenter.call("_open_base_management", "data")
	for i in 20: await process_frame
	await create_timer(0.6, true, false, true).timeout
	await _shoot_named("d3_terminal")
	var services: Node = presenter.get("_services_view")
	var upload: Button = services.get("_campaign_buttons").campaign_upload.button
	_check(upload.is_visible_in_tree() and not upload.disabled, "D3: Hochladen bereit")
	upload.pressed.emit()
	for i in 20: await process_frame
	var window: CanvasLayer = _runtime.call("get_job_success_window")
	_check(window != null and bool(window.call("is_open")), "D3: Erfolgsfenster offen")
	print("D3_WINDOW ", var_to_str(window.call("get_snapshot") if window != null else {}).replace("\n", " "))
	await _shoot_named("d3_erfolg")
	if window != null: window.call("close")
	for i in 12: await process_frame
	await _shoot_named("d3_nach_weiter")

## SB_UI_PHASE=o11 (Paket O11): Kopfzeile, Kasse (Klick auf die Credits), Terminleiste (Klick auf die Uhr), Einsatzbericht (fertig aufgebaut).
## Dateien o11_kopfzeile / o11_kasse / o11_termine / o11_bericht_<breite>.png. Vorher-Stand: Kasse und Termine gibt es noch nicht (UI_MISSING).
func _o11_shots() -> void:
	var presenter: Control = _screen.get("_operations_presenter")
	if presenter == null:
		_missing_shot("o11", "kein _operations_presenter")
		return
	await _nav("base")
	presenter.call("set_nav_collapsed", false)
	var header: Control = presenter.get("_shell_header")
	for i in 12: await process_frame
	await _shoot_named("o11_kopfzeile")
	if header != null and header.has_method("open_cash"):
		header.call("open_cash")
		for i in 20: await process_frame
		await _shoot_named("o11_kasse")
		header.call("close_popover")
		header.call("open_calendar")
		for i in 20: await process_frame
		await _shoot_named("o11_termine")
		header.call("close_popover")
	else:
		_missing_shot("o11 Kasse/Termine", "Kopfzeile ohne open_cash (Stand vorher)")
	var debrief: Node = _flow.call("_get_debrief_screen")
	if debrief == null:
		_missing_shot("o11 Bericht", "kein Debrief-Bildschirm")
		return
	var fixtures: Object = load("res://scripts/tests/ui_native_r3_debrief_verifier.gd")
	var fixture: Dictionary = Dictionary(fixtures.call("build_fixture", "rich"))
	# Nur Aufnahme-Testaufbau: plausible Namen und Messwerte statt "Person 00" / "Protokollwert 00".
	var crew_names: Array[String] = ["Anja Voss", "Tomas Ibarra", "Mira Kell", "Jonas Brandt", "Lea Winter", "Karim Aziz", "Nora Falk", "Ben Okafor", "Ida Lund", "Paul Reyes", "Sana Iqbal", "Theo Marsh"]
	var crew_index := 0
	for member: Variant in Array(fixture.get("team_states", [])):
		if typeof(member) == TYPE_DICTIONARY:
			(member as Dictionary)["display_name"] = crew_names[crew_index % crew_names.size()]
			crew_index += 1
	var metric_names: Array[String] = ["Schüsse gesamt", "Treffer", "Eigenbeschuss", "Unterdrückung", "Verwundete", "Ausgeflogen", "Kontakte gemeldet", "Magazine verbraucht"]
	var aar_block: Dictionary = Dictionary(fixture.get("mini_aar_debrief", {}))
	var metric_index := 0
	for metric: Variant in Array(aar_block.get("rows", [])):
		if typeof(metric) == TYPE_DICTIONARY:
			(metric as Dictionary)["label"] = metric_names[metric_index % metric_names.size()]
			metric_index += 1
	debrief.call("set_mission_result", fixture)
	_flow.call("_show_debrief")
	for i in 20: await process_frame
	await create_timer(1.5, true, false, true).timeout
	await _shoot_named("o11_bericht")

## SB_UI_PHASE=o7: Leute und Material (Paket O7) im Rahmen. o7_leer = Streifen ueber "Trupp" offen, niemand gewaehlt;
## o7_person = Person gewaehlt; o7_lager = ueber den Leisteneintrag "Lager" geoeffnet; o7_ziehen = ein Gegenstand aus dem
## Basislager ist angehoben und steht ueber einem gueltigen Fach (per Code: force_drag + Mausbewegung); o7_blatt = Charakterblatt
## (Befehl "details" wie der Doppelklick). Dateien o7_<zustand>_<breite>.png.
func _o7_shots() -> void:
	var presenter: Control = _screen.get("_operations_presenter")
	if presenter == null:
		_missing_shot("o7", "kein _operations_presenter")
		return
	var base: Control = presenter.get("_base")
	await _nav("base")
	base.call("clear_world_selection")
	presenter.call("set_nav_collapsed", false)
	presenter.call("_on_rail_entry", "squad")
	for i in 12: await process_frame
	_screen.set("_focused_unit_id", "")
	presenter.call("refresh")
	for i in 12: await process_frame
	await _shoot_named("o7_leer")
	print("UI_FOCUS_UNIT ", var_to_str(_screen.call("request_operation", "focus_unit", {"unit_id": "campaign_leader"})).replace("\n", " "))
	for i in 12: await process_frame
	await _shoot_named("o7_person")
	await _nav("base")
	presenter.call("_on_rail_entry", "inventory")
	_screen.call("request_operation", "focus_unit", {"unit_id": "campaign_leader"})
	for i in 12: await process_frame
	await create_timer(0.5, true, false, true).timeout
	await _shoot_named("o7_lager")
	var source: Control = _o7_drag_source(presenter)
	var target: Control = presenter.find_child("InventorySlot_weapon_2", true, false) as Control
	if source == null or target == null:
		_missing_shot("o7_ziehen", "keine Quelle im Basislager (%s) oder kein Fach InventorySlot_weapon_2 (%s)" % [source != null, target != null])
	else:
		await _shoot_dragging("o7_ziehen", source, target)
		# Korrektur 1: dieselbe Kachel ueber dem Ruestungsfach (passt nicht -> RED).
		var invalid: Control = presenter.find_child("InventorySlot_armor", true, false) as Control
		source = _o7_drag_source(presenter)
		if invalid != null and source != null:
			await _shoot_dragging("o7_ziehen_ungueltig", source, invalid)
	# Korrektur 1: Testaufbau Verwundung (nur im Profil dieser Aufnahme, kein Spielcode): Abschnitt VERWUNDUNG mit Restzeit im Bild.
	var profile: Variant = Dictionary(_screen.get("_profiles_by_id")).get("campaign_leader")
	if profile != null:
		profile.availability_status = "wounded"
		profile.recovery_state = {"state": "wounded", "severity": "medium", "seconds_total": 900.0, "seconds_remaining": 512.0, "source": "campaign_casualty"}
	print("UI_DETAILS ", var_to_str(_screen.call("request_operation", "details", {"unit_id": "campaign_leader"})).replace("\n", " "))
	for i in 12: await process_frame
	await create_timer(0.5, true, false, true).timeout
	await _shoot_named("o7_blatt")
	_screen.call("_on_close_sheet_button_pressed")
	await _nav("base")

## SB_UI_PHASE=o8 (Paket O8): Flugdeck. o8_flugdeck = Flugdeck offen, Schiff gewaehlt; o8_ziehen = eine Person aus der Liste ist angehoben
## und steht ueber einem freien Passagierplatz (freie Plaetze pulsieren); o8_voll = Schiff voll besetzt (Lampen). Dateien o8_<zustand>_<breite>.png.
func _o8_shots() -> void:
	var presenter: Control = _screen.get("_operations_presenter")
	if presenter == null:
		_missing_shot("o8", "kein _operations_presenter")
		return
	await _nav("mission")
	presenter.call("set_nav_collapsed", false)
	# Ohne Auswahl aufnehmen (kein Amber an Trupp oder Person): die Auswahl der Vorbereitung wird zurueckgenommen.
	_screen.set("_focused_unit_id", "")
	_screen.set("_focused_fireteam_id", "")
	presenter.call("refresh")
	for i in 12: await process_frame
	await _shoot_named("o8_flugdeck")
	var detail: Control = presenter.find_child("ShipDetail", true, false) as Control
	# Fuer das Ziehen soll eine Person noch NICHT an Bord sein: im Testcode wird der Trupp vorher abgesetzt (echter Befehl unboard).
	var before: Dictionary = _screen.call("get_operations_snapshot")
	var before_craft: Dictionary = Dictionary(before.get("selected_craft", {}))
	for team_id: Variant in Array(before_craft.get("payload_fireteam_ids", [])):
		print("UI_O8_UNBOARD ", var_to_str(_screen.call("request_operation", "unboard", {"fireteam_id": String(team_id), "craft_id": String(before_craft.get("id", ""))})).replace("\n", " "))
	for i in 20: await process_frame
	_screen.set("_focused_unit_id", "")
	_screen.set("_focused_fireteam_id", "")
	presenter.call("refresh")
	for i in 12: await process_frame
	var source: Control = _o8_person_source(presenter, detail)
	var target: Control = null
	if detail != null:
		for slot: Node in detail.find_children("TroopSlot_*", "", true, false):
			var hatch: Control = slot.find_child("Hatch", true, false) as Control
			if (slot as Control).is_visible_in_tree() and hatch != null and hatch.visible:
				target = slot as Control
				break
	if source == null or target == null:
		_missing_shot("o8_ziehen", "keine Person in der Liste (%s) oder kein freier Passagierplatz (%s)" % [source != null, target != null])
	else:
		await _shoot_dragging("o8_ziehen", source, target, true)
	# Voll besetzt: Das Testspiel hat nur zwei Leute. Nur fuer diese Aufnahme bekommt der Baustein ein Schiff mit Turmschuetze und
	# sechs Passagieren und drei gruenen Lampen (Testaufbau, kein Spielzustand; das naechste Auffrischen stellt den echten Stand wieder her).
	var snapshot: Dictionary = _screen.call("get_operations_snapshot")
	var full: Dictionary = Dictionary(snapshot.get("selected_craft", {})).duplicate(true)
	var roster: Array = Array(snapshot.get("roster", []))
	var lamps_ready: Array = [{"id": "fuel", "state": "ready", "reason": "60 / 60", "tip": "Sprit: Tank voll: 60 / 60"}, {"id": "crew", "state": "ready", "reason": "Pilot an Bord", "tip": "Besatzung: Pilot und Trupp an Bord"}, {"id": "launch", "state": "ready", "reason": "frei", "tip": "Abflug: bereit"}]
	var lamps_blocked: Array = [{"id": "fuel", "state": "missing", "reason": "45 / 60", "tip": "Sprit: Tank nicht voll: 45 / 60"}, {"id": "crew", "state": "ready", "reason": "Pilot an Bord", "tip": "Besatzung: Pilot und Trupp an Bord"}, {"id": "launch", "state": "blocked", "reason": "gesperrt: Satellitenauftrag im Mobilgerät annehmen", "tip": "Abflug: Satellitenauftrag im Mobilgerät annehmen"}]
	# Auffrischen anhalten, sonst ueberschreibt der Takt des Flugdecks den Testaufbau.
	presenter.set_process(false)
	# Testaufbau: bereit = Abheben moeglich (der Knopf wird AMBER); nur im Testcode, nicht im Spielzustand.
	var start_button: Button = presenter.get("_start")
	start_button.disabled = false
	start_button.text = "Abheben\nMondorbit"
	(presenter.get("_launch_reason") as Label).visible = true
	(presenter.get("_launch_reason") as Label).text = "Bereit zum Abheben in den Mondorbit."
	start_button.tooltip_text = "Bereit zum Abheben in den Mondorbit."
	if detail != null:
		detail.call("update_craft", _o8_fixture(full, roster, 7, lamps_ready), {})
	for i in 20: await process_frame
	await create_timer(1.0, true, false, true).timeout
	await _shoot_named("o8_voll")
	# Gesperrt: rotes Kreuz an "Abflug", halbe Lampe beim Sprit, Abheben gedimmt (Testaufbau nur im Baustein).
	start_button.disabled = true
	start_button.text = "Abheben\nSatellitenauftrag im Mobilgerät annehmen"  # wie _update_flight: der Grund steht im Knopf
	(presenter.get("_launch_reason") as Label).visible = false
	if detail != null:
		detail.call("update_craft", _o8_fixture(full, roster, 7, lamps_blocked), {})
	for i in 20: await process_frame
	await _shoot_named("o8_gesperrt")
	# Einrasten: ein Platz der oberen Reihe wird neu besetzt; Bild drei Takte danach (Platz federt noch, Amber-Rand mit Haken verblasst).
	root.size = SIZES[0]
	start_button.disabled = false
	start_button.text = "Abheben\nMondorbit"
	(presenter.get("_launch_reason") as Label).visible = true
	if detail != null:
		detail.call("update_craft", _o8_fixture(full, roster, 7, lamps_ready, 1), {})
	for i in 20: await process_frame
	await create_timer(0.5, true, false, true).timeout
	# Vorher: der Platz ist noch frei (gestrichelter LINE-Rand).
	await RenderingServer.frame_post_draw
	var before_image: Image = root.get_texture().get_image()
	if before_image != null and not before_image.is_empty():
		before_image.save_png("%s/o8_einrasten_vorher_%d.png" % [_out_dir, SIZES[0].x])
		_shot_count += 1
		print("%s o8_einrasten_vorher_%d.png size_ok=true" % [BAD_SHOTS_PREFIX, SIZES[0].x])
	if detail != null:
		detail.call("update_craft", _o8_fixture(full, roster, 7, lamps_ready), {})
	for i in 3: await process_frame
	await RenderingServer.frame_post_draw
	var snap_image: Image = root.get_texture().get_image()
	if snap_image != null and not snap_image.is_empty():
		snap_image.save_png("%s/o8_einrasten_%d.png" % [_out_dir, SIZES[0].x])
		_shot_count += 1
		print("%s o8_einrasten_%d.png size_ok=true" % [BAD_SHOTS_PREFIX, SIZES[0].x])
	else:
		_shot_bad += 1
	presenter.set_process(true)
	await _nav("base")

## Testaufbau fuer die Aufnahme: das gewaehlte Schiff mit Turmschuetze und `count - 1` Passagieren (Namen frei, Portraets aus der Liste).
func _o8_fixture(selected: Dictionary, roster: Array, count: int, lamps: Array, skip: int = -1) -> Dictionary:
	var crafted: Dictionary = selected.duplicate(true)
	var crew_names: Array = ["Mira Kell", "Jonas Brandt", "Lea Winter", "Karim Aziz", "Nora Falk", "Ben Okafor", "Ida Lund"]
	var ids: Array = []
	var names: Array = []
	var teams: Array = []
	var units: Array = []
	var aboard: Array = []
	for i in mini(count, crew_names.size()):
		if i == skip:
			continue
		ids.append("fx_%d" % i)
		names.append(crew_names[i])
		teams.append("ft_a" if i < 4 else "ft_b")
		var unit: Dictionary = {"status": "An Bord"}
		if not roster.is_empty():
			var source_unit: Dictionary = Dictionary(roster[i % roster.size()])
			unit["portrait_id"] = source_unit.get("portrait_id", "")
			unit["portrait_path"] = source_unit.get("portrait_path", "")
		units.append(unit)
		aboard.append(true)
	crafted["payload_names"] = names
	crafted["payload_unit_ids"] = ids
	crafted["seat_team_ids"] = teams
	crafted["seat_units"] = units
	crafted["payload_aboard"] = aboard
	crafted["gunner_id"] = "fx_0"
	crafted["lamps"] = lamps
	# Pilotkarte mit Portraet und Rolle wie im echten Zustand (der Schnappschuss liefert die Person ueber die Liste).
	for roster_unit: Variant in roster:
		if String(Dictionary(roster_unit).get("id", "")) == String(selected.get("pilot_id", "?")):
			crafted["pilot_unit"] = Dictionary(roster_unit)
	return crafted

## Erste ziehbare Person (Zieh-Daten "homebase_unit_card") ausserhalb des Schiffsdetails.
func _o8_person_source(presenter: Control, detail: Control) -> Control:
	var stack: Array[Node] = [presenter]
	while not stack.is_empty():
		var node: Node = stack.pop_front()
		if node is Control and (node as Control).is_visible_in_tree() and "drag_payload" in node and (detail == null or not detail.is_ancestor_of(node)):
			var payload: Dictionary = Dictionary(node.get("drag_payload"))
			if String(payload.get("type", "")) == "homebase_unit_card" and not String(payload.get("unit_id", "")).is_empty():
				return node as Control
		stack.append_array(node.get_children())
	return null

## Erste ziehbare Kachel im Basislager (Zieh-Daten "inventory_item").
func _o7_drag_source(presenter: Control) -> Control:
	var box: Node = presenter.find_child("Inventory_base_homebase", true, false)
	if box == null:
		return null
	var pistol: Control = box.find_child("StorageTile_pistol", true, false) as Control
	if pistol != null and pistol.is_visible_in_tree():
		return pistol
	var stack: Array[Node] = [box]
	while not stack.is_empty():
		var node: Node = stack.pop_front()
		if node != box and node is Control and (node as Control).is_visible_in_tree() and "drag_payload" in node and not Dictionary(node.get("drag_payload")).is_empty():
			return node as Control
		stack.append_array(node.get_children())
	return null

## Aufnahme waehrend eines Ziehvorgangs: Quelle anheben (wie beim echten Ziehen), Maus ueber das Ziel, Bild; danach ins Leere loslassen.
func _shoot_dragging(shot_name: String, source: Control, target: Control, pointer_center: bool = false) -> void:
	var payload: Dictionary = Dictionary(source.get("drag_payload")).duplicate(true)
	if source.has_method("begin_drag"):
		source.call("begin_drag")
	else:
		var preview := Label.new()
		preview.text = String(payload.get("label", payload.get("item_id", "")))
		source.force_drag(payload, preview)
	for size: Vector2i in SIZES:
		root.size = size
		for i in 10: await process_frame
		# Korrektur 4: Zeiger am linken Fachrand innen, mittig: die Karte steht links daneben (nicht auf Figur oder Kopfzeile).
		var r: Rect2 = target.get_global_rect()
		var point: Vector2 = root.get_final_transform() * (r.get_center() if pointer_center else Vector2(r.position.x + 4.0, r.get_center().y))
		_move_mouse(point)
		for i in 4: await process_frame
		_move_mouse(point + Vector2(1, 1))
		await create_timer(0.35, true, false, true).timeout
		await RenderingServer.frame_post_draw
		var image: Image = root.get_texture().get_image()
		var path := "%s/%s_%d.png" % [_out_dir, shot_name, size.x]
		var ok := image != null and not image.is_empty() and image.get_width() == size.x and image.get_height() == size.y
		if ok: image.save_png(path)
		_shot_count += 1
		if not ok: _shot_bad += 1
		print("%s %s size_ok=%s dragging=%s" % [BAD_SHOTS_PREFIX, path.get_file(), ok, root.gui_is_dragging()])
	root.size = SIZES[0]
	for i in 6: await process_frame
	# Ins Leere loslassen (leere Mitte der Kopfzeile): erst die Maus dorthin, dann loslassen.
	var neutral := Vector2(SIZES[0].x * 0.45, 16)
	_move_mouse(neutral)
	for i in 4: await process_frame
	var release := InputEventMouseButton.new()
	release.button_index = MOUSE_BUTTON_LEFT
	release.pressed = false
	release.position = neutral
	release.global_position = neutral
	Input.parse_input_event(release)
	for i in 30: await process_frame

func _move_mouse(point: Vector2) -> void:
	Input.warp_mouse(point)
	var motion := InputEventMouseMotion.new()
	motion.position = point
	motion.global_position = point
	Input.parse_input_event(motion)

# ------------------------------------------------------------------ SB_UI_PHASE=o10 (Pakete O5d und O10, Einsatz)
## Abgegrenzter Block, nur fuer diese Phase. Dateien o10_<zustand>_<breite>.png:
## ohne_auswahl, trupp_gewaehlt (Band offen), befehl (Zielmarke und Weglinie), randpfeil (Kamera weg vom Trupp),
## meldung_gefahr (je eine Meldung Info/Wichtig/Gefahr im Protokoll), verwundet (eine Person liegt, Verblutungsring).
## Testaufbau nur hier: Meldungen werden ins vorhandene Protokoll gegeben, die Verwundung per apply_damage gesetzt und
## die Liegezeit im Treiber auf 150 s zurueckgestellt (sonst waere der Ring voll und nichts zu sehen).
func _o10_shots() -> void:
	var mission: Node = _flow.get("_active_mission")
	var controller: Node = mission.get_node("TacticalController")
	var view: Node = mission.get_node("Primary3DView")
	await create_timer(1.0, true, false, true).timeout
	controller.call("_set_selected_fireteams", PackedStringArray(), false)
	for i in 20: await process_frame
	await _shoot_named("o10_ohne_auswahl")
	# Testaufbau (nur Aufnahme): jede Person mit Waffe bekommt 3 Reservemagazine in ihren Behälter (Kampagnen-Vorrat), damit die
	# Magazinpunkte als Reihe (1 geladen + 3) zu sehen sind.
	_o10_give_magazines(controller, 3)
	controller.call("_set_selected_fireteams", PackedStringArray([_team_id]), false)
	for i in 10: await process_frame
	# Eine Person wählen: Amber-Rand am Bild (Auswahl je Person).
	var leader_id := "campaign_leader"
	if not _crew_ids.is_empty(): leader_id = _crew_ids[0]
	print("UI_O10_SELECT_PERSON ", leader_id, " ", controller.call("select_single_unit", leader_id))
	for i in 20: await process_frame
	await _shoot_named("o10_trupp_gewaehlt")
	controller.call("_set_selected_fireteams", PackedStringArray([_team_id]), false)
	for i in 6: await process_frame
	var anchor: Node2D = controller.call("_get_selection_anchor_for_fireteam", _team_id) as Node2D
	if anchor != null:
		# Runde 3: Ziel auf freier Fläche links unterhalb des Landefelds (vorher lag es auf dem Schiff).
		var ordered: bool = bool(controller.call("issue_right_click_command_for_test", anchor.global_position + Vector2(-360.0, 220.0), "move"))
		print("UI_O10_ORDER ", ordered)
		for i in 20: await process_frame
		var shell: Node = mission.find_child("MissionShellHud", true, false)
		if shell != null: print("UI_O10_PATH ", var_to_str(shell.call("situation_snapshot")).replace("\n", " "), " anchor=", anchor.global_position)
		await _shoot_named("o10_befehl")
		# Runde 4: Kamera nach links unten, damit Trupp und Ziel oben rechts außerhalb der Sicht liegen (Pfeile am oberen/rechten Rand).
		# Runde 5: Kamera nach rechts oben, damit Trupp und Ziel links/unten außerhalb liegen (Pfeile am linken/unteren Rand).
		view.call("focus_world_position", anchor.global_position + Vector2(1700.0, -900.0))
		for i in 20: await process_frame
		if shell != null: print("UI_O10_ARROWS ", var_to_str(shell.call("situation_snapshot")).replace("\n", " "))
		await _shoot_named("o10_randpfeil")
		view.call("focus_world_position", anchor.global_position)
		for i in 10: await process_frame
	else:
		_missing_shot("o10 befehl", "kein Anker fuer den Trupp")
	var log_model: Object = controller.get("_tactical_event_log")
	if log_model == null:
		controller.call("_ensure_tactical_event_log")
		log_model = controller.get("_tactical_event_log")
	if log_model != null:
		var now := Time.get_ticks_msec()
		var events: Array = [
			{"event_id": "o10_info", "event_type": "phase_completed", "priority": 50, "short_text": "Abschnitt erreicht", "fireteam_id": _team_id, "created_msec": now},
			{"event_id": "o10_wichtig", "event_type": "needs_orders", "priority": 80, "short_text": "Trupp wartet auf Befehle", "fireteam_id": _team_id, "created_msec": now + 1},
			{"event_id": "o10_gefahr", "event_type": "contact_report", "priority": 100, "short_text": "Feindkontakt Nordost · unter Beschuss", "fireteam_id": _team_id, "created_msec": now + 2},
		]
		log_model.call("ingest_events", events)
		controller.call("_update_ui")
		for i in 20: await process_frame
		await _shoot_named("o10_meldung_gefahr")
	else:
		_missing_shot("o10 meldung", "kein Protokoll")
	var driver: Node = controller.call("_get_combat_loop_driver")
	var wounded: Node = null
	for unit in Array(controller.call("_get_fireteam_units", _team_id, true)):
		if unit != null and unit.has_method("apply_damage"):
			wounded = unit
	if wounded != null and driver != null:
		var unit_id := String(wounded.call("get_unit_id"))
		wounded.call("apply_damage", int(wounded.call("get_health")) + 5, {})
		for i in 30: await process_frame
		var starts: Dictionary = driver.get("_down_state_started_tick_by_unit_id")
		if starts != null and starts.has(unit_id):
			starts[unit_id] = int(driver.call("get_game_tick")) - 150 * 60
		print("UI_O10_WOUNDED ", unit_id, " state=", wounded.call("get_vital_state"), " down_s=", driver.call("get_unit_down_seconds", unit_id))
		controller.call("_set_selected_fireteams", PackedStringArray([_team_id]), false)
		for i in 20: await process_frame
		await _shoot_named("o10_verwundet")
	else:
		_missing_shot("o10 verwundet", "keine Einheit oder kein Treiber")

# ------------------------------------------------------------------ SB_UI_PHASE=b1d4 (B1 Zoom/Kamera, D4 Sprechblasen, Einsatz)
## Abgegrenzter Block, nur fuer diese Phase. Dateien b1d4_<zustand>_<breite>.png: start (Einpass-Blick des Einsatzstarts), zoom_max (weitester
## Zoom, Karte vollstaendig geladen), blase_truppkarte (Bestaetigung rechts neben der Truppkarte), schiff_anflug / schiff_rueckkehr
## (Schiffsmeldungen neben der Schiffskarte). Testaufbau nur hier: die Meldungen werden ueber die Beobachtungsfunktion des Controllers
## vorgegeben, die Kartenbeobachtung ruht dabei.
func _b1d4_wait_terrain(view: Node, max_seconds: float) -> float:
	var started := Time.get_ticks_msec()
	while float(Time.get_ticks_msec() - started) / 1000.0 < max_seconds:
		await process_frame
		if Array(view.get("_regional_pending_chunks")).is_empty() and not bool(view.get("_visual_streaming_refresh_queued")):
			break
	for i in 20: await process_frame
	return float(Time.get_ticks_msec() - started) / 1000.0

func _b1d4_shots() -> void:
	var mission: Node = _flow.get("_active_mission")
	var controller: Node = mission.get_node("TacticalController")
	var view: Node = mission.get_node("Primary3DView")
	await create_timer(1.0, true, false, true).timeout
	controller.call("_set_selected_fireteams", PackedStringArray([_team_id]), false)
	for i in 20: await process_frame
	# 1) Einsatzstart: der Einpass-Blick (die Pruefvorlage hat den Blick schon auf die Landezone gesetzt; hier wie beim Start neu eingepasst)
	root.size = SIZES[0]
	var fit: Dictionary = view.call("_apply_start_fit")
	var waited: float = await _b1d4_wait_terrain(view, 60.0)
	print("UI_B1D4_START fit=", fit, " size=", view.call("get_camera_size"), " geladen_nach_s=", waited, " chunks=", Dictionary(view.get("_visual_streaming_active_chunks")).size())
	await _shoot_named("b1d4_start")
	# 2) weitester Zoom
	var center := Vector2(root.size) * 0.5
	for i in 40:
		view.call("zoom_camera_wheel_at_screen_position", -1.0, center)
		await process_frame
	waited = await _b1d4_wait_terrain(view, 120.0)
	print("UI_B1D4_ZOOM size=", view.call("get_camera_size"), " limit=", view.call("get_camera_zoom_limit"), " geladen_nach_s=", waited, " chunks=", Dictionary(view.get("_visual_streaming_active_chunks")).size(), " ausstehend=", Array(view.get("_regional_pending_chunks")).size())
	await _shoot_named("b1d4_zoom_max")
	# zurueck zum Einsatzbild
	view.call("_apply_start_fit")
	await _b1d4_wait_terrain(view, 60.0)
	# 3) Bestaetigung an der Truppkarte
	await _shoot_named("b1d4_blase_truppkarte", func(): _b1d4_trupp_say(controller))
	# 4) Schiffsmeldungen
	controller.set("_ship_speech_next_poll_msec", Time.get_ticks_msec() + 600000)
	await _shoot_named("b1d4_schiff_anflug", func(): _b1d4_ship_say(controller, {"state": "inbound", "progress": 5.0, "airborne": false, "returning": ""}, {"state": "waiting", "progress": 0.0, "airborne": false, "returning": ""}))
	await _shoot_named("b1d4_schiff_rueckkehr", func(): _b1d4_ship_say(controller, {"state": "complete", "progress": 100.0, "airborne": true, "returning": "player"}, {"state": "complete", "progress": 100.0, "airborne": true, "returning": ""}))

func _b1d4_trupp_say(controller: Node) -> void:
	controller.call("_set_selected_fireteams", PackedStringArray([_team_id]), false)
	var recorded: Variant = controller.call("_record_fireteamleader_feedback_for_fireteam", _team_id, "move", "accepted", "accepted")
	controller.call("_refresh_order_visuals")
	print("UI_B1D4_TRUPPBLASE ", var_to_str(recorded).replace("\n", " ").substr(0, 160), " sichtbar=", Array(controller.call("get_fireteamleader_feedback_bubble_snapshot")).size())
	var host := controller.get_node_or_null("../TacticalUI/FireteamMiniPanel/MiniMargin/MiniVBox/MiniCardsScroll/MiniCardsVBox") as Control
	var panel := controller.get_node_or_null("../TacticalUI/FireteamMiniPanel") as Control
	var rects: Array = []
	if host != null:
		for card in host.get_children():
			if card is Control: rects.append([String((card as Control).get_meta("fireteam_id", "")), (card as Control).get_global_rect(), (card as Control).is_visible_in_tree()])
	print("UI_B1D4_TRUPPKARTE anker=", controller.call("_resolve_fireteam_mini_card_bubble_anchor_position", _team_id), " panel=", panel.get_global_rect() if panel != null else "-", " karten=", rects)
	for bubble in Array(controller.call("get_fireteamleader_feedback_bubble_snapshot")):
		print("UI_B1D4_TRUPPBLASE_LAGE hud_anker=", Dictionary(bubble).get("hud_anchor_position", "-"), " avoid=", Dictionary(bubble).get("hud_avoid_rects", []))

func _b1d4_ship_say(controller: Node, now: Dictionary, before: Dictionary) -> void:
	controller.call("_observe_ship_speech", _craft_id, before)
	controller.call("_observe_ship_speech", _craft_id, now)
	controller.call("_layout_card_speech")
	var bubble: Variant = Dictionary(controller.get("_card_speech_bubbles")).get(_craft_id)
	print("UI_B1D4_SCHIFFSBLASE ", "keine" if bubble == null or not is_instance_valid(bubble) else str((bubble as Control).get_meta("speech_text", "")) + " " + str((bubble as Control).get_global_rect()))

# ------------------------------------------------------------------ SB_UI_PHASE=h (Block H Teil 1: Schiff im Flug, Schiffswahl, Rueckzug)
## In dieser Phase bleibt der Pilot an Bord (sonst koennte das Schiff nicht starten): "abgesetzt" gilt, wenn der Trupp draussen steht.
func _all_crew_deployed(controller: Node) -> bool:
	if OS.get_environment("SB_UI_PHASE") not in ["h", "h2"]:
		return super._all_crew_deployed(controller)
	var deployed: Dictionary = Dictionary(controller.get("_deployed_unit_ids"))
	var others := 0
	for id: String in _crew_ids:
		if id == _pilot_id: continue
		if not deployed.has(id): return false
		others += 1
	var done: bool = others > 0 and bool(controller.call("_fireteam_deploy_effects_are_applied", _team_id)) and not Dictionary(controller.get("_runtime_activation_pending_fireteam_ids")).has(_team_id) and not Dictionary(controller.get("_post_drop_security_pending_fireteam_ids")).has(_team_id)
	if done: _insertion_guard_checked = true
	return done

## Abgegrenzter Block, nur fuer diese Phase. Dateien h_<zustand>_<breite>.png: schiffskarte_rueckzug (Trupp gewaehlt, Schiffskarte mit "Rueckzug"),
## schiff_gewaehlt (Schiff gewaehlt, am Boden: Schiffsband, Eckwinkel, Auswahlring), schiff_kurs (Schiff in der Luft, Kursmarke),
## schiff_flug_abgas (Schiff im Flug mit Abgasspur), schiff_landeanflug (Landemarke, Schiff sinkt).
func _h_follow(view: Node, simulation: Node, lead_seconds: float = 0.6, toward_goal: float = 0.0) -> void:
	var pose: Dictionary = simulation.call("get_air_support_world_pose", _craft_id)
	if pose.is_empty(): return
	var center: Vector2 = Vector2(pose.position) + Vector2(pose.get("velocity", Vector2.ZERO)) * lead_seconds
	if toward_goal > 0.0 and typeof(pose.get("goal_position")) == TYPE_VECTOR2:
		center = center.lerp(Vector2(pose.goal_position), toward_goal)
	view.call("focus_world_position", center)

func _h_wait(view: Node, simulation: Node, seconds: float, toward_goal: float = 0.0) -> void:
	var started := Time.get_ticks_msec()
	while float(Time.get_ticks_msec() - started) / 1000.0 < seconds:
		await process_frame
		_h_follow(view, simulation, 0.0, toward_goal)

func _h_shots() -> void:
	var mission: Node = _flow.get("_active_mission")
	var controller: Node = mission.get_node("TacticalController")
	var simulation: Node = mission.get_node("SimulationRoot")
	var view: Node = mission.get_node("Primary3DView")
	await create_timer(1.0, true, false, true).timeout
	view.call("focus_world_position", Vector2(controller.call("_campaign_landed_craft_position", _craft_id)))
	controller.call("_set_selected_fireteams", PackedStringArray([_team_id]), false)
	for i in 20: await process_frame
	await _shoot_named("h_schiffskarte_rueckzug")
	print("UI_H_WAHL ", controller.call("select_ship", _craft_id), " band=", Dictionary(controller.call("get_ship_band_snapshot")).get("tiles", {}).keys())
	for i in 20: await process_frame
	await _shoot_named("h_schiff_gewaehlt")
	print("UI_H_START ", var_to_str(simulation.call("request_air_support_takeoff", _craft_id)).replace("\n", " "))
	await _h_wait(view, simulation, 2.5)
	var home_grid := Vector2i(Dictionary(Dictionary(simulation.get("_air_support_sorties")).get(_craft_id, {})).get("landing_grid", Vector2i.ZERO))
	var move: Dictionary = simulation.call("request_air_support_move", {"craft_id": _craft_id, "target_hex": home_grid + Vector2i(12, 8), "request_id": "h-shot-move"})
	print("UI_H_KURS ", var_to_str(move).replace("\n", " "))
	await _h_wait(view, simulation, 1.2, 0.5)
	var goal_nodes: Array = []
	for node in Array(view.get("_drop_root").get_children()):
		if String(node.name).begins_with("AirGoal"): goal_nodes.append(String(node.name))
	print("UI_H_ZIELMARKE ", goal_nodes, " pose=", var_to_str(simulation.call("get_air_support_world_pose", _craft_id)).replace("\n", " "))
	await _shoot_named("h_schiff_kurs", func(): _h_follow(view, simulation, 0.0, 0.5))
	await _h_wait(view, simulation, 1.5)
	await _shoot_named("h_schiff_flug_abgas", func(): _h_follow(view, simulation, 0.6))
	print("UI_H_FX ", var_to_str(view.call("get_air_fx_snapshot")).replace("\n", " "), " zustand=", var_to_str(view.call("get_air_motion_state", _craft_id)).replace("\n", " "))
	await _h_wait(view, simulation, 4.0)
	controller.call("press_ship_tile", "land")
	await _h_wait(view, simulation, 1.0, 0.7)
	await _shoot_named("h_schiff_landeanflug", func(): _h_follow(view, simulation, 0.4, 0.5))

# ------------------------------------------------------------------ SB_UI_PHASE=h2 (Block H Teil 2: woanders landen, Band, Schiffskarte, Detailkarte)
## Dateien h2_<zustand>_<breite>.png: detailkarte (eingeklappt), detailkarte_mehr (aufgeklappt), band_eine_zeile (Schiff gewaehlt am Boden),
## schiffskarte_in_der_luft, landung_abgelehnt (rote Zielmarke mit Grund), landung_woanders_anflug (Zielmarke Landung an der neuen Stelle),
## woanders_gelandet (Schiff steht an der neuen Stelle).
func _h2_find_site(controller: Node, center: Vector2i, want_ok: bool, min_d: int) -> Vector2i:
	for d in range(min_d, 16):
		for dir: Vector2i in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 1), Vector2i(-1, 0), Vector2i(0, -1), Vector2i(1, -1)]:
			var grid: Vector2i = center + dir * d
			var check: Dictionary = controller.call("get_ship_landing_site_check", _craft_id, grid)
			if bool(check.get("ok", false)) == want_ok and (want_ok or String(check.get("reason", "")) == "footprint_blocked"):
				return grid
	return Vector2i(-99999, -99999)

func _h2_right_click(controller: Node, view: Node, registry: Node, grid: Vector2i) -> void:
	var world: Vector2 = registry.call("grid_to_world", grid)
	view.call("focus_world_position", world)
	for i in 3: await process_frame
	controller.call("_ship_right_click", Vector2(view.call("world_to_screen_position", world)))

func _h2_shots() -> void:
	var mission: Node = _flow.get("_active_mission")
	var controller: Node = mission.get_node("TacticalController")
	var simulation: Node = mission.get_node("SimulationRoot")
	var view: Node = mission.get_node("Primary3DView")
	var registry: Node = simulation.call("get_hex_ground_terrain_registry")
	await create_timer(1.0, true, false, true).timeout
	var home: Vector2 = controller.call("_campaign_landed_craft_position", _craft_id)
	var home_grid: Vector2i = registry.call("world_to_grid", home)
	view.call("focus_world_position", home)
	controller.call("_refresh_mission_dropship_panel")
	var details: Button = mission.get_node_or_null("TacticalUI/MissionDropshipPanel/CompactCard/Contents/Header/DetailsButton")
	if details != null: details.pressed.emit()
	for i in 20: await process_frame
	await _shoot_named("h2_detailkarte")
	for candidate in mission.find_children("DetailsMoreToggle", "Button", true, false): (candidate as Button).pressed.emit()
	for i in 10: await process_frame
	await _shoot_named("h2_detailkarte_mehr")
	for candidate in mission.find_children("DetailsMoreToggle", "Button", true, false): (candidate as Button).pressed.emit()
	var popup: PopupPanel = mission.get_node_or_null("TacticalUI/A5DropshipDetailsPopup")
	if popup != null: popup.hide()
	controller.call("select_ship", _craft_id)
	for i in 20: await process_frame
	await _shoot_named("h2_band_eine_zeile")
	controller.call("press_ship_tile", "start")
	await _h_wait(view, simulation, 1.5)
	await _h2_right_click(controller, view, registry, home_grid + Vector2i(6, 0))
	await _h_wait(view, simulation, 1.0)
	await _shoot_named("h2_schiffskarte_in_der_luft", func(): _h_follow(view, simulation, 0.0))
	var bad: Vector2i = _h2_find_site(controller, home_grid, false, 2)
	var good: Vector2i = _h2_find_site(controller, home_grid, true, 6)
	print("UI_H2_STELLEN ungueltig=", bad, " gueltig=", good)
	controller.call("press_ship_tile", "land")
	if bad.x > -9999:
		await _h2_right_click(controller, view, registry, bad)
		print("UI_H2_ABGELEHNT ", controller.get("_last_command_text"), " marke=", controller.call("get_ship_landing_refusal_marker"))
		await _shoot_named("h2_landung_abgelehnt", func(): view.call("focus_world_position", Vector2(registry.call("grid_to_world", bad))))
	if good.x > -9999:
		await _h2_right_click(controller, view, registry, good)
		print("UI_H2_WOANDERS ", controller.get("_last_command_text"))
		await _shoot_named("h2_landung_woanders_anflug", func(): _h_follow(view, simulation, 0.0, 0.5))
		var started := Time.get_ticks_msec()
		while bool(simulation.call("is_air_support_craft_airborne", _craft_id)) and Time.get_ticks_msec() - started < 20000:
			await process_frame
		for i in 30: await process_frame
		var landed: Vector2 = controller.call("_campaign_landed_craft_position", _craft_id)
		print("UI_H2_GELANDET ", landed, " neu=", registry.call("grid_to_world", good), " alt=", home)
		await _shoot_named("h2_woanders_gelandet", func(): view.call("focus_world_position", landed.lerp(home, 0.35)))

## Testaufbau der Phase o10: Reservemagazine der passenden Sorte in den Behälter jeder bewaffneten Person des Trupps legen.
func _o10_give_magazines(controller: Node, count: int) -> void:
	var driver: Node = controller.call("_get_combat_loop_driver")
	var mission: Node = _flow.get("_active_mission")
	var root_node: Node = mission.get_node_or_null("SimulationRoot")
	if driver == null or root_node == null or not root_node.has_method("_magazine_owner"):
		_missing_shot("o10 magazine", "kein Treiber/Vorrat")
		return
	var supply: Object = root_node.call("_magazine_owner")
	if supply == null:
		_missing_shot("o10 magazine", "kein Kampagnen-Vorrat")
		return
	var inventory: Dictionary = supply.get("_inventory")
	for unit in Array(controller.call("_get_fireteam_units", _team_id, true)):
		var unit_id := String(unit.call("get_unit_id"))
		var info: Dictionary = driver.call("_ammo_tracker").call("weapon_info", String(driver.call("_ammo_weapon_id", unit)))
		if not bool(info.get("needs_ammo", false)):
			continue
		var bag_key := "unit:" + unit_id + ":backpack"
		if not inventory.has(bag_key):
			continue
		var bag: Dictionary = inventory[bag_key]
		if not bag.has("items"):
			bag["items"] = {}
		bag["items"][String(info.get("ammo_class", ""))] = count
		print("UI_O10_MAGAZINES ", unit_id, " ", info.get("ammo_class", ""), " = ", driver.call("get_unit_ammo_status", unit_id))

## SB_UI_PHASE=o12 (Paket O12 Terminal): RRR-Service (Tanken) und Werkstatt als Streifen der Basis; Haendler und Frachtaufzug als
## Ortsbesuch-Versorgung (eigene Instanz mit Schnappschuss "Schiff am Handelsposten", gleiche Platzierung wie im Spiel).
## Dateien o12_rrr_service / o12_werkstatt / o12_haendler / o12_frachtaufzug_<breite>.png.
func _o12_visit_snapshot() -> Dictionary:
	var snap: Dictionary = Dictionary(_runtime.call("get_snapshot")).duplicate(true)
	snap["location_view"] = {"location_id": "trade_outpost", "craft_id": _craft_id}
	for craft: Dictionary in Array(snap.get("crafts", [])):
		if String(craft.get("craft_id", craft.get("id", ""))) == _craft_id:
			craft["location_id"] = "trade_outpost"
			craft["busy"] = false
	snap["service_contexts_by_craft_id"] = {_craft_id: {"location_id": "trade_outpost", "craft_busy": false, "ground_service_verified": true,
		"services": ["refuel", "repair", "cargo", "trade"], "cargo_lift_container_id": "cargo_lift_1"}}
	return snap

func _o12_scroll_to(host: Node, node_name: String) -> void:
	var target: Control = host.find_child(node_name, true, false) as Control
	if target == null: return
	var parent: Node = target.get_parent()
	while parent != null and not (parent is ScrollContainer): parent = parent.get_parent()
	if parent != null: (parent as ScrollContainer).ensure_control_visible(target)

func _o12_shots() -> void:
	var presenter: Control = _screen.get("_operations_presenter")
	if presenter == null:
		_missing_shot("o12", "kein _operations_presenter")
		return
	await _nav("base")
	presenter.call("_open_base_management", "ship")
	for i in 20: await process_frame
	# Ein Schiff wahlen, damit die Hauptaktion (Auftanken) im echten, aktiven Zustand zu sehen ist.
	var base_services: Control = presenter.get("_services_view")
	if base_services != null: base_services.call("set_selected_craft", _craft_id)
	for i in 20: await process_frame
	await create_timer(0.6, true, false, true).timeout
	await _shoot_named("o12_rrr_service")
	presenter.call("_open_base_management", "workshop")
	for i in 20: await process_frame
	# Eine NICHT gesperrte Karte waehlen, falls es eine gibt; sonst bleibt nichts vorgewaehlt (gesperrte Hauptaktion).
	if base_services != null:
		for key: String in base_services.get("_campaign_buttons"):
			var entry: Dictionary = base_services.get("_campaign_buttons")[key]
			if (entry.card as Control).visible and not (entry.button as Button).disabled:
				base_services.call("select_card", key)
				break
	for i in 10: await process_frame
	await create_timer(0.6, true, false, true).timeout
	await _shoot_named("o12_werkstatt")
	await _nav("base")
	var parent_host: Node = (_flow.get("_singleplayer_services") as Node).get_parent()
	var visit: Control = load("res://scripts/meta/singleplayer_services_presenter.gd").new()
	parent_host.add_child(visit)
	visit.call("configure", Callable(self, "_o12_visit_snapshot"), Callable(_runtime, "request_operation"))
	# Seit O12 ist die Ortsbesuch-Versorgung ein eigenstaendiges Terminal (wie im Spiel, meta_layer_flow).
	if visit.has_method("set_standalone"): visit.call("set_standalone", true)
	visit.show()
	var fit := func() -> void:
		visit.call("refresh")
		visit.call("fit_to_viewport")
	fit.call()
	for i in 20: await process_frame
	visit.call("select_tab", "trade")
	for i in 10: await process_frame
	await _shoot_named("o12_haendler", fit)
	# Reiter Frachtaufzug waehlen (sonst waere das Bild gleich dem Haendlerbild)
	visit.call("select_tab", "lift")
	for i in 10: await process_frame
	await _shoot_named("o12_frachtaufzug", fit)
	visit.queue_free()
	await process_frame

## --- Block O9 (Paket O9 Sternkarte, eigener Abschnitt; andere Baeume erweitern diese Datei auch) ---
## SB_UI_PHASE=o9: Start in den Mondorbit, dann o9_sternkarte (Ueberblick), o9_sternkarte_kurs (Ziel per Doppelklick-Weg
## gewaehlt: Kurslinie und Reichweitenring), o9_sternkarte_filter (Filter "Auftraege" an; fehlt die Funktion, wird das gemeldet),
## o9_om_karte (OM-Karte mit den Schiffskarten links). Dateien <zustand>_<breite>.png.
func _o9_shots() -> void:
	var accepted: Dictionary = _screen.call("request_operation", "accept_job", {"job_id": "satellite_recovery"})
	print("UI_ACCEPT_JOB ", var_to_str(accepted).replace("\n", " "))
	_check(_screen.call("request_operation", "select_destination", {"location_id": "satellite_crash", "job_id": "satellite_recovery"}).get("ok", false), "UI o9: Ziel Absturzstelle")
	Engine.time_scale = 4.0
	_screen.call("request_operation", "craft", {"craft_id": _craft_id})
	_screen.call("request_operation", "focus_fireteam", {"fireteam_id": _team_id})
	var craft: Dictionary = Dictionary(_screen.call("get_operations_snapshot").get("selected_craft", {}))
	if String(craft.get("pilot_id", "")).is_empty():
		_screen.call("request_operation", "pilot", {"craft_id": _craft_id, "unit_id": _pilot_id})
	if not Array(craft.get("payload_fireteam_ids", [])).has(_team_id):
		_screen.call("request_operation", "board", {"craft_id": _craft_id, "fireteam_id": _team_id})
	if _screen.call("get_base_personnel_runtime") != null:
		if not await _prepare_sortie_base():
			_missing_shot("o9", "Basis nicht startbereit")
			Engine.time_scale = 1.0
			return
	var launch: Dictionary = _screen.call("request_operation", "start", {"craft_id": _craft_id})
	Engine.time_scale = 1.0
	if not _check(bool(launch.get("ok", false)) and String(_space().get("phase", "")) == "orbit", "UI o9: Start in den Orbit"):
		_missing_shot("o9", "Start abgelehnt")
		return
	_flow.call("_show_star_map")
	for i in 20: await process_frame
	var screen: Control = _flow.get("_star_map_screen") as Control
	# Leiste eingeklappt wie E1a (geteilter Zustand mit der Basis).
	if screen.has_method("shell_rail") and screen.call("shell_rail") != null: screen.call("shell_rail").call("set_collapsed", true)
	for i in 6: await process_frame
	await _shoot_named("o9_sternkarte")
	screen.call("_on_location_activated", "satellite_crash")
	if screen.has_method("fit_course_view"): screen.call("fit_course_view")
	for i in 12: await process_frame
	await create_timer(0.5, true, false, true).timeout
	await _shoot_named("o9_sternkarte_kurs")
	if screen.has_method("set_map_filter"):
		screen.call("set_map_filter", "jobs", true)
		for i in 12: await process_frame
		await _shoot_named("o9_sternkarte_filter")
		screen.call("set_map_filter", "jobs", false)
		screen.call("set_map_filter", "trade", true)
		for i in 12: await process_frame
		await _shoot_named("o9_sternkarte_filter_handel")
		screen.call("set_map_filter", "trade", false)
		screen.call("set_map_filter", "reach", true)
		for i in 12: await process_frame
		await _shoot_named("o9_sternkarte_filter_erreichbar")
		screen.call("set_map_filter", "reach", false)
	else:
		_missing_shot("o9_sternkarte_filter", "Sternkarte ohne Filter (Stand vorher)")
	screen.call("_discard_preview")
	# Block I (30.11.): Baum kaskadiert (ein Ort der Karte Windbruch gewaehlt), Doppelklick auf eine Baumzeile zoomt zur Karte.
	screen.call("_select", "templanon")
	for i in 12: await process_frame
	await _shoot_named("o9_sternkarte_baum")
	var nav_items: Dictionary = Dictionary(screen.get("_navigation").get("_items"))
	if nav_items.has("map:kestrel"):
		screen.get("_navigation").call("activate_by_double_click", nav_items["map:kestrel"])
		await create_timer(0.6, true, false, true).timeout
		await _shoot_named("o9_sternkarte_zoom")
		screen.get("_canvas").call("show_overview", false)
	screen.call("_select", "satellite_crash")
	for i in 6: await process_frame
	# OM-Karte gibt es nur mit lokalem Orbitbereich: Sprung zum Zielorbit, dann Anflug (wie Runde 0, om_karte_anflug).
	var destination_orbit := String(Dictionary(_space().get("location_orbits", {})).get("satellite_crash", ""))
	Engine.time_scale = 4.0
	var jump: Dictionary = _screen.call("request_operation", "space_start_quantum", {"craft_id": _craft_id, "target_orbit_id": destination_orbit, "request_id": "ui-o9:jump"})
	# Block I: Warpblase mitten im Quantumflug.
	if bool(jump.get("ok", false)) and await _wait(func(): return String(_space().get("phase", "")) == "quantum" and float(_space().get("progress", 0.0)) >= 0.4, 20000, "UI o9: Quantumflug halb"):
		Engine.time_scale = 0.25
		for i in 6: await process_frame
		await _shoot_named("o9_sternkarte_warp")
		Engine.time_scale = 4.0
	if not bool(jump.get("ok", false)) or not await _wait(func(): return String(_space().get("phase", "")) == "orbit" and String(_space().get("orbit_id", "")) == destination_orbit, 20000, "UI o9: Zielorbit erreicht"):
		Engine.time_scale = 1.0
		_missing_shot("o9_om_karte", "Sprung zum Zielorbit nicht gelungen")
		return
	Engine.time_scale = 1.0
	_flow.call("_show_star_map")
	for i in 20: await process_frame
	var approach: Dictionary = await _begin_orbit_approach("satellite_recovery", "satellite_crash")
	if not bool(approach.get("ok", false)):
		_missing_shot("o9_om_karte", "Anflug abgelehnt")
		return
	var button: Button = screen.get("_orbit_button") as Button
	var deadline := Time.get_ticks_msec() + 6000
	while button != null and button.disabled and Time.get_ticks_msec() < deadline:
		screen.set("_orbit_craft_id", _craft_id)
		screen.set("_orbit_availability_signature", "")
		screen.call("refresh")
		for i in 10: await process_frame
	if button == null or button.disabled:
		_missing_shot("o9_om_karte", "Knopf Orbit ansehen gesperrt")
		return
	button.pressed.emit()
	for i in 20: await process_frame
	await create_timer(1.0, true, false, true).timeout
	await _shoot_named("o9_om_karte")
	screen.call("_show_system_view")
## --- Ende Block O9 ---

# ------------------------------------------------------------------ SB_UI_PHASE=d12 (Spielfluss D1 + D2: Einsteigen und Abheben sichtbar)
## Ohne die vorbereitete Besatzung an Bord (die Phase d12 startet vor _prepare_initial_base). Dateien:
## d12_vor_einsteigen / d12_einsteigen_a / d12_einsteigen_b / d12_alle_an_bord (Flugdeck, <breite>) und d12_basis_gehen_1920 (3D-Basis,
## Leute gehen zum Schiff), d12_abheben_0..5_1920 (Abheben in der Basis, Abstand je ~0,45 s), d12_sternkarte_1920 (danach).
func _d12_state() -> Dictionary:
	var presenter: Control = _screen.get("_operations_presenter")
	var detail: Control = presenter.find_child("ShipDetail", true, false) as Control if presenter != null else null
	return Dictionary(detail.call("boarding_state")) if detail != null else {}

func _d12_refresh() -> void:
	var presenter: Control = _screen.get("_operations_presenter")
	if presenter != null: presenter.call("refresh")

## Ein Bild in 1920x1080 ohne Warten (fuer die schnellen Folgen beim Abheben).
func _d12_quick(shot_name: String) -> void:
	root.size = SIZES[0]
	await RenderingServer.frame_post_draw
	var image: Image = root.get_texture().get_image()
	var path := "%s/%s_%d.png" % [_out_dir, shot_name, SIZES[0].x]
	var ok := image != null and not image.is_empty()
	if ok: image.save_png(path)
	_shot_count += 1
	if not ok: _shot_bad += 1
	print("%s %s size_ok=%s" % [BAD_SHOTS_PREFIX, path.get_file(), ok])

func _d12_wait(condition: Callable, limit_msec: int) -> bool:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < limit_msec:
		if bool(condition.call()): return true
		await process_frame
	return bool(condition.call())

func _d12_shots() -> void:
	var presenter: Control = _screen.get("_operations_presenter")
	if presenter == null:
		_missing_shot("d12", "kein _operations_presenter")
		return
	var operations: Dictionary = _screen.call("get_operations_snapshot")
	_craft_id = String(Dictionary(operations.get("selected_craft", {})).get("id", ""))
	_team_id = ""
	for team: Dictionary in Array(operations.get("fireteams", [])):
		if not Array(team.get("members", [])).is_empty():
			_team_id = String(team.id)
			break
	if _craft_id.is_empty() or _team_id.is_empty():
		_missing_shot("d12", "kein Schiff oder Trupp")
		return
	var base: Control = presenter.get("_base") as Control
	await _nav("mission")
	presenter.call("set_nav_collapsed", false)
	_screen.set("_focused_unit_id", "")
	_screen.set("_focused_fireteam_id", "")
	_d12_refresh()
	for i in 12: await process_frame
	await _shoot_named("d12_vor_einsteigen")
	# --- Flugdeck: Trupp einsteigen, Fortschritt in zwei Zwischenstaenden und am Ende ---
	var board: Dictionary = _screen.call("request_operation", "board", {"craft_id": _craft_id, "fireteam_id": _team_id})
	print("UI_D12_BOARD ", var_to_str(board).replace("\n", " "))
	var got_a: bool = await _d12_wait(func() -> bool:
		_d12_refresh()
		return String(_d12_state().get("text", "")).contains("zum Schiff"), 20000)
	if got_a: await _shoot_named("d12_einsteigen_a")
	else: _missing_shot("d12_einsteigen_a", "kein Zwischenstand mit 'zum Schiff'")
	var got_b: bool = await _d12_wait(func() -> bool:
		_d12_refresh()
		var state := _d12_state()
		return float(state.get("ratio", 0.0)) > 0.0 and float(state.get("ratio", 0.0)) < 1.0, 25000)
	if got_b: await _shoot_named("d12_einsteigen_b")
	else: print("UI_D12_NOTE kein zweiter Zwischenstand (alle gleichzeitig angekommen)")
	var all_in: bool = await _d12_wait(func() -> bool:
		_d12_refresh()
		return String(_d12_state().get("text", "")).begins_with("Alle"), 60000)
	for i in 30: await process_frame
	_d12_refresh()
	for i in 12: await process_frame
	if all_in: await _shoot_named("d12_alle_an_bord")
	else: _missing_shot("d12_alle_an_bord", "nicht alle an Bord geworden")
	# --- 3D-Basis: nochmal einsteigen lassen und die gehenden Leute von oben zeigen ---
	print("UI_D12_UNBOARD ", var_to_str(_screen.call("request_operation", "unboard", {"fireteam_id": _team_id, "craft_id": _craft_id})).replace("\n", " "))
	for i in 90: await process_frame
	await _nav("base")
	base.call("clear_world_selection")
	presenter.call("set_nav_collapsed", false)
	print("UI_D12_BOARD2 ", var_to_str(_screen.call("request_operation", "board", {"craft_id": _craft_id, "fireteam_id": _team_id})).replace("\n", " "))
	var walking: bool = await _d12_wait(func() -> bool: return not Array(base.call("get_boarding_person_ids")).is_empty(), 15000)
	if walking:
		for i in 45: await process_frame
		await _d12_quick("d12_basis_gehen")
	else:
		_missing_shot("d12_basis_gehen", "niemand geht zum Schiff")
	# --- Abheben: Schiff steigt in der Basis, danach die Sternkarte (erst warten, bis alle wieder an Bord sind) ---
	await _nav("mission")
	await _d12_wait(func() -> bool:
		_d12_refresh()
		return String(_d12_state().get("text", "")).begins_with("Alle") and Array(base.call("get_boarding_person_ids")).is_empty(), 90000)
	for i in 30: await process_frame
	print("UI_D12_ACCEPT ", var_to_str(_screen.call("request_operation", "accept_job", {"job_id": "satellite_recovery"})).replace("\n", " "))
	print("UI_D12_DEST ", var_to_str(_screen.call("request_operation", "select_destination", {"location_id": "satellite_crash", "job_id": "satellite_recovery"})).replace("\n", " "))
	_d12_refresh()
	for i in 20: await process_frame
	await _d12_quick("d12_abheben_0")
	var started: Dictionary = _screen.call("request_operation", "start", {"craft_id": _craft_id})
	print("UI_D12_START ", var_to_str(started).replace("\n", " "))
	# Aufnahmen nach Fortschritt des Abhebens (nicht nach Uhr: das Fenster rendert beim Speichern langsam): 0,12 / 0,3 / 0,5 / 0,7 / 0,9.
	var targets: Array[float] = [0.12, 0.3, 0.5, 0.7, 0.9]
	var shot_index := 1
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 30000 and shot_index <= targets.size():
		await process_frame
		var lift_state: Dictionary = base.call("get_liftoff_state")
		if not bool(lift_state.get("running", false)):
			break
		if float(lift_state.get("progress", 0.0)) >= targets[shot_index - 1]:
			print("UI_D12_LIFTOFF n=%d progress=%.2f screen_y=%s view=%s" % [shot_index, float(lift_state.progress), str(lift_state.get("screen_y", "-")), String(_flow.get("_current_meta_view"))])
			await _d12_quick("d12_abheben_%d" % shot_index)
			shot_index += 1
	await _d12_wait(func() -> bool: return String(_flow.get("_current_meta_view")) == "star_map", 4000)
	for i in 20: await process_frame
	await _d12_quick("d12_sternkarte")
## --- Ende Block D12 ---

# ------------------------------------------------------------------ SB_UI_PHASE=d5 (Spielfluss D5: neue Figuren in der 3D-Basis)
## Dateien (1920): d5_basis_figuren_nah (Basis, Kamera dicht an einer Person), d5_basis_figuren_gruppe (mittlere Naehe),
## d5_gehen_zum_schiff_nah / d5_gehen_zum_schiff_weit (Leute gehen zum Schiff).
func _d5_focus(base: Control, zoom_steps: float, person_index: int = 0) -> void:
	var view: Node = base.get("_view")
	var visuals: Dictionary = base.get("_person_visuals")
	var runtime: Node = base.call("_personnel_runtime")
	var ids: Array = visuals.keys()
	if ids.is_empty() or view == null: return
	var id: String = String(ids[clampi(person_index, 0, ids.size() - 1)])
	var actor: Node2D = runtime.call("get_actor", id)
	base.set("_manual_camera", true)
	view.call("focus_world_position", actor.position)
	view.call("zoom_camera_by_factor_steps", zoom_steps)
	view.call("focus_world_position", actor.position)

func _d5_shots() -> void:
	var presenter: Control = _screen.get("_operations_presenter")
	if presenter == null:
		_missing_shot("d5", "kein _operations_presenter")
		return
	var operations: Dictionary = _screen.call("get_operations_snapshot")
	_craft_id = String(Dictionary(operations.get("selected_craft", {})).get("id", ""))
	_team_id = ""
	for team: Dictionary in Array(operations.get("fireteams", [])):
		if not Array(team.get("members", [])).is_empty():
			_team_id = String(team.id)
			break
	if _craft_id.is_empty() or _team_id.is_empty():
		_missing_shot("d5", "kein Schiff oder Trupp")
		return
	var base: Control = presenter.get("_base") as Control
	await _nav("base")
	base.call("clear_world_selection")
	presenter.call("set_nav_collapsed", true)
	for i in 30: await process_frame
	_d5_focus(base, 10.0, 0)
	for i in 40: await process_frame
	await _d12_quick("d5_basis_figuren_nah")
	_d5_focus(base, 4.0, 1)
	for i in 40: await process_frame
	await _d12_quick("d5_basis_figuren_gruppe")
	print("UI_D5_BOARD ", var_to_str(_screen.call("request_operation", "board", {"craft_id": _craft_id, "fireteam_id": _team_id})).replace("\n", " "))
	var walking: bool = await _d12_wait(func() -> bool: return not Array(base.call("get_boarding_person_ids")).is_empty(), 15000)
	if walking:
		for i in 25: await process_frame
		var boarding: Array = base.call("get_boarding_person_ids")
		var visuals: Dictionary = base.get("_person_visuals")
		var index := visuals.keys().find(boarding[0])
		_d5_focus(base, 4.0, maxi(index, 0))
		for i in 6: await process_frame
		await _d12_quick("d5_gehen_zum_schiff_nah")
		for i in 20: await process_frame
		base.set("_manual_camera", false)
		_d5_focus(base, -3.0, maxi(index, 0))
		for i in 6: await process_frame
		await _d12_quick("d5_gehen_zum_schiff_weit")
	else:
		_missing_shot("d5_gehen_zum_schiff", "niemand geht zum Schiff")
## --- Ende Block D5 ---
## --- Paket Polisa-Verwaltung (SB_UI_PHASE=polisa): Basisleiste ohne Datenterminal, Polisa aussen (Ring, Raeume am Heck), Verwaltung
## (Seite mit Hochladen), Krankenstation. Dateien polisa_<zustand>_<breite>.png. Route: Start, Sprung nach Polisa, Anflug, Landung.
func _polisa_shots() -> void:
	await _nav("base")
	for i in 20: await process_frame
	await _shoot_named("polisa_01_basisleiste")
	_check(_screen.call("request_operation", "select_destination", {"location_id": "polisa", "job_id": ""}).get("ok", false), "UI polisa: Ziel Polisa")
	Engine.time_scale = 4.0
	_screen.call("request_operation", "craft", {"craft_id": _craft_id})
	_screen.call("request_operation", "focus_fireteam", {"fireteam_id": _team_id})
	var craft: Dictionary = Dictionary(_screen.call("get_operations_snapshot").get("selected_craft", {}))
	if String(craft.get("pilot_id", "")).is_empty():
		_screen.call("request_operation", "pilot", {"craft_id": _craft_id, "unit_id": _pilot_id})
	if not Array(craft.get("payload_fireteam_ids", [])).has(_team_id):
		_screen.call("request_operation", "board", {"craft_id": _craft_id, "fireteam_id": _team_id})
	if _screen.call("get_base_personnel_runtime") != null and not await _prepare_sortie_base():
		_missing_shot("polisa", "Basis nicht startbereit")
		Engine.time_scale = 1.0
		return
	var launch: Dictionary = _screen.call("request_operation", "start", {"craft_id": _craft_id})
	if not _check(bool(launch.get("ok", false)), "UI polisa: Start"):
		Engine.time_scale = 1.0
		return
	var jump: Dictionary = _screen.call("request_operation", "space_start_quantum", {"craft_id": _craft_id, "target_orbit_id": "polisa_orbit", "request_id": "ui-polisa:jump"})
	if not bool(jump.get("ok", false)) or not await _wait(func(): return String(_space().get("phase", "")) == "orbit" and String(_space().get("orbit_id", "")) == "polisa_orbit", 20000, "UI polisa: Orbit erreicht"):
		Engine.time_scale = 1.0
		_missing_shot("polisa", "Sprung nach Polisa nicht gelungen")
		return
	var approach: Dictionary = _screen.call("request_operation", "space_begin_approach", {"craft_id": _craft_id, "location_id": "polisa"})
	if not _check(bool(approach.get("ok", false)), "UI polisa: Anflug"):
		Engine.time_scale = 1.0
		return
	if not await _wait(func(): return _flow.get("_active_mission") != null, 180000, "UI polisa: Einsatzinstanz"):
		Engine.time_scale = 1.0
		return
	_flow.call("_show_mission")
	var mission: Node = _flow.get("_active_mission")
	var controller: Node = mission.get_node("TacticalController")
	if not await _wait(func(): return String(Dictionary(controller.call("_find_mission_dropship_card_entry", _craft_id)).get("state", "")) == "waiting", 45000, "UI polisa: Schiff wartet"):
		Engine.time_scale = 1.0
		return
	var map = MAP.load_from_file("res://maps/polisa_station.json")
	var view: Node = mission.get_node("Primary3DView")
	var pad1: Vector2 = map.get_marker_position("polisa_pad_01")
	var pad3: Vector2 = map.get_marker_position("polisa_pad_03")
	view.call("focus_world_position", pad1)
	controller.call("_on_mission_dropship_card_set_lz_pressed", _craft_id)
	if not _check(bool(controller.call("_place_lz_from_screen_position", view.call("world_to_screen_position", pad1))), "UI polisa: Landezone"):
		Engine.time_scale = 1.0
		return
	controller.call("_on_mission_dropship_card_drop_pressed", _craft_id)
	await _wait(func(): return bool(controller.call("_is_parked_campaign_dropship", _craft_id)), 60000, "UI polisa: Schiff gelandet")
	Engine.time_scale = 1.0
	# Polisa aussen: Mitte der Station, weit herausgezoomt; dann Heck mit Verwaltung und Krankenstation.
	# Kartenebene (x, z) der Layoutfakten -> Weltposition: lineare Abbildung aus drei Landepads (Isometrie der Karte).
	var pad6: Vector2 = map.get_marker_position("polisa_pad_06")
	var la := Vector2(33, 2.0)
	var lb := Vector2(14, 5.6603)
	var det: float = la.x * lb.y - la.y * lb.x
	var wa: Vector2 = pad3 - pad1
	var wb: Vector2 = pad6 - pad3
	var axis_x: Vector2 = (wa * lb.y - wb * la.y) / det
	var axis_z: Vector2 = (wb * la.x - wa * lb.x) / det
	var to_world := func(layout: Vector2) -> Vector2: return pad1 + axis_x * (layout.x + 33.0) + axis_z * (layout.y - 31.4641)
	print("UI_POLISA_AXES x=", axis_x, " z=", axis_z, " camera_size=", view.call("get_camera_size"))
	view.call("focus_world_position", to_world.call(Vector2(0, 6)))
	view.call("zoom_camera", -14.0)
	for i in 40: await process_frame
	print("UI_POLISA_CAMERA ", view.call("get_camera_size"))
	await _shoot_named("polisa_02_aussen")
	view.call("focus_world_position", to_world.call(Vector2(3, -32)))
	view.call("zoom_camera", 9.0)
	for i in 40: await process_frame
	print("UI_POLISA_CAMERA_REAR ", view.call("get_camera_size"))
	await _shoot_named("polisa_03_heck_raeume")
	# Verwaltung: wartender Datenauftrag mit Chip im Schiffslager.
	var jobs: Dictionary = _runtime.get("_campaign").get("_jobs")
	jobs["satellite_recovery"]["status"] = "pending_upload"
	_runtime.call("_campaign_cargo", _craft_id, "satellite_chip", 1, "ui-polisa:chip")
	_flow.call("select_location_view_craft", "polisa", _craft_id)
	_flow.call("_refresh_singleplayer_services")
	var station: Node = _flow.get("_polisa_station_screen")
	if not is_instance_valid(station):
		_missing_shot("polisa_04_verwaltung", "Stationsmenue fehlt")
		return
	station.call("_select_page", "administration")
	station.call("refresh", _runtime.call("get_polisa_snapshot"))
	for i in 20: await process_frame
	await _shoot_named("polisa_04_verwaltung")
	station.call("_select_page", "medical")
	station.call("refresh", _runtime.call("get_polisa_snapshot"))
	for i in 20: await process_frame
	await _shoot_named("polisa_05_krankenstation")
## --- Ende Paket Polisa-Verwaltung ---

## --- Block C (SB_UI_PHASE=c): Fuehrungskette Mission 1 in mehreren Schritten. Dateien c_<schritt>_<breite>.png.
## c_01_smart_mobile (Pfeil auf Smart Mobile), c_02_annehmen (Pfeil auf "Auftrag annehmen" mit Einfuehrungssatz), c_03_leute_material,
## c_04_flugdeck, c_05_einsteigen_warten (Karte ohne Pfeil), dann Start: c_06_sternkarte (Erklaerung Orbit zu Orbit),
## c_07_orbit_anflug (Erklaerung von unten nach oben), c_08_einsatz_trupp, c_09_einsatz_wegpunkt.
func _c_active() -> String:
	var tut: Node = _flow.get("_campaign_tutorial")
	return String(tut.call("get_hint_arrows").call("get_active_hint_id")) if tut != null else ""


func _c_press() -> bool:
	var tut: Node = _flow.get("_campaign_tutorial")
	var target: Control = tut.call("get_hint_arrows").call("get_active_target") if tut != null else null
	if target is BaseButton and target.is_visible_in_tree() and not (target as BaseButton).disabled:
		(target as BaseButton).pressed.emit()
		return true
	return false


func _c_wait(ids: Array, seconds: float = 8.0) -> bool:
	var deadline := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < deadline:
		if _c_active() in ids: return true
		await process_frame
	return false


func _c_shot(shot_name: String, ids: Array) -> void:
	if not await _c_wait(ids):
		_missing_shot(shot_name, "Hinweis %s nicht aktiv (aktiv '%s')" % [str(ids), _c_active()])
	for i in 12: await process_frame
	await _shoot_named(shot_name)


func _c_shots() -> void:
	var operations: Dictionary = _screen.call("get_operations_snapshot")
	var craft: Dictionary = operations.get("selected_craft", {})
	_craft_id = String(craft.get("id", "")); _pilot_id = String(craft.get("pilot_id", ""))
	for team: Dictionary in Array(operations.get("fireteams", [])):
		if not Array(team.get("members", [])).is_empty():
			_team_id = String(team.id)
			for unit: Dictionary in Array(team.members): _crew_ids.append(String(unit.id))
			break
	_screen.call("request_operation", "navigate", {"mode": "base"})
	await _c_shot("c_01_smart_mobile", ["accept_job"])
	_c_press()
	for i in 30: await process_frame
	await _c_shot("c_02_annehmen", ["accept_job"])
	for i in 4:
		if _c_active() != "accept_job": break
		_c_press()
		for j in 20: await process_frame
	if _c_active() == "accept_job":
		_screen.call("request_operation", "accept_job", {"job_id": "satellite_recovery"})
	_screen.call("request_operation", "navigate", {"mode": "base"})
	await _c_shot("c_03_leute_material", ["equip_weapon", "refuel_ship", "m1_team"])
	# Ausruesten/Tanken ohne Bild (wie die Flussprobe), dann Flugdeck.
	_screen.call("request_operation", "navigate", {"mode": "squad"})
	for i in 30: await process_frame
	var slot: Control = _screen.get("_operations_presenter").get("_inventory_panel").get("_slots").get_node_or_null("InventorySlot_weapon_1") as Control
	if slot != null: slot.emit_signal("payload_dropped", {"source_container_id": "base:homebase", "item_id": "pistol"})
	for i in 10: await process_frame
	# Tanken dem Pfeil nach (Servicefenster, Schiffswahl, Tankknopf), wie ein Spieler.
	_screen.call("request_operation", "navigate", {"mode": "base"})
	for i in 40:
		if _c_active() != "refuel_ship": break
		var tut: Node = _flow.get("_campaign_tutorial")
		var target: Control = tut.call("get_hint_arrows").call("get_active_target")
		if target is OptionButton and (target as OptionButton).item_count > 1:
			(target as OptionButton).select(1)
			(target as OptionButton).item_selected.emit(1)
		elif target is BaseButton and not (target as BaseButton).disabled:
			(target as BaseButton).pressed.emit()
		for j in 12: await process_frame
	_screen.call("request_operation", "navigate", {"mode": "base"})
	for i in 30: await process_frame
	await _c_shot("c_04_flugdeck", ["board_ship", "refuel_ship", "equip_weapon"])
	_screen.call("request_operation", "board", {"craft_id": _craft_id, "fireteam_id": _team_id})
	await _c_wait(["m1_boarding"], 40.0)
	await _c_shot("c_05_einsteigen_warten", ["m1_boarding"])
	_check(_screen.call("request_operation", "select_destination", {"location_id": "satellite_crash", "job_id": "satellite_recovery"}).get("ok", false), "UI c: Ziel Absturzstelle")
	Engine.time_scale = 4.0
	if not await _prepare_sortie_base():
		Engine.time_scale = 1.0
		_missing_shot("c ab Start", "Basis nicht startbereit")
		return
	var launch: Dictionary = _screen.call("request_operation", "start", {"craft_id": _craft_id})
	Engine.time_scale = 1.0
	if not bool(launch.get("ok", false)):
		_missing_shot("c ab Start", "Start abgelehnt")
		return
	_flow.call("_show_star_map")
	await _c_shot("c_06_sternkarte", ["m1_jump"])
	var destination_orbit := String(Dictionary(_space().get("location_orbits", {})).get("satellite_crash", ""))
	Engine.time_scale = 4.0
	_screen.call("request_operation", "space_start_quantum", {"craft_id": _craft_id, "target_orbit_id": destination_orbit, "request_id": "ui-c:jump"})
	var arrived: bool = await _wait(func(): return String(_space().get("phase", "")) == "orbit" and String(_space().get("orbit_id", "")) == destination_orbit, 20000, "UI c: Zielorbit erreicht")
	Engine.time_scale = 1.0
	if not arrived:
		_missing_shot("c_07 ff.", "Zielorbit nicht erreicht")
		return
	_flow.call("_show_star_map")
	await _c_shot("c_07_orbit_anflug", ["m1_approach"])
	Engine.time_scale = 4.0
	await _begin_orbit_approach("satellite_recovery", "satellite_crash")
	if not await _wait(func(): return _flow.get("_active_mission") != null, 180000, "UI c: Einsatz geladen"):
		Engine.time_scale = 1.0
		_missing_shot("c_08 ff.", "Einsatz nicht geladen")
		return
	_flow.call("_show_mission")
	var mission: Node = _flow.get("_active_mission")
	var controller: Node = mission.get_node("TacticalController")
	var waiting: bool = await _wait(func(): return String(Dictionary(controller.call("_find_mission_dropship_card_entry", _craft_id)).get("state", "")) == "waiting", 30000, "UI c: Schiff wartet")
	Engine.time_scale = 1.0
	if waiting:
		await _c_shot("c_08_einsatz_landen", ["m1_land"])
		controller.call("_on_mission_dropship_card_set_lz_pressed", _craft_id)
		var map = MAP.load_from_file(MAP_PATH)
		var view: Node = mission.get_node("Primary3DView")
		var lz: Vector2 = _landing_target(map)
		view.call("focus_world_position", lz)
		controller.call("_place_lz_from_screen_position", view.call("world_to_screen_position", lz))
		controller.call("_on_mission_dropship_card_drop_pressed", _craft_id)
		Engine.time_scale = 4.0
		await _wait(func(): return _all_crew_deployed(controller), 60000, "UI c: Besatzung abgesetzt")
		Engine.time_scale = 1.0
		await _c_shot("c_09_einsatz_trupp", ["m1_select", "m1_waypoint"])
		controller.call("_set_selected_fireteams", PackedStringArray([_team_id]), false)
		await _c_shot("c_10_einsatz_wegpunkt", ["m1_waypoint", "m1_execute", "m1_secure_satellite"])
	else:
		_missing_shot("c_08 ff.", "Schiff wartet nicht")


func _missing_shot(label: String, reason: String) -> void:
	_missing.append(label + ": " + reason)
	print("UI_MISSING ", label, " ", reason)

func _menu_shots() -> void:
	var scope := "ui_runde0_capture"
	var menu: Node = load("res://scenes/ui/main_menu.tscn").instantiate()
	menu.set("_start_roster_profile_id", scope)
	menu.set("_start_roster_save_path", "user://%s_roster.cfg" % scope)
	menu.set("_settings_config_path", "user://%s_settings.cfg" % scope)
	root.add_child(menu)
	if menu is Control: (menu as Control).show()
	for i in 12: await process_frame
	await _shoot(1, "hauptmenue")
	menu.queue_free()
	for i in 4: await process_frame

func _nav(mode: String) -> void:
	var result: Dictionary = _screen.call("request_operation", "navigate", {"mode": mode})
	if not bool(result.get("ok", true)): print("UI_NAV_REFUSED ", mode, " ", var_to_str(result).replace("\n", " "))
	for i in 12: await process_frame
	await create_timer(0.5, true, false, true).timeout

func _base_shots() -> void:
	var presenter: Control = _screen.get("_operations_presenter")
	await _nav("base")
	if presenter != null:
		presenter.call("set_nav_collapsed", true)
		for i in 12: await process_frame
		await _shoot(2, "basis_leiste_zu")
		presenter.call("set_nav_collapsed", false)
		for i in 12: await process_frame
	else:
		_missing_shot("02 Leiste zu", "kein _operations_presenter")
	await _shoot(3, "basis_leiste_auf")
	await _nav("jobs")
	await _shoot(4, "smart_mobile_auftraege")
	var accepted: Dictionary = _screen.call("request_operation", "accept_job", {"job_id": "satellite_recovery"})
	print("UI_ACCEPT_JOB ", var_to_str(accepted).replace("\n", " "))
	await _nav("jobs")
	await _shoot(4, "smart_mobile_auftrag_angenommen")
	await _nav("squad")
	await _shoot(5, "trupp_ausruestung")
	var focused: Dictionary = _screen.call("request_operation", "focus_unit", {"unit_id": "campaign_leader"})
	print("UI_FOCUS_UNIT ", var_to_str(focused).replace("\n", " "))
	for i in 12: await process_frame
	await _shoot(5, "trupp_ausruestung_person_gewaehlt")
	await _nav("personnel")
	await _shoot(13, "personal")
	await _nav("mission")
	await _shoot(6, "flugdeck")
	await _nav("base")

func _launch_for_shots() -> bool:
	_screen.call("request_operation", "craft", {"craft_id": _craft_id})
	_screen.call("request_operation", "focus_fireteam", {"fireteam_id": _team_id})
	var craft: Dictionary = Dictionary(_screen.call("get_operations_snapshot").get("selected_craft", {}))
	if String(craft.get("pilot_id", "")).is_empty():
		_screen.call("request_operation", "pilot", {"craft_id": _craft_id, "unit_id": _pilot_id})
	if not Array(craft.get("payload_fireteam_ids", [])).has(_team_id):
		var board: Dictionary = _screen.call("request_operation", "board", {"craft_id": _craft_id, "fireteam_id": _team_id})
		if not _check(bool(board.get("ok", false)), "UI: Trupp steigt ein"): return false
	if _screen.call("get_base_personnel_runtime") != null:
		if not await _prepare_sortie_base(): return false
	var launch: Dictionary = _screen.call("request_operation", "start", {"craft_id": _craft_id})
	if not _check(bool(launch.get("ok", false)), "UI: Start nimmt an"): return false
	if not _check(String(_space().get("phase", "")) == "orbit" and String(_space().get("orbit_id", "")) == "moon_orbit", "UI: Mondorbit erreicht"): return false
	# 07 Sternkarte (Mondorbit)
	_flow.call("_show_star_map")
	for i in 20: await process_frame
	await _shoot(7, "sternkarte_mondorbit")
	await _om_shot("om_karte_mondorbit")
	var destination := String(_campaign().get("selected_location_id", ""))
	var destination_orbit := String(Dictionary(_space().get("location_orbits", {})).get(destination, ""))
	if destination_orbit.is_empty(): return false
	var jump: Dictionary = _screen.call("request_operation", "space_start_quantum", {"craft_id": _craft_id, "target_orbit_id": destination_orbit, "request_id": "ui0:jump"})
	if not _check(bool(jump.get("ok", false)), "UI: Sprung beginnt"): return false
	if not await _wait(func(): return String(_space().get("phase", "")) == "orbit" and String(_space().get("orbit_id", "")) == destination_orbit, 20000, "UI: Zielorbit erreicht"): return false
	# 08 OM-Karte (Planetenorbit)
	_flow.call("_show_star_map")
	for i in 20: await process_frame
	await _shoot(7, "sternkarte_planetenorbit")
	var approach: Dictionary = await _begin_orbit_approach("satellite_recovery", destination)
	if not _check(bool(approach.get("ok", false)), "UI: Anflug nimmt an"): return false
	await _om_shot("om_karte_anflug")
	if not await _wait(func(): return _flow.get("_active_mission") != null, 180000, "UI: Einsatzinstanz existiert"): return false
	_flow.call("_show_mission")
	var mission: Node = _flow.get("_active_mission")
	var controller: Node = mission.get_node("TacticalController")
	if not await _wait(func(): return String(Dictionary(controller.call("_find_mission_dropship_card_entry", _craft_id)).get("state", "")) == "waiting", 30000, "UI: Schiff wartet"): return false
	# Phase h (Schiff im Einsatz): der Pilot bleibt an Bord, sonst kann das Schiff nicht starten.
	if OS.get_environment("SB_UI_PHASE") not in ["h", "h2"] and not bool(controller.call("_is_pilot_disembark_selected", _craft_id)):
		controller.call("request_campaign_pilot_disembark_toggle", _craft_id)
	var map = MAP.load_from_file(MAP_PATH)
	var view: Node = mission.get_node("Primary3DView")
	var lz: Vector2 = _landing_target(map)
	view.call("focus_world_position", lz)
	controller.call("_on_mission_dropship_card_set_lz_pressed", _craft_id)
	if not _check(bool(controller.call("_place_lz_from_screen_position", view.call("world_to_screen_position", lz))), "UI: Landezone gesetzt"): return false
	controller.call("_on_mission_dropship_card_drop_pressed", _craft_id)
	if not await _wait(func(): return _all_crew_deployed(controller) and int(mission.get_node("SimulationRoot").call("get_tick")) > 0, 60000, "UI: Besatzung ist abgesetzt"): return false
	return true

## Knopf "Orbit ansehen" der Sternkarte; er ist nur frei, wenn die Karte ein Schiff mit lokalem Orbitbereich gewaehlt hat.
func _om_shot(shot_name: String) -> void:
	var screen: Control = _flow.get("_star_map_screen") as Control
	var button: Button = screen.get("_orbit_button") as Button
	var deadline := Time.get_ticks_msec() + 6000
	while button != null and button.disabled and Time.get_ticks_msec() < deadline:
		screen.set("_orbit_craft_id", _craft_id)
		screen.set("_orbit_availability_signature", "")
		screen.call("refresh")
		for i in 10: await process_frame
	if button == null or button.disabled:
		_missing_shot("08 " + shot_name, "Knopf Orbit ansehen gesperrt: " + (button.tooltip_text if button != null else "kein Knopf"))
		return
	button.pressed.emit()
	for i in 20: await process_frame
	await create_timer(1.0, true, false, true).timeout
	await _shoot(8, shot_name)
	screen.call("_show_system_view")
	for i in 6: await process_frame

func _mission_shots() -> void:
	var mission: Node = _flow.get("_active_mission")
	var controller: Node = mission.get_node("TacticalController")
	await create_timer(1.0, true, false, true).timeout
	controller.call("_set_selected_fireteams", PackedStringArray([_team_id]), false)
	for i in 20: await process_frame
	await _shoot(9, "einsatz_trupp_gewaehlt")
	var details: Button = mission.find_child("DetailsButton", true, false) as Button
	if details != null and details.visible:
		details.pressed.emit()
		for i in 20: await process_frame
		await _shoot(10, "schiffskarte_aufgeklappt")
		var popup: Node = mission.find_child("A5DropshipDetailsPopup", true, false)
		if popup is Window: (popup as Window).hide()
		for i in 6: await process_frame
	else:
		_missing_shot("10 Schiffskarte aufgeklappt", "DetailsButton nicht sichtbar")
	var escape: Node = root.get_node_or_null("GlobalEscapeMenu")
	if escape != null:
		escape.call("open_menu")
		for i in 12: await process_frame
		await _shoot(11, "esc_menue_im_einsatz")
		escape.call("close_menu")
		for i in 6: await process_frame
	else:
		_missing_shot("11 Esc-Menue", "GlobalEscapeMenu fehlt")
	# 12 Nachbesprechung: echter Bildschirm der Meta-Ebene mit Fixture-Daten (kein echtes Einsatzende)
	var debrief: Node = _flow.call("_get_debrief_screen")
	if debrief != null:
		var fixtures: Object = load("res://scripts/tests/ui_native_r3_debrief_verifier.gd")
		debrief.call("set_mission_result", Dictionary(fixtures.call("build_fixture", "rich")))
		_flow.call("_show_debrief")
		for i in 20: await process_frame
		await _shoot(12, "einsatzende_debrief_fixture")
	else:
		_missing_shot("12 Debrief", "kein Debrief-Bildschirm")

func _run() -> void:
	var started := Time.get_ticks_msec()
	var env_out := OS.get_environment("SB_UI_OUT")
	if not env_out.is_empty(): _out_dir = env_out.replace("\\", "/")
	DirAccess.make_dir_recursive_absolute(_out_dir)
	root.mode = Window.MODE_WINDOWED
	root.borderless = true
	root.position = Vector2i(0, 0)
	Engine.time_scale = 1.0
	var phase := OS.get_environment("SB_UI_PHASE")
	if phase not in ["o5b", "o6", "o7", "o8", "o9", "o10", "o11", "o12", "b1d4", "h", "h2", "d12", "d5", "c", "polisa", "d3"]: await _menu_shots()
	_configure_entry()
	_flow = FLOW.instantiate(); root.add_child(_flow)
	await process_frame
	_screen = _flow.get_node("HomebaseScreen"); _runtime = _flow.get("_singleplayer_runtime")
	for i in 30: await process_frame
	if phase == "d12":
		await _d12_shots()
		await _end(started)
		return
	if phase == "d5":
		await _d5_shots()
		await _end(started)
		return
	var initial: Dictionary = _screen.call("get_operations_snapshot")
	_pilot_id = String(Dictionary(initial.get("selected_craft", {})).get("pilot_id", ""))
	if phase == "c":
		# Block C: vor dem Vorbereiten der Basis (die Fuehrung beginnt beim frischen Spielstand).
		await _c_shots()
		await _end(started)
		return
	if not await _prepare_initial_base(): await _end(started); return
	var operations: Dictionary = _screen.call("get_operations_snapshot")
	var craft: Dictionary = operations.selected_craft
	_craft_id = String(craft.id); _pilot_id = String(craft.pilot_id)
	_team_id = String(Array(craft.payload_fireteam_ids)[0])
	for team: Dictionary in Array(operations.fireteams):
		if String(team.id) == _team_id:
			for unit: Dictionary in Array(team.members): _crew_ids.append(String(unit.id))
	if phase == "polisa":
		await _polisa_shots()
		await _end(started)
		return
	if phase == "d3":
		await _d3_shots()
		await _end(started)
		return
	if phase == "o12":
		await _o12_shots()
		await _end(started)
		return
	if phase == "o5b":
		await _o5b_shots()
		await _end(started)
		return
	if phase == "o11":
		await _o11_shots()
		await _end(started)
		return
	if phase == "o6":
		await _o6_shots()
		await _end(started)
		return
	if phase == "o8":
		await _o8_shots()
		await _end(started)
		return
	if phase == "o7":
		await _o7_shots()
		await _end(started)
		return
	if phase == "o9":
		await _o9_shots()
		await _end(started)
		return
	if phase != "o10" and phase != "b1d4" and phase != "h" and phase != "h2": await _base_shots()
	else: print("UI_ACCEPT_JOB ", var_to_str(_screen.call("request_operation", "accept_job", {"job_id": "satellite_recovery"})).replace("\n", " "))
	if phase == "menu_base": await _end(started); return
	_check(_screen.call("request_operation", "select_destination", {"location_id": "satellite_crash", "job_id": "satellite_recovery"}).get("ok", false), "UI: Ziel Absturzstelle")
	Engine.time_scale = 4.0
	var landed: bool = await _launch_for_shots()
	Engine.time_scale = 1.0
	if landed and phase == "h2":
		await _h2_shots()
	elif landed and phase == "h":
		await _h_shots()
	elif landed and phase == "b1d4":
		await _b1d4_shots()
	elif landed and phase == "o10":
		await _o10_shots()
	elif landed:
		await _mission_shots()
	else:
		_missing_shot("07-12 ab Start", "Start/Landung nicht gelungen (siehe FAIL-Zeilen)")
	await _end(started)

func _end(started: int) -> void:
	print("UI_RUNDE0 shots=%d bad=%d missing=%s seconds=%.1f" % [_shot_count, _shot_bad, str(_missing), (Time.get_ticks_msec() - started) / 1000.0])
	if is_instance_valid(_flow): _flow.queue_free()
	await process_frame
	quit(1 if _shot_bad > 0 else 0)

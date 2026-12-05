extends SceneTree
## Paket D1 + D2 (Spielfluss, 30.11.2026): Einsteigen und Abheben sind zu sehen.
## D1: Das Flugdeck zeigt "Einsteigen: x von y an Bord" mit Balken aus dem Zustand (Pilot + Trupp), je Person "Geht zum Schiff" / "An Bord";
##     in der 3D-Basis (auch in der Flugdeck-Vorschau) sieht man die Leute zum Schiff gehen.
## D2: Nach "Abheben" steigt das Schiff in der 3D-Basis sichtbar (hoeher, kleiner, leicht gekippt), die Sternkarte kommt erst danach
##     (hoechstens 2,5 s); mit "Bewegungen reduzieren" sofort. Der Regelzustand (Flug) aendert sich sofort, nur die Ansicht wartet.
## E5 (05.12.2026): Zwischen Abheben und Sternkarte geht das Schiff in den Warp (TransitionWarp, hoechstens 2,5 s); die Sternkarte
##     erscheint unter dem Blitz, danach blendet der Uebergang aus. Mit "Bewegungen reduzieren" entfaellt er.
const SHIP_DETAIL: GDScript = preload("res://scripts/ui/components/ship_detail_panel.gd")
const START: GDScript = preload("res://scripts/meta/game_start_contract.gd")
const FLOW: PackedScene = preload("res://scenes/meta/meta_layer_test.tscn")
var checks := 0
var failures := 0
var _flow: Node
var _screen: Node
var _presenter: Node
var _craft_id := ""
var _team_id := ""


func _init() -> void:
	call_deferred("_run")


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: ", label)
	else:
		print("PASS: ", label)


## Wird vom Ableger fuer "Bewegungen reduzieren" ueberschrieben.
func _reduced() -> bool:
	return false


func _run() -> void:
	root.size = Vector2i(1920, 1080)
	UiMotion.set_reduced(true)
	_pure_summary()
	await _standalone_panel()
	UiMotion.set_reduced(_reduced())
	await _real_flow()
	UiMotion.set_reduced(false)
	Engine.time_scale = 1.0
	print("BOARDING_LIFTOFF_D12 reduced=%s passed=%d failed=%d" % [str(_reduced()), checks - failures, failures])
	quit(1 if failures else 0)


func _craft(aboard_flags: Array, states: Array, pilot_aboard: bool, pilot_state: String, extra: Dictionary = {}) -> Dictionary:
	var craft := {"id": "c1", "pilot_id": "p", "pilot_aboard": pilot_aboard, "pilot_boarding": pilot_state, "busy": false, "has_payload": true,
		"payload_unit_ids": ["a", "b", "c"], "payload_names": ["A", "B", "C"], "payload_aboard": aboard_flags, "payload_boarding": states,
		"passenger_count": 3, "aboard_count": aboard_flags.count(true)}
	craft.merge(extra, true)
	return craft


## Die Zaehlregel aus festen Eingaben: Pilot zaehlt mit, jede Person einmal, Zahlen nur aus dem Zustand.
func _pure_summary() -> void:
	var none: Dictionary = SHIP_DETAIL.boarding_summary(_craft([false, false, false], ["", "", ""], false, ""))
	check(int(none.total) == 4 and int(none.aboard) == 0 and int(none.walking) == 0 and is_zero_approx(float(none.ratio)) and bool(none.visible), "Zaehlung: 4 Personen (Pilot + 3), keiner an Bord " + str(none))
	check(String(none.text) == "Einsteigen: 0 von 4 an Bord", "Text ohne Bewegung: '%s'" % none.text)
	var part: Dictionary = SHIP_DETAIL.boarding_summary(_craft([true, false, false], ["aboard", "walking", "arrived"], true, "aboard"))
	check(int(part.aboard) == 2 and int(part.walking) == 2 and is_equal_approx(float(part.ratio), 0.5), "2 von 4 an Bord, 2 gehen zum Schiff, Balken 0,5 " + str(part))
	check(String(part.text) == "Einsteigen: 2 von 4 an Bord · 2 gehen zum Schiff", "Text mit Laufenden: '%s'" % part.text)
	var done: Dictionary = SHIP_DETAIL.boarding_summary(_craft([true, true, true], ["aboard", "aboard", "aboard"], true, "aboard"))
	check(String(done.text) == "Alle 4 an Bord" and is_equal_approx(float(done.ratio), 1.0), "Alle an Bord: '%s'" % done.text)
	var doubled: Dictionary = SHIP_DETAIL.boarding_summary(_craft([true, true, false], ["aboard", "aboard", ""], true, "aboard", {"payload_unit_ids": ["p", "b", "c"]}))
	check(int(doubled.total) == 3, "Pilot im Trupp wird nicht doppelt gezaehlt (%d)" % int(doubled.total))
	var away: Dictionary = SHIP_DETAIL.boarding_summary(_craft([true, true, true], ["aboard", "aboard", "aboard"], true, "aboard", {"busy": true}))
	check(bool(away.visible) and String(away.text) == "Im Flug · 4 an Bord", "Schiff unterwegs: Streifen sagt '%s'" % away.text)
	var empty: Dictionary = SHIP_DETAIL.boarding_summary({"id": "c2", "pilot_id": "", "payload_unit_ids": []})
	check(not bool(empty.visible) and int(empty.total) == 0 and String(empty.text).is_empty(), "Leeres Schiff: kein Streifen")
	var no_runtime: Dictionary = SHIP_DETAIL.boarding_summary({"id": "c3", "pilot_id": "p", "pilot_aboard": false, "payload_unit_ids": ["a"], "payload_aboard": [false]})
	check(int(no_runtime.total) == 2 and int(no_runtime.walking) == 0, "Ohne Laufzustand (alter Stand): zaehlt trotzdem, nichts laeuft")


## Der Baustein allein: Streifen, Text, Balken (sofort, wegen reduzierter Bewegung), Farbe.
func _standalone_panel() -> void:
	var panel: Control = SHIP_DETAIL.new()
	root.add_child(panel)
	panel.size = Vector2(480, 900)
	await process_frame
	panel.call("update_craft", _craft([true, false, false], ["aboard", "walking", ""], true, "aboard", {"model_id": "cutlass", "crew_capacity": 8}), {})
	await process_frame
	var strip: Control = panel.find_child("BoardingProgress", true, false) as Control
	var state: Dictionary = panel.call("boarding_state")
	check(strip != null and strip.is_visible_in_tree() and bool(state.visible), "Einsteigestreifen ist im Schiffsdetail sichtbar")
	check(String(state.text) == "Einsteigen: 2 von 4 an Bord · 1 geht zum Schiff", "Streifen nennt die Zahlen: '%s'" % state.text)
	check(is_equal_approx(float(state.ratio), 0.5) and is_equal_approx(float(state.bar_value), 0.5), "Balken steht auf 0,5 (%s / %s)" % [state.ratio, state.bar_value])
	var label: Label = panel.find_child("BoardingText", true, false) as Label
	check(label != null and label.get_theme_color("font_color").is_equal_approx(UiTokens.TEXT), "Schrift im Lauf: TEXT")
	panel.call("update_craft", _craft([true, true, true], ["aboard", "aboard", "aboard"], true, "aboard", {"model_id": "cutlass", "crew_capacity": 8}), {})
	await process_frame
	state = panel.call("boarding_state")
	check(String(state.text) == "Alle 4 an Bord" and is_equal_approx(float(state.bar_value), 1.0), "Alle an Bord: Balken voll, Text '%s'" % state.text)
	check(label.get_theme_color("font_color").is_equal_approx(UiTokens.GREEN), "Alle an Bord: Schrift GREEN")
	var seat_status := false
	panel.call("update_craft", _craft([false, false, false], ["walking", "", ""], false, "walking", {"model_id": "cutlass", "crew_capacity": 8,
		"payload_names": ["Anja", "Bert", "Cora"], "seat_units": [{"status": "Geht zum Schiff"}, {"status": "Nicht an Bord"}, {"status": "Nicht an Bord"}]}), {})
	await process_frame
	for node: Node in panel.find_children("SeatStatus", "Label", true, false):
		seat_status = seat_status or (node as Label).text.contains("Geht zum Schiff")
	check(seat_status, "Platzkarte zeigt je Person 'Geht zum Schiff'")
	panel.call("update_craft", _craft([true, true, true], ["aboard", "aboard", "aboard"], true, "aboard", {"busy": true}), {})
	await process_frame
	check((panel.find_child("BoardingProgress", true, false) as Control).visible and String(panel.call("boarding_state").text) == "Im Flug · 4 an Bord", "Schiff unterwegs: Streifen 'Im Flug'")
	panel.queue_free()
	await process_frame


func _wait_for(condition: Callable, limit_msec: int) -> bool:
	var start: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < limit_msec:
		if bool(condition.call()):
			return true
		await process_frame
	return bool(condition.call())


func _real_flow() -> void:
	Engine.time_scale = 4.0
	START.request_start(self, "campaign", "new")
	_flow = FLOW.instantiate()
	root.add_child(_flow)
	await process_frame
	_screen = _flow.get_node("HomebaseScreen")
	_screen.request_operation("navigate", {"mode": "mission"})
	_presenter = _screen.get("_operations_presenter")
	for i in 30:
		await process_frame
	_presenter.call("refresh")
	for i in 6:
		await process_frame
	var operations: Dictionary = _screen.call("get_operations_snapshot")
	var craft: Dictionary = operations.get("selected_craft", {})
	_craft_id = String(craft.get("id", ""))
	for team: Dictionary in Array(operations.get("fireteams", [])):
		if not Array(team.get("members", [])).is_empty():
			_team_id = String(team.id)
			break
	check(not _craft_id.is_empty() and not _team_id.is_empty(), "echtes Flugdeck: Schiff %s und Trupp %s" % [_craft_id, _team_id])
	var detail: Control = _presenter.find_child("ShipDetail", true, false) as Control
	var base: Control = _presenter.get("_base") as Control
	check(detail != null and base != null, "Schiffsdetail und 3D-Basis vorhanden")
	if detail == null or base == null or _team_id.is_empty():
		_flow.queue_free()
		return
	var before: Dictionary = detail.call("boarding_state")
	check(bool(before.visible) and String(before.text).begins_with("Einsteigen: 0 von"), "vor dem Einsteigen: Streifen sagt '%s'" % before.text)
	check(bool(base.get("_pad_preview")) and base.is_visible_in_tree(), "Flugdeck zeigt die 3D-Basis als Landeplatz-Vorschau")
	# --- D1: Trupp einsteigen (der Knopf "Trupp einsteigen" ruft diesen Befehl) ---
	var board: Dictionary = _screen.call("request_operation", "board", {"craft_id": _craft_id, "fireteam_id": _team_id})
	if not bool(board.get("ok", false)):
		print("BOARD_RESULT ", board)
		board = _screen.call("request_operation", "base_board", {"craft_id": _craft_id, "fireteam_id": _team_id, "whole_fireteam": true})
	check(bool(board.get("ok", false)), "Einsteigen angenommen " + str(board.get("reason", "ok")))
	var seen := {"partial": false, "walking_text": false, "seat_walk": false, "model_visible": false, "ratio_mid": false, "match": true, "done": false,
		"people_ids": false, "max_walking": 0}
	var started: int = Time.get_ticks_msec()
	var frame := 0
	while Time.get_ticks_msec() - started < 90000 and not bool(seen.done):
		await process_frame
		frame += 1
		if frame % 3 != 0:
			continue
		_presenter.call("refresh")
		var state: Dictionary = detail.call("boarding_state")
		var snapshot_craft: Dictionary = Dictionary(_screen.call("get_operations_snapshot").get("selected_craft", {}))
		var expected: Dictionary = SHIP_DETAIL.boarding_summary(snapshot_craft)
		if String(state.text) != String(expected.text):
			seen.match = false
		seen.max_walking = maxi(int(seen.max_walking), int(expected.walking))
		if int(expected.aboard) < int(expected.total):
			seen.partial = true
			if String(state.text).contains("zum Schiff"):
				seen.walking_text = true
			var ratio: float = float(state.ratio)
			if ratio > 0.0 and ratio < 1.0:
				seen.ratio_mid = true
		for node: Node in detail.find_children("SeatStatus", "Label", true, false):
			if (node as Label).text.contains("Geht zum Schiff"):
				seen.seat_walk = true
		var ids: Array = base.call("get_boarding_person_ids")
		if not ids.is_empty():
			seen.people_ids = true
			var visuals: Dictionary = base.get("_person_visuals")
			for id: String in ids:
				if visuals.has(id) and (Dictionary(visuals[id]).model as Node3D).visible:
					seen.model_visible = true
		if int(expected.total) > 0 and int(expected.aboard) >= int(expected.total) and String(state.text).begins_with("Alle"):
			seen.done = true
	print("BOARDING_SEEN ", seen)
	check(bool(seen.partial), "waehrend des Einsteigens zeigt der Streifen einen Zwischenstand (nicht alle an Bord)")
	check(bool(seen.match), "Streifentext stimmt immer mit der Zaehlung aus dem Zustand ueberein")
	check(bool(seen.people_ids), "die 3D-Basis kennt die Leute, die zum Schiff gehen")
	check(bool(seen.model_visible), "in der Flugdeck-Vorschau sind die gehenden Leute als Figuren zu sehen")
	check(bool(seen.walking_text) or int(seen.max_walking) > 0, "der Streifen nennt, wer zum Schiff geht (max. %d)" % int(seen.max_walking))
	check(bool(seen.seat_walk), "Platzkarte nennt 'Geht zum Schiff'")
	check(bool(seen.done), "am Ende: 'Alle ... an Bord' mit vollem Balken")
	if bool(seen.done):
		var end_state: Dictionary = detail.call("boarding_state")
		check(is_equal_approx(float(end_state.ratio), 1.0), "Balken am Ende voll")
	await _liftoff(base)
	_flow.queue_free()
	await process_frame


# --- D2 ---
func _liftoff(base: Control) -> void:
	Engine.time_scale = 1.0
	var accepted: Dictionary = _screen.call("request_operation", "accept_job", {"job_id": "satellite_recovery"})
	var destination: Dictionary = _screen.call("request_operation", "select_destination", {"location_id": "satellite_crash", "job_id": "satellite_recovery"})
	print("D2_SETUP ", accepted.get("ok", false), " ", destination.get("ok", false))
	for i in 20:
		await process_frame
	_presenter.call("refresh")
	for i in 6:
		await process_frame
	var star_map: Control = _flow.get("_star_map_screen") as Control
	check(star_map != null and not star_map.visible and String(_flow.get("_current_meta_view")) == "homebase", "vor dem Abheben: Basis ist die Ansicht")
	var armed_probe: bool = bool(base.call("arm_liftoff", _craft_id))
	base.call("cancel_liftoff")
	check(armed_probe == not _reduced(), "Abhebe-Darstellung ist %s (Bewegungen reduzieren = %s)" % ["moeglich" if armed_probe else "aus", str(_reduced())])
	var result: Dictionary = _screen.call("request_operation", "start", {"craft_id": _craft_id})
	print("D2_START ", result)
	var t0: int = Time.get_ticks_msec()
	await process_frame
	var travel: Dictionary = _flow.call("get_singleplayer_snapshot").get("space_travel", {})
	check(String(travel.get("phase", "grounded")) != "grounded", "Regelzustand aendert sich sofort: Flug %s" % String(travel.get("phase", "?")))
	if _reduced():
		for i in 4:
			await process_frame
		check(String(_flow.get("_current_meta_view")) == "star_map" and star_map.visible, "reduzierte Bewegung: Sternkarte sofort")
		check(not bool(base.call("is_liftoff_running")), "reduzierte Bewegung: keine Abhebe-Darstellung")
		check(not bool(_flow.call("is_liftoff_warp_active")), "reduzierte Bewegung: kein Warp-Uebergang")
		return
	check(String(_flow.get("_current_meta_view")) == "homebase" and not star_map.visible, "direkt nach Abheben: noch die Basis, Sternkarte noch nicht da")
	# Im Flug (Basisansicht noch offen): Daten und Anzeige sagen, dass alle mitfliegen.
	var presence: Dictionary = _flow.get("_singleplayer_runtime").call("get_base_personnel_runtime").call("get_payload_presence", _craft_id)
	check(int(presence.member_count) > 0 and int(presence.aboard_count) == int(presence.member_count), "Daten: alle Trupp-Mitglieder sind an Bord des fliegenden Schiffs (%s)" % str(presence))
	_presenter.call("refresh")
	await process_frame
	var flight: Dictionary = _presenter.find_child("ShipDetail", true, false).call("boarding_state")
	check(String(flight.text).begins_with("Im Flug") and bool(flight.visible), "im Flug zeigt das Flugdeck '%s'" % flight.text)
	var wrong_seat := false
	var right_seat := false
	for node: Node in _presenter.find_child("ShipDetail", true, false).find_children("SeatStatus", "Label", true, false):
		wrong_seat = wrong_seat or (node as Label).text.contains("Nicht an Bord")
		right_seat = right_seat or (node as Label).text.contains("Im Flug") or (node as Label).text.contains("An Bord")
	check(right_seat and not wrong_seat, "im Flug steht auf den Platzkarten nie 'Nicht an Bord'")
	var legacy: Control = _presenter.find_child("FlightdeckReadiness", true, false) as Control
	check(legacy == null or not legacy.visible, "im Flug erscheint die alte Zeile 'Kraefte an Bord' nicht")
	var roster_wrong := false
	for node: Node in _presenter.find_children("*", "Label", true, false):
		if (node as Label).is_visible_in_tree() and (node as Label).text.contains("Nicht an Bord"):
			roster_wrong = true
	check(not roster_wrong, "im Flug steht nirgends im Flugdeck 'Nicht an Bord' (Platz und Personalliste)")
	var peak := {"running": false, "height": 0.0, "min_scale": 1.0, "tilt": 0.0, "haze": false, "frames": 0, "y0": INF, "y_half": INF, "y_late": INF, "view_h": 0.0}
	var t_star: int = -1
	var t_warp: int = -1
	var warp_flash_at_star := 0.0
	var warp_max_progress := 0.0
	var star_before_warp := false
	var was_homebase_whole_time := true
	while Time.get_ticks_msec() - t0 < 8000:
		var warp: Control = _flow.call("get_liftoff_warp")
		if warp != null:
			if t_warp < 0:
				t_warp = Time.get_ticks_msec() - t0
				star_before_warp = star_map.visible
			warp_max_progress = maxf(warp_max_progress, float(warp.get("progress")))
		var state: Dictionary = base.call("get_liftoff_state")
		if int(peak.frames) % 25 == 0:
			print("LIFTOFF_SAMPLE t=%d view=%s state=%s" % [Time.get_ticks_msec() - t0, String(_flow.get("_current_meta_view")), str(state)])
		if bool(state.get("running", false)):
			peak.running = true
			peak.frames = int(peak.frames) + 1
			peak.height = maxf(float(peak.height), float(state.height))
			peak.min_scale = minf(float(peak.min_scale), float(state.scale))
			peak.tilt = maxf(float(peak.tilt), float(state.tilt_degrees))
			peak.haze = bool(peak.haze) or bool(state.haze)
			if state.has("screen_y"):
				peak.view_h = float(state.view_height)
				if is_inf(float(peak.y0)):
					peak.y0 = float(state.screen_y)
				if is_inf(float(peak.y_half)) and float(state.progress) >= 0.5:
					peak.y_half = float(state.screen_y)
				if float(state.progress) >= 0.9:
					peak.y_late = float(state.screen_y)
			if star_map.visible:
				was_homebase_whole_time = false
		if star_map.visible and t_star < 0:
			t_star = Time.get_ticks_msec() - t0
			var flash: ColorRect = warp.get_node_or_null("Flash") as ColorRect if warp != null else null
			warp_flash_at_star = flash.color.a * warp.modulate.a if flash != null else 0.0
			break
		await process_frame
	print("LIFTOFF_PEAK ", peak, " star_map_after_ms=", t_star)
	check(bool(peak.running) and int(peak.frames) > 10, "Schiff hebt in der Basis ab (%d Bilder)" % int(peak.frames))
	check(float(peak.height) > 5.0, "Schiff steigt sichtbar (hoechstens %.1f Einheiten ueber dem Platz)" % float(peak.height))
	var view_h: float = maxf(float(peak.view_h), 1.0)
	check(not is_inf(float(peak.y0)) and not is_inf(float(peak.y_half)) and float(peak.y0) - float(peak.y_half) >= 0.25 * view_h, "Mitte des Abhebens: Schiff ist auf dem Bild deutlich hoeher (%.0f px von %.0f px Bildhoehe)" % [float(peak.y0) - float(peak.y_half), view_h])
	check(not is_inf(float(peak.y_late)) and float(peak.y0) - float(peak.y_late) >= 0.7 * view_h, "kurz vor Schluss: Schiff ist weitgehend oben aus dem Bild (%.0f px)" % (float(peak.y0) - float(peak.y_late)))
	check(float(peak.min_scale) < 0.7, "Schiff wird kleiner (Massstab %.2f)" % float(peak.min_scale))
	check(float(peak.tilt) > 3.0, "Schiff kippt leicht (%.1f Grad)" % float(peak.tilt))
	check(bool(peak.haze), "sparsamer Abgasdunst laeuft")
	print("LIFTOFF_WARP t_warp=%d t_star=%d max_progress=%.2f flash_at_star=%.2f" % [t_warp, t_star, warp_max_progress, warp_flash_at_star])
	check(t_warp >= 1500 and t_warp <= 2600, "E5: Warp-Uebergang beginnt nach dem Abheben, nach hoechstens 2,5 s (%d ms)" % t_warp)
	check(not star_before_warp, "E5: vor dem Warp war die Sternkarte noch nicht sichtbar")
	check(t_star > t_warp and t_star - t_warp <= 2600, "E5: Sternkarte erscheint nach dem Warp, der hoechstens 2,5 s dauert (%d ms)" % (t_star - t_warp))
	check(warp_max_progress >= 0.99 and warp_flash_at_star > 0.9, "E5: Sternkarte erscheint unter dem Blitz (Deckung %.2f)" % warp_flash_at_star)
	check(was_homebase_whole_time, "waehrend des Abhebens war die Sternkarte nicht schon sichtbar")
	var last: Dictionary = Dictionary(base.call("get_liftoff_state").get("last", {}))
	for i in 30:
		await process_frame
	last = Dictionary(base.call("get_liftoff_state").get("last", {}))
	check(bool(last.get("finished", false)) or not bool(base.call("is_liftoff_running")), "Abhebe-Darstellung ist am Ende aufgeraeumt")
	var t_fade := Time.get_ticks_msec()
	while bool(_flow.call("is_liftoff_warp_active")) and Time.get_ticks_msec() - t_fade < 1000:
		await process_frame
	check(not bool(_flow.call("is_liftoff_warp_active")), "E5: Warp-Uebergang ist danach ausgeblendet und entfernt (%d ms)" % (Time.get_ticks_msec() - t_fade))

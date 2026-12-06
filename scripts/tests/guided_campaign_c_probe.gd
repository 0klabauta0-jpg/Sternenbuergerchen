extends "res://scripts/tests/campaign_first_sortie_player_path_probe.gd"
## Probe Block C (Spielfluss 30.11.): folgt der Fuehrungskette (data/campaign_hint_arrows.json) durch Mission 1 einer NEUEN Kampagne.
## Je Schritt: aktiven Hinweis lesen -> Ziel des Pfeils finden -> ausloesen (pressed / Auswahl) -> auf den naechsten Hinweis warten.
## Wo der Pfeil kein Ziel hat (nur Karte) oder die Handlung keinen Knopf hat (Kartenklick, Ziehen), loest die Probe die Handlung
## so aus wie die vorhandenen Ablaufproben (request_operation / Steuerung) und zaehlt das als "Ersatzhandlung".
## Prueft dabei laufend: hoechstens EIN Hinweis sichtbar (ein Pfeil oder eine Karte, nie Pfeil und Eckwinkel zugleich).
## Abschlusszeilen: GUIDED_C_STEPS ... und GUIDED_CAMPAIGN_C passed=%d failed=%d
const ARROW_SCRIPT: GDScript = preload("res://scripts/ui/campaign_hint_arrow.gd")
const HINTS_SCRIPT: GDScript = preload("res://scripts/meta/campaign_hint_arrows.gd")

var _tut: Control = null
var _arrows: RefCounted = null
var _arrow: Control = null
var _seen: Array[String] = []
var _with_arrow: Dictionary = {}
var _card_only: Dictionary = {}
var _fallbacks: Array[String] = []
var _pressed: Array[String] = []
var _max_visible := 0
var _covered: Dictionary = {}
var _observations := 0
## Beschriftung des Schiffsknopfs im Schritt m1_lift (Playtest 06.12.2026, Punkt 13: "Abheben" statt "Rückzug").
var _lift_button_text := ""


# --- Beobachtung -------------------------------------------------------------------------------------------------------

func _active() -> String:
	return String(_arrows.call("get_active_hint_id")) if _arrows != null else ""


func _visible_hint_count() -> int:
	var count := 0
	for node: Node in root.find_children("*", "Control", true, false):
		if node.get_script() == ARROW_SCRIPT and bool(node.call("has_content")):
			count += 1
	# Runde 2: auch die Kampagnenkarten zaehlen. Auftragskarte der Basis und Eckwinkel an der Leiste gehoeren zusammen (eine Fuehrung);
	# die alte Kampagnenkarte ausserhalb der Basis (CampaignGuidance mit Text) zaehlt extra.
	var highlight: Rect2 = _tut.call("get_hint_highlight_rect") if _tut != null else Rect2()
	var step_card: Control = _flow.find_child("Auftragskarte", true, false) as Control
	# Usability M1 (B2): bleibt die Hinweiskarte ueber einem offenen Fenster stehen, ersetzt der Eckwinkel ihren Pfeil (eine Fuehrung).
	var corners_for_card: bool = highlight.has_area() and bool(_arrow.call("has_content")) and not bool(_arrow.call("is_showing"))
	if (highlight.has_area() and not corners_for_card) or (step_card != null and step_card.is_visible_in_tree()):
		count += 1
	var strip: Control = _tut.get_node_or_null("CampaignGuidance") as Control if _tut != null else null
	var strip_text: Control = _tut.get("_guidance") as Control if _tut != null else null
	if strip != null and strip.is_visible_in_tree() and strip_text != null and strip_text.is_visible_in_tree():
		count += 1
	if count > 1:
		print("GUIDED_C_ZWEI_KARTEN pfeil/karte=%s auftragskarte=%s eckwinkel=%s alte_karte=%s" % [str(_arrow.call("has_content")), str(step_card != null and step_card.is_visible_in_tree()), str(highlight.has_area()), str(strip != null and strip.is_visible_in_tree())])
	return count


## Runde 2: Die Hinweiskarte darf kein sichtbares, klickbares Control verdecken (ausser dem eigenen Ziel und ihren eigenen Knoepfen).
func _card_covers_buttons() -> Array:
	var covered: Array = []
	var card: Rect2 = _arrow.call("get_card_rect")
	if card.has_area():
		covered.append_array(_rect_covers_buttons(card, false))
	# Runde 3: auch der Pfeil selbst schneidet keinen fremden Knopf (Ziel, es ueberdeckende Knoepfe und Kantennachbarn zaehlen nicht).
	var layout: Dictionary = _arrow.call("get_layout_snapshot")
	if bool(_arrow.call("is_showing")) and not bool(layout.get("corners", false)) and Rect2(layout.get("bounds", Rect2())).has_area():
		for button_name: Variant in _rect_covers_buttons(Rect2(layout.bounds), true):
			covered.append("Pfeil:" + String(button_name))
	return covered


func _rect_covers_buttons(area: Rect2, arrow_mode: bool) -> Array:
	var covered: Array = []
	var target: Control = _arrows.call("get_active_target")
	var target_rect: Rect2 = target.get_global_rect().grow(-1.0) if target != null else Rect2()
	for node: Node in root.find_children("*", "BaseButton", true, false):
		var button: BaseButton = node
		if button.disabled or not button.is_visible_in_tree() or button == target or _arrow.is_ancestor_of(button):
			continue
		var rect: Rect2 = button.get_global_rect()
		var parent: Node = button.get_parent()
		while parent != null and rect.has_area():
			if parent is Control and (parent as Control).clip_contents:
				rect = rect.intersection((parent as Control).get_global_rect())
			parent = parent.get_parent()
		if arrow_mode:
			if target_rect.has_area() and rect.grow(-1.0).abs().intersects(target_rect):
				continue
			rect = rect.grow(-1.0)
		if rect.has_area() and rect.intersects(area):
			covered.append(String(button.name))
	return covered


func _observe(label: String) -> void:
	_observations += 1
	var count: int = _visible_hint_count()
	_max_visible = maxi(_max_visible, count)
	if count > 1:
		_check(false, "Hoechstens ein Hinweis sichtbar (%s: %d)" % [label, count])
	var id: String = _active()
	if id.is_empty():
		return
	if not _seen.has(id) or _observations % 10 == 0:
		var covered: Array = _card_covers_buttons()
		if not covered.is_empty():
			var key: String = id + ":" + ",".join(PackedStringArray(covered))
			if not _covered.has(key):
				_covered[key] = true
				print("GUIDED_C_VERDECKT %s karte=%s knoepfe=%s" % [id, str(_arrow.call("get_card_rect")), str(covered)])
	if not _seen.has(id):
		_seen.append(id)
		var step: Dictionary = _arrows.call("get_active_step")
		var target: Control = _arrows.call("get_active_target")
		print("GUIDED_C_STEP %s %s/%s ziel=%s text='%s' (%s)" % [id, str(step.get("index", "?")), str(step.get("count", "?")), str(target.name) if target != null else "-", String(_arrows.call("get_active_text")), label])
	var target_now: Control = _arrows.call("get_active_target")
	if target_now != null:
		_with_arrow[id] = String(target_now.name)
	elif not bool(Dictionary(_arrows.call("get_active_step")).get("wait", false)) and not _with_arrow.has(id):
		_card_only[id] = String(_arrows.call("get_active_text"))


## Wartet (Wanduhr) bis `predicate` gilt, beobachtet dabei alle 15 Bilder die Fuehrung.
func _wait_guided(predicate: Callable, milliseconds: int, label: String) -> bool:
	var deadline: int = Time.get_ticks_msec() + milliseconds
	var frame := 0
	while Time.get_ticks_msec() < deadline:
		if frame % 15 == 0:
			_observe(label)
		frame += 1
		if bool(predicate.call()):
			_observe(label)
			return true
		await process_frame
	_observe(label)
	return false


func _wait_hint(id: String, milliseconds: int = 10000) -> bool:
	return await _wait_guided(func(): return _active() == id, milliseconds, "warte " + id)


## Drueckt das Ziel des aktiven Pfeils (Knopf: pressed, Auswahlfeld: erster Eintrag). false: kein druckbares Ziel.
func _press_active() -> bool:
	var target: Control = _arrows.call("get_active_target")
	if target == null or not target.is_visible_in_tree():
		return false
	if target is OptionButton:
		var chooser: OptionButton = target
		if chooser.item_count < 2:
			return false
		chooser.select(1)
		chooser.item_selected.emit(1)
	elif target is BaseButton:
		if (target as BaseButton).disabled:
			return false
		(target as BaseButton).pressed.emit()
	else:
		return false
	_pressed.append("%s:%s" % [_active(), String(target.name)])
	return true


func _fallback(label: String) -> void:
	_fallbacks.append("%s (%s)" % [label, _active()])
	print("GUIDED_C_ERSATZ ", label, " aktiv=", _active())


# --- Basis -------------------------------------------------------------------------------------------------------------

func _job_status_of(job: String) -> String:
	return String(Dictionary(Dictionary(_campaign().get("jobs", {})).get(job, {})).get("status", ""))


func _fuel_is_full() -> bool:
	var supply: Dictionary = _supply()
	return float(Dictionary(supply.get("fuel_by_craft_id", {})).get(_craft_id, 0.0)) >= float(supply.get("fuel_capacity", 1.0)) - 0.001


## Folgt der Kette in der Basis bis zum Abheben. Jeder Schritt: hoechstens 8 Druecke auf das jeweilige Pfeilziel.
func _follow_base() -> bool:
	var guard := 0
	var last_key := ""
	var repeats := 0
	while guard < 60:
		guard += 1
		await _wait_guided(func(): return not _active().is_empty(), 6000, "basis")
		var id: String = _active()
		var now_target: Control = _arrows.call("get_active_target")
		var key: String = id + "/" + (String(now_target.name) if now_target != null else "-")
		repeats = repeats + 1 if key == last_key else 0
		last_key = key
		if repeats >= 4 and id != "m1_boarding":
			# Derselbe Pfeil nach 4 Druecken unveraendert: Schritt per Ersatzhandlung erledigen und weiter.
			_fallback("Schritt haengt bei " + key)
			match id:
				"equip_weapon":
					_screen.call("request_operation", "navigate", {"mode": "squad"})
					await _wait_frames_c(20)
					var slot: Control = _screen.get("_operations_presenter").get("_inventory_panel").get("_slots").get_node_or_null("InventorySlot_weapon_1") as Control
					if slot != null: slot.emit_signal("payload_dropped", {"source_container_id": "base:homebase", "item_id": "pistol"})
				"refuel_ship":
					_screen.call("request_operation", "refuel", {"craft_id": _craft_id, "amount": 9999})
				"board_ship":
					_screen.call("request_operation", "board", {"craft_id": _craft_id, "fireteam_id": _team_id})
				"accept_job":
					_screen.call("request_operation", "accept_job", {"job_id": "satellite_recovery"})
			repeats = 0
			await _wait_frames_c(20)
			continue
		if id in ["m1_jump", "m1_approach"] or bool(_craft(_flow.call("get_singleplayer_snapshot")).get("busy", false)) and id.is_empty():
			return true
		match id:
			"":
				_check(false, "Basis: kein Hinweis aktiv (Kette abgerissen)")
				return false
			"equip_weapon":
				var target: Control = _arrows.call("get_active_target")
				if target != null and target.has_signal("payload_dropped"):
					target.emit_signal("payload_dropped", {"source_container_id": "base:homebase", "item_id": "pistol"})
					_pressed.append("equip_weapon:%s (Ziehen)" % String(target.name))
				elif not _press_active():
					_fallback("Ausruesten per Ziehen")
					_screen.call("request_operation", "navigate", {"mode": "squad"})
			"refuel_ship":
				var target: Control = _arrows.call("get_active_target")
				if target != null and String(target.name) == "RefuelCraft":
					for i in 40:
						if _fuel_is_full(): break
						(target as Button).pressed.emit()
						await _wait_frames_c(3)
					_pressed.append("refuel_ship:RefuelCraft")
				elif not _press_active():
					_fallback("Tanken")
					_screen.call("request_operation", "refuel", {"craft_id": _craft_id})
			"board_ship":
				var board_target: Control = _arrows.call("get_active_target")
				var is_board: bool = board_target != null and String(board_target.name) == "BoardFireteam"
				var pressed_board: bool = _press_active()
				if is_board:
					await _wait_frames_c(30)
					var personnel: Node = _runtime.call("get_base_personnel_runtime")
					var people: Array = personnel.call("get_snapshot").get("units", []) if personnel != null else []
					var light: Dictionary = Dictionary(Dictionary(_screen.call("get_operations_snapshot", false)).get("selected_craft", {}))
					var feedback: Node = _flow.find_child("OperationsFeedback", true, false)
					print("GUIDED_C_DEBUG board pressed=%s people=%s has_payload=%s aboard=%s/%s status=%s feedback=%s" % [str(pressed_board), str(people.map(func(p): return "%s:%s:%s" % [p.get("unit_id"), p.get("status"), p.get("craft_id")])), str(light.get("has_payload")), str(light.get("aboard_count")), str(light.get("passenger_count")), str(light.get("status")), str(feedback.get("text")) if feedback != null else "-"])
					await _wait_guided(func(): return _active() != "board_ship" or _base_crew_ready(), 90000, "einsteigen")
			"m1_boarding":
				# Warteschritt: die Leute gehen wirklich zum Schiff (wie im Spiel).
				await _wait_guided(func(): return _base_crew_ready() or _active() != "m1_boarding", 90000, "einsteigen")
			"take_off":
				if not _press_active():
					_fallback("Abheben")
					_screen.call("request_operation", "start", {"craft_id": _craft_id})
				return await _wait_guided(func(): return String(_space().get("phase", "")) == "orbit", 20000, "abheben")
			_:
				if not _press_active():
					_fallback("Basisschritt " + id)
					if id == "accept_job":
						_screen.call("request_operation", "accept_job", {"job_id": "satellite_recovery"})
		await _wait_frames_c(12)
	return _check(false, "Basis: Kette nach 60 Schritten nicht beim Abheben")


func _wait_frames_c(count: int) -> void:
	for i in count:
		await process_frame


# --- Flug, Einsatz, Rueckflug ------------------------------------------------------------------------------------------

func _follow_flight() -> bool:
	var destination := "satellite_crash"
	var destination_orbit := String(Dictionary(_space().get("location_orbits", {})).get(destination, ""))
	_flow.call("_show_star_map")
	_check(await _wait_hint("m1_jump"), "Nach dem Abheben zeigt die Kette 'm1_jump' (Sternkarte)")
	# Ziel anklicken (PlanetSite_), dann Start (StartCourse): bis zu 4 Druecke auf das jeweilige Pfeilziel.
	var jumping := func(): return String(_space().get("phase", "")) in ["quantum", "stopped"] or String(_space().get("orbit_id", "")) == destination_orbit
	for i in 4:
		# Runde 2: bis zu 4 s auf ein Pfeilziel warten (PlanetSite erscheint erst, wenn die Karte steht).
		await _wait_guided(func(): return _arrows.call("get_active_target") != null or bool(jumping.call()), 4000, "sprung-ziel")
		if bool(jumping.call()) or not _press_active(): break
		await _wait_guided(jumping, 1500, "sprung-knopf")
	if not bool(jumping.call()):
		_fallback("Sprung ins Ziel (Sternkarte: Ziel anklicken und Start)")
		_screen.call("request_operation", "space_start_quantum", {"craft_id": _craft_id, "target_orbit_id": destination_orbit, "request_id": "guided-c:jump"})
	if not _check(await _wait_guided(func(): return String(_space().get("phase", "")) == "orbit" and String(_space().get("orbit_id", "")) == destination_orbit, 30000, "sprung"), "Zielorbit erreicht"):
		return false
	_flow.call("_show_star_map")
	_check(await _wait_hint("m1_approach"), "Im Zielorbit zeigt die Kette 'm1_approach' (Orbit erklaert)")
	var approaching := func(): return _flow.get("_active_mission") != null or String(_space().get("phase", "")) == "approach" or String(Dictionary(_space().get("orbit_transit", {})).get("status", "")) == "flying"
	for i in 4:
		if bool(approaching.call()) or not _press_active(): break
		await _wait_guided(approaching, 2000, "anflug-knopf")
		# Runde 2 (Befund c): was bewirkt der Klick auf den Ort im Orbit?
		var sm: Node = _flow.get("_star_map_screen")
		var begin: Button = sm.find_child("BeginApproach", true, false) as Button if sm != null else null
		print("GUIDED_C_ANFLUG_DEBUG selected_location=%s begin_visible=%s begin_disabled=%s begin_tree=%s destinations=%s phase=%s orbit=%s" % [String(_campaign().get("selected_location_id", "")), str(begin.visible) if begin != null else "-", str(begin.disabled) if begin != null else "-", str(begin.is_visible_in_tree()) if begin != null else "-", str(sm.get("_destination_ids")) if sm != null else "-", String(_space().get("phase", "")), String(_space().get("orbit_id", ""))])
	if not await _wait_guided(approaching, 6000, "anflug"):
		_fallback("Anflug starten")
		var star_map: Node = _flow.get("_star_map_screen")
		if star_map != null and star_map.has_method("_on_location_activated"):
			star_map.call("_on_location_activated", destination)
		print("GUIDED_C_ZIEL ", var_to_str(_screen.call("request_operation", "select_destination", {"location_id": destination, "job_id": "satellite_recovery"})).replace("\n", " "))
		var approach: Dictionary = await _begin_orbit_approach("satellite_recovery", destination)
		print("GUIDED_C_ANFLUG ", var_to_str(approach).replace("\n", " "))
	if not _check(await _wait_guided(func(): return _flow.get("_active_mission") != null, 180000, "einsatz laedt"), "Einsatz geladen"):
		return false
	_flow.call("_show_mission")
	var mission: Node = _flow.get("_active_mission")
	var controller: Node = mission.get_node("TacticalController")
	if not _check(await _wait_guided(func(): return String(Dictionary(controller.call("_find_mission_dropship_card_entry", _craft_id)).get("state", "")) == "waiting", 30000, "schiff wartet"), "Schiff wartet ueber dem Einsatzort"):
		return false
	if _pilot_disembarks_in_fixture() and not bool(controller.call("_is_pilot_disembark_selected", _craft_id)):
		controller.call("request_campaign_pilot_disembark_toggle", _craft_id)
	# Landen: Pfeil auf "Landezone waehlen", dann Kartenklick (Ersatz), dann Pfeil auf "Landen".
	_check(await _wait_hint("m1_land"), "Im Einsatz zeigt die Kette 'm1_land'")
	if not _press_active():
		_fallback("Landezone waehlen")
		controller.call("_on_mission_dropship_card_set_lz_pressed", _craft_id)
	var map = MAP.load_from_file(MAP_PATH)
	var view: Node = mission.get_node("Primary3DView")
	var lz: Vector2 = _landing_target(map)
	view.call("focus_world_position", lz)
	await _wait_frames_c(4)
	_fallback("Landezone auf der Karte anklicken")
	_check(bool(controller.call("_place_lz_from_screen_position", view.call("world_to_screen_position", lz))), "Landezone gesetzt")
	await _wait_guided(func():
		var t: Control = _arrows.call("get_active_target")
		return t != null and String(t.name) == "drop", 4000, "landen-knopf")
	if not _press_active():
		_fallback("Landen")
		controller.call("_on_mission_dropship_card_drop_pressed", _craft_id)
	if not _check(await _wait_guided(func(): return _all_crew_deployed(controller), 40000, "absetzen"), "Trupp ist abgesetzt"):
		return false
	await _after_crew_dropped(mission)
	# Trupp waehlen.
	if await _wait_hint("m1_select", 8000):
		if not _press_active():
			_fallback("Trupp waehlen (Truppkarte)")
			controller.call("_set_selected_fireteams", PackedStringArray([_team_id]), false)
	else:
		controller.call("_set_selected_fireteams", PackedStringArray([_team_id]), false)
	await _wait_guided(func(): return _active() != "m1_select", 4000, "trupp gewaehlt")
	# Wegpunkt: Pfeil auf "Bewegen"; der Wegpunkt selbst ist ein Rechtsklick auf die Karte (Ersatz).
	if _active() == "m1_waypoint":
		_press_active()
	_observe("vor dem Daten-Bergen")
	if not await _move_and_use(mission, "satellite_data", "secure_satellite", MAP_PATH):
		return false
	await _after_data_secured(mission)
	_fallback("Daten bergen (Benutzen der Datenstelle)")
	_check(await _wait_guided(func(): return _active() in ["m1_mount", "m1_lift"] or _departed(), 10000, "nach daten"), "Nach dem Bergen zeigt die Kette 'Aufsitzen'/'Abheben' (aktiv '%s')" % _active())
	# Runde 2 (Befund b): Zustand des Knopfs "Einsteigen" (board) nach dem Datenbergen.
	var panel: Node = mission.find_child("MissionDropshipPanel", true, false)
	var board_button: Button = panel.find_child("board", true, false) as Button if panel != null else null
	print("GUIDED_C_AUFSITZEN_DEBUG board_vorhanden=%s sichtbar=%s gesperrt=%s geparkt=%s karte=%s pending=%s gewaehlte_karte=%s" % [str(board_button != null), str(board_button.is_visible_in_tree()) if board_button != null else "-", str(board_button.disabled) if board_button != null else "-", str(controller.call("_is_parked_campaign_dropship", _craft_id)), String(Dictionary(controller.call("_find_mission_dropship_card_entry", _craft_id)).get("state", "?")), str(controller.call("_is_network_dropship_command_pending", _craft_id)) if controller.has_method("_is_network_dropship_command_pending") else "-", str(panel.find_child("CraftSelector", true, false).get("selected")) if panel != null and panel.find_child("CraftSelector", true, false) != null else "-"])
	if _active() == "m1_mount" and not _press_active():
		_fallback("Aufsitzen")
		controller.call("request_campaign_extraction", _craft_id)
	await _wait_guided(func(): return _departed() or _active() == "m1_lift", 150000, "aufsitzen")
	if _active() == "m1_lift" and not _departed():
		var lift_target: Control = _arrows.call("get_active_target")
		_lift_button_text = String((lift_target as Button).text) if lift_target is Button else ""
		print("GUIDED_C_LIFT_BUTTON '%s'" % _lift_button_text)
		await _capture("einsatz_abheben_knopf")
		if not _press_active():
			_fallback("Abheben im Einsatz")
	if not _check(await _wait_guided(func(): return _departed(), 90000, "abheben im einsatz"), "Schiff hebt nach dem Aufsitzen ab"):
		return false
	return await _after_mission_lift()


## Haken fuer Unterklassen (Bildbelege/Pruefungen im laufenden Einsatz): Trupp abgesetzt (fern vom Satelliten) und Daten gesichert (am Satelliten).
func _after_crew_dropped(_mission: Node) -> void:
	pass


func _after_data_secured(_mission: Node) -> void:
	pass


## Nach dem Abheben vom Einsatzort: mit den Daten direkt nach Polisa (Sprung, Anflug, Landung, Hochladen). Unterklassen pruefen zusaetzlich.
func _after_mission_lift() -> bool:
	# Playtest 06.12.2026 (Punkt 13): mit den Daten DIREKT vom Einsatzort nach Polisa (vorher: erst zur Heimatbasis, Entscheidung 01.12.2026).
	var home_orbit := String(Dictionary(_space().get("location_orbits", {})).get("homebase", ""))
	var polisa_orbit := String(Dictionary(_space().get("location_orbits", {})).get("polisa", ""))
	var site_orbit := String(Dictionary(_space().get("location_orbits", {})).get("satellite_crash", ""))
	if not _check(await _wait_guided(func(): return String(_space().get("phase", "")) == "orbit", 60000, "orbit nach einsatz"), "Nach dem Abheben im Orbit des Einsatzorts"):
		return false
	_check(String(_space().get("orbit_id", "")) == site_orbit, "Orbit ist der des Satelliten (%s)" % String(_space().get("orbit_id", "")))
	_check(_job_status_of("satellite_recovery") == "pending_upload", "Auftrag wartet aufs Hochladen (Status %s)" % _job_status_of("satellite_recovery"))
	_flow.call("_show_star_map")
	_check(await _wait_hint("m1_polisa_jump"), "P13: nach dem Einsatz fuehrt die Kette direkt nach Polisa ('m1_polisa_jump', aktiv '%s')" % _active())
	_check(not _seen.has("m1_fly_home"), "P13: kein Schritt 'Rückflug zur Heimatbasis' mehr")
	var star_map: Node = _flow.get("_star_map_screen")
	var course_ok: bool = await _wait_guided(func():
		var target: Control = _arrows.call("get_active_target")
		return target != null and String(target.name) == "StartCourse" and not (target as Button).disabled, 4000, "polisakurs")
	_check(course_ok, "P13: Kurs nach Polisa ist vorgemerkt, der Pfeil zeigt auf 'Start'")
	var pending: Dictionary = Dictionary(star_map.get("_pending_jump")) if star_map != null else {}
	_check(String(pending.get("orbit_id", "")) == polisa_orbit, "P13: vorgemerktes Sprungziel ist der Polisa-Orbit (%s)" % str(pending))
	await _capture("sternkarte_nach_einsatz")
	if not _press_active():
		_fallback("Sprung nach Polisa (Sternkarte: Polisa anklicken und Start)")
		_screen.call("request_operation", "space_start_quantum", {"craft_id": _craft_id, "target_orbit_id": polisa_orbit, "request_id": "p13:polisa"})
	if not _check(await _wait_guided(func(): return String(_space().get("phase", "")) == "orbit" and String(_space().get("orbit_id", "")) == polisa_orbit, 45000, "polisasprung direkt"), "P13: Polisa-Orbit direkt vom Einsatzort erreicht"):
		return false
	_check(String(_craft(_flow.call("get_singleplayer_snapshot")).get("location_id", "")) != "homebase", "Das Schiff war nicht an der Heimatbasis")
	await _wait_frames_c(20)
	_check(await _wait_hint("m1_polisa_approach"), "Im Polisa-Orbit zeigt die Kette 'm1_polisa_approach'")
	# Wie der Spieler: Polisa anklicken (der Pfeil zeigt darauf, solange der Anflug noch nicht moeglich ist).
	for i in 3:
		if String(_campaign().get("selected_location_id", "")) == "polisa": break
		var target: Control = _arrows.call("get_active_target")
		if target != null and String(target.name) == "BeginApproach": break
		if star_map != null and star_map.has_method("_on_location_activated"):
			star_map.call("_on_location_activated", "polisa")
		await _wait_frames_c(6)
	_check(String(_campaign().get("selected_location_id", "")) == "polisa", "Polisa ist im Orbit als Ziel gewaehlt (%s)" % String(_campaign().get("selected_location_id", "")))
	return await _land_at_polisa_and_upload(home_orbit, polisa_orbit)


## Im Polisa-Orbit: Anflug, Landung, Weg zum Datenterminal, Hochladen, Rueckflug zur Basis und Mission 2.
func _land_at_polisa_and_upload(home_orbit: String, polisa_orbit: String) -> bool:
	var approach: Dictionary = _screen.call("request_operation", "space_begin_approach", {"craft_id": _craft_id, "location_id": "polisa"})
	print("GUIDED_C_POLISA_APPROACH ", var_to_str(approach).replace("\n", " "))
	if not _check(bool(approach.get("ok", false)), "Anflug auf Polisa nimmt an"):
		return false
	if not _check(await _wait_guided(func(): return is_instance_valid(_flow.get("_active_mission")), 60000, "polisa szene"), "Polisa-Szene laedt"):
		return false
	_flow.call("_show_mission")
	var pmission: Node = _flow.get("_active_mission")
	var pcontroller: Node = pmission.get_node("TacticalController")
	if not _check(await _wait_guided(func(): return String(Dictionary(pcontroller.call("_find_mission_dropship_card_entry", _craft_id)).get("state", "")) == "waiting", 60000, "polisa karte"), "Schiff wartet auf die Landewahl in Polisa"):
		return false
	var pmap = load("res://scripts/terrain/terrain_map_data.gd").load_from_file("res://maps/polisa_station.json")
	var pview: Node = pmission.get_node("Primary3DView")
	var ppad: Vector2 = pmap.get_marker_position("polisa_pad_01")
	pview.call("focus_world_position", ppad)
	pcontroller.call("_on_mission_dropship_card_set_lz_pressed", _craft_id)
	pcontroller.call("_place_lz_from_screen_position", pview.call("world_to_screen_position", ppad))
	pcontroller.call("_on_mission_dropship_card_drop_pressed", _craft_id)
	if not _check(await _wait_guided(func(): return bool(pcontroller.call("_is_parked_campaign_dropship", _craft_id)), 60000, "polisa landung"), "Schiff steht in Polisa"):
		return false
	_flow.call("select_location_view_craft", "polisa", _craft_id)
	_flow.call("_refresh_singleplayer_services")
	_runtime.call("observe_campaign_progress")
	# Usability M1 (A8): auf der Station je Handlung ein Schritt (Absetzen, Verwaltung, Terminal, Hochladen).
	if not _check(await _wait_guided(func(): return _active() in ["m1_polisa_drop", "m1_polisa_admin", "m1_polisa_walk", "m1_upload"], 10000, "polisa schritte"), "In Polisa fuehrt die Kette durch die Verwaltungsschritte (aktiv '%s')" % _active()):
		return false
	var station: Node = _flow.get("_polisa_station_screen")
	if station.find_child("AdminWalkToTerminal", true, false) == null:
		if not _press_active():
			_fallback("Verwaltung öffnen")
			station.call("_select_page", "administration")
	if not _check(await _wait_guided(func():
		var walk := station.find_child("AdminWalkToTerminal", true, false) as Button
		return walk != null and not walk.disabled
	, 30000, "verwaltung bereit"), "Abgesetzte Besatzung kann zum Terminal gehen"):
		return false
	var walk := station.find_child("AdminWalkToTerminal", true, false) as Button
	_check(await _wait_hint("m1_polisa_walk", 4000), "A8: Verwaltung offen: Schritt 'zum Datenterminal schicken' (aktiv '%s')" % _active())
	await _capture("polisa_verwaltung")
	if _arrows.call("get_active_target") != walk or not _press_active():
		_fallback("Zum Datenterminal gehen")
		walk.pressed.emit()
	if not _check(await _wait_guided(func():
		return bool(pcontroller.call("get_polisa_administration_access", _craft_id).get("ready", false))
	, 150000, "terminal erreicht"), "Besatzung erreicht das Datenterminal"):
		return false
	for i in 6:
		if _job_status_of("satellite_recovery") == "completed": break
		if not _press_active(): break
		await _wait_guided(func(): return false, 800, "hochladen")
	if _job_status_of("satellite_recovery") != "completed":
		_fallback("Hochladen")
		_flow.get("_polisa_station_screen").call("_request", "campaign_upload", {"job_id": "satellite_recovery"})
	_check(_job_status_of("satellite_recovery") == "completed", "Mission 1 abgeschlossen (Status %s)" % _job_status_of("satellite_recovery"))
	# Rueckflug von Polisa zur Heimatbasis, dann fuehrt die Kette zu Mission 2.
	var recall: Dictionary = pcontroller.call("request_campaign_extraction", _craft_id)
	if not _check(recall.get("ok", false), "Schiffsaktion ruft die Besatzung zurück (%s)" % str(recall)):
		return false
	if not _check(await _wait_guided(func():
		return bool(pcontroller.call("get_campaign_pilot_flight_guard", _craft_id).get("ok", false))
	, 150000, "polisa besatzung an bord"), "Besatzung kehrt zum Schiff zurück und steigt ein"):
		return false
	_runtime.call("request_operation", "return_homebase", {"craft_id": _craft_id, "service_location_id": "polisa"})
	await _wait_guided(func(): return String(_space().get("phase", "")) == "orbit" and String(_space().get("orbit_id", "")) == polisa_orbit, 90000, "polisa abflug")
	_screen.call("request_operation", "space_start_quantum", {"craft_id": _craft_id, "target_orbit_id": home_orbit, "request_id": "guided-c:home2"})
	if not _check(await _wait_guided(func(): return String(_space().get("phase", "")) == "orbit" and String(_space().get("orbit_id", "")) == home_orbit, 30000, "heimsprung 2"), "Mondorbit erreicht (zweiter Rueckflug)"):
		return false
	_screen.call("request_operation", "space_land_homebase", {"craft_id": _craft_id})
	if not _check(await _wait_guided(func():
		var craft: Dictionary = _craft(_flow.call("get_singleplayer_snapshot"))
		return String(craft.get("location_id", "")) == "homebase" and not bool(craft.get("busy", true)), 60000, "landung basis"), "Schiff wieder an der Basis"):
		return false
	_flow.call("_show_homebase")
	_runtime.call("observe_campaign_progress")
	_check(await _wait_hint("m2_accept", 15000), "Danach fuehrt die Kette zu Mission 2 ('m2_accept', aktiv '%s')" % _active())
	return true


## Bildbeleg (nur mit Umgebungsvariable GUIDED_C_CAPTURE_DIR und echtem Fenster): speichert das aktuelle Bild als PNG.
func _capture(file_name: String) -> void:
	var folder := OS.get_environment("GUIDED_C_CAPTURE_DIR")
	if folder.is_empty() or DisplayServer.get_name() == "headless":
		return
	var saved_scale := Engine.time_scale
	Engine.time_scale = 1.0
	for i in 20:
		_tut.call("refresh")
		await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var path := folder.path_join(file_name + ".png")
	print("GUIDED_C_CAPTURE %s %dx%d %s" % [path, image.get_width(), image.get_height(), error_string(image.save_png(path))])
	Engine.time_scale = saved_scale


func _run() -> void:
	HINTS_SCRIPT.reset_session_memory()
	# GUIDED_C_SIZE=1280x720: Bildbelege in kleinerer Aufloesung (Vorgabe 1920x1080).
	var size_text := OS.get_environment("GUIDED_C_SIZE")
	root.size = Vector2i(int(size_text.get_slice("x", 0)), int(size_text.get_slice("x", 1))) if size_text.contains("x") else Vector2i(1920, 1080)
	_configure_entry()
	_flow = FLOW.instantiate(); root.add_child(_flow)
	await process_frame
	_screen = _flow.get_node("HomebaseScreen"); _runtime = _flow.get("_singleplayer_runtime")
	_tut = _flow.get("_campaign_tutorial")
	if not _check(_tut != null, "Kampagnenfuehrung vorhanden"):
		await _finish(); return
	_arrows = _tut.call("get_hint_arrows")
	_arrow = _tut.call("get_hint_arrow")
	for i in 20: await process_frame
	var operations: Dictionary = _screen.call("get_operations_snapshot")
	var craft: Dictionary = operations.get("selected_craft", {})
	_craft_id = String(craft.get("id", "")); _pilot_id = String(craft.get("pilot_id", ""))
	for team: Dictionary in Array(operations.get("fireteams", [])):
		if not Array(team.get("members", [])).is_empty():
			_team_id = String(team.id)
			for unit: Dictionary in Array(team.members): _crew_ids.append(String(unit.id))
			break
	_screen.call("request_operation", "navigate", {"mode": "base"})
	_check(await _wait_hint("accept_job"), "Neues Spiel: erster Schritt 'accept_job'")
	var base_ok: bool = await _follow_base()
	_check(base_ok, "Basisteil der Kette bis zum Abheben gefolgt")
	_check(_seen.has("m1_boarding"), "Waehrend des Einsteigens stand die Wartekarte 'm1_boarding' (ohne Pfeil)")
	if base_ok:
		Engine.time_scale = 4.0
		await _follow_flight()
		Engine.time_scale = 1.0
	await _finish()


func _finish() -> void:
	var chain: Array = []
	var all_hints: Array = _arrows.call("get_hints") if _arrows != null else []
	for hint: Dictionary in all_hints:
		if String(hint.get("chain", "")) == "Mission 1":
			chain.append(String(hint.id))
	var unseen: Array = chain.filter(func(id: String): return not _seen.has(id))
	print("GUIDED_C_STEPS gesehen=%d von %d (Mission 1): %s" % [_seen.filter(func(id: String): return chain.has(id)).size(), chain.size(), str(_seen)])
	print("GUIDED_C_NICHT_GESEHEN ", str(unseen))
	print("GUIDED_C_MIT_PFEIL ", str(_with_arrow))
	print("GUIDED_C_OHNE_ZIEL %d %s" % [_card_only.size(), str(_card_only)])
	print("GUIDED_C_ERSATZHANDLUNGEN %d %s" % [_fallbacks.size(), str(_fallbacks)])
	print("GUIDED_C_GEDRUECKT %d %s" % [_pressed.size(), str(_pressed)])
	print("GUIDED_C_SICHTBAR max=%d beobachtet=%d" % [_max_visible, _observations])
	_check(_max_visible <= 1, "Immer hoechstens ein Hinweis sichtbar (max %d)" % _max_visible)
	print("GUIDED_C_VERDECKT_SUMME %d %s" % [_covered.size(), str(_covered.keys())])
	_check(_covered.is_empty(), "Hinweiskarte verdeckt in keinem Schritt einen sichtbaren, klickbaren Knopf (%d Faelle)" % _covered.size())
	if is_instance_valid(_flow):
		_flow.queue_free()
	await process_frame
	print("GUIDED_CAMPAIGN_C passed=%d failed=%d" % [_passed, _failed])
	quit(1 if _failed else 0)

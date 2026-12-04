extends "res://scripts/tests/playtest_bedienfaelle_landing_base.gd"
## Playtest 01.12.2026, Vorrang 1 (Fall 3 in docs/tasks/PLAYTEST_BEDIENFAELLE_2026_12_04.md):
## "Bei laufendem Einsatz einen klaren Rueckweg aus Basis/Sternenkarte zum bestehenden Einsatz anbieten. Der vorhandene
## Missionszustand bleibt massgeblich; kein neuer Einsatz durch den Rueckweg."
## Echter Kampagnenweg bis zur Landung auf satellite_crash_site, Trupp steht draussen. Dann nur ueber sichtbare Bedienung:
##  A) Einsatzleiste "Heimatbasis" -> Basis; der Einsatz bleibt dieselbe Instanz und laeuft weiter.
##  B) In der Basis gibt es einen sichtbaren, bedienbaren Knopf, der als Rueckweg zum Einsatz erkennbar ist (Text oder
##     Hinweis enthaelt "Einsatz"); er fuehrt in dieselbe Einsatzinstanz zurueck.
##  C) Basisleiste "Sternkarte" -> Sternkarte; dort gibt es ebenso einen erkennbaren Rueckweg zum Einsatz.
##  D) Bestandsweg "Ansehen: <Ort>" in der Sternkarte fuehrt in dieselbe Instanz zurueck (kein neuer Einsatz).
## Welche Stelle den Rueckweg traegt, ist eine Produktentscheidung (Task-Datei); B/C pruefen nur, dass es einen gibt.
## Solange sie offen ist, zaehlen fehlende Rueckwege in B/C nicht als Fehlschlag, sondern als "OFFEN (Produktentscheidung)".
## Echte Fehlschlaege bleiben "failed"; der Exit-Code ist ungleich null, solange etwas fehlschlaegt oder offen ist.
## Schreibt Kampagnenstaende nur in ein Wegwerfprofil (review2_isolated_user_guard).
## Schlusszeile: EINSATZ_RUECKWEG passed=N failed=M offen=K

const TASK_FILE := "docs/tasks/PLAYTEST_BEDIENFAELLE_2026_12_04.md"
var _open: int = 0

## Offener Punkt mit ausstehender Produktentscheidung: bestanden zaehlt normal, fehlend wird getrennt gefuehrt.
func _open_item(ok: bool, text: String) -> bool:
	if ok:
		return _check(true, text)
	_open += 1
	print("OFFEN (Produktentscheidung): " + text)
	return false

func _visible_buttons(host: Node) -> Array:
	var out: Array = []
	for node: Node in host.find_children("*", "BaseButton", true, false):
		var button := node as BaseButton
		if button.is_visible_in_tree() and not button.disabled:
			out.append(button)
	return out

func _label_of(button: BaseButton) -> String:
	var text := ""
	if button is Button: text = (button as Button).text
	return (text + " | " + button.tooltip_text).strip_edges()

func _return_candidates(host: Node) -> Array:
	var out: Array = []
	for button: BaseButton in _visible_buttons(host):
		var label := _label_of(button).to_lower()
		if label.contains("einsatz") and not label.contains("einsatz starten"):
			out.append(button)
	return out

func _mission_shown(mission: Node) -> bool:
	return String(_flow.get("_current_meta_view")) == "mission" and mission.visible and bool(mission.get_node("TacticalController").get("_tactical_ui_visible"))

func _try_return(host: Node, mission: Node, instance_id: int, started_at: int, label: String) -> void:
	var candidates: Array = _return_candidates(host)
	var texts: Array = []
	for button: BaseButton in _visible_buttons(host):
		var text := _label_of(button)
		if not text.is_empty() and texts.size() < 40: texts.append(text)
	print("RUECKWEG_", label, " sichtbare_knoepfe=", texts)
	if not _open_item(not candidates.is_empty(), "%s: sichtbarer, bedienbarer Rueckweg zum Einsatz vorhanden (%d Kandidaten)" % [label, candidates.size()]):
		return
	(candidates[0] as BaseButton).pressed.emit()
	await _refresh(mission.get_node("TacticalController"), 4)
	_check(_flow.get("_active_mission") == mission and mission.get_instance_id() == instance_id and int(_flow.get("_active_mission_started_at_msec")) == started_at and _mission_shown(mission),
		"%s: Rueckweg '%s' zeigt dieselbe Einsatzinstanz mit derselben Uhr" % [label, _label_of(candidates[0])])

func _refresh(controller: Node, frames: int = 3) -> void:
	for i in frames:
		await process_frame

func _run() -> void:
	if not await _prepare_campaign():
		await _end(); return
	if not _check(await _launch_and_land("satellite_recovery", "res://maps/satellite_crash_site.json"), "Echte Landung, Einsatz laeuft"): await _end(); return
	var mission: Node = _flow.get("_active_mission")
	var controller: Node = mission.get_node("TacticalController")
	var simulation: Node = mission.get_node("SimulationRoot")
	var instance_id: int = mission.get_instance_id()
	var started_at: int = int(_flow.get("_active_mission_started_at_msec"))
	await _refresh(controller, 4)

	# A) Einsatzleiste -> Heimatbasis
	var rail: Node = mission.find_child("EinsatzLeiste", true, false)
	var base_entry: Button = rail.call("entry_button", "base") if rail != null else null
	if not _check(base_entry != null and base_entry.is_visible_in_tree() and not base_entry.disabled, "A: Einsatzleiste zeigt 'Heimatbasis'"): await _end(); return
	base_entry.pressed.emit()
	await _refresh(controller, 6)
	var tick_a: int = int(simulation.call("get_tick"))
	await _refresh(controller, 10)
	_check(String(_flow.get("_current_meta_view")) == "homebase" and not mission.visible, "A: Basis ist sichtbar, der Einsatz ausgeblendet (%s)" % String(_flow.get("_current_meta_view")))
	_check(_flow.get("_active_mission") == mission and int(simulation.call("get_tick")) > tick_a, "A: derselbe Einsatz laeuft im Hintergrund weiter")

	# B) Rueckweg aus der Basis
	await _try_return(_screen, mission, instance_id, started_at, "B Basis")

	# C) Basis -> Sternkarte -> Rueckweg
	if _mission_shown(mission):
		base_entry.pressed.emit()
		await _refresh(controller, 6)
	var map_entry: BaseButton = _screen.find_child("Navigate_map", true, false) as BaseButton
	if not _check(map_entry != null and map_entry.is_visible_in_tree() and not map_entry.disabled, "C: Basisleiste zeigt 'Sternkarte'"): await _end(); return
	map_entry.pressed.emit()
	await _refresh(controller, 8)
	await create_timer(0.8, true, false, true).timeout # eingebettete Karte frischt mit 4 Hz auf
	# Die Basisleiste oeffnet die in die Basis eingebettete Sternkarte (RegionMap mit eigenem star_map_screen);
	# die Sternkarte des Ablaufs (_star_map_screen) zaehlt ebenso, falls sie stattdessen sichtbar ist.
	var star_map: Control = _screen.find_child("RegionMap", true, false) as Control
	var flow_star_map: Control = _flow.get("_star_map_screen")
	if flow_star_map != null and flow_star_map.is_visible_in_tree():
		star_map = flow_star_map
	_check(star_map != null and star_map.is_visible_in_tree() and _flow.get("_active_mission") == mission, "C: Sternkarte ist sichtbar, Einsatz bleibt bestehen (%s, %s)" % [String(_flow.get("_current_meta_view")), star_map.name if star_map != null else "keine"])
	await _try_return(star_map, mission, instance_id, started_at, "C Sternkarte")

	# D) Bestandsweg "Ansehen: <Ort>"
	if _mission_shown(mission):
		base_entry.pressed.emit()
		await _refresh(controller, 6)
		map_entry.pressed.emit()
		await _refresh(controller, 8)
		await create_timer(0.8, true, false, true).timeout
	var view_button: BaseButton = null
	for button: BaseButton in _visible_buttons(star_map):
		if _label_of(button).begins_with("Ansehen:"): view_button = button
	if _check(view_button != null, "D: Sternkarte bietet 'Ansehen: <Ort>' fuer den geladenen Einsatzort"):
		view_button.pressed.emit()
		await _refresh(controller, 6)
		_check(_flow.get("_active_mission") == mission and mission.get_instance_id() == instance_id and int(_flow.get("_active_mission_started_at_msec")) == started_at and _mission_shown(mission),
			"D: '%s' zeigt dieselbe Einsatzinstanz, kein neuer Einsatz" % _label_of(view_button))
	await _end()

func _end() -> void:
	if _open > 0:
		print("EINSATZ_RUECKWEG_HINWEIS %d offene Punkte warten auf eine Produktentscheidung, siehe %s (Fall 3)" % [_open, TASK_FILE])
	print("EINSATZ_RUECKWEG passed=%d failed=%d offen=%d" % [_passed, _failed, _open])
	await _finish()
	# _finish beendet mit 0, wenn nichts fehlschlug; offene Punkte halten den Exit-Code dennoch ungleich null.
	if _open > 0 and _failed == 0:
		quit(3)

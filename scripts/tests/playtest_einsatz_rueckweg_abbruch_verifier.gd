extends "res://scripts/tests/playtest_einsatz_rueckweg_verifier.gd"
## Nacharbeit zu docs/tasks/EINSATZ_RUECKWEG_STERNKARTE_2026_12_05.md, Kriterium 9 (a) und 10, echter Fall "Auftrag aufgeben":
## echte Landung auf satellite_crash_site, Einsatzleiste "Heimatbasis", dann request_operation("abandon_job") wie der Knopf
## "Auftrag abbrechen" im Smart Mobile. Der Auftrag ist danach "failed"; Trupp und Schiff stehen noch am Ort.
## Erwartet: nirgends "Einsatz läuft"/"Zum Einsatz"; Lage "Kräfte vor Ort · ...", Basisknopf "Zum Ort" ohne gruenen Punkt,
## Ortspanel-Knopf "Zum Ort: Aschental"; beide fuehren in dieselbe Instanz.
## Eigene Datei, weil ein Auftrag in einem Kampagnenlauf nicht zugleich aufgegeben und erfuellt werden kann (Erfolg: Hauptpruefer, G).
## Wegwerfprofil Pflicht. Schlusszeile: EINSATZ_RUECKWEG_ABBRUCH passed=N failed=M offen=K

func _result_prefix() -> String:
	return "EINSATZ_RUECKWEG_ABBRUCH"

func _run() -> void:
	if not await _prepare_campaign():
		await _end(); return
	if not _check(await _launch_and_land("satellite_recovery", MAP_PATH), "Echte Landung, Einsatz laeuft"): await _end(); return
	var mission: Node = _flow.get("_active_mission")
	var controller: Node = mission.get_node("TacticalController")
	var instance_id: int = mission.get_instance_id()
	await _refresh(controller, 4)
	var rail: Node = mission.find_child("EinsatzLeiste", true, false)
	var base_entry: Button = rail.call("entry_button", "base") if rail != null else null
	if not _check(base_entry != null and base_entry.is_visible_in_tree(), "Einsatzleiste zeigt 'Heimatbasis'"): await _end(); return
	await _go_base(base_entry, controller)
	var result: Dictionary = _screen.call("request_operation", "abandon_job", {"job_id": "satellite_recovery"})
	var status := String(_campaign().jobs.satellite_recovery.status)
	_check(bool(result.get("ok", false)) and status == "failed", "Auftrag aufgegeben (%s, Status %s)" % [str(result.get("reason", "ok")), status])
	await _refresh(controller, 4)
	await create_timer(0.7, true, false, true).timeout # Kopfzeilentakt der Basis (0,5 s)
	var teams: Array = controller.call("get_location_presence_snapshot")
	print("RUECKWEG_ABBRUCH trupps_am_ort=", teams, " runtimes=", _flow.call("get_location_runtime_snapshot"))
	_check(not teams.is_empty(), "Nach dem Aufgeben stehen noch Trupps am Ort (%d)" % teams.size())

	# Basisknopf
	var entry: Button = _return_entry()
	var visible_entry: bool = entry != null and entry.is_visible_in_tree() and not entry.disabled
	var name_label: Label = entry.find_child("Name", true, false) as Label if entry != null else null
	_check(visible_entry and name_label != null and name_label.text == "Zum Ort" and entry.tooltip_text.contains("Aschental") and not entry.tooltip_text.to_lower().contains("einsatz"), "Abbruch: Basisknopf heisst 'Zum Ort', Hinweis nennt den Ort und keinen Einsatz (%s | %s)" % ["" if name_label == null else name_label.text, "" if entry == null else entry.tooltip_text])
	if entry != null:
		_check_return_entry_marking(entry, false, "Abbruch")

	# Sternkarte
	var map_entry: BaseButton = _screen.find_child("Navigate_map", true, false) as BaseButton
	var star_map: Control = await _open_star_map(map_entry, controller)
	var map_screen: Node = _star_map_screen(star_map)
	var presence: Dictionary = map_screen.call("get_presence_snapshot") if map_screen != null else {}
	var here: Dictionary = Dictionary(presence.get(LOCATION_ID, {}))
	var line := String(here.get("line", ""))
	_check(not here.is_empty() and not bool(here.get("running", true)) and line.begins_with("Kräfte vor Ort") and not line.contains("Einsatz"), "Abbruch: Lage heisst 'Kräfte vor Ort' (%s)" % line)
	var canvas: Node = map_screen.find_child("SystemMap", true, false) if map_screen != null else null
	var marked: Array = _marked_ids(canvas)
	if _check(marked.size() == 1, "Abbruch: genau ein Marker traegt die Lage (%s)" % str(marked)):
		var plate_text := _check_plate(canvas, String(marked[0]), "Abbruch")
		_check(plate_text.begins_with("Kräfte vor Ort") and not plate_text.contains("Einsatz"), "Abbruch: Plakette sagt 'Kräfte vor Ort' (%s)" % plate_text)
	var block: Control = map_screen.find_child("Presence_" + LOCATION_ID, true, false) as Control if map_screen != null else null
	var block_text := _block_text(block)
	var map_return: Button = block.find_child("ReturnToMission_" + LOCATION_ID, true, false) as Button if block != null else null
	_check(map_return != null and map_return.is_visible_in_tree() and map_return.text == "Zum Ort: Aschental" and not block_text.contains("Einsatz läuft") and not map_return.tooltip_text.to_lower().contains("laufenden einsatz"), "Abbruch: Ortspanel bietet 'Zum Ort: Aschental' ohne 'Einsatz läuft' (%s | %s)" % ["fehlt" if map_return == null else map_return.text, block_text.strip_edges().replace("\n", " / ")])
	if map_return != null and map_return.is_visible_in_tree():
		map_return.pressed.emit()
		await _refresh(controller, 4)
		_check(_flow.get("_active_mission") == mission and mission.get_instance_id() == instance_id and _mission_shown(mission), "Abbruch: 'Zum Ort' zeigt dieselbe Ortsinstanz (Ansicht %s)" % String(_flow.get("_current_meta_view")))
	# Basisknopf fuehrt ebenso in dieselbe Instanz.
	await _go_base(base_entry, controller)
	await create_timer(0.7, true, false, true).timeout
	entry = _return_entry()
	if _check(entry != null and entry.is_visible_in_tree(), "Abbruch: Basisknopf nach erneutem Wechsel in die Basis sichtbar"):
		entry.pressed.emit()
		await _refresh(controller, 4)
		_check(_flow.get("_active_mission") == mission and mission.get_instance_id() == instance_id and _mission_shown(mission), "Abbruch: Basisknopf 'Zum Ort' zeigt dieselbe Ortsinstanz (Ansicht %s)" % String(_flow.get("_current_meta_view")))
	await _end()

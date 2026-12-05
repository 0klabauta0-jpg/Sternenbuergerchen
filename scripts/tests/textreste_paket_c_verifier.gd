extends SceneTree
## Textreste aus Paket C (docs/tasks/TEXTRESTE_PAKET_C_2026_12_05.md). Liest Quelltexte/Daten und ruft die zwei reinen Presenter.
## Ausgabe: PASS:/FAIL:, Schlusszeile "=== RESULTS: N passed, M failed ===".

var _passed := 0
var _failed := 0

func _initialize() -> void:
	call_deferred("_start")

func _start() -> void:
	_run()
	await _run_star_map()
	_run_help_catalog()
	print("=== RESULTS: %d passed, %d failed ===" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)

func _check(ok: bool, text: String) -> void:
	if ok:
		_passed += 1
		print("PASS: " + text)
	else:
		_failed += 1
		print("FAIL: " + text)

func _read(path: String) -> String:
	return FileAccess.get_file_as_string(path)

## Alle Zeichenketten eines Skripts (ohne Kommentarzeilen), die auf das Muster passen.
func _literals(path: String, pattern: String) -> PackedStringArray:
	var literal := RegEx.create_from_string("\"(?:[^\"\\\\]|\\\\.)*\"")
	var wanted := RegEx.create_from_string(pattern)
	var hits := PackedStringArray()
	for line in _read(path).split("\n"):
		if line.strip_edges().begins_with("#"):
			continue
		for found in literal.search_all(line):
			if wanted.search(found.get_string()) != null:
				hits.append(found.get_string())
	return hits

func _run() -> void:
	var cursor := _read("res://scripts/ui/mission_context_cursor.gd")
	_check(cursor.contains("Datenaufnahme vorbereitet · GO drücken (Taste G)."), "Einsatzzeiger: GO mit Taste G")

	for path: String in ["res://scripts/core/singleplayer_supply_state.gd", "res://scripts/meta/singleplayer_services_presenter.gd", "res://scripts/ui/polisa_station_screen.gd"]:
		var cr := _literals(path, "\\bCr\\b")
		_check(cr.is_empty(), "%s: kein „Cr“ in Texten %s" % [path.get_file(), str(cr)])
		var old := _literals(path, "bestaetigt")
		_check(old.is_empty(), "%s: kein „bestaetigt“ %s" % [path.get_file(), str(old)])

	var hints: Dictionary = JSON.parse_string(_read("res://data/campaign_hint_arrows.json"))
	var texts := PackedStringArray()
	_collect_texts(hints, texts)
	_check(texts.size() > 50, "Hinweisdaten gelesen (%d Texte)" % texts.size())
	var bad := RegEx.create_from_string("Fireteam|Ausführen|bestaetigt")
	var hits := PackedStringArray()
	for text in texts:
		if bad.search(text) != null:
			hits.append(text)
	_check(hits.is_empty(), "Hinweise: kein Fireteam/Ausführen/bestaetigt %s" % str(hits))
	_check(texts.has("GO: der Trupp läuft die Wegpunkte ab"), "Hinweise: Auslöseschritt heißt GO")

	var decision: GDScript = load("res://scripts/ui/selected_fireteam_decision_presenter.gd")
	var snapshot: Dictionary = decision.build_snapshot("NEXT LOS/RANGE KORRIGIEREN | WHY KEIN ZIEL", "NEXT LOS/RANGE KORRIGIEREN -> HOLD / ADV / BACK", "2ND HOLD Defend | ADV Move | BACK Return | GO bestaetigen", "")
	var visible := "\n".join(PackedStringArray(snapshot.get("visible_lines", PackedStringArray())))
	_check(visible.contains("NÄCHSTER GRIFF:") and visible.contains("Vorrücken") and visible.contains("Zurück"), "Truppentscheidung mit Umlauten (%s)" % visible.replace("\n", " / "))
	var umschrift := _literals("res://scripts/ui/selected_fireteam_decision_presenter.gd", "NAECHSTER|Vorruecken|Zurueck\"|moeglich|AENDERN|PRUEFEN|LAEDT|mit GO bestaetigen")
	_check(umschrift.is_empty(), "Truppentscheidung: keine Umschrift %s" % str(umschrift))
	_check(decision.is_mission_control_action_line("POSITION ÄNDERN | KEIN ZIEL"), "Handlungszeile mit Umlaut wird erkannt")

	var chips: RefCounted = load("res://scripts/mission/mission_team_chip_presenter.gd").new()
	for reason: String in ["peer_team_mismatch", "unit_team_mismatch", "fireteam_not_assigned_to_peer", "fireteam_role_missing_fireteam", "state_mutation_key:damage", "spectator_cannot_command", "host_required", "request_on_non_authority", "peer_has_no_team", "voellig_neuer_grund"]:
		var visual: Dictionary = chips.build_authority_visual_snapshot({"accepted_count": 1, "rejected_count": 2, "last_rejection": {"reason": reason, "peer_id": 2, "team_id": "team_alpha", "fireteam_id": "blue", "unit_id": "task_unit"}, "peer_teams": {2: "team_bravo"}})
		var tooltip := String(visual.get("tooltip_text", ""))
		var english := RegEx.create_from_string("(?i)authority|accepted|rejected|reject|peer|blocked|command|visible cue|next:|_|wrong|team_")
		var found := english.search(tooltip)
		_check(tooltip.contains("Spieler 2") and tooltip.contains("2 abgelehnt") and found == null, "Ablehnungs-Tooltip deutsch (%s): %s" % [reason, tooltip.replace("\n", " / ")])
		_check(String(visual.get("last_reject_reason", "")) == reason, "Rohgrund bleibt als Diagnosefeld (%s)" % reason)

	var contract := _read("res://docs/dev/campaign_introduction_contract.md")
	_check(contract.contains("Im Skirmish entfällt das Hochladen"), "Vertrag: Skirmish ohne Hochladen")
	var smoke := _read("res://scripts/tests/playtest_20261109_singleplayer_loop_smoke.gd")
	var campaign_smoke := _read("res://scripts/tests/campaign_intro_loop_smoke.gd")
	_check(smoke.contains("func _expects_home_upload() -> bool:\n\treturn false") or smoke.contains("func _expects_home_upload() -> bool:\r\n\treturn false"), "Skirmish-Durchlauf erwartet keinen Upload")
	_check(campaign_smoke.contains("func _expects_home_upload() -> bool:"), "Kampagnen-Durchlauf erwartet den Upload weiter")

	# Nutzerwunsch 05.12.2026: GM02 heisst im Gefecht-Menue deutsch und ohne Groessenzusatz.
	var title := ""
	for entry: Dictionary in load("res://scripts/meta/skirmish_start_configuration.gd").SKIRMISH_MAPS:
		if String(entry.path).ends_with("Ground_Mission02_128x128.json"):
			title = String(entry.title)
	_check(title == "Relaisgrat", "Gefecht-Menü: GM02 heißt Relaisgrat (%s)" % title)
	var scenario: Dictionary = JSON.parse_string(_read("res://data/mission_scenarios/ground_mission02_128x128.json"))
	_check(String(scenario.display_name) == "Relaisgrat", "GM02-Szenario heißt Relaisgrat (%s)" % scenario.display_name)

func _collect_texts(value: Variant, into: PackedStringArray) -> void:
	if value is Dictionary:
		for key in value:
			if String(key) in ["text", "title"] and value[key] is String:
				into.append(value[key])
			else:
				_collect_texts(value[key], into)
	elif value is Array:
		for entry in value:
			_collect_texts(entry, into)

## Nachtrag 05.12.2026: Ohne gesetzten Namen zeigte die Sternkarte die Rohkennung (in den Warp-Belegen „ship“).
func _run_star_map() -> void:
	var travel: RefCounted = load("res://scripts/core/singleplayer_space_travel_state.gd").new()
	travel.configure("ship")
	var sequence := 0
	for command: Array in [["launch_to_orbit", {}], ["start_quantum", {"target_orbit_id": "glut_1a_orbit"}], ["advance", {"delta_seconds": 5.0}]]:
		sequence += 1
		var payload: Dictionary = Dictionary(command[1]).duplicate()
		payload["craft_id"] = "ship"
		travel.apply_command({"contract_category": "singleplayer_space_travel", "operation": command[0], "payload": payload, "request_id": "textreste:%d" % sequence}, {"runtime_authorized": true})
	var canvas: Control = load("res://scripts/ui/star_map_canvas.gd").new()
	root.add_child(canvas)
	canvas.size = Vector2(1280, 720)
	canvas.set_travel_snapshot(travel.get_snapshot())
	await process_frame
	await process_frame
	var marks: Array = canvas.get_ship_marks()
	var shown := String(marks[0].name) if not marks.is_empty() else "<keine Marke>"
	_check(shown == "Dropship", "Sternkarte: Schiffsschild ohne Namen zeigt die Rolle, nicht die Kennung (%s)" % shown)
	canvas.set_ship_names({"ship": "Dropship 1 · Entermesser"})
	marks = canvas.get_ship_marks()
	shown = String(marks[0].name) if not marks.is_empty() else "<keine Marke>"
	_check(shown == "Dropship 1 · Entermesser", "Sternkarte: gesetzter Schiffsname bleibt (%s)" % shown)
	canvas.queue_free()
	var screen: GDScript = load("res://scripts/ui/star_map_screen.gd")
	shown = screen.craft_title({"craft_id": "ship"})
	_check(shown == "Dropship · Entermesser", "Sternkarte: Schiffstitel ohne Anzeigename ohne Kennung (%s)" % shown)
	shown = screen.craft_title({"craft_id": "ship", "craft_type": "freighter"})
	_check(shown == "Schiff", "Sternkarte: anderer Typ ohne Anzeigename heißt Schiff (%s)" % shown)
	_check(not _read("res://scripts/ui/star_map_screen.gd").contains("names.get(key, key)"), "Sternkarte: Flugzeile fällt nicht auf die Kennung zurück")

## Alle Hilfetexte (auch die Ladetipps) sind deutsch: kein englisches Funktionswort in Titel, Kurz- oder Detailzeile.
func _run_help_catalog() -> void:
	var catalog: Dictionary = JSON.parse_string(_read("res://data/contextual_help_catalog.json"))
	var english := RegEx.create_from_string("(?i)\\b(the|and|is|are|your|you|to|of|with|for|does|can|this|that|when|only|from|not|or|use|shows)\\b")
	var seen := 0
	var tips := 0
	var hits := PackedStringArray()
	for entry: Dictionary in catalog.get("entries", []):
		var lines: Array = [entry.get("title", "")]
		lines.append_array(Array(entry.get("compact_lines", [])))
		lines.append_array(Array(entry.get("detail_lines", [])))
		if String(entry.get("status", "")) == "ready":
			tips += 1
		for line: Variant in lines:
			seen += 1
			if english.search(String(line)) != null:
				hits.append("%s: %s" % [entry.help_id, line])
	_check(seen > 600 and tips > 100, "Hilfekatalog gelesen (%d Zeilen, %d Ladetipp-Einträge)" % [seen, tips])
	_check(hits.is_empty(), "Hilfekatalog und Ladetipps ohne englische Sätze (%d Treffer) %s" % [hits.size(), str(hits.slice(0, 5))])

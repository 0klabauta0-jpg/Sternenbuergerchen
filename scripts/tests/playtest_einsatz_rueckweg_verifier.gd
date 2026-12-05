extends "res://scripts/tests/playtest_bedienfaelle_landing_base.gd"
## Playtest 01.12.2026, Vorrang 1 (Fall 3 in docs/tasks/PLAYTEST_BEDIENFAELLE_2026_12_04.md), Produktentscheidung vom
## 05.12.2026 in docs/tasks/EINSATZ_RUECKWEG_STERNKARTE_2026_12_05.md:
## "Bei laufendem Einsatz einen klaren Rueckweg aus Basis/Sternenkarte zum bestehenden Einsatz anbieten. Der vorhandene
## Missionszustand bleibt massgeblich; kein neuer Einsatz durch den Rueckweg."
## Echter Kampagnenweg bis zur Landung auf satellite_crash_site, Trupp steht draussen. Dann nur ueber sichtbare Bedienung:
##  0) Vor dem Abflug (kein Einsatz) gibt es in der Basisleiste keinen sichtbaren Eintrag "Zum Einsatz".
##  A) Einsatzleiste "Heimatbasis" -> Basis; der Einsatz bleibt dieselbe Instanz und laeuft weiter.
##  B) Basisleiste "Zum Einsatz" (Knoten ReturnToMission) ist sichtbar, nennt Einsatz und Ort und fuehrt in dieselbe
##     Einsatzinstanz mit derselben Uhr zurueck.
##  C) Basisleiste "Sternkarte" -> Sternkarte: Marker am Einsatzort mit Lagezeile ("Einsatz laeuft", Trupps, Schiffe), nur dort;
##     Ortspanel nennt die Trupps wie der Controller; "Zum Einsatz: <Ort>" fuehrt in dieselbe Instanz.
##     Ohne Eintrag in location_runtimes (niemand mehr dort) verschwinden Marker und Block.
##  D) Bestandsweg "Ansehen: <Ort>" in der Sternkarte fuehrt in dieselbe Instanz zurueck (kein neuer Einsatz).
## Schreibt Kampagnenstaende nur in ein Wegwerfprofil (review2_isolated_user_guard).
## Schlusszeile: EINSATZ_RUECKWEG passed=N failed=M offen=K (offen bleibt 0, seit die Produktentscheidung gefallen ist)

const TASK_FILE := "docs/tasks/EINSATZ_RUECKWEG_STERNKARTE_2026_12_05.md"
const LOCATION_ID := "satellite_crash"
var _open: int = 0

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

func _same_instance(mission: Node, instance_id: int, started_at: int) -> bool:
	return _flow.get("_active_mission") == mission and mission.get_instance_id() == instance_id and int(_flow.get("_active_mission_started_at_msec")) == started_at and _mission_shown(mission)

func _press_and_compare(button: BaseButton, mission: Node, instance_id: int, started_at: int, label: String) -> void:
	var text := _label_of(button)
	button.pressed.emit()
	await _refresh(mission.get_node("TacticalController"), 4)
	_check(_same_instance(mission, instance_id, started_at), "%s: Rueckweg '%s' zeigt dieselbe Einsatzinstanz mit derselben Uhr (Ansicht %s)" % [label, text, String(_flow.get("_current_meta_view"))])

func _refresh(_controller: Node, frames: int = 3) -> void:
	for i in frames:
		await process_frame

func _return_entry() -> Button:
	return _screen.find_child("ReturnToMission", true, false) as Button

func _star_map_screen(host: Node) -> Node:
	if host == null: return null
	if host.has_method("get_presence_snapshot"): return host
	return host.find_child("StarMapScreen", true, false)

func _go_base(base_entry: Button, controller: Node) -> void:
	base_entry.pressed.emit()
	await _refresh(controller, 6)

func _open_star_map(map_entry: BaseButton, controller: Node) -> Control:
	map_entry.pressed.emit()
	await _refresh(controller, 8)
	await create_timer(0.8, true, false, true).timeout # eingebettete Karte frischt mit 4 Hz auf
	# Die Basisleiste oeffnet die in die Basis eingebettete Sternkarte (RegionMap mit eigenem star_map_screen);
	# die Sternkarte des Ablaufs (_star_map_screen) zaehlt ebenso, falls sie stattdessen sichtbar ist.
	var star_map: Control = _screen.find_child("RegionMap", true, false) as Control
	var flow_star_map: Control = _flow.get("_star_map_screen")
	if flow_star_map != null and flow_star_map.is_visible_in_tree():
		star_map = flow_star_map
	return star_map

func _marked_ids(canvas: Node) -> Array:
	var out: Array = []
	if canvas == null: return out
	var markers: Dictionary = canvas.get("_locations")
	for marker_id: String in markers:
		if not Dictionary(Dictionary(markers[marker_id]).get("presence", {})).is_empty(): out.append(marker_id)
	return out

func _run() -> void:
	if not await _prepare_campaign():
		await _end(); return
	# 0) Ohne Einsatz kein Eintrag "Zum Einsatz"
	for i in 6: await process_frame
	await create_timer(0.7, true, false, true).timeout # Kopfzeilentakt der Basis (0,5 s)
	var idle_entry: Button = _return_entry()
	_check(idle_entry != null and not idle_entry.is_visible_in_tree(), "0: Ohne laufenden Einsatz zeigt die Basisleiste keinen Eintrag 'Zum Einsatz' (%s)" % ("Knoten fehlt" if idle_entry == null else ("sichtbar" if idle_entry.is_visible_in_tree() else "unsichtbar")))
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
	await _go_base(base_entry, controller)
	var tick_a: int = int(simulation.call("get_tick"))
	await _refresh(controller, 10)
	_check(String(_flow.get("_current_meta_view")) == "homebase" and not mission.visible, "A: Basis ist sichtbar, der Einsatz ausgeblendet (%s)" % String(_flow.get("_current_meta_view")))
	_check(_flow.get("_active_mission") == mission and int(simulation.call("get_tick")) > tick_a, "A: derselbe Einsatz laeuft im Hintergrund weiter")

	# B) Basisleiste "Zum Einsatz"
	await create_timer(0.7, true, false, true).timeout # Kopfzeilentakt der Basis (0,5 s)
	var entry: Button = _return_entry()
	var visible_entry: bool = entry != null and entry.is_visible_in_tree() and not entry.disabled
	_check(visible_entry, "B: Basisleiste zeigt bei laufendem Einsatz 'Zum Einsatz' (%s)" % ("Knoten fehlt" if entry == null else _label_of(entry)))
	if visible_entry:
		var name_label: Label = entry.find_child("Name", true, false) as Label
		_check(name_label != null and name_label.text == "Zum Einsatz" and entry.tooltip_text.contains("Einsatz") and entry.tooltip_text.contains("Aschental"), "B: Eintrag heisst 'Zum Einsatz', Hinweis nennt Einsatz und Ort (%s | %s)" % ["" if name_label == null else name_label.text, entry.tooltip_text])
		_check(_return_candidates(_screen).has(entry), "B: der Eintrag ist als sichtbarer Rueckweg zum Einsatz erkennbar")
		await _press_and_compare(entry, mission, instance_id, started_at, "B Basis")

	# C) Basis -> Sternkarte: Marker, Ortspanel, Rueckweg
	if _mission_shown(mission):
		await _go_base(base_entry, controller)
	var map_entry: BaseButton = _screen.find_child("Navigate_map", true, false) as BaseButton
	if not _check(map_entry != null and map_entry.is_visible_in_tree() and not map_entry.disabled, "C: Basisleiste zeigt 'Sternkarte'"): await _end(); return
	var star_map: Control = await _open_star_map(map_entry, controller)
	_check(star_map != null and star_map.is_visible_in_tree() and _flow.get("_active_mission") == mission, "C: Sternkarte ist sichtbar, Einsatz bleibt bestehen (%s, %s)" % [String(_flow.get("_current_meta_view")), star_map.name if star_map != null else "keine"])
	var map_screen: Node = _star_map_screen(star_map)
	var truth_teams: Array = controller.call("get_location_presence_snapshot") if controller.has_method("get_location_presence_snapshot") else []
	var presence: Dictionary = map_screen.call("get_presence_snapshot") if map_screen != null and map_screen.has_method("get_presence_snapshot") else {}
	var here: Dictionary = Dictionary(presence.get(LOCATION_ID, {}))
	print("RUECKWEG_C wahrheit_trupps=", truth_teams, " lage=", presence)
	_check(not truth_teams.is_empty(), "C: Controller nennt die Trupps am Ort (%d)" % truth_teams.size())
	_check(presence.size() == 1 and not here.is_empty(), "C: Lage nur am Einsatzort %s (Orte mit Lage: %s)" % [LOCATION_ID, str(presence.keys())])
	_check(bool(here.get("running", false)) and String(here.get("line", "")).begins_with("Einsatz läuft"), "C: Lagezeile erkennt den laufenden Einsatz (%s)" % String(here.get("line", "")))
	var team_labels: Array = []
	for team: Dictionary in truth_teams: team_labels.append(String(team.get("label", "")))
	var shown_labels: Array = []
	for team: Dictionary in Array(here.get("fireteams", [])): shown_labels.append(String(team.get("label", "")))
	_check(not team_labels.is_empty() and shown_labels == team_labels, "C: Sternkarte nennt dieselben Trupps wie der Controller (%s / %s)" % [str(shown_labels), str(team_labels)])
	var craft_ids: Array = Array(here.get("craft_ids", []))
	_check(craft_ids.has(_craft_id), "C: das gelandete Schiff %s steht am Ort (%s)" % [_craft_id, str(craft_ids)])
	var line: String = String(here.get("line", ""))
	_check(line.contains("%d Trupp" % team_labels.size()) and line.contains("1 Schiff"), "C: Lagezeile zaehlt Trupps und Schiffe (%s)" % line)
	var canvas: Node = map_screen.find_child("SystemMap", true, false) if map_screen != null else null
	var marked: Array = _marked_ids(canvas)
	var marker: Dictionary = Dictionary(Dictionary(canvas.get("_locations")).get(marked[0], {})) if marked.size() == 1 else {}
	_check(marked.size() == 1 and Array(marker.get("places", [])).has(LOCATION_ID) and String(Dictionary(marker.get("presence", {})).get("line", "")) == line, "C: genau ein Kartenmarker (%s) traegt die Lage, und zwar der Marker des Einsatzorts" % str(marked))
	var block: Control = map_screen.find_child("Presence_" + LOCATION_ID, true, false) as Control if map_screen != null else null
	var block_text := ""
	if block != null:
		for label: Node in block.find_children("*", "Label", true, false): block_text += (label as Label).text + "\n"
	var all_named: bool = block != null and block.is_visible_in_tree()
	for label_text: String in team_labels: all_named = all_named and block_text.contains(label_text)
	_check(all_named and block_text.contains("Aschental"), "C: Ortspanel nennt Ort und Trupps (%s)" % block_text.strip_edges().replace("\n", " / "))
	var map_return: Button = block.find_child("ReturnToMission_" + LOCATION_ID, true, false) as Button if block != null else null
	_check(map_return != null and map_return.is_visible_in_tree() and not map_return.disabled and map_return.text.begins_with("Zum Einsatz") and _return_candidates(star_map).has(map_return), "C: Ortspanel bietet '%s' als Rueckweg" % ("fehlt" if map_return == null else map_return.text))
	# Verschwinden: derselbe Snapshot ohne den Ort (niemand mehr dort) - Lage, Marker und Block gehen weg; danach wieder Echtzustand.
	if map_screen != null and map_screen.has_method("get_presence_snapshot"):
		var real: Dictionary = map_screen.get("_runtime")
		var emptied: Dictionary = real.duplicate(true)
		emptied["location_runtimes"] = []
		map_screen.call("refresh", emptied)
		var gone: Dictionary = map_screen.call("get_presence_snapshot")
		var block_after: Control = map_screen.find_child("Presence_" + LOCATION_ID, true, false) as Control
		_check(gone.is_empty() and _marked_ids(canvas).is_empty() and (block_after == null or not block_after.is_visible_in_tree()), "C: ohne Eintrag am Ort verschwinden Lage, Marker und Ortspanel-Block (%d Lagen, %d Marker)" % [gone.size(), _marked_ids(canvas).size()])
		var with_empty_presence: Dictionary = real.duplicate(true)
		var runtimes: Array = []
		for entry_variant: Variant in Array(with_empty_presence.get("location_runtimes", [])):
			var copy: Dictionary = Dictionary(entry_variant).duplicate(true)
			copy["fireteams"] = []; copy["craft_ids"] = []; copy["job_id"] = ""
			runtimes.append(copy)
		with_empty_presence["location_runtimes"] = runtimes
		map_screen.call("refresh", with_empty_presence)
		_check(Dictionary(map_screen.call("get_presence_snapshot")).is_empty() and _marked_ids(canvas).is_empty(), "C: geladener Ort ohne Trupps, Schiffe und Auftrag traegt keine Lage und keinen Marker")
		map_screen.call("refresh")
		_check(Dictionary(map_screen.call("get_presence_snapshot")).has(LOCATION_ID) and _marked_ids(canvas).size() == 1, "C: mit dem echten Snapshot sind Lage und Marker wieder da")
		map_return = map_screen.find_child("ReturnToMission_" + LOCATION_ID, true, false) as Button
	if map_return != null and map_return.is_visible_in_tree():
		await _press_and_compare(map_return, mission, instance_id, started_at, "C Sternkarte")

	# D) Bestandsweg "Ansehen: <Ort>"
	if _mission_shown(mission):
		await _go_base(base_entry, controller)
		star_map = await _open_star_map(map_entry, controller)
	var view_button: BaseButton = null
	for button: BaseButton in _visible_buttons(star_map):
		if _label_of(button).begins_with("Ansehen:"): view_button = button
	if _check(view_button != null, "D: Sternkarte bietet 'Ansehen: <Ort>' fuer den geladenen Einsatzort"):
		await _press_and_compare(view_button, mission, instance_id, started_at, "D")
	# Der Einsatz laeuft weiter: beim naechsten Wechsel in die Basis steht der Eintrag wieder bereit.
	await _go_base(base_entry, controller)
	await create_timer(0.7, true, false, true).timeout
	var again: Button = _return_entry()
	_check(again != null and again.is_visible_in_tree(), "B: nach erneutem Wechsel in die Basis steht 'Zum Einsatz' wieder bereit")
	await _end()

func _end() -> void:
	if _open > 0:
		print("EINSATZ_RUECKWEG_HINWEIS %d offene Punkte, siehe %s" % [_open, TASK_FILE])
	print("EINSATZ_RUECKWEG passed=%d failed=%d offen=%d" % [_passed, _failed, _open])
	await _finish()

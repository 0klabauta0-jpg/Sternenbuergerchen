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
## Nacharbeit (Kriterien 9 bis 16 der Task-Datei):
##  B) eigenes Zeichen (nicht das Flugdeck-Zeichen) und gruener Punkt "laeuft".
##  C) Plakette gehoert zur Schildanordnung, ist hoechstens 280 px breit, nennt bis zu drei Trupps mit Namen, liegt auf keinem
##     anderen Schild; Kopfzeile des Blocks bricht nur zwischen den Angaben um.
##  E) Mehrere Lagen (NACHGEBAUTER Snapshot, ein zweiter echter Einsatz laesst sich hier nicht herstellen): Ziel laufender
##     Auftrag vor Anwesenheit; Basisknopf mit Abzeichen und allen Orten im Hinweis oeffnet die Sternkarte; zwei Orte auf
##     derselben Weltkarte tragen beide ihren Marker.
##  F) Messung get_location_runtime_snapshot bei 1, 5 und 10 geladenen Orten (dieselbe Instanz unter Zusatzkennungen, synchron).
##  G) Echter Fall: Auftrag erfuellt (Daten gesichert, zurueck am Schiff), Heimflug, Landung in der Basis -> kein Marker, keine
##     Plakette, kein Block, kein Basisknopf, obwohl der Ort in location_runtimes bleibt.
## Der echte Fall "Auftrag aufgeben" steht in playtest_einsatz_rueckweg_abbruch_verifier (erbt diesen Pruefer).
## Schreibt Kampagnenstaende nur in ein Wegwerfprofil (review2_isolated_user_guard).
## Schlusszeile: EINSATZ_RUECKWEG passed=N failed=M offen=K (offen bleibt 0, seit die Produktentscheidung gefallen ist)

const TASK_FILE := "docs/tasks/EINSATZ_RUECKWEG_STERNKARTE_2026_12_05.md"
const LOCATION_ID := "satellite_crash"
const PRESENCE = preload("res://scripts/ui/location_presence_projection.gd")
const PLATE_MAX_WIDTH := 280.0
const RESULT_PREFIX := "EINSATZ_RUECKWEG"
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

func _block_text(block: Control) -> String:
	var text := ""
	if block != null:
		for label: Node in block.find_children("*", "Label", true, false): text += (label as Label).text + "\n"
	return text

## Basisknopf: eigenes Zeichen (nicht Flugdeck) und gruener Punkt "laeuft" (nur bei laufendem Auftrag).
func _check_return_entry_marking(entry: Button, running: bool, label: String) -> void:
	var flight: Button = _screen.find_child("Navigate_mission", true, false) as Button
	var own_icon: TextureRect = entry.find_child("Icon", true, false) as TextureRect
	var flight_icon: TextureRect = flight.find_child("Icon", true, false) as TextureRect if flight != null else null
	_check(own_icon != null and own_icon.texture != null and flight_icon != null and own_icon.texture != flight_icon.texture, "%s: Basisknopf hat ein eigenes Zeichen, nicht das Flugdeck-Zeichen" % label)
	var dot: Control = entry.find_child("LaeuftPunkt", true, false) as Control
	_check(dot != null and dot.is_visible_in_tree() == running, "%s: gruener Punkt 'laeuft' %s (%s)" % [label, "sichtbar" if running else "fehlt", "kein Knoten" if dot == null else str(dot.is_visible_in_tree())])

## Plakette des Markers: in der Schildanordnung, begrenzt, kein anderes Schild darunter. Gibt den Plakettentext zurueck.
func _check_plate(canvas: Node, marker_id: String, label: String) -> String:
	var labels: Dictionary = canvas.call("get_location_labels")
	var own: Dictionary = Dictionary(labels.get(marker_id, {}))
	var plate: Rect2 = own.get("presence_rect", Rect2())
	var text := String(own.get("presence_text", ""))
	_check(plate.has_area() and plate.size.x <= PLATE_MAX_WIDTH + 0.5 and not text.is_empty(), "%s: Plakette steht in der Schildanordnung, %d px breit (hoechstens %d): %s" % [label, int(plate.size.x), int(PLATE_MAX_WIDTH), text])
	var clashes: Array = []
	for other_id: String in labels:
		var other: Dictionary = labels[other_id]
		if bool(other.get("visible", false)) and Rect2(other.get("rect", Rect2())).intersects(plate): clashes.append(other_id)
		var other_plate: Rect2 = other.get("presence_rect", Rect2())
		if other_id != marker_id and other_plate.has_area() and other_plate.intersects(plate): clashes.append("Plakette " + other_id)
	for pill: Dictionary in Array(canvas.call("get_body_pills")):
		if Rect2(pill.get("rect", Rect2())).intersects(plate): clashes.append("Koerper " + String(pill.get("id", "")))
	var in_stacks := false
	for rect: Rect2 in Array(canvas.call("get_stack_rects")): in_stacks = in_stacks or rect == plate
	_check(plate.has_area() and clashes.is_empty() and in_stacks, "%s: kein anderes Schild liegt unter der Plakette, sie zaehlt zu den Stapelflaechen (%s)" % [label, str(clashes)])
	return text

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
		_check_return_entry_marking(entry, true, "B")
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
	if marked.size() == 1:
		var plate_text := _check_plate(canvas, String(marked[0]), "C")
		var names_ok := plate_text.begins_with("Einsatz läuft") and plate_text.contains("1 Schiff")
		for label_text: String in team_labels: names_ok = names_ok and (team_labels.size() > 3 or plate_text.contains(label_text))
		_check(names_ok, "C: Plakette nennt bis zu drei Trupps mit Namen und die Schiffe als Anzahl (%s)" % plate_text)
	var block: Control = map_screen.find_child("Presence_" + LOCATION_ID, true, false) as Control if map_screen != null else null
	var block_text := _block_text(block)
	var title_label: Label = block.find_child("PresenceTitle", true, false) as Label if block != null else null
	var line_label: Label = block.find_child("PresenceLine", true, false) as Label if block != null else null
	var breakable_ok := line_label != null and line_label.text.replace("\u00a0", " ") == line
	if line_label != null:
		var at := line_label.text.find(" ")
		while at >= 0 and breakable_ok:
			breakable_ok = at > 0 and line_label.text[at - 1] == "·"
			at = line_label.text.find(" ", at + 1)
	_check(title_label != null and title_label.text == "Aschental" and breakable_ok, "C: Blockkopf: Ort als Titel, Lagezeile bricht nur nach '·' um (%s | %s)" % ["" if title_label == null else title_label.text, "" if line_label == null else line_label.text.replace("\u00a0", "_")])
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
	await _check_multiple_presence(mission, map_entry, controller)
	_measure_runtime_snapshot(mission)
	await _check_success_and_home(mission, controller, map_entry)
	await _end()

## E) Mehrere Lagen, NACHGEBAUTER Snapshot (ein zweiter echter Einsatz laesst sich in diesem Lauf nicht herstellen).
func _check_multiple_presence(mission: Node, map_entry: BaseButton, controller: Node) -> void:
	var ranked: Dictionary = PRESENCE.return_target({"a": {"location_id": "a", "running": false, "active": true}, "b": {"location_id": "b", "running": true, "active": false}})
	_check(String(ranked.get("location_id", "")) == "b", "E (nachgebaut): Ziel ist der laufende Auftrag vor blosser Anwesenheit, auch vor dem zuletzt gefuehrten Ort (%s)" % String(ranked.get("location_id", "")))
	var presenter: Node = _screen.get("_operations_presenter")
	var real: Dictionary = Dictionary(Dictionary(_screen.call("get_operations_snapshot")).get("singleplayer", {}))
	var copy: Dictionary = real.duplicate(true)
	var runtimes: Array = Array(copy.get("location_runtimes", []))
	runtimes.append({"location_id": "trade_outpost", "craft_ids": [], "fireteams": [{"fireteam_id": "ftx", "label": "FTX", "member_count": 2}], "job_id": "", "active": false})
	copy["location_runtimes"] = runtimes
	var projected: Dictionary = PRESENCE.project(copy)
	presenter.call("_update_return_entry", copy)
	var entry: Button = _return_entry()
	var rail: Node = _screen.find_child("NavigationColumn", true, false)
	var tip: String = entry.tooltip_text if entry != null else ""
	var names_ok := projected.size() == 2
	for location_id: String in projected: names_ok = names_ok and tip.contains(String(Dictionary(projected[location_id]).get("place_name", "?")))
	_check(entry != null and entry.is_visible_in_tree() and rail != null and String(rail.call("badge_text", "einsatz")) == "2" and names_ok and presenter.get("_return_to_map") == true, "E (nachgebaut): zwei Lagen -> Abzeichen 2, Hinweis nennt beide Orte, Knopf fuehrt zur Sternkarte (%s | %s)" % ["" if rail == null else String(rail.call("badge_text", "einsatz")), tip])
	if entry != null and presenter.get("_return_to_map") == true:
		entry.pressed.emit()
		await _refresh(controller, 8)
		var opened: Control = _screen.find_child("RegionMap", true, false) as Control
		_check(opened != null and opened.is_visible_in_tree() and _flow.get("_active_mission") == mission and String(_flow.get("_current_meta_view")) != "mission", "E (nachgebaut): Klick bei zwei Lagen oeffnet die Sternkarte, der Einsatz bleibt bestehen (%s)" % String(_flow.get("_current_meta_view")))
	presenter.call("_update_return_entry", real)
	_check(rail != null and String(rail.call("badge_text", "einsatz")).is_empty() and presenter.get("_return_to_map") == false, "E: mit dem echten Snapshot wieder eine Lage ohne Abzeichen")
	# Zwei Orte auf derselben Weltkarte: der gemeinsame Marker traegt beide.
	var star_map: Control = await _open_star_map(map_entry, controller)
	var map_screen: Node = _star_map_screen(star_map)
	var canvas: Node = map_screen.find_child("SystemMap", true, false) if map_screen != null else null
	if canvas == null:
		_check(false, "E: Sternkarte fuer die Doppellage gefunden"); return
	var shared_marker := ""
	var places: Array = []
	var markers: Dictionary = canvas.get("_locations")
	for marker_id: String in markers:
		var here: Array = Array(Dictionary(markers[marker_id]).get("places", []))
		if here.size() >= 2 and (shared_marker.is_empty() or here.has(LOCATION_ID)):
			shared_marker = marker_id; places = here
	print("RUECKWEG_E gemeinsamer_marker=", shared_marker, " orte=", places)
	if not _check(not shared_marker.is_empty(), "E: es gibt eine Weltkarte mit mindestens zwei Orten (sonst nicht pruefbar)"):
		return
	var map_real: Dictionary = map_screen.get("_runtime")
	var doubled: Dictionary = map_real.duplicate(true)
	var doubled_runtimes: Array = []
	for index in 2:
		doubled_runtimes.append({"location_id": String(places[index]), "craft_ids": [], "fireteams": [{"fireteam_id": "ft%d" % (index + 7), "label": "FT%d" % (index + 7), "member_count": 1}], "job_id": "", "active": false})
	doubled["location_runtimes"] = doubled_runtimes
	map_screen.call("refresh", doubled)
	var marker_presence: Dictionary = Dictionary(Dictionary(Dictionary(canvas.get("_locations")).get(shared_marker, {})).get("presence", {}))
	var ids: Array = Array(marker_presence.get("location_ids", []))
	var both_blocks: bool = map_screen.find_child("Presence_" + String(places[0]), true, false) != null and map_screen.find_child("Presence_" + String(places[1]), true, false) != null
	_check(ids.has(String(places[0])) and ids.has(String(places[1])) and String(marker_presence.get("line", "")).contains("2 Trupps") and both_blocks, "E (nachgebaut): zwei Orte auf derselben Weltkarte -> der Marker traegt beide (%s, %s), je Ort ein Block" % [str(ids), String(marker_presence.get("line", ""))])
	map_screen.call("refresh")

## F) Messung: Kosten von get_location_runtime_snapshot bei 1, 5 und 10 geladenen Orten. Dieselbe echte Instanz wird synchron unter
## Zusatzkennungen im Ortsregister eingetragen und vor dem naechsten Bild wieder ausgetragen (kein Bild sieht die Zusatzorte).
func _measure_runtime_snapshot(mission: Node) -> void:
	var registry: RefCounted = _flow.get("_location_registry")
	var controller: Node = mission.get_node("TacticalController")
	const CALLS := 200
	var started := Time.get_ticks_usec()
	for i in CALLS: controller.call("get_location_presence_snapshot")
	print("RUECKWEG_MESSUNG controller_trupps_ms=%.4f" % [float(Time.get_ticks_usec() - started) / 1000.0 / CALLS])
	for count: int in [1, 5, 10]:
		var extra: Array = []
		for i in count - 1:
			var id := "messung_%d" % i
			if registry.call("register_location", id, mission): extra.append(id)
		var snapshot: Array = []
		# Kalt: jede Abfrage liest die Trupps neu (Lesecache geleert, falls vorhanden) - so oft geschieht das hoechstens je Takt.
		var cold_us := 0
		for i in 40:
			if _flow.get("_location_presence_cache") != null: _flow.set("_location_presence_cache", {})
			var cold_start := Time.get_ticks_usec()
			snapshot = _flow.call("get_location_runtime_snapshot")
			cold_us += Time.get_ticks_usec() - cold_start
		var cold := float(cold_us) / 1000.0 / 40.0
		started = Time.get_ticks_usec()
		for i in CALLS: snapshot = _flow.call("get_location_runtime_snapshot")
		var per_call := float(Time.get_ticks_usec() - started) / 1000.0 / CALLS
		for id: String in extra: registry.call("unregister_location", id, mission.get_instance_id())
		print("RUECKWEG_MESSUNG orte=%d eintraege=%d kalt_ms=%.4f snapshot_ms=%.4f" % [count, snapshot.size(), cold, per_call])
		_check(snapshot.size() == count, "F: Messung mit %d geladenen Orten (kalt %.4f ms, im Takt %.4f ms je Aufruf)" % [count, cold, per_call])
	_check(Array(_flow.call("get_location_runtime_snapshot")).size() == 1, "F: nach der Messung wieder genau ein geladener Ort")

## G) Echter Fall: Auftrag erfuellt, Heimflug, Landung in der Basis.
func _check_success_and_home(mission: Node, controller: Node, map_entry: BaseButton) -> void:
	_flow.call("focus_location", LOCATION_ID)
	await _refresh(controller, 6)
	controller.call("_set_selected_fireteams", PackedStringArray([_team_id]), false)
	if not await _move_and_use(mission, "satellite_data", "secure_satellite", MAP_PATH): return
	if not await _move_and_use(mission, "ship_return", "return_to_ship", MAP_PATH): return
	_check(await _wait(func(): return String(_campaign().jobs.satellite_recovery.status) == "pending_upload", 10000, "G: Auftrag erfuellt"), "G: Auftrag erfuellt, wartet auf das Hochladen in der Basis")
	if not await _wait_homebase(): return
	_flow.call("_show_homebase")
	await _refresh(controller, 6)
	await create_timer(0.7, true, false, true).timeout
	var still_loaded := false
	for runtime: Dictionary in Array(_flow.call("get_location_runtime_snapshot")): still_loaded = still_loaded or String(runtime.get("location_id", "")) == LOCATION_ID
	print("RUECKWEG_G ortseintrag_bleibt=", still_loaded, " auftrag=", String(_campaign().jobs.satellite_recovery.status))
	var entry: Button = _return_entry()
	_check(entry != null and not entry.is_visible_in_tree(), "G: nach Erfolg und Heimkehr zeigt die Basisleiste keinen Rueckweg (%s)" % ("Knoten fehlt" if entry == null else _label_of(entry)))
	var star_map: Control = await _open_star_map(map_entry, controller)
	var map_screen: Node = _star_map_screen(star_map)
	var canvas: Node = map_screen.find_child("SystemMap", true, false) if map_screen != null else null
	var presence: Dictionary = map_screen.call("get_presence_snapshot") if map_screen != null else {}
	var block: Control = map_screen.find_child("Presence_" + LOCATION_ID, true, false) as Control if map_screen != null else null
	var plates := 0
	if canvas != null:
		var labels: Dictionary = canvas.call("get_location_labels")
		for id: String in labels: plates += 1 if Rect2(Dictionary(labels[id]).get("presence_rect", Rect2())).has_area() else 0
	_check(map_screen != null and presence.is_empty() and _marked_ids(canvas).is_empty() and plates == 0 and (block == null or not block.is_visible_in_tree()), "G: nach Erfolg und Heimkehr kein Marker, keine Plakette, kein Block (Lagen %s, Ort weiter geladen: %s)" % [str(presence.keys()), str(still_loaded)])

func _end() -> void:
	if _open > 0:
		print("%s_HINWEIS %d offene Punkte, siehe %s" % [_result_prefix(), _open, TASK_FILE])
	print("%s passed=%d failed=%d offen=%d" % [_result_prefix(), _passed, _failed, _open])
	await _finish()

func _result_prefix() -> String:
	return RESULT_PREFIX

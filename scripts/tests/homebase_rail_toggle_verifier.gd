extends SceneTree
## RRR_WERKSTATT_BILDER_2026_12_06: Leisteneintraege der Heimatbasis schalten um. Erster Klick oeffnet das Fenster, zweiter Klick
## auf denselben Eintrag schliesst es wieder. Beim Klick wird das Fenster nicht zwischendurch geschlossen und neu geoeffnet
## (Flackern) und die Inhalte bauen sich in den Frames nach dem Klick nicht laufend neu auf.
## Echter Bildschirm, echter Kampagnenstand, kopflos. Klicks ueber das Signal pressed der Leistenknoepfe (wie der Spieler).
const ENTRIES: Array = [
	# Knoten, Fensterkennung, Beschriftung
	["OpenBaseServices", "service", "RRR-Service"],
	["BaseAction_workshop", "workshop", "Werkstatt"],
	["BaseAction_build", "build", "Bauen"],
	["Navigate_personnel", "people", "Leute & Material"],
	["Navigate_mission", "mission", "Flugdeck"],
	["Navigate_jobs", "jobs", "Smart Mobile"],
]
var passed := 0
var failed := 0
var _drawer_events: Array = []


func _init() -> void:
	call_deferred("_run")


func _check(value: bool, label: String) -> void:
	if value:
		passed += 1
	else:
		failed += 1
	print(("PASS: " if value else "FAIL: ") + label)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


## Beobachtet `seconds` Sekunden Echtzeit (der 0,25-s-Takt von refresh() und der 50-ms-Takt der Hinweise laufen mehrfach).
## Je Frame wird der sichtbare Zustand abgetastet: Sichtbarkeit aller CanvasItems im Fenster und am Hinweispfeil, der Eckwinkel am Leisteneintrag
## und der Pfeil des Kampagnenhinweises. Was nur innerhalb eines Frames an- und ausgeht, sieht der Spieler nicht und zaehlt nicht.
func _watch(drawer: Control, want: String, watch_root: Node, presenter: Node, seconds: float) -> Dictionary:
	var stats := {"stayed_open": true, "flips": 0, "flip_names": [], "highlight_changes": 0, "arrow_changes": 0, "added": 0}
	var panel: Control = drawer.call("active_panel")
	var on_added := func(node: Node) -> void:
		if panel != null and panel.is_ancestor_of(node):
			stats.added += 1
	var items: Array = []
	var arrow: Node = watch_root.find_child("CampaignHintArrow", true, false)
	var stack: Array = [panel, arrow]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		if node == null:
			continue
		if node is CanvasItem:
			items.append(node)
		stack.append_array(node.get_children())
	var last: Dictionary = {}
	var changes: Dictionary = {}
	var last_highlight := ""
	var last_arrow := ""
	var prev_highlight := "-"
	var prev_arrow := "-"
	var first := true
	node_added.connect(on_added)
	var until: int = Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < until:
		await process_frame
		if String(drawer.call("current_id")) != want:
			stats.stayed_open = false
		for item: CanvasItem in items:
			if not is_instance_valid(item):
				continue
			var vis: bool = item.is_visible_in_tree()
			if last.has(item) and bool(last[item]) != vis:
				changes[item] = int(changes.get(item, 0)) + 1
			last[item] = vis
		var highlight: String = str(presenter.call("get_hint_highlight_rect"))
		var arrow_state: String = "" if arrow == null else "%s|%s|%s" % [arrow.call("is_showing"), arrow.call("is_card_only"), arrow.call("get_target_rect")]
		# Blinken = Rueckkehr zum vorletzten Zustand (A -> B -> A). Ein einmaliger Wechsel (Fenster gleitet ein, Pfeil zieht um) zaehlt nicht.
		if not first and highlight != last_highlight:
			if highlight == prev_highlight:
				stats.highlight_changes += 1
			prev_highlight = last_highlight
		if not first and arrow_state != last_arrow:
			if arrow_state == prev_arrow:
				stats.arrow_changes += 1
			prev_arrow = last_arrow
		last_highlight = highlight
		last_arrow = arrow_state
		first = false
	node_added.disconnect(on_added)
	# Ein Control, das in der Sekunde zweimal oder oefter sichtbar wechselt, blinkt (an-aus-an).
	for item: CanvasItem in changes:
		if int(changes[item]) >= 2:
			stats.flips += 1
			if (stats.flip_names as Array).size() < 6:
				(stats.flip_names as Array).append("%s x%d" % [item.name if is_instance_valid(item) else "?", int(changes[item])])
	return stats


func _run() -> void:
	load("res://scripts/meta/game_start_contract.gd").request_start(self, "campaign", "new")
	var flow: Node = load("res://scenes/meta/meta_layer_test.tscn").instantiate()
	root.add_child(flow)
	await _frames(4)
	flow.set("_current_meta_view", "homebase")
	var screen: Node = flow.get_node("HomebaseScreen")
	var presenter: Node = screen.get("_operations_presenter")
	screen.call("request_operation", "navigate", {"mode": "base"})
	await _frames(6)
	var drawer: Control = presenter.get("_shell_drawer")
	drawer.connect("closed", func(id: String) -> void: _drawer_events.append("closed:" + id))
	for entry: Array in ENTRIES:
		var button: Button = presenter.find_child(String(entry[0]), true, false) as Button
		var want: String = String(entry[1])
		var label: String = String(entry[2])
		if button == null or not button.is_visible_in_tree() or button.disabled:
			_check(false, "%s: Leisteneintrag erreichbar" % label)
			continue
		_drawer_events.clear()
		button.pressed.emit()
		await _frames(3)
		_check(String(drawer.call("current_id")) == want, "%s: erster Klick oeffnet das Fenster '%s' (offen: '%s')" % [label, want, drawer.call("current_id")])
		_check(_drawer_events.is_empty(), "%s: erster Klick schliesst nichts zwischendurch (%s)" % [label, str(_drawer_events)])
		# Flackerpruefung: eine Sekunde Echtzeit (mehrere Takte von refresh()) bleibt das Fenster offen, im Fenster kommen keine
		# Knoten neu hinzu und kein sichtbares Control schaltet seine Sichtbarkeit hin und her.
		var stats: Dictionary = await _watch(drawer, want, flow, presenter, 0.8)
		_check(bool(stats.stayed_open), "%s: Fenster bleibt 0,8 s ohne weiteren Klick offen" % label)
		_check(int(stats.added) == 0, "%s: Fensterinhalt baut sich in 0,8 s nicht neu auf (%d neue Knoten)" % [label, int(stats.added)])
		_check(int(stats.flips) == 0, "%s: nichts blinkt in 0,8 s (Sichtbarkeit je Frame; %d Wechsler: %s)" % [label, int(stats.flips), str(stats.flip_names)])
		_check(int(stats.highlight_changes) == 0, "%s: Eckwinkel des Hinweises an der Leiste blinkt nicht (%d Rueckwechsel)" % [label, int(stats.highlight_changes)])
		_check(int(stats.arrow_changes) == 0, "%s: Hinweispfeil springt nicht zwischen Pfeil und Karte hin und her (%d Rueckwechsel)" % [label, int(stats.arrow_changes)])
		_drawer_events.clear()
		button.pressed.emit()
		await _frames(3)
		_check(String(drawer.call("current_id")).is_empty(), "%s: zweiter Klick schliesst das Fenster (offen: '%s')" % [label, drawer.call("current_id")])
		_check(_drawer_events.size() == 1, "%s: zweiter Klick schliesst genau einmal (%s)" % [label, str(_drawer_events)])
		await _frames(12)
		_check(String(drawer.call("current_id")).is_empty(), "%s: bleibt nach dem zweiten Klick geschlossen" % label)
	# Wechsel zwischen zwei Eintraegen schliesst nicht, sondern wechselt das Fenster.
	var service: Button = presenter.find_child("OpenBaseServices", true, false) as Button
	var workshop: Button = presenter.find_child("BaseAction_workshop", true, false) as Button
	service.pressed.emit()
	await _frames(3)
	workshop.pressed.emit()
	await _frames(3)
	_check(String(drawer.call("current_id")) == "workshop", "RRR-Service -> Werkstatt wechselt das Fenster (offen: '%s')" % drawer.call("current_id"))
	workshop.pressed.emit()
	await _frames(3)
	_check(String(drawer.call("current_id")).is_empty(), "danach schliesst ein Klick auf Werkstatt")
	flow.queue_free()
	await process_frame
	print("=== RESULTS: %d passed, %d failed ===" % [passed, failed])
	quit(0 if failed == 0 and passed > 0 else 1)
